package api

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"net/url"
	"sort"
	"strconv"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"

	"github.com/edde746/plezy/pleya_server/internal/audit"
	"github.com/edde746/plezy/pleya_server/internal/auth"
	"github.com/edde746/plezy/pleya_server/internal/id"
	tools "github.com/edde746/plezy/pleya_server/internal/mcp"
	"github.com/edde746/plezy/pleya_server/internal/operations"
)

// De operations-laag van G1 (Roadmap C-05/S16), contractvoorstel hoofdstuk 3
// tot en met 7: voorbereiden met een preview die de server maakt, een menselijk
// akkoord dat aan de revisie hangt, en precies één uitvoering door de bestaande
// route met dezelfde controles als zonder operation.

const (
	// operationTTL is de standaard levensduur van een voorbereide operation.
	operationTTL = 15 * time.Minute
	// executionWait is hoe lang een tweede aanroep van execute op de eerste
	// wacht voordat hij de tussenstand teruggeeft.
	executionWait = 30 * time.Second
	// maxOperationParams begrenst params; de route zelf heeft haar eigen grens.
	maxOperationParams = 256 << 10
)

// OperationWire is het schema Operation.
type OperationWire struct {
	ID              string                 `json:"id"`
	Capability      string                 `json:"capability"`
	Class           string                 `json:"class"`
	State           string                 `json:"state"`
	Actor           OperationActorWire     `json:"actor"`
	ParamsHash      string                 `json:"params_hash"`
	Preview         json.RawMessage        `json:"preview"`
	PreviewRevision string                 `json:"preview_revision"`
	Approval        *OperationApprovalWire `json:"approval,omitempty"`
	Outcome         json.RawMessage        `json:"outcome,omitempty"`
	CreatedAt       string                 `json:"created_at"`
	ExpiresAt       string                 `json:"expires_at"`
}

// OperationActorWire is Operation.actor.
type OperationActorWire struct {
	UserID string `json:"user_id"`
	Via    string `json:"via"`
}

// OperationApprovalWire is Operation.approval.
type OperationApprovalWire struct {
	ApprovedBy string `json:"approved_by"`
	ApprovedAt string `json:"approved_at"`
	Method     string `json:"method"`
}

// OperationPageWire is het schema OperationPage.
type OperationPageWire struct {
	Items      []OperationWire `json:"items"`
	NextCursor *string         `json:"next_cursor"`
}

// OperationPreviewWire is het schema OperationPreview.
type OperationPreviewWire struct {
	Summary    string                `json:"summary"`
	Resources  []PreviewResourceWire `json:"resources"`
	Reversible bool                  `json:"reversible"`
	Loses      string                `json:"loses,omitempty"`
	Changes    []PreviewChangeWire   `json:"changes,omitempty"`
	// Redacted: de neutrale weergave, voor een lezer die de doelresource niet
	// mag lezen (renderOperationFor).
	Redacted bool `json:"redacted,omitempty"`
}

// PreviewChangeWire is OperationPreview.changes[]: wat de body van de route
// zet, en waar de server het weet de waarde van nu. From ontbreekt als de
// server de huidige waarde niet kent of niet toont.
type PreviewChangeWire struct {
	Field string          `json:"field"`
	From  json.RawMessage `json:"from,omitempty"`
	To    json.RawMessage `json:"to"`
}

// PreviewResourceWire is OperationPreview.resources[].
type PreviewResourceWire struct {
	Kind  string `json:"kind"`
	ID    string `json:"id"`
	Label string `json:"label"`
}

// ManagementCapabilityWire is het schema ManagementCapability.
type ManagementCapabilityWire struct {
	Capability        string   `json:"capability"`
	Classes           []string `json:"classes"`
	Available         bool     `json:"available"`
	UnavailableReason string   `json:"unavailable_reason,omitempty"`
}

// ManagementCapabilityListWire is het schema ManagementCapabilityList.
type ManagementCapabilityListWire struct {
	Items []ManagementCapabilityWire `json:"items"`
}

// actorFrom leest wie deze aanvraag doet: gebruiker, rol, credential en kanaal.
func (s *Server) actorFrom(w http.ResponseWriter, r *http.Request) (actor, bool) {
	req, ok := s.resolveRequester(w, r)
	if !ok {
		return actor{}, false
	}
	sessionID, err := s.currentSessionID(r)
	if err != nil {
		writeInternal(w, s.log, err)
		return actor{}, false
	}
	return actor{
		userID: req.id, role: req.role, sessionID: sessionID,
		viaAPIToken: req.viaAPIToken, scope: req.scope,
		viaMCP: tools.FromRequest(r).Operation.Name != "",
	}, true
}

// mayPrepare zegt of deze aanvrager deze capability in deze klasse mag
// voorbereiden. Het is dezelfde grens als de route zelf trekt; de route toetst
// bij het uitvoeren alles nog eens.
func mayPrepare(a actor, c capability, class opClass) bool {
	if class.needsAdmin() && !a.canAdminister() {
		return false
	}
	if c.ownData && a.viaAPIToken && a.scope != auth.APIScopeAdmin {
		return false
	}
	// Een leestoken schrijft niets (17c.2); elke capability hier schrijft.
	if a.viaAPIToken && a.scope == auth.APIScopeRead {
		return false
	}
	return true
}

// mayPrepareAny zegt of de aanvrager de capability in minstens één klasse mag
// voorbereiden; de lijst toont alleen die.
func mayPrepareAny(a actor, c capability) bool {
	for _, class := range c.classes {
		if mayPrepare(a, c, class) {
			return true
		}
	}
	return false
}

// secureContextConfigured zegt of er een HTTPS-route naar de server is
// ingesteld (contractvoorstel hoofdstuk 6): web_origin begint met https:// en
// is geen localhost. Zonder die route is klasse c niet beschikbaar.
func (s *Server) secureContextConfigured() bool {
	origin := strings.TrimSpace(s.settings().WebOrigin())
	if !strings.HasPrefix(origin, "https://") {
		return false
	}
	u, err := url.Parse(origin)
	if err != nil || u.Hostname() == "" {
		return false
	}
	host := strings.ToLower(u.Hostname())
	if host == "localhost" || strings.HasSuffix(host, ".localhost") || host == "127.0.0.1" || host == "::1" ||
		strings.HasPrefix(host, "127.") {
		return false
	}
	return true
}

// requestOverSecureContext zegt of deze aanvraag over die HTTPS-route binnenkwam.
func (s *Server) requestOverSecureContext(r *http.Request) bool {
	if !s.secureContextConfigured() || !s.requestIsSecure(r) {
		return false
	}
	origin := strings.TrimRight(strings.TrimSpace(s.settings().WebOrigin()), "/")
	if strings.EqualFold(s.requestOrigin(r), origin) {
		return true
	}
	return strings.EqualFold(strings.TrimSpace(r.Header.Get("Origin")), origin)
}

