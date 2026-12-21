package api_test

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/api"
)

// Regressietests bij de aanvalsreviews van PR #738 (G1): de gate en de
// handler mogen een rolwijziging of delen niet laten passeren met een andere
// spelling van een veld.

func (e *env) roleOf(userID string) string {
	e.t.Helper()
	var role string
	if err := e.pool.QueryRow(e.t.Context(), `SELECT role FROM users WHERE id = $1`, userID).Scan(&role); err != nil {
		e.t.Fatal(err)
	}
	return role
}

// Review C1, laag 1 (de gate): "password": null, "" of een andere spelling
// naast de rol brengt een admin-API-token niet langs de gate. De gate geeft
// operation.approval_required, net als een kale rolwijziging.
func TestG1GateTreatsANullPasswordAsARoleChange(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	member := e.createUser("member", "lid")

	bodies := []string{
		`{"role":"admin","password":null}`,
		`{"role":"admin","password":""}`,
		`{"role":"admin","Password":null}`,
		`{"role":"admin","password":42}`,
	}
	for _, body := range bodies {
		rec := e.do(http.MethodPatch, "/pleya/v1/users/"+member.String(), map[string]any{}, asToken(admin.Secret), rawBody(body))
		if rec.Code != http.StatusForbidden || errorCode(t, rec) != "operation.approval_required" {
			t.Errorf("%s gaf %d %q: %s", body, rec.Code, errorCode(t, rec), rec.Body.String())
		}
	}
	if role := e.roleOf(member.String()); role != "member" {
		t.Errorf("rol werd %q zonder akkoord", role)
	}
}

// Review C1, laag 2 (de handler): achter de gate weigert de handler zelf elk
// verzoek van een API-token waarin de sleutel password voorkomt, ook met de
// waarde null en in een andere spelling. De test raakt de handler zonder gate.
func TestG1HandlerRefusesAnyPasswordKeyFromAnAPIToken(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	member := e.createUser("member", "lid")

	for _, body := range []string{
		`{"role":"admin","password":null}`,
		`{"role":"admin","PASSWORD":null}`,
		`{"role":"admin","pa\u017f\u017fword":null}`,
	} {
		rec := e.do(http.MethodPatch, "/pleya/v1/users/"+member.String(), map[string]any{},
			asToken(admin.Secret), rawBody(body), api.AsApprovedExecution("updateUser"))
		if rec.Code != http.StatusForbidden || errorCode(t, rec) != "auth.scope_insufficient" {
			t.Errorf("%s achter de gate gaf %d %q: %s", body, rec.Code, errorCode(t, rec), rec.Body.String())
		}
	}
	if role := e.roleOf(member.String()); role != "member" {
		t.Errorf("rol werd %q zonder akkoord", role)
	}

	// Een mens met een sessie mag "password": null naast een rol sturen; de
	// handler leest dan alleen de rol.
	rec := e.do(http.MethodPatch, "/pleya/v1/users/"+member.String(), map[string]any{}, rawBody(`{"role":"admin","password":null}`))
	if rec.Code != http.StatusOK {
		t.Fatalf("sessie met password null gaf %d: %s", rec.Code, rec.Body.String())
	}
}

