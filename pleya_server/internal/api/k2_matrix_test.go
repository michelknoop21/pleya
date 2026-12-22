package api_test

import (
	"context"
	"encoding/hex"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgconn"

	"github.com/edde746/plezy/pleya_server/internal/api"
	"github.com/edde746/plezy/pleya_server/internal/artwork"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/jobs"
)

// De gaten uit securitymatrix K.2 (S15.3) die nog geen test hadden. Welke rij
// waar gedekt is staat in docs/qa/2026-12-22-server-k2-matrix.md; hier staat
// alleen wat een bestaande test liet liggen.

// K rij 3: een beheerder maakt zichzelf geen eigenaar.
//
// Twee grenzen, elk apart gemeten. De handler weigert met een leesbare code, en
// de partiële index houdt een tweede eigenaar tegen als die controle er ooit
// niet is.
func TestAdminCannotPromoteItselfToOwner(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createUserViaAPI("beheerder", "nog-een-lang-wachtwoord", "admin", http.StatusOK)
	token := e.loginAs("beheerder", "nog-een-lang-wachtwoord", http.StatusOK)

	rec := e.do(http.MethodPatch, "/pleya/v1/users/"+admin.ID, map[string]string{"role": "owner"}, asUser(token))
	if rec.Code != http.StatusConflict {
		t.Fatalf("een beheerder die zichzelf eigenaar maakt kreeg %d, verwacht 409: %s", rec.Code, rec.Body.String())
	}
	e.expectCode(rec, api.CodeOwnerImmutable)

	var role string
	if err := e.pool.QueryRow(context.Background(), `SELECT role FROM users WHERE id = $1`, admin.ID).Scan(&role); err != nil {
		t.Fatal(err)
	}
	if role != "admin" {
		t.Fatalf("de rol is na de weigering %q", role)
	}
}

func TestDatabaseRefusesASecondOwner(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())

	_, err := e.pool.Exec(context.Background(), `
		INSERT INTO users (id, username, password_hash, role) VALUES ($1, 'tweede', 'synthetisch', 'owner')`, id.New())
	var pgErr *pgconn.PgError
	if !errors.As(err, &pgErr) || pgErr.Code != "23505" || pgErr.ConstraintName != "users_single_owner_idx" {
		t.Fatalf("een tweede eigenaar werd niet door users_single_owner_idx geweigerd: %v", err)
	}
}

// K rij 5: "elk oud token" na een sleutelrotatie. server_admin_test.go toetst het
// access- en refreshtoken; dit zijn de credentials die ergens anders op leunen:
// het streamtoken op de sleutel, de streamsessie en het API-token op hun sessie.
func TestRotationKillsStreamAndAPICredentials(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	versionID := e.findMovie("Grease").Versions[0].ID
	streamPath := "/pleya/v1/stream/" + versionID

	var streamToken api.StreamToken
	e.decodeInto(e.do(http.MethodPost, "/pleya/v1/auth/stream-token", map[string]string{"version_id": versionID}), &streamToken)
	session, cookie := e.openStreamSession(versionID, http.StatusOK)
	apiToken := e.createToken(map[string]any{"name": "agent", "scope": "admin"}, http.StatusCreated)

	onlyCookie := func(r *http.Request) { withoutAuth(r); r.AddCookie(cookie) }
	probes := []struct {
		name, path string
		opt        func(*http.Request)
	}{
		{"streamtoken", streamPath + "?stream_token=" + streamToken.StreamToken, withoutAuth},
		{"streamsessie", streamPath + "?ss=" + session.StreamSessionID, onlyCookie},
		{"API-token", "/pleya/v1/libraries", asToken(apiToken.Secret)},
	}
	for _, p := range probes {
		if rec := e.do(http.MethodGet, p.path, nil, p.opt); rec.Code != http.StatusOK {
			t.Fatalf("%s werkte al niet vóór de rotatie: %d %s", p.name, rec.Code, rec.Body.String())
		}
	}

	if rec := e.do(http.MethodPost, rotatePath, map[string]string{"confirm": "rotate"}); rec.Code != http.StatusNoContent {
		t.Fatalf("rotatie gaf %d: %s", rec.Code, rec.Body.String())
	}
	for _, p := range probes {
		if rec := e.do(http.MethodGet, p.path, nil, p.opt); rec.Code != http.StatusUnauthorized {
			t.Errorf("%s gaf %d na de rotatie, verwacht 401", p.name, rec.Code)
		}
	}
}

