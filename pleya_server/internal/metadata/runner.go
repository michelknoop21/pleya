package metadata

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/nfo"
)

// Store is wat de ronde van de catalogus nodig heeft.
type Store interface {
	MetadataDue(ctx context.Context, provider string, pass int, exclude []id.ID, limit int) ([]catalog.MetadataTarget, error)
	CommitSidecar(ctx context.Context, target catalog.MetadataTarget, details *catalog.MetadataDetails) error
	CommitMetadata(ctx context.Context, target catalog.MetadataTarget, c catalog.MetadataCandidate, details, sidecar *catalog.MetadataDetails, artwork []catalog.ProviderArtwork) error
	ApplyMetadata(ctx context.Context, itemID id.ID, provider string, d catalog.MetadataDetails) error
	LocalArtwork(ctx context.Context, itemID id.ID) (poster, backdrop bool, err error)
	CandidateAttempts(ctx context.Context, itemID id.ID) (int, error)
	ListProviderArtwork(ctx context.Context) ([]catalog.ProviderArtwork, error)
	DropProviderArtwork(ctx context.Context, artworkID id.ID) error
	GetProviderArtwork(ctx context.Context, itemID id.ID, kind, provider string) (catalog.ProviderArtwork, bool, error)
}

// Provider is de bron van titels en afbeeldingen.
type Provider interface {
	Search(ctx context.Context, kind, title string, year *int) ([]SearchResult, error)
	Details(ctx context.Context, kind string, providerID int) (catalog.MetadataDetails, error)
	Image(ctx context.Context, kind, ref string) ([]byte, string, error)
}

// currentPass is het rondenummer van deze versie van de ronde. Verhogen zet
// geschikte items één keer opnieuw aan de beurt: geen rejected/ambiguous en
// nooit vóór een geplande retry. 2: .nfo als bron. 3: alternatieven bij
// titels die niet matchen, en handmatige keuzes (M2b). 4: stills en titels van
// afleveringen bij een gematchte serie (S22.4). 5: eigen providernummer en
// uitzenddatum per aflevering (migratie 0041); die ronde raakte alleen series.
// 6: publiekscijfer, tagline, originele titel, studio's, landen, IMDb- en
// TVDB-nummer, aanbevolen titels, cast met persoonsnummers en het titellogo
// (golf 2 van het pariteitsplan); deze ronde raakt films en series, zie
// catalog.metadataPassAllKinds.
const currentPass = 6

// maxAlternatives is het aantal zoektreffers dat een beheerder te zien krijgt.
const maxAlternatives = 5

// Runner voert providerrondes uit.
type Runner struct {
	store    Store
	provider Provider
	name     string
	cacheDir string
	log      *slog.Logger
	sidecar  Sidecar

	batch          int
	retryUnmatch   time.Duration
	retryArtwork   time.Duration
	failBackoff    time.Duration
	failBackoffMax time.Duration
	maxRateWaits   int
	maxRateWait    time.Duration
	failuresLimit  int
}

// NewRunner bouwt een runner. Een nil-provider verwerkt uitsluitend lokale sidecars.
// cacheDir is CacheDir; afbeeldingen komen onder artwork/.
func NewRunner(store Store, provider Provider, name, cacheDir string, log *slog.Logger) *Runner {
	return &Runner{
		store: store, provider: provider, name: name, cacheDir: cacheDir, log: log,
		batch:          50,
		retryUnmatch:   7 * 24 * time.Hour,
		retryArtwork:   time.Hour,
		failBackoff:    15 * time.Minute,
		failBackoffMax: 24 * time.Hour,
		maxRateWaits:   3,
		maxRateWait:    5 * time.Minute,
		failuresLimit:  5,
	}
}

// WithSidecar zet de .nfo-bron aan. Zonder blijft de runner puur providergedreven.
func (r *Runner) WithSidecar(s Sidecar) *Runner { r.sidecar = s; return r }

