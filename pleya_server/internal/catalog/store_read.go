package catalog

import (
	"context"
	"errors"
	"fmt"
	"strings"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"

	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/mediafile"
)

// Page is een pagina items met de positie voor de volgende.
type Page struct {
	Items         []Item
	NextCursor    string
	TotalEstimate *int
}

// Query beschrijft één leesopdracht op de itemtabel.
type Query struct {
	LibraryID *id.ID
	// LibraryIDs beperkt tot deze bibliotheken (AC2, PS-9): nil betekent geen
	// beperking, een lege maar niet-nil slice levert altijd niets op. Los van
	// LibraryID, dat één exacte bibliotheek selecteert; de aanroeper zet nooit
	// allebei tegelijk.
	LibraryIDs []id.ID
	ParentID   *id.ID
	Kinds      []string
	Search     string
	Sort       Sort
	Cursor     *Cursor
	Limit      int
	// Filters zijn de filterparameters van de bibliotheeklijst (D1.1).
	Filters Filters
}

// scope is wat een cursor van deze query aan de lijst bindt: de bibliotheek.
func (q Query) scope() string {
	if q.LibraryID == nil {
		return ""
	}
	return q.LibraryID.String()
}

// conditions bouwt de WHERE-voorwaarden en parameters van een query, zonder
// sortering en cursor. Items en Count delen ze, zodat het getal bij een lijst
// precies de rijen telt die de lijst kan tonen.
func (q Query) conditions() ([]string, []any) {
	where := []string{ordinaryItemSQL("i")}
	args := []any{}

	add := func(clause string, value any) {
		args = append(args, value)
		where = append(where, fmt.Sprintf(clause, len(args)))
	}

	if q.LibraryID != nil {
		add("i.library_id = $%d", *q.LibraryID)
	}
	if q.LibraryIDs != nil {
		add("i.library_id = ANY($%d)", q.LibraryIDs)
	}
	if q.ParentID != nil {
		add("i.parent_id = $%d", *q.ParentID)
	}
	if len(q.Kinds) > 0 {
		add("i.kind = ANY($%d)", q.Kinds)
	}
	if term := strings.TrimSpace(q.Search); term != "" {
		// ILIKE met een wildcard aan beide kanten. Bij een paar duizend items is
		// een sequentiële scan sneller klaar dan de planner erover doet; een
		// trigram-index komt erbij wanneer een meting daarom vraagt.
		args = append(args, "%"+escapeLike(term)+"%")
		where = append(where, fmt.Sprintf("(i.title ILIKE $%d ESCAPE '\\' OR i.sort_title ILIKE $%d ESCAPE '\\')", len(args), len(args)))
	}

	if !q.Filters.Empty() {
		q.Filters.where(&where, func(v any) int {
			args = append(args, v)
			return len(args)
		})
	}
	return where, args
}

