package auth

import (
	"context"
	"crypto/rand"
	"crypto/subtle"
	"encoding/base64"
	"errors"
	"fmt"
	"sort"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"

	"github.com/edde746/plezy/pleya_server/internal/id"
)

// MaxActiveStreamSessions is de standaard voor de grens `max_stream_sessions`.
//
// De grens telt toestellen die kijken, niet sessies (DEC-051 met de aanvulling
// van 27 december 2026). Een toestel is een login-sessie; een andere
// login-sessie van hetzelfde subject met hetzelfde device_id is hetzelfde
// toestel. Een toestel dat al kijkt krijgt een volgende sessie altijd; een
// toestel dat kijkt wordt nooit afgebroken om plaats te maken.
//
// Sinds S1.2 is dit de default en niet meer de enige waarde: een beheerder mag
// hem binnen 1 tot 32 zetten (K rij 14). De grens komt daarom als parameter
// mee met CreateStreamSession, want een pakketconstante is niet te wijzigen
// zonder herstart en dat is precies wat hot reload niet mag vragen.
const MaxActiveStreamSessions = 8

// StreamCookiePrefix staat vóór de sessie-id in de cookienaam.
//
// De naam draagt de sessie, en dat is het hele punt van DEC-051: cookies met
// dezelfde naam, hetzelfde domein en hetzelfde pad vervangen elkaar, dus één
// vaste naam zou twee gelijktijdige streams elkaar laten breken.
const StreamCookiePrefix = "pleya_ss_"

// StreamCookiePath begrenst waar de cookie heen reist. Geen securitygrens; het
// beperkt alleen bij welke aanvragen hij meegaat.
const StreamCookiePath = "/pleya/v1/stream/"

// ErrStreamSessionLimit betekent dat er al zoveel andere toestellen kijken als
// de grens toelaat, of dat de server geen plaats kon maken.
var ErrStreamSessionLimit = errors.New("te veel toestellen die kijken")

// StreamLimitError draagt het aantal voor details.active: de andere toestellen
// die kijken, plus een toestel dat de server op dat moment niet kon vrijmaken.
type StreamLimitError struct{ Active int }

func (e *StreamLimitError) Error() string {
	return fmt.Sprintf("%s: %d", ErrStreamSessionLimit.Error(), e.Active)
}

func (e *StreamLimitError) Unwrap() error { return ErrStreamSessionLimit }

// ErrStreamSessionInvalid betekent dat de sessie niet bestaat, verlopen is,
// ingetrokken is, of niet bij dit subject of deze versie hoort.
var ErrStreamSessionInvalid = errors.New("streamsessie is ongeldig")

// StreamSession is wat de client terugkrijgt.
type StreamSession struct {
	ID        id.ID
	Secret    string
	ExpiresAt time.Time
	// Ended is het aantal sessies dat voor deze nieuwe is beëindigd: van
	// toestellen in rust, of de langst ongebruikte van het eigen toestel.
	Ended int
}

// CookieName is de naam waaronder het geheim reist.
func (s StreamSession) CookieName() string { return StreamCookiePrefix + s.ID.String() }

// CreateStreamSession opent een sessie voor één subject en één versie.
//
// sid is de auth-sessie (DEC-123) waarvan dit verzoek werd gedaan; hij komt in
// stream_sessions.session_id te staan zodat intrekking van die sessie ook deze
// browserstreamsessie meeneemt, en hij bepaalt bij welk toestel de sessie telt.
//
// maxActive is het aantal toestellen van dit subject dat tegelijk mag kijken.
// De regels, in één transactie:
//
//  1. De rij van de gebruiker wordt vergrendeld, zodat twee aanvragen van
//     hetzelfde subject na elkaar tellen. Daarna wacht de transactie nooit op
//     een rij van een streamsessie: tellen is een gewone leesvraag die alle
//     rijen ziet, en alleen opruimen en beëindigen slaan een vergrendelde rij
//     over. Een overgeslagen rij geldt niet als opgeruimd of beëindigd.
//  2. Kijkt het toestel van de aanvraag al, dan is er geen toets op de grens.
//  3. Kijkt het nog niet en kijken er al maxActive andere toestellen, dan
//     weigert de server en beëindigt hij niets.
//  4. Toestellen in rust maken plaats, het langst rustende eerst en niet meer
//     dan nodig. Een toestel is pas vrijgemaakt als al zijn sessies beëindigd
//     zijn; lukt dat niet, dan wordt alles teruggedraaid, één keer herhaald en
//     anders geweigerd.
//  5. Een toestel heeft ten hoogste acht sessies; een volgende vervangt de
//     langst ongebruikte van datzelfde toestel.
func (s *Store) CreateStreamSession(ctx context.Context, subject id.ID, sid id.ID, versionID id.ID, ttl time.Duration, maxActive int, now time.Time) (StreamSession, error) {
	raw := make([]byte, 32)
	if _, err := rand.Read(raw); err != nil {
		return StreamSession{}, fmt.Errorf("streamsessie genereren: %w", err)
	}
	secret := base64.RawURLEncoding.EncodeToString(raw)
	if maxActive <= 0 {
		maxActive = MaxActiveStreamSessions
	}

	var lastErr error
	for attempt := 0; attempt < 2; attempt++ {
		out, retry, err := s.createStreamSessionOnce(ctx, subject, sid, versionID, secret, ttl, maxActive, now)
		if err == nil {
			return out, nil
		}
		lastErr = err
		if !retry {
			break
		}
	}
	return StreamSession{}, lastErr
}

