//go:build unix

package mediafile_test

import (
	"errors"
	"io"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"syscall"
	"testing"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/mediafile"
)

// share is een mount met een bibliotheek erin, en ernaast een map die de server
// niet hoort te leveren.
type share struct{ base, mount, root, outside string }

func newShare(t *testing.T) share {
	t.Helper()
	base := t.TempDir()
	s := share{base, filepath.Join(base, "media"), filepath.Join(base, "media", "films"), filepath.Join(base, "config")}
	for _, d := range []string{filepath.Join(s.root, "Film"), filepath.Join(s.mount, "series"), s.outside} {
		if err := os.MkdirAll(d, 0o755); err != nil {
			t.Fatal(err)
		}
	}
	s.write(t, filepath.Join(s.root, "Film", "film.mkv"), "film")
	s.write(t, filepath.Join(s.mount, "series", "serie.mkv"), "serie")
	s.write(t, filepath.Join(s.outside, "geheim"), "geheim")
	return s
}

func (s share) write(t *testing.T, name, body string) {
	t.Helper()
	if err := os.WriteFile(name, []byte(body), 0o644); err != nil {
		t.Fatal(err)
	}
}

func (s share) link(t *testing.T, target, name string) {
	t.Helper()
	if err := os.Symlink(target, filepath.Join(s.root, name)); err != nil {
		t.Fatal(err)
	}
}

func (s share) src(rel string) mediafile.Source {
	return mediafile.Source{Mounts: []string{s.mount}, Root: s.root, Rel: rel}
}

func TestOpenStaysInsideTheRoot(t *testing.T) {
	s := newShare(t)
	s.link(t, "Film/film.mkv", "relatief.mkv")
	s.link(t, filepath.Join(s.root, "Film", "film.mkv"), "absoluut.mkv")
	s.link(t, filepath.Join(s.root, "Film"), "map")
	s.link(t, "map/film.mkv", "keten.mkv")
	s.link(t, "../films/Film/film.mkv", "omweg.mkv")
	s.link(t, "../../config/geheim", "uit-relatief")
	s.link(t, filepath.Join(s.outside, "geheim"), "uit-absoluut")
	s.link(t, s.outside, "uit-map")
	s.link(t, "uit-map/geheim", "uit-keten")
	s.link(t, "../series/serie.mkv", "andere-bibliotheek.mkv")
	s.link(t, filepath.Join(s.outside, "bestaat-niet"), "uit-dangling")
	s.link(t, "lus", "lus")

	for _, rel := range []string{"Film/film.mkv", "relatief.mkv", "absoluut.mkv", "map/film.mkv", "keten.mkv", "omweg.mkv"} {
		f, err := s.src(rel).Open()
		if err != nil {
			t.Errorf("%s hoort te openen: %v", rel, err)
			continue
		}
		body, _ := io.ReadAll(f)
		f.Close()
		if string(body) != "film" {
			t.Errorf("%s = %q", rel, body)
		}
	}
	for _, rel := range []string{"uit-relatief", "uit-absoluut", "uit-map/geheim", "uit-keten", "andere-bibliotheek.mkv",
		"uit-dangling", "../series/serie.mkv"} {
		f, err := s.src(rel).Open()
		if err == nil {
			f.Close()
		}
		if !errors.Is(err, mediafile.ErrOutside) || !mediafile.Refused(err) {
			t.Errorf("%s hoort geweigerd te worden, kreeg %v", rel, err)
			continue
		}
		if strings.Contains(err.Error(), s.outside) {
			t.Errorf("de melding over %s noemt het doel: %v", rel, err)
		}
	}
	// Weg is iets anders dan geweigerd, en een lus is geen van beide.
	if _, err := s.src("weg.mkv").Open(); !errors.Is(err, fs.ErrNotExist) || mediafile.Refused(err) {
		t.Errorf("ontbrekend bestand gaf %v", err)
	}
	if _, err := s.src("lus").Open(); err == nil || mediafile.Refused(err) {
		t.Errorf("lus gaf %v", err)
	}
}

