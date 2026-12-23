package catalog

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strconv"
	"time"

	"github.com/jackc/pgx/v5"

	"github.com/edde746/plezy/pleya_server/internal/id"
)

// Kandidaatstanden van metadata_candidates (0013).
const (
	CandidateMatched   = "matched"
	CandidateAmbiguous = "ambiguous"
	CandidateUnmatched = "unmatched"
	// CandidateFailed is een poging die technisch mislukte (0014). Komt terug na
	// next_attempt_at.
	CandidateFailed = "failed"
	// CandidateRejected is een titel waar een beheerder zei dat er geen
	// providerdata bij hoort (0016). Komt nooit vanzelf terug.
	CandidateRejected = "rejected"
)

// GenreCoverageThreshold is de dekking waarboven een bibliotheek genres toont
// (venster 3, B2): genres bij te weinig titels maken een genrefilter misleidend.
const GenreCoverageThreshold = 0.8

// MetadataTarget is een item waar een provider nog naar moet kijken.
type MetadataTarget struct {
	AddedAt time.Time
	ID      id.ID
	Kind    string
	Title   string
	Year    *int

	// MediaRoot en MediaPath wijzen naar één mediabestand van het item (bij een
	// serie: van een aflevering), voor het vinden van een .nfo ernaast. Leeg
	// zolang het item geen beschikbaar bestand heeft.
	MediaRoot string
	MediaPath string

	// ManualExternalID is de id die een beheerder koos (0016). Leeg als er geen
	// handmatige keuze is; dan gaat de ronde op de .nfo en daarna op zoeken.
	ManualExternalID string

	// AppliedExternalID is de al toegepaste providerid van een match. Een
	// herhaling gebruikt hem in plaats van opnieuw op titel te zoeken.
	AppliedExternalID string

	// CandidateUpdatedAt is de verwachte duurzame generatie van deze poging.
	// nil betekent dat er bij het lezen nog geen kandidaat bestond.
	CandidateUpdatedAt *time.Time

	// SidecarReadError is uitsluitend voorbereidingscontext van deze poging,
	// nooit opgeslagen of via de API verstuurd. Alleen het intrekken van een
	// bestaande eigen providerwaarde heeft dan geen bewezen actuele fallback.
	SidecarReadError error `json:"-"`
}

// Alternative is een mogelijke treffer die een beheerder kan kiezen.
type Alternative struct {
	ExternalID string `json:"external_id"`
	Title      string `json:"title"`
	Year       int    `json:"year,omitempty"`
}

// Person is een acteur, regisseur, schrijver of producent bij een item.
type Person struct {
	Name      string `json:"name"`
	Role      string `json:"role"`
	Character string `json:"character,omitempty"`
	// TMDBID is het persoonsnummer bij TMDB. Alleen de providerronde zet het;
	// een persoon uit een .nfo of een handmatige lijst heeft er geen.
	TMDBID int `json:"tmdb_id,omitempty"`
	// ProfileRef is de portretverwijzing van de provider. Bewaard, nooit op de
	// lijn: ophalen is één afbeeldingsaanvraag per persoon en is niet gebouwd.
	ProfileRef string `json:"profile_ref,omitempty"`
}

// ProviderFacts is wat de provider over een titel weet buiten de bewerkbare
// velden: publiekscijfer, tagline, originele titel, studio's, landen, de
// nummers bij andere catalogi en de titels die de provider erbij aanbeveelt.
//
// Ze staan in metadata_candidates.details, in dezelfde rij als het nummer
// waaronder ze zijn opgehaald, en gaan alleen de lijn op zolang dat nummer de
// toegepaste match is (providerFactsGuardSQL). Leeg is onbekend.
type ProviderFacts struct {
	// Rating is het publiekscijfer van 0 tot 10 met één decimaal, Votes het
	// aantal stemmen erachter. Beide of geen van beide.
	Rating        float64  `json:"rating,omitempty"`
	Votes         int      `json:"votes,omitempty"`
	Tagline       string   `json:"tagline,omitempty"`
	OriginalTitle string   `json:"original_title,omitempty"`
	Studios       []string `json:"studios,omitempty"`
	// Countries zijn ISO 3166-1 alpha-2-codes.
	Countries []string `json:"countries,omitempty"`
	IMDB      string   `json:"imdb,omitempty"`
	TVDB      int      `json:"tvdb,omitempty"`
	// Related zijn providernummers van dezelfde soort als de titel zelf.
	Related []int `json:"related,omitempty"`
}