// streamKey is één levende streamsessie zoals de telling hem ziet.
type streamKey struct {
	id      id.ID
	lastUse time.Time
}

// streamDevice is een toestel met zijn levende sessies.
type streamDevice struct {
	keys    []streamKey
	lastUse time.Time
}

func (d *streamDevice) watching(now time.Time) bool {
	return d != nil && now.Sub(d.lastUse) < StreamRestAfter
}

func streamDeviceKey(deviceID string, sessionID id.ID) string {
	if deviceID != "" {
		return "d:" + deviceID
	}
	return "s:" + sessionID.String()
}

// retryableTx zegt of de database de transactie zelf afbrak (deadlock of een
// serialisatiefout). Dan is herhalen de juiste reactie.
func retryableTx(err error) bool {
	var pgErr *pgconn.PgError
	return errors.As(err, &pgErr) && (pgErr.Code == "40P01" || pgErr.Code == "40001")
}

func (s *Store) createStreamSessionOnce(ctx context.Context, subject id.ID, sid id.ID, versionID id.ID, secret string, ttl time.Duration, maxActive int, now time.Time) (out StreamSession, retry bool, err error) {
	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return out, false, err
	}
	defer func() { _ = tx.Rollback(ctx) }()
	fail := func(err error) (StreamSession, bool, error) { return StreamSession{}, retryableTx(err), err }

	// Stap 1. FOR NO KEY UPDATE, zodat het invoegen van de nieuwe sessie (een
	// verwijzing naar deze gebruiker) er niet op wacht.
	var locked int
	if err := tx.QueryRow(ctx, `SELECT 1 FROM users WHERE id = $1 FOR NO KEY UPDATE`, subject).Scan(&locked); err != nil {
		return fail(err)
	}

	// Opruimen: verlopen, ingetrokken, van een ingetrokken login-sessie, of
	// zonder login-sessie. De telling hieronder hangt hier niet van af.
	rows, err := tx.Query(ctx, `
		DELETE FROM stream_sessions WHERE id IN (
			SELECT ss.id FROM stream_sessions ss
			LEFT JOIN sessions s ON s.id = ss.session_id
			WHERE ss.subject = $1
			  AND (ss.expires_at <= $2 OR ss.revoked_at IS NOT NULL OR ss.session_id IS NULL OR s.revoked_at IS NOT NULL)
			FOR UPDATE OF ss SKIP LOCKED)
		RETURNING id`, subject, now)
	if err != nil {
		return fail(err)
	}
	gone, err := pgx.CollectRows(rows, pgx.RowTo[id.ID])
	if err != nil {
		return fail(err)
	}

	var ownDeviceID string
	if err := tx.QueryRow(ctx, `SELECT coalesce(device_id, '') FROM sessions WHERE id = $1`, sid).Scan(&ownDeviceID); err != nil && !errors.Is(err, pgx.ErrNoRows) {
		return fail(err)
	}
	ownKey := streamDeviceKey(ownDeviceID, sid)

	// Tellen: alle levende rijen, zonder vergrendeling en zonder iets over te
	// slaan. Een toestel dat kijkt wordt dus altijd gezien.
	rows, err = tx.Query(ctx, `
		SELECT ss.id, ss.session_id, coalesce(s.device_id, ''), ss.created_at, ss.last_used_at
		FROM stream_sessions ss
		JOIN sessions s ON s.id = ss.session_id
		WHERE ss.subject = $1 AND ss.revoked_at IS NULL AND ss.expires_at > $2 AND s.revoked_at IS NULL`,
		subject, now)
	if err != nil {
		return fail(err)
	}
	devices := map[string]*streamDevice{}
	for rows.Next() {
		var keyID, sessionID id.ID
		var deviceID string
		var createdAt time.Time
		var lastUsedAt *time.Time
		if err := rows.Scan(&keyID, &sessionID, &deviceID, &createdAt, &lastUsedAt); err != nil {
			rows.Close()
			return fail(err)
		}
		// Aanmaken is gebruik, dus created_at telt mee.
		last := createdAt
		if lastUsedAt != nil && lastUsedAt.After(last) {
			last = *lastUsedAt
		}
		if seen, ok := s.streamUse.Last(keyID); ok && seen.After(last) {
			last = seen
		}
		name := streamDeviceKey(deviceID, sessionID)
		device := devices[name]
		if device == nil {
			device = &streamDevice{}
			devices[name] = device
		}
		device.keys = append(device.keys, streamKey{id: keyID, lastUse: last})
		if last.After(device.lastUse) {
			device.lastUse = last
		}
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return fail(err)
	}

	own := devices[ownKey]
	ownWatching := own.watching(now)
	var resting []*streamDevice
	watchingOthers := 0
	for name, device := range devices {
		if name == ownKey {
			continue
		}
		if device.watching(now) {
			watchingOthers++
		} else {
			resting = append(resting, device)
		}
	}

	// Stap 3. Geen toets voor een toestel dat al kijkt.
	if !ownWatching && watchingOthers >= maxActive {
		return out, false, &StreamLimitError{Active: watchingOthers}
	}

	// Stap 4. Rustende toestellen maken plaats, het langst rustende eerst.
	var ended []id.ID
	if excess := watchingOthers + len(resting) + 1 - maxActive; excess > 0 {
		sort.Slice(resting, func(i, j int) bool { return resting[i].lastUse.Before(resting[j].lastUse) })
		if excess > len(resting) {
			excess = len(resting)
		}
		if s.beforeStreamMakeRoom != nil {
			s.beforeStreamMakeRoom()
		}
		for _, device := range resting[:excess] {
			// Een eigen savepoint per toestel: lukt het vrijmaken niet
			// volledig, dan is van dat toestel niets beëindigd.
			sp, err := tx.Begin(ctx)
			if err != nil {
				return fail(err)
			}
			freed, revoked, err := s.endRestingDevice(ctx, sp, device, now)
			if err != nil {
				return fail(err)
			}
			if !freed {
				if err := sp.Rollback(ctx); err != nil {
					return fail(err)
				}
				if ownWatching {
					// Een toestel dat kijkt krijgt zijn sessie altijd; plaats
					// maken is voor hem een poging en geen voorwaarde.
					continue
				}
				// Niet vrijgemaakt is niet vrij: alles terug, en de aanroeper
				// herhaalt één keer. Het toestel houdt zijn plaats nog en
				// telt daarom mee in het aantal.
				return out, true, &StreamLimitError{Active: watchingOthers + 1}
			}
			if err := sp.Commit(ctx); err != nil {
				return fail(err)
			}
			ended = append(ended, revoked...)
		}
	}

	// Stap 5. Ten hoogste acht sessies per toestel.
	if own != nil && len(own.keys) >= MaxStreamSessionsPerDevice {
		need := len(own.keys) - (MaxStreamSessionsPerDevice - 1)
		replaced, err := s.replaceOwnKeys(ctx, tx, own, need, now)
		if err != nil {
			return fail(err)
		}
		if len(replaced) < need {
			return out, true, &StreamLimitError{Active: watchingOthers}
		}
		ended = append(ended, replaced...)
	}

	sessionID := id.New()
	expires := now.Add(ttl)
	if _, err := tx.Exec(ctx, `
		INSERT INTO stream_sessions (id, subject, version_id, secret_hash, created_at, expires_at, session_id)
		VALUES ($1, $2, $3, $4, $5, $6, $7)`,
		sessionID, subject, versionID, HashOpaque(secret), now, expires, sid); err != nil {
		return fail(err)
	}
	if err := tx.Commit(ctx); err != nil {
		return fail(err)
	}

	// Pas na de commit: een teruggedraaide transactie heeft niets beëindigd.
	s.streamUse.Forget(gone...)
	s.streamUse.Forget(ended...)
	s.streamUse.Mark(sessionID, now)
	return StreamSession{ID: sessionID, Secret: secret, ExpiresAt: expires, Ended: len(ended)}, false, nil
}

