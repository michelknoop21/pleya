package api_test

import (
	"context"
	"encoding/json"
	"net/http"
	"strings"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/api"
)

// G1 hoofdstuk 10: B- en C-tools lopen via operations. Een voorbereidtool
// maakt een operation met preview, een mens keurt goed in Pleya Web, en de
// agent voert uit met executeOperation.

// mcpText geeft de tekst van een toolresultaat.
func mcpText(t *testing.T, result map[string]any) string {
	t.Helper()
	content, _ := result["content"].([]any)
	var out strings.Builder
	for _, part := range content {
		if m, ok := part.(map[string]any); ok {
			text, _ := m["text"].(string)
			out.WriteString(text)
		}
	}
	return out.String()
}

func mcpOperation(t *testing.T, result map[string]any) api.OperationWire {
	t.Helper()
	if result["isError"] == true {
		t.Fatalf("tool gaf een fout: %+v", result)
	}
	var op api.OperationWire
	if err := json.Unmarshal([]byte(mcpText(t, result)), &op); err != nil || op.ID == "" {
		t.Fatalf("geen operation: %v: %s", err, mcpText(t, result))
	}
	return op
}

func mcpToolNames(t *testing.T, e *env, token string) map[string]bool {
	t.Helper()
	rec := e.do("POST", "/mcp", map[string]any{"jsonrpc": "2.0", "id": 1, "method": "tools/list"}, asToken(token), withHeader("Accept", "application/json, text/event-stream"))
	if rec.Code != http.StatusOK {
		t.Fatalf("list HTTP%d: %s", rec.Code, rec.Body)
	}
	var result struct {
		Result struct {
			Tools []struct{ Name string }
		}
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &result); err != nil {
		t.Fatal(err)
	}
	names := map[string]bool{}
	for _, tool := range result.Result.Tools {
		names[tool.Name] = true
	}
	return names
}

// Het hele MCP-pad van klasse b, en de grens: de voorbereidtool voert niets
// uit, goedkeuren kan niet via /mcp, uitvoeren pas na het menselijke akkoord.
func TestG1MCPPreparesAndExecutesOnlyAfterHumanApproval(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.enableMCP()
	admin := e.createToken(map[string]any{"name": "MCP-beheeragent", "scope": "admin"}, http.StatusCreated)
	agent := asToken(admin.Secret)

	args := libraryParams("Mcpfilms")
	args["idempotency_key"] = opKey("mcp")
	op := mcpOperation(t, e.mcpCall("createLibrary", args, agent))
	if op.State != "awaiting_approval" || op.Class != "b" || op.Actor.Via != "mcp" || op.Capability != "createLibrary" {
		t.Fatalf("voorbereid via MCP: %+v", op)
	}
	if e.countLibraries("Mcpfilms") != 0 {
		t.Fatal("de voorbereidtool voerde al uit")
	}
	// Dezelfde sleutel geeft dezelfde operation.
	if again := mcpOperation(t, e.mcpCall("createLibrary", args, agent)); again.ID != op.ID {
		t.Fatalf("idempotency via MCP: %s != %s", again.ID, op.ID)
	}
	// Zonder idempotency_key weigert het invoerschema.
	if result := e.mcpCall("createLibrary", libraryParams("Mcpfilms"), agent); result["isError"] != true {
		t.Fatal("voorbereidtool zonder idempotency_key")
	}

	// Negatieve controle 2 via MCP: er is geen goedkeurtool, en uitvoeren
	// zonder akkoord voert niets uit.
	for _, name := range []string{"approveOperation", "startOperationApproval", "prepareOperation"} {
		result := e.mcpCall(name, map[string]any{"path": map[string]any{"operation_id": op.ID}}, agent)
		if result["isError"] != true {
			t.Fatalf("%s via MCP: %+v", name, result)
		}
	}
	notApproved := e.mcpCall("executeOperation", map[string]any{"path": map[string]any{"operation_id": op.ID}}, agent)
	if notApproved["isError"] != true || !strings.Contains(mcpText(t, notApproved), "operation.not_approved") || e.countLibraries("Mcpfilms") != 0 {
		t.Fatalf("uitvoeren zonder akkoord: %+v", notApproved)
	}

	// Een mens keurt goed in Pleya Web; daarna voert de agent precies één keer uit.
	e.approveOp(op, http.StatusOK)
	done := mcpOperation(t, e.mcpCall("executeOperation", map[string]any{"path": map[string]any{"operation_id": op.ID}}, agent))
	if done.State != "executed" || e.countLibraries("Mcpfilms") != 1 {
		t.Fatalf("uitgevoerd via MCP: %+v, %d", done, e.countLibraries("Mcpfilms"))
	}
	repeat := mcpOperation(t, e.mcpCall("executeOperation", map[string]any{"path": map[string]any{"operation_id": op.ID}}, agent))
	if repeat.State != "executed" || e.countLibraries("Mcpfilms") != 1 {
		t.Fatalf("tweede uitvoering via MCP: %+v", repeat)
	}
	read := mcpOperation(t, e.mcpCall("getOperation", map[string]any{"path": map[string]any{"operation_id": op.ID}}, agent))
	if read.ID != op.ID {
		t.Fatalf("getOperation via MCP: %+v", read)
	}
}

