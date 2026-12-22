package api

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"strings"
	"unicode"
	"unicode/utf8"

	"github.com/edde746/plezy/pleya_server/internal/auth"
	"github.com/edde746/plezy/pleya_server/internal/id"
)

// De indeling van G1 (Roadmap C-05/S16): welke bestaande route een capability is,
// in welke klasse, en wat de preview noemt. Contractvoorstel
// docs/pleya-server-mcp-g1-contract-proposal.md hoofdstuk 2, met de tabel uit
// docs/plans/2026-12-21-server-mcp/PLAN.md.
//
// Deze tabel is de enige bron in Go. De REST-gate (management_gate.go), de
// operations-laag (handlers_management.go) en de MCP-adapter lezen hem allemaal;
// TestCapabilityTableMatchesTheMCPPolicy houdt hem gelijk aan
// scripts/mcp_policy.json, zodat de generator en de server dezelfde indeling
// kennen.

// opClass is de klasse van een operation (schema OperationClass).
type opClass string

const (
	classA  opClass = "a"
	classA2 opClass = "a2"
	classB  opClass = "b"
	classC  opClass = "c"
)

// needsApproval zegt of een API-token deze klasse niet rechtstreeks via REST mag
// doen (contractvoorstel hoofdstuk 9). Voor a en a2 geeft het akkoord overzicht,
// geen bescherming; dat staat in hoofdstuk 10.
func (c opClass) needsApproval() bool { return c == classB || c == classC }

// needsAdmin zegt of voorbereiden, goedkeuren en uitvoeren de beheerklasse
// vragen. Elke b- en c-variant in deze tabel staat achter requireAdmin of
// canAdminister in zijn handler; a en a2 gaan over het eigen account.
func (c opClass) needsAdmin() bool { return c == classB || c == classC }

// resourceKind is een waarde uit OperationPreview.resources[].kind.
type resourceKind string

const (
	resLibrary    resourceKind = "library"
	resItem       resourceKind = "item"
	resUser       resourceKind = "user"
	resCollection resourceKind = "collection"
	resPlaylist   resourceKind = "playlist"
	resJob        resourceKind = "job"
	resBackup     resourceKind = "backup"
	resSession    resourceKind = "session"
	resSettings   resourceKind = "settings"
	resHistory    resourceKind = "history"
)

// resourceRef wijst een resource van de preview aan: een soort en de
// padparameter met zijn id. param "@self" betekent de aanvrager zelf, en een
// lege param een resource zonder id in het pad (de instellingen).
type resourceRef struct {
	kind  resourceKind
	param string
}

// targetItem en targetUser zijn padparameters die niet zelf een resource zijn:
// het id wijst een regel aan (een geschiedenisregel, een download, een
// omzetsessie) en de preview noemt het item en de gebruiker waar die regel
// over gaat. lookupTarget zoekt ze op.
const (
	targetItem = "@target_item"
	targetUser = "@target_user"
)

// bodyRef wijst id's in de body aan: een veld, of een veld in elk object van
// een lijst ("permissions.library_id").
type bodyRef struct {
	kind resourceKind
	path string
}

// capability is één bestaande route die als operation voorbereid kan worden.
type capability struct {
	name    string
	method  string
	path    string // onder /pleya/v1, met {naam} voor padparameters
	classes []opClass
	// ownData: de route staat achter ownDataWrite, dus een API-token onder
	// bereik admin komt er niet door (17c.2). Dezelfde grens geldt bij
	// voorbereiden, zodat de lijst niets belooft wat het uitvoeren weigert.
	ownData   bool
	resources []resourceRef
	// named zijn de id's in de body die een resource aanwijzen. De preview noemt
	// ze als extra resources, met een label langs dezelfde leesregel
	// (nameBodyResources).
	named []bodyRef
	// summary is de zin van de preview. %s is het label van de eerste
	// resource, %[1]s en %[2]s die van de eerste en de tweede; de server vult
	// hem, nooit de agent.
	summary    string
	reversible bool
	loses      string
	// memory: de route is het assistentgeheugen (/users/me/memory). Dat leest
	// alleen een eigen sessie, nooit een API-token en nooit restricted
	// (memoryRequester); de operations-laag houdt dezelfde grens aan.
	memory bool
	// classify kiest de klasse voor deze aanvrager en params wanneer er meer
	// dan één is (hoofdstuk 2). Nil neemt classes[0].
	classify func(s *Server, ctx context.Context, a actor, p opParams) opClass
}