// endRestingDevice beëindigt alle sessies van een toestel in rust. freed is
// alleen waar als er daarna geen levende sessie van dat toestel meer is.
//
// De rust wordt opnieuw getoetst op het moment van schrijven: eerst in het
// geheugen, dan op last_used_at in de rij zelf. Een rij die een ander
// vergrendeld houdt (een verlenging die net loopt) wordt overgeslagen en blijft
// dus leven; het toestel is dan niet vrijgemaakt.
func (s *Store) endRestingDevice(ctx context.Context, tx pgx.Tx, device *streamDevice, now time.Time) (freed bool, revoked []id.ID, err error) {
	ids := make([]id.ID, 0, len(device.keys))
	for _, key := range device.keys {
		if seen, ok := s.streamUse.Last(key.id); ok && now.Sub(seen) < StreamRestAfter {
			return false, nil, nil
		}
		ids = append(ids, key.id)
	}
	threshold := now.Add(-StreamRestAfter)
	rows, err := tx.Query(ctx, `
		UPDATE stream_sessions SET revoked_at = $2
		WHERE id IN (
			SELECT id FROM stream_sessions
			WHERE id = ANY($1) AND revoked_at IS NULL AND coalesce(last_used_at, created_at) <= $3
			FOR UPDATE SKIP LOCKED)
		RETURNING id`, ids, now, threshold)
	if err != nil {
		return false, nil, err
	}
	revoked, err = pgx.CollectRows(rows, pgx.RowTo[id.ID])
	if err != nil {
		return false, nil, err
	}
	var alive int
	if err := tx.QueryRow(ctx,
		`SELECT count(*) FROM stream_sessions WHERE id = ANY($1) AND revoked_at IS NULL AND expires_at > $2`,
		ids, now).Scan(&alive); err != nil {
		return false, nil, err
	}
	return alive == 0, revoked, nil
}