// Items levert een pagina items met hun versies, sporen en artwork.
//
// Vier queries per pagina en niet vier per item: de versies, de sporen, het
// artwork en de aantallen worden per pagina in één keer opgehaald. Op een NAS is
// het aantal rondgangen naar de database wat telt, niet het aantal rijen.
func (s *Store) Items(ctx context.Context, q Query) (Page, error) {
	limit := ClampLimit(q.Limit)

	where, args := q.conditions()

	key := q.Sort.keyExpression()
	if q.Sort.needsSubject() {
		args = append(args, q.Filters.Subject)
		key = q.Sort.subjectKey(len(args))
	}
	direction := "ASC"
	comparison := ">"
	if q.Sort.Descending() {
		direction, comparison = "DESC", "<"
	}

	if q.Cursor != nil {
		args = append(args, q.Cursor.Key)
		keyArg := len(args)
		cursorID, err := id.Parse(q.Cursor.ID)
		if err != nil {
			return Page{}, ErrCursorInvalid
		}
		if tie := q.Sort.tieExpression(); tie != "" {
			if q.Cursor.Tie == nil {
				return Page{}, ErrCursorInvalid
			}
			args = append(args, *q.Cursor.Tie)
			tieArg := len(args)
			args = append(args, cursorID)
			where = append(where, fmt.Sprintf("(%s, %s, i.id) %s ($%d%s, $%d::text, $%d::uuid)",
				key, tie, comparison, keyArg, q.Sort.castSuffix(), tieArg, len(args)))
		} else {
			args = append(args, cursorID)
			where = append(where, fmt.Sprintf("(%s, i.id) %s ($%d%s, $%d::uuid)",
				key, comparison, keyArg, q.Sort.castSuffix(), len(args)))
		}
	}

	args = append(args, limit+1)

	sql := fmt.Sprintf(`
		SELECT %s, %s::text
		FROM media_items i
		WHERE %s
		ORDER BY %s %s%s, i.id %s
		LIMIT $%d`,
		itemColumns, key, strings.Join(where, " AND "), key, direction, tieOrder(q.Sort, direction), direction, len(args))

	if q.Filters.AppliedExternalID != nil {
		// Selectie en publicatiebewijs moeten dezelfde toestand zien: anders
		// kan een lookup van A na een concurrente publicatie een Item B geven.
		tx, err := s.pool.BeginTx(ctx, pgx.TxOptions{IsoLevel: pgx.RepeatableRead, AccessMode: pgx.ReadOnly})
		if err != nil {
			return Page{}, fmt.Errorf("applied snapshot openen: %w", err)
		}
		defer tx.Rollback(ctx)
		return s.itemPageRead(ctx, tx, sql, args, q.Sort, limit, q.Cursor, q.Filters.CursorTag(q.Sort, q.scope()), true)
	}
	return s.itemPageRead(ctx, s.pool, sql, args, q.Sort, limit, q.Cursor, q.Filters.CursorTag(q.Sort, q.scope()), true)
}

// tieOrder is het ORDER BY-stuk voor de tweede sorteersleutel, met de komma
// ervoor, of leeg als de sortering er geen heeft.
func tieOrder(sort Sort, direction string) string {
	if tie := sort.tieExpression(); tie != "" {
		return ", " + tie + " " + direction
	}
	return ""
}

// itemColumns is de kolomlijst die scanItems verwacht, met i als alias voor
// media_items.
//
// Eén plek, want Items en de twee kijkstatushubs lezen dezelfde rijvorm uit drie
// verschillende queries. Een kolom die op één van de drie plekken verschuift is
// een scanfout die pas op een specifieke bibliotheek opvalt.
const itemColumns = `i.id, i.library_id, i.parent_id, i.kind, i.title,
		       coalesce(i.sort_title, i.title), i.year, i.item_index, i.added_at`

// itemPage voert een query uit die itemColumns plus een sorteersleutel levert,
// knipt de pagina op limit, zet de volgende cursor en hydrateert.
func (s *Store) itemPage(ctx context.Context, sql string, args []any, sort Sort, limit int, cursor *Cursor, filter string) (Page, error) {
	return s.itemPageRead(ctx, s.pool, sql, args, sort, limit, cursor, filter, false)
}

// itemReader is uitsluitend de Query die selectie en metadatahydratatie delen.
type itemReader interface {
	Query(context.Context, string, ...any) (pgx.Rows, error)
	QueryRow(context.Context, string, ...any) pgx.Row
}

func (s *Store) itemPageRead(ctx context.Context, reader itemReader, sql string, args []any, sort Sort, limit int, cursor *Cursor, filter string, ordinary bool) (Page, error) {
	rows, err := reader.Query(ctx, sql, args...)
	if err != nil {
		return Page{}, cursorOrWrap(cursor, err, "items lezen")
	}

	items, keys, err := scanItems(rows)
	if err != nil {
		return Page{}, cursorOrWrap(cursor, err, "items lezen")
	}

	page := Page{Items: items}
	if len(page.Items) > limit {
		last := page.Items[limit-1]
		next := Cursor{Sort: sort, Key: keys[limit-1], ID: last.ID.String(), Filter: filter}
		if sort.tieExpression() != "" {
			// Dezelfde uitdrukking als in itemColumns, dus de waarde staat al in het item.
			tie := last.SortTitle
			next.Tie = &tie
		}
		page.NextCursor = next.Encode()
		page.Items = page.Items[:limit]
	}

	if err := s.hydrateRead(ctx, reader, page.Items, ordinary); err != nil {
		return Page{}, err
	}
	return page, nil
}

