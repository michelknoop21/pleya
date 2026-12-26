package metadata

import (
	"context"
	"net/http"
	"net/http/httptest"
	"testing"
)

// Een nep-TMDB: de seizoensroute geeft naam en still per aflevering, een still
// komt in de stillmaat van de afbeeldingshost.
func TestSeasonEpisodesAndStillSize(t *testing.T) {
	var imagePath string
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/tv/10/season/1":
			if r.URL.Query().Get("api_key") != "sleutel123" || r.URL.Query().Get("language") != "nl-NL" {
				t.Errorf("query %v", r.URL.Query())
			}
			w.Header().Set("Content-Type", "application/json")
			_, _ = w.Write([]byte(`{"episodes":[
				{"episode_number":1,"name":" Pilot ","still_path":"/a.jpg"},
				{"episode_number":2,"name":"Episode 2","still_path":null},
				{"episode_number":3,"name":"Raar","still_path":"/../x.jpg"},
				{"episode_number":0,"name":"Geen nummer","still_path":"/b.jpg"}]}`))
		case "/original/a.jpg":
			imagePath = r.URL.Path
			w.Header().Set("Content-Type", "image/jpeg")
			_, _ = w.Write([]byte("jpeg"))
		default:
			http.NotFound(w, r)
		}
	}))
	defer srv.Close()

	c := fastClient(t, srv.URL, srv.URL)
	got, err := c.SeasonEpisodes(context.Background(), 10, 1)
	if err != nil {
		t.Fatal(err)
	}
	want := []SeasonEpisode{{Number: 1, Name: "Pilot", StillRef: "/a.jpg"}, {Number: 2, Name: "Episode 2"}, {Number: 3, Name: "Raar"}}
	if len(got) != len(want) {
		t.Fatalf("SeasonEpisodes = %+v", got)
	}
	for i := range want {
		if got[i] != want[i] {
			t.Errorf("aflevering %d = %+v, verwacht %+v", i, got[i], want[i])
		}
	}
	if _, _, err := c.Image(context.Background(), "still", "/a.jpg"); err != nil || imagePath != "/original/a.jpg" {
		t.Fatalf("still in maat %q: %v", imagePath, err)
	}
	if _, err := c.SeasonEpisodes(context.Background(), 10, 9); err == nil {
		t.Fatal("een onbekend seizoen hoort een fout te geven")
	}
}

// Het eigen nummer en de uitzenddatum komen uit dezelfde seizoensaanvraag. Een
// datum die geen kalenderdatum is en een aflevering die zichzelf in een ander
// seizoen plaatst leveren niets; een antwoord over een ander seizoen is een fout.
func TestSeasonEpisodesCarryOwnIDAndAirDate(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		switch r.URL.Path {
		case "/tv/10/season/1":
			_, _ = w.Write([]byte(`{"season_number":1,"episodes":[
				{"id":62085,"episode_number":1,"season_number":1,"name":"Pilot","air_date":"2008-01-20"},
				{"id":62086,"episode_number":2,"season_number":1,"name":"Twee","air_date":""},
				{"id":62087,"episode_number":3,"season_number":1,"name":"Drie","air_date":"2008-02-31"},
				{"id":-5,"episode_number":4,"season_number":1,"name":"Vier","air_date":null},
				{"id":70000,"episode_number":5,"season_number":2,"name":"Verdwaald","air_date":"2009-03-08"}]}`))
		case "/tv/10/season/2":
			_, _ = w.Write([]byte(`{"season_number":3,"episodes":[{"id":1,"episode_number":1,"air_date":"2010-01-01"}]}`))
		default:
			http.NotFound(w, r)
		}
	}))
	defer srv.Close()

	c := fastClient(t, srv.URL, srv.URL)
	got, err := c.SeasonEpisodes(context.Background(), 10, 1)
	if err != nil {
		t.Fatal(err)
	}
	want := []SeasonEpisode{
		{Number: 1, Name: "Pilot", ID: 62085, AirDate: "2008-01-20"},
		{Number: 2, Name: "Twee", ID: 62086},
		{Number: 3, Name: "Drie", ID: 62087},
		{Number: 4, Name: "Vier"},
	}
	if len(got) != len(want) {
		t.Fatalf("SeasonEpisodes = %+v", got)
	}
	for i := range want {
		if got[i] != want[i] {
			t.Errorf("aflevering %d = %+v, verwacht %+v", i, got[i], want[i])
		}
	}
	if list, err := c.SeasonEpisodes(context.Background(), 10, 2); err == nil {
		t.Fatalf("een antwoord over seizoen 3 op de vraag naar seizoen 2 hoort een fout te zijn, kreeg %+v", list)
	}
}
