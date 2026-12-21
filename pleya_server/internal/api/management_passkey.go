package api

import (
	"bytes"
	"context"
	"crypto/rand"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/url"
	"strings"
	"time"

	"github.com/go-webauthn/webauthn/protocol"
	"github.com/go-webauthn/webauthn/webauthn"
	"github.com/jackc/pgx/v5"

	"github.com/edde746/plezy/pleya_server/internal/audit"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/operations"
	"github.com/edde746/plezy/pleya_server/internal/passkeys"
)

// WebAuthn voor G1 klasse c (Roadmap C-05/S16), contractvoorstel hoofdstuk 6.
//
// De ceremonie zelf (type, challenge, origin, rpIdHash, user presence en user
// verification, de handtekening) controleert github.com/go-webauthn/webauthn.
// Wat de bibliotheek niet doet staat hier: de koppeling van een challenge aan
// operation, params_hash, preview_revision, goedkeurder en sessie; eenmalig
// verbruik in dezelfde transactie als het akkoord; en de signCount, die de
// bibliotheek alleen als waarschuwing meldt en die hier de assertie weigert en
// de passkey op verdacht zet.

var (
	// errPasskeyUnavailable: de goedkeurder heeft geen bruikbare passkey.
	errPasskeyUnavailable = errors.New("geen passkey beschikbaar")
	// errPasskeyRejected: de assertie of attestatie haalt een controle niet.
	errPasskeyRejected = errors.New("passkey-assertie geweigerd")
)

// relyingParty bouwt de WebAuthn-configuratie uit web_origin. Alleen met een
// HTTPS-route; anders bestaat er geen relying party.
func (s *Server) relyingParty() (*webauthn.WebAuthn, error) {
	if !s.secureContextConfigured() {
		return nil, errPasskeyUnavailable
	}
	origin := strings.TrimRight(strings.TrimSpace(s.settings().WebOrigin()), "/")
	u, err := url.Parse(origin)
	if err != nil {
		return nil, err
	}
	return webauthn.New(&webauthn.Config{
		RPID:          strings.ToLower(u.Hostname()),
		RPDisplayName: "Pleya",
		RPOrigins:     []string{origin},
	})
}

// passkeyUser is de WebAuthn-gebruiker: het account met zijn bruikbare
// passkeys. Een verdachte passkey keurt niets meer goed en staat er niet in.
type passkeyUser struct {
	id     id.ID
	name   string
	stored []passkeys.Credential
}

func (u passkeyUser) WebAuthnID() []byte          { return []byte(u.id.String()) }
func (u passkeyUser) WebAuthnName() string        { return u.name }
func (u passkeyUser) WebAuthnDisplayName() string { return u.name }
func (u passkeyUser) WebAuthnCredentials() []webauthn.Credential {
	out := make([]webauthn.Credential, 0, len(u.stored))
	for _, c := range u.stored {
		if c.Suspect {
			continue
		}
		transports := make([]protocol.AuthenticatorTransport, 0, len(c.Transports))
		for _, t := range c.Transports {
			transports = append(transports, protocol.AuthenticatorTransport(t))
		}
		out = append(out, webauthn.Credential{
			ID: c.CredentialID, PublicKey: c.PublicKey, AttestationType: c.AttestationType, Transport: transports,
			Flags:         webauthn.CredentialFlags{UserPresent: true, UserVerified: true, BackupEligible: c.BackupEligible},
			Authenticator: webauthn.Authenticator{AAGUID: c.AAGUID, SignCount: c.SignCount},
		})
	}
	return out
}

func (u passkeyUser) find(credentialID []byte) (passkeys.Credential, bool) {
	for _, c := range u.stored {
		if !c.Suspect && bytes.Equal(c.CredentialID, credentialID) {
			return c, true
		}
	}
	return passkeys.Credential{}, false
}

func (s *Server) loadPasskeyUser(ctx context.Context, userID id.ID) (passkeyUser, error) {
	user, err := s.opts.Auth.GetUser(ctx, userID)
	if err != nil {
		return passkeyUser{}, err
	}
	stored, err := s.opts.Passkeys.List(ctx, userID)
	if err != nil {
		return passkeyUser{}, err
	}
	return passkeyUser{id: userID, name: user.Username, stored: stored}, nil
}

