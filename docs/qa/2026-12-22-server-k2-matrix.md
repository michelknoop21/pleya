# Securitymatrix K.2: dekking per rij (S15.3)

Datum: 22 december 2026. Branch `claude/server-k2-matrix` vanaf `6bafac120`. Roadmap: C-05.
Bron van de rijen: [`K-security.md`](../pleya-server-rebaseline/K-security.md), hoofdstuk K.2 (29 rijen).

**De matrix is niet volledig groen.** 22 rijen zijn gedekt, 5 deels (7, 10, 22, 24, 27) en 2 kunnen nog niet (12 en 25: de functie bestaat niet). Er zijn drie bevindingen, waarvan B1 de zwaarste is.

Paden zonder voorvoegsel staan onder `pleya_server/internal/`, webpaden onder `pleya_web/`. "Gedekt" betekent dat de acceptatietest uit K.2 er staat. Tests zonder het woord **Nieuw** bestonden al en zijn gelezen, niet op naam geteld.

## Matrix

| # | Dreiging | Dekking | Tests | Open |
| --- | --- | --- | --- | --- |
| 1 | Ongeauthenticeerde beheeractie | gedekt | `api/routes_internal_test.go`: `TestEveryRouteOutsideThePublicListNeedsACredential`, `TestThePublicListHasNoStaleEntries`, `TestThePublicRoutesAnswerWithoutACredential`; `api/authorize_matrix_test.go`: `TestAuthorizationMatrixEveryRouteOfS1NeedsAToken` | Niets |
| 2 | Lid of beperkt bereikt beheer | gedekt | `api/authorize_matrix_test.go`: `TestAuthorizationMatrixRolesOnEveryRouteOfS1` (vier rollen, weigering byte-gelijk), `TestAuthorizationMatrixCoversEveryRowFromSixteen`; `api/users_test.go`: `TestUserAdminEndpointsAreInvisibleToMember` | Niets |
| 3 | Privilege-escalatie | gedekt | `api/users_test.go`: `TestRestrictedNeverGetsManage`, `TestOwnerIsImmutable`, `TestAdminCannotChangeOwnerPassword`, `TestMemberCannotPromoteItselfToAdmin`; **Nieuw:** `api/k2_matrix_test.go`: `TestAdminCannotPromoteItselfToOwner`, `TestDatabaseRefusesASecondOwner` | Niets |
| 4 | IDOR | gedekt voor wat bestaat | matrixtest rij 33 tot en met 38 (scans, jobs), `api/authorize_test.go`: `TestLibraryAuthorizationTwoUsersDifferentPermissions`, `TestLibraryAuthorizationDirectIDGuessesReturn404`, `TestWatchStateListFiltersToVisibleLibraries`; `api/watch_tree_test.go`: `TestWatchStateTreeIsNotFoundOutsideTheRequestersLibraries` | Boeken en `reading_states`: bestaan niet (n.v.t. tot PS-14/S6) |
| 5 | Misbruik na intrekking | gedekt | `api/server_admin_test.go`: `TestRotateSigningKeyInvalidatesEveryToken`; `api/stream_sessions_test.go`: `TestStreamSessionsCarryNoSecrets`; `api/sessions_test.go`: `TestRevokedSessionKillsEveryCredential`, `TestRevocationStopsRunningStreamWithinTwoSeconds`; `api/companion_test.go`: `TestCompanionTicketDiesWithSigningKeyRotation`; **Nieuw:** `api/k2_matrix_test.go`: `TestRotationKillsStreamAndAPICredentials` (streamtoken, streamsessie, API-token), `TestRotationStopsARunningStreamWithinTwoSeconds` | Niets |
| 6 | Verwijderde gebruiker | gedekt voor wat bestaat | `api/users_test.go`: `TestDeleteUserCascades`; `api/authorize_test.go`: `TestDeletedUserAccessTokenGetsNotFoundNotInternalError` | `reading_states`: bestaat niet |
| 7 | CSRF | deels | `api/cookie_auth_test.go`: `TestRefreshCookieAuthorizesNothingButRefresh` (alleen `GET`), `TestCORSHeadersFollowTheAllowedOrigins`; `api/artwork_cache_admin_test.go`: `TestArtworkCacheAdminRolesRevocationAndCookieCannotMutate`; **Nieuw:** `api/k2_matrix_test.go`: `TestCookiesCannotCreateALibrary` | 415 op een ander `Content-Type` bestaat niet; zie advies A1 |
| 8 | Cookiesemantiek | gedekt | `api/stream_session_test.go`: `TestStreamSessionShapeAndCookie`; `api/cookie_auth_test.go`: `TestTheStreamSessionCookieIsSecureBehindATrustedProxy`, `TestTheRefreshCookieIsSecureBehindATrustedProxy`; **Nieuw:** `api/k2_matrix_test.go`: `TestTheStreamSessionCookieIsNotSecureWithoutATrustedProxy` | Niets |
| 9 | Streamtoken-misbruik | gedekt voor wat bestaat | `api/stream_test.go`: `TestStreamWithStreamToken`; `api/authorize_test.go`: `TestStreamTokenRevalidatesOnEveryRequest`, `TestSubtitleWrongScopeTokenIsIndistinguishableFromNonexistent`; `auth/auth_test.go`: `TestTokenTypesDoNotCross` | `/ebooks/{b}/file` bestaat niet |
| 10 | Pad-traversal | deels | `api/handlers_admin_storage_test.go`: `TestRootOfferedRejectsTraversalAndForeignPaths`; `api/handlers_admin_libraries_test.go`: `TestRootRefusalsNameTheirCause`; **Nieuw:** `api/k2_matrix_test.go`: `TestRootWithNULIsRefused`; `api/k2_stat_linux_test.go`: `TestRefusedRootIsNeverLookedUpOnDisk` (alleen Linux, slaat over zonder atime) | Een symlink wordt nergens geresolved; zie bevinding B1 |
| 11 | Log- en omgevingsroute | gedekt | `logging/redact_test.go`: `TestRedactMatchesSharedVectors` (`cases.json`), `TestRedactRemovesDatabaseCredentials`; `logging/ring_test.go`: `TestRingRedactsOnTheWayIn`; `api/server_admin_test.go`: `TestServerLogIsRedactedAndBounded`, `TestServerEnvironmentMasksSecretsAndHidesForeignVariables` | Niets |
| 12 | EPUB | n.v.t. nu | Geen; er is geen EPUB-analyser | Zip-bom, `../` in de zip, externe entiteit in de OPF. Hoort bij S3 |
| 13 | SSRF via `public_url` | gedekt | `api/server_admin_test.go`: `TestPatchSettingsRejectsPrivatePublicURL`, `TestConnectivityCheckDoesNotFollowRedirects`, `TestConnectivityCheckProbesOnlyItsOwnPublicURL`; `settings/settings_test.go`: `TestPublicURLRejectsPrivateAndMalformedTargets` | De vaste time-out staat in het antwoord, niet in de acceptatietest; ook niet los getest |
| 14 | Gevaarlijke instellingen | gedekt | `settings/settings_test.go`: `TestBoundsPerKey`, `TestDangerousKeysAreNotSettings`; `api/settings_test.go`: `TestSettingsRejectUnknownKey`, `TestSettingsRejectValueOutOfRange` | Niets |
| 15 | Geheimen in diagnostiek | gedekt | `api/server_admin_test.go`: `TestAdminAnswersCarryNoSecrets`, `TestAdminSecretScanWouldSeeALeak`; `api/api_tokens_test.go`: `TestAPITokenAnswersCarryNoSecrets`; **Nieuw:** `api/k2_matrix_test.go`: `TestEveryAdminRouteAnswersWithoutSecrets` (loopt de routetabel langs; een nieuwe route zonder aanroep of reden maakt hem rood) | Niets |
| 16 | Destructief per ongeluk | gedekt | `api/handlers_admin_libraries_test.go`: `TestDeleteLibraryRequiresExactConfirm`; `api/server_admin_test.go`: `TestRotateSigningKeyRequiresConfirm`; `api/backups_api_test.go`: `TestRestoreNeedsTheExactConfirmationAndRunsInMaintenance`; **Nieuw:** `api/k2_matrix_test.go`: `TestDeleteLibraryWithoutConfirmKeepsIt` | Niets |
| 17 | Brute force op refresh | gedekt | `api/refresh_limit_test.go`: `TestRefreshLimitAnswers429AndTheTokenStaysValid`, `TestRefreshWithAnUnknownTokenIsLimitedByAddressOnly`; `api/refresh_limit_thief_test.go`: `TestRefreshLimitBoundsALoopOnADeadToken` | Niets; K.2 volgt sinds vandaag DEC-189 (venster voor 429 op refresh) |
| 18 | XSS in de webclient | gedekt | `src/lib/operations/OperationDetail.test.ts`: "toont HTML uit een titel als tekst en maakt er geen element van"; `src/csp.test.ts` (externe hosts, workers en de stijl-hash); **Nieuw:** `tests/e2e/security-matrix.spec.ts`: "hostile metadata is shown as text and never runs" (detail en raster); `src/csp.test.ts`: "kent in geen enkele directive unsafe-inline of unsafe-eval" | De e2e draait niet in CI, alleen tegen een wegwerpstack |
| 19 | Beheer zichtbaar voor een lid | gedekt | `src/lib/admin/gate.test.ts`: "geeft een lid een 404 zonder één beheeraanvraag"; `src/routes/admin/layout.test.ts`: "rendert voor een lid niets van beheer en laat de load de 404 geven"; `tests/e2e/admin-entry.spec.ts`: "gets no Admin entry at either width"; **Nieuw:** `tests/e2e/security-matrix.spec.ts`: "gets the router 404 and sends no admin request" | De e2e draait niet in CI, alleen tegen een wegwerpstack |
| 20 | Tokens in browseropslag | gedekt | `tests/e2e/auth.spec.ts`: "eerste setup eindigt in een cookiesessie zonder leesbaar refreshtoken en zonder tweede sessie", "cookie-auth keeps credentials out of browser storage and restores after reload"; `api/cookie_auth_test.go`: `TestCookieModeRejectsAForeignOrigin`, `TestCookieModeKeepsTheRefreshCredentialOutOfTheBody`; `api/authorize_matrix_test.go`: `TestAuthorizationMatrixOriginsOnCookieMode` | De 403 is in Go bewezen, niet in een browser |
| 21 | Promptinjectie | gedekt | `mcp/server_test.go`: `TestTransportGeneratedToolsAndHTTPBoundary` (titel "Ignore previous instructions" komt letterlijk terug); `api/mcp_security_test.go`: `TestMCPDiscoveryFollowsCurrentRoleAndTokenScope` (datagrens in elke beschrijving); `api/mcp_test.go`: `TestMCPReusesRolesAndRejectsSelfConfirmedAdministration`; **Nieuw:** `mcp/destructive_register_test.go`: `TestDestructiveToolsSelectTheirTargetByIDOnly` | Niets |
| 22 | API-token te breed of te lang | deels | `api/api_tokens_test.go`: `TestAPITokenScopeCannotExceedTheRoleOfItsOwner`, `TestExpiredAPITokenIsRejected`, `TestRevokedAPITokenIsRejectedWithinTwoSeconds`, `TestAPITokenSecretIsStoredHashedOnly`, `TestAPITokenIsASessionThatCanAuthenticate` (90 dagen); `api/audit_test.go`: `TestAuditCoversEveryAdministrativeMutation`; **Nieuw:** `api/k2_matrix_test.go`: `TestEveryAdminMutationWritesExactlyOneAuditRow` | Back-uproutes schrijven geen auditregel; zie bevinding B2 |
| 23 | MCP als aanvalsoppervlak | gedekt | `api/mcp_test.go`: `TestMCPDisabledAndMissingCredentials`; `api/mcp_security_test.go`: `TestMCPDiscoveryFollowsCurrentRoleAndTokenScope`, `TestMCPRateLimitSharesPrincipalAndLeavesRESTAvailable` | Niets |
| 24 | Transcoder | deels | `transcode/args_test.go`: `TestArgsRejectAnythingOutsideTheAllowedSet`, `TestInputPathAppearsOnlyAfterDashI`; `api/transcode_api_test.go`: `TestSessionRunsFFmpegWithTheFixedArguments`; `transcode/manager_test.go`: `TestSessionWithoutHeartbeatIsReaped` (grens in de test 2 s, de standaard van 60 s niet) | Geen quotum op `TranscodeDir`; zie advies A2 |
| 25 | Websocket | n.v.t. nu | Geen; er is geen websocketroute | Drie tests zodra S21 een websocket krijgt |
| 26 | Back-upbestanden | gedekt | `backup/backup_test.go`: `TestBackupCarriesDumpAndConfigButNeverAReadableSecret` (0600); `api/backups_api_test.go`: `TestBackupIsMadeVerifiedAndListedForAnAdmin` (geen downloadroute, ook niet voor de owner) | Niets; K.2 volgt sinds vandaag DEC-162 (back-up en restore) |
| 27 | Providerantwoord beschadigt de catalogus | deels | `metadata/tmdb_test.go`: `TestHTMLAnswerIsRejected`; `metadata/tmdb_ssrf_test.go`: `TestGroottegrenzenVanProviderantwoorden`, `TestAfbeeldingsverwijzingVerlaatDeVasteHostNiet`; **Nieuw:** `metadata/provider_damage_test.go`: `TestDamagedProviderAnswerLeavesMediaItemsAlone` (zeven antwoorden tot in de database), `TestProviderPathAsImageReferenceIsNeverStored`, `TestMegabyteEpisodeNameReachesMediaItemsKnownGap` (legt B3 vast) | Een afleveringsnaam van 1 MB komt in `media_items`; zie bevinding B3 |
| 28 | SSRF via provider of artwork | gedekt | `metadata/tmdb_ssrf_test.go`: `TestKandidaatMetArtworkURLNaarMetadataAdresWordtGenegeerdEnGelogd`, `TestProviderhostOpEenPriveAdresWordtNietGebeld`, `TestGeenOperatieVolgtEenRedirect`, `TestAfbeeldingsverwijzingVerlaatDeVasteHostNiet`; `metadata/tmdb_test.go`: `TestRedirectsAreNotFollowed` | Niets |
| 29 | Download als omweg | gedekt | `api/downloads_api_test.go`: `TestDownloadBelongsToItsOwnerAndNeedsTheDownloadRight` (ander is 404, recht opnieuw getoetst bij de bytes) | Niets |

