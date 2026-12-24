package main

import (
	"context"
	"io"
	"log/slog"
	"os"
	"path/filepath"
	"runtime"
	"testing"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/api"
	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/fswatch"
	"github.com/edde746/plezy/pleya_server/internal/jobs"
	"github.com/edde746/plezy/pleya_server/internal/migrate"
	"github.com/edde746/plezy/pleya_server/internal/testsupport"
)

// Een nieuw mediabestand zet precies één scanjob voor zijn bibliotheek in de
// bestaande wachtrij, en een tweede bestand zolang die job wacht geen tweede.
// Een bibliotheek waarvan de periodieke ronde uit staat wordt niet bewaakt.
func TestNewMediaFileQueuesOneScanJobForItsLibrary(t *testing.T) {
	if runtime.GOOS != "linux" {
		t.Skip("inotify is er alleen op Linux")
	}
	pool := testsupport.Pool(t)
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	if _, err := migrate.Run(ctx, pool, nil); err != nil {
		t.Fatalf("migreren: %v", err)
	}
	log := slog.New(slog.NewTextHandler(io.Discard, nil))
	store := catalog.NewStore(pool)

	base, err := filepath.EvalSymlinks(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	watchedRoot, manualRoot := filepath.Join(base, "films"), filepath.Join(base, "handmatig")
	for _, dir := range []string{watchedRoot, manualRoot} {
		if err := os.Mkdir(dir, 0o755); err != nil {
			t.Fatal(err)
		}
	}
	watched, err := store.CreateLibrary(ctx, "Films", "movies", []string{watchedRoot})
	if err != nil {
		t.Fatal(err)
	}
	if _, err := store.CreateLibrary(ctx, "Handmatig", "movies", []string{manualRoot}); err != nil {
		t.Fatal(err)
	}
	// De globale ronde staat uit (interval 0). Alleen "Films" heeft een eigen
	// interval en wordt dus nog automatisch gescand.
	hour := 3600
	if _, err := store.UpdateLibrary(ctx, watched.ID, catalog.LibraryUpdate{ScanIntervalSet: true, ScanIntervalSeconds: &hour}); err != nil {
		t.Fatal(err)
	}

	runner := jobs.New(jobs.Options{Pool: pool, Logger: log})
	opts := watchOptions(runner, store, []string{base}, 0, log)
	opts.Quiet = 100 * time.Millisecond

	// De wachter is klaar met opzetten zodra zijn eerste Roots-aanroep terug is
	// en de watches liggen; die volgorde is binnen één goroutine vast.
	synced := make(chan struct{}, 1)
	roots := opts.Roots
	calls := 0
	opts.Roots = func(ctx context.Context) ([]fswatch.Root, error) {
		calls++
		if calls == 2 {
			synced <- struct{}{}
		}
		return roots(ctx)
	}
	opts.Refresh = 50 * time.Millisecond
	done := make(chan struct{})
	go func() { defer close(done); fswatch.Run(ctx, opts) }()
	select {
	case <-synced:
	case <-done:
		t.Skip("bestandsbewaking is hier niet beschikbaar")
	case <-time.After(5 * time.Second):
		t.Fatal("de wachter kwam niet op")
	}

	scanJobs := func() (count int, library, trigger string) {
		t.Helper()
		if err := pool.QueryRow(ctx, `
			SELECT count(*), coalesce(max(args->>'library_id'), ''), coalesce(max(args->>'trigger'), '')
			FROM jobs WHERE kind = $1`, api.JobScanLibrary).Scan(&count, &library, &trigger); err != nil {
			t.Fatal(err)
		}
		return count, library, trigger
	}

	if err := os.WriteFile(filepath.Join(manualRoot, "Niet (2020).mkv"), []byte("x"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(watchedRoot, "Wel (2020).mkv"), []byte("x"), 0o644); err != nil {
		t.Fatal(err)
	}
	deadline := time.Now().Add(5 * time.Second)
	for {
		if n, _, _ := scanJobs(); n > 0 {
			break
		}
		if time.Now().After(deadline) {
			t.Fatal("een nieuw mediabestand gaf geen scanjob")
		}
		time.Sleep(20 * time.Millisecond)
	}

	// De job wacht (er draait hier geen runner). Een tweede bestand mag er geen
	// tweede naast zetten.
	if err := os.WriteFile(filepath.Join(watchedRoot, "Nog een (2021).mkv"), []byte("x"), 0o644); err != nil {
		t.Fatal(err)
	}
	time.Sleep(500 * time.Millisecond)
	count, library, trigger := scanJobs()
	if count != 1 || library != watched.ID.String() || trigger != "schedule" {
		t.Fatalf("scanjobs=%d library=%q trigger=%q, verwacht één job voor %s met trigger schedule",
			count, library, trigger, watched.ID)
	}

	// Die geweigerde aanvraag is niet vergeten: zodra de eerste job weg is
	// (hier: verwijderd, alsof de scan klaar is) komt er alsnog een ronde voor
	// het tweede bestand, dat de eerste scan gemist kan hebben.
	if _, err := pool.Exec(ctx, `DELETE FROM jobs WHERE kind = $1`, api.JobScanLibrary); err != nil {
		t.Fatal(err)
	}
	deadline = time.Now().Add(5 * time.Second)
	for {
		if n, _, _ := scanJobs(); n == 1 {
			break
		}
		if time.Now().After(deadline) {
			t.Fatal("de geweigerde aanvraag is na het vrijkomen van de wachtrij niet herhaald")
		}
		time.Sleep(20 * time.Millisecond)
	}
	cancel()
	<-done
}
