package main

import (
	"bytes"
	"context"
	"io"
	"log/slog"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/api"
	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/config"
	"github.com/edde746/plezy/pleya_server/internal/ffprobe"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/jobs"
	"github.com/edde746/plezy/pleya_server/internal/mediafile"
	"github.com/edde746/plezy/pleya_server/internal/metadata"
	"github.com/edde746/plezy/pleya_server/internal/migrate"
	"github.com/edde746/plezy/pleya_server/internal/scanner"
	"github.com/edde746/plezy/pleya_server/internal/testsupport"
)

// De grens van de mediamappen werkt alleen als main hem aan elke lezer geeft.
// Deze test bouwt de drie lezers met dezelfde functies als main en biedt ze een
// bibliotheek aan waarvan de root buiten de mediamappen ligt, zoals een oude
// rij of een teruggezette back-up dat kan zijn. Valt de bedrading bij een van
// de drie weg, dan leest die lezer de root gewoon en is de test rood.
func TestEveryMediaReaderGetsTheMounts(t *testing.T) {
	if !testsupport.HasFFmpeg(t) {
		t.Skip("ffmpeg ontbreekt")
	}
	pool := testsupport.Pool(t)
	ctx := context.Background()
	if _, err := migrate.Run(ctx, pool, nil); err != nil {
		t.Fatalf("migreren: %v", err)
	}
	quiet := slog.New(slog.NewTextHandler(io.Discard, nil))
	prober := ffprobe.New("ffprobe", time.Minute)

	base := t.TempDir()
	mount, elsewhere := filepath.Join(base, "media"), filepath.Join(base, "elders")
	if err := os.MkdirAll(mount, 0o755); err != nil {
		t.Fatal(err)
	}
	const rel = "Oud (2001)/Oud (2001).mkv"
	testsupport.MakeVideo(t, filepath.Join(elsewhere, rel), 1)
	testsupport.WriteFile(t, filepath.Join(elsewhere, "Oud (2001)", "movie.nfo"), "<movie><plot>van elders</plot></movie>")

	// De rij ontstaat buiten de grens om, met een scanner zonder mediamappen.
	lib, err := catalog.NewStore(pool).CreateLibrary(ctx, "Oud", "movies", []string{elsewhere})
	if err != nil {
		t.Fatal(err)
	}
	open := scanner.New(scanner.Options{Store: catalog.NewStore(pool), Prober: prober, Logger: quiet, Concurrency: 1})
	if _, err := open.ScanLibraryRun(ctx, lib, "manual", id.Nil); err != nil {
		t.Fatal(err)
	}
	var version id.ID
	if err := pool.QueryRow(ctx, `SELECT version_id FROM media_files WHERE role = 'media' AND relative_path = $1`, rel).Scan(&version); err != nil {
		t.Fatalf("de opzet heeft geen bestandsrij opgeleverd: %v", err)
	}
	target := catalog.MetadataTarget{Kind: "movie", MediaRoot: elsewhere, MediaPath: rel}
	if r, err := (metadata.FSSidecar{}).ReadChecked(target); err != nil || r == nil {
		t.Fatalf("de opzet heeft geen leesbare .nfo opgeleverd: %+v %v", r, err)
	}

	cfg := &config.Config{MediaDirs: []string{mount}, JobWorkers: 1}
	store, _ := openStores(pool, cfg)

	t.Run("catalogus", func(t *testing.T) {
		file, _, err := store.StreamFile(ctx, version)
		if err != nil {
			t.Fatal(err)
		}
		f, err := file.Source.Open()
		if err == nil {
			f.Close()
		}
		if !mediafile.Refused(err) {
			t.Fatalf("de catalogus opende een bestand buiten de mediamappen: %v", err)
		}
	})

	t.Run("scanner", func(t *testing.T) {
		testsupport.MakeVideo(t, filepath.Join(elsewhere, "Nieuw (2002)", "Nieuw (2002).mkv"), 1)
		sc := scanner.New(scannerOptions(cfg, store, prober, quiet))
		_, _ = sc.ScanLibraryRun(ctx, lib, "manual", id.Nil) // een geweigerde root mag als fout terugkomen
		var n int
		if err := pool.QueryRow(ctx, `SELECT count(*) FROM media_files WHERE relative_path LIKE 'Nieuw%'`).Scan(&n); err != nil {
			t.Fatal(err)
		}
		if n != 0 {
			t.Fatalf("de scanner nam %d bestand(en) op uit een root buiten de mediamappen", n)
		}
	})

	t.Run("nfo", func(t *testing.T) {
		r, err := mediaSidecar(cfg).ReadChecked(target)
		if r != nil || !mediafile.Refused(err) {
			t.Fatalf("de .nfo buiten de mediamappen werd gelezen: %+v %v", r, err)
		}
	})

	t.Run("opstartmelding", func(t *testing.T) {
		var buf bytes.Buffer
		if n := warnRootsOutsideMounts(ctx, store, cfg, slog.New(slog.NewTextHandler(&buf, nil))); n != 1 {
			t.Fatalf("%d roots gemeld, verwacht 1", n)
		}
		if !strings.Contains(buf.String(), "level=WARN") || !strings.Contains(buf.String(), elsewhere) {
			t.Fatalf("de melding noemt de root niet: %s", buf.String())
		}
		if !strings.Contains(buf.String(), "ligt niet binnen een mediamap") {
			t.Fatalf("de melding noemt de oorzaak niet: %s", buf.String())
		}
		inside := &config.Config{MediaDirs: []string{base}}
		if n := warnRootsOutsideMounts(ctx, store, inside, quiet); n != 0 {
			t.Fatalf("een root binnen de mediamap werd gemeld (%d)", n)
		}
	})

	// Een root die de server niet opent, meet hij ook niet: de bestaande meting
	// blijft staan.
	t.Run("meting", func(t *testing.T) {
		if err := store.UpdateStorageLocationMeasurement(ctx, elsewhere, "nepfs", true, "measured"); err != nil {
			t.Fatal(err)
		}
		if err := storageRecheckHandler(store, cfg, quiet)(ctx, jobs.Job{Kind: api.JobStorageRecheckRoots}); err != nil {
			t.Fatal(err)
		}
		var fsType string
		if err := pool.QueryRow(ctx, `SELECT coalesce(fs_type, '') FROM storage_locations WHERE root_path = $1`, elsewhere).Scan(&fsType); err != nil {
			t.Fatal(err)
		}
		if fsType != "nepfs" {
			t.Fatalf("de geweigerde root is opnieuw gemeten: fs_type = %q", fsType)
		}
	})

	// Het tweede geval heeft een eigen melding met een eigen oplossing: de root
	// staat zelf als mediamap opgegeven en is een koppeling.
	t.Run("opstartmelding bij een root die mediamap en koppeling is", func(t *testing.T) {
		link := filepath.Join(base, "koppeling")
		if err := os.Symlink(mount, link); err != nil {
			t.Fatal(err)
		}
		if _, err := store.CreateLibrary(ctx, "Gekoppeld", "movies", []string{link}); err != nil {
			t.Fatal(err)
		}
		var buf bytes.Buffer
		linked := &config.Config{MediaDirs: []string{elsewhere, link}}
		if n := warnRootsOutsideMounts(ctx, store, linked, slog.New(slog.NewTextHandler(&buf, nil))); n != 1 {
			t.Fatalf("%d roots gemeld, verwacht 1: %s", n, buf.String())
		}
		if !strings.Contains(buf.String(), "is zelf een mediamap en is een koppeling") || !strings.Contains(buf.String(), "het echte pad") {
			t.Fatalf("de melding geeft niet het advies voor dit geval: %s", buf.String())
		}
		if strings.Contains(buf.String(), "ligt niet binnen een mediamap") {
			t.Fatalf("de melding geeft het advies van het andere geval: %s", buf.String())
		}
	})
}

// De schijfbewaking van de omzetter werkt alleen als main haar de meting geeft.
func TestTheTranscoderGetsTheDiskMeasurement(t *testing.T) {
	cfg := &config.Config{TranscodeDir: t.TempDir(), TranscodeMaxSessions: 2, TranscodeQuotaBytes: 20 << 30}
	o := transcodeOptions(cfg)
	if o.FreeSpace == nil {
		t.Fatal("de omzetter krijgt geen meting van de vrije schijfruimte")
	}
	if o.QuotaBytes != cfg.TranscodeQuotaBytes || o.Max != 2 || o.Dir != cfg.TranscodeDir {
		t.Fatalf("de grenzen uit de configuratie komen niet aan: %+v", o)
	}
	free, total, err := o.FreeSpace(cfg.TranscodeDir)
	if err != nil || total == 0 || free > total {
		t.Fatalf("de meting van een bestaande map gaf %d van %d bytes vrij, fout %v", free, total, err)
	}
	if _, _, err := o.FreeSpace(filepath.Join(cfg.TranscodeDir, "bestaat-niet")); err == nil {
		t.Fatal("de meting van een map die niet bestaat gaf geen fout")
	}
}
