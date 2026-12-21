package api_test

import (
	"context"
	"encoding/base64"
	"encoding/hex"
	"net/http"
	"net/http/httptest"
	"strconv"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/api"
	"github.com/edde746/plezy/pleya_server/internal/auth"
)

// Het pogingskenmerk op POST /auth/refresh (DEC-204, refresh-pogingskenmerk), door de
// handler heen. De regels van de keten zelf staan in internal/auth; hier staat wat de
// HTTP-laag eraan toevoegt: de vorm van het veld, de weigering in cookiemodus, de vlag
// op /info en de logregels.

const (
	deviceAttempt = "dG9lc3RlbC1wb2dpbmctMDEyMzQ1Njc4OWFi"
	otherAttempt  = "YW5kZXJlLXBvZ2luZy0wMTIzNDU2Nzg5YWI"
)

// attemptClock zet de klok van server en ondertekenaar onder de test.
func (e *env) attemptClock() (wait func(time.Duration)) {
	var clock atomic.Pointer[time.Time]
	start := time.Now().Truncate(time.Microsecond)
	clock.Store(&start)
	read := func() time.Time { return *clock.Load() }
	e.server.SetClock(read)
	e.signer.SetClock(read)
	return func(d time.Duration) {
		next := clock.Load().Add(d)
		clock.Store(&next)
	}
}

func (e *env) refreshAttempt(token, attempt string, opts ...func(*http.Request)) *httptest.ResponseRecorder {
	e.t.Helper()
	return e.refreshBody(map[string]string{"refresh_token": token, "attempt_id": attempt}, opts...)
}

// sessionOf leest de sessie uit een accesstoken, zoals de server hem logt.
func (e *env) sessionOf(access string) string {
	e.t.Helper()
	claims, err := e.signer.Verify(access, auth.TokenAccess)
	if err != nil {
		e.t.Fatalf("accesstoken onleesbaar: %v", err)
	}
	return claims.Sid
}

// refreshLines geeft de logregels sinds from die een reden dragen.
func (e *env) refreshLines(from int) []logRecord {
	var lines []logRecord
	for _, r := range e.logs.snapshot()[from:] {
		if _, ok := r.attrs["reason"]; ok {
			lines = append(lines, r)
		}
	}
	return lines
}

// Het antwoord ging verloren, en het toestel komt drie minuten en daarna twintig uur
// later terug met hetzelfde token en hetzelfde kenmerk. Beide keren 200 met een paar
// dat werkt, en het antwoord heeft de vorm van elk ander TokenPair. Twintig uur en
// geen dagen: een refreshtoken leeft in deze testomgeving 24 uur, en het kenmerk koopt
// geen looptijd. De dagen staan in internal/auth, waar het token dertig dagen leeft.
func TestRefreshWithTheSameAttemptIsServedAfterTheGrace(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	wait := e.attemptClock()
	login := e.login("apple-tv")
	sid := e.sessionOf(login.AccessToken)

	if rec := e.refreshAttempt(login.RefreshToken, deviceAttempt); rec.Code != http.StatusOK {
		t.Fatalf("de eerste verversing gaf %d: %s", rec.Code, rec.Body.String())
	}

	var pair api.TokenPair
	for _, gap := range []time.Duration{3 * time.Minute, 20 * time.Hour} {
		wait(gap)
		rec := e.refreshAttempt(login.RefreshToken, deviceAttempt)
		if rec.Code != http.StatusOK {
			t.Fatalf("herhaling na %s gaf %d: %s", gap, rec.Code, rec.Body.String())
		}
		e.recordVariant("TokenPair", "attempt", http.MethodPost, refreshPath, rec)
		pair = decodePair(t, rec)
		if pair.AccessToken == "" || pair.RefreshToken == "" || pair.RefreshToken == login.RefreshToken {
			t.Fatalf("antwoord = %+v", pair)
		}
		if got := e.sessionOf(pair.AccessToken); got != sid {
			t.Fatalf("de herhaling gaf sessie %s, het toestel had %s", got, sid)
		}
	}

	if me := e.do(http.MethodGet, "/pleya/v1/users/me", nil, asUser(pair.AccessToken)); me.Code != http.StatusOK {
		t.Fatalf("het accesstoken uit de herhaling gaf %d", me.Code)
	}
	wait(15 * time.Minute)
	if rec := e.refreshAttempt(pair.RefreshToken, otherAttempt); rec.Code != http.StatusOK {
		t.Fatalf("het token uit de herhaling roteerde niet: %d %s", rec.Code, rec.Body.String())
	}
}