func newChallenge() ([]byte, error) {
	challenge := make([]byte, 32)
	_, err := rand.Read(challenge)
	return challenge, err
}

// clientChallenge leest de challenge uit clientDataJSON.
func clientChallenge(encoded string) ([]byte, bool) {
	raw, err := base64.RawURLEncoding.DecodeString(strings.TrimRight(encoded, "="))
	if err != nil || len(raw) != 32 {
		return nil, false
	}
	return raw, true
}

// counterAdvances is de regel uit hoofdstuk 6: hoger dan bewaard, of beide 0.
func counterAdvances(stored, presented uint32) bool {
	return presented > stored || (presented == 0 && stored == 0)
}

// beginPasskeyApproval maakt de opties voor een klasse-c-akkoord, met een
// challenge die alleen voor deze operation, haar revisie, deze goedkeurder en
// zijn sessie geldt.
func (s *Server) beginPasskeyApproval(ctx context.Context, a actor, op operations.Operation) (any, error) {
	if s.opts.Passkeys == nil {
		return nil, errPasskeyUnavailable
	}
	rp, err := s.relyingParty()
	if err != nil {
		return nil, err
	}
	user, err := s.loadPasskeyUser(ctx, a.userID)
	if err != nil {
		return nil, err
	}
	if len(user.WebAuthnCredentials()) == 0 {
		return nil, errPasskeyUnavailable
	}
	challenge, err := newChallenge()
	if err != nil {
		return nil, err
	}
	assertion, session, err := rp.BeginLogin(user, webauthn.WithChallenge(challenge),
		webauthn.WithUserVerification(protocol.VerificationRequired))
	if err != nil {
		return nil, fmt.Errorf("webauthn-opties: %w", err)
	}
	sessionJSON, err := json.Marshal(session)
	if err != nil {
		return nil, err
	}
	now := s.now().UTC()
	opID, hash, revision := op.ID, op.ParamsHash, op.PreviewRevision
	if err := s.opts.Passkeys.CreateChallenge(ctx, passkeys.Challenge{
		ID: id.New(), Purpose: passkeys.PurposeApproval, Challenge: challenge, UserID: a.userID,
		SessionID: a.sessionID, OperationID: &opID, ParamsHash: &hash, PreviewRevision: &revision,
		SessionData: sessionJSON, ExpiresAt: now.Add(passkeys.ChallengeTTL),
	}, now); err != nil {
		return nil, err
	}
	return assertion.Response, nil
}

// verifyAssertion controleert een assertie tegen een challenge en de passkeys
// van user. Geeft de passkey en de nieuwe teller. Een lagere teller zet de
// passkey op verdacht.
func (s *Server) verifyAssertion(ctx context.Context, rp *webauthn.WebAuthn, user passkeyUser, sessionJSON json.RawMessage, parsed *protocol.ParsedCredentialAssertionData) (passkeys.Credential, uint32, error) {
	var session webauthn.SessionData
	if err := json.Unmarshal(sessionJSON, &session); err != nil {
		return passkeys.Credential{}, 0, err
	}
	// De opties eisten user verification; een sessie die dat niet zegt is
	// niet door deze server gemaakt.
	if session.UserVerification != protocol.VerificationRequired {
		return passkeys.Credential{}, 0, errPasskeyRejected
	}
	if _, err := rp.ValidateLogin(user, session, parsed); err != nil {
		return passkeys.Credential{}, 0, fmt.Errorf("%w: %v", errPasskeyRejected, err)
	}
	flags := parsed.Response.AuthenticatorData.Flags
	if !flags.HasUserPresent() || !flags.HasUserVerified() {
		return passkeys.Credential{}, 0, errPasskeyRejected
	}
	stored, ok := user.find(parsed.RawID)
	if !ok {
		return passkeys.Credential{}, 0, errPasskeyRejected
	}
	presented := parsed.Response.AuthenticatorData.Counter
	if !counterAdvances(stored.SignCount, presented) {
		if err := s.opts.Passkeys.MarkSuspect(ctx, stored.ID); err != nil {
			return passkeys.Credential{}, 0, err
		}
		return passkeys.Credential{}, 0, passkeys.ErrCounter
	}
	return stored, presented, nil
}