// K rij 5, de "binnen 2 s": een stream die al loopt stopt ook bij een rotatie en
// niet alleen bij het intrekken van zijn eigen sessie. Meting als in
// TestRevocationStopsRunningStreamWithinTwoSeconds.
func TestRotationStopsARunningStreamWithinTwoSeconds(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	versionID := e.findMovie("Grease").Versions[0].ID

	var absPath string
	if err := e.pool.QueryRow(context.Background(), `
		SELECT l.root_path || '/' || f.relative_path
		FROM media_files f JOIN storage_locations l ON l.id = f.storage_location_id
		WHERE f.version_id = $1 AND f.role = 'media' AND f.missing_since IS NULL`, versionID).Scan(&absPath); err != nil {
		t.Fatal(err)
	}
	const size = 8 * 1024 * 1024
	padTo(t, absPath, size)

	srv := httptest.NewServer(e.server.Handler())
	defer srv.Close()
	req, err := http.NewRequest(http.MethodGet, srv.URL+"/pleya/v1/stream/"+versionID, nil)
	if err != nil {
		t.Fatal(err)
	}
	req.Header.Set("Authorization", "Bearer "+e.access)
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		t.Fatal(err)
	}
	defer resp.Body.Close()

	buf := make([]byte, 64*1024)
	total := 0
	for total < 512*1024 {
		n, err := resp.Body.Read(buf)
		total += n
		if err != nil {
			t.Fatalf("de stream stopte al na %d bytes: %v", total, err)
		}
		time.Sleep(60 * time.Millisecond)
	}

	rotatedAt := time.Now()
	if rec := e.do(http.MethodPost, rotatePath, map[string]string{"confirm": "rotate"}); rec.Code != http.StatusNoContent {
		t.Fatalf("rotatie gaf %d: %s", rec.Code, rec.Body.String())
	}
	for time.Since(rotatedAt) < 10*time.Second {
		n, err := resp.Body.Read(buf)
		total += n
		if err != nil {
			break
		}
		time.Sleep(60 * time.Millisecond)
	}
	stoppedAt, ok := e.logs.firstAfter("stream afgebroken; de sessie is ingetrokken", rotatedAt.Add(-time.Second))
	if !ok {
		t.Fatalf("de lopende stream is niet om de rotatie afgebroken (%d bytes gelezen)", total)
	}
	if latency := stoppedAt.Sub(rotatedAt); latency > 2*time.Second {
		t.Fatalf("de lopende stream stopte pas %s na de rotatie", latency)
	}
}

// K rij 7: een cookie vervangt de bearer niet op een schrijvende beheerroute. De
// twee echte cookies van de eigenaar, op de route die K.2 noemt, met een body die
// met een bearer wel werkt.
func TestCookiesCannotCreateALibrary(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())

	_, stream := e.openStreamSession(e.findMovie("Grease").Versions[0].ID, http.StatusOK)
	refresh := refreshCookie(t, e.loginCookieMode("michel", "een-lang-genoeg-wachtwoord", sameOrigin, http.StatusOK))
	if refresh == nil {
		t.Fatal("geen refreshcookie na login")
	}
	body := map[string]any{"title": "Via cookie", "kind": "movies", "root_paths": []string{"/media/via-cookie"}}

	for name, cookie := range map[string]*http.Cookie{"streamsessie-cookie": stream, "refreshcookie": refresh} {
		rec := e.do(http.MethodPost, "/pleya/v1/libraries", body, withoutAuth, withCookie(cookie))
		if rec.Code != http.StatusUnauthorized {
			t.Errorf("POST /libraries met alleen de %s gaf %d, verwacht 401: %s", name, rec.Code, rec.Body.String())
		}
	}
	// Dezelfde aanvraag met de bearer slaagt: de 401 kwam van het credential.
	if rec := e.do(http.MethodPost, "/pleya/v1/libraries", body); rec.Code != http.StatusCreated {
		t.Fatalf("dezelfde body met de bearer gaf %d: %s", rec.Code, rec.Body.String())
	}
}

