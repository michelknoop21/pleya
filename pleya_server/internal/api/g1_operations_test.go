package api_test

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/api"
	"github.com/edde746/plezy/pleya_server/internal/id"
	mgmtops "github.com/edde746/plezy/pleya_server/internal/operations"
)

// G1 (Roadmap C-05/S16), contractvoorstel hoofdstuk 3 tot en met 7 en 13: de
// operations-laag. Elke negatieve controle staat bij haar nummer.

const operationsPath = "/pleya/v1/management/operations"

var keySeq int

// opKey geeft een idempotency_key die per aanroep verschilt.
func opKey(label string) string {
	keySeq++
	return "sleutel-" + label + "-" + id.New().String()
}

func decodeOp(t *testing.T, rec *httptest.ResponseRecorder) api.OperationWire {
	t.Helper()
	var op api.OperationWire
	if err := json.Unmarshal(rec.Body.Bytes(), &op); err != nil {
		t.Fatalf("operation onleesbaar: %v: %s", err, rec.Body.String())
	}
	return op
}

// prepareOp bereidt voor en eist 200.
func (e *env) prepareOp(capability string, params map[string]any, key string, opts ...func(*http.Request)) api.OperationWire {
	e.t.Helper()
	rec := e.do(http.MethodPost, operationsPath, map[string]any{
		"capability": capability, "params": params, "idempotency_key": key,
	}, opts...)
	if rec.Code != http.StatusOK {
		e.t.Fatalf("prepare %s gaf %d: %s", capability, rec.Code, rec.Body.String())
	}
	e.record("Operation", http.MethodPost, operationsPath, rec)
	return decodeOp(e.t, rec)
}

func (e *env) approveOp(op api.OperationWire, want int, opts ...func(*http.Request)) *httptest.ResponseRecorder {
	e.t.Helper()
	path := operationsPath + "/" + op.ID + "/approve"
	rec := e.do(http.MethodPost, path, map[string]any{"preview_revision": op.PreviewRevision}, opts...)
	if rec.Code != want {
		e.t.Fatalf("approve gaf %d, verwacht %d: %s", rec.Code, want, rec.Body.String())
	}
	if want == http.StatusOK {
		e.record("Operation", http.MethodPost, operationsPath+"/{operation_id}/approve", rec)
	} else {
		e.record("ErrorEnvelope", http.MethodPost, operationsPath+"/{operation_id}/approve", rec)
	}
	return rec
}

func (e *env) executeOp(op api.OperationWire, want int, opts ...func(*http.Request)) *httptest.ResponseRecorder {
	e.t.Helper()
	rec := e.do(http.MethodPost, operationsPath+"/"+op.ID+"/execute", nil, opts...)
	if rec.Code != want {
		e.t.Fatalf("execute gaf %d, verwacht %d: %s", rec.Code, want, rec.Body.String())
	}
	if want == http.StatusOK {
		e.record("Operation", http.MethodPost, operationsPath+"/{operation_id}/execute", rec)
	} else {
		e.record("ErrorEnvelope", http.MethodPost, operationsPath+"/{operation_id}/execute", rec)
	}
	return rec
}

func (e *env) countLibraries(title string) int {
	e.t.Helper()
	var n int
	if err := e.pool.QueryRow(context.Background(), `SELECT count(*) FROM libraries WHERE title = $1`, title).Scan(&n); err != nil {
		e.t.Fatal(err)
	}
	return n
}

func libraryParams(title string) map[string]any {
	return map[string]any{"body": map[string]any{"title": title, "kind": "movies", "root_paths": []string{"/media/" + strings.ToLower(title)}}}
}

