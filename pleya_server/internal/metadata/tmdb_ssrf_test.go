package metadata

// De SSRF-grens van de providerclient (S22.8; K rij 28; E: "alleen vooraf
// bekende providerhosts, geen redirects naar buiten die lijst"). Elke test
// praat met een nep-TMDB op 127.0.0.1; er gaat niets naar een echte provider.

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"net"
	"net/http"
	"net/http/httptest"
	"net/netip"
	"strings"
	"sync"
	"sync/atomic"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/id"
)

// ssrfCalls roept elke operatie van de client één keer aan.
func ssrfCalls(c *TMDB) map[string]func() error {
	ctx := context.Background()
	return map[string]func() error{
		"Search":         func() error { _, err := c.Search(ctx, "movie", "x", nil); return err },
		"Details":        func() error { _, err := c.Details(ctx, "movie", 42); return err },
		"Images":         func() error { _, err := c.Images(ctx, "movie", 42); return err },
		"SeasonEpisodes": func() error { _, err := c.SeasonEpisodes(ctx, 42, 1); return err },
		"Image":          func() error { _, _, err := c.Image(ctx, "poster", "/p.jpg"); return err },
	}
}

// Geen enkele operatie volgt een redirect, welke 3xx het ook is en ook niet
// naar een pad op dezelfde host: het doel van een redirect kiest de provider,
// niet de server.
func TestGeenOperatieVolgtEenRedirect(t *testing.T) {
	var elders atomic.Int32
	other := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		elders.Add(1)
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"id":42,"results":[]}`))
	}))
	defer other.Close()

	for _, status := range []int{301, 302, 303, 307, 308} {
		for _, target := range []string{other.URL + "/intern", "http://169.254.169.254/latest/meta-data/", "/zelfde-host"} {
			var hits, gevolgd atomic.Int32
			srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				if r.URL.Path == "/zelfde-host" {
					gevolgd.Add(1)
					w.Header().Set("Content-Type", "application/json")
					_, _ = w.Write([]byte(`{"id":42,"results":[]}`))
					return
				}
				hits.Add(1)
				w.Header().Set("Location", target)
				w.WriteHeader(status)
			}))
			c := fastClient(t, srv.URL, srv.URL)
			for name, call := range ssrfCalls(c) {
				before := hits.Load()
				err := call()
				if err == nil {
					t.Errorf("%s: %d naar %s gaf geen fout", name, status, target)
				}
				if err != nil && strings.Contains(err.Error(), "sleutel123") {
					t.Errorf("%s: fout lekt de sleutel: %v", name, err)
				}
				if hits.Load() != before+1 {
					t.Errorf("%s: %d aanvragen bij %d, verwacht precies één", name, hits.Load()-before, status)
				}
			}
			srv.Close()
			if elders.Load() != 0 || gevolgd.Load() != 0 {
				t.Fatalf("redirect %d naar %s gevolgd (andere host %d, zelfde host %d)", status, target, elders.Load(), gevolgd.Load())
			}
		}
	}
}

// Wat de provider ook als verwijzing teruggeeft: een aanvraag gaat alleen naar
// de afbeeldingshost uit de constructor, onder de vaste maatmap, zonder sleutel.
func TestAfbeeldingsverwijzingVerlaatDeVasteHostNiet(t *testing.T) {
	var verboden atomic.Int32
	other := httptest.NewServer(http.HandlerFunc(func(http.ResponseWriter, *http.Request) { verboden.Add(1) }))
	defer other.Close()
	var apiHits atomic.Int32
	api := httptest.NewServer(http.HandlerFunc(func(http.ResponseWriter, *http.Request) { apiHits.Add(1) }))
	defer api.Close()

	var mu sync.Mutex
	var paths []string
	img := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		paths = append(paths, r.URL.Path)
		mu.Unlock()
		if r.URL.RawQuery != "" || r.Header.Get("Authorization") != "" {
			t.Errorf("afbeeldingshost kreeg query %q of auth %q", r.URL.RawQuery, r.Header.Get("Authorization"))
		}
		w.Header().Set("Content-Type", "image/jpeg")
		_, _ = w.Write([]byte("bytes"))
	}))
	defer img.Close()
	c := fastClient(t, api.URL, img.URL)

	otherHost := strings.TrimPrefix(other.URL, "http://")
	geweigerd := []string{
		"", "p.jpg",
		other.URL + "/x.jpg", "http://169.254.169.254/latest/meta-data/", "https://10.0.0.1/x.jpg",
		"file:///etc/passwd", "/../x.jpg", "/a/../../x.jpg", "/x.jpg?next=" + other.URL, "/x.jpg#" + other.URL,
		`/\` + otherHost + "/x.jpg", `\\` + otherHost + `\x.jpg`,
	}
	for _, ref := range geweigerd {
		if _, _, err := c.Image(context.Background(), "poster", ref); err == nil {
			t.Errorf("verwijzing %q werd geaccepteerd", ref)
		}
	}
	mu.Lock()
	if len(paths) != 0 {
		t.Errorf("een geweigerde verwijzing bereikte de afbeeldingshost: %q", paths)
	}
	paths = nil
	mu.Unlock()

	// Deze vormen zijn een geldig pad; ze mogen de host niet verleggen.
	for _, ref := range []string{"//" + otherHost + "/x.jpg", "/@" + otherHost + "/x.jpg", "/%2e%2e/x.jpg", "/x.jpg%3Fa=1"} {
		_, _, _ = c.Image(context.Background(), "poster", ref)
	}
	mu.Lock()
	defer mu.Unlock()
	if len(paths) != 4 {
		t.Fatalf("%d aanvragen op de afbeeldingshost, verwacht 4: %q", len(paths), paths)
	}
	for _, p := range paths {
		if !strings.HasPrefix(p, "/"+posterSize+"/") {
			t.Errorf("pad %q ligt buiten de maatmap", p)
		}
	}
	if verboden.Load() != 0 || apiHits.Load() != 0 {
		t.Fatalf("aanvraag buiten de afbeeldingshost: andere host %d, API-host %d", verboden.Load(), apiHits.Load())
	}
}

// De groottegrenzen: precies op de grens mag, één byte erover niet, en een
// antwoord zonder einde wordt niet verder gelezen dan de grens.
func TestGroottegrenzenVanProviderantwoorden(t *testing.T) {
	var size atomic.Int64
	var eindeloos atomic.Bool
	var geschreven atomic.Int64
	klaar := make(chan struct{})
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if strings.HasSuffix(r.URL.Path, ".jpg") {
			w.Header().Set("Content-Type", "image/jpeg")
			if eindeloos.Load() {
				defer close(klaar)
				chunk := bytes.Repeat([]byte{0xff}, 1<<20)
				for i := 0; i < 64; i++ {
					n, err := w.Write(chunk)
					geschreven.Add(int64(n))
					if err != nil {
						return
					}
				}
				return
			}
			_, _ = w.Write(bytes.Repeat([]byte{0xff}, int(size.Load())))
			return
		}
		w.Header().Set("Content-Type", "application/json")
		// Geldige JSON van precies size bytes.
		const head, tail = `{"results":[],"x":"`, `"}`
		_, _ = io.WriteString(w, head+strings.Repeat("a", int(size.Load())-len(head)-len(tail))+tail)
	}))
	defer srv.Close()
	c := fastClient(t, srv.URL, srv.URL)
	ctx := context.Background()

	size.Store(maxJSONBytes)
	if _, err := c.Search(ctx, "movie", "x", nil); err != nil {
		t.Fatalf("JSON precies op de grens geweigerd: %v", err)
	}
	size.Store(maxJSONBytes + 1)
	if _, err := c.Search(ctx, "movie", "x", nil); err == nil {
		t.Fatal("JSON boven de grens geaccepteerd")
	}
	if _, err := c.Images(ctx, "movie", 42); err == nil {
		t.Fatal("afbeeldingenlijst boven de grens geaccepteerd")
	}

	size.Store(maxImageBytes)
	if data, _, err := c.Image(ctx, "poster", "/p.jpg"); err != nil || len(data) != maxImageBytes {
		t.Fatalf("afbeelding precies op de grens: %d bytes, %v", len(data), err)
	}
	size.Store(maxImageBytes + 1)
	if data, _, err := c.Image(ctx, "poster", "/p.jpg"); err == nil || data != nil {
		t.Fatalf("afbeelding boven de grens geaccepteerd (%d bytes)", len(data))
	}
	eindeloos.Store(true)
	if data, _, err := c.Image(ctx, "backdrop", "/p.jpg"); err == nil || data != nil {
		t.Fatalf("eindeloze afbeelding geaccepteerd (%d bytes)", len(data))
	}
	// De client leest niet door voorbij de grens: de server raakt zijn 64 MiB niet kwijt.
	<-klaar
	if n := geschreven.Load(); n >= 2*maxImageBytes {
		t.Fatalf("de server kon %d bytes kwijt; de client las door voorbij de grens van %d", n, maxImageBytes)
	}
}

func TestPubliekAdresHerkentWatNooitEenProviderIs(t *testing.T) {
	for raw, want := range map[string]bool{
		"127.0.0.1": false, "127.8.9.1": false, "::1": false,
		"10.0.0.1": false, "172.16.0.1": false, "172.31.255.255": false, "192.168.1.10": false,
		"169.254.169.254": false, "fe80::1": false, "fd00::1": false, "fc00::1": false,
		"100.64.0.1": false, "100.127.255.255": false,
		"0.0.0.0": false, "::": false, "224.0.0.1": false, "ff02::1": false,
		"::ffff:127.0.0.1": false, "::ffff:169.254.169.254": false, "::ffff:10.0.0.1": false,
		"64:ff9b::a9fe:a9fe": false, "64:ff9b::7f00:1": false,
		"8.8.8.8": true, "172.32.0.1": true, "100.128.0.1": true, "2606:4700::1111": true,
		"::ffff:8.8.8.8": true, "64:ff9b::808:808": true,
		"fec0::1": false, "2002:a00:1::1": false, "2002:a9fe:a9fe::1": false,
		"64:ff9b:1::a00:1": false, "::a00:1": false,
		"0.1.2.3": false, "240.0.0.1": false, "255.255.255.255": false, "192.0.0.8": false,
		"2002:808:808::1": true, "198.18.0.1": true,
		"2001:0:4136:e378:8000:63bf:3fff:fdd2": false, "2001:db8::1": false, "100::1": false,
		"2001:4860:4860::8888": true,
	} {
		if got := publicAddress(netip.MustParseAddr(raw)); got != want {
			t.Errorf("publicAddress(%s) = %v, verwacht %v", raw, got, want)
		}
	}
	if publicAddress(netip.Addr{}) {
		t.Error("een leeg adres telt als publiek")
	}
}

// Een providerhost die naar een niet-publiek adres wijst, wordt niet gebeld:
// de client zoals productie hem bouwt weigert de nep-TMDB op 127.0.0.1, voor
// de API-host en voor de afbeeldingshost, en de sleutel komt nergens aan.
func TestProviderhostOpEenPriveAdresWordtNietGebeld(t *testing.T) {
	var hits atomic.Int32
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		hits.Add(1)
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"id":42,"results":[]}`))
	}))
	defer srv.Close()

	c := newTMDB("sleutel123", "nl-NL", srv.URL, srv.URL)
	c.gap = 0
	for name, call := range ssrfCalls(c) {
		err := call()
		if err == nil {
			t.Errorf("%s bereikte een privé-adres", name)
			continue
		}
		if strings.Contains(err.Error(), "sleutel123") {
			t.Errorf("%s: fout lekt de sleutel: %v", name, err)
		}
		if !strings.Contains(err.Error(), errNonPublicAddress.Error()) {
			t.Errorf("%s: fout noemt de adresgrens niet: %v", name, err)
		}
	}
	if hits.Load() != 0 {
		t.Fatalf("%d aanvragen kwamen aan op een privé-adres", hits.Load())
	}

	// Dezelfde server is wel bereikbaar zodra alleen de testuitzondering aan staat:
	// de weigering hierboven kwam van de adresgrens en niet van iets anders.
	c.guard.allowLoopback = true
	if _, err := c.Search(context.Background(), "movie", "x", nil); err != nil || hits.Load() != 1 {
		t.Fatalf("met de testuitzondering: %v, %d aanvragen", err, hits.Load())
	}
}