// K rij 8, de keerzijde: zonder proxyheader, en met een header van een adres dat
// niet vertrouwd is, draagt de streamsessie-cookie geen Secure. Over gewoon HTTP
// zou de browser hem anders weggooien en speelt er niets.
func TestTheStreamSessionCookieIsNotSecureWithoutATrustedProxy(t *testing.T) {
	e := newEnv(t, withTrustedProxies(t, "192.0.2.0/24"))
	e.setup(e.putSetupCode())
	versionID := e.findMovie("Grease").Versions[0].ID

	for name, opt := range map[string]func(*http.Request){
		"vertrouwde proxy zonder header": func(r *http.Request) { r.RemoteAddr = "192.0.2.7:41234" },
		"onvertrouwd adres met header": func(r *http.Request) {
			r.RemoteAddr = "198.51.100.9:41234"
			r.Header.Set("X-Forwarded-Proto", "https")
		},
	} {
		rec := e.do(http.MethodPost, "/pleya/v1/auth/stream-session", map[string]string{"version_id": versionID}, opt)
		if rec.Code != http.StatusOK {
			t.Fatalf("%s: stream-session gaf %d", name, rec.Code)
		}
		found := false
		for _, c := range rec.Result().Cookies() {
			if strings.HasPrefix(c.Name, "pleya_ss_") {
				found = true
				if c.Secure {
					t.Errorf("%s: de streamsessie-cookie draagt Secure", name)
				}
			}
		}
		if !found {
			t.Fatalf("%s: geen streamsessie-cookie", name)
		}
	}
}

// K rij 10: een NUL in een root. De kernel zou het pad op de NUL afkappen, dus
// "/media\x00/../etc" mag nooit als een pad onder /media tellen.
func TestRootWithNULIsRefused(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	lib := e.createLibraryViaAPI(t, "Bestaand", "movies", []string{"/media/bestaand"})

	for _, root := range []string{"/media/a\x00b", "/media\x00", "/media/\x00/etc"} {
		for _, rec := range []*httptest.ResponseRecorder{
			e.do(http.MethodPost, "/pleya/v1/libraries", map[string]any{"title": "NUL", "kind": "movies", "root_paths": []string{root}}),
			e.do(http.MethodPatch, "/pleya/v1/libraries/"+lib.ID, map[string]any{"root_paths": []string{root}}),
		} {
			if rec.Code != http.StatusBadRequest {
				t.Fatalf("root %q gaf %d, verwacht 400: %s", root, rec.Code, rec.Body.String())
			}
			e.expectCode(rec, api.CodeStorageRootNotOffered)
			if reason := refusalDetails(t, rec)["reason"]; reason != "invalid_path" {
				t.Errorf("root %q: reden %v, verwacht invalid_path", root, reason)
			}
		}
	}
}

// noAdminRoute zijn de routes zonder beheerantwoord, met hun reden. De
// geheimenscan hieronder loopt de rest langs. Een nieuwe route staat hier niet,
// dus die moet een rij in de matrix krijgen, een probe in de scan, of een regel
// hier met een reden die in een review te wegen is.
var noAdminRoute = map[string]string{
	"/":                                  "de webbundel",
	"/pleya/v1/":                         "terugval voor een onbekend pad",
	"/mcp":                               "eigen transport: mcp_security_test.go",
	"GET /healthz":                       "publiek",
	"GET /readyz":                        "publiek",
	"GET /pleya/v1/info":                 "publiek",
	"POST /pleya/v1/auth/setup":          "geeft zelf een credential uit",
	"POST /pleya/v1/auth/login":          "geeft zelf een credential uit",
	"POST /pleya/v1/auth/refresh":        "geeft zelf een credential uit",
	"POST /pleya/v1/auth/stream-token":   "geeft zelf een credential uit",
	"POST /pleya/v1/auth/stream-session": "geeft zelf een credential uit",
	"POST /pleya/v1/auth/logout":         "eigen sessie, leeg antwoord",
	"GET /pleya/v1/libraries/{library_id}/items":                          "catalogus",
	"GET /pleya/v1/items/{item_id}":                                       "catalogus",
	"GET /pleya/v1/items/{item_id}/children":                              "catalogus",
	"GET /pleya/v1/search":                                                "catalogus",
	"GET /pleya/v1/hubs/{hub_id}":                                         "catalogus",
	"GET /pleya/v1/artwork/{artwork_id}":                                  "bytes",
	"GET /pleya/v1/subtitles/{subtitle_id}":                               "bytes",
	"GET /pleya/v1/stream/{version_id}":                                   "bytes",
	"POST /pleya/v1/watch-state":                                          "eigen kijkstatus",
	"GET /pleya/v1/watch-state":                                           "eigen kijkstatus",
	"PUT /pleya/v1/users/me/push-installations/{installation_id}":         "eigen toestel",
	"DELETE /pleya/v1/users/me/push-installations/{installation_id}":      "eigen toestel",
	"DELETE /pleya/v1/users/me/push-installations":                        "eigen toestel",
	"POST /pleya/v1/auth/webauthn/registration/options":                   "eigen passkey",
	"POST /pleya/v1/auth/webauthn/registration":                           "eigen passkey",
	"DELETE /pleya/v1/auth/webauthn/credentials/{credential_id}":          "eigen passkey",
	"POST /pleya/v1/management/operations":                                "operations: g1_operations_test.go",
	"GET /pleya/v1/management/operations/{operation_id}":                  "operations: g1_operations_test.go",
	"POST /pleya/v1/management/operations/{operation_id}/approve/options": "operations: g1_operations_test.go",
	"POST /pleya/v1/management/operations/{operation_id}/approve":         "operations: g1_operations_test.go",
	"POST /pleya/v1/management/operations/{operation_id}/execute":         "operations: g1_operations_test.go",
	"POST /pleya/v1/management/operations/{operation_id}/cancel":          "operations: g1_operations_test.go",
}

