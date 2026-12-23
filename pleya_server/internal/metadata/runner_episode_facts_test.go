package metadata

// Eigen providernummer en uitzenddatum per aflevering (migratie 0041). Elke test
// hieronder dekt één regel uit seasonProven, pathsProve, publishEpisodes of de
// leesvoorwaarde in attachMetadata; de provider is een nep-TMDB in het geheugen.

import (
	"context"
	"errors"
	"fmt"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/migrate"
	"github.com/edde746/plezy/pleya_server/internal/testsupport"
)

// factsProvider is een nep-TMDB met seizoenen per serie; nooit de echte.
type factsProvider struct {
	shows map[int]map[int][]SeasonEpisode
	// fail geeft per seizoen een fout in plaats van een lijst.
	fail    map[int]error
	calls   int
	matches []SearchResult
}

func (p *factsProvider) Search(context.Context, string, string, *int) ([]SearchResult, error) {
	return p.matches, nil
}
func (p *factsProvider) Details(context.Context, string, int) (catalog.MetadataDetails, error) {
	return catalog.MetadataDetails{Summary: "Serie"}, nil
}
func (p *factsProvider) Image(context.Context, string, string) ([]byte, string, error) {
	return []byte("beeld"), ".jpg", nil
}
func (p *factsProvider) SeasonEpisodes(_ context.Context, show, season int) ([]SeasonEpisode, error) {
	p.calls++
	if err := p.fail[season]; err != nil {
		return nil, err
	}
	list, ok := p.shows[show][season]
	if !ok {
		return nil, catalog.ErrNotFound
	}
	return list, nil
}

type factsFixture struct {
	store   *catalog.Store
	pool    *pgxpool.Pool
	ctx     context.Context
	lib     id.ID
	sl      id.ID
	show    id.ID
	dir     string
	seasons map[int]id.ID
}

func newFactsFixture(t *testing.T) *factsFixture {
	t.Helper()
	pool := testsupport.Pool(t)
	ctx := context.Background()
	if _, err := migrate.Run(ctx, pool, nil); err != nil {
		t.Fatal(err)
	}
	store := catalog.NewStore(pool)
	libs, err := store.SyncLibraries(ctx, []catalog.LibrarySpec{{Slug: "series", Title: "Series", Kind: "shows"}})
	if err != nil {
		t.Fatal(err)
	}
	f := &factsFixture{store: store, pool: pool, ctx: ctx, lib: libs[0].ID, sl: id.New(), dir: t.TempDir(), seasons: map[int]id.ID{}}
	f.exec(t, `INSERT INTO storage_locations (id, library_id, root_path) VALUES ($1, $2, '/m')`, f.sl, f.lib)
	f.show = f.resolve(t, nil, "show", "moon-news", "Moon News", nil)
	return f
}

func (f *factsFixture) exec(t *testing.T, q string, args ...any) {
	t.Helper()
	if _, err := f.pool.Exec(f.ctx, q, args...); err != nil {
		t.Fatal(err)
	}
}

func (f *factsFixture) resolve(t *testing.T, parent *id.ID, kind, key, title string, index *int) id.ID {
	t.Helper()
	itemID, _, err := f.store.ResolveItem(f.ctx, catalog.ItemRef{LibraryID: f.lib, ParentID: parent, Kind: kind, GroupingKey: key, Title: title, Index: index})
	if err != nil {
		t.Fatal(err)
	}
	return itemID
}

// episode maakt een aflevering met één versie per pad. Zonder pad krijgt ze het
// gewone "Moon News/Season N/Moon News SxxEyy.mkv". key onderscheidt twee items
// met hetzelfde nummer.
func (f *factsFixture) episode(t *testing.T, season, number int, paths ...string) id.ID {
	t.Helper()
	return f.episodeKeyed(t, fmt.Sprintf("e%d", number), season, number, paths...)
}

