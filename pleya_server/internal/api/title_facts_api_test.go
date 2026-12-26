package api_test

// De gegevens van golf 2 op de lijn, en de rechten eromheen. De provider is een
// nep-TMDB in het geheugen; nooit de echte.

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"image"
	"image/png"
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

type titleFactsProvider struct{ logo []byte }

func (titleFactsProvider) Search(context.Context, string, string, *int) ([]metadata.SearchResult, error) {
	return nil, nil
}

func (titleFactsProvider) Details(_ context.Context, kind string, n int) (catalog.MetadataDetails, error) {
	keanu := catalog.Person{Name: "Keanu Reeves", Role: "actor", Character: "Neo", TMDBID: 6384, ProfileRef: "/portret-keanu.jpg"}
	switch {
	case kind == "movie" && n == 603:
		return catalog.MetadataDetails{Summary: "Een hacker.", LogoRef: "/matrix-logo.png",
			People: []catalog.Person{keanu, {Name: "Joel Silver", Role: "producer", TMDBID: 1091}},
			Facts: &catalog.ProviderFacts{Rating: 8.2, Votes: 26100, Tagline: "Welkom in de echte wereld.", OriginalTitle: "The Matrix",
				Studios: []string{"Warner Bros. Pictures"}, Countries: []string{"US"}, IMDB: "tt0133093", Related: []int{621, 78, 999, 1100}}}, nil
	case kind == "movie" && n == 621:
		return catalog.MetadataDetails{Summary: "Een musical."}, nil
	case kind == "show" && n == 1100:
		return catalog.MetadataDetails{Summary: "Een serie.", People: []catalog.Person{keanu},
			Facts: &catalog.ProviderFacts{TVDB: 75760, IMDB: "tt0460649"}}, nil
	}
	return catalog.MetadataDetails{}, catalog.ErrNotFound
}

func (p titleFactsProvider) Image(_ context.Context, kind, _ string) ([]byte, string, error) {
	if kind != "logo" {
		return nil, "", errors.New("alleen het logo in deze test")
	}
	return p.logo, ".png", nil
}

func transparentPNG(t *testing.T, width int) []byte {
	t.Helper()
	var buf bytes.Buffer
	if err := png.Encode(&buf, image.NewNRGBA(image.Rect(0, 0, width, 40))); err != nil {
		t.Fatal(err)
	}
	return buf.Bytes()
}

func pageTitles(page api.ItemPage) string {
	var out []string
	for _, it := range page.Items {
		out = append(out, it.Title)
	}
	return strings.Join(out, ",")
}

