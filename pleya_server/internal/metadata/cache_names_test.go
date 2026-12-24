package metadata

import (
	"context"
	"os"
	"path/filepath"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/id"
)

// De naam van een cachebestand komt uit de database. Een rij die iets anders
// dan een kale bestandsnaam draagt, mag de ronde nooit een bestand buiten de
// cachemap laten opruimen: niet bij het vervangen van een afbeelding en niet
// bij het herstellen van de cache.
func TestCacheRowNeverRemovesAFileOutsideTheCache(t *testing.T) {
	base := t.TempDir()
	cache := filepath.Join(base, "cache")
	outside := filepath.Join(base, "config", "sleutel")
	for _, dir := range []string{filepath.Join(cache, "artwork"), filepath.Dir(outside)} {
		if err := os.MkdirAll(dir, 0o755); err != nil {
			t.Fatal(err)
		}
	}
	if err := os.WriteFile(outside, []byte("blijft"), 0o600); err != nil {
		t.Fatal(err)
	}
	year := 1979
	alien := catalog.MetadataTarget{ID: id.New(), Kind: "movie", Title: "Alien", Year: &year}
	tampered := catalog.ProviderArtwork{ID: id.New(), ItemID: alien.ID, Kind: "poster", Provider: ProviderTMDB,
		SourceRef: "/oud.jpg", FileName: "../../config/sleutel"}

	t.Run("vervangen", func(t *testing.T) {
		st := newFakeStore(alien)
		st.art[alien.ID.String()+"poster"] = tampered
		prov := &fakeProvider{results: map[string][]SearchResult{"Alien": {{ID: 348, Title: "Alien", Year: 1979}}}}
		stats, err := testRunner(st, prov, cache).Round(context.Background())
		if err != nil || stats.Matched != 1 {
			t.Fatalf("ronde: %+v %v", stats, err)
		}
		if got := st.art[alien.ID.String()+"poster"].FileName; !catalog.CacheFileName(got) {
			t.Errorf("de nieuwe rij draagt geen cachenaam: %q", got)
		}
		if _, err := os.Stat(outside); err != nil {
			t.Fatalf("een bestand buiten de cachemap is opgeruimd: %v", err)
		}
	})

	t.Run("herstellen", func(t *testing.T) {
		st := newFakeStore()
		st.art[alien.ID.String()+"poster"] = tampered
		if err := testRunner(st, &fakeProvider{}, cache).repairCache(context.Background()); err != nil {
			t.Fatal(err)
		}
		if len(st.art) != 0 {
			t.Error("een rij die niet naar de cache wijst hoort opnieuw opgehaald te worden")
		}
		if _, err := os.Stat(outside); err != nil {
			t.Fatalf("een bestand buiten de cachemap is opgeruimd: %v", err)
		}
	})
}

func TestCacheFileNameAcceptsOnlyABareName(t *testing.T) {
	for _, name := range []string{"a.jpg", "0198-7f.webp", ".incoming-1"} {
		if !catalog.CacheFileName(name) {
			t.Errorf("%q hoort een cachenaam te zijn", name)
		}
	}
	for _, name := range []string{"", ".", "..", "../a.jpg", "sub/a.jpg", "/etc/a.jpg", `sub\a.jpg`, "a\x00.jpg"} {
		if catalog.CacheFileName(name) {
			t.Errorf("%q is geen cachenaam", name)
		}
	}
}
