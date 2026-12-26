package scanner_test

import (
	"context"
	"errors"
	"fmt"
	"io/fs"
	"log/slog"
	"os"
	"path/filepath"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/ffprobe"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/jobs"
	"github.com/edde746/plezy/pleya_server/internal/mediafile"
	"github.com/edde746/plezy/pleya_server/internal/migrate"
	"github.com/edde746/plezy/pleya_server/internal/scanner"
	"github.com/edde746/plezy/pleya_server/internal/testsupport"
)

// countingProber telt hoe vaak ffprobe echt draait.
//
// Acceptatiecriterium 2 is precies dat: een tweede scan zonder wijzigingen
// draait ffprobe nul keer. Zonder teller is dat niet te bewijzen, alleen te
// beweren.
type countingProber struct {
	inner *ffprobe.Prober
	calls atomic.Int64
}

func (p *countingProber) Probe(ctx context.Context, src mediafile.Source) (*ffprobe.Result, error) {
	p.calls.Add(1)
	return p.inner.Probe(ctx, src)
}

type harness struct {
	t      *testing.T
	root   string
	store  *catalog.Store
	pool   *pgxpool.Pool
	sc     *scanner.Scanner
	prober *countingProber
	lib    catalog.Library

	// walkOverride vervangt de wandeling voor de rondes die erna komen. Een map
	// werkelijk onleesbaar maken bewijst hier niets: de testcontainer draait als
	// root en chmod 000 houdt die niet tegen. Een gedeeltelijke wandeling is dus
	// alleen na te bootsen door de wandeling zelf te vervangen.
	walkOverride scanner.WalkFunc
}

func newHarness(t *testing.T, kind string) *harness {
	t.Helper()
	testsupport.HasFFmpeg(t)

	pool := testsupport.Pool(t)
	ctx := context.Background()
	if _, err := migrate.Run(ctx, pool, nil); err != nil {
		t.Fatalf("migreren: %v", err)
	}

	root := t.TempDir()
	store := catalog.NewStore(pool)

	libs, err := store.SyncLibraries(ctx, []catalog.LibrarySpec{{
		Slug:  "test",
		Title: "Test",
		Kind:  kind,
		Roots: []catalog.RootSpec{{
			Path:         root,
			FSType:       "tmpfs",
			InodeTrusted: true,
			TrustSource:  "fstype_default",
		}},
	}})
	if err != nil {
		t.Fatalf("bibliotheek: %v", err)
	}

	prober := &countingProber{inner: ffprobe.New("ffprobe", 60*time.Second)}
	h := &harness{t: t, root: root, store: store, pool: pool, prober: prober, lib: libs[0]}
	h.sc = scanner.New(scanner.Options{
		Store:       store,
		Prober:      prober,
		Logger:      slog.New(slog.NewTextHandler(os.Stderr, &slog.HandlerOptions{Level: slog.LevelWarn})),
		Concurrency: 2,
		Walk: func(ctx context.Context, root string, onEntry func(scanner.Entry) error, onProblem func(string, error)) error {
			if h.walkOverride != nil {
				return h.walkOverride(ctx, root, onEntry, onProblem)
			}
			return scanner.Walk(ctx, root, onEntry, onProblem)
		},
	})

	return h
}

// scan eist een schone ronde. Een scanner die de helft overslaat en dat als
// teller wegschrijft haalt anders elke test die alleen naar de uitkomst kijkt.
func (h *harness) scan() scanner.Stats {
	h.t.Helper()
	stats := h.scanAllowingErrors()
	if stats.Errors != 0 {
		h.t.Fatalf("%d fouten tijdens de ronde: %s", stats.Errors, stats.LastError)
	}
	return stats
}

func (h *harness) scanAllowingErrors() scanner.Stats {
	h.t.Helper()
	stats, err := h.sc.ScanLibrary(context.Background(), h.lib, "manual")
	if err != nil {
		h.t.Fatalf("scannen: %v", err)
	}
	return stats
}