func (s *Server) handleListManagementCapabilities(w http.ResponseWriter, r *http.Request) {
	a, ok := s.actorFrom(w, r)
	if !ok {
		return
	}
	secure := s.secureContextConfigured()
	out := ManagementCapabilityListWire{Items: []ManagementCapabilityWire{}}
	for _, c := range capabilities {
		if !mayPrepareAny(a, c) {
			continue
		}
		item := ManagementCapabilityWire{Capability: c.name, Available: true}
		onlyC := true
		for _, class := range c.classes {
			if !mayPrepare(a, c, class) {
				continue
			}
			item.Classes = append(item.Classes, string(class))
			if class != classC {
				onlyC = false
			}
		}
		if onlyC && !secure {
			item.Available, item.UnavailableReason = false, "secure_context_required"
		}
		out.Items = append(out.Items, item)
	}
	writeJSON(w, http.StatusOK, out)
}

// prepareOperationRequest is het schema PrepareOperationRequest.
type prepareOperationRequest struct {
	Capability       string          `json:"capability"`
	Params           json.RawMessage `json:"params"`
	ExpectedRevision *string         `json:"expected_revision"`
	IdempotencyKey   string          `json:"idempotency_key"`
}

// decodeParams leest params streng: alleen path, query en body.
func decodeParams(raw json.RawMessage) (opParams, error) {
	var p opParams
	if len(bytes.TrimSpace(raw)) == 0 || bytes.Equal(bytes.TrimSpace(raw), []byte("null")) {
		return p, errors.New("params ontbreken")
	}
	dec := json.NewDecoder(bytes.NewReader(raw))
	dec.DisallowUnknownFields()
	if err := dec.Decode(&p); err != nil {
		return p, err
	}
	if bytes.Equal(bytes.TrimSpace(p.Body), []byte("null")) {
		p.Body = nil
	}
	return p, nil
}

// canonicalParams geeft de canonieke JSON van params: sleutels gesorteerd,
// geen witruimte. params_hash is de SHA-256 daarvan.
func canonicalParams(p opParams) (json.RawMessage, string, error) {
	out := map[string]any{}
	if len(p.Path) > 0 {
		out["path"] = p.Path
	}
	if len(p.Query) > 0 {
		out["query"] = p.Query
	}
	if len(p.Body) > 0 {
		// UseNumber: een getal blijft zoals de aanvrager het schreef, ook boven
		// 2^53, zodat de uitvoering dezelfde waarde krijgt als de preview
		// (herreview M-a).
		var body any
		dec := json.NewDecoder(bytes.NewReader(p.Body))
		dec.UseNumber()
		if err := dec.Decode(&body); err != nil {
			return nil, "", err
		}
		out["body"] = body
	}
	raw, err := json.Marshal(out)
	if err != nil {
		return nil, "", err
	}
	sum := sha256.Sum256(raw)
	return raw, hex.EncodeToString(sum[:]), nil
}

// validPathParams eist precies de padparameters van de route, elk een los
// padsegment.
func validPathParams(c capability, p opParams) bool {
	names := pathParamNames(c.path)
	if len(p.Path) != len(names) {
		return false
	}
	for _, name := range names {
		v, ok := p.Path[name]
		if !ok || v == "" || v == "." || v == ".." || strings.ContainsAny(v, "/\\?#") {
			return false
		}
	}
	return true
}

func (s *Server) handlePrepareOperation(w http.ResponseWriter, r *http.Request) {
	a, ok := s.actorFrom(w, r)
	if !ok {
		return
	}
	var body prepareOperationRequest
	if !s.decodeBody(w, r, &body, CodeSessionInvalid) {
		return
	}
	if n := len(body.IdempotencyKey); n < 16 || n > 128 || strings.TrimSpace(body.Capability) == "" {
		writeError(w, s.log, CodeSessionInvalid, "capability and an idempotency_key of 16 to 128 characters are required", nil)
		return
	}
	if len(body.Params) > maxOperationParams {
		writeError(w, s.log, CodeSessionInvalid, "params too large", nil)
		return
	}
	// Een getal dat jsonb uitgeschreven veel langer maakt (1e131000) komt niet
	// voorbij deze regel, vóór elke andere stap (herreview 3 S2, contract §5).
	if paramsHaveLongNumber(body.Params) {
		writeError(w, s.log, CodeSessionInvalid, "params carry a number that is too long", nil)
		return
	}
	// Een geheim gaat nooit door een operation: niet naar de opslag en niet
	// terug naar de agent (hoofdstuk 5 en controle 13).
	if containsSecret(body.Params) {
		s.auditEvent(r, "prepareOperation", body.Capability, audit.OutcomeDenied, map[string]any{"reason": "secret_in_params"})
		writeError(w, s.log, CodeScopeInsufficient, "params never carry a password or token",
			map[string]any{"reason": "secret_in_params"})
		return
	}
	c, found := capabilityByName(body.Capability)
	if !found {
		writeError(w, s.log, CodeOperationNotFound, "not found", nil)
		return
	}
	p, err := decodeParams(body.Params)
	if err != nil || !validPathParams(c, p) {
		writeError(w, s.log, CodeSessionInvalid, "params do not fit the route", nil)
		return
	}
	// Klassering, preview en uitvoering lezen dezelfde params maar niet langs
	// dezelfde weg (bodyField, canonicalParams, de handler). Wat ze verschillend
	// kunnen lezen komt er niet in (herreview M-a, M-e).
	if ambiguousParams(body.Params, p.Body) {
		writeError(w, s.log, CodeSessionInvalid, "params carry a field twice or in a non-canonical spelling", nil)
		return
	}
	// Het schema van de route: een onbekend veld, een body of query die de route
	// niet leest en een verkeerd type komen niet in de preview (hoofdstuk 5).
	// Dit hangt alleen van de aanvraag af en verraadt dus niets over het doel.
	if err := checkParams(c, p); err != nil {
		writeError(w, s.log, CodeSessionInvalid, "params do not fit the route", nil)
		return
	}
	if p, err = canonicalIDs(c, p); err != nil {
		writeError(w, s.log, CodeSessionInvalid, "params do not fit the route", nil)
		return
	}
	// De route weigert dit ook, maar dan pas na het akkoord van een mens.
	if c.name == "setUserPermissions" {
		var perms permissionsRequest
		if json.Unmarshal(p.Body, &perms) != nil || repeatsLibrary(perms.Permissions) {
			writeError(w, s.log, CodeSessionInvalid, "a library is listed twice", nil)
			return
		}
	}
	// Voorbereiden gebruikt de rechten van de voorbereider: een doelresource die
	// hij langs de gewone route niet mag lezen of wijzigen geeft dezelfde fout
	// als die route, vóór de klassering, zodat ook de klasse niets verraadt
	// (herreview 2 R3). Deze toets en mayPrepare gaan vóór elke normalisatie of
	// opslag van params (herreview 3 S2): wie niets mag voorbereiden, laat de
	// database niets doen.
	if !s.preparerReachesTarget(w, r, a, c, p) {
		return
	}
	class := c.classOf(s, r.Context(), a, p)
	if !mayPrepare(a, c, class) {
		writeError(w, s.log, CodeOperationNotFound, "not found", nil)
		return
	}
	// Klassering, preview, params_hash en revisie rekenen met de params zoals
	// de opslag ze teruggeeft (jsonb), zodat goedkeuren en uitvoeren op de
	// opgeslagen params op hetzelfde uitkomen (herreview 2 R4). Een NUL weigert
	// jsonb: dat is 400, geen 500 (m1). Geeft de opgeslagen vorm een andere
	// klasse dan de ingestuurde, dan is dat 400: de klasse waarop de
	// rechtencontrole rekende, moet de klasse zijn die bewaard wordt.
	p, ok = s.storedParams(w, r, p)
	if !ok {
		return
	}
	if checkParams(c, p) != nil || c.classOf(s, r.Context(), a, p) != class {
		writeError(w, s.log, CodeSessionInvalid, "params do not fit the route", nil)
		return
	}
	if class == classC && !s.secureContextConfigured() {
		writeError(w, s.log, CodeOperationSecureContext, "class c needs an https route to the server", nil)
		return
	}
	canonical, hash, err := canonicalParams(p)
	if err != nil {
		writeError(w, s.log, CodeSessionInvalid, "params do not fit the route", nil)
		return
	}
	preview, states, err := s.buildPreview(r.Context(), a, c, p)
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	if err := s.nameBodyResources(r.Context(), c, p, &preview); err != nil {
		writeInternal(w, s.log, err)
		return
	}
	revision := previewRevision(c.name, class, hash, states)
	if body.ExpectedRevision != nil && *body.ExpectedRevision != revision {
		writeError(w, s.log, CodeOperationRevisionMismatch, "the resource changed; prepare again", nil)
		return
	}
	previewJSON, err := json.Marshal(preview)
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	now := s.now().UTC()
	op := operations.Operation{
		ID: id.New(), Capability: c.name, Class: string(class), ActorUserID: a.userID, ActorVia: a.via(),
		CredentialID: a.sessionID, Params: canonical, ParamsHash: hash, Preview: previewJSON,
		PreviewRevision: revision, IdempotencyKey: body.IdempotencyKey,
		ExpiresAt: now.Add(operationTTL), CreatedAt: now,
	}
	if a.viaAPIToken {
		scope := string(a.scope)
		op.CredentialScope = &scope
	}
	stored, created, err := s.opts.Operations.Prepare(r.Context(), op)
	switch {
	case errors.Is(err, operations.ErrIdempotencyConflict):
		writeError(w, s.log, CodeOperationRevisionMismatch, "this idempotency_key belongs to other params", nil)
		return
	case err != nil:
		writeInternal(w, s.log, err)
		return
	}
	if created {
		s.auditEvent(r, "prepareOperation", stored.ID.String(), audit.OutcomeOK,
			map[string]any{"capability": c.name, "class": string(class)})
	}
	s.writeOperation(w, r, a, stored)
}

