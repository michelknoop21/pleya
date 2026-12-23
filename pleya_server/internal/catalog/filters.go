package catalog

import (
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"slices"
	"strings"
)

// Filters zijn de filterparameters van GET /libraries/{id}/items (venster 3,
// D1.1). Elk veld is optioneel; een lege Filters is het oude gedrag.
//
// Binnen één parameter geldt OF (genre=Drama&genre=Komedie is Drama of Komedie),
// tussen parameters EN.
type Filters struct {
	// Genres, ContentRatings en AudioLanguages zijn al casefold: kleine letters.
	Genres         []string
	Years          []int
	YearFrom       *int
	YearTo         *int
	Watch          WatchFilter
	ContentRatings []string
	AudioLanguages []string
	Resolutions    []string

	// ExternalID zoekt de titel met dit providernummer (unified). Het geldt voor
	// films en series met een geslaagde match en heeft geen jaar of titel nodig.
	ExternalID *ExternalIDFilter
	// AppliedExternalID zoekt publicatiebewijs, los van een latere keuze/fout.
	AppliedExternalID *ExternalIDFilter

	// Related en PersonTMDB zijn geen parameters van de bibliotheeklijst maar
	// de selectie van twee eigen leesroutes: de verwante titels van één titel
	// (RelatedTo) en de films en series waar één persoon in de cast of crew
	// staat, op zijn persoonsnummer bij TMDB.
	Related    *RelatedFilter
	PersonTMDB *int

	// Subject is de identiteit waarvoor Watch en de sortering op laatst gekeken
	// gelden (watch_states.subject). Telt niet mee in de vingerafdruk: de cursor
	// hoort bij de filterset, de aanvrager is al door de autorisatie vastgelegd.
	Subject string
}

// ExternalIDFilter is één providernummer, zoals `tmdb:438631`.
type ExternalIDFilter struct {
	Provider string
	Value    int
}

// WatchFilter is de betekenis van de watch-parameter (specificatie 4.1).
type WatchFilter string

const (
	WatchUnwatched  WatchFilter = "unwatched"
	WatchInProgress WatchFilter = "in_progress"
	WatchWatched    WatchFilter = "watched"
)

// Resolutions die de server kent. Een client mag meer verwachten (de lijst is
// x-unknown-safe in het contract), de server kent deze vier.
var knownResolutions = []string{"sd", "hd", "fhd", "uhd"}

// IsKnownResolution zegt of de server dit label kent.
func IsKnownResolution(v string) bool { return slices.Contains(knownResolutions, v) }

// Empty zegt of er geen enkel filter staat.
func (f Filters) Empty() bool {
	return len(f.Genres) == 0 && len(f.Years) == 0 && f.YearFrom == nil && f.YearTo == nil &&
		f.Watch == "" && len(f.ContentRatings) == 0 && len(f.AudioLanguages) == 0 && len(f.Resolutions) == 0 &&
		f.ExternalID == nil && f.AppliedExternalID == nil && f.Related == nil && f.PersonTMDB == nil
}

// Fingerprint is een korte vingerafdruk van de filterset, voor in de cursor
// (D1.7): een cursor hoort bij precies één (sortering, filterset). Leeg bij een
// lege filterset, zodat cursors zonder filter hetzelfde blijven als voor D1.
func (f Filters) Fingerprint() string {
	if f.Empty() {
		return ""
	}
	norm := func(in []string) string {
		c := slices.Clone(in)
		slices.Sort(c)
		return strings.Join(c, "\x1f")
	}
	years := make([]string, 0, len(f.Years))
	for _, y := range f.Years {
		years = append(years, fmt.Sprint(y))
	}
	var from, to string
	if f.YearFrom != nil {
		from = fmt.Sprint(*f.YearFrom)
	}
	if f.YearTo != nil {
		to = fmt.Sprint(*f.YearTo)
	}
	parts := []string{
		norm(f.Genres), norm(years), from, to, string(f.Watch),
		norm(f.ContentRatings), norm(f.AudioLanguages), norm(f.Resolutions),
	}
	// Alleen een filterset mét external_id krijgt er een deel bij, zodat een
	// cursor van voor de upgrade geldig blijft.
	if f.ExternalID != nil {
		parts = append([]string{fmt.Sprintf("%s:%d", f.ExternalID.Provider, f.ExternalID.Value)}, parts...)
	}
	if f.AppliedExternalID != nil {
		parts = append([]string{fmt.Sprintf("applied:%s:%d", f.AppliedExternalID.Provider, f.AppliedExternalID.Value)}, parts...)
	}
	if f.Related != nil {
		parts = append([]string{"related:" + f.Related.ItemID.String()}, parts...)
	}
	if f.PersonTMDB != nil {
		parts = append([]string{fmt.Sprintf("person:tmdb:%d", *f.PersonTMDB)}, parts...)
	}
	sum := sha256.Sum256([]byte(strings.Join(parts, "\x1e")))
	return hex.EncodeToString(sum[:6])
}

