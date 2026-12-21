# Voorstel: contractwijziging voor G1 (operations en menselijk akkoord)

Roadmap: C-05/S16. Uitwerking van stap 2 uit het [MCP-plan](plans/2026-12-21-server-mcp/PLAN.md)
en van het [G1-venstervoorstel](pleya-server-mcp-g1-window-proposal.md).

**Status:** voorstel, 21 december 2026. Het protocol blijft bevroren. Dit document wijzigt
`docs/pleya-protocol/v1/openapi.yaml` niet; het beschrijft de diff die in het venster zou landen.
Het venster opent pas na een apart akkoord van Michel. NAS en productie vragen ook een eigen
akkoord. Twee keuzes liggen nog bij Michel (hoofdstuk 12); waar het voorstel er een nodig heeft,
volgt het zijn woorden en staat de prijs erbij.

## Besluiten van Michel die dit voorstel volgt (21 december 2026)

1. G1 blijft klein. Gebruikers aanmaken en API-tokens uitgeven blijven voorlopig buiten MCP.
2. Een rolwijziging vraagt altijd een passkey.
3. De laatste beheerder kan zijn rol niet verliezen. Een passkey bewijst wie er bevestigt, niet
   dat er daarna nog een beheerder overblijft; dat is een aparte regel.
4. Er komt geen terugval via productie of via een gewone bevestigingsknop. Zware acties
   (klasse C) blijven geblokkeerd zolang er geen geschikte HTTPS-route naar de server is.
5. C-07 neemt de planning niet over. Wat los van HTTPS kan, wordt gebouwd. Klasse C heet pas
   klaar als de hele keten getest is: passkey registreren, bevestigen en uitvoeren, over HTTPS.
6. S16 eindigt bij G1 plus één echte MCP-clientproef op de testinstance. G2 tot en met G5 worden
   niet gereconstrueerd zolang er geen concrete behoefte is (zie de
   [deviation](pleya-server-s16-scope-deviation.md)).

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
  REST-routes, met één uitzondering: een rolwijziging (hoofdstuk 2 en keuze 1). Pleya Web en de
  app veranderen verder niet, er komt geen nieuw verplicht aanvraagveld op een bestaande route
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
- Een rolwijziging (`updateUser` met `role`) is klasse C, ook op het eigen account, en vraagt
  altijd een passkey, voor een API-token en voor een mens (Michels woord "altijd"). Voor een mens
  betekent dat: het rollenpaneel in Pleya Web (`UserEditor.svelte`) wijzigt een rol voortaan via
  een operation met passkey, niet meer via de oude route. De Flutter-app wijzigt geen rollen
  (`createUser` maakt daar altijd een member), dus daar verandert niets. Thuis over plat HTTP kan dat pas met een HTTPS-route; zie keuze 1
  voor de prijs en het alternatief.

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
    params: { type: object, description: "Exact de body en padparameters van de REST-route; gevalideerd tegen dat schema. Nooit een wachtwoord of token." }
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

ApproveOperationRequest:
  type: object
  additionalProperties: false
  required: [preview_revision]
  properties:
    preview_revision: { type: string }
    webauthn: { $ref: "#/components/schemas/WebAuthnAssertion", description: "Verplicht bij klasse c." }
