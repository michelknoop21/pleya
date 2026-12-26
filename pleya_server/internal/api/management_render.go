package api

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"strings"

	"github.com/edde746/plezy/pleya_server/internal/auth"
	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/operations"
)

// Eén regel voor alles wat een operation naar buiten toont (herreview 2 G1,
// contractvoorstel §5): wat uit params of de doelresource komt (summary,
// labels, changes met from en to, ids van resources, params_hash, revisie,
// foutteksten in outcome) bepaalt de server per lezer, met de leesrechten van
// die lezer en dat credential, zoals de gewone leesroute van de doelresource dat
// doet. Kan de lezer de doelresource langs die route niet lezen, dan krijgt hij
// de neutrale weergave: capability, klasse, status, tijden, voorbereider en een
// vaste zin zonder titels of waarden.
//
// Elke uitvoer van een operation loopt door renderOperationFor: prepare, de
// lijst, get, approve, execute, cancel, en via MCP dezelfde handlers. Er is
// geen tweede pad dat de opgeslagen preview rechtstreeks naar buiten stuurt.

// targetPolicy zegt langs welke gewone leesroute de doelresource van een
// capability gelezen wordt.
type targetPolicy int

const (
	// targetSelf: persoonlijke data van de voorbereider (favorieten,
	// waarderingen, geschiedenis, downloads, een nieuwe eigen lijst). Alleen
	// die gebruiker leest haar, met elk credential.
	targetSelf targetPolicy = iota
	// targetMemory: het assistentgeheugen. Alleen die gebruiker, met een
	// sessie, niet restricted (memoryRequester).
	targetMemory
	// targetList: een bestaande collectie of afspeellijst. Wie haar ziet langs
	// visibleClause (GET /collections/{id}, GET /playlists/{id}).
	targetList
	// targetAdmin: beheerdata (bibliotheken, gebruikers, jobs, back-ups,
	// instellingen, metadata). Wie canAdminister heeft (requireAdmin).
	targetAdmin
)

// targetOf geeft de leesregel voor een capability in een klasse.
func targetOf(c capability, class opClass) targetPolicy {
	switch {
	case c.memory:
		return targetMemory
	case listResource(c) != nil:
		return targetList
	case c.name == "createCollection" || c.name == "createPlaylist":
		// De lijst bestaat nog niet; haar inhoud is van de voorbereider.
		return targetSelf
	case class.needsAdmin():
		return targetAdmin
	default:
		return targetSelf
	}
}

// listResource geeft de eerste collectie- of afspeellijstresource van c.
func listResource(c capability) *resourceRef {
	for i := range c.resources {
		if c.resources[i].kind == resCollection || c.resources[i].kind == resPlaylist {
			return &c.resources[i]
		}
	}
	return nil
}

func listKindOf(kind resourceKind) catalog.ListKind {
	if kind == resPlaylist {
		return catalog.ListPlaylist
	}
	return catalog.ListCollection
}

// listAccess leest of user de lijst ziet en bezit. Een onleesbaar id of een
// lijst buiten zicht is catalog.ErrNotFound, zoals de route het ziet.
func (s *Server) listAccess(ctx context.Context, kind resourceKind, user id.ID, rawID string) (bool, error) {
	if s.opts.Catalog == nil {
		return false, catalog.ErrNotFound
	}
	listID, err := id.Parse(rawID)
	if err != nil {
		return false, catalog.ErrNotFound
	}
	return s.opts.Catalog.ListAccess(ctx, listKindOf(kind), user, listID)
}

// readsTarget zegt of reader de doelresource van op langs de gewone leesroute
// mag lezen, met zijn eigen rol en credential.
func (s *Server) readsTarget(ctx context.Context, reader actor, c capability, op operations.Operation, resources []PreviewResourceWire) (bool, error) {
	switch targetOf(c, opClass(op.Class)) {
	case targetMemory:
		return reader.userID == op.ActorUserID && !reader.viaAPIToken && reader.role != auth.RoleRestricted, nil
	case targetSelf:
		return reader.userID == op.ActorUserID, nil
	case targetAdmin:
		return reader.canAdminister(), nil
	case targetList:
		ref := listResource(c)
		rid := ""
		for _, res := range resources {
			if res.Kind == string(ref.kind) {
				rid = res.ID
				break
			}
		}
		_, err := s.listAccess(ctx, ref.kind, reader.userID, rid)
		if errors.Is(err, catalog.ErrNotFound) {
			return preparerSeesGoneList(reader, op), nil
		}
		return err == nil, err
	}
	return false, nil
}

