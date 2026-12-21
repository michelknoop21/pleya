package auth

import (
	"context"
	"crypto/sha256"
	"crypto/subtle"
	"errors"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5"

	"github.com/edde746/plezy/pleya_server/internal/id"
)

// RefreshOutcome zegt wat er met een aangeboden refreshtoken gebeurde.
type RefreshOutcome int

// RefreshWrite zegt wat voor rij er geschreven gaat worden.
type RefreshWrite int

const (
	// RefreshWriteRotation: de kop van de keten roteert.
	RefreshWriteRotation RefreshWrite = iota
	// RefreshWriteReplay: een al ingetrokken token krijgt een nieuwe kop.
	RefreshWriteReplay
)

const (
	// RefreshUnknown: dit token is nooit uitgegeven of al opgeruimd.
	RefreshUnknown RefreshOutcome = iota
	// RefreshReused: dit token is al eerder gebruikt of ingetrokken. De hele
	// keten gaat dan om, want een van de twee partijen die het nu draagt is de
	// aanvaller en welke dat is valt niet vast te stellen.
	RefreshReused
	// RefreshExpired: het token bestond maar is verlopen.
	RefreshExpired
	// RefreshOK: het token is geldig en zojuist ingetrokken.
	RefreshOK
	// RefreshReplayed: dit token is net geroteerd, maar zijn opvolger is nooit
	// gebruikt. Dat is de vingerafdruk van een verloren antwoord, niet van een
	// aanvaller: wie het antwoord wél ontving zou de opvolger uitgeven, niet
	// het oude token. De nooit-geziene opvolger wordt ingetrokken en de
	// aanvrager krijgt een verse rotatie.
	RefreshReplayed
	// RefreshSessionRevoked: het token zelf was nog geldig, maar de sessie
	// waarbij het hoort is ingetrokken (DEC-123). Vóór stap 6 (het
	// intrekkingsendpoint) kan dit nog niet voorkomen; de controle hoort in
	// dezelfde commit als het schema thuis, niet in een opruimronde erna.
	RefreshSessionRevoked
	// RefreshWriteLimited: deze aanbieding zou een rij schrijven en de aanroeper
	// weigerde dat. Er is niets veranderd: het token geldt nog en een latere
	// poging gaat verder waar deze was.
	RefreshWriteLimited
)

// RefreshReplayVia zegt langs welke weg een herhaling bediend is. Alleen voor het log
// en voor tests: de client ziet er niets van.
type RefreshReplayVia int

const (
	// RefreshReplayNone: de uitkomst is geen herhaling.
	RefreshReplayNone RefreshReplayVia = iota
	// RefreshReplayGrace: binnen het respijt, of de ene aanbieding van een vervangen,
	// nooit aangeboden token (DEC-117 en DEC-191).
	RefreshReplayGrace
	// RefreshReplayAttempt: buiten het respijt, op het bewijs van het pogingskenmerk
	// (DEC-204, refresh-pogingskenmerk).
	RefreshReplayAttempt
)

// RefreshRotation is wat een rotatie naast de tokens meekrijgt.
type RefreshRotation struct {
	// AttemptHash is HashRefreshAttempt van het attempt_id uit de aanvraag, of nil
	// als de aanvraag er geen droeg. Nooit het kenmerk zelf.
	AttemptHash []byte
	// AllowWrite beslist vlak voordat een rotatie of herhaling schrijft, zie
	// RotateRefreshTokenGated. nil laat alles toe.
	AllowWrite func(userID id.ID, write RefreshWrite) bool
}

// RefreshResult is de uitkomst van RotateRefreshTokenWith.
type RefreshResult struct {
	Outcome   RefreshOutcome
	SessionID id.ID
	UserID    id.ID
	// ReplayVia is alleen gezet bij RefreshReplayed.
	ReplayVia RefreshReplayVia
}

// refreshAttemptDomain scheidt de hash van een pogingskenmerk van die van een token.
// Zonder dit voorvoegsel is de hash van een kenmerk dezelfde bytes als de token_hash
// van een token met die tekst, en dan zegt een kolom iets over de andere.
const refreshAttemptDomain = "pleya-refresh-attempt-v1\x00"