func (h *harness) items() []catalog.Item {
	h.t.Helper()
	page, err := h.store.Items(context.Background(), catalog.Query{
		LibraryID: &h.lib.ID,
		Kinds:     []string{"movie", "show"},
		Sort:      catalog.SortTitle,
		Limit:     500,
	})
	if err != nil {
		h.t.Fatalf("items lezen: %v", err)
	}
	return page.Items
}

func (h *harness) path(parts ...string) string {
	return filepath.Join(append([]string{h.root}, parts...)...)
}

// TestSecondScanProbesNothing is acceptatiecriterium 2.
func TestSecondScanProbesNothing(t *testing.T) {
	h := newHarness(t, "movies")

	testsupport.MakeVideo(t, h.path("Grease (1978)", "Grease (1978).mkv"), 1)
	testsupport.MakeVideo(t, h.path("Alien (1979)", "Alien (1979).mkv"), 1)

	first := h.scan()
	if first.FilesProbed != 2 {
		t.Fatalf("eerste ronde analyseerde %d bestanden, verwacht 2", first.FilesProbed)
	}
	if h.prober.calls.Load() != 2 {
		t.Fatalf("ffprobe draaide %d keer, verwacht 2", h.prober.calls.Load())
	}

	h.prober.calls.Store(0)
	second := h.scan()

	if got := h.prober.calls.Load(); got != 0 {
		t.Fatalf("tweede scan zonder wijzigingen draaide ffprobe %d keer, verwacht 0", got)
	}
	if second.FilesChanged != 0 || second.FilesNew != 0 {
		t.Fatalf("tweede scan zag %d nieuw en %d gewijzigd, verwacht 0 en 0",
			second.FilesNew, second.FilesChanged)
	}
	if second.FilesSeen != 2 {
		t.Fatalf("tweede scan zag %d bestanden, verwacht 2", second.FilesSeen)
	}
}

// TestRenameKeepsItemID is acceptatiecriterium 3.
func TestRenameKeepsItemID(t *testing.T) {
	h := newHarness(t, "movies")

	original := h.path("Grease (1978)", "Grease (1978).mkv")
	testsupport.MakeVideo(t, original, 1)
	h.scan()

	before := h.items()
	if len(before) != 1 {
		t.Fatalf("verwachtte één item, kreeg %d", len(before))
	}
	originalID := before[0].ID

	renamed := h.path("Grease (1978)", "Grease (1978) - remaster.mkv")
	if err := os.Rename(original, renamed); err != nil {
		t.Fatal(err)
	}

	h.prober.calls.Store(0)
	stats := h.scan()

	if stats.FilesRenamed != 1 {
		t.Fatalf("hernoeming niet herkend: files_renamed = %d", stats.FilesRenamed)
	}
	if got := h.prober.calls.Load(); got != 0 {
		t.Fatalf("een hernoemd bestand werd %d keer opnieuw geanalyseerd, verwacht 0", got)
	}

	after := h.items()
	if len(after) != 1 {
		t.Fatalf("na hernoemen %d items, verwacht 1", len(after))
	}
	if after[0].ID != originalID {
		t.Fatalf("item-id veranderde van %s naar %s bij een hernoeming",
			originalID.String(), after[0].ID.String())
	}
}