func (f *factsFixture) episodeKeyed(t *testing.T, key string, season, number int, paths ...string) id.ID {
	t.Helper()
	seasonID, ok := f.seasons[season]
	if !ok {
		seasonID = f.resolve(t, &f.show, "season", fmt.Sprintf("s%d", season), fmt.Sprintf("Seizoen %d", season), &season)
		f.seasons[season] = seasonID
	}
	ep := f.resolve(t, &seasonID, "episode", key, fmt.Sprintf("Aflevering %s", key), &number)
	if len(paths) == 0 {
		paths = []string{fmt.Sprintf("Moon News/Season %d/Moon News S%02dE%02d.mkv", season, season, number)}
	}
	for i, p := range paths {
		ver := id.New()
		f.exec(t, `INSERT INTO media_versions (id, item_id, grouping_key, container, duration_ms) VALUES ($1, $2, $3, 'mkv', 1000)`, ver, ep, fmt.Sprintf("v%d", i))
		f.exec(t, `INSERT INTO media_files (id, storage_location_id, relative_path, role, version_id, size_bytes, mtime_unix)
			VALUES ($1, $2, $3, 'media', $4, $5, 1)`, id.New(), f.sl, p, ver, 100*(i+1))
	}
	return ep
}

func (f *factsFixture) match(t *testing.T, tmdb string) {
	t.Helper()
	if err := f.store.SetManualMatch(f.ctx, f.show, ProviderTMDB, tmdb); err != nil {
		t.Fatal(err)
	}
}

func (f *factsFixture) round(t *testing.T, p *factsProvider) RoundStats {
	t.Helper()
	st, err := testRunner(f.store, p, f.dir).Round(f.ctx)
	if err != nil {
		t.Fatalf("ronde: %+v %v", st, err)
	}
	return st
}

// again zet de serie opnieuw aan de beurt, zoals een geplande herhaling doet.
func (f *factsFixture) again(t *testing.T) {
	t.Helper()
	f.exec(t, `UPDATE metadata_candidates SET next_attempt_at = now() - interval '1 minute' WHERE item_id = $1`, f.show)
}

// facts leest wat de leeskant voor een aflevering levert: 0 en "" zijn onbekend.
func (f *factsFixture) facts(t *testing.T, ep id.ID) (int, string) {
	t.Helper()
	it, err := f.store.Item(f.ctx, ep)
	if err != nil {
		t.Fatal(err)
	}
	if !it.ExternalIDs.IsZero() || !it.AppliedExternalIDs.IsZero() {
		t.Fatalf("een aflevering draagt geen external_ids of applied_external_ids: %+v", it)
	}
	n, date := 0, ""
	if it.EpisodeExternalIDs.TMDB != nil {
		n = *it.EpisodeExternalIDs.TMDB
	}
	if it.AirDate != nil {
		date = *it.AirDate
	}
	// De herkomst gaat mee met elk nummer en elke datum, en alleen daarmee.
	wantBasis := ""
	if n != 0 || date != "" {
		wantBasis = catalog.EpisodeBasisPosition
	}
	if it.EpisodeFactsBasis != wantBasis {
		t.Fatalf("herkomst %q bij id %d en datum %q, verwacht %q", it.EpisodeFactsBasis, n, date, wantBasis)
	}
	return n, date
}

func (f *factsFixture) want(t *testing.T, what string, ep id.ID, wantID int, wantDate string) {
	t.Helper()
	if n, date := f.facts(t, ep); n != wantID || date != wantDate {
		t.Errorf("%s: kreeg id %d datum %q, verwacht id %d datum %q", what, n, date, wantID, wantDate)
	}
}

// showDue zegt of de serie aan de beurt is voor een ronde.
func (f *factsFixture) showDue(t *testing.T) bool {
	t.Helper()
	// Wat de ronde zelf als eerste doet.
	if _, err := f.store.RequeueShowsWithStaleEpisodeFacts(f.ctx); err != nil {
		t.Fatal(err)
	}
	due, err := f.store.MetadataDue(f.ctx, ProviderTMDB, currentPass, nil, 200)
	if err != nil {
		t.Fatal(err)
	}
	for _, d := range due {
		if d.ID == f.show {
			return true
		}
	}
	return false
}

// settle haalt de geplande herhaling weg die een ronde zonder stills achterlaat,
// zodat alleen een echte aanleiding de serie nog terugbrengt.
func (f *factsFixture) settle(t *testing.T) {
	t.Helper()
	f.exec(t, `UPDATE metadata_candidates SET next_attempt_at = NULL WHERE item_id = $1`, f.show)
}

// rename vervangt het ene mediabestand van een aflevering door een bestand met
// een andere naam, zoals een scan na een vervanging op schijf dat doet.
func (f *factsFixture) rename(t *testing.T, ep id.ID, path string) {
	t.Helper()
	f.exec(t, `UPDATE media_files SET relative_path = $2
		WHERE version_id IN (SELECT id FROM media_versions WHERE item_id = $1)`, ep, path)
}

