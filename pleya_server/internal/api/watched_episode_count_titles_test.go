package api_test

import (
	"context"
	"errors"
	"io"
	"log/slog"
	"net/http"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/api"
	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/metadata"
)

// watched_episode_count op de twee leesroutes van golf 2 (S8.5 bij S28.8 en
// S28.6): verwante titels en de titels van één persoon. Beide leveren gewone
// items en dus ook de telling van wie het vraagt. De provider is een nep-TMDB
// in het geheugen; nooit de echte.

// Twee series die TMDB bij elkaar aanbeveelt, met dezelfde acteur.
const (
	tellingShowTMDB   = 1100
	tellingOtherTMDB  = 1200
	tellingPersonTMDB = 6384
)

type tellingProvider struct{}

func (tellingProvider) Search(context.Context, string, string, *int) ([]metadata.SearchResult, error) {
	return nil, nil
}

func (tellingProvider) Details(_ context.Context, kind string, n int) (catalog.MetadataDetails, error) {
	related := map[int]int{tellingShowTMDB: tellingOtherTMDB, tellingOtherTMDB: tellingShowTMDB}
	other, ok := related[n]
	if kind != "show" || !ok {
		return catalog.MetadataDetails{}, catalog.ErrNotFound
	}
	return catalog.MetadataDetails{
		Summary: "Een serie.",
		People:  []catalog.Person{{Name: "Keanu Reeves", Role: "actor", TMDBID: tellingPersonTMDB}},
		Facts:   &catalog.ProviderFacts{Related: []int{other}},
	}, nil
}

func (tellingProvider) Image(context.Context, string, string) ([]byte, string, error) {
	return nil, "", errors.New("geen beelden in deze test")
}

// tellingFixture is de serie uit de testbibliotheek (drie afleveringen in twee
// seizoenen) en een tweede serie met één aflevering, elk de verwante titel van
// de ander en beide op naam van dezelfde persoon. Drie profielen: de eigenaar
// zag twee afleveringen van de eerste serie, het lid één van de eerste en de
// enige van de tweede, de derde niets.
type tellingFixture struct {
	show, other string
	profiles    []tellingProfile
}

type tellingProfile struct {
	name        string
	opts        []func(*http.Request)
	show, other counts
}

func newTellingFixture(t *testing.T, e *env) tellingFixture {
	t.Helper()
	ctx := context.Background()
	show := e.itemID(t, `SELECT id FROM media_items WHERE kind = 'show'`)

	other, otherSeason, otherEpisode := id.New(), id.New(), id.New()
	for _, row := range []struct {
		item   id.ID
		parent *id.ID
		kind   string
	}{{other, nil, "show"}, {otherSeason, &other, "season"}, {otherEpisode, &otherSeason, "episode"}} {
		if _, err := e.pool.Exec(ctx, `INSERT INTO media_items (id, library_id, parent_id, kind, title, grouping_key, item_index)
			SELECT $1, library_id, $2, $3, 'Mother Two', 'two-' || $3, 1 FROM media_items WHERE id = $4`,
			row.item, row.parent, row.kind, show); err != nil {
			t.Fatal(err)
		}
	}

	for item, number := range map[id.ID]string{show: "1100", other: "1200"} {
		if err := e.store.SetManualMatch(ctx, item, catalog.ProviderTMDB, number); err != nil {
			t.Fatal(err)
		}
	}
	runner := metadata.NewRunner(e.store, tellingProvider{}, metadata.ProviderTMDB, t.TempDir(),
		slog.New(slog.NewTextHandler(io.Discard, nil)))
	if _, err := runner.Round(ctx); err != nil {
		t.Fatal(err)
	}

	_, member := e.member("member", "meekijker", "shows")
	_, third := e.member("member", "derde", "shows")
	asMember := asUser(member)

	e.mark(e.episodeID(1, 9).String(), "mark_watched")
	e.mark(e.episodeID(1, 10).String(), "mark_watched")
	e.markTree(e.episodeID(2, 1), "mark_watched", http.StatusOK, asMember)
	e.markTree(otherEpisode, "mark_watched", http.StatusOK, asMember)

	return tellingFixture{
		show: show.String(), other: other.String(),
		profiles: []tellingProfile{
			{name: "eigenaar", show: counts{2, 3, 2}, other: counts{0, 1, 1}},
			{name: "lid", opts: []func(*http.Request){asMember}, show: counts{1, 3, 2}, other: counts{1, 1, 1}},
			{name: "derde", opts: []func(*http.Request){asUser(third)}, show: counts{0, 3, 2}, other: counts{0, 1, 1}},
		},
	}
}