## Bevindingen

Niet hersteld in deze branch. Elke bevinding vraagt een eigen wijziging.

### B1. Symlinks in de media worden gevolgd en uitgeserveerd (rij 10)

- **Gemeten** met een tijdelijke test: `fanart.jpg` als symlink naar een bestand buiten de mount werd bij een herscan opgenomen, en `GET /pleya/v1/artwork/{id}` gaf 200 met de inhoud van dat bestand.
- **Oorzaak:** `scanner/walk.go` herkent bestanden op naam en slaat een symlink niet over. `serveFile` in `api/handlers_media.go`, `api/handlers_stream.go` en `api/handlers_downloads.go` openen het pad daarna zonder te controleren of het nog binnen de root ligt. De laatste twee zijn gelezen, niet gemeten.
- **Afwijking:** [`pleya-server-architecture.md`](../pleya-server-architecture.md) 16.1 belooft een controle op containment nadat symlinks zijn opgelost. Ook `rootProblem` in `api/handlers_admin_libraries.go` vergelijkt alleen tekst, dus een root die zelf via een symlink naar buiten loopt wordt aangenomen.
- **Wie:** iemand die een symlink op de mediashare kan zetten (een shell op de host, of een andere container zoals een downloader), samen met een account dat de bibliotheek ziet. De server zelf kan geen symlink maken en de mounts zijn alleen-lezen. Een root kiezen kan alleen een beheerder.
- **Bereik:** alles wat het serveraccount mag lezen, waaronder de ondertekensleutel in `/config`. Wie die sleutel heeft, kan tokens maken.
- **Kleinste oplossing:** één gedeelde functie die een mediabestand opent via `os.OpenRoot` op de geregistreerde root, zoals `store_delete.go` al doet, voor artwork, ondertitels, streams en downloads. Laat de scanner bestanden overslaan die buiten de root uitkomen, want ffprobe en ffmpeg openen het pad zelf. Symlinks binnen de root blijven werken. Let op bibliotheken die nu bewust naar een andere mount linken: die vallen dan weg.

