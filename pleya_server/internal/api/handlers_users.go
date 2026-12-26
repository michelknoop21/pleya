package api

import (
	"bytes"
	"encoding/json"
	"errors"
	"net/http"
	"strings"

	"github.com/edde746/plezy/pleya_server/internal/audit"
	"github.com/edde746/plezy/pleya_server/internal/auth"
	"github.com/edde746/plezy/pleya_server/internal/id"
)

// De vijf gebruikersbeheer-endpoints uit DEC-121, stap 4 van de
// PS-9-implementatievolgorde. Zonder deze set is het enige pad naar een tweede
// gebruiker handmatige SQL, en dat is geen ondersteund productpad; AC1 en het
// stopcriterium van PS-9 vragen om twee echte gebruikers.
//
// Er komt hier geen scherm bij. Dat is PS-11A (DEC-121) en wordt niet
// vooruitgebouwd; het ondersteunde pad in deze fase is de API plus het
// curl-recept in README.md.

// minPasswordLength is de minLength uit het contract (schema Password en
// CreateUserRequest). Ook hier afdwingen scheelt een wachtwoord dat het schema
// afkeurt maar de server al heeft opgeslagen.
const minPasswordLength = 8

// pathUserID leest {id} uit het pad met auth.user_not_found als foutcode: een
// onleesbaar gebruikers-id is voor de aanvrager niet te onderscheiden van een
// gebruiker die niet bestaat, en library.not_found zou hier het verkeerde
// domein noemen.
func (s *Server) pathUserID(w http.ResponseWriter, r *http.Request, code string) (id.ID, bool) {
	parsed, err := id.Parse(r.PathValue("id"))
	if err != nil {
		writeError(w, s.log, code, "not found", nil)
		return id.Nil, false
	}
	return parsed, true
}

// requester is de aanvrager van deze aanvraag: zijn id en zijn rol.
//
// De rol staat niet in de claims en wordt per aanvraag gelezen. Dat is opzet:
// een rol die in een token zit blijft geldig tot dat token verloopt, en een
// degradatie die pas over vijftien minuten ingaat is precies het soort
// stille vertraging dat AC3 elders juist wegneemt.
type requester struct {
	id   id.ID
	role auth.Role

	// scope en viaAPIToken beschrijven het credential en niet de gebruiker
	// (S1.5). Een aanvraag met een gewoon accesstoken heeft geen bereik: daar
	// zit een mens achter een toestel, en die is begrensd door zijn rol alleen.
	scope       auth.APITokenScope
	viaAPIToken bool
}

// isAdmin zegt of deze aanvrager de admin-klasse haalt. owner telt mee: hij
// heeft alles van admin (specificatie 16.1).
func (r requester) isAdmin() bool { return r.role == auth.RoleOwner || r.role == auth.RoleAdmin }

// scopeReachesAdmin zegt of het credential zelf de adminklasse mag halen.
//
// Waar voor elk gewoon accesstoken: het bereik is een eigenschap van
// API-tokens, en een aanvraag zonder bereik wordt door de rol begrensd zoals
// altijd.
func (r requester) scopeReachesAdmin() bool {
	if !r.viaAPIToken {
		return true
	}
	return r.scope == auth.APIScopeAdmin
}

// canAdminister is de volledige adminklasse: zowel de rol van de eigenaar als
// het bereik van het gebruikte credential moeten haar halen. Gebruik isAdmin
// alleen wanneer uitsluitend de accountrol wordt beschreven; een routebesluit
// op isAdmin alleen laat een beperkt API-token anders door de scopegrens.
func (r requester) canAdminister() bool { return r.isAdmin() && r.scopeReachesAdmin() }

// resolveRequester leest id en rol van de aanvrager.
//
// Een gebruiker die niet meer bestaat krijgt 404 en geen 500: dat is een
// accesstoken van een net verwijderde gebruiker, een normale uitkomst en geen
// opslagstoring. Dezelfde redenering als in authorizeLibraryFor.
func (s *Server) resolveRequester(w http.ResponseWriter, r *http.Request) (requester, bool) {
	userID, err := s.subjectID(r)
	if err != nil {
		writeInternal(w, s.log, err)
		return requester{}, false
	}
	role, err := s.opts.Auth.UserRole(r.Context(), userID)
	if err != nil {
		if errors.Is(err, auth.ErrUserNotFound) {
			writeError(w, s.log, CodeUserNotFound, "not found", nil)
			return requester{}, false
		}
		writeInternal(w, s.log, err)
		return requester{}, false
	}
	req := requester{id: userID, role: role}
	if scope, ok := apiScopeFromContext(r.Context()); ok {
		req.scope, req.viaAPIToken = scope, true
	}
	return req, true
}

