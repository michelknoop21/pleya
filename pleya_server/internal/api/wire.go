package api

import (
	"encoding/json"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/id"
)

// FeatureLevel is wat deze implementatie van het protocol begrijpt.
//
// Het zegt niets over wat deze server aanbiedt; daarvoor is capabilities
// leidend. Een client die uit een hoog level afleidt dat een functie bestaat
// redeneert verkeerd, en dat is precies waarom de twee velden apart staan.
const FeatureLevel = 1

// Info is het antwoord van GET /info.
type Info struct {
	Protocol     InfoProtocol `json:"protocol"`
	Server       InfoServer   `json:"server"`
	Capabilities Capabilities `json:"capabilities"`
	Auth         InfoAuth     `json:"auth"`
}

// InfoProtocol draagt de versie en het profiel.
type InfoProtocol struct {
	Major        int    `json:"major"`
	FeatureLevel int    `json:"feature_level"`
	Profile      string `json:"profile"`
}

// InfoServer draagt een id en één onderhandelingsvlag. Geen servernaam, geen
// versie en geen buildnummer: die zijn nuttig bij foutzoeken en staan daarom in
// GET /server, achter authenticatie. Een versienummer aan de buitenkant vertelt
// een scanner precies welke bekende zwakke plekken het proberen waard zijn.
type InfoServer struct {
	ID string `json:"id"`

	// SetupAcceptsName (J.2 rij 10) zegt dat POST /auth/setup het veld
	// server_name aanneemt. Hier en niet in Capabilities: het is geen functie
	// die aan of uit staat maar een eigenschap van dat ene endpoint, en het is
	// het enige veld dat een client vóór het inloggen moet weten. SetupRequest
	// is gesloten, dus zonder deze vlag stuurt een client server_name niet.
	SetupAcceptsName bool `json:"setup_accepts_name"`
}

// InfoAuth zegt hoe er ingelogd kan worden.
type InfoAuth struct {
	Methods       []string `json:"methods"`
	SetupRequired bool     `json:"setup_required"`
}

