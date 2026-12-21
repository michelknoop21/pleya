// Package passkeys bewaart de passkeys en de eenmalige WebAuthn-challenges van
// G1 klasse c (Roadmap C-05/S16, contractvoorstel hoofdstuk 6, migratie 0040).
//
// Hier staat alleen opslag: publieke sleutels, tellers en challenges met hun
// koppeling. De ceremonie zelf (origin, rpIdHash, user verification, de
// handtekening) controleert internal/api met github.com/go-webauthn/webauthn.
package passkeys

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/edde746/plezy/pleya_server/internal/id"
)

var (
	// ErrNotFound: geen passkey van dit account met dit id.
	ErrNotFound = errors.New("passkey niet gevonden")
	// ErrChallengeInvalid: onbekend, al gebruikt, verlopen of anders gekoppeld.
	ErrChallengeInvalid = errors.New("challenge ongeldig")
	// ErrCounter: de signCount ging niet vooruit; de passkey is verdacht.
	ErrCounter = errors.New("signCount niet hoger dan bewaard")
	// ErrConfirmationRequired: een registratie die zonder bevestiging begon,
	// terwijl het account intussen een passkey kreeg.
	ErrConfirmationRequired = errors.New("account heeft intussen een passkey; bevestiging nodig")
	// ErrDuplicateCredential: dit credential-id is al geregistreerd.
	ErrDuplicateCredential = errors.New("credential-id al geregistreerd")
)

// Challenge-doelen.
const (
	PurposeRegistration = "registration"
	PurposeApproval     = "approval"
	// PurposeDeletion bevestigt het verwijderen van een eigen passkey met een
	// assertie van een passkey van hetzelfde account.
	PurposeDeletion = "deletion"
)

// ChallengeTTL is de levensduur van een challenge (hoofdstuk 6).
const ChallengeTTL = 2 * time.Minute

// Credential is een bewaarde passkey. Alleen publiek materiaal.
type Credential struct {
	ID              id.ID
	UserID          id.ID
	CredentialID    []byte
	PublicKey       []byte
	SignCount       uint32
	Suspect         bool
	BackupEligible  bool
	AAGUID          []byte
	AttestationType string
	Transports      []string
	Name            string
	CreatedAt       time.Time
	LastUsedAt      *time.Time
}

// Challenge is een rij uit webauthn_challenges.
type Challenge struct {
	ID               id.ID
	Purpose          string
	Challenge        []byte
	UserID           id.ID
	SessionID        id.ID
	OperationID      *id.ID
	ParamsHash       *string
	PreviewRevision  *string
	SessionData      json.RawMessage
	ConfirmChallenge []byte
	ConfirmData      json.RawMessage
	// TargetCredentialID is bij PurposeDeletion de passkey die weg mag.
	TargetCredentialID *id.ID
	ExpiresAt          time.Time
	UsedAt             *time.Time
}

// Store is de opslag.
type Store struct{ pool *pgxpool.Pool }

// NewStore maakt een store op pool.
func NewStore(pool *pgxpool.Pool) *Store { return &Store{pool: pool} }

const credentialColumns = `id, user_id, credential_id, public_key, sign_count, suspect, backup_eligible,
	aaguid, attestation_type, transports, name, created_at, last_used_at`

func scanCredential(row pgx.Row) (Credential, error) {
	var c Credential
	var count int64
	err := row.Scan(&c.ID, &c.UserID, &c.CredentialID, &c.PublicKey, &count, &c.Suspect, &c.BackupEligible,
		&c.AAGUID, &c.AttestationType, &c.Transports, &c.Name, &c.CreatedAt, &c.LastUsedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return c, ErrNotFound
	}
	c.SignCount = uint32(count)
	return c, err
}

// List geeft de passkeys van een gebruiker, oudste eerst.
func (s *Store) List(ctx context.Context, userID id.ID) ([]Credential, error) {
	rows, err := s.pool.Query(ctx, `SELECT `+credentialColumns+` FROM webauthn_credentials
		WHERE user_id = $1 ORDER BY created_at, id`, userID)
	if err != nil {
		return nil, fmt.Errorf("passkeys lezen: %w", err)
	}
	defer rows.Close()
	var out []Credential
	for rows.Next() {
		c, err := scanCredential(rows)
		if err != nil {
			return nil, err
		}
		out = append(out, c)
	}
	return out, rows.Err()
}

