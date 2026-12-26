package fswatch

import (
	"bytes"
	"context"
	"log/slog"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"sync"
	"syscall"
	"testing"
	"testing/synctest"
	"time"

	"github.com/fsnotify/fsnotify"
)

// fakeSource staat op de plek van fsnotify, zodat de tests zelf bepalen welke
// events er komen en wanneer. De tijd komt uit synctest en loopt dus niet echt.
type fakeSource struct {
	mu      sync.Mutex
	watches map[string]bool
	addErr  func(path string) error
	closed  bool
	events  chan fsnotify.Event
	errors  chan error
}

func newFake() *fakeSource {
	return &fakeSource{watches: map[string]bool{}, events: make(chan fsnotify.Event), errors: make(chan error)}
}

func (f *fakeSource) Add(path string) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.addErr != nil {
		if err := f.addErr(path); err != nil {
			return err
		}
	}
	f.watches[path] = true
	return nil
}

func (f *fakeSource) Remove(path string) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	delete(f.watches, path)
	return nil
}

func (f *fakeSource) WatchList() []string {
	f.mu.Lock()
	defer f.mu.Unlock()
	list := make([]string, 0, len(f.watches))
	for path := range f.watches {
		list = append(list, path)
	}
	return list
}

func (f *fakeSource) watched(path string) bool {
	f.mu.Lock()
	defer f.mu.Unlock()
	return f.watches[path]
}

func (f *fakeSource) Events() <-chan fsnotify.Event { return f.events }
func (f *fakeSource) Errors() <-chan error          { return f.errors }
func (f *fakeSource) Close() error {
	f.mu.Lock()
	defer f.mu.Unlock()
	f.closed = true
	f.watches = map[string]bool{}
	return nil
}

// triggers telt de aangevraagde scans per bibliotheek.
type triggers struct {
	mu     sync.Mutex
	calls  []string
	at     []time.Time
	accept bool
}

func (tr *triggers) trigger(_ context.Context, lib string) bool {
	tr.mu.Lock()
	defer tr.mu.Unlock()
	tr.calls = append(tr.calls, lib)
	tr.at = append(tr.at, time.Now())
	return tr.accept
}

func (tr *triggers) count() int {
	tr.mu.Lock()
	defer tr.mu.Unlock()
	return len(tr.calls)
}

func (tr *triggers) setAccept(v bool) {
	tr.mu.Lock()
	defer tr.mu.Unlock()
	tr.accept = v
}

