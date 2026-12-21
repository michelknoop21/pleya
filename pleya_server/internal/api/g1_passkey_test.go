package api_test

import (
	"context"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/binary"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/api"
)

// G1 klasse c (Roadmap C-05/S16), contractvoorstel hoofdstuk 6 en 13: passkeys
// registreren en een akkoord met een assertie. De tests gebruiken een virtuele
// authenticator met een P-256-sleutel; geen echte passkey, geen echt apparaat.

const (
	secureOrigin = "https://pleya.example"
	secureRPID   = "pleya.example"
)

var b64 = base64.RawURLEncoding

// authenticator is een virtuele passkey: één P-256-sleutel en een teller.
type authenticator struct {
	key     *ecdsa.PrivateKey
	credID  []byte
	counter uint32
}

func newAuthenticator(t *testing.T) *authenticator {
	t.Helper()
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	credID := make([]byte, 16)
	_, _ = rand.Read(credID)
	return &authenticator{key: key, credID: credID}
}

// cbor-hulpjes: precies wat een attestatie van het formaat none nodig heeft.
func cborHead(major byte, n int) []byte {
	switch {
	case n < 24:
		return []byte{major<<5 | byte(n)}
	case n < 256:
		return []byte{major<<5 | 24, byte(n)}
	default:
		return []byte{major<<5 | 25, byte(n >> 8), byte(n)}
	}
}

func cborBytes(b []byte) []byte { return append(cborHead(2, len(b)), b...) }
func cborText(s string) []byte  { return append(cborHead(3, len(s)), s...) }

func (a *authenticator) coseKey() []byte {
	x := make([]byte, 32)
	y := make([]byte, 32)
	a.key.X.FillBytes(x)
	a.key.Y.FillBytes(y)
	out := []byte{0xA5, 0x01, 0x02, 0x03, 0x26, 0x20, 0x01, 0x21}
	out = append(out, cborBytes(x)...)
	out = append(out, 0x22)
	return append(out, cborBytes(y)...)
}

const (
	flagUP = 0x01
	flagUV = 0x04
	flagAT = 0x40
)

func authData(rpID string, flags byte, counter uint32, attested []byte) []byte {
	hash := sha256.Sum256([]byte(rpID))
	out := append([]byte{}, hash[:]...)
	out = append(out, flags)
	c := make([]byte, 4)
	binary.BigEndian.PutUint32(c, counter)
	out = append(out, c...)
	return append(out, attested...)
}

// attestation maakt een registratieantwoord voor challenge.
func (a *authenticator) attestation(challenge, origin, rpID string, flags byte) map[string]any {
	attested := make([]byte, 16) // AAGUID nul
	l := make([]byte, 2)
	binary.BigEndian.PutUint16(l, uint16(len(a.credID)))
	attested = append(attested, l...)
	attested = append(attested, a.credID...)
	attested = append(attested, a.coseKey()...)
	data := authData(rpID, flags|flagAT, 0, attested)

	obj := []byte{0xA3}
	obj = append(obj, cborText("fmt")...)
	obj = append(obj, cborText("none")...)
	obj = append(obj, cborText("attStmt")...)
	obj = append(obj, 0xA0)
	obj = append(obj, cborText("authData")...)
	obj = append(obj, cborBytes(data)...)

	client, _ := json.Marshal(map[string]any{"type": "webauthn.create", "challenge": challenge, "origin": origin, "crossOrigin": false})
	return map[string]any{
		"id": b64.EncodeToString(a.credID), "rawId": b64.EncodeToString(a.credID), "type": "public-key",
		"response": map[string]any{
			"clientDataJSON": b64.EncodeToString(client), "attestationObject": b64.EncodeToString(obj),
			"transports": []string{"internal"},
		},
	}
}