// AnyUsable zegt of er een beheerder is met een passkey die niet verdacht is;
// zonder zo'n passkey kan niemand klasse c goedkeuren.
func (s *Store) AnyUsable(ctx context.Context, userID id.ID) (bool, error) {
	var ok bool
	err := s.pool.QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM webauthn_credentials WHERE user_id = $1 AND NOT suspect)`, userID).Scan(&ok)
	return ok, err
}

// CreateChallenge legt een challenge vast.
func (s *Store) CreateChallenge(ctx context.Context, c Challenge, now time.Time) error {
	_, err := s.pool.Exec(ctx, `
		INSERT INTO webauthn_challenges (id, purpose, challenge, user_id, session_id, operation_id,
			params_hash, preview_revision, session_data, confirm_challenge, confirm_data,
			target_credential_id, expires_at, created_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14)`,
		c.ID, c.Purpose, c.Challenge, c.UserID, c.SessionID, c.OperationID, c.ParamsHash, c.PreviewRevision,
		[]byte(c.SessionData), nullBytes(c.ConfirmChallenge), nullJSON(c.ConfirmData), c.TargetCredentialID,
		c.ExpiresAt, now)
	if err != nil {
		return fmt.Errorf("challenge vastleggen: %w", err)
	}
	return nil
}

// OpenChallenge leest een challenge die nog bruikbaar is: niet gebruikt en
// niet verlopen. Alles anders is ErrChallengeInvalid, zonder onderscheid.
func (s *Store) OpenChallenge(ctx context.Context, challenge []byte, now time.Time) (Challenge, error) {
	var c Challenge
	var confirmData []byte
	err := s.pool.QueryRow(ctx, `
		SELECT id, purpose, challenge, user_id, session_id, operation_id, params_hash, preview_revision,
			session_data, confirm_challenge, confirm_data, target_credential_id, expires_at, used_at
		FROM webauthn_challenges WHERE challenge = $1`, challenge).
		Scan(&c.ID, &c.Purpose, &c.Challenge, &c.UserID, &c.SessionID, &c.OperationID, &c.ParamsHash,
			&c.PreviewRevision, &c.SessionData, &c.ConfirmChallenge, &confirmData, &c.TargetCredentialID,
			&c.ExpiresAt, &c.UsedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return c, ErrChallengeInvalid
	}
	if err != nil {
		return c, fmt.Errorf("challenge lezen: %w", err)
	}
	if len(confirmData) > 0 {
		c.ConfirmData = confirmData
	}
	if c.UsedAt != nil || !now.Before(c.ExpiresAt) {
		return c, ErrChallengeInvalid
	}
	return c, nil
}

// ConsumeChallenge verbruikt een challenge in tx. Een tweede verbruik, ook een
// gelijktijdig, faalt met ErrChallengeInvalid.
func ConsumeChallenge(ctx context.Context, tx pgx.Tx, challengeID id.ID, now time.Time) error {
	tag, err := tx.Exec(ctx, `UPDATE webauthn_challenges SET used_at = $2
		WHERE id = $1 AND used_at IS NULL AND expires_at > $2`, challengeID, now)
	if err != nil {
		return fmt.Errorf("challenge verbruiken: %w", err)
	}
	if tag.RowsAffected() != 1 {
		return ErrChallengeInvalid
	}
	return nil
}

// Burn verbruikt een challenge na een mislukte poging, buiten elke
// transactie: één challenge geeft één poging, geslaagd of niet (review A M3).
func (s *Store) Burn(ctx context.Context, challengeID id.ID, now time.Time) error {
	_, err := s.pool.Exec(ctx, `UPDATE webauthn_challenges SET used_at = $2 WHERE id = $1 AND used_at IS NULL`, challengeID, now)
	if err != nil {
		return fmt.Errorf("challenge verbruiken: %w", err)
	}
	return nil
}

// Get leest één passkey op zijn id, van welk account ook.
func (s *Store) Get(ctx context.Context, passkeyID id.ID) (Credential, error) {
	return scanCredential(s.pool.QueryRow(ctx, `SELECT `+credentialColumns+` FROM webauthn_credentials WHERE id = $1`, passkeyID))
}

// lockAccount vergrendelt de gebruikersrij in tx, zodat registreren en
// verwijderen van passkeys van één account elkaar zien.
func lockAccount(ctx context.Context, tx pgx.Tx, userID id.ID) error {
	var one int
	err := tx.QueryRow(ctx, `SELECT 1 FROM users WHERE id = $1 FOR UPDATE`, userID).Scan(&one)
	if errors.Is(err, pgx.ErrNoRows) {
		return ErrNotFound
	}
	if err != nil {
		return fmt.Errorf("account vergrendelen: %w", err)
	}
	return nil
}

// RecordUse zet de nieuwe signCount in tx, alleen als hij vooruit gaat (of
// beide 0 zijn) en de passkey niet verdacht is. Zo houdt ook een gelijktijdige
// tweede assertie met dezelfde teller geen stand.
func RecordUse(ctx context.Context, tx pgx.Tx, credentialID id.ID, signCount uint32, now time.Time) error {
	tag, err := tx.Exec(ctx, `
		UPDATE webauthn_credentials SET sign_count = $2, last_used_at = $3
		WHERE id = $1 AND NOT suspect AND (sign_count < $2 OR (sign_count = 0 AND $2 = 0))`,
		credentialID, int64(signCount), now)
	if err != nil {
		return fmt.Errorf("passkeygebruik vastleggen: %w", err)
	}
	if tag.RowsAffected() != 1 {
		return ErrCounter
	}
	return nil
}

// MarkSuspect zet een passkey op verdacht. Buiten elke transactie: de
// weigering mag het spoor niet terugdraaien.
func (s *Store) MarkSuspect(ctx context.Context, credentialID id.ID) error {
	_, err := s.pool.Exec(ctx, `UPDATE webauthn_credentials SET suspect = true WHERE id = $1`, credentialID)
	return err
}

// Register verbruikt de registratiechallenge en bewaart de passkey in één
// transactie, onder een vergrendeling van het account. inTx draait
// daarbinnen, voor de bevestiging door een bestaande passkey. Zonder inTx
// (een registratie die zonder bevestiging begon) controleert Register binnen
// die vergrendeling dat het account nog steeds geen passkey heeft; anders
// ErrConfirmationRequired (review A I1, de race).
func (s *Store) Register(ctx context.Context, challengeID id.ID, c Credential, now time.Time, inTx func(pgx.Tx) error) error {
	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return err
	}
	defer func() { _ = tx.Rollback(ctx) }()
	if err := lockAccount(ctx, tx, c.UserID); err != nil {
		return err
	}
	if err := ConsumeChallenge(ctx, tx, challengeID, now); err != nil {
		return err
	}
	if inTx != nil {
		if err := inTx(tx); err != nil {
			return err
		}
	} else {
		var has bool
		if err := tx.QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM webauthn_credentials WHERE user_id = $1)`, c.UserID).Scan(&has); err != nil {
			return fmt.Errorf("passkeys tellen: %w", err)
		}
		if has {
			return ErrConfirmationRequired
		}
	}
	if c.Transports == nil {
		c.Transports = []string{}
	}
	if _, err := tx.Exec(ctx, `
		INSERT INTO webauthn_credentials (id, user_id, credential_id, public_key, sign_count, backup_eligible,
			aaguid, attestation_type, transports, name, created_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)`,
		c.ID, c.UserID, c.CredentialID, c.PublicKey, int64(c.SignCount), c.BackupEligible,
		nullBytes(c.AAGUID), c.AttestationType, c.Transports, c.Name, now); err != nil {
		var pgErr *pgconn.PgError
		if errors.As(err, &pgErr) && pgErr.Code == "23505" && pgErr.ConstraintName == "webauthn_credentials_credential_id_key" {
			return ErrDuplicateCredential
		}
		return fmt.Errorf("passkey bewaren: %w", err)
	}
	return tx.Commit(ctx)
}

// Delete verwijdert een passkey van userID, in één transactie onder een
// vergrendeling van het account. inTx draait daarbinnen, voor de bevestiging
// met een assertie (challenge verbruiken en teller vastleggen).
func (s *Store) Delete(ctx context.Context, userID, passkeyID id.ID, inTx func(pgx.Tx) error) error {
	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return err
	}
	defer func() { _ = tx.Rollback(ctx) }()
	if err := lockAccount(ctx, tx, userID); err != nil {
		return err
	}
	if inTx != nil {
		if err := inTx(tx); err != nil {
			return err
		}
	}
	tag, err := tx.Exec(ctx, `DELETE FROM webauthn_credentials WHERE id = $1 AND user_id = $2`, passkeyID, userID)
	if err != nil {
		return fmt.Errorf("passkey verwijderen: %w", err)
	}
	if tag.RowsAffected() == 0 {
		return ErrNotFound
	}
	return tx.Commit(ctx)
}

func nullBytes(b []byte) any {
	if len(b) == 0 {
		return nil
	}
	return b
}

func nullJSON(raw json.RawMessage) any {
	if len(raw) == 0 {
		return nil
	}
	return []byte(raw)
}