// Het hele pad van klasse b: een agent bereidt voor, een mens keurt goed in
// Pleya Web, de agent voert uit, en een tweede aanroep voert niets uit.
func TestG1ClassBOperationRunsOnceAfterHumanApproval(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	agent := asToken(admin.Secret)

	caps := e.do(http.MethodGet, "/pleya/v1/management/capabilities", nil, agent)
	if caps.Code != http.StatusOK {
		t.Fatalf("capabilities gaf %d: %s", caps.Code, caps.Body.String())
	}
	e.record("ManagementCapabilityList", http.MethodGet, "/pleya/v1/management/capabilities", caps)
	var list api.ManagementCapabilityListWire
	_ = json.Unmarshal(caps.Body.Bytes(), &list)
	seen := map[string]api.ManagementCapabilityWire{}
	for _, c := range list.Items {
		seen[c.Capability] = c
	}
	if c, ok := seen["startScan"]; !ok || !c.Available {
		t.Errorf("startScan ontbreekt of is niet beschikbaar: %+v", c)
	}
	if c, ok := seen["restoreBackup"]; !ok || c.Available || c.UnavailableReason != "secure_context_required" {
		t.Errorf("restoreBackup zonder HTTPS-route: %+v", c)
	}
	for _, d := range []string{"createUser", "createApiToken"} {
		if _, ok := seen[d]; ok {
			t.Errorf("%s is klasse D en hoort niet in de lijst", d)
		}
	}

	op := e.prepareOp("createLibrary", libraryParams("Agentfilms"), opKey("b"), agent)
	if op.State != "awaiting_approval" || op.Class != "b" || op.Actor.Via != "api_token" {
		t.Fatalf("voorbereid: %+v", op)
	}
	if !strings.HasPrefix(op.PreviewRevision, "r1:") || len(op.ParamsHash) != 64 {
		t.Errorf("revisie of hash: %q %q", op.PreviewRevision, op.ParamsHash)
	}
	if e.countLibraries("Agentfilms") != 0 {
		t.Fatal("voorbereiden voerde al uit")
	}

	// Dezelfde sleutel met dezelfde params geeft dezelfde operation.
	again := e.do(http.MethodPost, operationsPath, map[string]any{
		"capability": "createLibrary", "params": libraryParams("Agentfilms"), "idempotency_key": "",
	}, agent)
	if again.Code != http.StatusBadRequest {
		t.Errorf("lege sleutel gaf %d", again.Code)
	}

	// Uitvoeren zonder akkoord.
	notApproved := e.executeOp(op, http.StatusConflict, agent)
	if errorCode(t, notApproved) != "operation.not_approved" {
		t.Errorf("zonder akkoord: %s", notApproved.Body.String())
	}

	options := e.do(http.MethodPost, operationsPath+"/"+op.ID+"/approve/options", nil)
	if options.Code != http.StatusOK || !strings.Contains(options.Body.String(), `"method":"button"`) {
		t.Fatalf("opties gaven %d: %s", options.Code, options.Body.String())
	}
	e.record("OperationApprovalOptions", http.MethodPost, operationsPath+"/{operation_id}/approve/options", options)
	approved := decodeOp(t, e.approveOp(op, http.StatusOK))
	if approved.State != "approved" || approved.Approval == nil || approved.Approval.Method != "button" {
		t.Fatalf("goedgekeurd: %+v", approved)
	}

	done := decodeOp(t, e.executeOp(op, http.StatusOK, agent))
	if done.State != "executed" {
		t.Fatalf("uitgevoerd: %+v", done)
	}
	if e.countLibraries("Agentfilms") != 1 {
		t.Fatal("de bibliotheek is niet precies één keer gemaakt")
	}
	repeat := decodeOp(t, e.executeOp(op, http.StatusOK, agent))
	if repeat.State != "executed" || e.countLibraries("Agentfilms") != 1 {
		t.Fatalf("tweede aanroep: %+v, %d bibliotheken", repeat, e.countLibraries("Agentfilms"))
	}

	page := e.do(http.MethodGet, operationsPath, nil, agent)
	if page.Code != http.StatusOK || !strings.Contains(page.Body.String(), op.ID) {
		t.Fatalf("lijst gaf %d: %s", page.Code, page.Body.String())
	}
	e.record("OperationPage", http.MethodGet, operationsPath, page)
	got := e.do(http.MethodGet, operationsPath+"/"+op.ID, nil, agent)
	e.record("Operation", http.MethodGet, operationsPath+"/{operation_id}", got)
	if got.Code != http.StatusOK {
		t.Fatalf("get gaf %d", got.Code)
	}
}