// stored leest de kolom zelf, voorbij de leesvoorwaarde.
func (f *factsFixture) stored(t *testing.T, ep id.ID) *string {
	t.Helper()
	var raw *string
	if err := f.pool.QueryRow(f.ctx, `SELECT provider_episode::text FROM media_items WHERE id = $1`, ep).Scan(&raw); err != nil {
		t.Fatal(err)
	}
	return raw
}

func twoEpisodes(first int) []SeasonEpisode {
	return []SeasonEpisode{
		{Number: 1, Name: "Een", ID: first, AirDate: "2020-01-05"},
		{Number: 2, Name: "Twee", ID: first + 1, AirDate: "2020-01-12"},
	}
}

func TestProvenEpisodesGetTheirOwnIDAndAirDate(t *testing.T) {
	f := newFactsFixture(t)
	e1 := f.episode(t, 1, 1)
	// Twee versies van dezelfde aflevering: één item, één nummer.
	e2 := f.episode(t, 1, 2, "Moon News/Season 1/Moon News S01E02 - 1080p.mkv", "Moon News/Season 1/Moon News S01E02 - 2160p.mkv")
	f.match(t, "10")
	p := &factsProvider{shows: map[int]map[int][]SeasonEpisode{10: {1: twoEpisodes(101)}}}
	if st := f.round(t, p); st.Matched != 1 {
		t.Fatalf("serie niet gematcht: %+v", st)
	}
	f.want(t, "aflevering 1", e1, 101, "2020-01-05")
	f.want(t, "aflevering 2 met twee versies", e2, 102, "2020-01-12")
	if p.calls != 1 {
		t.Fatalf("één seizoen hoort één aanvraag te kosten, het waren er %d", p.calls)
	}
	// De serie zelf en het seizoen dragen geen afleveringsnummer.
	for _, other := range []id.ID{f.show, f.seasons[1]} {
		it, err := f.store.Item(f.ctx, other)
		if err != nil {
			t.Fatal(err)
		}
		if !it.EpisodeExternalIDs.IsZero() || it.AirDate != nil {
			t.Fatalf("%s draagt afleveringsgegevens: %+v", it.Kind, it)
		}
	}
}

func TestShowWithoutMatchGivesNoEpisodeFacts(t *testing.T) {
	f := newFactsFixture(t)
	e1 := f.episode(t, 1, 1)
	// Twee gelijke treffers: de serie is ambigu, er is geen match.
	p := &factsProvider{
		shows:   map[int]map[int][]SeasonEpisode{10: {1: twoEpisodes(101)}, 11: {1: twoEpisodes(201)}},
		matches: []SearchResult{{ID: 10, Title: "Moon News"}, {ID: 11, Title: "Moon News"}},
	}
	if st := f.round(t, p); st.Matched != 0 {
		t.Fatalf("de serie hoort niet te matchen: %+v", st)
	}
	f.want(t, "aflevering zonder serie-match", e1, 0, "")
	if p.calls != 0 {
		t.Fatalf("zonder match hoort er geen seizoen opgehaald te worden, %d aanvragen", p.calls)
	}
}

func TestSeasonWithAnotherLayoutGivesNoFactsForThatSeason(t *testing.T) {
	f := newFactsFixture(t)
	// Seizoen 1 heeft op schijf drie afleveringen, bij de provider twee: de
	// indeling is niet dezelfde, ook niet voor nummer 1 en 2.
	a1, a2, a3 := f.episode(t, 1, 1), f.episode(t, 1, 2), f.episode(t, 1, 3)
	// Seizoen 2 klopt, seizoen 3 kent de provider niet.
	b1 := f.episode(t, 2, 1)
	c1 := f.episode(t, 3, 1)
	f.match(t, "10")
	f.round(t, &factsProvider{shows: map[int]map[int][]SeasonEpisode{10: {1: twoEpisodes(101), 2: twoEpisodes(201)}}})
	f.want(t, "seizoen 1 aflevering 1", a1, 0, "")
	f.want(t, "seizoen 1 aflevering 2", a2, 0, "")
	f.want(t, "seizoen 1 aflevering 3, onbekend bij de provider", a3, 0, "")
	f.want(t, "seizoen 2", b1, 201, "2020-01-05")
	f.want(t, "seizoen dat de provider niet kent", c1, 0, "")
}

