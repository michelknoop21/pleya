// Package fswatch merkt dat er in een bibliotheekmap een mediabestand bij is
// gekomen en vraagt dan een scan van die bibliotheek aan.
//
// Hoofdstuk 7.3 van de architectuur: events zijn een versnelling, nooit de enige
// bron. Dit pakket scant daarom zelf niets en houdt geen eigen beeld van de
// bibliotheek bij. Het zegt alleen "nu", en de bestaande scanronde doet de rest.
// De geplande ronde blijft het vangnet voor alles wat hier gemist wordt: een
// netwerkshare levert geen inotify-events, een volle eventbuffer laat er vallen,
// en een limiet van de kernel kan het bewaken helemaal onmogelijk maken. In dat
// laatste geval stopt Run met één logregel en blijft de server werken.
//
// inotify bewaakt één map en niet haar submappen. De wachter loopt daarom elke
// root af en legt per map een watch, met dezelfde regels als de scan: binnen de
// mediamappen van de beheerder, zonder mappen via een koppeling te bezoeken, en
// zonder de mappen die scanner.SkipDir overslaat. Een event is nooit meer dan
// een aanleiding: wat er gelezen wordt bepaalt de scan, met zijn eigen grenzen.
package fswatch

import (
	"cmp"
	"context"
	"errors"
	"log/slog"
	"os"
	"path/filepath"
	"strings"
	"syscall"
	"time"

	"github.com/fsnotify/fsnotify"

	"github.com/edde746/plezy/pleya_server/internal/mediafile"
	"github.com/edde746/plezy/pleya_server/internal/nameparse"
	"github.com/edde746/plezy/pleya_server/internal/scanner"
)

const (
	// DefaultQuiet is hoe lang het stil moet zijn voordat de scan start. Een
	// bestand dat gekopieerd wordt geeft bij elke schrijfactie een event; pas als
	// die ophouden is er iets om te scannen. Er is bewust geen bovengrens: de
	// scanner keurt een half gekopieerde MKV goed, dus een scan midden in een
	// kopie geeft een titel (en een melding) voor een onaf bestand. Een map
	// waarin onafgebroken geschreven wordt wacht op de geplande ronde.
	DefaultQuiet = 30 * time.Second
	// DefaultRefresh is hoe vaak de lijst met roots opnieuw gelezen wordt, voor
	// een bibliotheek die via de API is toegevoegd, gewijzigd of verwijderd.
	DefaultRefresh = time.Minute
)

// Root is één bibliotheekroot die bewaakt wordt.
type Root struct {
	// Library is de sleutel waarmee Trigger wordt aangeroepen.
	Library string
	Path    string
}

// Options stelt Run in.
type Options struct {
	// Mounts zijn de mediamappen van de beheerder; zie mediafile.Source.
	Mounts []string
	// Roots geeft de roots die nu bewaakt moeten worden. Een fout laat de
	// bestaande watches staan tot de volgende verversing.
	Roots func(context.Context) ([]Root, error)
	// Trigger vraagt een scan van één bibliotheek aan. false betekent dat er nu
	// geen scan bij kon, bijvoorbeeld omdat er al een loopt of wacht: de wachter
	// probeert het na een nieuwe rustperiode opnieuw, want de lopende ronde kan
	// de map met het nieuwe bestand al voorbij zijn.
	Trigger func(ctx context.Context, library string) bool
	Log     *slog.Logger

	Quiet   time.Duration
	Refresh time.Duration

	// open is de naad voor tests; leeg betekent fsnotify.
	open func() (source, error)
}

// source is wat de wachter van fsnotify gebruikt.
type source interface {
	Add(path string) error
	Remove(path string) error
	WatchList() []string
	Events() <-chan fsnotify.Event
	Errors() <-chan error
	Close() error
}

type fsnotifySource struct{ *fsnotify.Watcher }

func (s fsnotifySource) Events() <-chan fsnotify.Event { return s.Watcher.Events }
func (s fsnotifySource) Errors() <-chan error          { return s.Watcher.Errors }

func openFsnotify() (source, error) {
	w, err := fsnotify.NewWatcher()
	if err != nil {
		return nil, err
	}
	return fsnotifySource{w}, nil
}

type watcher struct {
	opts  Options
	src   source
	roots map[string]string // rootpad naar bibliotheek
	// pending: per bibliotheek het laatste moment waarop er iets veranderde en
	// waarvoor nog geen scan is aangevraagd.
	pending map[string]time.Time
	resync  bool
}

