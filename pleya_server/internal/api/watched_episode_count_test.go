package api_test

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"strings"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/api"
	"github.com/edde746/plezy/pleya_server/internal/id"
)

// watched_episode_count op een serie (S8.5). De server gaf altijd nul, omdat de
// catalogus het veld vulde en die de aanvrager niet kent. Hier staat de
// serverkant van het contract: eigen telling per gebruiker, op elke plek waar
// een serie op de lijn komt.

// showOn leest de serie uit het antwoord van een route: een item, een pagina
// items of de geschiedenis.
func (e *env) showOn(path, show string, opts ...func(*http.Request)) api.Item {
	e.t.Helper()
	rec := e.do(http.MethodGet, path, nil, opts...)
	if rec.Code != http.StatusOK {
		e.t.Fatalf("GET %s gaf %d: %s", path, rec.Code, rec.Body.String())
	}
	return e.showIn(path, show, rec.Body.Bytes())
}

func (e *env) showIn(route, show string, body []byte) api.Item {
	e.t.Helper()
	var answer struct {
		api.Item
		Items []struct {
			api.Item
			Entry *api.Item `json:"item"`
		} `json:"items"`
	}
	if err := json.Unmarshal(body, &answer); err != nil {
		e.t.Fatalf("%s: antwoord onleesbaar: %v", route, err)
	}
	if answer.ID == show {
		return answer.Item
	}
	for _, it := range answer.Items {
		if it.Entry != nil && it.Entry.ID == show {
			return *it.Entry
		}
		if it.ID == show {
			return it.Item
		}
	}
	e.t.Fatalf("%s bevat de serie niet", route)
	return api.Item{}
}

// counts zijn de drie getallen van een serie: gekeken, afleveringen, seizoenen.
type counts struct{ watched, episodes, seasons int }

func (c counts) check(t *testing.T, route string, it api.Item) {
	t.Helper()
	if fmtCount(it.WatchedEpisodeCount) != fmt.Sprint(c.watched) || fmtCount(it.EpisodeCount) != fmt.Sprint(c.episodes) ||
		fmtCount(it.ChildCount) != fmt.Sprint(c.seasons) {
		t.Errorf("%s: %s van %s gekeken in %s seizoenen, wil %+v", route,
			fmtCount(it.WatchedEpisodeCount), fmtCount(it.EpisodeCount), fmtCount(it.ChildCount), c)
	}
}

// putShowEverywhere zet de serie in favorieten, waarderingen, een collectie en
// de geschiedenis van de aanvrager, en geeft elke route die haar levert.
func (e *env) putShowEverywhere(show, visibility string, opts ...func(*http.Request)) []string {
	e.t.Helper()
	if rec := e.do(http.MethodPut, "/pleya/v1/favorites/"+show, nil, opts...); rec.Code != http.StatusNoContent {
		e.t.Fatalf("favoriet zetten gaf %d", rec.Code)
	}
	if rec := e.do(http.MethodPut, "/pleya/v1/ratings/"+show, map[string]any{"rating": 8}, opts...); rec.Code >= 300 {
		e.t.Fatalf("waarderen gaf %d: %s", rec.Code, rec.Body.String())
	}
	collection := e.createCollection(map[string]any{"title": "Series", "visibility": visibility}, opts...)
	e.putItems(collectionsPath+"/"+collection.ID, http.StatusNoContent, opts, show)
	// De afspeler schrijft alleen films en afleveringen in de geschiedenis; de
	// route levert wat er staat.
	if _, err := e.pool.Exec(context.Background(), `INSERT INTO play_history
		(id, user_id, item_id, session_id, started_at, last_event_at, start_position_ms, end_position_ms)
		SELECT gen_random_uuid(), user_id, item_id, 'telling', now(), now(), 0, 0 FROM favorites WHERE item_id = $1
		ON CONFLICT DO NOTHING`, show); err != nil {
		e.t.Fatal(err)
	}
	return []string{
		"/pleya/v1/items/" + show,
		"/pleya/v1/libraries/" + e.libraryID("shows") + "/items",
		"/pleya/v1/search?q=Mother",
		"/pleya/v1/favorites",
		"/pleya/v1/ratings",
		collectionsPath + "/" + collection.ID + "/items",
		"/pleya/v1/history",
	}
}