// requireAdmin is de admin-klasse als poort.
//
// Een member die een admin-endpoint aanroept krijgt 404 en geen 403, dezelfde
// regel als overal (hoofdstuk 7.1): het bestaan van het beheeroppervlak lekt
// niet naar wie er niet bij mag.
//
// Sinds S1.5 is er een tweede weg door deze poort te falen: een API-token met
// een bereik onder `admin` (K rij 22). Het bereik kan nooit boven de rol, maar
// het kan er wel onder liggen, en dat is precies waar een token met beperkt
// bereik voor bestaat. Zonder deze regel zou een `read`-token van een beheerder
// alles mogen wat de beheerder mag, en dan is het bereik decoratie.
//
// De weigering is byte-gelijk aan die van een lid, en dat is geen slordigheid:
// het beheeroppervlak hoort net zomin te bestaan voor een token dat er niet bij
// mag als voor een gebruiker die er niet bij mag.
func (s *Server) requireAdmin(w http.ResponseWriter, r *http.Request) (requester, bool) {
	req, ok := s.resolveRequester(w, r)
	if !ok {
		return requester{}, false
	}
	if !req.canAdminister() {
		writeError(w, s.log, CodeUserNotFound, "not found", nil)
		return requester{}, false
	}
	return req, true
}

// UserWire is het wire-type van een gebruiker (schema User).
type UserWire struct {
	ID       string `json:"id"`
	Username string `json:"username"`
	Role     string `json:"role"`
}

// UserListWire is het antwoord van GET /users.
type UserListWire struct {
	Items []UserWire `json:"items"`
}

// LibraryPermissionWire is één rij van de rechtenladder.
type LibraryPermissionWire struct {
	LibraryID  string `json:"library_id"`
	Permission string `json:"permission"`
}

// LibraryPermissionListWire is het antwoord van PUT /users/{id}/permissions.
type LibraryPermissionListWire struct {
	Items []LibraryPermissionWire `json:"items"`
}

func userWire(u auth.User) UserWire {
	return UserWire{ID: u.ID.String(), Username: u.Username, Role: string(u.Role)}
}

type createUserRequest struct {
	Username string `json:"username"`
	Password string `json:"password"`
	Role     string `json:"role"`
}

func (s *Server) handleCreateUser(w http.ResponseWriter, r *http.Request) {
	caller, ok := s.requireAdmin(w, r)
	if !ok {
		return
	}
	// G1 (contractvoorstel hoofdstuk 2): geen API-token maakt een gebruiker,
	// ook niet met bereik admin. Anders maakt een agent zich een menselijk
	// account met beheerrechten en keurt daarmee zelf goed.
	if caller.viaAPIToken {
		s.refuseAPIToken(w, r, auditCreateUser, "")
		return
	}

	var req createUserRequest
	if !s.decodeBody(w, r, &req, CodeUserNotFound) {
		return
	}

	req.Username = strings.TrimSpace(req.Username)
	if req.Username == "" || !auth.ValidRole(req.Role) {
		writeError(w, s.log, CodeUserNotFound, "username or role missing", nil)
		return
	}
	// owner ontstaat uitsluitend via /auth/setup (specificatie 16.3). De
	// partiële unieke index zou een tweede owner ook weigeren, maar dan met een
	// unieke-schending die als "gebruikersnaam bezet" zou lezen.
	if auth.Role(req.Role) == auth.RoleOwner {
		writeError(w, s.log, CodeOwnerImmutable, "owner is created by setup only", nil)
		return
	}
	if len(req.Password) < minPasswordLength {
		writeError(w, s.log, CodeUserNotFound, "password too short", nil)
		return
	}

	hash, err := auth.HashPassword(req.Password, s.opts.Argon2)
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}

	user, err := s.opts.Auth.CreateUser(r.Context(), req.Username, hash, auth.Role(req.Role), s.now().UTC())
	if errors.Is(err, auth.ErrUsernameTaken) {
		writeError(w, s.log, CodeUsernameTaken, "username taken", nil)
		return
	}
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	s.auditEvent(r, auditCreateUser, user.ID.String(), audit.OutcomeOK,
		map[string]any{"role": string(user.Role)})
	writeJSON(w, http.StatusOK, userWire(user))
}