```

`WebAuthnAssertion`, `PasskeyRegistrationOptions` en `Passkey` volgen de WebAuthn Level 2-vorm
(`id`, `rawId`, `response.clientDataJSON`, `response.authenticatorData`, `response.signature`,
`response.userHandle`, `type`).

`Capabilities` krijgt één optioneel veld volgens regel 1: `management_operations: boolean`.
Afwezig betekent dat de server G1 niet kent. De vlag vertelt een client dat de routes bestaan; hij
verandert voor bestaande clients niets, behalve de weigeringen uit hoofdstuk 9: de oude rolroute,
en voor API-tokens de B- en C-routes, `createUser`, `createApiToken` en een wachtwoord zetten.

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
  passkey ook de nieuwe. API-tokens en MCP kunnen nooit een passkey registreren. Omdat een agent
  geen eigen menselijk account kan maken (hoofdstuk 2), kan hij ook geen software-passkey op zo'n
  account zetten.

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
| `operation.approval_required` | 403 | Een API-token op een oude REST-route van een B- of C-capability, of een rolwijziging buiten een operation |
| `operation.secure_context_required` | 409 | Klasse C, of passkeyregistratie, zonder HTTPS-route |
| `operation.passkey_required` | 403 | Klasse C zonder geldige assertie met user verification |
| `operation.permission_revoked` | 403 | Het recht verdween tussen voorbereiden, goedkeuren en uitvoeren |
| `operation.already_finished` | 409 | Annuleren na uitvoeren |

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
  niet beschikbaar; inloggen en A, A2 en B blijven werken.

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
- Een rolwijziging via de oude route wordt voor iedereen geweigerd met
  `operation.approval_required`; Pleya Web gebruikt daarvoor de operation met passkey (keuze 1).
- Verder houden menselijke sessies alle routes zoals ze zijn. Plex, Jellyfin en lokaal
  veranderen niet. De beheerschermen van Pleya Web (S10.4 gebruikers, S10.6 tokens) blijven werken, behalve rollen wijzigen;
  de bouw bewijst dat met een test.
- Compatibiliteit: de nieuwe weigeringen voor API-tokens en voor de oude rolroute veranderen het
  gedrag van bestaande routes. Het venster legt ze vast als bewuste uitzondering op de
  compatibiliteitsregels uit
  [hoofdstuk 12.3](pleya-server-architecture.md#123-versionering-en-compatibiliteitsregels), met
  reden: zonder die weigeringen werkt de gate niet.
- Uitvoeren verbruikt de operation in één transactie met de wijziging, zodat dubbel uitvoeren
  onmogelijk is.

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
nummers zijn voorlopig en volgen op `0038`.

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

## 12. Keuzes die bij Michel liggen

1. **Rolwijziging voor mensen.** Dit voorstel volgt Michels woord: een rolwijziging vraagt altijd
   een passkey, ook voor een mens in Pleya Web. Wat dat kost en wat het niet dekt:
   - Zolang er thuis geen HTTPS-route is, kan niemand een rol wijzigen. "Gebruikers met rollen"
     is een essentiële rij in de vervangingsmatrix; dat is dan een blocker tot C-07 of een andere
     HTTPS-route, en wordt zo gerapporteerd.
   - Het werk zit alleen in het rollenpaneel van Pleya Web; de app wijzigt geen rollen.
   - Een beheerder kan zonder passkey een nieuwe gebruiker met rol `admin` aanmaken
     (`UserCreate.svelte`, `ASSIGNABLE_ROLES`), en een gebruiker verwijderen en opnieuw aanmaken
     met een andere rol. `deleteUser` vraagt voor een mens ook geen passkey. Telt "een rol
     toekennen bij aanmaken" als rolwijziging, dan kan thuis zonder HTTPS-route ook niemand een
     beheerder aanmaken; telt het niet, dan is de regel voor mensen met één omweg te ontlopen.

   Drie mogelijke antwoorden: (a) passkey voor elke rolwijziging door een mens, ook rol bij
   aanmaken; (b) alleen voor de rolwijziging zelf, met de omweg benoemd; (c) alleen als een
   API-token de rol wijzigt, en een mens houdt de huidige route.
2. **Mag S16 dicht met klasse C nog geblokkeerd?** Klasse C telt pas als klaar met de hele keten
   over HTTPS. Is er aan het einde van G1 geen HTTPS-route, dan kan S16 openblijven tot die er is,
   of sluiten met C als benoemde rest. Dit voorstel kiest geen van beide.

## 13. Negatieve controles

Elk met een test die faalt zonder de fix:

1. Een API-token en een `/mcp`-aanvraag op een oude REST-route van een B- of C-capability.
2. Goedkeuren met een API-token.
3. Een rolwijziging via de oude route, door een API-token en door een menselijke sessie.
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

## 15. Wat dit voorstel niet doet

- Geen OAuth of gehoste koppeling, geen geheiminvoer bij een akkoord, geen predelegatie van
  routinehandelingen, geen providergeheimen via MCP.
- Geen tool voor `createUser`, `createApiToken` of een wachtwoord.
- Geen wijziging aan de REST-routes voor menselijke sessies behalve de rolwijziging, en geen wijziging aan Plex-,
  Jellyfin- of lokale backends.
