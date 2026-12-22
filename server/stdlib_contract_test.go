package main

// Legt gedrag vast dat de relay niet zelf schrijft maar van de
// standaardbibliotheek erft: routering, voorwaardelijke antwoorden en
// JSON-verwerking. Een nieuwe Go-versie kan dat onder de app vandaan
// veranderen zonder dat er hier een regel wijzigt. Deze tests horen dus op de
// oude en op de nieuwe versie groen te zijn.
//
// Alles draait tegen httptest op loopback, nooit tegen ice.pleya.app.

import (
	"io"
	"net/http"
	"strings"
	"testing"
	"time"

	"github.com/gorilla/websocket"
)

// noRedirect toont de omleiding zelf in plaats van hem te volgen.
var noRedirect = &http.Client{
	CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
}

func doNoRedirect(t *testing.T, method, url, body string, headers map[string]string) (*http.Response, string) {
	t.Helper()
	req, err := http.NewRequest(method, url, strings.NewReader(body))
	if err != nil {
		t.Fatalf("new request: %v", err)
	}
	for k, v := range headers {
		req.Header.Set(k, v)
	}
	resp, err := noRedirect.Do(req)
	if err != nil {
		t.Fatalf("%s %s: %v", method, url, err)
	}
	defer resp.Body.Close()
	got, err := io.ReadAll(resp.Body)
	if err != nil {
		t.Fatalf("%s %s: body: %v", method, url, err)
	}
	return resp, string(got)
}

// De app roept vaste paden aan. Die horen rechtstreeks te antwoorden: een
// omleiding kan een POST in een GET veranderen.
func TestAppPathsAnswerWithoutRedirect(t *testing.T) {
	// Via de omgeving, zodat ook de OAuth-routes uit newMux komen. Geen van deze
	// aanvragen gaat naar de dienst zelf.
	t.Setenv("OAUTH_BASE_URL", "http://127.0.0.1")
	t.Setenv("MAL_CLIENT_ID", "mal-id")
	relay := newRelayHarness(t)
	png := "\x89PNG\r\n\x1a\nrest"

	for _, tc := range []struct {
		method, url, body string
		want              int
	}{
		{http.MethodGet, relay.baseURL + "/health", "", http.StatusOK},
		{http.MethodPost, relay.baseURL + "/logs", "regel", http.StatusOK},
		{http.MethodPost, relay.baseURL + "/posters", png, http.StatusOK},
		{http.MethodGet, relay.baseURL + "/relay", "", http.StatusBadRequest}, // geen upgrade
		{http.MethodPost, relay.baseURL + "/auth/start", `{"service":"mal"}`, http.StatusOK},
		{http.MethodGet, relay.baseURL + "/auth/done", "", http.StatusOK},
		{http.MethodGet, relay.baseURL + "/auth/result?session=weg", "", http.StatusGone},
	} {
		resp, _ := doNoRedirect(t, tc.method, tc.url, tc.body, nil)
		if resp.StatusCode != tc.want {
			t.Errorf("%s %s: status=%d want %d", tc.method, tc.url, resp.StatusCode, tc.want)
		}
	}
}

// ServeMux leidt een onvolledig of dubbel pad om naar het nette pad. De
// statuscode verschilt per Go-versie (301 of 307), het doel niet.
func TestMuxRedirectsToCleanPath(t *testing.T) {
	h := newOAuthHarness(t)
	for path, want := range map[string]string{
		"/auth":        "/auth/",
		"//auth/done":  "/auth/done",
		"/auth/./done": "/auth/done",
	} {
		resp, _ := doNoRedirect(t, http.MethodGet, h.base+path, "", nil)
		if resp.StatusCode != http.StatusMovedPermanently && resp.StatusCode != http.StatusTemporaryRedirect {
			t.Errorf("%s: status=%d want 301 of 307", path, resp.StatusCode)
		}
		if got := resp.Header.Get("Location"); got != want {
			t.Errorf("%s: Location=%q want %q", path, got, want)
		}
	}
}

func TestPosterConditionalAndRangeRequests(t *testing.T) {
	h := newRelayHarness(t)
	payload := "\x89PNG\r\n\x1a\n0123456789"
	out := postPosterAndDecode(t, h.baseURL, "9.1.0.1", []byte(payload))
	url := h.baseURL + out.URL

	full, body := doNoRedirect(t, http.MethodGet, url, "", nil)
	if full.StatusCode != http.StatusOK || body != payload {
		t.Fatalf("status=%d body=%q", full.StatusCode, body)
	}
	if cc := full.Header.Get("Cache-Control"); !strings.HasPrefix(cc, "public, max-age=") {
		t.Errorf("Cache-Control=%q", cc)
	}
	modified := full.Header.Get("Last-Modified")
	if _, err := http.ParseTime(modified); err != nil {
		t.Fatalf("Last-Modified=%q: %v", modified, err)
	}

	cached, body := doNoRedirect(t, http.MethodGet, url, "", map[string]string{"If-Modified-Since": modified})
	if cached.StatusCode != http.StatusNotModified || body != "" {
		t.Errorf("If-Modified-Since: status=%d body=%q want 304 zonder body", cached.StatusCode, body)
	}

	part, body := doNoRedirect(t, http.MethodGet, url, "", map[string]string{"Range": "bytes=8-11"})
	if part.StatusCode != http.StatusPartialContent || body != "0123" {
		t.Errorf("Range: status=%d body=%q want 206 0123", part.StatusCode, body)
	}
	if cr := part.Header.Get("Content-Range"); cr != "bytes 8-11/18" {
		t.Errorf("Content-Range=%q", cr)
	}
}