// handleCurrentUser is GET /users/me (S1.4, J.2 rij 9): de User van de
// aanvrager zelf.
//
// De enige regel in de autorisatiematrix waar elke rol 200 krijgt, en dat is
// geen uitzondering op de 404-regel maar de toepassing ervan: het doel is de
// aanvrager, en die bestaat voor zichzelf altijd. Er is geen id in het pad en
// geen parameter, dus er valt niets te raden en niets te lekken.
//
// `me` botst niet met een echt id: er is geen GET /users/{id} in het contract,
// en id.Parse zou het woord ook niet als id lezen.
//
// Zonder dit endpoint identificeert een client zich op naam, en dat gaat mis
// zodra iemand hernoemd wordt. Onderhandeling loopt daarom over
// `capabilities.users` en niet over `administration`: dit is geen
// beheerhandeling, en een lid dat zijn eigen rol wil weten hoeft geen
// beheerder te zijn.
func (s *Server) handleCurrentUser(w http.ResponseWriter, r *http.Request) {
	req, ok := s.resolveRequester(w, r)
	if !ok {
		return
	}
	self, err := s.opts.Auth.GetUser(r.Context(), req.id)
	if errors.Is(err, auth.ErrUserNotFound) {
		// Tussen resolveRequester en hier is de gebruiker verwijderd. Dezelfde
		// 404 als daar, en geen 500: dat is een normale uitkomst van een
		// accesstoken dat zijn gebruiker overleeft.
		writeError(w, s.log, CodeUserNotFound, "not found", nil)
		return
	}
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	writeJSON(w, http.StatusOK, userWire(self))
}

// handleListUsers is matrixregel 14: member en restricted zien alleen zichzelf.
func (s *Server) handleListUsers(w http.ResponseWriter, r *http.Request) {
	req, ok := s.resolveRequester(w, r)
	if !ok {
		return
	}

	if !req.canAdminister() {
		self, err := s.opts.Auth.GetUser(r.Context(), req.id)
		if err != nil {
			writeInternal(w, s.log, err)
			return
		}
		writeJSON(w, http.StatusOK, UserListWire{Items: []UserWire{userWire(self)}})
		return
	}

	users, err := s.opts.Auth.ListUsers(r.Context())
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	items := make([]UserWire, 0, len(users))
	for _, u := range users {
		items = append(items, userWire(u))
	}
	writeJSON(w, http.StatusOK, UserListWire{Items: items})
}

type updateUserRequest struct {
	Role     *string        `json:"role"`
	Password optionalSecret `json:"password"`
}

// optionalSecret onthoudt of de sleutel in de body stond, ook met de waarde
// null. Voor een API-token telt alleen dat: elke aanwezigheid van password
// wordt geweigerd (G1, review C1), zodat "password": null geen rolwijziging
// langs de gate smokkelt.
type optionalSecret struct {
	present bool
	value   *string
}

func (o *optionalSecret) UnmarshalJSON(raw []byte) error {
	o.present = true
	if string(bytes.TrimSpace(raw)) == "null" {
		o.value = nil
		return nil
	}
	var v string
	if err := json.Unmarshal(raw, &v); err != nil {
		return err
	}
	o.value = &v
	return nil
}

