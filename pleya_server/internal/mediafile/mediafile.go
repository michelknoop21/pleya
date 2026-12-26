// Package mediafile is de enige plek die een bestand van de mediashare opent.
//
// Wie op de share mag schrijven, mag daarmee nog niet bepalen wat de server
// buiten de bibliotheek leest. Een pad controleren en daarna op naam openen
// houdt dat niet tegen: tussen die twee stappen kan een map of bestand
// verwisseld worden. Daarom loopt elke opening via os.Root, dat bij elke stap
// in het pad weigert de root te verlaten, en krijgt een ander programma
// (ffmpeg, ffprobe) de geopende descriptor en nooit het pad.
//
// Een harde koppeling is hier niet te herkennen: dat is geen verwijzing maar
// een tweede naam voor hetzelfde bestand, zonder spoor van de eerste. Hij kan
// alleen binnen hetzelfde bestandssysteem bestaan en alleen gemaakt worden door
// iemand die het bestand daar al kan bereiken.
package mediafile

import (
	"errors"
	"io/fs"
	"os"
	"os/exec"
	"path"
	"path/filepath"
	"runtime"
	"slices"
	"strconv"
	"strings"
	"syscall"
)

var (
	// ErrOutside: het pad komt buiten de geregistreerde root uit. De tekst noemt
	// het doel bewust niet; dat hoort niet in een log of antwoord.
	ErrOutside = errors.New("wijst buiten de bibliotheek")
	// ErrNotRegular: geen gewoon bestand (map, fifo, socket of device).
	ErrNotRegular = errors.New("geen gewoon bestand")
)

// Refused zegt of een opening om beleid geweigerd is. Een leesfout van de schijf
// valt hier nooit onder: die zegt niets over of het bestand er hoort te zijn.
func Refused(err error) bool { return errors.Is(err, ErrOutside) || errors.Is(err, ErrNotRegular) }

// Source wijst één bestand aan als (root, pad daarbinnen).
type Source struct {
	// Mounts zijn de mediamappen die de beheerder aan de server gaf. Een
	// bibliotheekroot moet in een ervan liggen en mag er ook als koppeling niet
	// uit wijzen. Een mount boven de root is de keuze van de beheerder en mag
	// wel een koppeling zijn; een root die zelf de mount is, mag dat niet.
	// Zonder mounts is er geen grens boven de root: dat is alleen voor bestanden
	// van de server zelf en voor tests.
	Mounts []string
	Root   string
	Rel    string
}

// Local wijst een bestand aan dat de server zelf schreef, zoals een cachebestand.
// Het begrenst niets: de hele naam moet van de server zelf komen. Een naam uit
// de database of uit een aanvraag hoort in Rel van een Source met een vaste Root.
func Local(name string) Source {
	return Source{Root: filepath.Dir(name), Rel: filepath.Base(name)}
}

// Path is het pad voor logs, bestandsnamen en sleutels. Nooit om te openen.
func (s Source) Path() string { return path.Join(s.Root, s.Rel) }

// Open opent het bestand voor lezen. De aanroeper sluit het.
func (s Source) Open() (*os.File, error) {
	r, err := s.OpenRoot()
	if err != nil {
		return nil, err
	}
	defer r.Close()
	return r.Open(s.Rel)
}

// Stat beschrijft het bestand dat Open zou geven.
func (s Source) Stat() (fs.FileInfo, error) {
	f, err := s.Open()
	if err != nil {
		return nil, err
	}
	defer f.Close()
	return f.Stat()
}

// Root is een geopende bibliotheekroot.
type Root struct {
	r *os.Root
	// names zijn de namen waaronder de root bekend is. os.Root weigert elke
	// absolute koppeling, ook een die binnen de root blijft; met deze namen is
	// zo'n koppeling terug te brengen tot een pad binnen de root.
	names []string
}