// maxParamNumberLen begrenst elk getal in params (contract §5): het literal
// telt ten hoogste zoveel tekens, en met een exponent ook het literal plus de
// absolute waarde van die exponent. Dat is een bovengrens voor de lengte die
// jsonb er bij het uitschrijven van maakt, dus 1e131000 of 1E400 komt er niet
// in en 2^53+1 wel.
const maxParamNumberLen = 40

// paramsHaveLongNumber zoekt in raw naar een getal boven maxParamNumberLen.
// Onleesbare JSON telt niet: die weigert decodeParams.
func paramsHaveLongNumber(raw json.RawMessage) bool {
	dec := json.NewDecoder(bytes.NewReader(raw))
	dec.UseNumber()
	for {
		tok, err := dec.Token()
		if err != nil {
			return false
		}
		if n, ok := tok.(json.Number); ok && numberTooLong(string(n)) {
			return true
		}
	}
}

func numberTooLong(lit string) bool {
	if len(lit) > maxParamNumberLen {
		return true
	}
	i := strings.IndexAny(lit, "eE")
	if i < 0 {
		return false
	}
	exp, err := strconv.Atoi(lit[i+1:])
	if err != nil {
		return true
	}
	if exp < 0 {
		exp = -exp
	}
	return exp > maxParamNumberLen || len(lit)+exp > maxParamNumberLen
}

// storedParams normaliseert p langs jsonb en leest het resultaat opnieuw in.
// Schrijft zelf zijn fout.
func (s *Server) storedParams(w http.ResponseWriter, r *http.Request, p opParams) (opParams, bool) {
	canonical, _, err := canonicalParams(p)
	if err != nil {
		writeError(w, s.log, CodeSessionInvalid, "params do not fit the route", nil)
		return p, false
	}
	normalized, err := s.opts.Operations.NormalizeParams(r.Context(), canonical)
	if errors.Is(err, operations.ErrParamsInvalid) {
		writeError(w, s.log, CodeSessionInvalid, "params carry a value the server cannot store", nil)
		return p, false
	}
	if err != nil {
		writeInternal(w, s.log, err)
		return p, false
	}
	if len(normalized) > maxOperationParams {
		writeError(w, s.log, CodeSessionInvalid, "params too large", nil)
		return p, false
	}
	out, err := decodeParams(normalized)
	if err != nil {
		writeError(w, s.log, CodeSessionInvalid, "params do not fit the route", nil)
		return p, false
	}
	return out, true
}

// resourceState is wat de revisie van één resource vastlegt, plus zijn label.
type resourceState struct {
	Kind  string          `json:"k"`
	ID    string          `json:"i"`
	State json.RawMessage `json:"s"`
}

// resourceReaderKey draagt de Reader van een lopende transactie naar
// buildPreview en de klassering, zodat de revisie bij goedkeuren en uitvoeren
// binnen de transactie van die stap opnieuw uitgerekend wordt.
type resourceReaderKey struct{}

func withResourceReader(ctx context.Context, r operations.Reader) context.Context {
	return context.WithValue(ctx, resourceReaderKey{}, r)
}

// txResourceReader geeft de Reader van een lopende transactie, als die er is.
func txResourceReader(ctx context.Context) (operations.Reader, bool) {
	r, ok := ctx.Value(resourceReaderKey{}).(operations.Reader)
	return r, ok
}

// resources geeft de Reader van de lopende transactie, of de store.
func (s *Server) resources(ctx context.Context) operations.Reader {
	if r, ok := txResourceReader(ctx); ok {
		return r
	}
	return s.opts.Operations
}

