package transcode_test

import (
	"context"
	"errors"
	"io/fs"
	"os"
	"path/filepath"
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

// growingFFmpeg levert bij een remux een afspeellijst met één klein segment en
// wacht dan; bij elke andere modus blijft hij segmenten van 1 MB schrijven, zoals
// een echte ffmpeg bij een lange film zolang de schijf het toelaat.
const growingFFmpeg = `#!/bin/sh
for last; do :; done
dir=$(dirname "$last")
printf 'init' > "$dir/init.mp4"
printf 'segment' > "$dir/seg_00000.m4s"
printf '#EXTM3U\n#EXT-X-MAP:URI="init.mp4"\n#EXTINF:4.000000,\nseg_00000.m4s\n' > "$last"
case " $* " in
*" -c copy "*) exec sleep 3600 ;;
esac
i=1
while :; do
	head -c 1000000 /dev/zero > "$dir/seg_$(printf '%05d' $i).m4s"
	i=$((i + 1))
	sleep 0.1
done
`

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
func (e *endings) of(sid id.ID) string {
	e.mu.Lock()
	defer e.mu.Unlock()
	return e.text[sid]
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

// K rij 24, tijdens het omzetten: het quotum geldt ook voor een sessie die al
// loopt. Een omzetting die blijft schrijven stopt zodra de map boven het quotum
// komt, de map blijft onder het quotum plus wat er in een ronde bij komt, en een
// kleine sessie ernaast loopt door.
func TestQuotaStopsTheSessionThatOutgrowsIt(t *testing.T) {
	src, dir := source(t), t.TempDir()
	stub := filepath.Join(t.TempDir(), "ffmpeg")
	if err := os.WriteFile(stub, []byte(growingFFmpeg), 0o755); err != nil {
		t.Fatal(err)
	}
	const quota, perRound = 20_000_000, 15_000_000 // de stub schrijft 10 MB per seconde
	rec := &endings{text: map[id.ID]string{}}
	m, err := transcode.New(transcode.Options{FFmpegPath: stub, Dir: dir, Max: 3, IdleTimeout: time.Minute,
		StartTimeout: 10 * time.Second, QuotaBytes: quota, Recorder: rec})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(m.Close)

	small, err := m.Start(context.Background(), params(src, transcode.ModeRemux))
	if err != nil {
		t.Fatal(err)
	}
	big, err := m.Start(context.Background(), params(src, transcode.ModeTranscode))
	if err != nil {
		t.Fatal(err)
	}

	var peak int64
	stopped := false
	for deadline := time.Now().Add(8 * time.Second); time.Now().Before(deadline); time.Sleep(50 * time.Millisecond) {
		peak = max(peak, treeBytes(dir))
		if _, running := m.Get(big.ID); !running {
			stopped = true
			break
		}
	}
	if !stopped {
		t.Fatalf("de sessie die blijft schrijven loopt na 8 s nog; de map staat op %d bytes bij een quotum van %d", treeBytes(dir), quota)
	}
	if peak > quota+perRound {
		t.Errorf("de map groeide tot %d bytes, meer dan het quotum van %d plus een ronde", peak, quota)
	}
	if got := rec.of(big.ID); got != string(transcode.StateStopped)+": "+transcode.QuotaStopText {
		t.Errorf("de gestopte sessie is vastgelegd als %q", got)
	}
	// De sessie is uit de lijst zodra het stoppen begint; haar map gaat weg als
	// het proces werkelijk gestopt is.
	for deadline := time.Now().Add(6 * time.Second); time.Now().Before(deadline); time.Sleep(20 * time.Millisecond) {
		if _, err := os.Stat(big.Dir); errors.Is(err, os.ErrNotExist) {
			break
		}
	}
	if _, err := os.Stat(big.Dir); !errors.Is(err, os.ErrNotExist) {
		t.Errorf("de map van de gestopte sessie staat er nog: %v", err)
	}
	if _, running := m.Get(small.ID); !running {
		t.Error("de kleine sessie ernaast is ook gestopt")
	}
	if got := treeBytes(dir); got > quota {
		t.Errorf("na het stoppen staat de map op %d bytes, boven het quotum", got)
	}
	// Er is weer plaats: een nieuwe sessie begint gewoon.
	if _, err := m.Start(context.Background(), params(src, transcode.ModeRemux)); err != nil {
		t.Errorf("na het stoppen hoort er weer een sessie te kunnen beginnen: %v", err)
	}
}

// Een volle omzetter weigert op de sessiegrens en telt de map daar niet eerst
// voor: ook met de map precies aan haar quotum is het antwoord "bezet" en niet
// "vol". Met de oude volgorde liep elke geweigerde aanvraag de hele map af.
func TestSessionLimitIsDecidedBeforeTheQuota(t *testing.T) {
	src, dir := source(t), t.TempDir()
	stub := filepath.Join(t.TempDir(), "ffmpeg")
	if err := os.WriteFile(stub, []byte(growingFFmpeg), 0o755); err != nil {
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
