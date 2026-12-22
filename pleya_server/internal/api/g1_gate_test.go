package api_test

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"sync"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/id"
)

// G1 (Roadmap C-05/S16), contractvoorstel hoofdstuk 2, 9 en 13: de gate op de
// oude REST-routes, de weigeringen voor API-tokens en de laatste-beheerderregel.
// Elke test hier is een negatieve controle uit hoofdstuk 13 (het nummer staat
// erbij), of de regressietest die erbij hoort.

// errorDetails leest error.details uit een foutenvelop.
func errorDetails(t *testing.T, rec *httptest.ResponseRecorder) map[string]any {
	t.Helper()
	var envelope struct {
		Error struct {
			Details map[string]any `json:"details"`
		} `json:"error"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &envelope); err != nil {
		t.Fatalf("foutenvelop onleesbaar: %v: %s", err, rec.Body.String())
	}
	return envelope.Error.Details
}

// Negatieve controle 1: een admin-API-token op de oude route van een B- of
// C-capability krijgt 403 operation.approval_required, en de handler draait
// niet. Na de weigering is er niets veranderd.
func TestG1AdminAPITokenNeedsAnOperationOnClassBAndCRoutes(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	member := e.createUser("member", "lid")
	libraryID := e.libs[0].ID.String()
	random := id.New().String()

	cases := []struct {
		capability, method, path string
		body                     any
	}{
		{"startScan", http.MethodPost, "/pleya/v1/libraries/" + libraryID + "/scan", nil},
		{"refreshLibraryMetadata", http.MethodPost, "/pleya/v1/libraries/" + libraryID + "/refresh-metadata", nil},
		{"createLibrary", http.MethodPost, "/pleya/v1/libraries", map[string]any{"title": "Agent", "kind": "movies", "root_paths": []string{"/media/agent"}}},
		{"deleteLibrary", http.MethodDelete, "/pleya/v1/libraries/" + libraryID, nil},
		{"emptyLibraryTrash", http.MethodPost, "/pleya/v1/libraries/" + libraryID + "/empty-trash", nil},
		{"createBackup", http.MethodPost, "/pleya/v1/backups", map[string]any{}},
		{"restoreBackup", http.MethodPost, "/pleya/v1/backups/" + random + "/restore", map[string]any{}},
		{"rotateSigningKey", http.MethodPost, "/pleya/v1/server/rotate-signing-key", nil},
		{"patchSettings", http.MethodPatch, "/pleya/v1/settings", map[string]any{"server_name": "door de agent"}},
		{"deleteUser", http.MethodDelete, "/pleya/v1/users/" + member.String(), nil},
		{"setUserPermissions", http.MethodPut, "/pleya/v1/users/" + member.String() + "/permissions", map[string]any{"permissions": []any{}}},
		{"updateUser", http.MethodPatch, "/pleya/v1/users/" + member.String(), map[string]any{"role": "admin"}},
		{"purgeArtworkCache", http.MethodDelete, "/pleya/v1/artwork/cache", nil},
		{"checkConnectivity", http.MethodPost, "/pleya/v1/server/connectivity-check", nil},
		{"createCollection", http.MethodPost, "/pleya/v1/collections", map[string]any{"title": "Gedeeld", "visibility": "everyone"}},
	}
	for _, c := range cases {
		rec := e.do(c.method, c.path, c.body, asToken(admin.Secret))
		if rec.Code != http.StatusForbidden || errorCode(t, rec) != "operation.approval_required" {
			t.Errorf("%s %s met admin-token gaf %d %q, verwacht 403 operation.approval_required: %s",
				c.method, c.path, rec.Code, errorCode(t, rec), rec.Body.String())
			continue
		}
		if got := errorDetails(t, rec)["capability"]; got != c.capability {
			t.Errorf("%s: details.capability was %v, verwacht %s", c.capability, got, c.capability)
		}
		e.record("ErrorEnvelope", c.method, c.path, rec)
	}

	// Niets mag veranderd zijn: het lid bestaat nog en is nog lid.
	var role string
	if err := e.pool.QueryRow(t.Context(), `SELECT role FROM users WHERE id = $1`, member).Scan(&role); err != nil {
		t.Fatalf("lid na de weigeringen: %v", err)
	}
	if role != "member" {
		t.Errorf("rol van het lid werd %q", role)
	}

	// Via /mcp komt hetzelfde token er evenmin door.
	e.enableMCP()
	if res := e.mcpCall("startScan", map[string]any{"path": map[string]any{"library_id": libraryID}}, asToken(admin.Secret)); res["isError"] != true {
		t.Errorf("startScan via /mcp zonder akkoord gaf geen fout: %v", res)
	}
}

// Het leestoken van een beheerder blijft een 404 krijgen, byte-gelijk aan
// vandaag: voor zo'n token bestaat het beheeroppervlak niet, en een 403 van de
// gate zou het verraden.
func TestG1GateKeepsTheNotFoundForTokensBelowTheAdminClass(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	read := e.createToken(map[string]any{"name": "Lezer", "scope": "read"}, http.StatusCreated)
	rec := e.do(http.MethodPost, "/pleya/v1/server/rotate-signing-key", nil, asToken(read.Secret))
	if rec.Code != http.StatusNotFound {
		t.Fatalf("leestoken op rotate-signing-key gaf %d, verwacht 404: %s", rec.Code, rec.Body.String())
	}
}

// Negatieve controle 3: een rolwijziging via de oude route door een API-token.
func TestG1RoleChangeByAPITokenIsRefused(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	member := e.createUser("member", "lid")

	for _, role := range []string{"admin", "restricted"} {
		rec := e.do(http.MethodPatch, "/pleya/v1/users/"+member.String(), map[string]any{"role": role}, asToken(admin.Secret))
		if rec.Code != http.StatusForbidden || errorCode(t, rec) != "operation.approval_required" {
			t.Errorf("rol %s via admin-token gaf %d %q: %s", role, rec.Code, errorCode(t, rec), rec.Body.String())
		}
	}
	var role string
	if err := e.pool.QueryRow(t.Context(), `SELECT role FROM users WHERE id = $1`, member).Scan(&role); err != nil {
		t.Fatal(err)
	}
	if role != "member" {
		t.Errorf("rol werd %q", role)
	}
}

// Regressietest bij controle 3: een mens in Pleya Web wijzigt een rol zonder
// passkey en zonder operation.
func TestG1HumanSessionStillChangesARole(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	member := e.createUser("member", "lid")
	rec := e.do(http.MethodPatch, "/pleya/v1/users/"+member.String(), map[string]any{"role": "admin"})
	if rec.Code != http.StatusOK {
		t.Fatalf("rolwijziging met een sessie gaf %d: %s", rec.Code, rec.Body.String())
	}
	e.record("User", http.MethodPatch, "/pleya/v1/users/{id}", rec)
}

// Negatieve controle 4: createUser, createApiToken en een wachtwoord zetten
// (ook voor de owner) met een admin-API-token. Een akkoord verandert dat niet,
// dus de code is auth.scope_insufficient en niet operation.approval_required.
func TestG1AdminAPITokenCannotMintCredentials(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	member := e.createUser("member", "lid")
	var ownerID id.ID
	if err := e.pool.QueryRow(t.Context(), `SELECT id FROM users WHERE role = 'owner'`).Scan(&ownerID); err != nil {
		t.Fatal(err)
	}

	cases := []struct {
		name, method, path string
		body               any
	}{
		{"createUser", http.MethodPost, "/pleya/v1/users", map[string]any{"username": "agentmens", "password": "een-lang-genoeg-wachtwoord", "role": "admin"}},
		{"createApiToken", http.MethodPost, apiTokensPath, map[string]any{"name": "Nog een", "scope": "admin"}},
		{"createApiToken read", http.MethodPost, apiTokensPath, map[string]any{"name": "Nog een", "scope": "read"}},
		{"password owner", http.MethodPatch, "/pleya/v1/users/" + ownerID.String(), map[string]any{"password": "een-ander-lang-wachtwoord"}},
		{"password member", http.MethodPatch, "/pleya/v1/users/" + member.String(), map[string]any{"password": "een-ander-lang-wachtwoord"}},
		{"password and role", http.MethodPatch, "/pleya/v1/users/" + member.String(), map[string]any{"password": "een-ander-lang-wachtwoord", "role": "member"}},
	}
	for _, c := range cases {
		rec := e.do(c.method, c.path, c.body, asToken(admin.Secret))
		if rec.Code != http.StatusForbidden || errorCode(t, rec) != "auth.scope_insufficient" {
			t.Errorf("%s gaf %d %q, verwacht 403 auth.scope_insufficient: %s", c.name, rec.Code, errorCode(t, rec), rec.Body.String())
			continue
		}
		if got := errorDetails(t, rec)["reason"]; got != "api_token_forbidden" {
			t.Errorf("%s: details.reason was %v", c.name, got)
		}
		e.record("ErrorEnvelope", c.method, c.path, rec)
	}

	// De owner logt nog in met zijn oude wachtwoord; er is geen gebruiker en
	// geen tweede token bijgekomen.
	e.loginAs("michel", "een-lang-genoeg-wachtwoord", http.StatusOK)
	var users, tokens int
	if err := e.pool.QueryRow(t.Context(), `SELECT count(*) FROM users WHERE username = 'agentmens'`).Scan(&users); err != nil {
		t.Fatal(err)
	}
	if err := e.pool.QueryRow(t.Context(), `SELECT count(*) FROM sessions WHERE kind = 'api'`).Scan(&tokens); err != nil {
		t.Fatal(err)
	}
	if users != 0 || tokens != 1 {
		t.Errorf("na de weigeringen: %d nieuwe gebruikers, %d tokens (verwacht 0 en 1)", users, tokens)
	}
}

// Negatieve controle 12: de laatste beheerder degradeert of verwijdert
// zichzelf, ook twee keer gelijktijdig. De fixture heeft geen owner: alleen
// dan is een admin de laatste beheerder.
func TestG1LastAdminCannotDemoteOrDeleteThemself(t *testing.T) {
	e := newEnv(t)
	solo := e.createUser("admin", "enige-beheerder")
	session := e.tokenFor(solo)

	demote := e.do(http.MethodPatch, "/pleya/v1/users/"+solo.String(), map[string]any{"role": "member"}, asUser(session))
	if demote.Code != http.StatusConflict || errorCode(t, demote) != "auth.last_admin" {
		t.Fatalf("de laatste beheerder degradeerde zichzelf: %d %s", demote.Code, demote.Body.String())
	}
	e.record("ErrorEnvelope", http.MethodPatch, "/pleya/v1/users/{id}", demote)

	del := e.do(http.MethodDelete, "/pleya/v1/users/"+solo.String(), nil, asUser(session))
	if del.Code != http.StatusConflict || errorCode(t, del) != "auth.last_admin" {
		t.Fatalf("de laatste beheerder verwijderde zichzelf: %d %s", del.Code, del.Body.String())
	}
	e.record("ErrorEnvelope", http.MethodDelete, "/pleya/v1/users/{id}", del)

	var role string
	if err := e.pool.QueryRow(t.Context(), `SELECT role FROM users WHERE id = $1`, solo).Scan(&role); err != nil || role != "admin" {
		t.Fatalf("na de weigeringen: rol %q, fout %v", role, err)
	}
}

// Negatieve controle 12, gelijktijdig: twee beheerders zonder owner
// degraderen of verwijderen zich op hetzelfde moment. Precies één mag slagen;
// zonder de vergrendeling zien beide transacties nog twee beheerders en blijft
// er geen over.
func TestG1TwoLastAdminsCannotBothStepDownAtOnce(t *testing.T) {
	for _, mode := range []string{"demote", "delete", "mixed"} {
		t.Run(mode, func(t *testing.T) {
			for round := 0; round < 4; round++ {
				e := newEnv(t)
				a := e.createUser("admin", "beheerder-a")
				b := e.createUser("admin", "beheerder-b")
				sessions := map[id.ID]string{a: e.tokenFor(a), b: e.tokenFor(b)}

				var wg sync.WaitGroup
				codes := make(chan int, 2)
				start := make(chan struct{})
				for i, who := range []id.ID{a, b} {
					wg.Add(1)
					go func(i int, who id.ID) {
						defer wg.Done()
						<-start
						del := mode == "delete" || (mode == "mixed" && i == 1)
						var rec *httptest.ResponseRecorder
						if del {
							rec = e.do(http.MethodDelete, "/pleya/v1/users/"+who.String(), nil, asUser(sessions[who]))
						} else {
							rec = e.do(http.MethodPatch, "/pleya/v1/users/"+who.String(), map[string]any{"role": "member"}, asUser(sessions[who]))
						}
						codes <- rec.Code
					}(i, who)
				}
				close(start)
				wg.Wait()
				close(codes)

				var conflicts int
				for code := range codes {
					if code == http.StatusConflict {
						conflicts++
					}
				}
				var admins int
				if err := e.pool.QueryRow(t.Context(),
					`SELECT count(*) FROM users WHERE role IN ('owner','admin')`).Scan(&admins); err != nil {
					t.Fatal(err)
				}
				if admins != 1 || conflicts != 1 {
					t.Fatalf("ronde %d: %d beheerders over en %d keer 409, verwacht 1 en 1", round, admins, conflicts)
				}
			}
		})
	}
}

// Met twee beheerders mag er één stoppen: de regel blokkeert alleen de laatste.
func TestG1SecondAdminMayStepDown(t *testing.T) {
	e := newEnv(t)
	a := e.createUser("admin", "beheerder-a")
	e.createUser("admin", "beheerder-b")
	rec := e.do(http.MethodPatch, "/pleya/v1/users/"+a.String(), map[string]any{"role": "member"}, asUser(e.tokenFor(a)))
	if rec.Code != http.StatusOK {
		t.Fatalf("een van twee beheerders degradeerde niet: %d %s", rec.Code, rec.Body.String())
	}
}

// Negatieve controle 14 (regressie): een privécollectie, de eigen sessie
// intrekken, een scan en een wachtwoordreset werken met een menselijke sessie
// zonder operation, en het MCP-paneel (de instelling) ook.
func TestG1HumanSessionsKeepTheirRoutes(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	member := e.createUser("member", "lid")
	memberSession := e.tokenFor(member)

	if rec := e.do(http.MethodPost, "/pleya/v1/collections", map[string]any{"title": "Privé"}, asUser(memberSession)); rec.Code != http.StatusOK && rec.Code != http.StatusCreated {
		t.Errorf("privécollectie met een sessie gaf %d: %s", rec.Code, rec.Body.String())
	}
	if rec := e.do(http.MethodPost, "/pleya/v1/collections", map[string]any{"title": "Gedeeld", "visibility": "everyone"}); rec.Code != http.StatusOK && rec.Code != http.StatusCreated {
		t.Errorf("gedeelde collectie met een beheerderssessie gaf %d: %s", rec.Code, rec.Body.String())
	}
	if rec := e.do(http.MethodPost, "/pleya/v1/libraries/"+e.libs[0].ID.String()+"/scan", nil); rec.Code >= 400 {
		t.Errorf("scan met een sessie gaf %d: %s", rec.Code, rec.Body.String())
	}
	if rec := e.do(http.MethodPatch, "/pleya/v1/users/"+member.String(), map[string]any{"password": "een-nieuw-lang-wachtwoord"}); rec.Code != http.StatusOK {
		t.Errorf("wachtwoordreset met een sessie gaf %d: %s", rec.Code, rec.Body.String())
	}
	e.enableMCP()
	if rec := e.do(http.MethodPatch, "/pleya/v1/settings", map[string]any{"mcp_enabled": false}); rec.Code != http.StatusOK {
		t.Errorf("MCP-paneel met een sessie gaf %d: %s", rec.Code, rec.Body.String())
	}

	// De eigen sessie intrekken, als laatste: daarna werkt dit token niet meer.
	var sessionID string
	if err := e.pool.QueryRow(t.Context(),
		`SELECT id::text FROM sessions WHERE user_id = $1 AND kind <> 'api' ORDER BY created_at DESC LIMIT 1`, member).Scan(&sessionID); err != nil {
		t.Fatal(err)
	}
	if rec := e.do(http.MethodDelete, "/pleya/v1/sessions/"+sessionID, nil, asUser(memberSession)); rec.Code != http.StatusNoContent {
		t.Errorf("eigen sessie intrekken gaf %d: %s", rec.Code, rec.Body.String())
	}
}

// Een API-token trekt zijn eigen sessie in zonder operation (klasse A2), maar
// die van een ander niet (klasse C).
func TestG1APITokenRevokesOnlyItsOwnSessionWithoutApproval(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	member := e.createUser("member", "lid")
	e.tokenFor(member)
	var other string
	if err := e.pool.QueryRow(t.Context(), `SELECT id::text FROM sessions WHERE user_id = $1 LIMIT 1`, member).Scan(&other); err != nil {
		t.Fatal(err)
	}
	rec := e.do(http.MethodDelete, "/pleya/v1/sessions/"+other, nil, asToken(admin.Secret))
	if rec.Code != http.StatusForbidden || errorCode(t, rec) != "operation.approval_required" {
		t.Errorf("andermans sessie intrekken met een token gaf %d %q", rec.Code, errorCode(t, rec))
	}
	rec = e.do(http.MethodDelete, "/pleya/v1/sessions/"+admin.Token.ID, nil, asToken(admin.Secret))
	if rec.Code != http.StatusNoContent {
		t.Errorf("eigen token intrekken gaf %d: %s", rec.Code, rec.Body.String())
	}
}