// scanItems leest itemColumns plus de sorteersleutel en sluit rows zelf.
func scanItems(rows pgx.Rows) ([]Item, []string, error) {
	defer rows.Close()

	var items []Item
	keys := []string{}
	for rows.Next() {
		var it Item
		var sortKey string
		if err := rows.Scan(&it.ID, &it.LibraryID, &it.ParentID, &it.Kind, &it.Title,
			&it.SortTitle, &it.Year, &it.Index, &it.AddedAt, &sortKey); err != nil {
			return nil, nil, err
		}
		items = append(items, it)
		keys = append(keys, sortKey)
	}
	if err := rows.Err(); err != nil {
		return nil, nil, err
	}
	return items, keys, nil
}

// Item geeft één item, volledig gevuld.
func (s *Store) Item(ctx context.Context, itemID id.ID) (Item, error) {
	var it Item
	err := s.pool.QueryRow(ctx, `
		SELECT id, library_id, parent_id, kind, title, coalesce(sort_title, title),
		       year, item_index, added_at
		FROM media_items WHERE id = $1`, itemID).
		Scan(&it.ID, &it.LibraryID, &it.ParentID, &it.Kind, &it.Title, &it.SortTitle,
			&it.Year, &it.Index, &it.AddedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return it, ErrNotFound
	}
	if err != nil {
		return it, fmt.Errorf("item lezen: %w", err)
	}

	items := []Item{it}
	if err := s.hydrateRead(ctx, s.pool, items, false); err != nil {
		return it, err
	}
	return items[0], nil
}

// hydrate vult versies, sporen, artwork en de afgeleide aantallen aan.
func (s *Store) hydrate(ctx context.Context, items []Item) error {
	return s.hydrateRead(ctx, s.pool, items, false)
}

func (s *Store) hydrateRead(ctx context.Context, reader itemReader, items []Item, ordinary bool) error {
	if len(items) == 0 {
		return nil
	}

	ids := make([]id.ID, len(items))
	byID := make(map[id.ID]*Item, len(items))
	for i := range items {
		ids[i] = items[i].ID
		byID[items[i].ID] = &items[i]
	}

	if err := s.attachVersions(ctx, reader, ids, byID, ordinary); err != nil {
		return err
	}
	if err := s.attachMetadata(ctx, reader, ids, byID); err != nil {
		return err
	}
	return s.attachCounts(ctx, reader, byID)
}