// Negatieve controle 2: goedkeuren met een API-token, ook dat van de beheerder
// zelf, en ook de opties vragen.
func TestG1APITokenCannotApprove(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	agent := asToken(admin.Secret)
	op := e.prepareOp("createLibrary", libraryParams("Zelfgoedgekeurd"), opKey("nc2"), agent)

	rec := e.approveOp(op, http.StatusForbidden, agent)
	if errorCode(t, rec) != "operation.approval_channel_forbidden" {
		t.Errorf("approve met token: %s", rec.Body.String())
	}
	opts := e.do(http.MethodPost, operationsPath+"/"+op.ID+"/approve/options", nil, agent)
	if opts.Code != http.StatusForbidden || errorCode(t, opts) != "operation.approval_channel_forbidden" {
		t.Errorf("opties met token: %d %s", opts.Code, opts.Body.String())
	}
	e.record("ErrorEnvelope", http.MethodPost, operationsPath+"/{operation_id}/approve/options", opts)
	e.executeOp(op, http.StatusConflict, agent)
	if e.countLibraries("Zelfgoedgekeurd") != 0 {
		t.Fatal("een token keurde zichzelf goed")
	}
}

// Negatieve controle 5: andere params of preview_revision na de preview.
func TestG1ChangedParamsOrRevisionAreRefused(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	agent := asToken(admin.Secret)

	// Dezelfde sleutel met andere params.
	key := opKey("nc5")
	e.prepareOp("createLibrary", libraryParams("Eerste"), key, agent)
	other := e.do(http.MethodPost, operationsPath, map[string]any{
		"capability": "createLibrary", "params": libraryParams("Andere"), "idempotency_key": key,
	}, agent)
	if other.Code != http.StatusConflict || errorCode(t, other) != "operation.revision_mismatch" {
		t.Errorf("sleutel met andere params: %d %s", other.Code, other.Body.String())
	}
	e.record("ErrorEnvelope", http.MethodPost, operationsPath, other)

	// Een akkoord op een andere revisie dan de preview.
	op := e.prepareOp("createLibrary", libraryParams("Revisie"), opKey("nc5b"), agent)
	wrong := e.do(http.MethodPost, operationsPath+"/"+op.ID+"/approve", map[string]any{"preview_revision": "r1:" + strings.Repeat("0", 64)})
	if wrong.Code != http.StatusConflict || errorCode(t, wrong) != "operation.revision_mismatch" {
		t.Errorf("andere revisie: %d %s", wrong.Code, wrong.Body.String())
	}

	// De resource verandert tussen preview en akkoord.
	lib := e.libs[0].ID.String()
	scan := e.prepareOp("refreshLibraryMetadata", map[string]any{"path": map[string]any{"library_id": lib}}, opKey("nc5c"), agent)
	if _, err := e.pool.Exec(context.Background(), `UPDATE libraries SET title = 'Hernoemd', updated_at = now() WHERE id = $1`, e.libs[0].ID); err != nil {
		t.Fatal(err)
	}
	changed := e.approveOp(scan, http.StatusConflict)
	if errorCode(t, changed) != "operation.revision_mismatch" {
		t.Errorf("veranderde resource bij akkoord: %s", changed.Body.String())
	}

	// De resource verandert tussen akkoord en uitvoeren.
	scan2 := e.prepareOp("refreshLibraryMetadata", map[string]any{"path": map[string]any{"library_id": lib}}, opKey("nc5d"), agent)
	e.approveOp(scan2, http.StatusOK)
	if _, err := e.pool.Exec(context.Background(), `UPDATE libraries SET title = 'Nog eens', updated_at = now() WHERE id = $1`, e.libs[0].ID); err != nil {
		t.Fatal(err)
	}
	late := e.executeOp(scan2, http.StatusConflict, agent)
	if errorCode(t, late) != "operation.revision_mismatch" {
		t.Errorf("veranderde resource bij uitvoeren: %s", late.Body.String())
	}

	// expected_revision die niet klopt.
	stale := e.do(http.MethodPost, operationsPath, map[string]any{
		"capability": "createLibrary", "params": libraryParams("Verwacht"), "idempotency_key": opKey("nc5e"),
		"expected_revision": "r1:oud",
	}, agent)
	if stale.Code != http.StatusConflict || errorCode(t, stale) != "operation.revision_mismatch" {
		t.Errorf("expected_revision: %d %s", stale.Code, stale.Body.String())
	}
}