// Zonder kenmerk en met een ander kenmerk is het buiten het respijt hergebruik, met de
// foutcode en de intrekking van altijd.
func TestRefreshWithoutTheAttemptIsStillReuse(t *testing.T) {
	for name, body := range map[string]map[string]string{
		"zonder kenmerk": {},
		"ander kenmerk":  {"attempt_id": otherAttempt},
	} {
		t.Run(name, func(t *testing.T) {
			e := newEnv(t)
			e.setup(e.putSetupCode())
			wait := e.attemptClock()
			login := e.login("apple-tv")

			first := e.refreshAttempt(login.RefreshToken, deviceAttempt)
			if first.Code != http.StatusOK {
				t.Fatalf("de eerste verversing gaf %d", first.Code)
			}
			successor := decodePair(t, first)

			wait(3 * time.Minute)
			body["refresh_token"] = login.RefreshToken
			rec := e.refreshBody(body)
			if rec.Code != http.StatusUnauthorized {
				t.Fatalf("gaf %d: %s", rec.Code, rec.Body.String())
			}
			e.expectCode(rec, api.CodeRefreshTokenReused)
			if me := e.do(http.MethodGet, "/pleya/v1/users/me", nil, asUser(successor.AccessToken)); me.Code != http.StatusUnauthorized {
				t.Fatalf("het accesstoken van de ingetrokken sessie gaf %d", me.Code)
			}
		})
	}
}

// Het veld bestaat alleen in tokenmodus. Met cookie of cookie_upgrade weigert de server
// de aanvraag en verandert hij niets: geen rotatie, geen gewiste cookie, en het
// credential werkt daarna nog.
func TestAttemptIDInCookieModeIsRefusedAndRotatesNothing(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())

	t.Run("cookie", func(t *testing.T) {
		login := e.loginCookieMode("michel", "een-lang-genoeg-wachtwoord", sameOrigin, http.StatusOK)
		cookie := refreshCookie(t, login)
		before := e.tokenRows()

		rec := e.refreshBody(map[string]string{"credential_mode": "cookie", "attempt_id": deviceAttempt},
			withHeader("Origin", sameOrigin), withCookie(cookie))
		if rec.Code != http.StatusUnauthorized {
			t.Fatalf("gaf %d: %s", rec.Code, rec.Body.String())
		}
		e.expectCode(rec, api.CodeTokenInvalid)
		if c := refreshCookie(t, rec); c != nil {
			t.Fatalf("de weigering raakte de cookie aan: %+v", c)
		}
		if after := e.tokenRows(); after != before {
			t.Fatalf("%d tokenrijen, waren er %d", after, before)
		}

		again := e.refreshBody(map[string]string{"credential_mode": "cookie"},
			withHeader("Origin", sameOrigin), withCookie(cookie))
		if again.Code != http.StatusOK {
			t.Fatalf("de cookie werkt niet meer na de weigering: %d %s", again.Code, again.Body.String())
		}
	})

	t.Run("cookie_upgrade", func(t *testing.T) {
		old := e.login("browser").RefreshToken
		before := e.tokenRows()

		rec := e.refreshBody(map[string]string{"refresh_token": old, "credential_mode": "cookie_upgrade", "attempt_id": deviceAttempt},
			withHeader("Origin", sameOrigin))
		if rec.Code != http.StatusUnauthorized {
			t.Fatalf("gaf %d: %s", rec.Code, rec.Body.String())
		}
		e.expectCode(rec, api.CodeTokenInvalid)
		if c := refreshCookie(t, rec); c != nil {
			t.Fatalf("de weigering zette een cookie: %+v", c)
		}
		if after := e.tokenRows(); after != before {
			t.Fatalf("%d tokenrijen, waren er %d", after, before)
		}
		if again := e.refreshWith(old); again.Code != http.StatusOK {
			t.Fatalf("het token werkt niet meer na de weigering: %d %s", again.Code, again.Body.String())
		}
	})
}

