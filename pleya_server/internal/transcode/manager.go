package transcode

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"log/slog"
	"math"
	"os"
	"os/exec"
	"path/filepath"
	"slices"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
	"syscall"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/mediafile"
)

// Fouten die een aanroeper op code afhandelt.
var (
	// ErrBusy: het maximum aantal gelijktijdige sessies is bereikt.
	ErrBusy = errors.New("transcode: alle sessies zijn bezet")
	// ErrFailed: ffmpeg haalde geen speelbare uitvoer. De tekst draagt het eind
	// van zijn foutuitvoer voor het log, niet voor de client.
	ErrFailed = errors.New("transcode: ffmpeg leverde geen uitvoer")
	// ErrStopped: de sessie is gestopt terwijl hij nog opstartte (een beheerder,
	// of Close). Anders dan ErrFailed: er is niets misgegaan en er volgt geen
	// nieuwe poging.
	ErrStopped = errors.New("transcode: sessie gestopt tijdens het opstarten")
	// ErrNotFound: de sessie bestaat niet (meer).
	ErrNotFound = errors.New("transcode: sessie niet gevonden")
)

// State is waar een sessie staat.
type State string

const (
	StateRunning  State = "running"
	StateFinished State = "finished"
	StateFailed   State = "failed"
	StateStopped  State = "stopped"
)

// Session is één lopende of afgelopen omzetting.
type Session struct {
	ID        id.ID
	UserID    id.ID
	VersionID id.ID
	Mode      Mode
	HW        HWAccel
	Dir       string
	StartedAt time.Time
	LastBeat  time.Time
	State     State
	// StartMs is het eerste tijdstempel van de stream, en omdat de segmenten
	// filmtijd dragen de positie in de film waar hij begint: gemeten aan het
	// eerste segment, niet overgenomen uit de aanvraag.
	StartMs int64
}

// Params is wat Start nodig heeft. De uitvoermap kiest de manager zelf.
type Params struct {
	UserID    id.ID
	VersionID id.ID
	Job       Job
}

// Recorder bewaart het verloop van sessies, voor beheer en na een herstart.
type Recorder interface {
	Started(ctx context.Context, s Session) error
	Ended(ctx context.Context, id id.ID, state State, errText string) error
	// ResetRunning zet sessies die een herstart overleefden op stopped.
	ResetRunning(ctx context.Context) error
}

// Options zijn de instellingen van een Manager.
type Options struct {
	FFmpegPath string
	// FFprobePath meet waar een omzetting met een startpositie werkelijk begint.
	FFprobePath string
	// Dir is de transcodemap; elke sessie krijgt een eigen submap.
	Dir string
	// Max is het aantal gelijktijdige sessies; 0 betekent geen enkele.
	Max int
	// IdleTimeout is hoe lang een sessie zonder hartslag of aanvraag leeft.
	IdleTimeout time.Duration
	// StartTimeout is hoe lang Start op het eerste segment wacht.
	StartTimeout time.Duration
	// SubtitleWait is hoe lang een aanvraag op een ingebed spoor wacht (standaard 30 s).
	SubtitleWait time.Duration
	// SubtitleTimeout begrenst de extractie zelf, los van de aanvraag (standaard 10 minuten).
	SubtitleTimeout time.Duration
	// SubtitleGrace is hoe lang een extractie zonder wachtende aanvraag doorloopt, zodat
	// een herhaling na Retry-After kan aansluiten (standaard 15 s).
	SubtitleGrace time.Duration
	// SubtitleCacheBytes begrenst de map met uitgepakte sporen (standaard 512 MiB).
	SubtitleCacheBytes int64
	// QuotaBytes is de grens waarboven er geen nieuwe sessie begint; 0 betekent
	// geen grens. Een lopende sessie stopt er niet om. Zie makeRoom.
	QuotaBytes int64
	// FreeSpace meet de vrije en de totale ruimte van de schijf onder de
	// transcodemap; de server geeft DiskFree. Hiermee stopt een lopende sessie
	// als de schijf bijna vol is en begint er dan niets nieuws (guardDisk,
	// makeRoom). Zonder (nil) is er geen bewaking van de schijf: dat is voor
	// tests die er niet over gaan.
	FreeSpace  func(dir string) (free, total uint64, err error)
	HW         HWAccel
	RenderNode string
	// HWReason zegt waarom er geen hardwareversnelling is, voor beheer.
	HWReason string
	Recorder Recorder
	Log      *slog.Logger
}