// IsZero zegt of de provider niets van dit alles gaf.
func (f ProviderFacts) IsZero() bool {
	return f.Rating == 0 && f.Votes == 0 && f.Tagline == "" && f.OriginalTitle == "" &&
		len(f.Studios) == 0 && len(f.Countries) == 0 && f.IMDB == "" && f.TVDB == 0 && len(f.Related) == 0
}

// MetadataDetails is wat een provider over één titel weet, in onze eigen vorm.
type MetadataDetails struct {
	Summary       string   `json:"summary,omitempty"`
	Genres        []string `json:"genres,omitempty"`
	ContentRating string   `json:"content_rating,omitempty"`
	People        []Person `json:"people,omitempty"`
	// Alternatives zijn de beste zoektreffers bij een titel die niet vanzelf
	// matcht, zodat een beheerder kan kiezen in plaats van te raden.
	Alternatives []Alternative `json:"alternatives,omitempty"`
	PosterRef    string        `json:"poster_ref,omitempty"`
	BackdropRef  string        `json:"backdrop_ref,omitempty"`
	// LogoRef is het titellogo; Facts zie ProviderFacts.
	LogoRef string         `json:"logo_ref,omitempty"`
	Facts   *ProviderFacts `json:"facts,omitempty"`
	// FactsUnread zegt dat de provider cast, logo en Facts van dit antwoord niet
	// kon lezen. Leeg is dan onbekend en geen bewijs van afwezigheid: de
	// publicatie laat de geplaatste providercast en het logo staan, mits ze van
	// dezelfde toegepaste match zijn.
	FactsUnread bool `json:"-"`
	// Episodes zijn de afleveringen van een serie die met deze poging mee
	// gepubliceerd worden. Alleen publicatie, nooit opgeslagen in de kandidaat.
	Episodes []EpisodeMetadata `json:"-"`
}

// MetadataCandidate is de uitkomst van één providerpoging voor een item.
type MetadataCandidate struct {
	ItemID      id.ID
	Provider    string
	State       string
	ExternalID  string
	Details     *MetadataDetails
	NextAttempt *time.Time
	// Pass is het rondenummer waarmee dit resultaat is vastgelegd.
	Pass int
}

// MetadataDue geeft top-level items (films en series) die nog geen uitkomst
// hebben, of waarvan een eerdere poging (zonder treffer, mislukt, of een match
// waarvan een afbeelding ontbrak) opnieuw aan de beurt is, of een gematchte serie
// met een aflevering die na de laatste poging binnenkwam. 'ambiguous' staat hier
// bewust nooit in: die wacht op een mens.
//
// Eén kandidaatrij per item, ongeacht de provider: M2a kent er één. Een tweede
// provider vraagt een sleutel op (item_id, provider) in een eigen migratie.
//
// Zonder provider (SourceNFO) telt alleen sidecar_checked_at: die ronde heeft geen
// kandidaten. Eens per sidecarRecheck komt een item terug, zodat een bijgewerkte .nfo
// binnen een week doorkomt.
func (s *Store) MetadataDue(ctx context.Context, provider string, pass int, exclude []id.ID, limit int) ([]MetadataTarget, error) {
	return s.MetadataDueAfter(ctx, provider, pass, exclude, limit, nil)
}

type MetadataCursor struct {
	AddedAt time.Time
	ID      id.ID
}