// K rij 15: geen antwoord van een beheerroute draagt een geheim. De scan loopt de
// beheerprobes uit de matrix langs plus de gebruikers-, sessie- en cacheroutes die
// daar geen rij hebben, en meet daarna aan de routetabel of er iets overbleef.
func TestEveryAdminRouteAnswersWithoutSecrets(t *testing.T) {
	// Met een artworkcache, want zonder antwoorden de cacheroutes alleen een fout.
	e, _ := transcodeEnv(t, 16, func(o *api.Options) {
		resize := artwork.New("ffmpeg", t.TempDir(), o.Logger)
		o.Artwork = resize
		o.Jobs.Register("artwork_cache_purge", func(ctx context.Context, _ jobs.Job) error { return resize.PurgeContext(ctx) })
	})
	pair := e.login("geheimenscan")
	f := newMatrixFixture(e)

	versionID := e.findMovie("Grease").Versions[0].ID
	var streamToken api.StreamToken
	e.decodeInto(e.do(http.MethodPost, "/pleya/v1/auth/stream-token", map[string]string{"version_id": versionID}), &streamToken)
	_, cookie := e.openStreamSession(versionID, http.StatusOK)
	apiToken := e.createToken(map[string]any{"name": "agent", "scope": "admin"}, http.StatusCreated)

	// De sleutel van de testserver, zoals newEnv hem maakt en zoals hij op schijf
	// zou staan.
	key := make([]byte, 32)
	for i := range key {
		key[i] = byte(i + 1)
	}
	forbidden := map[string]string{
		"het wachtwoord uit de DSN":      environmentSecret,
		"de ondertekensleutel":           hex.EncodeToString(key),
		"de wachtzin van de back-ups":    "een-wachtzin-voor-de-testserver",
		"het accesstoken":                pair.AccessToken,
		"het refreshtoken":               pair.RefreshToken,
		"het streamtoken":                streamToken.StreamToken,
		"het geheim van de streamsessie": cookie.Value,
		"het geheim van het API-token":   apiToken.Secret,
		"een wachtwoordhash":             "$argon2id$",
	}
	for what, secret := range forbidden {
		if len(secret) < 8 {
			t.Fatalf("%s is leeg of te kort om op te zoeken: %q", what, secret)
		}
	}

	mux := http.NewServeMux()
	for _, pattern := range e.server.RoutePatterns() {
		mux.Handle(pattern, http.NotFoundHandler())
	}
	scanned := map[string]bool{}
	scan := func(name, method, path string, body any, want int) {
		t.Helper()
		_, pattern := mux.Handler(httptest.NewRequest(method, path, nil))
		rec := e.do(method, path, body, asUser(f.tokens[roleOwner]))
		if rec.Code != want {
			t.Fatalf("%s gaf %d, verwacht %d: %s", name, rec.Code, want, rec.Body.String())
		}
		scanned[pattern] = true
		headers, _ := json.Marshal(rec.Header())
		for what, secret := range forbidden {
			if strings.Contains(rec.Body.String(), secret) || strings.Contains(string(headers), secret) {
				t.Errorf("%s draagt %s", name, what)
			}
		}
	}

	// De hele matrix en niet alleen de rijen van klasse admin: een antwoord dat
	// een lid ook mag zien hoort net zo goed geen geheim te dragen.
	for _, probe := range matrixProbes() {
		if probe.expect[roleOwner] != answers {
			continue
		}
		var body any
		if probe.body != nil {
			body = probe.body(f)
		}
		scan(probe.name, probe.method, probe.path(f), body, probe.ok)
	}

	doomed := e.createUserViaAPI("scandoel", "nog-een-lang-wachtwoord", "member", http.StatusOK)
	session := e.createToken(map[string]any{"name": "scandoel", "scope": "read"}, http.StatusCreated)
	user := "/pleya/v1/users/" + doomed.ID
	for _, c := range []struct {
		method, path string
		body         any
		want         int
	}{
		{http.MethodGet, "/pleya/v1/libraries", nil, http.StatusOK},
		{http.MethodGet, "/pleya/v1/users", nil, http.StatusOK},
		{http.MethodPost, "/pleya/v1/users", map[string]string{"username": "scandoel-2", "password": "nog-een-lang-wachtwoord", "role": "member"}, http.StatusOK},
		{http.MethodPatch, user, map[string]string{"role": "restricted"}, http.StatusOK},
		{http.MethodPut, user + "/permissions", map[string]any{"permissions": []map[string]string{{"library_id": e.libs[0].ID.String(), "permission": "view"}}}, http.StatusOK},
		{http.MethodGet, "/pleya/v1/sessions?user_id=" + doomed.ID, nil, http.StatusOK},
		{http.MethodGet, "/pleya/v1/sessions", nil, http.StatusOK},
		{http.MethodDelete, "/pleya/v1/sessions/" + session.Token.ID, nil, http.StatusNoContent},
		{http.MethodDelete, user, nil, http.StatusNoContent},
		{http.MethodGet, "/pleya/v1/artwork/cache", nil, http.StatusOK},
		{http.MethodDelete, "/pleya/v1/artwork/cache", map[string]string{"confirm": "purge"}, http.StatusAccepted},
		{http.MethodGet, "/pleya/v1/management/capabilities", nil, http.StatusOK},
		{http.MethodGet, "/pleya/v1/management/operations", nil, http.StatusOK},
		{http.MethodGet, "/pleya/v1/auth/webauthn/credentials", nil, http.StatusOK},
	} {
		scan(c.method+" "+c.path, c.method, c.path, c.body, c.want)
	}

	for _, pattern := range e.server.RoutePatterns() {
		if !scanned[pattern] && noAdminRoute[pattern] == "" {
			t.Errorf("route %q is niet op geheimen doorzocht", pattern)
		}
		if scanned[pattern] && noAdminRoute[pattern] != "" {
			t.Errorf("route %q staat ten onrechte in noAdminRoute", pattern)
		}
	}
}