// Negatieve controle 6 (deel operations): een verlopen preview.
func TestG1ExpiredOperationIsRefused(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	agent := asToken(admin.Secret)
	op := e.prepareOp("createLibrary", libraryParams("Verlopen"), opKey("nc6"), agent)
	op2 := e.prepareOp("createLibrary", libraryParams("Verlopen2"), opKey("nc6b"), agent)
	e.approveOp(op2, http.StatusOK)

	later := time.Now().Add(16 * time.Minute)
	e.server.SetClock(func() time.Time { return later })

	rec := e.approveOp(op, http.StatusConflict)
	if errorCode(t, rec) != "operation.expired" {
		t.Errorf("verlopen akkoord: %s", rec.Body.String())
	}
	late := e.executeOp(op2, http.StatusConflict, agent)
	if errorCode(t, late) != "operation.expired" {
		t.Errorf("verlopen uitvoeren: %s", late.Body.String())
	}
	if e.countLibraries("Verlopen2") != 0 {
		t.Fatal("een verlopen operation voerde uit")
	}
}

// Negatieve controle 7: recht ingetrokken tussen voorbereiden en uitvoeren.
func TestG1RevokedPermissionStopsExecution(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.createUser("admin", "beheerder")
	session := e.loginAs("beheerder", "een-lang-genoeg-wachtwoord", http.StatusOK)
	tok := e.createToken(map[string]any{"name": "Agent van beheerder", "scope": "admin"}, http.StatusCreated, asUser(session))
	agent := asToken(tok.Secret)

	op := e.prepareOp("createLibrary", libraryParams("Ingetrokken"), opKey("nc7"), agent)
	e.approveOp(op, http.StatusOK)

	var uid string
	if err := e.pool.QueryRow(context.Background(), `SELECT id::text FROM users WHERE username = 'beheerder'`).Scan(&uid); err != nil {
		t.Fatal(err)
	}
	if rec := e.do(http.MethodPatch, "/pleya/v1/users/"+uid, map[string]any{"role": "member"}); rec.Code != http.StatusOK {
		t.Fatalf("degraderen: %d %s", rec.Code, rec.Body.String())
	}
	rec := e.executeOp(op, http.StatusForbidden, agent)
	if errorCode(t, rec) != "operation.permission_revoked" {
		t.Errorf("na degradatie: %s", rec.Body.String())
	}
	if e.countLibraries("Ingetrokken") != 0 {
		t.Fatal("uitgevoerd na ingetrokken recht")
	}
	var state string
	if err := e.pool.QueryRow(context.Background(), `SELECT state FROM management_operations WHERE id = $1`, op.ID).Scan(&state); err != nil || state != "refused" {
		t.Errorf("status na weigering: %q %v", state, err)
	}

	// Ook een ingetrokken token stopt de uitvoering, zelfs wanneer een mens
	// (de owner, die goedkeurde) op uitvoeren drukt.
	owner := e.createToken(map[string]any{"name": "Agent van owner", "scope": "admin"}, http.StatusCreated)
	op2 := e.prepareOp("createLibrary", libraryParams("Tokenweg"), opKey("nc7b"), asToken(owner.Secret))
	e.approveOp(op2, http.StatusOK)
	if rec := e.do(http.MethodDelete, "/pleya/v1/sessions/"+owner.Token.ID, nil); rec.Code != http.StatusNoContent {
		t.Fatalf("token intrekken: %d", rec.Code)
	}
	rec = e.executeOp(op2, http.StatusForbidden)
	if errorCode(t, rec) != "operation.permission_revoked" {
		t.Errorf("na intrekken token: %s", rec.Body.String())
	}
	if e.countLibraries("Tokenweg") != 0 {
		t.Fatal("uitgevoerd met een ingetrokken token")
	}
}