// library maakt een root met een seriemap, een overgeslagen map, een koppeling
// de root uit en een koppeling naar een map met een film binnen de root.
func library(t *testing.T) (root, outside string) {
	t.Helper()
	base, err := filepath.EvalSymlinks(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	root, outside = filepath.Join(base, "films"), filepath.Join(base, "buiten")
	for _, dir := range []string{
		filepath.Join(root, "Serie", "Season 01"),
		filepath.Join(root, "@eaDir"),
		filepath.Join(root, "Kast"),
		filepath.Join(outside, "sub"),
	} {
		if err := os.MkdirAll(dir, 0o755); err != nil {
			t.Fatal(err)
		}
	}
	if err := os.Symlink(outside, filepath.Join(root, "link")); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(root, "Kast", "Oud (1999).mkv"), []byte("x"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink("Kast", filepath.Join(root, "binnen")); err != nil {
		t.Fatal(err)
	}
	return root, outside
}

// start draait Run in een synctest-bubble en wacht tot de eerste verversing de
// watches heeft gelegd.
func start(t *testing.T, ctx context.Context, src *fakeSource, tr *triggers, root string, log *slog.Logger) {
	t.Helper()
	go Run(ctx, Options{
		Roots: func(context.Context) ([]Root, error) {
			return []Root{{Library: "films", Path: root}}, nil
		},
		Trigger: tr.trigger,
		Log:     log,
		Quiet:   30 * time.Second,
		Refresh: time.Hour,
		open:    func() (source, error) { return src, nil },
	})
	synctest.Wait()
}

func TestNewMediaFileStartsOneScanAfterTheQuietPeriod(t *testing.T) {
	root, _ := library(t)
	synctest.Test(t, func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		defer cancel()
		src, tr := newFake(), &triggers{accept: true}
		start(t, ctx, src, tr, root, nil)

		began := time.Now()
		src.events <- fsnotify.Event{Name: filepath.Join(root, "Film (2020).mkv"), Op: fsnotify.Create}

		time.Sleep(29 * time.Second)
		synctest.Wait()
		if n := tr.count(); n != 0 {
			t.Fatalf("scan gestart binnen de rustperiode: %d", n)
		}
		time.Sleep(2 * time.Second)
		synctest.Wait()
		if n := tr.count(); n != 1 {
			t.Fatalf("verwacht precies één scan na de rustperiode, kreeg %d", n)
		}
		if got := tr.at[0].Sub(began); got != 30*time.Second {
			t.Fatalf("scan na %s, verwacht na 30s", got)
		}
		if tr.calls[0] != "films" {
			t.Fatalf("scan voor %q, verwacht films", tr.calls[0])
		}

		// Daarna blijft het stil: één bestand is één scan.
		time.Sleep(time.Hour - time.Minute)
		synctest.Wait()
		if n := tr.count(); n != 1 {
			t.Fatalf("zonder nieuwe events kwamen er toch %d scans", n)
		}
	})
}

// Een bestand dat gekopieerd wordt geeft een stroom schrijfevents. Die geven
// samen één scan, en pas als het stil is.
func TestManyEventsGiveOneScan(t *testing.T) {
	root, _ := library(t)
	synctest.Test(t, func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		defer cancel()
		src, tr := newFake(), &triggers{accept: true}
		start(t, ctx, src, tr, root, nil)

		name := filepath.Join(root, "Serie", "Season 01", "Serie S01E01.mkv")
		src.events <- fsnotify.Event{Name: name, Op: fsnotify.Create}
		began := time.Now()
		for range 100 {
			time.Sleep(2 * time.Second)
			src.events <- fsnotify.Event{Name: name, Op: fsnotify.Write}
		}
		synctest.Wait()
		if n := tr.count(); n != 0 {
			t.Fatalf("scan gestart terwijl er nog geschreven werd: %d", n)
		}
		time.Sleep(31 * time.Second)
		synctest.Wait()
		if n := tr.count(); n != 1 {
			t.Fatalf("verwacht één scan voor de hele kopie, kreeg %d", n)
		}
		if got := tr.at[0].Sub(began); got != 230*time.Second {
			t.Fatalf("scan na %s, verwacht 30s na het laatste event (230s)", got)
		}
	})
}

// Er is geen bovengrens. Een bestand waaraan twee uur lang geschreven wordt
// (een lange kopie, een opname) geeft al die tijd geen scan: de scanner keurt
// een half bestand goed en de melding zou voor een onaf bestand uitgaan. Pas
// als het stil is volgt er één.
func TestWritingForHoursGivesNoScanUntilItStops(t *testing.T) {
	root, _ := library(t)
	synctest.Test(t, func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		defer cancel()
		src, tr := newFake(), &triggers{accept: true}
		start(t, ctx, src, tr, root, nil)

		name := filepath.Join(root, "Opname.ts")
		began := time.Now()
		for range 720 {
			src.events <- fsnotify.Event{Name: name, Op: fsnotify.Write}
			time.Sleep(10 * time.Second)
		}
		synctest.Wait()
		if n := tr.count(); n != 0 {
			t.Fatalf("twee uur schrijven gaf %d scans terwijl het bestand nog groeide", n)
		}
		time.Sleep(time.Hour)
		synctest.Wait()
		if n := tr.count(); n != 1 {
			t.Fatalf("verwacht precies één scan nadat het schrijven stopte, kreeg %d", n)
		}
		// Het laatste event viel op 7190 s; 30 s later is de rustperiode om.
		if got := tr.at[0].Sub(began); got != 7220*time.Second {
			t.Fatalf("scan na %s, verwacht 30s na het laatste event (2h0m20s)", got)
		}
	})
}