func (e *env) wantShowDetail(show string, watched, episodes int, opts ...func(*http.Request)) {
	e.t.Helper()
	path := "/pleya/v1/items/" + show
	counts{watched, episodes, 2}.check(e.t, path, e.showOn(path, show, opts...))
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

	for _, path := range e.putShowEverywhere(show, "everyone") {
		counts{1, 3, 2}.check(t, path, e.showOn(path, show))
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

	// Ook een collectie die een ander deelt, een API-token en MCP tellen voor wie
	// het vraagt en niet voor de eigenaar.
	ownPaths := e.putShowEverywhere(show, "everyone")
	memberPaths := e.putShowEverywhere(show, "private", asMember)
	shared := ownPaths[5]
	memberToken := asToken(e.createToken(map[string]any{"name": "lid", "scope": "read"}, http.StatusCreated, asMember).Secret)
	e.enableMCP()
	for _, as := range []struct {
		name string
		opt  func(*http.Request)
	}{{"sessie", asMember}, {"API-token", memberToken}} {
		for _, path := range append([]string{shared}, memberPaths...) {
			counts{1, 3, 2}.check(t, as.name+" "+path, e.showOn(path, show, as.opt))
		}
	}
	collectionID := strings.Split(shared, "/")[4]
	for _, tool := range []struct {
		name string
		args map[string]any
	}{
		{"getItem", map[string]any{"path": map[string]any{"item_id": show}}},
		{"listFavorites", map[string]any{}},
		{"listCollectionItems", map[string]any{"path": map[string]any{"collection_id": collectionID}}},
	} {
		result := e.mcpCall(tool.name, tool.args, memberToken)
		counts{1, 3, 2}.check(t, "MCP "+tool.name, e.showIn("MCP "+tool.name, show, []byte(mcpText(t, result))))
	}
	counts{2, 3, 2}.check(t, "eigenaar "+shared, e.showOn(shared, show))

	// Zonder recht is er geen serie en dus geen telling, ook niet via een favoriet
	// of een gedeelde collectie.
	e.revokeLibrary(member, series)
	if rec := e.do(http.MethodGet, "/pleya/v1/items/"+show, nil, asMember); rec.Code != http.StatusNotFound {
		t.Fatalf("serie zonder recht gaf %d", rec.Code)
	}
	for _, path := range append([]string{shared}, memberPaths[2:]...) {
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
	// De eerste heeft er drie gezien, de tweede één.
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
	e.mark(otherEpisode.String(), "mark_watched")
	list := "/pleya/v1/libraries/" + e.libraryID("shows") + "/items"
	counts{3, 3, 2}.check(t, "eerste serie", e.showOn(list, show.String()))
	counts{1, 1, 1}.check(t, "tweede serie", e.showOn(list, other.String()))

	// Alleen bonusmateriaal telt op geen enkele route mee, niet als gekeken en
	// niet in het totaal, ook waar de lijst het item zelf wel toont. Een aflevering
	// met daarnaast een gewone versie blijft tellen.
	paths := e.putShowEverywhere(show.String(), "private")
	bonus := func(item id.ID, kind any) {
		t.Helper()
		exec(`UPDATE media_files SET auxiliary_kind = $2 WHERE version_id IN
			(SELECT id FROM media_versions WHERE item_id = $1 AND grouping_key <> 'tweede')`, item, kind)
	}
	bonus(first, "extras")
	bonus(second, "extras")
	for _, path := range paths {
		counts{2, 2, 2}.check(t, path, e.showOn(path, show.String()))
	}

	// Een seizoen telt zijn afleveringen net zo, in het detail van de serie en als
	// lid van een lijst.
	e.putItems(strings.TrimSuffix(paths[5], "/items"), http.StatusNoContent, nil, show.String(), season.String())
	for _, path := range []string{"/pleya/v1/items/" + season.String(), "/pleya/v1/items/" + show.String() + "/children", paths[5]} {
		if it := e.showOn(path, season.String()); fmtCount(it.ChildCount) != "1" || it.EpisodeCount != nil || it.WatchedEpisodeCount != nil {
			t.Errorf("%s: seizoen telt %s afleveringen, wil 1", path, fmtCount(it.ChildCount))
		}
	}

	// Een seizoen met alleen bonusmateriaal valt uit het aantal seizoenen.
	bonus(e.episodeID(2, 1), "extras")
	for _, path := range paths {
		counts{1, 1, 1}.check(t, path, e.showOn(path, show.String()))
	}

	// child_count is altijd wat de kinderlijst toont. Ook hier: van de gewone
	// aflevering is het bestand vermist, zodat het seizoen alleen nog
	// bonusmateriaal heeft en uit de lijst valt.
	exec(`UPDATE media_files SET missing_since = now() WHERE version_id IN
		(SELECT id FROM media_versions WHERE item_id = $1)`, first)
	var children api.ItemPage
	e.getJSON("/pleya/v1/items/"+show.String()+"/children", "", http.StatusOK, &children)
	if len(children.Items) != 0 {
		t.Fatalf("kinderlijst toont %d seizoenen, wil 0", len(children.Items))
	}
	// Bibliotheek en zoeken tonen de serie dan ook niet; de persoonlijke routes wel.
	for _, path := range append(paths[:1:1], paths[3:]...) {
		counts{1, 1, 0}.check(t, path, e.showOn(path, show.String()))
	}

	// Een vermist bestand zegt niets over bonusmateriaal.
	exec(`UPDATE media_files SET missing_since = now() WHERE auxiliary_kind = 'extras'`)
	for _, path := range paths {
		counts{3, 3, 2}.check(t, path, e.showOn(path, show.String()))
	}

	// Een aflevering uit een andere bibliotheek hoort er niet onder te hangen;
	// staat hij er toch, dan verraadt de telling hem niet.
	foreign := id.New()
	exec(`INSERT INTO media_items (id, library_id, parent_id, kind, title, grouping_key, item_index)
		VALUES ($1, $2, $3, 'episode', 'Vreemd', 'vreemd', 99)`, foreign, id.MustParse(e.libraryID("movies")), season)
	e.mark(foreign.String(), "mark_watched")
	for _, path := range paths {
		counts{3, 3, 2}.check(t, path, e.showOn(path, show.String()))
	}
}