// RoundStats telt wat een ronde deed.
type RoundStats struct {
	Matched, Ambiguous, Unmatched, Failed, ArtworkSaved, SidecarApplied int
	// ByID telt matches die via een externe id uit de .nfo liepen, zonder zoeken.
	ByID int
	// Manual telt matches die een beheerder koos.
	Manual int
}

// Round verwerkt alle titels die aan de beurt zijn. Een tijdelijke fout laat het
// item ongemoeid voor de volgende ronde; vijf fouten achter elkaar stoppen de
// ronde, zodat een provider die plat ligt niet urenlang bestookt wordt.
func (r *Runner) Round(ctx context.Context) (RoundStats, error) {
	var st RoundStats
	var seen []id.ID
	var cursor *catalog.MetadataCursor
	paged, hasCursor := r.store.(interface {
		MetadataDueAfter(context.Context, string, int, []id.ID, int, *catalog.MetadataCursor) ([]catalog.MetadataTarget, error)
	})
	consecutive := 0

	if r.provider != nil {
		if err := r.repairCache(ctx); err != nil {
			r.log.Warn("cache nalopen mislukt", slog.String("error", err.Error()))
		}
	}

	// Een aflevering waarvan het bestand of het nummer is gewijzigd, brengt haar
	// serie terug in deze ronde. Alleen bij een provider die afleveringen kent.
	if _, ok := r.provider.(episodeProvider); ok {
		if stale, ok := r.store.(interface {
			RequeueShowsWithStaleEpisodeFacts(context.Context) (int64, error)
		}); ok {
			if _, err := stale.RequeueShowsWithStaleEpisodeFacts(ctx); err != nil {
				r.log.Warn("series met gewijzigde afleveringen terugzetten mislukt", slog.String("error", err.Error()))
			}
		}
	}

	for {
		var targets []catalog.MetadataTarget
		var err error
		if hasCursor {
			targets, err = paged.MetadataDueAfter(ctx, r.name, currentPass, nil, r.batch, cursor)
		} else {
			targets, err = r.store.MetadataDue(ctx, r.name, currentPass, seen, r.batch)
		}
		if err != nil {
			return st, err
		}
		if len(targets) == 0 {
			return st, nil
		}
		for _, t := range targets {
			if err := ctx.Err(); err != nil {
				return st, err
			}
			if hasCursor {
				cursor = &catalog.MetadataCursor{AddedAt: t.AddedAt, ID: t.ID}
			}
			if err := r.one(ctx, t, &st); errors.Is(err, catalog.ErrMetadataSuperseded) {
				if !hasCursor {
					seen = append(seen, t.ID)
				}
				continue
			} else if err != nil {
				if !hasCursor {
					seen = append(seen, t.ID)
				}
				st.Failed++
				if errors.Is(err, catalog.ErrMetadataFallbackUnavailable) {
					// Details slaagde: deze lokale bronfout onderbreekt een reeks
					// providerfouten en mag de rest van de ronde niet blokkeren.
					consecutive = 0
				} else {
					consecutive++
				}
				r.log.Warn("metadata ophalen mislukt",
					slog.String("title", t.Title), slog.String("error", err.Error()))
				if ctx.Err() == nil && r.provider != nil && t.Kind != "season" && t.Kind != "episode" {
					r.recordFailure(ctx, t)
				}
				if consecutive >= r.failuresLimit {
					return st, fmt.Errorf("ronde gestopt na %d fouten achter elkaar: %w", consecutive, err)
				}
				continue
			}
			if t.Kind != "season" && t.Kind != "episode" {
				consecutive = 0
			}
		}
	}
}

// withBackoff herhaalt een aanroep zolang de provider om wachten vraagt.
func withBackoff[T any](ctx context.Context, r *Runner, call func() (T, error)) (T, error) {
	var zero T
	for attempt := 0; ; attempt++ {
		v, err := call()
		var rl ErrRateLimited
		if !errors.As(err, &rl) {
			return v, err
		}
		if attempt >= r.maxRateWaits {
			return zero, err
		}
		wait := rl.After
		if wait > r.maxRateWait {
			wait = r.maxRateWait
		}
		r.log.Info("provider vraagt te wachten", slog.Duration("wait", wait))
		select {
		case <-time.After(wait):
		case <-ctx.Done():
			return zero, ctx.Err()
		}
	}
}

