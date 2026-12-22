package api_test

import (
	"encoding/json"
	"net/http"
	"strings"
	"testing"
)

// Herreview N1: preview.changes toont de inhoud van params. Die is alleen voor
// wie haar langs de gewone route ook mag lezen. Het geheugen van een lid zien
// beheerders nooit, ook niet hun API-token; de voorbereider ziet het wel.
func TestG1ChangesOfAMemberStayWithTheMember(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	e.createUser("member", "lid")
	memberAccess := e.loginAs("lid", "een-lang-genoeg-wachtwoord", http.StatusOK)
	const secret = "GEHEIM-FEIT-van-het-lid"
	op := e.prepareOp("replaceMemory", map[string]any{"body": map[string]any{
		"epoch": "x", "base_revision": 0,
		"facts": []any{map[string]any{"id": "0198c0de-0000-7000-8000-000000000001", "category": "other", "value": secret, "source": "user_explicit"}},
	}}, opKey("n1"), asUser(memberAccess))
	if !strings.Contains(string(op.Preview), secret) {
		t.Fatalf("de voorbereider hoort zijn eigen wijziging te zien: %s", op.Preview)
	}

	readers := map[string]func(*http.Request){
		"beheerderssessie": func(*http.Request) {},
		"beheerderstoken":  asToken(admin.Secret),
	}
	for name, as := range readers {
		list := e.do(http.MethodGet, operationsPath, nil, as)
		if list.Code != http.StatusOK {
			t.Fatalf("%s: lijst gaf %d", name, list.Code)
		}
		if !strings.Contains(list.Body.String(), op.ID) {
			t.Errorf("%s: de operation zelf hoort zichtbaar te blijven", name)
		}
		if strings.Contains(list.Body.String(), secret) {
			t.Errorf("%s leest het geheugen van een lid via de lijst", name)
		}
		get := e.do(http.MethodGet, operationsPath+"/"+op.ID, nil, as)
		if get.Code != http.StatusOK {
			t.Fatalf("%s: getOperation gaf %d", name, get.Code)
		}
		if strings.Contains(get.Body.String(), secret) {
			t.Errorf("%s leest het geheugen van een lid via getOperation", name)
		}
		got := decodeOp(t, get)
		if len(changesOf(t, got.Preview)) != 0 {
			t.Errorf("%s ziet changes: %s", name, got.Preview)
		}
		var preview map[string]json.RawMessage
		if err := json.Unmarshal(got.Preview, &preview); err != nil || len(preview["summary"]) == 0 {
			t.Errorf("%s: de rest van de preview hoort te blijven: %s", name, got.Preview)
		}
	}

	// De voorbereider ziet het langs beide routes wel.
	for _, path := range []string{operationsPath, operationsPath + "/" + op.ID} {
		rec := e.do(http.MethodGet, path, nil, asUser(memberAccess))
		if rec.Code != http.StatusOK || !strings.Contains(rec.Body.String(), secret) {
			t.Errorf("voorbereider via %s: %d %s", path, rec.Code, rec.Body.String())
		}
	}
}

// Klasse b keurt een beheerder goed: een andere beheerder ziet changes wel,
// anders is het akkoordscherm leeg.
func TestG1AdminSeesChangesOfAnotherAdminsClassB(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.createUser("admin", "beheerder2")
	other := e.loginAs("beheerder2", "een-lang-genoeg-wachtwoord", http.StatusOK)
	op := e.prepareOp("setMetadataOverrides", map[string]any{"path": map[string]any{"item_id": e.libs[0].ID.String()},
		"body": map[string]any{"title": "Andere titel"}}, opKey("n1b"), asUser(other))
	if op.Class != "b" {
		t.Fatalf("klasse %q", op.Class)
	}
	rec := e.do(http.MethodGet, operationsPath+"/"+op.ID, nil)
	if rec.Code != http.StatusOK {
		t.Fatalf("getOperation gaf %d", rec.Code)
	}
	wantChange(t, changesOf(t, decodeOp(t, rec).Preview), "title", "", `"Andere titel"`)
}