// Review I1 (B): encoding/json koppelt sleutels hoofdletterongevoelig aan
// structvelden, dus de klassering doet dat ook. Delen in een andere spelling
// gaat niet als privécollectie door de gate, en ook niet als klasse a door
// prepareOperation.
func TestG1ClassificationMatchesFieldsLikeTheHandler(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	member := e.createUser("member", "lid")

	for _, body := range []string{
		`{"title":"x","Visibility":"everyone"}`,
		`{"title":"x","visibility":"private","VISIBILITY":"everyone"}`,
		`{"title":"x","Shared_With":["` + member.String() + `"]}`,
		`{"title":"x","visibility":"private","\u017fhared_with":["` + member.String() + `"]}`,
	} {
		rec := e.do(http.MethodPost, "/pleya/v1/collections", map[string]any{}, asToken(admin.Secret), rawBody(body))
		if rec.Code != http.StatusForbidden || errorCode(t, rec) != "operation.approval_required" {
			t.Errorf("createCollection %s gaf %d %q: %s", body, rec.Code, errorCode(t, rec), rec.Body.String())
		}
	}

	// Een eigen privécollectie mag rechtstreeks; delen in een andere spelling
	// daarna niet.
	created := e.do(http.MethodPost, "/pleya/v1/collections", map[string]any{"title": "Privé"}, asToken(admin.Secret))
	if created.Code != http.StatusCreated && created.Code != http.StatusOK {
		t.Fatalf("privécollectie gaf %d: %s", created.Code, created.Body.String())
	}
	var list struct {
		ID string `json:"id"`
	}
	decodeInto(t, created, &list)
	for _, body := range []string{`{"Visibility":"everyone"}`, `{"SHARED_WITH":["` + member.String() + `"]}`} {
		rec := e.do(http.MethodPatch, "/pleya/v1/collections/"+list.ID, map[string]any{}, asToken(admin.Secret), rawBody(body))
		if rec.Code != http.StatusForbidden || errorCode(t, rec) != "operation.approval_required" {
			t.Errorf("updateCollection %s gaf %d %q: %s", body, rec.Code, errorCode(t, rec), rec.Body.String())
		}
	}
	var visibility string
	if err := e.pool.QueryRow(t.Context(), `SELECT visibility FROM collections WHERE id = $1`, list.ID).Scan(&visibility); err != nil {
		t.Fatal(err)
	}
	if visibility != "private" {
		t.Errorf("zichtbaarheid werd %q zonder akkoord", visibility)
	}

	// prepareOperation laat dezelfde body niet als klasse a door: een andere
	// spelling weigert hij (herreview M-a/M-e), de canonieke wordt b.
	rec := e.do(http.MethodPost, "/pleya/v1/management/operations", map[string]any{
		"capability":      "createCollection",
		"params":          map[string]any{"body": map[string]any{"title": "x", "Visibility": "everyone"}},
		"idempotency_key": "klassering-hoofdletters-1",
	}, asToken(admin.Secret))
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("voorbereiden met een andere spelling gaf %d: %s", rec.Code, rec.Body.String())
	}
	rec = e.do(http.MethodPost, "/pleya/v1/management/operations", map[string]any{
		"capability":      "createCollection",
		"params":          map[string]any{"body": map[string]any{"title": "x", "visibility": "everyone"}},
		"idempotency_key": "klassering-hoofdletters-2",
	}, asToken(admin.Secret))
	if rec.Code != http.StatusOK {
		t.Fatalf("voorbereiden gaf %d: %s", rec.Code, rec.Body.String())
	}
	var op struct {
		Class string `json:"class"`
	}
	decodeInto(t, rec, &op)
	if op.Class != "b" {
		t.Errorf("klasse %q, verwacht b", op.Class)
	}
}

// Een geheim in een andere spelling gaat evenmin door een operation.
func TestG1SecretInAnySpellingNeverEntersAnOperation(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	member := e.createUser("member", "lid")
	for i, key := range []string{"Password", "pa\u017f\u017fword", "TOKEN"} {
		rec := e.do(http.MethodPost, "/pleya/v1/management/operations", map[string]any{
			"capability":      "updateUser",
			"params":          map[string]any{"path": map[string]any{"id": member.String()}, "body": map[string]any{"role": "admin", key: "een-lang-genoeg-wachtwoord"}},
			"idempotency_key": "geheim-spelling-" + string(rune('a'+i)) + "-0123456789",
		}, asToken(admin.Secret))
		if rec.Code != http.StatusForbidden || errorCode(t, rec) != "auth.scope_insufficient" {
			t.Errorf("%s gaf %d %q: %s", key, rec.Code, errorCode(t, rec), rec.Body.String())
		}
	}
}

func decodeInto(t *testing.T, rec *httptest.ResponseRecorder, target any) {
	t.Helper()
	if err := json.Unmarshal(rec.Body.Bytes(), target); err != nil {
		t.Fatalf("antwoord onleesbaar: %v: %s", err, rec.Body.String())
	}
}