// De testuitzondering gaat alleen over loopback, en de productieclient heeft de
// grens op precies zijn twee vaste hosts.
func TestAdresgrensVanDeProductieclient(t *testing.T) {
	c := NewTMDB("sleutel", "nl-NL")
	if c.guard == nil || c.guard.allowLoopback {
		t.Fatal("productieclient zonder adresgrens of met de testuitzondering")
	}
	if len(c.guard.hosts) != 2 || !c.guard.hosts["api.themoviedb.org"] || !c.guard.hosts["image.tmdb.org"] {
		t.Fatalf("bewaakte hosts %v", c.guard.hosts)
	}
	if c.api.Scheme != "https" || c.image.Scheme != "https" {
		t.Fatalf("providerhosts niet over https: %s %s", c.api, c.image)
	}
	tr, ok := c.hc.Transport.(*http.Transport)
	if !ok || tr.DialContext == nil {
		t.Fatal("productieclient gebruikt de bewaakte transport niet")
	}
	if c.hc.CheckRedirect == nil {
		t.Fatal("productieclient volgt redirects")
	}

	g := &dialGuard{allowLoopback: true}
	for address, wantErr := range map[string]bool{
		"127.0.0.1:443": false, "[::1]:443": false,
		"169.254.169.254:80": true, "10.0.0.1:443": true, "192.168.1.1:443": true, "[fd00::1]:443": true,
		"8.8.8.8:443": false, "geen-adres": true,
	} {
		if err := g.control("tcp", address, nil); (err != nil) != wantErr {
			t.Errorf("control(%s) met testuitzondering = %v, fout verwacht %v", address, err, wantErr)
		}
	}
	if err := (&dialGuard{}).control("tcp4", "127.0.0.1:443", nil); !errors.Is(err, errNonPublicAddress) {
		t.Errorf("control zonder uitzondering liet loopback door: %v", err)
	}
}