// Loopt of wacht er al een scan, dan komt er geen tweede naast. De wijziging
// blijft wel staan: de lopende ronde kan de map al voorbij zijn.
func TestRefusedScanIsRetriedAndNeverDoubled(t *testing.T) {
	root, _ := library(t)
	synctest.Test(t, func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		defer cancel()
		src, tr := newFake(), &triggers{accept: false}
		start(t, ctx, src, tr, root, nil)

		src.events <- fsnotify.Event{Name: filepath.Join(root, "Film.mkv"), Op: fsnotify.Create}
		time.Sleep(95 * time.Second)
		synctest.Wait()
		if n := tr.count(); n != 3 {
			t.Fatalf("verwacht drie pogingen in 95s (30, 60, 90), kreeg %d", n)
		}
		tr.setAccept(true)
		time.Sleep(time.Hour - 2*time.Minute)
		synctest.Wait()
		if n := tr.count(); n != 4 {
			t.Fatalf("na een aangenomen scan hoort het te stoppen bij 4 pogingen, kreeg %d", n)
		}
	})
}

func TestEventsThatAreNotNewMediaDoNothing(t *testing.T) {
	root, outside := library(t)
	synctest.Test(t, func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		defer cancel()
		src, tr := newFake(), &triggers{accept: true}
		start(t, ctx, src, tr, root, nil)

		for _, ev := range []fsnotify.Event{
			{Name: filepath.Join(root, "Film.nfo"), Op: fsnotify.Create},                           // geen media
			{Name: filepath.Join(root, "poster.jpg"), Op: fsnotify.Write},                          // geen media
			{Name: filepath.Join(root, "Film.mkv.part"), Op: fsnotify.Write},                       // nog niet af
			{Name: filepath.Join(root, ".Film.mkv"), Op: fsnotify.Create},                          // verborgen
			{Name: filepath.Join(root, "Film.mkv"), Op: fsnotify.Chmod},                            // alleen rechten
			{Name: filepath.Join(root, "Film.mkv"), Op: fsnotify.Remove},                           // weg, niet nieuw
			{Name: filepath.Join(outside, "Film.mkv"), Op: fsnotify.Create},                        // buiten de bibliotheek
			{Name: root + "-kopie" + string(filepath.Separator) + "Film.mkv", Op: fsnotify.Create}, // buurmap met dezelfde prefix
			{Name: filepath.Join(root, "Serie", "Season 01"), Op: fsnotify.Create},                 // bestaande map zonder media
			{Name: filepath.Join(root, "link"), Op: fsnotify.Create},                               // koppeling de root uit
			{Name: filepath.Join(root, "binnen"), Op: fsnotify.Create},                             // koppeling naar een map met een film
		} {
			src.events <- ev
		}
		time.Sleep(time.Hour - time.Minute)
		synctest.Wait()
		if n := tr.count(); n != 0 {
			t.Fatalf("events die geen nieuw mediabestand zijn gaven %d scans", n)
		}
	})
}

