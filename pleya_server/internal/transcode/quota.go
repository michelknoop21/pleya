package transcode

import (
	"errors"
	"io/fs"
	"log/slog"
	"path/filepath"
	"slices"

	"github.com/edde746/plezy/pleya_server/internal/id"
)

// ErrFull: er is geen plaats voor een nieuwe sessie. De transcodemap zit aan
// haar quotum, of de schijf waar ze op staat is bijna vol.
var ErrFull = errors.New("transcode: geen plaats voor een nieuwe sessie")

// DiskStopText staat bij een sessie die gestopt is omdat de schijf van de
// transcodemap bijna vol was.
const DiskStopText = "gestopt: de schijf van de transcodemap is bijna vol"

// De ondergrens aan vrije ruimte op de schijf van de transcodemap: 5% van de
// schijf, minstens 1 GiB en hooguit 5 GiB. Zie DiskFloor.
const (
	minDiskFloor = 1 << 30
	maxDiskFloor = 5 << 30
)

// DiskFloor is de vrije ruimte waaronder een lopende sessie stopt, voor een
// schijf van total bytes. Een nieuwe sessie begint pas boven twee keer deze
// waarde.
//
// De ondergrens moet dekken wat er nog bij komt tussen de meting en het
// werkelijke stoppen: één ronde van de janitor (1 s) plus het afsluiten van
// ffmpeg (tot 5 s), op de schrijfsnelheid van de schijf. 5 GiB dekt dat tot
// ruim 800 MB/s. Op een kleine schijf zou een vaste 5 GiB het omzetten
// onmogelijk maken; daar is het 5% met 1 GiB als bodem, en een kleine schijf
// schrijft doorgaans ook trager. Het is geen instelling: wie meer marge wil,
// geeft de transcodemap een eigen schijf.
func DiskFloor(total uint64) uint64 {
	return min(max(total/20, minDiskFloor), maxDiskFloor)
}

// makeRoom beslist of er een nieuwe sessie bij mag (VRAGENLIJST 39, en het
// besluit van 23 december 2026: een lopende sessie stopt niet om het quotum).
//
// Twee grenzen, allebei alleen voor wat erbij komt:
//
//   - de schijf: onder twee keer DiskFloor begint er niets. Twee keer, zodat
//     een sessie die om schijfruimte gestopt is niet meteen opnieuw begint in
//     de ruimte die haar eigen opruimen net vrijmaakte. Is de vrije ruimte niet
//     te meten, dan begint er ook niets: zonder meting is er geen bewaking van
//     wat een nieuwe sessie gaat schrijven.
//   - het quotum van de map: aan het quotum begint er niets. Om plaats te maken
//     wijkt alleen wat opnieuw te maken is: uitgepakte ondertitels die niemand
//     net kreeg. Een lopende sessie wijkt nooit voor het quotum en kan er dus
//     overheen groeien; zolang de map boven het quotum staat, begint er niets
//     nieuws.
func (m *Manager) makeRoom() error {
	if m.o.FreeSpace != nil {
		free, total, err := m.o.FreeSpace(m.o.Dir)
		if err != nil {
			m.o.Log.Warn("vrije ruimte van de transcodemap niet te meten; nieuwe sessie geweigerd",
				slog.String("dir", m.o.Dir), slog.String("error", err.Error()))
			return ErrFull
		}
		if need := 2 * DiskFloor(total); free < need {
			m.o.Log.Warn("schijf van de transcodemap is bijna vol; nieuwe sessie geweigerd",
				slog.Uint64("free_bytes", free), slog.Uint64("needed_bytes", need))
			return ErrFull
		}
	}
	quota := m.o.QuotaBytes
	if quota <= 0 {
		return nil
	}
	used := dirBytes(m.o.Dir)
	if used < quota {
		return nil
	}
	subtitles := filepath.Join(m.o.Dir, subtitleDirName)
	m.trimSubtitleCache(subtitles, max(0, dirBytes(subtitles)-(used-quota)-1))
	if used = dirBytes(m.o.Dir); used < quota {
		return nil
	}
	m.o.Log.Warn("transcodemap zit aan haar quotum; nieuwe sessie geweigerd",
		slog.Int64("bytes", used), slog.Int64("quota_bytes", quota))
	return ErrFull
}