// verifyPasskeyApproval controleert de assertie van een klasse-c-akkoord en
// geeft wat in de transactie van het akkoord moet: challenge verbruiken en
// teller vastleggen.
func (s *Server) verifyPasskeyApproval(ctx context.Context, a actor, op operations.Operation, raw json.RawMessage) (id.ID, func(pgx.Tx) error, error) {
	if s.opts.Passkeys == nil {
		return id.Nil, nil, errPasskeyUnavailable
	}
	rp, err := s.relyingParty()
	if err != nil {
		return id.Nil, nil, err
	}
	parsed, err := protocol.ParseCredentialRequestResponseBytes(raw)
	if err != nil {
		return id.Nil, nil, fmt.Errorf("%w: %v", errPasskeyRejected, err)
	}
	challenge, ok := clientChallenge(parsed.Response.CollectedClientData.Challenge)
	if !ok {
		return id.Nil, nil, errPasskeyRejected
	}
	now := s.now().UTC()
	ch, err := s.opts.Passkeys.OpenChallenge(ctx, challenge, now)
	if err != nil {
		return id.Nil, nil, err
	}
	// De koppeling uit hoofdstuk 6: een assertie voor een andere operation,
	// revisie, gebruiker of sessie telt niet.
	if ch.Purpose != passkeys.PurposeApproval || ch.OperationID == nil || *ch.OperationID != op.ID ||
		ch.UserID != a.userID || ch.SessionID != a.sessionID ||
		ch.ParamsHash == nil || *ch.ParamsHash != op.ParamsHash ||
		ch.PreviewRevision == nil || *ch.PreviewRevision != op.PreviewRevision {
		return id.Nil, nil, errPasskeyRejected
	}
	user, err := s.loadPasskeyUser(ctx, a.userID)
	if err != nil {
		return id.Nil, nil, err
	}
	stored, presented, err := s.verifyAssertion(ctx, rp, user, ch.SessionData, parsed)
	if err != nil {
		// Eén challenge, één poging (hoofdstuk 6, review A M3).
		s.burnChallenge(ctx, ch.ID, now)
		return id.Nil, nil, err
	}
	consume := func(tx pgx.Tx) error {
		if err := passkeys.ConsumeChallenge(ctx, tx, ch.ID, now); err != nil {
			return err
		}
		return passkeys.RecordUse(ctx, tx, stored.ID, presented, now)
	}
	return stored.ID, consume, nil
}

// burnChallenge verbruikt een challenge na een mislukte poging. Alleen na de
// controle dat de challenge bij deze gebruiker, sessie en handeling hoort:
// een vreemde challenge kan zo niemand onbruikbaar maken.
func (s *Server) burnChallenge(ctx context.Context, challengeID id.ID, now time.Time) {
	if err := s.opts.Passkeys.Burn(context.WithoutCancel(ctx), challengeID, now); err != nil && s.log != nil {
		s.log.Warn("challenge na een mislukte poging niet verbruikt", "error", err.Error())
	}
}

func (s *Server) isPasskeyError(err error) bool {
	return errors.Is(err, errPasskeyUnavailable) || errors.Is(err, errPasskeyRejected) ||
		errors.Is(err, passkeys.ErrChallengeInvalid) || errors.Is(err, passkeys.ErrCounter) ||
		errors.Is(err, passkeys.ErrConfirmationRequired)
}

func (s *Server) writePasskeyError(w http.ResponseWriter, err error) {
	if errors.Is(err, passkeys.ErrDuplicateCredential) {
		writeError(w, s.log, CodeOperationPasskeyRegistered, "this passkey is already registered", nil)
		return
	}
	if s.isPasskeyError(err) {
		if s.log != nil && !errors.Is(err, errPasskeyUnavailable) {
			s.log.Warn("passkey geweigerd", "error", err.Error())
		}
		writeError(w, s.log, CodeOperationPasskeyRequired, "class c needs a valid passkey assertion with user verification", nil)
		return
	}
	writeInternal(w, s.log, err)
}

