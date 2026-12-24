package scanner

import (
	"cmp"
	"context"
	"io/fs"
	"path"
	"strings"

	"github.com/edde746/plezy/pleya_server/internal/mediafile"
	"github.com/edde746/plezy/pleya_server/internal/nameparse"
)

// Entry is één bestand zoals de wandeling het aantrof.
type Entry struct {
	RelPath string
	Dir     string
	Base    string // bestandsnaam zonder extensie
	Kind    nameparse.Kind
	Size    int64
	Mtime   int64
	Inode   int64 // 0 betekent: het bestandssysteem gaf er geen
}

// skipDirs zijn mappen die geen bibliotheek-inhoud dragen. Een scanner die hier
// wel doorheen loopt vindt de miniaturen en de prullenbak van een NAS terug als
// bibliotheekitems.
var skipDirs = map[string]bool{
	"@eadir":                    true,
	"#recycle":                  true,
	"#snapshot":                 true,
	".@__thumb":                 true,
	"lost+found":                true,
	".ds_store":                 true,
	"$recycle.bin":              true,
	"system volume information": true,
}

// SkipDir zegt of de wandeling een map met deze naam overslaat. De wachter op
// nieuwe bestanden (internal/fswatch) volgt dezelfde regel, zodat hij nooit een
// map bewaakt die de scan niet bezoekt.
func SkipDir(name string) bool {
	return skipDirs[strings.ToLower(name)] || strings.HasPrefix(name, ".")
}

// Walk loopt één root af en geeft elk bruikbaar bestand terug.
//
// Fouten op losse mappen zijn geen scanfout: een map waar deze uid niet in mag
// hoort gemeld te worden, niet de hele ronde af te breken. Een fout op de root
// zelf is dat wel, want dan is er niets gescand en zou alles verdwenen lijken.
//
// Een koppeling die buiten de root uitkomt, en alles wat geen gewoon bestand is,
// wordt overgeslagen en gemeld met een fout waarvoor mediafile.Refused waar is.
// Zo'n overgeslagen pad is gezien en geen gat in de wandeling. Een koppeling
// binnen de root telt als het bestand waar hij op uitkomt; mappen worden nooit
// via een koppeling bezocht.
func Walk(ctx context.Context, root string, onEntry func(Entry) error, onProblem func(path string, err error)) error {
	return walkIn(ctx, mediafile.Source{Root: root}, onEntry, onProblem)
}

func walkIn(ctx context.Context, src mediafile.Source, onEntry func(Entry) error, onProblem func(path string, err error)) error {
	r, err := src.OpenRoot()
	if err != nil {
		return err
	}
	defer r.Close()
	if onProblem == nil {
		onProblem = func(string, error) {}
	}
	problem := func(rel string, err error) { onProblem(path.Join(src.Root, rel), err) }

	var walk func(dir string) error
	walk = func(dir string) error {
		if err := ctx.Err(); err != nil {
			return err
		}
		entries, err := r.ReadDir(cmp.Or(dir, "."))
		if err != nil {
			problem(dir, err)
			return nil
		}
		for _, d := range entries {
			if err := ctx.Err(); err != nil {
				return err
			}
			name := d.Name()
			rel := path.Join(dir, name)
			if d.IsDir() {
				if SkipDir(name) {
					continue
				}
				if err := walk(rel); err != nil {
					return err
				}
				continue
			}
			if strings.HasPrefix(name, ".") {
				continue
			}
			kind := nameparse.Classify(name)
			link := d.Type()&fs.ModeSymlink != 0
			if kind == nameparse.KindOther && !link {
				continue
			}

			info, err := d.Info()
			if err != nil {
				problem(rel, err)
				continue
			}
			// De inode blijft die van de koppeling zelf: twee paden met de inode van
			// hetzelfde doel zouden als een hernoeming gelezen worden.
			inode := inodeOf(info)
			if link {
				target, err := r.Stat(rel)
				if mediafile.Refused(err) {
					problem(rel, err)
					continue
				}
				if err == nil {
					info = target
				}
				// Een koppeling binnen de root waarvan het doel nu niet te lezen is
				// blijft een gezien pad: dat is geen verdwenen bestand.
			}
			if kind == nameparse.KindOther {
				continue
			}
			if !info.Mode().IsRegular() && info.Mode()&fs.ModeSymlink == 0 {
				problem(rel, mediafile.ErrNotRegular)
				continue
			}

			if err := onEntry(Entry{
				RelPath: rel,
				Dir:     dir,
				Base:    strings.TrimSuffix(name, path.Ext(name)),
				Kind:    kind,
				Size:    info.Size(),
				Mtime:   info.ModTime().Unix(),
				Inode:   inode,
			}); err != nil {
				return err
			}
		}
		return nil
	}
	return walk("")
}
