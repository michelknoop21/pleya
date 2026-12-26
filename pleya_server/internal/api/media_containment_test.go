package api_test

import (
	"context"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/api"
	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/ffprobe"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/testsupport"
	"github.com/edde746/plezy/pleya_server/internal/transcode"
)

// replaceWithLink zet een koppeling op de plek van een al gecatalogiseerd
// bestand, zoals een rij van vóór deze grens eruitziet.
func replaceWithLink(t *testing.T, name, target string) {
	t.Helper()
	if err := os.Remove(name); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(target, name); err != nil {
		t.Fatal(err)
	}
}

// K rij 10: geen enkele route levert iets van buiten de bibliotheek, ook niet
// voor een rij die al in de catalogus staat. Het bestand buiten is in elk geval
// geldig in zijn soort, zodat alleen de grens de weigering kan verklaren.
func TestNoRouteServesAFileOutsideTheLibrary(t *testing.T) {
	cache := t.TempDir()
	e, m := transcodeEnv(t, 4, withArtwork(cache), func(o *api.Options) {
		o.Prober = ffprobe.New("ffprobe", time.Minute)
	})
	film, filmPath := e.moviePath("Grease")
	dir := filepath.Dir(filmPath)
	srt, poster := filepath.Join(dir, "Grease (1978).nld.srt"), filepath.Join(dir, "poster.jpg")
	testsupport.MakeImage(t, poster, 1000, 1500)
	e.rescan()
	film = e.findMovie("Grease")

	outside := t.TempDir()
	testsupport.MakeVideo(t, filepath.Join(outside, "film.mkv"), 1)
	testsupport.WriteFile(t, filepath.Join(outside, "tekst.srt"), "1\n00:00:01,000 --> 00:00:02,000\nvan buiten\n")
	testsupport.MakeImage(t, filepath.Join(outside, "beeld.jpg"), 1000, 1500)

	var subtitle string
	for _, s := range film.Versions[0].SubtitleStreams {
		if s.IsExternal && s.URL != nil {
			subtitle = *s.URL
		}
	}
	var posterID string
	if err := e.pool.QueryRow(context.Background(),
		`SELECT id FROM media_files WHERE item_id = $1 AND role = 'artwork'`, film.ID).Scan(&posterID); err != nil || subtitle == "" {
		t.Fatalf("fixture: ondertitel %q, poster %v", subtitle, err)
	}
	ready := e.startDownload(film.ID)
	e.runDigest(ready.ID)

	ranged := func(r *http.Request) { r.Header.Set("Range", "bytes=0-9") }
	routes := []struct {
		name string
		do   func() *httptest.ResponseRecorder
		ok   int
	}{
		{"stream", func() *httptest.ResponseRecorder {
			return e.do(http.MethodGet, "/pleya/v1/stream/"+film.Versions[0].ID, nil)
		}, 200},
		{"stream met range", func() *httptest.ResponseRecorder {
			return e.do(http.MethodGet, "/pleya/v1/stream/"+film.Versions[0].ID, nil, ranged)
		}, 206},
		{"stream HEAD", func() *httptest.ResponseRecorder {
			return e.do(http.MethodHead, "/pleya/v1/stream/"+film.Versions[0].ID, nil)
		}, 200},
		{"download", func() *httptest.ResponseRecorder {
			return e.do(http.MethodGet, "/pleya/v1/downloads/"+ready.ID+"/file", nil, ranged)
		}, 206},
		{"ondertitel", func() *httptest.ResponseRecorder { return e.do(http.MethodGet, subtitle, nil) }, 200},
		{"poster", func() *httptest.ResponseRecorder { return e.do(http.MethodGet, "/pleya/v1/artwork/"+posterID, nil) }, 200},
		{"poster verkleind", func() *httptest.ResponseRecorder {
			return e.do(http.MethodGet, "/pleya/v1/artwork/"+posterID+"?width=300", nil)
		}, 200},
		{"omzetting", func() *httptest.ResponseRecorder {
			return e.do(http.MethodPost, "/pleya/v1/playback/plan", map[string]any{"item_id": film.ID, "capabilities": vp9Only()})
		}, 200},
	}

	for _, r := range routes {
		if rec := r.do(); rec.Code != r.ok {
			t.Fatalf("%s werkt al niet zonder koppeling: %d %s", r.name, rec.Code, rec.Body.String())
		}
	}

	// Koppelingen binnen de bibliotheek, relatief en absoluut: alles blijft werken.
	// De bytes verhuizen mee, dus ook de download hoort nog bij hetzelfde bestand.
	for name, target := range map[string]string{filmPath: "echt/film.mkv", srt: filepath.Join(dir, "echt", "tekst.srt"), poster: filepath.Join(dir, "echt", "beeld.jpg")} {
		real := target
		if !filepath.IsAbs(real) {
			real = filepath.Join(dir, target)
		}
		if err := os.MkdirAll(filepath.Dir(real), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.Rename(name, real); err != nil {
			t.Fatal(err)
		}
		if err := os.Symlink(target, name); err != nil {
			t.Fatal(err)
		}
	}
	for _, r := range routes {
		if rec := r.do(); rec.Code != r.ok {
			t.Errorf("%s via een koppeling binnen de bibliotheek: %d %s", r.name, rec.Code, rec.Body.String())
		}
	}

	replaceWithLink(t, filmPath, filepath.Join(outside, "film.mkv"))
	replaceWithLink(t, srt, filepath.Join(outside, "tekst.srt"))
	replaceWithLink(t, poster, filepath.Join(outside, "beeld.jpg"))
	sessions := len(m.List())
	for _, r := range routes {
		rec := r.do()
		if rec.Code != http.StatusConflict {
			t.Errorf("%s: %d, verwacht 409: %.200s", r.name, rec.Code, rec.Body.String())
			continue
		}
		if r.name != "stream HEAD" && !strings.Contains(rec.Body.String(), "playback.version_unavailable") {
			t.Errorf("%s: %s", r.name, rec.Body.String())
		}
		if strings.Contains(rec.Body.String(), outside) {
			t.Errorf("%s noemt het doel: %s", r.name, rec.Body.String())
		}
	}
	if n := len(m.List()); n != sessions {
		t.Errorf("er startte een omzetting van een bestand buiten de bibliotheek (%d -> %d)", sessions, n)
	}
	for _, line := range e.logs.snapshot() {
		if strings.Contains(line.message+line.attrs["error"], outside) {
			t.Errorf("het log noemt het doel: %+v", line)
		}
	}

	// Een nieuwe download van zo'n bestand wordt nooit klaargezet.
	late := e.startDownload(film.ID)
	e.runDigest(late.ID)
	var got api.DownloadWire
	e.getJSON("/pleya/v1/downloads/"+late.ID, "", http.StatusOK, &got)
	if got.Status != "failed" {
		t.Errorf("download van buiten de bibliotheek staat op %q", got.Status)
	}
}

func TestEmbeddedSubtitleIsNotReadFromOutsideTheLibrary(t *testing.T) {
	e, streamID, _ := embeddedSubtitleEnvWith(t, transcode.Options{FFmpegPath: "ffmpeg", Dir: t.TempDir(), Max: 1})
	_, filmPath := e.moviePath("Grease")
	outside := filepath.Join(t.TempDir(), "film.mkv")
	if err := os.Rename(filmPath, outside); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(outside, filmPath); err != nil {
		t.Fatal(err)
	}
	rec := e.do(http.MethodGet, "/pleya/v1/subtitles/"+streamID, nil)
	if rec.Code != http.StatusBadGateway || strings.Contains(rec.Body.String(), "acceptance caption") {
		t.Fatalf("ingebed spoor van buiten: %d %s", rec.Code, rec.Body.String())
	}
}

func TestLocalArtworkPinDoesNotReadOutsideTheLibrary(t *testing.T) {
	e := newEnv(t, withCacheDir(t.TempDir()))
	e.setup(e.putSetupCode())
	film, filmPath := e.moviePath("Grease")
	poster := filepath.Join(filepath.Dir(filmPath), "poster.jpg")
	testsupport.MakeImage(t, poster, 40, 60)
	e.rescan()
	available := func() (n int) {
		for _, c := range pinChoices(t, e, "/pleya/v1/items/"+film.ID).Candidates {
			if c.Source == "local" && c.Available {
				n++
			}
		}
		return n
	}
	if available() != 1 {
		t.Fatal("de lokale poster is niet te kiezen")
	}
	outside := filepath.Join(t.TempDir(), "beeld.jpg")
	testsupport.MakeImage(t, outside, 40, 60)
	replaceWithLink(t, poster, outside)
	if available() != 0 {
		t.Fatal("een beeld van buiten de bibliotheek is te kiezen als poster")
	}
}

// Een root die zelf een koppeling is, blijft binnen de mount van de beheerder of
// levert niets.
func TestLibraryRootLinkedOutsideTheMountServesNothing(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	film, _ := e.moviePath("Grease")
	version := mustID(t, film.Versions[0].ID)
	store := catalog.NewStore(e.pool).WithMounts([]string{e.root})
	open := func() error {
		file, _, err := store.StreamFile(context.Background(), version)
		if err != nil {
			t.Fatal(err)
		}
		f, err := file.Source.Open()
		if err == nil {
			f.Close()
		}
		return err
	}
	if err := open(); err != nil {
		t.Fatal(err)
	}
	root := filepath.Join(e.root, "films")
	moved := filepath.Join(t.TempDir(), "films")
	if err := os.Rename(root, moved); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(moved, root); err != nil {
		t.Fatal(err)
	}
	if err := open(); err == nil {
		t.Fatal("een root die de mount verlaat levert nog bytes")
	}
}

// Een nieuwe of gewijzigde bibliotheek krijgt geen root die als koppeling de
// mount verlaat. Een koppeling binnen de mount mag, en een map die er nu niet is
// ook: dat zegt niets over waar hij heen wijst.
func TestLinkedLibraryRootMustStayInTheMount(t *testing.T) {
	mount, outside := t.TempDir(), t.TempDir()
	e := newEnv(t, func(o *api.Options) { o.MediaRoots = []string{mount} })
	e.setup(e.putSetupCode())
	if err := os.Mkdir(filepath.Join(mount, "echt"), 0o755); err != nil {
		t.Fatal(err)
	}
	for name, target := range map[string]string{"binnen": "echt", "buiten": outside} {
		if err := os.Symlink(target, filepath.Join(mount, name)); err != nil {
			t.Fatal(err)
		}
	}
	lib := e.createLibraryViaAPI(t, "Binnen", "movies", []string{filepath.Join(mount, "binnen")})
	e.createLibraryViaAPI(t, "Later", "movies", []string{filepath.Join(mount, "later")})

	roots := []string{filepath.Join(mount, "buiten")}
	for _, rec := range []*httptest.ResponseRecorder{
		e.do(http.MethodPost, "/pleya/v1/libraries", map[string]any{"title": "Buiten", "kind": "movies", "root_paths": roots}),
		e.do(http.MethodPatch, "/pleya/v1/libraries/"+lib.ID, map[string]any{"root_paths": roots}),
	} {
		e.expectCode(rec, api.CodeStorageRootNotOffered)
		if strings.Contains(rec.Body.String(), outside) {
			t.Errorf("het antwoord noemt het doel: %s", rec.Body.String())
		}
	}
}

// Een afbeelding van een provider komt uit de cachemap en nergens anders
// vandaan, ook als de rij in de database iets anders zegt. Dat geldt voor elke
// soort, het titellogo inbegrepen.
func TestProviderArtworkStaysInsideTheCache(t *testing.T) {
	testsupport.HasFFmpeg(t)
	base := t.TempDir()
	cache, beside := filepath.Join(base, "cache"), filepath.Join(base, "config")
	for _, dir := range []string{filepath.Join(cache, "artwork", "sub"), beside} {
		if err := os.MkdirAll(dir, 0o755); err != nil {
			t.Fatal(err)
		}
	}
	const secret = "NIET-VOOR-DE-CLIENT"
	testsupport.WriteFile(t, filepath.Join(beside, "geheim.jpg"), secret)
	testsupport.WriteFile(t, filepath.Join(cache, "artwork", "sub", "dieper.jpg"), secret)
	testsupport.MakeImage(t, filepath.Join(cache, "artwork", "echt.jpg"), 40, 60)
	if err := os.Symlink(filepath.Join(beside, "geheim.jpg"), filepath.Join(cache, "artwork", "koppeling.jpg")); err != nil {
		t.Fatal(err)
	}

	e := newEnv(t, withCacheDir(cache))
	e.setup(e.putSetupCode())
	grease := e.findMovie("Grease")
	get := func(kind, name string) *httptest.ResponseRecorder {
		t.Helper()
		art := id.New()
		if _, err := e.pool.Exec(context.Background(), `DELETE FROM provider_artwork WHERE item_id = $1 AND kind = $2`, grease.ID, kind); err != nil {
			t.Fatal(err)
		}
		if _, err := e.pool.Exec(context.Background(), `
			INSERT INTO provider_artwork (id, item_id, kind, provider, source_ref, file_name, sha256)
			VALUES ($1, $2, $3, 'tmdb', '/x.jpg', $4, 'x')`, art, grease.ID, kind, name); err != nil {
			t.Fatal(err)
		}
		return e.do(http.MethodGet, "/pleya/v1/artwork/"+art.String(), nil)
	}

	for _, kind := range []string{"poster", "backdrop", "logo"} {
		if rec := get(kind, "echt.jpg"); rec.Code != http.StatusOK {
			t.Fatalf("%s: een gewone cachenaam hoort te leveren: %d %s", kind, rec.Code, rec.Body.String())
		}
		for _, name := range []string{
			"../../config/geheim.jpg",
			filepath.Join(beside, "geheim.jpg"),
			"sub/dieper.jpg",
			"sub/../../../config/geheim.jpg",
			"..",
			"",
		} {
			rec := get(kind, name)
			if rec.Code != http.StatusNotFound || strings.Contains(rec.Body.String(), secret) {
				t.Errorf("%s met naam %q: %d %s", kind, name, rec.Code, rec.Body.String())
			}
		}
		// Een kale naam die als koppeling de cachemap verlaat levert ook niets.
		rec := get(kind, "koppeling.jpg")
		if rec.Code == http.StatusOK || strings.Contains(rec.Body.String(), secret) || strings.Contains(rec.Body.String(), beside) {
			t.Errorf("%s via een koppeling in de cachemap: %d %s", kind, rec.Code, rec.Body.String())
		}
	}
}

// Wie een bibliotheek niet mag zien, hoort ook niet dat een versie daarin
// bestaat: een versie uit meer bestanden antwoordt voor hem hetzelfde als een
// versie die er niet is. Wie de bibliotheek wel mag zien, krijgt de echte reden.
func TestMultifileVersionIsNotFoundWithoutLibraryAccess(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0]
	if _, err := e.pool.Exec(context.Background(), `
		INSERT INTO media_files (id, storage_location_id, item_id, version_id, role, relative_path, size_bytes, mtime_unix, generation, part_index)
		SELECT $1, storage_location_id, item_id, version_id, role, relative_path || '.cd2', size_bytes, mtime_unix, generation, 2
		FROM media_files WHERE version_id = $2 AND role = 'media' LIMIT 1`, id.New(), version.ID); err != nil {
		t.Fatal(err)
	}
	if rec := e.do(http.MethodGet, "/pleya/v1/stream/"+version.ID, nil); rec.Code != http.StatusConflict {
		t.Fatalf("met recht hoort de reden te komen: %d %s", rec.Code, rec.Body.String())
	} else {
		e.expectCode(rec, api.CodeVersionMultifile)
	}

	outsider := asUser(e.tokenFor(e.createUser("member", "buitenstaander")))
	existing := e.do(http.MethodGet, "/pleya/v1/stream/"+version.ID, nil, outsider)
	missing := e.do(http.MethodGet, "/pleya/v1/stream/"+id.New().String(), nil, outsider)
	if existing.Code != http.StatusNotFound || missing.Code != http.StatusNotFound {
		t.Fatalf("zonder recht: bestaand %d %s, ontbrekend %d", existing.Code, existing.Body.String(), missing.Code)
	}
	if existing.Body.String() != missing.Body.String() {
		t.Errorf("de antwoorden verschillen:\n%s\n%s", existing.Body.String(), missing.Body.String())
	}
}