func (s *Store) MetadataDueAfter(ctx context.Context, provider string, pass int, exclude []id.ID, limit int, after *MetadataCursor) ([]MetadataTarget, error) {
	var afterTime *time.Time
	afterID := id.Nil
	if after != nil {
		afterTime = &after.AddedAt
		afterID = after.ID
	}
	if exclude == nil {
		// Een NULL-array maakt van NOT (id = ANY(NULL)) een NULL en daarmee een lege pagina.
		exclude = []id.ID{}
	}
	rows, err := s.pool.Query(ctx, `
		SELECT i.id, i.kind, i.title, i.year,
		       coalesce(mp.root_path, sp.root_path, ''),
		       coalesce(mp.relative_path, sp.relative_path, ''),
		       CASE WHEN c.manual THEN coalesce(c.external_id, '') ELSE '' END,
		       CASE WHEN c.state = 'matched' AND c.applied_provider = $1 THEN coalesce(c.applied_external_id, '') ELSE '' END,
		       c.updated_at, i.added_at
		FROM media_items i
		LEFT JOIN metadata_candidates c ON c.item_id = i.id
		LEFT JOIN LATERAL (
		    SELECT sl.root_path, f.relative_path
		    FROM media_versions v
		    JOIN media_files f ON f.version_id = v.id AND f.role = 'media' AND f.missing_since IS NULL
		    JOIN storage_locations sl ON sl.id = f.storage_location_id
		    WHERE v.item_id = i.id AND i.kind IN ('movie', 'episode')
		    ORDER BY f.relative_path LIMIT 1) mp ON true
		LEFT JOIN LATERAL (
		    SELECT sl.root_path, f.relative_path
		    FROM media_items s
		    JOIN media_items e ON e.parent_id = s.id
		    JOIN media_versions v ON v.item_id = e.id
		    JOIN media_files f ON f.version_id = v.id AND f.role = 'media' AND f.missing_since IS NULL
		    JOIN storage_locations sl ON sl.id = f.storage_location_id
		    WHERE (s.parent_id = i.id AND i.kind = 'show') OR (s.id = i.id AND i.kind = 'season')
		    ORDER BY f.relative_path LIMIT 1) sp ON true
		WHERE (i.kind IN ('movie', 'show') OR (i.kind IN ('season', 'episode') AND coalesce(mp.relative_path, sp.relative_path, '') <> ''))
		  AND CASE WHEN $1 = 'nfo' OR i.kind IN ('season', 'episode')
		      THEN i.sidecar_checked_at IS NULL OR i.sidecar_checked_at <= now() - $5::interval
		      ELSE c.item_id IS NULL
		           OR (c.state <> 'rejected'
		               AND c.state <> 'ambiguous'
		               AND (c.next_attempt_at IS NULL OR c.next_attempt_at <= now())
		               AND ((c.pass < $4 AND (i.kind = 'show' OR c.pass < $8))
		                    OR (c.state = 'matched' AND c.application_state = 'unknown'
		                        AND c.applied_provider IS NULL)
		                    OR (c.state IN ('unmatched', 'failed', 'matched')
		                        AND c.next_attempt_at IS NOT NULL AND c.next_attempt_at <= now())))
		           -- Een nieuwe aflevering bij een gematchte serie wacht niet op de
		           -- geplande herhaling: haar still en titel komen met de volgende ronde.
		           OR (c.state = 'matched' AND i.kind = 'show' AND EXISTS (
		               SELECT 1 FROM media_items se JOIN media_items e ON e.parent_id = se.id
		               WHERE se.parent_id = i.id AND e.kind = 'episode' AND e.added_at > c.last_attempt_at))
		      END
		  AND NOT (i.id = ANY($3))
		  AND ($6::timestamptz IS NULL OR (i.added_at,i.id)>($6,$7::uuid))
		ORDER BY i.added_at, i.id
		LIMIT $2`, provider, limit, exclude, pass, sidecarRecheck, afterTime, afterID, metadataPassAllKinds)
	if err != nil {
		return nil, fmt.Errorf("metadata-werk lezen: %w", err)
	}
	defer rows.Close()

	var out []MetadataTarget
	for rows.Next() {
		var t MetadataTarget
		if err := rows.Scan(&t.ID, &t.Kind, &t.Title, &t.Year, &t.MediaRoot, &t.MediaPath, &t.ManualExternalID, &t.AppliedExternalID, &t.CandidateUpdatedAt, &t.AddedAt); err != nil {
			return nil, err
		}
		out = append(out, t)
	}
	return out, rows.Err()
}

// metadataPassAllKinds is de laatste ronde die films en series allebei opnieuw aan
// de beurt zette: 6, de providergegevens van golf 2 (ProviderFacts, cast met
// persoonsnummers, titellogo). Een hogere ronde die alleen iets voor series
// brengt (zoals 5 dat deed: nummer en uitzenddatum per aflevering) loopt een film
// die al op deze ronde staat niet na: dat scheelt één provideraanvraag per film
// in de bibliotheek. Wie een ronde toevoegt die ook films raakt, zet deze waarde
// gelijk aan die ronde.
const metadataPassAllKinds = 6