// buildPreview maakt de preview en leest de toestand van elke resource voor de
// revisie. Het bewaarde label is de naam van de resource; wie hem te zien
// krijgt beslist renderOperationFor per lezer, ook voor de voorbereider.
func (s *Server) buildPreview(ctx context.Context, a actor, c capability, p opParams) (OperationPreviewWire, []resourceState, error) {
	preview := OperationPreviewWire{Resources: []PreviewResourceWire{}, Reversible: c.reversible, Loses: c.loses}
	var states []resourceState
	target, err := s.lookupTarget(ctx, a, c, p)
	if err != nil {
		return preview, nil, err
	}
	for _, ref := range c.resources {
		rid := ""
		switch ref.param {
		case "@self":
			rid = a.userID.String()
		case targetItem:
			rid = target.itemID
		case targetUser:
			rid = target.userID
		case "":
		default:
			rid = p.Path[ref.param]
		}
		res, err := s.resources(ctx).Resource(ctx, string(ref.kind), rid)
		if err != nil {
			return preview, nil, err
		}
		label := rid
		if res.Found && res.Label != "" {
			label = res.Label
		}
		switch {
		case ref.kind == resSettings:
			label = "serverinstellingen"
		case ref.kind == resHistory:
			label = "kijkgeschiedenis"
		case ref.param == "@self" && res.Found:
			label = res.Label
		}
		if label == "" {
			label = string(ref.kind)
		}
		preview.Resources = append(preview.Resources, PreviewResourceWire{Kind: string(ref.kind), ID: rid, Label: label})
		states = append(states, resourceState{Kind: string(ref.kind), ID: rid, State: res.State})
	}
	changes, err := s.previewChanges(ctx, c, p, states)
	if err != nil {
		return preview, nil, err
	}
	changes = append(changes, target.changes...)
	preview.Changes = changes
	if len(changes) > 0 {
		// De revisie bindt ook wat de mens als huidige waarde zag: verandert
		// die, dan klopt de preview niet meer (review B I2).
		raw, err := json.Marshal(changes)
		if err != nil {
			return preview, nil, err
		}
		states = append(states, resourceState{Kind: "~changes", State: raw})
	}
	preview.Summary = summaryFor(c, preview.Resources)
	return preview, states, nil
}

// previewChanges maakt OperationPreview.changes: per veld van de body de
// nieuwe waarde, en waar de server hem kent de huidige (review B I2). Geen
// geheimen: params met een geheim veld komen hier niet (containsSecret), en
// een geheim veld slaat hij voor de zekerheid toch over.
func (s *Server) previewChanges(ctx context.Context, c capability, p opParams, states []resourceState) ([]PreviewChangeWire, error) {
	if c.name == "deleteMetadataOverride" {
		return []PreviewChangeWire{{Field: p.Path["field"], To: json.RawMessage("null")}}, nil
	}
	body := p.bodyObject()
	if len(body) == 0 {
		return nil, nil
	}
	current, err := s.currentValues(ctx, c, p, states)
	if err != nil {
		return nil, err
	}
	// Eén regel per veld zoals de handler het leest. prepareOperation weigert
	// dubbele sleutels en andere spellingen al (ambiguousParams), dus de
	// veldnaam is de canonieke; het vouwen hier is een tweede vangnet.
	byFold := map[string]string{}
	for field := range body {
		folded := foldJSONName(field)
		if secretFieldNames[folded] {
			continue
		}
		if name, ok := byFold[folded]; !ok || field < name {
			byFold[folded] = field
		}
	}
	folds := make([]string, 0, len(byFold))
	for folded := range byFold {
		folds = append(folds, folded)
	}
	sort.Slice(folds, func(i, j int) bool { return strings.ToLower(byFold[folds[i]]) < strings.ToLower(byFold[folds[j]]) })
	out := make([]PreviewChangeWire, 0, len(folds))
	for _, folded := range folds {
		value, _ := p.bodyField(byFold[folded])
		change := PreviewChangeWire{Field: strings.ToLower(byFold[folded]), To: compactJSON(value)}
		if from, ok := current[folded]; ok {
			change.From = compactJSON(from)
		}
		out = append(out, change)
	}
	return out, nil
}

// currentValues geeft de huidige waarde per gevouwen veldnaam, voor de
// capabilities waar de server die kent. Alleen wat de voorbereider via de
// gewone leesroute ook zou zien: voor b en c is hij beheerder, en een
// collectie is van hemzelf (preparerReachesTarget weigert elke andere).
func (s *Server) currentValues(ctx context.Context, c capability, p opParams, states []resourceState) (map[string]json.RawMessage, error) {
	stateOf := func(kind resourceKind) map[string]json.RawMessage {
		for _, st := range states {
			if st.Kind == string(kind) {
				var m map[string]json.RawMessage
				if json.Unmarshal(st.State, &m) == nil {
					return m
				}
			}
		}
		return nil
	}
	pick := func(m map[string]json.RawMessage, names ...string) map[string]json.RawMessage {
		out := map[string]json.RawMessage{}
		for _, name := range names {
			if v, ok := m[name]; ok {
				out[foldJSONName(name)] = v
			}
		}
		return out
	}
	switch c.name {
	case "updateUser":
		return pick(stateOf(resUser), "role"), nil
	case "updateCollection":
		return pick(stateOf(resCollection), "title", "visibility"), nil
	case "updateLibrary":
		return pick(stateOf(resLibrary), "title"), nil
	case "setUserPermissions":
		userID, err := id.Parse(p.Path["id"])
		if err != nil {
			return nil, nil
		}
		perms, err := s.resources(ctx).UserPermissions(ctx, userID)
		if err != nil {
			return nil, err
		}
		return map[string]json.RawMessage{foldJSONName("permissions"): perms}, nil
	case "patchSettings":
		raw, err := json.Marshal(settingsWire(s.settings()))
		if err != nil {
			return nil, err
		}
		var wire map[string]struct {
			Value json.RawMessage `json:"value"`
		}
		if err := json.Unmarshal(raw, &wire); err != nil {
			return nil, err
		}
		out := map[string]json.RawMessage{}
		for key, v := range wire {
			out[foldJSONName(key)] = v.Value
		}
		return out, nil
	}
	return nil, nil
}

// compactJSON geeft een JSON-waarde zonder witruimte.
func compactJSON(raw json.RawMessage) json.RawMessage {
	var buf bytes.Buffer
	if err := json.Compact(&buf, raw); err != nil {
		return raw
	}
	return buf.Bytes()
}

// previewRevision bindt capability, klasse, params en de toestand van elke
// resource. Verandert één daarvan, dan verandert de revisie.
func previewRevision(capName string, class opClass, paramsHash string, states []resourceState) string {
	sort.SliceStable(states, func(i, j int) bool {
		if states[i].Kind != states[j].Kind {
			return states[i].Kind < states[j].Kind
		}
		return states[i].ID < states[j].ID
	})
	raw, _ := json.Marshal(struct {
		Capability string          `json:"c"`
		Class      string          `json:"k"`
		Params     string          `json:"p"`
		Resources  []resourceState `json:"r"`
	}{capName, string(class), paramsHash, states})
	sum := sha256.Sum256(raw)
	return "r1:" + hex.EncodeToString(sum[:])
}

// mayView zegt of de aanvrager deze operation mag zien: de voorbereider, of
// een beheerder (rol en bereik).
func mayView(a actor, op operations.Operation) bool {
	return op.ActorUserID == a.userID || a.canAdminister()
}