func (s *Store) attachVersions(ctx context.Context, reader itemReader, ids []id.ID, byID map[id.ID]*Item, ordinary bool) error {
	filter := ""
	if ordinary {
		filter = " AND (" + ordinaryVersionSQL + ")"
	}
	rows, err := reader.Query(ctx, `
		SELECT v.id, v.item_id, v.container, v.duration_ms, coalesce(v.edition, ''), v.bitrate_bps,
		       (SELECT count(*) FROM media_files f
		         WHERE f.version_id = v.id AND f.role = 'media' AND f.missing_since IS NULL),
		       (SELECT coalesce(sum(f.size_bytes), 0)::bigint FROM media_files f
		         WHERE f.version_id = v.id AND f.role = 'media' AND f.missing_since IS NULL),
		       NOT (`+ordinaryVersionSQL+`)
		FROM media_versions v
		WHERE v.item_id = ANY($1)`+filter+`
		ORDER BY v.item_id, (`+ordinaryVersionSQL+`) DESC, v.created_at, v.id`, ids)
	if err != nil {
		return fmt.Errorf("versies lezen: %w", err)
	}

	// Eerst verzamelen, dan pas toewijzen. Een pointer in een slice die daarna
	// nog groeit wijst na de eerste hergroepering naar de oude achtergrond.
	grouped := map[id.ID][]Version{}
	for rows.Next() {
		var v Version
		var fileCount int64
		if err := rows.Scan(&v.ID, &v.ItemID, &v.Container, &v.DurationMs, &v.Edition,
			&v.BitrateBps, &fileCount, &v.SizeBytes, &v.AuxiliaryOnly); err != nil {
			rows.Close()
			return err
		}
		v.FileCount = int(fileCount)
		if v.FileCount < 1 {
			// Een versie zonder aanwezig bestand is niet te leveren. Hij blijft
			// in de database staan tot de opruiming, maar hij hoort niet op de
			// lijn: file_count heeft minimaal 1 als contract.
			continue
		}
		if byID[v.ItemID] == nil {
			continue
		}
		grouped[v.ItemID] = append(grouped[v.ItemID], v)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return err
	}

	versionIDs := []id.ID{}
	versionByID := map[id.ID]*Version{}
	for itemID, versions := range grouped {
		item := byID[itemID]
		item.Versions = versions
		for i := range item.Versions {
			v := &item.Versions[i]
			versionIDs = append(versionIDs, v.ID)
			versionByID[v.ID] = v

			d := v.DurationMs
			if item.DurationMs == nil || d > *item.DurationMs {
				item.DurationMs = &d
			}
		}
	}

	if len(versionIDs) == 0 {
		return nil
	}

	streamRows, err := reader.Query(ctx, `
		SELECT s.id, s.version_id, s.file_id, s.kind, s.stream_index, s.ordinal,
		       coalesce(s.codec, ''), coalesce(s.profile, ''), s.width, s.height,
		       s.bit_depth, s.frame_rate, s.channels, coalesce(s.channel_layout, ''),
		       coalesce(s.language, ''), coalesce(s.title, ''),
		       s.is_default, s.is_forced, s.is_hearing_impaired, s.is_external,
		       coalesce(s.subtitle_format, ''), coalesce(s.color_transfer, ''), s.dovi_profile
		FROM media_streams s
		JOIN media_files f ON f.id = s.file_id
		WHERE s.version_id = ANY($1) AND f.missing_since IS NULL
		ORDER BY s.version_id, s.kind, s.ordinal, s.id`, versionIDs)
	if err != nil {
		return fmt.Errorf("sporen lezen: %w", err)
	}
	defer streamRows.Close()

	for streamRows.Next() {
		var st Stream
		if err := streamRows.Scan(&st.ID, &st.VersionID, &st.FileID, &st.Kind, &st.Index,
			&st.Ordinal, &st.Codec, &st.Profile, &st.Width, &st.Height, &st.BitDepth,
			&st.FrameRate, &st.Channels, &st.ChannelLayout, &st.Language, &st.Title,
			&st.IsDefault, &st.IsForced, &st.IsHearingImpaired, &st.IsExternal,
			&st.SubtitleFormat, &st.ColorTransfer, &st.DoviProfile); err != nil {
			return err
		}
		if v := versionByID[st.VersionID]; v != nil {
			v.Streams = append(v.Streams, st)
		}
	}
	return streamRows.Err()
}

// attachCounts zet child_count en episode_count. Dezelfde telling op elke route,
// ook waar een lijst bonusmateriaal zelf wel toont: een serie telt hetzelfde in
// favorieten als in haar detail.
func (s *Store) attachCounts(ctx context.Context, reader itemReader, byID map[id.ID]*Item) error {
	parents := []id.ID{}
	for itemID, item := range byID {
		zero, zeroEpisodes := 0, 0
		switch item.Kind {
		case "show":
			item.EpisodeCount = &zeroEpisodes
		case "season":
		default:
			continue
		}
		item.ChildCount = &zero
		parents = append(parents, itemID)
	}
	seasons, err := seasonCounts(ctx, reader, parents, nil)
	if err != nil {
		return err
	}
	for _, c := range seasons {
		if season := byID[c.season]; season != nil {
			*season.ChildCount = c.episodes
		}
		if show := byID[c.show]; show != nil {
			*show.EpisodeCount += c.episodes
			if c.ordinary {
				*show.ChildCount++
			}
		}
	}
	return nil
}