// actor is wie een operation voorbereidt, of wie een oude route aanroept.
type actor struct {
	userID      id.ID
	role        auth.Role
	sessionID   id.ID
	viaAPIToken bool
	scope       auth.APITokenScope
	viaMCP      bool
}

func (a actor) isAdmin() bool { return a.role == auth.RoleOwner || a.role == auth.RoleAdmin }

// canAdminister is dezelfde regel als requester.canAdminister: rol en bereik.
func (a actor) canAdminister() bool {
	return a.isAdmin() && (!a.viaAPIToken || a.scope == auth.APIScopeAdmin)
}

// via is de waarde van Operation.actor.via.
func (a actor) via() string {
	switch {
	case a.viaMCP:
		return "mcp"
	case a.viaAPIToken:
		return "api_token"
	default:
		return "session"
	}
}

// opParams is de vorm van PrepareOperationRequest.params: precies de
// padparameters, de query en de body van de route.
type opParams struct {
	Path  map[string]string `json:"path,omitempty"`
	Query map[string]any    `json:"query,omitempty"`
	Body  json.RawMessage   `json:"body,omitempty"`
}

// bodyObject leest de body als object; een andere vorm of geen body geeft nil.
// Voor de klassering telt bodyField, dat sleutels vouwt zoals encoding/json.
func (p opParams) bodyObject() map[string]json.RawMessage {
	if len(p.Body) == 0 {
		return nil
	}
	var out map[string]json.RawMessage
	if json.Unmarshal(p.Body, &out) != nil {
		return nil
	}
	return out
}

// bodyField zoekt een veld van de body zoals encoding/json het aan een
// structveld koppelt: hoofdletterongevoelig met dezelfde vouwing, en bij meer
// sleutels die erop passen wint de laatste. De handler decodeert zo; een
// exacte opzoeking in een map zou bij {"visibility":"private","Visibility":
// "everyone"} iets anders zien dan de handler (G1, review I1).
func (p opParams) bodyField(name string) (json.RawMessage, bool) {
	if len(p.Body) == 0 {
		return nil, false
	}
	dec := json.NewDecoder(bytes.NewReader(p.Body))
	if tok, err := dec.Token(); err != nil || tok != json.Delim('{') {
		return nil, false
	}
	want := foldJSONName(name)
	var found json.RawMessage
	ok := false
	for dec.More() {
		tok, err := dec.Token()
		if err != nil {
			return nil, false
		}
		key, _ := tok.(string)
		var raw json.RawMessage
		if err := dec.Decode(&raw); err != nil {
			return nil, false
		}
		if foldJSONName(key) == want {
			found, ok = raw, true
		}
	}
	return found, ok
}

// foldJSONName is de vouwing waarmee encoding/json een sleutel aan een
// structveld koppelt (appendFoldedName in encoding/json/fold.go): ASCII naar
// hoofdletters, overige tekens via ToUpper(ToLower(r)). Zo vallen ook de
// Kelvin-K en de lange s samen met k en s.
func foldJSONName(name string) string {
	var b strings.Builder
	for _, r := range name {
		if r < utf8.RuneSelf {
			if 'a' <= r && r <= 'z' {
				r -= 'a' - 'A'
			}
			b.WriteRune(r)
			continue
		}
		b.WriteRune(unicode.ToUpper(unicode.ToLower(r)))
	}
	return b.String()
}

// hasField zegt of de body dit veld draagt, ook met de waarde null.
func (p opParams) hasField(name string) bool {
	_, ok := p.bodyField(name)
	return ok
}

// fieldString leest een tekstveld uit de body.
func (p opParams) fieldString(name string) (string, bool) {
	raw, ok := p.bodyField(name)
	if !ok {
		return "", false
	}
	var out string
	if json.Unmarshal(raw, &out) != nil {
		return "", false
	}
	return out, true
}

func one(c opClass) []opClass { return []opClass{c} }