// Capabilities is wat deze server werkelijk aanbiedt, en is altijd leidend.
type Capabilities struct {
	PushNotifications      bool `json:"push_notifications,omitempty"`
	PushRichContent        bool `json:"push_rich_content,omitempty"`
	PlaybackSubtitles      bool `json:"playback_subtitles"`
	EmbeddedSubtitles      bool `json:"embedded_subtitles"`
	AssistantMemory        bool `json:"assistant_memory"`
	Browse                 bool `json:"browse"`
	Search                 bool `json:"search"`
	Artwork                bool `json:"artwork"`
	WatchState             bool `json:"watch_state"`
	PlaybackQuality        bool `json:"playback_quality"`
	PlaybackAudioSelection bool `json:"playback_audio_selection"`
	// PlaybackStartPosition: POST /playback/plan kent start_position_ms en een
	// omzetting begint daar.
	PlaybackStartPosition bool `json:"playback_start_position"`
	PlaybackPlan          bool `json:"playback_plan"`
	Transcode             bool `json:"transcode"`
	Downloads             bool `json:"downloads"`
	// Backups (venster 7, S25). Aan zodra de back-upservice en de wachtrij er
	// zijn: GET/POST /backups, GET /backups/{id} en de hersteltest en restore
	// eronder bestaan dan voor klasse admin.
	Backups  bool `json:"backups"`
	LiveTV   bool `json:"live_tv"`
	Realtime bool `json:"realtime"`

	// Filters (venster 3, D1.5). Aan zodra /libraries/{id}/items de filter- en
	// sorteerparameters uit D1 kent en /libraries/{id}/facets bestaat. Belooft
	// niets over boeken.
	Filters bool `json:"filters"`

	// ExternalIDLookup (unified). Aan zodra /libraries/{id}/items de parameter
	// external_id kent en Item.external_ids bestaat. Een server zonder de vlag
	// negeert de parameter stil en levert de hele bibliotheek.
	ExternalIDLookup bool `json:"external_id_lookup"`
	// RelatedItems en PersonItems (golf 2 van het pariteitsplan): de leesroutes
	// GET /items/{item_id}/related en GET /people/{person}/items bestaan.
	RelatedItems            bool `json:"related_items"`
	PersonItems             bool `json:"person_items"`
	AppliedExternalIdentity bool `json:"applied_external_identity"`
	ArtworkChoices          bool `json:"artwork_choices"`
	MetadataOverrides       bool `json:"metadata_overrides"`
	MetadataSearch          bool `json:"metadata_search"`
	MetadataMatchStatus     bool `json:"metadata_match_status"`

	// History, Favorites, Ratings en TrackPreferences (venster 6 deel 2, S20).
	// Elk is aan zodra de persoonlijke opslag er is; ze belooft niets over
	// verzamelingen.
	History          bool `json:"history"`
	Favorites        bool `json:"favorites"`
	Ratings          bool `json:"ratings"`
	TrackPreferences bool `json:"track_preferences"`

	// Collections en Playlists (venster 6 deel 1, S19, DEC-190). Aan zodra de
	// routes er zijn; de tabellen komen met de migraties mee, dus er is geen
	// toestand waarin de server ze niet heeft. Twee vlaggen omdat het twee
	// resources zijn en een client ze los toont.
	Collections bool `json:"collections"`
	Playlists   bool `json:"playlists"`

	// ManagementOperations (G1, Roadmap C-05/S16). Aan zodra de routes onder
	// /management en /auth/webauthn bestaan. Afwezig betekent dat de server G1
	// niet kent.
	ManagementOperations bool `json:"management_operations,omitempty"`

	// PersonalData (DEC-187, S20.4). Aan zodra de persoonlijke opslag er is:
	// DELETE /history, DELETE /history/{id}, kind op GET /history en GET /ratings
	// bestaan. Eén vlag, omdat een client ze niet los hoeft te onderhandelen. Een
	// eigen vlag naast history en ratings, omdat een oudere server met die twee
	// vlaggen op waar kind stil negeert en de andere routes niet kent.
	PersonalData bool `json:"personal_data"`

	// ItemActivity (DEC-169, activiteit van het huishouden). Aan zodra de
	// persoonlijke opslag er is: GET /items/{id}/activity en de opt-out onder
	// /users/me/activity-sharing bestaan dan samen, want het ene zonder het
	// andere zou activiteit tonen die niemand kan regelen.
	ItemActivity bool `json:"item_activity"`

	// ArtworkSizes (venster 3, C1). Aan zodra /artwork/{id} afgeleide maten van de
	// ladder kan maken. Belooft niets over andere routes.
	ArtworkSizes      bool `json:"artwork_sizes"`
	ArtworkCacheAdmin bool `json:"artwork_cache_admin"`

	// LibraryMaintenance (DEC-209, bibliotheekonderhoud). Aan zodra POST
	// /libraries/{id}/empty-trash en /refresh-metadata bestaan; legen vraagt de
	// wachtrij, net als de scan.
	LibraryMaintenance bool `json:"library_maintenance"`
	// MediaDelete (DEC-212, media verwijderen). Aan als de beheerder het
	// verwijderen aanzette en minstens één mediaroot bij het opstarten
	// schrijfbaar bleek. Weggelaten als het uit staat, zodat het antwoord van
	// een server zonder deze functie byte voor byte gelijk blijft.
	MediaDelete bool `json:"media_delete,omitempty"`

	// WatchStateTree (DEC-210, kijkstatus van een seizoen of serie). POST
	// /items/{id}/watch-state markeert een item met alles eronder in één
	// transactie. ItemMetadataRefresh (DEC-210, metadata per titel): POST
	// /items/{id}/refresh-metadata bestaat voor klasse admin. ScanSchedule
	// (DEC-210, volgende scan): Library draagt next_scan_at voor klasse admin.
	WatchStateTree      bool `json:"watch_state_tree"`
	ItemMetadataRefresh bool `json:"item_metadata_refresh"`
	ScanSchedule        bool `json:"scan_schedule"`

	// Users (DEC-121). Aan sinds stap 4 van PS-9: de vijf endpoints onder
	// /users bestaan, en /auth/login verifieert tegen users en niet meer tegen
	// alleen de owner-rij. Een client die deze vlag ziet mag ervan uitgaan dat
	// een tweede gebruiker kan bestaan en kan inloggen.
	Users bool `json:"users"`

	// PS-4. Twee vlaggen die de client vertellen dat hij de velden uit DEC-049
	// en het endpoint uit DEC-051 mag gebruiken. WatchStateEvent is gesloten,
	// dus zonder deze onderhandeling zou een client die base_revision meestuurt
	// een 400 krijgen van een oudere server.
	WatchStateOwnership bool `json:"watch_state_ownership"`
	StreamSessions      bool `json:"stream_sessions"`

	// StreamSessionEnd (S14.8): DELETE /auth/stream-session/{id} bestaat en de
	// grens telt toestellen die kijken. Eén vlag voor beide, want een client
	// heeft ze samen nodig om te weten wat een 429 betekent.
	StreamSessionEnd bool `json:"stream_session_end"`

	// WatchStateCopy (voorstel DEC-206, kopie zonder kijkactie): de server kent `copy` op
	// WatchStateEvent. Hetzelfde gesloten schema, dus dezelfde onderhandeling.
	WatchStateCopy bool `json:"watch_state_copy"`

	// Sessions (DEC-123, DEC-124). Aan sinds stap 6 van PS-9. De vlag zegt drie
	// dingen tegelijk: de client mag device_id en device_name meesturen bij
	// login en setup, GET/DELETE /sessions en POST /auth/logout bestaan, en een
	// ingetrokken sessie is binnen twee seconden ongeldig, ook voor een lopende
	// stream (DEC-120).
	Sessions bool `json:"sessions"`

	// APITokens (RB-20, J.2 rij 12 en 13). Aan sinds S1.5. De vlag zegt dat
	// POST en GET /auth/api-tokens bestaan en dat Session kind en scope draagt.
	// Hij staat naast `sessions` en niet erin: een client die sessies kent maar
	// deze vlag niet ziet, toont het sessieoverzicht zonder de tokenkolom, en
	// dat is een geldig scherm.
	APITokens bool `json:"api_tokens"`

	// CookieAuth (RB-29, J.2 rij 16). Aan sinds S1.8. De vlag zegt dat
	// POST /auth/login en POST /auth/refresh het veld credential_mode kennen en
	// het refreshcredential desgevraagd in een HttpOnly-cookie zetten. Beide
	// bodies zijn gesloten, dus zonder deze onderhandeling zou een client die
	// credential_mode meestuurt een weigering krijgen van een oudere server in
	// plaats van een veld dat stil wegvalt.
	CookieAuth bool `json:"cookie_auth"`
	// CookieUpgrade zegt dat POST /auth/refresh credential_mode cookie_upgrade kent. Een
	// aparte vlag: cookie_auth bestaat al op servers die die waarde weigeren, en een
	// browser die hem daar stuurt verliest zijn sessie.
	CookieUpgrade bool `json:"cookie_upgrade"`
	// RefreshAttempt zegt dat POST /auth/refresh het optionele attempt_id kent (DEC-204,
	// refresh-pogingskenmerk). Een eigen vlag om dezelfde reden als cookie_upgrade: de
	// body is gesloten, dus een server zonder dit veld weigert de hele aanvraag met
	// auth.token_invalid, en een client die dat voor een oordeel over zijn token houdt,
	// logt uit.
	RefreshAttempt bool `json:"refresh_attempt"`

	// Administration (J.2 rij 1). Aan sinds S1.6, en hij dekt wat S1.2 tot en
	// met S1.5 hebben gebouwd: GET/PATCH /settings, de vier routes onder
	// /server, GET /stream-sessions en GET /audit.
	//
	// Eén vlag voor het hele oppervlak. Een client die zes vlaggen zou moeten
	// lezen krijgt zes vragen met altijd hetzelfde antwoord, want de routes
	// kwamen samen. En de vlag is netheid en geen beveiliging: de server
	// weigert onafhankelijk ervan met 404 voor wie er niet bij mag.
	Administration bool `json:"administration"`

	// MCP (RB-19, RB-20, J.2 rij 15). Uit, en dat blijft zo tot slice S16 de
	// laag werkelijk bouwt. Hij staat er nu al omdat het protocolvenster nu
	// open is: een vlag die pas met de implementatie meekomt zou een tweede
	// venster kosten voor een boolean.
	MCP bool `json:"mcp"`
}