// Manager houdt de sessies bij en bewaakt de ffmpeg-processen.
type Manager struct {
	o Options

	mu             sync.Mutex
	sessions       map[id.ID]*running
	subtitleFailed map[string]time.Time
	subtitles      subtitleWork
	// afterSubtitleMiss is a test hook between a cache miss and joining the queue; nil otherwise.
	afterSubtitleMiss func()
	closed            bool
	// guard houdt één ronde van guardDisk tegelijk; lastSize en measureFailed
	// zijn van die ronde.
	guard         sync.Mutex
	lastSize      map[id.ID]int64
	measureFailed bool
	// guardHeld laat een test de ronden zelf draaien; de server zet hem nooit.
	guardHeld atomic.Bool
	stop      chan struct{}
	wg        sync.WaitGroup

	// subtitleCache houdt een cachehit en een opruimronde uit elkaar: wat een hit
	// net teruggaf is vers en wordt dus niet meer verwijderd.
	subtitleCache sync.Mutex
}

type running struct {
	s      Session
	cancel context.CancelFunc
	done   chan struct{}
	reason State  // gezet door Stop, voor wat de wachter erna meldt
	why    string // de tekst bij reason, voor beheer
}

// New maakt een Manager en ruimt wat een vorige run achterliet op.
func New(o Options) (*Manager, error) {
	if o.Log == nil {
		o.Log = slog.Default()
	}
	if o.IdleTimeout <= 0 {
		o.IdleTimeout = 60 * time.Second
	}
	if o.StartTimeout <= 0 {
		o.StartTimeout = 30 * time.Second
	}
	if o.SubtitleWait <= 0 {
		o.SubtitleWait = 30 * time.Second
	}
	if o.SubtitleTimeout <= 0 {
		o.SubtitleTimeout = 10 * time.Minute
	}
	if o.SubtitleGrace <= 0 {
		o.SubtitleGrace = subtitleFailureMemory
	}
	if o.SubtitleCacheBytes <= 0 {
		o.SubtitleCacheBytes = maxSubtitleCacheBytes
	}
	if o.FFmpegPath == "" {
		o.FFmpegPath = "ffmpeg"
	}
	if o.FFprobePath == "" {
		o.FFprobePath = "ffprobe"
	}
	if err := os.MkdirAll(o.Dir, 0o750); err != nil {
		return nil, fmt.Errorf("transcodemap: %w", err)
	}
	// Een herstart laat geen proces achter dat we nog kunnen bereiken, dus wat
	// er in de map staat is afval. Behalve de uitgepakte ondertitels: die horen bij
	// hun bron en niet bij dit proces, en opnieuw uitpakken kost een hele film lezen.
	entries, _ := os.ReadDir(o.Dir)
	for _, e := range entries {
		if e.Name() == subtitleDirName {
			removeSubtitleTemps(filepath.Join(o.Dir, e.Name()))
			continue
		}
		_ = os.RemoveAll(filepath.Join(o.Dir, e.Name()))
	}
	if o.Recorder != nil {
		if err := o.Recorder.ResetRunning(context.Background()); err != nil {
			return nil, fmt.Errorf("sessies terugzetten: %w", err)
		}
	}
	m := &Manager{subtitleFailed: map[string]time.Time{}, subtitles: subtitleWork{jobs: map[string]*subtitleJob{}}, o: o, sessions: map[id.ID]*running{}, stop: make(chan struct{})}
	m.wg.Add(1)
	go m.janitor()
	return m, nil
}

// Enabled zegt of deze manager sessies mag starten.
func (m *Manager) Enabled() bool { return m != nil && m.o.Max > 0 }

// Max is het aantal gelijktijdige sessies dat deze manager toelaat.
func (m *Manager) Max() int { return m.o.Max }

// HWReason is waarom er geen hardwareversnelling is; leeg als die er wel is.
func (m *Manager) HWReason() string { return m.o.HWReason }

// HW is de hardwareversnelling die deze manager gebruikt.
func (m *Manager) HW() HWAccel { return m.o.HW }