func (r *Runner) one(ctx context.Context, t catalog.MetadataTarget, st *RoundStats) error {
	var side *nfo.Result
	if r.sidecar != nil {
		if checked, ok := r.sidecar.(interface {
			ReadChecked(catalog.MetadataTarget) (*nfo.Result, error)
		}); ok {
			side, t.SidecarReadError = checked.ReadChecked(t)
		} else {
			side = r.sidecar.Read(t)
		}
	}

	// Een sleutelvrije ronde publiceert bronbewijs en checked-at atomair. Ook
	// ontbreken/onleesbaarheid moet een oude verborgen NFO ongeldig maken.
	if r.provider == nil || t.Kind == "season" || t.Kind == "episode" {
		var details *catalog.MetadataDetails
		if side != nil {
			d := sidecarDetails(side)
			details = &d
		}
		if err := r.store.CommitSidecar(ctx, t, details); err != nil {
			return err
		}
		if details != nil {
			st.SidecarApplied++
		}
		return nil
	}

	state, chosen, how, results, err := r.decide(ctx, t, side)
	if err != nil {
		return err
	}
	switch how {
	case byManual:
		st.Manual++
	case bySidecar:
		st.ByID++
	}
	alternatives := alternativesOf(results)

	var sideDetails *catalog.MetadataDetails
	if side != nil {
		d := sidecarDetails(side)
		sideDetails = &d
	}
	switch state {
	case catalog.CandidateAmbiguous, catalog.CandidateUnmatched:
		var next *time.Time
		if state == catalog.CandidateUnmatched {
			n := time.Now().Add(r.retryUnmatch)
			next = &n
		}
		if err := r.store.CommitMetadata(ctx, t, catalog.MetadataCandidate{Pass: currentPass, ItemID: t.ID, Provider: r.name, State: state, NextAttempt: next, Details: alternativesDetails(alternatives)}, nil, sideDetails, nil); err != nil {
			return err
		}
		if state == catalog.CandidateAmbiguous {
			st.Ambiguous++
		} else {
			st.Unmatched++
		}
		if sideDetails != nil {
			st.SidecarApplied++
		}
		return nil
	}

	details, err := withBackoff(ctx, r, func() (catalog.MetadataDetails, error) {
		return r.provider.Details(ctx, t.Kind, chosen.ID)
	})
	if err != nil {
		return err
	}
	if details.FactsUnread {
		r.log.Warn("nieuwe providervelden onleesbaar; geplaatste cast en logo blijven staan", slog.String("title", t.Title))
	}
	// Afbeeldingen zijn een bonus op de tekst: een mislukte download maakt de
	// match niet ongedaan, maar zet het item over een uur opnieuw aan de beurt.
	hasPoster, hasBackdrop, err := r.store.LocalArtwork(ctx, t.ID)
	if err != nil {
		return err
	}
	var retry *time.Time
	var prepared []preparedArtwork
	for _, a := range []struct {
		kind  string
		ref   string
		local bool
	}{
		{"poster", details.PosterRef, hasPoster},
		{"backdrop", details.BackdropRef, hasBackdrop},
		// Een titellogo naast de media kent de scanner niet; de provider is de
		// enige bron. Eén afbeelding per titel, in dezelfde ronde als de poster.
		{"logo", details.LogoRef, false},
	} {
		if a.ref == "" || a.local {
			continue
		}
		saved, err := r.prepareImage(ctx, t.ID, a.kind, a.ref)
		if err != nil {
			r.log.Warn("afbeelding ophalen mislukt",
				slog.String("title", t.Title), slog.String("kind", a.kind), slog.String("error", err.Error()))
			// Een logo is versiering: het komt bij de volgende verversing van
			// de titel opnieuw aan bod en zet de titel niet zelf terug in de rij.
			if a.kind != "logo" {
				next := time.Now().Add(r.retryArtwork)
				retry = &next
			}
			continue
		}
		if saved != nil {
			prepared = append(prepared, *saved)
		}
	}
	if t.Kind == "show" {
		episodes, stills, episodeRetry := r.showEpisodes(ctx, t, chosen.ID)
		details.Episodes = episodes
		prepared = append(prepared, stills...)
		if episodeRetry != nil && (retry == nil || episodeRetry.Before(*retry)) {
			retry = episodeRetry
		}
	}

	var artwork []catalog.ProviderArtwork
	for _, a := range prepared {
		artwork = append(artwork, a.row)
	}
	commitErr := r.store.CommitMetadata(ctx, t, catalog.MetadataCandidate{Pass: currentPass,
		ItemID: t.ID, Provider: r.name, State: state,
		ExternalID: fmt.Sprint(chosen.ID), Details: &details, NextAttempt: retry,
	}, &details, sideDetails, artwork)
	// Een gewone fout kan terugkomen terwijl COMMIT nog loopt. Een MVCC-read
	// ziet dan mogelijk de oude rij: dat is geen bewijs dat deze bytes vrij zijn.
	// Alleen succes of expliciete supersession geeft directe cleanup vrij.
	// Andere fouten behouden ook mogelijk ongebruikte bytes voor de bestaande GC.
	if commitErr == nil || errors.Is(commitErr, catalog.ErrMetadataSuperseded) {
		r.cleanupPrepared(ctx, prepared)
	}
	if commitErr != nil {
		return commitErr
	}
	st.ArtworkSaved += len(prepared)
	if sideDetails != nil {
		st.SidecarApplied++
	}
	for _, a := range prepared {
		// previous komt uit de database: alleen een kale bestandsnaam wijst
		// naar een bestand in de cachemap.
		if catalog.CacheFileName(a.previous) && a.previous != a.row.FileName {
			_ = os.Remove(filepath.Join(r.cacheDir, "artwork", a.previous))
		}
	}
	st.Matched++
	return nil
}