// replaceOwnKeys beëindigt need sessies van het eigen toestel, de langst
// ongebruikte eerst. Een vergrendelde sessie wordt overgeslagen en de volgende
// genomen; zijn ze allemaal vergrendeld, dan volgen een paar korte herhalingen.
// Een verlenging houdt zo'n rij maar heel kort vast.
func (s *Store) replaceOwnKeys(ctx context.Context, tx pgx.Tx, own *streamDevice, need int, now time.Time) ([]id.ID, error) {
	keys := append([]streamKey(nil), own.keys...)
	sort.Slice(keys, func(i, j int) bool { return keys[i].lastUse.Before(keys[j].lastUse) })

	done := map[id.ID]bool{}
	var replaced []id.ID
	for round := 0; round < 5 && len(replaced) < need; round++ {
		if round > 0 {
			select {
			case <-ctx.Done():
				return replaced, ctx.Err()
			case <-time.After(20 * time.Millisecond):
			}
		}
		for _, key := range keys {
			if len(replaced) >= need {
				break
			}
			if done[key.id] {
				continue
			}
			tag, err := tx.Exec(ctx, `
				UPDATE stream_sessions SET revoked_at = $2
				WHERE id IN (
					SELECT id FROM stream_sessions WHERE id = $1 AND revoked_at IS NULL
					FOR UPDATE SKIP LOCKED)`, key.id, now)
			if err != nil {
				return replaced, err
			}
			if tag.RowsAffected() > 0 {
				done[key.id] = true
				replaced = append(replaced, key.id)
				continue
			}
			// Niets geraakt: vergrendeld, of intussen al weg. Alleen het
			// tweede telt als plaats.
			var alive bool
			if err := tx.QueryRow(ctx,
				`SELECT EXISTS (SELECT 1 FROM stream_sessions WHERE id = $1 AND revoked_at IS NULL AND expires_at > $2)`,
				key.id, now).Scan(&alive); err != nil {
				return replaced, err
			}
			if !alive {
				done[key.id] = true
				replaced = append(replaced, key.id)
			}
		}
	}
	return replaced, nil
}

