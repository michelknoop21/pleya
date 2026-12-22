package api_test

import (
	"encoding/json"
	"net/http"
	"strings"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/api"
	"github.com/edde746/plezy/pleya_server/internal/id"
)

// Review van #745: params tegen het schema van de route (I1), elk voorstel
// noemt zijn doel (I4) en id's in een body krijgen een naam (I3).

func previewOf(t *testing.T, op api.OperationWire) api.OperationPreviewWire {
	t.Helper()
	var p api.OperationPreviewWire
	if err := json.Unmarshal(op.Preview, &p); err != nil {
		t.Fatalf("preview onleesbaar: %v: %s", err, op.Preview)
	}
	return p
}

// labelFor geeft het label van een resource, of een lege tekst.
func labelFor(p api.OperationPreviewWire, kind, rid string) string {
	for _, res := range p.Resources {
		if res.Kind == kind && res.ID == rid {
			return res.Label
		}
	}
	return ""
}

func (e *env) seedHistory(t *testing.T, user, item id.ID) string {
	t.Helper()
	entry := id.New()
	if _, err := e.pool.Exec(t.Context(), `
		INSERT INTO play_history (id, user_id, item_id, session_id, started_at, last_event_at, start_position_ms, end_position_ms)
		VALUES ($1, $2, $3, $4, now(), now(), 0, 1000)`, entry, user, item, entry.String()); err != nil {
		t.Fatal(err)
	}
	return entry.String()
}

// prepareRaw stuurt een voorbereiding en geeft het antwoord ongezien terug.
func (e *env) prepareRaw(capability string, params any, opts ...func(*http.Request)) (int, string) {
	e.t.Helper()
	rec := e.do(http.MethodPost, operationsPath, map[string]any{
		"capability": capability, "params": params, "idempotency_key": opKey("f5"),
	}, opts...)
	return rec.Code, rec.Body.String()
}

// I1: een veld dat de route niet kent komt niet in een voorstel, ook niet als de
// route haar body helemaal niet leest.
func TestG1PrepareRefusesParamsTheRouteIgnores(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.enableSecureContext()
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	agent := asToken(admin.Secret)
	lib := map[string]any{"library_id": e.libs[0].ID.String()}
	user := map[string]any{"id": e.createUser("member", "lid").String()}

	for name, tc := range map[string]struct {
		capability string
		params     map[string]any
	}{
		"clearHistory met een filter":       {"clearHistory", map[string]any{"body": map[string]any{"alleen_ouder_dan": "2020-01-01"}}},
		"clearHistory met een lege body":    {"clearHistory", map[string]any{"body": map[string]any{}}},
		"clearHistory met een query":        {"clearHistory", map[string]any{"query": map[string]any{"before": "2020-01-01"}}},
		"emptyLibraryTrash als proef":       {"emptyLibraryTrash", map[string]any{"path": lib, "body": map[string]any{"proefdraaien": "ja"}}},
		"startScan met een body":            {"startScan", map[string]any{"path": lib, "body": map[string]any{"diep": true}}},
		"updateUser met een extra veld":     {"updateUser", map[string]any{"path": user, "body": map[string]any{"role": "admin", "tijdelijk": true}}},
		"updateUser met een onbekende rol":  {"updateUser", map[string]any{"path": user, "body": map[string]any{"role": "baas"}}},
		"setUserPermissions, genest veld":   {"setUserPermissions", map[string]any{"path": user, "body": map[string]any{"permissions": []any{map[string]any{"library_id": e.libs[0].ID.String(), "permission": "manage", "tot": "morgen"}}}}},
		"setUserPermissions, verkeerd type": {"setUserPermissions", map[string]any{"path": user, "body": map[string]any{"permissions": "geen"}}},
	} {
		code, body := e.prepareRaw(tc.capability, tc.params, agent)
		if code != http.StatusBadRequest || !strings.Contains(body, "session.invalid") {
			t.Errorf("%s: %d %s", name, code, body)
		}
	}
	var n int
	if err := e.pool.QueryRow(t.Context(), `SELECT count(*) FROM management_operations`).Scan(&n); err != nil || n != 0 {
		t.Errorf("er staan %d operations (%v), verwacht 0", n, err)
	}
	if code, body := e.prepareRaw("clearHistory", map[string]any{}, agent); code != http.StatusOK {
		t.Errorf("clearHistory zonder params: %d %s", code, body)
	}
}