// guardDisk beschermt de schijf van de transcodemap tegen vollopen. De janitor
// roept hem elke ronde aan.
//
// ffmpeg schrijft zo snel als de schijf toelaat en een sessie bewaart al haar
// segmenten, en op dezelfde schijf kan de database staan. Het quotum houdt dat
// niet tegen, want dat geldt alleen bij de start. Dit wel: komt de vrije ruimte
// onder DiskFloor, dan wijken eerst de oude uitgepakte ondertitels en stoppen
// daarna sessies, tot er weer genoeg vrij is.
//
// Welke sessie eerst: de sessie die sinds de vorige ronde het meest groeide,
// en bij gelijke groei de jongste. Dat is de sessie die de schijf nu vult. De
// grootste map zou ook een oude film kunnen zijn die allang klaar is, van een
// ander dan wie de schijf vol schrijft. Groeit er niets (iets anders vult de
// schijf), dan gaat de jongste eerst en de oudste het laatst. De groei wordt
// gemeten zodra de vrije ruimte onder twee keer DiskFloor komt; daarboven kost
// een ronde alleen de ene meting.
//
// Is de vrije ruimte niet te meten, dan stopt er niets: een lopende sessie
// stopt alleen op een gemeten tekort. Nieuwe sessies begint makeRoom dan niet.
func (m *Manager) guardDisk() {
	if m.o.FreeSpace == nil {
		return
	}
	m.guard.Lock()
	defer m.guard.Unlock()

	sessions := m.List()
	if len(sessions) == 0 {
		m.lastSize, m.measureFailed = nil, false
		return
	}
	free, total, err := m.o.FreeSpace(m.o.Dir)
	if err != nil {
		// Eén regel per storing, niet één per seconde.
		if !m.measureFailed {
			m.measureFailed = true
			m.o.Log.Warn("vrije ruimte van de transcodemap niet te meten; lopende sessies blijven staan, nieuwe beginnen niet",
				slog.String("dir", m.o.Dir), slog.String("error", err.Error()))
		}
		return
	}
	m.measureFailed = false
	floor := DiskFloor(total)
	if free >= 2*floor {
		m.lastSize = nil
		return
	}

	// Onder twee keer de ondergrens: meet wat elke sessie inneemt, zodat de
	// volgende ronde weet wie er groeit.
	size := make(map[id.ID]int64, len(sessions))
	growth := make(map[id.ID]int64, len(sessions))
	for _, s := range sessions {
		size[s.ID] = dirBytes(s.Dir)
		if before, ok := m.lastSize[s.ID]; ok {
			growth[s.ID] = size[s.ID] - before
		} else {
			// Nog niet eerder gemeten: alles wat er staat telt als groei.
			growth[s.ID] = size[s.ID]
		}
	}
	m.lastSize = size
	if free >= floor {
		return
	}

	m.trimSubtitleCache(filepath.Join(m.o.Dir, subtitleDirName), 0)
	// Meest gegroeid eerst; bij gelijke groei de jongste.
	slices.SortStableFunc(sessions, func(a, b Session) int {
		if growth[a.ID] != growth[b.ID] {
			if growth[a.ID] > growth[b.ID] {
				return -1
			}
			return 1
		}
		return b.StartedAt.Compare(a.StartedAt)
	})
	for _, victim := range sessions {
		free, total, err = m.o.FreeSpace(m.o.Dir)
		if err != nil || free >= DiskFloor(total) {
			return
		}
		m.o.Log.Warn("schijf van de transcodemap is bijna vol; sessie gestopt",
			slog.String("session", victim.ID.String()), slog.Int64("session_bytes", size[victim.ID]),
			slog.Int64("grown_bytes", growth[victim.ID]),
			slog.Uint64("free_bytes", free), slog.Uint64("floor_bytes", DiskFloor(total)))
		_ = m.endWith(victim.ID, StateStopped, DiskStopText)
		delete(m.lastSize, victim.ID)
	}
}

// dirBytes telt de bestanden onder dir. Wat onderweg verdwijnt telt niet mee: een
// sessie die net stopt ruimt haar segmenten op.
func dirBytes(dir string) (total int64) {
	_ = filepath.WalkDir(dir, func(_ string, d fs.DirEntry, err error) error {
		if err != nil || d.IsDir() {
			return nil
		}
		if info, err := d.Info(); err == nil {
			total += info.Size()
		}
		return nil
	})
	return total
}