// sidecarRecheck is hoe lang een item zonder provider met rust gelaten wordt.
const sidecarRecheck = 7 * 24 * time.Hour

// MarkSidecarChecked legt vast dat een ronde zonder provider dit item naliep.
func (s *Store) MarkSidecarChecked(ctx context.Context, itemID id.ID) error {
	if _, err := s.pool.Exec(ctx, `UPDATE media_items SET sidecar_checked_at = now() WHERE id = $1`, itemID); err != nil {
		return fmt.Errorf("sidecarronde vastleggen: %w", err)
	}
	return nil
}

// SaveCandidate legt de uitkomst van een poging vast. Het canonieke record blijft
// hier onaangeroerd: dat gaat via ApplyMetadata.
func (s *Store) SaveCandidate(ctx context.Context, c MetadataCandidate) error {
	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return err
	}
	defer func() { _ = tx.Rollback(ctx) }()
	if err := lockMetadataItem(ctx, tx, c.ItemID); err != nil {
		return err
	}
	if err := saveCandidate(ctx, tx, c); err != nil {
		return err
	}
	return tx.Commit(ctx)
}

func saveCandidate(ctx context.Context, tx pgx.Tx, c MetadataCandidate) error {
	var details any
	if c.Details != nil {
		raw, err := json.Marshal(c.Details.limited())
		if err != nil {
			return err
		}
		details = raw
	}
	var ext any
	if c.ExternalID != "" {
		ext = c.ExternalID
	}
	_, err := tx.Exec(ctx, `
		INSERT INTO metadata_candidates
		    (item_id, provider, state, external_id, details, attempts, next_attempt_at, pass)
		VALUES ($1, $2, $3, $4, $5, 1, $6, $7)
		ON CONFLICT (item_id) DO UPDATE SET
		    provider = EXCLUDED.provider,
		    state = EXCLUDED.state,
		    external_id = EXCLUDED.external_id,
		    details = EXCLUDED.details,
		    attempts = metadata_candidates.attempts + 1,
		    last_attempt_at = now(),
		    next_attempt_at = EXCLUDED.next_attempt_at,
		    pass = EXCLUDED.pass,
		    updated_at = GREATEST(metadata_candidates.updated_at + interval '1 microsecond', clock_timestamp())`,
		c.ItemID, c.Provider, c.State, ext, details, c.NextAttempt, max(c.Pass, 1))
	if err != nil {
		return fmt.Errorf("kandidaat opslaan: %w", err)
	}
	return nil
}

// ApplyMetadata zet providerwaarden op het item, per veld en alleen waar niemand
// met voorrang het veld al heeft gezet. Een veld dat een eerdere providerronde
// zette wordt wel ververst; een veld met een andere bron blijft staan. Een waarde die
// er al staat raakt de rij niet: updated_at is wat clients op verversen zetten.
func (s *Store) ApplyMetadata(ctx context.Context, itemID id.ID, provider string, d MetadataDetails) error {
	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return err
	}
	defer func() { _ = tx.Rollback(ctx) }()

	if err := applyMetadata(ctx, tx, itemID, provider, d); err != nil {
		return err
	}
	return tx.Commit(ctx)
}

