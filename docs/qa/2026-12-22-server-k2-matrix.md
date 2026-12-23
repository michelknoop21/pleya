# Securitymatrix K.2: dekking per rij (S15.3)

Datum: 22 december 2026, bijgewerkt op 23 december 2026 na de onafhankelijke review. Branch `claude/server-mediabestanden`. Roadmap: C-05.
Bron van de rijen: [`K-security.md`](../pleya-server-rebaseline/K-security.md), hoofdstuk K.2 (29 rijen).

**27 rijen zijn gedekt, 2 kunnen nog niet** (12 en 25: de functie bestaat niet). De matrix is dus nog niet volledig groen. De punten B1, B2 en B3, het quotum van rij 24 en de tekst van rij 7 zijn in dezelfde branch verwerkt. De onafhankelijke adversariële review van 23 december (0 Critical, 4 Important, 9 Minor) is verwerkt, samen met de merge van `main` (metadata golf 2, afleveringsgegevens, het titellogo); wat daarbij veranderde staat in [Na de review](#na-de-review-van-23-december). De controle van die verwerking door een andere stoel staat nog open.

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
| 24 | Transcoder | gedekt | `transcode/args_test.go`: `TestArgsRejectAnythingOutsideTheAllowedSet`, `TestInputPathAppearsOnlyAfterDashI`; `api/transcode_api_test.go`: `TestSessionRunsFFmpegWithTheFixedArguments`; `transcode/manager_test.go`: `TestSessionWithoutHeartbeatIsReaped` (grens in de test 2 s, de standaard van 60 s niet); `transcode/quota_test.go`: `TestQuotaRefusesANewSessionAndOnlyOldSubtitlesMakeRoom`, `TestQuotaStopsTheSessionThatOutgrowsIt`, `TestSessionLimitIsDecidedBeforeTheQuota`; `api/transcode_api_test.go`: `TestPlanAboveTheTranscodeQuotaIsStorageFull`; `config/config_test.go`: `TestTranscodeQuotaHasADefaultAndLimits` | De map kan tussen twee controles één ronde boven het quotum uitkomen; geen controle op de vrije schijfruimte; 507 op het afspeelplan staat nog niet in `openapi.yaml`; zie A2 |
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

**Vóór de uitrol, mediamappen.** Controleer dat elke bibliotheekroot onder een pad uit `PLEYA_SERVER_MEDIA_DIRS` ligt (of, zonder die variabele, in `PLEYA_SERVER_LIBRARIES` staat) en dat een root die zelf mediamap is geen koppeling is. Na de uitrol staat een root die daar niet aan voldoet in het log als waarschuwing "bibliotheekroot ligt niet binnen een mediamap", en speelt er niets uit die bibliotheek tot de instelling klopt. Er gaat daarbij niets verloren: de rijen en de kijkstatus blijven staan.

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

### A2. Rij 24: quotum op de omzetmap

Vraag 39 van de [vragenlijst](../pleya-server-rebaseline/VRAGENLIJST.md) is gebouwd: standaard 20 GB, instelbaar met `PLEYA_SERVER_TRANSCODE_QUOTA_GB` (2 tot en met 10000). Aan het quotum maken alleen ondertitels plaats die al even niet gebruikt zijn; daarna krijgt een nieuwe omzetting 507 `storage.full`. Een lopende sessie wijkt nooit voor een nieuwe, en direct play blijft werken.

Het quotum geldt sinds de review ook tijdens het omzetten. De omzetter schrijft zo snel als de schijf toelaat en een sessie bewaart al haar segmenten, dus zonder grens bepaalt één lange film hoe vol de schijf raakt. Elke seconde telt de server de map. Komt die boven het quotum, dan wijken eerst weer de oude ondertitels en stopt daarna de grootste sessie, tot de map past. De grootste en niet de oudste, zodat een kleine sessie niet stopt om de lange film van een ander. De gestopte sessie staat in `transcode_sessions` als gestopt met de reden erbij; haar bestanden geven daarna 404, zoals bij elke sessie die er niet meer is. Een nieuw afspeelplan begint een nieuwe sessie, met `start_position_ms` vanaf de positie van de kijker. Of de app en de webclient dat na een gestopte sessie uit zichzelf doen, is niet getoetst.

**Dit wijkt in één geval af van vraag 39** ("cachebeheer beschermt actieve sessies"): een actieve sessie die zelf de map over het quotum duwt, stopt. Dat is een keuze voor de schijf boven de sessie en vraagt een bevestiging van Michel. Het gevolg voor de beheerder: het quotum moet minstens zo groot zijn als het grootste bestand dat zonder onderbreking geremuxt moet kunnen worden, want een remux wordt ongeveer zo groot als zijn bron.

- Het contract hoefde niet te wijzigen: protocol 17g zegt dat `storage.full` geldt op elk endpoint dat niet kan schrijven. De lijst van antwoorden bij het afspeelplan in `openapi.yaml` noemt 507 niet; dat gold al voor een echt volle schijf en vraagt bij een volgend venster een regel.
- De grens is het quotum plus wat er in één ronde van een seconde bij komt. Twee gelijktijdige starts kunnen allebei nog net passen. Er is geen controle op de vrije ruimte van de schijf: het quotum moet zelf op de schijf passen.
- Is de omzetter vol, dan is het antwoord "bezet" zonder dat de map eerst geteld wordt.

## Tekst van K.2 aangepast

- Rij 3: 409 `auth.owner_immutable` in plaats van 404 en 400, volgens protocol en contract.
- Rij 7: de eis op `Content-Type` en de 415 zijn weg, zie A1.
- Rij 10: een root die als koppeling de mount verlaat wordt geweigerd, en hetzelfde geldt voor elk bestand daarbinnen.
- Rij 17: 30 achter elkaar per sessie in plaats van 20 per tokenhash, volgens DEC-189 (venster voor 429 op refresh).
- Rij 24: een lopende sessie wijkt niet voor een nieuwe (vraag 39), maar het quotum geldt ook tijdens het omzetten: boven het quotum stopt de grootste sessie, in plaats van "oudste sessie eerst weg". Zie A2.
- Rij 10, na de review: een root buiten elke mediamap wordt niet geopend, en een root die zelf de mediamap is mag geen koppeling zijn.
- Rij 26: geen downloadroute voor welke rol ook, volgens DEC-162 (back-up en restore).
- Rij 27: te lange tekst wordt ingekort opgeslagen; een antwoord dat niet te lezen of te koppelen is wijzigt niets.

## Platform

Ondersteund is Linux; de container is het product. De code bouwt ook voor macOS en Windows, maar de grenzen zijn daar niet gelijk:

- **macOS.** ffmpeg en ffprobe krijgen het geopende bestand als `/dev/fd/3`. Dat is dezelfde descriptor en deelt dus zijn leespositie met de server, waar Linux via `/proc/self/fd/3` een eigen leespositie geeft. De grens zelf is dezelfde: het programma krijgt het geopende bestand en nooit het pad. Bruikbaar voor ontwikkeling, niet gemeten als productieplatform.
- **Windows.** Niet ondersteund. De vergelijking van een root met de mediamappen rekent met `/`, dus wordt daar elke root geweigerd die niet zelf de mediamap is. Een descriptor doorgeven aan ffmpeg werkt er niet, dus analyse en omzetting mislukken. De server faalt daar dicht; er is geen weigering bij het opstarten.
- **Artworkcache.** Op Linux, macOS en de BSD's schrijft de cache via descriptors (`cache_io_unix.go`); elders staat de eenvoudigere variant op naam (`cache_io_other.go`). Dat gaat over de eigen cachemap van de server, niet over de mediashare.
- De meting "nul stat-aanroepen buiten de mounts" (rij 10) bestaat alleen op Linux en leunt op de atime. Zonder atime slaat de test lokaal over; in CI is dat een fout, zodat de rij daar niet stil onbewezen blijft.

## Na de review van 23 december

De onafhankelijke review gaf 0 Critical, 4 Important en 9 Minor. Verwerkt:

| Punt | Wat er nu geldt | Test |
| --- | --- | --- |
| Important 1 | De mediamap is de buitengrens en faalt dicht; een root die zelf mediamap is mag geen koppeling zijn; opstartwaarschuwing per geweigerde root; de bedrading in `main` is bewaakt | `TestRootThatIsTheMountMayNotBeALink`, `TestRootOutsideEveryMountIsRefused`, `TestEveryMediaReaderGetsTheMounts` |
| Important 2 | De cachemap is een grens en een cachenaam is een kale bestandsnaam, bij leveren en bij opruimen | `TestProviderArtworkStaysInsideTheCache`, `TestCacheRowNeverRemovesAFileOutsideTheCache`, `TestCacheFileNameAcceptsOnlyABareName` |
| Important 3 | Het quotum geldt ook tijdens het omzetten | `TestQuotaStopsTheSessionThatOutgrowsIt` |
| Important 4 | De gegevens van golf 2, het logo, het portret en de afleveringsgegevens lopen door de begrenzing van B3 | `TestEveryFieldOfMetadataDetailsIsLimited`, `TestUnstorableTextInProviderFactsDoesNotBlockTheTitle`, `TestProviderFactsAreLimitedAtTheStore` |
| Minor 1 | Het bibliotheekrecht wordt getoetst vóór de melding dat een versie uit meer bestanden bestaat | `TestMultifileVersionIsNotFoundWithoutLibraryAccess` |
| Minor 2 | De zin over "één opening" zegt nu wat waar is; zie open punten | geen |
| Minor 3 | Platformverschillen beschreven, zie hierboven | geen |
| Minor 4 | De atime-test is in CI rood in plaats van overgeslagen | `TestRefusedRootIsNeverLookedUpOnDisk` |
| Minor 6 | Logregel met de beheerder vóór de restore; auditregel bij "bezet" en bij een gestrande voorbereiding | geen eigen test; de bestaande back-uptests zijn groen |
| Minor 7 | Eerst de sessiegrens, dan pas de map tellen | `TestSessionLimitIsDecidedBeforeTheQuota` |
| Minor 8 | De formaattest heet naar wat hij bewijst en kent elke programmastart; er is een API-test voor een bestandsrij die uit de root klimt; de bedrading en de veldenlijst zijn bewaakt | `TestEveryProgramStartIsKnownAndEveryMediaInputIsLimited`, `TestDatabaseRowThatClimbsOutOfTheRootServesNothing` |

### Open punten na de review

- **Vraag 39 en het quotum tijdens het omzetten** (Important 3): bevestiging van Michel, zie A2.
- **507 op het afspeelplan staat niet in `openapi.yaml`** (Minor 5). Het contract is bevroren; hoofdstuk 17g van het protocol dekt de code. Bij het eerstvolgende protocolvenster hoort er een regel bij `POST /playback/plan`, en een controle dat de app en de webclient 507 daar als "geen ruimte" tonen. Dat is niet getoetst.
- **De meting van een root en de toets op verdwenen bestanden** (Minor 2) lopen op naam en niet via `mediafile`. Ze lezen geen inhoud en zijn alleen voor beheer; de meting maakt in een schrijfbare root een leeg proefbestand en wist het meteen. Ze volgen daarbij koppelingen. Ombouwen naar `os.Root` is een eigen wijziging met een eigen test en is niet gedaan.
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
| 24 | na de review: de controle tijdens het omzetten; de sessiegrens vóór het tellen | de map groeit in 8 s tot bijna vier keer het quotum; "vol" in plaats van "bezet" |
| 10 | na de review: weigering van een root buiten de mediamappen en van een root die zelf mediamap en koppeling is; de mediamappen bij catalogus, scanner en `.nfo` in `main`; de naamtoets op een cachebestand bij leveren en bij opruimen; het recht vóór de melding over meer bestanden | elk rood |
| 27 | na de review: de begrenzing van de gegevens van golf 2, het titellogo, het portret en de afleveringsgegevens | de veldentest noemt elk onbegrensd veld; een titel met een niet op te slaan teken blijft op mislukt staan |
| 27 | eerste zoektreffer wint; fout telt als leeg antwoord; padcontrole weg; geen grens; snede op bytes | alle vijf rood |

- Rij 5: de rotatietest wordt rood als het intrekken van sessies wegvalt. De nieuwe sleutel alleen is daarmee een tweede laag, geen vervanging: streamsessie en API-token hangen niet aan de sleutel.
- De e2e's draaiden op desktop en mobiel tegen een eigen wegwerpserver op `127.0.0.1` (releasebuild, echte Postgres 16, Chromium headless). De gepinde Playwright vraagt een andere Chromium-revisie dan hier staat; er is met de aanwezige revisie gedraaid.
- Alle Go-pakketten zijn gedraaid met ffmpeg 5.1.9 uit het productie-image, tegen een echte Postgres 16. Eén test in `internal/api` verwachtte de oude volgorde van de ffmpeg-argumenten; die verwachting is aangepast en daarna groen. De rest was meteen groen. `scripts/check_server_responses.py`: groen. De webtests zijn niet opnieuw gedraaid; de webclient is niet gewijzigd. `scripts/ci_checks.sh`: alles groen behalve native formattering, want `swift-format` bestaat hier niet.