// Een bestandsrij is geen bewijs: een pad in de database dat uit de
// bibliotheekroot klimt, levert over de API niets, ook niet aan de eigenaar.
func TestDatabaseRowThatClimbsOutOfTheRootServesNothing(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	film, _ := e.moviePath("Grease")
	const secret = "NIET-VOOR-DE-CLIENT"
	testsupport.WriteFile(t, filepath.Join(e.root, "naast.mkv"), secret)
	outside := filepath.Join(t.TempDir(), "buiten.mkv")
	testsupport.WriteFile(t, outside, secret)

	if rec := e.do(http.MethodGet, "/pleya/v1/stream/"+film.Versions[0].ID, nil); rec.Code != http.StatusOK {
		t.Fatalf("de gewone rij hoort te leveren: %d", rec.Code)
	}
	for _, rel := range []string{"../naast.mkv", "Grease (1978)/../../naast.mkv", outside, "../../../../../../../.." + outside} {
		if _, err := e.pool.Exec(context.Background(),
			`UPDATE media_files SET relative_path = $2 WHERE version_id = $1 AND role = 'media'`, film.Versions[0].ID, rel); err != nil {
			t.Fatal(err)
		}
		rec := e.do(http.MethodGet, "/pleya/v1/stream/"+film.Versions[0].ID, nil)
		if rec.Code == http.StatusOK || rec.Code == http.StatusPartialContent || strings.Contains(rec.Body.String(), secret) {
			t.Errorf("rij met pad %q: %d %.80s", rel, rec.Code, rec.Body.String())
		}
		if strings.Contains(rec.Body.String(), filepath.Dir(outside)) {
			t.Errorf("het antwoord op %q noemt het doel: %s", rel, rec.Body.String())
		}
	}
}
