# Securitymatrix K.2: dekking per rij (S15.3)

Datum: 22 december 2026, bijgewerkt op 23 december 2026 na de onafhankelijke review. Branch `claude/server-mediabestanden`. Roadmap: C-05.
Bron van de rijen: [`K-security.md`](../pleya-server-rebaseline/K-security.md), hoofdstuk K.2 (29 rijen).

**27 rijen zijn gedekt, 2 kunnen nog niet** (12 en 25: de functie bestaat niet). De matrix is dus nog niet volledig groen. De punten B1, B2 en B3, het quotum van rij 24 en de tekst van rij 7 zijn in dezelfde branch verwerkt. De onafhankelijke adversariële review van 23 december (0 Critical, 4 Important, 9 Minor) is verwerkt, samen met de merge van `main` (metadata golf 2, afleveringsgegevens, het titellogo). De controle daarvan door een andere stoel (0 Critical, 3 Important, 6 Minor) is ook verwerkt, met het besluit van Michel over de omzetmap; wat daarbij veranderde staat in [Na de review](#na-de-review-van-23-december). De tweede verwerking is nagelezen en akkoord (0 Critical, 0 Important, 5 Minor); gemerged met #791 op 24 december 2026.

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
| 10 | Pad-traversal | gedekt | `api/handlers_admin_storage_test.go`: `TestRootOfferedRejectsTraversalAndForeignPaths`; `api/handlers_admin_libraries_test.go`: `TestRootRefusalsNameTheirCause`; **Nieuw:** `api/k2_matrix_test.go`: `TestRootWithNULIsRefused`; `api/k2_stat_linux_test.go`: `TestRefusedRootIsNeverLookedUpOnDisk` (alleen Linux; zonder atime slaat hij lokaal over en is hij in CI rood); `mediafile/mediafile_test.go` (7 tests, waaronder `TestSwappingWhileOpening`, `TestRootThatIsTheMountMayNotBeALink` en `TestRootOutsideEveryMountIsRefused`); `mediafile/formats_test.go` (6 tests, waaronder `TestSupportedFormatsAreAccepted`, `TestReferenceListsAreRefused`, `TestContainersDoNotOpenAnotherFile` en `TestEveryProgramStartIsKnownAndEveryMediaInputIsLimited`); `transcode/subtitles_test.go`: `TestBurnRefusesASubtitleThatIsAReferenceList`; `api/media_containment_test.go`: `TestNoRouteServesAFileOutsideTheLibrary`, `TestEmbeddedSubtitleIsNotReadFromOutsideTheLibrary`, `TestLocalArtworkPinDoesNotReadOutsideTheLibrary`, `TestLibraryRootLinkedOutsideTheMountServesNothing`, `TestLinkedLibraryRootMustStayInTheMount`, `TestProviderArtworkStaysInsideTheCache`, `TestDatabaseRowThatClimbsOutOfTheRootServesNothing`, `TestMultifileVersionIsNotFoundWithoutLibraryAccess`; `metadata/cache_names_test.go`: `TestCacheRowNeverRemovesAFileOutsideTheCache`; `cmd/pleya-server/mediabounds_test.go`: `TestEveryMediaReaderGetsTheMounts`; `scanner/containment_test.go` (6 tests); `metadata/sidecar_containment_test.go`: `TestShowSidecarWalksUpButNeverLeavesTheRoot` | Hardlinks zijn niet te herkennen; de meting van een root en de toets op verdwenen bestanden lopen niet via `mediafile`; zie B1 |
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
| 24 | Transcoder | gedekt | `transcode/args_test.go`: `TestArgsRejectAnythingOutsideTheAllowedSet`, `TestInputPathAppearsOnlyAfterDashI`; `api/transcode_api_test.go`: `TestSessionRunsFFmpegWithTheFixedArguments`; `transcode/manager_test.go`: `TestSessionWithoutHeartbeatIsReaped` (grens in de test 2 s, de standaard van 60 s niet); `transcode/quota_test.go`: `TestQuotaRefusesANewSessionAndOnlyOldSubtitlesMakeRoom`, `TestRunningSessionAboveTheQuotaKeepsServing`, `TestSessionStopsOnlyWhenTheDiskIsAlmostFull`, `TestTheSessionThatFillsTheDiskStopsFirst`, `TestWithoutGrowthTheYoungestSessionStopsFirst`, `TestFailedDiskMeasurementStopsNothingAndStartsNothing`, `TestTheJanitorGuardsTheDisk`, `TestDiskFloorFollowsTheSizeOfTheDisk`, `TestSessionLimitIsDecidedBeforeTheQuota`; `api/transcode_api_test.go`: `TestPlanAboveTheTranscodeQuotaIsStorageFull`, `TestPlanOnAnAlmostFullDiskIsStorageFull`; `cmd/pleya-server/mediabounds_test.go`: `TestTheTranscoderGetsTheDiskMeasurement`; `config/config_test.go`: `TestTranscodeQuotaHasADefaultAndLimits` | Het verbruik van de omzetmap is niet begrensd tot het quotum: een lopende sessie groeit erover; de schijf is wel bewaakt. 507 op het afspeelplan staat nog niet in `openapi.yaml`. Zie A2 |
| 25 | Websocket | n.v.t. nu | Geen; er is geen websocketroute | Drie tests zodra S21 een websocket krijgt |
| 26 | Back-upbestanden | gedekt | `backup/backup_test.go`: `TestBackupCarriesDumpAndConfigButNeverAReadableSecret` (0600); `api/backups_api_test.go`: `TestBackupIsMadeVerifiedAndListedForAnAdmin` (geen downloadroute, ook niet voor de owner) | Niets; K.2 volgt sinds vandaag DEC-162 (back-up en restore) |
| 27 | Providerantwoord beschadigt de catalogus | gedekt | `metadata/tmdb_test.go`: `TestHTMLAnswerIsRejected`; `metadata/tmdb_ssrf_test.go`: `TestGroottegrenzenVanProviderantwoorden`, `TestAfbeeldingsverwijzingVerlaatDeVasteHostNiet`; **Nieuw:** `metadata/provider_damage_test.go`: `TestDamagedProviderAnswerLeavesMediaItemsAlone` (zeven antwoorden tot in de database), `TestProviderPathAsImageReferenceIsNeverStored`, `TestMegabyteEpisodeNameIsClipped`, `TestLongProviderTextIsClippedEverywhere`, `TestLongAlternativesAndSidecarTextAreClipped`, `TestUnstorableTextInProviderFactsDoesNotBlockTheTitle`, `TestProviderFactsAreLimitedAtTheStore`; `catalog/metadata_limits_test.go`: `TestClipCutsOnACharacterBoundary`, `TestEveryFieldOfMetadataDetailsIsLimited` (loopt de velden zelf af, dus een nieuw veld zonder grens maakt hem rood), `TestProviderFactsKeepWhatIsValidAndDropTheRest` | Niets |
| 28 | SSRF via provider of artwork | gedekt | `metadata/tmdb_ssrf_test.go`: `TestKandidaatMetArtworkURLNaarMetadataAdresWordtGenegeerdEnGelogd`, `TestProviderhostOpEenPriveAdresWordtNietGebeld`, `TestGeenOperatieVolgtEenRedirect`, `TestAfbeeldingsverwijzingVerlaatDeVasteHostNiet`; `metadata/tmdb_test.go`: `TestRedirectsAreNotFollowed` | Niets |
| 29 | Download als omweg | gedekt | `api/downloads_api_test.go`: `TestDownloadBelongsToItsOwnerAndNeedsTheDownloadRight` (ander is 404, recht opnieuw getoetst bij de bytes) | Niets |

## Wat de server doet

### B1. Mediabestanden blijven binnen hun bibliotheek (rij 10)

De server leest en levert alleen bestanden die binnen de geregistreerde bibliotheek liggen en die een ondersteund mediaformaat hebben.

- **Eén opening voor inhoud.** `internal/mediafile` is de enige plek die de inhoud van een bestand van de mediashare leest of doorgeeft, via `os.OpenRoot` op de geregistreerde bibliotheekroot. Streams, downloads, artwork, vastgezet artwork, ondertitels, `.nfo`, handtekeningen, ffprobe en ffmpeg lopen erdoor. `catalog/store_delete.go` werkte al met `os.Root`. Twee plekken kijken nog op naam naar de share, zonder inhoud te lezen of te leveren en alleen voor beheer: de meting van een root (`mounts.Inspect`: bestaat hij, is hij leesbaar en schrijfbaar, welk bestandssysteem) en de toets of een bestand uit de prullenbak echt weg is (`catalog.FileGone`). Zie [open punten](#open-punten-na-de-review).
- **De mediamap is de buitengrens, en die faalt dicht.** Een bibliotheekroot moet onder een van de mediamappen uit `PLEYA_SERVER_MEDIA_DIRS` liggen (zonder die variabele: de roots uit `PLEYA_SERVER_LIBRARIES`). Een root die daar niet onder valt, wordt niet geopend: niet door de catalogus, niet door de scanner en niet voor een `.nfo`. De server meldt zo'n root bij het opstarten met een waarschuwing. Is de root zelf de mediamap, dan mag hij geen koppeling zijn. Alleen code zonder mediamappen (tests, en bestanden die de server zelf schreef) opent zonder die buitengrens; `cmd/pleya-server/mediabounds_test.go` bewaakt dat de drie lezers in productie de mediamappen meekrijgen.
- **De cachemap is ook een grens.** Een afbeelding van een provider, het titellogo inbegrepen, wordt binnen de cachemap geopend en alleen onder een kale bestandsnaam. Een rij die iets anders draagt, levert 404 en wordt bij de volgende ronde opnieuw opgehaald; de ronde ruimt onder zo'n naam ook niets op.
- **Geen gat tussen controleren en openen.** Er wordt niet eerst gecontroleerd en dan op naam geopend. ffmpeg en ffprobe krijgen de geopende descriptor (`/proc/self/fd/3`), nooit het pad.
- **Bestaande rijen** die naar buiten wijzen, worden bij het openen geweigerd met 409 `playback.version_unavailable`, ook bij `HEAD` en Range. Hetzelfde geldt voor een fifo, device of map. Antwoord en log noemen het doel van de koppeling niet.
- **De scanner** slaat zulke paden over, met een regel in het log en in de fouttelling van de scan. Een al bekende rij blijft staan met haar kijkstatus, zodat de beheerder het kan herstellen.
- **Koppelingen binnen de bibliotheek** blijven werken, relatief en absoluut. Een bibliotheekroot onder een mediamap mag een koppeling zijn zolang hij binnen die mediamap blijft; een nieuwe root die eruit wijst krijgt 400 `storage.root_not_offered`. Een mediamap boven de root is de keuze van de beheerder en mag een koppeling zijn. Een root die zelf de mediamap is, mag dat niet: noem dan het echte pad, of geef de map erboven op als mediamap.
- **Wie een bibliotheek niet mag zien**, krijgt ook voor een versie uit meer bestanden hetzelfde 404 als voor een versie die niet bestaat.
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

**Vóór de uitrol, mediamappen.** Controleer dat elke bibliotheekroot onder een pad uit `PLEYA_SERVER_MEDIA_DIRS` ligt (of, zonder die variabele, in `PLEYA_SERVER_LIBRARIES` staat) en dat een root die zelf mediamap is geen koppeling is. Ligt een root dieper dan het koppelpunt van de share, zet `PLEYA_SERVER_MEDIA_DIRS` dan op het koppelpunt zelf. Na de uitrol staat een root die daar niet aan voldoet in het log als waarschuwing "bibliotheekroot ligt niet binnen een mediamap", en speelt er niets uit die bibliotheek tot de instelling klopt. Er gaat daarbij niets verloren: de rijen en de kijkstatus blijven staan.

**Vóór de uitrol, koppelingen.** De grens is de bibliotheek en niet de mount: ook een koppeling van de ene bibliotheek naar de andere valt weg. Koppelingen naar mappen werden al nooit bezocht. Deze opdracht leest alleen. Geef eerst de gemounte mediamap op en daarna de map van elke bibliotheek, als gebruiker die alles mag lezen:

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

`createBackup`, `verifyBackup` en `restoreBackup` schrijven elk één regel. Een onjuiste bevestiging bij terugzetten geeft `denied`, net als een poging terwijl er al een back-up of restore loopt; een restore die bij het voorbereiden strandt geeft `failed`. De regel van een geslaagde of mislukte restore komt na afloop, dus in de database die er dan staat. Voor de restore begint, staat er al een logregel met de beheerder en zijn sessie: valt de server halverwege uit, dan is dat het spoor. Kent die de beheerder niet, dan blijven de kolommen leeg en staan zijn id's in `detail`. Een back-up volgens schema is geen beheerhandeling en schrijft niets.

### B3. Tekst van buiten wordt begrensd (rij 27)

Elke weg waarlangs providertekst of een `.nfo` de database in gaat, loopt door één begrenzing in `catalog/metadata_limits.go`, met dezelfde grenzen als een handmatige waarde: titel 500 tekens, samenvatting 20.000, kijkwijzer 100, genre 100 (hooguit 50), persoon en personage 200 (hooguit 100). Kandidaten en alternatieven vallen eronder. De snede valt nooit in een teken. Rijen van vóór deze grens worden ingekort zodra ze opnieuw opgehaald worden.

De gegevens van metadata golf 2 lopen door dezelfde begrenzing: tagline 500 tekens, originele titel 500, studio 200 (hooguit 50), landen alleen als code van twee hoofdletters (hooguit 50), het IMDb-nummer alleen in zijn vaste vorm, verwante nummers alleen positief (hooguit 50), en een cijfer alleen van 0 tot en met 10 met stemmen erbij. De verwijzingen naar het titellogo en het portret van een persoon gaan heel mee of helemaal niet, net als die naar poster en backdrop. Bij een aflevering blijven het providernummer en de uitzenddatum alleen staan als ze de vorm hebben. Een teken dat de database niet opslaat valt weg en houdt de publicatie van de titel niet tegen. `TestEveryFieldOfMetadataDetailsIsLimited` loopt de velden van de details zelf af; een veld dat er later bij komt en niet begrensd is, maakt hem rood.

## Besluiten

### A1. Rij 7: geen 415 op een ander `Content-Type`

De eis is geschrapt, want hij beschermt niets wat niet al beschermd is. Een formulier op een vreemde site kan geen `Authorization`-header meesturen, en zonder bearer geeft elke beheerroute 401. De twee cookies zijn `SameSite=Strict`, gelden op een smal pad en geven geen identiteit; in cookiemodus controleert de server ook `Origin`. Het contract noemt 415 alleen bij het afspeelplan.

### A2. Rij 24: de limiet van de omzetmap en de bewaking van de schijf

Vraag 39 van de [vragenlijst](../pleya-server-rebaseline/VRAGENLIJST.md) is gebouwd: standaard 20 GB, instelbaar met `PLEYA_SERVER_TRANSCODE_QUOTA_GB` (2 tot en met 10000).

**Besluit van Michel, 23 december 2026.** De review liet zien dat een limiet die alleen bij de start telt de schijf niet beschermt, en dat een limiet die ook lopende sessies stopt een grote film onkijkbaar maakt. Uit drie voorgelegde mogelijkheden koos Michel "alleen bij volle schijf": een film die speelt wordt niet gestopt door de limiet. Alleen als de schijf zelf bijna vol is, stopt de server het omzetten, zodat de server en de database blijven werken. Nieuwe sessies worden boven de limiet wel geweigerd. Dat sluit aan op zijn antwoord op vraag 39 (cachebeheer beschermt actieve sessies).

Wat de server doet:

- **De limiet geldt voor wat erbij komt.** Staat de map aan de limiet, dan maken alleen ondertitels plaats die al even niet gebruikt zijn; daarna krijgt een nieuwe omzetting 507 `storage.full`. Direct play blijft werken.
- **Een lopende sessie stopt niet om de limiet.** Ze kan de map over de limiet laten groeien; een remux wordt ongeveer zo groot als zijn bron. Zolang de map boven de limiet staat, begint er niets nieuws.
- **De schijf is bewaakt.** Elke seconde meet de server de vrije ruimte van het bestandssysteem onder de omzetmap. De ondergrens is 5% van die schijf, minstens 1 GiB en hooguit 5 GiB. Komt de vrije ruimte eronder, dan wijken eerst de oude ondertitels en stoppen daarna sessies, tot er weer genoeg vrij is.
- **Na een stop begint er niet meteen weer iets.** Een nieuwe omzetting begint pas als er twee keer de ondergrens vrij is; tot dan krijgt ze 507 `storage.full`. Anders begon dezelfde film opnieuw in de ruimte die zijn eigen opruimen net vrijmaakte.
- **Een meting die faalt stopt niets.** Een lopende sessie stopt alleen op een gemeten tekort. Zonder meting begint er wel niets nieuws (507), en het log meldt de storing één keer.

**De ondergrens en waarom.** Tussen de meting en het werkelijke stoppen schrijft de omzetter door: één ronde van een seconde, plus het afsluiten van ffmpeg (tot 5 s). De ondergrens moet dat dekken. 5 GiB dekt het tot ruim 800 MB per seconde. Op een kleine schijf zou een vaste 5 GiB het omzetten onmogelijk maken; daar is het 5% met 1 GiB als bodem. Het is geen instelling: wie meer marge wil, geeft de omzetmap een eigen schijf.

**Welke sessie stopt eerst.** De sessie die sinds de vorige meting het meest groeide, en bij gelijke groei de jongste. Dat is de sessie die de schijf op dat moment vult. Stoppen op grootte zou een lange film kunnen treffen die allang klaar is met omzetten, van een ander dan wie de schijf vol schrijft. Het gevolg dat blijft: schrijven twee sessies tegelijk even hard, dan stopt de jongste, ook als de oudste al meer ruimte innam; en vult iets anders de schijf (een back-up bijvoorbeeld), dan stoppen sessies die er niets aan kunnen doen, de jongste eerst. De groei wordt gemeten vanaf het moment dat de vrije ruimte onder twee keer de ondergrens komt; bij de allereerste meting telt alles wat een sessie al inneemt als groei.

**Wat dit wel en niet afdekt.**

- Wel: de schijf van de omzetmap loopt niet vol door het omzetten, ook niet als de limiet groter is ingesteld dan de schijf.
- Niet: het verbruik van de omzetmap is niet begrensd tot de limiet. Wat andere schrijvers op dezelfde schijf overhouden (de database, back-ups) is de ondergrens, niet "de schijf min 20 GB". Geef de omzetmap bij voorkeur een eigen schijf of volume.
- Niet: een film waarvan de omzetting niet op de schijf past, speelt niet uit via omzetten. De sessie stopt bij de ondergrens en een nieuwe begint pas als er weer ruimte is.
- Een lid met een lange omzetting kan de map boven de limiet houden; anderen kunnen dan zolang geen omzetting beginnen (direct play wel). De sessiegrens deed dat al.
- Op een bestandssysteem met eigen quota of een aparte ruimte voor metadata kan de gemelde vrije ruimte afwijken van wat er werkelijk nog past.
- De map voor uitgepakte ondertitels (hooguit 512 MiB) valt buiten de bewaking van de start; onder de ondergrens wijken de oude als eerste.

Een gestopte sessie staat in `transcode_sessions` als gestopt met de reden erbij, als ffmpeg nog liep; was het omzetten al klaar, dan stond ze al als klaar vastgelegd en blijft dat zo. Haar bestanden geven daarna 404, zoals bij elke sessie die er niet meer is. Of de app en de webclient daarna uit zichzelf een nieuw afspeelplan vragen, en hoe ze 507 daar tonen, is niet getoetst.

- Het contract hoefde niet te wijzigen: protocol 17g zegt dat `storage.full` geldt op elk endpoint dat niet kan schrijven. De lijst van antwoorden bij het afspeelplan in `openapi.yaml` noemt 507 niet; dat gold al voor een echt volle schijf en vraagt bij een volgend venster een regel.
- Twee gelijktijdige starts kunnen allebei nog net onder de limiet passen.
- Is de omzetter vol, dan is het antwoord "bezet" zonder dat de map eerst geteld wordt.
- Buiten Linux en macOS is de vrije ruimte niet te meten; daar begint dus geen omzetting. Zie [Platform](#platform).

## Tekst van K.2 aangepast

- Rij 3: 409 `auth.owner_immutable` in plaats van 404 en 400, volgens protocol en contract.
- Rij 7: de eis op `Content-Type` en de 415 zijn weg, zie A1.
- Rij 10: een root die als koppeling de mount verlaat wordt geweigerd, en hetzelfde geldt voor elk bestand daarbinnen.
- Rij 17: 30 achter elkaar per sessie in plaats van 20 per tokenhash, volgens DEC-189 (venster voor 429 op refresh).
- Rij 24: het quotum weigert nieuwe sessies en stopt geen lopende; een lopende sessie stopt alleen als de schijf van de omzetmap bijna vol is, in plaats van "oudste sessie eerst weg" (vraag 39 en het besluit van 23 december 2026). Zie A2.
- Rij 10, na de review: een root buiten elke mediamap wordt niet geopend, en een root die zelf de mediamap is mag geen koppeling zijn.
- Rij 26: geen downloadroute voor welke rol ook, volgens DEC-162 (back-up en restore).
- Rij 27: te lange tekst wordt ingekort opgeslagen; een antwoord dat niet te lezen of te koppelen is wijzigt niets.

## Platform

Ondersteund is Linux; de container is het product. De code bouwt ook voor macOS en Windows, maar de grenzen zijn daar niet gelijk:

- **macOS.** ffmpeg en ffprobe krijgen het geopende bestand als `/dev/fd/3`. Dat is dezelfde descriptor en deelt dus zijn leespositie met de server, waar Linux via `/proc/self/fd/3` een eigen leespositie geeft. De grens zelf is dezelfde: het programma krijgt het geopende bestand en nooit het pad. Bruikbaar voor ontwikkeling, niet gemeten als productieplatform.
- **Windows.** Niet ondersteund. De vergelijking van een root met de mediamappen rekent met `/`, dus wordt daar elke root geweigerd die niet zelf de mediamap is. Een descriptor doorgeven aan ffmpeg werkt er niet, dus analyse en omzetting mislukken. De server faalt daar dicht; er is geen weigering bij het opstarten.
- **Vrije schijfruimte (rij 24).** Gemeten met `statfs` op Linux en macOS. Elders bouwt de code, maar is er geen meting: daar begint geen omzetting.
- **Artworkcache.** Op Linux, macOS en de BSD's schrijft de cache via descriptors (`cache_io_unix.go`); elders staat de eenvoudigere variant op naam (`cache_io_other.go`). Dat gaat over de eigen cachemap van de server, niet over de mediashare.
- De meting "nul stat-aanroepen buiten de mounts" (rij 10) bestaat alleen op Linux en leunt op de atime. Zonder atime slaat de test lokaal over; in CI is dat een fout, zodat de rij daar niet stil onbewezen blijft.

## Na de review van 23 december

De onafhankelijke review gaf 0 Critical, 4 Important en 9 Minor. Verwerkt:

| Punt | Wat er nu geldt | Test |
| --- | --- | --- |
| Important 1 | De mediamap is de buitengrens en faalt dicht; een root die zelf mediamap is mag geen koppeling zijn; opstartwaarschuwing per geweigerde root; de bedrading in `main` is bewaakt | `TestRootThatIsTheMountMayNotBeALink`, `TestRootOutsideEveryMountIsRefused`, `TestEveryMediaReaderGetsTheMounts` |
| Important 2 | De cachemap is een grens en een cachenaam is een kale bestandsnaam, bij leveren en bij opruimen | `TestProviderArtworkStaysInsideTheCache`, `TestCacheRowNeverRemovesAFileOutsideTheCache`, `TestCacheFileNameAcceptsOnlyABareName` |
| Important 3 | Eerste ronde: het quotum gold ook tijdens het omzetten. Tweede ronde, na het besluit van Michel: het quotum stopt geen lopende sessie; de schijf van de omzetmap is bewaakt. Zie A2 | `TestRunningSessionAboveTheQuotaKeepsServing`, `TestSessionStopsOnlyWhenTheDiskIsAlmostFull`, `TestTheSessionThatFillsTheDiskStopsFirst`, `TestFailedDiskMeasurementStopsNothingAndStartsNothing`, `TestPlanOnAnAlmostFullDiskIsStorageFull` |
| Important 4 | De gegevens van golf 2, het logo, het portret en de afleveringsgegevens lopen door de begrenzing van B3 | `TestEveryFieldOfMetadataDetailsIsLimited`, `TestUnstorableTextInProviderFactsDoesNotBlockTheTitle`, `TestProviderFactsAreLimitedAtTheStore` |
| Minor 1 | Het bibliotheekrecht wordt getoetst vóór de melding dat een versie uit meer bestanden bestaat | `TestMultifileVersionIsNotFoundWithoutLibraryAccess` |
| Minor 2 | De zin over "één opening" zegt nu wat waar is; een root die de server niet opent wordt bij de periodieke meting ook niet meer gemeten; de rest staat bij de open punten | `TestEveryMediaReaderGetsTheMounts` (deel "meting") |
| Minor 3 | Platformverschillen beschreven, zie hierboven | geen |
| Minor 4 | De atime-test is in CI rood in plaats van overgeslagen | `TestRefusedRootIsNeverLookedUpOnDisk` |
| Minor 6 | Logregel met de beheerder vóór de restore; auditregel bij "bezet" en bij een gestrande voorbereiding | geen eigen test; de bestaande back-uptests zijn groen |
| Minor 7 | Eerst de sessiegrens, dan pas de map tellen | `TestSessionLimitIsDecidedBeforeTheQuota` |
| Minor 8 | De formaattest heet naar wat hij bewijst en kent elke programmastart; er is een API-test voor een bestandsrij die uit de root klimt; de bedrading en de veldenlijst zijn bewaakt | `TestEveryProgramStartIsKnownAndEveryMediaInputIsLimited`, `TestDatabaseRowThatClimbsOutOfTheRootServesNothing` |

De tweede controle (0 Critical, 3 Important, 6 Minor) ging vooral over Important 3. Verwerkt:

| Punt | Wat er nu geldt | Test |
| --- | --- | --- |
| De keuze van de sessie die stopt | De sessie die de schijf nu vult, niet de grootste; zie A2 | `TestTheSessionThatFillsTheDiskStopsFirst`, `TestWithoutGrowthTheYoungestSessionStopsFirst` |
| Een grote remux bij de standaardlimiet | De limiet stopt geen lopende sessie meer (besluit van Michel) | `TestRunningSessionAboveTheQuotaKeepsServing` |
| Een test die van schrijfsnelheid en de klok afhing | Vervangen: de tests sturen de meting zelf en draaien de ronden zelf | de tests van rij 24 |
| De opstartwaarschuwing | Twee meldingen, elk met het advies dat bij het geval hoort | `TestEveryMediaReaderGetsTheMounts` (twee delen "opstartmelding") |
| Documentzinnen | A2 herschreven; de aanspreekvorm in `.env.example` gelijkgetrokken | geen |

### Open punten na de review

- **De mappen boven een root die zelf mediamap is.** De server bewaakt alles onder een mediamap, niet de mappen erboven. Ligt een root dieper dan het koppelpunt van de share, dan hoort `PLEYA_SERVER_MEDIA_DIRS` op het koppelpunt zelf te staan; dan valt ook het pad naar de root onder de bewaking. Zo staat het in `.env.example` en bij de controle vóór de uitrol. De server dwingt dit niet af: hij kan niet weten waar een share begint, en een toets op elk deel van het pad zou gewone opstellingen weigeren waar een map boven de share een koppeling is.
- **De oorzaak onder rij 24** is niet weggenomen: de omzetter schrijft zo snel als de schijf toelaat en bewaart alle segmenten. Remmen tot rond afspeelsnelheid of segmenten achter de kijkpositie wissen is een eigen wijziging.
- **507 op het afspeelplan staat niet in `openapi.yaml`** (Minor 5). Het contract is bevroren; hoofdstuk 17g van het protocol dekt de code. Bij het eerstvolgende protocolvenster hoort er een regel bij `POST /playback/plan`, en een controle dat de app en de webclient 507 daar als "geen ruimte" tonen en na een gestopte sessie (404 op haar bestanden) opnieuw plannen. Dat is niet getoetst.
- **De meting van een root en de toets op verdwenen bestanden** (Minor 2) lopen nog niet via `mediafile`. Ze lezen geen inhoud en zijn alleen voor beheer. De periodieke meting slaat een root over die de server niet opent; de meting bij het aanmaken van een bibliotheek en in de lijst van opslagroots is nog niet omgebouwd. Dat volgt als eigen wijziging met een eigen test.
- **Scanregels voor koppelingen die een bibliotheek verlaten** (Minor 9): elke ronde telt elk zulk pad opnieuw als scanfout met een logregel, ook als het geen media is. Dat is ruis en geen lek; begrenzen (één keer per pad per start) is niet gedaan.
- **Een CHECK op `provider_artwork.file_name`** hoort in een nieuwe migratie bij een volgend venster; de code toetst de naam nu zelf.
- **Niet gemeten:** macOS en Windows in werking, echte mounts (SMB, NFS, FUSE) en het gedrag van `os.Root` daarop, en de NAS.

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
| 24 | na de review: de sessiegrens vóór het tellen | "vol" in plaats van "bezet" |
| 24 | na het besluit van 23 december: het quotum stopt toch een lopende sessie; er stopt niets onder de ondergrens; de start zonder toets op de schijf; de start zonder marge; een mislukte meting stopt een sessie of laat er een beginnen; de grootste of de jongste eerst in plaats van de sessie die groeit; de janitor roept de bewaking niet aan; `main` geeft de meting niet door | elk rood |
| 10 | na de tweede controle: de periodieke meting slaat een geweigerde root niet over; één opstartmelding voor beide gevallen | elk rood |
| 10 | na de review: weigering van een root buiten de mediamappen en van een root die zelf mediamap en koppeling is; de mediamappen bij catalogus, scanner en `.nfo` in `main`; de naamtoets op een cachebestand bij leveren en bij opruimen; het recht vóór de melding over meer bestanden | elk rood |
| 27 | na de review: de begrenzing van de gegevens van golf 2, het titellogo, het portret en de afleveringsgegevens | de veldentest noemt elk onbegrensd veld; een titel met een niet op te slaan teken blijft op mislukt staan |
| 27 | eerste zoektreffer wint; fout telt als leeg antwoord; padcontrole weg; geen grens; snede op bytes | alle vijf rood |

- Rij 5: de rotatietest wordt rood als het intrekken van sessies wegvalt. De nieuwe sleutel alleen is daarmee een tweede laag, geen vervanging: streamsessie en API-token hangen niet aan de sleutel.
- De e2e's draaiden op desktop en mobiel tegen een eigen wegwerpserver op `127.0.0.1` (releasebuild, echte Postgres 16, Chromium headless). De gepinde Playwright vraagt een andere Chromium-revisie dan hier staat; er is met de aanwezige revisie gedraaid.
- Alle Go-pakketten zijn gedraaid met ffmpeg 5.1.9 uit het productie-image, tegen een echte Postgres 16. Eén test in `internal/api` verwachtte de oude volgorde van de ffmpeg-argumenten; die verwachting is aangepast en daarna groen. De rest was meteen groen. `scripts/check_server_responses.py`: groen. De webtests zijn niet opnieuw gedraaid; de webclient is niet gewijzigd. `scripts/ci_checks.sh`: alles groen behalve native formattering, want `swift-format` bestaat hier niet.
