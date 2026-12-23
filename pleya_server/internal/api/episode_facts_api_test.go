package api_test

import (
	"context"
	"errors"
	"io"
	"log/slog"
	"net/http"
	"strings"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/api"
	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/metadata"
)

// seasonProvider is een nep-TMDB met een seizoensroute; nooit de echte.
type seasonProvider struct{}

func (seasonProvider) Search(context.Context, string, string, *int) ([]metadata.SearchResult, error) {
	return nil, nil
}
func (seasonProvider) Details(context.Context, string, int) (catalog.MetadataDetails, error) {
	return catalog.MetadataDetails{Summary: "tekst"}, nil
}
func (seasonProvider) Image(context.Context, string, string) ([]byte, string, error) {
	return nil, "", errors.New("geen afbeeldingen in deze test")
}
func (seasonProvider) SeasonEpisodes(_ context.Context, show, season int) ([]metadata.SeasonEpisode, error) {
	if show != 1100 {
		return nil, catalog.ErrNotFound
	}
	var out []metadata.SeasonEpisode
	for n := 1; n <= 10; n++ {
		out = append(out, metadata.SeasonEpisode{Number: n, ID: 9870000 + 100*season + n, AirDate: "2006-11-20"})
	}
	return out, nil
}

// De hele keten van provider tot lijn, en de rechten eromheen: de nieuwe velden
// komen mee in de afleveringenlijst en het detail van wie de bibliotheek mag
// zien, en iemand zonder dat recht krijgt het item niet en dus ook de velden niet.
func TestEpisodeFactsReachTheWireOnlyForThoseWhoMaySeeTheItem(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	ctx := context.Background()

	var shows api.ItemPage
	e.getJSON("/pleya/v1/libraries/"+e.libraryID("shows")+"/items", "", http.StatusOK, &shows)
	show := shows.Items[0].ID
	if err := e.store.SetManualMatch(ctx, id.MustParse(show), catalog.ProviderTMDB, "1100"); err != nil {
		t.Fatal(err)
	}
	runner := metadata.NewRunner(e.store, seasonProvider{}, metadata.ProviderTMDB, t.TempDir(),
		slog.New(slog.NewTextHandler(io.Discard, nil)))
	if _, err := runner.Round(ctx); err != nil {
		t.Fatal(err)
	}

	var seasons api.ItemPage
	e.getJSON("/pleya/v1/items/"+show+"/children", "", http.StatusOK, &seasons)
	_, sam := e.member("member", "sam", "shows")
	_, rita := e.member("restricted", "rita", "movies")

	// Wie de bibliotheek mag zien, krijgt de velden in de lijst en in het detail.
	var episode string
	for name, token := range map[string]string{"owner": e.access, "lid met de serie": sam} {
		rec := e.do(http.MethodGet, "/pleya/v1/items/"+seasons.Items[0].ID+"/children", nil, asUser(token))
		if rec.Code != http.StatusOK {
			t.Fatalf("%s: afleveringenlijst gaf %d", name, rec.Code)
		}
		var page api.ItemPage
		e.decodeInto(rec, &page)
		if len(page.Items) != 2 {
			t.Fatalf("%s: %d afleveringen in seizoen 1, verwacht 2", name, len(page.Items))
		}
		first := page.Items[0]
		episode = first.ID
		// De fixture heeft S01E09 en S01E10.
		if first.EpisodeExternalIDs == nil || first.EpisodeExternalIDs.TMDB == nil || *first.EpisodeExternalIDs.TMDB != 9870109 {
			t.Fatalf("%s: episode_external_ids = %+v, verwacht tmdb 9870109", name, first.EpisodeExternalIDs)
		}
		if first.AirDate == nil || *first.AirDate != "2006-11-20" {
			t.Fatalf("%s: air_date = %v", name, first.AirDate)
		}
		if first.EpisodeFactsBasis == nil || *first.EpisodeFactsBasis != "position" {
			t.Fatalf("%s: episode_facts_basis = %v, verwacht position", name, first.EpisodeFactsBasis)
		}
		if first.ExternalIDs != nil || first.AppliedExternalIDs != nil {
			t.Fatalf("%s: een aflevering draagt geen external_ids", name)
		}
		if len(first.Versions) != 1 || first.Versions[0].SizeBytes == nil || *first.Versions[0].SizeBytes <= 0 {
			t.Fatalf("%s: size_bytes ontbreekt op de versie: %+v", name, first.Versions)
		}
		rec = e.do(http.MethodGet, "/pleya/v1/items/"+episode, nil, asUser(token))
		if rec.Code != http.StatusOK || !strings.Contains(rec.Body.String(), `"episode_external_ids":{"tmdb":9870109}`) {
			t.Fatalf("%s: detail gaf %d zonder het nummer: %s", name, rec.Code, rec.Body.String())
		}
	}

	// Wie de bibliotheek niet mag zien, krijgt het item langs geen enkele weg, en
	// daarmee geen van de nieuwe velden.
	for _, path := range []string{
		"/pleya/v1/items/" + episode,
		"/pleya/v1/items/" + seasons.Items[0].ID + "/children",
		"/pleya/v1/items/" + show + "/children",
		"/pleya/v1/libraries/" + e.libraryID("shows") + "/items",
		"/pleya/v1/search?q=Slap",
		"/pleya/v1/search?q=How",
	} {
		rec := e.do(http.MethodGet, path, nil, asUser(rita))
		body := rec.Body.String()
		for _, leak := range []string{`"episode_external_ids":{`, `"air_date":"`, `"episode_facts_basis":"`} {
			if strings.Contains(body, leak) {
				t.Fatalf("%s lekt %s naar een profiel zonder de bibliotheek (%d): %s", path, leak, rec.Code, body)
			}
		}
		if strings.HasPrefix(path, "/pleya/v1/items/") || strings.HasPrefix(path, "/pleya/v1/libraries/") {
			if rec.Code == http.StatusOK {
				t.Fatalf("%s gaf 200 aan een profiel zonder de bibliotheek", path)
			}
		}
	}
}