// loadVisible leest een operation uit het pad, of schrijft 404.
func (s *Server) loadVisible(w http.ResponseWriter, r *http.Request, a actor) (operations.Operation, bool) {
	opID, err := id.Parse(r.PathValue("operation_id"))
	if err != nil {
		writeError(w, s.log, CodeOperationNotFound, "not found", nil)
		return operations.Operation{}, false
	}
	op, err := s.opts.Operations.Get(r.Context(), opID, s.now().UTC())
	if errors.Is(err, operations.ErrNotFound) || (err == nil && !mayView(a, op)) {
		writeError(w, s.log, CodeOperationNotFound, "not found", nil)
		return operations.Operation{}, false
	}
	if err != nil {
		writeInternal(w, s.log, err)
		return operations.Operation{}, false
	}
	return op, true
}

func (s *Server) handleListOperations(w http.ResponseWriter, r *http.Request) {
	a, ok := s.actorFrom(w, r)
	if !ok {
		return
	}
	var filter *id.ID
	if !a.canAdminister() {
		filter = &a.userID
	}
	limit := clampLimit(r, 50, 200)
	page, err := s.opts.Operations.List(r.Context(), filter, limit, strings.TrimSpace(r.URL.Query().Get("cursor")), s.now().UTC())
	if errors.Is(err, operations.ErrCursorInvalid) {
		writeError(w, s.log, CodeCursorInvalid, "cursor is invalid", nil)
		return
	}
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	out := OperationPageWire{Items: make([]OperationWire, 0, len(page.Items))}
	for _, op := range page.Items {
		item, err := s.renderOperationFor(r.Context(), a, op)
		if err != nil {
			writeInternal(w, s.log, err)
			return
		}
		out.Items = append(out.Items, item)
	}
	if page.NextCursor != "" {
		c := page.NextCursor
		out.NextCursor = &c
	}
	writeJSON(w, http.StatusOK, out)
}

func (s *Server) handleGetOperation(w http.ResponseWriter, r *http.Request) {
	a, ok := s.actorFrom(w, r)
	if !ok {
		return
	}
	op, ok := s.loadVisible(w, r, a)
	if !ok {
		return
	}
	s.writeOperation(w, r, a, op)
}

// approvalChannelAllowed is hoofdstuk 3: alleen een menselijke sessie keurt
// goed, nooit een API-token en nooit een aanvraag via /mcp.
func (s *Server) approvalChannelAllowed(w http.ResponseWriter, r *http.Request, a actor, op operations.Operation) bool {
	if a.viaAPIToken || a.viaMCP {
		s.auditEvent(r, "approveOperation", op.ID.String(), audit.OutcomeDenied, map[string]any{"reason": "approval_channel_forbidden"})
		writeError(w, s.log, CodeOperationChannelForbidden, "only a human session approves", nil)
		return false
	}
	return true
}

// mayApprove: voor b en c een beheerder, voor a en a2 de voorbereider zelf.
func mayApprove(a actor, op operations.Operation) bool {
	if opClass(op.Class).needsAdmin() {
		return a.canAdminister()
	}
	return op.ActorUserID == a.userID
}

// approvalPreconditions zijn de controles die opties en akkoord delen. Ze
// schrijven zelf hun fout.
func (s *Server) approvalPreconditions(w http.ResponseWriter, r *http.Request, a actor, op operations.Operation) bool {
	if !s.approvalChannelAllowed(w, r, a, op) {
		return false
	}
	if !mayApprove(a, op) {
		writeError(w, s.log, CodeOperationNotFound, "not found", nil)
		return false
	}
	// Wie de inhoud niet mag lezen, keurt haar ook niet goed: een akkoord op de
	// neutrale weergave zou blind zijn.
	full, _, err := s.fullPreviewFor(r.Context(), a, op)
	if err != nil {
		writeInternal(w, s.log, err)
		return false
	}
	if !full {
		writeError(w, s.log, CodeOperationNotFound, "not found", nil)
		return false
	}
	switch op.State {
	case operations.StateAwaitingApproval:
	case operations.StateExpired:
		writeError(w, s.log, CodeOperationExpired, "operation expired", nil)
		return false
	default:
		writeError(w, s.log, CodeOperationAlreadyFinished, "operation is past approval", nil)
		return false
	}
	if op.Class == string(classC) && !s.requestOverSecureContext(r) {
		writeError(w, s.log, CodeOperationSecureContext, "class c needs the https route", nil)
		return false
	}
	// Het recht van de voorbereider geldt nog (hoofdstuk 7: opnieuw bij
	// voorbereiden, goedkeuren en uitvoeren).
	if err := s.preparerStillAllowed(r.Context(), op); err != nil {
		s.refuseRevoked(w, r, op, err)
		return false
	}
	return true
}

// OperationApprovalOptionsWire is het schema OperationApprovalOptions.
type OperationApprovalOptionsWire struct {
	OperationID string `json:"operation_id"`
	Method      string `json:"method"`
	PublicKey   any    `json:"public_key,omitempty"`
}

func (s *Server) handleStartOperationApproval(w http.ResponseWriter, r *http.Request) {
	a, ok := s.actorFrom(w, r)
	if !ok {
		return
	}
	op, ok := s.loadVisible(w, r, a)
	if !ok || !s.approvalPreconditions(w, r, a, op) {
		return
	}
	out := OperationApprovalOptionsWire{OperationID: op.ID.String(), Method: "button"}
	if op.Class == string(classC) {
		options, err := s.beginPasskeyApproval(r.Context(), a, op)
		if err != nil {
			s.writePasskeyError(w, err)
			return
		}
		out.Method, out.PublicKey = "passkey", options
	}
	writeJSON(w, http.StatusOK, out)
}

// approveOperationRequest is het schema ApproveOperationRequest.
type approveOperationRequest struct {
	PreviewRevision string          `json:"preview_revision"`
	WebAuthn        json.RawMessage `json:"webauthn"`
}