func TestRootThatIsALink(t *testing.T) {
	s := newShare(t)
	in, out := filepath.Join(s.mount, "binnen"), filepath.Join(s.mount, "buiten")
	if err := os.Symlink(s.root, in); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(s.outside, out); err != nil {
		t.Fatal(err)
	}
	mounts := []string{s.mount}
	if f, err := (mediafile.Source{Mounts: mounts, Root: in, Rel: "Film/film.mkv"}).Open(); err != nil {
		t.Errorf("een root die binnen de mount blijft hoort te werken: %v", err)
	} else {
		f.Close()
	}
	if _, err := (mediafile.Source{Mounts: mounts, Root: out, Rel: "geheim"}).Open(); !errors.Is(err, mediafile.ErrOutside) {
		t.Errorf("een root die de mount verlaat gaf %v", err)
	}
	// De mount zelf is de keuze van de beheerder.
	alias := filepath.Join(s.base, "alias")
	if err := os.Symlink(s.mount, alias); err != nil {
		t.Fatal(err)
	}
	if f, err := (mediafile.Source{Mounts: []string{alias}, Root: filepath.Join(alias, "films"), Rel: "Film/film.mkv"}).Open(); err != nil {
		t.Errorf("mount via een koppeling: %v", err)
	} else {
		f.Close()
	}
}

func TestOnlyRegularFilesOpen(t *testing.T) {
	s := newShare(t)
	if err := syscall.Mkfifo(filepath.Join(s.root, "pijp.mkv"), 0o644); err != nil {
		t.Skip(err)
	}
	done := make(chan error, 2)
	go func() {
		for _, rel := range []string{"pijp.mkv", "Film"} {
			f, err := s.src(rel).Open()
			if err == nil {
				f.Close()
			}
			done <- err
		}
	}()
	for range 2 {
		select {
		case err := <-done:
			if !errors.Is(err, mediafile.ErrNotRegular) {
				t.Errorf("kreeg %v", err)
			}
		case <-time.After(5 * time.Second):
			t.Fatal("openen van een fifo bleef hangen")
		}
	}
}

// Het programma opent de bron zelf, na de controle. Wordt het pad in die tussentijd
// verwisseld, dan moet het nog steeds het gecontroleerde bestand zijn.
func TestInputSurvivesASwappedPath(t *testing.T) {
	s := newShare(t)
	f, err := s.src("Film/film.mkv").Open()
	if err != nil {
		t.Fatal(err)
	}
	defer f.Close()
	name := filepath.Join(s.root, "Film", "film.mkv")
	if err := os.Remove(name); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(filepath.Join(s.outside, "geheim"), name); err != nil {
		t.Fatal(err)
	}
	cmd := exec.Command("cat")
	cmd.Args = append(cmd.Args, mediafile.Input(cmd, f))
	if cmd.Args[1] != mediafile.FirstInput() {
		t.Fatalf("naam %q", cmd.Args[1])
	}
	out, err := cmd.Output()
	if err != nil || string(out) != "film" {
		t.Fatalf("programma las %q, %v", out, err)
	}
}

// Verwisselen tijdens het openen: het antwoord is het echte bestand of een
// weigering, nooit de inhoud van buiten.
func TestSwappingWhileOpening(t *testing.T) {
	s := newShare(t)
	name := filepath.Join(s.root, "Film")
	stop := make(chan struct{})
	swapped := make(chan struct{})
	s.write(t, filepath.Join(s.outside, "film.mkv"), "geheim")
	go func() {
		defer close(swapped)
		for {
			select {
			case <-stop:
				return
			default:
			}
			_ = os.Rename(name, name+".echt")
			_ = os.Symlink(s.outside, name)
			_ = os.Remove(name)
			_ = os.Rename(name+".echt", name)
		}
	}()
	defer func() { close(stop); <-swapped }()
	for deadline := time.Now().Add(500 * time.Millisecond); time.Now().Before(deadline); {
		f, err := s.src("Film/film.mkv").Open()
		if err != nil {
			continue
		}
		body, _ := io.ReadAll(f)
		f.Close()
		if string(body) != "film" {
			t.Fatalf("las %q van buiten de root", body)
		}
	}
}