// Een kapot kenmerk is een kapotte aanvraag: geweigerd zoals elk ander kapot lichaam,
// vóór de rotatie. Het token is daarna nog de kop.
func TestAMalformedAttemptIDIsRefusedAndRotatesNothing(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	token := e.login("apple-tv").RefreshToken
	before := e.tokenRows()

	malformed := map[string]any{
		"leeg":                 "",
		"te kort (21 tekens)":  strings.Repeat("a", 21),
		"te lang (129 tekens)": strings.Repeat("a", 129),
		"spatie":               strings.Repeat("a", 21) + " ",
		"opvulling":            strings.Repeat("a", 22) + "==",
		"plus en slash":        strings.Repeat("a", 20) + "+/",
		"geen ascii":           strings.Repeat("a", 21) + "é",
		"getal":                1234567890123456789,
		"null":                 nil,
		"lijst":                []string{deviceAttempt},
	}
	for name, value := range malformed {
		t.Run(name, func(t *testing.T) {
			rec := e.do(http.MethodPost, refreshPath, map[string]any{"refresh_token": token, "attempt_id": value}, withoutAuth)
			if rec.Code != http.StatusUnauthorized {
				t.Fatalf("gaf %d: %s", rec.Code, rec.Body.String())
			}
			e.expectCode(rec, api.CodeTokenInvalid)
		})
	}
	if after := e.tokenRows(); after != before {
		t.Fatalf("%d tokenrijen, waren er %d", after, before)
	}

	// De grenzen zelf zijn geldig, en het token is nog steeds de kop: RefreshOK en
	// geen herhaling, dus er is een rij bijgekomen en niets ingetrokken.
	for _, valid := range []string{strings.Repeat("a", 22), strings.Repeat("Z", 127) + "_", "-_" + strings.Repeat("0", 20)} {
		rec := e.refreshAttempt(token, valid)
		if rec.Code != http.StatusOK {
			t.Fatalf("een geldig kenmerk van %d tekens gaf %d: %s", len(valid), rec.Code, rec.Body.String())
		}
		token = decodePair(t, rec).RefreshToken
	}
}

// De body is gesloten, dus een client mag attempt_id alleen sturen als de server zegt
// dat hij het kent.
func TestInfoAnnouncesRefreshAttempt(t *testing.T) {
	e := newEnv(t)

	var info api.Info
	e.getJSON("/pleya/v1/info", "Info", http.StatusOK, &info)
	if !info.Capabilities.RefreshAttempt {
		t.Fatal("refresh_attempt staat uit terwijl POST /auth/refresh attempt_id kent")
	}
}

// Elke uitkomst die geen gewone rotatie is krijgt één regel met de sessie en een vaste
// reden. En geen ervan draagt iets waarmee een lezer van het log kan verversen: geen
// token, geen hash daarvan, geen kenmerk en geen hash daarvan.
func TestRefreshOutcomesAreLoggedWithSessionAndReasonAndNoSecrets(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	wait := e.attemptClock()
	var secrets []string
	secret := func(values ...string) {
		for _, v := range values {
			secrets = append(secrets, v,
				hex.EncodeToString(auth.HashOpaque(v)), hex.EncodeToString(auth.HashRefreshAttempt(v)),
				base64.StdEncoding.EncodeToString(auth.HashOpaque(v)), base64.StdEncoding.EncodeToString(auth.HashRefreshAttempt(v)),
				base64.RawURLEncoding.EncodeToString(auth.HashOpaque(v)), base64.RawURLEncoding.EncodeToString(auth.HashRefreshAttempt(v)))
		}
	}
	secret(deviceAttempt, otherAttempt)

	// expect doet één aanvraag en eist precies één regel met deze reden en sessie.
	expect := func(name, wantReason, wantSession string, request func() *httptest.ResponseRecorder) {
		t.Helper()
		from := len(e.logs.snapshot())
		rec := request()
		if pair := decodePair(t, rec); pair.RefreshToken != "" {
			secret(pair.RefreshToken)
		}
		lines := e.refreshLines(from)
		if len(lines) != 1 {
			t.Fatalf("%s: %d regels met een reden, verwacht 1: %+v", name, len(lines), lines)
		}
		session, hasSession := lines[0].attrs["session"]
		if lines[0].attrs["reason"] != wantReason || !hasSession || session != wantSession {
			t.Fatalf("%s: regel %q met %v; verwacht reason=%s session=%s", name, lines[0].message, lines[0].attrs, wantReason, wantSession)
		}
	}

	// Herhaling binnen het respijt, en daarna op het kenmerk.
	device := e.login("apple-tv")
	sid := e.sessionOf(device.AccessToken)
	secret(device.RefreshToken)
	first := e.refreshAttempt(device.RefreshToken, deviceAttempt)
	secret(decodePair(t, first).RefreshToken)
	if lines := e.refreshLines(0); len(lines) != 0 {
		t.Fatalf("een gewone rotatie logde een reden: %+v", lines)
	}
	wait(30 * time.Second)
	expect("respijt", "replayed_grace", sid, func() *httptest.ResponseRecorder {
		return e.refreshAttempt(device.RefreshToken, deviceAttempt)
	})
	wait(3 * time.Minute)
	expect("kenmerk", "replayed_attempt", sid, func() *httptest.ResponseRecorder {
		return e.refreshAttempt(device.RefreshToken, deviceAttempt)
	})

	// Hergebruik: hetzelfde token met een ander kenmerk.
	wait(3 * time.Minute)
	expect("hergebruik", "reused", sid, func() *httptest.ResponseRecorder {
		return e.refreshAttempt(device.RefreshToken, otherAttempt)
	})

	// Onbekend: nooit uitgegeven, dus zonder sessie, en het veld staat er toch.
	secret("dit-token-is-nooit-uitgegeven")
	expect("onbekend", "unknown", "", func() *httptest.ResponseRecorder {
		return e.refreshAttempt("dit-token-is-nooit-uitgegeven", deviceAttempt)
	})

	// Ingetrokken sessie waarvan het token nog open staat. De store maakt die stand
	// niet zelf (RevokeSession trekt de tokens mee in), dus de test zet hem neer.
	revoked := e.login("iphone")
	secret(revoked.RefreshToken)
	revokedSid := e.sessionOf(revoked.AccessToken)
	if _, err := e.pool.Exec(context.Background(), `UPDATE sessions SET revoked_at = now() WHERE id = $1`, revokedSid); err != nil {
		t.Fatal(err)
	}
	expect("ingetrokken sessie", "session_revoked", revokedSid, func() *httptest.ResponseRecorder {
		return e.refreshWith(revoked.RefreshToken)
	})

	// Verlopen.
	expired := e.login("ipad")
	secret(expired.RefreshToken)
	expiredSid := e.sessionOf(expired.AccessToken)
	wait(91 * 24 * time.Hour)
	expect("verlopen", "expired", expiredSid, func() *httptest.ResponseRecorder {
		return e.refreshAttempt(expired.RefreshToken, deviceAttempt)
	})

	for _, r := range e.logs.snapshot() {
		text := r.message
		for key, value := range r.attrs {
			text += " " + key + "=" + value
		}
		for _, s := range secrets {
			if strings.Contains(text, s) {
				t.Fatalf("een logregel draagt geheim materiaal: %q", text)
			}
		}
	}
}