// handleUpdateUser is admin, of owner op zichzelf (specificatie 16.3).
//
// "owner op zichzelf" is smaller dan het lijkt: de owner is al admin, dus die
// clausule voegt niets toe zolang de owner de enige niet-admin zou zijn die
// hem nodig heeft. Hij staat in het contract en wordt daarom letterlijk
// gevolgd, niet weggeredeneerd.
func (s *Server) handleUpdateUser(w http.ResponseWriter, r *http.Request) {
	req, ok := s.resolveRequester(w, r)
	if !ok {
		return
	}
	targetID, ok := s.pathUserID(w, r, CodeUserNotFound)
	if !ok {
		return
	}
	if !req.canAdminister() && (req.viaAPIToken || req.id != targetID) {
		writeError(w, s.log, CodeUserNotFound, "not found", nil)
		return
	}

	var body updateUserRequest
	if !s.decodeBody(w, r, &body, CodeUserNotFound) {
		return
	}
	// G1 (contractvoorstel hoofdstuk 2): een API-token zet nooit een
	// wachtwoord, en een body met de sleutel password gaat voor een token nooit
	// verder, ook niet met de waarde null. Dit is de tweede grens naast de gate.
	if req.viaAPIToken && body.Password.present {
		s.refuseAPIToken(w, r, auditUpdateUser, targetID.String())
		return
	}
	if body.Role == nil && body.Password.value == nil {
		writeError(w, s.log, CodeUserNotFound, "role or password required", nil)
		return
	}

	var role *auth.Role
	if body.Role != nil {
		if !req.canAdminister() {
			writeError(w, s.log, CodeUserNotFound, "not found", nil)
			return
		}
		if !auth.ValidRole(*body.Role) {
			writeError(w, s.log, CodeUserNotFound, "unknown role", nil)
			return
		}
		parsed := auth.Role(*body.Role)
		role = &parsed
	}

	var hash *string
	if body.Password.value != nil {
		// Een API-token komt hier niet (zie boven). Anders logt een agent als
		// de owner in en keurt hij als mens goed. Een beheerder in Pleya Web
		// reset zoals nu.
		if len(*body.Password.value) < minPasswordLength {
			writeError(w, s.log, CodeUserNotFound, "password too short", nil)
			return
		}
		// restricted beheert zijn eigen wachtwoord niet (DEC-119 §3): alleen
		// owner en admin zetten het. De rolcontrole hierboven laat een gebruiker
		// zijn eigen id passeren, dus deze regel is de enige die het verschil
		// tussen member en restricted maakt.
		if !req.canAdminister() && req.role == auth.RoleRestricted {
			writeError(w, s.log, CodeUserNotFound, "not found", nil)
			return
		}
		h, err := auth.HashPassword(*body.Password.value, s.opts.Argon2)
		if err != nil {
			writeInternal(w, s.log, err)
			return
		}
		hash = &h
	}

	user, err := s.opts.Auth.UpdateUser(r.Context(), req.id, targetID, role, hash, s.now().UTC())
	switch {
	case errors.Is(err, auth.ErrUserNotFound):
		writeError(w, s.log, CodeUserNotFound, "not found", nil)
		return
	case errors.Is(err, auth.ErrOwnerImmutable):
		writeError(w, s.log, CodeOwnerImmutable, "owner cannot be changed", nil)
		return
	case errors.Is(err, auth.ErrLastAdmin):
		s.auditEvent(r, auditUpdateUser, targetID.String(), audit.OutcomeDenied, map[string]any{"reason": "last_admin"})
		writeError(w, s.log, CodeLastAdmin, "the last administrator cannot lose that role", nil)
		return
	case err != nil:
		writeInternal(w, s.log, err)
		return
	}
	// Wat er gewijzigd is en niet waarin. Een nieuwe rol is een feit dat in het
	// log hoort; een nieuw wachtwoord is een feit, de waarde ervan niet.
	detail := map[string]any{"password_changed": hash != nil}
	if role != nil {
		detail["role"] = string(*role)
	}
	s.auditEvent(r, auditUpdateUser, targetID.String(), audit.OutcomeOK, detail)
	writeJSON(w, http.StatusOK, userWire(user))
}

func (s *Server) handleDeleteUser(w http.ResponseWriter, r *http.Request) {
	if _, ok := s.requireAdmin(w, r); !ok {
		return
	}
	targetID, ok := s.pathUserID(w, r, CodeUserNotFound)
	if !ok {
		return
	}

	err := s.opts.Auth.DeleteUser(r.Context(), targetID)
	switch {
	case errors.Is(err, auth.ErrUserNotFound):
		writeError(w, s.log, CodeUserNotFound, "not found", nil)
		return
	case errors.Is(err, auth.ErrOwnerImmutable):
		writeError(w, s.log, CodeOwnerImmutable, "owner cannot be deleted", nil)
		return
	case errors.Is(err, auth.ErrLastAdmin):
		s.auditEvent(r, auditDeleteUser, targetID.String(), audit.OutcomeDenied, map[string]any{"reason": "last_admin"})
		writeError(w, s.log, CodeLastAdmin, "the last administrator cannot be deleted", nil)
		return
	case err != nil:
		writeInternal(w, s.log, err)
		return
	}
	s.auditEvent(r, auditDeleteUser, targetID.String(), audit.OutcomeOK, nil)
	w.WriteHeader(http.StatusNoContent)
}

type permissionsRequest struct {
	Permissions []LibraryPermissionWire `json:"permissions"`
}

