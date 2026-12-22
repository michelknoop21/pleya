# Securitymatrix K.2: dekking per rij (S15.3)

Datum: 22 december 2026. Branch `claude/server-mediabestanden`. Roadmap: C-05.
Bron van de rijen: [`K-security.md`](../pleya-server-rebaseline/K-security.md), hoofdstuk K.2 (29 rijen).

**27 rijen zijn gedekt, 2 kunnen nog niet** (12 en 25: de functie bestaat niet). De matrix is dus nog niet volledig groen. De punten B1, B2 en B3, het quotum van rij 24 en de tekst van rij 7 zijn in dezelfde branch verwerkt. Een onafhankelijke adversariële review is gedaan en verwerkt; de nieuwe controle van die verwerking staat nog open.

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
| 7 | CSRF | gedekt | `api/cookie_auth_test.go`: `TestRefreshCookieAuthorizesNothingButRefresh` (alleen `GET`), `TestCORSHeadersFollowTheAllowedOrigins`; `api/artwork_cache_admin_test.go`: `TestArtworkCacheAdminRolesRevocationAndCookieCannotMutate`; **Nieuw:** `api/k2_matrix_test.go`: `TestCookiesCannotCreateALibrary` | Niets; de 415-eis is uit K.2 geschrapt, zie A1 |
| 8 | Cookiesemantiek | gedekt | `api/stream_session_test.go`: `TestStreamSessionShapeAndCookie`; `api/cookie_auth_test.go`: `TestTheStreamSessionCookieIsSecureBehindATrustedProxy`, `TestTheRefreshCookieIsSecureBehindATrustedProxy`; **Nieuw:** `api/k2_matrix_test.go`: `TestTheStreamSessionCookieIsNotSecureWithoutATrustedProxy` | Niets |
| 9 | Streamtoken-misbruik | gedekt voor wat bestaat | `api/stream_test.go`: `TestStreamWithStreamToken`; `api/authorize_test.go`: `TestStreamTokenRevalidatesOnEveryRequest`, `TestSubtitleWrongScopeTokenIsIndistinguishableFromNonexistent`; `auth/auth_test.go`: `TestTokenTypesDoNotCross` | `/ebooks/{b}/file` bestaat niet |
| 10 | Pad-traversal | gedekt | `api/handlers_admin_storage_test.go`: `TestRootOfferedRejectsTraversalAndForeignPaths`; `api/handlers_admin_libraries_test.go`: `TestRootRefusalsNameTheirCause`; **Nieuw:** `api/k2_matrix_test.go`: `TestRootWithNULIsRefused`; `api/k2_stat_linux_test.go`: `TestRefusedRootIsNeverLookedUpOnDisk` (alleen Linux, slaat over zonder atime); `mediafile/mediafile_test.go` (5 tests, waaronder `TestSwappingWhileOpening`); `mediafile/formats_test.go` (6 tests, waaronder `TestSupportedFormatsAreAccepted`, `TestReferenceListsAreRefused` en `TestContainersDoNotOpenAnotherFile`); `transcode/subtitles_test.go`: `TestBurnRefusesASubtitleThatIsAReferenceList`; `api/media_containment_test.go`: `TestNoRouteServesAFileOutsideTheLibrary`, `TestEmbeddedSubtitleIsNotReadFromOutsideTheLibrary`, `TestLocalArtworkPinDoesNotReadOutsideTheLibrary`, `TestLibraryRootLinkedOutsideTheMountServesNothing`, `TestLinkedLibraryRootMustStayInTheMount`; `scanner/containment_test.go` (6 tests); `metadata/sidecar_containment_test.go`: `TestShowSidecarWalksUpButNeverLeavesTheRoot` | Hardlinks zijn niet te herkennen; zie B1 |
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
| 22 | API-token te breed of te lang | gedekt | `api/api_tokens_test.go`: `TestAPITokenScopeCannotExceedTheRoleOfItsOwner`, `TestExpiredAPITokenIsRejected`, `TestRevokedAPITokenIsRejectedWithinTwoSeconds`, `TestAPITokenSecretIsStoredHashedOnly`, `TestAPITokenIsASessionThatCanAuthenticate` (90 dagen); `api/audit_test.go`: `TestAuditCoversEveryAdministrativeMutation`; **Nieuw:** `api/k2_matrix_test.go`: `TestEveryAdminMutationWritesExactlyOneAuditRow`; `api/backups_api_test.go`: `TestBackupIsMadeVerifiedAndListedForAnAdmin`, `TestRestoreNeedsTheExactConfirmationAndRunsInMaintenance`, `TestRestoreIsAuditedForAnAdminTheBackupDoesNotKnow` | Niets |
| 23 | MCP als aanvalsoppervlak | gedekt | `api/mcp_test.go`: `TestMCPDisabledAndMissingCredentials`; `api/mcp_security_test.go`: `TestMCPDiscoveryFollowsCurrentRoleAndTokenScope`, `TestMCPRateLimitSharesPrincipalAndLeavesRESTAvailable` | Niets |
| 24 | Transcoder | gedekt | `transcode/args_test.go`: `TestArgsRejectAnythingOutsideTheAllowedSet`, `TestInputPathAppearsOnlyAfterDashI`; `api/transcode_api_test.go`: `TestSessionRunsFFmpegWithTheFixedArguments`; `transcode/manager_test.go`: `TestSessionWithoutHeartbeatIsReaped` (grens in de test 2 s, de standaard van 60 s niet); `transcode/quota_test.go`: `TestQuotaRefusesANewSessionAndProtectsTheRunningOne`; `api/transcode_api_test.go`: `TestPlanAboveTheTranscodeQuotaIsStorageFull`; `config/config_test.go`: `TestTranscodeQuotaHasADefaultAndLimits` | Een lopende sessie kan na haar start over het quotum groeien; zie A2 |
| 25 | Websocket | n.v.t. nu | Geen; er is geen websocketroute | Drie tests zodra S21 een websocket krijgt |
| 26 | Back-upbestanden | gedekt | `backup/backup_test.go`: `TestBackupCarriesDumpAndConfigButNeverAReadableSecret` (0600); `api/backups_api_test.go`: `TestBackupIsMadeVerifiedAndListedForAnAdmin` (geen downloadroute, ook niet voor de owner) | Niets; K.2 volgt sinds vandaag DEC-162 (back-up en restore) |
| 27 | Providerantwoord beschadigt de catalogus | gedekt | `metadata/tmdb_test.go`: `TestHTMLAnswerIsRejected`; `metadata/tmdb_ssrf_test.go`: `TestGroottegrenzenVanProviderantwoorden`, `TestAfbeeldingsverwijzingVerlaatDeVasteHostNiet`; **Nieuw:** `metadata/provider_damage_test.go`: `TestDamagedProviderAnswerLeavesMediaItemsAlone` (zeven antwoorden tot in de database), `TestProviderPathAsImageReferenceIsNeverStored`, `TestMegabyteEpisodeNameIsClipped`, `TestLongProviderTextIsClippedEverywhere`, `TestLongAlternativesAndSidecarTextAreClipped`; `catalog/metadata_limits_test.go`: `TestClipCutsOnACharacterBoundary` | Niets |
| 28 | SSRF via provider of artwork | gedekt | `metadata/tmdb_ssrf_test.go`: `TestKandidaatMetArtworkURLNaarMetadataAdresWordtGenegeerdEnGelogd`, `TestProviderhostOpEenPriveAdresWordtNietGebeld`, `TestGeenOperatieVolgtEenRedirect`, `TestAfbeeldingsverwijzingVerlaatDeVasteHostNiet`; `metadata/tmdb_test.go`: `TestRedirectsAreNotFollowed` | Niets |
| 29 | Download als omweg | gedekt | `api/downloads_api_test.go`: `TestDownloadBelongsToItsOwnerAndNeedsTheDownloadRight` (ander is 404, recht opnieuw getoetst bij de bytes) | Niets |

