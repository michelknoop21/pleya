package api_test

import (
	"context"
	"net/http"
	"strings"
	"testing"
)

// Regressietests bij review A van PR #738 (G1): passkeys verwijderen en
// registreren zonder de bevestiging te omzeilen, en één poging per challenge.

const ownPassword = "een-lang-genoeg-wachtwoord"

func (e *env) passkeyCount(userID string) int {
	e.t.Helper()
	var n int
	q := `SELECT count(*) FROM webauthn_credentials`
	args := []any{}
	if userID != "" {
		q += ` WHERE user_id = $1`
		args = append(args, userID)
	}
	if err := e.pool.QueryRow(context.Background(), q, args...).Scan(&n); err != nil {
		e.t.Fatal(err)
	}
	return n
}

func (e *env) onlyPasskeyID() string {
	e.t.Helper()
	var pk string
	if err := e.pool.QueryRow(context.Background(), `SELECT id::text FROM webauthn_credentials ORDER BY created_at LIMIT 1`).Scan(&pk); err != nil {
		e.t.Fatal(err)
	}
	return pk
}

func passkeyPath(pk string) string { return "/pleya/v1/auth/webauthn/credentials/" + pk }

// deletionChallenge vraagt de verwijderopties en geeft de challenge.
func (e *env) deletionChallenge(pk string, opts ...func(*http.Request)) string {
	e.t.Helper()
	rec := e.do(http.MethodPost, secure(passkeyPath(pk)+"/deletion/options"), nil, opts...)
	if rec.Code != http.StatusOK {
		e.t.Fatalf("verwijderopties: %d %s", rec.Code, rec.Body.String())
	}
	e.record("PasskeyDeletionOptions", http.MethodPost, "/pleya/v1/auth/webauthn/credentials/{credential_id}/deletion/options", rec)
	return challengeOf(e.t, rec.Body.Bytes(), "confirmation", "challenge")
}

// Review A I1: een eigen passkey verwijderen vraagt naast het wachtwoord een
// geslaagde assertie van een passkey van het account. Een mislukte assertie
// verbruikt de challenge (review A M3).
func TestG1DeletingOwnPasskeyNeedsAnAssertion(t *testing.T) {
	f := newPasskeyFixture(t)
	e := f.e
	pk := e.onlyPasskeyID()

	rec := e.do(http.MethodDelete, passkeyPath(pk), map[string]any{"password": ownPassword})
	if rec.Code != http.StatusForbidden || errorCode(t, rec) != "operation.passkey_required" {
		t.Fatalf("alleen het wachtwoord: %d %s", rec.Code, rec.Body.String())
	}
	e.record("ErrorEnvelope", http.MethodDelete, "/pleya/v1/auth/webauthn/credentials/{credential_id}", rec)

	if rec := e.do(http.MethodPost, passkeyPath(pk)+"/deletion/options", nil); rec.Code != http.StatusConflict || errorCode(t, rec) != "operation.secure_context_required" {
		t.Errorf("opties over http: %d %s", rec.Code, rec.Body.String())
	} else {
		e.record("ErrorEnvelope", http.MethodPost, "/pleya/v1/auth/webauthn/credentials/{credential_id}/deletion/options", rec)
	}
	if rec := e.do(http.MethodPost, secure(passkeyPath(pk)+"/deletion/options"), nil, f.agent); rec.Code != http.StatusForbidden || errorCode(t, rec) != "operation.approval_channel_forbidden" {
		t.Errorf("opties via API-token: %d %s", rec.Code, rec.Body.String())
	}

	// Een vreemde sleutel met hetzelfde credential-id, daarna de echte op
	// dezelfde challenge: die is na de mislukte poging verbruikt.
	ch := e.deletionChallenge(pk)
	forged := newAuthenticator(t)
	forged.credID = f.key.credID
	if rec := e.do(http.MethodDelete, passkeyPath(pk), map[string]any{"password": ownPassword,
		"confirmation": forged.assertion(t, ch, secureOrigin, secureRPID, flagUP|flagUV, 1)}); rec.Code != http.StatusForbidden {
		t.Errorf("valse assertie: %d %s", rec.Code, rec.Body.String())
	}
	if rec := e.do(http.MethodDelete, passkeyPath(pk), map[string]any{"password": ownPassword,
		"confirmation": f.key.assertion(t, ch, secureOrigin, secureRPID, flagUP|flagUV, 1)}); rec.Code != http.StatusForbidden {
		t.Errorf("echte assertie op een verbruikte challenge: %d %s", rec.Code, rec.Body.String())
	}
	if n := e.passkeyCount(""); n != 1 {
		t.Fatalf("%d passkeys na de weigeringen", n)
	}

	if rec := e.do(http.MethodDelete, passkeyPath(pk), map[string]any{"password": ownPassword,
		"confirmation": f.key.assertion(t, e.deletionChallenge(pk), secureOrigin, secureRPID, flagUP|flagUV, 2)}); rec.Code != http.StatusNoContent {
		t.Fatalf("verwijderen met assertie: %d %s", rec.Code, rec.Body.String())
	}
	if n := e.passkeyCount(""); n != 0 {
		t.Fatalf("%d passkeys na verwijderen", n)
	}
	e.loginAs("michel", ownPassword, http.StatusOK)
}

