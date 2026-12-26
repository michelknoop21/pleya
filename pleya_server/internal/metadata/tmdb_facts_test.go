package metadata

// De gegevens van golf 2 in het detailantwoord van de provider (tmdb_facts.go).
// De provider is een nep-TMDB op 127.0.0.1; nooit de echte.

import (
	"context"
	"fmt"
	"net/http"
	"net/http/httptest"
	"reflect"
	"strings"
	"sync/atomic"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
)

func factsServer(t *testing.T, body map[string]string, calls *atomic.Int32, queries *[]string) *httptest.Server {
	t.Helper()
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		calls.Add(1)
		if queries != nil {
			*queries = append(*queries, r.URL.Path+"?"+r.URL.RawQuery)
		}
		answer, ok := body[r.URL.Path]
		if !ok {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(answer))
	}))
	t.Cleanup(srv.Close)
	return srv
}

const matrixAnswer = `{"id":603,"overview":"Tekst","poster_path":"/p.jpg","backdrop_path":"/b.jpg",
	"vote_average":8.2249,"vote_count":26100,"tagline":" Welkom in de echte wereld. ",
	"original_title":"The Matrix","imdb_id":"tt0000001",
	"production_companies":[{"name":"Village Roadshow Pictures"},{"name":""},{"name":"Warner Bros. Pictures"}],
	"production_countries":[{"iso_3166_1":"US"},{"iso_3166_1":"au"},{"iso_3166_1":"AU"}],
	"external_ids":{"imdb_id":"tt0133093","tvdb_id":null},
	"credits":{"cast":[
		{"id":6384,"name":"Keanu Reeves","character":"Neo","profile_path":"/keanu.jpg"},
		{"id":2975,"name":"Laurence Fishburne","character":"Morpheus","profile_path":"/../../etc/passwd"},
		{"id":0,"name":"Zonder Nummer","character":"Agent","profile_path":"/zonder.jpg"},
		{"id":6384,"name":"Keanu Reeves","character":"Neo","profile_path":"/keanu.jpg"}],
	"crew":[
		{"id":9340,"name":"Lana Wachowski","job":"Director","profile_path":"/lana.jpg"},
		{"id":9340,"name":"Lana Wachowski","job":"Writer","profile_path":"/lana.jpg"},
		{"id":1091,"name":"Joel Silver","job":"Producer","profile_path":null},
		{"id":1092,"name":"Iemand Anders","job":"Executive Producer","profile_path":null},
		{"id":1093,"name":"Geluid","job":"Sound Designer","profile_path":null}]},
	"images":{"logos":[
		{"file_path":"/vector.svg","iso_639_1":"nl"},
		{"file_path":"/engels.png","iso_639_1":"en"},
		{"file_path":"/taalloos.png","iso_639_1":null},
		{"file_path":"/nederlands.png","iso_639_1":"nl"},
		{"file_path":"/tweede-nl.png","iso_639_1":"nl"}]},
	"recommendations":{"results":[{"id":604},{"id":605},{"id":604},{"id":603},{"id":0},{"id":-7}]}}`

// Alles komt uit de ene detailaanvraag die de ronde al deed: geen aanvraag per
// titel erbij, en geen per persoon.
func TestDetailsCarriesTitleFactsFromTheOneDetailsRequest(t *testing.T) {
	var calls atomic.Int32
	var queries []string
	srv := factsServer(t, map[string]string{"/movie/603": matrixAnswer}, &calls, &queries)
	c := fastClient(t, srv.URL, srv.URL)

	d, err := c.Details(context.Background(), "movie", 603)
	if err != nil {
		t.Fatal(err)
	}
	if calls.Load() != 1 {
		t.Fatalf("%d aanvragen voor één titel, verwacht 1: %v", calls.Load(), queries)
	}
	for _, part := range []string{"credits", "images", "external_ids", "recommendations", "release_dates", "include_image_language=nl%2Cen%2Cnull"} {
		if !strings.Contains(queries[0], part) {
			t.Errorf("de detailaanvraag vraagt %q niet mee: %s", part, queries[0])
		}
	}

	want := catalog.ProviderFacts{
		Rating: 8.2, Votes: 26100, Tagline: "Welkom in de echte wereld.", OriginalTitle: "The Matrix",
		Studios: []string{"Village Roadshow Pictures", "Warner Bros. Pictures"}, Countries: []string{"US", "AU"},
		IMDB: "tt0133093", Related: []int{604, 605},
	}
	if d.Facts == nil || !reflect.DeepEqual(*d.Facts, want) {
		t.Errorf("facts = %+v\nverwacht %+v", d.Facts, want)
	}
	// Taal van de server gaat voor Engels en voor taalloos; een SVG valt af.
	if d.LogoRef != "/nederlands.png" {
		t.Errorf("logo %q, verwacht het eerste Nederlandse rasterlogo", d.LogoRef)
	}
	people := []catalog.Person{
		{Name: "Keanu Reeves", Role: "actor", Character: "Neo", TMDBID: 6384, ProfileRef: "/keanu.jpg"},
		// Een verwijzing die geen eenvoudig pad is, wordt niet bewaard.
		{Name: "Laurence Fishburne", Role: "actor", Character: "Morpheus", TMDBID: 2975},
		// Zonder nummer geen persoonspagina, en dus ook geen portret.
		{Name: "Zonder Nummer", Role: "actor", Character: "Agent"},
		{Name: "Lana Wachowski", Role: "director", TMDBID: 9340, ProfileRef: "/lana.jpg"},
		{Name: "Lana Wachowski", Role: "writer", TMDBID: 9340, ProfileRef: "/lana.jpg"},
		{Name: "Joel Silver", Role: "producer", TMDBID: 1091},
	}
	if !reflect.DeepEqual(d.People, people) {
		t.Errorf("people = %+v\nverwacht %+v", d.People, people)
	}
}

