package api_test

import (
	"encoding/json"
	"net/http"
	"runtime"
	"strings"
	"testing"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/id"
)

// Fixronde 4 G1 (herreview 3, S1, S2 en m1).

// sessionByDevice zoekt in de eigen sessielijst het id van het toestel.
func (e *env) sessionByDevice(t *testing.T, access, device string) string {
	t.Helper()
	list := e.do(http.MethodGet, "/pleya/v1/sessions", nil, asUser(access))
	var sessions struct {
		Items []struct {
			ID         string `json:"id"`
			DeviceName string `json:"device_name"`
		} `json:"items"`
	}
	_ = json.Unmarshal(list.Body.Bytes(), &sessions)
	for _, s := range sessions.Items {
		if s.DeviceName == device {
			return s.ID
		}
	}
	t.Fatalf("sessie %q niet gevonden: %s", device, list.Body.String())
	return ""
}

// loginDevice logt in met een toestelnaam en geeft het accesstoken.
func (e *env) loginDevice(t *testing.T, username, device string) string {
	t.Helper()
	rec := e.do(http.MethodPost, "/pleya/v1/auth/login", map[string]string{
		"username": username, "password": "een-lang-genoeg-wachtwoord", "device_name": device,
	}, withoutAuth)
	if rec.Code != http.StatusOK {
		t.Fatalf("login %s: %d %s", username, rec.Code, rec.Body.String())
	}
	var pair struct {
		AccessToken string `json:"access_token"`
	}
	_ = json.Unmarshal(rec.Body.Bytes(), &pair)
	return pair.AccessToken
}

// S1: prepare op een sessie van een ander geeft dezelfde 404 als
// DELETE /sessions/{id}, of die sessie nu actief, ingetrokken of onbekend is.
// De toestelnaam komt nergens terug, en er wordt niets opgeslagen.
func TestG1SessionOfAnotherGivesTheRouteError(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.createUser("member", "lid")
	e.createUser("member", "anna")
	member := e.loginAs("lid", "een-lang-genoeg-wachtwoord", http.StatusOK)
	const activeDevice, revokedDevice = "ANNA-ACTIEF-TOESTEL", "ANNA-INGETROKKEN-TOESTEL"
	anna := e.loginDevice(t, "anna", activeDevice)
	e.loginDevice(t, "anna", revokedDevice)
	activeID := e.sessionByDevice(t, anna, activeDevice)
	revokedID := e.sessionByDevice(t, anna, revokedDevice)
	if rec := e.do(http.MethodDelete, "/pleya/v1/sessions/"+revokedID, nil, asUser(anna)); rec.Code != http.StatusNoContent {
		t.Fatalf("anna trekt in: %d %s", rec.Code, rec.Body.String())
	}
	cases := map[string]string{"actief": activeID, "ingetrokken": revokedID, "onbekend": id.New().String()}
	for name, sid := range cases {
		route := e.do(http.MethodDelete, "/pleya/v1/sessions/"+sid, nil, asUser(member))
		prep := e.do(http.MethodPost, operationsPath, map[string]any{
			"capability": "revokeSession", "idempotency_key": opKey("f4s1"),
			"params": map[string]any{"path": map[string]any{"id": sid}},
		}, asUser(member))
		if prep.Code != http.StatusNotFound || route.Code != http.StatusNotFound || errorCode(t, prep) != errorCode(t, route) {
			t.Errorf("%s: prepare %d %s, route %d %s", name, prep.Code, prep.Body.String(), route.Code, route.Body.String())
		}
		if errorCode(t, prep) != "auth.session_not_found" {
			t.Errorf("%s: code %s", name, errorCode(t, prep))
		}
		for _, device := range []string{activeDevice, revokedDevice} {
			if strings.Contains(prep.Body.String(), device) {
				t.Errorf("%s: lid leest de toestelnaam %s", name, device)
			}
		}
		e.record("ErrorEnvelope", http.MethodPost, operationsPath, prep)
	}
	var stored int
	if err := e.pool.QueryRow(t.Context(), `SELECT count(*) FROM management_operations WHERE capability = 'revokeSession'`).Scan(&stored); err != nil || stored != 0 {
		t.Fatalf("opgeslagen operations: %d %v", stored, err)
	}
	// De klassering kent ook een ingetrokken sessie: voor een beheertoken is
	// die van een ander c, nooit a2, dus de gate vraagt een akkoord.
	adminToken := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	if gate := e.do(http.MethodDelete, "/pleya/v1/sessions/"+revokedID, nil, asToken(adminToken.Secret)); errorCode(t, gate) != "operation.approval_required" {
		t.Errorf("gate op ingetrokken sessie van een ander: %d %s", gate.Code, gate.Body.String())
	}
	// Ook de eigen ingetrokken sessie geeft de 404 van de route.
	if own := e.do(http.MethodPost, operationsPath, map[string]any{
		"capability": "revokeSession", "idempotency_key": opKey("f4s1own"),
		"params": map[string]any{"path": map[string]any{"id": revokedID}},
	}, asUser(anna)); own.Code != http.StatusNotFound || errorCode(t, own) != "auth.session_not_found" {
		t.Errorf("eigen ingetrokken sessie: %d %s", own.Code, own.Body.String())
	}
}