func TestTitleFactsReachTheWireOnlyForThoseWhoMaySeeTheItem(t *testing.T) {
	cache := t.TempDir()
	e := newEnv(t, withArtwork(cache))
	e.setup(e.putSetupCode())
	ctx := context.Background()

	matrix := e.findMovie("The Matrix").ID
	grease := e.findMovie("Grease").ID
	var shows api.ItemPage
	e.getJSON("/pleya/v1/libraries/"+e.libraryID("shows")+"/items", "", http.StatusOK, &shows)
	show := shows.Items[0].ID
	for item, number := range map[string]string{matrix: "603", grease: "621", show: "1100"} {
		if err := e.store.SetManualMatch(ctx, id.MustParse(item), catalog.ProviderTMDB, number); err != nil {
			t.Fatal(err)
		}
	}
	logo := transparentPNG(t, 1000)
	runner := metadata.NewRunner(e.store, titleFactsProvider{logo: logo}, metadata.ProviderTMDB, cache,
		slog.New(slog.NewTextHandler(io.Discard, nil)))
	if _, err := runner.Round(ctx); err != nil {
		t.Fatal(err)
	}

	_, sam := e.member("member", "sam", "shows")
	_, rita := e.member("restricted", "rita", "movies")

	// Het detail: elk veld, en het antwoord past in het contract.
	var film api.Item
	e.getJSON("/pleya/v1/items/"+matrix, "Item", http.StatusOK, &film)
	r := film.AudienceRating
	if r == nil || r.Value != 8.2 || r.Votes != 26100 || r.Source != "tmdb" {
		t.Fatalf("audience_rating = %+v", r)
	}
	if film.Tagline == nil || *film.Tagline != "Welkom in de echte wereld." || film.OriginalTitle == nil || *film.OriginalTitle != "The Matrix" ||
		len(film.Studios) != 1 || film.Studios[0] != "Warner Bros. Pictures" || len(film.Countries) != 1 || film.Countries[0] != "US" {
		t.Fatalf("tagline, originele titel, studio's of landen kloppen niet: %+v", film)
	}
	for name, ids := range map[string]*api.ExternalIDs{"external_ids": film.ExternalIDs, "applied_external_ids": film.AppliedExternalIDs} {
		if ids == nil || ids.TMDB == nil || *ids.TMDB != 603 || ids.IMDB == nil || *ids.IMDB != "tt0133093" || ids.TVDB != nil {
			t.Fatalf("%s = %+v", name, ids)
		}
	}
	if len(film.People) != 2 || film.People[0].ExternalIDs == nil || *film.People[0].ExternalIDs.TMDB != 6384 || film.People[1].Role != "producer" {
		t.Fatalf("people = %+v", film.People)
	}
	if film.Artwork.LogoID == nil {
		t.Fatal("geen logo_id")
	}

	// Een castlijst van de provider gaat alleen op het detail mee: in een lijst
	// is people null, zoals het vóór deze velden was. Een lijst uit een .nfo
	// gaat overal mee.
	if err := e.store.ApplyMetadata(ctx, id.MustParse(grease), catalog.SourceNFO, catalog.MetadataDetails{People: []catalog.Person{{Name: "Uit De Nfo", Role: "actor"}}}); err != nil {
		t.Fatal(err)
	}
	var films api.ItemPage
	e.getJSON("/pleya/v1/libraries/"+e.libraryID("movies")+"/items", "ItemPage", http.StatusOK, &films)
	for _, it := range films.Items {
		switch it.ID {
		case matrix:
			if it.People != nil || it.AudienceRating == nil {
				t.Fatalf("lijst: de providercast hoort weg te blijven en de rest mee te gaan: %+v", it)
			}
		case grease:
			if len(it.People) != 1 || it.People[0].Name != "Uit De Nfo" {
				t.Fatalf("lijst: de cast uit de .nfo hoort mee te gaan: %+v", it.People)
			}
		}
	}

	// Een titel zonder de gegevens stuurt null, en geen lege imdb- of tvdb-sleutel.
	rec := e.do(http.MethodGet, "/pleya/v1/items/"+grease, nil)
	for _, want := range []string{`"audience_rating":null`, `"tagline":null`, `"studios":null`, `"countries":null`, `"logo_id":null`, `"applied_external_ids":{"tmdb":621}`} {
		if !strings.Contains(rec.Body.String(), want) {
			t.Fatalf("een titel zonder gegevens hoort %s te sturen: %s", want, rec.Body.String())
		}
	}

	// Het portret is bewaard maar gaat geen enkele route op, ook niet die van de
	// beheerder; die laatste draagt wel het nummer, in de vorm van het contract.
	fields := e.do(http.MethodGet, "/pleya/v1/items/"+matrix+"/metadata", nil)
	e.record("MetadataFields", http.MethodGet, "/pleya/v1/items/"+matrix+"/metadata", fields)
	for name, body := range map[string]string{"detail": e.do(http.MethodGet, "/pleya/v1/items/"+matrix, nil).Body.String(), "metadatavelden": fields.Body.String()} {
		for _, leak := range []string{"portret-keanu", "profile_ref", "tmdb_id", "matrix-logo"} {
			if strings.Contains(body, leak) {
				t.Fatalf("%s lekt %q: %s", name, leak, body)
			}
		}
		if !strings.Contains(body, `"external_ids":{"tmdb":6384}`) {
			t.Fatalf("%s draagt het persoonsnummer niet: %s", name, body)
		}
	}

	// Het logo komt via de artworkroute, onverkleind en doorzichtig: met width
	// dezelfde bytes als zonder.
	logoURL := "/pleya/v1/artwork/" + *film.Artwork.LogoID
	for _, q := range []string{"", "?width=300"} {
		got := e.do(http.MethodGet, logoURL+q, nil)
		if got.Code != http.StatusOK || !bytes.Equal(got.Body.Bytes(), logo) || got.Header().Get("Content-Type") != "image/png" {
			t.Fatalf("logo%s: %d %s, %d bytes", q, got.Code, got.Header().Get("Content-Type"), got.Body.Len())
		}
	}
	if got := e.do(http.MethodGet, logoURL, nil, asUser(sam)); got.Code != http.StatusNotFound {
		t.Fatalf("het logo van een film ging naar een profiel zonder de films: %d", got.Code)
	}
	if got := e.do(http.MethodGet, logoURL, nil, asUser(rita)); got.Code != http.StatusOK {
		t.Fatalf("het logo hoort wie de films ziet te bereiken: %d", got.Code)
	}

	// Verwant: Grease staat op de lijst van TMDB en in de catalogus. 78 en 999
	// heeft de server niet; 1100 is hier het nummer van een serie, en een nummer
	// is per soort; de titel zelf staat er nooit in.
	var related api.ItemPage
	e.getJSON("/pleya/v1/items/"+matrix+"/related", "ItemPage", http.StatusOK, &related)
	if pageTitles(related) != "Grease" {
		t.Fatalf("verwant = %q", pageTitles(related))
	}
	rec = e.do(http.MethodGet, "/pleya/v1/items/"+matrix+"/related", nil, asUser(rita))
	e.decodeInto(rec, &related)
	if rec.Code != http.StatusOK || pageTitles(related) != "Grease" {
		t.Fatalf("verwant voor wie de films ziet: %d %q", rec.Code, pageTitles(related))
	}
	e.getJSON("/pleya/v1/items/"+grease+"/related", "", http.StatusOK, &related)
	if len(related.Items) != 0 {
		t.Fatalf("een titel zonder aanbevelingen hoort een lege lijst te geven: %q", pageTitles(related))
	}
	if rec := e.do(http.MethodGet, "/pleya/v1/items/"+id.New().String()+"/related", nil); rec.Code != http.StatusNotFound {
		t.Fatalf("onbekend item: %d", rec.Code)
	}

	// De titels van één persoon, per profiel alleen wat het mag zien.
	person := "/pleya/v1/people/tmdb:6384/items"
	var titles api.ItemPage
	e.getJSON(person, "ItemPage", http.StatusOK, &titles)
	if pageTitles(titles) != "How I Met Your Mother,The Matrix" {
		t.Fatalf("titels van de persoon voor de owner: %q", pageTitles(titles))
	}
	for token, want := range map[string]string{sam: "How I Met Your Mother", rita: "The Matrix"} {
		rec := e.do(http.MethodGet, person, nil, asUser(token))
		e.decodeInto(rec, &titles)
		if rec.Code != http.StatusOK || pageTitles(titles) != want {
			t.Fatalf("titels van de persoon: %d %q, verwacht %q", rec.Code, pageTitles(titles), want)
		}
	}
	// Een onbekend nummer is een lege lijst; een andere vorm bestaat niet.
	e.getJSON("/pleya/v1/people/tmdb:424242/items", "", http.StatusOK, &titles)
	if len(titles.Items) != 0 {
		t.Fatalf("onbekende persoon: %q", pageTitles(titles))
	}
	for _, bad := range []string{"tmdb:0", "tmdb:abc", "imdb:nm0000206", "6384", "tmdb:99999999999", "Keanu%20Reeves"} {
		if rec := e.do(http.MethodGet, "/pleya/v1/people/"+bad+"/items", nil); rec.Code != http.StatusNotFound {
			t.Fatalf("/people/%s/items gaf %d, verwacht 404", bad, rec.Code)
		}
	}
	if rec := e.do(http.MethodGet, person, nil, withoutAuth); rec.Code != http.StatusUnauthorized {
		t.Fatalf("zonder token: %d", rec.Code)
	}
	if rec := e.do(http.MethodGet, "/pleya/v1/items/"+matrix+"/related", nil, withoutAuth); rec.Code != http.StatusUnauthorized {
		t.Fatalf("zonder token: %d", rec.Code)
	}

	// Wie de films niet mag zien, krijgt de film langs geen enkele weg, en
	// daarmee geen van de nieuwe velden.
	for _, path := range []string{
		"/pleya/v1/items/" + matrix,
		"/pleya/v1/items/" + matrix + "/related",
		"/pleya/v1/libraries/" + e.libraryID("movies") + "/items",
		"/pleya/v1/search?q=Matrix",
		person,
	} {
		rec := e.do(http.MethodGet, path, nil, asUser(sam))
		body := rec.Body.String()
		for _, leak := range []string{"The Matrix", "tt0133093", `"audience_rating":{`, "Welkom in de echte wereld", "Warner Bros", "Joel Silver", *film.Artwork.LogoID} {
			if strings.Contains(body, leak) {
				t.Fatalf("%s lekt %q naar een profiel zonder de films (%d): %s", path, leak, rec.Code, body)
			}
		}
		if strings.HasPrefix(path, "/pleya/v1/items/") || strings.HasPrefix(path, "/pleya/v1/libraries/") {
			if rec.Code != http.StatusNotFound {
				t.Fatalf("%s gaf %d aan een profiel zonder de films, verwacht 404", path, rec.Code)
			}
		}
	}

	// De capabilities beloven de twee routes.
	var info struct {
		Capabilities map[string]any `json:"capabilities"`
	}
	if err := json.Unmarshal(e.do(http.MethodGet, "/pleya/v1/info", nil, withoutAuth).Body.Bytes(), &info); err != nil {
		t.Fatal(err)
	}
	if info.Capabilities["related_items"] != true || info.Capabilities["person_items"] != true {
		t.Fatalf("capabilities = %v", info.Capabilities)
	}

	// Een handmatige lijst mag een producent bevatten; het nummer vervalt dan,
	// want de beheerder zegt niet welke persoon hij bedoelt.
	rec = e.do(http.MethodPut, "/pleya/v1/items/"+matrix+"/overrides", map[string]any{"people": []map[string]string{{"name": "Joel Silver", "role": "producer"}}})
	if rec.Code != http.StatusOK {
		t.Fatalf("producent in een handmatige lijst: %d %s", rec.Code, rec.Body.String())
	}
	e.getJSON("/pleya/v1/items/"+matrix, "", http.StatusOK, &film)
	if len(film.People) != 1 || film.People[0].Role != "producer" || film.People[0].ExternalIDs != nil {
		t.Fatalf("people na de handmatige lijst = %+v", film.People)
	}
	e.getJSON(person, "", http.StatusOK, &titles)
	if pageTitles(titles) != "How I Met Your Mother" {
		t.Fatalf("na de handmatige lijst hoort de film niet meer bij de persoon: %q", pageTitles(titles))
	}
}
