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

func operationWire(op operations.Operation) OperationWire {
	out := OperationWire{
		ID: op.ID.String(), Capability: op.Capability, Class: op.Class, State: op.State,
		Actor:      OperationActorWire{UserID: op.ActorUserID.String(), Via: op.ActorVia},
		ParamsHash: op.ParamsHash, Preview: op.Preview, PreviewRevision: op.PreviewRevision,
		Outcome:   op.Outcome,
		CreatedAt: formatTime(op.CreatedAt), ExpiresAt: formatTime(op.ExpiresAt),
	}
	if op.Approval != nil {
		out.Approval = &OperationApprovalWire{
			ApprovedBy: op.Approval.ApprovedBy.String(), ApprovedAt: formatTime(op.Approval.ApprovedAt),
			Method: op.Approval.Method,
		}
	}
	return out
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
		var body any
		if err := json.Unmarshal(p.Body, &body); err != nil {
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
	class := c.classOf(s, r.Context(), a, p)
	if !mayPrepare(a, c, class) {
		writeError(w, s.log, CodeOperationNotFound, "not found", nil)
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
	writeJSON(w, http.StatusOK, operationWire(stored))
}

// resourceState is wat de revisie van één resource vastlegt, plus zijn label.
type resourceState struct {
	Kind  string          `json:"k"`
	ID    string          `json:"i"`
	State json.RawMessage `json:"s"`
}

// buildPreview maakt de preview en leest de toestand van elke resource voor de
// revisie. Labels toont de server alleen voor wat de aanvrager mag zien; anders
// staat er het id.
func (s *Server) buildPreview(ctx context.Context, a actor, c capability, p opParams) (OperationPreviewWire, []resourceState, error) {
	preview := OperationPreviewWire{Resources: []PreviewResourceWire{}, Reversible: c.reversible, Loses: c.loses}
	var states []resourceState
	for _, ref := range c.resources {
		rid := ""
		switch ref.param {
		case "@self":
			rid = a.userID.String()
		case "":
		default:
			rid = p.Path[ref.param]
		}
		res, err := s.opts.Operations.Resource(ctx, string(ref.kind), rid)
		if err != nil {
			return preview, nil, err
		}
		label := rid
		if res.Found && res.Label != "" && (a.canAdminister() || res.Owner == a.userID) {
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
	summary := c.summary
	if strings.Contains(summary, "%s") {
		label := ""
		if len(preview.Resources) > 0 {
			label = preview.Resources[0].Label
		}
		summary = fmt.Sprintf(summary, label)
	}
	preview.Summary = summary
	return preview, states, nil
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
		out.Items = append(out.Items, operationWire(op))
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
	writeJSON(w, http.StatusOK, operationWire(op))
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
	if current, err := s.currentRevision(r.Context(), op); err != nil {
		writeInternal(w, s.log, err)
		return
	} else if current != op.PreviewRevision {
		writeError(w, s.log, CodeOperationRevisionMismatch, "the resource changed; prepare again", nil)
		return
	}

	approval := operations.Approval{
		ApprovedBy: a.userID, ApproverSessionID: a.sessionID, Method: "button",
		ParamsHash: op.ParamsHash, PreviewRevision: body.PreviewRevision,
	}
	var inTx func(pgx.Tx) error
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
		inTx = consume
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
	writeJSON(w, http.StatusOK, operationWire(stored))
}

// currentRevision rekent de revisie opnieuw uit met de toestand van nu.
func (s *Server) currentRevision(ctx context.Context, op operations.Operation) (string, error) {
	c, ok := capabilityByName(op.Capability)
	if !ok {
		return "", fmt.Errorf("onbekende capability %q in operation %s", op.Capability, op.ID)
	}
	p, err := decodeParams(op.Params)
	if err != nil {
		return "", err
	}
	a, err := s.preparerActor(ctx, op)
	if err != nil {
		// Een verdwenen credential is geen revisieverschil; dat meldt
		// preparerStillAllowed.
		a = actor{userID: op.ActorUserID}
	}
	_, states, err := s.buildPreview(ctx, a, c, p)
	if err != nil {
		return "", err
	}
	class := c.classOf(s, ctx, a, p)
	return previewRevision(c.name, class, op.ParamsHash, states), nil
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
		writeJSON(w, http.StatusOK, operationWire(s.awaitOutcome(r.Context(), op)))
		return
	default:
		// executed, failed, refused of unknown: dezelfde uitkomst, niets nieuws.
		writeJSON(w, http.StatusOK, operationWire(op))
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
	current, err := s.currentRevision(r.Context(), op)
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	if current != op.PreviewRevision {
		writeError(w, s.log, CodeOperationRevisionMismatch, "the resource changed; prepare again", nil)
		return
	}

	began, started, err := s.opts.Operations.BeginExecute(r.Context(), op.ID, s.now().UTC())
	if err != nil {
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
			writeJSON(w, http.StatusOK, operationWire(s.awaitOutcome(r.Context(), began)))
		default:
			writeJSON(w, http.StatusOK, operationWire(began))
		}
		return
	}

	state, outcome := s.runApproved(began)
	finished, err := s.opts.Operations.Finish(context.WithoutCancel(r.Context()), began.ID, state, outcome, s.now().UTC())
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	result := audit.OutcomeOK
	if state != operations.StateExecuted {
		result = audit.OutcomeFailed
	}
	s.auditEvent(r, "executeOperation", began.ID.String(), result, map[string]any{"capability": began.Capability})
	writeJSON(w, http.StatusOK, operationWire(finished))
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
func (s *Server) runApproved(op operations.Operation) (string, json.RawMessage) {
	fail := func(code, message string) (string, json.RawMessage) {
		raw, _ := json.Marshal(map[string]any{"error": operationErrorBody(code, message)})
		return operations.StateFailed, raw
	}
	c, ok := capabilityByName(op.Capability)
	if !ok {
		return fail(CodeInternal, "unknown capability")
	}
	p, err := decodeParams(op.Params)
	if err != nil {
		return fail(CodeInternal, "stored params unreadable")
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
	s.maintenanceGate(s.bodyLimit(s.mux)).ServeHTTP(rec, req)

	if rec.Code >= 400 {
		var envelope map[string]any
		if json.Unmarshal(rec.Body.Bytes(), &envelope) != nil || envelope["error"] == nil {
			return fail(CodeInternal, fmt.Sprintf("route answered %d", rec.Code))
		}
		raw, _ := json.Marshal(map[string]any{"error": envelope})
		return operations.StateFailed, raw
	}
	// De uitkomst draagt een job_id, nooit het antwoordlichaam van de route:
	// dat kan gegevens bevatten die niet naar de agent horen (controle 13).
	outcome := map[string]any{}
	var answer map[string]any
	if json.Unmarshal(rec.Body.Bytes(), &answer) == nil {
		if jobID, ok := answer["job_id"].(string); ok {
			if _, err := id.Parse(jobID); err == nil {
				outcome["job_id"] = jobID
			}
		}
	}
	raw, _ := json.Marshal(outcome)
	return operations.StateExecuted, raw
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
	writeJSON(w, http.StatusOK, operationWire(cancelled))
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