// HashRefreshAttempt is wat de server van een attempt_id bewaart en vergelijkt.
func HashRefreshAttempt(attemptID string) []byte {
	sum := sha256.Sum256([]byte(refreshAttemptDomain + attemptID))
	return sum[:]
}

// RefreshTokenSession zegt bij welke sessie een aangeboden token hoort, ook als
// het al gebruikt of verlopen is, en of het al ingetrokken is. Alleen lezen: de
// limiter vraagt dit vóór de rotatie (S15.1), en een geweigerde aanvraag hoort
// geen rij te raken. known is false voor een onbekend token en voor een
// historische rij zonder sessie.
func (s *Store) RefreshTokenSession(ctx context.Context, hash []byte) (sessionID id.ID, used, known bool, err error) {
	var sid *id.ID
	err = s.pool.QueryRow(ctx,
		`SELECT session_id, revoked_at IS NOT NULL FROM auth_refresh_tokens WHERE token_hash = $1`, hash).Scan(&sid, &used)
	if errors.Is(err, pgx.ErrNoRows) {
		return id.Nil, false, false, nil
	}
	if err != nil {
		return id.Nil, false, false, fmt.Errorf("sessie van refreshtoken lezen: %w", err)
	}
	if sid == nil {
		return id.Nil, false, false, nil
	}
	return *sid, used, true, nil
}

// RotateRefreshToken wisselt een refreshtoken in.
//
// Het oude vervalt onmiddellijk en het nieuwe komt ervoor in de plaats, in
// dezelfde transactie, met replaced_by als wijzer naar de opvolger. Komt een
// al gebruikt token terug, dan zijn er twee gevallen. Is de opvolger nooit
// gebruikt en ligt de rotatie korter dan [grace] terug, dan is dit de
// herhaling van een antwoord dat de client nooit bereikte: de intrekking van
// dat antwoord is voor beide partijen onzichtbaar geweest, dus de
// nooit-geziene opvolger gaat eruit en de aanvrager krijgt een verse rotatie
// (RefreshReplayed). Alles daarbuiten — een gebruikte opvolger, of een
// herhaling buiten het venster — trekt de refreshketens van DIE SESSIE in
// (DEC-123): sessie-scoped sinds PS-9, want zonder apparaatkolom zou
// hergebruik door één toestel elk toestel van dezelfde gebruiker uitloggen.
//
// Het venster rekt niet op: herhalingen schuiven revoked_at van het oude token
// niet op, dus ze zijn alleen mogelijk binnen [grace] van de rotatie zelf.
//
// Een opvolger die zo'n herhaling verving is een geval apart. Zijn antwoord kan nog
// onderweg zijn en na dat van de herhaling aankomen, en dan is hij wat de browser
// overhoudt. Hij is nooit aangeboden, dus zijn eerste aanbieding telt zolang de keten
// niet verder is als een herhaling, ook na het venster. Dat is de enige keer dat
// revoked_at nog verschuift: superseded_at blijft staan, en revoked_at = superseded_at
// betekent dus "nooit aangeboden". Vanaf die aanbieding loopt zijn eigen [grace], één
// keer, zodat twee tabbladen die hem samen aanbieden elkaar niet uitloggen. Die
// uitzondering geldt één generatie: wat ervoor wijkt krijgt geen markering en geen
// wijzer, ook bij een herhaling binnen dat tweede venster, en wie dat daarna aanbiedt
// is een tweede houder. Twee houders die om en om roteren komen zo in hun tweede beurt
// op RefreshReused uit, hoe snel ze ook wisselen. Is de keten wel verder, dan draagt
// iemand anders de sessie, en dat is hetzelfde signaal.
//
// Geeft naast de uitkomst de sid en de gebruiker van de sessie terug waarbij
// dit token hoort, zodat de aanroeper het volgende accesstoken met dezelfde
// sid kan minten. Bij RefreshReused komt alleen de sid terug, zodat de
// aanroeper ook reeds uitgegeven credentials onmiddellijk kan intrekken.
func (s *Store) RotateRefreshToken(ctx context.Context, oldHash, newHash []byte, newExpires, now time.Time, grace time.Duration) (RefreshOutcome, id.ID, id.ID, error) {
	return s.RotateRefreshTokenGated(ctx, oldHash, newHash, newExpires, now, grace, nil)
}