// I1: uitvoeren stuurt precies wat getoetst en getoond is. Wijken de opgeslagen
// params af van wat goedgekeurd is, dan loopt de route niet: een getoonde waarde
// geeft 409, en iets wat de preview niet toont een mislukte operation.
func TestG1ExecuteSendsOnlyTheCheckedParams(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	agent := asToken(admin.Secret)
	swap := func(op api.OperationWire, path, value string) {
		t.Helper()
		if _, err := e.pool.Exec(t.Context(), `UPDATE management_operations SET params = jsonb_set(params, $2::text[], $3::jsonb) WHERE id = $1`,
			op.ID, path, value); err != nil {
			t.Fatal(err)
		}
	}
	shown := e.prepareOp("createLibrary", libraryParams("Getoond"), opKey("f5x"), agent)
	e.approveOp(shown, http.StatusOK)
	swap(shown, "{body,title}", `"Verwisseld"`)
	e.executeOp(shown, http.StatusConflict, agent)

	hidden := e.prepareOp("createLibrary", libraryParams("Verborgen"), opKey("f5y"), agent)
	e.approveOp(hidden, http.StatusOK)
	swap(hidden, "{query}", `{"force":true}`)
	done := decodeOp(t, e.executeOp(hidden, http.StatusOK, agent))
	if done.State != "failed" || !strings.Contains(string(done.Outcome), "session.invalid") {
		t.Errorf("verborgen params liepen door: %s, %s", done.State, done.Outcome)
	}
	for _, title := range []string{"Getoond", "Verwisseld", "Verborgen"} {
		if e.countLibraries(title) != 0 {
			t.Errorf("%s is toch gemaakt", title)
		}
	}
}

// I4: een geschiedenisregel en een download noemen hun titel, en een regel van
// een ander is niet te onderscheiden van een die niet bestaat.
func TestG1PreviewNamesTheRowItDeletes(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	movie := e.findMovie("Grease")
	movieID, _ := id.Parse(movie.ID)
	libID, _ := id.Parse(e.libraryID("movies"))
	lid, ander := e.createUser("member", "lid"), e.createUser("member", "ander")
	e.grantLibrary(lid, libID, "download")
	e.grantLibrary(ander, libID, "download")
	asLid, asAnder := asUser(e.tokenFor(lid)), asUser(e.tokenFor(ander))
	entry := e.seedHistory(t, lid, movieID)
	rec := e.do(http.MethodPost, "/pleya/v1/downloads", map[string]any{"item_id": movie.ID}, asLid)
	download := fix3ID(t, rec.Body.Bytes())

	for _, tc := range []struct{ capability, param, rid, summary, when string }{
		{"deleteHistoryEntry", "history_id", entry, "Haal één regel over " + movie.Title + " uit je kijkgeschiedenis.", "ended_at"},
		{"deleteDownload", "download_id", download, "Verwijder de klaargezette download van " + movie.Title + ".", "created_at"},
	} {
		path := func(rid string) map[string]any { return map[string]any{"path": map[string]any{tc.param: rid}} }
		op := e.prepareOp(tc.capability, path(tc.rid), opKey("f5r"), asLid)
		p := previewOf(t, op)
		if p.Summary != tc.summary || labelFor(p, "item", movie.ID) != movie.Title {
			t.Errorf("%s: %s", tc.capability, op.Preview)
		}
		change := changesOf(t, op.Preview)[tc.param]
		if string(change.To) != "null" || !strings.Contains(string(change.From), tc.when) {
			t.Errorf("%s: de regel zelf staat niet in de preview: %s", tc.capability, op.Preview)
		}
		// Een ander, met dezelfde rechten op de bibliotheek, krijgt voor dit id
		// en voor een verzonnen id hetzelfde antwoord.
		codeA, bodyA := e.prepareRaw(tc.capability, path(tc.rid), asAnder)
		codeB, bodyB := e.prepareRaw(tc.capability, path(id.New().String()), asAnder)
		if codeA != http.StatusNotFound || codeA != codeB || bodyA != bodyB || strings.Contains(bodyA, movie.Title) {
			t.Errorf("%s verraadt een regel van een ander: %d %s tegen %d %s", tc.capability, codeA, bodyA, codeB, bodyB)
		}
		// Zonder recht op de bibliotheek geen titel, wel een eerlijke zin.
		e.revokeLibrary(lid, libID)
		text, _ := e.readOp(t, "lid zonder recht", op.ID, asLid)
		if strings.Contains(text, movie.Title) || !strings.Contains(text, "niet bij naam noemen") {
			t.Errorf("%s zonder recht: %s", tc.capability, text)
		}
		e.grantLibrary(lid, libID, "download")
		// Verdwijnt de regel, dan klopt de preview niet meer.
		if tc.capability == "deleteHistoryEntry" {
			if _, err := e.pool.Exec(t.Context(), `DELETE FROM play_history WHERE id = $1`, entry); err != nil {
				t.Fatal(err)
			}
			e.approveOp(op, http.StatusConflict, asLid)
			continue
		}
		e.approveOp(op, http.StatusOK, asLid)
		if done := decodeOp(t, e.executeOp(op, http.StatusOK, asLid)); done.State != "executed" || !strings.Contains(string(done.Preview), movie.Title) {
			t.Errorf("na uitvoeren: %s %s", done.State, done.Preview)
		}
	}
}

