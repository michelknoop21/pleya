package transcode_test

import (
	"context"
	"errors"
	"os"
	"path/filepath"
	"testing"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/transcode"
)

// K rij 24: aan het quotum begint er niets nieuws, een lopende sessie blijft
// staan, en alleen een oude uitgepakte ondertitel maakt plaats.
func TestQuotaRefusesANewSessionAndProtectsTheRunningOne(t *testing.T) {
	src, dir := source(t), t.TempDir()
	m, err := transcode.New(transcode.Options{Dir: dir, Max: 3, IdleTimeout: time.Minute, StartTimeout: 30 * time.Second, QuotaBytes: 5_000_000})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(m.Close)
	first, err := m.Start(context.Background(), params(src, transcode.ModeRemux))
	if err != nil {
		t.Fatal(err)
	}
	fill := func(name string, size int64, age time.Duration) string {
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

	old := fill(filepath.Join(dir, "subtitles", "oud.srt"), 6_000_000, time.Hour)
	second, err := m.Start(context.Background(), params(src, transcode.ModeRemux))
	if err != nil {
		t.Fatalf("een oude ondertitel hoort plaats te maken: %v", err)
	}
	if _, err := os.Stat(old); !errors.Is(err, os.ErrNotExist) {
		t.Errorf("de oude ondertitel staat er nog: %v", err)
	}

	fresh := fill(filepath.Join(dir, "subtitles", "vers.srt"), 1_000, 0)
	segment := fill(filepath.Join(first.Dir, "seg_00900.m4s"), 6_000_000, time.Hour)
	if _, err := m.Start(context.Background(), params(src, transcode.ModeRemux)); !errors.Is(err, transcode.ErrFull) {
		t.Fatalf("boven het quotum: %v", err)
	}
	for _, name := range []string{fresh, segment} {
		if _, err := os.Stat(name); err != nil {
			t.Errorf("%s is opgeruimd terwijl het in gebruik is", name)
		}
	}
	if got := len(m.List()); got != 2 {
		t.Fatalf("%d sessies, verwacht de twee lopende", got)
	}
	if err := m.Stop(first.ID); err != nil {
		t.Fatal(err)
	}
	if _, err := m.Start(context.Background(), params(src, transcode.ModeRemux)); err != nil {
		t.Fatalf("na het stoppen is er weer plaats: %v", err)
	}
	_ = second
}