// humanPasskeyRequest is de toegang tot de passkeyroutes: een menselijke
// sessie, geen API-token en geen /mcp (hoofdstuk 6). secure eist daarnaast de
// HTTPS-route.
func (s *Server) humanPasskeyRequest(w http.ResponseWriter, r *http.Request, operation string, secure bool) (actor, bool) {
	if s.opts.Passkeys == nil {
		writeError(w, s.log, CodeNotFound, "not found", nil)
		return actor{}, false
	}
	a, ok := s.actorFrom(w, r)
	if !ok {
		return actor{}, false
	}
	if a.viaAPIToken || a.viaMCP {
		s.auditEvent(r, operation, "", audit.OutcomeDenied, map[string]any{"reason": "approval_channel_forbidden"})
		writeError(w, s.log, CodeOperationChannelForbidden, "only a human session manages passkeys", nil)
		return actor{}, false
	}
	if secure && !s.requestOverSecureContext(r) {
		writeError(w, s.log, CodeOperationSecureContext, "passkeys need the https route", nil)
		return actor{}, false
	}
	return a, true
}

// checkOwnPassword controleert het opnieuw ingevoerde wachtwoord, met de
// grens van inloggen.
func (s *Server) checkOwnPassword(w http.ResponseWriter, r *http.Request, a actor, password string, operation string) bool {
	if !s.rateLimit(w, "passkey:"+a.userID.String()) {
		return false
	}
	user, err := s.opts.Auth.GetUser(r.Context(), a.userID)
	if err != nil {
		writeInternal(w, s.log, err)
		return false
	}
	_, hash, err := s.opts.Auth.UserForLogin(r.Context(), user.Username)
	if err != nil {
		writeInternal(w, s.log, err)
		return false
	}
	ok, _, err := s.verifyPassword(r.Context(), password, hash)
	if err != nil {
		writeInternal(w, s.log, err)
		return false
	}
	if !ok {
		s.auditEvent(r, operation, a.userID.String(), audit.OutcomeDenied, map[string]any{"reason": "wrong_password"})
		s.writeInvalidCredentials(w)
		return false
	}
	return true
}

// PasskeyWire is het schema Passkey.
type PasskeyWire struct {
	ID         string  `json:"id"`
	Name       string  `json:"name"`
	CreatedAt  string  `json:"created_at"`
	LastUsedAt *string `json:"last_used_at"`
	Suspect    bool    `json:"suspect"`
}

// PasskeyListWire is het schema PasskeyList.
type PasskeyListWire struct {
	Items []PasskeyWire `json:"items"`
}

func passkeyWire(c passkeys.Credential) PasskeyWire {
	out := PasskeyWire{ID: c.ID.String(), Name: c.Name, CreatedAt: formatTime(c.CreatedAt), Suspect: c.Suspect}
	if c.LastUsedAt != nil {
		v := formatTime(*c.LastUsedAt)
		out.LastUsedAt = &v
	}
	return out
}

type passkeyPasswordRequest struct {
	Password string `json:"password"`
}

// PasskeyRegistrationOptionsWire is het schema PasskeyRegistrationOptions.
type PasskeyRegistrationOptionsWire struct {
	Creation     any `json:"creation"`
	Confirmation any `json:"confirmation,omitempty"`
}