## Wat de server doet

### B1. Mediabestanden blijven binnen hun bibliotheek (rij 10)

De server leest en levert alleen bestanden die binnen de geregistreerde bibliotheek liggen en die een ondersteund mediaformaat hebben.

- **Eén opening.** `internal/mediafile` is de enige plek die een bestand van de mediashare opent, via `os.OpenRoot` op de geregistreerde bibliotheekroot. Streams, downloads, artwork, vastgezet artwork, ondertitels, `.nfo`, handtekeningen, ffprobe en ffmpeg lopen erdoor. `catalog/store_delete.go` werkte al zo.
- **Geen gat tussen controleren en openen.** Er wordt niet eerst gecontroleerd en dan op naam geopend. ffmpeg en ffprobe krijgen de geopende descriptor (`/proc/self/fd/3`), nooit het pad.
- **Bestaande rijen** die naar buiten wijzen, worden bij het openen geweigerd met 409 `playback.version_unavailable`, ook bij `HEAD` en Range. Hetzelfde geldt voor een fifo, device of map. Antwoord en log noemen het doel van de koppeling niet.
- **De scanner** slaat zulke paden over, met een regel in het log en in de fouttelling van de scan. Een al bekende rij blijft staan met haar kijkstatus, zodat de beheerder het kan herstellen.
- **Koppelingen binnen de bibliotheek** blijven werken, relatief en absoluut. Een bibliotheekroot mag een koppeling zijn zolang hij binnen de mediamap van de beheerder blijft; een nieuwe root die eruit wijst krijgt 400 `storage.root_not_offered`. De mediamap zelf is de keuze van de beheerder.
- **Een onleesbare of lege mount** telt niet als verdwenen bestanden: er wordt dan niets als weg gemerkt.
- **Niet te dekken:** een hardlink is geen verwijzing maar een tweede naam voor hetzelfde bestand. Hij kan alleen binnen hetzelfde bestandssysteem bestaan.
- **Alleen bekende formaten.** Een bestand mag alleen gelezen worden als een van de containers uit de tabel hieronder. ffmpeg en ffprobe krijgen die grens mee bij elke analyse, omzetting, afbeelding, uitgepakte of losse ondertitel en volumemeting. Een lijst met verwijzingen (HLS, DASH, concat, SDP, VobSub, IMF) is dus geen media, hoe hij ook heet: de scan registreert hem als onleesbaar en niet als verdwenen. Een ondertitel wordt vóór het inbranden op dezelfde manier getoetst, omdat het filter van ffmpeg zelf geen grens kent.
- **Containers met een verwijzing.** Externe tracks in MOV en MP4 staan standaard uit in ffmpeg, en gekoppelde Matroska-segmenten worden genegeerd. Beide zijn gemeten.