// Is de root zelf de mount, dan ligt er geen grens meer boven: hij mag dan geen
// koppeling zijn, ook niet een die pas na het instellen is neergezet.
func TestRootThatIsTheMountMayNotBeALink(t *testing.T) {
	s := newShare(t)
	own := []string{s.root}
	if f, err := (mediafile.Source{Mounts: own, Root: s.root, Rel: "Film/film.mkv"}).Open(); err != nil {
		t.Fatalf("een gewone map als root en mount hoort te werken: %v", err)
	} else {
		f.Close()
	}

	if err := os.Rename(s.root, s.root+".echt"); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(s.outside, s.root); err != nil {
		t.Fatal(err)
	}
	src := mediafile.Source{Mounts: own, Root: s.root, Rel: "geheim"}
	f, err := src.Open()
	if err == nil {
		f.Close()
	}
	if !errors.Is(err, mediafile.ErrOutside) || !mediafile.Refused(err) {
		t.Fatalf("een root die als koppeling zijn eigen mount is gaf %v", err)
	}
	if strings.Contains(err.Error(), s.outside) {
		t.Errorf("de melding noemt het doel: %v", err)
	}
	if r, err := src.OpenRoot(); err == nil {
		r.Close()
		t.Error("OpenRoot opende een root die een koppeling is")
	}
	// Ook een koppeling naar een map binnen dezelfde share is geen eigen keuze
	// van de beheerder meer.
	if err := os.Remove(s.root); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(filepath.Join(s.mount, "series"), s.root); err != nil {
		t.Fatal(err)
	}
	if _, err := (mediafile.Source{Mounts: own, Root: s.root, Rel: "serie.mkv"}).Open(); !errors.Is(err, mediafile.ErrOutside) {
		t.Errorf("een root die naar een andere bibliotheek wijst gaf %v", err)
	}
}

// Een root die onder geen enkele mount valt wordt geweigerd en niet stil
// zonder grens geopend.
func TestRootOutsideEveryMountIsRefused(t *testing.T) {
	s := newShare(t)
	for name, src := range map[string]mediafile.Source{
		"buiten de mount":       {Mounts: []string{s.mount}, Root: s.outside, Rel: "geheim"},
		"naast de mount":        {Mounts: []string{s.root}, Root: filepath.Join(s.mount, "series"), Rel: "serie.mkv"},
		"voorvoegsel van mount": {Mounts: []string{s.mount}, Root: s.mount + "-kopie", Rel: "x"},
		"boven de mount":        {Mounts: []string{s.root}, Root: s.mount, Rel: "series/serie.mkv"},
	} {
		f, err := src.Open()
		if err == nil {
			f.Close()
		}
		if !errors.Is(err, mediafile.ErrOutside) || !mediafile.Refused(err) {
			t.Errorf("%s: kreeg %v", name, err)
		}
		if r, err := src.OpenRoot(); err == nil {
			r.Close()
			t.Errorf("%s: OpenRoot opende de root", name)
		}
	}
	// Een mount die de beheerder als koppeling opgaf dekt ook de root onder de
	// echte naam.
	alias := filepath.Join(s.base, "alias")
	if err := os.Symlink(s.mount, alias); err != nil {
		t.Fatal(err)
	}
	if f, err := (mediafile.Source{Mounts: []string{alias}, Root: s.root, Rel: "Film/film.mkv"}).Open(); err != nil {
		t.Errorf("root onder de echte naam van de mount: %v", err)
	} else {
		f.Close()
	}
}
