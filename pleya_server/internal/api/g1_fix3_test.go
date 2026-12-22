package api_test

import (
	"encoding/json"
	"net/http"
	"strings"
	"testing"
)

// Fixronde 3 G1 (herreview 2, R1 tot en met R4 en m1). Eén regel: wat een
// operation toont uit params of de doelresource, ziet alleen wie de
// doelresource langs de gewone route mag lezen, met zijn eigen credential.
// Iedereen anders krijgt de neutrale weergave.

func fix3ID(t *testing.T, raw []byte) string {
	t.Helper()
	var out struct {
		ID string `json:"id"`
	}
	if err := json.Unmarshal(raw, &out); err != nil || out.ID == "" {
		t.Fatalf("geen id: %s", raw)
	}
	return out.ID
}

// wantNeutral eist de neutrale weergave: geen geheim in het antwoord, preview
// redacted zonder resources en changes, en geen params_hash of revisie.
func wantNeutral(t *testing.T, who string, body string, op map[string]json.RawMessage, secrets ...string) {
	t.Helper()
	for _, secret := range secrets {
		if strings.Contains(body, secret) {
			t.Errorf("%s leest %q: %s", who, secret, body)
		}
	}
	var preview struct {
		Summary   string            `json:"summary"`
		Resources []json.RawMessage `json:"resources"`
		Changes   []json.RawMessage `json:"changes"`
		Redacted  bool              `json:"redacted"`
	}
	if err := json.Unmarshal(op["preview"], &preview); err != nil {
		t.Fatalf("%s: preview onleesbaar: %s", who, op["preview"])
	}
	if !preview.Redacted || len(preview.Resources) != 0 || len(preview.Changes) != 0 || preview.Summary == "" {
		t.Errorf("%s krijgt geen neutrale weergave: %s", who, op["preview"])
	}
	if string(op["params_hash"]) != `""` || string(op["preview_revision"]) != `""` {
		t.Errorf("%s ziet params_hash of revisie: %s %s", who, op["params_hash"], op["preview_revision"])
	}
}

// readOp leest een operation via getOperation en via de lijst.
func (e *env) readOp(t *testing.T, who, opID string, as func(*http.Request)) (string, map[string]json.RawMessage) {
	t.Helper()
	get := e.do(http.MethodGet, operationsPath+"/"+opID, nil, as)
	if get.Code != http.StatusOK {
		t.Fatalf("%s: getOperation gaf %d: %s", who, get.Code, get.Body.String())
	}
	e.record("Operation", http.MethodGet, operationsPath+"/{operation_id}", get)
	list := e.do(http.MethodGet, operationsPath, nil, as)
	if list.Code != http.StatusOK {
		t.Fatalf("%s: listOperations gaf %d", who, list.Code)
	}
	e.record("OperationPage", http.MethodGet, operationsPath, list)
	var page struct {
		Items []map[string]json.RawMessage `json:"items"`
	}
	_ = json.Unmarshal(list.Body.Bytes(), &page)
	var fromList map[string]json.RawMessage
	for _, item := range page.Items {
		if string(item["id"]) == `"`+opID+`"` {
			fromList = item
		}
	}
	if fromList == nil {
		t.Fatalf("%s: de operation hoort in de lijst te staan", who)
	}
	var fromGet map[string]json.RawMessage
	_ = json.Unmarshal(get.Body.Bytes(), &fromGet)
	return get.Body.String() + list.Body.String(), fromGet
}