// Een C-tool staat in de lijst, maar meldt secure_context_required zolang er
// geen HTTPS-route is.
func TestG1MCPClassCNeedsASecureContext(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.enableMCP()
	admin := e.createToken(map[string]any{"name": "MCP-beheeragent", "scope": "admin"}, http.StatusCreated)
	if !mcpToolNames(t, e, admin.Secret)["deleteLibrary"] {
		t.Fatal("C-tool ontbreekt in de lijst")
	}
	result := e.mcpCall("deleteLibrary", map[string]any{
		"path": map[string]any{"library_id": e.libraryID("movies")}, "body": map[string]any{"confirm": e.libraryByKind("movies").Title},
		"idempotency_key": opKey("c"),
	}, asToken(admin.Secret))
	if result["isError"] != true || !strings.Contains(mcpText(t, result), "operation.secure_context_required") {
		t.Fatalf("C-tool zonder HTTPS-route: %+v", result)
	}
}

// Negatieve controle 1 via MCP: een B- of C-tool raakt nooit de oude
// REST-route; er ontstaat hooguit een voorbereide operation. Een rol via een
// API-token is klasse c en vraagt de HTTPS-route; een wachtwoord gaat nooit
// door een operation (controle 4 en 13).
func TestG1MCPNeverReachesTheOldRoute(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.enableMCP()
	admin := e.createToken(map[string]any{"name": "MCP-beheeragent", "scope": "admin"}, http.StatusCreated)
	agent := asToken(admin.Secret)
	user := e.createUserViaAPI("mcp-g1-blijft", "synthetic-long-password", "member", 200)
	role := e.mcpCall("updateUser", map[string]any{
		"path": map[string]any{"id": user.ID}, "body": map[string]any{"role": "admin"}, "idempotency_key": opKey("rol"),
	}, agent)
	if role["isError"] != true || !strings.Contains(mcpText(t, role), "operation.secure_context_required") {
		t.Fatalf("rolwijziging via MCP zonder HTTPS-route: %+v", role)
	}
	password := e.mcpCall("updateUser", map[string]any{
		"path": map[string]any{"id": user.ID}, "body": map[string]any{"password": "agent-chosen-password"}, "idempotency_key": opKey("pw"),
	}, agent)
	if password["isError"] != true || !strings.Contains(mcpText(t, password), "secret_in_params") || strings.Contains(mcpText(t, password), "agent-chosen-password") {
		t.Fatalf("wachtwoord via MCP: %+v", password)
	}
	var currentRole string
	if err := e.pool.QueryRow(context.Background(), `SELECT role FROM users WHERE id = $1`, user.ID).Scan(&currentRole); err != nil || currentRole != "member" {
		t.Fatalf("de rol veranderde: %q %v", currentRole, err)
	}
	login := e.do(http.MethodPost, loginPath, map[string]string{"username": "mcp-g1-blijft", "password": "synthetic-long-password"}, withoutAuth)
	if login.Code != http.StatusOK {
		t.Fatalf("het oude wachtwoord werkt niet meer: %d", login.Code)
	}
	var n int
	if err := e.pool.QueryRow(context.Background(), `SELECT count(*) FROM management_operations WHERE capability = 'updateUser'`).Scan(&n); err != nil || n != 0 {
		t.Fatalf("operations voor updateUser: %d %v", n, err)
	}

	// Keuze 12.1: een mens die via /mcp met een sessie een rol wijzigt, krijgt
	// een operation van klasse b, geen passkey; de rol verandert pas na het akkoord.
	op := mcpOperation(t, e.mcpCall("updateUser", map[string]any{
		"path": map[string]any{"id": user.ID}, "body": map[string]any{"role": "admin"}, "idempotency_key": opKey("sessierol"),
	}))
	if op.Class != "b" || op.Actor.Via != "mcp" || op.State != "awaiting_approval" {
		t.Fatalf("rolwijziging met een sessie via MCP: %+v", op)
	}
	if err := e.pool.QueryRow(context.Background(), `SELECT role FROM users WHERE id = $1`, user.ID).Scan(&currentRole); err != nil || currentRole != "member" {
		t.Fatalf("de rol veranderde voor het akkoord: %q %v", currentRole, err)
	}
	e.approveOp(op, http.StatusOK)
	done := mcpOperation(t, e.mcpCall("executeOperation", map[string]any{"path": map[string]any{"operation_id": op.ID}}))
	if err := e.pool.QueryRow(context.Background(), `SELECT role FROM users WHERE id = $1`, user.ID).Scan(&currentRole); err != nil || done.State != "executed" || currentRole != "admin" {
		t.Fatalf("na het akkoord: %+v, rol %q %v", done, currentRole, err)
	}
}

