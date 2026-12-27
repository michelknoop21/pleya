package auth

import (
	"sync"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/id"
)

// StreamRestAfter is de rusttijd uit het contract: een streamsessie die zo lang
// niet is aangemaakt of gebruikt is in rust, en een toestel zonder sessie in
// gebruik kijkt niet.
const StreamRestAfter = 3 * time.Minute

// MaxStreamSessionsPerDevice is de vaste grens per toestel. Het is de reden die
// DEC-051 voor de oude grens gaf: een browser begrenst het aantal cookies per
// domein, en cookies horen bij één browser.
const MaxStreamSessionsPerDevice = 8

// streamUseMaxAge is hoe lang een moment van gebruik bewaard blijft. De langste
// TTL die een beheerder kan instellen is 120 minuten; een sessie die langer
// niet gebruikt is, is dus zeker verlopen.
const streamUseMaxAge = 121 * time.Minute

// StreamUse houdt per gecontroleerde streamsessie het moment van het laatste
// gebruik bij: het begin en het einde van een aanvraag en elk verstuurd blok.
//
// Het staat in het geheugen omdat een lopend antwoord per blok gebruik is, en
// een databaseronde per blok te duur is. Dat past bij de keuze voor één
// instantie (DEC-120). Na een herstart is het leeg en gelden created_at en
// last_used_at uit de database.
//
// Er staan alleen sessies in die volledig gecontroleerd zijn. Een aanvraag met
// een foute cookie of een verzonnen id komt hier niet.
type StreamUse struct {
	mu   sync.Mutex
	last map[id.ID]time.Time
}

func newStreamUse() *StreamUse { return &StreamUse{last: map[id.ID]time.Time{}} }

// Mark legt gebruik vast voor een sessie die net is aangemaakt of gecontroleerd.
func (u *StreamUse) Mark(sessionID id.ID, at time.Time) {
	u.mu.Lock()
	u.last[sessionID] = at
	u.mu.Unlock()
}

// Bump werkt een bestaand moment bij en doet niets voor een sessie die er niet
// (meer) in staat. Een antwoord dat nog loopt op een beëindigde sessie zet die
// sessie daardoor niet terug.
func (u *StreamUse) Bump(sessionID id.ID, at time.Time) {
	u.mu.Lock()
	if _, ok := u.last[sessionID]; ok {
		u.last[sessionID] = at
	}
	u.mu.Unlock()
}

// Forget haalt sessies weg die beëindigd, verlopen of opgeruimd zijn.
func (u *StreamUse) Forget(sessionIDs ...id.ID) {
	if len(sessionIDs) == 0 {
		return
	}
	u.mu.Lock()
	for _, sessionID := range sessionIDs {
		delete(u.last, sessionID)
	}
	u.mu.Unlock()
}

// Last geeft het laatste gebruik in het geheugen.
func (u *StreamUse) Last(sessionID id.ID) (time.Time, bool) {
	u.mu.Lock()
	at, ok := u.last[sessionID]
	u.mu.Unlock()
	return at, ok
}

// Len is het aantal bijgehouden sessies.
func (u *StreamUse) Len() int {
	u.mu.Lock()
	n := len(u.last)
	u.mu.Unlock()
	return n
}

// purge haalt alles weg dat zo oud is dat de sessie zeker verlopen is.
func (u *StreamUse) purge(now time.Time) {
	limit := now.Add(-streamUseMaxAge)
	u.mu.Lock()
	for sessionID, at := range u.last {
		if at.Before(limit) {
			delete(u.last, sessionID)
		}
	}
	u.mu.Unlock()
}
