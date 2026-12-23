# Voorstel: contractwijziging voor G1 (operations en menselijk akkoord)

Roadmap: C-05/S16. Uitwerking van stap 2 uit het [MCP-plan](plans/2026-12-21-server-mcp/PLAN.md)
en van het [G1-venstervoorstel](pleya-server-mcp-g1-window-proposal.md).

**Status:** het venster voor precies dit voorstel is open (Michel, 21 december 2026,
[mandaatbesluit](DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden); vastgelegd in de masterlijst).
Dit document wijzigt `docs/pleya-protocol/v1/openapi.yaml` zelf niet; het beschrijft de diff die
in het venster landt. Al het overige protocol blijft bevroren. NAS en productie volgen het
mandaatbesluit. De twee keuzes uit hoofdstuk 12 besliste Michel op 21 december 2026.
Aanvulling 22 december 2026, volgens punt 2 van het mandaatbesluit en vastgelegd in de masterlijst:
uitsluitend `400 session.invalid` op `PUT /users/{id}/permissions` bij een dubbele bibliotheek.

## Besluiten van Michel die dit voorstel volgt (21 december 2026)

1. G1 blijft klein. Gebruikers aanmaken en API-tokens uitgeven blijven voorlopig buiten MCP.
2. Een rolwijziging door een agent (API-token) vraagt altijd een passkey; een mens in Pleya Web
   houdt de huidige route (keuze 1, antwoord c).
3. De laatste beheerder kan zijn rol niet verliezen. Een passkey bewijst wie er bevestigt, niet
   dat er daarna nog een beheerder overblijft; dat is een aparte regel.
4. Er komt geen terugval via productie of via een gewone bevestigingsknop. Zware acties
   (klasse C) blijven geblokkeerd zolang er geen geschikte HTTPS-route naar de server is.
5. C-07 neemt de planning niet over. Wat los van HTTPS kan, wordt gebouwd. Klasse C heet pas
   klaar als de hele keten getest is: passkey registreren, bevestigen en uitvoeren, over HTTPS.
6. S16 eindigt bij G1 plus één echte MCP-clientproef op de testinstance. G2 tot en met G5 worden
   niet gereconstrueerd zolang er geen concrete behoefte is (zie de
   [deviation](pleya-server-s16-scope-deviation.md)).

