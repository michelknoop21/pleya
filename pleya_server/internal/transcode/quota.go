package transcode

import (
	"errors"
	"io/fs"
	"log/slog"
	"path/filepath"
)

// ErrFull: de transcodemap zit aan haar quotum.
var ErrFull = errors.New("transcode: de transcodemap zit aan haar quotum")

// QuotaStopText staat bij een sessie die gestopt is omdat de transcodemap boven
// haar quotum uitkwam.
const QuotaStopText = "gestopt: de transcodemap kwam boven haar quotum"

// makeRoom toetst het quotum vóór een nieuwe sessie (VRAGENLIJST 39).
//
// Hier wijkt alleen wat opnieuw te maken is: uitgepakte ondertitels die niemand
// net kreeg. Een lopende sessie wordt niet gestopt om plaats te maken voor een
// nieuwe; dat doet alleen enforceQuota, en alleen als de map zelf over het
// quotum heen is.
func (m *Manager) makeRoom() error {
	quota := m.o.QuotaBytes
	if quota <= 0 {
		return nil
	}
	used := dirBytes(m.o.Dir)
	if used < quota {
		return nil
	}
	if used = m.trimForQuota(used); used < quota {
		return nil
	}
	m.o.Log.Warn("transcodemap zit aan haar quotum; nieuwe sessie geweigerd",
		slog.Int64("bytes", used), slog.Int64("quota_bytes", quota))
	return ErrFull
}

// trimForQuota laat oude uitgepakte ondertitels wijken en geeft de nieuwe stand.
func (m *Manager) trimForQuota(used int64) int64 {
	subtitles := filepath.Join(m.o.Dir, subtitleDirName)
	m.trimSubtitleCache(subtitles, max(0, dirBytes(subtitles)-(used-m.o.QuotaBytes)-1))
	return dirBytes(m.o.Dir)
}

// enforceQuota houdt de map ook tijdens het omzetten onder het quotum. De
// janitor roept hem elke ronde aan.
//
// ffmpeg schrijft zo snel als de schijf toelaat en een sessie bewaart al haar
// segmenten: zonder deze grens bepaalt één lange film hoe vol de schijf raakt,
// en op die schijf kan ook de database staan. Komt de map boven het quotum,
// dan wijken eerst de oude ondertitels en stopt daarna de grootste sessie, tot
// de map weer past. De grootste en niet de oudste: dat is de sessie die de
// ruimte inneemt, en zo stopt een kleine sessie niet om de lange film van een
// ander. Tussen twee rondes kan er nog bij komen wat ffmpeg in
// die tijd schrijft; de grens is dus het quotum plus één ronde.
func (m *Manager) enforceQuota() {
	quota := m.o.QuotaBytes
	if quota <= 0 || len(m.List()) == 0 {
		return
	}
	used := dirBytes(m.o.Dir)
	if used <= quota {
		return
	}
	used = m.trimForQuota(used)
	for used > quota {
		var victim Session
		size := int64(-1)
		for _, s := range m.List() {
			if n := dirBytes(s.Dir); n > size {
				victim, size = s, n
			}
		}
		if size < 0 {
			return
		}
		m.o.Log.Warn("transcodemap boven haar quotum; grootste sessie gestopt",
			slog.String("session", victim.ID.String()), slog.Int64("session_bytes", size),
			slog.Int64("bytes", used), slog.Int64("quota_bytes", quota))
		_ = m.endWith(victim.ID, StateStopped, QuotaStopText)
		used = dirBytes(m.o.Dir)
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