// WatchedEpisodeCounts telt per serie hoeveel afleveringen subject gezien heeft,
// in één query voor de hele groep. Een serie zonder gekeken aflevering ontbreekt
// in het antwoord. De telling komt uit seasonCounts, net als episode_count: wat
// daar een aflevering is, is het hier ook. Het recht op de serie heeft de
// aanroeper al getoetst.
func (s *Store) WatchedEpisodeCounts(ctx context.Context, subject id.ID, shows []id.ID) (map[id.ID]int, error) {
	seasons, err := seasonCounts(ctx, s.pool, shows, &subject)
	if err != nil {
		return nil, err
	}
	out := map[id.ID]int{}
	for _, c := range seasons {
		if c.episodes > 0 {
			out[c.show] += c.episodes
		}
	}
	return out, nil
}

// seasonCount is één seizoen met zijn aantal afleveringen.
type seasonCount struct {
	season, show id.ID
	// ordinary is de regel van ordinaryItemSQL voor het seizoen zelf.
	ordinary bool
	episodes int
}

// seasonCounts is de enige telling achter child_count, episode_count en
// watched_episode_count. Een aflevering telt niet als er alleen bonusmateriaal
// is, één keer bij meer versies, en alleen in de bibliotheek van de serie.
// parents zijn series, seizoenen of allebei. Met een subject tellen alleen de
// afleveringen die deze gebruiker gezien heeft.
//
// Het bonusfilter leest de bestanden per aflevering van deze series. Met
// ordinaryItemSQL zou Postgres voor één serie de hele bibliotheek doorlopen.
// OFFSET 0 en de kijkstatus als losse opzoeking houden de volgorde vast (seizoen,
// aflevering, bestand), ook zonder tabelstatistieken.
func seasonCounts(ctx context.Context, reader itemReader, parents []id.ID, subject *id.ID) ([]seasonCount, error) {
	if len(parents) == 0 {
		return nil, nil
	}
	watched, args := "", []any{parents}
	if subject != nil {
		watched = "AND (SELECT w.watched FROM watch_states w WHERE w.item_id = episode.id AND w.subject = $2)"
		args = append(args, *subject)
	}
	rows, err := reader.Query(ctx, `
		SELECT season.id, season.parent_id, coalesce(bool_or(media.ordinary), true),
		       count(episode.id) FILTER (WHERE coalesce(media.ordinary, true))
		FROM media_items season
		JOIN media_items show ON show.id = season.parent_id AND show.kind = 'show'
		  AND show.library_id = season.library_id
		LEFT JOIN LATERAL (SELECT e.id, e.kind, e.library_id FROM media_items e
			WHERE e.parent_id = season.id OFFSET 0) episode
		  ON episode.kind = 'episode' AND episode.library_id = season.library_id `+watched+`
		LEFT JOIN LATERAL (`+episodeOrdinarySQL+`) media ON true
		WHERE season.kind = 'season' AND (season.id = ANY($1) OR season.parent_id = ANY($1))
		GROUP BY season.id`, args...)
	if err != nil {
		return nil, fmt.Errorf("afleveringen tellen: %w", err)
	}
	counts, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (seasonCount, error) {
		var c seasonCount
		err := row.Scan(&c.season, &c.show, &c.ordinary, &c.episodes)
		return c, err
	})
	if err != nil {
		return nil, fmt.Errorf("afleveringen tellen: %w", err)
	}
	return counts, nil
}

// Count telt de items die aan de voorwaarden van q voldoen (filters inbegrepen),
// zonder cursor en limiet: het totaal achter een gefilterde lijst.
func (s *Store) Count(ctx context.Context, q Query) (int, error) {
	where, args := q.conditions()
	var n int64
	err := s.pool.QueryRow(ctx, fmt.Sprintf(
		"SELECT count(*) FROM media_items i WHERE %s", strings.Join(where, " AND ")), args...).Scan(&n)
	if err != nil {
		return 0, fmt.Errorf("items tellen: %w", err)
	}
	return int(n), nil
}

