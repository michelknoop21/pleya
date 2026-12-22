package api_test

import (
	"fmt"
	"net/http"
	"strings"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/id"
)

// Herreview van #745: id's in één vorm (R1), de rechtencache van de weergave
// (R2) en een bibliotheek die twee keer in de rechten staat (R8).

// R1: een id in hoofdletters geeft hetzelfde voorstel als het gewone id, met de
// naam erbij, en voert ook hetzelfde uit.
func TestG1UppercaseIDsBecomeCanonical(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.enableSecureContext()
	lid := e.createUser("member", "lid")
	lib := e.libs[0]
	rights := func(user, library string) map[string]any {
		return map[string]any{"path": map[string]any{"id": user}, "body": map[string]any{
			"permissions": []any{map[string]any{"library_id": library, "permission": "manage"}}}}
	}
	upper := e.prepareOp("setUserPermissions", rights(strings.ToUpper(lid.String()), strings.ToUpper(lib.ID.String())), opKey("f6a"))
	lower := e.prepareOp("setUserPermissions", rights(lid.String(), lib.ID.String()), opKey("f6b"))
	if string(upper.Preview) != string(lower.Preview) || upper.ParamsHash != lower.ParamsHash {
		t.Errorf("hoofdletters geven een ander voorstel:\n%s\n%s", upper.Preview, lower.Preview)
	}
	if to := string(changesOf(t, upper.Preview)["permissions"].To); !strings.Contains(to, lib.ID.String()) {
		t.Errorf("het id in changes is niet dat van de resource: %s", to)
	}

	movie := e.findMovie("Grease")
	pl := fix3ID(t, e.do(http.MethodPost, "/pleya/v1/playlists", map[string]any{"title": "Lijst"}).Body.Bytes())
	op := e.prepareOp("addPlaylistItems", map[string]any{"path": map[string]any{"playlist_id": strings.ToUpper(pl)},
		"body": map[string]any{"item_ids": []string{strings.ToUpper(movie.ID)}}}, opKey("f6c"))
	if labelFor(previewOf(t, op), "item", movie.ID) != movie.Title || strings.Contains(string(op.Preview), strings.ToUpper(movie.ID)) {
		t.Errorf("titel zonder naam: %s", op.Preview)
	}
	e.approveOp(op, http.StatusOK)
	if done := decodeOp(t, e.executeOp(op, http.StatusOK)); done.State != "executed" {
		t.Fatalf("uitvoeren: %s %s", done.State, done.Outcome)
	}
	var n int
	if err := e.pool.QueryRow(t.Context(), `SELECT count(*) FROM playlist_items WHERE playlist_id = $1 AND item_id = $2`, pl, movie.ID).Scan(&n); err != nil || n != 1 {
		t.Errorf("%d keer in de lijst (%v), verwacht 1", n, err)
	}
}

// R2: het tweede en derde item uit een bibliotheek krijgen hun leesrecht uit de
// cache van de weergave. Die mag van een weigering geen toestemming maken.
func TestG1EveryUnreadableTitleOfOneLibraryStaysHidden(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	rows, err := e.pool.Query(t.Context(), `SELECT id, title FROM media_items WHERE library_id =
		(SELECT library_id FROM media_items GROUP BY 1 HAVING count(*) > 2 ORDER BY 1 LIMIT 1) ORDER BY id LIMIT 3`)
	if err != nil {
		t.Fatal(err)
	}
	defer rows.Close()
	var ids, titles []string
	for rows.Next() {
		var itemID id.ID
		var title string
		if err := rows.Scan(&itemID, &title); err != nil {
			t.Fatal(err)
		}
		ids, titles = append(ids, itemID.String()), append(titles, title)
	}
	if err := rows.Err(); err != nil || len(ids) != 3 {
		t.Fatalf("%d items uit één bibliotheek (%v), verwacht 3", len(ids), err)
	}
	member := asUser(e.tokenFor(e.createUser("member", "lid")))
	pl := fix3ID(t, e.do(http.MethodPost, "/pleya/v1/playlists", map[string]any{"title": "L"}, member).Body.Bytes())
	op := e.prepareOp("addPlaylistItems", map[string]any{"path": map[string]any{"playlist_id": pl},
		"body": map[string]any{"item_ids": ids}}, opKey("f6d"), member)
	for i, itemID := range ids {
		if label := labelFor(previewOf(t, op), "item", itemID); label != "item" || strings.Contains(string(op.Preview), `"`+titles[i]+`"`) {
			t.Errorf("%s lekt als %q: %s", titles[i], label, op.Preview)
		}
	}
}