// ServerDetail is het antwoord van GET /server.
//
// De eerste vier velden zijn klasse authenticated en staan er sinds PS-2. De
// negen daaronder gaan alleen mee voor klasse admin: acht met S1.3 (J.2 rij 3)
// en web_origin met S1.8. Ze beschrijven hoe deze server draait, en dat is voor
// een huisgenoot geen informatie maar een verkenning.
//
// cors_origins staat er bewust niet bij. Die lijst is beleid en geen adres, en
// een opsomming van vertrouwde origins vertelt precies welke herkomst het
// proberen waard is; hij staat in GET /settings en verder nergens.
//
// Pointers en geen kale waarden, want het verschil tussen "afwezig" en "leeg"
// draagt hier betekenis. Een lid ziet public_url niet; een beheerder van een
// server zonder publiek adres ziet hem als lege tekst, en dat is een ander
// antwoord op een andere vraag.
type ServerDetail struct {
	ID        string `json:"id"`
	Name      string `json:"name"`
	Version   string `json:"version"`
	StartedAt string `json:"started_at"`

	PublicURL      *string             `json:"public_url,omitempty"`
	WebOrigin      *string             `json:"web_origin,omitempty"`
	Listen         *string             `json:"listen,omitempty"`
	BehindProxy    *bool               `json:"behind_proxy,omitempty"`
	TrustedProxies *[]string           `json:"trusted_proxies,omitempty"`
	Build          *string             `json:"build,omitempty"`
	Database       *ServerDatabaseWire `json:"database,omitempty"`
	FFprobe        *ServerFFprobeWire  `json:"ffprobe,omitempty"`
	Health         *ServerHealthWire   `json:"health,omitempty"`
	MCP            *ServerMCPWire      `json:"mcp,omitempty"`
}

