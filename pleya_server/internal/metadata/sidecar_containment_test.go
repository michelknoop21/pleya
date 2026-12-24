package metadata

import (
	"errors"
	"os"
	"path/filepath"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/mediafile"
)

func TestShowSidecarWalksUpButNeverLeavesTheRoot(t *testing.T) {
	base := t.TempDir()
	root := filepath.Join(base, "media")
	show := filepath.Join(root, "Serie")
	if err := os.MkdirAll(filepath.Join(show, "Season 1"), 0o755); err != nil {
		t.Fatal(err)
	}
	write := func(name, plot string) {
		t.Helper()
		if err := os.WriteFile(name, []byte("<tvshow><plot>"+plot+"</plot></tvshow>"), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	target := catalog.MetadataTarget{Kind: "show", MediaRoot: root, MediaPath: "Serie/Season 1/a.mkv"}

	write(filepath.Join(base, "tvshow.nfo"), "boven de root")
	if r, err := (FSSidecar{}).ReadChecked(target); r != nil || err != nil {
		t.Fatalf("een .nfo boven de root telde mee: %+v %v", r, err)
	}
	if err := os.Symlink(filepath.Join(base, "tvshow.nfo"), filepath.Join(show, "tvshow.nfo")); err != nil {
		t.Fatal(err)
	}
	if r, err := (FSSidecar{}).ReadChecked(target); r != nil || !errors.Is(err, mediafile.ErrOutside) {
		t.Fatalf("een .nfo buiten de root werd gelezen: %+v %v", r, err)
	}
	if err := os.Remove(filepath.Join(show, "tvshow.nfo")); err != nil {
		t.Fatal(err)
	}
	write(filepath.Join(show, "tvshow.nfo"), "van de serie")
	if r, err := (FSSidecar{}).ReadChecked(target); err != nil || r == nil || r.Summary != "van de serie" {
		t.Fatalf("de .nfo van de serie is niet gevonden: %+v %v", r, err)
	}
}