// TestWatchedEpisodeCountOnRelatedTitlesIsPerProfile: de verwante serie draagt
// op GET /items/{id}/related de telling van de aanvrager, in beide richtingen,
// en geen profiel ziet de telling van een ander.
func TestWatchedEpisodeCountOnRelatedTitlesIsPerProfile(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	f := newTellingFixture(t, e)

	// De eerste serie staat bij de tweede als verwant, en omgekeerd.
	showAtOther := "/pleya/v1/items/" + f.other + "/related"
	otherAtShow := "/pleya/v1/items/" + f.show + "/related"
	for _, p := range f.profiles {
		p.show.check(t, p.name+" "+showAtOther, e.showOn(showAtOther, f.show, p.opts...))
		p.other.check(t, p.name+" "+otherAtShow, e.showOn(otherAtShow, f.other, p.opts...))
	}
}

// TestWatchedEpisodeCountOnPersonTitlesIsPerProfile: op GET
// /people/{person}/items draagt elke serie van de persoon de telling van de
// aanvrager, per serie apart, en geen profiel ziet de telling van een ander.
func TestWatchedEpisodeCountOnPersonTitlesIsPerProfile(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	f := newTellingFixture(t, e)

	person := "/pleya/v1/people/tmdb:6384/items"
	for _, p := range f.profiles {
		p.show.check(t, p.name+" "+person, e.showOn(person, f.show, p.opts...))
		p.other.check(t, p.name+" "+person, e.showOn(person, f.other, p.opts...))
	}
}

// tellingWay is één profiel met een eigen API-token met scope read. Met dat
// token gaat de aanvraag rechtstreeks naar de route, of via MCP, dat haar naar
// dezelfde route doorstuurt.
type tellingWay struct {
	profile tellingProfile
	token   func(*http.Request)
}

func (f tellingFixture) ways(e *env) []tellingWay {
	e.t.Helper()
	e.enableMCP()
	out := make([]tellingWay, 0, len(f.profiles))
	for _, p := range f.profiles {
		created := e.createToken(map[string]any{"name": "telling " + p.name, "scope": "read"}, http.StatusCreated, p.opts...)
		out = append(out, tellingWay{profile: p, token: asToken(created.Secret)})
	}
	return out
}

// showViaMCP roept een leestool aan en zoekt de serie in het antwoord.
func (e *env) showViaMCP(label, tool string, path map[string]any, show string, token func(*http.Request)) api.Item {
	e.t.Helper()
	result := e.mcpCall(tool, map[string]any{"path": path}, token)
	if result["isError"] == true {
		e.t.Fatalf("%s gaf een fout: %+v", label, result)
	}
	return e.showIn(label, show, []byte(mcpText(e.t, result)))
}

// TestWatchedEpisodeCountOnRelatedTitlesIsPerProfileViaAPITokenAndMCP: de
// telling op GET /items/{id}/related is ook met een API-token en via de MCP-tool
// listRelatedItems die van de eigenaar van het token, in beide richtingen. Het
// token van het ene profiel levert nooit de telling van een ander.
func TestWatchedEpisodeCountOnRelatedTitlesIsPerProfileViaAPITokenAndMCP(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	f := newTellingFixture(t, e)

	showAtOther := "/pleya/v1/items/" + f.other + "/related"
	otherAtShow := "/pleya/v1/items/" + f.show + "/related"
	for _, w := range f.ways(e) {
		p := w.profile
		p.show.check(t, "API-token "+p.name+" "+showAtOther, e.showOn(showAtOther, f.show, w.token))
		p.other.check(t, "API-token "+p.name+" "+otherAtShow, e.showOn(otherAtShow, f.other, w.token))

		label := "MCP listRelatedItems " + p.name
		p.show.check(t, label+" bij de tweede serie",
			e.showViaMCP(label, "listRelatedItems", map[string]any{"item_id": f.other}, f.show, w.token))
		p.other.check(t, label+" bij de eerste serie",
			e.showViaMCP(label, "listRelatedItems", map[string]any{"item_id": f.show}, f.other, w.token))
	}
}

// TestWatchedEpisodeCountOnPersonTitlesIsPerProfileViaAPITokenAndMCP: de telling
// op GET /people/{person}/items is ook met een API-token en via de MCP-tool
// listPersonItems die van de eigenaar van het token, per serie apart. Het token
// van het ene profiel levert nooit de telling van een ander.
func TestWatchedEpisodeCountOnPersonTitlesIsPerProfileViaAPITokenAndMCP(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	f := newTellingFixture(t, e)

	person := "/pleya/v1/people/tmdb:6384/items"
	for _, w := range f.ways(e) {
		p := w.profile
		p.show.check(t, "API-token "+p.name+" "+person, e.showOn(person, f.show, w.token))
		p.other.check(t, "API-token "+p.name+" "+person, e.showOn(person, f.other, w.token))

		label := "MCP listPersonItems " + p.name
		args := map[string]any{"person": "tmdb:6384"}
		p.show.check(t, label+" eerste serie", e.showViaMCP(label, "listPersonItems", args, f.show, w.token))
		p.other.check(t, label+" tweede serie", e.showViaMCP(label, "listPersonItems", args, f.other, w.token))
	}
}
