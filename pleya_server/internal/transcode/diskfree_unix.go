//go:build linux || darwin

package transcode

import "syscall"

// DiskFree meet de vrije en de totale ruimte van het bestandssysteem onder dir,
// in bytes. Vrij is wat een gewone gebruiker nog kan schrijven (zonder de
// reserve voor root). Op een bestandssysteem met eigen quota of een aparte
// ruimte voor metadata kan het getal afwijken van wat er werkelijk nog past.
func DiskFree(dir string) (free, total uint64, err error) {
	var st syscall.Statfs_t
	if err := syscall.Statfs(dir, &st); err != nil {
		return 0, 0, err
	}
	block := uint64(st.Bsize)
	return uint64(st.Bavail) * block, uint64(st.Blocks) * block, nil
}
