package metadata

import (
	"context"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"strings"
	"sync/atomic"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"
)

// K rij 27: een kapot of vijandig providerantwoord verandert media_items niet.
//
// tmdb_test.go en tmdb_ssrf_test.go stoppen bij de client. Hier loopt de hele
// ronde: een nep-TMDB op 127.0.0.1, de echte client, de echte runner en de echte
// database. De vergelijking gaat over elke rij van media_items en over elke kolom die
// iets over de titel zegt. Buiten beeld blijft de eigen boekhouding over de lokale
// NFO (metadata_nfo_safe, sidecar_checked_at en de nfo-laag): die schrijft elke
// ronde bij en komt niet uit het antwoord van de provider.

func mediaItemsSnapshot(t *testing.T, ctx context.Context, pool *pgxpool.Pool) string {
	t.Helper()
	var rows string
	if err := pool.QueryRow(ctx, `SELECT coalesce(jsonb_agg((to_jsonb(m) - 'metadata_nfo_safe' - 'sidecar_checked_at') #- '{metadata_field_layers,nfo}' ORDER BY m.id), '[]')::text FROM media_items m`).Scan(&rows); err != nil {
		t.Fatal(err)
	}
	return rows
}

// fakeTMDB antwoordt op zoeken en details met een vaste body en telt mee.
func fakeTMDB(t *testing.T, searchType, search, detailsType, details string) (*TMDB, *atomic.Int32, *atomic.Int32) {
	t.Helper()
	var searches, detail atomic.Int32
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch {
		case strings.HasPrefix(r.URL.Path, "/search/"):
			searches.Add(1)
			w.Header().Set("Content-Type", searchType)
			_, _ = io.WriteString(w, search)
		case strings.HasPrefix(r.URL.Path, "/movie/"):
			detail.Add(1)
			w.Header().Set("Content-Type", detailsType)
			_, _ = io.WriteString(w, details)
		default:
			t.Errorf("onverwachte aanvraag %s", r.URL.Path)
		}
	}))
	t.Cleanup(srv.Close)
	return fastClient(t, srv.URL, srv.URL), &searches, &detail
}

func TestDamagedProviderAnswerLeavesMediaItemsAlone(t *testing.T) {
	const jsonType, htmlType = "application/json", "text/html"
	const html = `<html><title>Log in</title></html>`
	const details = `{"id":7,"overview":"Van de provider","genres":[{"name":"Vreemd"}]}`
	megabyte := strings.Repeat("a", 1<<20)

	for _, tc := range []struct {
		name                                     string
		searchType, search, detailsType, details string
		manual                                   bool // de keuze staat al vast, dus alleen details
		unmatched                                bool // leesbaar antwoord zonder treffer, anders een fout
	}{
		{"zoekantwoord is HTML", htmlType, html, jsonType, details, false, false},
		{"zoekantwoord is HTML met een JSON-header", jsonType, html, jsonType, details, false, false},
		{"titel van 1 MB", jsonType, `{"results":[{"id":7,"title":"` + megabyte + `","original_title":"Iets anders"}]}`, jsonType, details, false, true},
		{"titel is een pad", jsonType, `{"results":[{"id":7,"title":"/../../etc/passwd","original_title":"../../etc"}]}`, jsonType, details, false, true},
		{"details zijn HTML", jsonType, `{"results":[]}`, htmlType, html, true, false},
		{"details zijn HTML met een JSON-header", jsonType, `{"results":[]}`, jsonType, html, true, false},
		{"details van meer dan 2 MB", jsonType, `{"results":[]}`, jsonType, `{"id":7,"overview":"` + megabyte + megabyte + `"}`, true, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			store, ctx, pool, item, dir, references := publicationFixture(t)
			if tc.manual {
				// Een item met eerder gepubliceerde waarden: ook die mogen niet
				// leeglopen op een antwoord dat niets zegt.
				publishA(t, store, ctx, item, dir)
				if err := store.SetManualMatch(ctx, item, ProviderTMDB, "7"); err != nil {
					t.Fatal(err)
				}
			}
			before := mediaItemsSnapshot(t, ctx, pool)
			client, searches, detail := fakeTMDB(t, tc.searchType, tc.search, tc.detailsType, tc.details)

			st, err := testRunner(store, client, dir).Round(ctx)
			if tc.manual && detail.Load() == 0 || !tc.manual && searches.Load() == 0 {
				t.Fatalf("de ronde bereikte de provider niet: %+v %v", st, err)
			}
			want := RoundStats{Failed: 1, Manual: st.Manual}
			if tc.unmatched {
				want = RoundStats{Unmatched: 1}
			}
			if err != nil || st != want {
				t.Errorf("ronde %+v %v, verwacht %+v", st, err, want)
			}
			if after := mediaItemsSnapshot(t, ctx, pool); after != before {
				t.Fatalf("media_items is gewijzigd:\n%.600s\n%.600s", before, after)
			}
			if after := metadataReferenceSnapshot(t, ctx, pool, item); after != references {
				t.Fatal("identiteit of persoonlijke data gewijzigd")
			}
		})
	}
}

// Een afbeeldingsverwijzing die een pad naar buiten is, wordt niet opgehaald en
// niet bewaard. De tekst uit hetzelfde antwoord mag wel mee.
func TestProviderPathAsImageReferenceIsNeverStored(t *testing.T) {
	store, ctx, pool, item, dir, _ := publicationFixture(t)
	client, _, _ := fakeTMDB(t, "application/json", `{"results":[{"id":7,"title":"Fixture"}]}`,
		"application/json", `{"id":7,"overview":"Tekst","poster_path":"/../../etc/passwd","backdrop_path":"file:///etc/passwd"}`)
	if st, err := testRunner(store, client, dir).Round(ctx); err != nil || st.Matched != 1 {
		t.Fatalf("ronde: %+v %v", st, err)
	}
	var stored int
	if err := pool.QueryRow(ctx, `SELECT count(*) FROM provider_artwork WHERE item_id = $1`, item).Scan(&stored); err != nil {
		t.Fatal(err)
	}
	files, err := os.ReadDir(dir)
	if err != nil {
		t.Fatal(err)
	}
	if stored != 0 || len(files) != 0 {
		t.Fatalf("een padverwijzing leverde %d rijen en %d bestanden op", stored, len(files))
	}
}

// OPEN BEVINDING (S15.3, K rij 27): een afleveringsnaam kent geen lengtegrens. De
// provider mag een plaatshouder als "TBA" vervangen, en dan komt een naam van 1 MB
// ongewijzigd in media_items. De acceptatietest van K.2 zegt dat dat niet mag; een
// handmatige titel heeft in store_metadata_overrides.go wel een grens.
//
// Deze test legt de stand vast en keurt hem niet goed. Komt er een grens, dan wordt
// hij rood en hoort de verwachting om te draaien.
func TestMegabyteEpisodeNameReachesMediaItemsKnownGap(t *testing.T) {
	f := newEpisodeFixture(t)
	name := strings.Repeat("a", 1<<20)
	p := &episodeTestProvider{seasons: map[int][]SeasonEpisode{1: {{Number: 2, Name: name}}}}
	if _, err := testRunner(f.store, p, f.dir).Round(f.ctx); err != nil {
		t.Fatal(err)
	}
	if got := f.title(t, f.eps["TBA"]); got != name {
		t.Fatalf("de naam van 1 MB kwam niet meer aan (%d tekens): draai deze test om en sluit de bevinding", len(got))
	}
}
