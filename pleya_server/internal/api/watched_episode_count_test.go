package api_test

import (
	"context"
	"fmt"
	"net/http"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/api"
	"github.com/edde746/plezy/pleya_server/internal/id"
)

// watched_episode_count op een serie (S8.5). De server gaf altijd nul, omdat de
// catalogus het veld vulde en die de aanvrager niet kent. Hier staat de
// serverkant van het contract: eigen telling per gebruiker, op elke plek waar
// een serie op de lijn komt.

// showCount leest de telling van de serie uit een antwoord met een pagina items.
func (e *env) showCount(path, show string, opts ...func(*http.Request)) *int {
	e.t.Helper()
	rec := e.do(http.MethodGet, path, nil, opts...)
	if rec.Code != http.StatusOK {
		e.t.Fatalf("GET %s gaf %d: %s", path, rec.Code, rec.Body.String())
	}
	var page api.ItemPage
	e.decodeInto(rec, &page)
	for _, it := range page.Items {
		if it.ID == show {
			return it.WatchedEpisodeCount
		}
	}
	e.t.Fatalf("GET %s bevat de serie niet", path)
	return nil
}

func (e *env) wantShowDetail(show string, watched, episodes int, opts ...func(*http.Request)) {
	e.t.Helper()
	rec := e.do(http.MethodGet, "/pleya/v1/items/"+show, nil, opts...)
	if rec.Code != http.StatusOK {
		e.t.Fatalf("serie lezen gaf %d: %s", rec.Code, rec.Body.String())
	}
	var it api.Item
	e.decodeInto(rec, &it)
	if it.WatchedEpisodeCount == nil || *it.WatchedEpisodeCount != watched {
		e.t.Fatalf("watched_episode_count is %s, wil %d", fmtCount(it.WatchedEpisodeCount), watched)
	}
	if it.EpisodeCount == nil || *it.EpisodeCount != episodes {
		e.t.Fatalf("episode_count is %s, wil %d", fmtCount(it.EpisodeCount), episodes)
	}
}

func fmtCount(v *int) string {
	if v == nil {
		return "null"
	}
	return fmt.Sprint(*v)
}

func (e *env) episodeID(season, index int) id.ID {
	e.t.Helper()
	return e.itemID(e.t, `SELECT e.id FROM media_items e JOIN media_items s ON s.id = e.parent_id
		WHERE e.kind = 'episode' AND s.item_index = $1 AND e.item_index = $2`, season, index)
}

func (e *env) mark(item, action string) {
	e.t.Helper()
	e.report(event(item, "telling", map[string]any{"explicit_action": action}), http.StatusOK)
}

func TestWatchedEpisodeCountFollowsTheWatchStateOnEveryRoute(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	show := e.itemID(t, `SELECT id FROM media_items WHERE kind = 'show'`).String()
	first, second := e.episodeID(1, 9).String(), e.episodeID(1, 10).String()

	// Zonder kijkstatus is nul het antwoord, geen null.
	e.wantShowDetail(show, 0, 3)

	// Een begonnen aflevering is niet gekeken.
	e.report(event(second, "telling", map[string]any{
		"explicit_action": "playback_started", "cause": "user_started", "position_ms": 100,
	}), http.StatusOK)
	e.wantShowDetail(show, 0, 3)

	e.mark(first, "mark_watched")
	e.wantShowDetail(show, 1, 3)

	if rec := e.do(http.MethodPut, "/pleya/v1/favorites/"+show, nil); rec.Code != http.StatusNoContent {
		t.Fatalf("favoriet zetten gaf %d", rec.Code)
	}
	if rec := e.do(http.MethodPut, "/pleya/v1/ratings/"+show, map[string]any{"rating": 8}); rec.Code >= 300 {
		t.Fatalf("waarderen gaf %d: %s", rec.Code, rec.Body.String())
	}
	collection := e.createCollection(map[string]any{"title": "Series"})
	e.putItems(collectionsPath+"/"+collection.ID, http.StatusNoContent, nil, show)

	for _, path := range []string{
		"/pleya/v1/libraries/" + e.libraryID("shows") + "/items",
		"/pleya/v1/search?q=Mother",
		"/pleya/v1/favorites",
		"/pleya/v1/ratings",
		collectionsPath + "/" + collection.ID + "/items",
	} {
		if got := e.showCount(path, show); got == nil || *got != 1 {
			t.Errorf("GET %s: watched_episode_count is %s, wil 1", path, fmtCount(got))
		}
	}

	// Alleen een serie draagt het veld (specificatie 9.4); een seizoen, een
	// aflevering en dus ook elk hubitem houden null.
	for _, path := range []string{
		"/pleya/v1/items/" + show + "/children",
		"/pleya/v1/hubs/recently_added",
		"/pleya/v1/hubs/next_up",
		"/pleya/v1/hubs/continue_watching",
	} {
		var page api.ItemPage
		e.getJSON(path, "", http.StatusOK, &page)
		if len(page.Items) == 0 {
			t.Fatalf("GET %s is leeg", path)
		}
		for _, it := range page.Items {
			if it.WatchedEpisodeCount != nil {
				t.Errorf("GET %s: %s draagt watched_episode_count %d", path, it.Kind, *it.WatchedEpisodeCount)
			}
		}
	}

	// De hele serie, en weer terug.
	e.markTree(id.MustParse(show), "mark_watched", http.StatusOK)
	e.wantShowDetail(show, 3, 3)
	e.mark(first, "mark_unwatched")
	e.wantShowDetail(show, 2, 3)
}