// De aanval van review A I1: met sessie en wachtwoord de passkey verwijderen
// en dan een eigen passkey registreren zonder bevestiging. Het verwijderen
// lukt niet zonder assertie, dus de registratie vraagt nog steeds de
// bevestiging van de bestaande passkey.
func TestG1DeleteThenRegisterSkipsNoConfirmation(t *testing.T) {
	f := newPasskeyFixture(t)
	e := f.e
	pk := e.onlyPasskeyID()

	if rec := e.do(http.MethodDelete, passkeyPath(pk), map[string]any{"password": "fout-wachtwoord-hier"}); rec.Code != http.StatusUnauthorized {
		t.Errorf("fout wachtwoord: %d %s", rec.Code, rec.Body.String())
	}
	if rec := e.do(http.MethodDelete, passkeyPath(pk), map[string]any{"password": ownPassword}); rec.Code == http.StatusNoContent {
		t.Fatal("verwijderen zonder assertie lukte")
	}
	attacker := newAuthenticator(t)
	if rec := e.registerPasskey(attacker, ownPassword, nil); rec.Code == http.StatusOK {
		t.Fatalf("nieuwe passkey zonder bevestiging: %s", rec.Body.String())
	}
	if n := e.passkeyCount(""); n != 1 {
		t.Fatalf("%d passkeys, verwacht alleen de oorspronkelijke", n)
	}
}

// Review A I1, de race: een registratie die begon toen het account nog geen
// passkey had, vraagt bij het afronden alsnog de bevestiging als er intussen
// een passkey bij kwam.
func TestG1RegistrationRaceNeedsConfirmation(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	e.enableSecureContext()
	path := "/pleya/v1/auth/webauthn/registration/options"

	early := e.do(http.MethodPost, secure(path), map[string]any{"password": ownPassword})
	if early.Code != http.StatusOK {
		t.Fatalf("vroege opties: %d %s", early.Code, early.Body.String())
	}
	late := newAuthenticator(t)
	lateAtt := late.attestation(challengeOf(t, early.Body.Bytes(), "creation", "challenge"), secureOrigin, secureRPID, flagUP|flagUV)

	first := newAuthenticator(t)
	if rec := e.registerPasskey(first, ownPassword, nil); rec.Code != http.StatusOK {
		t.Fatalf("eerste passkey: %d %s", rec.Code, rec.Body.String())
	}
	rec := e.do(http.MethodPost, secure("/pleya/v1/auth/webauthn/registration"), map[string]any{"name": "Laat", "credential": lateAtt})
	if rec.Code != http.StatusForbidden || errorCode(t, rec) != "operation.passkey_required" {
		t.Fatalf("afronden na een nieuwe passkey: %d %s", rec.Code, rec.Body.String())
	}
	if n := e.passkeyCount(""); n != 1 {
		t.Fatalf("%d passkeys, verwacht 1", n)
	}
}

// Het herstelpad: een beheerder in een menselijke sessie ziet en verwijdert
// met zijn eigen wachtwoord de passkey van een ander, zonder assertie. Een
// lid kan dat niet, en een API-token evenmin.
func TestG1AdminRemovesAnotherUsersPasskey(t *testing.T) {
	f := newPasskeyFixture(t)
	e := f.e
	ownerPK := e.onlyPasskeyID()

	e.createUser("admin", "tweede-beheerder")
	admin2 := e.loginAs("tweede-beheerder", ownPassword, http.StatusOK)
	key2 := newAuthenticator(t)
	if rec := e.registerPasskey(key2, ownPassword, nil, asUser(admin2)); rec.Code != http.StatusOK {
		t.Fatalf("passkey van de tweede beheerder: %d %s", rec.Code, rec.Body.String())
	}
	var admin2ID, admin2PK string
	if err := e.pool.QueryRow(context.Background(), `SELECT u.id::text, w.id::text FROM users u JOIN webauthn_credentials w ON w.user_id = u.id WHERE u.username = 'tweede-beheerder'`).Scan(&admin2ID, &admin2PK); err != nil {
		t.Fatal(err)
	}

	list := e.do(http.MethodGet, "/pleya/v1/auth/webauthn/credentials?user_id="+admin2ID, nil)
	if list.Code != http.StatusOK || !containsJSONID(list.Body.String(), admin2PK) {
		t.Fatalf("lijst van een ander als owner: %d %s", list.Code, list.Body.String())
	}
	e.record("PasskeyList", http.MethodGet, "/pleya/v1/auth/webauthn/credentials", list)

	member := e.loginAs("lid", ownPassword, http.StatusOK)
	if rec := e.do(http.MethodGet, "/pleya/v1/auth/webauthn/credentials?user_id="+admin2ID, nil, asUser(member)); rec.Code != http.StatusNotFound {
		t.Errorf("lijst van een ander als lid: %d %s", rec.Code, rec.Body.String())
	} else {
		e.record("ErrorEnvelope", http.MethodGet, "/pleya/v1/auth/webauthn/credentials", rec)
	}
	if rec := e.do(http.MethodDelete, passkeyPath(ownerPK), map[string]any{"password": ownPassword}, asUser(member)); rec.Code != http.StatusNotFound {
		t.Errorf("lid verwijdert de passkey van de owner: %d %s", rec.Code, rec.Body.String())
	}
	if rec := e.do(http.MethodDelete, passkeyPath(admin2PK), map[string]any{"password": ownPassword}, f.agent); rec.Code != http.StatusForbidden {
		t.Errorf("API-token verwijdert een passkey: %d %s", rec.Code, rec.Body.String())
	}

	if rec := e.do(http.MethodDelete, passkeyPath(admin2PK), map[string]any{"password": ownPassword}); rec.Code != http.StatusNoContent {
		t.Fatalf("owner verwijdert de passkey van de tweede beheerder: %d %s", rec.Code, rec.Body.String())
	}
	if n := e.passkeyCount(admin2ID); n != 0 {
		t.Errorf("%d passkeys van de tweede beheerder over", n)
	}
	if n := e.passkeyCount(""); n != 1 {
		t.Errorf("%d passkeys in totaal, verwacht die van de owner", n)
	}
}