func TestSpecialsGiveNoEpisodeFacts(t *testing.T) {
	f := newFactsFixture(t)
	s := f.episode(t, 0, 1, "Moon News/Specials/Moon News S00E01.mkv")
	e := f.episode(t, 1, 1)
	f.match(t, "10")
	f.round(t, &factsProvider{shows: map[int]map[int][]SeasonEpisode{10: {0: twoEpisodes(901), 1: twoEpisodes(101)}}})
	f.want(t, "special", s, 0, "")
	f.want(t, "gewone aflevering naast de special", e, 101, "2020-01-05")
}

func TestDoubleEpisodeFileGivesNoEpisodeFacts(t *testing.T) {
	f := newFactsFixture(t)
	double := f.episode(t, 1, 1, "Moon News/Season 1/Moon News S01E01E02.mkv")
	// Eén van de twee versies is een dubbele aflevering: het item is niet eenduidig.
	mixed := f.episode(t, 1, 3, "Moon News/Season 1/Moon News S01E03.mkv", "Moon News/Season 1/Moon News S01E03-E04.mkv")
	single := f.episode(t, 1, 5)
	// De schrijfwijze van Sonarr voor twee afleveringen in één bestand.
	repeated := f.episode(t, 1, 2, "Moon News/Season 1/Moon News S01E02.S01E03.mkv")
	// Seizoen 1 is hier een aanname van de naamlezer, geen bewijs.
	guessed := f.episode(t, 1, 6, "Moon News/Moon News (afl 6).mkv")
	f.match(t, "10")
	season := []SeasonEpisode{}
	for n := 1; n <= 6; n++ {
		season = append(season, SeasonEpisode{Number: n, ID: 100 + n, AirDate: "2020-02-0" + fmt.Sprint(n)})
	}
	f.round(t, &factsProvider{shows: map[int]map[int][]SeasonEpisode{10: {1: season}}})
	f.want(t, "dubbele aflevering", double, 0, "")
	f.want(t, "aflevering met een dubbele versie", mixed, 0, "")
	f.want(t, "enkele aflevering ernaast", single, 105, "2020-02-05")
	f.want(t, "dubbele aflevering als S01E02.S01E03", repeated, 0, "")
	f.want(t, "aflevering met een geraden seizoen", guessed, 0, "")
}

func TestAmbiguousNumbersGiveNoEpisodeFacts(t *testing.T) {
	f := newFactsFixture(t)
	// Twee items op schijf met hetzelfde nummer, en de provider die nummer 3 twee
	// keer geeft: geen van beide is een eenduidige treffer.
	twinA := f.episodeKeyed(t, "e1", 1, 1)
	twinB := f.episodeKeyed(t, "t:andere", 1, 1, "Moon News/Season 1/Moon News S01E01 andere.mkv")
	clear := f.episode(t, 1, 2)
	dup := f.episode(t, 1, 3)
	f.match(t, "10")
	f.round(t, &factsProvider{shows: map[int]map[int][]SeasonEpisode{10: {1: {
		{Number: 1, ID: 101, AirDate: "2020-01-05"},
		{Number: 2, ID: 102, AirDate: "2020-01-12"},
		{Number: 3, ID: 103, AirDate: "2020-01-19"},
		{Number: 3, ID: 104, AirDate: "2020-01-26"},
	}}}})
	f.want(t, "eerste item met nummer 1", twinA, 0, "")
	f.want(t, "tweede item met nummer 1", twinB, 0, "")
	f.want(t, "eenduidige aflevering", clear, 102, "2020-01-12")
	f.want(t, "nummer dat de provider twee keer geeft", dup, 0, "")
}