// De wachter legt per map een watch, slaat over wat de scan overslaat en volgt
// geen koppeling de bibliotheek uit.
func TestWatchesFollowTheScanBoundaries(t *testing.T) {
	root, outside := library(t)
	synctest.Test(t, func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		defer cancel()
		src, tr := newFake(), &triggers{accept: true}
		start(t, ctx, src, tr, root, nil)

		for _, want := range []string{root, filepath.Join(root, "Serie"), filepath.Join(root, "Serie", "Season 01")} {
			if !src.watched(want) {
				t.Errorf("map binnen de bibliotheek wordt niet bewaakt: %s", strings.TrimPrefix(want, root))
			}
		}
		for _, path := range src.WatchList() {
			if _, ok := within(root, path); !ok {
				t.Errorf("watch buiten de bibliotheek: %s", path)
			}
			if strings.Contains(path, "@eaDir") || strings.HasSuffix(path, "link") || strings.HasSuffix(path, "binnen") {
				t.Errorf("watch op een map die de scan niet bezoekt: %s", path)
			}
		}
		if src.watched(outside) || src.watched(filepath.Join(outside, "sub")) {
			t.Error("de koppeling de root uit is gevolgd")
		}
	})
}

// Een map die met inhoud de bibliotheek in wordt geschoven geeft één event voor
// de map. Haar inhoud telt mee, en haar submappen krijgen een watch.
func TestNewDirectoryIsWatchedAndItsMediaCounts(t *testing.T) {
	root, _ := library(t)
	synctest.Test(t, func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		defer cancel()
		src, tr := newFake(), &triggers{accept: true}
		start(t, ctx, src, tr, root, nil)

		leeg := filepath.Join(root, "Leeg")
		if err := os.Mkdir(leeg, 0o755); err != nil {
			t.Fatal(err)
		}
		src.events <- fsnotify.Event{Name: leeg, Op: fsnotify.Create}
		time.Sleep(10 * time.Minute)
		synctest.Wait()
		if !src.watched(leeg) {
			t.Fatal("een nieuwe map kreeg geen watch")
		}
		if n := tr.count(); n != 0 {
			t.Fatalf("een lege map gaf %d scans", n)
		}

		season := filepath.Join(root, "Nieuw", "Season 02")
		if err := os.MkdirAll(season, 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(season, "Nieuw S02E01.mkv"), []byte("x"), 0o644); err != nil {
			t.Fatal(err)
		}
		src.events <- fsnotify.Event{Name: filepath.Join(root, "Nieuw"), Op: fsnotify.Create}
		time.Sleep(31 * time.Second)
		synctest.Wait()
		if !src.watched(season) {
			t.Fatal("de submap van een nieuwe map kreeg geen watch")
		}
		if n := tr.count(); n != 1 {
			t.Fatalf("een ingeschoven map met een aflevering hoort één scan te geven, kreeg %d", n)
		}
	})
}

// Een volle eventbuffer betekent gemiste events: elke bibliotheek krijgt een scan.
func TestOverflowScansEveryLibrary(t *testing.T) {
	root, _ := library(t)
	synctest.Test(t, func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		defer cancel()
		src, tr := newFake(), &triggers{accept: true}
		start(t, ctx, src, tr, root, nil)

		src.errors <- fsnotify.ErrEventOverflow
		time.Sleep(31 * time.Second)
		synctest.Wait()
		if n := tr.count(); n != 1 {
			t.Fatalf("na een overflow hoort er één scan te komen, kreeg %d", n)
		}
	})
}