// Negatieve controle 8: dubbel uitvoeren, ook gelijktijdig. Eén uitvoering; de
// tweede aanroep geeft de uitkomst van de eerste.
func TestG1ConcurrentExecuteRunsOnce(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	agent := asToken(admin.Secret)

	for round := 0; round < 5; round++ {
		title := fmt.Sprintf("Gelijktijdig%d", round)
		op := e.prepareOp("createLibrary", libraryParams(title), opKey("nc8"), agent)
		e.approveOp(op, http.StatusOK)

		var wg sync.WaitGroup
		results := make(chan api.OperationWire, 4)
		start := make(chan struct{})
		for i := 0; i < 4; i++ {
			wg.Add(1)
			go func(i int) {
				defer wg.Done()
				<-start
				opt := agent
				if i%2 == 1 {
					opt = func(*http.Request) {} // de goedkeurder, met zijn sessie
				}
				rec := e.do(http.MethodPost, operationsPath+"/"+op.ID+"/execute", nil, opt)
				if rec.Code != http.StatusOK {
					t.Errorf("gelijktijdig execute gaf %d: %s", rec.Code, rec.Body.String())
					return
				}
				var out api.OperationWire
				_ = json.Unmarshal(rec.Body.Bytes(), &out)
				results <- out
			}(i)
		}
		close(start)
		wg.Wait()
		close(results)
		for out := range results {
			if out.State != "executed" {
				t.Errorf("ronde %d: een aanroep zag %q in plaats van de uitkomst: %s", round, out.State, out.Outcome)
			}
		}
		if n := e.countLibraries(title); n != 1 {
			t.Fatalf("ronde %d: %d bibliotheken, verwacht 1", round, n)
		}
	}
}

// Negatieve controle 9: crash tijdens het uitvoeren. De status wordt unknown,
// nooit executed, en geen latere aanroep voert opnieuw uit.
func TestG1InterruptedExecutionBecomesUnknown(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	agent := asToken(admin.Secret)
	op := e.prepareOp("createLibrary", libraryParams("Onderbroken"), opKey("nc9"), agent)
	e.approveOp(op, http.StatusOK)

	// Het proces stopt net nadat het akkoord verbruikt is: de rij staat op
	// executing en er is niets uitgevoerd.
	store := mgmtops.NewStore(e.pool)
	opID, _ := id.Parse(op.ID)
	if _, began, err := store.BeginExecute(context.Background(), opID, time.Now().UTC(), nil); err != nil || !began {
		t.Fatalf("beginnen: %v %v", began, err)
	}
	// De herstart.
	n, err := store.RecoverInterrupted(context.Background(), time.Now().UTC())
	if err != nil || n != 1 {
		t.Fatalf("herstel: %d %v", n, err)
	}
	got := decodeOp(t, e.executeOp(op, http.StatusOK, agent))
	if got.State != "unknown" {
		t.Fatalf("na herstart: %q, verwacht unknown", got.State)
	}
	if e.countLibraries("Onderbroken") != 0 {
		t.Fatal("een onderbroken operation voerde alsnog uit")
	}
}

