# Plan: Pleya Server MCP (S16), gereconstrueerd

Roadmap: C-05/S16 (server/web-stroom). Geen nieuw werkpakket.

Datum: 21 december 2026. Status: plan, goedgekeurd door Michel als richting ("plan
reconstrueren en G1 bouwen", 21 december 2026). Het plan zelf opent geen protocolvenster; Michel opende
het G1-venster later op 21 december 2026 met het
[mandaatbesluit](../../DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden), dat ook NAS en productie regelt.
Nieuwe MCP-exposure buiten het venster blijft dicht.

## Waarom dit plan

S16 leunde op een apart Big P/MCP-plan op branch `docs/bigp-mcp-roadmap`, commit `1d66b211`, in
`docs/plans/2026-11-01-big-p-server-mcp/`. Die branch is op 21 december 2026 niet op de remote te
vinden en ook niet op Michels Mac; de commit is in geen enkele bekende clone aanwezig. Het plan is
dus verloren.

Dit document bouwt het opnieuw op uit wat er wel is, en alleen daaruit:

- de code: `pleya_server/internal/mcp/` en `pleya_server/scripts/mcp_policy.json`, met de
  generator `pleya_server/scripts/gen_mcp_tools.py` en zijn tests;
- het G1-venstervoorstel: [`pleya-server-mcp-g1-window-proposal.md`](../../pleya-server-mcp-g1-window-proposal.md);
- het protocolhoofdstuk [`pleya-protocol-mcp.md`](../../pleya-protocol-mcp.md) en de
  operatordoc [`pleya-server-operator-mcp.md`](../../pleya-server-operator-mcp.md);
- het bewijs: [`qa/2026-11-05-server-mcp.md`](../../qa/2026-11-05-server-mcp.md) en
  [`qa/2026-11-05-server-mcp-g0.md`](../../qa/2026-11-05-server-mcp-g0.md);
- de rijen S16.1 tot en met S16.6 in `docs/PLEYA-SERVER-MASTERLIST.md`.

Wat het oude plan zei en hier niet terug te vinden is, staat als **verloren** gemarkeerd. Zo'n
punt is een open vraag, geen feit.

## Wat de fasen heten

De bewaarde stukken noemen G0 tot en met G5. Uit hun tekst is af te leiden:

| Fase | Bekend uit | Inhoud |
| --- | --- | --- |
| G0 | `qa/2026-11-05-server-mcp-g0.md` | Actuele routebasis: inventaris van alle routes, hergebruik van handlers, rollen, scopes, bibliotheekrechten, jobs, audit |
| G1 | het venstervoorstel, ingeperkt door het [contractvoorstel](../../pleya-server-mcp-g1-contract-proposal.md) | Gedeelde operations-laag, menselijk akkoord, REST-bypass dicht voor agentcredentials; geen geheimen via MCP |
| G2, G3 | alleen als naam ("de overige G2–G5-scope") | **Verloren** |
| G4, G5 | "de vier afzonderlijke clientketens van G4/G5" | Vier clientketens; dat het om acceptatie met echte clients gaat is een reconstructie uit die woorden. Welke vier is **verloren** |

Ook verloren: welke vier clientproeven het venstervoorstel naast de G2–G5-scope noemt (waarschijnlijk
dezelfde vier clientketens als hierboven), de oorspronkelijke inventaris van 109 routes (het bewijsbestand staat op de Mac onder het
taakpad uit de qa-notitie, niet in de repo), en wat het plan over Big P zelf zei.

## G0: wat er staat

- **Transport:** Streamable HTTP op `POST /mcp`, stateless, standaard uit via `mcp_enabled`.
  Elke tool loopt door dezelfde rol-, token- en bibliotheekautorisatie als de REST-route.
- **Register:** `mcp_policy.json` classificeert 127 operaties: 49 `read`, 78 `blocked`. De
  generator faalt bij een onbekende of gewijzigde operatie. De masterlijst (S16.5) en de qa-notitie
  noemen nog 121; dat rechtzetten hoort bij de masterlijst, niet bij dit plan.
- **Audit:** de handler houdt zijn onderwerp; de MCP-adapter legt de aanvrager apart vast als
  `actor_user_id` en `actor_session_id`.
- **Grenzen:** budget per gebruiker, gesloten argumentschema's, envelope 264 KiB, antwoord
  hoogstens 1 MiB, geen binaire antwoorden.
- **Status:** S16.1 tot en met S16.6 zijn `[~]`. De onafhankelijke review van 9 november trok de
  veiligheidsacceptatie in (qa-notitie). S16.3 (beheertools) wachtte op G1; de serverkant daarvan is op 22 december gemerged (#738).

## G1: de 78 geblokkeerde operaties ingedeeld

Voorstel; het venster legt de indeling vast. Besluiten van Michel van 21 december 2026 staan onder "Besluiten van Michel" en in het [contractvoorstel](../../pleya-server-mcp-g1-contract-proposal.md); waar ze afwijken van de tabel, gaan ze voor.

| Klasse | Wat | Akkoord | Operaties |
| --- | --- | --- | --- |
| A | Eigen account, omkeerbaar | Operation met preview, akkoord in Pleya Web met een gewone knop | favorieten, beoordelingen, spoorvoorkeuren, kijkstatus (`markWatchStateTree`), collecties en afspeellijsten aanmaken (privé), hernoemen of wijzigen zonder deelvelden (`updatePlaylist`, `updateCollection`) en items toevoegen of één item weghalen, downloads, activiteit delen |
| A2 | Eigen account, niet terug te draaien | Operation met preview die zegt wat verdwijnt, akkoord in Pleya Web met een bevestiging die het verlies noemt | geschiedenis wissen (`clearHistory`) of één regel eruit halen (`deleteHistoryEntry`), een eigen sessie intrekken (`revokeSession` op een eigen sessie), collectie of afspeellijst verwijderen, `replaceCollectionItems`, `replacePlaylistItems`, Big P-geheugen vervangen of wissen (`replaceMemory`, `clearMemory`) |
| B | Beheer, omkeerbaar of herhaalbaar | Operation met preview, akkoord door een beheerder in Pleya Web | scan, metadata verversen, match en overrides, artworkpins, jobs annuleren of herhalen, bibliotheek aanmaken of wijzigen of overnemen, opslag opnieuw controleren, verbindingscontrole, artworkcache legen, back-up maken of controleren, transcodesessie stoppen (`stopTranscodeSession`, alleen admin), een collectie gedeeld aanmaken of delen (`createCollection` of `updateCollection` met `visibility` of `shared_with`; de code eist daar al `canAdminister`, `allowListSharing`) |
| C | Zwaar of niet terug te draaien | Operation met preview, akkoord met WebAuthn en user verification | back-up terugzetten, ondertekeningssleutel roteren, gebruiker verwijderen, `updateUser` met `role` door een API-token (altijd, ook op zichzelf), bibliotheekrechten zetten (`setUserPermissions`), sessie van een ander intrekken, bibliotheek verwijderen, prullenbak legen, `patchSettings` als geheel (onder meer `mcp_enabled`, token-TTL's, `public_url`, `web_origin`, `cors_origins`) |
| D | Blijvend buiten MCP | Geen tool | inloggen, verversen, setup, uitloggen, stream- en companiontickets, pushinstallaties, back-up downloaden, alle binaire leveringen, spelerruntime (`planPlayback`, heartbeat, `reportWatchState`, het stoppen van de eigen afspeelsessie `stopPlaybackSession`), bestanden verwijderen (`deleteItem`) |

De klasse van `updateUser`, `revokeSession`, `createCollection` en `updateCollection` hangt af
van de aanvrager of de velden, niet alleen van de operationId: beheer van een ander of delen valt
in B of C, de eigen variant in A of A2. `updateUser` met `role` door een API-token is altijd C, ook op het eigen
account; een mens die via `/mcp` met een sessie een rol wijzigt, krijgt B. Het eigen wachtwoord wijzigen is D: geen MCP-tool (het geheim loopt nooit door de
agent), en het houdt zijn gewone app-route. De REST-gate van stap 2 en 3
geldt alleen voor de B- en C-variant; een member die vanuit de app zijn eigen wachtwoord wijzigt
of de sessie van een gestolen telefoon intrekt, heeft geen akkoord in Pleya Web nodig.

`patchSettings` staat als geheel in C omdat het één operatie is; het venster kan per veld een
lagere klasse vastleggen, maar alleen als de route dat per veld afdwingt.

Besloten (Michel, 21 december 2026): gebruiker aanmaken en API-token uitgeven blijven voorlopig
buiten MCP (klasse D), en een rolwijziging door een API-token vraagt altijd een passkey. Uit de review volgt een
vaste eis: een API-token kan nooit een wachtwoord zetten, ook niet via REST, want anders kan een
agent als Michel inloggen. Via MCP kan `updateUser` dus alleen de rol wijzigen.

## Stap 1: dit plan en de verwijzingen (docs)

- Dit bestand.
- De verwijzingen naar de verloren branch wijzen naar dit plan: ROADMAP (S16-regel onder C-05),
  het venstervoorstel, beide qa-notities, `plans/2026-11-01-server-gap/` (UITVOERINGSKAART,
  IMPLEMENTATIE en PROMPT-ALS-MICHEL) en het serverplan. De oude commit blijft als historische vermelding staan, met
  de melding dat hij verloren is.
- Onafhankelijke review, want dit plan stuurt toekomstig werk.

## Stap 2: protocolvenster voor G1 (besluit Michel)

Het protocol is bevroren. G1 vraagt:

- een nieuwe routefamilie `/pleya/v1/management/operations` (capabilities lezen, voorbereiden,
  preview en status, goedkeuren, uitvoeren, annuleren, herhalen);
- schema's voor operation, preview met revisie, approval en ontvangstbewijs, en getypeerde
  foutcodes;
- voorwaartse migraties voor operations, approvals, credentialbinding en revisiebewijs;
- WebAuthn-registratie en -bevestiging voor klasse C;
- de regel dat een API-token op de oude schrijvende REST-paden van de capabilities in klasse B en
  C een goedgekeurde operation nodig heeft. Menselijke sessies in Pleya Web en de app houden die
  routes, ook voor een rolwijziging (contractvoorstel, hoofdstuk 1, 9 en 12). Klasse A, A2
  en D houden hun gewone REST-route voor de apps: een favoriet, een kijkstatusmelding of een
  afspeellijst vanuit de app vraagt nooit een akkoord in Pleya Web (venstervoorstel: persoonlijke
  playbackticks krijgen geen nieuwe bevestigingsstap). Alleen de MCP-tool voor A en A2 loopt via
  de operation.

Stap 2 levert een venstervoorstel met de exacte contractdiff, fixtures en de indeling hierboven:
[`pleya-server-mcp-g1-contract-proposal.md`](../../pleya-server-mcp-g1-contract-proposal.md).
Michel opende het venster op 21 december 2026 (mandaatbesluit, masterlijst "Scoped G1-venster").

WebAuthn werkt alleen in een veilige context. Localhost telt niet als HTTPS-route voor "klaar" (contractvoorstel, hoofdstuk 6). Besloten (Michel,
21 december 2026): er komt geen terugval via productie (`web.pleya.app`) en geen terugval naar
een gewone bevestigingsknop. Zonder geschikte HTTPS-route blijft klasse C geblokkeerd
(`secure_context_required`). C-07 neemt de planning niet over: A, A2 en B worden zonder HTTPS
gebouwd, en klasse C heet pas klaar als de hele keten over HTTPS getest is.

## Stap 3: bouwen als security-branches

Elke branch krijgt een eigen adversariële review vóór de bundel, dan een fixronde en een scoped
herreview (AGENTS.md).

1. **Operations-laag en migraties.** Voorbereiden, preview, status, annuleren, precies één keer
   uitvoeren, gedrag bij een crash tijdens het uitvoeren. Tests via `pleya_server/scripts/test-db.sh`.
2. **Menselijk akkoord.** Goedkeuren met een menselijke sessie in een eigen scherm in Pleya Web.
   Gewone beheerknoppen houden hun route, ook de rolwijziging. WebAuthn voor klasse C. Een API-token of een door de agent ingevulde
   `confirm` keurt nooit goed.
3. **REST-bypass dicht.** Voor API-tokens vereisen de oude schrijvende paden van klasse B en C de
   goedgekeurde operation; menselijke sessies en klasse A, A2 en D blijven zoals ze zijn (zie
   stap 2). Bij de vier gesplitste
   operaties beslist de gate op aanvrager en velden, niet op de operationId alleen; een test
   bewijst dat een privécollectie en het intrekken van de eigen sessie vanuit de app zonder
   akkoord blijven werken. Unified impact: dit raakt alleen Pleya Server als backend; de app
   en Pleya Web veranderen niet. Plex, Jellyfin en lokaal veranderen niet. Elke `MediaBackend` nalopen.
4. **MCP.** Per klasse de tools van `blocked` naar de operation-route in `mcp_policy.json`;
   generatorcheck en contracttest per tool.

Negatieve controles uit het voorstel, elk met een test die faalt zonder de fix: REST-bypass,
akkoord door de agent zelf, gewijzigde resource, parameters of revisie na de preview, verlopen
preview, ingetrokken rechten, dubbele uitvoering, crash tijdens uitvoering, geheim in een
antwoord aan de agent, de laatste beheerder die zijn rol verliest, en klasse C zonder passkey of
zonder HTTPS. De volledige lijst staat in het contractvoorstel, hoofdstuk 13.

## Stap 4: bewijs (Mac, één prompt)

Testinstance op de NAS; één echte externe MCP-client voor journey 8 (S16.6); akkoord met een
passkey op iPhone of Mac zodra er een HTTPS-route naar de testinstance is; audit nalopen. De testinstance en
productie volgen het mandaatbesluit, punt 3: eerst de testinstance, productie pas na een geslaagde
ronde daar en een verse, geverifieerde back-up.

## Besluiten van Michel (21 december 2026)

1. G1 klein houden: voorlopig geen gebruikers aanmaken of API-tokens uitgeven via MCP.
   Een rolwijziging door een API-token vraagt altijd een passkey; een mens in Pleya Web houdt de
   huidige route (keuze 1, antwoord c). De laatste beheerder kan zijn rol niet verliezen;
   dat is een eigen regel naast de passkey.
2. Geen terugval via productie of een gewone knop. Klasse C blijft dicht zonder HTTPS-route; C-07
   neemt de planning niet over.
3. S16 eindigt bij G1 plus één echte MCP-clientproef op de testinstance; G2 tot en met G5 worden
   niet gereconstrueerd zonder concrete behoefte. Vastgelegd in de
   [deviation](../../pleya-server-s16-scope-deviation.md). S16 mag dicht met klasse C als benoemde
   rest bij S16.3 tot er een HTTPS-route is (keuze 2).

Aanvulling 23 december 2026: de proef met een echte MCP-client uit besluit 3 en stap 4 vervalt op
besluit van Michel ("Beide laten vervallen",
[DEC-XXX (proeven vervallen)](../../DECISIONS.md#dec-xxx-proeven-vervallen)). Dat de proef de
sluiting van S16 daarmee niet meer tegenhoudt en als benoemde rest bij S16.6 blijft staan, is een
gevolgtrekking van de regie, niet apart door hem bevestigd. De rest van stap 4 en de besluiten
hierboven blijven gelden.

Het protocolvenster voor G1 is open; NAS en productie lopen via een lokale sessie op Michels Mac volgens het mandaatbesluit.

## Wat dit plan niet doet

- Geen contractwijziging vóór het venster; NAS, productie en builds alleen volgens het mandaatbesluit (lokale sessie, testinstance eerst).
- Geen bestaand migratiebestand aanpassen: `internal/migrate` controleert een checksum per bestand.
- Geen nieuwe MCP-exposure buiten wat het venster toestaat.

## Verificatie

- Stap 1: links, alle verwijzingen naar de verloren branch omgezet, onafhankelijke review.
- Stap 3: `scripts/check_protocol.sh` en `pleya_server/scripts/verify-protocol.sh` groen na het
  venster; `gen_mcp_tools.py --check` en `test_gen_mcp_tools.py`; Go-suite via `test-db.sh`;
  webtests; een negatieve controle per fix; adversariële review per branch.
- Klaar is: S16.1 tot en met S16.6 `[x]` met bewijs, of per rij een benoemd besluit.