// Een kapot antwoord op een onmogelijk bereik kan de verbinding afbreken, dus
// hier telt alleen de statusregel en niet de body.
func TestPosterUnsatisfiableRange(t *testing.T) {
	h := newRelayHarness(t)
	out := postPosterAndDecode(t, h.baseURL, "9.1.0.2", []byte("\x89PNG\r\n\x1a\n0123456789"))
	req, _ := http.NewRequest(http.MethodGet, h.baseURL+out.URL, nil)
	req.Header.Set("Range", "bytes=500-")
	resp := httpDo(t, req)
	resp.Body.Close()
	if resp.StatusCode != http.StatusRequestedRangeNotSatisfiable {
		t.Fatalf("status=%d want 416", resp.StatusCode)
	}
}

// Watch Together stuurt zijn eigen JSON als payload. De relay leest die niet,
// maar hij gaat wel door de encoder heen; wat er bij de ander aankomt hoort
// byte voor byte vast te staan.
func TestRelayPayloadBytesAreStable(t *testing.T) {
	h := newRelayHarness(t)
	host := h.dial(t, "8.1.0.1")
	host.send(clientMsg{Type: "create", SessionID: "BYTES", PeerID: "H"})
	host.expect("created")
	guest := h.dial(t, "8.1.0.2")
	guest.send(clientMsg{Type: "join", SessionID: "BYTES", PeerID: "G"})
	guest.expect("joined")
	host.expect("peerJoined")

	for _, tc := range []struct{ name, in, want string }{
		{"witruimte vervalt", `{ "a" : [ 1, 2 ] }`, `{"a":[1,2]}`},
		{"volgorde en dubbele sleutel blijven", `{"z":1,"a":2,"z":3}`, `{"z":1,"a":2,"z":3}`},
		{"getallen blijven letterlijk", `[9007199254740993,1.0,1e3,-0]`, `[9007199254740993,1.0,1e3,-0]`},
		{"html-tekens worden escapes", `"<a href='x'>&</a>"`, `"\u003ca href='x'\u003e\u0026\u003c/a\u003e"`},
		{"unicode blijft", `"Amélie 雪 \u00e9"`, `"Amélie 雪 \u00e9"`},
		{"tekst en null", `[null,true,"",{}]`, `[null,true,"",{}]`},
	} {
		host.sendRaw([]byte(`{"type":"broadcast","payload":` + tc.in + `}`))
		if err := guest.conn.SetReadDeadline(time.Now().Add(2 * time.Second)); err != nil {
			t.Fatal(err)
		}
		kind, got, err := guest.conn.ReadMessage()
		if err != nil {
			t.Fatalf("%s: read: %v", tc.name, err)
		}
		want := `{"type":"message","from":"H","payload":` + tc.want + `}`
		if kind != websocket.TextMessage || string(got) != want {
			t.Errorf("%s:\n got %s\nwant %s", tc.name, got, want)
		}
	}
}

// De decoder is soepel: hoofdletters in veldnamen, onbekende velden, een
// dubbele sleutel (de laatste telt) en tekst na het object. Oudere apps mogen
// daar niet ineens op stuklopen.
func TestJSONInputStaysLenient(t *testing.T) {
	h := newOAuthHarness(t)
	for i, tc := range []struct {
		body string
		want int
	}{
		{`{"SERVICE":"mal"}`, http.StatusOK},
		{`{"service":"mal","extra":{"x":1}}`, http.StatusOK},
		{`{"service":"onbekend","service":"mal"}`, http.StatusOK},
		{`{"service":"mal"} rest`, http.StatusOK},
		{"{\"service\":\"mal\",\"x\":\"\xff\"}", http.StatusOK},
		{`{"service":1}`, http.StatusBadRequest},
		{`{"service":null}`, http.StatusBadRequest},
		{``, http.StatusBadRequest},
	} {
		ip := "8.2.0." + string(rune('1'+i))
		resp, body := doNoRedirect(t, http.MethodPost, h.base+"/auth/start", tc.body, map[string]string{"X-Forwarded-For": ip})
		if resp.StatusCode != tc.want {
			t.Errorf("%q: status=%d want %d (%s)", tc.body, resp.StatusCode, tc.want, strings.TrimSpace(body))
		}
	}
}

// Wat de app van /auth/result leest, inclusief een wachtende aanvraag die pas
// antwoord krijgt als de callback binnenkomt.
func TestOAuthWaitingResultGetsExactBody(t *testing.T) {
	h := newOAuthHarness(t)
	h.upstream.setReply(http.StatusOK, `{"token_type":"Bearer","access_token":"a<b","refresh_token":"r","expires_in":60}`)
	sess, _ := h.startSession(t, "mal", "8.3.0.1")

	type answer struct {
		status int
		body   string
		err    error
	}
	done := make(chan answer, 1)
	go func() {
		resp, err := http.Get(h.base + "/auth/result?session=" + sess)
		if err != nil {
			done <- answer{err: err}
			return
		}
		defer resp.Body.Close()
		body, err := io.ReadAll(resp.Body)
		done <- answer{resp.StatusCode, string(body), err}
	}()
	select {
	case a := <-done:
		t.Fatalf("antwoord voor de callback: %+v", a)
	case <-time.After(100 * time.Millisecond):
	}

	cb := httpGet(t, h.base+"/auth/mal/callback?code=c&state="+sess)
	cb.Body.Close()
	if cb.StatusCode != http.StatusOK {
		t.Fatalf("callback status=%d", cb.StatusCode)
	}
	select {
	case a := <-done:
		want := `{"accessToken":"a\u003cb","refreshToken":"r","expiresIn":60}` + "\n"
		if a.err != nil || a.status != http.StatusOK || a.body != want {
			t.Fatalf("got %+v want 200 %q", a, want)
		}
	case <-time.After(5 * time.Second):
		t.Fatal("wachtende /auth/result kreeg geen antwoord")
	}
}