// Een cijfer zonder stemmen is geen cijfer, en wat niet de vorm van het
// contract heeft blijft leeg in plaats van gerepareerd.
func TestDetailsLeavesOutWhatTheProviderDoesNotProve(t *testing.T) {
	var calls atomic.Int32
	srv := factsServer(t, map[string]string{
		"/movie/1": `{"id":1,"overview":"x","vote_average":7.5,"vote_count":0,"imdb_id":"nm0000206",
			"production_countries":[{"iso_3166_1":"USA"},{"iso_3166_1":""}],"tagline":"` + strings.Repeat("a", 501) + `"}`,
		"/movie/2": `{"id":2,"overview":"x","vote_average":11,"vote_count":9}`,
		"/movie/3": `{"id":3,"overview":"x","vote_average":0,"vote_count":9}`,
	}, &calls, nil)
	c := fastClient(t, srv.URL, srv.URL)
	for n := 1; n <= 3; n++ {
		d, err := c.Details(context.Background(), "movie", n)
		if err != nil {
			t.Fatal(err)
		}
		if d.Facts != nil || d.LogoRef != "" || len(d.People) != 0 {
			t.Errorf("titel %d: facts %+v logo %q people %v, verwacht niets", n, d.Facts, d.LogoRef, d.People)
		}
	}
}

// Het antwoord moet over de gevraagde titel gaan. Een antwoord over een andere
// titel is een fout; een antwoord dat geen nummer noemt levert de oude velden
// en geen van de nieuwe.
func TestDetailsFactsNeedAnAnswerAboutTheRequestedTitle(t *testing.T) {
	var calls atomic.Int32
	srv := factsServer(t, map[string]string{
		"/movie/603": strings.Replace(matrixAnswer, `"id":603,"overview"`, `"id":604,"overview"`, 1),
		"/movie/700": strings.Replace(matrixAnswer, `"id":603,"overview"`, `"overview"`, 1),
	}, &calls, nil)
	c := fastClient(t, srv.URL, srv.URL)
	if _, err := c.Details(context.Background(), "movie", 603); err == nil {
		t.Fatal("een antwoord over titel 604 op de vraag naar 603 hoort een fout te zijn")
	}
	d, err := c.Details(context.Background(), "movie", 700)
	if err != nil {
		t.Fatal(err)
	}
	if d.Summary != "Tekst" || d.PosterRef != "/p.jpg" {
		t.Errorf("de bestaande velden horen te blijven: %+v", d)
	}
	if d.Facts != nil || d.LogoRef != "" || len(d.People) != 0 {
		t.Errorf("zonder nummer in het antwoord geen nieuwe gegevens: facts %+v logo %q people %v", d.Facts, d.LogoRef, d.People)
	}
}