// K rij 16: een ontbrekende confirm telt als een foute. Zonder dit onderscheid zou
// een lege body op een bibliotheek zonder titelcontrole doorlopen.
func TestDeleteLibraryWithoutConfirmKeepsIt(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	lib := e.createLibraryViaAPI(t, "Blijft staan", "movies", []string{"/media/blijft"})

	for name, body := range map[string]any{
		"zonder body":        nil,
		"leeg object":        map[string]string{},
		"confirm is null":    map[string]any{"confirm": nil},
		"confirm is de lege": map[string]string{"confirm": ""},
	} {
		rec := e.do(http.MethodDelete, "/pleya/v1/libraries/"+lib.ID, body)
		if rec.Code != http.StatusConflict {
			t.Fatalf("%s gaf %d, verwacht 409: %s", name, rec.Code, rec.Body.String())
		}
		if code := errorCode(t, rec); code != "library.confirm_mismatch" {
			t.Errorf("%s gaf code %q", name, code)
		}
	}
	var left int
	if err := e.pool.QueryRow(context.Background(), `SELECT count(*) FROM libraries WHERE id = $1`, lib.ID).Scan(&left); err != nil {
		t.Fatal(err)
	}
	if left != 1 {
		t.Fatal("de bibliotheek is weg na een DELETE zonder confirm")
	}
}