// TestRenameKeepsThePlaceInAList: een hernoemd bestand houdt zijn item, en dus zijn
// rij en zijn plek in een afspeellijst (S19).
func TestRenameKeepsThePlaceInAList(t *testing.T) {
	h := newHarness(t, "movies")
	first := h.path("Grease (1978)", "Grease (1978).mkv")
	second := h.path("Jaws (1975)", "Jaws (1975).mkv")
	testsupport.MakeVideo(t, first, 1)
	testsupport.MakeVideo(t, second, 1)
	h.scan()

	ctx := context.Background()
	user, playlist := id.New(), id.New()
	if _, err := h.pool.Exec(ctx, `INSERT INTO users (id, username, password_hash, role) VALUES ($1, 'kijker', 'x', 'member')`, user); err != nil {
		t.Fatal(err)
	}
	if _, err := h.pool.Exec(ctx, `INSERT INTO playlists (id, owner_id, title) VALUES ($1, $2, 'Avond')`, playlist, user); err != nil {
		t.Fatal(err)
	}
	if _, err := h.pool.Exec(ctx, `
		INSERT INTO playlist_items (playlist_id, item_id, position)
		SELECT $1::uuid, id, row_number() OVER (ORDER BY title DESC) FROM media_items`, playlist); err != nil {
		t.Fatal(err)
	}

	renamed := h.path("Grease (1978)", "Grease (1978) - remaster.mkv")
	if err := os.Rename(first, renamed); err != nil {
		t.Fatal(err)
	}
	if stats := h.scan(); stats.FilesRenamed != 1 {
		t.Fatalf("hernoeming niet herkend: files_renamed = %d", stats.FilesRenamed)
	}

	var title string
	var rows int
	if err := h.pool.QueryRow(ctx, `
		SELECT (SELECT i.title FROM playlist_items p JOIN media_items i ON i.id = p.item_id ORDER BY p.position DESC LIMIT 1),
		       (SELECT count(*) FROM playlist_items)`).Scan(&title, &rows); err != nil {
		t.Fatal(err)
	}
	if rows != 2 || title != "Grease" {
		t.Fatalf("na het hernoemen %d rijen met %q achteraan, verwacht 2 en Grease", rows, title)
	}
}