// capabilities is de G1-indeling. Volgorde: a, a2, b, c, zoals in het plan.
var capabilities = []capability{
	// Klasse a: eigen account, omkeerbaar.
	{name: "setFavorite", method: "PUT", path: "/favorites/{item_id}", classes: one(classA),
		resources: []resourceRef{{resItem, "item_id"}}, summary: "Markeer %s als favoriet.", reversible: true},
	{name: "clearFavorite", method: "DELETE", path: "/favorites/{item_id}", classes: one(classA),
		resources: []resourceRef{{resItem, "item_id"}}, summary: "Haal %s weg uit je favorieten.", reversible: true},
	{name: "setRating", method: "PUT", path: "/ratings/{item_id}", classes: one(classA),
		resources: []resourceRef{{resItem, "item_id"}}, summary: "Zet een waardering op %s.", reversible: true},
	{name: "clearRating", method: "DELETE", path: "/ratings/{item_id}", classes: one(classA),
		resources: []resourceRef{{resItem, "item_id"}}, summary: "Haal je waardering van %s weg.", reversible: true},
	{name: "setTrackPreference", method: "PUT", path: "/track-preferences/{item_id}", classes: one(classA),
		resources: []resourceRef{{resItem, "item_id"}}, summary: "Zet je spoorvoorkeur voor %s.", reversible: true},
	{name: "clearTrackPreference", method: "DELETE", path: "/track-preferences/{item_id}", classes: one(classA),
		resources: []resourceRef{{resItem, "item_id"}}, summary: "Haal je spoorvoorkeur voor %s weg.", reversible: true},
	{name: "markWatchStateTree", method: "POST", path: "/items/{item_id}/watch-state", classes: one(classA),
		resources: []resourceRef{{resItem, "item_id"}}, summary: "Markeer de kijkstatus van %s in één keer.", reversible: true},
	{name: "createCollection", method: "POST", path: "/collections", classes: []opClass{classA, classB}, ownData: true,
		named: []bodyRef{{resUser, "shared_with"}}, summary: "Maak een nieuwe collectie.", reversible: true, classify: classifyCreateCollection},
	{name: "updateCollection", method: "PATCH", path: "/collections/{collection_id}", classes: []opClass{classA, classB}, ownData: true,
		resources: []resourceRef{{resCollection, "collection_id"}}, named: []bodyRef{{resUser, "shared_with"}}, summary: "Wijzig de collectie %s.", reversible: true,
		classify: classifyUpdateCollection},
	{name: "addCollectionItems", method: "POST", path: "/collections/{collection_id}/items", classes: one(classA), ownData: true,
		resources: []resourceRef{{resCollection, "collection_id"}}, named: []bodyRef{{resItem, "item_ids"}}, summary: "Voeg titels toe aan de collectie %s.", reversible: true},
	{name: "removeCollectionItem", method: "DELETE", path: "/collections/{collection_id}/items/{item_id}", classes: one(classA), ownData: true,
		resources: []resourceRef{{resCollection, "collection_id"}, {resItem, "item_id"}}, summary: "Haal %[2]s weg uit de collectie %[1]s.", reversible: true},
	{name: "createPlaylist", method: "POST", path: "/playlists", classes: one(classA), ownData: true,
		summary: "Maak een nieuwe afspeellijst.", reversible: true},
	{name: "updatePlaylist", method: "PATCH", path: "/playlists/{playlist_id}", classes: one(classA), ownData: true,
		resources: []resourceRef{{resPlaylist, "playlist_id"}}, summary: "Wijzig de afspeellijst %s.", reversible: true},
	{name: "addPlaylistItems", method: "POST", path: "/playlists/{playlist_id}/items", classes: one(classA), ownData: true,
		resources: []resourceRef{{resPlaylist, "playlist_id"}}, named: []bodyRef{{resItem, "item_ids"}}, summary: "Voeg titels toe aan de afspeellijst %s.", reversible: true},
	{name: "removePlaylistItem", method: "DELETE", path: "/playlists/{playlist_id}/items/{item_id}", classes: one(classA), ownData: true,
		resources: []resourceRef{{resPlaylist, "playlist_id"}, {resItem, "item_id"}}, summary: "Haal %[2]s weg uit de afspeellijst %[1]s.", reversible: true},
	{name: "createDownload", method: "POST", path: "/downloads", classes: one(classA),
		named: []bodyRef{{resItem, "item_id"}}, summary: "Zet een download van %s klaar.", reversible: true},
	{name: "deleteDownload", method: "DELETE", path: "/downloads/{download_id}", classes: one(classA),
		resources: []resourceRef{{resItem, targetItem}}, summary: "Verwijder de klaargezette download van %s.", reversible: true},
	{name: "setActivitySharing", method: "PUT", path: "/users/me/activity-sharing", classes: one(classA), ownData: true,
		resources: []resourceRef{{resUser, "@self"}}, summary: "Wijzig of %s zijn kijkactiviteit deelt met het huishouden.", reversible: true},

	// Klasse a2: eigen account, niet terug te draaien.
	{name: "clearHistory", method: "DELETE", path: "/history", classes: one(classA2), ownData: true,
		resources: []resourceRef{{resHistory, "@self"}}, summary: "Wis je hele kijkgeschiedenis.",
		loses: "Alle regels in je kijkgeschiedenis verdwijnen."},
	{name: "deleteHistoryEntry", method: "DELETE", path: "/history/{history_id}", classes: one(classA2), ownData: true,
		resources: []resourceRef{{resItem, targetItem}, {resHistory, "@self"}}, summary: "Haal één regel over %s uit je kijkgeschiedenis.",
		loses: "Deze regel uit je kijkgeschiedenis verdwijnt."},
	{name: "revokeSession", method: "DELETE", path: "/sessions/{id}", classes: []opClass{classA2, classC},
		resources: []resourceRef{{resSession, "id"}}, summary: "Trek de sessie %s in.",
		loses: "Het toestel of token achter deze sessie moet opnieuw inloggen.", classify: classifyRevokeSession},
	{name: "deleteCollection", method: "DELETE", path: "/collections/{collection_id}", classes: one(classA2), ownData: true,
		resources: []resourceRef{{resCollection, "collection_id"}}, summary: "Verwijder de collectie %s.",
		loses: "De collectie en haar volgorde verdwijnen; de titels zelf blijven."},
	{name: "deletePlaylist", method: "DELETE", path: "/playlists/{playlist_id}", classes: one(classA2), ownData: true,
		resources: []resourceRef{{resPlaylist, "playlist_id"}}, summary: "Verwijder de afspeellijst %s.",
		loses: "De afspeellijst en haar volgorde verdwijnen; de titels zelf blijven."},
	{name: "replaceCollectionItems", method: "PUT", path: "/collections/{collection_id}/items", classes: one(classA2), ownData: true,
		resources: []resourceRef{{resCollection, "collection_id"}}, named: []bodyRef{{resItem, "item_ids"}}, summary: "Vervang de hele inhoud van de collectie %s.",
		loses: "De huidige inhoud en volgorde van de collectie verdwijnen."},
	{name: "replacePlaylistItems", method: "PUT", path: "/playlists/{playlist_id}/items", classes: one(classA2), ownData: true,
		resources: []resourceRef{{resPlaylist, "playlist_id"}}, named: []bodyRef{{resItem, "item_ids"}}, summary: "Vervang de hele inhoud van de afspeellijst %s.",
		loses: "De huidige inhoud en volgorde van de afspeellijst verdwijnen."},
	{name: "replaceMemory", method: "PUT", path: "/users/me/memory", classes: one(classA2),
		resources: []resourceRef{{resUser, "@self"}}, summary: "Vervang het assistentgeheugen van %s.",
		loses: "De huidige feiten in het geheugen verdwijnen.", memory: true},
	{name: "clearMemory", method: "POST", path: "/users/me/memory/clear", classes: one(classA2),
		resources: []resourceRef{{resUser, "@self"}}, summary: "Wis het assistentgeheugen van %s.",
		loses: "Alle feiten in het geheugen verdwijnen.", memory: true},

	// Klasse b: beheer, omkeerbaar of herhaalbaar.
	{name: "startScan", method: "POST", path: "/libraries/{library_id}/scan", classes: one(classB),
		resources: []resourceRef{{resLibrary, "library_id"}}, summary: "Start een scan van de bibliotheek %s.", reversible: true},
	{name: "refreshLibraryMetadata", method: "POST", path: "/libraries/{library_id}/refresh-metadata", classes: one(classB),
		resources: []resourceRef{{resLibrary, "library_id"}}, summary: "Ververs de metadata van de bibliotheek %s.", reversible: true},
	{name: "refreshItemMetadata", method: "POST", path: "/items/{item_id}/refresh-metadata", classes: one(classB),
		resources: []resourceRef{{resItem, "item_id"}}, summary: "Ververs de metadata van %s.", reversible: true},
	{name: "setMetadataMatch", method: "PUT", path: "/items/{item_id}/metadata-match", classes: one(classB),
		resources: []resourceRef{{resItem, "item_id"}}, summary: "Koppel %s aan een andere metadatabron.", reversible: true},
	{name: "clearMetadataMatch", method: "DELETE", path: "/items/{item_id}/metadata-match", classes: one(classB),
		resources: []resourceRef{{resItem, "item_id"}}, summary: "Haal de handmatige koppeling van %s weg.", reversible: true},
	{name: "setMetadataOverrides", method: "PUT", path: "/items/{item_id}/overrides", classes: one(classB),
		resources: []resourceRef{{resItem, "item_id"}}, summary: "Zet handmatige metadata op %s.", reversible: true},
	{name: "deleteMetadataOverride", method: "DELETE", path: "/items/{item_id}/overrides/{field}", classes: one(classB),
		resources: []resourceRef{{resItem, "item_id"}}, summary: "Haal één handmatig metadataveld van %s weg.", reversible: true},
	{name: "setArtworkPins", method: "PUT", path: "/items/{item_id}/artwork", classes: one(classB),
		resources: []resourceRef{{resItem, "item_id"}}, summary: "Kies de afbeeldingen van %s.", reversible: true},
	{name: "cancelJob", method: "POST", path: "/jobs/{job_id}/cancel", classes: one(classB),
		resources: []resourceRef{{resJob, "job_id"}}, summary: "Annuleer de job %s.", reversible: true},
	{name: "retryJob", method: "POST", path: "/jobs/{job_id}/retry", classes: one(classB),
		resources: []resourceRef{{resJob, "job_id"}}, summary: "Zet de job %s opnieuw in de wachtrij.", reversible: true},
	{name: "createLibrary", method: "POST", path: "/libraries", classes: one(classB),
		summary: "Maak een nieuwe bibliotheek.", reversible: true},
	{name: "updateLibrary", method: "PATCH", path: "/libraries/{library_id}", classes: one(classB),
		resources: []resourceRef{{resLibrary, "library_id"}}, summary: "Wijzig de bibliotheek %s.", reversible: true},
	{name: "adoptLibrary", method: "POST", path: "/libraries/{library_id}/adopt", classes: one(classB),
		resources: []resourceRef{{resLibrary, "library_id"}}, summary: "Neem het beheer van de bibliotheek %s over.", reversible: true},
	{name: "recheckStorageRoots", method: "POST", path: "/storage/roots/recheck", classes: one(classB),
		summary: "Controleer de opslag opnieuw.", reversible: true},
	{name: "checkConnectivity", method: "POST", path: "/server/connectivity-check", classes: one(classB),
		summary: "Controleer de verbinding van buitenaf.", reversible: true},
	{name: "purgeArtworkCache", method: "DELETE", path: "/artwork/cache", classes: one(classB),
		summary: "Leeg de cache van afbeeldingen.", reversible: true},
	{name: "createBackup", method: "POST", path: "/backups", classes: one(classB),
		summary: "Maak een back-up.", reversible: true},
	{name: "verifyBackup", method: "POST", path: "/backups/{backup_id}/verify", classes: one(classB),
		resources: []resourceRef{{resBackup, "backup_id"}}, summary: "Start een hersteltest van de back-up %s.", reversible: true},
	{name: "stopTranscodeSession", method: "DELETE", path: "/transcode-sessions/{session_id}", classes: one(classB),
		resources: []resourceRef{{resItem, targetItem}, {resUser, targetUser}}, summary: "Stop de lopende omzetsessie van %[2]s voor %[1]s.", reversible: true},

	// Klasse c: zwaar of niet terug te draaien.
	{name: "restoreBackup", method: "POST", path: "/backups/{backup_id}/restore", classes: one(classC),
		resources: []resourceRef{{resBackup, "backup_id"}}, summary: "Zet de back-up %s terug.",
		loses: "Alles wat na deze back-up veranderde verdwijnt, en de server herstart."},
	{name: "rotateSigningKey", method: "POST", path: "/server/rotate-signing-key", classes: one(classC),
		summary: "Roteer de ondertekeningssleutel.", loses: "Elk uitgegeven accesstoken wordt ongeldig."},
	{name: "deleteUser", method: "DELETE", path: "/users/{id}", classes: one(classC),
		resources: []resourceRef{{resUser, "id"}}, summary: "Verwijder de gebruiker %s.",
		loses: "Het account met zijn sessies, kijkstatus, geschiedenis en lijsten verdwijnt."},
	{name: "updateUser", method: "PATCH", path: "/users/{id}", classes: []opClass{classB, classC},
		resources: []resourceRef{{resUser, "id"}}, summary: "Wijzig de rol van %s.", reversible: true,
		loses: "De rechten van de huidige rol vervallen.", classify: classifyUpdateUser},
	{name: "setUserPermissions", method: "PUT", path: "/users/{id}/permissions", classes: one(classC),
		resources: []resourceRef{{resUser, "id"}}, named: []bodyRef{{resLibrary, "permissions.library_id"}}, summary: "Vervang de bibliotheekrechten van %s.",
		loses: "De huidige bibliotheekrechten van deze gebruiker vervallen."},
	{name: "deleteLibrary", method: "DELETE", path: "/libraries/{library_id}", classes: one(classC),
		resources: []resourceRef{{resLibrary, "library_id"}}, summary: "Verwijder de bibliotheek %s.",
		loses: "De bibliotheek en haar catalogus verdwijnen uit Pleya; de bestanden blijven staan."},
	{name: "emptyLibraryTrash", method: "POST", path: "/libraries/{library_id}/empty-trash", classes: one(classC),
		resources: []resourceRef{{resLibrary, "library_id"}}, summary: "Leeg de prullenbak van de bibliotheek %s.",
		loses: "Verdwenen titels en hun kijkstatus worden definitief verwijderd."},
	{name: "patchSettings", method: "PATCH", path: "/settings", classes: one(classC),
		resources: []resourceRef{{resSettings, ""}}, summary: "Wijzig de serverinstellingen.",
		loses: "De huidige waarden van de gewijzigde instellingen vervallen."},
}