// Negatieve controle 13: een wachtwoord of token in een antwoord aan de agent.
// params met een geheim worden geweigerd en niet bewaard, en geen antwoord van
// de operations-laag draagt een geheim of het antwoordlichaam van de route.
func TestG1NoSecretReachesTheAgent(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	agent := asToken(admin.Secret)
	member := e.createUser("member", "lid")

	for _, params := range []map[string]any{
		{"path": map[string]any{"id": member.String()}, "body": map[string]any{"password": "een-ander-lang-wachtwoord"}},
		{"path": map[string]any{"id": member.String()}, "body": map[string]any{"role": "admin", "nested": map[string]any{"token": "x"}}},
	} {
		rec := e.do(http.MethodPost, operationsPath, map[string]any{
			"capability": "updateUser", "params": params, "idempotency_key": opKey("nc13"),
		}, agent)
		if rec.Code != http.StatusForbidden || errorCode(t, rec) != "auth.scope_insufficient" {
			t.Errorf("geheim in params: %d %s", rec.Code, rec.Body.String())
		}
		e.record("ErrorEnvelope", http.MethodPost, operationsPath, rec)
	}
	var stored int
	if err := e.pool.QueryRow(context.Background(), `SELECT count(*) FROM management_operations WHERE params::text ILIKE '%password%' OR params::text ILIKE '%token%'`).Scan(&stored); err != nil {
		t.Fatal(err)
	}
	if stored != 0 {
		t.Fatalf("%d operations bewaarden een geheim", stored)
	}

	// createLibrary antwoordt met de hele bibliotheek; de uitkomst draagt die niet.
	op := e.prepareOp("createLibrary", libraryParams("Geheimloos"), opKey("nc13b"), agent)
	e.approveOp(op, http.StatusOK)
	done := e.executeOp(op, http.StatusOK, agent)
	for name, secret := range map[string]string{"tokengeheim": admin.Secret, "accesstoken": e.access, "refreshtoken": e.refresh} {
		for _, body := range []string{done.Body.String(), e.do(http.MethodGet, operationsPath, nil, agent).Body.String()} {
			if strings.Contains(body, secret) {
				t.Errorf("het %s staat in een antwoord aan de agent", name)
			}
		}
	}
	// De uitkomst draagt nooit het antwoordlichaam van de route. De titel
	// staat sinds preview.changes (review B I2) wel in de preview, als wat de
	// agent zelf aanleverde; in outcome hoort hij niet.
	if outcome := decodeOp(t, done).Outcome; strings.Contains(string(outcome), "Geheimloos") {
		t.Errorf("de uitkomst draagt het antwoordlichaam van de route: %s", outcome)
	}
}

// Klasse a: de voorbereider keurt zelf goed in Pleya Web; een ander mens niet.
func TestG1ClassAApprovedByThePreparerOnly(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Agent", "scope": "admin"}, http.StatusCreated)
	agent := asToken(admin.Secret)
	op := e.prepareOp("createCollection", map[string]any{"body": map[string]any{"title": "Agentlijst"}}, opKey("a"), agent)
	if op.Class != "a" {
		t.Fatalf("privécollectie is klasse %q", op.Class)
	}
	otherAdmin := e.createUser("admin", "andere-beheerder")
	rec := e.approveOp(op, http.StatusNotFound, asUser(e.tokenFor(otherAdmin)))
	if errorCode(t, rec) != "operation.not_found" {
		t.Errorf("andere mens keurde klasse a goed: %s", rec.Body.String())
	}
	e.approveOp(op, http.StatusOK)
	done := decodeOp(t, e.executeOp(op, http.StatusOK, agent))
	if done.State != "executed" {
		t.Fatalf("klasse a: %+v", done)
	}

	// Gedeeld maken is klasse b.
	shared := e.prepareOp("createCollection", map[string]any{"body": map[string]any{"title": "Gedeeld", "visibility": "everyone"}}, opKey("ab"), agent)
	if shared.Class != "b" {
		t.Errorf("gedeelde collectie is klasse %q", shared.Class)
	}
}

