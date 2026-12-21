package api

import (
	"bytes"
	"context"
	"encoding/hex"
	"encoding/json"
	"math"
	"net"
	"net/http"
	"net/netip"
	"strconv"
	"strings"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/auth"
	"github.com/edde746/plezy/pleya_server/internal/config"
	"github.com/edde746/plezy/pleya_server/internal/id"
)

type refreshRequest struct {
	RefreshToken   string `json:"refresh_token"`
	CredentialMode string `json:"credential_mode"`
	// AttemptID is het pogingskenmerk (DEC-204, refresh-pogingskenmerk). Een eigen
	// type, zodat een afwezig veld iets anders is dan elk veld dat er wél staat: afwezig
	// is het gedrag van vóór het veld, en een lege tekst, null of een getal is kapot.
	AttemptID refreshAttemptField `json:"attempt_id"`
}

// refreshAttemptField onthoudt of attempt_id in de body stond en of het een tekst was.
// null telt als aanwezig en kapot: een client die een ontbrekend kenmerk als null
// stuurt, denkt een herhaalbare rotatie te hebben en heeft die niet.
type refreshAttemptField struct {
	present bool
	text    bool
	value   string
}

func (f *refreshAttemptField) UnmarshalJSON(data []byte) error {
	f.present = true
	f.text = json.Unmarshal(data, &f.value) == nil && !bytes.Equal(bytes.TrimSpace(data), []byte("null"))
	return nil
}

// De grenzen van attempt_id, gelijk aan RefreshRequest in openapi.yaml. 22 tekens
// base64url is 128 bits: daaronder is het kenmerk te raden en is het geen bewijs.
const (
	refreshAttemptMinLength = 22
	refreshAttemptMaxLength = 128
)

// validRefreshAttempt zegt of een attempt_id de vorm uit het contract heeft:
// 22 tot en met 128 tekens uit het base64url-alfabet, zonder opvulling.
func validRefreshAttempt(attempt string) bool {
	if len(attempt) < refreshAttemptMinLength || len(attempt) > refreshAttemptMaxLength {
		return false
	}
	for i := 0; i < len(attempt); i++ {
		c := attempt[i]
		switch {
		case c >= 'A' && c <= 'Z', c >= 'a' && c <= 'z', c >= '0' && c <= '9', c == '-', c == '_':
		default:
			return false
		}
	}
	return true
}

// De redenen in de logregel van een refresh. Machineleesbaar en vast: een regel als
// "session=... reason=reused" zegt welk toestel waarom zijn sessie verloor, zonder
// dat er een token, een hash of een pogingskenmerk in het log komt.
const (
	refreshReasonReplayedGrace   = "replayed_grace"
	refreshReasonReplayedAttempt = "replayed_attempt"
	refreshReasonReused          = "reused"
	refreshReasonExpired         = "expired"
	refreshReasonUnknown         = "unknown"
	refreshReasonSessionRevoked  = "session_revoked"
	refreshReasonRateLimited     = "rate_limited"
	refreshReasonWriteLimited    = "write_limited"
)

// refreshLogSession is de sessie in een logregel van een refresh. Een token dat bij
// geen sessie hoort (verzonnen, opgeruimd of van vóór migratie 0007) geeft een lege
// tekst, zodat het veld er altijd staat en een zoekopdracht niet op zijn afwezigheid
// hoeft te letten.
func refreshLogSession(session id.ID) string {
	if session == id.Nil {
		return ""
	}
	return session.String()
}