// R2: hoogstens 500 id's krijgen een naam; de rest blijft in changes. Een body
// van 8 KiB haalt die grens niet, de huidige rechten van een gebruiker wel.
func TestG1NamesAtMostFiveHundredIDs(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.enableSecureContext()
	lid := e.createUser("member", "lid")
	for i := range 501 {
		libID := id.New()
		if _, err := e.pool.Exec(t.Context(), `INSERT INTO libraries (id, slug, title, kind) VALUES ($1, $2, $3, 'movies')`,
			libID, fmt.Sprintf("b%d", i), fmt.Sprintf("Bibliotheek %d", i)); err != nil {
			t.Fatal(err)
		}
		e.grantLibrary(lid, libID, "view")
	}
	op := e.prepareOp("setUserPermissions", map[string]any{"path": map[string]any{"id": lid.String()},
		"body": map[string]any{"permissions": []any{}}}, opKey("f6e"))
	if n := len(previewOf(t, op).Resources); n != 501 {
		t.Errorf("%d resources, verwacht de gebruiker en 500 bibliotheken", n)
	}
	if n := strings.Count(string(changesOf(t, op.Preview)["permissions"].From), "library_id"); n != 501 {
		t.Errorf("%d rechten in changes, verwacht 501", n)
	}
}

// R2: een geschiedenisregel noemt het toestel waarop gekeken is.
func TestG1HistoryRowNamesTheDevice(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	itemID, _ := id.Parse(e.findMovie("Grease").ID)
	var user, session id.ID
	if err := e.pool.QueryRow(t.Context(), `UPDATE sessions SET device_name = 'Woonkamer' RETURNING user_id, id`).Scan(&user, &session); err != nil {
		t.Fatal(err)
	}
	entry := e.seedHistory(t, user, itemID)
	if _, err := e.pool.Exec(t.Context(), `UPDATE play_history SET auth_session_id = $2 WHERE id = $1`, entry, session); err != nil {
		t.Fatal(err)
	}
	op := e.prepareOp("deleteHistoryEntry", map[string]any{"path": map[string]any{"history_id": entry}}, opKey("f6f"))
	if from := string(changesOf(t, op.Preview)["history_id"].From); !strings.Contains(from, "Woonkamer") {
		t.Errorf("geen toestel in %s", from)
	}
}

// R8: twee rechten voor één bibliotheek is 400, bij voorbereiden en op de route
// zelf, ook als het id de tweede keer anders gespeld is.
func TestG1RefusesTheSameLibraryTwice(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.enableSecureContext()
	lid := e.createUser("member", "lid")
	lib := e.libs[0].ID
	e.grantLibrary(lid, lib, "view")
	for _, second := range []string{lib.String(), strings.ToUpper(lib.String())} {
		body := map[string]any{"permissions": []any{
			map[string]any{"library_id": lib.String(), "permission": "view"},
			map[string]any{"library_id": second, "permission": "manage"},
		}}
		code, answer := e.prepareRaw("setUserPermissions", map[string]any{"path": map[string]any{"id": lid.String()}, "body": body})
		if code != http.StatusBadRequest || !strings.Contains(answer, "session.invalid") {
			t.Errorf("voorbereiden: %d %s", code, answer)
		}
		rec := e.do(http.MethodPut, "/pleya/v1/users/"+lid.String()+"/permissions", body)
		if rec.Code != http.StatusBadRequest {
			t.Errorf("route: %d %s", rec.Code, rec.Body.String())
		}
		e.record("ErrorEnvelope", http.MethodPut, "/pleya/v1/users/{id}/permissions", rec)
	}
	var now string
	if err := e.pool.QueryRow(t.Context(), `SELECT permission FROM library_permissions WHERE user_id = $1`, lid).Scan(&now); err != nil || now != "view" {
		t.Errorf("het recht is nu %q (%v), verwacht view", now, err)
	}
}