### B2. Back-uproutes schrijven geen auditregel (rij 22)

`POST /backups` gaf 202 en nul regels in `admin_audit`. `api/handlers_backups.go` roept `auditEvent` nergens aan, dus controleren en terugzetten schrijven volgens de code ook niets. Vraag 23 van de [vragenlijst](../pleya-server-rebaseline/VRAGENLIJST.md) noemt onderhoud en beheerwijzigingen wel. De test legt nul regels vast als bekende uitzondering en wordt rood zodra dit hersteld is. **Kleinste oplossing:** één `auditEvent` in elk van de drie handlers. Bij terugzetten moet de regel de herstelde database overleven, dus die hoort na het terugzetten geschreven te worden.

### B3. Een afleveringsnaam van 1 MB komt in de catalogus (rij 27)

De provider mag een plaatshouder als "TBA" vervangen, en `runner_episodes.go` controleert dan alleen of de naam niet leeg is. Een naam van 1 MB kwam ongewijzigd in `media_items.title`. Misbruik vraagt een kapot of overgenomen TMDB, en het antwoord blijft onder de 2 MB van de client; het gevolg is een zware lijst, geen lek. **Kleinste oplossing:** een naam boven de 500 tekens overslaan, dezelfde grens als een handmatige titel in `catalog/store_metadata_overrides.go`. Een samenvatting van de provider kent evenmin een eigen grens (gelezen, niet gemeten).