// RotateRefreshTokenGated is RotateRefreshToken met een grens op wat er geschreven
// wordt. allowWrite krijgt de gebruiker van de sessie en het soort rij, en beslist
// vlak voordat een rotatie of herhaling schrijft; geeft hij false, dan is de uitkomst
// RefreshWriteLimited en is er niets veranderd.
//
// Hij staat hier en niet vóór de transactie, omdat alleen de transactie weet wat er
// gebeurt. Hergebruik van een token met een gebruikte opvolger voegt niets toe en
// vraagt het dus niet. Een geweigerde herhaling blijft 429 zolang de grens op is. Is
// dan het respijt om, dan is een gewoon token hergebruik en sluit het de sessie, ook
// als alleen het antwoord verloren was. Een vervangen, nooit aangeboden token heeft
// geen respijt en houdt 429 tot er weer ruimte is.
func (s *Store) RotateRefreshTokenGated(ctx context.Context, oldHash, newHash []byte, newExpires, now time.Time, grace time.Duration, allowWrite func(userID id.ID, write RefreshWrite) bool) (RefreshOutcome, id.ID, id.ID, error) {
	res, err := s.RotateRefreshTokenWith(ctx, oldHash, newHash, newExpires, now, grace, RefreshRotation{AllowWrite: allowWrite})
	return res.Outcome, res.SessionID, res.UserID, err
}

// RotateRefreshTokenWith is RotateRefreshTokenGated met het pogingskenmerk van de
// aanvraag erbij (DEC-204, refresh-pogingskenmerk).
//
// Het respijt is een tijdvenster en helpt dus alleen wie snel terugkomt. Een toestel
// dat in slaap viel terwijl het antwoord onderweg was, komt uren later terug met het
// oude token, en dat was hergebruik. Draagt de aanvraag een kenmerk, dan bewaart de
// rotatie de hash ervan op het token dat week (rotation_attempt_hash). Komt dat token
// later terug met hetzelfde kenmerk, dan is het dezelfde poging: is zijn opvolger
// nooit aangeboden, de sessie niet ingetrokken en het token zelf niet verlopen, dan
// krijgt de aanvrager een verse rotatie, ook na uren of dagen. Wie alleen het oude
// token heeft, heeft het kenmerk niet en valt op precies het gedrag van vroeger uit.
//
// Drie grenzen, en geen ervan is een tijdvenster:
//
//   - Het respijt gaat voor. Binnen [grace] loopt een herhaling zoals altijd, met of
//     zonder kenmerk. Het kenmerk telt pas daarbuiten.
//   - De opvolger die voor zo'n herhaling wijkt krijgt GEEN superseded_at en geen
//     wijzer, anders dan binnen het respijt (DEC-191). Die uitzondering is er voor twee
//     tabbladen die tegelijk verversen, en dat bestaat niet op dit pad: het kenmerk
//     hoort bij één poging van één toestel. Zonder deze grens maakt elke aanbieding van
//     oud token plus kenmerk een reserve met een eigen gratis herhaling, de hele
//     levensduur van het oude token lang. Nu is elk token dat zo wijkt gewoon dood, en
//     wie het daarna aanbiedt is een tweede houder: RefreshReused.
//   - De hash blijft op het oude token staan. Raakt het antwoord op de herhaling ook
//     kwijt, dan kan dezelfde poging nog eens. Zodra iemand een uitgegeven opvolger
//     aanbiedt, is de wijzer van het oude token een gebruikt token en is het voorbij.
func (s *Store) RotateRefreshTokenWith(ctx context.Context, oldHash, newHash []byte, newExpires, now time.Time, grace time.Duration, opts RefreshRotation) (RefreshResult, error) {
	var via RefreshReplayVia
	outcome, sid, uid, err := s.rotateRefreshToken(ctx, oldHash, newHash, newExpires, now, grace, opts, &via)
	if outcome != RefreshReplayed {
		via = RefreshReplayNone
	}
	return RefreshResult{Outcome: outcome, SessionID: sid, UserID: uid, ReplayVia: via}, err
}

