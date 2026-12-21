# Voorstel: contractwijziging voor G1 (operations en menselijk akkoord)

Roadmap: C-05/S16. Uitwerking van stap 2 uit het [MCP-plan](plans/2026-12-21-server-mcp/PLAN.md)
en van het [G1-venstervoorstel](pleya-server-mcp-g1-window-proposal.md).

**Status:** voorstel, 21 december 2026. Het protocol blijft bevroren. Dit document wijzigt
`docs/pleya-protocol/v1/openapi.yaml` niet; het beschrijft de diff die in het venster zou landen.
Het venster opent pas na een apart akkoord van Michel. NAS en productie vragen ook een eigen
akkoord.

## Besluiten van Michel die dit voorstel volgt (21 december 2026)

1. G1 blijft klein. Gebruikers aanmaken en API-tokens uitgeven blijven voorlopig buiten MCP.
2. Een rolwijziging vraagt altijd een passkey, ook op het eigen account.
3. De laatste beheerder kan zijn rol niet verliezen. Een passkey bewijst wie er bevestigt, niet
   dat er daarna nog een beheerder overblijft; dat is een aparte regel.
4. Er komt geen terugval via productie of via een gewone bevestigingsknop. Zware acties
   (klasse C) blijven geblokkeerd zolang er geen geschikte HTTPS-route naar de server is.
5. C-07 neemt de planning niet over. Wat los van HTTPS kan, wordt gebouwd. Klasse C heet pas
   klaar als de hele keten getest is: passkey registreren, bevestigen en uitvoeren, over HTTPS.
6. S16 eindigt bij G1 plus één echte MCP-clientproef op de testinstance. G2 tot en met G5 worden
   niet gereconstrueerd zolang er geen concrete behoefte is (zie de
   [deviation](pleya-server-s16-scope-deviation.md)).

## 1. Klassen na deze besluiten

De indeling uit het plan blijft staan, met twee verschuivingen:

- `createUser` en `createApiToken` gaan naar **D** (geen tool). Dat is de huidige stand in
  `mcp_policy.json` en blijft het in G1.
- `updateUser` krijgt via MCP alleen het veld `role`. Een wachtwoord zetten, voor jezelf of voor
  een ander, is **D**. Het geheim loopt nooit door de agent, en G1 bouwt ook geen menselijke
  geheiminvoer bij een akkoord.

| Klasse | Akkoord | Beschikbaar zonder HTTPS |
| --- | --- | --- |
| A | gewone knop in Pleya Web | ja |
| A2 | bevestiging die noemt wat verdwijnt | ja |
| B | beheerder in Pleya Web | ja |
| C | passkey met user verification | nee: de capability meldt `secure_context_required` |
| D | geen tool | n.v.t. |

## 2. Nieuwe routes

Alle routes vallen onder `/pleya/v1`, tag `administration`. Een API-token mag voorbereiden,
lezen, annuleren en uitvoeren, maar nooit goedkeuren. Een sessie die via MCP binnenkomt mag ook
niet goedkeuren.

| Methode en pad | operationId | Wie | Wat |
| --- | --- | --- | --- |
| `GET /management/capabilities` | `listManagementCapabilities` | elke ingelogde gebruiker | De capabilities die deze aanvrager mag voorbereiden, met klasse en beschikbaarheid |
| `POST /management/operations` | `prepareOperation` | idem | Maakt een operation met preview; idempotent op `idempotency_key` |
| `GET /management/operations` | `listOperations` | idem, eigen operations; admin ziet alle | Paginering zoals `/jobs` |
| `GET /management/operations/{operation_id}` | `getOperation` | idem | Status, preview, uitkomst |
| `POST /management/operations/{operation_id}/approve` | `approveOperation` | menselijke sessie met recht op de capability; nooit een API-token of MCP-sessie | Bindt het akkoord aan `preview_revision`; bij klasse C met een WebAuthn-assertie |
| `POST /management/operations/{operation_id}/execute` | `executeOperation` | voorbereider of goedkeurder | Voert precies één keer uit; een herhaalde aanroep geeft dezelfde uitkomst terug |
| `POST /management/operations/{operation_id}/cancel` | `cancelOperation` | voorbereider of admin | Alleen vóór uitvoeren |
| `POST /auth/webauthn/registration/options` | `startPasskeyRegistration` | menselijke sessie, wachtwoord opnieuw ingevoerd | Challenge voor een nieuwe passkey; alleen in een veilige context |
| `POST /auth/webauthn/registration` | `finishPasskeyRegistration` | idem | Slaat de publieke sleutel op |
| `GET /auth/webauthn/credentials` | `listPasskeys` | eigen account | Naam, aanmaakdatum, laatst gebruikt |
| `DELETE /auth/webauthn/credentials/{credential_id}` | `deletePasskey` | eigen account, wachtwoord opnieuw ingevoerd | Verwijdert een passkey |
| `POST /management/operations/{operation_id}/approve/options` | `startOperationApproval` | goedkeurder | WebAuthn-challenge voor klasse C, afgeleid van operation-id, `params_hash` en `preview_revision` |