// capabilityByName zoekt een capability op zijn operationId.
func capabilityByName(name string) (capability, bool) {
	for _, c := range capabilities {
		if c.name == name {
			return c, true
		}
	}
	return capability{}, false
}

// classOf bepaalt de klasse voor deze aanvrager en params.
func (c capability) classOf(s *Server, ctx context.Context, a actor, p opParams) opClass {
	if c.classify != nil {
		return c.classify(s, ctx, a, p)
	}
	return c.classes[0]
}

// classifyCreateCollection: delen gaat door de gate (b), een privécollectie is a.
// De handler eist voor delen al canAdminister (allowListSharing).
func classifyCreateCollection(_ *Server, _ context.Context, _ actor, p opParams) opClass {
	if v, ok := p.fieldString("visibility"); ok && v != "private" {
		return classB
	}
	if p.hasField("visibility") {
		if _, ok := p.fieldString("visibility"); !ok {
			return classB // een onleesbare waarde behandelt de gate als delen
		}
	}
	if raw, ok := p.bodyField("shared_with"); ok && strings.TrimSpace(string(raw)) != "null" && strings.TrimSpace(string(raw)) != "[]" {
		return classB
	}
	return classA
}

// classifyUpdateCollection: delen of de collectie van een ander beheren is b.
func classifyUpdateCollection(s *Server, ctx context.Context, a actor, p opParams) opClass {
	if p.hasField("visibility") || p.hasField("shared_with") {
		return classB
	}
	listID, err := id.Parse(p.Path["collection_id"])
	if err != nil || s.opts.Operations == nil {
		return classA
	}
	owner, err := s.resources(ctx).CollectionOwner(ctx, listID)
	if err == nil && owner != a.userID {
		return classB
	}
	return classA
}