// De twee grenzen op refresh loggen ook de sessie en een reden: de emmer van de sessie
// en de grens op wat een account schrijft.
func TestRefreshLimitsAreLoggedWithSessionAndReason(t *testing.T) {
	limited := func(e *env, from int) logRecord {
		e.t.Helper()
		var last *logRecord
		for _, r := range e.refreshLines(from) {
			if r.message == "refresh begrensd" {
				last = &r
			}
		}
		if last == nil {
			e.t.Fatal("geen regel 'refresh begrensd'")
		}
		return *last
	}

	t.Run("emmer van de sessie", func(t *testing.T) {
		e := newEnv(t)
		e.setup(e.putSetupCode())
		login := e.login("lus")
		head := e.spendBudget(login.RefreshToken)

		from := len(e.logs.snapshot())
		if rec := e.refreshWith(head); rec.Code != http.StatusTooManyRequests {
			t.Fatalf("gaf %d", rec.Code)
		}
		line := limited(e, from)
		if line.attrs["limiter"] != "session" || line.attrs["reason"] != "rate_limited" || line.attrs["session"] != e.sessionOf(login.AccessToken) {
			t.Fatalf("regel met %v", line.attrs)
		}
	})

	t.Run("schrijfgrens van het account", func(t *testing.T) {
		e := newEnv(t)
		e.setup(e.putSetupCode())

		// Elke sessie heeft een eigen emmer van refreshBurst; de eerste die daaronder
		// strandt, strandde op wat het account mag schrijven.
		for n := 1; ; n++ {
			if n > 10 {
				t.Fatalf("na %d sessies nog geen schrijfgrens", n-1)
			}
			login := e.login("sessie-" + strconv.Itoa(n))
			from := len(e.logs.snapshot())
			if e.rotateUntilRefused(login.RefreshToken) >= refreshBurst {
				continue
			}
			line := limited(e, from)
			if line.attrs["limiter"] != "write" || line.attrs["reason"] != "write_limited" || line.attrs["session"] != e.sessionOf(login.AccessToken) {
				t.Fatalf("regel met %v", line.attrs)
			}
			return
		}
	})
}