// TestMoveBetweenFoldersKeepsFileIdentity dekt verplaatsen binnen dezelfde root.
func TestMoveBetweenFoldersKeepsFileIdentity(t *testing.T) {
	h := newHarness(t, "movies")

	original := h.path("Nieuw", "Grease (1978).mkv")
	testsupport.MakeVideo(t, original, 1)
	h.scan()

	before := h.items()
	if len(before) != 1 {
		t.Fatalf("verwachtte één item, kreeg %d", len(before))
	}

	moved := h.path("Films", "Grease (1978)", "Grease (1978).mkv")
	if err := os.MkdirAll(filepath.Dir(moved), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.Rename(original, moved); err != nil {
		t.Fatal(err)
	}

	h.prober.calls.Store(0)
	stats := h.scan()

	if stats.FilesRenamed != 1 {
		t.Fatalf("verplaatsing niet herkend: files_renamed = %d", stats.FilesRenamed)
	}
	after := h.items()
	if len(after) != 1 {
		t.Fatalf("na verplaatsen %d items, verwacht 1", len(after))
	}
	if after[0].ID != before[0].ID {
		t.Fatal("item-id veranderde bij een verplaatsing binnen dezelfde root")
	}
}

// TestReplacedFileAtSameSizeIsDetected is het risico dat de fase zelf benoemt.
//
// Inode-hergebruik op netwerkmounts kan de goedkope laag misleiden; de
// prefix-hash is de tegenmaatregel en moet aantoonbaar aanslaan. Hier is de root
// als onbetrouwbaar gemarkeerd, en dan draait laag 2 altijd.
func TestReplacedFileAtSameSizeIsDetected(t *testing.T) {
	h := newHarness(t, "movies")
	h.untrustInodes()

	target := h.path("Grease (1978)", "Grease (1978).mkv")
	testsupport.MakeVideo(t, target, 2)
	h.scan()

	info, err := os.Stat(target)
	if err != nil {
		t.Fatal(err)
	}
	size, mtime := info.Size(), info.ModTime()

	// Vervang de inhoud en zet grootte en mtime exact terug. Laag 1 ziet dan
	// niets; alleen de hash uit laag 2 kan dit nog vangen.
	replacement := h.path("bron.mkv")
	testsupport.MakeVideo(t, replacement, 3)
	data, err := os.ReadFile(replacement)
	if err != nil {
		t.Fatal(err)
	}
	if int64(len(data)) < size {
		t.Skipf("vervangend bestand is kleiner (%d) dan het origineel (%d)", len(data), size)
	}
	if err := os.WriteFile(target, data[:size], 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.Remove(replacement); err != nil {
		t.Fatal(err)
	}
	if err := os.Chtimes(target, mtime, mtime); err != nil {
		t.Fatal(err)
	}

	h.prober.calls.Store(0)
	stats := h.scan()

	if stats.FilesChanged != 1 {
		t.Fatalf("de prefix-hash sloeg niet aan: files_changed = %d, verwacht 1", stats.FilesChanged)
	}
	if got := h.prober.calls.Load(); got != 1 {
		t.Fatalf("het vervangen bestand werd %d keer geanalyseerd, verwacht 1", got)
	}
}

// TestDisappearedFileIsMarkedMissing dekt een bestand dat tussen twee rondes weg is.
func TestDisappearedFileIsMarkedMissing(t *testing.T) {
	h := newHarness(t, "movies")

	keep := h.path("Alien (1979)", "Alien (1979).mkv")
	gone := h.path("Grease (1978)", "Grease (1978).mkv")
	testsupport.MakeVideo(t, keep, 1)
	testsupport.MakeVideo(t, gone, 1)
	h.scan()

	if len(h.items()) != 2 {
		t.Fatalf("verwachtte twee items")
	}

	if err := os.RemoveAll(filepath.Dir(gone)); err != nil {
		t.Fatal(err)
	}

	stats := h.scan()
	if stats.FilesMissing != 1 {
		t.Fatalf("files_missing = %d, verwacht 1", stats.FilesMissing)
	}

	items := h.items()
	if len(items) != 1 {
		t.Fatalf("na het verdwijnen %d items, verwacht 1", len(items))
	}
	if items[0].Title != "Alien" {
		t.Fatalf("het verkeerde item bleef staan: %q", items[0].Title)
	}
}

// TestEmptyRootDoesNotWipeTheLibrary dekt een root die tijdelijk niet gemount is.
func TestEmptyRootDoesNotWipeTheLibrary(t *testing.T) {
	h := newHarness(t, "movies")

	testsupport.MakeVideo(t, h.path("Grease (1978)", "Grease (1978).mkv"), 1)
	h.scan()
	if len(h.items()) != 1 {
		t.Fatal("verwachtte één item")
	}

	entries, err := os.ReadDir(h.root)
	if err != nil {
		t.Fatal(err)
	}
	for _, e := range entries {
		if err := os.RemoveAll(filepath.Join(h.root, e.Name())); err != nil {
			t.Fatal(err)
		}
	}

	// Een lege root levert geen enkele waarneming op. Dan hoort er niets
	// opgeruimd te worden: een USB-schijf die even niet gemount is mag geen halve
	// bibliotheek meenemen.
	stats := h.scanAllowingErrors()
	if stats.Errors == 0 {
		t.Fatal("een leeggelopen root hoort een fout te melden en geen stille opruiming")
	}
	if len(h.items()) != 1 {
		t.Fatalf("de bibliotheek is opgeruimd door een lege root: %d items over", len(h.items()))
	}
}

// TestPartialWalkKeepsTheLibrary dekt een ronde die maar een deel van de root te
// zien kreeg.
//
// filepath.WalkDir doet fs.SkipDir zodra een map niet te lezen is, en dan
// ontbreekt de hele subboom eronder in de waarnemingen. De guard op "geen enkel
// bestand" ziet daar niets van: één gezien bestand van vijfduizend haalt hem.
// Wie daarna toch MarkMissing en PruneEmpty draait gooit de rest van de
// bibliotheek weg omdat één map even dicht zat.
func TestPartialWalkKeepsTheLibrary(t *testing.T) {
	h := newHarness(t, "movies")

	testsupport.MakeVideo(t, h.path("Grease (1978)", "Grease (1978).mkv"), 1)
	testsupport.MakeVideo(t, h.path("Alien (1979)", "Alien (1979).mkv"), 1)

	h.scan()
	if got := len(h.items()); got != 2 {
		t.Fatalf("verwachtte twee items, kreeg %d", got)
	}

	const dicht = "Alien (1979)"
	h.walkOverride = func(ctx context.Context, root string, onEntry func(scanner.Entry) error, onProblem func(string, error)) error {
		err := scanner.Walk(ctx, root, func(e scanner.Entry) error {
			if strings.HasPrefix(e.RelPath, dicht+"/") {
				return nil
			}
			return onEntry(e)
		}, onProblem)
		onProblem(filepath.Join(root, dicht), fs.ErrPermission)
		return err
	}

	stats := h.scanAllowingErrors()
	if items := h.items(); len(items) != 2 {
		t.Fatalf("na een onvolledige wandeling %d items over, verwacht 2", len(items))
	}
	if stats.FilesMissing != 0 {
		t.Fatalf("files_missing is %d; een onvolledige wandeling mag niets als verdwenen aanmerken", stats.FilesMissing)
	}
	if stats.WalkProblems != 1 {
		t.Fatalf("walk_problems is %d, verwacht 1", stats.WalkProblems)
	}
	if stats.RootsIncomplete != 1 {
		t.Fatalf("roots_incomplete is %d, verwacht 1", stats.RootsIncomplete)
	}
}

// TestFailedProbeReleasesTheOldVersion dekt een bestand dat vervangen is door
// iets dat ffprobe niet aankan.
//
// De faalvariant liet version_id, probe_duration_ms en de sporen van de vórige
// inhoud staan. De rij hield daarmee role='media', missing_since IS NULL en een
// version_id, dus PruneEmpty zag hem als aanwezig en de bibliotheek bleef de
// duur en de sporen van iets tonen dat er niet meer ligt.
func TestFailedProbeReleasesTheOldVersion(t *testing.T) {
	h := newHarness(t, "movies")

	target := h.path("Grease (1978)", "Grease (1978).mkv")
	testsupport.MakeVideo(t, target, 1)
	h.scan()

	before := h.items()
	if len(before) != 1 {
		t.Fatalf("verwachtte één item, kreeg %d", len(before))
	}
	if len(before[0].Versions) != 1 {
		t.Fatalf("verwachtte één versie, kreeg %d", len(before[0].Versions))
	}

	// Een andere grootte, dus laag 1 ziet het verschil en de ronde komt bij
	// ffprobe uit. Wat er dan ligt is geen video.
	if err := os.WriteFile(target, []byte(strings.Repeat("dit is geen video\n", 64)), 0o644); err != nil {
		t.Fatal(err)
	}

	stats := h.scanAllowingErrors()
	if stats.Errors != 1 {
		t.Fatalf("errors is %d, verwacht 1: de mislukte analyse hoort geteld te worden", stats.Errors)
	}

	after := h.items()
	if len(after) != 0 {
		t.Fatalf("het item staat er nog met %d versies; een onanalyseerbaar bestand hoort zijn versie los te laten",
			len(after[0].Versions))
	}
}

// Een bestand waarvan de probe faalde wordt niet elke ronde opnieuw geprobed:
// pas na de wachttijd, of zodra het bestand zelf verandert.
func TestFailedProbeIsNotRepeatedBeforeTheBackoff(t *testing.T) {
	h := newHarness(t, "movies")
	broken := h.path("Kapot (2001)", "Kapot (2001).mkv")
	if err := os.MkdirAll(filepath.Dir(broken), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(broken, []byte(strings.Repeat("dit is geen video\n", 64)), 0o644); err != nil {
		t.Fatal(err)
	}

	h.scanAllowingErrors()
	first := h.prober.calls.Load()
	if first != 1 {
		t.Fatalf("eerste ronde probede %d keer, verwacht 1", first)
	}
	h.scanAllowingErrors()
	if got := h.prober.calls.Load(); got != first {
		t.Fatalf("tweede ronde probede het kapotte bestand opnieuw binnen de wachttijd (%d calls)", got)
	}

	// Een uur is de wachttijd na één mislukte poging; twee uur terug is dus voorbij.
	if _, err := h.pool.Exec(context.Background(),
		`UPDATE media_files SET last_probe_at = now() - interval '2 hours' WHERE probe_attempts > 0`); err != nil {
		t.Fatal(err)
	}
	h.scanAllowingErrors()
	if got := h.prober.calls.Load(); got != first+1 {
		t.Fatalf("na de wachttijd is niet precies één keer opnieuw geprobed: %d", got-first)
	}

	// Verandert het bestand zelf, dan wacht het niet, ook al is de poging vers.
	if err := os.WriteFile(broken, []byte(strings.Repeat("nog steeds geen video\n", 80)), 0o644); err != nil {
		t.Fatal(err)
	}
	h.scanAllowingErrors()
	if got := h.prober.calls.Load(); got != first+2 {
		t.Fatalf("een gewijzigd bestand hoort direct opnieuw geprobed te worden: %d calls", got)
	}
}

func (h *harness) untrustInodes() {
	h.t.Helper()

	locs, e := h.store.StorageLocations(context.Background(), h.lib.ID)
	if e != nil {
		h.t.Fatal(e)
	}
	if len(locs) != 1 {
		h.t.Fatalf("verwachtte één root, kreeg %d", len(locs))
	}
	if _, err := h.store.SyncLibraries(context.Background(), []catalog.LibrarySpec{{
		Slug:  h.lib.Slug,
		Title: h.lib.Title,
		Kind:  h.lib.Kind,
		Roots: []catalog.RootSpec{{
			Path:         locs[0].RootPath,
			FSType:       "fuseblk",
			InodeTrusted: false,
			TrustSource:  "config_override",
		}},
	}}); err != nil {
		h.t.Fatal(err)
	}
}

// Annuleren wordt gezien binnen één walk-stap: na de cancel levert de walk
// hooguit nog één entry af en wordt er niet meer geprobed.
func TestCancelStopsTheScanWithinOneWalkStep(t *testing.T) {
	h := newHarness(t, "movies")
	for i := 0; i < 6; i++ {
		name := fmt.Sprintf("Film %d (200%d)", i, i)
		testsupport.MakeVideo(t, h.path(name, name+".mkv"), 1)
	}
	ctx, cancel := context.WithCancelCause(context.Background())
	defer cancel(nil)
	var delivered, afterCancel atomic.Int32
	h.walkOverride = func(wctx context.Context, root string, onEntry func(scanner.Entry) error, onProblem func(string, error)) error {
		return scanner.Walk(wctx, root, func(e scanner.Entry) error {
			n := delivered.Add(1)
			if wctx.Err() != nil {
				afterCancel.Add(1)
			}
			if n == 2 {
				cancel(jobs.ErrCancelled)
			}
			return onEntry(e)
		}, onProblem)
	}
	_, err := h.sc.ScanLibrary(ctx, h.lib, "manual")
	if !errors.Is(err, context.Canceled) {
		t.Fatalf("scan gaf %v, verwacht context.Canceled", err)
	}
	if afterCancel.Load() > 1 {
		t.Fatalf("walk leverde na de annulering nog %d entries af", afterCancel.Load())
	}
	if h.prober.calls.Load() != 0 {
		t.Fatalf("er is na de annulering nog %d keer geprobed", h.prober.calls.Load())
	}
	runID, _, _, err := h.store.LatestScanRun(context.Background(), h.lib.ID)
	if err != nil || runID == id.Nil {
		t.Fatal(err)
	}
	run, err := h.store.ScanRun(context.Background(), runID)
	if err != nil {
		t.Fatal(err)
	}
	if run.State != "cancelled" || run.FinishedAt == nil {
		t.Fatalf("scan_runs staat op %q, finished_at %v; verwacht cancelled met tijdstip", run.State, run.FinishedAt)
	}
}

// Annuleert de aanroeper vóór BeginQueuedScanRun (bijvoorbeeld de scanjob is
// al gecancelled terwijl de scanner de ronde nog niet heeft geadopteerd), dan
// mag de queued rij niet voor altijd queued blijven staan (S2.4 M-1).
func TestCancelBeforeAdoptionCancelsTheQueuedRun(t *testing.T) {
	h := newHarness(t, "movies")
	bg := context.Background()
	runID, err := h.store.CreateQueuedScanRun(bg, h.lib.ID, "manual")
	if err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithCancelCause(bg)
	cancel(jobs.ErrCancelled)
	if _, err := h.sc.ScanLibraryRun(ctx, h.lib, "manual", runID); err == nil {
		t.Fatal("verwacht een fout bij een al geannuleerde ctx")
	}
	run, err := h.store.ScanRun(bg, runID)
	if err != nil {
		t.Fatal(err)
	}
	if run.State != "cancelled" || run.FinishedAt == nil {
		t.Fatalf("queued rij staat op %q, finished_at %v; verwacht cancelled met tijdstip", run.State, run.FinishedAt)
	}
}

func TestQueuedScanRunIsAdoptedByTheScan(t *testing.T) {
	h := newHarness(t, "movies")
	runID, err := h.store.CreateQueuedScanRun(context.Background(), h.lib.ID, "manual")
	if err != nil {
		t.Fatal(err)
	}
	if _, err := h.sc.ScanLibraryRun(context.Background(), h.lib, "manual", runID); err != nil {
		t.Fatal(err)
	}
	run, err := h.store.ScanRun(context.Background(), runID)
	if err != nil {
		t.Fatal(err)
	}
	if run.State != "succeeded" || run.FinishedAt == nil {
		t.Fatalf("overgenomen rij eindigt op %+v", run)
	}
	if latest, _, _, err := h.store.LatestScanRun(context.Background(), h.lib.ID); err != nil || latest != runID {
		t.Fatalf("laatste ronde is %v (%v), verwacht de overgenomen rij", latest, err)
	}
}

// Een shutdown is geen annulering: de rij wordt failed, en een rij die na de
// shutdown niet meer queued is wordt bij de herstart vervangen door een nieuwe.
func TestShutdownFailsTheRunAndRerunGetsAFreshRow(t *testing.T) {
	h := newHarness(t, "movies")
	for i := 0; i < 3; i++ {
		name := fmt.Sprintf("Film %d (200%d)", i, i)
		testsupport.MakeVideo(t, h.path(name, name+".mkv"), 1)
	}
	bg := context.Background()
	runID, err := h.store.CreateQueuedScanRun(bg, h.lib.ID, "manual")
	if err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithCancelCause(bg)
	h.walkOverride = func(wctx context.Context, root string, onEntry func(scanner.Entry) error, onProblem func(string, error)) error {
		return scanner.Walk(wctx, root, func(e scanner.Entry) error {
			cancel(context.Canceled)
			return onEntry(e)
		}, onProblem)
	}
	if _, err := h.sc.ScanLibraryRun(ctx, h.lib, "manual", runID); !errors.Is(err, context.Canceled) {
		t.Fatalf("scan gaf %v, verwacht context.Canceled", err)
	}
	run, err := h.store.ScanRun(bg, runID)
	if err != nil || run.State != "failed" || run.LastError == "" {
		t.Fatalf("na shutdown staat de rij op %+v (%v), verwacht failed met last_error", run, err)
	}

	h.walkOverride = nil
	if _, err := h.sc.ScanLibraryRun(bg, h.lib, "manual", runID); err != nil {
		t.Fatalf("herstart met een niet-queued rij faalde: %v", err)
	}
	latest, state, _, err := h.store.LatestScanRun(bg, h.lib.ID)
	if err != nil || latest == runID || state != "succeeded" {
		t.Fatalf("herstart gaf rij %v state %q (%v), verwacht een nieuwe succeeded rij", latest, state, err)
	}
}