func (s *Store) rotateRefreshToken(ctx context.Context, oldHash, newHash []byte, newExpires, now time.Time, grace time.Duration, opts RefreshRotation, via *RefreshReplayVia) (RefreshOutcome, id.ID, id.ID, error) {
	allowWrite := opts.AllowWrite
	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return RefreshUnknown, id.Nil, id.Nil, err
	}
	defer func() { _ = tx.Rollback(ctx) }()

	if err := lockSessionOfRefreshToken(ctx, tx, oldHash); err != nil {
		return RefreshUnknown, id.Nil, id.Nil, err
	}

	var expiresAt time.Time
	var revokedAt *time.Time
	var replacedBy []byte
	var sessionID *id.ID
	var sessionRevokedAt *time.Time
	var userID *id.ID
	var supersededAt *time.Time
	var attemptHash []byte
	err = tx.QueryRow(ctx, `
		SELECT rt.expires_at, rt.revoked_at, rt.replaced_by, rt.session_id, s.revoked_at, s.user_id, rt.superseded_at, rt.rotation_attempt_hash
		FROM auth_refresh_tokens rt
		LEFT JOIN sessions s ON s.id = rt.session_id
		WHERE rt.token_hash = $1
		FOR UPDATE OF rt`,
		oldHash).Scan(&expiresAt, &revokedAt, &replacedBy, &sessionID, &sessionRevokedAt, &userID, &supersededAt, &attemptHash)
	if errors.Is(err, pgx.ErrNoRows) {
		return RefreshUnknown, id.Nil, id.Nil, nil
	}
	if err != nil {
		return RefreshUnknown, id.Nil, id.Nil, fmt.Errorf("refreshtoken lezen: %w", err)
	}

	if revokedAt != nil {
		onceSuperseded := supersededAt != nil && sessionRevokedAt == nil
		neverPresented := onceSuperseded && revokedAt.Equal(*supersededAt)
		if neverPresented && now.After(expiresAt) {
			return RefreshExpired, id.Nil, id.Nil, nil
		}
		if replacedBy != nil && (neverPresented || (grace > 0 && now.Sub(*revokedAt) <= grace)) {
			outcome, sid, uid, err := s.replayLostRotation(ctx, tx, oldHash, replacedBy, newHash, newExpires, now, sessionID, onceSuperseded, allowWrite)
			if err != nil || outcome == RefreshReplayed || outcome == RefreshWriteLimited {
				*via = RefreshReplayGrace
				return outcome, sid, uid, err
			}
			// De opvolger blijkt wél gebruikt: door naar de intrekking.
		} else if replacedBy != nil && sameRefreshAttempt(attemptHash, opts.AttemptHash) &&
			sessionRevokedAt == nil && !now.After(expiresAt) {
			// Dezelfde poging, buiten het respijt (DEC-204, refresh-pogingskenmerk). De
			// opvolger wijkt zonder markering en zonder wijzer, alsof het aangeboden
			// token zelf al vervangen was: zie RotateRefreshTokenWith. Een ingetrokken
			// sessie komt hier niet langs, ook niet als haar tokens om welke reden dan
			// ook nog open stonden, en een verlopen token koopt geen nieuwe looptijd.
			outcome, sid, uid, err := s.replayLostRotation(ctx, tx, oldHash, replacedBy, newHash, newExpires, now, sessionID, true, allowWrite)
			if err != nil || outcome == RefreshReplayed || outcome == RefreshWriteLimited {
				*via = RefreshReplayAttempt
				return outcome, sid, uid, err
			}
			// De opvolger is aangeboden, ingetrokken of doorgeroteerd: het antwoord
			// kwam dus wél aan, en dit is hergebruik met of zonder kenmerk.
		}
		// Een historische rij van vóór migratie 0007 kan nog session_id NULL dragen,
		// en dan is "dezelfde sessie" ook NULL = NULL. Die vorm kan de index op
		// session_id niet gebruiken, dus hij is alleen voor dat geval.
		revokeChain := `UPDATE auth_refresh_tokens SET revoked_at = $1 WHERE revoked_at IS NULL AND session_id = $2`
		if sessionID == nil {
			revokeChain = `UPDATE auth_refresh_tokens SET revoked_at = $1 WHERE revoked_at IS NULL AND session_id IS NOT DISTINCT FROM $2`
		}
		if _, err := tx.Exec(ctx, revokeChain, now, sessionID); err != nil {
			return RefreshUnknown, id.Nil, id.Nil, err
		}
		if sessionID != nil {
			if _, err := tx.Exec(ctx, `
				UPDATE sessions SET revoked_at = $1
				WHERE id = $2 AND revoked_at IS NULL`, now, *sessionID); err != nil {
				return RefreshUnknown, id.Nil, id.Nil, fmt.Errorf("sessie na refreshtokenhergebruik intrekken: %w", err)
			}
			if _, err := tx.Exec(ctx, `
				UPDATE stream_sessions SET revoked_at = $1
				WHERE session_id = $2 AND revoked_at IS NULL`, now, *sessionID); err != nil {
				return RefreshUnknown, id.Nil, id.Nil, fmt.Errorf("streamsessies na refreshtokenhergebruik intrekken: %w", err)
			}
		}
		if err := tx.Commit(ctx); err != nil {
			return RefreshUnknown, id.Nil, id.Nil, err
		}
		if sessionID != nil {
			return RefreshReused, *sessionID, id.Nil, nil
		}
		return RefreshReused, id.Nil, id.Nil, nil
	}
	if now.After(expiresAt) {
		return RefreshExpired, id.Nil, id.Nil, nil
	}
	if sessionRevokedAt != nil {
		return RefreshSessionRevoked, id.Nil, id.Nil, nil
	}
	if sessionID == nil || userID == nil {
		return RefreshUnknown, id.Nil, id.Nil, fmt.Errorf("refreshtoken zonder sessie kan niet roteren")
	}
	if allowWrite != nil && !allowWrite(*userID, RefreshWriteRotation) {
		return RefreshWriteLimited, id.Nil, id.Nil, nil
	}

	// Het kenmerk van deze rotatie gaat op het token dat wijkt, in dezelfde transactie.
	// nil blijft NULL: een rotatie zonder kenmerk is later niet te herhalen.
	if _, err := tx.Exec(ctx,
		`UPDATE auth_refresh_tokens SET revoked_at = $1, rotation_attempt_hash = $3 WHERE token_hash = $2`, now, oldHash, opts.AttemptHash); err != nil {
		return RefreshUnknown, id.Nil, id.Nil, err
	}
	if _, err := tx.Exec(ctx,
		`INSERT INTO auth_refresh_tokens (token_hash, expires_at, session_id) VALUES ($1, $2, $3)`,
		newHash, newExpires, *sessionID); err != nil {
		return RefreshUnknown, id.Nil, id.Nil, err
	}
	if _, err := tx.Exec(ctx,
		`UPDATE auth_refresh_tokens SET replaced_by = $1 WHERE token_hash = $2`, newHash, oldHash); err != nil {
		return RefreshUnknown, id.Nil, id.Nil, err
	}
	if _, err := tx.Exec(ctx,
		`UPDATE sessions SET last_seen_at = $1 WHERE id = $2`, now, *sessionID); err != nil {
		return RefreshUnknown, id.Nil, id.Nil, err
	}
	if err := tx.Commit(ctx); err != nil {
		return RefreshUnknown, id.Nil, id.Nil, err
	}
	return RefreshOK, *sessionID, *userID, nil
}