// assertion ondertekent challenge met de gegeven teller en vlaggen.
func (a *authenticator) assertion(t *testing.T, challenge, origin, rpID string, flags byte, counter uint32) map[string]any {
	t.Helper()
	data := authData(rpID, flags, counter, nil)
	client, _ := json.Marshal(map[string]any{"type": "webauthn.get", "challenge": challenge, "origin": origin, "crossOrigin": false})
	clientHash := sha256.Sum256(client)
	digest := sha256.Sum256(append(append([]byte{}, data...), clientHash[:]...))
	sig, err := ecdsa.SignASN1(rand.Reader, a.key, digest[:])
	if err != nil {
		t.Fatal(err)
	}
	return map[string]any{
		"id": b64.EncodeToString(a.credID), "rawId": b64.EncodeToString(a.credID), "type": "public-key",
		"response": map[string]any{
			"clientDataJSON": b64.EncodeToString(client), "authenticatorData": b64.EncodeToString(data),
			"signature": b64.EncodeToString(sig),
		},
	}
}

func secure(path string) string { return secureOrigin + path }

// enableSecureContext zet web_origin op de HTTPS-route van de test.
func (e *env) enableSecureContext() {
	e.t.Helper()
	if rec := e.do(http.MethodPatch, "/pleya/v1/settings", map[string]any{"web_origin": secureOrigin}); rec.Code != http.StatusOK {
		e.t.Fatalf("web_origin zetten: %d %s", rec.Code, rec.Body.String())
	}
}

func challengeOf(t *testing.T, raw []byte, path ...string) string {
	t.Helper()
	var v any
	if err := json.Unmarshal(raw, &v); err != nil {
		t.Fatalf("opties onleesbaar: %v", err)
	}
	for _, p := range path {
		m, _ := v.(map[string]any)
		v = m[p]
	}
	s, _ := v.(string)
	if s == "" {
		t.Fatalf("geen challenge op %v in %s", path, raw)
	}
	return s
}

// registerPasskey registreert a voor de gebruiker achter opts, over HTTPS.
func (e *env) registerPasskey(a *authenticator, password string, confirm *authenticator, opts ...func(*http.Request)) *httptest.ResponseRecorder {
	e.t.Helper()
	start := e.do(http.MethodPost, secure("/pleya/v1/auth/webauthn/registration/options"), map[string]any{"password": password}, opts...)
	if start.Code != http.StatusOK {
		e.t.Fatalf("registratieopties: %d %s", start.Code, start.Body.String())
	}
	e.record("PasskeyRegistrationOptions", http.MethodPost, "/pleya/v1/auth/webauthn/registration/options", start)
	body := map[string]any{"name": "Testpasskey", "credential": a.attestation(challengeOf(e.t, start.Body.Bytes(), "creation", "challenge"), secureOrigin, secureRPID, flagUP|flagUV)}
	if confirm != nil {
		confirm.counter++
		body["confirmation"] = confirm.assertion(e.t, challengeOf(e.t, start.Body.Bytes(), "confirmation", "challenge"), secureOrigin, secureRPID, flagUP|flagUV, confirm.counter)
	}
	return e.do(http.MethodPost, secure("/pleya/v1/auth/webauthn/registration"), body, opts...)
}

// approvalChallenge vraagt de opties voor een akkoord en geeft de challenge.
func (e *env) approvalChallenge(op api.OperationWire, opts ...func(*http.Request)) string {
	e.t.Helper()
	rec := e.do(http.MethodPost, secure(operationsPath+"/"+op.ID+"/approve/options"), nil, opts...)
	if rec.Code != http.StatusOK || !strings.Contains(rec.Body.String(), `"method":"passkey"`) {
		e.t.Fatalf("akkoordopties: %d %s", rec.Code, rec.Body.String())
	}
	e.record("OperationApprovalOptions", http.MethodPost, operationsPath+"/{operation_id}/approve/options", rec)
	return challengeOf(e.t, rec.Body.Bytes(), "public_key", "challenge")
}

