package api

import (
	"net/http"
	"regexp"
	"strconv"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
)

// De twee leesroutes van golf 2 (S28.6 en S28.8). Beide leveren gewone items,
// gesorteerd op titel, en beide beperken de lijst tot de bibliotheken die de
// aanvrager mag zien: een titel in een bibliotheek waar hij niet bij mag, komt
// niet voor, ook niet als aantal.

// handleRelatedItems geeft de titels uit de eigen catalogus die TMDB bij deze
// titel aanbeveelt. Bewijs is het toegepaste TMDB-nummer aan beide kanten; er
// wordt niet op titel, genre of persoon gezocht.
func (s *Server) handleRelatedItems(w http.ResponseWriter, r *http.Request) {
	itemID, ok := s.pathID(w, r, "item_id")
	if !ok {
		return
	}
	item, err := s.opts.Catalog.Item(r.Context(), itemID)
	if err != nil {
		s.writeStoreError(w, err)
		return
	}
	if !s.authorizeLibrary(w, r, item.LibraryID) {
		return
	}
	related, err := s.opts.Catalog.RelatedTo(r.Context(), itemID)
	if err != nil {
		s.writeStoreError(w, err)
		return
	}
	// Een TMDB-nummer is per soort: bij een film horen films, bij een serie series.
	s.writeFilteredTitles(w, r, []string{item.Kind}, catalog.Filters{Related: &related})
}

// personPattern is de vorm van het persoonsnummer in het pad: de provider en
// zijn nummer, zoals de filterparameter external_id dat voor een titel doet.
var personPattern = regexp.MustCompile(`^tmdb:([1-9][0-9]{0,9})$`)

// handlePersonItems geeft de films en series waar één persoon in de cast of
// crew staat. Een onbekend nummer is een lege lijst en geen 404: de route zegt
// niet of een persoon bestaat in een bibliotheek die de aanvrager niet ziet.
func (s *Server) handlePersonItems(w http.ResponseWriter, r *http.Request) {
	m := personPattern.FindStringSubmatch(r.PathValue("person"))
	if m == nil {
		writeError(w, s.log, CodeNotFound, "not found", nil)
		return
	}
	number, err := strconv.Atoi(m[1])
	if err != nil || number > 1<<31-1 {
		writeError(w, s.log, CodeNotFound, "not found", nil)
		return
	}
	s.writeFilteredTitles(w, r, []string{"movie", "show"}, catalog.Filters{PersonTMDB: &number})
}

func (s *Server) writeFilteredTitles(w http.ResponseWriter, r *http.Request, kinds []string, filters catalog.Filters) {
	allowed, ok := s.accessibleLibraryIDs(w, r)
	if !ok {
		return
	}
	cursor, err := catalog.DecodeCursorFor(r.URL.Query().Get("cursor"), catalog.SortTitle, filters.CursorTag(catalog.SortTitle, ""))
	if err != nil {
		writeError(w, s.log, CodeCursorInvalid, err.Error(), nil)
		return
	}
	limit, _ := queryInt(r, "limit")
	page, err := s.opts.Catalog.Items(r.Context(), catalog.Query{
		LibraryIDs: allowed,
		Kinds:      kinds,
		Sort:       catalog.SortTitle,
		Cursor:     cursor,
		Limit:      limit,
		Filters:    filters,
	})
	if err != nil {
		s.writeStoreError(w, err)
		return
	}
	writeJSON(w, http.StatusOK, s.hydratePage(r, mapPage(page, nil)))
}
