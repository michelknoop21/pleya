// Package api is de HTTP-laag die het Pleya Protocol v1 implementeert.
//
// De wire-types staan hier en nergens anders. Hoofdstuk 12.1 van de
// architectuur is daar stellig over: wire-types en domeintypes zijn twee dingen,
// met een expliciete mapper ertussen, en de HTTP-laag kent alleen het wire-type.
// De bestaande fout die die regel oplevert staat in pleya_share_protocol.dart,
// waar server en client aan hetzelfde Dart-model vastzitten.
package api

import (
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"syscall"

	"github.com/edde746/plezy/pleya_server/internal/database"
)

// Error is de enige foutvorm die dit protocol kent.
//
// De code is het contract; het bericht is voor logs en niet voor de UI. Een
// client vertaalt codes naar tekst en mag nooit op de tekst matchen.
type Error struct {
	Code      string         `json:"code"`
	Message   string         `json:"message"`
	Retryable bool           `json:"retryable"`
	Details   map[string]any `json:"details,omitempty"`
}

type errorEnvelope struct {
	Error Error `json:"error"`
}

// De codes uit hoofdstuk 7.1 van de specificatie. Uitbreiden mag; de betekenis
// van een bestaande code wijzigen niet.
const (
	CodeMemoryNotPermitted = "memory.not_permitted"
	CodeMemoryTooLarge     = "memory.too_large"
	CodeMemoryInvalid      = "memory.invalid"
	CodeMemoryConflict     = "memory.conflict"
	CodeMemoryEpoch        = "memory.epoch_changed"
	CodeMemoryDeleted      = "memory.deleted"
	CodeMemoryLimit        = "memory.limit_reached"
	CodeMemoryDuplicate    = "memory.duplicate"

	CodeInvalidCredentials    = "auth.invalid_credentials"
	CodeTokenExpired          = "auth.token_expired"
	CodeTokenInvalid          = "auth.token_invalid"
	CodeRefreshTokenReused    = "auth.refresh_token_reused"
	CodeSetupRequired         = "auth.setup_required"
	CodeSetupAlreadyCompleted = "auth.setup_already_completed"
	CodeSetupCodeInvalid      = "auth.setup_code_invalid"
	CodeRateLimited           = "auth.rate_limited"

	// De vier codes van PS-9 (DEC-122, protocolwijziging 7). user_not_found en
	// session_not_found volgen de 404-regel van hoofdstuk 7.1: een gebruiker of
	// sessie die de aanvrager niet mag zien bestaat voor hem niet.
	CodeUserNotFound    = "auth.user_not_found"
	CodeUsernameTaken   = "auth.username_taken"
	CodeOwnerImmutable  = "auth.owner_immutable"
	CodeSessionNotFound = "auth.session_not_found"

	// CodeLastAdmin: na deze rolwijziging of dit verwijderen blijft er geen
	// owner of admin over (G1, contractvoorstel hoofdstuk 8). 409 zoals
	// auth.owner_immutable: de aanvraag is geldig, de toestand verbiedt hem.
	CodeLastAdmin = "auth.last_admin"

	// CodePermissionNotAllowed is de code die venster 1 toevoegt voor een
	// rechtencombinatie die de rol van het doel verbiedt (J.2 rij 11): manage
	// voor een restricted (DEC-119 paragraaf 3). Tot nu toe droeg dat geval
	// auth.user_not_found, en dat was de minst onjuiste van wat er stond.
	//
	// Hij hoort bij de 409's en niet bij de 404's, en dat is de uitzondering
	// die de regel bevestigt: de 404-regel verbergt het bestaan van iets dat de
	// aanvrager niet mag zien, maar de aanvrager is hier per definitie een
	// beheerder die de gebruiker en de bibliotheek allebei al mag zien. Er valt
	// niets te verbergen, alleen iets uit te leggen, en een 404 zou dan een
	// beheerder laten zoeken naar een gebruiker die er gewoon is.
	CodePermissionNotAllowed = "auth.permission_not_allowed"

	// CodeScopeExceedsRole is het antwoord van POST /auth/api-tokens op een
	// bereik dat boven de rol van de eigenaar uitkomt (J.2 rij 12, K rij 22).
	//
	// 400 en geen 409: er is geen toestand die dit verzoek in de weg zit en die
	// later anders zou kunnen zijn, het verzoek zelf klopt niet. details draagt
	// het gevraagde bereik en de rol, zodat een beheerscherm kan zeggen wat er
	// mis is zonder de tekst te lezen.
	//
	// De rol in het antwoord is die van de toekomstige eigenaar en niet die van
	// de aanvrager. Dat lekt niets: wie hier komt is de eigenaar zelf, of een
	// beheerder die de rol van zijn gebruikers sowieso ziet in GET /users.
	CodeScopeExceedsRole = "auth.scope_exceeds_role"

	// CodeScopeInsufficient is het antwoord op een route die eigen gegevens
	// onomkeerbaar wijzigt, wanneer een API-token onder bereik admin hem aanroept
	// (17c.2). Geen 404 zoals bij de adminklasse: de route bestaat voor deze
	// gebruiker, alleen dit credential mag er niet door.
	CodeScopeInsufficient = "auth.scope_insufficient"

	// CodeOriginRejected is het antwoord op een aanvraag in cookiemodus vanaf
	// een origin die deze server niet toestaat, of zonder Origin-header
	// (J.2 rij 16, K rij 20). Alleen op POST /auth/login en POST /auth/refresh,
	// en alleen op het cookiepad.
	//
	// 403 en geen 404, en dat is na auth.permission_not_allowed de tweede
	// uitzondering op de 404-regel. Die regel verbergt het bestaan van een
	// resource die de aanvrager niet mag zien; hier is de resource klasse public
	// en staat zijn bestaan in de specificatie. Wat geweigerd wordt is geen
	// identiteit maar een herkomst, en die weigering moet leesbaar zijn: een 404
	// zou een legitieme webclient met een verkeerd ingestelde web_origin
	// vertellen dat het endpoint niet bestaat, en dan zoekt een beheerder in de
	// verkeerde helft van zijn opstelling.
	CodeOriginRejected = "auth.origin_rejected"

	// CodeDeviceKeyInvalid is het antwoord van POST /companion/ticket op een
	// device_key die geen publieke Ed25519-sleutel in base64url is (DEC-207).
	CodeDeviceKeyInvalid = "auth.device_key_invalid"

	CodeNotFound         = "library.not_found"
	CodeScanInProgress   = "library.scan_in_progress"
	CodeCursorInvalid    = "library.cursor_invalid"
	CodeSearchQueryEmpty = "library.search_query_empty"
	CodeVersionMultifile = "library.version_multifile"

	// CodeSlugTaken is het antwoord van POST /libraries op een titel die naar
	// een slug afrondt die al bestaat (J.3, S2.2): twee titels die tot dezelfde
	// slug vereenvoudigen, of een titel die toevallig samenvalt met de slug van
	// een bibliotheek uit PLEYA_SERVER_LIBRARIES.
	CodeSlugTaken = "library.slug_taken"

	// CodeLibraryNotEmpty is het antwoord van PATCH /libraries/{id} op een
	// kind-wissel terwijl de bibliotheek nog items draagt (J.3, S2.2).
	CodeLibraryNotEmpty = "library.not_empty"

	// CodeLibraryConfigManaged bewaakt bibliotheken waarvan de configuratie de
	// bron is. Een API-mutatie zou bij de volgende sync worden teruggedraaid en
	// kan ondertussen gekoppelde catalogusdata verwijderen.
	CodeLibraryConfigManaged = "library.config_managed"

	// CodeLibraryNotConfigManaged is het antwoord van POST /libraries/{id}/adopt
	// op een bibliotheek die al van de database is (J.3, S2.5): er is niets meer
	// over te nemen, en de aanroeper hoeft niets te herstellen.
	CodeLibraryNotConfigManaged = "library.not_config_managed"

	// CodeJobNotCancellable is het antwoord van POST /jobs/{id}/cancel op een job
	// die al klaar is, en van POST /jobs/{id}/retry als dezelfde dedupe-sleutel al
	// in de wachtrij staat. Opent het achtste foutdomein (J.3, S2.4, DEC-138).
	CodeJobNotCancellable = "job.not_cancellable"

	// CodeLibraryConfirmMismatch is het antwoord van DELETE /libraries/{id} op
	// een ontbrekende of foute confirm (J.3, K rij 16, S2.2). Een eigen code in
	// het domein library en niet server.confirm_mismatch: die laatste bestaat
	// al voor POST /server/rotate-signing-key (DEC-136), en een tweede
	// handeling die dezelfde code deelt zou een client dwingen op het pad te
	// kijken om te weten welk woord er verwacht wordt.
	CodeLibraryConfirmMismatch = "library.confirm_mismatch"

	// CodeInvalidMatch is het antwoord van PUT /items/{id}/metadata-match op een
	// external_id die geen providernummer is (venster 3, S22.5). Een code in het
	// domein library en geen nieuw domein: het gaat over de catalogus.
	CodeInvalidMatch             = "library.invalid_match"
	CodeInvalidOverride          = "library.invalid_override"
	CodeOverrideFallback         = "library.override_source_unavailable"
	CodeArtworkInvalid           = "library.artwork_invalid"
	CodeArtworkStale             = "library.artwork_stale"
	CodeArtworkSourceUnavailable = "library.artwork_source_unavailable"
	CodeArtworkSourceChanged     = "library.artwork_source_changed"
	CodeArtworkImageInvalid      = "library.artwork_image_invalid"

	// CodeFilterInvalid is het antwoord van GET /libraries/{id}/items op een
	// filterparameter die de server niet kan uitvoeren (venster 3, D1.4).
	// details.parameter noemt de parameter, details.value de eerste afgekeurde
	// waarde. Een stil genegeerd filter levert een lijst op die niet is wat de
	// client vroeg.
	CodeFilterInvalid = "library.filter_invalid"

	CodeVersionUnavailable       = "playback.version_unavailable"
	CodeRangeNotSatisfiable      = "playback.range_not_satisfiable"
	CodePlaybackSelectionInvalid = "playback.selection_invalid"
	CodeNotPlayable              = "playback.not_playable"

	// CodeTranscodeBusy: alle omzetsessies zijn bezet (venster 5 deel 2, S18).
	// Retryable: een sessie die stopt maakt ruimte.
	CodeTranscodeBusy = "playback.transcode_busy"
	// CodeTranscodeFailed: ffmpeg haalde geen speelbare uitvoer. De oorzaak
	// staat in het serverlog, niet in het antwoord.
	CodeTranscodeFailed = "playback.transcode_failed"

	// CodePersonalInvalid: een waardering of spoorvoorkeur die de server niet
	// kan bewaren (S20). details.field noemt het veld.
	CodePersonalInvalid = "library.personal_invalid"

	// Verzamelingen en afspeellijsten (S19). Invalid is een lijst of aanvraag die
	// niet te bewaren is, details.field noemt het veld. NotOwner is een 403 omdat
	// de lijst wel zichtbaar is; buiten zicht blijft het library.not_found.
	CodeListInvalid  = "library.list_invalid"
	CodeListNotOwner = "library.list_not_owner"

	// CodeListShareNotPermitted is het antwoord op een zichtbaarheid anders dan
	// private, of op shared_with, van een member of restricted. Niet
	// list_not_owner: de aanvrager kan juist wel de eigenaar van zijn lijst zijn,
	// en die code zou dan iets onwaars zeggen.
	CodeListShareNotPermitted = "library.list_share_not_permitted"

	// CodeListConflict is het antwoord op een PUT .../items waarvan base_revision niet
	// meer de huidige is. details.revision is de huidige.
	CodeListConflict = "library.list_conflict"

	// Downloads (S23). Niet toegestaan is een 403 omdat de bibliotheek wel
	// zichtbaar is; niet klaar en veranderd zijn 409's: de eerste gaat vanzelf
	// over (retryable), de tweede vraagt een nieuwe download.
	CodeDownloadNotPermitted = "library.download_not_permitted"
	CodeDownloadNotReady     = "library.download_not_ready"
	CodeDownloadChanged      = "library.download_changed"

	// Een titel met zijn bestanden verwijderen (DEC-212, media verwijderen).
	// Niet toegestaan is een 403 omdat de bibliotheek wel zichtbaar is, zoals
	// bij downloaden. Niet beschikbaar is een 409 met details.reason disabled
	// (de beheerder zette het niet aan) of read_only (de root van dit item valt
	// niet onder een schrijfbare mount); er is dan niets gewist. Onvolledig is
	// een 409 met in details wat wel en niet weg is.
	CodeMediaDeleteNotPermitted = "library.delete_not_permitted"
	CodeMediaDeleteUnavailable  = "library.media_delete_unavailable"
	CodeMediaDeleteIncomplete   = "library.media_delete_incomplete"

	CodeStorageUnavailable = "storage.unavailable"
	CodeStorageFull        = "storage.full"

	// CodeStorageRootNotOffered is het antwoord van POST en PATCH /libraries op
	// een root_path die niet uniek beschikbaar is (J.3, K rij 10, S2.2): hij
	// overlapt met een root van een andere bibliotheek of met een andere root
	// in dezelfde aanvraag, is geen absoluut pad, of de body zelf is onleesbaar.
	// Dit is voorlopig de enige 400 die deze twee endpoints kennen; S2.3 breidt
	// de controle uit met de echte opsomming uit de mounts, zonder dat de code
	// verandert.
	CodeStorageRootNotOffered = "storage.root_not_offered"

	CodeSessionInvalid = "session.invalid"

	// CodeSettingsInvalidValue is het antwoord van PATCH /settings op een waarde
	// buiten zijn grens en op een sleutel die niet bestaat (J.2 rij 2, K rij
	// 14). details draagt het veld en de grens, zodat een beheerscherm kan
	// zeggen wat er mis is zonder de tekst te lezen.
	CodeSettingsInvalidValue = "settings.invalid_value"

	// CodeStreamSessionLimit is de negende actieve streamsessie (DEC-051). Een
	// stabiele code en geen generieke 429: de client moet het verschil zien met
	// een rate limiter, want hier helpt wachten niet maar een stream sluiten wel.
	CodeStreamSessionLimit = "session.stream_session_limit"

	// CodeInternal is het antwoord op een fout die de handler zelf niet had
	// voorzien: de recovery-laag vangt een panic af en maakt er een envelop van
	// in plaats van een verbroken verbinding (J.2 rij 17, DEC-135 en DEC-136).
	// `details.request_id` verwijst naar de logregel met de stack; de stack
	// zelf verlaat de server niet.
	//
	// retryable is false en niet true. Het contract dwingt een boolean af waar
	// "onbekend" het eerlijke antwoord zou zijn, en van de twee is false de
	// veilige: een deterministische panic die als retryable binnenkomt levert
	// een client op die de server blijft raken op precies het verzoek dat hem
	// omver duwde.
	CodeInternal = "server.internal"

	// CodeConfirmMismatch is het antwoord op een destructieve handeling waarvan
	// de bevestiging ontbreekt of niet klopt (K rij 16). Voor S1.3 is dat
	// POST /server/rotate-signing-key met confirm: "rotate".
	//
	// Een eigen code en geen settings.invalid_value: dit is geen waarde buiten
	// een grens maar een handeling die niet is bevestigd, en 409 zegt dat ook
	// in de status. Hij staat in het domein server, dat DEC-136 met venster 1
	// heeft toegevoegd; het foutpatroon in het contract draagt hem daarmee al,
	// dus er is geen schemawijziging voor nodig.
	//
	// De aanleiding voor het bestaan is een gat tussen twee plannen: J.2 laat
	// de foutkolom van rotate-signing-key leeg, terwijl K rij 16 een 409 op een
	// ontbrekende of foute confirm eist. Van die twee is K de specifiekere en
	// de veiligste, en die is hier gevolgd.
	CodeConfirmMismatch = "server.confirm_mismatch"

	// Back-up en faalpaden (venster 7, S25, RB-26). Alles in het domein server:
	// venster 7 opent geen nieuw domein. De bevestiging van een restore is
	// server.confirm_mismatch hierboven, met in details.expected de volledige
	// zin die noemt wat er verloren gaat.
	//
	// CodeMaintenance: de server zet een back-up terug en neemt niets aan tot
	// hij herstart is. Herhaalbaar, want dat duurt minuten en geen uren.
	CodeMaintenance = "server.maintenance"
	// CodeDatabaseUnavailable: het faalpad "database weg". Herhaalbaar, en
	// precies daarom niet server.internal: een database die terugkomt maakt
	// hetzelfde verzoek weer geldig.
	CodeDatabaseUnavailable = "server.database_unavailable"
	// CodeBackupBusy: er wacht of loopt al een back-up of hersteltest.
	CodeBackupBusy = "server.backup_busy"
	// CodeBackupNotRestorable: de back-up is mislukt, verdwenen, van een nieuwer
	// schema dan deze binary, of de sleutel past niet op zijn geheimen.
	// details.reason zegt welke.
	CodeBackupNotRestorable = "server.backup_not_restorable"
	// CodeFileCorrupt: het faalpad "kapot bestand". Een omzetting mislukte en
	// een tweede analyse van de bron mislukt ook: het bestand zelf is stuk, en
	// opnieuw proberen of een andere omzetting helpt niet.
	CodeFileCorrupt = "playback.file_corrupt"
)