// OpenRoot opent de root zelf.
//
// Met mounts faalt hij dicht: een root die onder geen enkele mount valt wordt
// geweigerd, en een root die zelf de mount is mag geen koppeling zijn. Alleen
// een Source zonder mounts (een bestand van de server zelf, of een test) wordt
// op naam geopend.
func (s Source) OpenRoot() (*Root, error) {
	root := filepath.Clean(s.Root)
	if len(s.Mounts) == 0 {
		r, err := os.OpenRoot(root)
		if err != nil {
			return nil, err
		}
		return &Root{r: r, names: rootNames(root)}, nil
	}

	// De mount is de keuze van de beheerder: een root mag er ook onder zijn
	// echte naam in liggen.
	mount := ""
	for _, m := range s.Mounts {
		for _, name := range rootNames(filepath.Clean(m)) {
			if within(name, root) && len(name) > len(mount) {
				mount = name
			}
		}
	}
	if mount == "" {
		return nil, refuse(root, ErrOutside)
	}
	if mount == root {
		return openMountAsRoot(root)
	}

	outer, err := os.OpenRoot(mount)
	if err != nil {
		return nil, err
	}
	defer outer.Close()
	rel, err := filepath.Rel(mount, root)
	if err != nil {
		return nil, refuse(root, ErrOutside)
	}
	inner, err := outer.OpenRoot(rel)
	if escaped(err) {
		if rel, err = resolve(outer, rootNames(mount), rel); err == nil {
			inner, err = outer.OpenRoot(rel)
		}
	}
	if err != nil {
		return nil, wrap(root, err)
	}
	return &Root{r: inner, names: rootNames(root)}, nil
}

// openMountAsRoot opent een root die zelf de mount is. Boven hem ligt geen
// grens meer, dus mag hij zelf geen koppeling zijn: anders bepaalt wie die map
// kan vervangen waar de bibliotheek begint. De vergelijking na het openen sluit
// uit dat de map tussen de controle en het openen is verwisseld.
func openMountAsRoot(root string) (*Root, error) {
	before, err := os.Lstat(root)
	if err != nil {
		return nil, err
	}
	if !before.IsDir() {
		return nil, refuse(root, ErrOutside)
	}
	r, err := os.OpenRoot(root)
	if err != nil {
		return nil, err
	}
	after, err := r.Stat(".")
	if err != nil || !os.SameFile(before, after) {
		r.Close()
		return nil, refuse(root, ErrOutside)
	}
	return &Root{r: r, names: rootNames(root)}, nil
}

// Close sluit de root; bestanden die eruit geopend zijn blijven bruikbaar.
func (r *Root) Close() error { return r.r.Close() }

// ReadDir leest één map binnen de root, op naam gesorteerd. Een koppeling die
// de root verlaat wordt geweigerd; "." is de root zelf.
//
// Niet via os.Root.FS: dat weigert namen die geen geldige UTF-8 zijn, en die
// komen op oude NAS-schijven gewoon voor.
func (r *Root) ReadDir(rel string) ([]fs.DirEntry, error) {
	f, err := r.r.Open(rel)
	if err != nil {
		return nil, wrap(rel, err)
	}
	defer f.Close()
	entries, err := f.ReadDir(-1)
	if err != nil {
		return nil, wrap(rel, err)
	}
	slices.SortFunc(entries, func(a, b fs.DirEntry) int { return strings.Compare(a.Name(), b.Name()) })
	return entries, nil
}

// Open opent een gewoon bestand binnen de root.
func (r *Root) Open(rel string) (*os.File, error) {
	// O_NONBLOCK: een fifo zonder schrijver laat een gewone open eeuwig wachten.
	const flags = os.O_RDONLY | syscall.O_NONBLOCK
	f, err := r.r.OpenFile(rel, flags, 0)
	if escaped(err) {
		var inside string
		if inside, err = resolve(r.r, r.names, rel); err == nil {
			f, err = r.r.OpenFile(inside, flags, 0)
		}
	}
	if err != nil {
		return nil, wrap(rel, err)
	}
	info, err := f.Stat()
	if err == nil && !info.Mode().IsRegular() {
		err = refuse(rel, ErrNotRegular)
	}
	if err != nil {
		f.Close()
		return nil, err
	}
	return f, nil
}

// Stat beschrijft waar rel op uitkomt, zonder het te openen.
func (r *Root) Stat(rel string) (fs.FileInfo, error) {
	info, err := r.r.Stat(rel)
	if escaped(err) {
		var inside string
		if inside, err = resolve(r.r, r.names, rel); err == nil {
			info, err = r.r.Stat(inside)
		}
	}
	if err != nil {
		return nil, wrap(rel, err)
	}
	return info, nil
}