De tests van deze grens draaien groen met ffmpeg 5.1.9 uit het productie-image en met 6.1.

| Extensie | Demuxer van ffmpeg |
| --- | --- |
| `.mkv`, `.webm` | `matroska` |
| `.mp4`, `.m4v`, `.mov` | `mov` |
| `.avi`, `.divx` | `avi`, plus `srt` en `ass` voor een ondertitelbestand in de avi |
| `.wmv` | `asf` |
| `.mpg`, `.mpeg` | `mpeg`, `mpegvideo`, `mpegts` |
| `.vob` | `mpeg` |
| `.ts`, `.m2ts` | `mpegts` |
| `.flv` | `flv` |
| `.ogv` | `ogg` |
| `.srt` | `srt` |
| `.ass`, `.ssa` | `ass` |
| `.vtt` | `webvtt` |
| `.jpg`, `.jpeg` | `jpeg_pipe`, `mjpeg` |
| `.png` | `png_pipe`, `apng` |
| `.webp` | `webp_pipe` |

Binnen video, ondertitel en afbeelding geldt de lijst van de hele soort, want een `.avi` die eigenlijk Matroska is komt voor. Een nieuwe extensie in `nameparse` zonder formaat maakt `TestEveryScannedExtensionHasAFormat` rood.

**Bekend punt.** De server moet de mediamap zelf mogen lezen, niet alleen doorlopen. Mist dat leesrecht, dan is een bibliotheek eronder niet af te spelen; er wordt niets als verdwenen gemerkt.

**Vóór de uitrol.** De grens is de bibliotheek en niet de mount: ook een koppeling van de ene bibliotheek naar de andere valt weg. Koppelingen naar mappen werden al nooit bezocht. Deze opdracht leest alleen. Geef eerst de gemounte mediamap op en daarna de map van elke bibliotheek, als gebruiker die alles mag lezen:

```sh
sh -c 'm=$(readlink -f "$1"); shift; for r; do b=$(readlink -f "$r")
case "$b/" in "$m"/*) w=binnen;; *) w=BUITEN;; esac; [ -L "$r" ] && echo "MAP $w $r -> $b"
find "$b" -name @eaDir -prune -o -type l -exec sh -c '\''b=$1; shift; for l; do [ -d "$l" ] && continue
t=$(readlink "$l"); [ -e "$l" ] || { echo "KAPOT $l -> $t"; continue; }
case "$(readlink -f "$l")" in "$b"/*) case "$t" in /*) echo "VOLLEDIG $l -> $t";; esac;;
*) echo "BUITEN $l -> $t";; esac; done'\'' sh "$b" {} +
done' sh /volume1/media /volume1/media/Films /volume1/media/Series
```

- `BUITEN`: een bestand dat na de uitrol wegvalt.
- `KAPOT`: een koppeling waarvan het doel er niet is. Die speelde al niet.
- `VOLLEDIG`: een koppeling met een volledig pad binnen de bibliotheek. Die werkt alleen als de container de map onder hetzelfde pad ziet, en dat was al zo.
- `MAP binnen`: een bibliotheekmap die zelf een koppeling is en binnen de mediamap blijft. Die blijft werken als het doel ook in de container bestaat.
- `MAP BUITEN`: zo'n map die de mediamap verlaat. Die bibliotheek valt weg.

Geen uitvoer betekent dat er niets verandert.

### B2. Back-uproutes schrijven een auditregel (rij 22)

`createBackup`, `verifyBackup` en `restoreBackup` schrijven elk één regel. Een onjuiste bevestiging bij terugzetten geeft `denied`. De regel van een geslaagde of mislukte restore komt na afloop, dus in de database die er dan staat. Kent die de beheerder niet, dan blijven de kolommen leeg en staan zijn id's in `detail`. Een back-up volgens schema is geen beheerhandeling en schrijft niets.

### B3. Tekst van buiten wordt begrensd (rij 27)

Elke weg waarlangs providertekst of een `.nfo` de database in gaat, loopt door één begrenzing in `catalog/metadata_limits.go`, met dezelfde grenzen als een handmatige waarde: titel 500 tekens, samenvatting 20.000, kijkwijzer 100, genre 100 (hooguit 50), persoon en personage 200 (hooguit 100). Kandidaten en alternatieven vallen eronder. De snede valt nooit in een teken. Rijen van vóór deze grens worden ingekort zodra ze opnieuw opgehaald worden.

## Besluiten

### A1. Rij 7: geen 415 op een ander `Content-Type`

De eis is geschrapt, want hij beschermt niets wat niet al beschermd is. Een formulier op een vreemde site kan geen `Authorization`-header meesturen, en zonder bearer geeft elke beheerroute 401. De twee cookies zijn `SameSite=Strict`, gelden op een smal pad en geven geen identiteit; in cookiemodus controleert de server ook `Origin`. Het contract noemt 415 alleen bij het afspeelplan.

### A2. Rij 24: quotum op de omzetmap

Vraag 39 van de [vragenlijst](../pleya-server-rebaseline/VRAGENLIJST.md) is gebouwd: standaard 20 GB, instelbaar met `PLEYA_SERVER_TRANSCODE_QUOTA_GB` (2 tot en met 10000). Aan het quotum maken alleen ondertitels plaats die al even niet gebruikt zijn; daarna krijgt een nieuwe omzetting 507 `storage.full`. Een lopende sessie wordt nooit gestopt, en direct play blijft werken.

- Het contract hoefde niet te wijzigen: protocol 17g zegt dat `storage.full` geldt op elk endpoint dat niet kan schrijven. De lijst van antwoorden bij het afspeelplan in `openapi.yaml` noemt 507 niet; dat gold al voor een echt volle schijf en vraagt bij een volgend venster een regel.
- Het quotum telt bij de start. Twee gelijktijdige starts kunnen allebei nog net passen, en een lopende film kan er daarna overheen groeien, dus de schijf moet ruimte houden voor het aantal sessies keer een hele film. Er is geen controle op de vrije ruimte.

