package api

import (
	"bytes"
	"context"
	"io"
	"net/http"
	"strings"

	"github.com/edde746/plezy/pleya_server/internal/audit"
)

// De gate op de oude REST-routes (G1, contractvoorstel hoofdstuk 9).
//
// De gate hangt aan het credential en niet aan de route. Een API-token dat een
// schrijvende route van klasse b of c aanroept krijgt 403
// operation.approval_required met details.capability, en moet een operation
// voorbereiden. Een menselijke sessie loopt er ongemoeid door: Pleya Web en de
// app veranderen niet, en de route krijgt geen nieuwe header of nieuw veld.
//
// Wat de gate wel doorlaat is de uitvoering van een goedgekeurde operation voor
// precies deze capability. Die markering zet alleen executeOperation, met een
// contextsleutel die buiten dit pakket niet te maken is; een header of veld
// kan haar niet nabootsen.
//
// Een API-token dat de beheerklasse niet haalt (rol of bereik) laat de gate aan
// de handler over. Die geeft dan zijn eigen 404, byte-gelijk aan vandaag: het
// beheeroppervlak hoort voor zo'n token niet te bestaan, en een 403 van de gate
// zou dat verraden.

type approvedExecutionKey struct{}

// withApprovedExecution markeert een interne aanvraag als de uitvoering van een
// goedgekeurde operation voor deze capability.
func withApprovedExecution(ctx context.Context, capability string) context.Context {
	return context.WithValue(ctx, approvedExecutionKey{}, capability)
}

// approvedExecutionFrom geeft de capability van een goedgekeurde uitvoering, of "".
func approvedExecutionFrom(ctx context.Context) string {
	capability, _ := ctx.Value(approvedExecutionKey{}).(string)
	return capability
}

// gate legt de regel uit hoofdstuk 9 om één route. capName moet in de tabel
// van management_capabilities.go staan; een tikfout is een programmeerfout.
func (s *Server) gate(capName string, next http.HandlerFunc) http.HandlerFunc {
	c, ok := capabilityByName(capName)
	if !ok {
		panic("gate: onbekende capability " + capName)
	}
	return func(w http.ResponseWriter, r *http.Request) {
		if approvedExecutionFrom(r.Context()) == capName {
			next(w, r)
			return
		}
		scope, viaToken := apiScopeFromContext(r.Context())
		if !viaToken {
			next(w, r)
			return
		}
		userID, err := s.subjectID(r)
		if err != nil {
			next(w, r)
			return
		}
		role, err := s.opts.Auth.UserRole(r.Context(), userID)
		if err != nil {
			// De handler zet een verdwenen gebruiker of een storing om in zijn
			// eigen antwoord; de gate voegt daar niets aan toe.
			next(w, r)
			return
		}
		a := actor{userID: userID, role: role, viaAPIToken: true, scope: scope}
		if !a.canAdminister() {
			next(w, r)
			return
		}
		p, ok := s.gateParams(r, c)
		if !ok {
			s.denyWithoutApproval(w, r, capName)
			return
		}
		// Een wachtwoord zetten weigert de handler zelf, voor elk API-token en met
		// auth.scope_insufficient (hoofdstuk 2): een akkoord helpt daar niet.
		// Alleen een echte, niet-lege tekst telt als wachtwoord: "password":
		// null of "" naast een rol zou anders de rolwijziging langs de gate
		// brengen (review C1). Al het andere klasseert de gate gewoon.
		if pw, ok := p.fieldString("password"); capName == "updateUser" && ok && pw != "" {
			next(w, r)
			return
		}
		if c.classOf(s, r.Context(), a, p).needsApproval() {
			s.denyWithoutApproval(w, r, capName)
			return
		}
		next(w, r)
	}
}

func (s *Server) denyWithoutApproval(w http.ResponseWriter, r *http.Request, capName string) {
	s.auditEvent(r, capName, r.URL.Path, audit.OutcomeDenied, map[string]any{"reason": "approval_required"})
	writeError(w, s.log, CodeOperationApprovalRequired, "this credential needs an approved operation",
		map[string]any{"capability": capName})
}

// gateParams leest de padparameters en, alleen waar de klasse ervan afhangt, de
// body. De body gaat ongewijzigd terug in de aanvraag.
func (s *Server) gateParams(r *http.Request, c capability) (opParams, bool) {
	p := opParams{Path: map[string]string{}}
	for _, name := range pathParamNames(c.path) {
		p.Path[name] = r.PathValue(name)
	}
	if c.classify == nil || r.Body == nil {
		return p, true
	}
	raw, err := io.ReadAll(r.Body)
	if err != nil {
		return p, false
	}
	r.Body = io.NopCloser(bytes.NewReader(raw))
	if len(bytes.TrimSpace(raw)) > 0 {
		p.Body = raw
	}
	return p, true
}

// pathParamNames geeft de namen tussen accolades in een padsjabloon.
func pathParamNames(template string) []string {
	var names []string
	for _, segment := range strings.Split(template, "/") {
		if strings.HasPrefix(segment, "{") && strings.HasSuffix(segment, "}") {
			names = append(names, segment[1:len(segment)-1])
		}
	}
	return names
}
