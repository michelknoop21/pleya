// Package operations bewaart de voorbereide beheerhandelingen van G1 (Roadmap
// C-05/S16) en hun akkoorden.
//
// Een agent met een API-token voert een beheer- of zware actie niet rechtstreeks
// uit. Hij bereidt een operation voor; de server maakt de preview en legt de
// revisie vast; een mens keurt goed in Pleya Web; daarna voert de voorbereider
// precies één keer uit. Het contract staat in
// docs/pleya-server-mcp-g1-contract-proposal.md, de tabellen in migratie 0039.
//
// Dit pakket kent alleen de toestanden en hun overgangen. Welke route een
// capability is, wie wat mag en wat de preview zegt, staat in internal/api: dat
// is autorisatie op het aanvraagpad, en die hoort bij de handlers.
package operations

import (
	"context"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/edde746/plezy/pleya_server/internal/id"
)

// De fouten van de overgangen. internal/api zet ze om in het foutdomein
// operation (contractvoorstel hoofdstuk 7).
var (
	// ErrNotFound betekent dat de gevraagde rij niet bestaat.
	ErrNotFound = errors.New("niet gevonden")
	// ErrIdempotencyConflict: dezelfde idempotency_key met andere params.
	ErrIdempotencyConflict = errors.New("idempotency_key hoort bij andere params")
	// ErrExpired: goedkeuren of uitvoeren na expires_at.
	ErrExpired = errors.New("operation verlopen")
	// ErrRevisionMismatch: het akkoord noemt een andere revisie of params.
	ErrRevisionMismatch = errors.New("revisie of params veranderd")
	// ErrNotApproved: uitvoeren zonder akkoord.
	ErrNotApproved = errors.New("operation niet goedgekeurd")
	// ErrAlreadyFinished: de operation is voorbij de stap die gevraagd wordt.
	ErrAlreadyFinished = errors.New("operation al afgerond")
	// ErrCursorInvalid: een cursor die deze lijst niet uitgaf.
	ErrCursorInvalid = errors.New("cursor ongeldig")
	// ErrParamsInvalid: params die jsonb niet opslaat, zoals een NUL (\u0000)
	// in een sleutel of waarde.
	ErrParamsInvalid = errors.New("params passen niet in jsonb")
)

// De toestanden van een operation (schema OperationState).
const (
	StateAwaitingApproval = "awaiting_approval"
	StateApproved         = "approved"
	StateExecuting        = "executing"
	StateExecuted         = "executed"
	StateRefused          = "refused"
	StateFailed           = "failed"
	StateUnknown          = "unknown"
	StateCancelled        = "cancelled"
	StateExpired          = "expired"
)

// Operation is een rij uit management_operations, met zijn akkoord.
type Operation struct {
	ID              id.ID
	Capability      string
	Class           string
	State           string
	ActorUserID     id.ID
	ActorVia        string
	CredentialID    id.ID
	CredentialScope *string
	Params          json.RawMessage
	ParamsHash      string
	Preview         json.RawMessage
	PreviewRevision string
	IdempotencyKey  string
	ExpiresAt       time.Time
	Outcome         json.RawMessage
	CreatedAt       time.Time
	UpdatedAt       time.Time
	ExecutedAt      *time.Time
	Approval        *Approval
}

// Approval is een rij uit management_approvals.
type Approval struct {
	ApprovedBy          id.ID
	ApproverSessionID   id.ID
	Method              string
	PasskeyCredentialID *id.ID
	ParamsHash          string
	PreviewRevision     string
	ApprovedAt          time.Time
}

// Page is één bladzijde van List.
type Page struct {
	Items      []Operation
	NextCursor string
}

const selectColumns = `
	o.id, o.capability, o.class, o.state, o.actor_user_id, o.actor_via, o.credential_id,
	o.credential_scope, o.params, o.params_hash, o.preview, o.preview_revision,
	o.idempotency_key, o.expires_at, o.outcome, o.created_at, o.updated_at, o.executed_at,
	a.approved_by, a.approver_session_id, a.method, a.passkey_credential_id,
	a.params_hash, a.preview_revision, a.approved_at`

const fromJoined = ` FROM management_operations o LEFT JOIN management_approvals a ON a.operation_id = o.id`