// CursorTag is wat de cursor van een lijst als herkenning meedraagt: de
// vingerafdruk van de filterset, de bibliotheek (scope) en, wanneer de lijst van
// de aanvrager afhangt (sortering last_played_at of een kijkfilter), een korte
// hash van die aanvrager. Een cursor van een andere bibliotheek of identiteit is
// dan geen vervolg van deze lijst.
func (f Filters) CursorTag(sort Sort, scope string) string {
	tag := f.Fingerprint()
	if scope != "" {
		tag += "#" + scope
	}
	if !sort.needsSubject() && f.Watch == "" {
		return tag
	}
	sum := sha256.Sum256([]byte(f.Subject))
	return tag + "@" + hex.EncodeToString(sum[:4])
}

// resolutionClass is de SQL die een videospoor in een label deelt. Op breedte én
// hoogte: een 1920x804 film (letterbox) is fhd, en een 1280x544 is hd.
const resolutionClass = `CASE
	WHEN coalesce(st.width, 0) >= 3200 OR coalesce(st.height, 0) >= 2000 THEN 'uhd'
	WHEN coalesce(st.width, 0) >= 1800 OR coalesce(st.height, 0) >= 1000 THEN 'fhd'
	WHEN coalesce(st.width, 0) >= 1200 OR coalesce(st.height, 0) >= 700 THEN 'hd'
	ELSE 'sd' END`

// streamOwner is het item van de lijst waar een spoor bij hoort: de film zelf,
// of bij een aflevering de serie erboven. Met streamOwnerJoins (de versie en zijn
// item staan als v en vi, het seizoen als se) kan dit in een gewone join of in
// een onafhankelijke IN-subquery, zodat Postgres hem één keer uitrekent. Een
// gecorreleerde variant (spoor hoort bij i als het bij i of bij een aflevering
// onder i hangt) liep op de NAS uit tot een kwart miljoen herhalingen: 25 seconden
// voor één facet.
const (
	streamOwner      = `CASE WHEN vi.kind = 'episode' THEN se.parent_id ELSE vi.id END`
	streamOwnerJoins = `JOIN media_versions v ON v.id = st.version_id AND (` + ordinaryVersionSQL + `)
		JOIN media_items vi ON vi.id = v.item_id
		LEFT JOIN media_items se ON se.id = vi.parent_id AND vi.kind = 'episode'`
)

// streamOwnersWhere geeft de eigenaars (items van de lijst) van alle sporen die aan
// where voldoen.
func streamOwnersWhere(where string) string {
	return fmt.Sprintf("SELECT %s FROM media_streams st %s WHERE %s", streamOwner, streamOwnerJoins, where)
}

// watchPredicate geeft de SQL voor één kijkfilter, met subject als parameter
// $subjectArg. De betekenis staat in 4.1 van het contractvoorstel: unwatched
// bevat ook wat half bekeken is, in_progress is een deelverzameling daarvan.
func watchPredicate(w WatchFilter, subjectArg int) string {
	s := fmt.Sprintf("$%d", subjectArg)
	watchedRow := fmt.Sprintf("EXISTS (SELECT 1 FROM watch_states w WHERE w.subject = %s AND w.item_id = %%s AND w.watched)", s)
	touchedRow := fmt.Sprintf("EXISTS (SELECT 1 FROM watch_states w WHERE w.subject = %s AND w.item_id = %%s AND (w.watched OR w.position_ms > 0))", s)

	// Compute show owners once rather than rescan all episodes per outer show.
	// Non-null parents preserve EXISTS' two-valued behavior for metadata-only rows.
	ordinary := ordinaryItemSQL("e")
	episodeOwners := "SELECT se.parent_id FROM media_items se JOIN media_items e ON e.parent_id=se.id WHERE se.parent_id IS NOT NULL AND " + ordinary
	epExists := "i.id IN (" + episodeOwners + ")"
	epNotWatched := fmt.Sprintf("i.id IN (%s AND NOT %s)", episodeOwners, fmt.Sprintf(watchedRow, "e.id"))
	epTouched := fmt.Sprintf("i.id IN (%s AND %s)", episodeOwners, fmt.Sprintf(touchedRow, "e.id"))

	switch w {
	case WatchUnwatched:
		// Een serie is unwatched zolang ze niet helemaal gezien is, ook een serie
		// zonder afleveringen: zo tellen unwatched en watched op tot het totaal.
		return fmt.Sprintf("(CASE WHEN i.kind = 'show' THEN NOT (%s AND NOT %s) ELSE NOT %s END)", epExists, epNotWatched, fmt.Sprintf(watchedRow, "i.id"))
	case WatchInProgress:
		return fmt.Sprintf(`(CASE WHEN i.kind = 'show' THEN (%s AND %s)
		        ELSE (NOT %s AND EXISTS (SELECT 1 FROM watch_states w WHERE w.subject = %s AND w.item_id = i.id AND w.position_ms > 0)) END)`,
			epTouched, epNotWatched, fmt.Sprintf(watchedRow, "i.id"), s)
	case WatchWatched:
		return fmt.Sprintf("(CASE WHEN i.kind = 'show' THEN (%s AND NOT %s) ELSE %s END)", epExists, epNotWatched, fmt.Sprintf(watchedRow, "i.id"))
	}
	return "TRUE"
}