// httpStatus koppelt elke code aan zijn status en aan retryable. Het staat in
// één tabel omdat het coderegister in de specificatie dat ook doet, en twee
// plekken die dit apart bijhouden lopen uit elkaar.
var errorTable = map[string]struct {
	status    int
	retryable bool
}{
	CodeMemoryNotPermitted:       {http.StatusForbidden, false},
	CodeMemoryTooLarge:           {http.StatusRequestEntityTooLarge, false},
	CodeMemoryInvalid:            {http.StatusBadRequest, false},
	CodeMemoryConflict:           {http.StatusConflict, false},
	CodeMemoryEpoch:              {http.StatusConflict, false},
	CodeMemoryDeleted:            {http.StatusConflict, false},
	CodeMemoryLimit:              {http.StatusConflict, false},
	CodeMemoryDuplicate:          {http.StatusConflict, false},
	CodeInvalidCredentials:       {http.StatusUnauthorized, false},
	CodeTokenExpired:             {http.StatusUnauthorized, false},
	CodeTokenInvalid:             {http.StatusUnauthorized, false},
	CodeRefreshTokenReused:       {http.StatusUnauthorized, false},
	CodeSetupRequired:            {http.StatusConflict, false},
	CodeSetupAlreadyCompleted:    {http.StatusConflict, false},
	CodeSetupCodeInvalid:         {http.StatusUnauthorized, false},
	CodeRateLimited:              {http.StatusTooManyRequests, true},
	CodeMetadataUnavailable:      {http.StatusServiceUnavailable, true},
	CodeMetadataFailed:           {http.StatusBadGateway, true},
	CodeMetadataInvalid:          {http.StatusBadRequest, false},
	CodeArtworkInvalid:           {http.StatusBadRequest, false},
	CodeArtworkStale:             {http.StatusConflict, false},
	CodeArtworkSourceUnavailable: {http.StatusServiceUnavailable, true},
	CodeArtworkSourceChanged:     {http.StatusConflict, false},
	CodeArtworkImageInvalid:      {http.StatusBadGateway, false},

	CodeUserNotFound:    {http.StatusNotFound, false},
	CodeUsernameTaken:   {http.StatusConflict, false},
	CodeOwnerImmutable:  {http.StatusConflict, false},
	CodeSessionNotFound: {http.StatusNotFound, false},
	CodeLastAdmin:       {http.StatusConflict, false},

	CodeOperationNotFound:          {http.StatusNotFound, false},
	CodeOperationExpired:           {http.StatusConflict, false},
	CodeOperationRevisionMismatch:  {http.StatusConflict, false},
	CodeOperationNotApproved:       {http.StatusConflict, false},
	CodeOperationChannelForbidden:  {http.StatusForbidden, false},
	CodeOperationApprovalRequired:  {http.StatusForbidden, false},
	CodeOperationSecureContext:     {http.StatusConflict, false},
	CodeOperationPasskeyRequired:   {http.StatusForbidden, false},
	CodeOperationPermissionRevoked: {http.StatusForbidden, false},
	CodeOperationAlreadyFinished:   {http.StatusConflict, false},
	CodeOperationPasskeyRegistered: {http.StatusConflict, false},
	CodePermissionNotAllowed:       {http.StatusConflict, false},
	CodeScopeExceedsRole:           {http.StatusBadRequest, false},
	CodeScopeInsufficient:          {http.StatusForbidden, false},
	CodeOriginRejected:             {http.StatusForbidden, false},
	CodeDeviceKeyInvalid:           {http.StatusBadRequest, false},

	CodeNotFound:                {http.StatusNotFound, false},
	CodeScanInProgress:          {http.StatusConflict, true},
	CodeCursorInvalid:           {http.StatusBadRequest, false},
	CodeSearchQueryEmpty:        {http.StatusBadRequest, false},
	CodeVersionMultifile:        {http.StatusConflict, false},
	CodeSlugTaken:               {http.StatusConflict, false},
	CodeLibraryNotEmpty:         {http.StatusConflict, false},
	CodeLibraryConfigManaged:    {http.StatusConflict, false},
	CodeLibraryNotConfigManaged: {http.StatusConflict, false},
	CodeLibraryConfirmMismatch:  {http.StatusConflict, false},
	CodeInvalidMatch:            {http.StatusBadRequest, false},
	CodeInvalidOverride:         {http.StatusBadRequest, false},
	CodeOverrideFallback:        {http.StatusConflict, true},
	CodeFilterInvalid:           {http.StatusBadRequest, false},
	CodeJobNotCancellable:       {http.StatusConflict, false},

	CodeVersionUnavailable:       {http.StatusConflict, true},
	CodeRangeNotSatisfiable:      {http.StatusRequestedRangeNotSatisfiable, false},
	CodePlaybackSelectionInvalid: {http.StatusBadRequest, false},
	CodeNotPlayable:              {http.StatusUnsupportedMediaType, false},
	CodeTranscodeBusy:            {http.StatusServiceUnavailable, true},
	CodeTranscodeFailed:          {http.StatusBadGateway, false},
	CodePersonalInvalid:          {http.StatusBadRequest, false},
	CodeListInvalid:              {http.StatusBadRequest, false},
	CodeListNotOwner:             {http.StatusForbidden, false},
	CodeListShareNotPermitted:    {http.StatusForbidden, false},
	CodeListConflict:             {http.StatusConflict, false},
	CodeDownloadNotPermitted:     {http.StatusForbidden, false},
	CodeDownloadNotReady:         {http.StatusConflict, true},
	CodeDownloadChanged:          {http.StatusConflict, false},
	CodeMediaDeleteNotPermitted:  {http.StatusForbidden, false},
	CodeMediaDeleteUnavailable:   {http.StatusConflict, false},
	CodeMediaDeleteIncomplete:    {http.StatusConflict, false},

	CodeStorageUnavailable:    {http.StatusServiceUnavailable, true},
	CodeStorageFull:           {http.StatusInsufficientStorage, false},
	CodeStorageRootNotOffered: {http.StatusBadRequest, false},

	CodeSessionInvalid:       {http.StatusBadRequest, false},
	CodeSettingsInvalidValue: {http.StatusBadRequest, false},
	CodeStreamSessionLimit:   {http.StatusTooManyRequests, false},

	CodeInternal:        {http.StatusInternalServerError, false},
	CodeConfirmMismatch: {http.StatusConflict, false},

	CodeMaintenance:         {http.StatusServiceUnavailable, true},
	CodeDatabaseUnavailable: {http.StatusServiceUnavailable, true},
	CodeBackupBusy:          {http.StatusConflict, true},
	CodeBackupNotRestorable: {http.StatusConflict, false},
	CodeFileCorrupt:         {http.StatusUnprocessableEntity, false},
}