// preparerSeesGoneList is herreview 3 m1: bestaat de lijst niet meer (de
// operation verwijderde haar, of de eigenaar deed dat langs de route), dan
// houdt de voorbereider zijn eigen opgeslagen weergave, mits hij leest met
// dezelfde soort credential als waarmee hij voorbereidde (sessie of
// API-token). Bij voorbereiden eiste preparerReachesTarget dat hij de lijst
// bezat, en een lijst wisselt niet van eigenaar; hij ziet dus niets wat hij
// toen niet zag. Iedereen anders krijgt bij een verdwenen lijst neutraal.
func preparerSeesGoneList(reader actor, op operations.Operation) bool {
	return reader.userID == op.ActorUserID && reader.viaAPIToken == (op.CredentialScope != nil)
}

// resourceReadable zegt of reader het label van één resource mag zien, met de
// regel van de gewone leesroute van dat type. De regel is fail-closed: elk
// type heeft hieronder een eigen tak, en een type zonder tak is onleesbaar
// (herreview 3 G1, S1). De tabel staat in contractvoorstel §5.
func (s *Server) resourceReadable(ctx context.Context, reader actor, op operations.Operation, res PreviewResourceWire) (bool, error) {
	switch resourceKind(res.Kind) {
	case resItem:
		// GET /items/{id}: alleen met recht op de bibliotheek (authorizeLibrary).
		if s.opts.Catalog == nil {
			return false, nil
		}
		itemID, err := id.Parse(res.ID)
		if err != nil {
			return false, nil
		}
		libraryID, err := s.itemLibrary(ctx, itemID)
		if errors.Is(err, catalog.ErrNotFound) {
			return false, nil
		}
		if err != nil {
			return false, err
		}
		return s.mayAccessLibrary(ctx, reader.userID, libraryID)
	case resLibrary:
		libID, err := id.Parse(res.ID)
		if err != nil {
			return false, nil
		}
		return s.mayAccessLibrary(ctx, reader.userID, libID)
	case resCollection, resPlaylist:
		// GET /collections/{id}, GET /playlists/{id}: visibleClause.
		_, err := s.listAccess(ctx, resourceKind(res.Kind), reader.userID, res.ID)
		if errors.Is(err, catalog.ErrNotFound) {
			return preparerSeesGoneList(reader, op), nil
		}
		return err == nil, err
	case resUser:
		// GET /users/me of GET /users/{id} (requireAdmin).
		return res.ID == reader.userID.String() || reader.canAdminister(), nil
	case resSession:
		// GET /sessions: de eigen sessies, met ?user_id= die van een ander
		// alleen voor canAdminister (matrixregel 15). Een ingetrokken sessie
		// houdt haar eigenaar; een onbekende is onleesbaar.
		if s.opts.Operations == nil {
			return false, nil
		}
		sessionID, err := id.Parse(res.ID)
		if err != nil {
			return false, nil
		}
		owner, _, err := s.resources(ctx).SessionOwner(ctx, sessionID)
		if errors.Is(err, operations.ErrNotFound) {
			return false, nil
		}
		if err != nil {
			return false, err
		}
		return owner == reader.userID || reader.canAdminister(), nil
	case resHistory:
		// GET /history: alleen de eigen geschiedenis; het id is de gebruiker.
		return res.ID == reader.userID.String(), nil
	case resJob, resBackup, resSettings:
		// GET /jobs, GET /backups/{id}, GET /settings: requireAdmin.
		return reader.canAdminister(), nil
	}
	return false, nil
}

func (s *Server) mayAccessLibrary(ctx context.Context, user, libraryID id.ID) (bool, error) {
	if s.opts.Catalog == nil {
		return false, nil
	}
	cache, _ := ctx.Value(readCacheKey{}).(*readCache)
	key := [2]id.ID{user, libraryID}
	if cache != nil {
		if ok, seen := cache.access[key]; seen {
			return ok, nil
		}
	}
	ok, err := s.opts.Catalog.MayAccess(ctx, user, libraryID, catalog.PermissionView)
	if errors.Is(err, catalog.ErrNotFound) {
		ok, err = false, nil
	}
	if err == nil && cache != nil {
		cache.access[key] = ok
	}
	return ok, err
}

// genericLabel is het label van een resource die de lezer niet mag zien.
func genericLabel(kind string) string {
	if kind == "" {
		return "resource"
	}
	return kind
}