func (s *Server) handleRefresh(w http.ResponseWriter, r *http.Request) {
	var req refreshRequest
	if !s.decodeBody(w, r, &req, CodeTokenInvalid) {
		return
	}

	raw := strings.TrimSpace(req.CredentialMode)
	upgrade := raw == credentialModeCookieUpgrade
	if upgrade {
		raw = credentialModeCookie
	}
	mode, ok := s.credentialMode(w, r, raw, CodeTokenInvalid, "")
	if !ok {
		return
	}

	presented := strings.TrimSpace(req.RefreshToken)
	if upgrade {
		// Het token in het lichaam is het credential en het antwoord gaat de cookie
		// in. De aanvraag zegt zelf welke van de twee geldt, dus een oude cookie
		// ernaast is hier niet de dubbelzinnigheid van hieronder.
		if presented == "" {
			writeError(w, s.log, CodeTokenInvalid, "refresh token missing", nil)
			return
		}
	} else if mode == credentialModeCookie {
		// Twee bronnen is geen bron. Wie een token in het lichaam zet én om de
		// cookie vraagt heeft twee credentials en geen manier om te zeggen welk
		// van de twee hij bedoelt, en stilzwijgend kiezen is precies hoe een
		// client per ongeluk het verkeerde blijft roteren.
		if presented != "" {
			writeError(w, s.log, CodeTokenInvalid, "refresh token in both body and cookie", nil)
			return
		}
		cookie, err := r.Cookie(auth.RefreshCookieName)
		if err != nil || strings.TrimSpace(cookie.Value) == "" {
			writeError(w, s.log, CodeTokenInvalid, "refresh cookie missing", nil)
			return
		}
		presented = strings.TrimSpace(cookie.Value)
	} else if presented == "" {
		writeError(w, s.log, CodeTokenInvalid, "refresh token missing", nil)
		return
	}

	// Het pogingskenmerk hoort bij een toestel dat zijn eigen token bewaart. In
	// cookiemodus is er geen aanvrager die een kenmerk naast het credential kan
	// bewaren zonder dat het in script-leesbare opslag komt, en Pleya Web verandert
	// niet. Weigeren gebeurt hier, vóór de limiter en vóór de rotatie: er is dan niets
	// gelezen, niets geschreven en geen cookie gewist.
	var attemptHash []byte
	if req.AttemptID.present {
		if upgrade || mode == credentialModeCookie {
			writeError(w, s.log, CodeTokenInvalid, "attempt id is token mode only", nil)
			return
		}
		if !req.AttemptID.text || !validRefreshAttempt(req.AttemptID.value) {
			writeError(w, s.log, CodeTokenInvalid, "attempt id malformed", nil)
			return
		}
		attemptHash = auth.HashRefreshAttempt(req.AttemptID.value)
	}

	presentedHash := auth.HashOpaque(presented)
	logSession, allowed := s.allowRefresh(w, r, presentedHash)
	if !allowed {
		return
	}

	newToken, newHash, err := auth.NewRefreshToken()
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}

	now := s.now().UTC()
	var writeWait time.Duration
	result, err := s.opts.Auth.RotateRefreshTokenWith(r.Context(),
		presentedHash, newHash, now.Add(s.settings().RefreshTokenTTL()), now,
		s.opts.RefreshGraceWindow, auth.RefreshRotation{
			AttemptHash: attemptHash,
			AllowWrite: func(user id.ID, write auth.RefreshWrite) bool {
				var allowed bool
				allowed, writeWait = s.refreshLimiter.writes.allow(refreshWriteBucket(user, write))
				return allowed
			},
		})
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	outcome, sid, subjectID := result.Outcome, result.SessionID, result.UserID
	if outcome == auth.RefreshWriteLimited {
		// Vóór de regel hieronder: dit is geen afgewezen token, de cookie blijft staan.
		s.writeRefreshLimited(w, "write", writeWait,
			"session", refreshLogSession(logSession), "reason", refreshReasonWriteLimited)
		return
	}

	// Een afgewezen refresh in cookiemodus laat geen dode cookie achter. Zonder
	// deze regel blijft de browser bij elke volgende poging een credential
	// meesturen dat nooit meer werkt, en dan lijkt "opnieuw inloggen" niet te
	// helpen.
	if mode == credentialModeCookie && outcome != auth.RefreshOK && outcome != auth.RefreshReplayed {
		s.clearRefreshCookie(w)
	}

	switch outcome {
	case auth.RefreshReplayed:
		// Meetbaar apart van een gewone rotatie: elke regel hier is een
		// antwoord dat de lijn eerder kwijtraakte, en dat hoort zeldzaam te
		// zijn. De reden zegt langs welke weg: binnen het respijt, of daarbuiten op
		// het pogingskenmerk (DEC-204, refresh-pogingskenmerk).
		if result.ReplayVia == auth.RefreshReplayAttempt {
			s.log.Info("rotatie-antwoord verloren; herhaling op het pogingskenmerk bediend",
				"session", refreshLogSession(sid), "reason", refreshReasonReplayedAttempt)
		} else {
			s.log.Info("rotatie-antwoord verloren; herhaling binnen het respijt bediend",
				"session", refreshLogSession(sid), "reason", refreshReasonReplayedGrace)
		}
	case auth.RefreshReused:
		// De hele keten van DEZE sessie is nu ongeldig (DEC-123, sessie-scoped
		// sinds PS-9). Een van de twee partijen die dit token droeg is de
		// aanvaller, en welke dat is valt niet vast te stellen.
		if sid != id.Nil {
			s.opts.Revocations.Revoke(sid, now)
		}
		s.log.Warn("refreshtoken hergebruikt; de tokens van deze sessie zijn ingetrokken",
			"session", refreshLogSession(logSession), "reason", refreshReasonReused)
		writeError(w, s.log, CodeRefreshTokenReused, "refresh token reused", nil)
		return
	case auth.RefreshSessionRevoked:
		// De rotatie geeft bij deze drie geen sessie terug, en dat blijft zo: de
		// aanroeper mag er niets mee intrekken. Het log leest de sessie die de limiter
		// vóór de rotatie al opzocht.
		s.log.Info("refresh geweigerd; de sessie is ingetrokken",
			"session", refreshLogSession(logSession), "reason", refreshReasonSessionRevoked)
		writeError(w, s.log, CodeTokenInvalid, "session revoked", nil)
		return
	case auth.RefreshExpired:
		s.log.Info("refresh geweigerd; het refreshtoken is verlopen",
			"session", refreshLogSession(logSession), "reason", refreshReasonExpired)
		writeError(w, s.log, CodeTokenInvalid, "refresh token invalid", nil)
		return
	case auth.RefreshUnknown:
		s.log.Info("refresh geweigerd; het refreshtoken is onbekend",
			"session", refreshLogSession(logSession), "reason", refreshReasonUnknown)
		writeError(w, s.log, CodeTokenInvalid, "refresh token invalid", nil)
		return
	}

	// last_seen_at bijwerken hoort hier en niet bij elke aanvraag: een refresh
	// is per toestel de natuurlijke hartslag, en een schrijfronde per GET zou
	// een leesserver in een schrijfserver veranderen voor een veld dat alleen in
	// GET /sessions staat.
	if err := s.opts.Auth.TouchSession(r.Context(), sid, now); err != nil {
		s.log.Warn("last_seen_at bijwerken mislukt", "error", err.Error())
	}

	access, claims, err := s.opts.Signer.Mint(subjectID.String(), sid.String(), auth.TokenAccess, s.settings().AccessTokenTTL(), "")
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}

	s.writeTokenPair(w, r, mode, access, newToken, (claims.ExpiresAt-claims.IssuedAt)*1000)
}