// how zegt langs welke weg een match tot stand kwam.
type how int

const (
	bySearch how = iota
	bySidecar
	byManual
)

// decide bepaalt de uitkomst voor één titel. Volgorde: een keuze van een
// beheerder, een TMDB-id uit de .nfo, en dan zoeken met het jaar erbij en
// zonder jaar als dat niets oplevert (een bestandsnaam die een jaar afwijkt van
// de releasedatum mag een match niet onmogelijk maken, en het jaarfilter houdt
// een gangbare titel binnen de eerste pagina treffers). De zoektreffers komen
// mee terug voor de alternatieven.
func (r *Runner) decide(ctx context.Context, t catalog.MetadataTarget, side *nfo.Result) (string, SearchResult, how, []SearchResult, error) {
	// Een handmatige keuze wint van alles: een mens heeft naar deze titel gekeken.
	if n, err := strconv.Atoi(t.ManualExternalID); err == nil && n > 0 {
		return catalog.CandidateMatched, SearchResult{ID: n, Title: t.Title}, byManual, nil, nil
	}
	// Stap 1 van de driestapsregel: een TMDB-id in de .nfo is geen gok maar een
	// verwijzing, dus zoeken is overbodig en een dubbelzinnige titel geen probleem.
	if side != nil {
		if n, err := strconv.Atoi(side.IDs["tmdb"]); err == nil && n > 0 {
			return catalog.CandidateMatched, SearchResult{ID: n, Title: t.Title}, bySidecar, nil, nil
		}
	}
	// Een herhaling van een toegepaste match (ontbrekende still, nieuwe
	// aflevering) zoekt niet opnieuw: een tweede treffer met dezelfde titel bij
	// de provider zou een gematchte titel anders ambigu maken.
	if n, err := strconv.Atoi(t.AppliedExternalID); err == nil && n > 0 {
		return catalog.CandidateMatched, SearchResult{ID: n, Title: t.Title}, bySearch, nil, nil
	}

	results, err := withBackoff(ctx, r, func() ([]SearchResult, error) {
		return r.provider.Search(ctx, t.Kind, t.Title, t.Year)
	})
	if err != nil {
		return "", SearchResult{}, bySearch, nil, err
	}
	state, chosen := Decide(t.Title, t.Year, results)
	if state == catalog.CandidateUnmatched && t.Year != nil {
		results, err = withBackoff(ctx, r, func() ([]SearchResult, error) {
			return r.provider.Search(ctx, t.Kind, t.Title, nil)
		})
		if err != nil {
			return "", SearchResult{}, bySearch, nil, err
		}
		state, chosen = Decide(t.Title, t.Year, results)
	}
	return state, chosen, bySearch, results, nil
}

