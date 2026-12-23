package transcode_test

import (
	"bytes"
	"context"
	"errors"
	"io/fs"
	"log/slog"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/transcode"
)

func fillFile(t *testing.T, name string, size int64, age time.Duration) string {
	t.Helper()
	if err := os.MkdirAll(filepath.Dir(name), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(name, nil, 0o600); err != nil {
		t.Fatal(err)
	}
	if err := os.Truncate(name, size); err != nil {
		t.Fatal(err)
	}
	then := time.Now().Add(-age)
	if err := os.Chtimes(name, then, then); err != nil {
		t.Fatal(err)
	}
	return name
}

// K rij 24, bij de start: aan het quotum begint er niets nieuws, en om plaats
// te maken wijkt alleen een oude uitgepakte ondertitel. Een verse ondertitel
// blijft staan, want die is net aan iemand gegeven.
func TestQuotaRefusesANewSessionAndOnlyOldSubtitlesMakeRoom(t *testing.T) {
	src, dir := source(t), t.TempDir()
	m, err := transcode.New(transcode.Options{Dir: dir, Max: 3, IdleTimeout: time.Minute, StartTimeout: 30 * time.Second, QuotaBytes: 5_000_000})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(m.Close)

	old := fillFile(t, filepath.Join(dir, "subtitles", "oud.srt"), 6_000_000, time.Hour)
	first, err := m.Start(context.Background(), params(src, transcode.ModeRemux))
	if err != nil {
		t.Fatalf("een oude ondertitel hoort plaats te maken: %v", err)
	}
	if _, err := os.Stat(old); !errors.Is(err, os.ErrNotExist) {
		t.Errorf("de oude ondertitel staat er nog: %v", err)
	}
	if err := m.Stop(first.ID); err != nil {
		t.Fatal(err)
	}

	fresh := fillFile(t, filepath.Join(dir, "subtitles", "vers.srt"), 6_000_000, 0)
	if _, err := m.Start(context.Background(), params(src, transcode.ModeRemux)); !errors.Is(err, transcode.ErrFull) {
		t.Fatalf("boven het quotum: %v", err)
	}
	if _, err := os.Stat(fresh); err != nil {
		t.Errorf("de verse ondertitel is opgeruimd terwijl hij in gebruik is: %v", err)
	}
	if got := len(m.List()); got != 0 {
		t.Fatalf("%d sessies na een weigering", got)
	}
	if err := os.Remove(fresh); err != nil {
		t.Fatal(err)
	}
	if _, err := m.Start(context.Background(), params(src, transcode.ModeRemux)); err != nil {
		t.Fatalf("met plaats begint er weer een sessie: %v", err)
	}
}

// idleFFmpeg levert een afspeellijst met één klein segment en wacht dan, zoals
// een sessie waarvan de kijker pauzeert. Wat een sessie op schijf inneemt zet de
// test er zelf neer: zo hangt geen uitkomst af van schrijfsnelheid of de klok.
const idleFFmpeg = `#!/bin/sh
for last; do :; done
dir=$(dirname "$last")
printf 'init' > "$dir/init.mp4"
printf 'segment' > "$dir/seg_00000.m4s"
printf '#EXTM3U\n#EXT-X-MAP:URI="init.mp4"\n#EXTINF:4.000000,\nseg_00000.m4s\n' > "$last"
exec sleep 3600
`

// endings legt vast hoe een sessie eindigde. De manager meldt dat nadat het
// proces gestopt is, dus wie het wil lezen wacht erop.
type endings struct {
	mu   sync.Mutex
	text map[id.ID]string
}

func (e *endings) Started(context.Context, transcode.Session) error { return nil }
func (e *endings) ResetRunning(context.Context) error               { return nil }
func (e *endings) Ended(_ context.Context, sid id.ID, state transcode.State, text string) error {
	e.mu.Lock()
	defer e.mu.Unlock()
	e.text[sid] = string(state) + ": " + text
	return nil
}
func (e *endings) of(sid id.ID) (string, bool) {
	e.mu.Lock()
	defer e.mu.Unlock()
	text, ok := e.text[sid]
	return text, ok
}

// wait geeft de vastlegging zodra die er is. De grens is er alleen om een
// hangende test te laten eindigen; de uitkomst hangt er niet van af.
func (e *endings) wait(t *testing.T, sid id.ID) string {
	t.Helper()
	for deadline := time.Now().Add(30 * time.Second); time.Now().Before(deadline); time.Sleep(5 * time.Millisecond) {
		if text, ok := e.of(sid); ok {
			return text
		}
	}
	t.Fatal("het einde van de sessie is niet vastgelegd")
	return ""
}

// disk is de schijf van de transcodemap zoals de test hem wil hebben.
type disk struct {
	mu          sync.Mutex
	free, total uint64
	err         error
	// lowWhile: zolang deze map bestaat is de schijf bijna vol, daarna niet meer.
	lowWhile string
}

func (d *disk) set(free uint64, err error) {
	d.mu.Lock()
	defer d.mu.Unlock()
	d.free, d.err, d.lowWhile = free, err, ""
}

func (d *disk) fullUntilGone(dir string) {
	d.mu.Lock()
	defer d.mu.Unlock()
	d.err, d.lowWhile = nil, dir
}

func (d *disk) measure(string) (uint64, uint64, error) {
	d.mu.Lock()
	defer d.mu.Unlock()
	if d.err != nil {
		return 0, 0, d.err
	}
	if d.lowWhile != "" {
		if _, err := os.Stat(d.lowWhile); err == nil {
			return transcode.DiskFloor(d.total) - 1, d.total, nil
		}
		return 2 * transcode.DiskFloor(d.total), d.total, nil
	}
	return d.free, d.total, nil
}

const gib = 1 << 30

// guarded bouwt een omzetter met de nep-ffmpeg en een schijf van 200 GiB die de
// test stuurt. De ondergrens is daar 5 GiB, en een nieuwe sessie vraagt 10 GiB.
func guarded(t *testing.T, quota int64, logs *bytes.Buffer) (*transcode.Manager, *disk, *endings, string) {
	t.Helper()
	dir := t.TempDir()
	stub := filepath.Join(t.TempDir(), "ffmpeg")
	if err := os.WriteFile(stub, []byte(idleFFmpeg), 0o755); err != nil {
		t.Fatal(err)
	}
	d := &disk{free: 100 * gib, total: 200 * gib}
	rec := &endings{text: map[id.ID]string{}}
	o := transcode.Options{FFmpegPath: stub, Dir: dir, Max: 4, IdleTimeout: time.Hour,
		StartTimeout: 30 * time.Second, QuotaBytes: quota, FreeSpace: d.measure, Recorder: rec}
	if logs != nil {
		o.Log = slog.New(slog.NewTextHandler(&syncWriter{w: logs}, nil))
	}
	m, err := transcode.New(o)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(m.Close)
	m.HoldGuard()
	return m, d, rec, dir
}

type syncWriter struct {
	mu sync.Mutex
	w  *bytes.Buffer
}

func (s *syncWriter) Write(p []byte) (int, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.w.Write(p)
}

func (s *syncWriter) String() string {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.w.String()
}

func mustStart(t *testing.T, m *transcode.Manager, src string) transcode.Session {
	t.Helper()
	s, err := m.Start(context.Background(), params(src, transcode.ModeRemux))
	if err != nil {
		t.Fatal(err)
	}
	return s
}

func running(m *transcode.Manager, s transcode.Session) bool {
	_, ok := m.Get(s.ID)
	return ok
}

// K rij 24, besluit van 23 december 2026: het quotum stopt geen sessie die al
// loopt. Een sessie die de map over het quotum laat groeien blijft leveren
// zolang de schijf ruimte heeft; wel begint er dan niets nieuws.
func TestRunningSessionAboveTheQuotaKeepsServing(t *testing.T) {
	src := source(t)
	const quota = 5_000_000
	m, _, rec, _ := guarded(t, quota, nil)
	s := mustStart(t, m, src)
	fillFile(t, filepath.Join(s.Dir, "seg_00001.m4s"), 2*quota, 0)

	for range 3 {
		m.GuardDisk()
	}
	if !running(m, s) {
		t.Fatal("de sessie boven het quotum is gestopt terwijl de schijf ruimte heeft")
	}
	if text, ended := rec.of(s.ID); ended {
		t.Fatalf("de sessie is vastgelegd als beëindigd: %q", text)
	}
	for _, name := range []string{transcode.PlaylistName, transcode.InitName, "seg_00001.m4s"} {
		if _, err := os.Stat(filepath.Join(s.Dir, name)); err != nil {
			t.Errorf("de lopende sessie levert %s niet meer: %v", name, err)
		}
	}
	if _, err := m.Start(context.Background(), params(src, transcode.ModeRemux)); !errors.Is(err, transcode.ErrFull) {
		t.Fatalf("boven het quotum begon er toch een nieuwe sessie: %v", err)
	}
	if !running(m, s) {
		t.Fatal("de weigering van een nieuwe sessie stopte de lopende")
	}
}

// Een lopende sessie stopt alleen als de schijf zelf bijna vol is. Daarna begint
// er niets zolang de vrije ruimte onder twee keer de ondergrens ligt: anders
// begon dezelfde film meteen opnieuw in de ruimte die zijn opruimen vrijmaakte.
func TestSessionStopsOnlyWhenTheDiskIsAlmostFull(t *testing.T) {
	src := source(t)
	m, d, rec, _ := guarded(t, 0, nil)
	floor := transcode.DiskFloor(200 * gib)
	s := mustStart(t, m, src)

	// Ruim boven, in de zone waar gemeten wordt, en precies op de ondergrens:
	// nergens stopt iets.
	for _, free := range []uint64{100 * gib, 2*floor - 1, floor} {
		d.set(free, nil)
		m.GuardDisk()
		if !running(m, s) {
			t.Fatalf("de sessie stopte bij %d bytes vrij, ondergrens %d", free, floor)
		}
	}

	d.set(floor-1, nil)
	m.GuardDisk()
	if running(m, s) {
		t.Fatal("de sessie loopt nog terwijl de schijf onder de ondergrens zit")
	}
	if got, want := rec.wait(t, s.ID), string(transcode.StateStopped)+": "+transcode.DiskStopText; got != want {
		t.Errorf("de gestopte sessie is vastgelegd als %q, verwacht %q", got, want)
	}
	if _, err := os.Stat(s.Dir); !errors.Is(err, os.ErrNotExist) {
		t.Errorf("de map van de gestopte sessie staat er nog: %v", err)
	}

	for _, free := range []uint64{floor - 1, floor, 2*floor - 1} {
		d.set(free, nil)
		if _, err := m.Start(context.Background(), params(src, transcode.ModeRemux)); !errors.Is(err, transcode.ErrFull) {
			t.Fatalf("bij %d bytes vrij begon er een nieuwe sessie: %v", free, err)
		}
	}
	if got := len(m.List()); got != 0 {
		t.Fatalf("%d sessies na de weigeringen", got)
	}
	d.set(2*floor, nil)
	if _, err := m.Start(context.Background(), params(src, transcode.ModeRemux)); err != nil {
		t.Fatalf("met genoeg vrije ruimte hoort er weer een sessie te beginnen: %v", err)
	}
}

// Wie stopt er eerst: de sessie die de schijf nu vult. Hier is dat de oudste en
// de kleinste van de twee; de jongere en grotere sessie ernaast groeit niet en
// blijft lopen. Stoppen op grootte of op leeftijd zou de verkeerde treffen.
func TestTheSessionThatFillsTheDiskStopsFirst(t *testing.T) {
	src := source(t)
	m, d, rec, _ := guarded(t, 0, nil)
	floor := transcode.DiskFloor(200 * gib)
	grower := mustStart(t, m, src)
	time.Sleep(5 * time.Millisecond) // een latere starttijd voor de tweede
	bystander := mustStart(t, m, src)
	fillFile(t, filepath.Join(bystander.Dir, "seg_00001.m4s"), 8_000_000, 0)

	// Eerste meting, in de zone onder twee keer de ondergrens: er stopt niets.
	d.set(2*floor-1, nil)
	m.GuardDisk()
	if !running(m, grower) || !running(m, bystander) {
		t.Fatal("er stopte een sessie boven de ondergrens")
	}

	fillFile(t, filepath.Join(grower.Dir, "seg_00001.m4s"), 3_000_000, 0)
	d.fullUntilGone(grower.Dir)
	m.GuardDisk()
	if running(m, grower) {
		t.Fatal("de sessie die de schijf vult loopt nog")
	}
	if !running(m, bystander) {
		t.Fatal("de sessie die niet groeide is gestopt")
	}
	if got := rec.wait(t, grower.ID); got != string(transcode.StateStopped)+": "+transcode.DiskStopText {
		t.Errorf("vastgelegd als %q", got)
	}
	if text, ended := rec.of(bystander.ID); ended {
		t.Errorf("de sessie ernaast is vastgelegd als beëindigd: %q", text)
	}
}

// Groeit er geen enkele sessie (iets anders vult de schijf), dan gaat de jongste
// eerst en blijft de oudste het langst staan.
func TestWithoutGrowthTheYoungestSessionStopsFirst(t *testing.T) {
	src := source(t)
	m, d, _, _ := guarded(t, 0, nil)
	floor := transcode.DiskFloor(200 * gib)
	oldest := mustStart(t, m, src)
	time.Sleep(5 * time.Millisecond)
	youngest := mustStart(t, m, src)
	fillFile(t, filepath.Join(oldest.Dir, "seg_00001.m4s"), 8_000_000, 0)

	d.set(2*floor-1, nil)
	m.GuardDisk()
	d.fullUntilGone(youngest.Dir)
	m.GuardDisk()
	if running(m, youngest) {
		t.Fatal("de jongste sessie loopt nog")
	}
	if !running(m, oldest) {
		t.Fatal("de oudste sessie is gestopt terwijl het stoppen van de jongste genoeg was")
	}
}

// Een meting die faalt is geen gemeten tekort: de lopende sessie blijft staan.
// Er begint dan wel niets nieuws, en het log zegt het één keer per storing.
func TestFailedDiskMeasurementStopsNothingAndStartsNothing(t *testing.T) {
	src := source(t)
	var logs bytes.Buffer
	m, d, rec, _ := guarded(t, 0, &logs)
	s := mustStart(t, m, src)

	d.set(0, errors.New("statfs: invoer/uitvoerfout"))
	for range 3 {
		m.GuardDisk()
	}
	if !running(m, s) {
		t.Fatal("een mislukte meting stopte de lopende sessie")
	}
	if text, ended := rec.of(s.ID); ended {
		t.Fatalf("de sessie is vastgelegd als beëindigd: %q", text)
	}
	if _, err := m.Start(context.Background(), params(src, transcode.ModeRemux)); !errors.Is(err, transcode.ErrFull) {
		t.Fatalf("zonder meting begon er een nieuwe sessie: %v", err)
	}
	m.Close() // daarna schrijft niemand meer naar het log
	if got := strings.Count(logs.String(), "lopende sessies blijven staan"); got != 1 {
		t.Errorf("de storing staat %d keer in het log, verwacht 1:\n%s", got, logs.String())
	}
	if !strings.Contains(logs.String(), "nieuwe sessie geweigerd") {
		t.Errorf("de weigering staat niet in het log:\n%s", logs.String())
	}
}

// De bewaking draait vanzelf: de janitor stopt de sessie zonder dat iemand erom
// vraagt. De test wacht op die uitkomst; de grens is er alleen tegen hangen.
func TestTheJanitorGuardsTheDisk(t *testing.T) {
	src, dir := source(t), t.TempDir()
	stub := filepath.Join(t.TempDir(), "ffmpeg")
	if err := os.WriteFile(stub, []byte(idleFFmpeg), 0o755); err != nil {
		t.Fatal(err)
	}
	d := &disk{free: 100 * gib, total: 200 * gib}
	rec := &endings{text: map[id.ID]string{}}
	m, err := transcode.New(transcode.Options{FFmpegPath: stub, Dir: dir, Max: 2, IdleTimeout: time.Hour,
		StartTimeout: 30 * time.Second, FreeSpace: d.measure, Recorder: rec})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(m.Close)
	s := mustStart(t, m, src)
	d.set(transcode.DiskFloor(200*gib)-1, nil)
	if got := rec.wait(t, s.ID); got != string(transcode.StateStopped)+": "+transcode.DiskStopText {
		t.Errorf("vastgelegd als %q", got)
	}
}

// Zonder meting (nil) is er geen schijfbewaking; dat is voor tests. De
// ondergrens zelf: 5% van de schijf, minstens 1 GiB en hooguit 5 GiB.
func TestDiskFloorFollowsTheSizeOfTheDisk(t *testing.T) {
	for total, want := range map[uint64]uint64{
		0:           1 * gib,
		10 * gib:    1 * gib,
		20 * gib:    1 * gib,
		40 * gib:    2 * gib,
		100 * gib:   5 * gib,
		4000 * gib:  5 * gib,
		60*gib + 20: 3*gib + 1,
	} {
		if got := transcode.DiskFloor(total); got != want {
			t.Errorf("DiskFloor(%d) = %d, verwacht %d", total, got, want)
		}
	}
}

// Een volle omzetter weigert op de sessiegrens en telt de map daar niet eerst
// voor: ook met de map precies aan haar quotum is het antwoord "bezet" en niet
// "vol". Met de oude volgorde liep elke geweigerde aanvraag de hele map af.
func TestSessionLimitIsDecidedBeforeTheQuota(t *testing.T) {
	src, dir := source(t), t.TempDir()
	stub := filepath.Join(t.TempDir(), "ffmpeg")
	if err := os.WriteFile(stub, []byte(idleFFmpeg), 0o755); err != nil {
		t.Fatal(err)
	}
	const quota = 5_000_000
	m, err := transcode.New(transcode.Options{FFmpegPath: stub, Dir: dir, Max: 1, IdleTimeout: time.Minute,
		StartTimeout: 10 * time.Second, QuotaBytes: quota})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(m.Close)
	if _, err := m.Start(context.Background(), params(src, transcode.ModeRemux)); err != nil {
		t.Fatal(err)
	}
	// Precies aan het quotum: daar weigert de start al, en stopt er nog niets.
	fillFile(t, filepath.Join(dir, "subtitles", "vers.srt"), quota-treeBytes(dir), 0)
	if got := treeBytes(dir); got != quota {
		t.Fatalf("de opzet staat op %d bytes, niet op het quotum", got)
	}
	if _, err := m.Start(context.Background(), params(src, transcode.ModeRemux)); !errors.Is(err, transcode.ErrBusy) {
		t.Fatalf("een volle omzetter aan het quotum gaf %v", err)
	}
	if got := len(m.List()); got != 1 {
		t.Fatalf("%d sessies, verwacht de ene lopende", got)
	}
}

func treeBytes(dir string) (total int64) {
	_ = filepath.WalkDir(dir, func(_ string, d fs.DirEntry, err error) error {
		if err == nil && !d.IsDir() {
			if info, err := d.Info(); err == nil {
				total += info.Size()
			}
		}
		return nil
	})
	return total
}