// neutralSummary is de vaste zin van de neutrale weergave.
const neutralSummary = "Voorbereide operation %s. De inhoud ziet alleen wie de resource zelf mag lezen."

// renderOperationFor maakt de weergave van op voor deze lezer. Zie de uitleg
// bovenaan dit bestand.
func (s *Server) renderOperationFor(ctx context.Context, reader actor, op operations.Operation) (OperationWire, error) {
	out := OperationWire{
		ID: op.ID.String(), Capability: op.Capability, Class: op.Class, State: op.State,
		Actor:     OperationActorWire{UserID: op.ActorUserID.String(), Via: op.ActorVia},
		CreatedAt: formatTime(op.CreatedAt), ExpiresAt: formatTime(op.ExpiresAt),
	}
	if op.Approval != nil {
		out.Approval = &OperationApprovalWire{
			ApprovedBy: op.Approval.ApprovedBy.String(), ApprovedAt: formatTime(op.Approval.ApprovedAt),
			Method: op.Approval.Method,
		}
	}
	full, preview, err := s.fullPreviewFor(ctx, reader, op)
	if err != nil {
		return OperationWire{}, err
	}
	if !full {
		c, _ := capabilityByName(op.Capability)
		raw, err := json.Marshal(OperationPreviewWire{
			Summary: fmt.Sprintf(neutralSummary, op.Capability), Resources: []PreviewResourceWire{},
			Reversible: c.reversible, Loses: c.loses, Redacted: true,
		})
		if err != nil {
			return OperationWire{}, err
		}
		out.Preview = raw
		out.Outcome = neutralOutcome(op.Outcome)
		return out, nil
	}
	raw, err := json.Marshal(preview)
	if err != nil {
		return OperationWire{}, err
	}
	out.Preview, out.ParamsHash, out.PreviewRevision, out.Outcome = raw, op.ParamsHash, op.PreviewRevision, op.Outcome
	return out, nil
}

// fullPreviewFor zegt of reader de volledige weergave krijgt, en geeft die dan:
// de opgeslagen preview met elk label en de summary opnieuw bepaald met de
// rechten van de lezer.
func (s *Server) fullPreviewFor(ctx context.Context, reader actor, op operations.Operation) (bool, OperationPreviewWire, error) {
	c, ok := capabilityByName(op.Capability)
	if !ok {
		return false, OperationPreviewWire{}, nil
	}
	var stored OperationPreviewWire
	if json.Unmarshal(op.Preview, &stored) != nil {
		// Een onleesbare preview gaat niet ongefilterd naar buiten.
		return false, OperationPreviewWire{}, nil
	}
	readable, err := s.readsTarget(ctx, reader, c, op, stored.Resources)
	if err != nil || !readable {
		return false, OperationPreviewWire{}, err
	}
	ctx, err = s.withReadCache(ctx, stored.Resources)
	if err != nil {
		return false, OperationPreviewWire{}, err
	}
	unnamed := map[int]bool{}
	preview := OperationPreviewWire{
		Resources: make([]PreviewResourceWire, 0, len(stored.Resources)), Reversible: c.reversible,
		Loses: c.loses, Changes: stored.Changes,
	}
	for i, res := range stored.Resources {
		ok, err := s.resourceReadable(ctx, reader, op, res)
		if err != nil {
			return false, OperationPreviewWire{}, err
		}
		// Zonder leesbare naam: de lezer mag haar niet zien, of de server kende
		// er bij voorbereiden geen. Beide krijgen dezelfde zin, zodat die niet
		// verraadt of een id bestaat.
		if !ok || res.Label == res.ID || res.ID == "" && resourceKind(res.Kind) == resItem {
			unnamed[i] = true
		}
		if !ok {
			res.Label = genericLabel(res.Kind)
		}
		preview.Resources = append(preview.Resources, res)
	}
	preview.Summary = summaryFor(c, preview.Resources)
	for i := range summaryLabels(c) {
		if unnamed[i] {
			preview.Summary += unnamedTarget
			break
		}
	}
	return true, preview, nil
}

// unnamedTarget staat achter de zin als die een doel niet bij naam noemt. Eén
// tekst voor onbekend en onleesbaar: welke van de twee het is, zegt hij niet.
const unnamedTarget = " Let op: Pleya kan een doel hiervan niet bij naam noemen. Het bestaat niet, heeft geen naam of je mag het niet zien."

// summaryLabels zegt hoeveel resources de zin van c bij naam noemt.
func summaryLabels(c capability) int {
	switch {
	case strings.Contains(c.summary, "%[2]s"):
		return 2
	case strings.Contains(c.summary, "%s"):
		return 1
	}
	return 0
}