// PurgeStreamSessions verwijdert de browserstreamsessies die nooit meer iets
// kunnen openen: verlopen of ingetrokken. CreateStreamSession ruimt alleen op voor
// het subject dat een nieuwe opent, dus wie niet meer kijkt laat zijn rijen anders
// voorgoed staan. VerifyStreamSession en het stroomoverzicht lezen ze niet, en een
// verdwenen rij is dezelfde weigering als een verlopen rij. Geeft het aantal.
func (s *Store) PurgeStreamSessions(ctx context.Context, now time.Time) (int64, error) {
	rows, err := s.pool.Query(ctx,
		`DELETE FROM stream_sessions WHERE expires_at <= $1 OR revoked_at IS NOT NULL RETURNING id`, now)
	if err != nil {
		return 0, fmt.Errorf("streamsessies opruimen: %w", err)
	}
	gone, err := pgx.CollectRows(rows, pgx.RowTo[id.ID])
	if err != nil {
		return 0, fmt.Errorf("streamsessies opruimen: %w", err)
	}
	s.streamUse.Forget(gone...)
	s.streamUse.purge(now)
	return int64(len(gone)), nil
}

// VerifyStreamSession controleert de vijf dingen uit DEC-051 en DEC-123 die
// zonder een onafhankelijk bekend subject te toetsen zijn: de sessie bestaat,
// het geheim klopt in een constant-time vergelijking, de binding aan de versie
// klopt, hij is niet verlopen of ingetrokken, en de auth-sessie (DEC-123)
// waarvan hij is uitgegeven is dat evenmin. Geeft bij succes het subject
// terug waaraan de sessie gebonden is.
//
// De laatste toets was tot deze fix afwezig: CreateStreamSession draagt
// stream_sessions.session_id juist opdat intrekking van de auth-sessie deze
// browserstreamsessie meeneemt, maar die FK werd hier nooit gelezen. Zonder
// de LEFT JOIN bleef een browserstream geldig nadat de sessie waaruit hij
// ontstond was ingetrokken. Vandaag zet nog niets sessions.revoked_at (DEC-124
// levert dat pas), dus dit gat is nu latent; het moet dicht staan voordat er
// een intrekkingspad bijkomt. session_id is nullable (bestaande rijen droegen
// nooit een sessie, migratie 0007-stap 5), dus de LEFT JOIN en niet een INNER
// JOIN: een rij zonder sessie faalt niet op de afwezigheid van wat hij nooit
// had.
//
// Er is bewust geen subject-parameter om tegen te vergelijken: deze aanvraag
// draagt geen bearer-token (het is de cookie-only browserstreamsessie uit
// DEC-051), dus er bestaat geen onafhankelijk geverifieerde identiteit om de
// gevalideerde rij tegen te leggen — in tegenstelling tot een accesstoken of
// streamtoken, die claims.Subject dragen en zichzelf ondertekenen. De
// gevalideerde rij is hier het enige gezaghebbende antwoord op "wie is dit",
// en het teruggegeven subject is wat de aanroeper gebruikt om de
// bibliotheekrechten opnieuw te toetsen op het aanvraagpad, niet alleen bij
// het minten (DEC-126, hoofdstuk 16.4 regel 9). Een subject dat de aanroeper
// zelf aandraagt zou hier niets bewijzen: iedereen kan een uuid verzinnen.
//
// Het geheim staat niet in de database; er staat een SHA-256 van, net als bij een
// refreshtoken. Een databasedump levert dus geen speelbare sessies op.
//
// Naast het subject komt de auth-sessie mee waaraan deze browserstreamsessie
// hangt. Die is nodig op het streampad: copyRange raadpleegt per blok het
// intrekkingsregister (DEC-120), en zonder die sid zou een lopende
// browserstream de enige van de drie credentials zijn die een intrekking pas
// bij de volgende aanvraag ziet. Nil-sid (een rij van vóór migratie 0007) geeft
// id.Nil, en het register kent die nooit.
func (s *Store) VerifyStreamSession(ctx context.Context, sessionID id.ID, secret string, versionID id.ID, now time.Time) (id.ID, id.ID, error) {
	var storedHash []byte
	var storedSubject id.ID
	var storedVersion id.ID
	var expiresAt time.Time
	var revokedAt *time.Time
	var authSessionRevokedAt *time.Time
	var authSessionID *id.ID

	err := s.pool.QueryRow(ctx, `
		SELECT ss.secret_hash, ss.subject, ss.version_id, ss.expires_at, ss.revoked_at, s.revoked_at, ss.session_id
		FROM stream_sessions ss
		LEFT JOIN sessions s ON s.id = ss.session_id
		WHERE ss.id = $1`, sessionID).
		Scan(&storedHash, &storedSubject, &storedVersion, &expiresAt, &revokedAt, &authSessionRevokedAt, &authSessionID)
	if errors.Is(err, pgx.ErrNoRows) {
		return id.Nil, id.Nil, ErrStreamSessionInvalid
	}
	if err != nil {
		return id.Nil, id.Nil, err
	}

	// De geheimvergelijking gaat als eerste en altijd, ook wanneer een van de
	// andere velden al niet klopt. Vroeg uitstappen zou het verschil tussen "de
	// sessie bestaat, het geheim niet" en "de sessie bestaat niet" meetbaar maken
	// in de tijd.
	ok := subtle.ConstantTimeCompare(storedHash, HashOpaque(secret)) == 1
	if !ok || storedVersion != versionID || revokedAt != nil || authSessionRevokedAt != nil || !now.Before(expiresAt) {
		return id.Nil, id.Nil, ErrStreamSessionInvalid
	}
	authSid := id.Nil
	if authSessionID != nil {
		authSid = *authSessionID
	}
	return storedSubject, authSid, nil
}