func (s *Server) handleStartPasskeyRegistration(w http.ResponseWriter, r *http.Request) {
	a, ok := s.humanPasskeyRequest(w, r, "startPasskeyRegistration", true)
	if !ok {
		return
	}
	var body passkeyPasswordRequest
	if !s.decodeBody(w, r, &body, CodeSessionInvalid) {
		return
	}
	if body.Password == "" {
		writeError(w, s.log, CodeSessionInvalid, "password is required", nil)
		return
	}
	if !s.checkOwnPassword(w, r, a, body.Password, "startPasskeyRegistration") {
		return
	}
	rp, err := s.relyingParty()
	if err != nil {
		s.writePasskeyError(w, err)
		return
	}
	user, err := s.loadPasskeyUser(r.Context(), a.userID)
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	exclusions := make([]protocol.CredentialDescriptor, 0, len(user.stored))
	for _, c := range user.stored {
		exclusions = append(exclusions, protocol.CredentialDescriptor{Type: protocol.PublicKeyCredentialType, CredentialID: c.CredentialID})
	}
	creation, session, err := rp.BeginRegistration(user,
		webauthn.WithAuthenticatorSelection(protocol.AuthenticatorSelection{
			UserVerification: protocol.VerificationRequired,
			ResidentKey:      protocol.ResidentKeyRequirementPreferred,
		}),
		webauthn.WithExclusions(exclusions))
	if err != nil {
		writeInternal(w, s.log, fmt.Errorf("webauthn-registratie: %w", err))
		return
	}
	challenge, ok := clientChallenge(session.Challenge)
	if !ok {
		writeInternal(w, s.log, errors.New("registratiechallenge is geen 32 bytes"))
		return
	}
	sessionJSON, err := json.Marshal(session)
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	out := PasskeyRegistrationOptionsWire{Creation: creation.Response}
	ch := passkeys.Challenge{
		ID: id.New(), Purpose: passkeys.PurposeRegistration, Challenge: challenge, UserID: a.userID,
		SessionID: a.sessionID, SessionData: sessionJSON,
	}
	// Heeft het account al een passkey, dan bevestigt een bestaande de nieuwe.
	if len(user.stored) > 0 {
		confirm, err := newChallenge()
		if err != nil {
			writeInternal(w, s.log, err)
			return
		}
		assertion, confirmSession, err := rp.BeginLogin(user, webauthn.WithChallenge(confirm),
			webauthn.WithUserVerification(protocol.VerificationRequired))
		if err != nil {
			// Alle bestaande passkeys zijn verdacht: er is niets dat bevestigt.
			s.writePasskeyError(w, errPasskeyUnavailable)
			return
		}
		confirmJSON, err := json.Marshal(confirmSession)
		if err != nil {
			writeInternal(w, s.log, err)
			return
		}
		ch.ConfirmChallenge, ch.ConfirmData = confirm, confirmJSON
		out.Confirmation = assertion.Response
	}
	now := s.now().UTC()
	ch.ExpiresAt = now.Add(passkeys.ChallengeTTL)
	if err := s.opts.Passkeys.CreateChallenge(r.Context(), ch, now); err != nil {
		writeInternal(w, s.log, err)
		return
	}
	writeJSON(w, http.StatusOK, out)
}

type passkeyRegistrationFinishRequest struct {
	Name         string          `json:"name"`
	Credential   json.RawMessage `json:"credential"`
	Confirmation json.RawMessage `json:"confirmation"`
}