// Input geeft de geopende bron door aan een programma en levert de naam waaronder
// dat programma hem opent. Het pad gaat niet mee: ffmpeg zou het zelf opnieuw
// opzoeken, en dan is elke controle hiervoor weer waardeloos. Via de descriptor
// opent het programma precies het bestand dat hier geopend is. Op Linux
// (/proc/self/fd) krijgt het een eigen leespositie; elders (/dev/fd) is het
// dezelfde descriptor en deelt het de leespositie met de aanroeper. De
// aanroeper sluit f na cmd.Start.
func Input(cmd *exec.Cmd, f *os.File) string {
	cmd.ExtraFiles = append(cmd.ExtraFiles, f)
	return inputName(len(cmd.ExtraFiles) - 1)
}

// FirstInput is de naam die Input geeft voor het eerste bestand van een opdracht.
func FirstInput() string { return inputName(0) }

func inputName(i int) string {
	dir := "/dev/fd/"
	if runtime.GOOS == "linux" {
		dir = "/proc/self/fd/"
	}
	return dir + strconv.Itoa(3+i) // 0, 1 en 2 zijn stdin, stdout en stderr
}

// maxLinks is dezelfde grens als die van de kernel.
const maxLinks = 40

// resolve volgt de koppelingen in rel zelf en geeft een pad binnen de root
// zonder koppelingen, of ErrOutside. Het raakt niets buiten de root aan. Het
// antwoord is alleen een aanwijzing: de opening erna gaat weer door os.Root.
func resolve(r *os.Root, names []string, rel string) (string, error) {
	todo := strings.Split(path.Clean(filepath.ToSlash(rel)), "/")
	done := "."
	for links := 0; len(todo) > 0; {
		next := path.Join(done, todo[0])
		todo = todo[1:]
		if !filepath.IsLocal(next) {
			return "", ErrOutside
		}
		info, err := r.Lstat(next)
		if err != nil {
			return "", err
		}
		if info.Mode()&fs.ModeSymlink == 0 {
			done = next
			continue
		}
		if links++; links > maxLinks {
			return "", syscall.ELOOP
		}
		target, err := r.Readlink(next)
		if err != nil {
			return "", err
		}
		target = filepath.ToSlash(target)
		if !path.IsAbs(target) {
			// Een relatieve koppeling mag via de map erboven weer binnenkomen.
			target = path.Join(filepath.ToSlash(names[0]), done, target)
		}
		inside, ok := strip(names, path.Clean(target))
		if !ok {
			return "", ErrOutside
		}
		todo = append(strings.Split(inside, "/"), todo...)
		done = "."
	}
	return done, nil
}

func strip(names []string, target string) (string, bool) {
	for _, name := range names {
		if within(name, target) {
			if rel, err := filepath.Rel(name, target); err == nil {
				return filepath.ToSlash(rel), true
			}
		}
	}
	return "", false
}

func rootNames(root string) []string {
	names := []string{root}
	if real, err := filepath.EvalSymlinks(root); err == nil && real != root {
		names = append(names, real)
	}
	return names
}

// within rekent met "/": op Windows valt daardoor alleen een root die zelf de
// mount is binnen een mount, en wordt al het andere geweigerd. Windows wordt
// niet ondersteund; dicht falen is daar de bedoeling.
func within(dir, name string) bool {
	return name == dir || strings.HasPrefix(name, strings.TrimSuffix(dir, "/")+"/")
}

// escaped herkent de weigering van os.Root. De standaardbibliotheek exporteert
// die fout niet; elke andere fout van deze aanroepen draagt een errno.
func escaped(err error) bool {
	var errno syscall.Errno
	return err != nil && !errors.As(err, &errno)
}

func refuse(rel string, err error) error { return &fs.PathError{Op: "open", Path: rel, Err: err} }

// wrap houdt de oorzaak en het gevraagde pad vast, en laat al het andere weg.
func wrap(rel string, err error) error {
	var errno syscall.Errno
	if errors.As(err, &errno) {
		return refuse(rel, errno)
	}
	return refuse(rel, ErrOutside)
}