// sameRefreshAttempt zegt of de aanvraag het kenmerk draagt waarmee dit token
// roteerde. Een rij zonder hash of een aanvraag zonder kenmerk is nooit gelijk, en de
// vergelijking kost even lang waar de bytes ook verschillen.
func sameRefreshAttempt(stored, presented []byte) bool {
	if len(stored) == 0 || len(presented) == 0 {
		return false
	}
	return subtle.ConstantTimeCompare(stored, presented) == 1
}

// lockSessionOfRefreshToken neemt de rij van de sessie, vóór welke tokenrij dan ook.
//
// Een rotatie raakt meer dan het aangeboden token: de kop, en bij een herhaling alles
// wat naar de kop wijst. Twee tokens met dezelfde kop hielden zo elk hun eigen rij vast
// en wachtten op die van de ander, en RevokeSession, de sessieopruiming en
// RevokeAllSessions nemen eerst de sessie en dan de tokens, dus een afmelding tijdens een
// rotatie liep andersom. Elk van die gevallen was een deadlock, en dus een 500 na een
// seconde wachten. Met de sessie eerst geldt overal dezelfde volgorde, en lopen rotaties
// van één sessie achter elkaar. FOR NO KEY UPDATE is wat UPDATE sessions zelf ook neemt:
// een foreign key naar de sessie wacht er niet op.
//
// De subquery leest zonder slot, en dat kan: session_id van een token verandert nooit. Een
// onbekend token of een historische rij zonder sessie neemt geen slot.
func lockSessionOfRefreshToken(ctx context.Context, tx pgx.Tx, hash []byte) error {
	if _, err := tx.Exec(ctx, `
		SELECT 1 FROM sessions
		WHERE id = (SELECT session_id FROM auth_refresh_tokens WHERE token_hash = $1)
		FOR NO KEY UPDATE`, hash); err != nil {
		return fmt.Errorf("sessie van refreshtoken vergrendelen: %w", err)
	}
	return nil
}