// summaryFor vult de vaste zin van c met de labels van de resources die hij
// noemt.
func summaryFor(c capability, resources []PreviewResourceWire) string {
	n := summaryLabels(c)
	if n == 0 {
		return c.summary
	}
	labels := make([]any, n)
	for i := range labels {
		labels[i] = ""
		if i < len(resources) {
			labels[i] = resources[i].Label
		}
	}
	return fmt.Sprintf(c.summary, labels...)
}

// neutralOutcome houdt van een uitkomst alleen de foutcode over: een
// foutenvelop van de route kan veldnamen en revisies van de doelresource dragen.
func neutralOutcome(outcome json.RawMessage) json.RawMessage {
	if len(outcome) == 0 {
		return nil
	}
	var parsed struct {
		Error *struct {
			Error struct {
				Code      string `json:"code"`
				Retryable bool   `json:"retryable"`
			} `json:"error"`
		} `json:"error"`
	}
	if json.Unmarshal(outcome, &parsed) != nil || parsed.Error == nil || parsed.Error.Error.Code == "" {
		return json.RawMessage(`{}`)
	}
	raw, err := json.Marshal(map[string]any{"error": map[string]any{"error": map[string]any{
		"code": parsed.Error.Error.Code, "message": "details are not shown", "retryable": parsed.Error.Error.Retryable,
	}}})
	if err != nil {
		return json.RawMessage(`{}`)
	}
	return raw
}

// writeOperation schrijft op zoals deze lezer hem mag zien.
func (s *Server) writeOperation(w http.ResponseWriter, r *http.Request, reader actor, op operations.Operation) {
	out, err := s.renderOperationFor(r.Context(), reader, op)
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	writeJSON(w, http.StatusOK, out)
}

// preparerReachesTarget is R3: voorbereiden gebruikt de rechten van de
// voorbereider zelf. Kan hij de doelresource langs de gewone route niet lezen
// of wijzigen, dan geeft prepare dezelfde fout als die route en wordt er niets
// opgeslagen of getoond. Schrijft zelf zijn fout.
func (s *Server) preparerReachesTarget(w http.ResponseWriter, r *http.Request, a actor, c capability, p opParams) bool {
	if c.memory {
		if s.opts.Memory == nil {
			writeError(w, s.log, CodeNotFound, "not found", nil)
			return false
		}
		if a.viaAPIToken || a.role == auth.RoleRestricted {
			writeError(w, s.log, CodeMemoryNotPermitted, "not permitted", nil)
			return false
		}
		return true
	}
	if c.name == "revokeSession" {
		return s.preparerReachesSession(w, r, a, p)
	}
	if hasLookup(c) {
		return s.preparerReachesLookup(w, r, a, c, p)
	}
	ref := listResource(c)
	if ref == nil {
		return true
	}
	owned, err := s.listAccess(r.Context(), ref.kind, a.userID, p.Path[ref.param])
	switch {
	case errors.Is(err, catalog.ErrNotFound):
		s.writeListError(w, catalog.ErrNotFound)
		return false
	case err != nil:
		writeInternal(w, s.log, err)
		return false
	case !owned:
		// Elke schrijfroute op een lijst eist de eigenaar (editList).
		s.writeListError(w, catalog.ErrListNotOwner)
		return false
	}
	return true
}

// preparerReachesSession is R3 voor revokeSession, met de regel van
// DELETE /sessions/{id}: alleen een actieve sessie, van de aanvrager zelf of
// met canAdminister. Al het andere (een sessie van een ander, actief of
// ingetrokken, een eigen ingetrokken sessie, een onbekend id) geeft dezelfde
// 404 session.not_found als die route, zodat prepare geen oracle is
// (herreview 3 G1, S1).
func (s *Server) preparerReachesSession(w http.ResponseWriter, r *http.Request, a actor, p opParams) bool {
	notFound := func() bool {
		writeError(w, s.log, CodeSessionNotFound, "not found", nil)
		return false
	}
	sessionID, err := id.Parse(p.Path["id"])
	if err != nil || s.opts.Operations == nil {
		return notFound()
	}
	owner, active, err := s.resources(r.Context()).SessionOwner(r.Context(), sessionID)
	switch {
	case errors.Is(err, operations.ErrNotFound):
		return notFound()
	case err != nil:
		writeInternal(w, s.log, err)
		return false
	case !active, owner != a.userID && !a.canAdminister():
		return notFound()
	}
	return true
}