// Herreview M-a en M-e: twee sleutels die encoding/json op hetzelfde veld legt,
// of een veldnaam buiten de canonieke spelling, weigert prepareOperation.
func TestG1PrepareRefusesAmbiguousParams(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	member := e.createUser("member", "lid")
	for i, params := range []string{
		`{"body":{"visibility":"everyone","Visibility":"private"}}`,
		`{"body":{"title":"x","visibility":"private","VISIBILITY":"everyone"}}`,
		`{"body":{"title":"x","title":"y"}}`,
		`{"body":{"title":"x","Visibility":"everyone"}}`,
		`{"body":{"title":"x","\u017fhared_with":["` + member.String() + `"]}}`,
		`{"body":{"title":"x","shared_with":[{"a":1,"A":2}]}}`,
		`{"body":{"title":"x"},"Body":{"title":"y"}}`,
	} {
		body := `{"capability":"createCollection","idempotency_key":"dubbelzinnig-` + strings.Repeat("x", 10) + string(rune('a'+i)) + `","params":` + params + `}`
		rec := e.do(http.MethodPost, operationsPath, map[string]any{}, asToken(admin.Secret), rawBody(body))
		if rec.Code != http.StatusBadRequest {
			t.Errorf("%s gaf %d: %s", params, rec.Code, rec.Body.String())
		}
	}
	// De canonieke spelling gaat gewoon door.
	op := e.prepareOp("createCollection", map[string]any{"body": map[string]any{"title": "x", "visibility": "everyone"}}, opKey("ma"), asToken(admin.Secret))
	if op.Class != "b" {
		t.Errorf("klasse %q, verwacht b", op.Class)
	}
}

// Herreview M-a: een getal boven 2^53 komt ongewijzigd in de opgeslagen
// params, zodat de uitvoering hetzelfde getal krijgt als de preview.
func TestG1LargeNumbersSurviveCanonicalParams(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	pl := fix3ID(t, e.do(http.MethodPost, "/pleya/v1/playlists", map[string]any{"title": "Getallen"}).Body.Bytes())
	op := e.prepareOp("replacePlaylistItems", map[string]any{"path": map[string]any{"playlist_id": pl},
		"body": json.RawMessage(`{"item_ids":[],"base_revision":9007199254740993}`)}, opKey("num"))
	var stored string
	if err := e.pool.QueryRow(t.Context(), `SELECT params::text FROM management_operations WHERE id = $1`, op.ID).Scan(&stored); err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(stored, "9007199254740993") {
		t.Errorf("opgeslagen params verloren precisie: %s", stored)
	}
}

// Herreview M-b: zet een restore de server in onderhoud tussen het verbruik van
// het akkoord en de route, dan weigert het onderhoudshek voordat de route
// loopt. Er is niets veranderd: failed, geen unknown.
func TestG1MaintenanceRefusalBeforeTheRouteIsFailed(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	agent := asToken(admin.Secret)
	op := e.prepareOp("refreshLibraryMetadata", map[string]any{"path": map[string]any{"library_id": e.libs[0].ID.String()}}, opKey("mb"), agent)
	e.approveOp(op, http.StatusOK)
	e.server.SetExecuteHooks(func() { e.server.SetMaintenance(true) }, nil)
	t.Cleanup(func() { e.server.SetMaintenance(false) })
	rec := e.executeOp(op, http.StatusOK, agent)
	got := decodeOp(t, rec)
	if got.State != "failed" {
		t.Fatalf("toestand %q, verwacht failed: %s", got.State, rec.Body.String())
	}
	if !strings.Contains(string(got.Outcome), "maintenance") {
		t.Errorf("uitkomst noemt het onderhoud niet: %s", got.Outcome)
	}
}
