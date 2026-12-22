package api

import (
	"net/http"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/auth"
	"github.com/edde746/plezy/pleya_server/internal/catalog"
)

// SetPasswordVerifier vervangt de Argon2-stap, zodat een test kan zien hoeveel er
// tegelijk lopen zonder 64 MiB per stuk.
func (s *Server) SetPasswordVerifier(verify func(string, string, auth.Argon2Params) (bool, bool, error)) {
	s.loginGuard.verify = verify
}

// SetMediaDeleteHooks zet de haken rond het wissen van bestanden, zodat een
// test een share kan laten wegvallen of de aanvraag kan afbreken op precies
// dat moment.
func (s *Server) SetMediaDeleteHooks(before, after func()) {
	s.beforeMediaRemove, s.afterMediaRemove = before, after
}

// SetLoginSlotWait vervangt de wachttijd op een plek, zodat een test er niet op hoeft te wachten.
func (s *Server) SetLoginSlotWait(wait time.Duration) { s.loginGuard.slotWait = wait }

// ListSharingProbe raakt allowListSharing zonder ownDataWrite ervoor. Op de echte
// routes weigert die laatste een beperkt token al eerder, en dan zou een test niet
// zien of de regel zelf nog klopt.
func (s *Server) ListSharingProbe() http.Handler {
	visibility := catalog.VisibilityEveryone
	return s.authenticated(func(w http.ResponseWriter, r *http.Request) {
		if s.allowListSharing(w, r, catalog.ListInput{Visibility: &visibility}) {
			w.WriteHeader(http.StatusNoContent)
		}
	})
}

// StartPosition is de grensregel voor start_position_ms, los van een aanvraag.
var StartPosition = startPosition

// AsApprovedExecution zet de markering die alleen executeOperation zet, zodat
// een test de handler achter de gate los kan raken: dan is te zien dat de
// tweede grens in de handler zelf houdt, ook als de gate er niet zou zijn.
func AsApprovedExecution(capability string) func(*http.Request) {
	return func(r *http.Request) {
		*r = *r.WithContext(withApprovedExecution(r.Context(), capability))
	}
}

// SetExecuteHooks zet de testhaken van executeOperation: before draait vlak
// voor het verbruik van het akkoord, fault kan het vastleggen van een uitkomst
// laten mislukken.
func (s *Server) SetExecuteHooks(before func(), fault func(state string) error) {
	s.beforeExecuteBegin, s.finishFault = before, fault
}

// FailedRouteState is de keuze tussen failed en unknown na een foutantwoord.
var FailedRouteState = failedRouteState

// SetMaintenance zet de onderhoudsstand aan of uit, zoals een restore dat doet.
func (s *Server) SetMaintenance(on bool) { s.maintenance.Store(on) }

// RoutePatterns geeft de patronen uit routeTable, de tabel waar de mux mee
// gevuld wordt, zodat een test kan zien welke route hij niet langsloopt.
func (s *Server) RoutePatterns() []string {
	table := s.routeTable()
	out := make([]string, 0, len(table))
	for _, rt := range table {
		out = append(out, rt.pattern)
	}
	return out
}