// Een lid ziet de G1-lees- en besturingstools en de voorbereidtools die hij
// in klasse a of a2 kan voorbereiden, geen B- of C-tool.
func TestG1MCPDiscoveryForAMember(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.enableMCP()
	_, member := e.member("member", "mcp-g1-lid", "movies")
	names := mcpToolNames(t, e, member)
	for _, want := range []string{"listOperations", "getOperation", "executeOperation", "cancelOperation", "listManagementCapabilities", "setFavorite", "clearHistory", "createCollection"} {
		if !names[want] {
			t.Errorf("lid mist %s", want)
		}
	}
	for _, hidden := range []string{"createLibrary", "deleteLibrary", "patchSettings", "deleteUser", "startScan", "approveOperation", "createUser", "createApiToken"} {
		if names[hidden] {
			t.Errorf("lid ziet %s", hidden)
		}
	}
	// Klasse a2 via MCP: een lid bereidt voor; het akkoord blijft bij hem.
	op := mcpOperation(t, e.mcpCall("clearHistory", map[string]any{"idempotency_key": opKey("hist")}, asToken(member)))
	if op.Class != "a2" || op.Actor.Via != "mcp" || op.State != "awaiting_approval" {
		t.Fatalf("klasse a2 via MCP: %+v", op)
	}
	// Een B-tool die het lid niet ziet, autoriseert de API opnieuw.
	refused := e.mcpCall("createLibrary", map[string]any{"body": libraryParams("Lidfilms")["body"], "idempotency_key": opKey("lid")}, asToken(member))
	if refused["isError"] != true || e.countLibraries("Lidfilms") != 0 {
		t.Fatalf("lid bereidde een B-tool voor: %+v", refused)
	}
}
