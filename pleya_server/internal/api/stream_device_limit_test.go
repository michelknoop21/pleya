package api_test

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/api"
	"github.com/edde746/plezy/pleya_server/internal/auth"
	"github.com/edde746/plezy/pleya_server/internal/id"
)

// De grens voor streams telt toestellen die kijken (S14.8). De nummers in de
// commentaren zijn de controles uit hoofdstuk 14 van het venstervoorstel.

// viewer is één login-sessie: een toestel, of een van de login-sessies van een
// toestel.
type viewer struct {
	access string
	sid    id.ID
}

func (v viewer) as() func(*http.Request) { return asUser(v.access) }

// device maakt een login-sessie voor de gebruiker. Een lege deviceID geeft een
// sessie zonder device_id, zoals een client zonder die capability.
func (e *env) device(userID id.ID, deviceID string) viewer {
	e.t.Helper()
	var device *string
	if deviceID != "" {
		device = &deviceID
	}
	sid, err := e.auth.CreateSession(context.Background(), userID, device, "test device", time.Now().UTC())
	if err != nil {
		e.t.Fatal(err)
	}
	access, _, err := e.signer.Mint(userID.String(), sid.String(), auth.TokenAccess, 15*time.Minute, "")
	if err != nil {
		e.t.Fatal(err)
	}
	return viewer{access: access, sid: sid}
}

// openAs vraagt een streamsessie aan namens een toestel.
func (e *env) openAs(v viewer, versionID string, want int) (api.StreamSession, *http.Cookie, *httptest.ResponseRecorder) {
	e.t.Helper()
	rec := e.do(http.MethodPost, "/pleya/v1/auth/stream-session", map[string]string{"version_id": versionID}, v.as())
	if rec.Code != want {
		e.t.Fatalf("stream-session gaf %d, wil %d: %s", rec.Code, want, rec.Body.String())
	}
	if want != http.StatusOK {
		return api.StreamSession{}, nil, rec
	}
	var session api.StreamSession
	if err := json.Unmarshal(rec.Body.Bytes(), &session); err != nil {
		e.t.Fatalf("antwoord onleesbaar: %v", err)
	}
	for _, c := range rec.Result().Cookies() {
		if c.Name == auth.StreamCookiePrefix+session.StreamSessionID {
			return session, c, rec
		}
	}
	e.t.Fatalf("geen cookie voor %s", session.StreamSessionID)
	return session, nil, rec
}

// restStream zet het laatste gebruik van een sessie terug in de tijd, in de
// database en in het geheugen, alsof hij zo lang niet is aangemaakt of gebruikt.
func (e *env) restStream(sessionID string, ago time.Duration) {
	e.t.Helper()
	at := time.Now().UTC().Add(-ago)
	if _, err := e.pool.Exec(context.Background(), `
		UPDATE stream_sessions SET created_at = $2,
			last_used_at = CASE WHEN last_used_at IS NULL THEN NULL ELSE $2::timestamptz END
		WHERE id = $1`, sessionID, at); err != nil {
		e.t.Fatal(err)
	}
	use := e.auth.StreamUse()
	if _, ok := use.Last(id.MustParse(sessionID)); ok {
		use.Mark(id.MustParse(sessionID), at)
	}
}

// streamCode haalt de bron op met de sessie en zijn cookie.
func (e *env) streamCode(versionID, sessionID string, cookie *http.Cookie) int {
	e.t.Helper()
	return e.do(http.MethodGet, "/pleya/v1/stream/"+versionID+"?ss="+sessionID, nil, withoutAuth, withCookie(cookie)).Code
}

// liveStreamSessions telt de levende sessies van één login-sessie.
func (e *env) liveStreamSessions(sid id.ID) int {
	e.t.Helper()
	var n int
	if err := e.pool.QueryRow(context.Background(),
		`SELECT count(*) FROM stream_sessions WHERE session_id = $1 AND revoked_at IS NULL AND expires_at > now()`,
		sid).Scan(&n); err != nil {
		e.t.Fatal(err)
	}
	return n
}

func (e *env) streamSessionAlive(sessionID string) bool {
	e.t.Helper()
	var alive bool
	if err := e.pool.QueryRow(context.Background(),
		`SELECT EXISTS (SELECT 1 FROM stream_sessions WHERE id = $1 AND revoked_at IS NULL AND expires_at > now())`,
		sessionID).Scan(&alive); err != nil {
		e.t.Fatal(err)
	}
	return alive
}

