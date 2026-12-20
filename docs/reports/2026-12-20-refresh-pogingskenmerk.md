# Refresh-pogingskenmerk: server en contract (C-05-REFRESH)

Roadmap: C-05. Besluit: DEC-XXX (refresh-pogingskenmerk). Branch `claude/pleya-server-refresh-bewijs`, niet gepusht, geen PR. Voorgesteld in het door Michel op 20 december 2026 goedgekeurde plan; het protocolvenster is open zodra Michel de PR merget. Unified impact: geen. Securitygevoelig (authenticatie, contract): de onafhankelijke adversariële review van de exacte diff moet nog.

## Commits

1. `feat(server): refresh-pogingskenmerk` (server, migratie `0038`, contract, specificatie, DEC, masterlijst, webtypes, dit rapport).
2. `test(protocol): fixtures voor het refresh-pogingskenmerk` (twee voorbeelden plus `manifest.json`), bewust apart en als laatste. Zie "Tegenstrijdigheid".

## Wat er veranderde

- `POST /auth/refresh` kent het optionele `attempt_id` (22 tot 128 tekens, base64url), alleen in tokenmodus, achter `capabilities.refresh_attempt`. Geen nieuwe route, foutcode of antwoordveld.
- Migratie `0038`: `auth_refresh_tokens.rotation_attempt_hash` (nullable), gezet op het token dat roteerde. Hash met eigen domeinvoorvoegsel, vergelijking in constante tijd.
- Buiten het respijt wordt oud token plus hetzelfde kenmerk bediend als de opvolger nooit is aangeboden, de sessie niet is ingetrokken en het oude token niet verlopen is. Anders exact het oude gedrag.
- Strenger dan gevraagd, en gedocumenteerd in de DEC: de opvolger die op dit pad wijkt krijgt de DEC-191-markering niet. Anders legt elke aanbieding van token plus kenmerk een reserve aan.
- `RotateRefreshTokenWith` is nieuw; `RotateRefreshToken` en `RotateRefreshTokenGated` zijn ongewijzigd van vorm, dus geen bestaande aanroeper of test is aangepast.
- Logregels met `session` en `reason` voor `replayed_grace`, `replayed_attempt`, `reused`, `expired`, `unknown`, `session_revoked`, `rate_limited`, `write_limited`. Een gewone rotatie logt niets extra's. De sessie komt uit de lookup die de limiter al deed.
- Niet gevraagd, wel nodig: matrixregel 113 met dekking in `TestAuthorizationMatrixCoversEveryRowFromSixteen` (K.3), de toets aan de zes regels in 17d.6, twee negatieve schemagevallen in `scripts/check_protocol.py`, `refresh_attempt: false` in twee webtestfixtures (zonder die regel faalt `bun run check`), en een regel in `pleya_server/README.md`.

## Bewijs (lokaal, Postgres 16; productie en CI pinnen een nieuwere versie)

- Nieuw: `internal/auth/refresh_attempt_test.go` 14 tests (30 subtests) en `internal/api/refresh_attempt_test.go` 7 tests (15 subtests), alle groen. Dekt eis 1 tot en met 9 uit de opdracht.
- `go vet ./...` schoon, `gofmt -l` leeg. `go test ./...`: 2314 pass, 6 skip, 1 fail over 31 pakketten met tests. Auth 106, api 1080 (5 skip), migrate 20.
- De ene fail is `internal/loudness TestMeasureTracksARealLevelDifference` en faalt ook zonder deze wijziging (ffmpeg 6.1.1 van Ubuntu in plaats van de gepinde build).
- Skips: `artwork TestCacheRealENOSPCCannotPublishOrReturnSuccess` en vijf browserfixtures in api (`TestArtworkCacheBrowserFixture`, `TestMCPBrowserFixture`, `TestTask5BrowserFixture`, `TestTask6EditorBrowserFixture`, `TestS11BrowserFixture`).
- `scripts/check_protocol.py` rechtstreeks met Python (venv, `-I`): 191 controles, 0 fouten. `gen_mcp_tools.py --check` en `test_gen_mcp_tools.py` groen.
- `scripts/check_server_responses.py` op de vangst van de api-tests: 185 antwoorden volgen `openapi.yaml`, waaronder het `TokenPair` van een herhaling op het kenmerk en `/info`.
- Web: `gen-api-types.sh` gedraaid (bun, geen Docker nodig), `check-api-types.sh` groen, `bun run check` 0 fouten, `bun run test` 1595 groen.

## Negatieve controles (elk teruggezet, bestand daarna byte-gelijk)

Kenmerkpad uit: 7 tests rood. Elk kenmerk telt: eis 2 rood. Sessiecontrole weg: eis 4 rood (alleen de variant met open tokens, zoals bedoeld). Verloopcontrole weg: eis 5 rood. Opvolger krijgt wel de markering: de dieftests en `TestRepeatingTheAttemptLeavesNoReserves` rood. Hash niet bewaard: eis 1 rood. Cookieweigering weg, vormcontrole weg, vlag uit, kenmerk niet doorgegeven, reden of sessie uit een logregel, kenmerk in een logregel: elk de bijbehorende api-test rood.

## Niet gedraaid

- `scripts/go-tool.sh`, `test-db.sh`, `check_protocol.sh` in hun container en `verify-local.sh`: geen Docker. Vervangen door de directe aanroepen hierboven.
- `scripts/ci_checks.sh` en elke Flutter-test: geen Flutter hier, en geen Dart gewijzigd.

## Tegenstrijdigheid, graag een keuze

De opdracht vroeg fixtures zoals PR #634 en verbood wijzigingen onder `test/`. `test/pleya_server/pleya_wire_contract_test.dart` eist precies 160 fixtures en een parser of uitstelregel per schema. Commit 2 maakt er 162 en voegt `RefreshRequest` toe, dus die Flutter-test wordt rood tot het clientdeel de telling en het schema bijwerkt. Zonder commit 2 blijft hij groen. Laat commit 2 vallen of neem hem mee met het clientdeel.

## Zorgen

- Niet bewezen dat dit Michels oorzaak is. De nieuwe logregels zijn de meting.
- De client moet één verversing tegelijk doen en een opgegeven antwoord negeren (17d.6); anders logt hij na een herhaling uit.
- Wie een aanvraag met token en kenmerk kan meelezen, heeft de resterende looptijd van het oude token in plaats van twee minuten, tot het slachtoffer ververst. Zie de dreigingsanalyse in de DEC.
- Een rotatie via het DEC-191-pad bewaart geen kenmerk; dat geval blijft zoals het was.