// Kan het bewaken niet, dan stopt de wachter met één logregel, zonder pad en
// zonder fout naar de aanroeper. De geplande scan loopt los hiervan door.
func TestFallsBackWithOneLogLineWhenWatchingIsImpossible(t *testing.T) {
	root, _ := library(t)
	cases := map[string]struct {
		open   func(*fakeSource) (source, error)
		addErr error
		reason string
	}{
		"geen inotify": {
			open:   func(*fakeSource) (source, error) { return nil, syscall.EMFILE },
			reason: "max_user_instances",
		},
		"limiet op watches": {
			open:   func(f *fakeSource) (source, error) { return f, nil },
			addErr: &os.PathError{Op: "inotify_add_watch", Path: filepath.Join(root, "Serie"), Err: syscall.ENOSPC},
			reason: "max_user_watches",
		},
	}
	for name, tc := range cases {
		t.Run(name, func(t *testing.T) {
			synctest.Test(t, func(t *testing.T) {
				var buf bytes.Buffer
				log := slog.New(slog.NewJSONHandler(&buf, nil))
				src, tr := newFake(), &triggers{accept: true}
				if tc.addErr != nil {
					src.addErr = func(path string) error {
						if path == filepath.Join(root, "Serie") {
							return tc.addErr
						}
						return nil
					}
				}
				done := make(chan struct{})
				go func() {
					defer close(done)
					Run(t.Context(), Options{
						Roots:   func(context.Context) ([]Root, error) { return []Root{{Library: "films", Path: root}}, nil },
						Trigger: tr.trigger,
						Log:     log,
						open:    func() (source, error) { return tc.open(src) },
					})
				}()
				synctest.Wait()
				select {
				case <-done:
				default:
					t.Fatal("Run loopt door terwijl bewaken niet kan")
				}

				out := buf.String()
				if n := strings.Count(strings.TrimSpace(out), "\n") + 1; n != 1 {
					t.Fatalf("verwacht precies één logregel, kreeg %d:\n%s", n, out)
				}
				if !strings.Contains(out, `"level":"WARN"`) || !strings.Contains(out, "de geplande scan blijft werken") ||
					!strings.Contains(out, tc.reason) {
					t.Fatalf("logregel zegt niet wat er aan de hand is: %s", out)
				}
				if strings.Contains(out, root) || strings.Contains(out, "Serie") || strings.Contains(out, "films") {
					t.Fatalf("logregel noemt een pad of bibliotheek: %s", out)
				}
				if tc.addErr != nil && (!src.closed || len(src.WatchList()) != 0) {
					t.Fatal("de watches zijn na de terugval niet vrijgegeven")
				}
				if n := tr.count(); n != 0 {
					t.Fatalf("de terugval startte %d scans", n)
				}
			})
		})
	}
}

// Een map die verdwenen is of niet gelezen mag worden is geen reden om te
// stoppen: de rest van de bibliotheek blijft bewaakt.
func TestOneUnwatchableDirectoryIsSkipped(t *testing.T) {
	root, _ := library(t)
	synctest.Test(t, func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		defer cancel()
		src, tr := newFake(), &triggers{accept: true}
		src.addErr = func(path string) error {
			if path == filepath.Join(root, "Serie") {
				return syscall.EACCES
			}
			return nil
		}
		start(t, ctx, src, tr, root, nil)

		src.events <- fsnotify.Event{Name: filepath.Join(root, "Film.mkv"), Op: fsnotify.Create}
		time.Sleep(31 * time.Second)
		synctest.Wait()
		if n := tr.count(); n != 1 {
			t.Fatalf("de wachter werkt niet meer na één onleesbare map: %d scans", n)
		}
	})
}

// Een root buiten de mediamappen van de beheerder wordt niet bewaakt.
func TestRootOutsideTheMountsIsNotWatched(t *testing.T) {
	root, outside := library(t)
	synctest.Test(t, func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		defer cancel()
		src, tr := newFake(), &triggers{accept: true}
		go Run(ctx, Options{
			Mounts:  []string{root},
			Roots:   func(context.Context) ([]Root, error) { return []Root{{Library: "buiten", Path: outside}}, nil },
			Trigger: tr.trigger,
			Refresh: time.Hour,
			open:    func() (source, error) { return src, nil },
		})
		synctest.Wait()
		if n := len(src.WatchList()); n != 0 {
			t.Fatalf("een root buiten de mediamappen kreeg %d watches", n)
		}
	})
}