// Een capability die de aanvrager niet mag voorbereiden bestaat voor hem niet;
// een leestoken bereidt niets voor; klasse c zonder HTTPS-route niet.
func TestG1PrepareRefusals(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	read := e.createToken(map[string]any{"name": "Lezer", "scope": "read"}, http.StatusCreated)
	admin := e.createToken(map[string]any{"name": "Agent", "scope": "admin"}, http.StatusCreated)
	member := e.createUser("member", "lid")
	memberSession := e.tokenFor(member)

	cases := []struct {
		name, capability string
		params           map[string]any
		opt              func(*http.Request)
		status           int
		code             string
	}{
		{"onbekend", "createUser", map[string]any{"body": map[string]any{"username": "x"}}, asToken(admin.Secret), 404, "operation.not_found"},
		{"leestoken", "startScan", map[string]any{"path": map[string]any{"library_id": e.libs[0].ID.String()}}, asToken(read.Secret), 404, "operation.not_found"},
		{"lid op b", "startScan", map[string]any{"path": map[string]any{"library_id": e.libs[0].ID.String()}}, asUser(memberSession), 404, "operation.not_found"},
		{"klasse c zonder https", "rotateSigningKey", map[string]any{"body": map[string]any{"confirm": "rotate"}}, asToken(admin.Secret), 409, "operation.secure_context_required"},
		{"rolwijziging door token", "updateUser", map[string]any{"path": map[string]any{"id": member.String()}, "body": map[string]any{"role": "admin"}}, asToken(admin.Secret), 409, "operation.secure_context_required"},
		{"verkeerd pad", "startScan", map[string]any{"path": map[string]any{"library_id": "../x"}}, asToken(admin.Secret), 400, "session.invalid"},
	}
	for _, c := range cases {
		rec := e.do(http.MethodPost, operationsPath, map[string]any{
			"capability": c.capability, "params": c.params, "idempotency_key": opKey("refuse"),
		}, c.opt)
		if rec.Code != c.status || errorCode(t, rec) != c.code {
			t.Errorf("%s: %d %s, verwacht %d %s", c.name, rec.Code, rec.Body.String(), c.status, c.code)
		}
		e.record("ErrorEnvelope", http.MethodPost, operationsPath, rec)
	}

	// Een mens die via REST een rol laat voorbereiden krijgt klasse b
	// (keuze 1, antwoord c).
	human := e.prepareOp("updateUser", map[string]any{"path": map[string]any{"id": member.String()}, "body": map[string]any{"role": "admin"}}, opKey("human"))
	if human.Class != "b" || human.Actor.Via != "session" {
		t.Errorf("rolwijziging door een mens: %+v", human)
	}
}

// Annuleren vóór uitvoeren, en na uitvoeren already_finished.
func TestG1CancelBeforeExecuteOnly(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Agent", "scope": "admin"}, http.StatusCreated)
	agent := asToken(admin.Secret)
	op := e.prepareOp("createLibrary", libraryParams("Geannuleerd"), opKey("cancel"), agent)
	rec := e.do(http.MethodPost, operationsPath+"/"+op.ID+"/cancel", nil, agent)
	if rec.Code != http.StatusOK || decodeOp(t, rec).State != "cancelled" {
		t.Fatalf("annuleren: %d %s", rec.Code, rec.Body.String())
	}
	e.record("Operation", http.MethodPost, operationsPath+"/{operation_id}/cancel", rec)
	e.approveOp(op, http.StatusConflict)
	e.executeOp(op, http.StatusConflict, agent)

	done := e.prepareOp("createLibrary", libraryParams("Klaar"), opKey("cancel2"), agent)
	e.approveOp(done, http.StatusOK)
	e.executeOp(done, http.StatusOK, agent)
	late := e.do(http.MethodPost, operationsPath+"/"+done.ID+"/cancel", nil, agent)
	if late.Code != http.StatusConflict || errorCode(t, late) != "operation.already_finished" {
		t.Errorf("annuleren na uitvoeren: %d %s", late.Code, late.Body.String())
	}
	e.record("ErrorEnvelope", http.MethodPost, operationsPath+"/{operation_id}/cancel", late)

	// Een ander lid ziet de operation niet.
	member := e.createUser("member", "lid")
	if rec := e.do(http.MethodGet, operationsPath+"/"+op.ID, nil, asUser(e.tokenFor(member))); rec.Code != http.StatusNotFound {
		t.Errorf("een lid zag andermans operation: %d", rec.Code)
	} else {
		e.record("ErrorEnvelope", http.MethodGet, operationsPath+"/{operation_id}", rec)
	}
}

// De vlag in /info.
func TestG1InfoAnnouncesManagementOperations(t *testing.T) {
	e := newEnv(t)
	rec := e.do(http.MethodGet, "/pleya/v1/info", nil, withoutAuth)
	if !strings.Contains(rec.Body.String(), `"management_operations":true`) {
		t.Errorf("info noemt management_operations niet: %s", rec.Body.String())
	}
}