// classifyRevokeSession: de eigen sessie intrekken is a2, die van een ander c.
// De eigenaar komt uit operations.Reader.SessionOwner, die ook een ingetrokken
// sessie kent: een sessie van een ander wordt zo nooit a2, ook niet nadat ze
// ingetrokken is (herreview 3 G1, S1). Een onbekend id blijft a2: daar geeft
// de route zelf 404, en prepare weigert het al eerder (preparerReachesTarget).
func classifyRevokeSession(s *Server, ctx context.Context, a actor, p opParams) opClass {
	sessionID, err := id.Parse(p.Path["id"])
	if err != nil {
		return classA2
	}
	var owner id.ID
	switch {
	case s.opts.Operations != nil:
		owner, _, err = s.resources(ctx).SessionOwner(ctx, sessionID)
	case s.opts.Auth != nil:
		owner, err = s.opts.Auth.SessionOwner(ctx, sessionID)
	default:
		return classA2
	}
	if err == nil && owner != a.userID {
		return classC
	}
	return classA2
}

// classifyUpdateUser: een rolwijziging door een API-token is altijd c, ook op
// het eigen account; een mens via /mcp krijgt b (keuze 1, antwoord c). Een
// wachtwoord komt hier nooit: dat weigert de server eerder.
func classifyUpdateUser(_ *Server, _ context.Context, a actor, _ opParams) opClass {
	if a.viaAPIToken {
		return classC
	}
	return classB
}