// ItemCount telt de items van een bibliotheek zonder filters, als schatting voor de UI.
func (s *Store) ItemCount(ctx context.Context, libraryID *id.ID, kinds []string) (int, error) {
	var n int64
	err := s.pool.QueryRow(ctx, `
		SELECT count(*) FROM media_items i
		WHERE ($1::uuid IS NULL OR i.library_id = $1)
		  AND (cardinality($2::text[]) = 0 OR i.kind = ANY($2)) AND `+ordinaryItemSQL("i"), libraryID, kinds).Scan(&n)
	return int(n), err
}

// FileOnDisk beschrijft waar een bestand staat, voor de endpoints die bytes
// leveren.
type FileOnDisk struct {
	ID   id.ID
	Role FileRole

	// Source wijst het bestand aan binnen zijn root. Openen kan alleen daarmee
	// (package mediafile), nooit op een los pad.
	Source mediafile.Source

	// Generation loopt op zodra de scanner het bestand opnieuw heeft
	// vastgelegd. Het id blijft daarbij staan: een bestand dat in plaats wordt
	// vervangen houdt zijn media_files-rij. Een endpoint dat bytes levert heeft
	// dus allebei nodig om te zien of het nog om dezelfde inhoud gaat.
	Generation int64

	Format   string
	Language string

	// Kind is poster of backdrop, voor de ladder van artwork.
	Kind string
}

// ArtworkFile zoekt de afbeelding achter een artwork-id, met de bibliotheek
// waar hij toe hoort (AC2, PS-9): artwork hangt altijd aan een item
// (0002_catalog.sql), nooit rechtstreeks aan een versie.
func (s *Store) ArtworkFile(ctx context.Context, artworkID id.ID) (FileOnDisk, id.ID, error) {
	f := FileOnDisk{Source: mediafile.Source{Mounts: s.mounts}}
	var libraryID id.ID
	err := s.pool.QueryRow(ctx, `
		SELECT f.id, l.root_path, f.relative_path, f.generation, i.library_id,
		       coalesce(f.artwork_kind, 'poster')
		FROM media_files f
		JOIN storage_locations l ON l.id = f.storage_location_id
		JOIN media_items i ON i.id = f.item_id
		WHERE f.id = $1 AND f.role = 'artwork' AND f.missing_since IS NULL`, artworkID).
		Scan(&f.ID, &f.Source.Root, &f.Source.Rel, &f.Generation, &libraryID, &f.Kind)
	if errors.Is(err, pgx.ErrNoRows) {
		return f, id.Nil, ErrNotFound
	}
	f.Role = RoleArtwork
	return f, libraryID, err
}

// SubtitleFile zoekt het ondertitelbestand achter een spoor-id, met de versie
// en de bibliotheek waar hij toe hoort (AC2, PS-9).
//
// Alleen externe sporen: een ingebed spoor heeft geen eigen bestand en wordt
// tijdens het afspelen uit de container gehaald, wat PS-4 en verder is.
func (s *Store) SubtitleFile(ctx context.Context, streamID id.ID) (FileOnDisk, id.ID, id.ID, error) {
	f := FileOnDisk{Source: mediafile.Source{Mounts: s.mounts}}
	var versionID, libraryID id.ID
	err := s.pool.QueryRow(ctx, `
		SELECT st.file_id, l.root_path, fl.relative_path, fl.generation,
		       coalesce(st.subtitle_format, ''), coalesce(st.language, ''), st.version_id, i.library_id
		FROM media_streams st
		JOIN media_files fl ON fl.id = st.file_id
		JOIN storage_locations l ON l.id = fl.storage_location_id
		JOIN media_versions v ON v.id = st.version_id
		JOIN media_items i ON i.id = v.item_id
		WHERE st.id = $1 AND st.is_external AND fl.missing_since IS NULL`, streamID).
		Scan(&f.ID, &f.Source.Root, &f.Source.Rel, &f.Generation, &f.Format, &f.Language, &versionID, &libraryID)
	if errors.Is(err, pgx.ErrNoRows) {
		return f, id.Nil, id.Nil, ErrNotFound
	}
	f.Role = RoleSubtitle
	return f, versionID, libraryID, err
}