// alternativesOf maakt van zoektreffers de lijst die een beheerder kan kiezen.
func alternativesOf(results []SearchResult) []catalog.Alternative {
	var out []catalog.Alternative
	for _, res := range results {
		if res.ID <= 0 || strings.TrimSpace(res.Title) == "" {
			continue
		}
		out = append(out, catalog.Alternative{ExternalID: strconv.Itoa(res.ID), Title: res.Title, Year: res.Year})
		if len(out) == maxAlternatives {
			break
		}
	}
	return out
}

func alternativesDetails(alts []catalog.Alternative) *catalog.MetadataDetails {
	if len(alts) == 0 {
		return nil
	}
	return &catalog.MetadataDetails{Alternatives: alts}
}

// recordFailure zet een mislukt item achteraan met oplopende vertraging, zodat
// één hardnekkige titel de rest niet tegenhoudt.
func (r *Runner) recordFailure(ctx context.Context, t catalog.MetadataTarget) {
	attempts := 1
	if n, err := r.store.CandidateAttempts(ctx, t.ID); err == nil {
		attempts = n + 1
	}
	wait := r.failBackoff << min(attempts-1, 10)
	if wait <= 0 || wait > r.failBackoffMax {
		wait = r.failBackoffMax
	}
	next := time.Now().Add(wait)
	if err := r.store.CommitMetadata(ctx, t, catalog.MetadataCandidate{Pass: currentPass,
		ItemID: t.ID, Provider: r.name, State: catalog.CandidateFailed, ExternalID: t.ManualExternalID, NextAttempt: &next}, nil, nil, nil); err != nil && !errors.Is(err, catalog.ErrMetadataSuperseded) {
		r.log.Warn("mislukte poging vastleggen mislukt", slog.String("error", err.Error()))
	}
}

// Run houdt de rondes gaande: bij het opstarten, na elk signaal (een afgeronde
// scan) en elke interval. Het kanaal mag nil zijn.
func (r *Runner) Run(ctx context.Context, trigger <-chan struct{}, interval time.Duration) {
	do := func(reason string) {
		st, err := r.Round(ctx)
		if err != nil && ctx.Err() == nil {
			r.log.Warn("metadata-ronde onvolledig", slog.String("reason", reason), slog.String("error", err.Error()))
		}
		if st != (RoundStats{}) {
			r.log.Info("metadata-ronde klaar", slog.String("reason", reason),
				slog.Int("matched", st.Matched), slog.Int("ambiguous", st.Ambiguous),
				slog.Int("unmatched", st.Unmatched), slog.Int("failed", st.Failed),
				slog.Int("artwork", st.ArtworkSaved), slog.Int("by_id", st.ByID), slog.Int("manual", st.Manual), slog.Int("sidecar_applied", st.SidecarApplied))
		}
	}
	do("startup")

	tick := time.NewTicker(interval)
	defer tick.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-trigger:
			do("scan")
		case <-tick.C:
			do("interval")
		}
	}
}