// Run bewaakt de bibliotheken tot ctx stopt. Kan het bewaken niet (geen inotify,
// limiet bereikt), dan schrijft Run één waarschuwing en keert terug; de
// aanroeper hoeft daar niets mee, want de geplande scan loopt los hiervan.
func Run(ctx context.Context, opts Options) {
	if opts.Quiet <= 0 {
		opts.Quiet = DefaultQuiet
	}
	if opts.Refresh <= 0 {
		opts.Refresh = DefaultRefresh
	}
	if opts.Log == nil {
		opts.Log = slog.New(slog.DiscardHandler)
	}
	if opts.open == nil {
		opts.open = openFsnotify
	}

	src, err := opts.open()
	if err != nil {
		giveUp(opts.Log, err)
		return
	}
	defer src.Close()

	w := &watcher{opts: opts, src: src, roots: map[string]string{}, pending: map[string]time.Time{}}
	refresh := time.NewTimer(0)
	defer refresh.Stop()
	fire := time.NewTimer(time.Hour)
	fire.Stop()
	defer fire.Stop()

	for {
		var err error
		select {
		case <-ctx.Done():
			return
		case <-refresh.C:
			err = w.syncRoots(ctx)
			refresh.Reset(opts.Refresh)
		case ev, ok := <-src.Events():
			if !ok {
				return
			}
			err = w.handle(ctx, ev)
		case werr, ok := <-src.Errors():
			if !ok {
				return
			}
			// Een volle buffer betekent dat er events weg zijn. Welke is niet te
			// zeggen, dus elke bibliotheek krijgt een scan en de mappen worden
			// opnieuw afgelopen. Andere fouten zeggen niets over de bibliotheek.
			if errors.Is(werr, fsnotify.ErrEventOverflow) {
				for _, lib := range w.roots {
					w.touch(lib)
				}
				w.resync = true
				refresh.Reset(0)
			}
		case <-fire.C:
			w.flush(ctx)
		}
		if err != nil {
			if ctx.Err() == nil {
				giveUp(opts.Log, err)
			}
			return
		}
		if wait, ok := w.nextDue(); ok {
			fire.Reset(wait)
		} else {
			fire.Stop()
		}
	}
}

// giveUp is de ene logregel van de terugval. Bewust zonder pad en zonder de
// fouttekst van het systeem, want die kan een pad dragen.
func giveUp(log *slog.Logger, err error) {
	log.Warn("direct scannen bij nieuwe bestanden staat uit; de geplande scan blijft werken",
		slog.String("reason", reason(err)))
}

func reason(err error) string {
	switch {
	case errors.Is(err, syscall.ENOSPC):
		return "limiet fs.inotify.max_user_watches bereikt"
	case errors.Is(err, syscall.EMFILE), errors.Is(err, syscall.ENFILE):
		return "limiet fs.inotify.max_user_instances of open bestanden bereikt"
	case errors.Is(err, syscall.ENOSYS), errors.Is(err, errors.ErrUnsupported):
		return "bestandsbewaking wordt hier niet ondersteund"
	case errors.Is(err, fsnotify.ErrClosed):
		return "bestandsbewaking is gesloten"
	default:
		return "bestandsbewaking is niet beschikbaar"
	}
}

// fatal zegt of een fout van Add betekent dat bewaken als geheel niet kan. Een
// map die net verdwenen is of die deze uid niet mag lezen is dat niet: die slaat
// de wachter over, en de geplande scan meldt haar zoals altijd.
func fatal(err error) bool {
	for _, target := range []error{syscall.ENOSPC, syscall.EMFILE, syscall.ENFILE, syscall.ENOSYS,
		errors.ErrUnsupported, fsnotify.ErrClosed} {
		if errors.Is(err, target) {
			return true
		}
	}
	return false
}

// syncRoots brengt de watches in lijn met de roots van nu.
func (w *watcher) syncRoots(ctx context.Context) error {
	roots, err := w.opts.Roots(ctx)
	if err != nil {
		return nil
	}
	want := make(map[string]string, len(roots))
	for _, root := range roots {
		want[filepath.Clean(root.Path)] = root.Library
	}

	changed := false
	for path := range w.roots {
		if _, ok := want[path]; !ok {
			w.removeTree(path)
			delete(w.roots, path)
			changed = true
		}
	}
	// Een root waarvan de watch verdwenen is (de map was even weg, of de schijf
	// is opnieuw gekoppeld) wordt opnieuw afgelopen, net als een nieuwe root.
	watched := map[string]bool{}
	for _, path := range w.src.WatchList() {
		watched[path] = true
	}
	for path, lib := range want {
		if _, ok := w.roots[path]; ok && watched[path] && !w.resync {
			w.roots[path] = lib
			continue
		}
		// Een root die nu niet te openen is (schijf niet gekoppeld, buiten de
		// mediamappen) blijft uit w.roots en komt bij de volgende verversing
		// opnieuw aan de beurt.
		if _, err := w.addTree(ctx, path, ""); err != nil {
			if fatal(err) {
				return err
			}
			continue
		}
		if _, ok := w.roots[path]; !ok {
			changed = true
		}
		w.roots[path] = lib
	}
	w.resync = false
	if changed {
		w.opts.Log.Info("bibliotheekmappen worden bewaakt op nieuwe bestanden",
			slog.Int("roots", len(w.roots)), slog.Int("watches", len(w.src.WatchList())))
	}
	return ctx.Err()
}