// EmbeddedSubtitleFile resolves only catalogued embedded subtitles, before extraction.
func (s *Store) EmbeddedSubtitleFile(ctx context.Context, streamID id.ID) (FileOnDisk, id.ID, id.ID, int, error) {
	f := FileOnDisk{Source: mediafile.Source{Mounts: s.mounts}}
	var versionID, libraryID id.ID
	var index int
	err := s.pool.QueryRow(ctx, `
  SELECT st.file_id, l.root_path, fl.relative_path, fl.generation,
         coalesce(st.subtitle_format, ''), coalesce(st.language, ''), st.version_id, i.library_id, st.stream_index
  FROM media_streams st
  JOIN media_files fl ON fl.id = st.file_id
  JOIN storage_locations l ON l.id = fl.storage_location_id
  JOIN media_versions v ON v.id = st.version_id
  JOIN media_items i ON i.id = v.item_id
  WHERE st.id = $1 AND st.kind = 'subtitle' AND NOT st.is_external
        AND st.stream_index IS NOT NULL AND fl.missing_since IS NULL`, streamID).
		Scan(&f.ID, &f.Source.Root, &f.Source.Rel, &f.Generation, &f.Format, &f.Language, &versionID, &libraryID, &index)
	if errors.Is(err, pgx.ErrNoRows) {
		err = ErrNotFound
	}
	f.Role = RoleMedia
	return f, versionID, libraryID, index, err
}

// ErrVersionMultifile betekent dat de versie uit meer dan één bestand bestaat.
//
// Een geldige toestand in het domeinmodel, en het protocol doet niet alsof het
// dat niet is: v1 begrenst alleen de levering. Aaneenschakelen is een latere
// fase, en tot dan is dit een eigen foutcode en niet een 404.
var ErrVersionMultifile = errors.New("versie bestaat uit meer dan een bestand")

// StreamFile zoekt het mediabestand achter een versie-id, met de bibliotheek
// waar de versie toe hoort (AC2, PS-9).
//
// Alleen `role = 'media'` en alleen deel nul: direct play accepteert in v1
// uitsluitend `file_count == 1`. Een versie met meer delen levert
// ErrVersionMultifile samen met haar bibliotheek, en een versie waarvan het bestand als verdwenen
// gemarkeerd staat levert ErrNotFound, want de catalogus kent hem wel maar er
// zijn geen bytes.
func (s *Store) StreamFile(ctx context.Context, versionID id.ID) (FileOnDisk, id.ID, error) {
	f := FileOnDisk{Source: mediafile.Source{Mounts: s.mounts}}
	var parts int

	err := s.pool.QueryRow(ctx, `
		SELECT count(*) FROM media_files
		WHERE version_id = $1 AND role = 'media' AND missing_since IS NULL`, versionID).Scan(&parts)
	if err != nil {
		return f, id.Nil, err
	}
	switch {
	case parts == 0:
		return f, id.Nil, ErrNotFound
	case parts > 1:
		// Met de bibliotheek erbij: de aanroeper toetst eerst het recht, en
		// zegt pas daarna dat de versie uit meer bestanden bestaat.
		libraryID, err := s.VersionLibrary(ctx, versionID)
		if err != nil {
			return f, id.Nil, err
		}
		return f, libraryID, ErrVersionMultifile
	}

	var libraryID id.ID
	err = s.pool.QueryRow(ctx, `
		SELECT f.id, l.root_path, f.relative_path, f.generation, i.library_id
		FROM media_files f
		JOIN storage_locations l ON l.id = f.storage_location_id
		JOIN media_versions v ON v.id = f.version_id
		JOIN media_items i ON i.id = v.item_id
		WHERE f.version_id = $1 AND f.role = 'media' AND f.missing_since IS NULL`, versionID).
		Scan(&f.ID, &f.Source.Root, &f.Source.Rel, &f.Generation, &libraryID)
	if errors.Is(err, pgx.ErrNoRows) {
		return f, id.Nil, ErrNotFound
	}
	f.Role = RoleMedia
	return f, libraryID, err
}