// R1: het geheugen leest alleen een eigen sessie. Een token van hetzelfde lid
// (lezen of schrijven) krijgt de operation neutraal, en voorbereiden met een
// token geeft dezelfde 403 als de gewone route.
func TestG1MemoryOperationStaysWithTheSession(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.createUser("member", "lid")
	member := e.loginAs("lid", "een-lang-genoeg-wachtwoord", http.StatusOK)
	readTok := e.createToken(map[string]any{"name": "Leesagent", "scope": "read"}, http.StatusCreated, asUser(member))
	writeTok := e.createToken(map[string]any{"name": "Onderhoudsagent", "scope": "maintenance"}, http.StatusCreated, asUser(member))
	const secret = "GEHEIM-GEZONDHEIDSFEIT"
	memory := map[string]any{"body": map[string]any{
		"epoch": "x", "base_revision": 0,
		"facts": []any{map[string]any{"id": "0198c0de-0000-7000-8000-000000000001", "category": "other", "value": secret, "source": "user_explicit"}},
	}}
	op := e.prepareOp("replaceMemory", memory, opKey("f3mem"), asUser(member))
	if !strings.Contains(string(op.Preview), secret) {
		t.Fatalf("de sessie van het lid hoort haar eigen wijziging te zien: %s", op.Preview)
	}

	for name, secretTok := range map[string]string{"leestoken": readTok.Secret, "onderhoudstoken": writeTok.Secret} {
		if direct := e.do(http.MethodGet, "/pleya/v1/users/me/memory", nil, asToken(secretTok)); direct.Code != http.StatusForbidden {
			t.Fatalf("%s: de gewone route hoort 403 te geven, gaf %d", name, direct.Code)
		}
		body, got := e.readOp(t, name, op.ID, asToken(secretTok))
		wantNeutral(t, name, body, got, secret)
	}

	// Voorbereiden met een token: dezelfde weigering als de route, en niets
	// opgeslagen.
	rec := e.do(http.MethodPost, operationsPath, map[string]any{
		"capability": "replaceMemory", "params": memory, "idempotency_key": opKey("f3memtok"),
	}, asToken(writeTok.Secret))
	if rec.Code != http.StatusForbidden || errorCode(t, rec) != "memory.not_permitted" || strings.Contains(rec.Body.String(), secret) {
		t.Errorf("voorbereiden met een token: %d %s", rec.Code, rec.Body.String())
	}
	e.record("ErrorEnvelope", http.MethodPost, operationsPath, rec)
	var n int
	if err := e.pool.QueryRow(t.Context(), `SELECT count(*) FROM management_operations WHERE capability = 'replaceMemory'`).Scan(&n); err != nil || n != 1 {
		t.Errorf("operations met replaceMemory: %d (%v), verwacht 1", n, err)
	}

	// De sessie van het lid ziet alles, langs beide routes.
	body, _ := e.readOp(t, "sessie van het lid", op.ID, asUser(member))
	if !strings.Contains(body, secret) {
		t.Errorf("de sessie van het lid hoort het feit te zien")
	}
}

// R2: titels van een privé-afspeellijst of privécollectie staan in summary en
// labels alleen voor wie de lijst langs de gewone route ziet. Een collectie die
// iedereen ziet, ziet een beheerder ook in de operation.
func TestG1PrivateListTitlesStayWithTheOwner(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	e.createUser("member", "lid")
	member := e.loginAs("lid", "een-lang-genoeg-wachtwoord", http.StatusOK)

	const plTitle, colTitle, newTitle = "GEHEIME-PLAYLIST-TITEL", "GEHEIME-COLLECTIE-TITEL", "NIEUWE-GEHEIME-TITEL"
	pl := e.do(http.MethodPost, "/pleya/v1/playlists", map[string]any{"title": plTitle}, asUser(member))
	col := e.do(http.MethodPost, "/pleya/v1/collections", map[string]any{"title": colTitle}, asUser(member))
	open := e.do(http.MethodPost, "/pleya/v1/collections", map[string]any{"title": "Open-collectie"}, asUser(member))
	if pl.Code != http.StatusCreated || col.Code != http.StatusCreated || open.Code != http.StatusCreated {
		t.Fatalf("lijsten: %d %d %d", pl.Code, col.Code, open.Code)
	}
	plID, colID, openID := fix3ID(t, pl.Body.Bytes()), fix3ID(t, col.Body.Bytes()), fix3ID(t, open.Body.Bytes())
	if err := e.pool.QueryRow(t.Context(), `UPDATE collections SET visibility = 'everyone' WHERE id = $1 RETURNING id`, openID).Scan(new(string)); err != nil {
		t.Fatal(err)
	}

	delPl := e.prepareOp("deletePlaylist", map[string]any{"path": map[string]any{"playlist_id": plID}}, opKey("f3pl"), asUser(member))
	updCol := e.prepareOp("updateCollection", map[string]any{"path": map[string]any{"collection_id": colID},
		"body": map[string]any{"title": newTitle}}, opKey("f3col"), asUser(member))
	delOpen := e.prepareOp("deleteCollection", map[string]any{"path": map[string]any{"collection_id": openID}}, opKey("f3open"), asUser(member))
	if !strings.Contains(string(delPl.Preview), plTitle) || !strings.Contains(string(updCol.Preview), colTitle) {
		t.Errorf("de eigenaar hoort zijn titels te zien: %s %s", delPl.Preview, updCol.Preview)
	}

	for name, as := range map[string]func(*http.Request){"beheerderssessie": func(*http.Request) {}, "beheerderstoken": asToken(admin.Secret)} {
		for _, path := range []string{"/pleya/v1/playlists/" + plID, "/pleya/v1/collections/" + colID} {
			if rec := e.do(http.MethodGet, path, nil, as); rec.Code != http.StatusNotFound {
				t.Fatalf("%s: %s langs de gewone route gaf %d, verwacht 404", name, path, rec.Code)
			}
		}
		body, got := e.readOp(t, name, delPl.ID, as)
		wantNeutral(t, name+" (afspeellijst)", body, got, plTitle, plID)
		body, got = e.readOp(t, name, updCol.ID, as)
		wantNeutral(t, name+" (collectie)", body, got, colTitle, newTitle, colID)

		// Wat de beheerder langs de gewone route wel ziet, ziet hij ook hier.
		_, got = e.readOp(t, name, delOpen.ID, as)
		if !strings.Contains(string(got["preview"]), "Open-collectie") {
			t.Errorf("%s hoort de titel van een collectie voor iedereen te zien: %s", name, got["preview"])
		}
	}
}

