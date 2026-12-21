# Plan: Pleya Server MCP (S16), gereconstrueerd

Roadmap: C-05/S16 (server/web-stroom). Geen nieuw werkpakket.

Datum: 21 december 2026. Status: plan, goedgekeurd door Michel als richting ("plan
reconstrueren en G1 bouwen", 21 december 2026). Het opent geen protocolvenster en geeft geen
toestemming voor NAS, productie of nieuwe MCP-exposure; die besluiten staan hieronder apart.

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
| G1 | het venstervoorstel | Gedeelde operations-laag, menselijk akkoord, REST-bypass dicht, geheimen alleen via menselijke invoer |
| G2, G3 | alleen als naam ("de overige G2 tot en met G5-scope") | **Verloren** |
| G4, G5 | "de vier afzonderlijke clientketens van G4/G5" | Acceptatie met echte clients, vier ketens; welke vier is **verloren** |

Ook verloren: de "vier afzonderlijke" punten die het venstervoorstel na G2 tot en met G5 noemt,
de oorspronkelijke inventaris van 109 routes (het bewijsbestand staat op de Mac onder het
taakpad uit de qa-notitie, niet in de repo), en wat het plan over Big P zelf zei.

## G0: wat er staat

- **Transport:** Streamable HTTP op `POST /mcp`, stateless, standaard uit via `mcp_enabled`.
  Elke tool loopt door dezelfde rol-, token- en bibliotheekautorisatie als de REST-route.
- **Register:** `mcp_policy.json` classificeert 127 operaties: 49 `read`, 78 `blocked`. De
  generator faalt bij een onbekende of gewijzigde operatie.
- **Audit:** de handler houdt zijn onderwerp; de MCP-adapter legt de aanvrager apart vast als
  `actor_user_id` en `actor_session_id`.
- **Grenzen:** budget per gebruiker, gesloten argumentschema's, envelope 264 KiB, antwoord
  hoogstens 1 MiB, geen binaire antwoorden.
- **Status:** S16.1, S16.2, S16.4, S16.5 en S16.6 zijn `[~]` op lokaal bewijs; de onafhankelijke
  review van 9 november trok de veiligheidsacceptatie in voor alles buiten de leestools. S16.3
  (beheertools) wacht op G1.

## G1: de 78 geblokkeerde operaties ingedeeld

Voorstel, nog niet besloten. Het venster (stap 2) legt de indeling vast.

| Klasse | Wat | Akkoord | Operaties |
| --- | --- | --- | --- |
| A | Eigen account, omkeerbaar | Operation met preview, akkoord in Pleya Web met een gewone knop | favorieten, beoordelingen, spoorvoorkeuren, kijkstatus (`reportWatchState`, `markWatchStateTree`), geschiedenis wissen, eigen lijsten en collecties, downloads, activiteit delen, Big P-geheugen |
| B | Beheer, omkeerbaar of herhaalbaar | Operation met preview, akkoord door een beheerder in Pleya Web | scan, metadata verversen, match en overrides, artworkpins, jobs annuleren of herhalen, bibliotheek aanmaken of wijzigen of overnemen, opslag opnieuw controleren, verbindingscontrole, artworkcache legen, back-up maken of controleren, transcode- of afspeelsessie stoppen |
| C | Zwaar of niet terug te draaien | Operation met preview, akkoord met WebAuthn en user verification | back-up terugzetten, ondertekeningssleutel roteren, gebruiker verwijderen, rol of rechten wijzigen, sessie intrekken, bibliotheek verwijderen, prullenbak legen, instellingen die beveiliging raken |
| D | Blijvend buiten MCP | Geen tool | inloggen, verversen, setup, uitloggen, stream- en companiontickets, pushinstallaties, back-up downloaden, alle binaire leveringen, `planPlayback` en heartbeat (runtime van een speler, geen agenthandeling), bestanden verwijderen (`deleteItem`) |

Gebruiker aanmaken en API-token uitgeven (nu `blocked` als credentialhandeling) passen in
klasse C met de regel uit het voorstel: het geheim komt alleen bij de mens, de agent ziet een
ontvangstbewijs en de status.

## Stap 1: dit plan en de verwijzingen (docs)

- Dit bestand.
- De verwijzingen naar de verloren branch wijzen naar dit plan: ROADMAP (S16-regel onder C-05),
  het venstervoorstel, beide qa-notities, `plans/2026-11-01-server-gap/` (UITVOERINGSKAART en
  IMPLEMENTATIE) en het serverplan. De oude commit blijft als historische vermelding staan, met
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
- de regel dat de oude schrijvende REST-paden van dezelfde capabilities een goedgekeurde
  operation vereisen, met compatibiliteitsregels voor oudere clients.

Stap 2 levert een venstervoorstel met de exacte contractdiff, fixtures en de indeling hierboven.
Pas na Michels akkoord gaat het venster open.

Risico dat het voorstel moet oplossen: WebAuthn werkt alleen in een veilige context (HTTPS of
localhost). Via `web.pleya.app` kan het. Thuis over plat HTTP niet; daar hangt klasse C aan C-07
(LAN first, TLS thuis) of het voorstel noemt een terugval, bijvoorbeeld akkoord via
`web.pleya.app` op een ander toestel.

## Stap 3: bouwen als security-branches

Elke branch krijgt een eigen adversariële review vóór de bundel, dan een fixronde en een scoped
herreview (AGENTS.md).

1. **Operations-laag en migraties.** Voorbereiden, preview, status, annuleren, precies één keer
   uitvoeren, gedrag bij een crash tijdens het uitvoeren. Tests via `pleya_server/scripts/test-db.sh`.
2. **Menselijk akkoord.** Goedkeuren in Pleya Web; een gewone beheerknop en een agent gebruiken
   dezelfde operation. WebAuthn voor klasse C. Een API-token of een door de agent ingevulde
   `confirm` keurt nooit goed.
3. **REST-bypass dicht.** De oude schrijvende paden vereisen de goedgekeurde operation. Unified
   impact: dit raakt alleen Pleya Server als backend; de app gebruikt voor beheer de nieuwe route,
   Plex, Jellyfin en lokaal veranderen niet. Elke `MediaBackend` nalopen.
4. **MCP.** Per klasse de tools van `blocked` naar de operation-route in `mcp_policy.json`;
   generatorcheck en contracttest per tool.

Negatieve controles uit het voorstel, elk met een test die faalt zonder de fix: REST-bypass,
akkoord door de agent zelf, gewijzigde resource, parameters of revisie na de preview, verlopen
preview, ingetrokken rechten, dubbele uitvoering, crash tijdens uitvoering, geheim in een
antwoord aan de agent.

## Stap 4: bewijs (Mac, één prompt)

Testinstance op de NAS; een echte externe MCP-client voor journey 8 (S16.6); akkoord met een
passkey op iPhone of Mac; audit nalopen. Productie pas na Michels akkoord.

## Besluiten bij Michel

1. Het venster van stap 2 openen, met de klasse-indeling.
2. De terugval voor WebAuthn thuis zolang C-07 er niet is.
3. G2 tot en met G5: opnieuw afbakenen, of S16 laten eindigen bij G1 plus journey 8.

## Wat dit plan niet doet

- Geen contractwijziging vóór het venster; geen NAS, productie of build zonder Michels woord.
- Geen bestaand migratiebestand aanpassen: `internal/migrate` controleert een checksum per bestand.
- Geen nieuwe MCP-exposure buiten wat het venster toestaat.

## Verificatie

- Stap 1: links, alle verwijzingen naar de verloren branch omgezet, onafhankelijke review.
- Stap 3: `scripts/check_protocol.sh` en `pleya_server/scripts/verify-protocol.sh` groen na het
  venster; `gen_mcp_tools.py --check` en `test_gen_mcp_tools.py`; Go-suite via `test-db.sh`;
  webtests; een negatieve controle per fix; adversariële review per branch.
- Klaar is: S16.1 tot en met S16.6 `[x]` met bewijs, of per rij een benoemd besluit.