// ServerMCPWire is de MCP-beheerlaag in GET /server, klasse admin (J.2 rij 15).
//
// Zolang capabilities.mcp uit staat draagt hij enabled false en tool_count 0,
// zonder url. Dat is een ander antwoord dan een afwezig object: het eerste zegt
// "de laag bestaat en staat uit", het tweede "deze server kent de vraag niet".
type ServerMCPWire struct {
	Enabled   bool    `json:"enabled"`
	URL       *string `json:"url,omitempty"`
	ToolCount int     `json:"tool_count"`
}

// TokenPair is wat setup, login en refresh teruggeven.
//
// RefreshToken draagt omitempty sinds S1.8: in cookiemodus zit het credential in
// de cookie pleya_refresh en hoort het niet in het lichaam. Het weglaten is het
// hele punt van RB-29, want een refreshtoken dat óók in het antwoord staat is met
// één regel JavaScript alsnog te lezen. Voor een client die credential_mode niet
// stuurt staat het er altijd; zie hoofdstuk 17d.1 voor de compatibiliteitstoets.
type TokenPair struct {
	AccessToken  string `json:"access_token"`
	RefreshToken string `json:"refresh_token,omitempty"`
	TokenType    string `json:"token_type"`
	ExpiresInMs  int64  `json:"expires_in_ms"`
}

// StreamToken is het kortlevende token voor bytes.
type StreamToken struct {
	StreamToken string `json:"stream_token"`
	ExpiresAt   string `json:"expires_at"`
}

// Library is één bibliotheek op de lijn.
//
// managed, scan_interval_seconds en scan_on_start gaan sinds S2.2 alleen mee
// voor klasse admin (J.3): voor een huisgenoot is dat geen kijkinformatie maar
// beheerdetail. scan_interval_seconds is ook voor een admin nullable (NULL
// betekent: gebruik de globale interval), dus dit veld draagt een pointer naar
// een pointer: de buitenste beslist of het veld er voor deze rol bij staat, de
// binnenste of de waarde zelf null is. roots[] en last_scan volgen met S2.3 en
// S2.4, wanneer er ook werkelijk iets zinnigs in te vullen is.
type Library struct {
	ID        string `json:"id"`
	Title     string `json:"title"`
	Kind      string `json:"kind"`
	ItemCount int    `json:"item_count"`

	// Permission is het eigen recht van de aanvrager (S23.4): view, download of
	// manage. Alleen op GET /libraries.
	Permission *string `json:"permission,omitempty"`

	Managed             *string `json:"managed,omitempty"`
	ScanIntervalSeconds **int   `json:"scan_interval_seconds,omitempty"`
	ScanOnStart         *bool   `json:"scan_on_start,omitempty"`

	// NextScanAt is het tijdstip van de volgende geplande scan, alleen voor
	// klasse admin en alleen onder capabilities.scan_schedule (DEC-210, volgende
	// scan). null betekent: er is geen geplande scan.
	NextScanAt **string `json:"next_scan_at,omitempty"`
}

// LibraryList is het antwoord van GET /libraries.
type LibraryList struct {
	Items []Library `json:"items"`
}

// CreateLibraryRequest is de gesloten aanvraagbody van POST /libraries (J.3).
type CreateLibraryRequest struct {
	Title               string   `json:"title"`
	Kind                string   `json:"kind"`
	RootPaths           []string `json:"root_paths"`
	ScanIntervalSeconds *int     `json:"scan_interval_seconds"`
	ScanOnStart         *bool    `json:"scan_on_start"`
}

// UpdateLibraryRequest is de gesloten aanvraagbody van PATCH /libraries/{id}
// (J.3). Elk veld is een pointer: afwezig betekent onveranderd.
//
// scan_interval_seconds is bovendien zelf nullable, en heeft daarom een kale
// (niet-pointer) json.RawMessage: encoding/json zet een `*json.RawMessage` bij
// het JSON-literaal null zelf op nil, vóórdat RawMessage's eigen
// UnmarshalJSON ooit wordt aangeroepen, en dan is "niet meegestuurd" en
// "meegestuurd met null" opnieuw hetzelfde ongeval als bij een kale `*int`. Een
// niet-pointer json.RawMessage krijgt zijn UnmarshalJSON wél aangeroepen op
// null en bewaart dan de letterlijke bytes `null`; alleen een afwezige sleutel
// laat het veld op zijn Go-zero (een nil slice) staan. Zie
// TestUpdateLibraryScanIntervalDistinguishesAbsentFromNull in de catalog-laag
// voor het gedrag dat dit onderscheid mogelijk maakt.
// Title en Kind zijn zelf ook niet-nullable velden en dragen daarom dezelfde
// kale json.RawMessage als scan_interval_seconds: {"title": null} moet 400
// geven en geen stille no-op, en een *string kan "afwezig" en "null" niet uit
// elkaar houden.
type UpdateLibraryRequest struct {
	Title               json.RawMessage `json:"title"`
	Kind                json.RawMessage `json:"kind"`
	RootPaths           *[]string       `json:"root_paths"`
	ScanIntervalSeconds json.RawMessage `json:"scan_interval_seconds"`
	ScanOnStart         *bool           `json:"scan_on_start"`
}