func (s *Server) handleApproveOperation(w http.ResponseWriter, r *http.Request) {
	a, ok := s.actorFrom(w, r)
	if !ok {
		return
	}
	op, ok := s.loadVisible(w, r, a)
	if !ok {
		return
	}
	var body approveOperationRequest
	if !s.decodeBody(w, r, &body, CodeSessionInvalid) {
		return
	}
	if !s.approvalPreconditions(w, r, a, op) {
		return
	}
	if body.PreviewRevision == "" {
		writeError(w, s.log, CodeSessionInvalid, "preview_revision is required", nil)
		return
	}
	// De revisie die de mens zag moet de bewaarde zijn, en die moet nog
	// kloppen met de huidige toestand van de resources.
	if body.PreviewRevision != op.PreviewRevision {
		writeError(w, s.log, CodeOperationRevisionMismatch, "the preview changed; prepare again", nil)
		return
	}

	approval := operations.Approval{
		ApprovedBy: a.userID, ApproverSessionID: a.sessionID, Method: "button",
		ParamsHash: op.ParamsHash, PreviewRevision: body.PreviewRevision,
	}
	// De huidige revisie rekent de server opnieuw uit in de transactie van het
	// akkoord, onder de rijvergrendeling van de operation (hoofdstuk 9).
	preparer := s.preparerOrBare(r.Context(), op)
	checkRevision := func(tx pgx.Tx) error {
		return s.revisionStillHolds(r.Context(), operations.TxReader(tx), op, preparer)
	}
	inTx := checkRevision
	if op.Class == string(classC) {
		if len(bytes.TrimSpace(body.WebAuthn)) == 0 || bytes.Equal(bytes.TrimSpace(body.WebAuthn), []byte("null")) {
			s.auditEvent(r, "approveOperation", op.ID.String(), audit.OutcomeDenied, map[string]any{"reason": "passkey_required"})
			writeError(w, s.log, CodeOperationPasskeyRequired, "class c needs a passkey assertion", nil)
			return
		}
		approval.Method = "passkey"
		passkeyID, consume, err := s.verifyPasskeyApproval(r.Context(), a, op, body.WebAuthn)
		if err != nil {
			s.auditEvent(r, "approveOperation", op.ID.String(), audit.OutcomeDenied, map[string]any{"reason": "passkey_rejected"})
			s.writePasskeyError(w, err)
			return
		}
		approval.PasskeyCredentialID = &passkeyID
		inTx = func(tx pgx.Tx) error {
			if err := checkRevision(tx); err != nil {
				return err
			}
			return consume(tx)
		}
	}
	stored, err := s.opts.Operations.Approve(r.Context(), op.ID, approval, s.now().UTC(), inTx)
	switch {
	case errors.Is(err, operations.ErrExpired):
		writeError(w, s.log, CodeOperationExpired, "operation expired", nil)
		return
	case errors.Is(err, operations.ErrRevisionMismatch):
		writeError(w, s.log, CodeOperationRevisionMismatch, "the preview changed; prepare again", nil)
		return
	case errors.Is(err, operations.ErrAlreadyFinished):
		writeError(w, s.log, CodeOperationAlreadyFinished, "operation is past approval", nil)
		return
	case errors.Is(err, operations.ErrNotFound):
		writeError(w, s.log, CodeOperationNotFound, "not found", nil)
		return
	case err != nil:
		if s.isPasskeyError(err) {
			s.writePasskeyError(w, err)
			return
		}
		writeInternal(w, s.log, err)
		return
	}
	s.auditEvent(r, "approveOperation", op.ID.String(), audit.OutcomeOK,
		map[string]any{"capability": op.Capability, "method": approval.Method})
	s.writeOperation(w, r, a, stored)
}

// preparerOrBare is de voorbereider zoals hij nu is, of alleen zijn id als
// zijn credential verdween: dat is geen revisieverschil, dat meldt
// preparerStillAllowed.
func (s *Server) preparerOrBare(ctx context.Context, op operations.Operation) actor {
	a, err := s.preparerActor(ctx, op)
	if err != nil {
		return actor{userID: op.ActorUserID}
	}
	return a
}

// currentRevisionAs rekent de revisie uit voor a. Binnen een transactie leest
// hij alleen via de Reader in ctx.
func (s *Server) currentRevisionAs(ctx context.Context, op operations.Operation, a actor) (string, error) {
	c, ok := capabilityByName(op.Capability)
	if !ok {
		return "", fmt.Errorf("onbekende capability %q in operation %s", op.Capability, op.ID)
	}
	p, err := decodeParams(op.Params)
	if err != nil {
		return "", err
	}
	_, states, err := s.buildPreview(ctx, a, c, p)
	if err != nil {
		return "", err
	}
	class := c.classOf(s, ctx, a, p)
	return previewRevision(c.name, class, op.ParamsHash, states), nil
}

// revisionStillHolds rekent de revisie opnieuw uit met reader en geeft
// operations.ErrRevisionMismatch als ze niet meer de bewaarde is. a is vooraf
// gelezen, zodat binnen de transactie niets via de pool gaat.
func (s *Server) revisionStillHolds(ctx context.Context, reader operations.Reader, op operations.Operation, a actor) error {
	current, err := s.currentRevisionAs(withResourceReader(ctx, reader), op, a)
	if err != nil {
		return err
	}
	if current != op.PreviewRevision {
		return operations.ErrRevisionMismatch
	}
	return nil
}

// preparerActor bouwt de voorbereider zoals hij nu is: zijn rol en het bereik
// van zijn credential opnieuw gelezen.
func (s *Server) preparerActor(ctx context.Context, op operations.Operation) (actor, error) {
	cred, err := s.opts.Auth.CredentialByID(ctx, op.CredentialID, s.now().UTC())
	if err != nil {
		return actor{}, err
	}
	if cred.UserID != op.ActorUserID {
		return actor{}, auth.ErrAPITokenInvalid
	}
	role, err := s.opts.Auth.UserRole(ctx, op.ActorUserID)
	if err != nil {
		return actor{}, err
	}
	return actor{
		userID: op.ActorUserID, role: role, sessionID: op.CredentialID,
		viaAPIToken: cred.APIToken, scope: cred.Scope, viaMCP: op.ActorVia == "mcp",
	}, nil
}

// errPermissionRevoked: de voorbereider mag de capability niet meer.
var errPermissionRevoked = errors.New("recht van de voorbereider ingetrokken")

// preparerStillAllowed toetst rol, bereik en credential van de voorbereider
// opnieuw, en de klasse: wie nu een andere klasse zou krijgen, krijgt een
// weigering in plaats van het akkoord van een lichtere klasse.
func (s *Server) preparerStillAllowed(ctx context.Context, op operations.Operation) error {
	c, ok := capabilityByName(op.Capability)
	if !ok {
		return errPermissionRevoked
	}
	a, err := s.preparerActor(ctx, op)
	if err != nil {
		if errors.Is(err, auth.ErrAPITokenInvalid) || errors.Is(err, auth.ErrUserNotFound) {
			return errPermissionRevoked
		}
		return err
	}
	if !mayPrepare(a, c, opClass(op.Class)) {
		return errPermissionRevoked
	}
	return nil
}

// refuseRevoked sluit de operation af met permission_revoked, of schrijft een
// interne fout.
func (s *Server) refuseRevoked(w http.ResponseWriter, r *http.Request, op operations.Operation, err error) {
	if !errors.Is(err, errPermissionRevoked) {
		writeInternal(w, s.log, err)
		return
	}
	outcome, _ := json.Marshal(map[string]any{"error": operationErrorBody(CodeOperationPermissionRevoked, "the preparer lost this permission")})
	if _, ferr := s.opts.Operations.Refuse(r.Context(), op.ID, outcome, s.now().UTC()); ferr != nil {
		writeInternal(w, s.log, ferr)
		return
	}
	s.auditEvent(r, op.Capability, op.ID.String(), audit.OutcomeDenied, map[string]any{"reason": "permission_revoked"})
	writeError(w, s.log, CodeOperationPermissionRevoked, "the preparer lost this permission", nil)
}