// replayLostRotation handelt de herhaling van een verloren rotatie-antwoord af.
//
// De server bewaart alleen hashes, dus de opvolger die de client nooit zag is
// niet opnieuw uit te geven: hij wordt ingetrokken en [newHash] komt ervoor in
// de plaats. Alles wat naar de opvolger wees wijst daarna naar [newHash], en de
// opvolger zelf ook, zodat een volgende herhaling herkenbaar blijft, van welk
// token die ook komt. Zo wijst een vervangen token altijd naar de kop zolang
// niemand de keten echt voortzet. Geeft (RefreshReused, ...) zonder te committen
// wanneer de opvolger wél gebruikt blijkt; de aanroeper beslist dan verder.
//
// Komt de herhaling van een token dat zelf vervangen was ([presentedSuperseded]),
// dan was de race al voorbij en is de opvolger geen antwoord dat nog onderweg kan
// zijn. Hij krijgt dan geen superseded_at en geen replaced_by: zonder die twee valt
// zijn aanbieding op hergebruik uit, ook binnen het respijt. Anders maakt elke
// herhaling een nieuw token met een eigen uitzondering, en dat houdt twee houders
// eindeloos in de lucht.
//
// Een herhaling op het pogingskenmerk geeft [presentedSuperseded] ook mee, om dezelfde
// reden: buiten het respijt is er geen tweede tabblad waarvan het antwoord nog onderweg
// kan zijn (DEC-204, refresh-pogingskenmerk).
func (s *Store) replayLostRotation(ctx context.Context, tx pgx.Tx, oldHash, successorHash, newHash []byte, newExpires, now time.Time, sessionID *id.ID, presentedSuperseded bool, allowWrite func(userID id.ID, write RefreshWrite) bool) (RefreshOutcome, id.ID, id.ID, error) {
	var succRevoked *time.Time
	var succReplaced []byte
	var userID *id.ID
	err := tx.QueryRow(ctx, `
		SELECT rt.revoked_at, rt.replaced_by, s.user_id
		FROM auth_refresh_tokens rt
		LEFT JOIN sessions s ON s.id = rt.session_id
		WHERE rt.token_hash = $1
		FOR UPDATE OF rt`,
		successorHash).Scan(&succRevoked, &succReplaced, &userID)
	if errors.Is(err, pgx.ErrNoRows) {
		return RefreshReused, id.Nil, id.Nil, nil
	}
	if err != nil {
		return RefreshUnknown, id.Nil, id.Nil, fmt.Errorf("opvolger lezen: %w", err)
	}
	// Een ingetrokken of doorgeroteerde opvolger is bij de client aangekomen,
	// dus het oude token in deze aanvraag is echt hergebruik.
	if succRevoked != nil || succReplaced != nil {
		return RefreshReused, id.Nil, id.Nil, nil
	}
	if sessionID == nil || userID == nil {
		return RefreshUnknown, id.Nil, id.Nil, fmt.Errorf("refreshtoken zonder sessie kan niet herhalen")
	}
	if allowWrite != nil && !allowWrite(*userID, RefreshWriteReplay) {
		return RefreshWriteLimited, id.Nil, id.Nil, nil
	}

	var supersededAt *time.Time
	if !presentedSuperseded {
		supersededAt = &now
	}
	if _, err := tx.Exec(ctx,
		`UPDATE auth_refresh_tokens SET revoked_at = $1, superseded_at = $2 WHERE token_hash = $3`, now, supersededAt, successorHash); err != nil {
		return RefreshUnknown, id.Nil, id.Nil, err
	}
	if _, err := tx.Exec(ctx,
		`INSERT INTO auth_refresh_tokens (token_hash, expires_at, session_id) VALUES ($1, $2, $3)`,
		newHash, newExpires, *sessionID); err != nil {
		return RefreshUnknown, id.Nil, id.Nil, err
	}
	if _, err := tx.Exec(ctx, `
		UPDATE auth_refresh_tokens SET replaced_by = $1
		WHERE replaced_by = $2 OR token_hash = $3 OR (token_hash = $2 AND $4)`, newHash, successorHash, oldHash, !presentedSuperseded); err != nil {
		return RefreshUnknown, id.Nil, id.Nil, err
	}
	// Een pogingskenmerk hoort bij het token in deze aanvraag en bij geen ander. Kwam de
	// herhaling van een ander token dan dat met het kenmerk (het late antwoord van
	// DEC-191), dan heeft de client een uitgegeven opvolger aangeboden en is die poging
	// voorbij. Bleef de hash staan, dan volgde het oude token de kop bij elke herhaling
	// en haalde token plus kenmerk daarna nog een paar op (DEC-204, refresh-pogingskenmerk).
	if _, err := tx.Exec(ctx, `
		UPDATE auth_refresh_tokens SET rotation_attempt_hash = NULL
		WHERE replaced_by = $1 AND token_hash <> $2 AND rotation_attempt_hash IS NOT NULL`, newHash, oldHash); err != nil {
		return RefreshUnknown, id.Nil, id.Nil, err
	}
	// Was het oude token nog nooit aangeboden, dan is dit zijn rotatie en telt het
	// respijt vanaf hier, één keer. superseded_at blijft staan: ging die leeg, dan telde
	// een herhaling hierna als die van een gewoon token, en dan maakt elke herhaling van
	// de actuele kop weer een vervangen token, ook van die van het slachtoffer.
	if _, err := tx.Exec(ctx, `
		UPDATE auth_refresh_tokens SET revoked_at = $1
		WHERE token_hash = $2 AND superseded_at IS NOT NULL AND revoked_at = superseded_at`, now, oldHash); err != nil {
		return RefreshUnknown, id.Nil, id.Nil, err
	}
	if _, err := tx.Exec(ctx,
		`UPDATE sessions SET last_seen_at = $1 WHERE id = $2`, now, *sessionID); err != nil {
		return RefreshUnknown, id.Nil, id.Nil, err
	}
	if err := tx.Commit(ctx); err != nil {
		return RefreshUnknown, id.Nil, id.Nil, err
	}
	return RefreshReplayed, *sessionID, *userID, nil
}