// DeleteLibraryRequest is de gesloten aanvraagbody van DELETE /libraries/{id}
// (K rij 16, J.3): confirm moet letterlijk de titel van de bibliotheek zijn.
type DeleteLibraryRequest struct {
	Confirm string `json:"confirm"`
}

// Artwork draagt de ids van de beschikbare afbeeldingen.
type Artwork struct {
	PosterID   *string `json:"poster_id"`
	BackdropID *string `json:"backdrop_id"`
	// LogoID is het titellogo van de toegepaste providermatch; null zonder.
	LogoID *string `json:"logo_id"`
}

// VideoStream is één videospoor.
type VideoStream struct {
	ID        string   `json:"id"`
	Index     int      `json:"index"`
	Codec     string   `json:"codec"`
	Profile   *string  `json:"profile"`
	Width     *int     `json:"width"`
	Height    *int     `json:"height"`
	BitDepth  *int     `json:"bit_depth"`
	FrameRate *float64 `json:"frame_rate"`

	// ColorTransfer en DoviProfile zijn rauw zoals ffprobe ze gaf: de
	// overdrachtsfunctie (smpte2084 is HDR10, arib-std-b67 is HLG) en het Dolby
	// Vision-profiel. Null is onbekend, niet "SDR".
	ColorTransfer *string `json:"color_transfer"`
	DoviProfile   *int    `json:"dovi_profile"`
}

// AudioStream is één audiospoor.
type AudioStream struct {
	ID        string  `json:"id"`
	Index     int     `json:"index"`
	Codec     string  `json:"codec"`
	Channels  *int    `json:"channels"`
	Language  *string `json:"language"`
	Title     *string `json:"title"`
	IsDefault bool    `json:"is_default"`
}

// SubtitleStream is één ondertitelspoor, ingebed of los.
//
// Extern heeft een url en geen index; ingebed heeft een index en geen url. De
// booleans zijn expliciet en geen afleiding uit de titel.
type SubtitleStream struct {
	ID                string  `json:"id"`
	Index             *int    `json:"index"`
	Format            string  `json:"format"`
	Language          *string `json:"language"`
	Title             *string `json:"title"`
	IsDefault         bool    `json:"is_default"`
	IsForced          bool    `json:"is_forced"`
	IsHearingImpaired bool    `json:"is_hearing_impaired"`
	IsExternal        bool    `json:"is_external"`
	URL               *string `json:"url"`
}

// Version is één versie van een item.
type Version struct {
	ID              string           `json:"id"`
	Container       string           `json:"container"`
	DurationMs      int64            `json:"duration_ms"`
	FileCount       int              `json:"file_count"`
	Edition         *string          `json:"edition"`
	VideoStreams    []VideoStream    `json:"video_streams"`
	AudioStreams    []AudioStream    `json:"audio_streams"`
	SubtitleStreams []SubtitleStream `json:"subtitle_streams"`

	// SizeBytes is de som van de aanwezige mediabestanden van de versie, dezelfde
	// bestanden die FileCount telt; null als die som nul is.
	SizeBytes *int64 `json:"size_bytes"`
	// BitrateBps is de bitrate van de container zoals ffprobe hem gaf, of null.
	BitrateBps *int64 `json:"bitrate_bps"`
}

// UserState is de leeskant van kijkstatus.
//
// Een item dat de identiteit nooit heeft aangeraakt draagt null, en dat is hoe
// een client het verschil ziet tussen "op nul begonnen" en "nooit geopend".
type UserState struct {
	PositionMs int64  `json:"position_ms"`
	Watched    bool   `json:"watched"`
	PlayCount  int    `json:"play_count"`
	UpdatedAt  string `json:"updated_at"`

	// Revision is de causaliteitsanker uit DEC-049. De client bewaart hem en
	// stuurt hem terug als base_revision.
	Revision *int64 `json:"revision,omitempty"`

	// OwnedByThisSession staat alleen in het antwoord op POST /watch-state.
	// Weglaten in een itemantwoord is met opzet: daar is er geen sessie om de
	// vraag op te beantwoorden.
	OwnedByThisSession *bool `json:"owned_by_this_session,omitempty"`
}