func (s *Server) handleFinishPasskeyRegistration(w http.ResponseWriter, r *http.Request) {
	a, ok := s.humanPasskeyRequest(w, r, "finishPasskeyRegistration", true)
	if !ok {
		return
	}
	var body passkeyRegistrationFinishRequest
	if !s.decodeBody(w, r, &body, CodeSessionInvalid) {
		return
	}
	name := strings.TrimSpace(body.Name)
	if name == "" || len([]rune(name)) > 100 || len(body.Credential) == 0 {
		writeError(w, s.log, CodeSessionInvalid, "name and credential are required", nil)
		return
	}
	refuse := func(err error) {
		s.auditEvent(r, "finishPasskeyRegistration", a.userID.String(), audit.OutcomeDenied, map[string]any{"reason": "passkey_rejected"})
		s.writePasskeyError(w, err)
	}
	rp, err := s.relyingParty()
	if err != nil {
		refuse(err)
		return
	}
	parsed, err := protocol.ParseCredentialCreationResponseBytes(body.Credential)
	if err != nil {
		refuse(fmt.Errorf("%w: %v", errPasskeyRejected, err))
		return
	}
	challenge, ok := clientChallenge(parsed.Response.CollectedClientData.Challenge)
	if !ok {
		refuse(errPasskeyRejected)
		return
	}
	now := s.now().UTC()
	ch, err := s.opts.Passkeys.OpenChallenge(r.Context(), challenge, now)
	if err != nil {
		refuse(err)
		return
	}
	if ch.Purpose != passkeys.PurposeRegistration || ch.UserID != a.userID || ch.SessionID != a.sessionID {
		refuse(errPasskeyRejected)
		return
	}
	// Vanaf hier hoort de challenge bij deze gebruiker en sessie: een
	// mislukte poging verbruikt haar (één challenge, één poging).
	refuseBound := func(err error) {
		s.burnChallenge(r.Context(), ch.ID, now)
		refuse(err)
	}
	user, err := s.loadPasskeyUser(r.Context(), a.userID)
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	var session webauthn.SessionData
	if err := json.Unmarshal(ch.SessionData, &session); err != nil {
		writeInternal(w, s.log, err)
		return
	}
	if session.UserVerification != protocol.VerificationRequired {
		refuseBound(errPasskeyRejected)
		return
	}
	created, err := rp.CreateCredential(user, session, parsed)
	if err != nil {
		refuseBound(fmt.Errorf("%w: %v", errPasskeyRejected, err))
		return
	}
	if !created.Flags.UserPresent || !created.Flags.UserVerified {
		refuseBound(errPasskeyRejected)
		return
	}

	var inTx func(pgx.Tx) error
	if len(ch.ConfirmData) > 0 {
		if len(bytes.TrimSpace(body.Confirmation)) == 0 || bytes.Equal(bytes.TrimSpace(body.Confirmation), []byte("null")) {
			refuseBound(errPasskeyRejected)
			return
		}
		confirm, err := protocol.ParseCredentialRequestResponseBytes(body.Confirmation)
		if err != nil {
			refuseBound(fmt.Errorf("%w: %v", errPasskeyRejected, err))
			return
		}
		got, ok := clientChallenge(confirm.Response.CollectedClientData.Challenge)
		if !ok || !bytes.Equal(got, ch.ConfirmChallenge) {
			refuseBound(errPasskeyRejected)
			return
		}
		stored, presented, err := s.verifyAssertion(r.Context(), rp, user, ch.ConfirmData, confirm)
		if err != nil {
			refuseBound(err)
			return
		}
		inTx = func(tx pgx.Tx) error { return passkeys.RecordUse(r.Context(), tx, stored.ID, presented, now) }
	}

	transports := make([]string, 0, len(created.Transport))
	for _, t := range created.Transport {
		transports = append(transports, string(t))
	}
	cred := passkeys.Credential{
		ID: id.New(), UserID: a.userID, CredentialID: created.ID, PublicKey: created.PublicKey,
		SignCount: created.Authenticator.SignCount, BackupEligible: created.Flags.BackupEligible,
		AAGUID: created.Authenticator.AAGUID, AttestationType: orDefault(created.AttestationType, "none"),
		Transports: transports, Name: name,
	}
	if err := s.opts.Passkeys.Register(r.Context(), ch.ID, cred, now, inTx); err != nil {
		if s.isPasskeyError(err) || errors.Is(err, passkeys.ErrDuplicateCredential) {
			refuseBound(err)
			return
		}
		writeInternal(w, s.log, err)
		return
	}
	cred.CreatedAt = now
	s.auditEvent(r, "finishPasskeyRegistration", cred.ID.String(), audit.OutcomeOK, nil)
	writeJSON(w, http.StatusOK, passkeyWire(cred))
}

func orDefault(v, def string) string {
	if v == "" {
		return def
	}
	return v
}

// handleListPasskeys geeft de eigen passkeys. Een beheerder in een menselijke
// sessie mag met ?user_id= die van een ander zien, voor het herstelpad van
// deletePasskey (besloten 21 december 2026, gedelegeerd door Michel, terug te
// draaien).
func (s *Server) handleListPasskeys(w http.ResponseWriter, r *http.Request) {
	a, ok := s.humanPasskeyRequest(w, r, "listPasskeys", false)
	if !ok {
		return
	}
	target := a.userID
	if raw := strings.TrimSpace(r.URL.Query().Get("user_id")); raw != "" {
		parsed, err := id.Parse(raw)
		if err != nil || (parsed != a.userID && !a.canAdminister()) {
			writeError(w, s.log, CodeUserNotFound, "not found", nil)
			return
		}
		target = parsed
	}
	stored, err := s.opts.Passkeys.List(r.Context(), target)
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	out := PasskeyListWire{Items: make([]PasskeyWire, 0, len(stored))}
	for _, c := range stored {
		out.Items = append(out.Items, passkeyWire(c))
	}
	writeJSON(w, http.StatusOK, out)
}