func TestWatchedEpisodeCountIsPerUserAndStopsAtTheLibraryPermission(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	show := e.itemID(t, `SELECT id FROM media_items WHERE kind = 'show'`).String()
	series := id.MustParse(e.libraryID("shows"))

	member := e.createUser("member", "meekijker")
	e.grantLibrary(member, series, "view")
	asMember := asUser(e.tokenFor(member))

	e.mark(e.episodeID(1, 9).String(), "mark_watched")
	e.mark(e.episodeID(1, 10).String(), "mark_watched")
	e.markTree(e.episodeID(2, 1), "mark_watched", http.StatusOK, asMember)

	e.wantShowDetail(show, 2, 3)
	e.wantShowDetail(show, 1, 3, asMember)
	if got := e.showCount("/pleya/v1/search?q=Mother", show, asMember); got == nil || *got != 1 {
		t.Fatalf("zoeken als lid: %s, wil 1", fmtCount(got))
	}

	// Zonder recht is er geen serie en dus geen telling, ook niet via een favoriet.
	if rec := e.do(http.MethodPut, "/pleya/v1/favorites/"+show, nil, asMember); rec.Code != http.StatusNoContent {
		t.Fatalf("favoriet zetten gaf %d", rec.Code)
	}
	e.revokeLibrary(member, series)
	if rec := e.do(http.MethodGet, "/pleya/v1/items/"+show, nil, asMember); rec.Code != http.StatusNotFound {
		t.Fatalf("serie zonder recht gaf %d", rec.Code)
	}
	for _, path := range []string{"/pleya/v1/favorites", "/pleya/v1/search?q=Mother"} {
		rec := e.do(http.MethodGet, path, nil, asMember)
		var page api.ItemPage
		e.decodeInto(rec, &page)
		if rec.Code != http.StatusOK || len(page.Items) != 0 {
			t.Fatalf("GET %s zonder recht: %d met %d items", path, rec.Code, len(page.Items))
		}
	}
}

// TestWatchedEpisodeCountCountsWhatEpisodeCountCounts: nooit meer gekeken dan er
// afleveringen zijn. Een tweede versie telt niet dubbel, en wat episode_count
// of het bibliotheekrecht buiten laat telt ook als gekeken niet mee.
func TestWatchedEpisodeCountCountsWhatEpisodeCountCounts(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	ctx := context.Background()
	show := e.itemID(t, `SELECT id FROM media_items WHERE kind = 'show'`)
	season := e.itemID(t, `SELECT id FROM media_items WHERE kind = 'season' AND item_index = 1`)
	first, second := e.episodeID(1, 9), e.episodeID(1, 10)
	e.markTree(show, "mark_watched", http.StatusOK)
	e.wantShowDetail(show.String(), 3, 3)

	exec := func(sql string, args ...any) {
		t.Helper()
		if _, err := e.pool.Exec(ctx, sql, args...); err != nil {
			t.Fatalf("%s: %v", sql, err)
		}
	}

	version := id.New()
	exec(`INSERT INTO media_versions (id, item_id, grouping_key, container, duration_ms)
		VALUES ($1, $2, 'tweede', 'mkv', 1000)`, version, first)
	exec(`INSERT INTO media_files (id, storage_location_id, relative_path, role, version_id, size_bytes, mtime_unix)
		SELECT $1, storage_location_id, 'tweede.mkv', 'media', $2, 1, 1 FROM media_files f
		JOIN media_versions v ON v.id = f.version_id WHERE v.item_id = $3 LIMIT 1`, id.New(), version, first)
	e.wantShowDetail(show.String(), 3, 3)

	// Een tweede serie op dezelfde pagina houdt haar eigen telling.
	other, otherSeason, otherEpisode := id.New(), id.New(), id.New()
	for _, row := range []struct {
		item   id.ID
		parent *id.ID
		kind   string
	}{{other, nil, "show"}, {otherSeason, &other, "season"}, {otherEpisode, &otherSeason, "episode"}} {
		exec(`INSERT INTO media_items (id, library_id, parent_id, kind, title, grouping_key, item_index)
			SELECT $1, library_id, $2, $3, 'Mother Two', 'two-' || $3, 1 FROM media_items WHERE id = $4`,
			row.item, row.parent, row.kind, show)
	}
	list := "/pleya/v1/libraries/" + e.libraryID("shows") + "/items"
	if a, b := e.showCount(list, show.String()), e.showCount(list, other.String()); a == nil || b == nil || *a != 3 || *b != 0 {
		t.Fatalf("twee series op een pagina: %s en %s, wil 3 en 0", fmtCount(a), fmtCount(b))
	}

	// Alleen bonusmateriaal: uit episode_count, dus ook uit de telling, ook waar
	// de lijst het item zelf wel toont.
	exec(`UPDATE media_files SET auxiliary_kind = 'extras'
		WHERE version_id IN (SELECT id FROM media_versions WHERE item_id = $1)`, second)
	e.wantShowDetail(show.String(), 2, 2)

	// Een aflevering uit een andere bibliotheek hoort er niet onder te hangen;
	// staat hij er toch, dan verraadt de telling hem niet.
	foreign := id.New()
	exec(`INSERT INTO media_items (id, library_id, parent_id, kind, title, grouping_key, item_index)
		VALUES ($1, $2, $3, 'episode', 'Vreemd', 'vreemd', 99)`, foreign, id.MustParse(e.libraryID("movies")), season)
	e.mark(foreign.String(), "mark_watched")
	if got := e.showCount(list, show.String()); got == nil || *got != 2 {
		t.Fatalf("met een vreemde aflevering: %s, wil 2", fmtCount(got))
	}
}