Het akkoord hangt aan het kanaal, niet aan de persoon. Michel mag een operation goedkeuren die
zijn eigen agent voorbereidde; anders zou een huishouden met één beheerder klasse B nooit kunnen
gebruiken. Wat niet mag: goedkeuren via een API-token of een MCP-sessie, ook niet die van een andere
gebruiker. Een gewone beheerknop in Pleya Web bereidt voor en keurt goed vanuit dezelfde
menselijke sessie; dat mag, want daar zit geen agent tussen. Een operation van een agent wordt
goedgekeurd in een eigen scherm in Pleya Web, met de preview die de server maakte.

## 3. Nieuwe schema's

Alle aanvraagbody's zijn gesloten (`additionalProperties: false`) en elk enum-veld draagt
`x-unknown-safe`, zoals `check_protocol.sh` eist.

```yaml
ManagementCapability:
  type: object
  additionalProperties: false
  required: [capability, class, available]
  properties:
    capability: { type: string, description: "De operationId van de onderliggende REST-route, bijvoorbeeld startScan." }
    class: { type: string, enum: [a, a2, b, c], x-unknown-safe: true }
    available: { type: boolean }
    unavailable_reason: { type: string, enum: [secure_context_required, no_passkey, forbidden], x-unknown-safe: true }

PrepareOperationRequest:
  type: object
  additionalProperties: false
  required: [capability, params, idempotency_key]
  properties:
    capability: { type: string }
    params: { type: object, description: "Exact de body en padparameters van de REST-route; gevalideerd tegen dat schema." }
    expected_revision: { type: string, description: "Optioneel: de revisie die de agent zag; anders leest de server de huidige." }
    idempotency_key: { type: string, minLength: 16, maxLength: 128 }

Operation:
  type: object
  additionalProperties: false
  required: [id, capability, class, state, actor, params_hash, preview, preview_revision, created_at, expires_at]
  properties:
    id: { type: string, format: uuid }
    capability: { type: string }
    class: { type: string, enum: [a, a2, b, c], x-unknown-safe: true }
    state:
      type: string
      enum: [awaiting_approval, approved, executing, executed, refused, failed, unknown, cancelled, expired]
      x-unknown-safe: true
    actor:
      type: object
      additionalProperties: false
      required: [user_id, via]
      properties:
        user_id: { type: string, format: uuid }
        via: { type: string, enum: [session, api_token, mcp], x-unknown-safe: true }
    params_hash: { type: string, description: "SHA-256 van de canonieke params." }
    preview: { $ref: "#/components/schemas/OperationPreview" }
    preview_revision: { type: string }
    approval:
      type: object
      additionalProperties: false
      required: [approved_by, approved_at, method]
      properties:
        approved_by: { type: string, format: uuid }
        approved_at: { type: string, format: date-time }
        method: { type: string, enum: [button, passkey], x-unknown-safe: true }
    outcome:
      type: object
      additionalProperties: false
      properties:
        job_id: { type: string, format: uuid, description: "Bestaande job-ID's blijven leidend." }
        error: { $ref: "#/components/schemas/ErrorEnvelope" }
    created_at: { type: string, format: date-time }
    expires_at: { type: string, format: date-time, description: "Standaard 15 minuten na voorbereiden." }

OperationPreview:
  type: object
  additionalProperties: false
  required: [summary, resources, reversible]
  properties:
    summary: { type: string, description: "Leesbare zin, door de server gemaakt; nooit door de agent aangeleverd." }
    resources:
      type: array
      items:
        type: object
        additionalProperties: false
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
`response.userHandle`, `type`). De server eist user verification (`uv` in de authenticatorflags)
en controleert de origin tegen `web_origin` en `public_url`.

`Capabilities` krijgt één optioneel veld, volgens regel 1: `management_operations: boolean`.
Afwezig betekent dat de server G1 niet kent.

## 4. Foutcodes

Er komt één nieuw domein, `operation`, in het patroon van `ErrorEnvelope.code`. Per domein is
dat een besluit; dit voorstel vraagt het aan.

| Code | Status | Wanneer |
| --- | --- | --- |
| `operation.not_found` | 404 | Onbekend, of niet zichtbaar voor deze aanvrager |
| `operation.expired` | 409 | Goedkeuren of uitvoeren na `expires_at` |
| `operation.revision_mismatch` | 409 | De resource veranderde na de preview; opnieuw voorbereiden |
| `operation.not_approved` | 409 | Uitvoeren zonder akkoord |
| `operation.self_approval` | 403 | Goedkeuren via een API-token of een MCP-sessie |
| `operation.approval_required` | 428 | Oude REST-route van een B- of C-capability zonder goedgekeurde operation |
| `operation.secure_context_required` | 409 | Klasse C zonder HTTPS-route, of passkeyregistratie buiten een veilige context |
| `operation.passkey_required` | 403 | Klasse C zonder geldige assertie met user verification |
| `operation.permission_revoked` | 403 | Het recht verdween tussen voorbereiden, goedkeuren en uitvoeren |
| `operation.last_admin` | 409 | De uitvoering zou geen gebruiker met beheerrechten overlaten |
| `operation.already_finished` | 409 | Annuleren na uitvoeren |

Rechten worden bij voorbereiden, goedkeuren en uitvoeren alle drie opnieuw gecontroleerd.

## 5. De laatste beheerder

Vandaag is de owner al beschermd: hij kan niet gedegradeerd of verwijderd worden
(`auth.ErrOwnerImmutable`, `internal/auth/users.go`), en de index `users_single_owner_idx` laat
hoogstens één owner toe. Er blijft dus altijd een beheerder over, zolang er een owner is.

G1 maakt daar een eigen invariant van in plaats van erop te leunen:

- `executeOperation` voor `updateUser` (rol), `deleteUser` en `setUserPermissions` telt in
  dezelfde transactie de gebruikers met rol `owner` of `admin` na de wijziging. Is dat nul, dan
  volgt `operation.last_admin` en verandert er niets.
- Dezelfde controle zit in de oude REST-route en in `internal/auth`, zodat een latere
  eigendomsoverdracht (die PS-9 nu niet kent) de regel niet stilletjes breekt.
- Een passkey verwijderen kan nooit de toegang tot de server kosten. Zonder passkey is klasse C
  alleen niet beschikbaar; inloggen en de klassen A, A2 en B blijven werken.
- Negatieve controle: een test die de owner-controle tijdelijk passeert (fixture met alleen
  admins) en bewijst dat de laatste admin zichzelf niet kan degraderen of verwijderen.

## 6. REST-bypass dicht

- Een oude schrijvende route van een B- of C-capability accepteert de aanvraag alleen met de
  header `Pleya-Operation: <operation_id>`. Die operation moet goedgekeurd zijn, voor exact deze
  `params_hash`, en mag nog niet uitgevoerd zijn. Zonder die header volgt
  `428 operation.approval_required` met `details.capability`.
- Bij `createCollection`, `updateCollection`, `revokeSession` en `updateUser` beslist de gate op
  aanvrager en velden: delen, beheer van een ander en een rolwijziging gaan door de gate. Een
  privécollectie, de eigen sessie intrekken en het eigen wachtwoord wijzigen gaan zoals nu.
- Klasse A, A2 en D houden hun gewone route. Kijkstatus, favorieten en afspeellijsten vanuit de
  app veranderen niet.
- Compatibiliteit: de server zet de gate pas aan als `management_operations` in capabilities
  staat. Pleya Web schakelt in dezelfde bundel over. Een oudere app die een beheerroute aanroept,
  krijgt de getypeerde 428 en toont de generieke melding "doe dit in Pleya Web". De mobiele
  beheerschermen (S10.6) worden in de bouw nagelopen. Plex, Jellyfin en lokaal veranderen niet.

## 7. MCP

- Elke A-, A2-, B- en C-tool wordt een voorbereidtool: hij roept `prepareOperation` aan en geeft
  `id`, preview en de link naar het akkoordscherm in Pleya Web terug. De agent kan de status lezen
  en na het akkoord `executeOperation` aanroepen.
- `mcp_policy.json` krijgt `access: prepare` naast `read` en `blocked`. De generator weigert
  `prepare` voor een D-operatie en voor een capability zonder klasse in dit voorstel.
- C-tools staan in de lijst, maar melden `secure_context_required` zolang er geen HTTPS-route is.

## 8. Migraties

Voorwaarts en nieuw. Bestaande migraties blijven ongewijzigd (checksums in `internal/migrate`).
De nummers zijn voorlopig en volgen op `0038`.

- `0039_management_operations.sql`: tabel `management_operations` (id, capability, class, state,
  actor_user_id, actor_via, credential_id, params jsonb, params_hash, preview jsonb,
  preview_revision, idempotency_key uniek per actor, expires_at, outcome jsonb, tijdstempels) en
  `management_approvals` (operation_id uniek, approved_by, method, passkey_credential_id,
  approved_at).
- `0040_webauthn_credentials.sql`: tabel `webauthn_credentials` (id, user_id, credential_id
  uniek, public_key, sign_count, transports, name, created_at, last_used_at) en
  `webauthn_challenges` (kort levend, één keer bruikbaar).

Proeven voor upgrade, migratie en rollback draaien alleen op geïsoleerde data
(`pleya_server/scripts/test-db.sh`).

## 9. Negatieve controles

Elk met een test die faalt zonder de fix:

1. Oude REST-route van een B- of C-capability zonder `Pleya-Operation`.
2. Goedkeuren via een API-token en via een MCP-sessie, ook als die van een andere gebruiker is.
3. Andere `params` of `preview_revision` na de preview.
4. Verlopen preview.
5. Recht ingetrokken tussen voorbereiden en uitvoeren.
6. Dubbel uitvoeren: de tweede aanroep voert niets uit en geeft de eerste uitkomst.
7. Crash tijdens het uitvoeren: de status wordt `unknown`, nooit `executed`.
8. Klasse C zonder passkey, met een assertie zonder user verification, met een assertie voor een
   andere operation, en zonder HTTPS-route.
9. De laatste beheerder degradeert of verwijdert zichzelf.
10. Een wachtwoord of token in een antwoord aan de agent.
11. Een privécollectie aanmaken en de eigen sessie intrekken vanuit de app werken zonder akkoord.

## 10. Wanneer klasse C klaar is

Klasse C heet pas klaar als de hele keten over HTTPS getest is: een passkey registreren, een
operation voorbereiden via een echte MCP-client, goedkeuren met de passkey op iPhone of Mac,
uitvoeren en het auditspoor nalopen. Tot die tijd mogen A, A2 en B af zijn en blijft C
`secure_context_required`. Waar die HTTPS-route vandaan komt (C-07 of een testinstance met een
eigen certificaat) beslist Michel bij stap 4; productie is het niet.

## 11. Wat dit voorstel niet doet

- Geen OAuth of gehoste koppeling, geen geheiminvoer bij een akkoord, geen predelegatie van
  routinehandelingen.
- Geen nieuwe tool voor `createUser`, `createApiToken` of een wachtwoord.
- Geen wijziging aan Plex-, Jellyfin- of lokale backends.