// K rij 28: een kandidaat met een artwork-URL naar 169.254.169.254 wordt
// genegeerd en gelogd. De ronde houdt de match en de velden, haalt niets op en
// slaat geen artwork op.
func TestKandidaatMetArtworkURLNaarMetadataAdresWordtGenegeerdEnGelogd(t *testing.T) {
	const kwaad = "http://169.254.169.254/latest/meta-data/"
	var imgHits atomic.Int32
	img := httptest.NewServer(http.HandlerFunc(func(http.ResponseWriter, *http.Request) { imgHits.Add(1) }))
	defer img.Close()
	api := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		if strings.HasPrefix(r.URL.Path, "/search/") {
			_, _ = io.WriteString(w, `{"results":[{"id":348,"title":"Alien","release_date":"1979-05-25"}]}`)
			return
		}
		_, _ = fmt.Fprintf(w, `{"overview":"tekst","genres":[{"name":"Horror"}],"poster_path":%q,"backdrop_path":%q}`,
			kwaad, "//169.254.169.254/x/../../latest")
	}))
	defer api.Close()

	year := 1979
	alien := catalog.MetadataTarget{ID: id.New(), Kind: "movie", Title: "Alien", Year: &year}
	st := newFakeStore(alien)
	var logs bytes.Buffer
	r := NewRunner(st, fastClient(t, api.URL, img.URL), ProviderTMDB, t.TempDir(), slog.New(slog.NewTextHandler(&logs, nil)))

	stats, err := r.Round(context.Background())
	if err != nil {
		t.Fatal(err)
	}
	if stats.Matched != 1 || stats.ArtworkSaved != 0 || len(st.art) != 0 {
		t.Fatalf("stats %+v, artwork %d: verwacht een match zonder artwork", stats, len(st.art))
	}
	if st.applied[alien.ID].Summary != "tekst" {
		t.Fatalf("de velden van de kandidaat zijn niet toegepast: %+v", st.applied[alien.ID])
	}
	if imgHits.Load() != 0 {
		t.Fatalf("%d aanvragen voor een onbruikbare verwijzing", imgHits.Load())
	}
	if n := strings.Count(logs.String(), "afbeelding ophalen mislukt"); n != 2 {
		t.Fatalf("%d logregels over de genegeerde afbeeldingen, verwacht 2:\n%s", n, logs.String())
	}
}