// allowRefresh past de limiter toe, vóór de rotatie (S15.1). Een 429 raakt dus
// niets: het aangeboden token blijft geldig, de cookie blijft staan en de keten
// merkt er niets van. Een client die wacht en het opnieuw probeert, gaat verder
// waar hij was; dat is het verschil met een afgewezen refresh.
//
// Geen auditregel, anders dan bij login: een client in een lus zou dan per
// geweigerde aanvraag alsnog een schrijfronde kosten, en dat is wat de limiter
// tegenhoudt.
//
// Geeft ook de sessie van het aangeboden token terug, id.Nil als het er geen heeft.
// De lookup voor de emmer leest hem al, en de logregels van de uitkomst hebben hem
// nodig waar de rotatie zelf geen sessie teruggeeft.
func (s *Server) allowRefresh(w http.ResponseWriter, r *http.Request, presentedHash []byte) (id.ID, bool) {
	key, session, err := s.refreshLimiterKey(r.Context(), r, presentedHash)
	if err != nil {
		writeInternal(w, s.log, err)
		return id.Nil, false
	}
	ok, wait := s.refreshLimiter.allow(key)
	if ok {
		return session, true
	}
	s.writeRefreshLimited(w, strings.SplitN(key, ":", 2)[0], wait,
		"session", refreshLogSession(session), "reason", refreshReasonRateLimited)
	return session, false
}

// writeRefreshLimited schrijft de 429 en één logregel. attrs zijn extra velden voor
// die regel: een refresh geeft er session en reason bij, login heeft geen sessie.
func (s *Server) writeRefreshLimited(w http.ResponseWriter, limiter string, wait time.Duration, attrs ...any) {
	s.log.Warn("refresh begrensd", append([]any{"limiter", limiter}, attrs...)...)
	w.Header().Set("Retry-After", retryAfterSeconds(wait))
	writeError(w, s.log, CodeRateLimited, "too many attempts", map[string]any{
		"retry_after_ms": wait.Milliseconds(),
	})
}