func (e *env) approveWithAssertion(op api.OperationWire, assertion map[string]any, opts ...func(*http.Request)) *httptest.ResponseRecorder {
	e.t.Helper()
	return e.do(http.MethodPost, secure(operationsPath+"/"+op.ID+"/approve"), map[string]any{
		"preview_revision": op.PreviewRevision, "webauthn": assertion,
	}, opts...)
}

// classCOp bereidt een klasse-c-operation voor die in een test geen kwaad
// doet: de bibliotheekrechten van een lid leegmaken.
func (e *env) classCOp(agent func(*http.Request), memberID string) api.OperationWire {
	e.t.Helper()
	op := e.prepareOp("setUserPermissions", map[string]any{
		"path": map[string]any{"id": memberID}, "body": map[string]any{"permissions": []any{}},
	}, opKey("c"), agent)
	if op.Class != "c" {
		e.t.Fatalf("klasse %q, verwacht c", op.Class)
	}
	return op
}

type passkeyFixture struct {
	e      *env
	agent  func(*http.Request)
	key    *authenticator
	member string
}

func newPasskeyFixture(t *testing.T) passkeyFixture {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.enableSecureContext()
	tok := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	key := newAuthenticator(t)
	if rec := e.registerPasskey(key, "een-lang-genoeg-wachtwoord", nil); rec.Code != http.StatusOK {
		t.Fatalf("registreren: %d %s", rec.Code, rec.Body.String())
	} else {
		e.record("Passkey", http.MethodPost, "/pleya/v1/auth/webauthn/registration", rec)
	}
	member := e.createUser("member", "lid")
	return passkeyFixture{e: e, agent: asToken(tok.Secret), key: key, member: member.String()}
}

// Het hele pad van klasse c met een passkey.
func TestG1ClassCApprovedWithAPasskey(t *testing.T) {
	f := newPasskeyFixture(t)
	e := f.e

	list := e.do(http.MethodGet, "/pleya/v1/auth/webauthn/credentials", nil)
	if list.Code != http.StatusOK || !strings.Contains(list.Body.String(), "Testpasskey") {
		t.Fatalf("passkeylijst: %d %s", list.Code, list.Body.String())
	}
	e.record("PasskeyList", http.MethodGet, "/pleya/v1/auth/webauthn/credentials", list)
	if strings.Contains(list.Body.String(), b64.EncodeToString(f.key.coseKey())) {
		t.Error("de lijst draagt sleutelmateriaal")
	}

	op := f.e.classCOp(f.agent, f.member)
	f.key.counter = 1
	rec := e.approveWithAssertion(op, f.key.assertion(t, e.approvalChallenge(op), secureOrigin, secureRPID, flagUP|flagUV, 1))
	if rec.Code != http.StatusOK {
		t.Fatalf("akkoord met passkey: %d %s", rec.Code, rec.Body.String())
	}
	e.record("Operation", http.MethodPost, operationsPath+"/{operation_id}/approve", rec)
	if got := decodeOp(t, rec); got.Approval == nil || got.Approval.Method != "passkey" {
		t.Fatalf("akkoord: %+v", got)
	}
	done := decodeOp(t, e.executeOp(op, http.StatusOK, f.agent))
	if done.State != "executed" {
		t.Fatalf("uitgevoerd: %+v", done)
	}
}