// I4: een omzetsessie noemt titel en gebruiker, en een lid leert niet of een
// sessie bestaat.
func TestG1PreviewNamesTheTranscodeSession(t *testing.T) {
	e, _ := transcodeEnv(t, 2)
	movie := e.findMovie("Grease")
	session := *e.transcodePlan(movie.ID).SessionID
	path := func(rid string) map[string]any { return map[string]any{"path": map[string]any{"session_id": rid}} }
	op := e.prepareOp("stopTranscodeSession", path(session), opKey("f5t"))
	p := previewOf(t, op)
	if !strings.Contains(p.Summary, movie.Title) || len(p.Resources) != 2 || p.Resources[1].Kind != "user" || !strings.Contains(p.Summary, p.Resources[1].Label) {
		t.Errorf("preview: %s", op.Preview)
	}
	if code, body := e.prepareRaw("stopTranscodeSession", path(id.New().String())); code != http.StatusNotFound {
		t.Errorf("onbekende sessie: %d %s", code, body)
	}
	member := asUser(e.tokenFor(e.createUser("member", "lid")))
	codeA, bodyA := e.prepareRaw("stopTranscodeSession", path(session), member)
	codeB, bodyB := e.prepareRaw("stopTranscodeSession", path(id.New().String()), member)
	if codeA != http.StatusNotFound || codeA != codeB || bodyA != bodyB {
		t.Errorf("een lid leert of de sessie bestaat: %d %s tegen %d %s", codeA, bodyA, codeB, bodyB)
	}
}