func scanOperation(row pgx.Row) (Operation, error) {
	var op Operation
	var (
		approvedBy, approverSession, passkey *id.ID
		method, aHash, aRevision             *string
		approvedAt                           *time.Time
		outcome                              []byte
	)
	err := row.Scan(&op.ID, &op.Capability, &op.Class, &op.State, &op.ActorUserID, &op.ActorVia,
		&op.CredentialID, &op.CredentialScope, &op.Params, &op.ParamsHash, &op.Preview,
		&op.PreviewRevision, &op.IdempotencyKey, &op.ExpiresAt, &outcome, &op.CreatedAt,
		&op.UpdatedAt, &op.ExecutedAt,
		&approvedBy, &approverSession, &method, &passkey, &aHash, &aRevision, &approvedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return Operation{}, ErrNotFound
	}
	if err != nil {
		return Operation{}, err
	}
	if len(outcome) > 0 {
		op.Outcome = outcome
	}
	if approvedBy != nil {
		op.Approval = &Approval{
			ApprovedBy: *approvedBy, ApproverSessionID: *approverSession, Method: *method,
			PasskeyCredentialID: passkey, ParamsHash: *aHash, PreviewRevision: *aRevision, ApprovedAt: *approvedAt,
		}
	}
	return op, nil
}

// Prepare legt een nieuwe operation vast, in awaiting_approval. Bestaat er voor
// deze actor al een met dezelfde idempotency_key, dan komt die terug (created
// false), mits capability en params_hash gelijk zijn; anders
// ErrIdempotencyConflict.
func (s *Store) Prepare(ctx context.Context, op Operation) (Operation, bool, error) {
	tag, err := s.pool.Exec(ctx, `
		INSERT INTO management_operations (id, capability, class, state, actor_user_id, actor_via,
			credential_id, credential_scope, params, params_hash, preview, preview_revision,
			idempotency_key, expires_at, created_at, updated_at)
		VALUES ($1, $2, $3, 'awaiting_approval', $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $14)
		ON CONFLICT ON CONSTRAINT management_operations_idempotency_key DO NOTHING`,
		op.ID, op.Capability, op.Class, op.ActorUserID, op.ActorVia, op.CredentialID, op.CredentialScope,
		op.Params, op.ParamsHash, op.Preview, op.PreviewRevision, op.IdempotencyKey, op.ExpiresAt, op.CreatedAt)
	if err != nil {
		return Operation{}, false, fmt.Errorf("operation vastleggen: %w", err)
	}
	if tag.RowsAffected() == 1 {
		got, err := s.get(ctx, op.ID)
		return got, true, err
	}
	existing, err := scanOperation(s.pool.QueryRow(ctx, `SELECT `+selectColumns+fromJoined+`
		WHERE o.actor_user_id = $1 AND o.idempotency_key = $2`, op.ActorUserID, op.IdempotencyKey))
	if err != nil {
		return Operation{}, false, fmt.Errorf("bestaande operation lezen: %w", err)
	}
	if existing.Capability != op.Capability || existing.ParamsHash != op.ParamsHash {
		return Operation{}, false, ErrIdempotencyConflict
	}
	return existing, false, nil
}

// expireDue zet open operations voorbij expires_at op expired. Lezen doet dit
// eerst, zodat niemand een verlopen operation als open ziet.
func (s *Store) expireDue(ctx context.Context, opID *id.ID, now time.Time) error {
	q := `UPDATE management_operations SET state = 'expired', updated_at = $1
		WHERE state IN ('awaiting_approval', 'approved') AND expires_at <= $1`
	args := []any{now}
	if opID != nil {
		q += ` AND id = $2`
		args = append(args, *opID)
	}
	_, err := s.pool.Exec(ctx, q, args...)
	return err
}

func (s *Store) get(ctx context.Context, opID id.ID) (Operation, error) {
	return scanOperation(s.pool.QueryRow(ctx, `SELECT `+selectColumns+fromJoined+` WHERE o.id = $1`, opID))
}

// Get leest één operation, na het verlopen bij te werken.
func (s *Store) Get(ctx context.Context, opID id.ID, now time.Time) (Operation, error) {
	if err := s.expireDue(ctx, &opID, now); err != nil {
		return Operation{}, fmt.Errorf("verlopen bijwerken: %w", err)
	}
	return s.get(ctx, opID)
}

type pageCursor struct {
	At string `json:"c"`
	ID string `json:"i"`
}

