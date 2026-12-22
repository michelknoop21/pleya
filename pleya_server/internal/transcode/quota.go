package transcode

import (
	"errors"
	"io/fs"
	"log/slog"
	"path/filepath"
)

// ErrFull: de transcodemap zit aan haar quotum.
var ErrFull = errors.New("transcode: de transcodemap zit aan haar quotum")

// makeRoom toetst het quotum vóór een nieuwe sessie (VRAGENLIJST 39).
//
// Het quotum beslist alleen over wat erbij komt. Een lopende sessie wordt nooit
// gestopt om plek te maken; wat wel mag wijken zijn uitgepakte ondertitels die
// niemand net kreeg, want die zijn opnieuw uit te pakken. Een lopende omzetting
// kan daardoor na haar start nog over het quotum heen groeien.
func (m *Manager) makeRoom() error {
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
