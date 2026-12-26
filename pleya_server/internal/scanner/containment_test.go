//go:build unix

package scanner_test

import (
	"bytes"
	"context"
	"errors"
	"log/slog"
	"os"
	"path/filepath"
	"strings"
	"syscall"
	"testing"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/ffprobe"
	"github.com/edde746/plezy/pleya_server/internal/mediafile"
	"github.com/edde746/plezy/pleya_server/internal/scanner"
	"github.com/edde746/plezy/pleya_server/internal/testsupport"
)

func link(t *testing.T, target, name string) {
	t.Helper()
	if err := os.MkdirAll(filepath.Dir(name), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(target, name); err != nil {
		t.Fatal(err)
	}
}

// present telt de bestandsrijen die niet als verdwenen gemarkeerd staan.
func (h *harness) present() (n int) {
	h.t.Helper()
	if err := h.pool.QueryRow(context.Background(), `SELECT count(*) FROM media_files WHERE missing_since IS NULL`).Scan(&n); err != nil {
		h.t.Fatal(err)
	}
	return n
}

func (h *harness) titles() string {
	var out []string
	for _, it := range h.items() {
		out = append(out, it.Title)
	}
	return strings.Join(out, ",")
}

// withLog geeft de scanner een leesbaar log en de mount als grens.
func (h *harness) withLog(mounts ...string) *bytes.Buffer {
	var log bytes.Buffer
	h.sc = scanner.New(scanner.Options{Store: h.store, Prober: ffprobe.New("ffprobe", time.Minute),
		Logger: slog.New(slog.NewTextHandler(&log, nil)), Concurrency: 1, Mounts: mounts})
	return &log
}

func TestScanSkipsWhatLeavesTheRootAndSaysSo(t *testing.T) {
	h := newHarness(t, "movies")
	log := h.withLog()
	outside := t.TempDir()
	testsupport.MakeVideo(t, filepath.Join(outside, "Geheim (2001).mkv"), 1)
	testsupport.MakeVideo(t, h.path("Echt (2000)", "Echt (2000).mkv"), 1)
	testsupport.MakeVideo(t, h.path("bron", "Binnen (2002).mkv"), 2)
	link(t, "../bron/Binnen (2002).mkv", h.path("Relatief (2003)", "Relatief (2003).mkv"))
	link(t, h.path("bron", "Binnen (2002).mkv"), h.path("Absoluut (2004)", "Absoluut (2004).mkv"))
	link(t, filepath.Join(outside, "Geheim (2001).mkv"), h.path("Buiten (2001)", "Buiten (2001).mkv"))
	link(t, outside, h.path("Buitenmap"))
	if err := syscall.Mkfifo(h.path("Pijp (2005).mkv"), 0o644); err != nil {
		t.Skip(err)
	}

	h.scanAllowingErrors()
	if got := h.titles(); strings.Contains(got, "Buiten") || strings.Contains(got, "Geheim") || strings.Contains(got, "Pijp") ||
		!strings.Contains(got, "Echt") || !strings.Contains(got, "Relatief") || !strings.Contains(got, "Absoluut") {
		t.Fatalf("titels na de scan: %s", got)
	}
	out := log.String()
	for _, want := range []string{"Buiten (2001)/Buiten (2001).mkv", "Buitenmap", "Pijp (2005).mkv", "wijst buiten de bibliotheek"} {
		if !strings.Contains(out, want) {
			t.Errorf("het log noemt %q niet:\n%s", want, out)
		}
	}
	if strings.Contains(out, outside) {
		t.Errorf("het log noemt het doel:\n%s", out)
	}
	// De grootte is die van het bestand en niet die van de koppeling.
	var size, real int64
	if err := h.pool.QueryRow(context.Background(), `SELECT size_bytes FROM media_files WHERE relative_path LIKE 'Relatief%'`).Scan(&size); err != nil {
		t.Fatal(err)
	}
	if info, err := os.Stat(h.path("bron", "Binnen (2002).mkv")); err == nil {
		real = info.Size()
	}
	if size != real {
		t.Errorf("grootte %d, verwacht %d", size, real)
	}
	if again := h.scanAllowingErrors(); again.FilesChanged != 0 || again.FilesNew != 0 || again.FilesRenamed != 0 {
		t.Errorf("een tweede ronde ziet wijzigingen: %+v", again)
	}
}

// Wat vóór deze grens in de catalogus kwam, verdwijnt niet bij de eerste scan:
// de rij en de kijkstatus blijven, alleen openen wordt geweigerd.
func TestKnownFileThatLeavesTheRootKeepsItsRow(t *testing.T) {
	h := newHarness(t, "movies")
	testsupport.MakeVideo(t, h.path("Een (2000)", "Een (2000).mkv"), 1)
	testsupport.MakeVideo(t, h.path("Twee (2001)", "Twee (2001).mkv"), 1)
	h.scan()
	before := h.titles()
	outside := filepath.Join(t.TempDir(), "film.mkv")
	name := h.path("Een (2000)", "Een (2000).mkv")
	if err := os.Rename(name, outside); err != nil {
		t.Fatal(err)
	}
	link(t, outside, name)
	stats := h.scanAllowingErrors()
	if h.titles() != before || h.present() != 2 || stats.FilesMissing != 0 || stats.WalkProblems != 0 {
		t.Fatalf("titels %q (was %q), aanwezig %d, stats %+v", h.titles(), before, h.present(), stats)
	}
	if stats.Errors == 0 || !strings.Contains(stats.LastError, "wijst buiten de bibliotheek") {
		t.Fatalf("de beheerder ziet niet waarom: %+v", stats)
	}
}

// Een mount die niet te lezen is, of een root die er niet meer binnen ligt, zegt
// niets over de bestanden.
func TestUnreadableRootEmptiesNothing(t *testing.T) {
	h := newHarness(t, "movies")
	testsupport.MakeVideo(t, h.path("Een (2000)", "Een (2000).mkv"), 1)
	h.scan()
	away := h.root + "-weg"
	if err := os.Rename(h.root, away); err != nil {
		t.Fatal(err)
	}
	defer os.RemoveAll(away)
	h.withLog(filepath.Dir(h.root))
	check := func(what string) {
		t.Helper()
		stats := h.scanAllowingErrors()
		if stats.RootsIncomplete != 1 || stats.FilesMissing != 0 || h.present() != 1 || !strings.Contains(h.titles(), "Een") {
			t.Fatalf("%s: stats %+v, titels %q", what, stats, h.titles())
		}
	}
	check("root weg")
	outside, err := os.MkdirTemp("", "buiten") // t.TempDir ligt naast de root, dus binnen de mount
	if err != nil {
		t.Fatal(err)
	}
	defer os.RemoveAll(outside)
	testsupport.MakeVideo(t, filepath.Join(outside, "Ander (2009).mkv"), 1)
	if err := os.Symlink(outside, h.root); err != nil {
		t.Fatal(err)
	}
	check("root buiten de mount")
}

// failingProber geeft de leesfout van een share die tijdens de ronde wegvalt.
type failingProber struct{ err error }

func (p failingProber) Probe(context.Context, mediafile.Source) (*ffprobe.Result, error) {
	return nil, p.err
}

// Een bestand dat gewijzigd is en daarna niet te openen valt, houdt zijn versie.
// Zonder die regel ruimt dezelfde ronde de titel op.
func TestOpenFailureDuringProbeKeepsTheVersion(t *testing.T) {
	h := newHarness(t, "movies")
	name := h.path("Een (2000)", "Een (2000).mkv")
	testsupport.MakeVideo(t, name, 1)
	h.scan()
	if err := os.Remove(name); err != nil {
		t.Fatal(err)
	}
	testsupport.MakeVideo(t, name, 2)
	h.sc = scanner.New(scanner.Options{Store: h.store, Logger: slog.New(slog.DiscardHandler), Concurrency: 1,
		Prober: failingProber{&os.PathError{Op: "open", Path: "x", Err: syscall.EIO}}})
	if stats := h.scanAllowingErrors(); stats.Errors != 1 {
		t.Fatalf("stats %+v", stats)
	}
	if got := h.titles(); got != "Een" {
		t.Fatalf("na een leesfout: %q", got)
	}
}

func TestSignatureStaysInsideTheRoot(t *testing.T) {
	root, outside := t.TempDir(), filepath.Join(t.TempDir(), "geheim")
	testsupport.WriteFile(t, outside, "geheim")
	link(t, outside, filepath.Join(root, "film.mkv"))
	if _, _, err := scanner.Signature(mediafile.Source{Root: root, Rel: "film.mkv"}, 6); !errors.Is(err, mediafile.ErrOutside) {
		t.Fatalf("handtekening over een bestand buiten de root: %v", err)
	}
}

// Een bestand met een filmnaam dat geen film is, wordt opgenomen als onleesbaar en
// niet als verdwenen. Een volgende ronde verandert daar niets aan.
func TestReferenceListIsRegisteredAsUnreadable(t *testing.T) {
	h := newHarness(t, "movies")
	other := h.path("Echt (2000)", "Echt (2000).mp4")
	testsupport.MakeVideo(t, other, 1, "-movflags", "frag_keyframe+empty_moov+default_base_moof")
	testsupport.WriteFile(t, h.path("Lijst (2001)", "Lijst (2001).mkv"), `<?xml version="1.0"?>
<MPD xmlns="urn:mpeg:dash:schema:mpd:2011" profiles="urn:mpeg:dash:profile:isoff-on-demand:2011" type="static" mediaPresentationDuration="PT1S" minBufferTime="PT1S"><Period><AdaptationSet mimeType="video/mp4"><Representation id="1" bandwidth="1000" codecs="avc1.42c00d" width="320" height="180"><BaseURL>`+other+`</BaseURL></Representation></AdaptationSet></Period></MPD>
`)
	for round := range 2 {
		stats := h.scanAllowingErrors()
		if h.present() != 2 || stats.FilesMissing != 0 || stats.WalkProblems != 0 || h.titles() != "Echt" {
			t.Fatalf("ronde %d: aanwezig %d, titels %q, stats %+v", round, h.present(), h.titles(), stats)
		}
		if round == 0 && (stats.Errors != 1 || !strings.Contains(stats.LastError, ffprobe.ErrNotMedia.Error())) {
			t.Fatalf("de beheerder ziet niet waarom: %+v", stats)
		}
	}
}