// S1: de eigen sessie blijft a2 met haar toestelnaam, ook nadat ze ingetrokken
// is; een ander lid leest de operation niet.
func TestG1OwnSessionStaysOwnAfterRevocation(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.createUser("member", "anna")
	e.createUser("member", "lid")
	const device = "ANNA-TWEEDE-TOESTEL"
	anna := e.loginDevice(t, "anna", "ANNA-HOOFDTOESTEL")
	e.loginDevice(t, "anna", device)
	sid := e.sessionByDevice(t, anna, device)
	op := e.prepareOp("revokeSession", map[string]any{"path": map[string]any{"id": sid}}, opKey("f4own"), asUser(anna))
	if op.Class != "a2" || !strings.Contains(string(op.Preview), device) {
		t.Fatalf("eigen sessie: klasse %s, preview %s", op.Class, op.Preview)
	}
	if rec := e.do(http.MethodDelete, "/pleya/v1/sessions/"+sid, nil, asUser(anna)); rec.Code != http.StatusNoContent {
		t.Fatalf("intrekken: %d", rec.Code)
	}
	body, _ := e.readOp(t, "anna", op.ID, asUser(anna))
	if !strings.Contains(body, device) {
		t.Errorf("anna ziet haar eigen ingetrokken sessie niet meer: %s", body)
	}
	member := e.loginAs("lid", "een-lang-genoeg-wachtwoord", http.StatusOK)
	if rec := e.do(http.MethodGet, operationsPath+"/"+op.ID, nil, asUser(member)); rec.Code == http.StatusOK && strings.Contains(rec.Body.String(), device) {
		t.Errorf("lid leest de toestelnaam: %s", rec.Body.String())
	}
}

// S2: een getal dat jsonb uitgeschreven veel langer maakt, weigert prepare met
// 400 session.invalid, vóór de database en voor elk credential. Een gewoon
// getal als 2^53+1 werkt nog.
func TestG1LongNumbersInParamsAreRefused(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	e.createUser("member", "lid")
	member := e.loginAs("lid", "een-lang-genoeg-wachtwoord", http.StatusOK)
	read := e.createToken(map[string]any{"name": "Leesagent", "scope": "read"}, http.StatusCreated, asUser(member))
	pl := fix3ID(t, e.do(http.MethodPost, "/pleya/v1/playlists", map[string]any{"title": "Getallen"}).Body.Bytes())
	prepare := func(raw string, as func(*http.Request)) (int, string, string) {
		body := `{"capability":"replacePlaylistItems","idempotency_key":"` + opKey("f4s2") + `","params":{"path":{"playlist_id":"` +
			pl + `"},"body":{"item_ids":[],"base_revision":` + raw + `}}}`
		rec := e.do(http.MethodPost, operationsPath, map[string]any{}, as, rawBody(body))
		code := ""
		if rec.Code >= 400 {
			code = errorCode(t, rec)
		}
		return rec.Code, code, rec.Body.String()
	}
	long := "0." + strings.Repeat("0", 60) + "1"
	for _, raw := range []string{"1e131000", "-1e131000", "1E400", "1e-41", long, strings.Repeat("9", 41), "1e99999999999999999999"} {
		for name, as := range map[string]func(*http.Request){"admintoken": asToken(admin.Secret), "leestoken": asToken(read.Secret)} {
			if status, code, body := prepare(raw, as); status != http.StatusBadRequest || code != "session.invalid" {
				t.Errorf("%s via %s: %d %s", raw, name, status, body)
			}
		}
	}
	for _, raw := range []string{"9007199254740993", "1e3", "1e36", strings.Repeat("9", 40)} {
		if status, _, body := prepare(raw, asToken(admin.Secret)); status != http.StatusOK {
			t.Errorf("%s: %d %s", raw, status, body)
		}
	}
	// De rechtencontrole gaat vóór de normalisatie: een leestoken krijgt voor
	// params die jsonb weigert (een NUL) de 404 van mayPrepare, geen 400.
	nul := `{"capability":"createCollection","idempotency_key":"` + opKey("f4nul") + `","params":{"body":{"title":"x\u0000"}}}`
	if rec := e.do(http.MethodPost, operationsPath, map[string]any{}, asToken(read.Secret), rawBody(nul)); rec.Code != http.StatusNotFound {
		t.Errorf("leestoken met NUL: %d %s", rec.Code, rec.Body.String())
	}
	// De aanval uit herreview 3: 850 keer 1e131000 met een leestoken en met een
	// sessie van een lid. Beide 400, snel en zonder honderden MB.
	n := 850
	amp := `{"capability":"createCollection","idempotency_key":"` + opKey("f4amp") + `","params":{"body":{"title":"x","items":[` +
		strings.TrimSuffix(strings.Repeat("1e131000,", n), ",") + `]}}}`
	for name, as := range map[string]func(*http.Request){"leestoken": asToken(read.Secret), "lid": asUser(member)} {
		var before, after runtime.MemStats
		runtime.GC()
		runtime.ReadMemStats(&before)
		start := time.Now()
		rec := e.do(http.MethodPost, operationsPath, map[string]any{}, as, rawBody(amp))
		runtime.ReadMemStats(&after)
		took, alloc := time.Since(start), (after.TotalAlloc-before.TotalAlloc)>>20
		if rec.Code != http.StatusBadRequest || errorCode(t, rec) != "session.invalid" || alloc > 20 || took > 2*time.Second {
			t.Errorf("%s: %d in %s, +%d MB: %.200s", name, rec.Code, took, alloc, rec.Body.String())
		}
	}
}