// adminMutationsWithoutAudit zijn beheerhandelingen die vandaag geen regel in
// admin_audit schrijven. Dat is geen goedkeuring maar de stand: de test eist er
// nul, zodat hij rood wordt zodra iemand de haak toevoegt en de regel hier weg
// kan.
var adminMutationsWithoutAudit = map[string]string{
	"POST /server/connectivity-check": "een meting, verandert niets",
	"POST /backups":                   "open bevinding S15.3: een back-up maken schrijft geen auditregel",
}

// K rij 22: precies één regel per mutatie. audit_test.go telt achteraf of er
// minstens één staat; een dubbele regel, of een regel van een andere handeling
// die toevallig dezelfde naam draagt, ziet die niet.
//
// De handelingen komen uit de matrix, dus een nieuwe beheerroute doet vanzelf
// mee. Alleen wat werkelijk iets veranderde (2xx) telt; een geweigerde poging
// heeft haar eigen regel en haar eigen tests.
func TestEveryAdminMutationWritesExactlyOneAuditRow(t *testing.T) {
	e, _ := transcodeEnv(t, 16)
	f := newMatrixFixture(e)
	rows := func() int {
		t.Helper()
		var n int
		if err := e.pool.QueryRow(context.Background(), `SELECT count(*) FROM admin_audit`).Scan(&n); err != nil {
			t.Fatal(err)
		}
		return n
	}
	expectRows := func(name string, want int, act func() *httptest.ResponseRecorder) {
		t.Helper()
		before := rows()
		rec := act()
		if rec.Code < 200 || rec.Code > 299 {
			t.Fatalf("%s gaf %d: %s", name, rec.Code, rec.Body.String())
		}
		if got := rows() - before; got != want {
			t.Errorf("%s schreef %d auditregels, verwacht %d", name, got, want)
		}
	}

	measured := 0
	for _, probe := range matrixProbes() {
		if probe.method == http.MethodGet || probe.ok > 299 ||
			probe.expect[roleMember] != refused || probe.expect[roleAdmin] != answers {
			continue
		}
		path := probe.path(f)
		var body any
		if probe.body != nil {
			body = probe.body(f)
		}
		want := 1
		if _, known := adminMutationsWithoutAudit[probe.name]; known {
			want = 0
		}
		measured++
		expectRows(probe.name, want, func() *httptest.ResponseRecorder {
			return e.do(probe.method, path, body, asUser(f.tokens[roleOwner]))
		})
	}
	if measured < 12 {
		t.Fatalf("maar %d mutaties gemeten; de selectie klopt niet meer", measured)
	}

	// Wat in de matrix op zijn bevestiging blijft staan, of geen probe van klasse
	// admin is, hier als geslaagde handeling. Rotatie als laatste: daarna is elke
	// sessie dood.
	lib := e.createLibraryViaAPI(t, "Weg ermee", "movies", []string{"/media/weg-ermee"})
	session := e.createToken(map[string]any{"name": "weg", "scope": "read"}, http.StatusCreated)
	user := e.createUserViaAPI("tijdelijk", "nog-een-lang-wachtwoord", "member", http.StatusOK)
	for _, m := range []struct {
		name, method, path string
		body               any
	}{
		{"deleteLibrary", http.MethodDelete, "/pleya/v1/libraries/" + lib.ID, map[string]string{"confirm": "Weg ermee"}},
		{"revokeSession", http.MethodDelete, "/pleya/v1/sessions/" + session.Token.ID, nil},
		{"createUser", http.MethodPost, "/pleya/v1/users", map[string]string{"username": "nog-een", "password": "nog-een-lang-wachtwoord", "role": "member"}},
		{"updateUser", http.MethodPatch, "/pleya/v1/users/" + user.ID, map[string]string{"role": "admin", "password": "weer-een-lang-wachtwoord"}},
		{"setPermissions", http.MethodPut, "/pleya/v1/users/" + user.ID + "/permissions", map[string]any{"permissions": []map[string]string{{"library_id": e.libs[0].ID.String(), "permission": "view"}, {"library_id": e.libs[1].ID.String(), "permission": "view"}}}},
		{"deleteUser", http.MethodDelete, "/pleya/v1/users/" + user.ID, nil},
		{"rotateSigningKey", http.MethodPost, rotatePath, map[string]string{"confirm": "rotate"}},
	} {
		expectRows(m.name, 1, func() *httptest.ResponseRecorder { return e.do(m.method, m.path, m.body) })
	}
}