func TestProviderFailureKeepsProvenFactsAndInventsNone(t *testing.T) {
	f := newFactsFixture(t)
	e1 := f.episode(t, 1, 1)
	late := f.episode(t, 2, 1)
	f.match(t, "10")
	shows := map[int]map[int][]SeasonEpisode{10: {1: twoEpisodes(101), 2: twoEpisodes(201)}}

	// Seizoen 2 is bij de eerste ronde onbereikbaar: daar komt niets, en de
	// serie komt binnen het uur terug in plaats van over een week.
	f.round(t, &factsProvider{shows: shows, fail: map[int]error{2: errors.New("verbinding verbroken")}})
	f.want(t, "seizoen 1", e1, 101, "2020-01-05")
	f.want(t, "onbereikbaar seizoen", late, 0, "")
	var soon bool
	if err := f.pool.QueryRow(f.ctx, `SELECT next_attempt_at <= now() + interval '2 hours' FROM metadata_candidates WHERE item_id = $1`, f.show).Scan(&soon); err != nil || !soon {
		t.Fatalf("een mislukt seizoen hoort snel opnieuw te komen: %v %v", soon, err)
	}

	// Een 429 die blijft: begrensd aantal pogingen, en wat bewezen was blijft staan.
	f.again(t)
	limited := &factsProvider{shows: shows, fail: map[int]error{1: ErrRateLimited{After: 1}, 2: ErrRateLimited{After: 1}}}
	f.round(t, limited)
	if limited.calls != 8 {
		t.Fatalf("twee seizoenen met elk vier pogingen verwacht, het waren %d aanvragen", limited.calls)
	}
	f.want(t, "seizoen 1 na een 429", e1, 101, "2020-01-05")
	f.want(t, "seizoen 2 na een 429", late, 0, "")

	// De provider is terug: het ontbrekende seizoen komt alsnog.
	f.again(t)
	f.round(t, &factsProvider{shows: shows})
	f.want(t, "seizoen 2 na herstel", late, 201, "2020-01-05")
}

func TestChangedShowMatchDropsOldEpisodeFacts(t *testing.T) {
	f := newFactsFixture(t)
	e1 := f.episode(t, 1, 1)
	e2 := f.episode(t, 1, 2)
	f.match(t, "10")
	shows := map[int]map[int][]SeasonEpisode{10: {1: twoEpisodes(101)}, 11: {1: twoEpisodes(501)}}
	f.round(t, &factsProvider{shows: shows})
	f.want(t, "onder serie 10", e1, 101, "2020-01-05")

	// De beheerder kiest een andere serie, en precies dan is het seizoen
	// onbereikbaar. De oude nummers horen bij serie 10 en mogen onder 11 niet
	// blijven staan, ook niet in de kolom.
	f.match(t, "11")
	// Al vóór de nieuwe match is toegepast: de beheerder zei dat het een andere
	// serie is, dus de nummers van serie 10 zijn geen bewijs meer.
	f.want(t, "meteen na de handmatige wissel", e1, 0, "")
	f.round(t, &factsProvider{shows: shows, fail: map[int]error{1: errors.New("verbinding verbroken")}})
	f.want(t, "na de wissel naar serie 11, seizoen onbereikbaar", e1, 0, "")
	f.want(t, "na de wissel naar serie 11, seizoen onbereikbaar", e2, 0, "")
	if raw := f.stored(t, e1); raw != nil {
		t.Fatalf("oude waarde van serie 10 staat nog in de kolom: %s", *raw)
	}

	f.again(t)
	f.round(t, &factsProvider{shows: shows})
	f.want(t, "onder serie 11", e1, 501, "2020-01-05")
	f.want(t, "onder serie 11", e2, 502, "2020-01-12")

	// Een afgewezen match haalt alles weg.
	if _, err := f.store.RejectMatch(f.ctx, f.show, ProviderTMDB); err != nil {
		t.Fatal(err)
	}
	f.want(t, "na afwijzen", e1, 0, "")
	if raw := f.stored(t, e1); raw != nil {
		t.Fatalf("afwijzen liet de waarde staan: %s", *raw)
	}
}

// De leesvoorwaarde staat los van het opruimen bij publicatie: een waarde die om
// welke reden ook is blijven staan, is geen bewijs meer zodra de serie-match of
// het nummer van het item een andere is.
func TestStoredFactsAreNoProofUnderAnotherMatchOrNumber(t *testing.T) {
	f := newFactsFixture(t)
	e1 := f.episode(t, 1, 1)
	e2 := f.episode(t, 1, 2)
	f.match(t, "10")
	f.round(t, &factsProvider{shows: map[int]map[int][]SeasonEpisode{10: {1: twoEpisodes(101)}}})
	f.want(t, "uitgangspunt", e1, 101, "2020-01-05")

	// Een waarde die onder een andere serie is opgehaald.
	f.exec(t, `UPDATE media_items SET provider_episode = jsonb_set(provider_episode, '{show}', '"99"') WHERE id = $1`, e1)
	f.want(t, "waarde van een andere serie", e1, 0, "")

	// De aflevering krijgt een ander nummer (hernoemd bestand): de waarde hoorde
	// bij nummer 2.
	f.exec(t, `UPDATE media_items SET item_index = 7 WHERE id = $1`, e2)
	f.want(t, "hernummerde aflevering", e2, 0, "")
	f.exec(t, `UPDATE media_items SET item_index = 2 WHERE id = $1`, e2)
	f.want(t, "nummer weer terug", e2, 102, "2020-01-12")

	// Een beschadigde waarde is onbekend en geen leesfout.
	good := *f.stored(t, e2)
	f.exec(t, `UPDATE media_items SET provider_episode = jsonb_set(provider_episode, '{season}', '"x"') WHERE id = $1`, e2)
	f.want(t, "beschadigde waarde", e2, 0, "")
	f.exec(t, `UPDATE media_items SET provider_episode = $2::jsonb || '{"id":-4,"air_date":"2020-13-45"}' WHERE id = $1`, e2, good)
	f.want(t, "ongeldig nummer en ongeldige datum", e2, 0, "")
	f.exec(t, `UPDATE media_items SET provider_episode = $2::jsonb WHERE id = $1`, e2, good)
	f.want(t, "waarde hersteld", e2, 102, "2020-01-12")
}