// Review A M3: een mislukte assertie bij een akkoord verbruikt de challenge.
func TestG1FailedApprovalAssertionBurnsTheChallenge(t *testing.T) {
	f := newPasskeyFixture(t)
	e := f.e
	op := e.classCOp(f.agent, f.member)
	ch := e.approvalChallenge(op)
	forged := newAuthenticator(t)
	forged.credID = f.key.credID
	if rec := e.approveWithAssertion(op, forged.assertion(t, ch, secureOrigin, secureRPID, flagUP|flagUV, 1)); rec.Code != http.StatusForbidden {
		t.Fatalf("valse assertie: %d %s", rec.Code, rec.Body.String())
	}
	if rec := e.approveWithAssertion(op, f.key.assertion(t, ch, secureOrigin, secureRPID, flagUP|flagUV, 1)); rec.Code != http.StatusForbidden {
		t.Fatalf("echte assertie op een verbruikte challenge: %d %s", rec.Code, rec.Body.String())
	}
	if rec := e.approveWithAssertion(op, f.key.assertion(t, e.approvalChallenge(op), secureOrigin, secureRPID, flagUP|flagUV, 2)); rec.Code != http.StatusOK {
		t.Fatalf("echte assertie op nieuwe opties: %d %s", rec.Code, rec.Body.String())
	}
}

// Review A M1: de server weigert een challenge waarvan de bewaarde ceremonie
// geen user verification eist, ook als de assertie UV wel toont.
func TestG1ChallengeWithoutRequiredUVIsRefused(t *testing.T) {
	f := newPasskeyFixture(t)
	e := f.e
	op := e.classCOp(f.agent, f.member)
	ch := e.approvalChallenge(op)
	if _, err := e.pool.Exec(context.Background(), `UPDATE webauthn_challenges
		SET session_data = jsonb_set(session_data, '{userVerification}', '"preferred"') WHERE purpose = 'approval'`); err != nil {
		t.Fatal(err)
	}
	if rec := e.approveWithAssertion(op, f.key.assertion(t, ch, secureOrigin, secureRPID, flagUP|flagUV, 1)); rec.Code != http.StatusForbidden {
		t.Fatalf("challenge zonder UV-eis: %d %s", rec.Code, rec.Body.String())
	}
}

// Review A M2: een credential-id dat al bij een ander account hoort geeft een
// nette 409 en geen 500.
func TestG1DuplicateCredentialIDIsAConflict(t *testing.T) {
	f := newPasskeyFixture(t)
	e := f.e
	e.createUser("admin", "tweede-beheerder")
	admin2 := e.loginAs("tweede-beheerder", ownPassword, http.StatusOK)
	copycat := newAuthenticator(t)
	copycat.credID = f.key.credID
	rec := e.registerPasskey(copycat, ownPassword, nil, asUser(admin2))
	if rec.Code != http.StatusConflict || errorCode(t, rec) != "operation.passkey_already_registered" {
		t.Fatalf("dubbel credential-id: %d %s", rec.Code, rec.Body.String())
	}
	e.record("ErrorEnvelope", http.MethodPost, "/pleya/v1/auth/webauthn/registration", rec)
	if n := e.passkeyCount(""); n != 1 {
		t.Errorf("%d passkeys, verwacht 1", n)
	}
}

func containsJSONID(body, wantID string) bool { return strings.Contains(body, `"id":"`+wantID+`"`) }