// TouchStreamSession verlengt één sessie en zet alleen die ene opnieuw.
//
// Verlengen per sessie is de reden dat het model werkt: twee gelijktijdige
// streams roteren onafhankelijk, en het verlengen van de een raakt de ander niet.
//
// De verlenging beslist. Raakt ze geen rij, dan is de sessie intussen beëindigd
// en is touched onwaar; de aanroeper weigert dan de aanvraag. Het beëindigen om
// plaats te maken schrijft dezelfde rij, dus de database zet de twee achter
// elkaar. Een databasefout is iets anders dan geen rij en komt als err terug.
func (s *Store) TouchStreamSession(ctx context.Context, sessionID id.ID, ttl time.Duration, now time.Time) (expires time.Time, touched bool, err error) {
	expires = now.Add(ttl)
	tag, err := s.pool.Exec(ctx,
		`UPDATE stream_sessions SET expires_at = $2, last_used_at = $3
		 WHERE id = $1 AND revoked_at IS NULL`, sessionID, expires, now)
	if err != nil {
		return expires, false, err
	}
	return expires, tag.RowsAffected() > 0, nil
}

// BeforeStreamMakeRoom zet een functie die tussen de telling en het beëindigen
// van rustende toestellen loopt. Alleen voor tests.
func (s *Store) BeforeStreamMakeRoom(f func()) { s.beforeStreamMakeRoom = f }

// StreamUse geeft het register van het laatste gebruik per streamsessie.
func (s *Store) StreamUse() *StreamUse { return s.streamUse }

// EndOwnStreamSession beëindigt een sessie alleen als hij actief is, bij dit
// subject hoort en vanuit deze login-sessie is geopend. De drie voorwaarden
// staan in de schrijfactie zelf: een vreemde sessie en een die niet bestaat
// volgen hetzelfde pad, één schrijfactie die niets raakt.
func (s *Store) EndOwnStreamSession(ctx context.Context, sessionID id.ID, subject id.ID, sid id.ID, now time.Time) error {
	tag, err := s.pool.Exec(ctx,
		`UPDATE stream_sessions SET revoked_at = $4
		 WHERE id = $1 AND subject = $2 AND session_id = $3 AND revoked_at IS NULL AND expires_at > $4`,
		sessionID, subject, sid, now)
	if err != nil {
		return err
	}
	if tag.RowsAffected() > 0 {
		s.streamUse.Forget(sessionID)
	}
	return nil
}

// RevokeStreamSession sluit één sessie op id, zonder te kijken van wie hij is.
// Niet voor een route die een client aanroept; daarvoor is EndOwnStreamSession.
func (s *Store) RevokeStreamSession(ctx context.Context, sessionID id.ID, now time.Time) error {
	_, err := s.pool.Exec(ctx,
		`UPDATE stream_sessions SET revoked_at = $2 WHERE id = $1 AND revoked_at IS NULL`,
		sessionID, now)
	if err == nil {
		s.streamUse.Forget(sessionID)
	}
	return err
}

// ActiveStreamSessions telt de sessies die nu open staan. Voor tests; de
// foutdetails bij een weigering komen uit de telling van CreateStreamSession.
func (s *Store) ActiveStreamSessions(ctx context.Context, subject id.ID, now time.Time) (int, error) {
	var n int
	err := s.pool.QueryRow(ctx,
		`SELECT count(*) FROM stream_sessions WHERE subject = $1 AND revoked_at IS NULL AND expires_at > $2`,
		subject, now).Scan(&n)
	return n, err
}
