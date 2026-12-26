package api_test

import (
	"net/http"
	"os"
	"path/filepath"
	"syscall"
	"testing"
	"time"

	"golang.org/x/sys/unix"
)

// K rij 10: nul stat-aanroepen buiten de mounts bij het kiezen van een root.
//
// Er is geen test-fs om in te tellen, dus de kernel telt. Wie een pad door een
// symlink heen opzoekt (stat, open, EvalSymlinks) leest die symlink, en dan zet
// Linux zijn atime vooruit als die ouder is dan zijn mtime (relatime). Blijft de
// atime oud, dan heeft niemand het pad opgezocht. De controle onderaan bewijst op
// dezelfde symlink dat een stat hier wel een spoor achterlaat.
//
// Wat dit dekt zijn roots die tekstueel buiten de mounts liggen: die worden
// geweigerd voordat er iets op schijf wordt opgezocht. Een root binnen een mount
// die als koppeling naar buiten wijst wordt wel bekeken, via os.Root, en dan
// geweigerd; dat staat in TestLinkedLibraryRootMustStayInTheMount.
func TestRefusedRootIsNeverLookedUpOnDisk(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	lib := e.createLibraryViaAPI(t, "Bestaand", "movies", []string{"/media/bestaand"})

	outside := t.TempDir()
	if err := os.Mkdir(filepath.Join(outside, "doel"), 0o755); err != nil {
		t.Fatal(err)
	}
	link := filepath.Join(outside, "link")
	if err := os.Symlink("doel", link); err != nil {
		t.Fatal(err)
	}
	old := time.Now().Add(-72 * time.Hour).Truncate(time.Second)
	ts, err := unix.TimeToTimespec(old)
	if err != nil {
		t.Fatal(err)
	}
	if err := unix.UtimesNanoAt(unix.AT_FDCWD, link, []unix.Timespec{ts, ts}, unix.AT_SYMLINK_NOFOLLOW); err != nil {
		t.Fatal(err)
	}
	lookedUp := func() bool {
		t.Helper()
		info, err := os.Lstat(link)
		if err != nil {
			t.Fatal(err)
		}
		return info.Sys().(*syscall.Stat_t).Atim.Sec != old.Unix()
	}

	for _, root := range []string{link, link + "/films", link + "/../link/films", "/media/../" + link + "/films"} {
		for _, call := range []struct {
			method, path string
			body         map[string]any
		}{
			{http.MethodPost, "/pleya/v1/libraries", map[string]any{"title": "Buiten", "kind": "movies", "root_paths": []string{root}}},
			{http.MethodPatch, "/pleya/v1/libraries/" + lib.ID, map[string]any{"root_paths": []string{root}}},
		} {
			rec := e.do(call.method, call.path, call.body)
			if rec.Code != http.StatusBadRequest || errorCode(t, rec) != "storage.root_not_offered" {
				t.Fatalf("%s met %s gaf %d: %s", call.method, root, rec.Code, rec.Body.String())
			}
			if lookedUp() {
				t.Fatalf("%s met %s zocht het geweigerde pad op", call.method, root)
			}
		}
	}

	_, _ = os.Stat(link + "/films")
	if !lookedUp() {
		// Zonder atime (noatime) zegt de meting hierboven niets. Op een eigen
		// machine is dat overslaan; in CI zou de rij dan stil onbewezen blijven,
		// dus daar is het een fout.
		const msg = "dit bestandssysteem houdt geen atime bij (noatime); de meting zegt hier niets"
		if os.Getenv("CI") != "" {
			t.Fatal(msg + ", en in CI mag deze test niet overgeslagen worden")
		}
		t.Skip(msg)
	}
}