func limitDetails(t *testing.T, rec *httptest.ResponseRecorder) (active, limit int) {
	t.Helper()
	var envelope struct {
		Error struct {
			Code    string `json:"code"`
			Details struct {
				Active int `json:"active"`
				Limit  int `json:"limit"`
			} `json:"details"`
		} `json:"error"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &envelope); err != nil {
		t.Fatalf("fout onleesbaar: %v: %s", err, rec.Body.String())
	}
	if envelope.Error.Code != "session.stream_session_limit" {
		t.Fatalf("code is %q", envelope.Error.Code)
	}
	return envelope.Error.Details.Active, envelope.Error.Details.Limit
}

func (e *env) streamLimit(n int) {
	e.t.Helper()
	e.patchSettings(map[string]any{"max_stream_sessions": n}, http.StatusOK)
}

// lockStreamSession houdt de rij van een sessie vast zoals een verlenging die
// net loopt: een schrijfactie in een transactie die nog niet is vastgelegd. De
// teruggegeven functie laat hem los (met of zonder vastleggen).
func (e *env) lockStreamSession(sessionID string, usedAt time.Time) func(commit bool) {
	e.t.Helper()
	tx, err := e.pool.Begin(context.Background())
	if err != nil {
		e.t.Fatal(err)
	}
	if _, err := tx.Exec(context.Background(),
		`UPDATE stream_sessions SET last_used_at = $2 WHERE id = $1`, sessionID, usedAt); err != nil {
		e.t.Fatal(err)
	}
	var once sync.Once
	release := func(commit bool) {
		once.Do(func() {
			if commit {
				_ = tx.Commit(context.Background())
			} else {
				_ = tx.Rollback(context.Background())
			}
		})
	}
	e.t.Cleanup(func() { release(false) })
	return release
}

// Controle 1 en 22: de volgende titel op hetzelfde toestel krijgt haar sessie
// terwijl de vorige nog in gebruik is, ook op grens 1, en de vorige opent nog.
// Dit is de melding waar het venster om begon. Met de oude telling (sessies per
// subject) is de tweede aanvraag een 429.
func TestStreamLimitNextTitleOnTheSameDevice(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	grease := e.findMovie("Grease").Versions[0].ID
	matrix := e.findMovie("The Matrix").Versions[0].ID
	e.streamLimit(1)

	tv := e.device(e.ownerID(), "tv")
	first, firstCookie, _ := e.openAs(tv, grease, http.StatusOK)
	e.openAs(tv, matrix, http.StatusOK)

	if code := e.streamCode(grease, first.StreamSessionID, firstCookie); code != http.StatusOK {
		t.Fatalf("de vorige sessie gaf %d na het openen van de volgende titel", code)
	}
}

// Controle 2 en 18: een ander toestel kijkt, ook als het zijn sessie net heeft
// aangemaakt en nog niets heeft opgehaald. De weigering beëindigt niets en
// details.active komt uit de telling.
func TestStreamLimitRefusesWhileAnotherDeviceWatches(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	e.streamLimit(1)

	tv := e.device(e.ownerID(), "tv")
	phone := e.device(e.ownerID(), "phone")
	session, cookie, _ := e.openAs(tv, version, http.StatusOK)

	_, _, rec := e.openAs(phone, version, http.StatusTooManyRequests)
	if active, limit := limitDetails(t, rec); active != 1 || limit != 1 {
		t.Fatalf("details zijn active=%d limit=%d, wil 1 en 1", active, limit)
	}
	if !e.streamSessionAlive(session.StreamSessionID) {
		t.Fatal("de weigering heeft de sessie van het andere toestel beëindigd")
	}
	if code := e.streamCode(version, session.StreamSessionID, cookie); code != http.StatusOK {
		t.Fatalf("het toestel dat kijkt gaf %d na de weigering", code)
	}
}

// Controle 3: na drie minuten rust maakt het andere toestel plaats, en zijn
// sessies openen niets meer. Eén seconde eerder nog niet.
func TestStreamLimitRestingDeviceMakesRoom(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	e.streamLimit(1)

	tv := e.device(e.ownerID(), "tv")
	phone := e.device(e.ownerID(), "phone")
	session, cookie, _ := e.openAs(tv, version, http.StatusOK)
	if code := e.streamCode(version, session.StreamSessionID, cookie); code != http.StatusOK {
		t.Fatalf("stream gaf %d", code)
	}

	e.restStream(session.StreamSessionID, 2*time.Minute+50*time.Second)
	e.openAs(phone, version, http.StatusTooManyRequests)

	e.restStream(session.StreamSessionID, auth.StreamRestAfter+time.Second)
	e.openAs(phone, version, http.StatusOK)
	if code := e.streamCode(version, session.StreamSessionID, cookie); code != http.StatusUnauthorized {
		t.Fatalf("de sessie van het vrijgemaakte toestel gaf %d, wil 401", code)
	}
	if _, ok := e.auth.StreamUse().Last(id.MustParse(session.StreamSessionID)); ok {
		t.Fatal("de beëindigde sessie staat nog in het geheugen")
	}
}

// flushProbe is een ResponseWriter die bij de eerste schrijfactie het gebruik in
// het geheugen terugzet in de tijd en bij elke Flush noteert wat er dan staat.
type flushProbe struct {
	*httptest.ResponseRecorder
	onFirstWrite func()
	onFlush      func()
	wrote        bool
}

func (p *flushProbe) Write(b []byte) (int, error) {
	if !p.wrote {
		p.wrote = true
		if p.onFirstWrite != nil {
			p.onFirstWrite()
		}
	}
	return p.ResponseRecorder.Write(b)
}

func (p *flushProbe) Flush() {
	if p.onFlush != nil {
		p.onFlush()
	}
}

// Controle 4: elk verstuurd blok van een lopend antwoord is gebruik. Een sessie
// met een oude last_used_at waarop nog bytes gaan telt daardoor als in gebruik;
// staat het antwoord drie minuten stil, dan niet meer.
func TestStreamLimitSentBlocksCountAsUse(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	e.streamLimit(1)

	tv := e.device(e.ownerID(), "tv")
	phone := e.device(e.ownerID(), "phone")
	session, cookie, _ := e.openAs(tv, version, http.StatusOK)
	key := id.MustParse(session.StreamSessionID)
	use := e.auth.StreamUse()
	old := time.Now().UTC().Add(-10 * time.Minute)

	var afterBlock time.Time
	probe := &flushProbe{ResponseRecorder: httptest.NewRecorder()}
	probe.onFirstWrite = func() { use.Mark(key, old) }
	probe.onFlush = func() {
		if afterBlock.IsZero() {
			afterBlock, _ = use.Last(key)
		}
	}
	req := httptest.NewRequest(http.MethodGet, "/pleya/v1/stream/"+version+"?ss="+session.StreamSessionID, nil)
	req.AddCookie(cookie)
	e.server.Handler().ServeHTTP(probe, req)
	if probe.Code != http.StatusOK {
		t.Fatalf("stream gaf %d", probe.Code)
	}
	if !afterBlock.After(old) {
		t.Fatalf("na het eerste blok staat het gebruik nog op %s; een verstuurd blok telt niet", afterBlock)
	}

	// De database zegt tien minuten geleden, het geheugen zegt nu: in gebruik.
	if _, err := e.pool.Exec(context.Background(),
		`UPDATE stream_sessions SET created_at = $2, last_used_at = $2 WHERE id = $1`, key, old); err != nil {
		t.Fatal(err)
	}
	e.openAs(phone, version, http.StatusTooManyRequests)

	// Het antwoord staat drie minuten stil.
	use.Mark(key, time.Now().UTC().Add(-auth.StreamRestAfter-time.Second))
	e.openAs(phone, version, http.StatusOK)
}

// headerProbe zet het gebruik terug in de tijd op het moment dat de header de
// deur uit gaat, zodat alleen het einde van de aanvraag het nog kan bijwerken.
type headerProbe struct {
	*httptest.ResponseRecorder
	onHeader func()
}

func (p *headerProbe) WriteHeader(code int) {
	if p.onHeader != nil {
		p.onHeader()
		p.onHeader = nil
	}
	p.ResponseRecorder.WriteHeader(code)
}

// Controle 5 en 16: het einde van een aanvraag is gebruik, en een HEAD of een
// fout laat geen gebruik achter dat doorloopt. Drie minuten later is de sessie
// in rust.
func TestStreamLimitEndOfRequestIsUseAndNothingLingers(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	e.streamLimit(1)

	tv := e.device(e.ownerID(), "tv")
	phone := e.device(e.ownerID(), "phone")
	session, cookie, _ := e.openAs(tv, version, http.StatusOK)
	key := id.MustParse(session.StreamSessionID)
	use := e.auth.StreamUse()
	old := time.Now().UTC().Add(-10 * time.Minute)

	probe := &headerProbe{ResponseRecorder: httptest.NewRecorder()}
	probe.onHeader = func() { use.Mark(key, old) }
	req := httptest.NewRequest(http.MethodHead, "/pleya/v1/stream/"+version+"?ss="+session.StreamSessionID, nil)
	req.AddCookie(cookie)
	e.server.Handler().ServeHTTP(probe, req)
	if probe.Code != http.StatusOK {
		t.Fatalf("HEAD gaf %d", probe.Code)
	}
	if last, _ := use.Last(key); !last.After(old) {
		t.Fatal("het einde van de aanvraag heeft het gebruik niet bijgewerkt")
	}

	// Een fout: een bereik buiten het bestand.
	e.do(http.MethodGet, "/pleya/v1/stream/"+version+"?ss="+session.StreamSessionID, nil, withoutAuth,
		withCookie(cookie), func(r *http.Request) { r.Header.Set("Range", "bytes=999999999999-") })

	e.openAs(phone, version, http.StatusTooManyRequests)
	e.restStream(session.StreamSessionID, auth.StreamRestAfter+time.Second)
	e.openAs(phone, version, http.StatusOK)
}

// Controle 6: twee gebruikers op hun grens. Een aanvraag van de een raakt geen
// sessie van de ander, ook niet een in rust.
func TestStreamLimitNeverTouchesAnotherUser(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	e.streamLimit(1)

	anna := e.createUser("member", "anna")
	e.grantLibrary(anna, id.MustParse(e.libraryID("movies")), "view")

	// De eigenaar kijkt op zijn eigen grens: dat telt niet voor Anna.
	ownerTV := e.device(e.ownerID(), "woonkamer")
	resting, restingCookie, _ := e.openAs(ownerTV, version, http.StatusOK)

	annaTV := e.device(anna, "tv")
	annaPhone := e.device(anna, "phone")
	e.openAs(annaTV, version, http.StatusOK)
	if !e.streamSessionAlive(resting.StreamSessionID) {
		t.Fatal("een aanvraag van een andere gebruiker heeft een sessie beëindigd")
	}
	e.restStream(resting.StreamSessionID, 10*time.Minute)
	_, _, rec := e.openAs(annaPhone, version, http.StatusTooManyRequests)
	if active, _ := limitDetails(t, rec); active != 1 {
		t.Fatalf("active is %d; de sessie van een andere gebruiker telt mee", active)
	}

	if !e.streamSessionAlive(resting.StreamSessionID) {
		t.Fatal("een aanvraag van een andere gebruiker heeft een rustende sessie beëindigd")
	}
	if code := e.streamCode(version, resting.StreamSessionID, restingCookie); code != http.StatusOK {
		t.Fatalf("de rustende sessie van de eigenaar gaf %d", code)
	}
}

// Controle 7: niet meer dan nodig. Grens 2, twee andere toestellen in rust, één
// plaats nodig: alleen het langst rustende verliest zijn sessies.
func TestStreamLimitEndsNoMoreThanNeeded(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	other := e.findMovie("The Matrix").Versions[0].ID
	e.streamLimit(2)
	owner := e.ownerID()

	longest := e.device(owner, "tv")
	shorter := e.device(owner, "tablet")
	a1, _, _ := e.openAs(longest, version, http.StatusOK)
	a2, _, _ := e.openAs(longest, other, http.StatusOK)
	b1, _, _ := e.openAs(shorter, version, http.StatusOK)
	e.restStream(a1.StreamSessionID, 20*time.Minute)
	e.restStream(a2.StreamSessionID, 10*time.Minute)
	e.restStream(b1.StreamSessionID, 5*time.Minute)

	e.openAs(e.device(owner, "phone"), version, http.StatusOK)

	if e.streamSessionAlive(a1.StreamSessionID) || e.streamSessionAlive(a2.StreamSessionID) {
		t.Fatal("het langst rustende toestel heeft nog een sessie")
	}
	if !e.streamSessionAlive(b1.StreamSessionID) {
		t.Fatal("het korter rustende toestel verloor zijn sessie; er was maar één plaats nodig")
	}
}

// Controle 8: de beheerder verlaagt de grens terwijl drie toestellen kijken.
// Geen lopende film stopt, elk van de drie krijgt nog een sessie voor een
// volgende titel, en een vierde toestel wordt geweigerd.
func TestStreamLimitLoweredWhileDevicesWatch(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	next := e.findMovie("The Matrix").Versions[0].ID
	owner := e.ownerID()

	type watching struct {
		v       viewer
		session api.StreamSession
		cookie  *http.Cookie
	}
	var devices []watching
	for _, name := range []string{"tv", "tablet", "phone"} {
		v := e.device(owner, name)
		session, cookie, _ := e.openAs(v, version, http.StatusOK)
		devices = append(devices, watching{v, session, cookie})
	}

	e.streamLimit(1)

	for _, d := range devices {
		e.openAs(d.v, next, http.StatusOK)
	}
	for _, d := range devices {
		if code := e.streamCode(version, d.session.StreamSessionID, d.cookie); code != http.StatusOK {
			t.Fatalf("een lopende film gaf %d na het verlagen van de grens", code)
		}
	}
	_, _, rec := e.openAs(e.device(owner, "laptop"), version, http.StatusTooManyRequests)
	if active, limit := limitDetails(t, rec); active != 3 || limit != 1 {
		t.Fatalf("details zijn active=%d limit=%d, wil 3 en 1", active, limit)
	}
}

// Controle 9 en 19: de negende sessie op één toestel vervangt precies één
// sessie van datzelfde toestel, de langst ongebruikte, en niet de sessie die
// een ander tabblad net heeft gemaakt. Geen sessie van een ander toestel.
func TestStreamLimitNinthOnOneDeviceReplacesItsOwnOldest(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	owner := e.ownerID()

	browser := e.device(owner, "browser")
	tv := e.device(owner, "tv")
	foreign, _, _ := e.openAs(tv, version, http.StatusOK)

	var keys []api.StreamSession
	for i := 0; i < auth.MaxStreamSessionsPerDevice; i++ {
		session, _, _ := e.openAs(browser, version, http.StatusOK)
		keys = append(keys, session)
	}
	// De eerste is het langst ongebruikt, de laatste is net gemaakt.
	for i, session := range keys[:len(keys)-1] {
		e.restStream(session.StreamSessionID, time.Duration(20-i)*time.Minute)
	}

	e.openAs(browser, version, http.StatusOK)

	if n := e.liveStreamSessions(browser.sid); n != auth.MaxStreamSessionsPerDevice {
		t.Fatalf("het toestel heeft %d sessies, wil %d", n, auth.MaxStreamSessionsPerDevice)
	}
	if e.streamSessionAlive(keys[0].StreamSessionID) {
		t.Fatal("de langst ongebruikte sessie leeft nog")
	}
	for _, session := range keys[1:] {
		if !e.streamSessionAlive(session.StreamSessionID) {
			t.Fatalf("sessie %s is weg; er mocht er maar één weg", session.StreamSessionID)
		}
	}
	if !e.streamSessionAlive(foreign.StreamSessionID) {
		t.Fatal("een sessie van een ander toestel is beëindigd")
	}
}

// Controle 10: twee login-sessies met hetzelfde device_id zijn één toestel; met
// een leeg of een ander device_id zijn het er twee; hetzelfde device_id bij een
// andere gebruiker telt niet mee.
func TestStreamLimitDeviceIdentity(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	e.streamLimit(1)
	owner := e.ownerID()

	anna := e.createUser("member", "anna")
	e.grantLibrary(anna, id.MustParse(e.libraryID("movies")), "view")

	e.openAs(e.device(owner, "tv"), version, http.StatusOK)
	// Hetzelfde toestel, opnieuw ingelogd: geen tweede plaats.
	e.openAs(e.device(owner, "tv"), version, http.StatusOK)
	// Een ander toestel, en een zonder device_id: allebei een tweede toestel.
	e.openAs(e.device(owner, "phone"), version, http.StatusTooManyRequests)
	e.openAs(e.device(owner, ""), version, http.StatusTooManyRequests)
	// Hetzelfde device_id bij een andere gebruiker is een ander toestel van
	// een ander subject.
	e.openAs(e.device(anna, "tv"), version, http.StatusOK)

	// Twee sessies zonder device_id zijn twee toestellen.
	e.streamLimit(2)
	e.openAs(e.device(owner, ""), version, http.StatusOK)
	_, _, rec := e.openAs(e.device(owner, ""), version, http.StatusTooManyRequests)
	if active, _ := limitDetails(t, rec); active != 2 {
		t.Fatalf("active is %d, wil 2", active)
	}
}

// Controle 11: N toestellen tegelijk op grens 1 laten precies één toestel met
// sessies achter. Zonder de vergrendeling op de gebruiker faalt deze test.
func TestStreamLimitConcurrentDevicesLeaveOne(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	e.streamLimit(1)
	owner := e.ownerID()

	for round := 0; round < 3; round++ {
		if _, err := e.pool.Exec(context.Background(), `DELETE FROM stream_sessions`); err != nil {
			t.Fatal(err)
		}
		const n = 8
		devices := make([]viewer, n)
		for i := range devices {
			devices[i] = e.device(owner, "")
		}
		codes := make([]int, n)
		var wg sync.WaitGroup
		start := make(chan struct{})
		for i := range devices {
			wg.Add(1)
			go func(i int) {
				defer wg.Done()
				<-start
				codes[i] = e.do(http.MethodPost, "/pleya/v1/auth/stream-session",
					map[string]string{"version_id": version}, devices[i].as()).Code
			}(i)
		}
		close(start)
		wg.Wait()

		ok := 0
		for _, code := range codes {
			switch code {
			case http.StatusOK:
				ok++
			case http.StatusTooManyRequests:
			default:
				t.Fatalf("een aanvraag gaf %d", code)
			}
		}
		var withKeys int
		if err := e.pool.QueryRow(context.Background(),
			`SELECT count(DISTINCT session_id) FROM stream_sessions WHERE revoked_at IS NULL AND expires_at > now()`).
			Scan(&withKeys); err != nil {
			t.Fatal(err)
		}
		if ok != 1 || withKeys != 1 {
			t.Fatalf("ronde %d: %d aanvragen slaagden en %d toestellen hebben sessies; wil 1 en 1", round, ok, withKeys)
		}
	}
}

// Controle 12 en 13: een ingetrokken login-sessie telt niet mee, ook niet met
// een sessie die tijdens het intrekken werd aangemaakt; een rij zonder
// login-sessie telt niet mee. Beide worden opgeruimd.
func TestStreamLimitIgnoresRevokedAndOrphanedSessions(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	e.streamLimit(1)
	owner := e.ownerID()
	ctx := context.Background()

	tv := e.device(owner, "tv")
	e.openAs(tv, version, http.StatusOK)
	if err := e.auth.RevokeSession(ctx, tv.sid, time.Now().UTC()); err != nil {
		t.Fatal(err)
	}
	// Een sessie die net na het intrekken nog werd aangemaakt, en een rij
	// zonder login-sessie. Allebei vers, dus zonder de regel zouden ze tellen.
	late, orphan := id.New(), id.New()
	if _, err := e.pool.Exec(ctx, `
		INSERT INTO stream_sessions (id, subject, version_id, secret_hash, created_at, expires_at, session_id)
		VALUES ($1, $3, $4, '\x00', now(), now() + interval '30 minutes', $5),
		       ($2, $3, $4, '\x00', now(), now() + interval '30 minutes', NULL)`,
		late, orphan, owner, version, tv.sid); err != nil {
		t.Fatal(err)
	}

	e.openAs(e.device(owner, "phone"), version, http.StatusOK)

	var left int
	if err := e.pool.QueryRow(ctx, `SELECT count(*) FROM stream_sessions WHERE id IN ($1, $2)`, late, orphan).Scan(&left); err != nil {
		t.Fatal(err)
	}
	if left != 0 {
		t.Fatalf("%d van de twee dode rijen zijn niet opgeruimd", left)
	}
}

// De telling hangt niet van het opruimen af. Een sessie van een ingetrokken
// login-sessie die het opruimen overslaat, omdat een ander de rij vasthoudt,
// telt zelf niet mee.
func TestStreamLimitCountIgnoresADeadRowTheCleanupSkipped(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	e.streamLimit(1)
	owner := e.ownerID()

	tv := e.device(owner, "tv")
	session, _, _ := e.openAs(tv, version, http.StatusOK)
	release := e.lockStreamSession(session.StreamSessionID, time.Now().UTC())
	if _, err := e.pool.Exec(context.Background(),
		`UPDATE sessions SET revoked_at = now() WHERE id = $1`, tv.sid); err != nil {
		t.Fatal(err)
	}

	e.openAs(e.device(owner, "phone"), version, http.StatusOK)
	release(false)
}

// De rust wordt op het moment van schrijven opnieuw getoetst. Een toestel dat
// bij de telling in rust was en vlak daarna zijn sessie weer gebruikt, houdt
// zijn sessie en zijn plaats: de aanvraag van het andere toestel wordt
// teruggedraaid, herhaald en dan geweigerd.
func TestStreamLimitRestIsCheckedAgainWhenEnding(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	e.streamLimit(1)
	owner := e.ownerID()

	tv := e.device(owner, "tv")
	session, cookie, _ := e.openAs(tv, version, http.StatusOK)
	e.restStream(session.StreamSessionID, 10*time.Minute)

	woke := 0
	e.auth.BeforeStreamMakeRoom(func() {
		woke++
		if code := e.streamCode(version, session.StreamSessionID, cookie); code != http.StatusOK {
			t.Errorf("het toestel dat weer begon gaf %d", code)
		}
	})
	_, _, rec := e.openAs(e.device(owner, "phone"), version, http.StatusTooManyRequests)
	e.auth.BeforeStreamMakeRoom(nil)
	if woke != 1 {
		t.Fatalf("de telling zag het toestel %d keer in rust, wil 1", woke)
	}
	if active, _ := limitDetails(t, rec); active != 1 {
		t.Fatalf("active is %d, wil 1", active)
	}
	if !e.streamSessionAlive(session.StreamSessionID) {
		t.Fatal("een toestel dat weer begon is zijn sessie kwijt")
	}
	if code := e.streamCode(version, session.StreamSessionID, cookie); code != http.StatusOK {
		t.Fatalf("het toestel dat weer begon gaf daarna %d", code)
	}
}

// Controle 56, de herhaling: is een rustend toestel bij de eerste poging niet
// vrij te maken omdat een rij vergrendeld is, dan draait de server alles terug
// en probeert hij het één keer opnieuw. Is de rij dan los, dan slaagt de
// aanvraag.
func TestStreamLimitRetriesOnceAfterALockedRow(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	e.streamLimit(1)
	owner := e.ownerID()

	tv := e.device(owner, "tv")
	session, _, _ := e.openAs(tv, version, http.StatusOK)
	e.restStream(session.StreamSessionID, 10*time.Minute)

	attempts := 0
	var release func(bool)
	e.auth.BeforeStreamMakeRoom(func() {
		attempts++
		if attempts == 1 {
			// Een schrijfactie op de rij die straks wordt teruggedraaid.
			release = e.lockStreamSession(session.StreamSessionID, time.Now().UTC().Add(-10*time.Minute))
			return
		}
		release(false)
	})
	e.openAs(e.device(owner, "phone"), version, http.StatusOK)
	e.auth.BeforeStreamMakeRoom(nil)
	if attempts != 2 {
		t.Fatalf("%d pogingen, wil 2", attempts)
	}
	if e.streamSessionAlive(session.StreamSessionID) {
		t.Fatal("het rustende toestel hield zijn sessie na de geslaagde herhaling")
	}
}

// Controle 17: de server logt hoeveel sessies hij voor een nieuwe beëindigt,
// en alleen dat aantal. Geen id, geen geheim, geen cookie.
func TestStreamLimitLogsHowManyItEnded(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	other := e.findMovie("The Matrix").Versions[0].ID
	e.streamLimit(1)
	owner := e.ownerID()
	const message = "streamsessies beëindigd voor een nieuwe"

	tv := e.device(owner, "tv")
	first, firstCookie, _ := e.openAs(tv, version, http.StatusOK)
	second, secondCookie, _ := e.openAs(tv, other, http.StatusOK)
	for _, r := range e.logs.snapshot() {
		if r.message == message {
			t.Fatal("gelogd terwijl er niets beëindigd is")
		}
	}
	e.restStream(first.StreamSessionID, 10*time.Minute)
	e.restStream(second.StreamSessionID, 10*time.Minute)
	e.openAs(e.device(owner, "phone"), version, http.StatusOK)

	var found *logRecord
	for _, r := range e.logs.snapshot() {
		if r.message == message {
			r := r
			found = &r
		}
	}
	if found == nil {
		t.Fatal("het beëindigen is niet gelogd")
	}
	if found.attrs["count"] != "2" || len(found.attrs) != 1 {
		t.Fatalf("logregel draagt %v, wil alleen count=2", found.attrs)
	}
	for _, secret := range []string{first.StreamSessionID, second.StreamSessionID, firstCookie.Value, secondCookie.Value, owner.String()} {
		for _, value := range found.attrs {
			if strings.Contains(value, secret) {
				t.Fatal("de logregel draagt een id of een geheim")
			}
		}
	}
}

// Controle 15, en het bouwpunt dat een lopend antwoord een beëindigde sessie
// niet terugzet: een antwoord dat loopt, loopt door na teruggeven, en de sessie
// staat daarna niet opnieuw in het geheugen.
func TestStreamLimitRunningAnswerSurvivesEndingAndStaysGone(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID

	tv := e.device(e.ownerID(), "tv")
	session, cookie, _ := e.openAs(tv, version, http.StatusOK)
	key := id.MustParse(session.StreamSessionID)

	whole := e.do(http.MethodGet, "/pleya/v1/stream/"+version+"?ss="+session.StreamSessionID, nil, withoutAuth, withCookie(cookie))
	if whole.Code != http.StatusOK || whole.Body.Len() == 0 {
		t.Fatalf("stream gaf %d met %d bytes", whole.Code, whole.Body.Len())
	}

	probe := &flushProbe{ResponseRecorder: httptest.NewRecorder()}
	probe.onFirstWrite = func() {
		rec := e.do(http.MethodDelete, "/pleya/v1/auth/stream-session/"+session.StreamSessionID, nil, tv.as())
		if rec.Code != http.StatusNoContent {
			t.Errorf("teruggeven gaf %d", rec.Code)
		}
	}
	req := httptest.NewRequest(http.MethodGet, "/pleya/v1/stream/"+version+"?ss="+session.StreamSessionID, nil)
	req.AddCookie(cookie)
	e.server.Handler().ServeHTTP(probe, req)

	if probe.Body.Len() != whole.Body.Len() {
		t.Fatalf("het lopende antwoord gaf %d bytes, wil %d", probe.Body.Len(), whole.Body.Len())
	}
	if _, ok := e.auth.StreamUse().Last(key); ok {
		t.Fatal("het lopende antwoord heeft de beëindigde sessie teruggezet in het geheugen")
	}
	if code := e.streamCode(version, session.StreamSessionID, cookie); code != http.StatusUnauthorized {
		t.Fatalf("een nieuwe aanvraag op de beëindigde sessie gaf %d", code)
	}
}

// Controle 53: eerst controleren, dan vastleggen. Een aanvraag met een
// bestaande id en een foute cookie, zonder cookie, en met verzonnen ids
// verandert niets aan rust, telling of geheugen. Het toestel van de echte
// houder komt er niet door in gebruik.
func TestStreamLimitUnverifiedRequestsRecordNothing(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	e.streamLimit(1)
	owner := e.ownerID()
	ctx := context.Background()

	tv := e.device(owner, "tv")
	session, cookie, _ := e.openAs(tv, version, http.StatusOK)
	key := id.MustParse(session.StreamSessionID)
	e.restStream(session.StreamSessionID, 10*time.Minute)

	use := e.auth.StreamUse()
	lenBefore := use.Len()
	lastBefore, _ := use.Last(key)
	var usedBefore, expiresBefore *time.Time
	if err := e.pool.QueryRow(ctx, `SELECT last_used_at, expires_at FROM stream_sessions WHERE id = $1`, key).
		Scan(&usedBefore, &expiresBefore); err != nil {
		t.Fatal(err)
	}

	path := "/pleya/v1/stream/" + version + "?ss=" + session.StreamSessionID
	wrong := &http.Cookie{Name: cookie.Name, Value: "niet-het-geheim"}
	if rec := e.do(http.MethodGet, path, nil, withoutAuth, withCookie(wrong)); rec.Code != http.StatusUnauthorized {
		t.Fatalf("een foute cookie gaf %d", rec.Code)
	}
	if rec := e.do(http.MethodGet, path, nil, withoutAuth); rec.Code != http.StatusUnauthorized {
		t.Fatalf("geen cookie gaf %d", rec.Code)
	}
	for i := 0; i < 1000; i++ {
		invented := id.New().String()
		rec := e.do(http.MethodHead, "/pleya/v1/stream/"+version+"?ss="+invented, nil, withoutAuth,
			withCookie(&http.Cookie{Name: auth.StreamCookiePrefix + invented, Value: "verzonnen"}))
		if rec.Code != http.StatusUnauthorized {
			t.Fatalf("een verzonnen id gaf %d", rec.Code)
		}
	}

	if use.Len() != lenBefore {
		t.Fatalf("het geheugen groeide van %d naar %d", lenBefore, use.Len())
	}
	if lastAfter, _ := use.Last(key); !lastAfter.Equal(lastBefore) {
		t.Fatal("het gebruik in het geheugen is veranderd door een aanvraag zonder geldige sessie")
	}
	var usedAfter, expiresAfter *time.Time
	if err := e.pool.QueryRow(ctx, `SELECT last_used_at, expires_at FROM stream_sessions WHERE id = $1`, key).
		Scan(&usedAfter, &expiresAfter); err != nil {
		t.Fatal(err)
	}
	if (usedBefore == nil) != (usedAfter == nil) || (usedBefore != nil && !usedBefore.Equal(*usedAfter)) || !expiresBefore.Equal(*expiresAfter) {
		t.Fatal("de rij is veranderd door een aanvraag zonder geldige sessie")
	}

	// Het toestel is nog steeds in rust, dus een ander krijgt de plaats.
	e.openAs(e.device(owner, "phone"), version, http.StatusOK)
}

// skipTouchTrigger laat de verlenging geen rij raken, zoals wanneer de sessie
// tussen de controle en de verlenging is beëindigd. failTouchTrigger laat de
// verlenging met een databasefout stuklopen.
func (e *env) touchTrigger(body string) {
	e.t.Helper()
	ctx := context.Background()
	for _, stmt := range []string{
		`CREATE FUNCTION stream_touch_probe() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN ` + body + ` END $$`,
		`CREATE TRIGGER stream_touch_probe BEFORE UPDATE ON stream_sessions FOR EACH ROW
		   WHEN (NEW.last_used_at IS DISTINCT FROM OLD.last_used_at AND NEW.revoked_at IS NULL)
		   EXECUTE FUNCTION stream_touch_probe()`,
	} {
		if _, err := e.pool.Exec(ctx, stmt); err != nil {
			e.t.Fatal(err)
		}
	}
}

// Controle 14 en 54: de verlenging beslist. Raakt ze geen rij, dan is het 401
// en staat het gebruik niet meer in het geheugen. Een beëindigde sessie komt
// door een verlenging niet terug.
func TestStreamLimitExtensionDecides(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	ctx := context.Background()

	tv := e.device(e.ownerID(), "tv")
	session, cookie, _ := e.openAs(tv, version, http.StatusOK)
	key := id.MustParse(session.StreamSessionID)

	e.touchTrigger(`RETURN NULL;`)
	if code := e.streamCode(version, session.StreamSessionID, cookie); code != http.StatusUnauthorized {
		t.Fatalf("een verlenging die geen rij raakt gaf %d, wil 401", code)
	}
	if _, ok := e.auth.StreamUse().Last(key); ok {
		t.Fatal("het gebruik staat nog in het geheugen na de geweigerde aanvraag")
	}
	if _, err := e.pool.Exec(ctx, `DROP TRIGGER stream_touch_probe ON stream_sessions`); err != nil {
		t.Fatal(err)
	}

	// Beëindigd, en dan verlengen: de sessie komt niet terug.
	if err := e.auth.EndOwnStreamSession(ctx, key, e.ownerID(), tv.sid, time.Now().UTC()); err != nil {
		t.Fatal(err)
	}
	_, touched, err := e.auth.TouchStreamSession(ctx, key, 30*time.Minute, time.Now().UTC())
	if err != nil || touched {
		t.Fatalf("verlengen van een beëindigde sessie: touched=%v err=%v", touched, err)
	}
	if e.streamSessionAlive(session.StreamSessionID) {
		t.Fatal("de beëindigde sessie leeft weer")
	}
}

// Bouwpunt uit de slotcontrole: een databasefout bij de verlenging is geen 401.
// Alleen nul rijen weigert; bij een fout gaat de aanvraag door, anders breekt
// een korte storing elke lopende film bij een zoekactie.
func TestStreamLimitExtensionErrorIsNotARefusal(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID

	tv := e.device(e.ownerID(), "tv")
	session, cookie, _ := e.openAs(tv, version, http.StatusOK)

	e.touchTrigger(`RAISE EXCEPTION 'storing';`)
	if code := e.streamCode(version, session.StreamSessionID, cookie); code != http.StatusOK {
		t.Fatalf("een databasefout bij verlengen gaf %d, wil 200", code)
	}
}

// Controle 55: tellen leest altijd alle rijen. De sessie van een toestel dat
// kijkt is vergrendeld door een verlenging die net loopt; een ander toestel
// wordt toch geweigerd. Met een telling die vergrendelde rijen overslaat krijgt
// het de plaats.
func TestStreamLimitCountSeesALockedRow(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	e.streamLimit(1)
	owner := e.ownerID()

	tv := e.device(owner, "tv")
	session, cookie, _ := e.openAs(tv, version, http.StatusOK)
	release := e.lockStreamSession(session.StreamSessionID, time.Now().UTC())

	_, _, rec := e.openAs(e.device(owner, "phone"), version, http.StatusTooManyRequests)
	if active, _ := limitDetails(t, rec); active != 1 {
		t.Fatalf("active is %d, wil 1", active)
	}
	release(true)
	if code := e.streamCode(version, session.StreamSessionID, cookie); code != http.StatusOK {
		t.Fatalf("het toestel dat kijkt gaf %d", code)
	}
}

// Controle 20 en 56: een rustend toestel waarvan een sessie vergrendeld is (het
// begint net weer) is niet vrijgemaakt. Het andere toestel krijgt 429, er is
// niets beëindigd, ook niet de sessie die vóór de overgeslagen rij aan de beurt
// was, en details.active telt het niet vrijgemaakte toestel mee. Het rustende
// toestel behoudt zijn sessie.
func TestStreamLimitLockedRestingDeviceIsNotFreed(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	other := e.findMovie("The Matrix").Versions[0].ID
	e.streamLimit(1)
	owner := e.ownerID()

	tv := e.device(owner, "tv")
	first, _, _ := e.openAs(tv, version, http.StatusOK)
	second, secondCookie, _ := e.openAs(tv, other, http.StatusOK)
	e.restStream(first.StreamSessionID, 10*time.Minute)
	e.restStream(second.StreamSessionID, 10*time.Minute)

	// De verlenging loopt: de rij is vergrendeld en de nieuwe waarde is nog
	// niet zichtbaar voor anderen.
	release := e.lockStreamSession(second.StreamSessionID, time.Now().UTC())

	_, _, rec := e.openAs(e.device(owner, "phone"), version, http.StatusTooManyRequests)
	if active, limit := limitDetails(t, rec); active != 1 || limit != 1 {
		t.Fatalf("details zijn active=%d limit=%d; het niet vrijgemaakte toestel hoort mee te tellen", active, limit)
	}
	if !e.streamSessionAlive(first.StreamSessionID) {
		t.Fatal("bij de 429 is toch een sessie van het rustende toestel beëindigd")
	}
	var withKeys int
	if err := e.pool.QueryRow(context.Background(),
		`SELECT count(DISTINCT session_id) FROM stream_sessions WHERE revoked_at IS NULL AND expires_at > now()`).
		Scan(&withKeys); err != nil {
		t.Fatal(err)
	}
	if withKeys != 1 {
		t.Fatalf("%d toestellen hebben sessies, meer dan de grens", withKeys)
	}

	// De verlenging is vastgelegd: het toestel kijkt weer en houdt zijn sessie.
	release(true)
	e.openAs(e.device(owner, "laptop"), version, http.StatusTooManyRequests)
	if code := e.streamCode(other, second.StreamSessionID, secondCookie); code != http.StatusOK {
		t.Fatalf("het toestel dat weer begon gaf %d", code)
	}
}

// Een toestel dat al kijkt krijgt zijn volgende sessie altijd, ook als een
// rustend toestel niet volledig vrij te maken is. Van dat rustende toestel is
// dan niets beëindigd: een half beëindigd toestel bestaat niet.
func TestStreamLimitWatchingDeviceEndsNoHalfDevice(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	other := e.findMovie("The Matrix").Versions[0].ID
	e.streamLimit(2)
	owner := e.ownerID()

	tv := e.device(owner, "tv")
	first, firstCookie, _ := e.openAs(tv, version, http.StatusOK)
	second, _, _ := e.openAs(tv, other, http.StatusOK)
	phone := e.device(owner, "phone")
	e.openAs(phone, version, http.StatusOK)

	e.streamLimit(1)
	e.restStream(first.StreamSessionID, 10*time.Minute)
	e.restStream(second.StreamSessionID, 10*time.Minute)
	release := e.lockStreamSession(second.StreamSessionID, time.Now().UTC())

	e.openAs(phone, other, http.StatusOK)
	if !e.streamSessionAlive(first.StreamSessionID) {
		t.Fatal("van een toestel dat niet vrij te maken was is toch een sessie beëindigd")
	}
	release(true)
	if !e.streamSessionAlive(second.StreamSessionID) {
		t.Fatal("de sessie met de lopende verlenging is beëindigd")
	}
	if code := e.streamCode(version, first.StreamSessionID, firstCookie); code != http.StatusOK {
		t.Fatalf("de sessie van het rustende toestel gaf %d", code)
	}

	// Zonder vergrendeling maakt hetzelfde toestel wel plaats, en dan volledig.
	e.restStream(first.StreamSessionID, 10*time.Minute)
	e.restStream(second.StreamSessionID, 10*time.Minute)
	e.openAs(phone, version, http.StatusOK)
	if e.streamSessionAlive(first.StreamSessionID) || e.streamSessionAlive(second.StreamSessionID) {
		t.Fatal("een rustend toestel boven de grens hield sessies")
	}
}

// Controle 57 en het bouwpunt over acht vergrendelde sessies: is de langst
// ongebruikte sessie van het eigen toestel vergrendeld, dan neemt de server een
// andere. Zijn ze alle acht even vergrendeld, dan herhaalt hij kort in plaats
// van te weigeren. Het toestel houdt er nooit meer dan acht.
func TestStreamLimitNinthSkipsALockedKey(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	owner := e.ownerID()

	browser := e.device(owner, "browser")
	var keys []api.StreamSession
	for i := 0; i < auth.MaxStreamSessionsPerDevice; i++ {
		session, _, _ := e.openAs(browser, version, http.StatusOK)
		keys = append(keys, session)
		e.restStream(session.StreamSessionID, time.Duration(30-i)*time.Minute)
	}

	release := e.lockStreamSession(keys[0].StreamSessionID, time.Now().UTC().Add(-30*time.Minute))
	e.openAs(browser, version, http.StatusOK)
	release(false)
	if !e.streamSessionAlive(keys[0].StreamSessionID) {
		t.Fatal("de vergrendelde sessie is toch beëindigd")
	}
	if e.streamSessionAlive(keys[1].StreamSessionID) {
		t.Fatal("de volgende langst ongebruikte sessie leeft nog")
	}
	if n := e.liveStreamSessions(browser.sid); n != auth.MaxStreamSessionsPerDevice {
		t.Fatalf("het toestel heeft %d sessies", n)
	}

	// Alle acht vergrendeld, en kort daarna weer vrij.
	var live []string
	rows, err := e.pool.Query(context.Background(),
		`SELECT id::text FROM stream_sessions WHERE session_id = $1 AND revoked_at IS NULL`, browser.sid)
	if err != nil {
		t.Fatal(err)
	}
	for rows.Next() {
		var s string
		if err := rows.Scan(&s); err != nil {
			t.Fatal(err)
		}
		live = append(live, s)
	}
	rows.Close()
	tx, err := e.pool.Begin(context.Background())
	if err != nil {
		t.Fatal(err)
	}
	if _, err := tx.Exec(context.Background(),
		`UPDATE stream_sessions SET last_used_at = last_used_at WHERE id::text = ANY($1)`, live); err != nil {
		t.Fatal(err)
	}
	go func() {
		time.Sleep(30 * time.Millisecond)
		_ = tx.Rollback(context.Background())
	}()
	e.openAs(browser, version, http.StatusOK)
	if n := e.liveStreamSessions(browser.sid); n != auth.MaxStreamSessionsPerDevice {
		t.Fatalf("het toestel heeft %d sessies", n)
	}
}

// Controle 21: het intrekken van een login-sessie slaagt altijd naast een
// gelijktijdige aanvraag voor een sessie, en geen van beide blijft hangen.
func TestStreamLimitRevocationNextToARequest(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	e.streamLimit(1)
	owner := e.ownerID()

	done := make(chan struct{})
	go func() {
		defer close(done)
		for round := 0; round < 15; round++ {
			resting := e.device(owner, "")
			session, _, rec := e.openAsQuiet(resting, version)
			if rec.Code != http.StatusOK {
				continue
			}
			e.restStream(session.StreamSessionID, 10*time.Minute)

			var wg sync.WaitGroup
			wg.Add(2)
			var revokeErr error
			go func() {
				defer wg.Done()
				revokeErr = e.auth.RevokeSession(context.Background(), resting.sid, time.Now().UTC())
			}()
			go func() {
				defer wg.Done()
				e.do(http.MethodPost, "/pleya/v1/auth/stream-session",
					map[string]string{"version_id": version}, e.device(owner, "").as())
			}()
			wg.Wait()
			if revokeErr != nil {
				t.Errorf("intrekken mislukte: %v", revokeErr)
			}
			if _, err := e.pool.Exec(context.Background(), `DELETE FROM stream_sessions`); err != nil {
				t.Error(err)
			}
		}
	}()
	select {
	case <-done:
	case <-time.After(60 * time.Second):
		t.Fatal("intrekken en aanvragen bleven op elkaar wachten")
	}
}

// openAsQuiet is openAs zonder een vaste verwachting.
func (e *env) openAsQuiet(v viewer, versionID string) (api.StreamSession, *http.Cookie, *httptest.ResponseRecorder) {
	rec := e.do(http.MethodPost, "/pleya/v1/auth/stream-session", map[string]string{"version_id": versionID}, v.as())
	var session api.StreamSession
	_ = json.Unmarshal(rec.Body.Bytes(), &session)
	return session, nil, rec
}

// Controle 23 en 26: de eigen sessie teruggeven geeft 204, daarna 401 op de
// bron. Was het de laatste van het toestel, dan kan een ander meteen starten.
// Herhalen geeft weer 204.
func TestEndStreamSessionOwn(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	e.streamLimit(1)
	owner := e.ownerID()

	tv := e.device(owner, "tv")
	phone := e.device(owner, "phone")
	session, cookie, _ := e.openAs(tv, version, http.StatusOK)
	e.openAs(phone, version, http.StatusTooManyRequests)

	path := "/pleya/v1/auth/stream-session/" + session.StreamSessionID
	for i := 0; i < 2; i++ {
		rec := e.do(http.MethodDelete, path, nil, tv.as())
		if rec.Code != http.StatusNoContent || rec.Body.Len() != 0 {
			t.Fatalf("teruggeven %d gaf %d met body %q", i, rec.Code, rec.Body.String())
		}
	}
	if code := e.streamCode(version, session.StreamSessionID, cookie); code != http.StatusUnauthorized {
		t.Fatalf("de teruggegeven sessie gaf %d op de bron", code)
	}
	e.openAs(phone, version, http.StatusOK)

	// Controle 17: geen geheim en geen cookie in de log.
	for _, r := range e.logs.snapshot() {
		line := r.message
		for _, v := range r.attrs {
			line += " " + v
		}
		if strings.Contains(line, cookie.Value) || strings.Contains(line, cookie.Name) {
			t.Fatalf("een logregel draagt de cookie: %s", r.message)
		}
	}
}

// Controle 24: een sessie van een andere gebruiker, van een andere login-sessie
// van dezelfde gebruiker (ook met hetzelfde device_id), een onbekende id, een
// verlopen sessie en een ongeldige id geven allemaal 204, bij een geldige id
// met dezelfde header, en de vreemde sessie opent nog. Deze test faalt als de
// route de functie gebruikt die alleen op id filtert.
func TestEndStreamSessionOnlyTouchesItsOwn(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	owner := e.ownerID()

	anna := e.createUser("member", "anna")
	e.grantLibrary(anna, id.MustParse(e.libraryID("movies")), "view")

	caller := e.device(owner, "tv")
	sameDevice := e.device(owner, "tv")
	annaTV := e.device(anna, "tv")

	ofAnna, annaCookie, _ := e.openAs(annaTV, version, http.StatusOK)
	ofSibling, siblingCookie, _ := e.openAs(sameDevice, version, http.StatusOK)
	expired, _, _ := e.openAs(caller, version, http.StatusOK)
	e.expireStreamSession(expired.StreamSessionID)

	clearing := func(rec *httptest.ResponseRecorder, sessionID string) bool {
		for _, c := range rec.Result().Cookies() {
			if c.Name == auth.StreamCookiePrefix+sessionID && c.MaxAge < 0 && c.Value == "" {
				return true
			}
		}
		return false
	}
	for name, sessionID := range map[string]string{
		"andere gebruiker":                    ofAnna.StreamSessionID,
		"andere login-sessie, zelfde toestel": ofSibling.StreamSessionID,
		"onbekend":                            id.New().String(),
		"verlopen":                            expired.StreamSessionID,
	} {
		rec := e.do(http.MethodDelete, "/pleya/v1/auth/stream-session/"+sessionID, nil, caller.as())
		if rec.Code != http.StatusNoContent || rec.Body.Len() != 0 {
			t.Fatalf("%s: gaf %d met body %q", name, rec.Code, rec.Body.String())
		}
		if !clearing(rec, sessionID) {
			t.Fatalf("%s: de wissende cookie ontbreekt", name)
		}
	}
	rec := e.do(http.MethodDelete, "/pleya/v1/auth/stream-session/geen-id", nil, caller.as())
	if rec.Code != http.StatusNoContent || len(rec.Result().Cookies()) != 0 {
		t.Fatalf("een ongeldige id gaf %d met %d cookies", rec.Code, len(rec.Result().Cookies()))
	}

	if code := e.streamCode(version, ofAnna.StreamSessionID, annaCookie); code != http.StatusOK {
		t.Fatalf("de sessie van een andere gebruiker gaf %d na de aanroep", code)
	}
	if code := e.streamCode(version, ofSibling.StreamSessionID, siblingCookie); code != http.StatusOK {
		t.Fatalf("de sessie van een andere login-sessie gaf %d na de aanroep", code)
	}
}

// Controle 25: zonder accesstoken, met een ingetrokken login-sessie en met
// alleen de cookie van de sessie is het 401, en er is niets beëindigd.
func TestEndStreamSessionNeedsTheAccessToken(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	owner := e.ownerID()

	tv := e.device(owner, "tv")
	session, cookie, _ := e.openAs(tv, version, http.StatusOK)
	path := "/pleya/v1/auth/stream-session/" + session.StreamSessionID

	if rec := e.do(http.MethodDelete, path, nil, withoutAuth); rec.Code != http.StatusUnauthorized {
		t.Fatalf("zonder token gaf %d", rec.Code)
	}
	if rec := e.do(http.MethodDelete, path, nil, withoutAuth, withCookie(cookie)); rec.Code != http.StatusUnauthorized {
		t.Fatalf("met alleen de cookie gaf %d", rec.Code)
	}
	gone := e.device(owner, "weg")
	if err := e.auth.RevokeSession(context.Background(), gone.sid, time.Now().UTC()); err != nil {
		t.Fatal(err)
	}
	e.revocations.Revoke(gone.sid, time.Now().UTC())
	if rec := e.do(http.MethodDelete, path, nil, gone.as()); rec.Code != http.StatusUnauthorized {
		t.Fatalf("met een ingetrokken login-sessie gaf %d", rec.Code)
	}
	if !e.streamSessionAlive(session.StreamSessionID) {
		t.Fatal("een geweigerde aanroep heeft de sessie beëindigd")
	}
}

// Controle 27: de wissende cookie draagt dezelfde kenmerken als de cookie bij
// het aanmaken: HttpOnly, SameSite=Strict, het pad, en Secure via https en niet
// via http.
func TestEndStreamSessionClearingCookieMatchesTheOriginal(t *testing.T) {
	e := newEnv(t, withTrustedProxies(t, "192.0.2.0/24"))
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID
	tv := e.device(e.ownerID(), "tv")

	for name, c := range map[string]struct {
		opt    func(*http.Request)
		secure bool
	}{
		"https achter een vertrouwde proxy": {func(r *http.Request) {
			r.RemoteAddr = "192.0.2.7:41234"
			r.Header.Set("X-Forwarded-Proto", "https")
		}, true},
		"http": {func(r *http.Request) {}, false},
	} {
		created := e.do(http.MethodPost, "/pleya/v1/auth/stream-session", map[string]string{"version_id": version}, tv.as(), c.opt)
		if created.Code != http.StatusOK {
			t.Fatalf("%s: aanmaken gaf %d", name, created.Code)
		}
		var original *http.Cookie
		for _, ck := range created.Result().Cookies() {
			if strings.HasPrefix(ck.Name, auth.StreamCookiePrefix) {
				original = ck
			}
		}
		sessionID := strings.TrimPrefix(original.Name, auth.StreamCookiePrefix)
		rec := e.do(http.MethodDelete, "/pleya/v1/auth/stream-session/"+sessionID, nil, tv.as(), c.opt)
		var clearing *http.Cookie
		for _, ck := range rec.Result().Cookies() {
			if ck.Name == original.Name {
				clearing = ck
			}
		}
		if clearing == nil {
			t.Fatalf("%s: geen wissende cookie", name)
		}
		if clearing.Secure != c.secure || original.Secure != c.secure {
			t.Fatalf("%s: Secure is %v bij aanmaken en %v bij wissen, wil %v", name, original.Secure, clearing.Secure, c.secure)
		}
		if !clearing.HttpOnly || clearing.SameSite != http.SameSiteStrictMode || clearing.Path != original.Path ||
			clearing.MaxAge >= 0 || clearing.Value != "" {
			t.Fatalf("%s: de wissende cookie is %+v", name, clearing)
		}
	}
}

// Controle 28: een API-token beëindigt alleen sessies van zijn eigen sessie.
func TestEndStreamSessionWithAnAPIToken(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	version := e.findMovie("Grease").Versions[0].ID

	token := e.createToken(map[string]any{"name": "agent", "scope": "admin"}, http.StatusCreated)
	asToken := asUser(token.Secret)

	ofUser, userCookie := e.openStreamSession(version, http.StatusOK)
	rec := e.do(http.MethodPost, "/pleya/v1/auth/stream-session", map[string]string{"version_id": version}, asToken)
	if rec.Code != http.StatusOK {
		t.Skipf("een API-token opent geen streamsessie (%d); dan is er niets terug te geven", rec.Code)
	}
	var ofToken api.StreamSession
	if err := json.Unmarshal(rec.Body.Bytes(), &ofToken); err != nil {
		t.Fatal(err)
	}

	for _, sessionID := range []string{ofUser.StreamSessionID, ofToken.StreamSessionID} {
		if rec := e.do(http.MethodDelete, "/pleya/v1/auth/stream-session/"+sessionID, nil, asToken); rec.Code != http.StatusNoContent {
			t.Fatalf("teruggeven met een API-token gaf %d", rec.Code)
		}
	}
	if code := e.streamCode(version, ofUser.StreamSessionID, userCookie); code != http.StatusOK {
		t.Fatalf("de sessie van de gebruiker gaf %d nadat een API-token hem wilde beëindigen", code)
	}
	if e.streamSessionAlive(ofToken.StreamSessionID) {
		t.Fatal("de eigen sessie van het API-token leeft nog")
	}
}

// De vlag en de instelling: capabilities.stream_session_end staat aan.
func TestStreamSessionEndCapability(t *testing.T) {
	e := newEnv(t)
	var info api.Info
	e.getJSON("/pleya/v1/info", "Info", http.StatusOK, &info)
	if !info.Capabilities.StreamSessionEnd {
		t.Fatal("capabilities.stream_session_end staat uit")
	}
}