// repeatsLibrary zegt of een rechtenlijst dezelfde bibliotheek twee keer noemt,
// ook in een andere spelling van het id. Welk van de twee rechten geldt, is dan
// niet te zeggen.
func repeatsLibrary(perms []LibraryPermissionWire) bool {
	seen := map[id.ID]bool{}
	for _, p := range perms {
		libraryID, err := id.Parse(p.LibraryID)
		if err != nil {
			continue
		}
		if seen[libraryID] {
			return true
		}
		seen[libraryID] = true
	}
	return false
}

func (s *Server) handleSetPermissions(w http.ResponseWriter, r *http.Request) {
	if _, ok := s.requireAdmin(w, r); !ok {
		return
	}
	targetID, ok := s.pathUserID(w, r, CodeUserNotFound)
	if !ok {
		return
	}

	var body permissionsRequest
	if !s.decodeBody(w, r, &body, CodeUserNotFound) {
		return
	}

	perms := make([]auth.LibraryPermission, 0, len(body.Permissions))
	for _, p := range body.Permissions {
		libraryID, err := id.Parse(p.LibraryID)
		if err != nil {
			writeError(w, s.log, CodeNotFound, "not found", nil)
			return
		}
		if !auth.ValidPermission(p.Permission) {
			writeError(w, s.log, CodeUserNotFound, "unknown permission", nil)
			return
		}
		perms = append(perms, auth.LibraryPermission{LibraryID: libraryID, Permission: p.Permission})
	}
	if repeatsLibrary(body.Permissions) {
		writeError(w, s.log, CodeSessionInvalid, "a library is listed twice", nil)
		return
	}

	err := s.opts.Auth.SetPermissions(r.Context(), targetID, perms)
	switch {
	case errors.Is(err, auth.ErrUserNotFound):
		writeError(w, s.log, CodeUserNotFound, "not found", nil)
		return
	case errors.Is(err, auth.ErrLibraryNotFound):
		writeError(w, s.log, CodeNotFound, "not found", nil)
		return
	case errors.Is(err, auth.ErrRestrictedCannotManage):
		// DEC-119 §3 verbiedt manage voor restricted. Tot venster 1 had het
		// coderegister daar geen code voor en stond hier auth.user_not_found,
		// met de aantekening dat een eigen code in het eerstvolgende
		// protocolvenster hoorde. Dat is dit venster (J.2 rij 11), en de code
		// is auth.permission_not_allowed met 409.
		//
		// Het verschil is niet cosmetisch. Een 404 zei tegen een beheerder dat
		// de gebruiker of de bibliotheek niet bestond, terwijl allebei
		// bestonden en alleen de combinatie verboden was; dat is de enige
		// weigering op dit endpoint die niets verbergt, want de aanvrager is
		// per definitie een beheerder die beide kanten al mag zien. 409 en
		// niet 400: de body is geldig, de toestand van het doel maakt hem
		// onuitvoerbaar.
		s.auditEvent(r, auditSetPermissions, targetID.String(), audit.OutcomeDenied,
			map[string]any{"reason": "restricted_cannot_manage"})
		writeError(w, s.log, CodePermissionNotAllowed, "restricted cannot hold manage",
			map[string]any{"permission": "manage", "role": string(auth.RoleRestricted)})
		return
	case err != nil:
		writeInternal(w, s.log, err)
		return
	}

	stored, err := s.opts.Auth.ListPermissions(r.Context(), targetID)
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}
	items := make([]LibraryPermissionWire, 0, len(stored))
	for _, p := range stored {
		items = append(items, LibraryPermissionWire{LibraryID: p.LibraryID.String(), Permission: p.Permission})
	}
	s.auditEvent(r, auditSetPermissions, targetID.String(), audit.OutcomeOK,
		map[string]any{"count": len(items)})
	writeJSON(w, http.StatusOK, LibraryPermissionListWire{Items: items})
}

// refuseAPIToken is de weigering uit hoofdstuk 2 van het G1-contractvoorstel:
// gebruikers aanmaken, API-tokens uitgeven en een wachtwoord zetten mag geen
// API-token, ook niet met bereik admin en ook niet via een operation. 403
// auth.scope_insufficient: de route bestaat, alleen dit credential mag er niet
// door, en een akkoord verandert dat niet.
func (s *Server) refuseAPIToken(w http.ResponseWriter, r *http.Request, operation, target string) {
	s.auditEvent(r, operation, target, audit.OutcomeDenied, map[string]any{"reason": "api_token_forbidden"})
	writeError(w, s.log, CodeScopeInsufficient, "an api token cannot do this",
		map[string]any{"reason": "api_token_forbidden"})
}