// Negatieve controle 10: klasse c zonder passkey, zonder user verification,
// voor een andere operation of gebruiker, met een verkeerde origin of
// rpIdHash, met een lagere signCount, en zonder HTTPS-route.
func TestG1ClassCRefusesEveryBadAssertion(t *testing.T) {
	f := newPasskeyFixture(t)
	e := f.e
	refused := func(name string, rec *httptest.ResponseRecorder, code string) {
		t.Helper()
		if errorCode(t, rec) != code {
			t.Errorf("%s: %d %s, verwacht %s", name, rec.Code, rec.Body.String(), code)
		}
		e.record("ErrorEnvelope", http.MethodPost, operationsPath+"/{operation_id}/approve", rec)
	}

	// Zonder assertie.
	op := e.classCOp(f.agent, f.member)
	rec := e.do(http.MethodPost, secure(operationsPath+"/"+op.ID+"/approve"), map[string]any{"preview_revision": op.PreviewRevision})
	refused("zonder passkey", rec, "operation.passkey_required")

	// Zonder user verification.
	ch := e.approvalChallenge(op)
	refused("zonder UV", e.approveWithAssertion(op, f.key.assertion(t, ch, secureOrigin, secureRPID, flagUP, 1)), "operation.passkey_required")
	// Verkeerde origin.
	refused("verkeerde origin", e.approveWithAssertion(op, f.key.assertion(t, ch, "https://evil.example", secureRPID, flagUP|flagUV, 1)), "operation.passkey_required")
	// Verkeerde rpIdHash.
	refused("verkeerde rpIdHash", e.approveWithAssertion(op, f.key.assertion(t, ch, secureOrigin, "evil.example", flagUP|flagUV, 1)), "operation.passkey_required")
	// Een andere sleutel met hetzelfde credential-id.
	forged := newAuthenticator(t)
	forged.credID = f.key.credID
	refused("verkeerde handtekening", e.approveWithAssertion(op, forged.assertion(t, ch, secureOrigin, secureRPID, flagUP|flagUV, 1)), "operation.passkey_required")

	// Een assertie voor een andere operation.
	other := e.classCOp(f.agent, f.member)
	otherCh := e.approvalChallenge(other)
	refused("andere operation", e.approveWithAssertion(op, f.key.assertion(t, otherCh, secureOrigin, secureRPID, flagUP|flagUV, 1)), "operation.passkey_required")

	// Een challenge die aan een andere gebruiker hangt: een tweede beheerder
	// vraagt opties, de owner tekent die challenge.
	admin2 := e.createUser("admin", "tweede-beheerder")
	admin2Session := e.loginAs("tweede-beheerder", "een-lang-genoeg-wachtwoord", http.StatusOK)
	key2 := newAuthenticator(t)
	if rec := e.registerPasskey(key2, "een-lang-genoeg-wachtwoord", nil, asUser(admin2Session)); rec.Code != http.StatusOK {
		t.Fatalf("tweede passkey: %d %s", rec.Code, rec.Body.String())
	}
	_ = admin2
	ch2 := e.approvalChallenge(op, asUser(admin2Session))
	refused("challenge van een ander", e.approveWithAssertion(op, f.key.assertion(t, ch2, secureOrigin, secureRPID, flagUP|flagUV, 1)), "operation.passkey_required")
	// En de sleutel van die ander op de challenge van de owner.
	refused("passkey van een ander", e.approveWithAssertion(op, key2.assertion(t, ch, secureOrigin, secureRPID, flagUP|flagUV, 1)), "operation.passkey_required")

	// Nog niets goedgekeurd.
	var state string
	_ = e.pool.QueryRow(context.Background(), `SELECT state FROM management_operations WHERE id = $1`, op.ID).Scan(&state)
	if state != "awaiting_approval" {
		t.Fatalf("na de weigeringen: %q", state)
	}

	// De echte assertie werkt wel, met teller 5.
	if rec := e.approveWithAssertion(op, f.key.assertion(t, ch, secureOrigin, secureRPID, flagUP|flagUV, 5)); rec.Code != http.StatusOK {
		t.Fatalf("geldige assertie: %d %s", rec.Code, rec.Body.String())
	}

	// Een lagere signCount weigert en zet de passkey op verdacht.
	third := e.classCOp(f.agent, f.member)
	ch3 := e.approvalChallenge(third)
	refused("lagere signCount", e.approveWithAssertion(third, f.key.assertion(t, ch3, secureOrigin, secureRPID, flagUP|flagUV, 3)), "operation.passkey_required")
	var suspect bool
	_ = e.pool.QueryRow(context.Background(), `SELECT suspect FROM webauthn_credentials WHERE credential_id = $1`, f.key.credID).Scan(&suspect)
	if !suspect {
		t.Error("de passkey met de lagere teller staat niet op verdacht")
	}
	// Een verdachte passkey keurt niets meer goed, ook niet met een hogere teller.
	if rec := e.do(http.MethodPost, secure(operationsPath+"/"+third.ID+"/approve/options"), nil); errorCode(t, rec) != "operation.passkey_required" {
		t.Errorf("opties met alleen een verdachte passkey: %d %s", rec.Code, rec.Body.String())
	}
	refused("verdacht, hogere teller", e.approveWithAssertion(third, f.key.assertion(t, ch3, secureOrigin, secureRPID, flagUP|flagUV, 9)), "operation.passkey_required")

	// Zonder HTTPS-route: over gewoon http, en met web_origin op http.
	plain := e.do(http.MethodPost, operationsPath+"/"+third.ID+"/approve/options", nil)
	if plain.Code != http.StatusConflict || errorCode(t, plain) != "operation.secure_context_required" {
		t.Errorf("opties over http: %d %s", plain.Code, plain.Body.String())
	}
	e.record("ErrorEnvelope", http.MethodPost, operationsPath+"/{operation_id}/approve/options", plain)
	if rec := e.do(http.MethodPatch, "/pleya/v1/settings", map[string]any{"web_origin": "http://nas.local:8832"}); rec.Code != http.StatusOK {
		t.Fatalf("web_origin terugzetten: %d %s", rec.Code, rec.Body.String())
	}
	rec = e.do(http.MethodPost, operationsPath, map[string]any{
		"capability": "setUserPermissions", "params": map[string]any{"path": map[string]any{"id": f.member}, "body": map[string]any{"permissions": []any{}}},
		"idempotency_key": opKey("nohttps"),
	}, f.agent)
	if rec.Code != http.StatusConflict || errorCode(t, rec) != "operation.secure_context_required" {
		t.Errorf("voorbereiden zonder https-route: %d %s", rec.Code, rec.Body.String())
	}
	e.record("ErrorEnvelope", http.MethodPost, operationsPath, rec)
}