// S2 via /mcp: een prepare-tool gaat langs dezelfde handler en dus dezelfde
// grens, ook met de ruimere body van 264 KiB.
func TestG1LongNumbersViaMCPAreRefused(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.enableMCP()
	admin := e.createToken(map[string]any{"name": "MCP-beheeragent", "scope": "admin"}, http.StatusCreated)
	headers := []func(*http.Request){
		withHeader("Accept", "application/json, text/event-stream"), withHeader("MCP-Protocol-Version", "2025-06-18"),
		asToken(admin.Secret),
	}
	call := func(number string) string {
		body := `{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"createLibrary","arguments":{` +
			`"idempotency_key":"` + opKey("f4mcp") + `","body":{"title":"Mcpgetal","kind":"movies","root_paths":["/media/x"],` +
			`"scan_interval_seconds":` + number + `}}}}`
		start := time.Now()
		rec := e.do(http.MethodPost, "/mcp", map[string]any{}, append(headers, rawBody(body))...)
		if took := time.Since(start); took > 3*time.Second {
			t.Errorf("%s via MCP duurde %s", number, took)
		}
		return rec.Body.String()
	}
	// Een float64 die de MCP-laag als 1e+300 doorgeeft: de grens van prepare.
	if out := call("1e300"); !strings.Contains(out, "session.invalid") || !strings.Contains(out, `"isError":true`) {
		t.Errorf("1e300 via MCP: %.400s", out)
	}
	// Boven float64 weigert de MCP-laag zelf, en goedkoop.
	if out := call("1e131000"); !strings.Contains(out, `"isError":true`) {
		t.Errorf("1e131000 via MCP: %.400s", out)
	}
	var stored int
	if err := e.pool.QueryRow(t.Context(), `SELECT count(*) FROM management_operations`).Scan(&stored); err != nil || stored != 0 {
		t.Fatalf("opgeslagen operations: %d %v", stored, err)
	}
}

// m1: na deleteCollection ziet de voorbereider zijn eigen opgeslagen preview
// nog, met dezelfde soort credential. Een ander lid en een beheerder zien
// neutraal.
func TestG1PreparerKeepsHisPreviewAfterDelete(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.createUser("member", "lid")
	e.createUser("member", "ander")
	member := e.loginAs("lid", "een-lang-genoeg-wachtwoord", http.StatusOK)
	other := e.loginAs("ander", "een-lang-genoeg-wachtwoord", http.StatusOK)
	const title = "LID-PRIVE-LIJST"
	rec := e.do(http.MethodPost, "/pleya/v1/collections", map[string]any{"title": title}, asUser(member))
	colID := fix3ID(t, rec.Body.Bytes())
	op := e.prepareOp("deleteCollection", map[string]any{"path": map[string]any{"collection_id": colID}}, opKey("f4m1"), asUser(member))
	e.approveOp(op, http.StatusOK, asUser(member))
	ex := e.do(http.MethodPost, operationsPath+"/"+op.ID+"/execute", map[string]any{}, asUser(member))
	if ex.Code != http.StatusOK || !strings.Contains(ex.Body.String(), `"executed"`) {
		t.Fatalf("execute: %d %s", ex.Code, ex.Body.String())
	}
	if strings.Contains(ex.Body.String(), `"redacted":true`) || !strings.Contains(ex.Body.String(), title) {
		t.Errorf("voorbereider ziet zijn eigen uitgevoerde operation niet: %s", ex.Body.String())
	}
	body, _ := e.readOp(t, "lid", op.ID, asUser(member))
	if !strings.Contains(body, title) {
		t.Errorf("getOperation na uitvoeren: %s", body)
	}
	// Een API-token van hetzelfde lid is een andere soort credential.
	tok := e.createToken(map[string]any{"name": "Leesagent", "scope": "read"}, http.StatusCreated, asUser(member))
	tokenBody, viaToken := e.readOp(t, "token van lid", op.ID, asToken(tok.Secret))
	wantNeutral(t, "token van lid", tokenBody, viaToken, title)
	if rec := e.do(http.MethodGet, operationsPath+"/"+op.ID, nil, asUser(other)); strings.Contains(rec.Body.String(), title) {
		t.Errorf("ander lid leest de titel: %s", rec.Body.String())
	}
	adminBody, adminOp := e.readOp(t, "beheerder", op.ID, func(*http.Request) {})
	wantNeutral(t, "beheerder", adminBody, adminOp, title)
}