// errSecretInParams betekent dat params een wachtwoord of token droeg.
var errSecretInParams = errors.New("params dragen een geheim")

// secretFieldNames zijn de veldnamen die nooit door een operation gaan. Een
// geheim hoort niet bij de agent en niet in management_operations.params. De
// sleutels zijn gevouwen met foldJSONName, zodat elke schrijfwijze die
// encoding/json aan het veld koppelt ook hier telt.
var secretFieldNames = func() map[string]bool {
	out := map[string]bool{}
	for _, name := range []string{"password", "refresh_token", "access_token", "secret",
		"token", "setup_code", "stream_token", "device_key"} {
		out[foldJSONName(name)] = true
	}
	return out
}()

// containsSecret zoekt in elke laag van een JSON-waarde naar een geheim veld.
func containsSecret(raw json.RawMessage) bool {
	var v any
	if len(raw) == 0 || json.Unmarshal(raw, &v) != nil {
		return false
	}
	var walk func(any) bool
	walk = func(node any) bool {
		switch value := node.(type) {
		case map[string]any:
			for k, child := range value {
				if secretFieldNames[foldJSONName(k)] || walk(child) {
					return true
				}
			}
		case []any:
			for _, child := range value {
				if walk(child) {
					return true
				}
			}
		}
		return false
	}
	return walk(v)
}