// refreshLimiterKey kiest de emmer van een refresh.
//
// Een token dat bij een sessie hoort telt op die sessie, want één sessie is één
// toestel of één browserprofiel: twee tabbladen delen hun emmer, en een lus in
// één client raakt niemand anders. Een huishouden achter één NAT of tunnel heeft
// dus geen last van elkaar, en dat blijft zo als PLEYA_SERVER_TRUSTED_PROXIES
// niet klopt, want het adres speelt hier geen rol.
//
// De sleutel is niet het token zelf: dat roteert bij elk gebruik, dus juist een
// client in een lus zou dan steeds een volle emmer krijgen.
//
// Een token dat al ingetrokken is, is daarop de uitzondering. Wie de kop van de
// keten houdt, kan de emmer van de sessie onbeperkt leeg houden, en het dode token
// van de andere houder is de enige aanvraag die de sessie kan sluiten (DEC-123).
// Een dood token telt daarom op een eigen emmer. Die kan de kop niet leegmaken, en
// een aanbieding die erdoorheen komt is hergebruik of een herhaling binnen het
// respijt. Deze emmers begrenzen geen rijen: elke herhaling maakt een token met een
// eigen emmer. Dat doen de emmers per account, zie refreshWriteBurst. Dat dode tokens
// elk een emmer krijgen vraagt voor het geheugen geen eigen grens: de kaart van de
// limiter is begrensd op limiterMaxBuckets, en een verdrongen emmer begint weer vol.
//
// Een token zonder sessie is verzonnen of opgeruimd, en dat kan geen rechtmatige
// client helpen. Die aanvragen tellen op het adres, zodat ze geen enkele sessie
// kunnen blokkeren. Deze keuze begrenst de rotatie en niet de lookup: de query
// hierboven levert de sleutel en draait dus vóór de limiter, ook na een 429. De
// prijs is één geïndexeerde lookup per aanvraag.
func (s *Server) refreshLimiterKey(ctx context.Context, r *http.Request, presentedHash []byte) (string, id.ID, error) {
	sessionID, used, known, err := s.opts.Auth.RefreshTokenSession(ctx, presentedHash)
	if err != nil {
		return "", id.Nil, err
	}
	if !known {
		return "address:" + s.clientAddress(r), id.Nil, nil
	}
	if used {
		return usedTokenBucket(presentedHash), sessionID, nil
	}
	return "session:" + sessionID.String(), sessionID, nil
}

// refreshWriteBucket is de emmer van wat een account schrijft, zie refreshWriteBurst.
func refreshWriteBucket(user id.ID, write auth.RefreshWrite) string {
	if write == auth.RefreshWriteReplay {
		return user.String() + ":replay"
	}
	return user.String()
}

// usedTokenBucket is de emmer van één al ingetrokken token. De sleutel draagt de
// hash, nooit het token.
func usedTokenBucket(presentedHash []byte) string {
	return "used:" + hex.EncodeToString(presentedHash)
}

// clientAddress geeft het adres van de client.
//
// X-Forwarded-For telt alleen als de tegenpartij in
// PLEYA_SERVER_TRUSTED_PROXIES staat, anders kiest elke client zijn eigen adres
// en daarmee zijn eigen emmer. Dan wordt de lijst van rechts naar links gelezen:
// rechts staat wat onze eigen proxy's erin zetten, links wat de client zelf
// meestuurde. De eerste hop die geen vertrouwde proxy is, is de client.
func (s *Server) clientAddress(r *http.Request) string {
	address := r.RemoteAddr
	if host, _, err := net.SplitHostPort(address); err == nil {
		address = host
	}
	if !config.RemoteAddrIsTrustedProxy(s.opts.TrustedProxies, r.RemoteAddr) {
		return address
	}
	hops := strings.Split(strings.Join(r.Header.Values("X-Forwarded-For"), ","), ",")
	for i := len(hops) - 1; i >= 0; i-- {
		hop, err := netip.ParseAddr(strings.TrimSpace(hops[i]))
		if err != nil {
			break
		}
		address = hop.Unmap().String()
		if !config.RemoteAddrIsTrustedProxy(s.opts.TrustedProxies, address) {
			break
		}
	}
	return address
}

// retryAfterSeconds rondt naar boven af op hele seconden, minstens één: een
// client die afgerond korter wacht komt nog voor zijn token terug.
func retryAfterSeconds(wait time.Duration) string {
	return strconv.FormatInt(max(1, int64(math.Ceil(wait.Seconds()))), 10)
}