// PasskeyDeletionOptionsWire is het schema PasskeyDeletionOptions.
type PasskeyDeletionOptionsWire struct {
	Confirmation any `json:"confirmation,omitempty"`
}

// usablePasskeys zegt of een account een passkey heeft die nog iets
// goedkeurt (niet verdacht).
func usablePasskeys(user passkeyUser) bool { return len(user.WebAuthnCredentials()) > 0 }

// handleStartPasskeyDeletion geeft de opties waarmee een passkey van het
// account het verwijderen van een eigen passkey bevestigt. Zonder bruikbare
// passkey is er niets te bevestigen en blijft confirmation weg.
func (s *Server) handleStartPasskeyDeletion(w http.ResponseWriter, r *http.Request) {
	a, ok := s.humanPasskeyRequest(w, r, "startPasskeyDeletion", true)
	if !ok {
		return
	}
	passkeyID, err := id.Parse(r.PathValue("credential_id"))
	if err != nil {
		writeError(w, s.log, CodeUserNotFound, "not found", nil)
		return
	}
	target, err := s.opts.Passkeys.Get(r.Context(), passkeyID)
	if errors.Is(err, passkeys.ErrNotFound) || (err == nil && target.UserID != a.userID) {
		writeError(w, s.log, CodeUserNotFound, "not found", nil)
		return
	}
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	user, err := s.loadPasskeyUser(r.Context(), a.userID)
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	out := PasskeyDeletionOptionsWire{}
	if usablePasskeys(user) {
		rp, err := s.relyingParty()
		if err != nil {
			s.writePasskeyError(w, err)
			return
		}
		challenge, err := newChallenge()
		if err != nil {
			writeInternal(w, s.log, err)
			return
		}
		assertion, session, err := rp.BeginLogin(user, webauthn.WithChallenge(challenge),
			webauthn.WithUserVerification(protocol.VerificationRequired))
		if err != nil {
			writeInternal(w, s.log, fmt.Errorf("webauthn-opties: %w", err))
			return
		}
		sessionJSON, err := json.Marshal(session)
		if err != nil {
			writeInternal(w, s.log, err)
			return
		}
		now := s.now().UTC()
		if err := s.opts.Passkeys.CreateChallenge(r.Context(), passkeys.Challenge{
			ID: id.New(), Purpose: passkeys.PurposeDeletion, Challenge: challenge, UserID: a.userID,
			SessionID: a.sessionID, SessionData: sessionJSON, TargetCredentialID: &passkeyID,
			ExpiresAt: now.Add(passkeys.ChallengeTTL),
		}, now); err != nil {
			writeInternal(w, s.log, err)
			return
		}
		out.Confirmation = assertion.Response
	}
	writeJSON(w, http.StatusOK, out)
}

type passkeyDeleteRequest struct {
	Password     string          `json:"password"`
	Confirmation json.RawMessage `json:"confirmation"`
}