// WatchStateEvent is de aanvraagbody van POST /watch-state.
//
// De velden staan als pointer waar hun afwezigheid betekenis draagt.
// base_revision is daar het duidelijkste geval: nul is een geldige claim (de
// toestand bestaat nog niet) en weglaten betekent "geen claim", en die twee
// mogen niet samenvallen.
type WatchStateEvent struct {
	ItemID       string `json:"item_id"`
	SessionID    string `json:"session_id"`
	PositionMs   int64  `json:"position_ms"`
	DurationMs   *int64 `json:"duration_ms"`
	OccurredAt   string `json:"occurred_at"`
	Completed    bool   `json:"completed"`
	Action       string `json:"explicit_action"`
	Cause        string `json:"cause"`
	BaseRevision *int64 `json:"base_revision"`
	Backlog      bool   `json:"backlog"`
	Copy         bool   `json:"copy"`
}

// WatchStateEntry is één regel in de lijst van GET /watch-state.
type WatchStateEntry struct {
	ItemID string    `json:"item_id"`
	State  UserState `json:"state"`
}

// WatchStatePage is een pagina kijkstatusregels.
type WatchStatePage struct {
	Items         []WatchStateEntry `json:"items"`
	NextCursor    *string           `json:"next_cursor"`
	TotalEstimate *int              `json:"total_estimate"`
}

// StreamSession is het antwoord van POST /auth/stream-session.
//
// Draagt uitsluitend de niet-geheime helft. Het geheim reist in de cookie en
// komt nooit in een body, een URL of een logregel.
type StreamSession struct {
	StreamSessionID string `json:"stream_session_id"`
	ExpiresAt       string `json:"expires_at"`
}

// Item is één item op de lijn.
type Item struct {
	ID                  string   `json:"id"`
	Kind                string   `json:"kind"`
	Title               string   `json:"title"`
	SortTitle           *string  `json:"sort_title"`
	Year                *int     `json:"year"`
	AddedAt             string   `json:"added_at"`
	Summary             *string  `json:"summary"`
	Genres              []string `json:"genres"`
	ContentRating       *string  `json:"content_rating"`
	People              []Person `json:"people"`
	DurationMs          *int64   `json:"duration_ms"`
	ParentID            *string  `json:"parent_id"`
	Index               *int     `json:"index"`
	ChildCount          *int     `json:"child_count"`
	EpisodeCount        *int     `json:"episode_count"`
	WatchedEpisodeCount *int     `json:"watched_episode_count"`

	// ExternalIDs staat er alleen als de server een bewezen providermatch heeft;
	// anders null. Een client die het veld niet kent negeert het (regel 1, §3).
	ExternalIDs *ExternalIDs `json:"external_ids"`
	// AppliedExternalIDs is publicatiebewijs, ook tijdens een nieuwe pending/failure.
	AppliedExternalIDs *ExternalIDs `json:"applied_external_ids"`
	// EpisodeExternalIDs en AirDate: het eigen providernummer en de uitzenddatum
	// van een aflevering, alleen onder een toegepaste serie-match; anders null.
	EpisodeExternalIDs *ExternalIDs `json:"episode_external_ids"`
	AirDate            *string      `json:"air_date"`
	// EpisodeFactsBasis zegt waarop die twee berusten ("position": afgeleid van
	// seizoen en nummer, niet waargenomen aan het bestand); null zonder een van beide.
	EpisodeFactsBasis *string `json:"episode_facts_basis"`

	// De providergegevens van golf 2 (S28.3 tot S28.7): alleen op een film of
	// serie, alleen zolang de match waaronder ze zijn opgehaald de toegepaste
	// is; anders null. AudienceRating is een publiekscijfer, geen oordeel van
	// critici, en staat los van Rating (de waardering van de aanvrager).
	AudienceRating *AudienceRating `json:"audience_rating"`
	Tagline        *string         `json:"tagline"`
	OriginalTitle  *string         `json:"original_title"`
	Studios        []string        `json:"studios"`
	Countries      []string        `json:"countries"`

	// Favorite en Rating zijn de aantekeningen van de aanvrager bij dit item
	// (S20). Ze staan los van user_state: een favoriet die nooit is gekeken heeft
	// geen kijkstatus, en null betekent daar "nooit geopend".
	Favorite  bool       `json:"favorite"`
	Rating    *int       `json:"rating"`
	Artwork   Artwork    `json:"artwork"`
	Versions  []Version  `json:"versions"`
	UserState *UserState `json:"user_state"`
}