// Een verwijderde bibliotheek verliest haar watches bij de volgende verversing.
func TestRemovedRootLosesItsWatches(t *testing.T) {
	root, _ := library(t)
	synctest.Test(t, func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		defer cancel()
		src, tr := newFake(), &triggers{accept: true}
		var mu sync.Mutex
		roots := []Root{{Library: "films", Path: root}}
		go Run(ctx, Options{
			Roots: func(context.Context) ([]Root, error) {
				mu.Lock()
				defer mu.Unlock()
				return roots, nil
			},
			Trigger: tr.trigger,
			Refresh: time.Minute,
			open:    func() (source, error) { return src, nil },
		})
		synctest.Wait()
		if len(src.WatchList()) == 0 {
			t.Fatal("geen watches na de eerste verversing")
		}
		mu.Lock()
		roots = nil
		mu.Unlock()
		time.Sleep(61 * time.Second)
		synctest.Wait()
		if n := len(src.WatchList()); n != 0 {
			t.Fatalf("na het verwijderen van de bibliotheek staan er nog %d watches", n)
		}
	})
}

// Valt de watch op een root weg, dan legt de volgende verversing hem terug.
func TestLostRootWatchComesBack(t *testing.T) {
	root, _ := library(t)
	synctest.Test(t, func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		defer cancel()
		src, tr := newFake(), &triggers{accept: true}
		go Run(ctx, Options{
			Roots:   func(context.Context) ([]Root, error) { return []Root{{Library: "films", Path: root}}, nil },
			Trigger: tr.trigger,
			Refresh: time.Minute,
			open:    func() (source, error) { return src, nil },
		})
		synctest.Wait()
		for _, path := range src.WatchList() {
			_ = src.Remove(path)
		}
		time.Sleep(61 * time.Second)
		synctest.Wait()
		if !src.watched(root) || !src.watched(filepath.Join(root, "Serie", "Season 01")) {
			t.Fatal("de weggevallen watches zijn na een verversing niet terug")
		}
	})
}

// Na een overflow worden de mappen opnieuw afgelopen: een map die in de
// gemiste events is aangemaakt krijgt alsnog een watch.
func TestOverflowWalksTheTreeAgain(t *testing.T) {
	root, _ := library(t)
	synctest.Test(t, func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		defer cancel()
		src, tr := newFake(), &triggers{accept: true}
		start(t, ctx, src, tr, root, nil)

		gemist := filepath.Join(root, "Gemist")
		if err := os.Mkdir(gemist, 0o755); err != nil {
			t.Fatal(err)
		}
		src.errors <- fsnotify.ErrEventOverflow
		synctest.Wait()
		if !src.watched(gemist) {
			t.Fatal("een map uit de gemiste events kreeg na de overflow geen watch")
		}
	})
}

// Wordt een map tussen de watch en het lezen verwisseld voor een koppeling de
// bibliotheek uit, dan weigert het lezen en mag de watch niet blijven liggen.
func TestWatchIsDroppedWhenTheDirectoryTurnsOutToLeaveTheRoot(t *testing.T) {
	root, outside := library(t)
	synctest.Test(t, func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		defer cancel()
		src, tr := newFake(), &triggers{accept: true}
		start(t, ctx, src, tr, root, nil)

		wissel := filepath.Join(root, "Wissel")
		if err := os.Mkdir(wissel, 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(outside, "Buiten (2001).mkv"), []byte("x"), 0o644); err != nil {
			t.Fatal(err)
		}
		src.mu.Lock()
		src.addErr = func(path string) error {
			if path == wissel {
				if err := os.Remove(wissel); err != nil {
					t.Error(err)
				}
				if err := os.Symlink(outside, wissel); err != nil {
					t.Error(err)
				}
			}
			return nil
		}
		src.mu.Unlock()
		src.events <- fsnotify.Event{Name: wissel, Op: fsnotify.Create}
		time.Sleep(time.Minute)
		synctest.Wait()
		if src.watched(wissel) {
			t.Fatal("er ligt een watch op een pad dat de bibliotheek verlaat")
		}
		if n := tr.count(); n != 0 {
			t.Fatalf("een map buiten de bibliotheek gaf %d scans", n)
		}
	})
}