// Negatieve controle 6 (deel WebAuthn): een verlopen of hergebruikte challenge.
func TestG1ExpiredOrReusedChallengeIsRefused(t *testing.T) {
	f := newPasskeyFixture(t)
	e := f.e

	// Verlopen: drie minuten na de opties.
	op := e.classCOp(f.agent, f.member)
	ch := e.approvalChallenge(op)
	later := time.Now().Add(3 * time.Minute)
	e.server.SetClock(func() time.Time { return later })
	rec := e.approveWithAssertion(op, f.key.assertion(t, ch, secureOrigin, secureRPID, flagUP|flagUV, 1))
	if errorCode(t, rec) != "operation.passkey_required" {
		t.Errorf("verlopen challenge: %d %s", rec.Code, rec.Body.String())
	}
	e.server.SetClock(time.Now)

	// Hergebruikt: een geslaagd akkoord verbruikt de challenge. Zet de
	// operation terug alsof er niets gebeurd was; dezelfde assertie werkt niet
	// nog eens.
	op2 := e.classCOp(f.agent, f.member)
	ch2 := e.approvalChallenge(op2)
	assertion := f.key.assertion(t, ch2, secureOrigin, secureRPID, flagUP|flagUV, 2)
	if rec := e.approveWithAssertion(op2, assertion); rec.Code != http.StatusOK {
		t.Fatalf("eerste akkoord: %d %s", rec.Code, rec.Body.String())
	}
	if _, err := e.pool.Exec(context.Background(), `DELETE FROM management_approvals WHERE operation_id = $1`, op2.ID); err != nil {
		t.Fatal(err)
	}
	if _, err := e.pool.Exec(context.Background(), `UPDATE management_operations SET state = 'awaiting_approval' WHERE id = $1`, op2.ID); err != nil {
		t.Fatal(err)
	}
	// Ook met een hogere teller, zodat alleen de challenge het verschil maakt.
	reuse := f.key.assertion(t, ch2, secureOrigin, secureRPID, flagUP|flagUV, 3)
	if rec := e.approveWithAssertion(op2, reuse); errorCode(t, rec) != "operation.passkey_required" {
		t.Errorf("hergebruikte challenge: %d %s", rec.Code, rec.Body.String())
	}

}