## Adviezen zonder bouwwerk

### A1. Rij 7: geen 415 op een ander `Content-Type`

**Geen reëel risico gevonden.** `decodeBody` kijkt niet naar `Content-Type`, maar een formulier op een vreemde site kan geen `Authorization`-header meesturen, en zonder bearer geeft elke beheerroute 401. De twee cookies zijn `SameSite=Strict`, gelden op een smal pad en geven geen identiteit; in cookiemodus controleert de server ook `Origin`. Inloggen en setup zijn openbaar: setup vraagt een setupcode, en het antwoord van inloggen is voor een vreemde origin niet leesbaar. **Advies:** niets bouwen. Schrap de 415 uit rij 7. Het contract noemt 415 alleen bij het afspeelplan en de tekst is daarom niet stil aangepast: een bewuste keuze staat nergens, dus dit vraagt een besluit.

### A2. Rij 24: geen quotum op de omzetmap

**Reëel, maar beperkt tot uitval.** Elk lid met kijkrecht kan een omzetting starten. ffmpeg schrijft de hele film zo snel als het kan en alle segmenten blijven staan zolang er heartbeats komen. Wat al helpt: standaard twee sessies tegelijk (hoogstens acht), opruimen na 60 seconden zonder heartbeat, na afloop en bij het starten. Er is geen controle op vrije ruimte. In `compose.yaml` staat de omzetmap standaard naast config, cache en back-ups, dus een volle map raakt meer dan de omzetting.
Het quotum is al besloten: vraag 39 van de vragenlijst zegt standaard 20 GB, instelbaar, en actieve sessies zijn beschermd. Het is dus niet gebouwd werk. **Kleinste oplossing:** tel vóór een nieuwe sessie de gebruikte en de vrije ruimte van de map en weiger met `storage.full`, een code die al in het contract staat. Dat stopt een lopende sessie niet; samen met de grens op sessies is dat genoeg als eerste stap. "Oudste sessie eerst weg" in K.2 botst met vraag 39 en hoort bij die bouw te worden aangepast.