// Hernoemen en verplaatsen met echte inotify; de nep-bron kent het gedrag van
// de kernel en van fsnotify op dit punt niet. Een hernoemde map moet bewaakt
// blijven, en een map die de bibliotheek uit gaat mag geen watches houden.
func TestRealInotifyRenamedAndMovedDirectories(t *testing.T) {
	if runtime.GOOS != "linux" {
		t.Skip("inotify is er alleen op Linux")
	}
	root, outside := library(t)
	ctx, cancel := context.WithCancel(t.Context())
	defer cancel()
	tr := &triggers{accept: true}
	var buf syncBuffer
	var real source
	opened := make(chan struct{})
	done := make(chan struct{})
	go func() {
		defer close(done)
		Run(ctx, Options{
			Mounts:  []string{root},
			Roots:   func(context.Context) ([]Root, error) { return []Root{{Library: "films", Path: root}}, nil },
			Trigger: tr.trigger,
			Log:     slog.New(slog.NewJSONHandler(&buf, nil)),
			Quiet:   100 * time.Millisecond,
			// Geen verversing tijdens de test: wat er ligt komt van de events.
			Refresh: time.Hour,
			open: func() (source, error) {
				defer close(opened)
				var err error
				real, err = openFsnotify()
				return real, err
			},
		})
	}()
	<-opened
	waitForWatches(t, &buf)
	settle := func() { time.Sleep(400 * time.Millisecond) }
	watchedUnder := func(dir string) (list []string) {
		for _, path := range real.WatchList() {
			if _, ok := within(dir, path); ok {
				list = append(list, path)
			}
		}
		return list
	}

	// Hernoemen binnen de bibliotheek.
	renamed := filepath.Join(root, "Serie (2020)")
	if err := os.Rename(filepath.Join(root, "Serie"), renamed); err != nil {
		t.Fatal(err)
	}
	settle()
	if n := tr.count(); n != 0 {
		t.Fatalf("een hernoemde map zonder media gaf %d scans", n)
	}
	if got := watchedUnder(filepath.Join(root, "Serie")); len(got) != 0 {
		t.Fatalf("er liggen nog watches onder de oude naam: %d", len(got))
	}
	if got := watchedUnder(renamed); len(got) != 2 {
		t.Fatalf("de hernoemde map en haar seizoensmap horen bewaakt te zijn, kreeg %d watches", len(got))
	}
	// Een nieuw bestand direct in de hernoemde map, en een nieuwe seizoensmap.
	if err := os.WriteFile(filepath.Join(renamed, "Serie S00E01.mkv"), []byte("x"), 0o644); err != nil {
		t.Fatal(err)
	}
	waitFor(t, "de scan na een bestand in de hernoemde map", func() bool { return tr.count() == 1 })
	settle()
	season := filepath.Join(renamed, "Season 02")
	if err := os.Mkdir(season, 0o755); err != nil {
		t.Fatal(err)
	}
	time.Sleep(50 * time.Millisecond)
	if err := os.WriteFile(filepath.Join(season, "Serie S02E01.mkv"), []byte("x"), 0o644); err != nil {
		t.Fatal(err)
	}
	waitFor(t, "de scan na een nieuwe seizoensmap in de hernoemde map", func() bool { return tr.count() == 2 })
	settle()

	// De bibliotheek uit. Daarna mag er buiten niets meer bewaakt worden.
	moved := filepath.Join(outside, "Serie (2020)")
	if err := os.Rename(renamed, moved); err != nil {
		t.Fatal(err)
	}
	settle()
	before := tr.count()
	if err := os.WriteFile(filepath.Join(moved, "Season 01", "Serie S01E01.mkv"), []byte("x"), 0o644); err != nil {
		t.Fatal(err)
	}
	settle()
	if n := tr.count(); n != before {
		t.Fatalf("een bestand buiten de bibliotheek gaf %d scans", n-before)
	}
	for _, path := range real.WatchList() {
		if _, ok := within(root, path); !ok {
			t.Fatal("er ligt een watch buiten de bibliotheek")
		}
	}
	cancel()
	<-done
}