// operationErrorBody is de vorm van ErrorEnvelope, voor outcome.error.
func operationErrorBody(code, message string) map[string]any {
	retryable := false
	if spec, ok := errorTable[code]; ok {
		retryable = spec.retryable
	}
	return map[string]any{"error": map[string]any{"code": code, "message": message, "retryable": retryable}}
}

// mayExecute: de voorbereider of de goedkeurder.
func mayExecute(a actor, op operations.Operation) bool {
	if op.ActorUserID == a.userID {
		return true
	}
	return op.Approval != nil && op.Approval.ApprovedBy == a.userID
}

func (s *Server) handleExecuteOperation(w http.ResponseWriter, r *http.Request) {
	a, ok := s.actorFrom(w, r)
	if !ok {
		return
	}
	op, ok := s.loadVisible(w, r, a)
	if !ok {
		return
	}
	if !mayExecute(a, op) {
		writeError(w, s.log, CodeOperationNotFound, "not found", nil)
		return
	}
	switch op.State {
	case operations.StateApproved:
	case operations.StateAwaitingApproval, operations.StateCancelled:
		writeError(w, s.log, CodeOperationNotApproved, "operation is not approved", nil)
		return
	case operations.StateExpired:
		writeError(w, s.log, CodeOperationExpired, "operation expired", nil)
		return
	case operations.StateExecuting:
		s.writeOperation(w, r, a, s.awaitOutcome(r.Context(), op))
		return
	default:
		// executed, failed, refused of unknown: dezelfde uitkomst, niets nieuws.
		s.writeOperation(w, r, a, op)
		return
	}
	if op.Approval == nil || op.Approval.ParamsHash != op.ParamsHash || op.Approval.PreviewRevision != op.PreviewRevision {
		writeError(w, s.log, CodeOperationNotApproved, "operation is not approved", nil)
		return
	}
	if err := s.preparerStillAllowed(r.Context(), op); err != nil {
		s.refuseRevoked(w, r, op, err)
		return
	}
	// Het akkoord van een beheerder telt alleen zolang hij beheerder is.
	if opClass(op.Class).needsAdmin() {
		role, err := s.opts.Auth.UserRole(r.Context(), op.Approval.ApprovedBy)
		if err != nil || (role != auth.RoleOwner && role != auth.RoleAdmin) {
			s.refuseRevoked(w, r, op, errPermissionRevoked)
			return
		}
	}
	if s.beforeExecuteBegin != nil {
		s.beforeExecuteBegin()
	}
	// Revisiecontrole en verbruik van het akkoord in één transactie
	// (hoofdstuk 9): de revisie wordt onder de rijvergrendeling van de
	// operation opnieuw uitgerekend, met de resources FOR SHARE.
	preparer := s.preparerOrBare(r.Context(), op)
	began, started, err := s.opts.Operations.BeginExecute(r.Context(), op.ID, s.now().UTC(),
		func(ctx context.Context, reader operations.Reader) error {
			return s.revisionStillHolds(ctx, reader, op, preparer)
		})
	switch {
	case errors.Is(err, operations.ErrRevisionMismatch):
		writeError(w, s.log, CodeOperationRevisionMismatch, "the resource changed; prepare again", nil)
		return
	case errors.Is(err, operations.ErrNotFound):
		writeError(w, s.log, CodeOperationNotFound, "not found", nil)
		return
	case err != nil:
		writeInternal(w, s.log, err)
		return
	}
	if !started {
		// Een gelijktijdige aanroep was eerder: hij voert uit, deze wacht op
		// zijn uitkomst en voert zelf niets uit.
		switch began.State {
		case operations.StateExpired:
			writeError(w, s.log, CodeOperationExpired, "operation expired", nil)
		case operations.StateExecuting:
			s.writeOperation(w, r, a, s.awaitOutcome(r.Context(), began))
		default:
			s.writeOperation(w, r, a, began)
		}
		return
	}

	state, outcome := s.runApproved(began)
	finished, err := s.finishOperation(context.WithoutCancel(r.Context()), began.ID, state, outcome)
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	result := audit.OutcomeOK
	if state != operations.StateExecuted {
		result = audit.OutcomeFailed
	}
	s.auditEvent(r, "executeOperation", began.ID.String(), result, map[string]any{"capability": began.Capability})
	s.writeOperation(w, r, a, finished)
}

// finishAttempts is hoe vaak finishOperation de uitkomst probeert vast te
// leggen voordat hij op unknown terugvalt.
const finishAttempts = 3

// finishOperation legt de uitkomst vast. Lukt dat niet, dan probeert hij het
// opnieuw, en daarna unknown: de route liep, dus failed of executed zou een
// schijnzekerheid zijn (review M3). Lukt ook dat niet, dan blijft de operation
// executing en maakt RecoverInterrupted er bij de volgende start unknown van.
func (s *Server) finishOperation(ctx context.Context, opID id.ID, state string, outcome json.RawMessage) (operations.Operation, error) {
	finish := func(state string, outcome json.RawMessage) (operations.Operation, error) {
		if s.finishFault != nil {
			if err := s.finishFault(state); err != nil {
				return operations.Operation{}, err
			}
		}
		return s.opts.Operations.Finish(ctx, opID, state, outcome, s.now().UTC())
	}
	var lastErr error
	for attempt := 0; attempt < finishAttempts; attempt++ {
		if attempt > 0 {
			time.Sleep(time.Duration(attempt) * 50 * time.Millisecond)
		}
		op, err := finish(state, outcome)
		if err == nil {
			return op, nil
		}
		lastErr = err
	}
	if s.log != nil {
		s.log.Error("uitkomst van een operation niet vastgelegd; terugval op unknown", "operation", opID.String(), "error", lastErr.Error())
	}
	unknown, _ := json.Marshal(map[string]any{"error": operationErrorBody(CodeInternal, "the outcome could not be recorded")})
	if op, err := finish(operations.StateUnknown, unknown); err == nil {
		return op, nil
	}
	return operations.Operation{}, lastErr
}

// awaitOutcome wacht tot een lopende uitvoering klaar is, of geeft na
// executionWait de tussenstand.
func (s *Server) awaitOutcome(ctx context.Context, op operations.Operation) operations.Operation {
	deadline := time.Now().Add(executionWait)
	for op.State == operations.StateExecuting && time.Now().Before(deadline) {
		select {
		case <-ctx.Done():
			return op
		case <-time.After(50 * time.Millisecond):
		}
		next, err := s.opts.Operations.Get(ctx, op.ID, s.now().UTC())
		if err != nil {
			return op
		}
		op = next
	}
	return op
}

// executionIdentityKey draagt het credential van de voorbereider naar
// authenticated(), voor de interne aanvraag van een goedgekeurde operation.
type executionIdentityKey struct{}

type executionIdentity struct {
	userID    id.ID
	sessionID id.ID
}

func executionIdentityFrom(ctx context.Context) (executionIdentity, bool) {
	ident, ok := ctx.Value(executionIdentityKey{}).(executionIdentity)
	return ident, ok
}

