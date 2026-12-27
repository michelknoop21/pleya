package api

import (
	"errors"
	"github.com/edde746/plezy/pleya_server/internal/auth"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"net/http"
	"strings"
	"time"
)

type streamTokenRequest struct {
	VersionID string `json:"version_id"`
}

func (s *Server) handleStreamToken(w http.ResponseWriter, r *http.Request) {
	var req streamTokenRequest
	if !s.decodeBody(w, r, &req, CodeNotFound) {
		return
	}

	versionID, err := id.Parse(strings.TrimSpace(req.VersionID))
	if err != nil {
		writeError(w, s.log, CodeNotFound, "version not found", nil)
		return
	}
	if !s.authorizeVersion(w, r, versionID) {
		return
	}

	sid, subject, err := s.currentSessionSubject(r)
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}

	token, claims, err := s.opts.Signer.Mint(subject.String(), sid.String(), auth.TokenStream, s.settings().StreamTokenTTL(), versionID.String())
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}

	writeJSON(w, http.StatusOK, StreamToken{
		StreamToken: token,
		ExpiresAt:   formatTime(time.Unix(claims.ExpiresAt, 0)),
	})
}

type streamSessionRequest struct {
	VersionID string `json:"version_id"`
}

// handleStreamSession opent een browser-streamsessie (DEC-051).
//
// Het antwoord draagt de niet-geheime helft; het geheim gaat in een cookie
// waarvan de NAAM de sessie-id bevat. Die naamgeving is het hele mechanisme:
// cookies met dezelfde naam, hetzelfde domein en hetzelfde pad vervangen
// elkaar, dus één vaste naam zou twee tabbladen elkaars stream laten breken.
func (s *Server) handleStreamSession(w http.ResponseWriter, r *http.Request) {
	var req streamSessionRequest
	if !s.decodeBody(w, r, &req, CodeNotFound) {
		return
	}

	versionID, err := id.Parse(strings.TrimSpace(req.VersionID))
	if err != nil {
		writeError(w, s.log, CodeNotFound, "version not found", nil)
		return
	}
	if !s.authorizeVersion(w, r, versionID) {
		return
	}

	sid, subject, err := s.currentSessionSubject(r)
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}

	now := s.now().UTC()
	session, err := s.opts.Auth.CreateStreamSession(r.Context(), subject, sid, versionID, s.settings().StreamSessionTTL(), s.settings().MaxStreamSessions(), now)
	if err != nil {
		if errors.Is(err, auth.ErrStreamSessionLimit) {
			// Het aantal komt uit de telling zelf en niet uit een tweede
			// vraag erbuiten: de andere toestellen die kijken, plus een
			// toestel dat de server niet kon vrijmaken.
			active := 0
			var limit *auth.StreamLimitError
			if errors.As(err, &limit) {
				active = limit.Active
			}
			writeError(w, s.log, CodeStreamSessionLimit, "the stream limit for this account is reached",
				map[string]any{"active": active, "limit": s.settings().MaxStreamSessions()})
			return
		}
		writeInternal(w, s.log, err)
		return
	}

	if session.Ended > 0 {
		// Alleen het aantal: geen id, geen geheim, geen cookie en niets over
		// de gebruiker. Genoeg om bij "mijn film stopte" te zien dat de grens
		// plaats heeft gemaakt.
		s.log.Info("streamsessies beëindigd voor een nieuwe", "count", session.Ended)
	}

	http.SetCookie(w, &http.Cookie{
		Name:  session.CookieName(),
		Value: session.Secret,
		Path:  auth.StreamCookiePath,
		// Op http://nas:8832 is er geen secure context, dus Secure valt hier weg
		// en het geheim reist in klare tekst over het LAN. Dat staat zo in
		// DEC-051 en is niet slechter dan het streamtoken in de querystring; wat
		// het beter maakt is dat JavaScript er niet bij kan en dat hij niet in
		// browsergeschiedenis, logs of referrers belandt. HttpOnly is geen
		// versleuteling en wordt hier ook niet als zodanig gepresenteerd.
		//
		// requestIsSecure en niet r.TLS != nil: achter een TLS-terminerende
		// proxy is de verbinding met de browser wél beveiligd, en dan hoort
		// Secure erop (K rij 8). De proxy moet daarvoor vertrouwd zijn, anders
		// zou een client de vlag op zijn eigen cookie kunnen bepalen.
		Secure:   s.requestIsSecure(r),
		HttpOnly: true,
		SameSite: http.SameSiteStrictMode,
		Expires:  session.ExpiresAt,
		MaxAge:   int(s.settings().StreamSessionTTL().Seconds()),
	})

	writeJSON(w, http.StatusOK, StreamSession{
		StreamSessionID: session.ID.String(),
		ExpiresAt:       formatTime(session.ExpiresAt),
	})
}

// handleEndStreamSession geeft de eigen browser-streamsessie terug.
//
// Het antwoord is altijd 204, zodat de route niet verraadt of een sessie
// bestaat of van wie hij is. Alleen een actieve sessie van dit subject, geopend
// vanuit deze login-sessie, wordt beëindigd; de drie voorwaarden staan in de
// schrijfactie zelf. De cookie van de sessie reist niet mee (zijn pad is
// /pleya/v1/stream/), dus een cookie alleen is nooit genoeg voor deze route.
func (s *Server) handleEndStreamSession(w http.ResponseWriter, r *http.Request) {
	sid, subject, err := s.currentSessionSubject(r)
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}

	streamSessionID, err := id.Parse(strings.TrimSpace(r.PathValue("stream_session_id")))
	if err != nil {
		// Een ongeldige id: hetzelfde antwoord, zonder cookie.
		w.WriteHeader(http.StatusNoContent)
		return
	}

	if err := s.opts.Auth.EndOwnStreamSession(r.Context(), streamSessionID, subject, sid, s.now().UTC()); err != nil {
		writeInternal(w, s.log, err)
		return
	}

	// Bij elke geldige id, ongeacht of er iets beëindigd is. Dezelfde
	// kenmerken als bij het aanmaken, anders wist een browser een beveiligde
	// cookie niet.
	http.SetCookie(w, &http.Cookie{
		Name:     auth.StreamCookiePrefix + streamSessionID.String(),
		Value:    "",
		Path:     auth.StreamCookiePath,
		Secure:   s.requestIsSecure(r),
		HttpOnly: true,
		SameSite: http.SameSiteStrictMode,
		MaxAge:   -1,
	})
	w.WriteHeader(http.StatusNoContent)
}