// De echte keten op Linux: inotify via fsnotify, een echte map en korte tijden.
// Dit bewijst wat de nep hierboven aanneemt: dat een nieuw bestand in een
// submap werkelijk een event geeft dat tot één scan leidt.
func TestRealInotifyOnANewFileInASubdirectory(t *testing.T) {
	if runtime.GOOS != "linux" {
		t.Skip("inotify is er alleen op Linux")
	}
	root, _ := library(t)
	ctx, cancel := context.WithCancel(t.Context())
	defer cancel()
	tr := &triggers{accept: true}
	var buf syncBuffer
	done := make(chan struct{})
	go func() {
		defer close(done)
		Run(ctx, Options{
			Mounts:  []string{root},
			Roots:   func(context.Context) ([]Root, error) { return []Root{{Library: "films", Path: root}}, nil },
			Trigger: tr.trigger,
			Log:     slog.New(slog.NewJSONHandler(&buf, nil)),
			Quiet:   100 * time.Millisecond,
		})
	}()
	waitForWatches(t, &buf)

	// Niet-media eerst: dat mag niets doen.
	if err := os.WriteFile(filepath.Join(root, "Serie", "tvshow.nfo"), []byte("x"), 0o644); err != nil {
		t.Fatal(err)
	}
	time.Sleep(300 * time.Millisecond)
	if n := tr.count(); n != 0 {
		t.Fatalf("een niet-mediabestand gaf %d scans", n)
	}

	// Een nieuwe map, en daarin een bestand dat in stukken geschreven wordt.
	dir := filepath.Join(root, "Serie", "Season 02")
	if err := os.Mkdir(dir, 0o755); err != nil {
		t.Fatal(err)
	}
	time.Sleep(50 * time.Millisecond)
	f, err := os.Create(filepath.Join(dir, "Serie S02E01.mkv"))
	if err != nil {
		t.Fatal(err)
	}
	for range 5 {
		if _, err := f.Write(make([]byte, 4096)); err != nil {
			t.Fatal(err)
		}
		time.Sleep(20 * time.Millisecond)
	}
	f.Close()

	waitFor(t, "de scan", func() bool { return tr.count() >= 1 })
	time.Sleep(400 * time.Millisecond)
	if n := tr.count(); n != 1 {
		t.Fatalf("verwacht precies één scan voor het nieuwe bestand, kreeg %d", n)
	}
	cancel()
	<-done
}

type syncBuffer struct {
	mu  sync.Mutex
	buf bytes.Buffer
}

func (b *syncBuffer) Write(p []byte) (int, error) {
	b.mu.Lock()
	defer b.mu.Unlock()
	return b.buf.Write(p)
}

func (b *syncBuffer) String() string {
	b.mu.Lock()
	defer b.mu.Unlock()
	return b.buf.String()
}

// waitForWatches wacht tot de wachter zijn watches heeft gelegd, en slaat de
// test over als inotify hier niet werkt (geen instances of watches meer over).
func waitForWatches(t *testing.T, buf *syncBuffer) {
	t.Helper()
	waitFor(t, "de watches", func() bool {
		return strings.Contains(buf.String(), "worden bewaakt") || strings.Contains(buf.String(), "staat uit")
	})
	if strings.Contains(buf.String(), "staat uit") {
		t.Skipf("inotify is hier niet beschikbaar: %s", buf.String())
	}
}

func waitFor(t *testing.T, what string, ok func() bool) {
	t.Helper()
	deadline := time.Now().Add(5 * time.Second)
	for !ok() {
		if time.Now().After(deadline) {
			t.Fatalf("wachten op %s duurde te lang", what)
		}
		time.Sleep(10 * time.Millisecond)
	}
}