// I4: een item dat niet bestaat en een item dat het lid niet mag lezen geven
// woord voor woord dezelfde preview, op het id na.
func TestG1UnknownAndUnreadableTargetsReadTheSame(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	movie := e.findMovie("Grease")
	member := asUser(e.tokenFor(e.createUser("member", "lid")))
	unknown := id.New().String()
	for _, capability := range []string{"setFavorite", "createDownload", "removePlaylistItem", "addPlaylistItems"} {
		pl := fix3ID(t, e.do(http.MethodPost, "/pleya/v1/playlists", map[string]any{"title": "Lijst"}, member).Body.Bytes())
		preview := func(item string) string {
			params := map[string]any{
				"setFavorite":        map[string]any{"path": map[string]any{"item_id": item}},
				"createDownload":     map[string]any{"body": map[string]any{"item_id": item}},
				"removePlaylistItem": map[string]any{"path": map[string]any{"playlist_id": pl, "item_id": item}},
				"addPlaylistItems":   map[string]any{"path": map[string]any{"playlist_id": pl}, "body": map[string]any{"item_ids": []string{item}}},
			}[capability].(map[string]any)
			op := e.prepareOp(capability, params, opKey("f5u"), member)
			if strings.Contains(string(op.Preview), movie.Title) {
				t.Errorf("%s toont de titel: %s", capability, op.Preview)
			}
			if capability != "addPlaylistItems" && !strings.Contains(previewOf(t, op).Summary, "niet bij naam noemen") {
				t.Errorf("%s zegt niet dat het doel onbekend is: %s", capability, op.Preview)
			}
			return strings.ReplaceAll(string(op.Preview), item, "ID")
		}
		if a, b := preview(movie.ID), preview(unknown); a != b {
			t.Errorf("%s onderscheidt onleesbaar van onbekend:\n%s\n%s", capability, a, b)
		}
	}
}

// I3: bibliotheken bij rechten, titels bij een lijst en gebruikers bij delen
// krijgen een naam, langs dezelfde leesregel als elke andere resource.
func TestG1PreviewNamesTheIDsInTheBody(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.enableSecureContext()
	movie := e.findMovie("Grease")
	libID, _ := id.Parse(e.libraryID("movies"))
	lid := e.createUser("member", "lid")
	e.grantLibrary(lid, libID, "view")
	other := e.libs[0].ID
	title := e.libs[0].Title
	if other == libID {
		other, title = e.libs[1].ID, e.libs[1].Title
	}

	perms := previewOf(t, e.prepareOp("setUserPermissions", map[string]any{"path": map[string]any{"id": lid.String()},
		"body": map[string]any{"permissions": []any{map[string]any{"library_id": other.String(), "permission": "manage"}}}}, opKey("f5b")))
	// De nieuwe bibliotheek uit de body, en die van nu uit from.
	if labelFor(perms, "library", other.String()) != title || labelFor(perms, "library", libID.String()) == "" || labelFor(perms, "library", libID.String()) == "library" {
		t.Errorf("bibliotheken zonder naam: %+v", perms.Resources)
	}

	as := asUser(e.tokenFor(lid))
	pl := fix3ID(t, e.do(http.MethodPost, "/pleya/v1/playlists", map[string]any{"title": "Lijst"}, as).Body.Bytes())
	params := map[string]any{"path": map[string]any{"playlist_id": pl}, "body": map[string]any{"item_ids": []string{movie.ID, movie.ID}}}
	for _, capability := range []string{"addPlaylistItems", "replacePlaylistItems"} {
		op := e.prepareOp(capability, params, opKey("f5c"), as)
		p := previewOf(t, op)
		if labelFor(p, "item", movie.ID) != movie.Title || len(p.Resources) != 2 || !strings.Contains(p.Summary, "Lijst") {
			t.Errorf("%s: %s", capability, op.Preview)
		}
		// Vervalt het recht, dan verdwijnt de titel uit dezelfde operation.
		e.revokeLibrary(lid, libID)
		if text, _ := e.readOp(t, "lid zonder recht", op.ID, as); strings.Contains(text, movie.Title) {
			t.Errorf("%s toont de titel zonder recht: %s", capability, text)
		}
		e.grantLibrary(lid, libID, "view")
		// Het akkoord houdt: de namen horen niet bij de revisie.
		if capability == "addPlaylistItems" {
			e.approveOp(op, http.StatusOK, as)
		}
	}

	shared := previewOf(t, e.prepareOp("createCollection", map[string]any{"body": map[string]any{
		"title": "Samen", "visibility": "users", "shared_with": []string{lid.String()}}}, opKey("f5d")))
	if labelFor(shared, "user", lid.String()) != "lid" {
		t.Errorf("gebruiker zonder naam: %+v", shared.Resources)
	}
}