// Start zet een sessie op en wacht tot het eerste segment er ligt. Faalt een
// omzetting met hardwareversnelling, dan probeert hij het één keer in software:
// een bron die de GPU niet aankan hoort geen gebroken afspeelpoging op te leveren.
func (m *Manager) Start(ctx context.Context, p Params) (Session, error) {
	// Eerst de sessiegrens: die kost niets. De map tellen is een wandeling over
	// alle segmenten en hoort niet bij elke aanvraag die toch geweigerd wordt.
	if m.full() {
		return Session{}, ErrBusy
	}
	if err := m.makeRoom(); err != nil {
		return Session{}, err
	}
	sess, err := m.startWith(ctx, p, m.o.HW)
	if err != nil && errors.Is(err, ErrFailed) && !errors.Is(err, ErrStopped) && m.o.HW != HWNone && p.Job.Mode == ModeTranscode {
		m.o.Log.Warn("omzetten met hardware mislukte, nieuwe poging in software", slog.String("error", err.Error()))
		return m.startWith(ctx, p, HWNone)
	}
	return sess, err
}

// full zegt of er geen sessie meer bij kan.
func (m *Manager) full() bool {
	m.mu.Lock()
	defer m.mu.Unlock()
	return m.closed || m.o.Max <= 0 || len(m.sessions) >= m.o.Max
}

func (m *Manager) startWith(ctx context.Context, p Params, hw HWAccel) (Session, error) {
	// Vóór het slot: een trage NAS mag de andere sessies niet ophouden. ffmpeg
	// erft de descriptor, dus hier kan hij na het starten dicht.
	input, err := p.Job.Input.Open()
	if err != nil {
		return Session{}, fmt.Errorf("%w: bron openen: %w", ErrFailed, err)
	}
	defer input.Close()
	if p.Job.SubtitlePath != "" {
		if err := m.checkBurnSubtitle(ctx, p.Job.SubtitlePath); err != nil {
			return Session{}, err
		}
	}
	m.mu.Lock()
	if m.closed {
		m.mu.Unlock()
		return Session{}, ErrBusy
	}
	if m.o.Max <= 0 || len(m.sessions) >= m.o.Max {
		m.mu.Unlock()
		return Session{}, ErrBusy
	}
	sid := id.New()
	dir, err := filepath.Abs(filepath.Join(m.o.Dir, sid.String()))
	if err != nil {
		m.mu.Unlock()
		return Session{}, err
	}
	job := p.Job
	job.OutDir = dir
	job.HW, job.RenderNode = hw, m.o.RenderNode
	job.InputPath = mediafile.FirstInput()
	args, err := BuildArgs(job)
	if err != nil {
		m.mu.Unlock()
		return Session{}, err
	}
	if err := os.MkdirAll(dir, 0o750); err != nil {
		m.mu.Unlock()
		return Session{}, fmt.Errorf("sessiemap: %w", err)
	}

	if job.SubtitlePath != "" {
		if err := os.Link(job.SubtitlePath, filepath.Join(dir, "subtitle")); err != nil {
			_ = os.RemoveAll(dir)
			m.mu.Unlock()
			return Session{}, fmt.Errorf("ondertitel voorbereiden: %w", err)
		}
	}
	runCtx, cancel := context.WithCancel(context.Background())
	cmd := exec.CommandContext(runCtx, m.o.FFmpegPath, args...)
	mediafile.Input(cmd, input)
	if job.SubtitlePath != "" {
		cmd.Dir = dir
		if !filepath.IsAbs(cmd.Path) {
			cmd.Path, err = filepath.Abs(cmd.Path)
		}
		if err != nil {
			cancel()
			_ = os.RemoveAll(dir)
			m.mu.Unlock()
			return Session{}, err
		}
	}
	cmd.Cancel = func() error { return cmd.Process.Signal(syscall.SIGTERM) }
	cmd.WaitDelay = 5 * time.Second
	var stderr tailBuffer
	cmd.Stderr = &stderr

	now := time.Now()
	used := HWNone
	if job.Mode == ModeTranscode && !job.HDR {
		used = hw
	}
	r := &running{
		s: Session{ID: sid, UserID: p.UserID, VersionID: p.VersionID, Mode: job.Mode, HW: used,
			Dir: dir, StartedAt: now, LastBeat: now, State: StateRunning},
		cancel: cancel, done: make(chan struct{}),
	}
	if err := cmd.Start(); err != nil {
		m.mu.Unlock()
		cancel()
		_ = os.RemoveAll(dir)
		return Session{}, fmt.Errorf("%w: %v", ErrFailed, err)
	}
	m.sessions[sid] = r
	m.mu.Unlock()

	if m.o.Recorder != nil {
		if err := m.o.Recorder.Started(ctx, r.s); err != nil {
			m.o.Log.Warn("transcodesessie niet vastgelegd", slog.String("error", err.Error()))
		}
	}
	m.wg.Add(1)
	go m.wait(r, cmd, &stderr)

	if err := m.waitReady(ctx, r, &stderr); err != nil {
		_ = m.Stop(sid)
		return Session{}, err
	}
	if job.StartMs > 0 {
		start, err := m.measureStart(ctx, dir)
		if err != nil {
			// Zonder meting weet niemand welke positie de speler meldt, en een
			// verkeerde positie komt in de kijkstatus terecht.
			_ = m.Stop(sid)
			return Session{}, fmt.Errorf("%w: startpositie niet te meten: %v", ErrFailed, err)
		}
		m.mu.Lock()
		r.s.StartMs = start
		m.mu.Unlock()
	}
	return m.snapshot(r), nil
}