// Negatieve controle 11: passkeyregistratie via een API-token, buiten HTTPS,
// of zonder het wachtwoord opnieuw; en een tweede passkey zonder bevestiging
// door de eerste.
func TestG1PasskeyRegistrationRefusals(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.enableSecureContext()
	tok := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	path := "/pleya/v1/auth/webauthn/registration/options"
	good := map[string]any{"password": "een-lang-genoeg-wachtwoord"}

	if rec := e.do(http.MethodPost, secure(path), good, asToken(tok.Secret)); rec.Code != http.StatusForbidden || errorCode(t, rec) != "operation.approval_channel_forbidden" {
		t.Errorf("via API-token: %d %s", rec.Code, rec.Body.String())
	} else {
		e.record("ErrorEnvelope", http.MethodPost, path, rec)
	}
	if rec := e.do(http.MethodGet, "/pleya/v1/auth/webauthn/credentials", nil, asToken(tok.Secret)); rec.Code != http.StatusForbidden {
		t.Errorf("lijst via API-token: %d", rec.Code)
	} else {
		e.record("ErrorEnvelope", http.MethodGet, "/pleya/v1/auth/webauthn/credentials", rec)
	}
	if rec := e.do(http.MethodPost, path, good); rec.Code != http.StatusConflict || errorCode(t, rec) != "operation.secure_context_required" {
		t.Errorf("buiten HTTPS: %d %s", rec.Code, rec.Body.String())
	} else {
		e.record("ErrorEnvelope", http.MethodPost, path, rec)
	}
	if rec := e.do(http.MethodPost, secure(path), map[string]any{"password": "fout-wachtwoord-hier"}); rec.Code != http.StatusUnauthorized || errorCode(t, rec) != "auth.invalid_credentials" {
		t.Errorf("fout wachtwoord: %d %s", rec.Code, rec.Body.String())
	} else {
		e.record("ErrorEnvelope", http.MethodPost, path, rec)
	}
	if rec := e.do(http.MethodPost, secure(path), map[string]any{}); rec.Code != http.StatusBadRequest {
		t.Errorf("zonder wachtwoord: %d %s", rec.Code, rec.Body.String())
	} else {
		e.record("ErrorEnvelope", http.MethodPost, path, rec)
	}

	// De afronding zelf weigert een token en gewoon http ook.
	first := newAuthenticator(t)
	start := e.do(http.MethodPost, secure(path), good)
	attestation := first.attestation(challengeOf(t, start.Body.Bytes(), "creation", "challenge"), secureOrigin, secureRPID, flagUP|flagUV)
	finish := "/pleya/v1/auth/webauthn/registration"
	if rec := e.do(http.MethodPost, secure(finish), map[string]any{"name": "x", "credential": attestation}, asToken(tok.Secret)); rec.Code != http.StatusForbidden {
		t.Errorf("afronden via token: %d %s", rec.Code, rec.Body.String())
	} else {
		e.record("ErrorEnvelope", http.MethodPost, finish, rec)
	}
	if rec := e.do(http.MethodPost, finish, map[string]any{"name": "x", "credential": attestation}); rec.Code != http.StatusConflict {
		t.Errorf("afronden over http: %d %s", rec.Code, rec.Body.String())
	} else {
		e.record("ErrorEnvelope", http.MethodPost, finish, rec)
	}
	// Zonder user verification.
	noUV := first.attestation(challengeOf(t, start.Body.Bytes(), "creation", "challenge"), secureOrigin, secureRPID, flagUP)
	if rec := e.do(http.MethodPost, secure(finish), map[string]any{"name": "x", "credential": noUV}); rec.Code != http.StatusForbidden || errorCode(t, rec) != "operation.passkey_required" {
		t.Errorf("attestatie zonder UV: %d %s", rec.Code, rec.Body.String())
	} else {
		e.record("ErrorEnvelope", http.MethodPost, finish, rec)
	}
	if rec := e.do(http.MethodPost, secure(finish), map[string]any{"name": "Eerste", "credential": attestation}); rec.Code != http.StatusOK {
		t.Fatalf("eerste passkey: %d %s", rec.Code, rec.Body.String())
	}
	// Dezelfde challenge een tweede keer.
	if rec := e.do(http.MethodPost, secure(finish), map[string]any{"name": "Nog eens", "credential": attestation}); rec.Code != http.StatusForbidden {
		t.Errorf("hergebruikte registratiechallenge: %d %s", rec.Code, rec.Body.String())
	}

	// Een tweede passkey vraagt de bevestiging van de eerste.
	second := newAuthenticator(t)
	start2 := e.do(http.MethodPost, secure(path), good)
	if !strings.Contains(start2.Body.String(), `"confirmation"`) {
		t.Fatalf("geen bevestiging gevraagd: %s", start2.Body.String())
	}
	att2 := second.attestation(challengeOf(t, start2.Body.Bytes(), "creation", "challenge"), secureOrigin, secureRPID, flagUP|flagUV)
	if rec := e.do(http.MethodPost, secure(finish), map[string]any{"name": "Tweede", "credential": att2}); rec.Code != http.StatusForbidden {
		t.Errorf("tweede passkey zonder bevestiging: %d %s", rec.Code, rec.Body.String())
	}
	// Bevestigd door een vreemde sleutel.
	stranger := newAuthenticator(t)
	stranger.credID = first.credID
	conf := challengeOf(t, start2.Body.Bytes(), "confirmation", "challenge")
	if rec := e.do(http.MethodPost, secure(finish), map[string]any{"name": "Tweede", "credential": att2,
		"confirmation": stranger.assertion(t, conf, secureOrigin, secureRPID, flagUP|flagUV, 1)}); rec.Code != http.StatusForbidden {
		t.Errorf("tweede passkey met valse bevestiging: %d %s", rec.Code, rec.Body.String())
	}
	if rec := e.do(http.MethodPost, secure(finish), map[string]any{"name": "Tweede", "credential": att2,
		"confirmation": first.assertion(t, conf, secureOrigin, secureRPID, flagUP|flagUV, 1)}); rec.Code != http.StatusOK {
		t.Errorf("tweede passkey met bevestiging: %d %s", rec.Code, rec.Body.String())
	}

	// Verwijderen vraagt het wachtwoord, en kost geen toegang.
	var pk string
	_ = e.pool.QueryRow(context.Background(), `SELECT id::text FROM webauthn_credentials WHERE name = 'Eerste'`).Scan(&pk)
	del := "/pleya/v1/auth/webauthn/credentials/" + pk
	if rec := e.do(http.MethodDelete, del, map[string]any{"password": "fout-wachtwoord-hier"}); rec.Code != http.StatusUnauthorized {
		t.Errorf("verwijderen met fout wachtwoord: %d", rec.Code)
	}
	if rec := e.do(http.MethodDelete, del, map[string]any{"password": "een-lang-genoeg-wachtwoord"}, asToken(tok.Secret)); rec.Code != http.StatusForbidden {
		t.Errorf("verwijderen via token: %d", rec.Code)
	} else {
		e.record("ErrorEnvelope", http.MethodDelete, "/pleya/v1/auth/webauthn/credentials/{credential_id}", rec)
	}
	if rec := e.do(http.MethodDelete, del, map[string]any{"password": "een-lang-genoeg-wachtwoord"}); rec.Code != http.StatusNoContent {
		t.Errorf("verwijderen: %d %s", rec.Code, rec.Body.String())
	}
	e.loginAs("michel", "een-lang-genoeg-wachtwoord", http.StatusOK)
}