// ExternalIDs zijn de nummers bij externe catalogi. IMDB en TVDB staan er
// alleen naast een TMDB-nummer en alleen als TMDB ze bij die titel opgeeft; de
// sleutels ontbreken anders, zodat een antwoord zonder die nummers byte voor
// byte is wat het was.
type ExternalIDs struct {
	TMDB *int    `json:"tmdb"`
	IMDB *string `json:"imdb,omitempty"`
	TVDB *int    `json:"tvdb,omitempty"`
}

func mapExternalIDs(in catalog.ExternalIDs) *ExternalIDs {
	if in.IsZero() {
		return nil
	}
	return &ExternalIDs{TMDB: in.TMDB, IMDB: in.IMDB, TVDB: in.TVDB}
}

// AudienceRating is het publiekscijfer van een externe catalogus.
type AudienceRating struct {
	Value  float64 `json:"value"`
	Votes  int     `json:"votes"`
	Source string  `json:"source"`
}

// Person is één persoon bij een item (B4).
type Person struct {
	Name      string  `json:"name"`
	Role      string  `json:"role"`
	Character *string `json:"character"`
	// ExternalIDs is het persoonsnummer bij de provider, voor
	// GET /people/{person}/items; null bij een naam zonder nummer.
	ExternalIDs *ExternalIDs `json:"external_ids"`
}

// mapPeople is de enige weg van het opgeslagen persoonsrecord naar de lijn: de
// portretverwijzing van de provider gaat hier niet mee.
func mapPeople(in []catalog.Person) []Person {
	if len(in) == 0 {
		return nil
	}
	out := make([]Person, 0, len(in))
	for _, p := range in {
		person := Person{Name: p.Name, Role: p.Role, Character: optString(p.Character)}
		if p.TMDBID > 0 {
			n := p.TMDBID
			person.ExternalIDs = &ExternalIDs{TMDB: &n}
		}
		out = append(out, person)
	}
	return out
}

// mapProviderFacts zet de providergegevens van de toegepaste match op het item.
func mapProviderFacts(out *Item, f *catalog.ProviderFacts) {
	if f == nil {
		return
	}
	if f.Votes > 0 && f.Rating > 0 {
		out.AudienceRating = &AudienceRating{Value: f.Rating, Votes: f.Votes, Source: catalog.ProviderTMDB}
	}
	out.Tagline = optString(f.Tagline)
	out.OriginalTitle = optString(f.OriginalTitle)
	if len(f.Studios) > 0 {
		out.Studios = f.Studios
	}
	if len(f.Countries) > 0 {
		out.Countries = f.Countries
	}
}

// ItemPage is een pagina items.
type ItemPage struct {
	Items         []Item  `json:"items"`
	NextCursor    *string `json:"next_cursor"`
	TotalEstimate *int    `json:"total_estimate"`
}

// mapItem vertaalt een domeinitem naar het wire-type.
//
// Dit is de expliciete mapper waar hoofdstuk 12.1 om vraagt. De veldnamen aan
// deze kant zijn backend-neutraal en volgen het protocol; dat het interne model
// andere namen draagt is toegestaan.
func mapItem(it catalog.Item) Item {
	out := Item{
		ID:                 it.ID.String(),
		Kind:               it.Kind,
		Title:              it.Title,
		SortTitle:          optString(it.SortTitle),
		Year:               it.Year,
		AddedAt:            formatTime(it.AddedAt),
		Summary:            it.Summary,
		Genres:             it.Genres,
		ContentRating:      it.ContentRating,
		People:             mapPeople(it.People),
		DurationMs:         it.DurationMs,
		ParentID:           optID(it.ParentID),
		Index:              it.Index,
		ChildCount:         it.ChildCount,
		EpisodeCount:       it.EpisodeCount,
		ExternalIDs:        mapExternalIDs(it.ExternalIDs),
		AppliedExternalIDs: mapExternalIDs(it.AppliedExternalIDs),
		EpisodeExternalIDs: mapExternalIDs(it.EpisodeExternalIDs),
		AirDate:            it.AirDate,
		EpisodeFactsBasis:  optString(it.EpisodeFactsBasis),
		Artwork: Artwork{
			PosterID:   optID(it.PosterID),
			BackdropID: optID(it.BackdropID),
			LogoID:     optID(it.LogoID),
		},
		Versions: make([]Version, 0, len(it.Versions)),
		// UserState en WatchedEpisodeCount verschillen per aanvrager; die zet
		// hydrateItems erop.
		UserState: nil,
	}

	mapProviderFacts(&out, it.Facts)

	for _, v := range it.Versions {
		out.Versions = append(out.Versions, mapVersion(v))
	}
	return out
}