// measureStart leest uit het initsegment en het eerste segment op welke tijd
// van de film de stream begint. ffmpeg kiest bij een gekopieerd spoor het
// keyframe vóór de gevraagde positie, en waar dat ligt staat alleen in de uitvoer.
func (m *Manager) measureStart(ctx context.Context, dir string) (int64, error) {
	ctx, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()
	out, err := exec.CommandContext(ctx, m.o.FFprobePath, "-v", "error", "-show_entries", "format=start_time", "-of", "csv=p=0",
		"concat:"+filepath.Join(dir, InitName)+"|"+filepath.Join(dir, fmt.Sprintf(SegmentPattern, 0))).Output()
	if err != nil {
		return 0, err
	}
	sec, err := strconv.ParseFloat(strings.TrimSpace(string(out)), 64)
	if err != nil || sec < 0 {
		return 0, fmt.Errorf("onleesbare starttijd %q", strings.TrimSpace(string(out)))
	}
	return int64(math.Round(sec * 1000)), nil
}

func (m *Manager) wait(r *running, cmd *exec.Cmd, stderr *tailBuffer) {
	defer m.wg.Done()
	err := cmd.Wait()
	m.mu.Lock()
	state := StateFinished
	text := ""
	switch {
	case r.reason != "":
		state, text = r.reason, r.why
	case err != nil:
		state = StateFailed
		text = strings.TrimSpace(stderr.String())
		if text == "" {
			text = err.Error()
		}
	}
	r.s.State = state
	m.mu.Unlock()
	close(r.done)
	if m.o.Recorder != nil {
		if rerr := m.o.Recorder.Ended(context.Background(), r.s.ID, state, text); rerr != nil {
			m.o.Log.Warn("einde transcodesessie niet vastgelegd", slog.String("error", rerr.Error()))
		}
	}
	if state == StateFailed {
		m.o.Log.Warn("ffmpeg faalde", slog.String("session", r.s.ID.String()), slog.String("stderr", text))
	}
}

// waitReady wacht op een afspeelbare uitvoer: de afspeellijst met een init- en
// minstens één segmentbestand.
func (m *Manager) waitReady(ctx context.Context, r *running, stderr *tailBuffer) error {
	deadline := time.NewTimer(m.o.StartTimeout)
	defer deadline.Stop()
	tick := time.NewTicker(100 * time.Millisecond)
	defer tick.Stop()
	for {
		if ready(r.s.Dir) {
			return nil
		}
		select {
		case <-r.done:
			if m.wasStopped(r) {
				return ErrStopped
			}
			if ready(r.s.Dir) {
				return nil
			}
			return fmt.Errorf("%w: %s", ErrFailed, strings.TrimSpace(stderr.String()))
		case <-deadline.C:
			return fmt.Errorf("%w: geen segment binnen %s", ErrFailed, m.o.StartTimeout)
		case <-ctx.Done():
			return ctx.Err()
		case <-tick.C:
		}
	}
}

func (m *Manager) wasStopped(r *running) bool {
	m.mu.Lock()
	defer m.mu.Unlock()
	return r.reason == StateStopped
}