Aanvulling 23 december 2026 bij punt 6: de MCP-clientproef vervalt op besluit van Michel
([DEC-XXX (proeven vervallen)](DECISIONS.md#dec-xxx-proeven-vervallen)). Dat ze de sluiting van S16
daarmee niet meer tegenhoudt is een gevolgtrekking van de regie, niet apart door hem bevestigd; zie
de [aanvulling in de deviation](pleya-server-s16-scope-deviation.md#aanvulling-23-december-2026-de-clientproef-vervalt).
Waar dit document hieronder de proef als voorwaarde voor de sluiting noemt (keuze 2 in hoofdstuk 12
en hoofdstuk 14), geldt deze aanvulling.

## 1. Dreigingsmodel en uitgangspunt

G1 beschermt tegen één ding: een agent die met **zijn eigen credential**, een API-token, een
beheer- of zware actie uitvoert zonder dat een mens de preview zag en goedkeurde.

Buiten G1 valt een agent die over een menselijk credential beschikt: Michels wachtwoord, een
refreshtoken uit de opslag van de app of een sessie-accesstoken. Zo'n agent is voor de server
Michel zelf; hij kan elke route gebruiken die Michel kan gebruiken, en ook goedkeuren. Geen
cookie- of Origin-controle verandert dat: `Origin` is met curl te zetten, en een refreshtoken in
tokenmodus kan zich via `credential_mode: cookie_upgrade` omzetten in een cookiesessie
(`handlers_refresh.go`). Daartegen helpt alleen de passkey met user verification, en die geldt
voor klasse C. De operatordoc zegt daarom: geef een MCP-client een API-token, nooit je eigen
sessie.

Daaruit volgt de kern van dit voorstel: **de gate hangt aan het credential, niet aan de route.**

- **API-tokens** moeten voor klasse B en C altijd via een goedgekeurde operation, ook op de oude
  REST-routes en op `/mcp`.
- **Menselijke sessies** (inloggen met wachtwoord in Pleya Web of de app) houden de huidige
  REST-routes. Pleya Web en de app veranderen niet, er komt geen nieuw verplicht aanvraagveld op een bestaande route
  (regel 4), en scannen vanuit de client blijft werken (vervangingsmatrix).
- Een aanvraag op `/mcp` met een sessie-accesstoken is een menselijke sessie. Pleya Web gebruikt
  dat vandaag voor het MCP-paneel (`pleya_web/src/lib/api/client.ts`, `mcpTools`); dat blijft
  zo. Ook via `/mcp` gelden voor B en C dezelfde operations, zodat de tool een preview geeft.

## 2. Klassen

De indeling uit het plan blijft staan, met deze aanvullingen:

- `createUser` en `createApiToken` zijn **D** voor MCP (Michels besluit). Een admin-API-token mag
  ze vandaag via REST wel aanroepen (`handlers_users.go`, `requireAdmin`;
  `handlers_api_tokens.go`, `scopeReachesAdmin`). G1 weigert ze daarom ook via REST voor elk
  API-token. Anders kan een agent zich een eigen menselijk account met beheerrechten maken en
  daarmee zelf goedkeuren.
- Een API-token kan nooit een wachtwoord zetten, voor niemand. Dit is een vaste eis, geen
  productkeuze: een admin-API-token kan vandaag het wachtwoord van elke gebruiker zetten
  (`handlers_users.go`), ook dat van Michel, en daarna als Michel inloggen en goedkeuren. Een
  beheerder in Pleya Web kan een wachtwoord blijven resetten zoals nu (de app heeft geen
  wachtwoordreset).
- Een rolwijziging (`updateUser` met `role`) door een API-token is klasse C, ook op het eigen
  account, en vraagt altijd een passkey. Een mens in Pleya Web wijzigt een rol zoals nu, via het
  rollenpaneel (`UserEditor.svelte`) en de oude route, zonder passkey (keuze 1, antwoord c). De
  Flutter-app wijzigt geen rollen.

| Klasse | Akkoord | Beschikbaar zonder HTTPS-route |
| --- | --- | --- |
| A | gewone knop in Pleya Web | ja |
| A2 | bevestiging die noemt wat verdwijnt | ja |
| B | beheerder in Pleya Web | ja |
| C | passkey met user verification | nee: `secure_context_required` |
| D | geen tool; REST-gedrag ongewijzigd, behalve `createUser`, `createApiToken` en een wachtwoord zetten, die voor API-tokens geweigerd worden | n.v.t. |

Een capability kan per aanvrager of veld een andere klasse hebben (`createCollection`,
`updateCollection`, `revokeSession`, `updateUser`). De klasse hoort daarom bij de voorbereide
operation: `listManagementCapabilities` geeft per capability de mogelijke klassen,
`prepareOperation` bepaalt de klasse voor deze params.

## 3. Welk credential goedkeurt

Goedkeuren kan alleen met een **menselijke sessie**: een sessie-accesstoken, nooit een API-token.
De goedkeuring gebeurt in een eigen scherm in Pleya Web, met de preview die de server maakte.
De Flutter-app werkt in tokenmodus en heeft geen akkoordscherm; een akkoordlink opent Pleya Web
in de browser op iPhone of Mac.

Wat dit wel en niet bewijst, staat in hoofdstuk 1: het houdt een agent met een API-token tegen,
niet een agent die Michels sessie of wachtwoord heeft. CSRF is al afgedekt door de bestaande
bearer-authenticatie; het voorstel voegt daar geen eigen cookie- of Origin-regel aan toe.

Het akkoord hangt aan het kanaal, niet aan de persoon. Michel mag goedkeuren wat zijn eigen agent
voorbereidde; anders zou een huishouden met één beheerder klasse B nooit kunnen gebruiken.

## 4. Nieuwe routes

Alle routes vallen onder `/pleya/v1`, tag `administration`.

| Methode en pad | operationId | Wie | Wat |
| --- | --- | --- | --- |
| `GET /management/capabilities` | `listManagementCapabilities` | elke ingelogde gebruiker | Capabilities die deze aanvrager mag voorbereiden, met mogelijke klassen en beschikbaarheid |
| `POST /management/operations` | `prepareOperation` | idem | Maakt een operation met preview; idempotent op `idempotency_key` per actor |
| `GET /management/operations` | `listOperations` | idem; eigen operations, admin ziet alle | Paginering zoals `/jobs` |
| `GET /management/operations/{operation_id}` | `getOperation` | idem | Status, preview, uitkomst |
| `POST /management/operations/{operation_id}/approve/options` | `startOperationApproval` | menselijke sessie (hoofdstuk 3) | Bij klasse C: WebAuthn-opties met een eenmalige challenge |
| `POST /management/operations/{operation_id}/approve` | `approveOperation` | menselijke sessie (hoofdstuk 3) met recht op de capability | Bindt het akkoord aan `preview_revision`; bij klasse C met een WebAuthn-assertie |
| `POST /management/operations/{operation_id}/execute` | `executeOperation` | voorbereider of goedkeurder | Voert precies één keer uit; een herhaalde aanroep geeft dezelfde uitkomst |
| `POST /management/operations/{operation_id}/cancel` | `cancelOperation` | voorbereider of admin | Alleen vóór uitvoeren |
| `POST /auth/webauthn/registration/options` | `startPasskeyRegistration` | menselijke sessie, wachtwoord opnieuw ingevoerd | Alleen over een HTTPS-route; zie hoofdstuk 6 |
| `POST /auth/webauthn/registration` | `finishPasskeyRegistration` | idem | Slaat de publieke sleutel op |
| `GET /auth/webauthn/credentials` | `listPasskeys` | eigen account, menselijke sessie; geen API-token | Naam, aanmaakdatum, laatst gebruikt |
| `DELETE /auth/webauthn/credentials/{credential_id}` | `deletePasskey` | menselijke sessie, wachtwoord opnieuw ingevoerd | Verwijdert een passkey |

## 5. Nieuwe schema's

Aanvraagbody's zijn gesloten (`additionalProperties: false`, regel 5). Antwoordschema's zijn open,
zoals `Job`, `User` en `Session`, zodat een later optioneel veld regel 1 volgt. Elk enum-veld
draagt `x-unknown-safe` (regel 6, gecontroleerd door `scripts/check_protocol.py`). ID's gebruiken
`$ref: "#/components/schemas/Id"`, tijdstempels `$ref: "#/components/schemas/Timestamp"`.

```yaml
ManagementCapability:
  type: object
  required: [capability, classes, available]
  properties:
    capability: { type: string, description: "De operationId van de onderliggende REST-route, bijvoorbeeld startScan." }
    classes:
      type: array
      items: { $ref: "#/components/schemas/OperationClass" }
    available: { type: boolean }
    unavailable_reason: { type: string, enum: [secure_context_required, no_passkey, forbidden], x-unknown-safe: true }

OperationClass: { type: string, enum: [a, a2, b, c], x-unknown-safe: true }

PrepareOperationRequest:
  type: object
  additionalProperties: false
  required: [capability, params, idempotency_key]
  properties:
    capability: { type: string }
    params: { type: object, description: "Exact de body en padparameters van de REST-route; gevalideerd tegen dat schema. Nooit een wachtwoord of token. Geen sleutel twee keer in één object, ook niet in een andere spelling, en de veldnamen van de body in de canonieke spelling; anders 400." }
    expected_revision: { type: string, description: "Optioneel: de revisie die de agent zag; anders leest de server de huidige." }
    idempotency_key: { type: string, minLength: 16, maxLength: 128 }

Operation:
  type: object
  required: [id, capability, class, state, actor, params_hash, preview, preview_revision, created_at, expires_at]
  properties:
    id: { $ref: "#/components/schemas/Id" }
    capability: { type: string }
    class: { $ref: "#/components/schemas/OperationClass" }
    state:
      type: string
      enum: [awaiting_approval, approved, executing, executed, refused, failed, unknown, cancelled, expired]
      x-unknown-safe: true
    actor:
      type: object
      required: [user_id, via]
      properties:
        user_id: { $ref: "#/components/schemas/Id" }
        via: { type: string, enum: [session, api_token, mcp], x-unknown-safe: true }
    params_hash: { type: string, description: "SHA-256 van de canonieke params." }
    preview: { $ref: "#/components/schemas/OperationPreview" }
    preview_revision: { type: string }
    approval:
      type: object
      required: [approved_by, approved_at, method]
      properties:
        approved_by: { $ref: "#/components/schemas/Id" }
        approved_at: { $ref: "#/components/schemas/Timestamp" }
        method: { type: string, enum: [button, passkey], x-unknown-safe: true }
    outcome:
      type: object
      properties:
        job_id: { $ref: "#/components/schemas/Id", description: "Bestaande job-ID's blijven leidend." }
        error: { $ref: "#/components/schemas/ErrorEnvelope" }
    created_at: { $ref: "#/components/schemas/Timestamp" }
    expires_at: { $ref: "#/components/schemas/Timestamp", description: "Standaard 15 minuten na voorbereiden." }

OperationPreview:
  type: object
  required: [summary, resources, reversible]
  properties:
    summary: { type: string, description: "Leesbare zin, door de server gemaakt; nooit door de agent aangeleverd." }
    resources:
      type: array
      items:
        type: object
        required: [kind, id, label]
        properties:
          kind: { type: string, enum: [library, item, user, collection, playlist, job, backup, session, settings, history], x-unknown-safe: true }
          id: { type: string }
          label: { type: string }
    reversible: { type: boolean }
    loses: { type: string, description: "Bij a2 en c: wat er verdwijnt, in één zin." }
    changes:
      type: array
      description: "Optioneel (fixronde review B I2): per veld van de body de nieuwe waarde en, waar de server die kent, de huidige. Zonder geheimen. De revisie bindt ook de huidige waarden. Alleen zichtbaar voor wie de doelresource langs de gewone leesroute mag lezen; zie de leesregel onder dit blok."
    redacted: { type: boolean, description: "Optioneel (fixronde 3): true bij de neutrale weergave voor een lezer die de doelresource niet mag lezen; zie de leesregel onder dit blok." }
      items: { $ref: "#/components/schemas/OperationPreviewChange" }

OperationPreviewChange:
  type: object
  required: [field, to]
  properties:
    field: { type: string }
    from: { description: "Huidige waarde, zoals de voorbereider haar langs de gewone leesroute ziet; afwezig betekent onbekend." }
    to: { description: "Nieuwe waarde uit params; null bij weghalen." }

ApproveOperationRequest:
  type: object
  additionalProperties: false
  required: [preview_revision]
  properties:
    preview_revision: { type: string }
    webauthn: { $ref: "#/components/schemas/WebAuthnAssertion", description: "Verplicht bij klasse c." }
```

**Eén leesregel voor alles wat een operation toont (herreview N1, herreview 2 R1 tot en met R3).**
Alles wat een operation toont dat uit params of uit de doelresource komt, bepaalt de server voor
elke lezer apart, met de leesrechten van die lezer en van het credential waarmee hij leest, precies
zoals de gewone leesroute van die resource dat doet. Dat zijn de `summary`, de labels en ids in
`resources`, `changes` met `from` en `to`, `params_hash`, `preview_revision` en de foutteksten in
`outcome`. De gewone leesroute per doel:

- assistentgeheugen (`replaceMemory`, `clearMemory`): alleen de gebruiker zelf, met een sessie,
  niet met rol `restricted` (zoals `GET /users/me/memory`). Een API-token leest het nooit, ook niet
  een token van de voorbereider zelf;
- een bestaande collectie of afspeellijst: wie haar langs `GET /collections/{id}` of
  `GET /playlists/{id}` ziet. Een afspeellijst ziet alleen haar eigenaar; een collectie ook wie
  haar gedeeld kreeg of iedereen als ze `everyone` is. Een beheerder heeft hier geen voorrang;
- overige persoonlijke data (favorieten, beoordelingen, trackvoorkeuren, kijkstatus, downloads,
  kijkgeschiedenis, delen van activiteit, een eigen sessie, een nieuwe eigen lijst): alleen de
  gebruiker zelf, met elk van zijn credentials. Een verwijderde lijst (`deleteCollection`,
  `deletePlaylist` na uitvoeren) blijft voor de voorbereider leesbaar zolang hij leest met dezelfde
  soort credential als waarmee hij voorbereidde (sessie of API-token); hij bezat haar bij
  voorbereiden, dus hij ziet niets nieuws (herreview 3 m1). Iedereen anders ziet dan neutraal;
- beheerdata van klasse b en c (bibliotheken, metadata, gebruikers, rechten, jobs, back-ups,
  instellingen, de sessie van een ander): wie beheerder is met rol en bereik (een sessie, of een
  API-token met bereik `admin`), zoals `requireAdmin`.

Binnen een leesbare operation krijgt elke resource ook zelf deze toets: de titel van een item ziet
alleen wie zijn bibliotheek mag zien, anders staat er de soort (`item`). De `summary` maakt de
server per lezer opnieuw uit de vaste zin en dat label. De toets is fail-closed: elk soort resource
heeft een eigen regel, en een soort zonder regel is voor niemand leesbaar (herreview 3 S1).

| `resources[].kind` | Leesbaar label voor | Zoals |
| --- | --- | --- |
| `item` | wie de bibliotheek van het item mag zien | `GET /items/{id}` |
| `library` | wie de bibliotheek mag zien | `GET /libraries` (gefilterd op recht) |
| `collection`, `playlist` | wie haar ziet (`visibleClause`); na verwijderen de voorbereider zoals hierboven | `GET /collections/{id}`, `GET /playlists/{id}` |
| `user` | de gebruiker zelf, of beheer | `GET /users/me`, `GET /users` |
| `session` | de eigenaar van de sessie, ook als ze ingetrokken is, of beheer | `GET /sessions`, `GET /sessions?user_id=` |
| `history` | de gebruiker zelf | `GET /history` |
| `job`, `backup`, `settings` | beheer | `GET /jobs`, `GET /backups/{backup_id}`, `GET /settings` |
| elke andere | niemand | |

"Beheer" is steeds rol owner of admin met een sessie of een API-token met bereik `admin`.

Kan de lezer de doelresource langs de gewone route niet lezen (die route zou hem 404 of 403
geven), dan krijgt hij de neutrale weergave: `id`, `capability`, `class`, `state`, `actor`,
`approval`, de tijden, `preview.reversible`, `preview.loses` (een vaste zin per capability), een
vaste `summary` zonder titels of waarden, `preview.resources` leeg, geen `changes`,
`preview.redacted: true`, `params_hash` en `preview_revision` leeg, en van `outcome` alleen de
foutcode. Een beheerder ziet zo nog wel dat een lid iets voorbereidde, en hij kan het annuleren,
maar niet wat. Wie de neutrale weergave krijgt, keurt ook niet goed: `approveOperation` en
`startOperationApproval` geven hem `404 operation.not_found`, want een akkoord op een lege preview
zou blind zijn.

Voorbereiden gebruikt de rechten van de voorbereider. Kan hij de doelresource langs de gewone
route niet lezen of wijzigen, dan faalt `prepareOperation` met dezelfde fout als die route, vóór
de klassering, en wordt er niets opgeslagen of getoond: een lijst buiten zicht geeft
`404 library.not_found`, een lijst van een ander die hij wel ziet `403 library.list_not_owner`
(elke schrijfroute op een lijst eist de eigenaar), en het geheugen met een API-token of met rol
`restricted` `403 memory.not_permitted`. Een beheerder bereidt dus niets voor op een privécollectie
of privé-afspeellijst van een lid. `from` toont daardoor alleen wat de voorbereider langs de
gewone leesroute ziet. Voor `revokeSession` geldt de regel van `DELETE /sessions/{id}`: alleen een
actieve sessie, van de voorbereider zelf of met beheer. Al het andere (een sessie van een ander,
actief of ingetrokken, een eigen ingetrokken sessie of een onbekend id) geeft
`404 auth.session_not_found`, dezelfde fout als die route, zodat `prepareOperation` niet verraadt
of een id bestaat (herreview 3 S1). De klassering kent ook een ingetrokken sessie: die van een
ander is altijd klasse c, ook voor de gate op `DELETE /sessions/{id}`.

Deze toets en de rechtencontrole op klasse en credential gaan vóór elke normalisatie of opslag van
params: wie de capability niet mag voorbereiden (bijvoorbeeld een API-token met bereik `read`),
krijgt `404 operation.not_found` zonder dat de server params door de database haalt (herreview 3
S2).

De regel geldt voor elk antwoord dat een operation bevat: `prepareOperation`, `listOperations`,
`getOperation`, `approveOperation`, `executeOperation`, `cancelOperation`, en via MCP dezelfde
handlers. In de server loopt elk van die antwoorden door één functie (`renderOperationFor`). De
opgeslagen preview en de revisie veranderen niet met de lezer.

**Dezelfde params voor klassering, preview en uitvoering (herreview M-a, M-e).** De klassering en
de preview lezen de body anders dan de uitvoering (die de canonieke params opslaat en de route
laat decoderen). Wat die twee wegen verschillend kunnen lezen, weigert `prepareOperation` met
`400 session.invalid`: twee sleutels in één object die encoding/json op hetzelfde veld legt
(exact dubbel of met hoofdletter- of Unicodevouwing, op elke diepte), en een veldnaam van de body
die niet in kleine ASCII-letters staat. Elke veldnaam van een operation-body in het contract is zo
gespeld, dus `changes[].field` is altijd de canonieke naam. Een geneste sleutel in een andere
spelling valt af op de schematoets hieronder.

**De schematoets (review webscherm I1).** `prepareOperation` toetst `params` (`path`, `query` en
`body`) tegen het schema van de route in `openapi.yaml`, via het toolregister dat
`gen_mcp_tools.py` daaruit maakt. Een onbekend veld op elke diepte, een body of query op een route
die er geen leest, een ontbrekend verplicht veld en een verkeerd type geven `400 session.invalid`
voordat er iets over het doel is opgezocht. Een object dat zijn velden noemt en in `openapi.yaml`
niet uitdrukkelijk open staat, telt hier als gesloten. Een servertest vergelijkt het schema met wat
de handlers lezen. Vlak voor het uitvoeren rekent de server de hash van de opgeslagen params opnieuw
uit en toetst ze nog eens; klopt een van beide niet, dan loopt de route niet en wordt de stand
`failed`.

Na die toets schrijft `prepareOperation` elk id in de params in de canonieke vorm (kleine letters),
vóór klassering, preview, hash en opslag; preview en uitvoering gebruiken dus hetzelfde id. Noemt
`setUserPermissions` dezelfde bibliotheek twee keer, dan is dat `400 session.invalid`, ook op de
gewone route.

**Een voorstel noemt zijn doel (review webscherm I3, I4).** Naast de padparameters krijgt elk id
van een bibliotheek, item of gebruiker in de body, en in de huidige waarde, een regel in
`resources`, tot 500 per voorstel; een id daarboven staat alleen in `changes`. Deze namen binden de
revisie niet en zijn een momentopname van het voorbereiden: een latere naamswijziging staat er niet in. Bij `deleteHistoryEntry`, `deleteDownload` en `stopTranscodeSession` zoekt de server
de regel op en noemt de titel (en bij de laatste de gebruiker); `changes` draagt daar één regel met
de padparameter als `field` en het tijdstip, en waar bekend het toestel, in `from`. Bestaat de regel
niet of is ze van een ander, dan geeft `prepareOperation` dezelfde 404 als de gewone route. Kan
een doel uit de `summary` voor deze lezer geen naam krijgen, dan zegt de `summary` dat met een vaste
zin, dezelfde voor onbekend en voor niet leesbaar. De leesregel hierboven blijft de enige poort.

De params die de server opslaat zijn door jsonb genormaliseerd: escapes uitgeschreven
(`"Caf\u00e9"` wordt `"Café"`, `"a\/b"` wordt `"a/b"`) en getallen als numeric (`1e3` wordt
`1000`, `-0` wordt `0`; `1.0` blijft `1.0`, en een getal boven 2^53 blijft exact). Klassering,
preview, `params_hash` en revisie rekent de server bij voorbereiden met precies die vorm, zodat ze
bij goedkeuren en uitvoeren op de opgeslagen params hetzelfde uitkomen (herreview 2 R4). Params die
jsonb niet opslaat, zoals een NUL (`\u0000`) in een sleutel of waarde, geven
`400 session.invalid` (m1).

**Grens op getallen in params (herreview 3 S2).** jsonb slaat `1e131000` compact op maar schrijft
het uit als 131.000 cijfers. Daarom weigert `prepareOperation` met `400 session.invalid`, vóór elke
andere stap, elk getal in params (op elke diepte, ook in `query`) waarvan het literal langer is dan
40 tekens, of dat een exponent heeft waarbij de lengte van het literal plus de absolute waarde van
de exponent meer is dan 40. Zo komen `1e131000`, `-1e131000`, `1E400`, `1e-41` en een decimaal met
60 nullen er niet in; `9007199254740993` (2^53+1), `1e3`, `1e36` en `-12.5` komen langs deze grens
(daarna geldt nog het schema van het veld). De MCP-laag
(body tot 264 KiB) gaat langs dezelfde handler en dus dezelfde grens; een getal boven float64
weigert de MCP-laag al bij het lezen van de argumenten. Ook de genormaliseerde params zijn ten
hoogste 256 KiB.

`WebAuthnAssertion`, `PasskeyRegistrationOptions` en `Passkey` volgen de WebAuthn Level 2-vorm
(`id`, `rawId`, `response.clientDataJSON`, `response.authenticatorData`, `response.signature`,
`response.userHandle`, `type`).

`Capabilities` krijgt één optioneel veld volgens regel 1: `management_operations: boolean`.
Afwezig betekent dat de server G1 niet kent. De vlag vertelt een client dat de routes bestaan; hij
verandert voor bestaande clients niets, behalve de weigeringen voor API-tokens uit hoofdstuk 9:
de B- en C-routes, een rolwijziging, `createUser`, `createApiToken` en een wachtwoord zetten.

## 6. WebAuthn

- **Challenge:** 32 willekeurige bytes per `startOperationApproval`, eenmalig, 2 minuten geldig.
  De server bewaart haar gekoppeld aan operation-id, `params_hash`, `preview_revision`, de
  goedkeurende gebruiker en zijn sessie. Een assertie die bij een andere koppeling hoort, wordt
  geweigerd.
- **Controles bij goedkeuren:** `type` is `webauthn.get`; `origin` in `clientDataJSON` is exact
  `web_origin`; `rpIdHash` is de hash van de RP-ID (de host van `web_origin`); de flags tonen
  user presence en user verification; de handtekening klopt tegen een passkey van de goedkeurder
  zelf (`allowCredentials` bevat alleen zijn passkeys); `signCount` is hoger dan de bewaarde
  waarde, of beide zijn 0. Een lagere waarde weigert de assertie en zet de passkey op verdacht.
- **Wanneer er een HTTPS-route is:** klasse C is alleen beschikbaar als `web_origin` met
  `https://` begint en het verzoek over die origin binnenkomt. Localhost telt niet als
  HTTPS-route; dat is genoeg voor een ontwikkeltest, niet voor "klaar".
- **Registratie:** alleen over die HTTPS-route, met een menselijke sessie (hoofdstuk 3), met
  het wachtwoord opnieuw ingevoerd. Heeft het account al een passkey, dan bevestigt de bestaande
  passkey ook de nieuwe. Een registratie die zonder bevestiging begon, controleert bij het
  afronden onder een vergrendeling van het account dat er nog steeds geen passkey is; anders
  `operation.passkey_required`. API-tokens en MCP kunnen nooit een passkey registreren. Omdat een
  agent geen eigen menselijk account kan maken (hoofdstuk 2), kan hij ook geen software-passkey op
  zo'n account zetten. Een credential-id dat al geregistreerd is geeft
  `operation.passkey_already_registered`.
- **Open punt (review A I1, besluit bij Michel):** verwijderen met wachtwoord en daarna opnieuw
  registreren omzeilt de bevestiging van een nieuwe passkey door een bestaande. Wie een sessie
  en het wachtwoord heeft, verwijdert de passkey (sessie plus wachtwoord, hoofdstuk 4) en
  registreert daarna zonder bevestiging een eigen passkey. Een agent komt hier niet bij: hij
  krijgt geen menselijke sessie en zet geen wachtwoord. Opties: zo laten, of verwijderen ook
  laten bevestigen met een assertie van een passkey van het account, plus een herstelroute
  waarmee een beheerder de passkey van een ander verwijdert (anders kan een huishouden met één
  beheerder die zijn passkey kwijt is klasse C niet meer herstellen). Dat tweede is een nieuw
  verplicht veld en een nieuwe route, dus een besluit buiten dit venster. Een derde, lichtere
  optie (herreview G1): na het verwijderen van een passkey een wachttijd (bijvoorbeeld 24 uur)
  voordat het account zonder bevestiging een nieuwe passkey registreert of klasse C goedkeurt,
  of een melding aan de andere beheerders en in de auditlog dat een passkey verwijderd is. Dat
  maakt het omzeilen niet onmogelijk, wel zichtbaar of trager, zonder herstelroute. Het gedrag
  blijft tot dat besluit zoals hoofdstuk 4 het beschrijft.
- **Eén poging per challenge:** een mislukte assertie of attestatie verbruikt de challenge, ook
  bij registreren, maar pas nadat vaststaat dat de challenge bij deze gebruiker,
  sessie en handeling hoort. Uitzondering in de bouw (herreview M-d): slaagt de assertie, maar
  faalt daarna de transactie van het akkoord (de revisie veranderde, of `signCount` klopt bij
  het vastleggen niet meer), dan rolt het verbruik van de challenge mee terug. Binnen de 2
  minuten van de challenge kan dezelfde sessie het dan nog eens proberen, voor dezelfde
  operation en dezelfde revisie. Een andere sessie, operation of revisie kan dat niet, dus dit
  geeft geen extra aanvalsruimte; het is alleen ruimer dan "één poging".

## 7. Foutcodes

Er komt één nieuw domein, `operation`. Het patroon van `ErrorEnvelope.code` in `openapi.yaml` en
de `expected`-lijst in `scripts/check_protocol.py` gaan in hetzelfde venster mee. Een nieuw domein
is een besluit; dit voorstel vraagt het aan.

| Code | Status | Wanneer |
| --- | --- | --- |
| `operation.not_found` | 404 | Onbekend, of niet zichtbaar voor deze aanvrager |
| `operation.expired` | 409 | Goedkeuren of uitvoeren na `expires_at` |
| `operation.revision_mismatch` | 409 | De resource veranderde na de preview; opnieuw voorbereiden |
| `operation.not_approved` | 409 | Uitvoeren zonder akkoord |
| `operation.approval_channel_forbidden` | 403 | Goedkeuren met een API-token |
| `operation.approval_required` | 403 | Een API-token op een oude REST-route van een B- of C-capability, ook een rolwijziging |
| `operation.secure_context_required` | 409 | Klasse C, of passkeyregistratie, zonder HTTPS-route |
| `operation.passkey_required` | 403 | Klasse C zonder geldige assertie met user verification |
| `operation.permission_revoked` | 403 | Het recht verdween tussen voorbereiden, goedkeuren en uitvoeren |
| `operation.already_finished` | 409 | Annuleren na uitvoeren |
| `operation.passkey_already_registered` | 409 | Een passkey registreren waarvan het credential-id al bestaat (fixronde review A M2) |

Voor de laatste beheerder komt `auth.last_admin` (409), naast het bestaande
`auth.owner_immutable`, op de REST-routes en als `outcome.error` van een operation.

Rol, bibliotheekrechten en het bereik van het API-token worden bij voorbereiden, goedkeuren en uitvoeren alle drie opnieuw gecontroleerd.

## 8. De laatste beheerder

Vandaag is de owner al beschermd: hij kan niet gedegradeerd of verwijderd worden
(`auth.ErrOwnerImmutable`, `internal/auth/users.go`), en `users_single_owner_idx` laat hoogstens
één owner toe. Zolang er een owner is, blijft er dus een beheerder over. De nieuwe regel is een
extra borging die niet op die eigenschap leunt, zodat een latere eigendomsoverdracht hem niet
stilletjes breekt:

- Een rolwijziging (`updateUser` met `role`) of `deleteUser` vergrendelt in dezelfde transactie
  eerst de rijen van alle gebruikers met rol `owner` of `admin` (`SELECT id FROM users WHERE role
  IN ('owner','admin') FOR UPDATE`) en telt daarna wat er na de wijziging overblijft. Zo zien twee
  gelijktijdige degradaties elkaar. Blijft er niemand over, dan volgt `auth.last_admin` en
  verandert er niets.
- De controle zit in `internal/auth`, dus ze geldt voor de operation en voor de REST-route.
- `setUserPermissions` wijzigt geen rol en valt er niet onder.
- Een passkey verwijderen kost nooit de toegang tot de server. Zonder passkey is klasse C alleen
  niet beschikbaar; inloggen en A, A2 en B blijven werken. Het open punt in hoofdstuk 6 (verwijderen
  en opnieuw registreren) raakt alleen het vermogen om klasse C goed te keuren, niet de toegang tot
  de server.

## 9. De gate op de oude REST-routes

- Een API-token op een oude schrijvende route van een B- of C-capability krijgt
  `403 operation.approval_required` met `details.capability`. De agent gebruikt
  `prepareOperation` en, na het akkoord, `executeOperation`. De oude route krijgt geen nieuwe
  header en geen nieuw verplicht veld.
- Bij `createCollection`, `updateCollection`, `revokeSession` en `updateUser` beslist de gate op
  aanvrager en velden: delen, beheer van een ander en een rolwijziging gaan door de gate. Een
  privécollectie en de eigen sessie intrekken gaan zoals nu.
- `createUser`, `createApiToken` en een wachtwoord zetten zijn voor elk API-token geweigerd
  (hoofdstuk 2).
- Menselijke sessies houden alle routes zoals ze zijn, ook de rolwijziging (keuze 1, antwoord c). Plex, Jellyfin en lokaal
  veranderen niet. De beheerschermen van Pleya Web (S10.4 gebruikers, S10.6 tokens) blijven werken, ook
  rollen wijzigen; de bouw bewijst dat met een test.
- Compatibiliteit: de nieuwe weigeringen voor API-tokens veranderen het
  gedrag van bestaande routes. Het venster legt ze vast als bewuste uitzondering op de
  compatibiliteitsregels uit
  [hoofdstuk 12.3](pleya-server-architecture.md#123-versionering-en-compatibiliteitsregels), met
  reden: zonder die weigeringen werkt de gate niet.
- Uitvoeren verbruikt de operation in één transactie met de wijziging, zodat dubbel uitvoeren
  onmogelijk is.
- Afwijking in de bouw (fixronde review B M1): de wijziging loopt via de bestaande route en dus
  niet in dezelfde transactie als het verbruik. Wat wel in één transactie zit: de operation
  `FOR UPDATE`, de revisie opnieuw uitgerekend met de resources `FOR SHARE`, en de overgang
  `approved` naar `executing`. Dubbel uitvoeren blijft onmogelijk. Er blijft een kort venster
  tussen het verbruik en de route waarin een gelijktijdige wijziging van de resource niet gezien
  wordt. Een 5xx, een verlopen context of een paniek van de route geeft `unknown`, een 4xx
  `failed`; lukt het vastleggen van de uitkomst niet, dan opnieuw en daarna `unknown`. Een 503
  van het onderhoudshek (een restore begon tussen het verbruik en de route) geeft `failed`: het
  hek weigert voordat de route loopt, dus er veranderde niets (herreview M-b). Ook dan is voor een
  nieuwe poging een nieuwe voorbereiding en een nieuw akkoord nodig.
- Bekend restpunt (herreview M-c): bij `patchSettings` vergrendelt het uitvoeren alle rijen van
  `server_settings` `FOR SHARE`. Een gelijktijdige `patchSettings` die sleutels in een andere
  volgorde schrijft, kan een deadlock geven; Postgres breekt er dan één af. Treft dat het
  uitvoeren, dan volgt een 500 en blijft de operation `approved`, zodat opnieuw uitvoeren kan.
  Er gaat geen data verloren; niet gebouwd.
- Bekend restpunt (herreview 3 m2): bij een capability op een item die de voorbereider zelf mag
  lezen (`setFavorite` en de andere van klasse a) bindt `preview_revision` de toestand van het item
  (bestaat niet, of titel, bibliotheek en tijdstip). Wie `params_hash` en het algoritme kent, kan
  daaruit, of met `expected_revision` (409 tegen 200), afleiden of een item-id bestaat in een
  bibliotheek waar hij geen recht op heeft. De gewone route geeft in beide gevallen 404. Er lekt
  geen titel of andere waarde, alleen het bestaan van een id dat hij al moet kennen.
  Mogelijke fix: voor een onleesbaar item alleen het id in de revisie binden. Niet gebouwd.
- Bekende restpunten uit de laatste herreview (22 december 2026), geen van drie gebouwd:
  - Een beheertoken dat via REST een ingetrokken sessie van een ander intrekt, krijgt
    `403 operation.approval_required`; een onbekend id geeft 404. Een beheerder die het id al kent,
    ziet zo dat die sessie bestaan heeft. Hetzelfde patroon geldt voor `updateCollection` op een
    privécollectie.
  - Bij `createCollection` geeft `"shared_with":[ ]` met een spatie een beheerder met een sessie 400 bij het voorbereiden,
    terwijl de gewone route die body aanneemt. De herklassering vergelijkt ruwe bytes.
  - Er is geen grens op het aantal operations per gebruiker en verlopen operations worden niet
    opgeruimd. Eén operation is wel begrensd (256 KiB). Voorstel voor het vervolg: verlopen en
    afgeronde operations na een vaste termijn opruimen, met behoud van de auditregel.
- Bekende restpunten uit de herreview van het akkoordscherm (#745), niet gebouwd:
  - R5: voorbereiden op een bestaand maar onleesbaar item duurt gemiddeld ongeveer 0,3 ms langer dan op een onbekend id, door één extra rechtenquery.
  - R6: een `createDownload` die vóór deze wijziging is voorbereid, toont in de `summary` geen titel en geen melding daarover, en een oud voorstel met een verzonnen veld eindigt na akkoord in `failed`; zulke voorstellen verlopen binnen 15 minuten.
  - R7: de melding voor gemengd schrift mist woorden in één vreemd schrift, een cijfer als breekpunt en wiskundige of brede letters; ze is een hulp, geen grens.
  - Een aanvraag aan `prepareOperation` mag in totaal 8 KiB zijn (`maxRequestBodyBytes`), dus ongeveer 200 id's; de ruimere grens op `params` wordt nooit bereikt. Een lange lijst in één voorstel vervangen kan dus niet.
- Open vraag buiten G1 (review van #742): een leestoken kan via REST favorieten, waarderingen,
  spoorvoorkeuren, kijkstatus en downloads van het eigen account wijzigen en eigen sessies
  intrekken, omdat die routes niet achter `ownDataWrite` staan. Dat gedrag bestond al vóór G1.
  Strenger maken verandert bestaand gedrag en vraagt dus een eigen besluit.

## 10. MCP

- Elke A-, A2-, B- en C-tool wordt een voorbereidtool: hij roept `prepareOperation` aan en geeft
  `id`, preview en de link naar het akkoordscherm in Pleya Web terug. De agent kan de status lezen
  en na het akkoord `executeOperation` aanroepen.
- `mcp_policy.json` krijgt `access: prepare` naast `read` en `blocked`. De generator weigert
  `prepare` voor een D-operatie en voor een capability zonder klasse in dit voorstel.
- C-tools staan in de lijst, maar melden `secure_context_required` zolang er geen HTTPS-route is.
- Voor A en A2 geeft het akkoord de mens overzicht, geen bescherming: hetzelfde API-token kan die
  acties via REST zonder akkoord doen (bijvoorbeeld `clearHistory` of `clearMemory`), net als
  vandaag. Wie een agent dat niet toevertrouwt, geeft hem een token met een smaller bereik.

## 11. Migraties

Voorwaarts en nieuw. Bestaande migraties blijven ongewijzigd (checksums in `internal/migrate`). De
nummers volgen op `0038` en staan zo op main sinds #738.

- `0039_management_operations.sql`: `management_operations` (id, capability, class, state,
  actor_user_id, actor_via, credential_id, params jsonb, params_hash, preview jsonb,
  preview_revision, idempotency_key uniek per actor, expires_at, outcome jsonb, tijdstempels),
  `management_approvals` (operation_id uniek, approved_by, method, passkey_credential_id,
  approved_at).
- `0040_webauthn_credentials.sql`: `webauthn_credentials` (id, user_id, credential_id uniek,
  public_key, sign_count, suspect, transports, name, created_at, last_used_at) en
  `webauthn_challenges` (kort levend, één keer bruikbaar, met de koppeling uit hoofdstuk 6).

Proeven voor upgrade, migratie en rollback draaien alleen op geïsoleerde data
(`pleya_server/scripts/test-db.sh`).

## 12. Keuzes van Michel (21 december 2026)

1. **Rolwijziging door een mens: antwoord c.** De passkey geldt alleen als een API-token een rol
   wijzigt. Een mens in Pleya Web houdt de huidige route. Een mens die via `/mcp` met een
   sessie een rol wijzigt, krijgt een operation van klasse B (preview, akkoord in Pleya Web,
   geen passkey), omdat de passkey aan het API-token hangt. Rolbeheer thuis blijft werken, en de
   matrixrij "Gebruikers met rollen" wordt niet geraakt. De verworpen opties waren een passkey
   voor elke rolwijziging door een mens, met of zonder rol bij aanmaken.
2. **S16 mag dicht met benoemde rest.** S16 sluit zodra A, A2 en B af zijn en de MCP-clientproef
   slaagt; de open rest bij S16.3 is alleen de HTTPS-keten van klasse C (hoofdstuk 14). Wat wel
   bij de sluiting hoort: de gate uit hoofdstuk 9, de weigeringen voor API-tokens (ook op
   C-routes en bij passkeyregistratie), de laatste-beheerderregel, de melding
   `secure_context_required` voor C zonder HTTPS-route en de assertiecontrole met fixtures
   (besluit 5), met negatieve controles 1 tot en met 4 en 10 tot en met 12 groen, plus de
   regressietests bij 3 en 14 die laten zien dat menselijke routes blijven werken.
   Aanvulling 23 december 2026: de MCP-clientproef vervalt, zie de aanvulling onder de besluiten
   bovenaan dit document.

## 13. Negatieve controles

Elk met een test die faalt zonder de fix:

1. Een API-token en een `/mcp`-aanvraag op een oude REST-route van een B- of C-capability.
2. Goedkeuren met een API-token.
3. Een rolwijziging via de oude route door een API-token. (Daarnaast een regressietest, geen
   negatieve controle: een mens in Pleya Web wijzigt een rol zonder passkey.)
4. `createUser`, `createApiToken` en een wachtwoord zetten (ook voor de owner) met een admin-API-token.
5. Andere `params` of `preview_revision` na de preview.
6. Verlopen preview, en een verlopen of hergebruikte WebAuthn-challenge.
7. Recht ingetrokken tussen voorbereiden en uitvoeren.
8. Dubbel uitvoeren, ook gelijktijdig: één uitvoering, de tweede aanroep geeft de eerste uitkomst.
9. Crash tijdens het uitvoeren: de status wordt `unknown`, nooit `executed`.
10. Klasse C zonder passkey, met een assertie zonder user verification, met een assertie voor een
    andere operation of een andere gebruiker, met een verkeerde origin of `rpIdHash`, met een
    lagere `signCount`, en zonder HTTPS-route.
11. Passkeyregistratie via een API-token, buiten HTTPS, of zonder het wachtwoord opnieuw.
12. De laatste beheerder degradeert of verwijdert zichzelf, ook twee keer gelijktijdig (fixture
    zonder owner).
13. Een wachtwoord of token in een antwoord aan de agent.
14. Een privécollectie, de eigen sessie intrekken en een scan vanuit de app en Pleya Web, en een
    wachtwoordreset in Pleya Web, werken met een menselijke sessie zonder operation, en het MCP-paneel in Pleya Web
    werkt met een sessie.

## 14. Wanneer klasse C klaar is

Klasse C heet pas klaar als de hele keten over een HTTPS-route getest is: een passkey registreren,
een operation voorbereiden via een echte MCP-client, goedkeuren met de passkey op iPhone of Mac,
uitvoeren en het auditspoor nalopen. Tot die tijd mogen A, A2 en B af zijn en blijft C
`secure_context_required`. Waar die HTTPS-route vandaan komt (C-07, of een testinstance met een
eigen certificaat) beslist Michel bij stap 4; productie is het niet.

S16 mag sluiten zodra A, A2 en B af zijn en de MCP-clientproef slaagt, met als benoemde rest bij
S16.3 alleen de HTTPS-keten van klasse C (keuze 2, Michel, 21 december 2026). De gate,
de weigeringen voor API-tokens, de laatste-beheerderregel, `secure_context_required` en de
assertiecontrole met fixtures horen bij de sluiting (hoofdstuk 12).

Aanvulling 23 december 2026: de MCP-clientproef vervalt, zie de aanvulling onder de besluiten
bovenaan dit document. De eis voor klasse C hierboven verandert niet.

## 15. Wat dit voorstel niet doet

- Geen OAuth of gehoste koppeling, geen geheiminvoer bij een akkoord, geen predelegatie van
  routinehandelingen, geen providergeheimen via MCP.
- Geen tool voor `createUser`, `createApiToken` of een wachtwoord.
- Geen wijziging aan de REST-routes voor menselijke sessies, en geen wijziging aan Plex-,
  Jellyfin- of lokale backends.