func mapVersion(v catalog.Version) Version {
	out := Version{
		ID:              v.ID.String(),
		Container:       v.Container,
		DurationMs:      v.DurationMs,
		FileCount:       v.FileCount,
		SizeBytes:       optSize(v.SizeBytes),
		BitrateBps:      v.BitrateBps,
		Edition:         optString(v.Edition),
		VideoStreams:    []VideoStream{},
		AudioStreams:    []AudioStream{},
		SubtitleStreams: []SubtitleStream{},
	}

	for _, st := range v.Streams {
		switch st.Kind {
		case "video":
			out.VideoStreams = append(out.VideoStreams, VideoStream{
				ID:        st.ID.String(),
				Index:     derefInt(st.Index),
				Codec:     st.Codec,
				Profile:   optString(st.Profile),
				Width:     st.Width,
				Height:    st.Height,
				BitDepth:  st.BitDepth,
				FrameRate: st.FrameRate,

				ColorTransfer: optString(st.ColorTransfer),
				DoviProfile:   st.DoviProfile,
			})
		case "audio":
			out.AudioStreams = append(out.AudioStreams, AudioStream{
				ID:        st.ID.String(),
				Index:     derefInt(st.Index),
				Codec:     st.Codec,
				Channels:  st.Channels,
				Language:  optString(st.Language),
				Title:     optString(st.Title),
				IsDefault: st.IsDefault,
			})
		case "subtitle":
			// Een ondertitelspoor zonder formaat dat het protocol kent hoort er
			// niet op: format is verplicht, en een client kan met een formaat dat
			// de specificatie niet noemt niets beginnen.
			if st.SubtitleFormat == "" {
				continue
			}
			sub := SubtitleStream{
				ID:                st.ID.String(),
				Index:             st.Index,
				Format:            st.SubtitleFormat,
				Language:          optString(st.Language),
				Title:             optString(st.Title),
				IsDefault:         st.IsDefault,
				IsForced:          st.IsForced,
				IsHearingImpaired: st.IsHearingImpaired,
				IsExternal:        st.IsExternal,
			}
			if st.IsExternal {
				url := "/pleya/v1/subtitles/" + st.ID.String()
				sub.URL = &url
				sub.Index = nil
			}
			out.SubtitleStreams = append(out.SubtitleStreams, sub)
		}
	}
	return out
}

func mapPage(p catalog.Page, total *int) ItemPage {
	out := ItemPage{
		Items:         make([]Item, 0, len(p.Items)),
		TotalEstimate: total,
	}
	for _, it := range p.Items {
		out.Items = append(out.Items, mapListItem(it))
	}
	if p.NextCursor != "" {
		c := p.NextCursor
		out.NextCursor = &c
	}
	return out
}

// mapListItem is mapItem voor een item in een lijst. Een castlijst die van de
// provider komt (herkenbaar aan een persoonsnummer) gaat alleen op het detail
// mee: tot twintig acteurs en vijftien makers per titel zou elke lijstpagina
// honderden kilobytes groter maken dan ze was. Een lijst uit een .nfo of van de
// beheerder gaat mee zoals altijd.
func mapListItem(it catalog.Item) Item {
	out := mapItem(it)
	for _, p := range it.People {
		if p.TMDBID > 0 {
			out.People = nil
			break
		}
	}
	return out
}

// formatTime is RFC 3339 in UTC met een Z-achtervoegsel, zoals hoofdstuk 2 van
// de specificatie voorschrijft.
func formatTime(t time.Time) string {
	return t.UTC().Format("2006-01-02T15:04:05Z")
}

// optSize: nul bytes is geen grootte waar een client iets mee kan vergelijken
// (een leeg bestand, of een versie waarvan niets aanwezig is), dus null.
func optSize(v int64) *int64 {
	if v <= 0 {
		return nil
	}
	return &v
}

func optString(v string) *string {
	if v == "" {
		return nil
	}
	return &v
}

func optID(v *id.ID) *string {
	if v == nil {
		return nil
	}
	s := v.String()
	return &s
}

func derefInt(v *int) int {
	if v == nil {
		return 0
	}
	return *v
}

// FacetValue is één waarde van een facet (schema FacetValue).
type FacetValue struct {
	Value string `json:"value"`
	Count int    `json:"count"`
}

// WatchFacet zijn de drie kijktellingen voor de aanvrager.
type WatchFacet struct {
	Unwatched  int `json:"unwatched"`
	InProgress int `json:"in_progress"`
	Watched    int `json:"watched"`
}

// Facets is het antwoord van GET /libraries/{id}/facets (D1.3).
type Facets struct {
	Genres         []FacetValue `json:"genres"`
	Years          []FacetValue `json:"years"`
	ContentRatings []FacetValue `json:"content_ratings"`
	AudioLanguages []FacetValue `json:"audio_languages"`
	Resolutions    []FacetValue `json:"resolutions"`
	Watch          WatchFacet   `json:"watch"`
}