// List geeft de nieuwste operations eerst. actor nil geeft alles (een
// beheerder); anders alleen die van deze gebruiker.
func (s *Store) List(ctx context.Context, actor *id.ID, limit int, rawCursor string, now time.Time) (Page, error) {
	var page Page
	if err := s.expireDue(ctx, nil, now); err != nil {
		return page, fmt.Errorf("verlopen bijwerken: %w", err)
	}
	args := []any{limit + 1}
	where := "true"
	if actor != nil {
		args = append(args, *actor)
		where = fmt.Sprintf("o.actor_user_id = $%d", len(args))
	}
	if rawCursor != "" {
		data, err := base64.RawURLEncoding.Strict().DecodeString(rawCursor)
		if err != nil {
			return page, ErrCursorInvalid
		}
		var c pageCursor
		if json.Unmarshal(data, &c) != nil {
			return page, ErrCursorInvalid
		}
		cursorID, err := id.Parse(c.ID)
		if err != nil {
			return page, ErrCursorInvalid
		}
		at, err := time.Parse(time.RFC3339Nano, c.At)
		if err != nil {
			return page, ErrCursorInvalid
		}
		args = append(args, at, cursorID)
		where += fmt.Sprintf(" AND (o.created_at, o.id) < ($%d, $%d)", len(args)-1, len(args))
	}
	rows, err := s.pool.Query(ctx, `SELECT `+selectColumns+fromJoined+` WHERE `+where+`
		ORDER BY o.created_at DESC, o.id DESC LIMIT $1`, args...)
	if err != nil {
		return page, fmt.Errorf("operations lezen: %w", err)
	}
	defer rows.Close()
	for rows.Next() {
		op, err := scanOperation(rows)
		if err != nil {
			return page, err
		}
		page.Items = append(page.Items, op)
	}
	if err := rows.Err(); err != nil {
		return page, err
	}
	if len(page.Items) > limit {
		last := page.Items[limit-1]
		page.Items = page.Items[:limit]
		raw, _ := json.Marshal(pageCursor{At: last.CreatedAt.UTC().Format(time.RFC3339Nano), ID: last.ID.String()})
		page.NextCursor = base64.RawURLEncoding.EncodeToString(raw)
	}
	return page, nil
}