## Tekst van K.2 aangepast

- Rij 3: 409 `auth.owner_immutable` in plaats van 404 en 400, volgens protocol en contract.
- Rij 7: de eis op `Content-Type` en de 415 zijn weg, zie A1.
- Rij 10: een root die als koppeling de mount verlaat wordt geweigerd, en hetzelfde geldt voor elk bestand daarbinnen.
- Rij 17: 30 achter elkaar per sessie in plaats van 20 per tokenhash, volgens DEC-189 (venster voor 429 op refresh).
- Rij 24: een lopende sessie is beschermd in plaats van "oudste sessie eerst weg", volgens vraag 39.
- Rij 26: geen downloadroute voor welke rol ook, volgens DEC-162 (back-up en restore).
- Rij 27: te lange tekst wordt ingekort opgeslagen; een antwoord dat niet te lezen of te koppelen is wijzigt niets.

## Bewijs

- Elke nieuwe test is een keer rood gezien door in een losse kopie de bescherming weg te halen.

| Rij | Weggehaald | Gevolg |
| --- | --- | --- |
| 3 | rolcontrole op promotie; de unieke index | 500 in plaats van 409; tweede eigenaar aangenomen |
| 5 | intrekken van sessies; daarna ook de nieuwe sleutel | streamsessie, API-token en lopende stream blijven werken; daarna ook het streamtoken |
| 7 | een cookie telt als bearer | de aanvraag komt voorbij de identiteitscontrole |
| 8 | `Secure` altijd; proxyheader zonder controle van het adres | cookie draagt `Secure` waar dat niet mag |
| 10 | NUL-controle; een blik op schijf vóór de tekstcontrole | 500 in plaats van 400; de link krijgt een nieuwe atime |
| 10 | opening via de root; grens van de mount; overslaan in de scanner; rij bewaren; versie bewaren na een leesfout; descriptor in plaats van pad; eerst controleren en dan openen; eis van een gewoon bestand; koppeling bij het aanmaken; een onleesbare root telt als leeg; begrenzing van formaten bij analyse, scan, afbeelding en inbranden; ingesloten ondertitel in avi; extensie zonder formaat; externe tracks aan | elk rood |
| 15 | wachtzin in `GET /backups`; nieuwe route zonder aanroep | beide gemeld |
| 16 | lege `confirm` toegestaan | bibliotheek weg met 204 |
| 18 | `{@html}` op titel en samenvatting; `unsafe-inline` in de CSP | e2e en vitest rood |
| 19 | rolgate en tweede controle uit | geen 404, en zes beheeraanvragen gezien |
| 21 | titelveld bij `deleteLibrary`; vrije tekst in het pad | beide gemeld |
| 22 | dubbele regel; regel weg; elk van de drie back-upregels; id's in `detail` | elk rood |
| 24 | quotum; foutcode; ondertitels laten wijken | geen weigering; 502 in plaats van 507; weigering terwijl er plaats te maken is |
| 27 | eerste zoektreffer wint; fout telt als leeg antwoord; padcontrole weg; geen grens; snede op bytes | alle vijf rood |

- Rij 5: de rotatietest wordt rood als het intrekken van sessies wegvalt. De nieuwe sleutel alleen is daarmee een tweede laag, geen vervanging: streamsessie en API-token hangen niet aan de sleutel.
- De e2e's draaiden op desktop en mobiel tegen een eigen wegwerpserver op `127.0.0.1` (releasebuild, echte Postgres 16, Chromium headless). De gepinde Playwright vraagt een andere Chromium-revisie dan hier staat; er is met de aanwezige revisie gedraaid.
- Alle Go-pakketten zijn gedraaid met ffmpeg 5.1.9 uit het productie-image, tegen een echte Postgres 16. Eén test in `internal/api` verwachtte de oude volgorde van de ffmpeg-argumenten; die verwachting is aangepast en daarna groen. De rest was meteen groen. `scripts/check_server_responses.py`: groen. De webtests zijn niet opnieuw gedraaid; de webclient is niet gewijzigd. `scripts/ci_checks.sh`: alles groen behalve native formattering, want `swift-format` bestaat hier niet.