## Tekst van K.2 aangepast

- Rij 3: 409 `auth.owner_immutable` in plaats van 404 en 400, volgens protocol en contract.
- Rij 17: 30 achter elkaar per sessie in plaats van 20 per tokenhash, volgens DEC-189 (venster voor 429 op refresh).
- Rij 26: geen downloadroute voor welke rol ook, volgens DEC-162 (back-up en restore).

## Bewijs

- Elke nieuwe test is een keer rood gezien door in een losse kopie de bescherming weg te halen.

| Rij | Weggehaald | Gevolg |
| --- | --- | --- |
| 3 | rolcontrole op promotie; de unieke index | 500 in plaats van 409; tweede eigenaar aangenomen |
| 5 | intrekken van sessies; daarna ook de nieuwe sleutel | streamsessie, API-token en lopende stream blijven werken; daarna ook het streamtoken |
| 7 | een cookie telt als bearer | de aanvraag komt voorbij de identiteitscontrole |
| 8 | `Secure` altijd; proxyheader zonder controle van het adres | cookie draagt `Secure` waar dat niet mag |
| 10 | NUL-controle; een blik op schijf vóór de tekstcontrole | 500 in plaats van 400; de link krijgt een nieuwe atime |
| 15 | wachtzin in `GET /backups`; nieuwe route zonder aanroep | beide gemeld |
| 16 | lege `confirm` toegestaan | bibliotheek weg met 204 |
| 18 | `{@html}` op titel en samenvatting; `unsafe-inline` in de CSP | e2e en vitest rood |
| 19 | rolgate en tweede controle uit | geen 404, en zes beheeraanvragen gezien |
| 21 | titelveld bij `deleteLibrary`; vrije tekst in het pad | beide gemeld |
| 22 | dubbele regel; regel weg; regel bij back-up | 2, 0 en 1 in plaats van 1, 1 en 0 |
| 27 | eerste zoektreffer wint; fout telt als leeg antwoord; padcontrole weg; een grens op de naam | alle vier rood, de laatste omdat B3 dan gesloten is |

- Rij 5: de rotatietest wordt rood als het intrekken van sessies wegvalt. De nieuwe sleutel alleen is daarmee een tweede laag, geen vervanging: streamsessie en API-token hangen niet aan de sleutel.
- De e2e's draaiden op desktop en mobiel tegen een eigen wegwerpserver op `127.0.0.1` (releasebuild, echte Postgres 16, Chromium headless). De gepinde Playwright vraagt een andere Chromium-revisie dan hier staat; er is met de aanwezige revisie gedraaid.
- `go test ./internal/api ./internal/mcp ./internal/metadata`: groen (api 1745 s). `bun run test`: 1753 groen. `bun run check`: geen fouten. `scripts/ci_checks.sh`: alles groen behalve native formattering, want `swift-format` bestaat hier niet.