// Approve legt het akkoord vast en zet de operation op approved, in één
// transactie met een rijvergrendeling. inTx draait in dezelfde transactie
// vóór het akkoord, voor wat er nog meer atomair bij moet (het verbruik van
// een WebAuthn-challenge); een fout daar laat alles ongedaan.
func (s *Store) Approve(ctx context.Context, opID id.ID, a Approval, now time.Time, inTx func(pgx.Tx) error) (Operation, error) {
	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return Operation{}, err
	}
	defer func() { _ = tx.Rollback(ctx) }()

	var state, hash, revision string
	var expires time.Time
	err = tx.QueryRow(ctx, `SELECT state, params_hash, preview_revision, expires_at
		FROM management_operations WHERE id = $1 FOR UPDATE`, opID).Scan(&state, &hash, &revision, &expires)
	if errors.Is(err, pgx.ErrNoRows) {
		return Operation{}, ErrNotFound
	}
	if err != nil {
		return Operation{}, fmt.Errorf("operation vergrendelen: %w", err)
	}
	if state == StateAwaitingApproval && !now.Before(expires) {
		if _, err := tx.Exec(ctx, `UPDATE management_operations SET state = 'expired', updated_at = $2 WHERE id = $1`, opID, now); err != nil {
			return Operation{}, err
		}
		if err := tx.Commit(ctx); err != nil {
			return Operation{}, err
		}
		return Operation{}, ErrExpired
	}
	switch state {
	case StateAwaitingApproval:
	case StateExpired:
		return Operation{}, ErrExpired
	default:
		return Operation{}, ErrAlreadyFinished
	}
	if a.ParamsHash != hash || a.PreviewRevision != revision {
		return Operation{}, ErrRevisionMismatch
	}
	if inTx != nil {
		if err := inTx(tx); err != nil {
			return Operation{}, err
		}
	}
	if _, err := tx.Exec(ctx, `
		INSERT INTO management_approvals (operation_id, approved_by, approver_session_id, method,
			passkey_credential_id, params_hash, preview_revision, approved_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
		opID, a.ApprovedBy, a.ApproverSessionID, a.Method, a.PasskeyCredentialID, hash, revision, now); err != nil {
		return Operation{}, fmt.Errorf("akkoord vastleggen: %w", err)
	}
	if _, err := tx.Exec(ctx, `UPDATE management_operations SET state = 'approved', updated_at = $2 WHERE id = $1`, opID, now); err != nil {
		return Operation{}, fmt.Errorf("operation goedkeuren: %w", err)
	}
	if err := tx.Commit(ctx); err != nil {
		return Operation{}, err
	}
	return s.get(ctx, opID)
}

// BeginExecute verbruikt het akkoord: approved gaat naar executing, in één
// transactie met een rijvergrendeling op de operation (contractvoorstel
// hoofdstuk 9). verify draait binnen die transactie en mag alleen via de
// Reader lezen, niet via de pool: wachtende uitvoeringen houden elk een
// verbinding vast, en een tweede verbinding van de houder zou de pool kunnen
// uitputten. verify draait binnen die transactie, met een Reader die de
// resources via dezelfde transactie leest en ze FOR SHARE vergrendelt: een
// wijziging die vóór het verbruik vastlag ziet verify, een gelijktijdige
// wacht tot het verbruik vastligt. Een fout uit verify laat de operation op
// approved staan en komt ongewijzigd terug.
//
// Precies één aanroeper krijgt began true; elke andere ziet de rij zoals hij
// is, en wacht of leest de uitkomst. Een crash daarna laat de rij op
// executing staan, en RecoverInterrupted maakt daar unknown van, nooit
// executed.
func (s *Store) BeginExecute(ctx context.Context, opID id.ID, now time.Time, verify func(context.Context, Reader) error) (Operation, bool, error) {
	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return Operation{}, false, err
	}
	defer func() { _ = tx.Rollback(ctx) }()

	var state string
	var expires time.Time
	err = tx.QueryRow(ctx, `SELECT state, expires_at FROM management_operations WHERE id = $1 FOR UPDATE`, opID).
		Scan(&state, &expires)
	if errors.Is(err, pgx.ErrNoRows) {
		return Operation{}, false, ErrNotFound
	}
	if err != nil {
		return Operation{}, false, fmt.Errorf("operation vergrendelen: %w", err)
	}
	if state != StateApproved || !now.Before(expires) {
		_ = tx.Rollback(ctx)
		op, err := s.Get(ctx, opID, now)
		return op, false, err
	}
	if verify != nil {
		if err := verify(ctx, txReader{tx: tx}); err != nil {
			return Operation{}, false, err
		}
	}
	if _, err := tx.Exec(ctx, `
		UPDATE management_operations SET state = 'executing', updated_at = $2, executed_at = $2
		WHERE id = $1`, opID, now); err != nil {
		return Operation{}, false, fmt.Errorf("uitvoering beginnen: %w", err)
	}
	if err := tx.Commit(ctx); err != nil {
		return Operation{}, false, err
	}
	op, err := s.get(ctx, opID)
	return op, err == nil, err
}

// Finish legt de uitkomst vast van een operation die executing is. state is
// executed, failed of refused.
func (s *Store) Finish(ctx context.Context, opID id.ID, state string, outcome json.RawMessage, now time.Time) (Operation, error) {
	if _, err := s.pool.Exec(ctx, `
		UPDATE management_operations SET state = $2, outcome = $3, updated_at = $4
		WHERE id = $1 AND state = 'executing'`, opID, state, nullJSON(outcome), now); err != nil {
		return Operation{}, fmt.Errorf("uitkomst vastleggen: %w", err)
	}
	return s.get(ctx, opID)
}

// Refuse sluit een open operation af omdat het recht verdween
// (operation.permission_revoked). Een operation die al liep of klaar is blijft
// zoals hij is.
func (s *Store) Refuse(ctx context.Context, opID id.ID, outcome json.RawMessage, now time.Time) (Operation, error) {
	if _, err := s.pool.Exec(ctx, `
		UPDATE management_operations SET state = 'refused', outcome = $2, updated_at = $3
		WHERE id = $1 AND state IN ('awaiting_approval', 'approved')`, opID, nullJSON(outcome), now); err != nil {
		return Operation{}, fmt.Errorf("operation weigeren: %w", err)
	}
	return s.get(ctx, opID)
}

// Cancel annuleert een operation die nog niet liep. Een al geannuleerde komt
// ongewijzigd terug; een die liep, klaar is of verliep geeft ErrAlreadyFinished.
func (s *Store) Cancel(ctx context.Context, opID id.ID, now time.Time) (Operation, error) {
	if err := s.expireDue(ctx, &opID, now); err != nil {
		return Operation{}, err
	}
	tag, err := s.pool.Exec(ctx, `
		UPDATE management_operations SET state = 'cancelled', updated_at = $2
		WHERE id = $1 AND state IN ('awaiting_approval', 'approved')`, opID, now)
	if err != nil {
		return Operation{}, fmt.Errorf("operation annuleren: %w", err)
	}
	op, err := s.get(ctx, opID)
	if err != nil {
		return Operation{}, err
	}
	if tag.RowsAffected() == 0 && op.State != StateCancelled {
		return op, ErrAlreadyFinished
	}
	return op, nil
}

// RecoverInterrupted zet elke operation die bij het opstarten nog executing
// is op unknown: de server weet niet of de wijziging landde, en zegt dat
// eerlijk (contractvoorstel hoofdstuk 13, controle 9). Nooit executed.
func (s *Store) RecoverInterrupted(ctx context.Context, now time.Time) (int64, error) {
	tag, err := s.pool.Exec(ctx, `
		UPDATE management_operations SET state = 'unknown', updated_at = $1 WHERE state = 'executing'`, now)
	if err != nil {
		return 0, fmt.Errorf("onderbroken operations herstellen: %w", err)
	}
	return tag.RowsAffected(), nil
}

func nullJSON(raw json.RawMessage) any {
	if len(raw) == 0 {
		return nil
	}
	return []byte(raw)
}

// Store is de opslag van operations en akkoorden.
type Store struct {
	pool *pgxpool.Pool
}

// Reader leest de resources van een preview: de store zelf buiten een
// transactie, of TxReader binnen de transactie van een akkoord of uitvoering.
type Reader interface {
	Resource(ctx context.Context, kind, rawID string) (ResourceInfo, error)
	CollectionOwner(ctx context.Context, collectionID id.ID) (id.ID, error)
	// SessionOwner geeft de gebruiker van een sessie, ook als die ingetrokken
	// is, en of ze nog actief is; een onbekende sessie is ErrNotFound. Zo wordt
	// een ingetrokken sessie van een ander nooit als eigen sessie geklasseerd
	// (herreview 3 G1, S1).
	SessionOwner(ctx context.Context, sessionID id.ID) (owner id.ID, active bool, err error)
	// UserPermissions geeft de bibliotheekrechten van een gebruiker in de vorm
	// van PUT /users/{id}/permissions, gesorteerd op bibliotheek.
	UserPermissions(ctx context.Context, userID id.ID) (json.RawMessage, error)
	// HistoryEntry en Download geven een eigen regel van userID; die van een
	// ander is ErrNotFound, net als een die niet bestaat.
	HistoryEntry(ctx context.Context, userID, entryID id.ID) (OwnEntry, error)
	Download(ctx context.Context, userID, downloadID id.ID) (OwnEntry, error)
	// VersionItem geeft het item van een versie, of ErrNotFound.
	VersionItem(ctx context.Context, versionID id.ID) (id.ID, error)
}

// OwnEntry is een eigen regel die een id aanwijst: het item waar hij over gaat,
// wanneer hij ontstond en op welk toestel (leeg als dat niet bekend is).
type OwnEntry struct {
	ItemID     id.ID
	At         time.Time
	DeviceName string
}

type querier interface {
	QueryRow(ctx context.Context, sql string, args ...any) pgx.Row
}

// txReader leest in een transactie en vergrendelt wat hij leest FOR SHARE.
type txReader struct{ tx pgx.Tx }

// TxReader geeft een Reader op tx, voor wat in de transactie van een akkoord
// opnieuw gelezen moet worden.
func TxReader(tx pgx.Tx) Reader { return txReader{tx: tx} }

func (r txReader) Resource(ctx context.Context, kind, rawID string) (ResourceInfo, error) {
	return readResource(ctx, r.tx, true, kind, rawID)
}

func (r txReader) CollectionOwner(ctx context.Context, collectionID id.ID) (id.ID, error) {
	return collectionOwner(ctx, r.tx, true, collectionID)
}

func (r txReader) SessionOwner(ctx context.Context, sessionID id.ID) (id.ID, bool, error) {
	return sessionOwner(ctx, r.tx, true, sessionID)
}

func (r txReader) UserPermissions(ctx context.Context, userID id.ID) (json.RawMessage, error) {
	return userPermissions(ctx, r.tx, userID)
}

func (r txReader) HistoryEntry(ctx context.Context, userID, entryID id.ID) (OwnEntry, error) {
	return ownEntry(ctx, r.tx, historyEntryQuery+" FOR SHARE OF t", userID, entryID)
}

func (r txReader) Download(ctx context.Context, userID, downloadID id.ID) (OwnEntry, error) {
	return ownEntry(ctx, r.tx, downloadQuery+" FOR SHARE OF t", userID, downloadID)
}

func (r txReader) VersionItem(ctx context.Context, versionID id.ID) (id.ID, error) {
	return versionItem(ctx, r.tx, versionID)
}

const historyEntryQuery = `SELECT t.item_id, t.last_event_at, coalesce(se.device_name, '')
	FROM play_history t LEFT JOIN sessions se ON se.id = t.auth_session_id
	WHERE t.id = $1 AND t.user_id = $2`

const downloadQuery = `SELECT t.item_id, t.created_at, coalesce(se.device_name, '')
	FROM downloads t LEFT JOIN sessions se ON se.id = t.auth_session_id
	WHERE t.id = $1 AND t.user_id = $2`

func ownEntry(ctx context.Context, q querier, query string, userID, entryID id.ID) (OwnEntry, error) {
	var out OwnEntry
	err := q.QueryRow(ctx, query, entryID, userID).Scan(&out.ItemID, &out.At, &out.DeviceName)
	if errors.Is(err, pgx.ErrNoRows) {
		return OwnEntry{}, ErrNotFound
	}
	if err != nil {
		return OwnEntry{}, fmt.Errorf("eigen regel lezen: %w", err)
	}
	return out, nil
}

func versionItem(ctx context.Context, q querier, versionID id.ID) (id.ID, error) {
	var item id.ID
	err := q.QueryRow(ctx, `SELECT item_id FROM media_versions WHERE id = $1`, versionID).Scan(&item)
	if errors.Is(err, pgx.ErrNoRows) {
		return id.Nil, ErrNotFound
	}
	if err != nil {
		return id.Nil, fmt.Errorf("item van versie lezen: %w", err)
	}
	return item, nil
}

// HistoryEntry geeft een eigen regel uit de kijkgeschiedenis.
func (s *Store) HistoryEntry(ctx context.Context, userID, entryID id.ID) (OwnEntry, error) {
	return ownEntry(ctx, s.pool, historyEntryQuery, userID, entryID)
}

// Download geeft een eigen klaargezette download.
func (s *Store) Download(ctx context.Context, userID, downloadID id.ID) (OwnEntry, error) {
	return ownEntry(ctx, s.pool, downloadQuery, userID, downloadID)
}

// VersionItem geeft het item van een versie.
func (s *Store) VersionItem(ctx context.Context, versionID id.ID) (id.ID, error) {
	return versionItem(ctx, s.pool, versionID)
}

// labelQueries geven de naam bij een lijst id's, voor de id's in een body.
var labelQueries = map[string]string{
	"library": `SELECT id, title FROM libraries WHERE id = ANY($1)`,
	"item":    `SELECT id, title FROM media_items WHERE id = ANY($1)`,
	"user":    `SELECT id, username FROM users WHERE id = ANY($1)`,
}

// Labels geeft per bestaand id de naam. internal/api toont een naam alleen aan
// wie de resource mag zien.
func (s *Store) Labels(ctx context.Context, kind string, ids []id.ID) (map[id.ID]string, error) {
	query, ok := labelQueries[kind]
	if !ok {
		return nil, fmt.Errorf("onbekende resourcesoort %q", kind)
	}
	out := map[id.ID]string{}
	rows, err := s.pool.Query(ctx, query, ids)
	if err != nil {
		return nil, fmt.Errorf("namen lezen: %w", err)
	}
	var key id.ID
	var label string
	_, err = pgx.ForEachRow(rows, []any{&key, &label}, func() error {
		out[key] = label
		return nil
	})
	if err != nil {
		return nil, fmt.Errorf("namen lezen: %w", err)
	}
	return out, nil
}

// ItemLibraries geeft per bestaand item zijn bibliotheek, in één query.
func (s *Store) ItemLibraries(ctx context.Context, ids []id.ID) (map[id.ID]id.ID, error) {
	out := map[id.ID]id.ID{}
	rows, err := s.pool.Query(ctx, `SELECT id, library_id FROM media_items WHERE id = ANY($1)`, ids)
	if err != nil {
		return nil, fmt.Errorf("bibliotheken van items lezen: %w", err)
	}
	var item, library id.ID
	_, err = pgx.ForEachRow(rows, []any{&item, &library}, func() error {
		out[item] = library
		return nil
	})
	if err != nil {
		return nil, fmt.Errorf("bibliotheken van items lezen: %w", err)
	}
	return out, nil
}

// UserPermissions geeft de bibliotheekrechten van een gebruiker.
func (s *Store) UserPermissions(ctx context.Context, userID id.ID) (json.RawMessage, error) {
	return userPermissions(ctx, s.pool, userID)
}

func userPermissions(ctx context.Context, q querier, userID id.ID) (json.RawMessage, error) {
	var raw []byte
	err := q.QueryRow(ctx, `SELECT coalesce(jsonb_agg(jsonb_build_object('library_id', library_id, 'permission', permission)
		ORDER BY library_id), '[]'::jsonb) FROM library_permissions WHERE user_id = $1`, userID).Scan(&raw)
	if err != nil {
		return nil, fmt.Errorf("bibliotheekrechten lezen: %w", err)
	}
	return raw, nil
}

// SessionOwner geeft de gebruiker van een sessie, ook een ingetrokken, en of
// ze nog actief is.
func (s *Store) SessionOwner(ctx context.Context, sessionID id.ID) (id.ID, bool, error) {
	return sessionOwner(ctx, s.pool, false, sessionID)
}

func sessionOwner(ctx context.Context, q querier, lock bool, sessionID id.ID) (id.ID, bool, error) {
	var owner id.ID
	var active bool
	err := q.QueryRow(ctx, `SELECT user_id, revoked_at IS NULL FROM sessions WHERE id = $1`+lockClause(lock),
		sessionID).Scan(&owner, &active)
	if errors.Is(err, pgx.ErrNoRows) {
		return id.Nil, false, ErrNotFound
	}
	if err != nil {
		return id.Nil, false, fmt.Errorf("sessie-eigenaar lezen: %w", err)
	}
	return owner, active, nil
}

// NormalizeParams geeft params zoals de opslag ze teruggeeft: door jsonb
// genormaliseerd, dus escapes uitgeschreven ("Caf\u00e9" wordt "Café", "a\/b"
// wordt "a/b") en getallen als numeric (1e3 wordt 1000, -0 wordt 0). Preview,
// klassering, params_hash en revisie rekenen bij voorbereiden met deze vorm,
// zodat ze bij goedkeuren en uitvoeren op de opgeslagen params hetzelfde
// uitkomen (herreview 2 R4). Wat jsonb weigert (een NUL) is ErrParamsInvalid.
func (s *Store) NormalizeParams(ctx context.Context, raw json.RawMessage) (json.RawMessage, error) {
	var out []byte
	err := s.pool.QueryRow(ctx, `SELECT $1::text::jsonb::text`, string(raw)).Scan(&out)
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && strings.HasPrefix(pgErr.Code, "22") {
		return nil, ErrParamsInvalid
	}
	if err != nil {
		return nil, fmt.Errorf("params normaliseren: %w", err)
	}
	return out, nil
}

// NewStore maakt een store op pool.
func NewStore(pool *pgxpool.Pool) *Store { return &Store{pool: pool} }

// CollectionOwner geeft de eigenaar van een collectie. De gate gebruikt hem om
// "de collectie van een ander beheren" van een eigen wijziging te onderscheiden
// (contractvoorstel hoofdstuk 9).
func (s *Store) CollectionOwner(ctx context.Context, collectionID id.ID) (id.ID, error) {
	return collectionOwner(ctx, s.pool, false, collectionID)
}

func collectionOwner(ctx context.Context, q querier, lock bool, collectionID id.ID) (id.ID, error) {
	var owner id.ID
	err := q.QueryRow(ctx, `SELECT owner_id FROM collections WHERE id = $1`+lockClause(lock), collectionID).Scan(&owner)
	if errors.Is(err, pgx.ErrNoRows) {
		return id.Nil, ErrNotFound
	}
	if err != nil {
		return id.Nil, fmt.Errorf("eigenaar van collectie lezen: %w", err)
	}
	return owner, nil
}

// ResourceInfo is de toestand van één resource van een preview.
type ResourceInfo struct {
	Found bool
	// Label is een leesbare naam; internal/api toont hem alleen aan wie de
	// resource mag zien.
	Label string
	// Owner is de eigenaar, voor resources van één gebruiker; anders id.Nil.
	Owner id.ID
	// State is wat de revisie vastlegt. Vluchtige kolommen (laatst gezien,
	// voortgang) horen er niet in: anders veroudert een preview vanzelf.
	State json.RawMessage
}

// resourceQueries geeft per soort de query voor label, eigenaar en toestand.
var resourceQueries = map[string]string{
	"library": `SELECT title, NULL::uuid, jsonb_build_object('title', title, 'kind', kind, 'updated_at', updated_at)
		FROM libraries WHERE id = $1`,
	"item": `SELECT title, NULL::uuid, jsonb_build_object('title', title, 'library_id', library_id, 'updated_at', updated_at)
		FROM media_items WHERE id = $1`,
	"user": `SELECT username, id, jsonb_build_object('username', username, 'role', role, 'updated_at', updated_at)
		FROM users WHERE id = $1`,
	"collection": `SELECT title, owner_id, jsonb_build_object('title', title, 'owner_id', owner_id, 'visibility', visibility, 'updated_at', updated_at)
		FROM collections WHERE id = $1`,
	"playlist": `SELECT title, owner_id, jsonb_build_object('title', title, 'owner_id', owner_id, 'updated_at', updated_at)
		FROM playlists WHERE id = $1`,
	"job": `SELECT kind, NULL::uuid, jsonb_build_object('kind', kind, 'terminal', state IN ('succeeded', 'failed', 'cancelled'))
		FROM jobs WHERE id = $1`,
	"backup": `SELECT coalesce(file_name, id::text), NULL::uuid, jsonb_build_object('file_name', file_name, 'status', status)
		FROM backups WHERE id = $1`,
	"session": `SELECT device_name, user_id, jsonb_build_object('user_id', user_id, 'revoked', revoked_at IS NOT NULL)
		FROM sessions WHERE id = $1`,
}

// Resource leest label, eigenaar en toestand van een resource. Een onbekend id
// of een resource die niet bestaat geeft Found false en geen fout: de route
// zelf antwoordt bij het uitvoeren, en de revisie legt de afwezigheid vast.
func (s *Store) Resource(ctx context.Context, kind, rawID string) (ResourceInfo, error) {
	return readResource(ctx, s.pool, false, kind, rawID)
}

// lockClause vergrendelt een gelezen rij tot het einde van de transactie.
func lockClause(lock bool) string {
	if lock {
		return " FOR SHARE"
	}
	return ""
}

func readResource(ctx context.Context, q querier, lock bool, kind, rawID string) (ResourceInfo, error) {
	switch kind {
	case "settings":
		var state []byte
		err := q.QueryRow(ctx, `SELECT coalesce(jsonb_object_agg(key, value ORDER BY key), '{}'::jsonb)
			FROM (SELECT key, value FROM server_settings`+lockClause(lock)+`) s`).Scan(&state)
		if err != nil {
			return ResourceInfo{}, fmt.Errorf("instellingen lezen: %w", err)
		}
		return ResourceInfo{Found: true, State: state}, nil
	case "history":
		// De geschiedenis zelf verandert met elke kijkbeurt; de revisie
		// bindt alleen aan de gebruiker.
		return ResourceInfo{Found: true, State: json.RawMessage(`null`)}, nil
	}
	query, ok := resourceQueries[kind]
	if !ok {
		return ResourceInfo{}, fmt.Errorf("onbekende resourcesoort %q", kind)
	}
	resourceID, err := id.Parse(rawID)
	if err != nil {
		return ResourceInfo{State: json.RawMessage(`null`)}, nil
	}
	var label string
	var owner *id.ID
	var state []byte
	err = q.QueryRow(ctx, query+lockClause(lock), resourceID).Scan(&label, &owner, &state)
	if errors.Is(err, pgx.ErrNoRows) {
		return ResourceInfo{State: json.RawMessage(`null`)}, nil
	}
	if err != nil {
		return ResourceInfo{}, fmt.Errorf("%s lezen: %w", kind, err)
	}
	info := ResourceInfo{Found: true, Label: label, State: state}
	if owner != nil {
		info.Owner = *owner
	}
	return info, nil
}
