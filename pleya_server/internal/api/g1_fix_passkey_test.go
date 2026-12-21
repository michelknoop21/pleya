package api_test

import (
	"context"
	"net/http"
	"testing"
)

// Regressietests bij review A van PR #738 (G1): de registratierace, één
// poging per challenge, de UV-eis van de sessie en een dubbel credential-id.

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

// Verwijderen van een eigen passkey vraagt (zoals het contract op main) een
// menselijke sessie en het wachtwoord, en kost geen toegang. Dat het daarna
// opnieuw registreren zonder bevestiging kan, is het open punt van review A I1
// (contractvoorstel hoofdstuk 6, besluit bij Michel); deze test legt het
// gedrag van nu vast, niet die keuze.
func TestG1DeletingOwnPasskeyNeedsThePassword(t *testing.T) {
	f := newPasskeyFixture(t)
	e := f.e
	pk := e.onlyPasskeyID()
	if rec := e.do(http.MethodDelete, passkeyPath(pk), map[string]any{"password": "fout-wachtwoord-hier"}); rec.Code != http.StatusUnauthorized {
		t.Errorf("verwijderen met fout wachtwoord: %d", rec.Code)
	}
	if rec := e.do(http.MethodDelete, passkeyPath(pk), map[string]any{"password": ownPassword}, f.agent); rec.Code != http.StatusForbidden {
		t.Errorf("verwijderen via token: %d", rec.Code)
	} else {
		e.record("ErrorEnvelope", http.MethodDelete, "/pleya/v1/auth/webauthn/credentials/{credential_id}", rec)
	}
	if rec := e.do(http.MethodDelete, passkeyPath(pk), map[string]any{"password": ownPassword}); rec.Code != http.StatusNoContent {
		t.Errorf("verwijderen: %d %s", rec.Code, rec.Body.String())
	}
	e.loginAs("michel", ownPassword, http.StatusOK)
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
	// En een gewone tweede registratie zonder bevestiging blijft geweigerd
	// (uit TestG1PasskeyRegistrationRefusals hierheen, om de rate limit).
	if rec := e.registerPasskey(newAuthenticator(t), ownPassword, nil); rec.Code != http.StatusForbidden {
		t.Errorf("tweede passkey zonder bevestiging: %d %s", rec.Code, rec.Body.String())
	}
	if n := e.passkeyCount(""); n != 1 {
		t.Fatalf("%d passkeys, verwacht 1", n)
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