// R3: voorbereiden gebruikt de rechten van de voorbereider. Een beheerder die
// de lijst van een lid niet ziet, krijgt dezelfde 404 als PATCH en DELETE, en
// er wordt niets opgeslagen. Ziet hij haar wel, dan dezelfde 403 als de route.
func TestG1PrepareNeedsTheNormalRouteToTheList(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	e.createUser("member", "lid")
	member := e.loginAs("lid", "een-lang-genoeg-wachtwoord", http.StatusOK)
	const title = "GEHEIME-COLLECTIE-TITEL"
	col := e.do(http.MethodPost, "/pleya/v1/collections", map[string]any{"title": title}, asUser(member))
	pl := e.do(http.MethodPost, "/pleya/v1/playlists", map[string]any{"title": title}, asUser(member))
	open := e.do(http.MethodPost, "/pleya/v1/collections", map[string]any{"title": "Open-collectie"}, asUser(member))
	colID, plID, openID := fix3ID(t, col.Body.Bytes()), fix3ID(t, pl.Body.Bytes()), fix3ID(t, open.Body.Bytes())
	if err := e.pool.QueryRow(t.Context(), `UPDATE collections SET visibility = 'everyone' WHERE id = $1 RETURNING id`, openID).Scan(new(string)); err != nil {
		t.Fatal(err)
	}

	cases := []struct {
		capability, param, id string
		body                  map[string]any
		status                int
		code                  string
	}{
		{"updateCollection", "collection_id", colID, map[string]any{"title": "x"}, http.StatusNotFound, "library.not_found"},
		{"deleteCollection", "collection_id", colID, nil, http.StatusNotFound, "library.not_found"},
		{"updatePlaylist", "playlist_id", plID, map[string]any{"title": "x"}, http.StatusNotFound, "library.not_found"},
		{"deletePlaylist", "playlist_id", plID, nil, http.StatusNotFound, "library.not_found"},
		{"updatePlaylist", "playlist_id", colID, map[string]any{"title": "x"}, http.StatusNotFound, "library.not_found"},
		{"deleteCollection", "collection_id", openID, nil, http.StatusForbidden, "library.list_not_owner"},
	}
	for name, as := range map[string]func(*http.Request){"beheerderstoken": asToken(admin.Secret), "beheerderssessie": nil} {
		for _, tc := range cases {
			params := map[string]any{"path": map[string]any{tc.param: tc.id}}
			if tc.body != nil {
				params["body"] = tc.body
			}
			var opts []func(*http.Request)
			if as != nil {
				opts = append(opts, as)
			}
			rec := e.do(http.MethodPost, operationsPath, map[string]any{
				"capability": tc.capability, "params": params, "idempotency_key": opKey("f3r3"),
			}, opts...)
			if rec.Code != tc.status || errorCode(t, rec) != tc.code {
				t.Errorf("%s: %s op %s: prepare gaf %d %s, verwacht %d %s", name, tc.capability, tc.id, rec.Code, rec.Body.String(), tc.status, tc.code)
			}
			if strings.Contains(rec.Body.String(), title) {
				t.Errorf("%s: prepare toont de titel: %s", tc.capability, rec.Body.String())
			}
			e.record("ErrorEnvelope", http.MethodPost, operationsPath, rec)
			if as != nil {
				continue
			}
			// Dezelfde fout als de gewone route (met de sessie: voor een
			// token weigert de gate eerder).
			method := http.MethodDelete
			if tc.body != nil {
				method = http.MethodPatch
			}
			route := "/pleya/v1/collections/" + tc.id
			if tc.param == "playlist_id" {
				route = "/pleya/v1/playlists/" + tc.id
			}
			if direct := e.do(method, route, tc.body); direct.Code != tc.status || errorCode(t, direct) != tc.code {
				t.Errorf("%s: de gewone route gaf %d %s", tc.capability, direct.Code, direct.Body.String())
			}
		}
	}
	var n int
	if err := e.pool.QueryRow(t.Context(), `SELECT count(*) FROM management_operations`).Scan(&n); err != nil || n != 0 {
		t.Errorf("er staan %d operations (%v), verwacht 0", n, err)
	}
}