// addTree legt een watch op rel binnen root en op elke map eronder, en zegt of
// er een mediabestand in staat. Alleen een fout waarvoor fatal waar is of een
// root die niet te openen is komt terug; al het andere is één overgeslagen map.
func (w *watcher) addTree(ctx context.Context, root, rel string) (media bool, err error) {
	r, err := mediafile.Source{Mounts: w.opts.Mounts, Root: root}.OpenRoot()
	if err != nil {
		return false, err
	}
	defer r.Close()

	var walk func(rel string) error
	walk = func(rel string) error {
		if err := ctx.Err(); err != nil {
			return err
		}
		// Eerst de watch en dan pas lezen: een bestand dat ertussen verschijnt
		// zit dan in de lijst of in een event, en nooit in geen van beide.
		dir := filepath.Join(root, rel)
		if err := w.src.Add(dir); err != nil {
			if fatal(err) {
				return err
			}
			return nil
		}
		entries, err := r.ReadDir(cmp.Or(rel, "."))
		if err != nil {
			// Niet te lezen, of een pad dat de root verlaat: dan ook geen watch.
			_ = w.src.Remove(dir)
			return nil
		}
		for _, d := range entries {
			name := d.Name()
			switch {
			case d.IsDir():
				// Een koppeling naar een map is voor ReadDir geen map en wordt
				// dus niet gevolgd, net als in de scan.
				if scanner.SkipDir(name) {
					continue
				}
				if err := walk(filepath.Join(rel, name)); err != nil {
					return err
				}
			case isMedia(name):
				media = true
			}
		}
		return nil
	}
	if err := walk(rel); err != nil {
		return media, err
	}
	return media, nil
}

func (w *watcher) removeTree(root string) {
	for _, path := range w.src.WatchList() {
		if _, ok := within(root, path); ok {
			_ = w.src.Remove(path)
		}
	}
}

// handle verwerkt één event. Alleen een nieuw of beschreven mediabestand, of een
// nieuwe map met een mediabestand erin, telt als wijziging.
func (w *watcher) handle(ctx context.Context, ev fsnotify.Event) error {
	// Een hernoemde of verplaatste map houdt in de kernel haar watches, en
	// fsnotify kent ze nog onder het oude pad: de map zelf laat het daarna los,
	// haar submappen niet. Daarom gaat de hele oude boom hier weg. Ligt de nieuwe
	// naam binnen de bibliotheek, dan volgt er een Create en legt addTree verse
	// watches; ligt hij erbuiten, dan blijft er niets achter.
	if ev.Has(fsnotify.Rename) {
		w.removeTree(ev.Name)
	}
	if !ev.Has(fsnotify.Create) && !ev.Has(fsnotify.Write) {
		return nil
	}
	root, lib, rel, ok := w.locate(ev.Name)
	if !ok || rel == "" {
		return nil
	}
	name := filepath.Base(rel)
	if isMedia(name) {
		w.touch(lib)
		return nil
	}
	if !ev.Has(fsnotify.Create) || scanner.SkipDir(name) {
		return nil
	}
	// Een nieuwe map heeft nog geen watch. Lstat en niet Stat: een koppeling
	// naar een map wordt niet bewaakt. Een map die met inhoud en al de
	// bibliotheek in is geschoven geeft alleen dit ene event, dus haar inhoud
	// telt hier mee.
	info, err := os.Lstat(ev.Name)
	if err != nil || !info.IsDir() {
		return nil
	}
	media, err := w.addTree(ctx, root, rel)
	if err != nil {
		if fatal(err) {
			return err
		}
		return nil
	}
	if media {
		w.touch(lib)
	}
	return nil
}

// locate zoekt de bewaakte root waar een pad onder valt.
func (w *watcher) locate(path string) (root, lib, rel string, ok bool) {
	for candidate, library := range w.roots {
		if r, in := within(candidate, path); in && len(candidate) > len(root) {
			root, lib, rel, ok = candidate, library, r, true
		}
	}
	return root, lib, rel, ok
}

// within geeft het pad binnen root, of false als path er niet onder valt.
func within(root, path string) (string, bool) {
	if path == root {
		return "", true
	}
	prefix := strings.TrimSuffix(root, string(filepath.Separator)) + string(filepath.Separator)
	if !strings.HasPrefix(path, prefix) {
		return "", false
	}
	return path[len(prefix):], true
}

func isMedia(name string) bool {
	return !strings.HasPrefix(name, ".") && nameparse.Classify(name) == nameparse.KindVideo
}

func (w *watcher) touch(lib string) { w.pending[lib] = time.Now() }

func (w *watcher) nextDue() (time.Duration, bool) {
	var next time.Time
	for _, last := range w.pending {
		if at := last.Add(w.opts.Quiet); next.IsZero() || at.Before(next) {
			next = at
		}
	}
	if next.IsZero() {
		return 0, false
	}
	return max(time.Until(next), 0), true
}

// flush vraagt een scan aan voor elke bibliotheek waarvan de rustperiode om is.
func (w *watcher) flush(ctx context.Context) {
	now := time.Now()
	for lib, last := range w.pending {
		if last.Add(w.opts.Quiet).After(now) {
			continue
		}
		if w.opts.Trigger(ctx, lib) {
			delete(w.pending, lib)
			continue
		}
		// Er kon geen scan bij. Opnieuw wachten, vanaf nu.
		w.pending[lib] = now
	}
}