// authenticatedByExecution bouwt de context die het credential van de
// voorbereider zelf zou krijgen, na het opnieuw te lezen: ingetrokken of
// verlopen geeft dezelfde 401 als het token zelf.
func (s *Server) authenticatedByExecution(w http.ResponseWriter, r *http.Request, ident executionIdentity, next http.HandlerFunc) {
	cred, err := s.opts.Auth.CredentialByID(r.Context(), ident.sessionID, s.now().UTC())
	if err != nil || cred.UserID != ident.userID {
		writeError(w, s.log, CodeTokenInvalid, "token invalid", nil)
		return
	}
	claims := auth.Claims{
		Subject: ident.userID.String(), Sid: ident.sessionID.String(),
		Type: auth.TokenAccess, ExpiresAt: cred.ExpiresAt.Unix(),
	}
	if !s.sessionLives(w, claims) {
		return
	}
	ctx := withClaimsAndSession(r.Context(), claims)
	if cred.APIToken {
		ctx = withAPIScope(ctx, cred.Scope)
	}
	next(w, r.WithContext(ctx))
}

// runApproved voert de route van de operation uit als de voorbereider, met de
// markering die de gate voor precies deze capability doorlaat. De context is
// nieuw: de waarden van de aanroeper gaan niet mee, en een afgebroken
// verbinding breekt een begonnen wijziging niet halverwege af.
func (s *Server) runApproved(op operations.Operation) (state string, outcome json.RawMessage) {
	fail := func(code, message string) (string, json.RawMessage) {
		raw, _ := json.Marshal(map[string]any{"error": operationErrorBody(code, message)})
		return operations.StateFailed, raw
	}
	// Een paniek in de route na het begin van de wijziging: de server weet niet
	// wat er landde.
	defer func() {
		if recovered := recover(); recovered != nil {
			if s.log != nil {
				s.log.Error("route van een operation brak af", "operation", op.ID.String(), "panic", fmt.Sprint(recovered))
			}
			raw, _ := json.Marshal(map[string]any{"error": operationErrorBody(CodeInternal, "the route stopped halfway")})
			state, outcome = operations.StateUnknown, raw
		}
	}()
	c, ok := capabilityByName(op.Capability)
	if !ok {
		return fail(CodeInternal, "unknown capability")
	}
	p, err := decodeParams(op.Params)
	if err != nil {
		return fail(CodeInternal, "stored params unreadable")
	}
	// Wat de route krijgt is wat bij voorbereiden getoetst en getoond is: de
	// opgeslagen params moeten nog bij de goedgekeurde hash horen en nog op het
	// schema passen. Anders loopt de route niet.
	if _, hash, err := canonicalParams(p); err != nil || hash != op.ParamsHash || checkParams(c, p) != nil {
		return fail(CodeSessionInvalid, "stored params do not fit the route")
	}
	path := "/pleya/v1" + c.path
	for name, value := range p.Path {
		path = strings.ReplaceAll(path, "{"+name+"}", url.PathEscape(value))
	}
	query := url.Values{}
	for name, value := range p.Query {
		if list, ok := value.([]any); ok {
			for _, v := range list {
				query.Add(name, fmt.Sprint(v))
			}
			continue
		}
		query.Set(name, fmt.Sprint(value))
	}
	target := path
	if encoded := query.Encode(); encoded != "" {
		target += "?" + encoded
	}

	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Minute)
	defer cancel()
	ctx = context.WithValue(ctx, executionIdentityKey{}, executionIdentity{userID: op.ActorUserID, sessionID: op.CredentialID})
	ctx = withApprovedExecution(ctx, c.name)
	req, err := http.NewRequestWithContext(ctx, c.method, target, bytes.NewReader(p.Body))
	if err != nil {
		return fail(CodeInternal, "request could not be built")
	}
	req.RemoteAddr = "127.0.0.1:0"
	if len(p.Body) > 0 {
		req.Header.Set("Content-Type", "application/json")
	}
	rec := httptest.NewRecorder()
	// reached zegt of de aanvraag voorbij het onderhoudshek kwam. Weigert dat
	// hek met 503, dan liep de route niet en is er niets veranderd: failed,
	// geen unknown (herreview M-b).
	reached := false
	inner := s.bodyLimit(s.mux)
	s.maintenanceGate(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		reached = true
		inner.ServeHTTP(w, r)
	})).ServeHTTP(rec, req)

	if rec.Code >= 400 {
		failed := failedRouteState(rec.Code, ctx.Err())
		if !reached {
			failed = operations.StateFailed
		}
		var envelope map[string]any
		if json.Unmarshal(rec.Body.Bytes(), &envelope) != nil || envelope["error"] == nil {
			raw, _ := json.Marshal(map[string]any{"error": operationErrorBody(CodeInternal, fmt.Sprintf("route answered %d", rec.Code))})
			return failed, raw
		}
		raw, _ := json.Marshal(map[string]any{"error": envelope})
		return failed, raw
	}
	// De uitkomst draagt een job_id, nooit het antwoordlichaam van de route:
	// dat kan gegevens bevatten die niet naar de agent horen (controle 13).
	result := map[string]any{}
	var answer map[string]any
	if json.Unmarshal(rec.Body.Bytes(), &answer) == nil {
		if jobID, ok := answer["job_id"].(string); ok {
			if _, err := id.Parse(jobID); err == nil {
				result["job_id"] = jobID
			}
		}
	}
	raw, _ := json.Marshal(result)
	return operations.StateExecuted, raw
}

// failedRouteState kiest de toestand na een foutantwoord van de route. Een 4xx
// is een weigering vóór de wijziging: failed. Een 5xx of een verlopen context
// kan komen nadat de route al schreef: unknown, nooit een schijnzekerheid
// (review M2, controle 9).
func failedRouteState(status int, ctxErr error) string {
	if status >= 500 || ctxErr != nil {
		return operations.StateUnknown
	}
	return operations.StateFailed
}

func (s *Server) handleCancelOperation(w http.ResponseWriter, r *http.Request) {
	a, ok := s.actorFrom(w, r)
	if !ok {
		return
	}
	op, ok := s.loadVisible(w, r, a)
	if !ok {
		return
	}
	if op.ActorUserID != a.userID && !a.canAdminister() {
		writeError(w, s.log, CodeOperationNotFound, "not found", nil)
		return
	}
	cancelled, err := s.opts.Operations.Cancel(r.Context(), op.ID, s.now().UTC())
	if errors.Is(err, operations.ErrAlreadyFinished) {
		writeError(w, s.log, CodeOperationAlreadyFinished, "operation already finished", nil)
		return
	}
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	s.auditEvent(r, "cancelOperation", op.ID.String(), audit.OutcomeOK, map[string]any{"capability": op.Capability})
	s.writeOperation(w, r, a, cancelled)
}

// withOperations laat de G1-routes antwoorden als een onbekend endpoint
// wanneer de server geen operations-opslag heeft; dan staat ook
// capabilities.management_operations uit.
func (s *Server) withOperations(next http.HandlerFunc) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		if s.opts.Operations == nil {
			writeError(w, s.log, CodeNotFound, "not found", nil)
			return
		}
		next(w, r)
	}
}