// R4: preview, klassering en revisie rekenen met de params zoals jsonb ze
// bewaart. Een escape of een getal in exponentvorm geeft geen 409 meer bij het
// akkoord.
func TestG1PreviewUsesTheStoredParams(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	item := e.libs[0].ID.String()
	pl := fix3ID(t, e.do(http.MethodPost, "/pleya/v1/playlists", map[string]any{"title": "Getallen"}).Body.Bytes())
	cases := []struct{ field, raw, want string }{
		{"title", `"Caf\u00e9"`, `"Café"`},
		{"title", `"a\/b"`, `"a/b"`},
		{"title", `"x\u003cy"`, `"x<y"`},
		{"base_revision", `1e3`, `1000`},
		{"base_revision", `-0`, `0`},
		{"base_revision", `9007199254740993`, `9007199254740993`},
	}
	for _, tc := range cases {
		body := `{"capability":"setMetadataOverrides","idempotency_key":"` + opKey("f3r4") + `","params":{"path":{"item_id":"` +
			item + `"},"body":{"` + tc.field + `":` + tc.raw + `}}}`
		// Een getal zonder grens in het schema: de revisie van een lijst.
		if tc.field == "base_revision" {
			body = `{"capability":"replacePlaylistItems","idempotency_key":"` + opKey("f3r4") + `","params":{"path":{"playlist_id":"` +
				pl + `"},"body":{"item_ids":[],"base_revision":` + tc.raw + `}}}`
		}
		rec := e.do(http.MethodPost, operationsPath, map[string]any{}, asToken(admin.Secret), rawBody(body))
		if rec.Code != http.StatusOK {
			t.Errorf("%s: prepare %d %s", tc.raw, rec.Code, rec.Body.String())
			continue
		}
		op := decodeOp(t, rec)
		// Op de lijn mag "<" als \u003c staan (encoding/json); de waarde telt.
		got := changesOf(t, op.Preview)[tc.field]
		var gotValue, wantValue any
		_ = json.Unmarshal(got.To, &gotValue)
		_ = json.Unmarshal([]byte(tc.want), &wantValue)
		if gotValue != wantValue || (tc.field == "base_revision" && string(got.To) != tc.want) {
			t.Errorf("%s: changes.to = %s, verwacht %s", tc.raw, got.To, tc.want)
		}
		ap := e.do(http.MethodPost, operationsPath+"/"+op.ID+"/approve", map[string]any{"preview_revision": op.PreviewRevision})
		if ap.Code != http.StatusOK {
			t.Errorf("%s: akkoord gaf %d %s", tc.raw, ap.Code, ap.Body.String())
		}
	}
}

// m1: een NUL in een sleutel of waarde slaat jsonb niet op; dat is 400
// session.invalid, geen 500.
func TestG1NulInParamsIsRefused(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	for _, params := range []string{
		`{"body":{"title":"x","visibility\u0000":"everyone"}}`,
		`{"body":{"title":"x","visibility":"everyone\u0000"}}`,
		`{"body":{"title":"x\u0000"}}`,
	} {
		body := `{"capability":"createCollection","idempotency_key":"` + opKey("f3m1") + `","params":` + params + `}`
		rec := e.do(http.MethodPost, operationsPath, map[string]any{}, asToken(admin.Secret), rawBody(body))
		if rec.Code != http.StatusBadRequest || errorCode(t, rec) != "session.invalid" {
			t.Errorf("%s: %d %s", params, rec.Code, rec.Body.String())
		}
		e.record("ErrorEnvelope", http.MethodPost, operationsPath, rec)
	}
}

// Wie de inhoud niet mag lezen, keurt haar niet goed: de neutrale weergave zou
// een blind akkoord zijn. Een nieuwe collectie is van haar voorbereider; een
// andere beheerder krijgt bij approve 404, de voorbereider zelf keurt goed.
func TestG1ApprovalNeedsTheFullView(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.createUser("admin", "beheerder2")
	other := e.loginAs("beheerder2", "een-lang-genoeg-wachtwoord", http.StatusOK)
	const title = "COLLECTIE-VAN-BEHEERDER2"
	op := e.prepareOp("createCollection", map[string]any{"body": map[string]any{"title": title, "visibility": "everyone"}},
		opKey("f3ap"), asUser(other))
	if op.Class != "b" {
		t.Fatalf("klasse %q", op.Class)
	}
	body, got := e.readOp(t, "owner-sessie", op.ID, func(*http.Request) {})
	wantNeutral(t, "owner-sessie", body, got, title)
	rec := e.approveOp(op, http.StatusNotFound)
	if errorCode(t, rec) != "operation.not_found" {
		t.Errorf("approve door een andere beheerder: %s", rec.Body.String())
	}
	e.approveOp(op, http.StatusOK, asUser(other))
}