// Een serie: originele naam, TVDB-nummer, herkomstland als er geen
// productielanden zijn, en de grenzen op cast en crew.
func TestDetailsFactsForAShowAndTheirBounds(t *testing.T) {
	var cast, crew, related []string
	for i := 1; i <= 30; i++ {
		cast = append(cast, fmt.Sprintf(`{"id":%d,"name":"Acteur %d","character":"Rol"}`, 100+i, i))
		crew = append(crew, fmt.Sprintf(`{"id":%d,"name":"Producent %d","job":"Producer"}`, 200+i, i))
		related = append(related, fmt.Sprintf(`{"id":%d}`, 300+i))
	}
	var calls atomic.Int32
	srv := factsServer(t, map[string]string{"/tv/1396": `{"id":1396,"overview":"x","vote_average":8.9,"vote_count":14000,
		"original_name":"Breaking Bad","original_title":"niet deze","origin_country":["US"],
		"external_ids":{"imdb_id":"tt0903747","tvdb_id":81189},
		"credits":{"cast":[` + strings.Join(cast, ",") + `],"crew":[` + strings.Join(crew, ",") + `]},
		"images":{"logos":[{"file_path":"/taalloos.png","iso_639_1":null},{"file_path":"/engels.png","iso_639_1":"en"}]},
		"recommendations":{"results":[` + strings.Join(related, ",") + `]}}`}, &calls, nil)
	c := fastClient(t, srv.URL, srv.URL)
	d, err := c.Details(context.Background(), "show", 1396)
	if err != nil {
		t.Fatal(err)
	}
	f := d.Facts
	if f == nil || f.OriginalTitle != "Breaking Bad" || f.TVDB != 81189 || f.IMDB != "tt0903747" ||
		!reflect.DeepEqual(f.Countries, []string{"US"}) || len(f.Related) != maxRelated {
		t.Fatalf("facts = %+v", f)
	}
	if d.LogoRef != "/engels.png" {
		t.Errorf("logo %q, verwacht Engels vóór taalloos", d.LogoRef)
	}
	actors, producers := 0, 0
	for _, p := range d.People {
		switch p.Role {
		case "actor":
			actors++
		case "producer":
			producers++
		}
	}
	if actors != maxCast || producers != maxCrewPerRole {
		t.Errorf("%d acteurs en %d producenten, verwacht %d en %d", actors, producers, maxCast, maxCrewPerRole)
	}
}

// Het logo komt in de vaste maat van 500 breed: de artworkroute levert het
// ongewijzigd, dus dit is de maat die de client krijgt.
func TestLogoIsFetchedAtItsFixedSize(t *testing.T) {
	var path string
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		path = r.URL.Path
		w.Header().Set("Content-Type", "image/png")
		_, _ = w.Write([]byte("png"))
	}))
	defer srv.Close()
	c := fastClient(t, srv.URL, srv.URL)
	if _, _, err := c.Image(context.Background(), "logo", "/logo.png"); err != nil || path != "/w500/logo.png" {
		t.Fatalf("logo opgehaald op %q: %v", path, err)
	}
}

// Wijkt één type in de nieuwe velden af van wat de client verwacht, dan kost
// dat alleen die gegevens: de match, de samenvatting en de poster blijven.
func TestAnUnexpectedTypeInTheNewFieldsDoesNotBreakTheMatch(t *testing.T) {
	var calls atomic.Int32
	srv := factsServer(t, map[string]string{
		"/tv/1396":  `{"id":1396,"overview":"Tekst","poster_path":"/p.jpg","vote_average":8.9,"vote_count":14000,"external_ids":{"tvdb_id":"81189"}}`,
		"/movie/11": `{"id":11,"overview":"Tekst","poster_path":"/p.jpg","vote_average":"8.2","credits":{"cast":{"onverwacht":true}}}`,
		"/movie/12": `{"id":12,"overview":["geen tekst"]}`,
	}, &calls, nil)
	c := fastClient(t, srv.URL, srv.URL)
	for kind, n := range map[string]int{"show": 1396, "movie": 11} {
		d, err := c.Details(context.Background(), kind, n)
		if err != nil {
			t.Fatalf("%s %d: de match brak op een nieuw veld: %v", kind, n, err)
		}
		if d.Summary != "Tekst" || d.PosterRef != "/p.jpg" || d.Facts != nil || len(d.People) != 0 || !d.FactsUnread {
			t.Errorf("%s %d: %+v", kind, n, d)
		}
	}
	// Een afwijkend type in een bestaand veld blijft een fout, zoals het was.
	if _, err := c.Details(context.Background(), "movie", 12); err == nil {
		t.Error("een onleesbaar bestaand veld hoort een fout te blijven")
	}
}

// Een logo gaat ongewijzigd naar de client en krijgt daarom een lagere grens
// dan een poster.
func TestLogoHasItsOwnSizeLimit(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "image/png")
		_, _ = w.Write(make([]byte, maxLogoBytes+1))
	}))
	defer srv.Close()
	c := fastClient(t, srv.URL, srv.URL)
	if _, _, err := c.Image(context.Background(), "logo", "/logo.png"); err == nil {
		t.Fatal("een logo boven de grens hoort geweigerd te worden")
	}
	if _, _, err := c.Image(context.Background(), "poster", "/poster.png"); err != nil {
		t.Fatalf("dezelfde bytes als poster horen te passen: %v", err)
	}
}