// VersionLibrary geeft de bibliotheek waar een versie toe hoort, voor
// autorisatie vóór een streamtoken of -sessie wordt uitgegeven (AC2, PS-9).
func (s *Store) VersionLibrary(ctx context.Context, versionID id.ID) (id.ID, error) {
	var libraryID id.ID
	err := s.pool.QueryRow(ctx, `
		SELECT i.library_id
		FROM media_versions v
		JOIN media_items i ON i.id = v.item_id
		WHERE v.id = $1`, versionID).Scan(&libraryID)
	if errors.Is(err, pgx.ErrNoRows) {
		return id.Nil, ErrNotFound
	}
	return libraryID, err
}

// escapeLike maakt de wildcards van de gebruiker onschadelijk. Zonder dit is een
// zoekterm met een procentteken een zoekopdracht over de hele bibliotheek.
func escapeLike(v string) string {
	r := strings.NewReplacer(`\`, `\\`, `%`, `\%`, `_`, `\_`)
	return r.Replace(v)
}

// FileOwner zegt bij welke versie en welk item een bestand hoort.
type FileOwner struct {
	VersionID id.ID
	ItemID    id.ID
	ParentID  *id.ID
	GrandID   *id.ID
}

// FileOwners geeft per mediabestand de versie, het item en de twee voorouders
// erboven.
//
// De voorouders zijn er voor artwork in een serie- of seizoensmap: een
// poster.jpg naast de seizoensmappen hoort bij de serie en niet bij een
// willekeurige aflevering eronder.
func (s *Store) FileOwners(ctx context.Context, fileIDs []id.ID) (map[id.ID]FileOwner, error) {
	out := map[id.ID]FileOwner{}
	if len(fileIDs) == 0 {
		return out, nil
	}

	rows, err := s.pool.Query(ctx, `
		SELECT f.id, v.id, i.id, i.parent_id, p.parent_id
		FROM media_files f
		JOIN media_versions v ON v.id = f.version_id
		JOIN media_items i ON i.id = v.item_id
		LEFT JOIN media_items p ON p.id = i.parent_id
		WHERE f.id = ANY($1) AND f.role = 'media'`, fileIDs)
	if err != nil {
		return nil, fmt.Errorf("eigenaars lezen: %w", err)
	}
	defer rows.Close()

	for rows.Next() {
		var fileID id.ID
		var o FileOwner
		if err := rows.Scan(&fileID, &o.VersionID, &o.ItemID, &o.ParentID, &o.GrandID); err != nil {
			return nil, err
		}
		out[fileID] = o
	}
	return out, rows.Err()
}

// cursorOrWrap vertaalt een typefout op de cursorwaarde naar ErrCursorInvalid.
//
// DecodeCursor toetst wat het toetsen kan, maar op added_at is de sleutel
// Postgres-tekst en geen formaat dat Go kan nalezen. Blijft er dan toch een
// onzinnige sleutel over, dan komt de fout pas uit de database, als 22P02
// (invalid_text_representation) of 22007 (invalid_datetime_format). Dat is een
// ongeldige cursor en dus een 400 met library.cursor_invalid; zonder deze
// vertaling valt hij in writeStoreError door naar de default en wordt het een
// 500 op invoer van de client.
func cursorOrWrap(cursor *Cursor, err error, what string) error {
	if cursor != nil {
		var pgErr *pgconn.PgError
		if errors.As(err, &pgErr) && (pgErr.Code == "22P02" || pgErr.Code == "22007") {
			return fmt.Errorf("%w: %s", ErrCursorInvalid, pgErr.Message)
		}
	}
	return fmt.Errorf("%s: %w", what, err)
}