// handleDeletePasskey verwijdert een passkey.
//
// Een eigen passkey: het wachtwoord opnieuw, en zolang het account een
// bruikbare passkey heeft ook een geslaagde assertie van een passkey van dat
// account (startPasskeyDeletion). Anders opent een sessie met het wachtwoord
// de weg naar een eigen passkey zonder bevestiging: verwijderen en opnieuw
// registreren (review A I1).
//
// Een passkey van een ander: alleen een beheerder in een menselijke sessie,
// met zijn eigen wachtwoord. Dat is het herstelpad voor wie zijn apparaat
// kwijt is. Besloten 21 december 2026, gedelegeerd door Michel, terug te
// draaien.
func (s *Server) handleDeletePasskey(w http.ResponseWriter, r *http.Request) {
	a, ok := s.humanPasskeyRequest(w, r, "deletePasskey", false)
	if !ok {
		return
	}
	passkeyID, err := id.Parse(r.PathValue("credential_id"))
	if err != nil {
		writeError(w, s.log, CodeUserNotFound, "not found", nil)
		return
	}
	var body passkeyDeleteRequest
	if !s.decodeBody(w, r, &body, CodeSessionInvalid) {
		return
	}
	if body.Password == "" {
		writeError(w, s.log, CodeSessionInvalid, "password is required", nil)
		return
	}
	target, err := s.opts.Passkeys.Get(r.Context(), passkeyID)
	if errors.Is(err, passkeys.ErrNotFound) || (err == nil && target.UserID != a.userID && !a.canAdminister()) {
		writeError(w, s.log, CodeUserNotFound, "not found", nil)
		return
	}
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	if !s.checkOwnPassword(w, r, a, body.Password, "deletePasskey") {
		return
	}

	var inTx func(pgx.Tx) error
	detail := map[string]any{}
	if target.UserID == a.userID {
		consume, err := s.verifyDeletionConfirmation(r.Context(), a, passkeyID, body.Confirmation)
		if err != nil {
			s.auditEvent(r, "deletePasskey", passkeyID.String(), audit.OutcomeDenied, map[string]any{"reason": "passkey_rejected"})
			s.writePasskeyError(w, err)
			return
		}
		inTx = consume
	} else {
		detail["reason"] = "admin_recovery"
		detail["user_id"] = target.UserID.String()
	}
	if err := s.opts.Passkeys.Delete(r.Context(), target.UserID, passkeyID, inTx); errors.Is(err, passkeys.ErrNotFound) {
		writeError(w, s.log, CodeUserNotFound, "not found", nil)
		return
	} else if err != nil {
		if s.isPasskeyError(err) {
			s.writePasskeyError(w, err)
			return
		}
		writeInternal(w, s.log, err)
		return
	}
	if len(detail) == 0 {
		detail = nil
	}
	s.auditEvent(r, "deletePasskey", passkeyID.String(), audit.OutcomeOK, detail)
	w.WriteHeader(http.StatusNoContent)
}

// verifyDeletionConfirmation eist een assertie van een bruikbare passkey van
// het eigen account, op een challenge van startPasskeyDeletion voor precies
// deze passkey, gebruiker en sessie. Zonder bruikbare passkey is er niets te
// bevestigen: een verdachte passkey keurt niets goed, dus haar verwijderen
// verzwakt niets. Geeft wat in de transactie van het verwijderen moet.
func (s *Server) verifyDeletionConfirmation(ctx context.Context, a actor, passkeyID id.ID, raw json.RawMessage) (func(pgx.Tx) error, error) {
	user, err := s.loadPasskeyUser(ctx, a.userID)
	if err != nil {
		return nil, err
	}
	if !usablePasskeys(user) {
		return nil, nil
	}
	if len(bytes.TrimSpace(raw)) == 0 || bytes.Equal(bytes.TrimSpace(raw), []byte("null")) {
		return nil, errPasskeyRejected
	}
	rp, err := s.relyingParty()
	if err != nil {
		return nil, err
	}
	parsed, err := protocol.ParseCredentialRequestResponseBytes(raw)
	if err != nil {
		return nil, fmt.Errorf("%w: %v", errPasskeyRejected, err)
	}
	challenge, ok := clientChallenge(parsed.Response.CollectedClientData.Challenge)
	if !ok {
		return nil, errPasskeyRejected
	}
	now := s.now().UTC()
	ch, err := s.opts.Passkeys.OpenChallenge(ctx, challenge, now)
	if err != nil {
		return nil, err
	}
	if ch.Purpose != passkeys.PurposeDeletion || ch.UserID != a.userID || ch.SessionID != a.sessionID ||
		ch.TargetCredentialID == nil || *ch.TargetCredentialID != passkeyID {
		return nil, errPasskeyRejected
	}
	stored, presented, err := s.verifyAssertion(ctx, rp, user, ch.SessionData, parsed)
	if err != nil {
		s.burnChallenge(ctx, ch.ID, now)
		return nil, err
	}
	return func(tx pgx.Tx) error {
		if err := passkeys.ConsumeChallenge(ctx, tx, ch.ID, now); err != nil {
			return err
		}
		return passkeys.RecordUse(ctx, tx, stored.ID, presented, now)
	}, nil
}
