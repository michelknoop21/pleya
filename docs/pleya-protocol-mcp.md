# MCP-transport van Pleya Server

Roadmap C-05/S16. Dit is een lokale proef, standaard uit. Beheer loopt via G1, de server-side laag van operations met een menselijk akkoord ([contractvoorstel](pleya-server-mcp-g1-contract-proposal.md)): een agent bereidt voor, een mens keurt goed met een eigen sessie, de agent voert uit. Het akkoordscherm in Pleya Web volgt nog; de server-API ervoor staat. Een door de agent ingevulde `confirm` is geen menselijk akkoord. Klasse C blijft dicht zonder HTTPS-route. Externe client-, CI-, apparaat-, NAS- en releaseacceptatie blijven afzonderlijk open.

## Verbinden en rechten

`POST /mcp` gebruikt stateless Streamable HTTP met JSON-antwoorden en een bestaand bearercredential. Gebruik voor agents een afzonderlijk leestoken. Een cookie of MCP-session-ID geeft geen rechten. Alleen een bevoegde beheerder kan `mcp_enabled` via de bestaande settingsroute wijzigen. Uitgeschakeld geeft het transport 404.

Iedere geregistreerde tool doorloopt de bestaande rol-, token- en bibliotheekautorisatie opnieuw. De lijst is privé, heeft TTL 0 en volgt de actuele rol en het tokenbereik. Het inschakelen van MCP geeft geen aanvullende rechten.

## Expliciet geclassificeerd register

[De classificatietabel](../pleya_server/scripts/mcp_policy.json) legt voor iedere OpenAPI-operatie de operationId, methode, het pad, de toegangskeuze en een reden vast. De toegangskeuze is `read`, `prepare`, `control` of `blocked`. De generator faalt bij een onbekende operatie, gewijzigd pad of methode, ontbrekende reden of verouderde classificatie. Een nieuwe GET of POST wordt dus niet automatisch beschikbaar.

- `read`: een gecontroleerde JSON-GET, zoals voorheen.
- `prepare`: een capability van klasse A, A2, B of C uit het contractvoorstel, met haar klassen in `classes`. De tool voert niets uit: hij post `capability`, `params` (`path`, `query`, `body`) en een verplichte `idempotency_key` naar `POST /management/operations` en geeft de operation met preview terug. De generator weigert `prepare` zonder klasse, voor een GET en voor klasse D (`createUser`, `createApiToken`). `TestCapabilityTableMatchesTheMCPPolicy` houdt de capabilitytabel in Go gelijk aan deze classificatie.
- `control`: alleen `executeOperation` en `cancelOperation`. Uitvoeren slaagt pas na een menselijk akkoord en voert precies één keer uit.
- `blocked`: geen tool. Daaronder vallen goedkeuren (`approveOperation`, `startOperationApproval`), passkeyregistratie, `prepareOperation` zelf, account- en tokenuitgifte, login, refresh, setup, streamcredentials, binaire leveringen en back-updownloads, omdat hun inhoud geheimen kan bevatten.

Het huidige register bevat 108 tools: 52 lees-, 54 voorbereid- en 2 besturingstools. Een directe aanroep van een uitgesloten naam bereikt geen API-handler. Daarnaast laat de server via `/mcp` alleen een GET van een leestool, `POST /management/operations` van een voorbereidtool en `POST .../execute` of `.../cancel` van een besturingstool door; elke andere route, ook de oude REST-route van een capability, geeft `approval_required`. Op REST krijgt een API-token met beheerrol en beheerbereik op een B- of C-route `operation.approval_required`; een ander token wordt daar geweigerd door de handler zelf (404, of `auth.scope_insufficient` bij het delen van een collectie). Klasse A en A2 vragen via REST geen akkoord. Een niet-beheerder ziet de leestools, de G1-lees- en besturingstools en alleen de voorbereidtools die hij in klasse A of A2 kan voorbereiden.

`gen_mcp_tools.py --check` controleert classificatie en gegenereerd register. Toolbeschrijvingen behandelen bibliotheekinhoud en logregels als onvertrouwde gegevens.

## Grenzen en antwoorden

JSON-RPC-arrays worden vóór SDK-dispatch geweigerd, ongeacht protocolversie. Alle MCP-aanvragen delen per geauthenticeerde gebruiker één budget: 60 direct, daarna één per seconde. Meerdere tokens van dezelfde gebruiker delen dat budget. Een volle kaart verwijdert geen actieve gebruikersbudgetten om nieuwe aanvragen toe te laten. HTTP 429 bevat `Retry-After`; de REST-limiter blijft afzonderlijk.

Argumenten hebben gesloten schema's onder `path`, `query` en waar nodig `header`. Andere doeladressen en Authorization-/Cookie-argumenten zijn niet toegestaan. De envelope blijft begrensd op 264 KiB. Binnenste dispatch behoudt de bestaande bodylimiet en maintenance-gate.

JSON- en tekstantwoorden komen als tekstcontent terug, maximaal 1 MiB per aanroep. Gebruik de bestaande paginering. Binaire antwoorden worden geweigerd; er zijn geen resource-links met ruwe Host-headers of gereflecteerde streamcredentials.

## Audit en goedkeuring

Een bestaande handler behoudt haar onderwerp in `UserID` en `SessionID`. De MCP-adapter legt de geverifieerde aanvrager afzonderlijk vast als `actor_user_id` en `actor_session_id` in het auditdetail. Een operation die via `/mcp` is voorbereid, draagt `actor.via = mcp`. Goedkeuren kan alleen een menselijke sessie buiten `/mcp`; voor klasse C met een passkey over de HTTPS-route (contractvoorstel, hoofdstuk 6).