// Bestaande bibliotheken: ronde 5 loopt gematchte series één keer na en films niet.
func TestPassFiveRevisitsShowsOnceAndLeavesMoviesAlone(t *testing.T) {
	f := newFactsFixture(t)
	e1 := f.episode(t, 1, 1)
	movie := f.resolve(t, nil, "movie", "alien", "Alien", nil)
	// De stand van een bibliotheek die op de vorige versie draaide: serie en film
	// gematcht en toegepast op ronde 4, geen herhaling gepland.
	for item, ext := range map[id.ID]string{f.show: "10", movie: "20"} {
		f.exec(t, `INSERT INTO metadata_candidates (item_id, provider, state, external_id, manual, attempts, pass,
			applied_provider, applied_external_id, application_state, last_attempt_at)
			VALUES ($1, 'tmdb', 'matched', $2, false, 1, 4, 'tmdb', $2, 'applied', now())`, item, ext)
	}
	// Seizoenen en afleveringen staan voor hun sidecar in dezelfde lijst; het gaat
	// hier om de titels met een providermatch.
	titles := func() []id.ID {
		t.Helper()
		due, err := f.store.MetadataDue(f.ctx, ProviderTMDB, currentPass, nil, 50)
		if err != nil {
			t.Fatal(err)
		}
		var out []id.ID
		for _, d := range due {
			if d.Kind == "show" || d.Kind == "movie" {
				out = append(out, d.ID)
			}
		}
		return out
	}
	if due := titles(); len(due) != 1 || due[0] != f.show {
		t.Fatalf("alleen de serie hoort aan de beurt te zijn: %v", due)
	}
	p := &factsProvider{shows: map[int]map[int][]SeasonEpisode{10: {1: {{Number: 1, ID: 101, AirDate: "2020-01-05", StillRef: "/s.jpg", Name: "Een"}}}}}
	f.round(t, p)
	f.want(t, "bestaande aflevering na de naloopronde", e1, 101, "2020-01-05")
	// Daarna is de serie klaar: geen tweede naloop.
	if due := titles(); len(due) != 0 {
		t.Fatalf("de serie hoort na één naloop met rust gelaten te worden: %v", due)
	}
	// Een film die nog op een oudere ronde staat, komt wel.
	f.exec(t, `UPDATE metadata_candidates SET pass = 3 WHERE item_id = $1`, movie)
	if due := titles(); len(due) != 1 || due[0] != movie {
		t.Fatalf("een film van vóór ronde 4 hoort aan de beurt te blijven: %v", due)
	}
}