func applyMetadata(ctx context.Context, tx pgx.Tx, itemID id.ID, provider string, d MetadataDetails) error {
	d = d.limited()
	var sources map[string]string
	var raw []byte
	if err := tx.QueryRow(ctx, `SELECT metadata_sources FROM media_items WHERE id = $1 FOR UPDATE`, itemID).Scan(&raw); err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return ErrNotFound
		}
		return err
	}
	if err := json.Unmarshal(raw, &sources); err != nil || sources == nil {
		sources = map[string]string{}
	}

	if err := rememberMetadataLayer(ctx, tx, itemID, provider, d); err != nil {
		return err
	}

	// Een veld is schrijfbaar als niemand het zette, of als de nieuwe bron minstens
	// even zwaar weegt als de huidige. Rang: handmatig, dan een provider in de
	// servertaal, dan een sidecar (DEC-153); voor cast en makers gaat de sidecar
	// vóór de provider (fieldRank).
	free := func(field string) bool {
		src, set := sources[field]
		return !set || fieldRank(field, provider) >= fieldRank(field, src)
	}

	if d.Summary != "" && free("summary") {
		if _, err := tx.Exec(ctx, `UPDATE media_items SET summary = $2, updated_at = GREATEST(updated_at + interval '1 microsecond', clock_timestamp()) WHERE id = $1 AND summary IS DISTINCT FROM $2`, itemID, d.Summary); err != nil {
			return err
		}
		sources["summary"] = provider
	}
	if len(d.Genres) > 0 && free("genres") {
		if _, err := tx.Exec(ctx, `UPDATE media_items SET genres = $2, updated_at = GREATEST(updated_at + interval '1 microsecond', clock_timestamp()) WHERE id = $1 AND genres IS DISTINCT FROM $2`, itemID, d.Genres); err != nil {
			return err
		}
		sources["genres"] = provider
	}
	if d.ContentRating != "" && free("content_rating") {
		if _, err := tx.Exec(ctx, `UPDATE media_items SET content_rating = $2, updated_at = GREATEST(updated_at + interval '1 microsecond', clock_timestamp()) WHERE id = $1 AND content_rating IS DISTINCT FROM $2`, itemID, d.ContentRating); err != nil {
			return err
		}
		sources["content_rating"] = provider
	}

	if len(d.People) > 0 && free("people") {
		raw, err := json.Marshal(d.People)
		if err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE media_items SET people = $2, updated_at = GREATEST(updated_at + interval '1 microsecond', clock_timestamp()) WHERE id = $1 AND people IS DISTINCT FROM $2`, itemID, raw); err != nil {
			return err
		}
		sources["people"] = provider
	}

	out, err := json.Marshal(sources)
	if err != nil {
		return err
	}
	if _, err := tx.Exec(ctx, `UPDATE media_items SET metadata_sources = $2 WHERE id = $1 AND metadata_sources IS DISTINCT FROM $2`, itemID, out); err != nil {
		return err
	}
	return nil
}

// SourceNFO en SourceManual zijn de bronnen naast een provider.
const (
	SourceNFO    = "nfo"
	SourceManual = "manual"
	SourceNone   = "none"
)

// sourceRank is de voorrang van een bron: hoger wint. Een onbekende bron (een
// tweede provider) staat tussen de .nfo en de eerste provider.
func sourceRank(src string) int {
	switch src {
	case SourceNone:
		return 0
	case SourceManual:
		return 100
	case SourceNFO:
		return 10
	default:
		return 20
	}
}

// fieldRank is sourceRank per veld. Eén uitzondering: cast en makers komen uit
// de .nfo waar een .nfo ze levert (DEC-153 punt 3), dus voor people gaat de
// sidecar vóór de provider. De provider vult people alleen als geen .nfo dat deed.
func fieldRank(field, src string) int {
	if field == "people" && src == SourceNFO {
		return 30
	}
	return sourceRank(src)
}

// attachMetadata leest beschrijving, artwork en identiteitsbewijs in één
// SQL-snapshot. Een publicatie tussen losse reads mag nooit A-velden met B-id
// vormen. De lokale afbeelding wint per rol; binnen de lokale bestanden gaat
// een expliciete poster.jpg voor (localArtworkRankSQL), daarna de stabiele padvolgorde.
func (s *Store) attachMetadata(ctx context.Context, reader itemReader, ids []id.ID, byID map[id.ID]*Item) error {
	rows, err := reader.Query(ctx, `
        SELECT i.id, i.summary, i.content_rating, i.genres, i.people,
               art.poster, art.backdrop, c.state, c.provider, c.external_id,
               c.applied_provider, c.applied_external_id,
               CASE WHEN `+episodeFactsGuardSQL("i", "ps", "pc")+` THEN i.provider_episode END,
               art.logo, CASE WHEN `+providerFactsGuardSQL("c")+` THEN c.details->'facts' END
        FROM media_items i
        LEFT JOIN metadata_candidates c ON c.item_id=i.id AND i.kind IN ('movie','show')
        LEFT JOIN media_items ps ON ps.id=i.parent_id AND i.kind='episode' AND i.provider_episode IS NOT NULL
        LEFT JOIN metadata_candidates pc ON pc.item_id=ps.parent_id
        LEFT JOIN LATERAL (
            SELECT (array_agg(a.id ORDER BY a.priority,a.name_rank,a.path,a.provider,a.id)
                        FILTER (WHERE a.kind='poster'))[1] AS poster,
                   (array_agg(a.id ORDER BY a.priority,a.name_rank,a.path,a.provider,a.id)
                        FILTER (WHERE a.kind='backdrop'))[1] AS backdrop,
                   (array_agg(a.id ORDER BY a.priority,a.name_rank,a.path,a.provider,a.id)
                        FILTER (WHERE a.kind='logo'))[1] AS logo
            FROM (
                SELECT pin.id,pin.kind,-1 AS priority,0 AS name_rank,''::text AS path,''::text AS provider
                FROM artwork_pins pin WHERE pin.item_id=i.id
                UNION ALL
                SELECT f.id,f.artwork_kind AS kind,0 AS priority,`+localArtworkRankSQL("f")+` AS name_rank,f.relative_path AS path,''::text AS provider
                FROM media_files f WHERE f.item_id=i.id AND f.role='artwork' AND f.missing_since IS NULL
                UNION ALL
                SELECT p.id,p.kind,1,0,''::text,p.provider FROM provider_artwork p WHERE p.item_id=i.id
            ) a
        ) art ON true
        WHERE i.id=ANY($1)`, ids)
	if err != nil {
		return fmt.Errorf("metadata lezen: %w", err)
	}
	defer rows.Close()
	for rows.Next() {
		var itemID id.ID
		var summary, rating, state, provider, external, appliedProvider, applied *string
		var poster, backdrop, logo *id.ID
		var genres []string
		var rawPeople, rawEpisode, rawFacts []byte
		if err := rows.Scan(&itemID, &summary, &rating, &genres, &rawPeople, &poster, &backdrop,
			&state, &provider, &external, &appliedProvider, &applied, &rawEpisode, &logo, &rawFacts); err != nil {
			return err
		}
		if it := byID[itemID]; it != nil {
			it.Summary, it.ContentRating, it.Genres = summary, rating, genres
			it.PosterID, it.BackdropID, it.LogoID = poster, backdrop, logo
			it.People = nil
			if len(rawPeople) > 0 {
				_ = json.Unmarshal(rawPeople, &it.People)
			}
			it.ExternalIDs = ExternalIDs{}
			it.AppliedExternalIDs = ExternalIDs{}
			if state != nil && *state == CandidateMatched {
				it.ExternalIDs = metadataExternalIDs(provider, external)
			}
			if applied != nil && canonicalMetadataID(*applied) {
				it.AppliedExternalIDs = metadataExternalIDs(appliedProvider, applied)
			}
			// De nummers bij andere catalogi horen bij dezelfde toegepaste match
			// als het TMDB-nummer en staan er daarom alleen naast, nooit los.
			if it.Facts = providerFactsWire(rawFacts); it.Facts != nil && !it.AppliedExternalIDs.IsZero() {
				it.AppliedExternalIDs.IMDB, it.AppliedExternalIDs.TVDB = it.Facts.externalIDs()
				if !it.ExternalIDs.IsZero() {
					it.ExternalIDs.IMDB, it.ExternalIDs.TVDB = it.Facts.externalIDs()
				}
			}
			it.EpisodeExternalIDs, it.AirDate = episodeFactsWire(rawEpisode)
			it.EpisodeFactsBasis = ""
			if !it.EpisodeExternalIDs.IsZero() || it.AirDate != nil {
				it.EpisodeFactsBasis = EpisodeBasisPosition
			}
		}
	}
	if err := rows.Err(); err != nil {
		return err
	}
	rows.Close()
	// De bestaande genrepoort blijft buiten de gesloten snapshotrijen: hij
	// bepaalt alleen zichtbaarheid, nooit een andere metadata-identiteit.
	for _, it := range byID {
		if len(it.Genres) > 0 && !s.genresVisibleRead(ctx, reader, it.LibraryID) {
			it.Genres = nil
		}
	}
	return nil
}

// ProviderTMDB is de naam waaronder metadata_candidates een TMDB-match bewaart.
const ProviderTMDB = "tmdb"

func metadataExternalIDs(provider, raw *string) ExternalIDs {
	if provider == nil || *provider != ProviderTMDB || raw == nil {
		return ExternalIDs{}
	}
	n, err := strconv.Atoi(*raw)
	if err != nil || n <= 0 {
		return ExternalIDs{}
	}
	return ExternalIDs{TMDB: &n}
}
