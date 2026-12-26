//go:build !linux && !darwin

package transcode

import "errors"

// DiskFree kan hier de vrije ruimte niet meten. De server wordt alleen op Linux
// ondersteund; op dit platform bouwt de code wel, en een meting die faalt
// betekent dat er geen nieuwe omzetting begint (zie makeRoom).
func DiskFree(string) (free, total uint64, err error) {
	return 0, 0, errors.New("vrije schijfruimte is op dit platform niet te meten")
}