// ambiguousParams zegt of params iets bevatten dat de klassering, de preview
// en de uitvoering verschillend zouden kunnen lezen (herreview M-a, M-e):
// twee sleutels in één object die encoding/json op hetzelfde structveld legt
// (ook exact dubbel), op welke diepte ook, of een veldnaam van de body die
// niet in de canonieke spelling staat (kleine letters, alleen ASCII). Elke
// veldnaam van een operation-body in het contract is zo gespeld; een andere
// spelling weigert prepareOperation met 400 in plaats van haar te raden.
func ambiguousParams(raw json.RawMessage, body json.RawMessage) bool {
	if hasFoldedDuplicateKeys(raw) {
		return true
	}
	if len(body) == 0 {
		return false
	}
	var fields map[string]json.RawMessage
	if json.Unmarshal(body, &fields) != nil {
		return false
	}
	for key := range fields {
		for i := 0; i < len(key); i++ {
			if key[i] >= utf8.RuneSelf || ('A' <= key[i] && key[i] <= 'Z') {
				return true
			}
		}
	}
	return false
}

// hasFoldedDuplicateKeys loopt de JSON-tokens af en zoekt per object naar
// sleutels die na foldJSONName gelijk zijn. Onleesbare JSON telt niet: die
// weigert decodeParams al.
func hasFoldedDuplicateKeys(raw json.RawMessage) bool {
	dec := json.NewDecoder(bytes.NewReader(raw))
	var walk func() (bool, error)
	walk = func() (bool, error) {
		tok, err := dec.Token()
		if err != nil {
			return false, err
		}
		switch tok {
		case json.Delim('{'):
			seen := map[string]bool{}
			for dec.More() {
				keyTok, err := dec.Token()
				if err != nil {
					return false, err
				}
				key, _ := keyTok.(string)
				folded := foldJSONName(key)
				if seen[folded] {
					return true, nil
				}
				seen[folded] = true
				if dup, err := walk(); dup || err != nil {
					return dup, err
				}
			}
			_, err := dec.Token()
			return false, err
		case json.Delim('['):
			for dec.More() {
				if dup, err := walk(); dup || err != nil {
					return dup, err
				}
			}
			_, err := dec.Token()
			return false, err
		}
		return false, nil
	}
	dup, _ := walk()
	return dup
}