func ready(dir string) bool {
	pl, err := os.ReadFile(filepath.Join(dir, PlaylistName))
	if err != nil || !bytes.Contains(pl, []byte("#EXTINF")) {
		return false
	}
	_, err = os.Stat(filepath.Join(dir, InitName))
	return err == nil
}

func (m *Manager) snapshot(r *running) Session {
	m.mu.Lock()
	defer m.mu.Unlock()
	return r.s
}

// Get geeft een sessie.
func (m *Manager) Get(sid id.ID) (Session, bool) {
	m.mu.Lock()
	defer m.mu.Unlock()
	r, ok := m.sessions[sid]
	if !ok {
		return Session{}, false
	}
	return r.s, true
}

// Touch telt als hartslag.
func (m *Manager) Touch(sid id.ID) bool {
	m.mu.Lock()
	defer m.mu.Unlock()
	r, ok := m.sessions[sid]
	if !ok || r.s.State != StateRunning && r.s.State != StateFinished {
		return false
	}
	r.s.LastBeat = time.Now()
	return true
}

// Stop beëindigt een sessie en ruimt zijn map op. Een onbekende sessie is
// ErrNotFound; stoppen is dus niet idempotent op id, wel op effect.
func (m *Manager) Stop(sid id.ID) error { return m.end(sid, StateStopped) }

func (m *Manager) end(sid id.ID, reason State) error { return m.endWith(sid, reason, "") }

func (m *Manager) endWith(sid id.ID, reason State, why string) error {
	m.mu.Lock()
	r, ok := m.sessions[sid]
	if !ok {
		m.mu.Unlock()
		return ErrNotFound
	}
	delete(m.sessions, sid)
	if r.reason == "" {
		r.reason, r.why = reason, why
	}
	m.mu.Unlock()
	r.cancel()
	<-r.done
	// De sessie is weg en het proces is gestopt; een map die niet te wissen is
	// is een zaak voor het log, niet voor wie het stoppen vroeg.
	if err := os.RemoveAll(r.s.Dir); err != nil {
		m.o.Log.Warn("sessiemap niet opgeruimd", slog.String("dir", r.s.Dir), slog.String("error", err.Error()))
	}
	return nil
}

// List geeft de sessies, oudste eerst.
func (m *Manager) List() []Session {
	m.mu.Lock()
	out := make([]Session, 0, len(m.sessions))
	for _, r := range m.sessions {
		out = append(out, r.s)
	}
	m.mu.Unlock()
	slices.SortFunc(out, func(a, b Session) int { return a.StartedAt.Compare(b.StartedAt) })
	return out
}

func (m *Manager) janitor() {
	defer m.wg.Done()
	t := time.NewTicker(time.Second)
	defer t.Stop()
	for {
		select {
		case <-m.stop:
			return
		case now := <-t.C:
			for _, s := range m.List() {
				if now.Sub(s.LastBeat) > m.o.IdleTimeout {
					m.o.Log.Info("transcodesessie verlopen", slog.String("session", s.ID.String()))
					_ = m.end(s.ID, StateStopped)
				}
			}
			if !m.guardHeld.Load() {
				m.guardDisk()
			}
		}
	}
}

// Close stopt alle sessies. Daarna weigert Start.
func (m *Manager) Close() {
	m.mu.Lock()
	if m.closed {
		m.mu.Unlock()
		return
	}
	m.closed = true
	m.mu.Unlock()
	close(m.stop)
	m.dropQueuedSubtitles()
	for _, s := range m.List() {
		_ = m.end(s.ID, StateStopped)
	}
	m.wg.Wait()
}

// tailBuffer houdt de laatste 4 KiB vast: ffmpeg meldt de oorzaak aan het eind.
type tailBuffer struct {
	mu  sync.Mutex
	buf []byte
}

func (b *tailBuffer) Write(p []byte) (int, error) {
	b.mu.Lock()
	defer b.mu.Unlock()
	b.buf = append(b.buf, p...)
	if len(b.buf) > 4096 {
		b.buf = b.buf[len(b.buf)-4096:]
	}
	return len(p), nil
}

func (b *tailBuffer) String() string {
	b.mu.Lock()
	defer b.mu.Unlock()
	return string(b.buf)
}