// De proxy uit de omgeving staat vaak op een privé-adres en moet bereikbaar
// blijven: alleen een verbinding naar een vaste providerhost krijgt de
// adrescontrole. Een providerhost die naar 127.0.0.1 wijst, wordt geweigerd;
// hetzelfde adres als proxy (een ander doel) gaat door.
func TestAdresgrensGeldtAlleenVoorDeProviderhostsNietVoorDeProxy(t *testing.T) {
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer ln.Close()
	go func() {
		for {
			c, err := ln.Accept()
			if err != nil {
				return
			}
			c.Close()
		}
	}()
	_, port, _ := net.SplitHostPort(ln.Addr().String())
	// Een IP-literal als providerhost: geen opzoeking, dus geen DNS-vraag.
	g := &dialGuard{hosts: map[string]bool{"127.0.0.1": true}}
	ctx := context.Background()

	proxy := &dialGuard{hosts: map[string]bool{"api.themoviedb.org": true}}
	conn, err := proxy.dialContext(ctx, "tcp", ln.Addr().String())
	if err != nil {
		t.Fatalf("een proxy op een privé-adres werd geweigerd: %v", err)
	}
	conn.Close()

	if conn, err := g.dialContext(ctx, "tcp", net.JoinHostPort("127.0.0.1", port)); err == nil {
		conn.Close()
		t.Fatal("een providerhost op 127.0.0.1 werd gebeld")
	} else if !errors.Is(err, errNonPublicAddress) {
		t.Fatalf("verwacht errNonPublicAddress, kreeg %v", err)
	}
}