// where voegt de filters toe aan een WHERE-lijst. add plaatst een waarde als
// parameter en geeft zijn nummer terug.
func (f Filters) where(clauses *[]string, param func(any) int) {
	if len(f.Genres) > 0 {
		n := param(f.Genres)
		*clauses = append(*clauses, fmt.Sprintf("EXISTS (SELECT 1 FROM unnest(i.genres) g WHERE lower(g) = ANY($%d::text[]))", n))
	}
	if len(f.Years) > 0 {
		*clauses = append(*clauses, fmt.Sprintf("i.year = ANY($%d::integer[])", param(f.Years)))
	}
	if f.YearFrom != nil {
		*clauses = append(*clauses, fmt.Sprintf("i.year >= $%d", param(*f.YearFrom)))
	}
	if f.YearTo != nil {
		*clauses = append(*clauses, fmt.Sprintf("i.year <= $%d", param(*f.YearTo)))
	}
	if len(f.ContentRatings) > 0 {
		*clauses = append(*clauses, fmt.Sprintf("lower(i.content_rating) = ANY($%d::text[])", param(f.ContentRatings)))
	}
	if len(f.AudioLanguages) > 0 {
		*clauses = append(*clauses, fmt.Sprintf("i.id IN (%s)",
			streamOwnersWhere(fmt.Sprintf("st.kind = 'audio' AND st.language = ANY($%d::text[])", param(f.AudioLanguages)))))
	}
	if len(f.Resolutions) > 0 {
		*clauses = append(*clauses, fmt.Sprintf("i.id IN (%s)",
			streamOwnersWhere(fmt.Sprintf("st.kind = 'video' AND (%s) = ANY($%d::text[])", resolutionClass, param(f.Resolutions)))))
	}
	if f.ExternalID != nil {
		// Alleen een geslaagde match telt, en alleen op film en serie: dezelfde
		// regel als Item.external_ids op de draad.
		p, v := param(f.ExternalID.Provider), param(fmt.Sprint(f.ExternalID.Value))
		*clauses = append(*clauses, fmt.Sprintf(`i.kind IN ('movie', 'show') AND EXISTS (SELECT 1 FROM metadata_candidates mc
			WHERE mc.item_id = i.id AND mc.state = 'matched' AND mc.provider = $%d AND mc.external_id = $%d)`, p, v))
	}
	if f.AppliedExternalID != nil {
		p, v := param(f.AppliedExternalID.Provider), param(fmt.Sprint(f.AppliedExternalID.Value))
		*clauses = append(*clauses, fmt.Sprintf(`i.kind IN ('movie', 'show') AND EXISTS (SELECT 1 FROM metadata_candidates mc
            WHERE mc.item_id = i.id AND mc.applied_provider = $%d AND mc.applied_external_id = $%d)`, p, v))
	}
	if f.Related != nil {
		// Alleen een titel waarvan de eigen toegepaste match een van de
		// aanbevolen nummers is: gepubliceerd bewijs, geen titel die erop lijkt.
		self, numbers := param(f.Related.ItemID), param(f.Related.Numbers)
		*clauses = append(*clauses, fmt.Sprintf(`i.id <> $%d AND EXISTS (SELECT 1 FROM metadata_candidates mc
			WHERE mc.item_id = i.id AND mc.applied_provider = 'tmdb' AND mc.applied_external_id = ANY($%d::text[]))`, self, numbers))
	}
	if f.PersonTMDB != nil {
		// Het nummer staat alleen op een persoon die de TMDB-ronde zette; een
		// naam uit een .nfo of een handmatige lijst heeft er geen.
		*clauses = append(*clauses, fmt.Sprintf(`i.kind IN ('movie', 'show')
			AND i.people @> jsonb_build_array(jsonb_build_object('tmdb_id', $%d::integer))`, param(*f.PersonTMDB)))
	}
	if f.Watch != "" {
		*clauses = append(*clauses, watchPredicate(f.Watch, param(f.Subject)))
	}
}