// writeError stuurt de foutvorm met de status en retryable die bij de code horen.
func writeError(w http.ResponseWriter, log *slog.Logger, code, message string, details map[string]any) {
	entry, known := errorTable[code]
	if !known {
		// Een code die niet in het register staat is een fout in deze server en
		// niet in het verzoek. Hem als 500 laten gaan is eerlijker dan hem een
		// plausibele status te geven.
		if log != nil {
			log.Error("foutcode staat niet in het register", slog.String("code", code))
		}
		entry.status = http.StatusInternalServerError
	}

	writeJSON(w, entry.status, errorEnvelope{Error: Error{
		Code:      code,
		Message:   message,
		Retryable: entry.retryable,
		Details:   details,
	}})
}

// writeInternal verbergt de oorzaak voor de client en laat hem in het log.
//
// De code is server.internal en niet storage.unavailable. Het register is het
// contract en de status komt daaruit, niet uit een eigen keuze; tot venster 1
// had het register geen code voor een fout die de server zichzelf aandoet, en
// toen was storage.unavailable de minst onjuiste van wat er stond. Sinds
// DEC-136 staat server.internal erin en is die reden weg.
//
// Het verschil is niet cosmetisch. storage.unavailable is een 503 met
// retryable=true en zegt tegen een client: de opslag is even weg, probeer het
// zo nog eens. Een nil-pointer in een handler gaat bij elke poging opnieuw
// stuk, en dan blijft een client de server raken op precies het verzoek dat
// hem omver duwde. storage.unavailable blijft voor het geval waar de opslag
// werkelijk niet bereikbaar is.
//
// Twee oorzaken zijn geen fout van de handler en krijgen hun eigen code, want
// het zijn faalpaden met een eigen betekenis voor de client (S25.5, RB-26): een
// volle schijf is storage.full, een weggevallen database is
// server.database_unavailable. Elke handler die hier eindigt krijgt die
// onderscheiding vanzelf, ook een die er nooit aan dacht.
func writeInternal(w http.ResponseWriter, log *slog.Logger, err error) {
	switch {
	case errors.Is(err, syscall.ENOSPC), errors.Is(err, syscall.EDQUOT):
		if log != nil {
			log.Error("schijf vol", slog.String("error", err.Error()))
		}
		writeError(w, nil, CodeStorageFull, "the server cannot write", nil)
		return
	case database.Unavailable(err):
		if log != nil {
			log.Error("database niet bereikbaar", slog.String("error", err.Error()))
		}
		writeError(w, nil, CodeDatabaseUnavailable, "the database is not reachable", nil)
		return
	}
	if log != nil {
		log.Error("interne fout", slog.String("error", err.Error()))
	}
	writeError(w, nil, CodeInternal, "internal error", nil)
}