// De regels zijn uitgesproken over de bestanden van het moment van de ronde.
// Wordt het bestand van een bewezen aflevering vervangen, dan is de waarde
// meteen geen bewijs meer, en komt de serie terug om haar opnieuw te bepalen.
func TestReplacedFileWithdrawsFactsAndBringsTheShowBack(t *testing.T) {
	f := newFactsFixture(t)
	e1 := f.episode(t, 1, 1)
	e2 := f.episode(t, 1, 2)
	f.match(t, "10")
	p := &factsProvider{shows: map[int]map[int][]SeasonEpisode{10: {1: twoEpisodes(101)}}}
	f.round(t, p)
	f.settle(t)
	f.want(t, "uitgangspunt", e1, 101, "2020-01-05")
	if f.showDue(t) {
		t.Fatal("zonder wijziging hoort de serie met rust gelaten te worden")
	}

	// Het bestand van aflevering 1 wordt een dubbele aflevering; het item blijft.
	f.rename(t, e1, "Moon News/Season 1/Moon News S01E01E02.mkv")
	f.want(t, "meteen na de vervanging, zonder ronde", e1, 0, "")
	f.want(t, "de aflevering ernaast", e2, 102, "2020-01-12")
	if !f.showDue(t) {
		t.Fatal("een vervangen bestand hoort de serie terug te brengen")
	}
	f.round(t, p)
	f.settle(t)
	f.want(t, "na de ronde over de dubbele aflevering", e1, 0, "")
	if f.showDue(t) {
		t.Fatal("na de ronde hoort de serie niet te blijven terugkomen")
	}

	// Terug naar een enkele aflevering, onder een andere naam (een betere kwaliteit).
	f.rename(t, e1, "Moon News/Season 1/Moon News S01E01 2160p.mkv")
	f.want(t, "na een nieuwe vervanging, vóór de ronde", e1, 0, "")
	if !f.showDue(t) {
		t.Fatal("ook een aflevering zonder bewijs hoort na een vervanging opnieuw bekeken te worden")
	}
	f.round(t, p)
	f.settle(t)
	f.want(t, "na de ronde over het enkele bestand", e1, 101, "2020-01-05")

	// Een extra versie met een dubbele naam bij aflevering 2.
	ver := id.New()
	f.exec(t, `INSERT INTO media_versions (id, item_id, grouping_key, container, duration_ms) VALUES ($1, $2, 'extra', 'mkv', 1000)`, ver, e2)
	f.exec(t, `INSERT INTO media_files (id, storage_location_id, relative_path, role, version_id, size_bytes, mtime_unix)
		VALUES ($1, $2, 'Moon News/Season 1/Moon News S01E02-E03.mkv', 'media', $3, 5, 1)`, id.New(), f.sl, ver)
	f.want(t, "meteen na een extra dubbele versie", e2, 0, "")
	f.round(t, p)
	f.want(t, "na de ronde met de extra dubbele versie", e2, 0, "")

	// De ronde vindt een gewijzigde aflevering zelf, zonder hulp van buiten.
	f.settle(t)
	f.rename(t, e1, "Moon News/Season 1/Moon News S01E01 720p.mkv")
	f.want(t, "na een vervanging, vóór de ronde", e1, 0, "")
	f.round(t, p)
	f.settle(t)
	f.want(t, "na een ronde die de serie zelf terugvond", e1, 101, "2020-01-05")

	// Een storing bij de provider maakt hier geen lus van: de serie wacht op de
	// geplande herhaling.
	f.rename(t, e1, "Moon News/Season 1/Moon News S01E01 1080p.mkv")
	f.exec(t, `UPDATE metadata_candidates SET next_attempt_at = now() + interval '1 hour' WHERE item_id = $1`, f.show)
	if f.showDue(t) {
		t.Fatal("een gewijzigd bestand hoort een geplande herhaling niet te passeren")
	}
}

// Een aflevering die haar nummer kwijtraakt wordt door geen ronde meer bekeken.
// Haar oude waarde gaat dan weg in plaats van de serie eindeloos terug te halen.
func TestStaleFactsOfAnUnlistedEpisodeAreClearedOnce(t *testing.T) {
	f := newFactsFixture(t)
	e1 := f.episode(t, 1, 1)
	e2 := f.episode(t, 1, 2)
	f.match(t, "10")
	p := &factsProvider{shows: map[int]map[int][]SeasonEpisode{10: {1: twoEpisodes(101)}}}
	f.round(t, p)
	f.settle(t)
	f.exec(t, `UPDATE media_items SET item_index = NULL WHERE id = $1`, e2)
	f.want(t, "aflevering zonder nummer", e2, 0, "")
	if !f.showDue(t) {
		t.Fatal("de verouderde waarde hoort de serie één keer terug te brengen")
	}
	f.round(t, p)
	f.settle(t)
	if raw := f.stored(t, e2); raw != nil {
		t.Fatalf("verouderde waarde bleef staan: %s", *raw)
	}
	if f.showDue(t) {
		t.Fatal("de serie blijft terugkomen voor een aflevering die niemand herschrijft")
	}
	f.want(t, "de aflevering die haar nummer hield", e1, 101, "2020-01-05")
}
