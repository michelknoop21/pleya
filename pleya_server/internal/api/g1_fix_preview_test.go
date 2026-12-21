package api_test

import (
	"context"
	"encoding/json"
	"net/http"
	"testing"
)

// Review B I2: de goedkeurder ziet wat er verandert. preview.changes noemt per
// veld de nieuwe waarde, en waar de server hem kent de huidige.

type previewChange struct {
	Field string          `json:"field"`
	From  json.RawMessage `json:"from"`
	To    json.RawMessage `json:"to"`
}

func changesOf(t *testing.T, preview json.RawMessage) map[string]previewChange {
	t.Helper()
	var p struct {
		Changes []previewChange `json:"changes"`
	}
	if err := json.Unmarshal(preview, &p); err != nil {
		t.Fatalf("preview onleesbaar: %v: %s", err, preview)
	}
	out := map[string]previewChange{}
	for _, c := range p.Changes {
		out[c.Field] = c
	}
	return out
}

func wantChange(t *testing.T, changes map[string]previewChange, field, from, to string) {
	t.Helper()
	c, ok := changes[field]
	if !ok {
		t.Errorf("geen wijziging voor %s in %v", field, changes)
		return
	}
	if string(c.To) != to {
		t.Errorf("%s.to = %s, verwacht %s", field, c.To, to)
	}
	if string(c.From) != from {
		t.Errorf("%s.from = %s, verwacht %s", field, c.From, from)
	}
}

func TestG1PreviewShowsTheChanges(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.enableSecureContext()
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	agent := asToken(admin.Secret)
	member := e.createUser("member", "lid").String()

	role := e.prepareOp("updateUser", map[string]any{"path": map[string]any{"id": member}, "body": map[string]any{"role": "admin"}}, opKey("i2a"), agent)
	wantChange(t, changesOf(t, role.Preview), "role", `"member"`, `"admin"`)

	settings := e.prepareOp("patchSettings", map[string]any{"body": map[string]any{"server_name": "Nieuwe naam"}}, opKey("i2b"), agent)
	var current struct {
		ServerName struct {
			Value string `json:"value"`
		} `json:"server_name"`
	}
	rec := e.do(http.MethodGet, "/pleya/v1/settings", nil)
	decodeInto(t, rec, &current)
	from, _ := json.Marshal(current.ServerName.Value)
	wantChange(t, changesOf(t, settings.Preview), "server_name", string(from), `"Nieuwe naam"`)

	lib := e.libs[0].ID.String()
	perms := e.prepareOp("setUserPermissions", map[string]any{"path": map[string]any{"id": member},
		"body": map[string]any{"permissions": []any{map[string]any{"library_id": lib, "permission": "view"}}}}, opKey("i2c"), agent)
	wantChange(t, changesOf(t, perms.Preview), "permissions", `[]`, `[{"library_id":"`+lib+`","permission":"view"}]`)

	// Zonder bekende huidige waarde: alleen to.
	overrides := e.prepareOp("setMetadataOverrides", map[string]any{"path": map[string]any{"item_id": e.libs[0].ID.String()},
		"body": map[string]any{"title": "Andere titel"}}, opKey("i2d"), agent)
	wantChange(t, changesOf(t, overrides.Preview), "title", "", `"Andere titel"`)

	// Een tweede spelling van hetzelfde veld wordt één regel met de waarde die
	// de handler leest.
	coll := e.prepareOp("createCollection", map[string]any{"body": map[string]any{"title": "x", "visibility": "private", "Visibility": "everyone"}}, opKey("i2e"), agent)
	changes := changesOf(t, coll.Preview)
	if len(changes) != 2 {
		t.Errorf("verwacht title en visibility, kreeg %v", changes)
	}
	if v := string(changes["visibility"].To); v != `"everyone"` && v != `"private"` {
		t.Errorf("visibility.to = %s", v)
	}
}

// De revisie bindt ook de huidige waarde uit changes: veranderen de
// bibliotheekrechten na het voorbereiden, dan weigert het akkoord.
func TestG1ChangedCurrentValueInvalidatesTheApproval(t *testing.T) {
	f := newPasskeyFixture(t)
	e := f.e
	op := e.classCOp(f.agent, f.member)
	wantChange(t, changesOf(t, op.Preview), "permissions", `[]`, `[]`)
	if _, err := e.pool.Exec(context.Background(), `INSERT INTO library_permissions (user_id, library_id, permission) VALUES ($1, $2, 'view')`,
		f.member, e.libs[0].ID); err != nil {
		t.Fatal(err)
	}
	rec := e.approveWithAssertion(op, f.key.assertion(t, e.approvalChallenge(op), secureOrigin, secureRPID, flagUP|flagUV, 1))
	if rec.Code != http.StatusConflict || errorCode(t, rec) != "operation.revision_mismatch" {
		t.Fatalf("akkoord na gewijzigde rechten: %d %s", rec.Code, rec.Body.String())
	}
}