func writeJSON(w http.ResponseWriter, status int, body any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.Header().Set("Cache-Control", "no-store")
	w.WriteHeader(status)
	enc := json.NewEncoder(w)
	_ = enc.Encode(body)
}

// registeredStatus geeft de status die het coderegister aan deze code toekent.
// Alleen voor tests: het register hoort de enige bron te zijn.
func registeredStatus(code string) (int, bool) {
	entry, ok := errorTable[code]
	return entry.status, ok
}

// Het foutdomein operation van G1 (Roadmap C-05/S16, contractvoorstel
// hoofdstuk 7). Eén domein voor de operations-laag en het akkoord.
const (
	CodeOperationNotFound          = "operation.not_found"
	CodeOperationExpired           = "operation.expired"
	CodeOperationRevisionMismatch  = "operation.revision_mismatch"
	CodeOperationNotApproved       = "operation.not_approved"
	CodeOperationChannelForbidden  = "operation.approval_channel_forbidden"
	CodeOperationApprovalRequired  = "operation.approval_required"
	CodeOperationSecureContext     = "operation.secure_context_required"
	CodeOperationPasskeyRequired   = "operation.passkey_required"
	CodeOperationPermissionRevoked = "operation.permission_revoked"
	CodeOperationAlreadyFinished   = "operation.already_finished"
	// CodeOperationPasskeyRegistered: het credential-id van een nieuwe passkey
	// is al geregistreerd (review A M2; eerder een 500).
	CodeOperationPasskeyRegistered = "operation.passkey_already_registered"
)

// Read-only provider preview errors never contain provider text or credentials.
const (
	CodeMetadataUnavailable = "library.metadata_unavailable"
	CodeMetadataFailed      = "library.metadata_failed"
	CodeMetadataInvalid     = "library.invalid_metadata_query"
)
