# Decisions (ADR-lite)

Append-only. Nummers zijn opeenvolgend; oude beslissingen worden niet verwijderd maar op `superseded`/`deprecated` gezet.

> **Hernummering 21 augustus 2026.** Het app-spoor en het Pleya Server-spoor
> nummerden na DEC-029 onafhankelijk door en botsten bij de integratie op
> DEC-030 tot en met DEC-039 en op DEC-049. Het serverspoor hield zijn nummers
> (22 besluiten, 76 verwijzingen); het app-spoor is opgeschoven. Verwijzingen in
> commits en sessielogboeken van vóór die datum lees je met deze tabel:
>
> | oud (app) | nieuw | oud (app) | nieuw |
> | --- | --- | --- | --- |
> | DEC-030 | DEC-052 | DEC-036 | DEC-058 |
> | DEC-031 | DEC-053 | DEC-037 | DEC-059 |
> | DEC-032 | DEC-054 | DEC-038 | DEC-060 |
> | DEC-033 | DEC-055 | DEC-039 | DEC-061 |
> | DEC-034 | DEC-056 | DEC-049 | DEC-062 |
> | DEC-035 | DEC-057 | | |
>
> Historische sessielogboeken zijn bewust niet herschreven: die zijn
> tijdgebonden bewijs van wat er toen stond.

<a id="dec-001"></a>

## DEC-001: Rebrand PlexFlixNetwork → Pleya

**Date:** 2026-07-03
**Status:** accepted
**Context:** "PlexFlixNetwork" combineert twee levende merken (Plex + Netflix) en het accent was exact Netflix-rood `#E50914` op Netflix-donkere surfaces — een reëel takedown-risico bij App Store-review en bij beide merkhouders.
**Decision:** Volledig rebranden naar **Pleya** (knipoog naar Plex/Plezy zonder "plex" letterlijk). Naam vervangen in display-naam, client-ID's naar servers, alle 15 i18n-locales, pubspec, README, wordmark en intro-splash. Bundle-ID `nl.michelknoop.plexflixnetwork` → `nl.michelknoop.pleya`, Android appId `com.edde746.plezy` → `nl.michelknoop.pleya`.
**Consequences:** Bundle-ID-wissel verweest de bestaande TestFlight-app (app-ID 6786811460): nieuw App Store Connect-record, App Group `group.nl.michelknoop.pleya` en provisioning nodig vóór de volgende upload. Interne Dart-package-naam `plezy`, method-channels `com.plezy/*` en PIN-salt `plezy-app-profile-pin-v1` blijven ongewijzigd (intern, geen merkrisico; salt wijzigen zou alle profiel-PINs invalideren).

<a id="dec-002"></a>

## DEC-002: Merkkleuren uit het echte Pleya-logo

**Date:** 2026-07-03
**Status:** accepted
**Context:** Eerste rebrand koos een losse coral `#FF6B5E`; die paste niet bij het aangeleverde Pleya-logo.
**Decision:** Kleuren samplen uit het logo: rood **`#F42B1F`** (`kAccent`), amber **`#F68F16`** (`kAccentAlt`) en een rood→amber `kBrandGradient` (in `lib/theme/mono_theme.dart`). De P-mark en volledige wordmark worden als transparant-gekeyde crops uit de logo-PNG gebruikt (`assets/branding/pleya_logo.png`, `pleya_wordmark.png`) en als icoon-laag (`ios|macos/pleya.icon/Assets/pleya-cropped.png`). "XX% match"-badge van Netflix-signatuurgroen `#46D369` naar amber.
**Consequences:** BuildMind-brandbook-kleuren (paars/blauw) zijn developer-branding en worden bewust NIET in de app-UI gebruikt. Copyright staat in NOTICE op Michel Knoop tot BuildMind een rechtspersoon is.

## DEC-003: GPL-compliance en secrets ontgiften

**Date:** 2026-07-03
**Status:** accepted
**Context:** Pleya is een fork van GPL-3.0 "Plezy" (edde746); Michel is niet de enige rechthebbende. De app miste attributie/source-offer (GPL-schending) en shipte edde746's Trakt/Simkl/MAL-credentials, Sentry-DSN, auto-update-appcast en donatie-URL.
**Decision:** About-scherm (`lib/screens/settings/about_screen.dart`) kreeg attributie + source-link + upstream-link + privacy-link + "Developed by BuildMind"; `NOTICE`-bestand toegevoegd. Alle third-party-secrets naar `String.fromEnvironment` met lege default (feature verbergt zich netjes als niet geconfigureerd): `TRAKT_CLIENT_ID/SECRET`, `SIMKL_CLIENT_ID`, `MAL_CLIENT_ID`, `SENTRY_DSN`, `UPDATE_GITHUB_REPO/FEED_URL`, `DONATION_URL`, `PLEYA_ICE_BASE`.
**Consequences:** Voor release: repo publiek maken, `SOURCE_REPO_URL` + `PRIVACY_POLICY_URL` zetten, eigen API-apps registreren. Trackers zijn verborgen tot hun key via `--dart-define` meekomt.

<a id="dec-004"></a>

## DEC-004: On-device aanbevelingssysteem (privacy-lokaal)

**Date:** 2026-07-03
**Status:** accepted
**Context:** De discover-feed had geen personalisatie — server-hubs in bibliotheekvolgorde. Alle signalen (genres, cast, rating) werden al geparsed in `MediaItem` maar nergens gebruikt.
**Decision:** Een lokale taste-engine in `lib/services/recommendations/`. Drift v17 tabellen `MediaInteractions` (append-only event-log, gedenormaliseerde features) + `AffinitySnapshots` (gecachte vector per profiel). `InteractionRecorder` abonneert op `WatchStateNotifier`; `AffinityEngine` bouwt een genormaliseerde vector met 90-dagen-decay; `recommendationScore` (puur, in `taste_profile.dart`) weegt genre/actor/director/decade/studio/mood + quality + novelty − already-seen. `RecommendationService` bouwt rijen (Top Picks / Because-you-like / Hidden Gems), gewired als optionele dependency in `DiscoverProvider`. Alles draait buiten de door tests gepinde fetch-paden zodat het call-count-contract in `discover_provider_test.dart` groen blijft.
**Consequences:** Geen ML-framework, geen externe calls: leren blijft on-device per profiel. Settings-toggle `personalizedRecommendations` (default aan); data wordt gewist bij profiel-delete (`deleteRecommendationDataForProfile`). Retentie 365 dagen / 5000 rijen. Snapshot-verversing checkt zowel row-count als `latestInteractionAt` (anders veroudert de vector bij de retentiecap).

<a id="dec-005"></a>

## DEC-005: Trakt inbound en ambient trailer-previews uitstellen

**Date:** 2026-07-03
**Status:** accepted; het inlezen van Trakt-historie en -watchlist is vervangen door het Trakt-besluit DEC-175 (hieronder, "DEC-005 voor Trakt teruggedraaid"). Trakt-aanbevelingen en -trending en de ambient trailer-previews blijven uitgesteld
**Context:** Het oorspronkelijke plan was A+B+Trakt-inbound plus trailer-autoplay op de billboard.
**Decision:** Trakt read-endpoints (`recommendations/trending/popular`) zijn toegevoegd, maar de mapping-naar-bibliotheek en de rijen zijn uitgesteld: Trakt is dormant zonder Michels keys en de fuzzy matching heeft live data nodig om te tunen. Ambient trailer-previews (singleton mpv-player) zijn uitgesteld omdat de mpv-lifecycle + TV-perf + audio-focus op device getest moeten worden en niet veilig ongetest vlak vóór een review te shippen zijn.
**Consequences:** Beide zijn post-build follow-ups. De read-endpoints staan klaar zodra keys geconfigureerd zijn.

<a id="dec-006"></a>

## DEC-006: Pleya Share-transports als byte-pipes naar de bestaande HTTP-stack

**Date:** 2026-07-22
**Status:** accepted
**Context:** Relay- en Wi-Fi Aware-verbindingen kunnen mpv/downloads geen gewone URL geven, en het share-protocol (pairing-crypto, Range/206, watch-state) opnieuw implementeren per transport zou dubbel werk en dubbele bugs betekenen.
**Decision:** Elk nieuw transport bridged naar loopback-HTTP: de host vertaalt frames/streams naar `127.0.0.1:<hostPort>` (`pleya_share_relay_listener.dart`, `pleya_share_aware.dart`), de guest draait een loopback-proxy (`pleya_share_relay_proxy.dart`, `PleyaShareAwareProxy`). Relay-frames zijn AES-256-GCM-sealed (key uit pairSecret of code+salt); Aware is een pure byte-pipe (link-encryptie + HTTP-auth volstaan).
**Consequences:** Protocol/auth/multi-client werken ongewijzigd op elk transport; nieuwe transports zijn ~200 regels bridge-code; in-process testbaar met stubs/fake streams. ice.pleya.app moet rooms >2 peers, ~90KB frames en object-payloads ondersteunen (nog te valideren).

## DEC-007: Wi-Fi Aware als additioneel transport, nooit vervanging

**Date:** 2026-07-22
**Status:** accepted
**Context:** Michel wil routerloos device-naar-device zonder internet; Apple ondersteunt Wi-Fi Aware sinds iOS 26 (EU-verplichting), Android sinds 8.0, maar oudere devices en simulators kunnen het niet.
**Decision:** Aware toegevoegd als extra kandidaat tussen LAN en relay (`PleyaShareChannel.awareProxyProvider`); `isSupported == false` slaat de stap stil over. Alle bestaande paden (Wi-Fi, hotspot, kabel, USB-tethering, relay) blijven byte-voor-byte intact.
**Consequences:** Geen regressierisico op bestaande verbindingen; iOS vereist eenmalige systeem-pairing (DeviceDiscoveryUI) en `WiFiAwareServices` in Info.plist; device-QA verplicht want simulators ondersteunen Aware niet.

## DEC-008: Ondertitelsporen positioneel koppelen aan serverstreams, met bewijsplicht

**Date:** 2026-07-28
**Status:** accepted
**Context:** Bij direct play krijgt de UI alleen de containertags van mpv, dus een ondertitelspoor zonder taaltag viel terug op "Track 1" terwijl de server (Plex/Jellyfin) de taal wél kent. mpv-track-id's zijn niet gelijk aan server-stream-id's, dus koppelen op id kan niet.
**Decision:** `matchServerSubtitle()` in `lib/utils/player_subtitle_labeling.dart` koppelt op **positie** onder de niet-externe sporen aan beide kanten, en weigert te koppelen zodra het bewijs ontbreekt: geen serverdata, afwijkende aantallen, of één paar waar beide kanten een taal noemen die niet overeenkomt (`_alignmentContradicts`). Een verkeerde taal leest slechter dan geen taal, dus bij twijfel wordt niets samengevoegd; containertags winnen altijd van serverdata.
**Consequences:** De helper faalt per definitie stil, wat een verkeerd label voorkomt maar diagnose onmogelijk maakte toen hij op tvOS niet aansloeg. Daarom is `diagnoseSubtitleAlignment()` toegevoegd die de uitvalsreden benoemt, plus `logSubtitleLabelingDiagnostics()` die hem op **infoniveau** logt (debugniveau wordt in release gefilterd; Instellingen > Logs is de enige praktische inspectie op een TV). Let op de asymmetrie die dit kan triggeren: Plex vult `external` nooit, dus `isExternal` valt daar terug op "heeft een `key`" (`lib/media/media_source_info.dart`), waardoor de aantallen aan beide kanten uiteen kunnen lopen.

<a id="dec-009"></a>

## DEC-009: Dictatie op Apple TV loopt via het systeem-toetsenbord, met één gedeelde client

**Date:** 2026-08-05
**Status:** accepted
**Context:** Michel wil op de Apple TV de zoekopdracht kunnen inspreken met de mic-knop van de Siri Remote. Die knop is systeem-gereserveerd: tvOS geeft apps geen microfoontoegang (geen `SFSpeechRecognizer`, geen `AVAudioSession`-opname), dus een eigen spraakherkenner is uitgesloten. De enige route is het **systeem-toetsenbord**, dat dictatie en iPhone-continuity gratis levert zodra een native tekstveld first responder is — precies wat `tvos/Runner/NativeTextEntryPlugin.swift` al deed. Tegelijk kwam er nooit gedicteerde tekst binnen bij voice search, terwijl dezelfde plugin bij gewone tekstvelden wél werkte.
**Decision:** Het zoekveld op Apple TV is een `FocusableButton` geworden (`lib/screens/search_screen.dart:_buildTvSearchHeader`) die op select de native alert opent, voorgevuld met de huidige query; de mic-knop opent dezelfde alert, want op tvOS ís die alert de dictatie-surface. De inline `TvVirtualKeyboardPanel` blijft alleen als fallback (`_nativeEntryUnavailable`). De client is uit `focusable_text_field.dart` gelicht naar één singleton `AppleTvNativeTextEntry` (`lib/services/apple_tv_native_text_entry.dart`): Flutter routeert inkomende platform-calls op **channel-naam**, dus met een instantie per aanroeper won de laatst geconstrueerde handler en landden `textChanged`-events op een afgeronde sessie met genulde callback. De singleton geeft ze aan de actieve sessie door.
**Consequences:** Op Apple TV opent het toetsenbord alleen op expliciete select — nooit op focus, want die auto-open veroorzaakte eerder een reopen-loop (zie `_syncTvKeyboardAutoOpen`). Partials streamen naar de controller zodat de bestaande debounce meezoekt en resultaten er al staan zodra de alert sluit; de alert is fullscreen, dus tijdens het dicteren zie je ze niet. `BUSY` is een stille no-op — fallbacken zou een Flutter-toetsenbord achter de zichtbare alert stapelen. Geen Info.plist- of entitlement-wijzigingen nodig: de app raakt de microfoon nooit aan. Android TV houdt zijn eigen `RecognizerIntent`-route. Dictatie en continuity zijn **niet simuleerbaar** — device-QA blijft verplicht.

<a id="dec-010"></a>

## DEC-010: Xcode-systeemcomponenten bijwerken, niet verwijderen

**Date:** 2026-08-05
**Status:** accepted
**Context:** Na de Xcode-update naar 26.6 (4 aug) faalde élke build, ook via fastlane, op `DVTPlugInLoading: Failed to load code for plug-in com.apple.dt.IDESimulatorFoundation — Symbol not found ... Expected in /Library/Developer/PrivateFrameworks/DVTDownloads.framework`. Xcode.app was 26.6, maar de systeemcomponenten in `/Library/Developer/PrivateFrameworks/` stonden nog op 26.3 (receipt van 27 feb): Xcode installeert die pas bij de **eerste handmatige start** na een update, en dat was nooit gebeurd.
**Decision:** De componenten worden bijgewerkt door Xcode één keer handmatig te starten (of `sudo installer -pkg /Applications/Xcode.app/Contents/Resources/Packages/XcodeSystemResources.pkg -target /`). `xcodebuild -runFirstLaunch` werkt hier niet: het ziet een bestaande receipt en slaat de update over.
**Consequences:** Het framework mag **niet** verwijderd worden als "stale leftover" — Xcode.app levert geen eigen kopie mee, dus weggooien maakt Xcode onbruikbaar. Alle vijf mappen (CoreDevice, CoreDeviceUtilities, CoreSimulator, DVTDownloads, ROCKit) komen uit dat ene pakket en worden in één keer gelijkgetrokken. Diagnose in twee commando's: `pkgutil --pkg-info com.apple.pkg.XcodeSystemResources` naast `xcodebuild -version` — die versies horen overeen te komen. Verwacht dit opnieuw bij elke Xcode-update; zie ook [TESTFLIGHT.md](TESTFLIGHT.md).

<a id="dec-011"></a>

## DEC-011: Native tekstinvoer op tvOS eist een expliciete responder-overdracht

**Date:** 2026-08-06
**Status:** accepted
**Supersedes:** het `UIAlertController`-deel van [DEC-009](#dec-009)
**Context:** De alert uit DEC-009 bleek op een echt toestel volledig dood: pijltjes deden niets en zelfs Menu sloot hem niet. Oorzaak is een responder-conflict dat er al vanaf de eerste native-tekstinvoer in zat. `PleyaFlutterViewController` neemt first responder in `viewDidAppear` en geeft die alleen terug in `viewWillDisappear` — en een `.alert`-presentatie haalt de presenter niet uit de hiërarchie, dus dat vuurt nooit. Alle presses landen daardoor bij de Flutter-controller, die ze aan `super` geeft: `FlutterViewController` zet ze om in `flutter/keydata` en valt pas op de responder-chain terug als Dart de toets als *onafgehandeld* terugmeldt. Pleya's focus-tree handelt élke pijl en select af, dus dat gebeurt nooit. De `MenuDismissAlertController`-override zat op de alert, precies waar presses niet langskomen.
**Decision:** Eén sessie-vlag (`NativeInputSession` in `tvos/Runner/NativeTextEntryViewController.swift`) is de bron van waarheid. Zolang die actief is geeft `canBecomeFirstResponder` `false`, staat de Flutter-controller first responder af, en gaan presses naar `next?.pressesXxx(...)` in plaats van naar `super` — niet naar `return`, want dan ziet de focus-engine ze evenmin. `pressesChanged` is toegevoegd (ontbrak, terwijl de engine hem wél overschrijft). Het Menu-vangnet verhuisde naar `PleyaFlutterViewController`, het enige object dat gegarandeerd in het press-pad zit. De alert zelf is vervangen door `NativeTextEntryViewController`: één `UITextField` die in `viewDidAppear` first responder wordt, zodat tvOS meteen zijn systeem-toetsenbord toont — geen tussenscherm meer vóór de dictatie-surface. Aan Dart-kant gaat elke synthetische-key-route (`lib/utils/key_event_simulator.dart`, `GamepadService`, `AppleTvRemoteTouchService`) op slot via `lib/utils/native_input_session.dart`.
**Consequences:** Presentatie is `.overFullScreen` en **nooit** `.fullScreen`: dat laatste haalt de Flutter-view uit de hiërarchie, wat de render-surface sloopt en `AppLifecycleState.paused` naar Dart stuurt — media-controls, wakelock en server-health-checks reageren daar allemaal op. `preferredFocusEnvironments` wordt bewust **niet** op de Flutter-controller overschreven: de fork-engine doet dat zelf al en UIKit raadpleegt de presenter toch niet zolang een modal open staat. `textFieldDidEndEditing` beëindigt de sessie, anders blijf je na het sluiten van het toetsenbord achter met een lege overlay die je nóg eens moet wegklikken. Een watchdog van 4 s zonder `textFieldDidBeginEditing` geeft `KEYBOARD_DEAD`/`KEYBOARD_UNAVAILABLE` terug en zet een latch waardoor élke aanroeper terugvalt op het inline D-pad-toetsenbord. Alleen `KEYBOARD_DEAD` (presses kwamen binnen, niets reageerde — structureel) overleeft een herstart via `SettingsService.nativeTextEntryUnavailable`; `KEYBOARD_UNAVAILABLE` blijft in-memory, want "toetsenbord kwam niet op" kan net zo goed een backgrounded app of Siri zijn. Die pref staat in de denylist van `SettingsExportService`: het is een oordeel over **dit** toestel, geen instelling om te syncen. Een tweede sessie wordt in Dart geweigerd (`_sessionActive`) en niet pas door de plugin — anders sluit de `finally` van de afgewezen aanroep de gate van de sessie die nog op het scherm staat. **De echte oorzaak dat Menu niets deed** (gemeten in de simulator, tvOS 26.2): `press.type == .menu` matcht nooit. De runtime levert de Menu-druk als raw value **2041**, terwijl `UIPress.PressType.menu.rawValue` naar **5** compileert (select = 2040). De escape hatch werd dus overgeslagen en de druk ging naar `next?` in plaats van naar de sessie — zonder actieve sessie ging Menu naar `super` en werkte hij wél, precies het verschil dat op device zichtbaar was. `containsMenuPress()` in `AppDelegate.swift` matcht daarom op de symbolische case **én** de gemeten raw value **én** `key?.keyCode == .keyboardEscape`. Let op: `handlePlayPausePress` vergelijkt nog steeds met `.playPause` en is dus vermoedelijk al even dood — niet aangeraakt, want buiten scope. Twee eerdere valkuilen (build 203). **Sluiten moet via de presenterende controller**, nooit `entry.dismiss()`: zodra het systeemtoetsenbord openstaat is dat een presentatie ván de entry-VC, en UIKit routeert `dismiss` naar het gepresenteerde kind — dus sloot die aanroep het toetsenbord en bleef de overlay staan terwijl de remote al aan Flutter was teruggegeven (achtergrond navigeerde wél terug, venster niet weg). **En `viewDidAppear` vuurt tweemaal**, want tvOS presenteert zijn toetsenbord óver de entry-VC; opnieuw first responder vragen heropent het toetsenbord meteen — dezelfde reopen-loop als in [DEC-009](#dec-009). Een tweede `viewDidAppear` betekent nu: klaar. Let op bij het gaten van de touch-route: de select die het toetsenbord opent komt binnen als `click_s` → key-down, waarna de bijbehorende `click_e` mét actieve sessie arriveert en weggegooid wordt. Zonder `_releaseSelectForNativeSession()` blijft `_selectPressedFromClick` staan en slikt `_shouldConsumeNativeSelectDuplicate` de eerstvolgende echte select ná de sessie in. De gamepad-gate raakt alléén een gekoppelde MFi-controller — de Siri Remote komt nooit langs `GamepadService`, dat is puur een UIKit-responderprobleem. Device-QA blijft verplicht (dictatie is niet simuleerbaar).

<a id="dec-012"></a>

## DEC-012: Richtingsinvoer op tvOS heeft één eigenaar per gebaar

**Date:** 2026-08-06
**Status:** accepted
**Context:** Eén veeg over de touch-surface van de Siri Remote levert pijltjes via twee onafhankelijke paden: tvOS' eigen swipe-recognizer synthetiseert `UIPress`-pijlen die de engine als `KeyEvent` aflevert, en diezelfde engine-fork streamt daarnaast de ruwe touch-coördinaten op `flutter/gamepadtouchevent`, waar `AppleTvRemoteTouchService` zelf pijltjes uit bouwt. Die twee werden ontdubbeld per losse toets binnen 120 ms. Dat lekt op twee manieren. **Tijd:** het venster start op emit-moment, terwijl `simulateKeyPress` de dispatch uitstelt tot een post-frame callback — één trage frame (poster-decode, de 250 ms scroll-animatie in de rail) en de native pijl valt erbuiten, dus bewoog de focus twee cellen. Een test legde dat gedrag zelfs vast als gewenst ("delayed native directional press after swipe still passes through"), bedoeld als "tweede bewuste veeg". **As:** beide paden bepalen de veeg-as los van elkaar, en de ontdubbeling matchte alleen dezelfde toets — bij een diagonale veeg kon het ene pad `arrowLeft` geven en het andere `arrowDown`, allebei geldig, samen een sprong schuin weg. Symptomen: focus slaat items over en gaat soms een richting op die je niet geveegd hebt, op álle schermen even erg.
**Decision:** Niet ontdubbelen per toets binnen een tijdvenster, maar **eigenaarschap latchen per gebaar**. De eerste bron die een richting produceert bezit het hele gebaar; de andere wordt gedempt tot het gebaar eindigt. Bezit de accumulator het gebaar, dan consumeert `handleNativeKeyEvent` élk directioneel event — ongeacht toets en ongeacht `KeyDown`/`KeyRepeat`/`KeyUp`. Komt een native pijl eerst (klik op de richtingsring, of tvOS' recognizer wint de race), dan bezit het native pad het gebaar en emit `_moveTouch` niets meer. De tellers die konden desynchroniseren zijn daarmee weg, en `KeyRepeatEvent` — dat in de oude ontdubbeling helemaal niet werd afgehandeld en dus altijd doorlekte — valt nu vanzelf onder de latch.
**Consequences:** Het bezit blijft na het optillen van de vinger nog `gestureOwnershipGrace` (250 ms) staan, want tvOS' recognizer levert zijn `UIPress` regelmatig pas ná `touchesEnded`; zonder die grace voegt die naloper alsnog een tweede stap toe. Een nieuw `started`-bericht neemt een nog lopend *swipe*-bezit over in plaats van te resetten, zodat bij snel achter elkaar vegen de naloper van veeg N niet in veeg N+1 doorglipt; een native bezit start wél vers. Degradeert veilig in beide richtingen: blijft het touch-kanaal stil (ouder remote, iPhone Remote-app), dan wordt de accumulator nooit eigenaar en gaan native pijlen door zoals voorheen. Daarnaast schuift het veeg-anker nu met exact één drempel op in plaats van naar de vinger te snappen — snappen gooide de reis voorbij de drempel weg, en hoevéél weggegooid werd hing af van sample- en frametiming, dus leverde dezelfde fysieke veeg de ene keer één en de andere keer drie stappen. Het aantal stappen is nu `floor(afstand / drempel)`. De 190 ms-cooldown blijft als snelheidsplafond maar draagt de logica niet meer. De as-hysterese in `_resolveSwipeAxis` is **bewust ongemoeid** gelaten: die is op device getuned (zes tests) en de verkeerde-richting-klacht komt aantoonbaar uit de cross-as-lek hierboven, niet uit de as-keuze zelf. `GamepadDuplicateInputGuard` blijft ongewijzigd — die bedient ook de Windows/Steam-Input-route — en `shouldSuppressSyntheticKey` blijft in `_emitKey` als eerste horde staan. De select-kant (`_shouldConsumeNativeSelectDuplicate`) is niet aangeraakt: ander faalpatroon, recent gehard. Device-QA blijft verplicht; een Siri Remote is niet te simuleren.

<a id="dec-013"></a>

## DEC-013: Passthrough wint van loudness-normalisatie, en de badge volgt de beslissing

**Date:** 2026-08-09
**Status:** accepted — implementatie nog niet gestart
**Context:** Drie losse waarnemingen bleken één onderwerp. **(1)** Loudness-normalisatie zet `af=loudnorm=…` en normaliseren vereist gedecodeerde PCM, terwijl passthrough de compressed bitstream juist ongewijzigd doorstuurt. Niets coördineert dat, terwijl voor afspeelsnelheid precies zo'n guard al bestaat (`lib/mpv/player/player_native.dart:311-323`, "mpv cannot scaletempo compressed audio and silently keeps playing at 1x"). Sterker: Android TV arbitreert het conflict al, maar de andere kant op — `ExoPlayerCore.kt:1952-1955` blokkeert direct output zodra `audioNormalizationEnabled`, terwijl `AudioOutputCoordinator` `_lastDecision = passthrough` blijft rapporteren en de stall-watchdog draait. De badge liegt daar dus vandaag. Bovendien schrijft `video_player_screen.dart:886-889` de normalisatie ná `audioOutput.prepare()`, en bij `off` wordt `af` helemaal nooit geschreven, zodat een `loudnorm` uit een vorige sessie in de statische, gedeelde mpv-core blijft hangen. **(2)** Tijdens een aantoonbaar werkende E-AC3-bitstream (`AO: [avfoundation] … spdif-eac3`, `EAC3 config: … JOC=yes`) logt de mpv-fork `audio rendering mode: not-applicable`. De app leest exact diezelfde `AVAudioSession.renderingMode` (`shared/apple/AudioSession/AudioSessionPlugin.swift:137`) en `audioRenderingLabel()` mapt `notApplicable` op `null`, dus de badge verdwijnt precies wanneer hij iets te melden heeft. `AudioOutputCoordinator.decision` bestaat, draagt de doc-comment "for the player's rendering badge", en heeft geen enkele lezer in `lib/` of `test/`. **(3)** `auto` bitstreamt sinds build 211 hardcoded nooit, dus de standaardgebruiker krijgt geen Atmos, ook niet op een HDMI-route naar een receiver die het prima aankan.
**Decision:** **Passthrough wint van normalisatie.** `loudnorm` wordt opgeschort zolang de bitstream loopt en automatisch hersteld zodra hij wegvalt — hetzelfde mechanisme als de rate-guard, met de winnaar omgedraaid omdat passthrough de expliciete, enkelvoudige opt-in is en normalisatie een comfortinstelling. De arbitrage komt in een nieuwe `AudioPathArbiter` (`lib/mpv/player/audio_path_arbiter.dart`) die door de speler wordt aangeroepen, niet door de coordinator: `_applyPassthrough` wordt vanuit twee kanten getriggerd (coordinator én `setRate`) en alleen de speler ziet beide. **De badge wordt gevoed uit `AudioOutputCoordinator.decision`**, met `renderingMode` als aanvulling waar die wél iets zegt. **`auto` bitstreamt weer, maar alleen op `route.isDigitalPassthroughPort`** — dat veld bestaat al (`apple_audio_session_service.dart:63-65`) en werd nergens gebruikt — en alleen bij een *bekende* bitstreambare codec, dus zonder de `codec == null`-toegeeflijkheid die modus `passthrough` wel heeft.
**Consequences:** Volgorde is niet onderhandelbaar: `af` moet leeg zijn vóórdat `audio-spdif` wordt gezet. Zet je spdif met een filterchain eraan, dan logt mpv dat, en `AudioOutputCoordinator._onPlayerLog` leest zo'n regel als "deze receiver kan geen Dolby" en zet de route in de **statische** `_bitstreamBlocked` — voor de rest van de app-run, over alle afleveringen heen. De cache van geduwde waarden wordt pas ná de await geschreven, anders ziet een mislukte write eruit als toegepast en slaat elke volgende sync hem over (zelfde argument als `audio_output_coordinator.dart:287-291`). De geduwde staat begint op `null` in plaats van op een aangenomen default, omdat de mpv-core statisch en gedeeld is en een vorige sessie er iets in kan hebben achtergelaten. Android heeft **geen** Kotlin-wijziging nodig: door de *effectieve* modus door te sturen wordt `audioNormalizationEnabled` native `false` zodra de bitstream loopt, valt de block weg en komt passthrough op waar dat nu stil faalt. Bekende ruwe rand daar: bij een gelijktijdige flip doen zowel `setAudioNormalization` als `setAudioPassthrough` een `startAudioRendererBounce`, dus twee hoorbare bounces achter elkaar — aparte follow-up, vereist device-test. De `auto`-wijziging gaat pas door **nadat** op een echte Apple TV met AVR is vastgesteld dat de bitstream daar aankomt; het vangnet uit build 212 blijft de ondergrens. Plan met stappen en verificatie: `~/.claude/plans/pleya-v2-8-0-211-ios-smooth-frog.md`.

<a id="dec-014"></a>

## DEC-014: ice.pleya.app draait op de NAS achter een Cloudflare Tunnel

**Date:** 2026-08-09
**Status:** accepted — live sinds 2026-08-10
**Context:** `PLEYA_ICE_BASE` (default `https://ice.pleya.app`) voedt vier features: log-upload (`lib/screens/settings/logs_screen.dart:144`), Watch Together (`watch_together_peer_service.dart:27`), Discord-poster-hosting (`discord_rpc_service.dart:31`) en de Pleya Share-relay-fallback (`pleya_share_relay.dart:24`). Die hostnaam **resolvet niet** — er is nooit een DNS-record voor aangemaakt. De rebrand zette de app-kant om van `plezy` naar `pleya`, maar `server/Caddyfile` en `server/docker-compose.yml` bleven op `ice.plezy.app` staan, wat naar de server van de upstream-fork wijst (212.132.75.249). Gevolg: de log-uploadknop eindigt altijd in `logsUploadFailed`, en Pleya Share valt terug op alleen-LAN. Concreet gemist: de Apple TV kan zijn eigen log nergens heen sturen, wat het Atmos-onderzoek blokkeerde. De server zelf ontbrak niet — `server/main.go` (Go, uit de fork) heeft `/logs`, `/logs/<id>`, `/relay`, `/posters`, `/health` en een OAuth-proxy, en het log-contract klopt exact met wat de app verwacht (geverifieerd: `POST` met `text/plain` → `200` + `application/json` + `{"id":"<5 tekens>"}`).
**Decision:** De relay draait op de Synology achter een **Cloudflare Tunnel**: `cloudflared` belt naar buiten, dus geen inkomende poorten en Cloudflare termineert de TLS — dezelfde route die `pleya.app` al loopt. Dat omzeilt het feit dat de compose Caddy hostpoorten 80 en 443 gaf, die op een Synology al van DSM zijn. Caddy blijft beschikbaar achter een `vps`-profile voor het geval de relay ooit naar een eigen server verhuist. Volledige binary live, dus inclusief `/relay` en de OAuth-proxy; de `bugs`-container uit de fork is eruit gelaten. Deploy via `server/deploy-nas.sh` naar `/volume1/docker/pleya-relay`, met poort 8831 voor LAN-verificatie.
**Consequences:** Handmatig vooraf, en alleen door Michel te doen: tunnel aanmaken in Cloudflare, public hostname `ice.pleya.app` → `http://relay:8080`, en `TUNNEL_TOKEN` in `/volume1/docker/pleya-relay/.env` (gitignored via de root-`.gitignore`-regel `.env`). Cloudflare zet het DNS-record zelf, een handmatig A-record is niet nodig. Gebruik in de compose **geen** `${VAR:?}`-guard: die wordt bij het parsen geëvalueerd en blokkeert dan ook `up relay` en het `vps`-profile — de controle hoort in het deploy-script, en staat daar nu. De LAN-poort is bewust `127.0.0.1:8831` en niet `0.0.0.0`: `POST /logs` is onauthenticated en de OAuth-proxy zit op dezelfde poort, dus een open binding zou alles op het LAN — en alles dat via een bestaande port-forward binnenkomt — langs Cloudflare's TLS, WAF en rate limiting laten; het deploy-script verifieert over ssh op de NAS zelf. **`OAUTH_BASE_URL` verandert de redirect-URI**: `oauth.go:409-411` bouwt hem als `<base>/auth/<service>/callback`, en MyAnimeList en AniList valideren die tegen hun developer-console-registratie, dus die moeten op `https://ice.pleya.app/...` staan vóór de deploy — anders faalt elke koppelpoging met `redirect_uri_mismatch`. Het deploy-script draait met `--remove-orphans`, want `bugs` is uit de compose gehaald en `caddy` zit achter een profile; zonder die vlag blijft een eerder gestarte container gewoon doordraaien. Operationele grenzen uit `server/main.go:38-42`: 1 MB per log, 3 dagen retentie, 500 entries, één upload per minuut per IP, ID van 5 tekens. Die vijf tekens zijn bewust kort genoeg om van een TV-scherm af te lezen, maar daarmee is een log-URL semi-openbaar: tokens worden geredigeerd vóór verzending (`app_logger.dart:89`), server-URL's en IP-adressen niet. Zodra de host leeft werkt de bestaande uploadknop op elk toestel zonder nieuwe build — build 212 heeft hem al — en gaat de openstaande blocker over de Pleya Share-productierelay er tegelijk mee dicht.

<a id="dec-015"></a>

## DEC-015: De uitweg naar de andere backend hoort tijdens het wachten, en breekt de poging af

**Date:** 2026-08-10
**Status:** accepted
**Context:** Twee App Review-rondes strandden op 2.1(a) met *"the app displayed 'Authentication timed out' after we entered demo account"* (6 juli, iPad Air M3). Die string had precies één consument: `lib/screens/auth/plex_pin_auth_flow.dart:175`, de Plex PIN-flow. De reviewer koos dus "Sign in with Plex" en typte daar het Jellyfin-demoaccount in; zo'n PIN wordt nooit geclaimd en de poll loopt af. `demo.pleya.app` antwoordt in 60-190 ms, dus traagheid speelde geen rol. Sinds `93e82da` was de melding al milder, stonden Plex en Jellyfin gelijkwaardig op het inlogscherm en bestond de knop `auth.usingJellyfinInstead` — maar alleen in `_buildErrorBlock`, en diezelfde commit verruimde de poll van twee naar **vijf** minuten. Vanuit de reviewer gezien werd het daarmee slechter dan de afgewezen build: vijf minuten naar een PIN staren voordat de app de uitweg aanbiedt. Hij wacht niet, hij noteert "bug".
**Decision:** Dezelfde knop en dezelfde i18n-key ook onder de PIN tonen, op de twee plekken die al `_buildErrorBlock` inhaken (`_buildQr` en `_buildBrowserWaiting`), als ingetogen `TextButton` zodat hij de PIN niet overschreeuwt. Gate op `onSwitchToJellyfin != null`, zoals de foutvariant al deed, zodat "Plex-account toevoegen" vanuit Instellingen ongewijzigd blijft. `_switchToJellyfin()` bumpt nu `_attemptId` en zet `_isPolling`/`_qrAuthUrl` terug vóór de callback. Testbaarheid via een `@visibleForTesting authServiceFactory` op `PlexPinAuthFlow`.
**Consequences:** Het afbreken is geen nette bijvangst maar noodzaak: de ouder (`auth_screen.dart:201`) pusht `AddJellyfinScreen` bóven deze widget, die dus blijft leven en doorpollt. Zonder de bump zou een alsnog geclaimde PIN `onTokenReceived` → `_connectToAllServersAndNavigate` uitvoeren, en die doet een `pushReplacement` — dwars door het Jellyfin-scherm heen, midden in het typen. De vijf minuten poll blijft staan: die is bewust verruimd voor wie écht op plex.tv inlogt (accountaanmaak, 2FA); het probleem was nooit de duur maar dat de uitweg erna kwam. `_buildErrorBlock` blijft de enige plek met een retry-knop, en de `_errorMessage`-tak in beide poll-builders is onbereikbaar (pre-existing) — daarom verschijnt er geen dubbele knop. Bijbehorende paperassen: `docs/APP_REVIEW_NOTES.md` zet de waarschuwing nu bovenaan, `docs/app-review-reply-2026-08.md` bevat het conceptantwoord, en de ASC-versierecords voor macOS en tvOS zijn van 1.0 naar 2.8.0 gezet zodat er überhaupt een build aan te koppelen is (app-id `6787464031`).

<a id="dec-016"></a>

## DEC-016: Laden, leeg en stuk zijn drie toestanden — en een tegenspraak telt pas na een bezinkdeadline

**Date:** 2026-08-10
**Status:** accepted
**Context:** Op macOS toonde Pleya bij het opstarten geen profielen; pas na een druk op Esc verscheen "Pleya-profiel toevoegen". Twee oorzaken over elkaar. **(1)** `profile_switch_screen.dart:114` stond op `initialData: ProfilesView.empty` en las nergens `connectionState` of `hasError`, dus "nog niet geladen", "leeg" en "stilgevallen" renderden identiek — permanent en zonder feedback. Extra scherp omdat `watchProfilesView` een handgeschreven `_combineLatest4` is die pas emit als álle vier de bronnen een waarde hebben: één trage of stille bron en het scherm blijft voorgoed leeg. **(2)** In de lege tak vulde `SliverFillRemaining` (default `hasScrollBody: true`) de hele viewport, en de toevoeg-knop stond als eigen sliver structureel eronder. Op TV valt dat niet op omdat `InputModeTracker` daar in keyboard-modus start en de knop meteen focus krijgt; macOS start in pointer-modus (`input_mode_tracker.dart:58`) en `FocusedScrollScaffold._requestInitialFocus()` is expliciet gated op keyboard-modus (`focused_scroll_scaffold.dart:67`). Esc — of élke pijltoets — flipt de modus, waarna `nextFocus()` de knop pakt en `_scrollIntoView` hem in beeld trekt. Er lag dus niets overheen: de knop stond onder de vouw. Het raadsel eronder: `main.dart:1218-1244` pusht de picker uitsluitend als `ActiveProfileProvider.profiles` níét leeg is, dus twee bronnen van waarheid spreken elkaar tegen.
**Decision:** Drie toestanden in plaats van één. `initialData` weg; een uitblijvende snapshot geeft een spinner, een echt lege lijst geeft de lege staat mét de toevoeg-knop erin, en een fout geeft `ErrorStateWidget` met opnieuw proberen (`_reloadProfiles()` vervangt de stream-identiteit). Een lege stream terwijl `ActiveProfileProvider` wél profielen kent telt als **onbezonken**, niet meteen als fout: pas als die tegenspraak de `_settleDeadline` van vijf seconden overleeft, wordt het de fouttoestand. De knop zit in de lege staat zelf, met `hasScrollBody: false`. De focus-gate in `FocusedScrollScaffold` is bewust níét gesloopt. Diagnostiek in `profiles_view.dart`: na drie seconden zonder emissie logt `_combineLatest4` welke slots gevuld en welke pending zijn, en de eerste lege snapshot logt de vier invoergroottes — op infoniveau, want `appLogger.d` wordt gefilterd.
**Consequences:** De deadline is er omdat de picker en `ActiveProfileProvider` dezelfde registries via **losse** abonnementen volgen (`_localSub`/`_connSub`/`_plexHomeSub` tegenover `_combineLatest4`), en `activate()` bovendien in-memory muteert: bij het verwijderen van het laatste profiel loopt de stream een moment vóór op de provider. Zonder marge zou dat "er ging iets mis" tonen met een retry die niets kan oplossen. De deadline wordt opnieuw gespannen zodra het scherm iets echts toont, zodat een latere stilte alsnog gemeld wordt; `_reportedStalledStream` gaat dan ook terug op `false`. `hasScrollBody: false` is niet cosmetisch: mét `true` kan de lege staat op een korte landscape-viewport of bij grote tekstschaal niet scrollen en loopt hij over — de bijbehorende test draait daarom expliciet op 700×310. Let op dat die stand intrinsics meet, dus de inhoud van `StateMessageWidget` moet intrinsic-veilig blijven (zelfde valkuil als de `QrImageView` in `plex_pin_auth_flow.dart:346`). Op TV verandert er niets: die start in keyboard-modus en de knop kreeg daar altijd al focus. Welke van de vier bronnen op macOS stilvalt is nog niet bewezen — dat is precies wat de nieuwe logregel bij de volgende koude start moet verklappen; verdachte is `ConnectionRegistry.watchConnections()` (`connection_registry.dart:25-29`), de enige met `asyncMap` + crypto per rij.

<a id="dec-017"></a>

## DEC-017: De enige plek die remote-input kan tegenhouden is de early key handler van FocusManager

**Date:** 2026-08-14
**Status:** accepted, vervangt de diagnose in DEC-011
**Context:** Op Apple TV bediende de D-pad de UI achter het geopende systeemtoetsenbord: select liet het scherm eronder scrollen en de focus verspringen. DEC-011 schreef dat toe aan de responder chain en loste het daar op (`canBecomeFirstResponder`, presses naar `next?` in plaats van `super`). Die diagnose bleek onvolledig. De tvOS-fork-engine swizzlet in `+load` zowel `-[UIApplication sendEvent:]` als `-[UIWindow sendEvent:]` naar `flutterTvos_sendEvent:`, en `FlutterTvosFlutterViewControllerForPress` heeft een onvoorwaardelijke laatste stap die alle scenes en windows afloopt tot hij een `FlutterViewController` vindt. Die vindt dus altijd de root-controller, ook als het systeemtoetsenbord first responder is. Elke press komt daarmee als `flutter/keydata` bij Dart, buiten de responder chain om, en de hele DEC-011-fix draait op een pad dat bij een open toetsenbord nooit wordt uitgevoerd. Alleen Menu ontsnapt, via `shouldPassMenuPressToSystem:`. Daaronder zat een tweede valkuil: de bestaande Dart-gate hing aan `HardwareKeyboard.instance.addHandler`, en een handler die daar `true` teruggeeft stopt de focus-tree niet. `KeyEventManager.handleRawKeyMessage` roept na alle handlers onvoorwaardelijk `_dispatchKeyMessage` aan, dus `FocusManager` loopt `primaryFocus` en zijn voorouders sowieso af. `true` betekent alleen "meld handled aan de embedder", en maakte het zelfs erger doordat de press ook niet meer terugviel op de responder chain.
**Decision:** De gate zit op `FocusManager.instance.addEarlyKeyEventHandler`, want die draait vóór de focus-tree-walk. Zolang `NativeInputSession.isActive` waar is antwoordt hij `KeyEventResult.handled` op alles. Back en escape zijn de uitzondering die nog iets moet dóén: die roepen eerst `NativeInputSession.requestClose()` aan en worden daarna alsnog geconsumeerd, zodat de focus hoe dan ook blijft staan. Registratie gebeurt vanuit `apple_tv_native_text_entry.dart` (`native_input_session.dart` is bewust foundation-only) en is remove-then-add in plaats van een guard-bool, omdat de handlerlijst duplicaten accepteert en widget-tests per test een verse `FocusManager` krijgen. De bestaande gate in `apple_tv_remote_touch_service.dart` blijft staan maar bezit de close niet meer, anders vuren er twee platform-calls per druk. Aan Swift-kant meldt `NativeTextEntryField.finish()` het resultaat pas in de completion van de dismissal, met een backstop-timer van een seconde.
**Consequences:** De fix geldt centraal voor élk invoerveld op tvOS (zoeken, inloggen, server-URL, Seerr) zonder werk per veld. De backstop-timer is geen luxe: zonder terugmelding blijft de Dart-`edit` eeuwig hangen, blijft `NativeInputSession` actief en slikt de gate daarna álle input, wat een remote oplevert die op geen enkel scherm meer iets doet. Datzelfde scenario is ook het enige resterende risico dat alleen op een toestel te zien is; reageert de remote niet meer na een toetsenbordsessie, dan is dit de verdachte. Vier tests leggen vast dat submit, een platformfout en een geweigerde tweede sessie de vlag alle drie terugzetten, en dat de remote na een mislukte sessie weer werkt. De documentatie van DEC-011 beschrijft daarnaast nog een gepresenteerde view controller; het veld hangt inmiddels als 1x1-subview ín de FlutterView, dus `.overFullScreen` en `preferredFocusEnvironments` zijn daar niet meer van toepassing.

<a id="dec-018"></a>

## DEC-018: Zonder ITSAppUsesNonExemptEncryption bereikt een macOS-build geen enkele tester

**Date:** 2026-08-14
**Status:** accepted
**Context:** De laatste macOS-build die in TestFlight installeerbaar was, was 196, terwijl de release-lane sindsdien meermaals "Successfully uploaded" meldde en de ASC-API `processingState: VALID` teruggaf. `macos/Runner/Info.plist` miste `ITSAppUsesNonExemptEncryption`; `ios/Runner/Info.plist` en `tvos/Runner/Info.plist` hadden hem allebei wel. Apple zet een build zonder die sleutel op `internalBuildState: MISSING_EXPORT_COMPLIANCE`, en in die toestand is hij voor geen enkele tester zichtbaar, ook niet intern. Alles ervóór in de keten slaagt, dus de lane-output is misleidend groen en het gat valt pas op als iemand in TestFlight kijkt. Bevestigd via `/v1/builds/{id}/buildBetaDetail`: alle macOS-builds vanaf 210 stonden op `MISSING_EXPORT_COMPLIANCE`, alle iOS- en tvOS-builds op `IN_BETA_TESTING`.
**Decision:** De sleutel staat nu in `macos/Runner/Info.plist` met waarde `false`, gelijk aan de andere twee platforms. De al geüploade builds 214 en 216 zijn zonder nieuwe build losgetrokken met `PATCH /v1/builds/{id}` en `{"attributes":{"usesNonExemptEncryption":false}}`.
**Consequences:** `processingState: VALID` is geen bewijs dat een build testbaar is; `internalBuildState` uit `buildBetaDetail` is dat wel, en dat is de check die bij twijfel gedraaid moet worden. Diagnose gaat het snelst rechtstreeks tegen de ASC-API met de sleutels uit `.env` (`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_CONTENT`); Ruby met de gems van fastlane heeft `jwt` aan boord, dus `GEM_HOME`/`GEM_PATH` naar `libexec` van de fastlane-formule wijzen volstaat. Let bij het lezen van ASC op twee dingen die verwarring geven: er bestaan twee app-records (`nl.michelknoop.pleya` met id `6787464031` is de actuele, `nl.michelknoop.plexflixnetwork` met id `6786811460` is oud en blijft rond build 140 steken), en de `beta`-lane uploadt alleen. Distributie naar de externe testgroep is de aparte lane `external`, met Beta App Review bij de eerste build van een versie; interne testers krijgen een build wel automatisch zodra export compliance klopt.

<a id="dec-019"></a>

## DEC-019: De tvOS-engine claimt elke press, dus het eigendom moet terug op de plek waar hij het vraagt

**Date:** 2026-08-15
**Status:** accepted, vult DEC-017 aan. **Op een fysieke Apple TV bevestigd met tvOS build 219**: navigeren, een letter klikken en de tekst zien verschijnen werken weer, terwijl de UI achter het toetsenbord stil blijft.
**Context:** Op Apple TV opende het systeemtoetsenbord wel, maar een klik op een letter voerde niets in. Vegen werkte, dictatie werkte, continuity-typen werkte. Disassembly van de gepinde engine (`~/.cache/flutter-tvos-engine/v3.44.0+3`) wees de oorzaak aan: `-[UIApplication(FlutterTvosPressEvents) flutterTvos_sendEvent:]` slaat de originele `sendEvent:` over zodra `FlutterTvosHandlePressesEvent` YES teruggeeft, en `-[FlutterViewController tvosHandlePressFromUIEvent:]` eindigt in `synthesizeRemotePressType:`, die onvoorwaardelijk YES retourneert (`mov w0, #0x1` op `0x4b828`, geen enkel pad dat 0 geeft). Een select-press werd dus geclaimd op de allereerste hop, voordat UIKit zijn responder chain uberhaupt begon. Vegen bleef werken omdat de swizzle bovenaan bailt op `[event type] != 3`: een veeg is UIEventTypeTouches, geen UIEventTypePresses. De scheidslijn in het symptoom viel exact samen met de scheidslijn UITouch/UIPress. Twee correcties op eerdere aannames: de Dart-gate uit DEC-017 is niet de oorzaak (select werd al opgeslokt voor die commit, DEC-017 dichtte het achtergrondlek), en er is nooit een app-side override geweest, ondanks een geheugennotitie die het tegendeel beweerde.
**Decision:** `PleyaFlutterViewController` overridet `tvosHandlePress(fromUIEvent:)` en geeft tijdens een native tekstinvoersessie `false` terug zonder `super` aan te roepen. Dan draait de originele `sendEvent:` en wordt UIKit eigenaar van de press. `super` overslaan is het punt: super synthetiseert de press en post `flutter/keydata`, dus meelopen zou het achtergrondlek terugbrengen. De selector staat in geen enkele publieke header, dus `Runner-Bridging-Header.h` (was 0 bytes) declareert hem als categorie op `FlutterViewController`; Swift importeert dat als `tvosHandlePress(fromUIEvent:)`, geverifieerd met `swiftc -typecheck` tegen de gepinde `Flutter.framework`. De sessievlag is strakker gezet: hij gaat aan bij een geslaagde `becomeFirstResponder` in plaats van ervoor in de plugin, en uit in het opruimpad van `NativeTextEntryField.finish`, na de dismissal. De invariant is: van geslaagde `becomeFirstResponder` tot daadwerkelijke responder-release bezit UIKit de remote.
**Consequences:** De hook wordt twee keer per press aangeroepen, want zowel de UIApplication- als de UIWindow-swizzle komt erop uit; hij is daarom bewust vrij van tellers en side effects. De Dart-lagen (`_blockKeysDuringSession` en de gate in `apple_tv_remote_touch_service.dart`) zijn hiermee vangnet geworden en niet meer het normale pad: verschijnt hun logregel tijdens een sessie, dan heeft de native hook gefaald en hoort de volgende stap bij de engine te liggen, niet bij een vierde filterlaag. Uitzondering die geen fout is: de key-up van de select die het toetsenbord opende hoort nog bij de vorige eigenaar. De `requestClose()`-uitzondering voor Back is vervallen, want Menu gaat nu met de rest naar UIKit. `AppDelegate` logt bij het opstarten `instancesRespond(to:)` op `FlutterViewController` (niet op een instance, want de subklasse implementeert de selector zelf en zou altijd ja zeggen), zodat een bump van `tvos/engine.version` zichtbaar wordt in plaats van stil een dood toetsenbord op te leveren. `scripts/tvos_sim.sh check-select` meet of `textChanged length=N` oploopt en of de Dart-vangnetten stil bleven; op de simulator faalt dat zolang Connect Hardware Keyboard aanstaat, omdat Return dan submit in plaats van een letter te kiezen. Twee defecten die hier los van staan en apart opgepakt moeten worden: `forwardedPressCount` telt tijdens een sessie nu nul, waardoor de watchdog altijd `KEYBOARD_UNAVAILABLE` kiest in plaats van `KEYBOARD_DEAD`, en de play/pause-afvang in `AppDelegate.swift` vergelijkt tegen een presstype dat door dezelfde raw-value-mismatch als Menu (2040/2041 tegenover 4/5) waarschijnlijk nooit matcht.

<a id="dec-020"></a>

## DEC-020: De kijklijst hangt aan een account plus een echte gebruiker, niet aan een server

**Date:** 2026-08-16
**Status:** accepted
**Context:** Pleya miste de ene lijst die de Plex-app wél heeft: de universele watchlist. De API die hem levert past niet in de bestaande clientlaag. `discover.provider.plex.tv` en `metadata.provider.plex.tv` willen de plex.tv-accounttoken, terwijl `PlexClient._http.defaultHeaders` de servertoken draagt (`lib/services/plex_client.dart:332`) en `MediaServerHttpClient` die headers ook bij een absolute URL meestuurt (`lib/utils/media_server_http_client.dart:288`). Een watchlist-call vanuit `PlexClient` zou dus stil een servertoken naar een Plex-cloudhost lekken, precies zoals `lib/services/plex_client/parts/live_tv.dart` dat vandaag nog doet richting `epg.provider.plex.tv`. Daar komt een tweede scheidslijn overheen: de Plex-watchlist is van een account plus een Plex Home-gebruiker, Jellyfin-favorieten zijn van een server plus een Jellyfin-user, en beide voeden dezelfde lijst. `UserProfileProvider.currentPlexUserToken()` heeft bovendien een gedocumenteerde terugval op de owner-token als de home-user-binding nog niet draaide (`lib/providers/user_profile_provider.dart:225-233`), en met die token toon je zonder foutmelding de lijst van de verkeerde gebruiker. Het contract zelf is niet afgeleid uit documentatie maar gemeten op 16 augustus 2026 tegen een echt account met een Plex Home van twee gebruikers; het gesaniteerde bewijs staat in `test/fixtures/watchlist/`, met een README die per punt vertelt wat de meting opleverde. Vier aannames uit de planfase sneuvelden daar: het padsegment `available` gaat over streamingdiensten en niet over eigen servers, de lijst draagt geen `watchlistedAt` per titel terwijl de serverkant wel op `watchlistedAt:desc` sorteert, dubbel toevoegen geeft 200 in plaats van een fout, en alle 179 beeld-URL's in de gemeten items zijn absolute publieke CDN-links die zonder één header met 200 laden.
**Decision:** De watchlist krijgt een eigen stapel naast `PlexClient`. `PlexWatchlistClient` is een domme HTTP-laag naar het model van `PlexAuthService`: eigen `MediaServerHttpClient` zonder `defaultHeaders`, alles per call mee, en een test die de toegestane headerverzameling exact afpint. De scopecheck valt een laag hoger, in `PlexAccountWatchlistSource`, die bij elke operatie opnieuw om scoped auth vraagt en weigert zodra `isUserScoped` onwaar is; zo kan geen enkele caller per ongeluk de owner-fallback gebruiken. Identiteit zit in `WatchlistScopeId` (profiel, backend, account, gebruiker), waarvan `storageKey` elk onderdeel afzonderlijk percent-encodeert voordat hij samenvoegt, omdat een naïeve join op `:` twee verschillende scopes dezelfde sleutel kan geven en daarmee één profiel de lijst van een ander. De offline-snapshot wordt op die sleutel weggeschreven (`entries/<storageKey>`), en de availability-cache op profiel plus titel (`match/<profileId>/<key>`), want beschikbaarheid hangt aan de servers van het profiel en niet aan de bron waar de titel vandaan komt. `WatchlistEntry` draagt een lijst `WatchlistMembership`, nooit leeg en altijd met een `remoteKey`, want dezelfde film kan tegelijk een Plex-watchlistregel en een Jellyfin-favoriet zijn; kon het model maar één bron dragen, dan verdween de andere bij het mergen en kwam de titel na verwijderen terug. Verwijderen haalt de titel daarom uit alle memberships, zonder bronkeuze, en dat is niet atomair: bij een mislukking worden de al verwijderde memberships opnieuw toegevoegd, en slaagt die compensatie niet, dan volgt `partiallyFailed` in plaats van een rollback die doet alsof. Offline wordt een mutatie geweigerd en niet in de wachtrij gezet, want een uitgestelde schrijfactie heeft geen mergeregel tegen wat hetzelfde account intussen op plex.tv-web deed en zou een handmatig terugtoegevoegde titel later alsnog wissen. `coverageComplete` bestaat omdat "niet gevonden" en "niet gekeken" verschillende dingen zijn: de resolver telt eerst de verwachte eligible servers van het actieve profiel en daarna welke daarvan zonder fout antwoordden, zodat één offline server het Aanvragen-knopje niet primair maakt en er geen dubbele Seerr-aanvraag ontstaat voor een titel die je al hebt. Bronvolgorde is ordinaal: `WatchlistMembership.sourcePosition` naast het optionele `addedAt`, en `WatchlistEntry.byRecentlyAdded` maakt nooit een tijdstempel uit een positie, want de lijst levert een volgorde en geen tijd. Artwork gaat via `MediaImageHelper.catalogPosterUrl` over images.plex.tv zonder auth, met een invariant-test in `test/media/watchlist_artwork_test.dart`, zodat er geen accounttoken in een persistente image-cachekey belandt. De UI komt alleen binnen via `WatchlistUiActions`; `WatchlistActions` blijft puur en zonder `BuildContext` zodat hij zonder widgetboom te testen is. `WatchlistActions.add` geeft via `onAdded` de verse membership terug zodat de provider de rij lokaal bijzet in plaats van de lijst opnieuw op te halen, en bij `partiallyFailed` leest de provider de lijst juist wél terug. Toevoegen en verwijderen staan alleen op film en serie en alleen online; offline verdwijnt de actie in plaats van te falen. De detailknop vraagt eenmalig per profiel om een `WatchlistProvider.ensureLoaded()`, want zonder geladen lijst kan hij Toevoegen en Verwijderen niet uit elkaar houden.
**Consequences:** De watchlist is de eerste feature met een tweede Plex-transport in de app, dus wie er iets aan toevoegt moet weten dat `PlexClient` daar bewust buiten staat en er geen convenience-methode bijkomt die het alsnog samenvoegt. Het tokenlek in `live_tv.dart` blijft open en wordt los gemeten en gerepareerd, met dezelfde bewijsvolgorde: eerst vastleggen wat de huidige call doet, dan de variant zonder PMS-token, pas daarna de fix. De prijs van de ordinale bronvolgorde is dat een gemergde entry alleen te ordenen is op wat de bronnen zelf zeggen; wie per titel wil weten wanneer hij is toegevoegd betaalt daar een aparte `userState`-call voor, en de standaardvolgorde heeft die niet nodig. `partiallyFailed` betekent dat de gebruiker een lijst kan zien die niemand koos, en dat is met opzet zichtbaar in plaats van weggepoetst. De negatieve availability-cache wordt alleen bewaard als de dekking compleet was, dus na een periode met een offline server kost de eerste ronde weer echte calls. `MediaCard` is niet uitgebreid: `WatchlistCard` dispatcht naar `FocusableMediaCard` of naar een eigen kaart. Beide takken rekenen op `MediaCardGridLayout` (`lib/widgets/media_card_grid_layout.dart`), niet op `geometry.itemHeight`. Dat is een correctie van 17 augustus 2026: de kaart gaf `MediaCard` aanvankelijk de celhoogte mee, terwijl `height` daar de **poster**hoogte is en titel plus jaar er nog onder komen. Elke speelbare kaart werd zo 32px hoger dan zijn cel, en omdat `SliverGrid` niet klipt en de scroll-view bewust op `Clip.none` staat, landde de tekst van rij N op de posters van rij N+1. Wie hier iets aan verandert, moet weten dat `MediaCard.height` in standard-grid-modus de poster is en in full-bleed-modus de hele kaart, en dat `hub_section`, `tv_browse_rail` en `extras_section` alle drie op de eerste betekenis rekenen. Kopij die meer claimt dan gecontroleerd is, is vermeden omdat `LocalFolderClient` en `PleyaShareClient` geen `findByIdentity` kunnen: de sheet zegt `Not found on your connected media servers`, niet dat de titel nergens in je bibliotheken staat. Op mobiel zijn Downloads en Verzoeken twee tikken geworden in plaats van één en verhuisde Instellingen naar het tandwiel in Mijn Pleya; de bar-samenstelling wordt bepaald door capabilities, en de selectieprojectie in `main_screen.dart` zorgt dat een sprong vanuit Mijn Pleya niet de verkeerde tab laat oplichten. Wat nog niet is bewezen en dus openstaat: de tvOS-ronde over de sidebar, de focusring en de sheet, en de handmatige toestelronde met een profielwissel tussen twee Plex Home-gebruikers, een titel die tegelijk Plex-watchlist en Jellyfin-favoriet is, en een server die offline gaat.

<a id="dec-021"></a>

## DEC-021: De favorietenlijst van Live TV is van een account, niet van een server

**Date:** 2026-08-17
**Status:** accepted, sluit de losse fix af die DEC-020 aankondigde
**Context:** `lib/services/plex_client/parts/live_tv.dart` haalde de favoriete kanalen op bij `https://epg.provider.plex.tv/settings/favoriteChannels` en schreef ze daar ook weg, via `_http`: de `FailoverHttpClient` van `PlexClient`, met `defaultHeaders: config.headers` en dus de **PMS-servertoken** erin. `MediaServerHttpClient._send:288` merget die headers ook bij een absolute URL, dus de servertoken van je eigen mediaserver ging bij elke lees en elke schrijf mee naar een Plex-cloudhost. Precies de fout die DEC-020 voor de kijklijst juist vermijdt. Beide methodes slikten hun fouten, dus uit de code viel niet af te leiden of favorieten vandaag werkten; dat is gemeten, gesaniteerd vastgelegd in `test/fixtures/livetv/`. De uitkomst: lezen met de servertoken geeft 200, zonder token 401 (`You must provide a token!`), met de plex.tv-accounttoken 200 met een identieke container, een lege PUT geeft met beide tokens 200, en een regel met een verzonnen `source` wordt geweigerd met 400 `Bad source value` waarbij niets wordt opgeslagen. Twee dingen kwamen tijdens het onderzoek bovendrijven die er los van stonden. `FailoverHttpClient` overridet alleen `get` (`failover_http_client.dart:78`), dus een 5xx van de cloudhost kon de endpoint-cascade van de eigen server starten en in het uiterste geval `onAllEndpointsExhausted` vuren; de PUT liep dat pad niet. En er zat een stil dataverliespad in: een mislukte lees gaf `[]`, `_loadFavorites` maakte daar een lege lijst van terwijl de store- en source-maps al gevuld waren, en één ster aantikken schreef die leegte daarna terug als de volledige lijst van het account.
**Decision:** De cloudkant verhuist naar dezelfde grens als de kijklijst, en die grens is nu gedeeld. `PlexCloudHttpClient` heeft geen `baseUrl`, geen `defaultHeaders` en is nooit een `FailoverHttpClient`, en neemt de token als verplichte named parameter per call; `PlexWatchlistClient` en de nieuwe `PlexEpgClient` staan er allebei op, waarbij een client-specifieke extra header (`X-Plex-Provider-Version: 5.1` voor epg) bij de host hoort en niet bij de operatie. Een extra header met de naam van de tokenheader wordt vooraf weggegooid, in elke schrijfwijze, want HTTP behandelt headernamen hoofdletterongevoelig en een Dart-map niet. `LiveTvSupport` splitst: `buildFavoriteChannelSource` blijft serverkennis, de vier opslag-members zitten op `LiveTvFavoritesStore`, en `LiveTvSupport.favorites` geeft de store die de server zélf bezit. Jellyfin geeft daar zichzelf terug, Plex geeft `null`, bewust en niet een stub met mode `none`: Plex-favorieten bestaan wél, ze wonen alleen elders, en een stub zou een storekey en vier bodies moeten verzinnen die nooit aangeroepen mogen worden. De Plex-store komt van `PlexFavoriteChannelsService`, die per profiel hangt en per operatie opnieuw om scoped auth vraagt, weigert bij `isUserScoped == false`, en de store cacht op identiteit zodat sleutelgelijkheid en objectgelijkheid hetzelfde antwoord geven. Een bestaande store muteert nooit zijn eigen identiteit: een nieuwe token voor dezelfde gebruiker gaat door, een andere gebruiker maakt de store ongeldig. De storekey codeert elk onderdeel apart, zoals `WatchlistScopeId.storageKey`. Zonder user-scoped auth is de functie **unavailable en niet broken**: geen store, geen ster, geen schrijfactie, geen foutmelding, en zodra de binding landt komt hij vanzelf terug. Er is geen terugval op de servertoken als een schrijfactie 401 of 403 geeft. En een `sharedFullList`-schrijfactie mag alleen uit wanneer precies dezelfde store-instantie in de huidige favorietengeneratie succesvol is gelezen; dat leesbewijs is een eigen type in plaats van een set naast een teller, zodat de regel niet stil kan verzwakken.
**Consequences:** De keuze voor user-scoped auth is een veilige faalrichting, geen vastgesteld credentialgedrag. Of `favoriteChannels` per account of per Home-gebruiker is, kon niet worden gemeten: het testaccount heeft geen provider met het `livetv`-protocol, dus er bestaat geen geldige `source` en er kon geen onderscheidende regel worden weggeschreven. Het meetscript drukte hier "account/owner-scoped" af, en die afleiding is ongeldig omdat hij twee lege antwoorden met elkaar vergeleek; hij staat als ontkrachte hypothese gemarkeerd in de fixture. Bovendien rust de redenering "een home-user-token is een geldige credential van hetzelfde account" zelf op een aanname: dat `accountId` voor eigenaar en managed gebruiker hetzelfde account aanduidt, en dat de endpoint een managed-user-token accepteert voor account-scoped state. Herverifiëren op een account met een echte tuner, met de meting die het beslist: als gebruiker A een favoriet zetten en als B teruglezen. Tot die tijd geldt de prijs: een Home-gebruiker van wie de binding nog loopt ziet geen favorieten, terwijl de servertoken vandaag wél een antwoord gaf. Verder kan er een 400 zichtbaar worden waar nu niets gebeurde, bijvoorbeeld bij een profiel met een Plex-server van een ander account, en de servertekst wordt daarom letterlijk gelogd. De leescall heeft door het wegvallen van de failover één retry minder. Twee bronscannende tests houden de grens vast: geen plex.tv-host binnen `PlexClient`, en de service kent geen `PlexClient`, `PlexConfig` of `defaultHeaders`. De tokenisolatietest bewijst beide kanten, want alleen "SERVER_SECRET komt nergens voor" zou ook slagen als er per ongeluk helemaal geen token meeging.

<a id="dec-022"></a>

## DEC-022: De TestFlight-lane koppelt de build zelf aan het versierecord

**Date:** 2026-08-17
**Status:** accepted
**Context:** Een upload naar TestFlight zet de build niet in de versie die je indient. Dat is een tweede handeling in App Store Connect, en die bleef liggen. Bij de 2.1(a)-hertest van augustus 2026 hingen iOS en tvOS 2.8.0 nog aan build 156, de build die Apple op 6 juli afwees, terwijl build 220 met de inlogfix al sinds 15 augustus `VALID` klaarstond; macOS had helemaal geen build gekoppeld. Een reviewer die opnieuw kijkt, hertest dan precies wat hij al afkeurde, en niets in de lane-output wijst daarop: de upload meldt succes en de build staat gewoon in TestFlight. Dit is de derde keer dat de stap tussen "geüpload" en "indienbaar" stil misgaat, na het versierecord dat op 1.0 bleef staan terwijl de builds op 2.8.0 zaten (macOS en tvOS, zie de troubleshooting-tabel in [TESTFLIGHT.md](TESTFLIGHT.md)) en de ontbrekende export compliance ([DEC-018](#dec-018)).
**Decision:** `ios_beta`, `tvos_beta` en `macos_beta` wachten na de upload op processing en selecteren de build in de bewerkbare versie van hun platform (`wait_for_build` plus `attach_build_to_version` in `fastlane/Fastfile`, via `Spaceship::ConnectAPI` `select_build`). In `beta` wordt dat uitgesteld tot na alle drie de uploads, want anders staat het volgende platform te wachten op Apple's processing van het vorige. Koppelen is bewust niet fataal: mislukt het, dan staat de build gewoon op TestFlight en print de lane het herstelcommando. Een versie die in review of live is, wordt overgeslagen met een melding in plaats van aangeraakt. Voor handwerk en herstel is er `fastlane attach_builds [platform:…] [build:…]`, die zonder build-optie het hoogste TestFlight-nummer van dat platform pakt.
**Consequences:** `beta` duurt langer, want de laatste upload moet nu door processing voordat de lane klaar is; de wachttijd is begrensd op `ASC_ATTACH_TIMEOUT` (default 1800s) en een overschrijding is een waarschuwing, geen fout. De lane heeft daarmee schrijfrechten op het versierecord, dus een verkeerd versienummer in App Store Connect wordt nu zichtbaar als een overgeslagen platform in plaats van als een stille no-op. Wat de lane níet doet is indienen: het versierecord blijft `PREPARE_FOR_SUBMISSION` en de knop blijft handwerk.

<a id="dec-023"></a>

## DEC-023: Op mobiel is Mijn Pleya de enige persoonlijke ingang

**Date:** 2026-08-17
**Status:** accepted, scherpt de mobiele bar-samenstelling uit [DEC-020](#dec-020) aan
**Context:** Sinds Mijn Pleya in de bottom bar staat, had een telefoon twee ingangen naar hetzelfde: de avatar rechtsboven in de Home-header (`discover_screen.dart`, `_buildUserMenuAction`) met een menu voor snelwisselen, Profielen, Opties en Uitloggen, én de tab Mijn Pleya. De tab droeg bovendien `Symbols.account_circle_rounded` terwijl er een comment naast stond die beweerde dat het icoon de profielavatar was; die comment was aspiratie, geen code. De header zelf bleek verder minder te bevatten dan hij leek: het twee-personen-icoon is Samen Kijken en het telefoon-icoon is de Companion Remote, dus geen van beide is een accountknop. Uitloggen was 40 regels die tien providers uit de context lezen, een bevestiging tonen en eindigen op `pushAndRemoveUntil` naar `AuthScreen`, en die 40 regels stonden in de state van één scherm.
**Decision:** De accountacties verhuizen op mobiel naar Mijn Pleya en verdwijnen daar uit de header. Wat waar staat wordt bepaald door één predicaat, `showsHeaderAccountMenu(isMobile:)` in `lib/navigation/navigation_tabs.dart`, dat dezelfde `isMobile` krijgt als de gate op `NavigationTabId.myPleya` in `getVisibleTabs`. Twee losse condities die toevallig overeenkomen zouden bij afwijking ofwel een dubbel menu ofwel geen enkele manier om uit te loggen opleveren; nu is dat één beslissing met een test die beide kanten afdekt. Desktop en tvOS houden het menu, want hun sidebar rendert Mijn Pleya bewust nooit (`side_navigation_rail.dart` geeft er `null` voor terug) en `isMobile` is daar false, op tvOS via `PlatformDetector.isTV()` en op macOS via het `TargetPlatform`. Het slot in de bar toont de echte avatar: `MyPleyaTabIcon` watcht zelf `ActiveProfileProvider` zodat een profielwissel één icoon hertekent in plaats van elke destination, valt zonder opgelost profiel terug op de oude glyph, en zet de avatar in `ExcludeSemantics` omdat het label van de destination de tab al aankondigt. De PIN-badge gaat er in de bar af: op 24 logische pixels onder een selectiestip is dat ruis, en het slotje staat nog overal waar je een profiel daadwerkelijk kiest. `AccountUiActions` (`lib/services/account_ui_actions.dart`) bezit voortaan `openProfiles` en `logout`, naar het model van `WatchlistUiActions`, en beide ingangen lopen er doorheen. Het tandwiel uit de profielheader is weg omdat Opties nu een rij in dezelfde lijst is.
**Consequences:** Snelwisselen kost op mobiel een tik meer: het was avatar en dan een profiel, nu is het Mijn Pleya, de identiteit bovenaan en dan een profiel in `ProfileSwitchScreen`. Dat is geaccepteerd omdat dat scherm meer doet dan wisselen (beheren, PIN, verwijderen, Plex-account afmelden, Pleya-profiel toevoegen) en een tweede, dunnere wisselaar een tweede plek zou zijn om de PIN-flow correct te houden. De extractie van uitloggen haalde elf imports uit `discover_screen.dart`, waaronder `auth_screen.dart` en vier registries, dus dat scherm hangt nu merkbaar minder aan de sessiebrede state. Mijn Pleya is `onlineOnly: false`, dus uitloggen blijft offline bereikbaar. Wat niet is opgelost: `MainScreen._openSettings()` pusht op mobiel een nieuwe `SettingsScreen`-route terwijl Mijn Pleya de tab schakelt, twee gedragingen voor dezelfde bestemming op hetzelfde platform. Dat pad hoort nu alleen nog bij de sidebar en is buiten scope gelaten in plaats van meegenomen.

<a id="dec-024"></a>

## DEC-024: mobile_scanner 7.4.0, met ring 3 bewust geaccepteerd

**Date:** 2026-08-17
**Status:** accepted
**Context:** De iOS-simulator kon de app niet bouwen op Apple Silicon. `mobile_scanner 5.2.3` trekt GoogleMLKit binnen, en die pods leveren geen arm64-slice voor de simulator; `xcodebuild` meldde daardoor `Unable to find a destination matching the provided destination specifier` voor elk simulatortoestel, met vijf targets in de waarschuwing erboven (GoogleMLKit, MLImage, MLKitBarcodeScanning, MLKitCommon, MLKitVision). Vanaf iOS 18 bestaat er geen x86_64-simulator meer om op terug te vallen. Netto: elke visuele controle van een mobiele wijziging moest naar een fysiek toestel, terwijl juist de mobiele navigatie werd verbouwd ([DEC-023](#dec-023)). De scanner heeft in deze app één call site: `MobileScanner(onDetect:)` in `lib/screens/settings/pleya_share_scan_screen.dart`, dat per gedetecteerde barcode `rawValue` door `PleyaSharePairUri.tryParse` haalt.
**Decision:** Bumpen naar `mobile_scanner 7.4.0`. Die versie heeft de ML Kit-afhankelijkheid op iOS vervangen door Apple's Vision-framework; de podspec sluit alleen nog `i386` uit voor de simulator, dus arm64 bouwt weer. De Dart-API die deze app gebruikt is broncompatibel: `MobileScanner(onDetect:)` en `barcode.rawValue` bestaan onveranderd in 7.x, geverifieerd tegen de actuele documentatie. Het scanscherm is niet aangepast en er komt geen abstractielaag omheen; een bump is geen aanleiding voor een refactor. `scripts/classify_lock_diff.sh` classificeert de wijziging als **ring 3** (`plugin: true`, `nativeDiff: differs`), en die ring wordt hier expliciet geaccepteerd in plaats van weggeredeneerd: de native wijziging *is* de oplossing, niet een neveneffect ervan.
**Consequences:** Het onderscheid dat hier telt: dat de simulator weer bouwt bewijst dat de iOS-build gezond is, en verder niets. Of QR-scannen werkt is daarmee niet aangetoond, want een simulator heeft geen camera en de decoder is precies het onderdeel dat veranderde. Daarom staat er een verplichte smoketest op fysieke hardware in [TESTFLIGHT.md](TESTFLIGHT.md#verplicht-vóór-een-ios-upload-qr-scannen-op-echte-hardware), af te vinken vóór de eerstvolgende iOS-upload: permissie, geldige pair-QR, `rawValue`, onleesbare QR, sluiten en heropenen, en één ronde bij matig licht. Tot die test groen is, is QR-pairing technisch bewezen maar niet release-bewezen. tvOS en macOS vallen buiten de impact: `mobile_scanner` staat alleen in `ios/Podfile.lock`. Bij het opruimen van de oude pods viel nog een tweede ding op dat los van deze bump bestaat: `flutter run` hing op `xattr -r -d com.apple.FinderInfo` over de projectmap zolang `build/` was volgelopen tot 12G, wat als een stille build-hang oogt.
<a id="dec-025"></a>

## DEC-025: De wijziging bepaalt het bewijsniveau, niet de naam van de dependency

**Date:** 2026-08-17
**Status:** accepted
**Context:** Op vrijwel elke laag liep er iets achter: 26 directe Dart-pakketten, 58 pakketten die binnen de huidige constraints al konden opschuiven, zes GitHub Actions die één tot drie majors achterliepen, de tvOS-engine, MPVKit en libass. De oorzaak was geen achterstalligheid maar een gat in het proces. Alleen MPVKit had een controle (`scripts/check_mpvkit_update.sh`); elke andere pin werd pas zichtbaar als iemand er toevallig naar keek, en de laatste vijftien commits op `pubspec.yaml` waren buildnummer-bumps. Wat dit project bijzonder maakt is dat een deel van die pins geen bibliotheken zijn maar binaries. MPVKit is een specifieke mpv/ffmpeg-build, de tvOS-engine is een gepatchte Flutter-engine waarvan een swizzle het toetsenbord draagt ([DEC-019](#dec-019)), en libass draagt de ondertitelstyling. Een verkeerde bump daar geeft geen compilefout maar een stille A/V- of invoerregressie die pas in TestFlight opvalt. Per-pakket-beleid verzinnen schaalt niet: hetzelfde pakket kan de ene keer onschuldig zijn en de andere keer niet.
**Decision:** Het bewijsniveau volgt uit de eigenschappen van de wijziging. Ring 1 (gereedschap, GitHub Actions, aantoonbaar pure Dart-updates) vraagt `scripts/ci_checks.sh` groen plus `flutter test`. Ring 2 (constraints binnen dezelfde major, elke wijziging waarbij gegenereerde code verandert, Dart-runtimegedrag zonder platformlaag) vraagt daarbovenop `scripts/codegen.sh` en een debug-build op minimaal één platform. Ring 3 (elke binaire, native of platformwijziging) vraagt daarbovenop gericht runtimebewijs op echte hardware, per component gekozen. De regel die dit draagt: **de wijziging bepaalt de ring, niet de naam of de locatie van de dependency, en een wijziging promoveert altijd naar de hoogste ring waarvan de risico-eigenschappen van toepassing zijn.** Zelfde pakket, drie uitkomsten: een pure Dart-patch is ring 1, dezelfde patch die de output van `build_runner` verandert is ring 2, en een plugin-patch met gewijzigde native implementatie is ring 3. `scripts/classify_lock_diff.sh` leest die eigenschappen af uit een lockfile-diff en draagt per regel zijn eigen `classificationEvidence`; kan hij een bron niet vinden, dan is de uitkomst UNKNOWN, en UNKNOWN promoveert, want niet kunnen aantonen dat iets veilig is telt hier als niet veilig. `scripts/check_updates.sh` zet elke pin in één rapport met vier statussen (CURRENT, BLOCKED, OUTDATED, UNKNOWN), en `--strict-through-ring N` bepaalt welke ringen een run mogen laten falen. Ring 3 is begrensd op hoogstens één onafhankelijke change-set per releasecyclus, niet op één dependency: een technisch gekoppelde set (een Flutter-SDK-bump samen met de bijpassende tvOS-engine) telt als één set, want los van elkaar zijn ze niet te verifiëren. Een kritieke security-update in een native component mag altijd tussendoor, met ring-3-bewijs maar zonder op de volgende cyclus te wachten.
**Consequences:** De eerste ronde bewees meteen dat de classificatie een heuristiek is en de bewijsstap het echte mechanisme. De classifier zette de vijf pakketten van de analyzer-stack én `rate_limiter` op ring 1; de codegen-controle en de testsuite haalden ze er alle zes uit ([DEC-026](#dec-026) voor de eerste, en `rate_limiter` 1.1.0 omdat het de tijd via `package:clock` leest waardoor de zoekdebounce onder de fake clock van `flutter_test` anders vuurt). Wie de classifier vertrouwt zonder de bewijsstap te draaien, krijgt precies de regressies waar dit beleid tegen bestaat. Een tweede prijs is zichtbaarheid: `check_updates.sh` rapporteert nu permanent een aantal openstaande ring-3-posten (MPVKit 1.0.17, engine `+5`, libass 0.18.3), en dat is de bedoeling. Daarom draait de `dependency-health`-workflow op `--strict-through-ring 1` en niet op een kale `--strict`. Bewust nog geen Renovate of Dependabot: eerst één of twee cycli met dit rapport draaien om te zien welke checks betrouwbaar zijn en waar de onderhoudslast echt zit. `.fvmrc` is de enige bron voor de Flutter-versie geworden; `subosito/flutter-action` leest hetzelfde bestand via `flutter-version-file`, dus de tien losse `flutter-version`-regels in `ci.yml` en `build.yml` zijn weg. `pubspec.yaml` kan die rol niet spelen, want `environment.flutter` is hier een range.

<a id="dec-026"></a>

## DEC-026: De analyzer-stack blijft achter tot bewezen is dat drift zijn relaties houdt

**Date:** 2026-08-17
**Status:** accepted
**Context:** Tijdens de eerste onderhoudsronde onder [DEC-025](#dec-025) bewoog `analyzer` van 10.0.1 naar 10.2.0, `_fe_analyzer_shared` van 93 naar 96, `analyzer_plugin` van 0.14.1 naar 0.14.4 en `dart_code_linter` van 4.0.2 naar 4.2.0. Alle vier kwamen als ring 1 uit `classify_lock_diff.sh`: geen plugin, geen platformcode, pure Dart. `flutter analyze` gaf geen enkele fout of waarschuwing, en de app compileerde. De codegen-controle liet iets anders zien. `lib/database/app_database.g.dart` werd 298 regels korter, en wat eruit verdween was de hele relatie tussen `connections` en `profile_connections`: de `defaultConstraints` met `REFERENCES connections (id) ON DELETE CASCADE`, de `StreamQueryUpdateRules` met de `WritePropagation` die een verwijderde connection naar `profile_connections` doorzet, en de complete `$$ConnectionsTableReferences`-manager met `profileConnectionsRefs`. `drift_dev` bewoog niet mee; het is de nieuwere analyzer die de annotatie niet meer resolvet en er stil niets van maakt. Dat is de gevaarlijkste vorm van kapot: er verdwijnt niets waar iets anders naar verwijst, dus geen typechecker en geen linter ziet het. Wat overblijft is een database die verweesde `profile_connections`-rijen kan houden en streamqueries die na een verwijdering stale blijven. De bisectie is gemeten, niet afgeleid: de build-stack (`build`, `build_config`, `build_daemon`, `built_value`, `source_gen`, `source_helper`, `vm_service`) liet de gegenereerde output ongemoeid, de analyzer-groep reproduceerde het verlies.
**Decision:** De analyzer-stack blijft op de gelockte versies tot het tegendeel bewezen is, en dat besluit is op drie plekken zichtbaar in plaats van alleen hier. `scripts/check_updates.sh` rapporteert de component `analyzer-stack` als **BLOCKED** met deze reden en niet als OUTDATED, want achterlopen is hier de bedoeling en geen achterstand. Dezelfde pakketten staan in `BLOCKED_PACKAGES`, zodat de ring-1-gate van de `dependency-health`-workflow niet permanent rood staat op een keuze. `test/database/drift_relations_test.dart` controleert de gegenereerde output rechtstreeks op de foreign key, de cascade, de writepropagatie en de reference manager; die test vangt de regressie ongeacht via welke route hij binnenkomt, ook als iemand de pin omzeilt. Dit is **geen permanente pin.** Opnieuw upgraden zodra `drift_dev` expliciet compatibiliteit met die analyzer-lijn ondersteunt, óf zodra een gerichte reproductie aantoont dat foreign keys, cascade-relaties en reference managers intact blijven in `app_database.g.dart`. In beide gevallen is `drift_relations_test.dart` groen op de nieuwe versies de meting die de blokkade opheft.
**Consequences:** `dart_code_linter` blijft op 4.0.2 terwijl 4.2.0 er is; het is een dev-dependency, dus de prijs is gemiste lintregels en niet gemist gedrag. De echte kosten zitten in de koppeling: `analyzer` is een transitieve afhankelijkheid van `build_runner`, `drift_dev` en `dart_code_linter`, dus zolang deze blokkade staat kan de generatorgroep als geheel niet zomaar mee. `check_updates.sh` maakt dat expliciet zichtbaar via de regel `dart-lockfile-gekoppeld`: `drift`, `slang`, `sqlite3`, `sqlparser` en `json_annotation` kunnen binnen hun constraint hoger, maar bewegen niet op eigen kracht: `flutter pub upgrade --dry-run` op die vijf meldt "No dependencies would change". Die set is daarmee ring 2 en geen ring 1. Wat hier niet is gedaan: een `dependency_overrides` op `analyzer`. Dat zou de resolutie voor iedereen vastzetten en ook onschuldige upgrades blokkeren, terwijl de bewijsstap uit DEC-025 plus de gegenereerde-outputtest de regressie al vangen op het moment dat hij ontstaat. Een minimale reproductie naar drift upstream sturen is een losse vervolgstap en blokkeert deze onderhoudsronde niet.

<a id="dec-027"></a>

## DEC-027: Een gedokte rail en een schuivende rail vragen een andere hero-onderrand

**Date:** 2026-08-17
**Status:** accepted
**Context:** Op de bibliotheektab liep de samenvatting van de hero over de kop van de eerste posterrij. De onderrand van het tekstblok werd berekend met `TvBrowseRailLayout.firstHubPeekHeight`, de formule van het TV-homescherm. Op dat scherm klopt hij: de rail hangt daar in een `AnimatedSlide` die hem precies op die peek houdt en de rest buiten beeld schuift. De bibliotheektab schuift niets. Daar staat `TvBrowseRail` op `bottom: 0` en meet hij zichzelf op zijn volle `railHeight`, die groter is dan de peek met de focusreserve, de peek van de volgende hub en de onderpadding. Dat verschil is precies de strook waar het rijlabel staat. Doorgerekend op een canvas van 1080 punten met de standaard posterdichtheid: `railHeight` ongeveer 472, `firstHubPeek` ongeveer 411, hero-onderkant op 427, dus bijna 49 punten overlap. De rail tekent daar bovendien een verloop van 0,7 in plaats van een dekkend vlak, dus de twee teksten mengden zichtbaar in plaats van dat de onderste netjes wegviel. Het detailscherm deed het al goed en rekende met `(railHeight - railTopPadding) + gap`, maar die kennis zat in één aanroep en niet in een gedeelde naam.
**Decision:** `TvBrowseRailLayout.heroBottomInsetForDockedRail` staat naast `firstHubPeekHeight`, en beide dartdocs verwijzen naar elkaar met de reden waarom je ze niet mag verwisselen. De naam zegt inset en geen coördinaat, want de waarde hoort in `Positioned.bottom` en nooit in `top`. De bovengrens die een minimale hoogte voor het infoblok reserveerde is vervallen: die kon de onderrand terug de rail in duwen om ruimte voor tekst te maken, wat precies de fout is die hier wordt gerepareerd. Krapte wordt voortaan opgelost door synopsisregels te laten vallen via `TvSpotlightBackground.constrainInfoToAvailableHeight`, een vlag die een scherm expliciet aanzet. Afleiden uit "dit blok heeft geen knoppen" is bewust niet gedaan: dat zou stilzwijgend omslaan zodra de bibliotheekhero er een knop bij krijgt.
**Consequences:** De hero op de bibliotheektab wordt korter dan voorheen, want hij houdt nu de hele rail vrij in plaats van alleen de eerste rij. Op een krap canvas betekent dat minder synopsisregels; op het gemeten tvOS-canvas van 540 punten hoog blijft er één regel over. Dat is geen achteruitgang ten opzichte van de oude situatie, want daar werden drie regels door de `FittedBox` uniform verkleind tot ze over het rijlabel vielen. De `FittedBox` blijft als laatste vangnet staan, zodat overlap structureel onmogelijk is ook als het regelbudget zich vergist. `test/widgets/tv_hero_rail_clearance_test.dart` bewaakt de invariant tegen de echte rail, en één test daarin toont aan dat de peek-formule daadwerkelijk overlap geeft, zodat de assertie aantoonbaar kan falen. Het homescherm en het detailscherm zijn ongemoeid gebleven; wie later een derde scherm met een gedokte rail bouwt, vindt de regel via de helper in plaats van via deze bug.

<a id="dec-028"></a>

## DEC-028: De Apple TV-vergroting gaat van 2,00 naar 1,85, en verder verandert er niets

**Date:** 2026-08-17
**Status:** accepted
**Context:** De tvOS-interface voelde opgeblazen, alsof een UI voor een lage resolutie werd uitgerekt. De meting legde uit waarom. `_AppleTvScale` in `lib/main.dart` halveert sinds de eerste import de gerapporteerde logische maat en schaalt de gerenderde uitvoer met factor twee terug omhoog, met een commentaar dat uitlegt dat het oppervlak van tvOS anders even fijn is als dat van een grote telefoon. Het canvas is daardoor 960x540, gemeten met een tijdelijke logregel en onafhankelijk bevestigd op de schermafdruk: de icoonbadge van 36 logische punten meet 138 fysieke pixels, dus dpr 4 op een 4K-toestel. `TvLayoutConstants.scaleForHeight` is `(height / 1080).clamp(0.85, 1.35)`, dus bij 540 komt daar 0,5 uit en tilt de clamp dat naar 0,85. Netto wordt alles 1,7 keer zo groot getekend als het ontwerpdoel. Dat verklaart ook waarom gedeelde chrome zo groot aanvoelt terwijl de fonts dat niet zijn: een settings-rij is 81 punten hoog met een titel van 13 punten, en de hele instellingen-stack heeft geen tv-tak voor maatvoering. Een globale `Transform.scale` zou je normaal afraden, maar dit mechanisme draagt de tv-interface al jaren, hittesten lopen er al doorheen, en de vraag is dus niet of we een schaalhack introduceren maar of de bestaande te agressief staat.
**Decision:** `_AppleTvScale._scale` gaat naar 1,85, waarmee het canvas 1038x584 wordt. Verder verandert er niets in deze ronde. De rijhoogtes, de bibliotheekkop, de railmaten en `FocusTheme.focusScale` halen hun ruimte uit dezelfde marge die deze wijziging al vrijmaakt, dus samen uitgevoerd zou je twee keer verkleinen zonder te weten welke ingreep het effect gaf. De clamp in `scaleForHeight` blijft ook staan: bij 584 punten blijft die actief, dus die factor blijft een constante van 0,85 en geen tweede schaalmechanisme dat meebeweegt. Eerst één dimensie tegelijk.
**Consequences:** De keuze is vergeleken op dezelfde simulator tegen 2,00 en 1,90, op Home, Libraries Aanbevolen en Instellingen. Instellingen toont zes rijen waar er vijf pasten, de posterrij op Libraries krijgt er ongeveer een kaart bij, en op het homescherm valt het bijschrift onder de verder-kijken-poster niet meer tegen de schermrand. Het verschil tussen 1,90 en 1,85 is op rijniveau klein; de stap die telt zit tussen 2,00 en de rest. Wat deze meting niet dekt: het oordeel op kijkafstand, want de simulator staat op een bureau, en de bevestiging dat een echt toestel dezelfde 960x540 rapporteert. Dat laatste volgt uit de code, met dpr 2 op een 1080p-toestel en dpr 4 op een 4K-toestel, maar het is een afleiding en geen meting op hardware. Het risico dat hierbij hoort is dat elke plek die een vaste hoogte tegen een schermfractie afzet nu anders uitvalt: de bibliotheekhero is daar het bekendste voorbeeld van en die is in dezelfde ronde gerepareerd en getest, maar dialogen met een vaste maximumhoogte, sheets en de alpha-sprongbalk met zijn `viewportHeight * 0.25` verdienen aandacht in de deviceronde. Tekstoverloop is het tweede risico: meer logische ruimte betekent smallere tekst in verhouding tot knoppen met een vaste breedte, dus de vertalingen met de langste labels zijn de beste steekproef.

<a id="dec-029"></a>

## DEC-029: Een eigen `xattr` op PATH tijdens de release, in plaats van Flutter's recursie over de hele repo

**Date:** 2026-08-18
**Status:** accepted
**Context:** De iOS-lane van de release van 18 augustus stond 63 minuten stil voordat `xcodebuild` ook maar begon. De oorzaak zit in `flutter build ios` zelf. `buildXcodeProject` roept op `packages/flutter_tools/lib/src/ios/mac.dart:199` `removeExtendedAttributes(app.project.parent.directory, ...)` aan, dus met de héle projectroot, en die functie doet per attribuut een volledige recursie: eerst `xattr -r -d com.apple.FinderInfo <root>`, daarna hetzelfde voor `com.apple.provenance`. `--config-only` ontsnapt er niet aan, want die return staat op regel 353, ruim na de aanroep. De repo telt 51090 bestanden, waarvan 28360 in `build/`, 5858 in `website/node_modules` en 1113 in `.git`, en staat op een externe USB-APFS-schijf waar elke `removexattr` een schrijftransactie met USB-latency is. Uit de log van die run: de `FinderInfo`-pass liep van 11:52:16 tot 12:31:47, dus 21 bestanden per seconde, ruim veertig minuten per attribuut. Het proces gebruikte daarbij 0,9 seconde CPU in drie kwartier, dus het wacht op de schijf en niet op rekenkracht. Twee metingen tijdens het onderzoek zetten het werk verder in perspectief: `com.apple.provenance` is kernel-beschermd en laat zich in userspace helemaal niet verwijderen (`xattr -d` geeft 0 en het attribuut blijft staan), en in een steekproef van 200 bestanden in `lib/` droeg geen enkel bestand een van beide attributen. De tweede pass van veertig minuten kan dus per definitie niets uitrichten. Alleen iOS betaalt dit: `tvos_beta` draait geen `flutter build` en `macos_beta` loopt via `build_macos.dart`, dat de functie niet aanroept. Dat het op alle drie de lanes leek te slaan komt doordat `beta` met iOS begint en er altijd op bleef staan.
**Decision:** `scripts/xattr-fast/xattr` komt tijdens een release vooraan in `PATH`. Die onderschept uitsluitend het patroon `-r -d <attr> <map>` en voert het parallel uit met `find -print0` en `xargs -0 -P`; elke andere aanroep gaat via `exec` ongewijzigd naar `/usr/bin/xattr`, inclusief Flutter's eigen `xattr -w com.apple.xcode.CreatedByBuildSystem`. Overgeslagen worden `.git`, `node_modules`, `.dart_tool` en `.fvm`, omdat die nooit in een ondertekende bundel terechtkomen; `build/` juist niet, want dat is bouwuitvoer die er wél in belandt. Het aantal workers staat op twaalf en is instelbaar met `PLEYA_XATTR_JOBS`. `PLEYA_XATTR_FAST=0` schakelt alles uit en geeft het kale gedrag van Flutter terug. Het alternatief van `flutter clean` vooraf, jarenlang de noodgreep, verdwijnt naar een expliciete `--clean`-vlag: dat verkleinde de boom wel, maar kostte een volledige hercompilatie en loste de oorzaak niet op.
**Consequences:** De shim geeft geen blinde `exit 0`. Dat kan ook niet op de exitcode gebaseerd worden: `xattr -d` faalt op elk bestand dat het attribuut niet heeft, en BSD-`xargs` op macOS geeft daarvoor 1 terug waar GNU-`xargs` 123 gebruikt, dus die code betekent hier niets. De beslissing valt op de inhoud van stderr, waar `No such xattr` en `No such file` normaal zijn en al het andere exitcode 2 oplevert. De patronen zijn bewust niet verankerd en lege regels vallen weg, omdat twaalf workers naar dezelfde stderr schrijven en meldingen daardoor gesplitst raken: op 702 meldingen leverde dat twintig losse newlines op. `scripts/xattr-fast/selftest.sh` bewaakt doorgeven, recursief verwijderen over meerdere `xargs`-batches, namen met spaties, quotes en unicode, symlinkgedrag gelijk aan het origineel, het prune-contract in beide richtingen, en dat echte fouten zichtbaar blijven. `scripts/xattr-fast/benchmark.sh` meet het aantal workers, maar meet warm: de bestanden worden vlak voor de meting aangemaakt, en `purge` vereist root, dus het echte knelpunt van koude metadata over USB valt er niet mee na te bootsen. Dat script haalde serieel ruim 3600 bestanden per seconde tegen 21 in productie, dus gebruik het om te zien of meer workers nog iets opleveren en niet om de winst te voorspellen. Een koude A/B op twee vergelijkbare, onaangeroerde repo-bomen ging van 145 naar 507 bestanden per seconde. Het onderhoudsrisico is dat dit een lokale ingreep is rond een keuze van Flutter zelf: verandert het aanroeppatroon bij een SDK-bump, dan valt de shim stil terug op doorgeven en is de traagheid terug zonder dat iemand het merkt. Daarom schrijft de shim bij elke onderschepping naar `PLEYA_XATTR_MARKER` en rapporteert `scripts/testflight_release.sh` dat na afloop, met een waarschuwing als de teller op nul staat. **Controleer na elke Flutter-SDK-upgrade of `mac.dart` nog hetzelfde `xattr -r -d <attr> <map>`-contract gebruikt**, en of de marker na een iOS-build nog twee regels bevat.
## DEC-030: Go is de serverruntime voor Pleya Server

**Date:** 2026-08-18
**Status:** accepted
**Context:** Pleya Server moet een bibliotheek scannen, honderden gelijktijdige range-requests dragen en later ffmpeg-kindprocessen superviseren, op een NAS met vier trage cores. Er draait al Go in dit project: `server/` is de relay achter `ice.pleya.app`. Dart zou het ook kunnen en `share_server/` bewijst dat, maar dan met een tweede runtime die naast de app-toolchain onderhouden moet worden op een platform waar hij verder niets doet.
**Decision:** Go, met de standaardbibliotheek als uitgangspunt voor de HTTP-laag. PS-0 heeft dit al waargemaakt: één statische binary van 10,6 MiB residentgeheugen idle, waar de vergelijkbare Plex-container 1,5 GiB gebruikt. De versie is gepind op 1.26.6 en de runtimebasis op Debian bookworm, zodat de gepinde ffmpeg uit hoofdstuk 22 er later op past.
**Consequences:** Eén taal erbij in de repo, naast Dart en de native platformcode. Geen gedeelde code met `server/` of `share_server/`; die blijven aparte producten met een eigen levensduur. De toolchain draait via `pleya_server/scripts/go-tool.sh` in een container, zodat er geen Go op de ontwikkelmachine hoeft te staan.

## DEC-031: Pleya Share en Pleya Server blijven twee producten met één protocolvocabulaire

**Date:** 2026-08-18
**Status:** accepted
**Context:** `share_server/` deelt een map met een gast en Pleya Server is een mediaserver voor een huishouden. Ze lijken op elkaar in wat ze over de lijn sturen en verschillen fundamenteel in vertrouwensmodel, levensduur en beheer. Er samen één runtime van maken zou het strengste model van beide aan het lichtste opdringen.
**Decision:** Twee runtimes, één specificatie. Het protocol draagt in `GET /pleya/v1/info` een `profile` met de waarden `minimal` en `full`. Pleya Server is `full`. Het overzetten van `share_server` op het `minimal`-profiel is optioneel en geen voorwaarde voor v1.
**Consequences:** Een client die het protocol spreekt kan later beide bedienen zonder tweede implementatie. `share_server` blijft tot dat moment op zijn eigen protocol, inclusief de fout die DEC-034 beschrijft.

## DEC-032: eigen identiteiten, los van locatie en los van externe ids

**Date:** 2026-08-18
**Status:** accepted
**Context:** Plex maakt een dubbele entry wanneer een bestand verhuist, omdat de identiteit aan het pad hangt. Pleya's eigen `share_server` gaat verder: daar *is* het item-id het absolute pad, base64url-gecodeerd (`lib/services/pleya_share/pleya_share_protocol.dart`). Beide vormen koppelen identiteit aan iets dat verandert.
**Decision:** Interne ids zijn UUIDv7. De tijdsprefix maakt ze sorteerbaar op aanmaakmoment, wat de index-locality op grote tabellen beter maakt dan een willekeurige v4, en een UUID is uitdeelbaar zonder rondgang naar de database. Een pad is nooit een identiteit. `ratingKey`, een TMDB-id of welk extern id dan ook wordt nooit primaire sleutel; die leven in `external_ids` als herkenningsmiddel.
**Consequences:** Een verhuisd bestand behoudt zijn item-id, zijn kijkstatus en zijn metadata, omdat alleen de `media_files`-rij verandert. Voor de client zijn ids ondoorzichtige strings waar niets uit afgeleid mag worden; dat staat als eis in het protocol.

## DEC-033: Postgres is de enige verplichte infrastructuurdependency voor v1, inclusief de jobwachtrij

**Date:** 2026-08-18
**Status:** accepted
**Context:** Een scanresultaat en de vervolgjob die eruit voortkomt horen bij elkaar. Staan ze in twee systemen, dan zijn "de scan is klaar" en "de metadata-job staat klaar" twee schrijfacties die kunnen divergeren. Een tweede component op een NAS is bovendien een tweede ding dat kan omvallen en bijgewerkt moet worden.
**Decision:** Catalogus, kijkstatus, metadata-kandidaten en de jobwachtrij staan in dezelfde Postgres. Geen Redis en geen NATS in v1; websocket-fan-out gaat later over `LISTEN/NOTIFY`. PS-0 heeft de keuze waargemaakt op de doelhardware: PostgreSQL 18.6 draait op DSM 7.3.2 met kernel 4.4.302 en cgroups v1, en gebruikt idle 27,3 MiB.
**Consequences:** Eén transactie kan een scanresultaat en zijn vervolgjob atomair wegschrijven. Een pooler in transaction mode mag er niet tussen, want die breekt `LISTEN/NOTIFY`. Welke jobbibliotheek precies wordt bij de start van PS-2 vastgesteld tegen actuele documentatie; River is de kandidaat. Externe transcode-workers in fase 13 mogen een ander schedulingmechanisme krijgen; die keuze staat open.

## DEC-034: het protocol is de grens, dus eigen wire-types

**Date:** 2026-08-18
**Status:** accepted
**Context:** Pleya Share serveert de freezed `MediaItem` letterlijk als JSON op `/library` (`lib/services/pleya_share/pleya_share_protocol.dart:14`, `share_server/lib/src/server.dart:330-336`). Server en client zitten daarmee vast aan hetzelfde Dart-model: een veldwijziging in de app is een protocolwijziging, en de wire-vorm draagt een union-discriminator plus Plex-woorden als `viewOffsetMs` en `viewCount`.
**Decision:** Wire-types en domeintypes zijn twee dingen met een expliciete mapper ertussen. Er gaat nooit een freezed model over de lijn, ook niet als de vorm toevallig lijkt. Veldnamen zijn backend-neutraal en snake_case: `position_ms`, `episode_count`, `watched_episode_count`, `play_count`. Bij dit besluit hoort dat `capabilities` leidend is boven `feature_level`, en dat elke fase alleen het oppervlak specificeert dat hij zelf introduceert.
**Consequences:** Eén mapper extra aan beide kanten, en dat is de prijs. `docs/pleya-protocol/v1/openapi.yaml` is contractueel leidend en 25 fixtures toetsen beide implementaties tegen dezelfde verzameling, zodat geen van beide kanten kan afdrijven zonder dat een test rood wordt. De bestaande fout in Pleya Share blijft staan als backlogitem en wordt niet in deze ronde gerepareerd.

## DEC-035: device-capabilities horen in de client, het afspeelplan op de server

**Date:** 2026-08-18
**Status:** accepted
**Context:** De client stelt vandaag geen enkele device-capability vast. `plex_client.dart:3072-3110` en `jellyfin_client/parts/playback.dart:504-543` sturen allebei een hardgecodeerde constante, identiek op een Apple TV 4K en een oude tablet. Tegelijk is de server de enige die de bestanden en zijn eigen belasting kent.
**Decision:** De client is de bron van scherm, uitgang, decoder en verbinding. De server stelt het plan op. Het plan is een aanvraag met een antwoord en een reden, geen bevel in één richting: een client mag een plan weigeren en om een alternatief vragen, en de server mag een plan intrekken als zijn belasting verandert. De planner filtert op harde beperkingen en scoort daarna op zachte voorkeuren. Een reden is een domeincode met parameters en nooit een vertaalsleutel van de client.
**Consequences:** Fase 5 staat los van Pleya Server en verbetert Plex en Jellyfin ook, wat hem zelfstandig waardevol maakt. Het protocoloppervlak hiervoor wordt in PS-6 vastgelegd en staat bewust niet in v1 feature level 1; PS-4 levert direct play zonder enige capability-payload.

## DEC-036: direct play met HTTP-range is de standaard, remux en transcode zijn uitzonderingen

**Date:** 2026-08-18
**Status:** accepted
**Context:** Verreweg de meeste bestanden in een huishoudelijke bibliotheek zijn afspeelbaar zoals ze zijn. Een architectuur die met transcoding begint bouwt de duurste weg als hoofdweg, op hardware die er het minst geschikt voor is.
**Decision:** `GET /pleya/v1/stream/{version_id}` met volledige range-ondersteuning is het hoofdpad. Geen sessie, geen state, geen opruimwerk. Eén bereik per aanvraag; een aanvraag met meerdere bereiken krijgt het volledige bestand als `200` in plaats van een `416`, want dat is de toegestane terugval en houdt een speler die het toch probeert aan de praat. Remux en transcode krijgen wel een sessie met een levenscyclus en een watchdog. fMP4 en HLS op het transcode-pad, geen DASH.
**Consequences:** PS-4 kan afspelen leveren zonder dat er een transcoder bestaat, en een bestand dat het toestel niet aankan faalt daar zichtbaar met een duidelijke melding. Dat is de bedoeling en geen gat. De `ETag`-belofte die bij range hoort is zwaarder dan hij lijkt en heeft een eigen poort gekregen; zie `docs/pleya-server-gates.md`.

## DEC-037: Pleya Server bouwt geen eigen NAT-traversal en geen relay

**Date:** 2026-08-18
**Status:** accepted; voor het thuisnetwerk bewust afgeweken op 12 november 2026 door DEC-211 (TLS-listener thuisnetwerk), onderaan dit bestand: de binary mag op een tweede, optionele listener TLS termineren met een certificaat dat buiten de binary wordt aangevraagd. Wat blijft gelden: geen NAT-traversal, geen relay en geen certificaatuitgifte in de binary, correct gedrag achter een omgekeerde proxy en de S24-recepten.
**Context:** Plex lost bereikbaarheid buiten het huis op met UPnP, een eigen certificaatdienst en een relay, en dat is een aanzienlijk deel van zijn complexiteit. Pleya heeft al een werkend patroon voor precies dit probleem: `ice.pleya.app` draait achter een Cloudflare Tunnel zonder één inkomende poort (DEC-014).
**Decision:** De binary bevat geen NAT-traversal, geen relay en geen certificaatuitgifte. Hij werkt correct achter HTTPS en achter een omgekeerde proxy: hij vertrouwt `X-Forwarded-For` en `X-Forwarded-Proto` alleen van geconfigureerde proxy-adressen, bouwt absolute URL's op de externe hostnaam, ondersteunt mounten op een subpad, en levert range-verkeer zonder pre-buffering. Hoe die proxy tot stand komt is een deploymentrecept en staat in de documentatie, niet in de binary.
**Consequences:** PS-0 bindt daarom bewust op `127.0.0.1` van de NAS; openstellen gebeurt in de fase waarin de authenticatiegrens bestaat. Een huishouden achter CGNAT dat geen tunnel kan opzetten valt buiten wat de binary oplost, en dat is een bewuste grens die in de replacement matrix als zodanig staat.

## DEC-038: wat v1 compatibel houdt, per richting en per enum

**Date:** 2026-08-18
**Status:** accepted
**Context:** De vier regels uit hoofdstuk 3 van de protocolspecificatie openden met "een veld toevoegen is toegestaan". Die zin dekt twee gevallen niet. Een veld dat in een antwoord bij komt is onschuldig; een veld dat in een aanvraag verplicht wordt breekt elke bestaande client, en omdat elk verzoekschema `additionalProperties: false` draagt wijst een server een nieuw optioneel aanvraagveld af in plaats van het te negeren. Over enums zei de regel niets, terwijl een extra waarde precies de clients breekt die de gesloten lijst serieus namen en er een keuze zonder restgeval op bouwden.
**Decision:** Hoofdstuk 3 telt zes regels. Toevoegen mag in een antwoord, niet als verplichting in een aanvraag; een nieuw optioneel aanvraagveld gaat er pas in nadat `capabilities` of `feature_level` zegt dat de server het kent. Een nieuwe enum-waarde is alleen toegestaan waar het veld unknown-safe is. Vier velden zijn dat, elk met de vastgelegde terugval dat een client de onbekende waarde overslaat: `auth.methods[]`, `Library.kind`, `Item.kind` en `SubtitleStream.format`. De rest is gesloten, inclusief `profile` en de enums in een aanvraag. `openapi.yaml` draagt de eigenschap per veld als `x-unknown-safe` en `scripts/check_protocol.sh` weigert een enum zonder markering.
**Consequences:** Een nieuw enum-veld kan de keuze niet stilzwijgend erven: het document valideert pas nadat iemand `true` of `false` heeft opgeschreven. De vier unknown-safe velden kosten aan clientkant een restgeval dat er anders niet was, en dat is de prijs voor het later kunnen toevoegen van een bibliotheeksoort, een itemsoort, een ondertitelformaat of een authenticatiemethode zonder v2. Een derde `profile` is een feature level erbij en geen waarde erbij.

## DEC-039: hoe de bootstrap-auth-state bewaard wordt, niet alleen welke

**Date:** 2026-08-18
**Status:** accepted
**Context:** Hoofdstuk 6.5 somde uitputtend op welke persistente auth-state PS-2 mag hebben, en dat sloot de drift naar een `users`- of `sessions`-tabel af. Het zei niets over de vorm waarin die state opgeslagen wordt, terwijl juist dat na PS-2 alleen met een migratie te wijzigen is. Rotatie met hergebruikdetectie is bijvoorbeeld niets waard wanneer het bruikbare refreshtoken zelf in de database staat.
**Decision:** Vier eigenschappen liggen vast in 6.5. De setupcode is kortlevend en eenmalig en staat persistent niet leesbaar opgeslagen. Een refreshtoken is een ondoorzichtig geheim dat de server niet bewaart: in de database staat een identificatie die er niet naar terug te rekenen is, met vervalmoment en ingetrokken-vlag. De Argon2id-parameters van een bestaande hash staan in de hash zelf, dus verifiëren hangt niet van de configuratie af; de configuratie noemt alleen wat er voor een nieuwe hash geldt, en een verhoging leidt bij de eerstvolgende geslaagde login tot herhashen. De ondertekensleutel leeft alleen in de eigen persistente `/data` met restrictieve rechten, niet in Postgres en niet in Git.
**Consequences:** Een databasedump levert geen bruikbaar token en geen bruikbare setupcode op. Geen van de vier voegt een categorie persistente state toe, dus de grens uit 6.5 blijft staan. Hoofdstuk 16.3 van het architectuurdocument is bijgetrokken: dat zei dat de Argon2id-parameters in de configuratie staan, wat klopt voor een nieuwe hash en niet voor het verifiëren van een bestaande.

## DEC-040: grouping key en identiteit zijn twee dingen in het catalogusschema

**Date:** 2026-08-19
**Status:** accepted
**Context:** Hoofdstuk 7.2 van de architectuur waarschuwt dat het door elkaar lopen van detectie en identiteit de bron is van stille datacorruptie, maar het schema moest allebei dragen. Een scanner die een nieuw bestand tegenkomt heeft een sleutel nodig om te bepalen bij welk bestaand item het hoort, en die sleutel kan alleen uit het pad komen. Tegelijk mag een pad nooit een identiteit zijn, want dan verliest een verhuisd bestand zijn kijkstatus.
**Decision:** `media_items` en `media_versions` dragen een kolom `grouping_key`, uniek per (bibliotheek, ouder, soort). Hij doet precies één ding: een **nieuw gevonden** bestand aan een bestaand item hangen. Een bestand dat al bekend is komt er nooit langs, want dat wordt een laag eerder herkend aan zijn inode of aan zijn scan-signature en houdt dan zijn `media_files.id`, en daarmee zijn versie en zijn item. De kolom heet bewust niet `identity_key`. Weergavevelden (titel, sorteertitel, jaar, index) worden bij een treffer wél bijgewerkt: de sleutel is uit de titel afgeleid, dus een titel die wezenlijk verandert levert een andere sleutel op en daarmee een ander item; wat er langskomt zijn hoofdletters en leestekens, en dan wint de nieuwste schrijfwijze. `added_at` blijft staan.
**Consequences:** Een hernoeming behoudt het item-id, ook wanneer de nieuwe naam een andere grouping key zou opleveren, omdat de hernoeming eerder wordt herkend dan de sleutel wordt berekend. Een bestand dat verdwijnt en later onder een andere naam terugkomt krijgt wel een nieuw item, want dan is er geen inode en geen signature meer om aan vast te houden. Dat is de grens van wat PS-2 kan beloven; sterker bewijs is de content fingerprint uit 7.2, en die is nullable en wordt in deze fase niet berekend.

## DEC-041: één bestandstabel voor media, ondertitels en artwork

**Date:** 2026-08-19
**Status:** accepted
**Context:** De testbibliotheek telt 2601 videobestanden, 5578 losse `.srt`-bestanden en 2923 `.jpg`-bestanden. Die sidecars hebben exact dezelfde goedkope verandersdetectie nodig als de media zelf: zonder dat wordt elk ondertitelbestand elke ronde opnieuw gelezen. Het ER-diagram in hoofdstuk 7.1 kent alleen `MEDIA_FILE` als bestand.
**Decision:** `media_files` draagt elk pad dat de scanner volgt, met een kolom `role` die `media`, `subtitle` of `artwork` onderscheidt. Media en ondertitels hangen aan een versie, artwork aan een item. Beide verwijzingen zijn nullable, want een net ontdekt bestand hangt nergens aan en een sidecar waarvan de media nog niet gescand was ook niet; dat is een tussenstand en geen fout. Er komt geen aparte `artwork`-tabel in PS-2: een `artwork_id` op de lijn is de id van zo'n rij. De `artwork`-tabel uit hoofdstuk 17.2 gaat over providerdownloads en afgeleide formaten, en hoort bij PS-7.
**Consequences:** De scannerlus is uniform over elk pad op schijf, en de drie lagen uit 7.3 gelden voor sidecars net zo goed als voor media. `GET /artwork/{id}` levert het origineel; de `width`-parameter wordt gelezen en levert de dichtstbijzijnde beschikbare maat, en zolang er één maat is, is dat die. Schalen en cachen komt in PS-7, samen met de providers die de andere maten aanleveren.

## DEC-042: eigen jobtabel, niet River, en dat beantwoordt de open vraag niet

**Date:** 2026-08-19
**Status:** accepted
**Context:** Hoofdstuk 17.1 legt de eigenschap vast en niet de bibliotheek: duurzame jobs met retries en zichtbaarheid, in dezelfde database, zonder tweede infrastructuurcomponent. River werd als voor de hand liggende kandidaat genoemd, maar de keuze stond expliciet open.
**Decision:** PS-2 krijgt een eigen `jobs`-tabel met `FOR UPDATE SKIP LOCKED`, exponentiële backoff met een dak, en een dedupe key die uniek is zolang een job wacht of loopt. Reden: er is één soort werk (een bibliotheek scannen) in één proces, en dat is ongeveer tweehonderd regels zonder dependency. River brengt zijn eigen migratieframework en schemaversionering mee voor een vraagstuk dat er nog niet is.
**Consequences:** Dit is geen antwoord op de open vraag uit 17.1, en het presenteert zich ook niet zo. Overstappen op River blijft een migratie, en de eigenschappen die 17.1 vastlegt zijn intussen waar. De runner zet bij het opstarten alle jobs die als lopend geregistreerd staan terug in de wachtrij; dat gaat uit van één serverinstantie, wat is wat compose neerzet. Met meerdere instanties hoort daar een lease omheen, en dat is dan de wijziging die die stap vraagt.

## DEC-043: de inodebetrouwbaarheid staat per root in de database, en wordt gemeten en niet aangenomen

**Date:** 2026-08-19
**Status:** accepted
**Context:** PS-0 gaf een openstaande meting door: de bibliotheek staat op deze NAS over twee bestandssystemen, btrfs op `/volume1` en `fuseblk.ntfs` op de USB-schijf, en of de goedkope laag uit hoofdstuk 7.3 daar op stabiele inodes kan bouwen was niet gemeten. Het risico dat de fase zelf benoemt is dat inode-hergebruik die laag misleidt.
**Decision:** `storage_locations` draagt `inode_trusted` en `inode_trust_source` per root. De default volgt uit het bestandssysteemtype met een korte lijst waarvan bekend is dat een inode een bestand blijft aanwijzen (btrfs, ext2/3/4, xfs, zfs, apfs, tmpfs, overlay); alles daarbuiten wordt niet vertrouwd. `PLEYA_SERVER_INODE_TRUST` kan het per root overrulen. Op een root zonder vertrouwde inodes draait laag 2 voor elk bestand, elke ronde, en dient de scan-signature daar tegelijk als terugval voor hernoemdetectie: een nieuw pad met de signature van een verdwenen pad is dezelfde rij, mits precies één verdwenen bestand die signature draagt. De scanner rapporteert per ronde per root hoeveel bestanden een inode droegen, hoeveel daarvan uniek waren, en hoe vaak een bekend pad een andere inode had dan de vorige ronde.
**Consequences:** De meting verandert de instelling niet automatisch. Een root op vertrouwen zetten is een besluit en geen bijproduct van een gunstige ronde, want de kosten van verkeerd vertrouwen zijn een bestand dat stil aan het verkeerde item hangt en de kosten van onterecht wantrouwen zijn een hash per bestand per ronde. Op een niet-vertrouwde root leest elke ronde twee megabyte per bestand; bij elfduizend bestanden is dat ruwweg tweeëntwintig gigabyte, en dat is de prijs die de meting moet rechtvaardigen of wegnemen.

<a id="dec-044"></a>

## DEC-044: Debians ffmpeg blijft in de image, en PS-8 is het herzieningsmoment

**Date:** 2026-08-19
**Status:** accepted
**Context:** PS-2 zette ffprobe in de runtime-image en die groeide daarvan van 81 MB naar 543 MB, gemeten met `du -sx /` in de amd64-image, de architectuur van de NAS. Van die groei is 459 MB gedeelde bibliotheken, en 159 MB daarvan is Mesa, LLVM, z3 en de DRI-drivers. Pleya raakt die 159 MB nergens aan. Ze komen mee via een keten die van begin tot eind uit harde `Depends` bestaat, dus `--no-install-recommends` verandert er niets aan: `ffprobe → libavdevice59 → libgl1 → libglx0 → libglx-mesa0 → libgl1-mesa-dri → libLLVM-15 + libz3`. `libavdevice` is de component voor opname- en weergaveapparaten, webcams en schermopname; een mediaserver gebruikt hem niet, ook niet bij het transcoderen in PS-8. Debian linkt hem toch mee in `ffprobe`.
**Decision:** Debians `ffmpeg` blijft, op de exacte versie gepind. Zelf bouwen met `--disable-avdevice` zou ongeveer 380 MB opleveren en is scope-neutraal, want avdevice is geen codec en geen formaat, maar het verlegt de CVE-bewaking van Debian naar ons op een project dat al pins bijhoudt voor MPVKit, de Flutter-SDK, de analyzer-stack en zes Docker-digests. Alleen decoderen zou rond 150 MB uitkomen, en dat is de verkeerde volgorde: welke encoders en welke hardwareversnelling erin horen volgt uit PS-6 en PS-8, en dat nu vastleggen is de extensie vooruit bouwen. Het herzieningsmoment is PS-8, dat de ffmpeg-bouw hoe dan ook aanraakt voor QuickSync op de UHD 600; daar is de encoderset bekend en kost `--disable-avdevice` meenemen bijna niets extra.
**Consequences:** 543 MB is een zichtbare post en geen probleem op een NAS met 2,6 TB vrij. De aptlaag is gecachet, dus een codewijziging bouwt alleen de Go-laag opnieuw; dat duurde bij de tweede uitrol seconden. Wie bij PS-8 aan de ffmpeg-bouw komt hoeft niet opnieuw uit te zoeken waar die 159 MB vandaan komt: de keten staat hierboven. Een statische build van derden meeleveren blijft een aparte afweging met een bronaanbod eraan vast, en die is hiermee niet genomen.

## DEC-045: zoeken levert standaard films, series en afleveringen, geen seizoenen

**Date:** 2026-08-19
**Status:** accepted
**Context:** De bibliotheek op de NAS telt 465 films, 95 series, 397 seizoenen en 6.343 afleveringen. Een seizoen heet `Season 3`, dus zijn titel draagt niets van wat iemand intypt: hij matcht alleen op zoektermen die toevallig in het woord `Season` zitten, en dan komen er 396 tegelijk. Gemeten op de echte data levert `season` 5 bruikbare treffers naast 396 seizoenen, `sea` 24 naast 396, en `on` 1.169 naast 396; `matrix` en `breaking` raken er geen. Met een paginagrootte van 100 zijn dat vier pagina's ruis voordat er iets bruikbaars verschijnt. Hoofdstuk 10 laat dit toe, want het zegt niet welke soorten er zonder `kind` in zitten, en `kind` accepteert één waarde en geen lijst, dus een client kan niet om "alles behalve seizoenen" vragen. De standaard van de server is de enige knop die er is.
**Decision:** Zonder `kind` levert `GET /pleya/v1/search` items van soort `movie`, `show` en `episode`. Afleveringen blijven erin, want een aflevering heeft een echte titel waar iemand op zoekt. Seizoenen komen terug zodra er met `kind=season` om gevraagd wordt, en staan verder in `/items/{id}/children`. Dat is wat Plex en Jellyfin ook doen. De zes compatibiliteitsregels uit hoofdstuk 3 van de specificatie zijn erop toegepast: er komt geen veld bij en er gaat er geen weg, `kind` behoudt zijn betekenis en blijft optioneel, `ItemKind` krijgt geen nieuwe waarde, en er is geen aanvraagbody. Wat er verandert is de standaardverzameling, en die was nergens vastgelegd; de wijziging vult een stilte in de specificatie in plaats van een afspraak te breken.
**Consequences:** Hoofdstuk 10 en de `description` van `/search` in `openapi.yaml` zeggen nu welke soorten de standaard levert, dus de stilte is dicht. Het raakt alleen beschrijvende tekst en geen schema, dus `check_protocol.sh` blijft groen zonder nieuwe fixture. Er is nog geen client die tegen het oude gedrag bouwt, want PS-3 is niet begonnen; later zou dit een gedragswijziging voor bestaande clients zijn geweest. Wil een client alsnog alles inclusief seizoenen in één zoekopdracht, dan is dat een protocolwijziging: `kind` zou een lijst moeten worden, en dat is een aanvraagparameter verruimen en geen nieuw veld. Geverifieerd tegen de draaiende container op de DS920+, geauthenticeerd: `GET /search?q=sea` levert 24 treffers (23 `episode`, 1 `show`) en geen enkel seizoen, `GET /search?q=sea&kind=season` levert de eerste pagina van 100 seizoenen, en dezelfde aanvraag zonder token geeft `401` tegen `200` met token.

## DEC-046: Pleya Web is een protocolclient, en co-distributie geeft geen extra rechten

**Date:** 2026-08-19
**Status:** accepted
**Context:** PS-3W levert een webclient die in dezelfde binary zit als de API: de SvelteKit-bundel gaat via `//go:embed` mee en wordt op `/` geserveerd, naast `/pleya/v1`. Dat maakt twee kortere wegen technisch triviaal die bij de Flutter-client onmogelijk zijn. Een query rechtstreeks op Postgres omdat het beheerendpoint nog niet bestaat kost één import, want het proces heeft de verbinding al. Een `/internal/`-route naast het protocol kost één regel in `routes()`, want de mux is dezelfde. Beide zijn aantrekkelijk juist op het moment dat het protocol een gat heeft, en dat is precies waar G6 en G7 vandaag staan: bibliotheekbeheer, scans, jobs, back-up en restore hebben geen endpoint. De architectuur zegt wel dat het protocol de grens is (DEC-034), maar niet dat samen uitgeleverd worden daar geen uitzondering op maakt.
**Decision:** Pleya Web is een Pleya Protocol-client die toevallig samen met Pleya Server wordt gedistribueerd. Samen uitgeleverd worden geeft geen recht op private API's, databasetoegang of serverinterne contracten. Wat een gebruiker of beheerder in Pleya Web ziet, ziet hij via `/pleya/v1`, en dus kan de Flutter-client het morgen ook. Ontbreekt het endpoint, dan is dat een protocolvraag met een fase eraan vast, geen reden voor een kortere weg. De Roadmap Drift Check van PS-3W toetst hierop.
**Consequences:** Beheer blijft een producteigenschap in plaats van een eigenschap van één client, en dat is de voorwaarde onder besluit 7 van het PS-3W-onderzoek: de capability hoort in `/pleya/v1` en Pleya Web wordt de primaire beheerinterface, niet de plek waar de capability gaat wonen. Het kost snelheid op de korte termijn, want een beheerscherm kan niet vooruit op een endpoint dat er nog niet is, en dat is de bedoeling: zonder deze regel zou PS-3W de beheerendpoints uit G6 en G7 stilzwijgend vooruitbouwen zonder fase. De gate uit hoofdstuk 9 van de replacement matrix blijft hierdoor op productniveau meten en heeft geen categorie per client nodig.

## DEC-047: een mislukte analyse laat de versie los

**Date:** 2026-08-19
**Status:** accepted
**Context:** `RecordProbeFailure` schreef de grootte, mtime, inode en scan-signature van de nieuwe bestandsinhoud weg maar liet `version_id`, `probe_duration_ms` en de rijen in `media_streams` van de vorige inhoud staan. Een bestand dat vervangen wordt door iets dat ffprobe niet aankan houdt daardoor de versie, de duur en de sporen van bytes die er niet meer liggen, en omdat de rij nog `role='media'`, `missing_since IS NULL` en een `version_id` draagt ziet `PruneEmpty` hem als aanwezig: de catalogus serveert die metadata onbeperkt door. `internal/migrate/sql/0002_catalog.sql` legt bij `media_versions` al vast dat een versie pas na een geslaagde ffprobe ontstaat, want `container` en `duration_ms` zijn daar `NOT NULL` met die reden erbij; de faalvariant hield die invariant niet. Het bevroren protocol kent geen veld voor een mislukte analyse: `last_probe_error` staat in geen SELECT en in geen wire-type, dus de fout op de lijn zichtbaar maken zou een protocolwijziging langs de zes compatibiliteitsregels vragen.
**Decision:** Een `media_version` blijft niet verbonden aan bytes waarvan de nieuwe analyse faalt. `RecordProbeFailure` is één transactie die `media_streams` op `file_id` wist en in dezelfde update `version_id = NULL`, `part_index = 0` en `probe_duration_ms = NULL` zet, met `generation + 1` erbij. De `media_files`-rij blijft bestaan inclusief `probe_attempts`, `last_probe_at` en `last_probe_error`, dus het bestand blijft bekend bij de scanner en wordt niet als nieuw ontdekt. De losgelaten versie gaat mee in `touchedVersions`, zodat `RecomputeVersionDuration` een gestapelde versie waarvan één deel wegvalt op de som van de overgebleven delen zet.
**Consequences:** Een film waarvan het bestand stukgaat verdwijnt uit de bibliotheek tot hij weer analyseerbaar is. Dat is zichtbaar gedrag voor de gebruiker, en het alternatief is een titel tonen die niet afspeelt en waarvan de duur en de sporen uit een vorige inhoud komen. Het losgekoppelde bestand blijft bekend en kan in volgende rondes opnieuw geprobed worden: `judge` eist `IsAttached()` voor `actionUnchanged`, dus een losgekoppeld bestand komt elke ronde opnieuw langs ffprobe. Dat is precies het gedrag dat een bestand dat bij de eerste probe al faalde nu ook heeft, dus de twee faalgevallen zijn gelijkgetrokken in plaats van uit elkaar gelopen. **Probe-backoff is geen onderdeel van dit besluit.** `probe_attempts` wordt opgehoogd en nergens gelezen; dat staat als zijbevinding in hoofdstuk 24.3 en vraagt een eigen afweging. Bij een gestapelde versie waarvan deel nul faalt verdwijnen ook de sporen, want alleen deel nul schrijft ze weg en het overgebleven deel wordt die ronde niet opnieuw geanalyseerd om ze te reconstrueren; dat is bewust veiliger dan sporen tonen van bytes die er niet meer zijn. De versie zelf blijft bestaan met de duur van de overgebleven delen. **Er is geen wijziging aan `docs/pleya-protocol/v1/openapi.yaml`**, aan een schema of aan een fixture, dus `check_protocol.sh` blijft groen zonder nieuw materiaal. Geverifieerd met `TestFailedProbeReleasesTheOldVersion` en `TestFailedProbeOnOnePartKeepsTheRest`: zonder de wijziging blijft het item met zijn versie staan, en zonder de opname in `touchedVersions` blijft een gestapelde versie op 5046 ms staan terwijl alleen de drie seconden van cd2 nog speelbaar zijn.

## DEC-048: artwork van een Pleya Server reist met een header, via een register per origin

**Date:** 2026-08-19
**Status:** accepted
**Context:** `GET /pleya/v1/artwork/{id}` is klasse `authenticated` en accepteert een bearer-header. Het streamtoken bestaat juist voor spelers die geen header kunnen zetten en is in het contract beperkt tot `/stream` en `/subtitles`; artwork draagt die securityvariant niet. Plex en Jellyfin lossen dit op door hun token in de URL te zetten (`X-Plex-Token=`, `api_key=`), en `MediaServerClient.thumbnailUrl` geeft dan ook alleen een `String` terug. De app tekent artwork met `CachedNetworkImage`, dat wel een `httpHeaders`-parameter kent maar die nergens in de app krijgt aangereikt. Een token in de querystring zetten zou het contract breken; een header-parameter door elke beeld-aanroep trekken raakt tientallen call sites voor één backend.
**Decision:** De token gaat als header mee, en het aanhechtingspunt is de plek waar elke artwork-download toch al langs komt: `_SharedHttpClient` in `lib/services/image_cache_service.dart`. `ArtworkAuthorizationRegistry` koppelt een origin (`scheme://host:port`) aan een leverancier van headers; `PleyaServerClient` registreert zichzelf bij het opzetten en meldt zich af bij `close()`. De leverancier haalt zijn token door de gewone sessie, dus een rotatie tussen twee posters loopt over hetzelfde single-flight-pad als de rest. Een leverancier die faalt levert geen headers op in plaats van de download te laten falen: een poster die 401 geeft is een ontbrekende poster.
**Consequences:** `thumbnailUrl` blijft een `String` teruggeven en het `MediaServerClient`-oppervlak verandert niet, dus de beeldhelper en de tientallen aanroepen eromheen blijven ongemoeid. Het register is backend-neutraal: het kent origins en headers en niets over Pleya Server, zodat een latere backend met dezelfde eis er geen tweede mechanisme naast hoeft te zetten. De sleutel is de origin en niet de verbinding, en dat is een bekende grens: twee verbindingen naar dezelfde server delen één ingang, en de eerste die sluit haalt hem weg. Dat is één server met meerdere identiteiten, wat PS-9 is, en tot dan bestaat het geval niet. **Er verandert niets aan `docs/pleya-protocol/v1/openapi.yaml`.** Dit is een clientarchitectuurbesluit dat het contract juist intact laat; de alternatieven waren allebei een contractwijziging of een refactor met een grote straal. Geverifieerd in `test/pleya_server/pleya_server_search_artwork_test.dart`: de URL draagt geen token en geen `api_key`, het register levert een `Bearer`-header voor die origin, een gesloten client levert niets meer, en een onbekende origin krijgt niets.

## DEC-049: kijkstatus heeft een eigenaar met een lease, en causaliteit loopt via `base_revision`

**Date:** 2026-08-21
**Status:** accepted
**Context:** Poort 3 stond open sinds 18 augustus 2026 omdat de drie voor de hand liggende conflictregels elk falen op een scenario dat gewoon voorkomt: hoogste positie faalt bij een bewuste herstart, laatste update faalt bij een scheve klok of een late offline-synchronisatie, en per sessie bijhouden vraagt een sessiebegrip in de UI dat er niet is. Een vierde model, ordenen op het moment dat de server een sessie voor het eerst zag, sneuvelt op het tv/telefoon-geval: de tv kijkt van 20:00 tot 21:30, de telefoon van 20:15 tot 20:20, en anderhalf uur voortgang zou ondergeschikt blijven aan een sessie die om 20:20 al gestopt was. Alle vier ordenen op de verkeerde as. Positie is geen tijdsas, clienttijd is niet betrouwbaar, en het sessiebegrip zit wél in de data (`session_id` staat in elk event) maar niet in de UI.
**Decision:** De server is eigenaar van de kijkstatus en wijst het schrijfrecht expliciet toe. Per `(subject, item)` draagt de canonieke toestand een monotone, uitsluitend serverzijdig toegekende `revision`, een `owner_session_id`, een `owner_lease_until` op de serverklok, en het laatste expliciete moment plus soort. Zes regels beslissen. (1) Eigendom wordt alleen verworven met `playback_started`; bij `cause: user_started` neemt die sessie over ongeacht de lease van een ander, bij `cause: reclaim` alleen wanneer de lease van de huidige eigenaar verlopen is. (2) Een passief voortgangsevent verwerft nooit eigendom, ook niet bij een verlopen lease en ook niet wanneer er helemaal geen eigenaar is; een verlopen lease maakt het item beschikbaar voor de volgende `playback_started` en meer niet. (3) Elke schrijving draagt `base_revision`, en de server accepteert hem alleen bij gelijkheid met de actuele `revision`; wijkt hij af, dan antwoordt de server met de actuele toestand en verandert er niets. Ontbreekt `base_revision`, dan doet het event geen causale claim en wordt het alleen van de huidige eigenaar met een geldige lease geaccepteerd. (4) De lease is een schrijfrecht met een houdbaarheidsdatum: tweemaal het rapportage-interval met een ondergrens van 90 seconden, gemeten op de serverklok, en elk geaccepteerd event verzet hem. (5) `mark_watched`, `mark_unwatched` en `restart` negeren de lease, nemen het eigendom over en verhogen `revision`; ze ordenen op serverontvangst en niet op `occurred_at`, en een expliciete handeling met een verouderde `base_revision` wordt wél toegepast zolang hij live binnenkomt. (6) Een offline backlog komt als gemarkeerde batch binnen, verwerft nooit eigendom, en verplaatst de canonieke toestand niet zolang `revision > 0`; bij `revision = 0` is er niets te beschermen en vestigt het laatste event uit de batch de toestand alsnog.
**Consequences:** Het contract verandert op drie plekken, en alle drie zijn getoetst tegen de zes regels van hoofdstuk 3 van de specificatie. `revision` in `UserState` is additief en toegestaan. `base_revision`, `cause` en `backlog` in `WatchStateEvent` zijn brekend, want dat schema draagt `additionalProperties: false` en een server die de velden niet kent wijst het verzoek af in plaats van het te negeren. `playback_started` als waarde van `ExplicitAction` is brekend, want dat veld staat op `x-unknown-safe: false`. De aanvraagkant gaat daarom achter de capability `watch_state_ownership`, en een client stuurt de nieuwe velden pas wanneer die waar is. Omdat het een aanvraagschema raakt hoort de wijziging in het venster dat bij het sluiten van PS-3 openging, en niet in een latere ronde; op papier brekend, in het veld leeg, want de enige twee clients zijn leesalleen. **Een niet-canoniek event wordt in PS-4 niet bewaard.** Het masterplan schreef zulke events naar `play_history`, en die tabel hoort bij PS-9P; PS-4 correct laten zijn ten koste van een tabel uit een latere fase is precies de drift die hoofdstuk 23.1 verbiedt. In PS-4 antwoordt de server op een geweigerd event met de actuele toestand en logt hij de weigering met reden, zodat de client bijtrekt. Duurzame, gebruikerszichtbare geschiedenis is en blijft PS-9P, en die fase erft het geweigerde event dus niet uit PS-4. De kosten aan de datakant zijn vijf kolommen op `watch_states` en één beslissing per event op een index die de server toch al raakt.

## DEC-050: de `ETag` op `/stream` is een zwakke validator, en Pleya belooft geen byte-identiteit

**Date:** 2026-08-21
**Status:** accepted
**Context:** Specificatie 13.2 beloofde dat de `ETag` verandert zodra de bytes van de versie veranderen, en de header heette in het contract letterlijk "sterke validator". RFC 9110 §8.8.1 eist van een strong validator twee dingen tegelijk: hij wijzigt bij elke wijziging van de representatie, en hij blijft uniek over alle versies ervan; als onderbouwing noemt de RFC strict revision control of een collision-resistant hash over de bytes. Pleya beheert de bestanden niet. Ze staan op mounts die buiten Pleya om vervangen worden, en de scanner ziet zo'n vervanging pas in de volgende ronde. Het voorgestelde mechanisme eronder, `(MediaFile.id, generation)`, loopt alleen op wanneer de drielagige verandersdetectie iets aanmerkt, en laag 2 is een steekproef die hoofdstuk 7.2 zelf al diskwalificeert als bewijs van gelijkheid: een remux of een gerepareerde container verandert het midden terwijl kop en staart intact blijven. Een validator die aantoonbaar iets mist en tegelijk "sterk" heet is geen strategie die de belofte waarmaakt.
**Decision:** De belofte gaat uit het contract. `GET /stream/{version_id}` levert een zwakke validator in de vorm `W/"..."`, afgeleid uit `(dev, ino, size, mtime_ns, ctime_ns)` van het bestand plus de `generation` van de versie. Gewone `Range` verandert niet: één bereik levert `206`, meerdere bereiken leveren het volledige bestand als `200`, en dat pad hangt van geen enkele validator af. `If-Range` levert nooit meer een `206`: zonder strong validator negeert de server de `Range`-header en antwoordt hij `200` met de volledige representatie, de terugval die RFC 9110 §13.1.5 voorschrijft. Een **verschillende** validator betekent: er is iets veranderd, gooi de buffer weg. Een **gelijke** validator geeft geen informatie over de bytes, want de tupel kan gelijk blijven terwijl de inhoud veranderde: een schrijver die de mtime terugzet, een in-place overschrijving van gelijke lengte, of een bestandssysteem met grovere tijdstempelresolutie dan de vergelijking aanneemt. Gelijkheid mag daarom nergens in Pleya dienen als grond om ontvangen bytes aan later ontvangen bytes te plakken. De steekproef in de scanner blijft bestaan, uitsluitend voor changedetectie en voor de content fingerprint, en er komt geen full-file hashing die alleen HTTP bedient.
**Consequences:** Dit is een brekende protocolwijziging langs regel 3 van hoofdstuk 3: de betekenis van de `ETag`-header verandert, en het antwoordgedrag op `If-Range` verandert mee. Ze hoort daarom in het venster dat bij het sluiten van PS-3 openging. Er is vandaag geen consument die op de sterke semantiek leunt: `pleya_web` heeft geen `<video>` en de Flutter-client is leesalleen. Een speler die na een onderbreking verder wil vraagt een gewoon nieuw bereik en speelt daar verder, zonder ooit te beweren dat twee stukken uit hetzelfde bestand komen; dat is wat elke speler in de praktijk al doet. Het enige pad waar byte-identiteit echt telt is een onderbroken download, en dat is PS-10: die fase krijgt als criterium dat hervatten alleen mag onder een digest over het samengestelde bestand, en niet onder een gelijke `ETag`. Dat criterium staat hier zodat PS-10 het niet opnieuw hoeft te ontdekken. Wat dit besluit **niet** doet is de drempel voor de content fingerprint vastleggen. Die deelt het mechanisme maar niet de faalkost: een gemiste wijziging in de `ETag` kost een verouderde cache-entry, een verkeerde fingerprint-match hangt kijkstatus aan het verkeerde item. Die vraag hoort bij de scannerlogica die relocatie gebruikt en krijgt daar zijn eigen besluit.
**Aanvulling 13 november 2026:** sinds DEC-212 (media verwijderen) kan een server waarop de beheerder dat aanzette een bestand wissen. Dit besluit blijft daarmee gelijk: Pleya beheert de inhoud van de bestanden nog steeds niet, schrijft er nooit in en vervangt ze nooit, en de bestanden blijven buiten Pleya om veranderen. Wissen is de enige schrijfhandeling, en na het wissen bestaat de versie niet meer, dus er is geen validator meer om te vergelijken.

## DEC-051: de browser krijgt een streamsessie met een cookie per sessie, en het geheim komt nooit in een URL

**Date:** 2026-08-21
**Status:** accepted
**Context:** Specificatie 6.4 geeft het streamtoken twee tot vijf minuten, en dat is opzet: het reist in een querystring en staat dus in browsergeschiedenis, logs en referrers. Een `<video>`-element stuurt bij elke seek een nieuwe range-aanvraag met de URL uit `src`, dus een film van twee uur in de browser breekt op de eerste seek na vijf minuten. Vier uitwegen vielen af. Een langer token voor browsers verzwakt precies de eigenschap die 6.4 vastlegt en vertakt bovendien op clienttype. Een service worker die de header injecteert vraagt een secure context, en `http://nas:8832` is dat niet. `src` vervangen vlak vóór expiratie geeft een zichtbare hapering en faalt alsnog bij een seek op dat moment. Eén kortlevende cookie op `Path=/pleya/v1/stream/` breekt bij twee gelijktijdige streams: een cookie wordt geïdentificeerd door naam, domein en pad, dus een tweede `Set-Cookie` met dezelfde drie waarden vervangt de eerste, en `Path` is geen securitygrens maar alleen een filter op welke aanvragen de cookie meesturen. Twee tabbladen, picture-in-picture of het voorladen van de volgende aflevering laten stream B het credential van stream A overschrijven.
**Decision:** Een browserstreamsessie is een eigen, kortlevend object. `POST /auth/stream-session` antwoordt met een niet-geheime `stream_session_id` en een `expires_at`, en zet `Set-Cookie: pleya_ss_<stream_session_id>=<geheim>; HttpOnly; SameSite=Strict; Path=/pleya/v1/stream/`, met `Secure` waar de context dat toelaat. De sessie zit in de cookienaam, dus twee gelijktijdige sessies overschrijven elkaar niet. De media-URL draagt alleen de niet-geheime helft: `GET /stream/{version_id}?ss=<stream_session_id>`. De server valideert op elke aanvraag vijf dingen: er is een cookie met die naam, het geheim klopt in een constant-time vergelijking, het geauthenticeerde subject klopt, de binding aan de `version_id` klopt, en de sessie is niet verlopen of ingetrokken. Verlengen zet uitsluitend die ene cookie opnieuw, dus elke stream roteert onafhankelijk. Er geldt een bovengrens van acht **actieve** sessies per subject: de server ruimt eerst verlopen en ingetrokken sessies op, en weigert daarna de negende met een stabiele protocolfout in plaats van de oudste nog levende stream stil te beëindigen.
**Consequences:** Dit is een additieve protocolwijziging: één nieuw endpoint, één nieuwe optionele queryparameter, en een capability `stream_sessions` die zegt of de server het kent. Regel 5 van hoofdstuk 3 is toegepast, dus een client vraagt pas een streamsessie aan wanneer de capability waar is. Het streamtoken in de querystring blijft bestaan en verdwijnt niet: externe spelers delen geen cookiejar met de browser, en de twee mechanismen bedienen twee verschillende clients naast elkaar. De queryparameter zit op `GET /stream/{version_id}`, en dat endpoint is PS-4; het validatiepad hoort daarom in PS-4 en niet pas in PS-4W, want een tweede autorisatievorm er later bovenop zetten is duurder dan hem meteen goed hebben. **Wat dit op een LAN kost, hardop:** op `http://nas:8832` is er geen secure context, dus `Secure` is niet te zetten en het geheim reist in klare tekst over het lokale netwerk. Dat is niet slechter dan het streamtoken in de querystring dat vandaag hetzelfde doet, en het is beter op één punt: JavaScript op de pagina kan er niet bij, en het staat niet in browsergeschiedenis, logs of referrers. `HttpOnly` is geen versleuteling en wordt hier ook niet als zodanig opgeschreven; transportvertrouwelijkheid op het LAN hoort bij de fase die de server buiten het LAN bereikbaar maakt. De bovengrens van acht bestaat omdat browsers het aantal cookies per domein begrenzen en een lek van sessies die grens zou opsouperen; hem afdwingen door de oudste te evicten zou een kijkende gebruiker midden in een film breken, en dat is erger dan een geweigerde negende stream. *Aangevuld op 27 december 2026: de grens telt toestellen die kijken in plaats van sessies, en een client kan zijn eigen streamsessie teruggeven, zie [DEC-238 (streamsessie per toestel)](#dec-xxx-streamsessie-teruggeven-en-vervangen); dat venster is op 27 december 2026 geopend.*
## DEC-052: Bij een film verschijnt de skip-intro-knop niet meer

**Date:** 2026-08-19
**Status:** accepted
**Context:** Gemeld: bij films blijft de skip-intro-knop staan tot je hem aantikt. Dat volgt uit een oudere keuze die bewust was gemaakt. `shouldAutoSkipMarker` geeft voor een intro-marker alleen waar terug bij een aflevering, omdat een film zelden een echte Plex-intromarker heeft: die komt dan uit de hoofdstuktitel-fallback, waar het einde op de start van het volgende hoofdstuk ligt (`media_source_info.dart:300-318`). Een openingshoofdstuk duurt minuten tegen zo'n anderhalve minuut voor een afleveringsmarker, dus automatisch springen zou echte film overslaan. Gevolg voor de gebruiker: bij een aflevering springt de speler zelf en is de knop weg, bij een film gebeurt dat nooit. De knop verdween daar alleen via de dismiss-timer van zeven seconden, en `shouldShowSkipMarkerButton` haalt hem terug zodra de bediening in beeld komt (`(!skipButtonDismissed || controlsVisible)`). Op een telefoon is dat bij elke aanraking. De timer werd bovendien maar één keer per marker gezet en nooit opnieuw, dus na de eerste ronde hing de knop volledig aan de bediening.
**Decision:** Een intro-marker geldt bij een film niet meer als actieve marker, dus de knop verschijnt er niet. Vastgelegd in `markerCanOfferSkip` naast de bestaande predicaten in `video_controls.dart`. Het filter zit op de plek waar de actieve marker wordt gekozen en niet bij het inladen van de markers, want dezelfde lijst voedt ook de hoofdstukmarkeringen op de tijdbalk. Aftitelingsmarkers blijven overslaanbaar, ook bij films: daar ging de melding niet over en die knop doet wat je verwacht. De overwogen alternatieven vielen af: automatisch springen ook bij films aanzetten brengt precies het risico terug waarvoor de uitzondering ooit is geschreven, en alleen het wegdrukken onthouden laat de knop nog steeds elke keer verschijnen.
**Consequences:** De episode-clausule in `shouldAutoSkipMarker` is hierdoor dubbelop, maar blijft staan als tweede slot. Meegenomen: staat auto-skip aan met een vertraging van nul, dan armeert `_startAutoSkipTimer` niets terwijl de dismiss-timer alleen bij auto-skip-uit werd gestart, waardoor geen van beide liep en de knop onbeperkt bleef staan. Dat raakte afleveringen met aftiteling en is nu dicht. Wie bij een film wél handmatig over een intro wil springen, gebruikt de tijdbalk; de hoofdstukmarkeringen staan er nog.

<a id="dec-053"></a>

## DEC-053: Een kaal Material-widget met een selectiestaat werkt niet vanzelf in dit thema

**Date:** 2026-08-19
**Status:** accepted
**Context:** Gemeld als "de audio-prioriteit is niet te selecteren". De instelling schakelde en bewaarde correct; er was alleen niets aan te zien, en dat is niet te onderscheiden van een kapotte knop. Material vult het gekozen segment van een `SegmentedButton` met `secondaryContainer`, en `mono_theme.dart` zet die op `c.surface`, exact de kleur van de kaart waarop de instellingenrij ligt. `showSelectedIcon: false` haalde het vinkje weg en het thema zet `NoSplash` met een doorzichtige highlight, dus ook geen druk-feedback. Drie signalen, alle drie weg. Hetzelfde geldt voor `primaryContainer`, `surfaceContainerHighest` en `surfaceBright`, die eveneens op `c.surface` uitkomen.
**Decision:** Een `segmentedButtonTheme` geeft de selectie een eigen vlak via `surfaceElevated`, dezelfde stap omhoog die `FocusableTabChip` voor zijn segmented stijl gebruikt. `secondaryContainer` zelf blijft ongemoeid: die aanpassen zou door de hele app doorwerken op plekken die er nu bewust op rekenen.
**Consequences:** Dit repareert elke `SegmentedSetting` in de app tegelijk, niet alleen de audio-prioriteit; daar viel het alleen op. `test/theme/segmented_selection_test.dart` legt vast dat het gekozen segment een andere achtergrond heeft dan het niet-gekozen én dan het oppervlak erachter; die laatste controle is de enige die de fout ook echt vangt. Blijvend aandachtspunt: een kaal Material-widget met een selectie- of actiefstaat werkt in dit palet niet vanzelf. Controleer bij nieuw werk of de staat zichtbaar is, of gebruik de eigen widgets (`FocusableFilterChip`, `FocusableTabChip`, `SegmentedTabGroup`). Nog niet nagelopen zijn de losse `SegmentedButton`-plekken die het vinkje ook uitzetten: `mobile_remote_screen.dart:197` en `sort_bottom_sheet.dart:160`.

<a id="dec-054"></a>

## DEC-054: Een overlay-sheet krijgt een presentatiestand in plaats van een tweede modal-systeem

**Date:** 2026-08-19
**Status:** accepted
**Context:** Filters, Sorteren en Groepering openden op een desktopvenster rechtsonder, losgekoppeld van zowel de knop als het venster. Twee oorzaken in de gedeelde component. `_resolveSheetHorizontalAnchor` geeft op een desktop-OS met muisinvoer de laatste muis-x terug en `_OverlaySheetLayoutDelegate` centreert het paneel daarop; die knoppen staan rechtsboven, dus een paneel van 700 breed werd tegen de rechterrand geklemd. En desktop kreeg een vaste `maxHeight` van 400, ongeacht de vensterhoogte. Dat muisanker is bewust gebouwd, voor contextmenu's bij de cursor, maar gold voor élke sheet.
**Decision:** `OverlaySheetHost` krijgt een presentatiestand (`sheet` of `panel`) en de plaatsingsrekenkunde verhuist naar `resolveOverlaySheetGeometry`, een pure functie van presentatie, viewport en `isTV`. Geen tweede presentatiecomponent ernaast: die host draagt de complete focus-, back- en TV-afhandeling, en dat dupliceren kost meer dan het oplevert. `sheet` blijft per pixel wat het was; `panel` centreert boven `ScreenBreakpoints.mobile`, kapt op `min(h-96, 0,8h)`, zet het muisanker uit en klemt ook door de aanroeper meegegeven constraints binnen de viewport.
**Consequences:** Alleen de vier panelen achter een header-actie schakelen om, de twintig andere aanroepen blijven op `sheet`. Telefoons houden de bottom sheet en TV houdt het bestaande focus-pad, want beide takken komen op dezelfde geometrie uit als voorheen. Omdat de functie puur is, ligt het responsive gedrag vast in negentien tests zonder widget te pompen; een widgettest bewaakt daarnaast dat een contextmenu nog steeds de muis volgt. De interne scroll van een lang paneel is alleen door de widgettest gedekt: synthetische scroll-events bereiken deze app niet.

<a id="dec-055"></a>

## DEC-055: De zijbalk bezit zijn band via de getekende breedte, niet via `isCollapsed`

**Date:** 2026-08-19
**Status:** accepted
**Context:** Een klik die op een menu-item mikte kon op het billboard eronder landen en meteen een film starten (log `y69x7`). De balk tekent niet buiten zijn hitbox, `Clip.hardEdge` knipt ook het hit-testen weg, dus het verschil zit in de tijd: `isCollapsed` klapt synchroon om en de breedte animeert er 200 ms achteraan. Bij uitklappen was de hover-zone een proxy over die animerende container en dus nooit breder dan de balk op dat moment, waardoor een cursor die naar een label toe beweegt de easeOutCubic inhaalt, de zone verlaat en de collapse-timer start. Bij inklappen legde `IgnorePointer(ignoring: isCollapsed)` alle rijen dood terwijl de balk nog op volle breedte stond te tekenen.
**Decision:** De balk krijgt drie lagen binnen een band ter breedte van de uitgeklapte stand, alle gevoed door één mirror-tween die de breedte-animatie spiegelt. Onderop een `AbsorbPointer` over `max(getekend, doel)`, daarboven de balk zelf, bovenop een translucent `MouseRegion` die de hele band ziet en niets pakt. Alles wat met interactiviteit te maken heeft leest de getekende breedte. De fix hoort in de balk en niet in `main_screen`, want die hoort de toestand pas een frame later via een post-frame notificatie en zou dus per definitie achterlopen. Op TV is de band exact de balk, zodat er niets over de spotlight hangt.
**Consequences:** De regel in één zin: de balk claimt de pointer nooit smaller dan hij tekent, en zodra hij besluit open te gaan claimt hij de hele band meteen. Een klik in de band tijdens de 200 ms uitklap wordt daardoor ingeslikt in plaats van doorgegeven; dat is de bewuste ruil, want het label is daar nog niet zichtbaar. Stil ingeklapt claimt de balk niets voorbij zijn eigen 80px, dus er ontstaat geen dode zone over de content, en een test bewaakt precies dat. **Repareer dit nooit met een debounce of een `AppLifecycleState`-venster**: het is layout en hit-test-eigendom. Bewust niet meegenomen is de tvOS-variant: `NavigationRailItem` is de enige plek die op Select activeert, focus verplaatst en de select-key-up-suppressor niet wapent, maar beide ontvangers in de content weigeren een losse key-up al en in de simulator was het niet te reproduceren.

<a id="dec-056"></a>

## DEC-056: Het correlatie-id van een Select reist als parameter, niet als opzoekbare toestand

**Date:** 2026-08-19
**Status:** accepted
**Context:** Log `yto0s` laat zien dat Select op *Joey* het detailscherm van *Avatar* opende, maar niet waar de verwisseling ontstaat. Een log van 337 KB kan die klasse melding niet beantwoorden, want geen enkele regel legt vast welke kaart een activering oploste naar welk item en wat daarna door navigatie, route en detailscherm ging. Bij het uitzoeken bleek bovendien dat `22b4249` de verkeerde widget hardde: op TV bouwt `discover_screen.dart` via `_buildTvContent()` een `TvBrowseRail`, en `HubSection` is het telefoon-, tablet- en desktoppad. `TvBrowseRail._activateCurrentItem()` leest nog `hub.items[_itemIndex]` en `didUpdateWidget` klemt de index alleen, dus de bewezen fout leeft daar door.
**Decision:** Eén trace per Select-druk, geopend door `AppleTvRemoteTouchService` op de key-down en op de key-up gelatcht in `SelectTraceRecorder`. De rij consumeert dat id synchroon in `_activateCurrentItem()` en geeft het vanaf daar mee als parameter aan `navigateToMediaItem`, `navigateToMediaItemDetails`, `mediaDetailRoute` en `MediaDetailScreen`, precies zoals `heroTag` dat al doet. De keten heeft zes schakels: selected, activated, expected, actual, detail, metadata. `expected` komt uit `mediaDetailNavigationTargetFor()` en wordt op de activeringsplek berekend, `actual` bij de routegrens, zodat een aflevering die zijn serie opent correct gedrag blijft en alleen een wissel dáártussen opvalt. Uitdrukkelijk niet gekozen: een Zone, een app-brede focusregistratie, en betekenis ophangen aan `FocusNode`-identiteiten. Het id staat in een eigen veld naast `_nativeSelectPressed`; die vlag is duplicaatonderdrukking en wordt gewist op paden die niets met een druk te maken hebben.
**Consequences:** Na de dispatch mag niemand meer opzoeken welke druk open staat. `consumeActiveSelectTrace()` geeft het id één keer terug en wist de latch, want tijdens een routeovergang kan de volgende druk al lopen. Normaal gedrag levert één `appLogger.i`-regel op, afwijkend gedrag één `appLogger.w` met een begrensde tijdlijn; info is het laagste niveau dat op tvOS overleeft. Vervanging en verwijdering onder de cursor zijn samengevoegd tot één anomalie `focused_target_changed` met drie disposities, omdat een log dat alleen "het item is weg" zegt niet kan tonen dat een refresh een andere kaart onder dezelfde index legde, en dat is juist de oorspronkelijke fout. Een reorder die de rij zelf opvangt telt als `moved` en zwijgt, anders zou Verder kijken bij elke afgekeken aflevering waarschuwen. `TvBrowseRail` rapporteert wel maar corrigeert niet: de identity-fix daar is bewust een aparte commit, want tegelijk repareren wist het bewijs dat deze trace moet opleveren.

<a id="dec-057"></a>

## DEC-057: De hero-artworklaag koppelt zijn hoogte los van de hero zelf, in plaats van de container-ratio bij de server aan te vragen

**Date:** 2026-08-20
**Status:** accepted
**Context:** Op een moderne iPhone is de home-hero ongeveer 402×572 punten (verhouding ~0,70). `MediaItem.billboardArt()` kiest daar terecht `backgroundSquarePath` in plaats van een 16:9-backdrop, maar `discover_screen.dart` rendert die vierkante bron vervolgens met `BoxFit.cover` in de volledige hero-box. Een vierkante bron in een 0,70-box verliest zo'n 30% van zijn breedte aan een centrale crop, en `Alignment.topCenter` verhelpt dat niet want de crop is horizontaal. Erger: de aanvraag zelf bakte die crop al in. `discover_screen.dart` vroeg altijd `maxHeight = max(screenWidth*9/16, heroHeight)` op, en Plex' `thumbnailUrl` zet daar `minSize=1&upscale=1` op, wat de gevraagde (portret) box vult door van het midden te croppen vóórdat Flutter ook maar een pixel tekent. `heroLogoWidth`/`heroLogoHeight` waren daarnaast vaste 400×120, die op een 353pt-scherm door de padding werden dichtgeknepen: de logo-URL vroeg 400px breed aan terwijl er 305px getekend werd.
**Decision:** `BillboardArt` krijgt een `BillboardArtKind` (`widescreen`/`square`/`fallback`) in plaats van de bool `isBackdrop`, met `canRenderSharp`/`shouldBlur` als afgeleide gedragsvlaggen. `homeHeroArtGeometry()` (`lib/utils/home_hero_layout.dart`) is een tweede pure functie naast `homeHeroHeight()`: op een brede box of bij `fallback` blijft het gedrag exact zoals het was (`coversHero: true`, aanvraag `max(screenWidth*9/16, heroHeight)`). Op een smalle box koppelt hij de framehoogte los van `heroHeight` en laat hij de aanvraag altijd de ratio van de gekozen bron volgen: `min(screenWidth, heroHeight)` met een vierkante aanvraag voor `square`, `min(screenWidth*9/16, heroHeight)` met een 16:9-aanvraag voor `widescreen`. Zo wordt de server-side crop een no-op, want de gevraagde box heeft altijd dezelfde verhouding als de bron zelf. De artworklaag verhuisde naar een eigen widget, `HomeHeroArtwork` (`lib/widgets/home_hero_artwork.dart`), zodat de geometrie met widgettests op echte frame-rects te toetsen is zonder het hele scherm te pompen. `homeHeroLogoConstraints()` schaalt de logobox op telefoon mee met de schermbreedte (`min(400, screenWidth*0.78, screenWidth-48)`) in plaats van een vaste 400×120 te forceren.
**Consequences:** Een kortere framehoogte op een smalle box laat ruimte over tussen het frame en de rest van de hero; die ruimte blijft onbeschilderd (toont de scaffold-achtergrond) op een band van maximaal 180px na een `fadeHeight`-gradient die het frame naar die achtergrond blendt. Een onafhankelijke codereview (`/code-review`) ving hier een echte bug: die fade-`Positioned` stond op `bottom: 0` van de *hele* hero-Stack (die via `StackFit.expand` van bovenaf de volle `heroHeight` krijgt), niet van het kortere frame, dus de gradient rendersde in de lege ruimte ver onder het frame in plaats van over de eigen onderrand van het frame. Fix: `top: geometry.height - geometry.fadeHeight` in plaats van `bottom: 0`. Beide widgettests op de smalle takken controleren nu expliciet dat de fade-rect eindigt op de eigen onderrand van het frame en niet op die van de hero, zodat een regressie hierop weer rood wordt. Wat nog niet is gebeurd: visuele verificatie op een echt smal scherm (simulator- of TestFlight-screenshot) dat de crop nu echt de gezichten/compositie toont in plaats van de zijkanten. `flutter test`, `flutter analyze` en `scripts/ci_checks.sh` zijn schoon voor de geraakte bestanden; gecommit als `40d9608` op `main`.

<a id="dec-058"></a>

## DEC-058: De App Store "What's New" wordt automatisch gezet zodra een build gekoppeld wordt, uit dezelfde bron als de TestFlight-notities

**Date:** 2026-08-20
**Status:** accepted
**Context:** `set_build_notes` zet al sinds DEC-022 de TestFlight-notities (`BetaBuildLocalization.whatsNew`) automatisch uit `docs/RELEASES.md` zodra `attach_build_to_version` een build koppelt. De App Store-versie zelf heeft een apart veld voor hetzelfde soort tekst, `AppStoreVersionLocalization.whatsNew`, wat een gebruiker bij een echte update te zien krijgt. Dat veld bleef onaangeroerd: geen `deliver`-lane, geen metadata-map, dus bij elke indiening moest iemand het met de hand overtypen in App Store Connect. Er is geen `fastlane/metadata/`-structuur in dit project (één gedeeld `Fastfile` voor drie platforms, credentials via `Spaceship::ConnectAPI` in plaats van `deliver`), dus de nieuwe code volgt dat patroon in plaats van de metadata-tooling van fastlane erbij te halen.
**Decision:** `set_version_whats_new`/`verify_version_whats_new` in `fastlane/Fastfile` spiegelen `set_build_notes`/`verify_build_notes` één-op-één, maar praten met `Spaceship::ConnectAPI.patch_app_store_version_localization` (enkelvoud: de meervoudsvorm bestaat niet voor dit endpoint, geverifieerd in de geïnstalleerde spaceship-gem vóór gebruik) op `version.get_app_store_version_localizations` in plaats van `build.get_beta_build_localizations`. `apply_app_store_whats_new` draait automatisch ná `apply_release_notes` in `attach_build_to_version`, dus elke `ios_beta`/`tvos_beta`/`macos_beta`/`beta`/`attach_builds`-run die een build koppelt zet nu ook de App Store-tekst. Losse lanes `whats_new_show` en `whats_new` erbij, analoog aan `notes_show`/`notes`, voor handmatig nazetten of backfillen. Bewust **niet** meegenomen: de lange productbeschrijving, keywords, promotional text — die veranderen zelden en per ongeluk overschrijven van bestaande ASO-copy is duurder om te herstellen dan het handmatig laten. Alleen "What's New" leent zich voor automatisering, want dat is al de bron-van-waarheid-tekst die elke release toch al uit `docs/RELEASES.md` komt.
**Consequences:** Net als bij de TestFlight-notities is dit nooit fataal voor de release zelf: ontbrekende notities in `docs/RELEASES.md` geven een waarschuwing met het herstelcommando, niet een afgebroken upload. Geverifieerd met een read-only `fastlane whats_new_show platform:ios`: de call keten (editable version → localizations → whatsNew) werkt tegen de echte API en bevestigde dat het veld voor de bewerkbare 2.8.0-versie leeg stond. Nog niet gedaan: de tekst voor build 234 daadwerkelijk wegschrijven (`fastlane whats_new build:234`). Dat is een schrijfactie op live App Store Connect-metadata en staat bewust apart van deze automatisering-commit.

## DEC-059: Preference-sync krijgt één mutatiepijplijn met een expliciete policy, en de legacy prefs-store valt er bewust buiten

**Date:** 2026-08-21
**Status:** accepted
**Context:** Twee gebruikersmeldingen (een ondertitelkeuze die na hervatten omsloeg, kijkvoortgang die terugliep) wezen naar hetzelfde: Pleya schreef persoonlijke staat naar iCloud zonder te weten wélke staat daar hoorde. Vier dingen maakten dat concreet. `BaseSharedPreferencesService.onKeyWritten` was `void Function(String key)`, dus de consument moest de waarde terug lezen; bij een verwijdering las hij `null` en stopte, waardoor een lokaal gewiste voorkeur alleen via een volledige `pushAll` de cloud haalde, en een `void` terugtype dwong hem tot `unawaited(...)`, wat elke transportfout weggooide. `SettingsExportService.isExportable` was een allow-by-default denylist, dus elke nieuwe voorkeur synchroniseerde tenzij iemand hem verbood; zo reisden `companion_remote_last_host_address` (een LAN-adres) en `tracker_library_filter_*` ongevraagd mee. De cloudsleutel strípte de profielidentiteit, dus alle profielen deelden één slot per basissleutel. En `pushAll` prunet op afwezigheid uit de push-set, waardoor een waarde die door de 100 KB-grens viel niet werd overgeslagen maar **verwijderd**. Daarbovenop bleek de legacy-`SharedPreferences`-store na `migrateLegacySharedPreferencesToSharedPreferencesAsyncIfNecessary` een aparte store: die migratie kopieert eenmalig en wist niets, en de "al gemigreerd"-vlag leeft in de doelstore. Vijf services schrijven nog in de oude store, waaronder `local_folder_client` met `local_progress_*`. Voor die sleutels bestaan dus twee waarden: de levende in de legacy-store die de push niet ziet, en een bevroren kopie uit het migratiemoment die hij wél zou uploaden.
**Decision:** Het hookcontract is vervangen, niet omwikkeld. `BaseSharedPreferencesService.onMutation` levert een volledige `PreferenceMutation` (`key`, `operation: set|remove`, `value`, `source: local|remote|migration|import|reset`) en geeft een `Future` terug die de schrijver afwacht. `PreferenceSyncCoordinator` (`lib/services/preferences/`) bezit mutatie-orkestratie, policy, scope, merge, reconcile en status; `PreferenceTransport` is de poort en `ICloudKvsTransport` de enige implementatie, met alleen kanaalwerk erin. `ICloudSyncService` blijft over als dunne facade voor de bestaande callsites en draagt zelf geen syncgedrag meer. `PreferenceSyncPolicyRegistry` keert de denylist om: een niet-geregistreerde voorkeur is local-only, en de hand-onderhouden dubbeling met `isUserScopedBaseKey` is verdwenen. `PreferenceSyncScope` houdt de profielidentiteit vast en is eerlijk over portabiliteit: een Plex Home-UUID is portable, een `local-<uuid>` niet en die scope synchroniseert dus niet. `PreferenceRevision` legt scalaire conflicten vast als deterministische last-writer-wins op `(updatedAt, deviceId)` met tombstones, waarbij een `migration` géén gebruikerstijdstempel zet. De ~35 library- en home-callsites in `StorageService` lopen nu rechtstreeks over die pijplijn, verwijderingen inbegrepen. **De vijf legacy-services vallen er bewust buiten**: `flutter.`-sleutels en de benoemde historische namen (`local_progress_*`, `local_watched_*`, `local_server_match_v1`, de Pleya Share-sleutels) zijn geclassificeerd als runtime cache of secret en bereiken iCloud niet. `mergeProgressMaps` blijft staan als *legacy inbound compatibility*, met de verwijderconditie op de methode: hij verdwijnt zodra het syncformaat naar v2 gaat en geen ondersteunde client nog v1-progressie schrijft.
**Consequences:** Wat vandaag anders werkt voor een gebruiker: een uitgezette instelling verdwijnt nu ook op het andere toestel, en `volume`, downloadmappen, hardware-decoding, HDR en het laatst gebruikte LAN-adres synchroniseren niet langer. Dat laatste is een gedragswijziging, geen regressie: het waren apparaatkenmerken die als voorkeur reisden. De cloudinhoud is **niet** aangeraakt. `PreferenceSyncCoordinator.v2CloudFormatEnabled` staat op `false`, dus de scoped namespace en de envelop bestaan en zijn getest maar schrijven nog niets; de v1-sleutels blijven staan. Twee dingen moeten vóór die schakelaar om: v1-cloudsleutels dragen geen profielidentiteit meer, dus ze mogen niet aan het toevallig actieve profiel worden toegewezen, en een oude client moet de nieuwe records met rust laten. Dat tweede is gemeten in plaats van aangenomen: de uitgebrachte implementatie slaat sleutels die met `__` beginnen over in zowel de prune-lus als de apply-lus, en schrijft er zelf niets in behalve `__syncFormatVersion`, vastgelegd in `test/services/icloud_rolling_upgrade_test.dart` met een controle die bewijst dat dezelfde payload in de gewone namespace wél wordt opgeruimd. De v2-namespace krijgt daarom een `__`-voorvoegsel en er is geen tweefasenuitrol nodig. Erkende beperking: client-side LWW hangt aan de klok van het toestel, dus een Apple TV met een verkeerd gezette tijd wint of verliest onterecht; een server-geordende revisie hoort bij de Pleya Server-transport. De prune is daarbij conservatief geworden, en dat was een echte vondst bij het nalopen van de eigen acceptatie: `reconcile` verwijderde een cloudsleutel zodra hij niet meer in de push-set zat, dus het aanscherpen van het beleid zou de clouddata van andere toestellen wissen, en een vergeten registratie zou dataverlies zijn in plaats van een gemiste synchronisatie. Hij deletet nu alleen wat lokaal echt weg is; een sleutel die aanwezig maar niet syncbaar is blijft staan, ook voor een oudere client die hem nog wél leest. Twee tests leggen beide takken vast. In dezelfde ronde bleken 26 gedeclareerde voorkeuren niet geregistreerd, waaronder `app_locale`, `library_density`, `buffer_size`, `default_playback_speed` en de mpv-configuratie; die zijn alsnog geclassificeerd, en een guard in `preference_sync_policy_test.dart` scant de declaraties zodat een nieuwe voorkeur er niet stil doorheen valt. `test/no_raw_preference_write_test.dart` bewaakt dat de 81 overgebleven rauwe prefs-schrijfacties in 20 bestanden alle 81 geclassificeerd zijn, met een aantal per bestand zodat een nieuwe schrijfactie rood wordt. Een aanname uit het plan is onderweg weerlegd en dat verandert het ontwerp: **`serverId` is niet apparaatgebonden.** Voor Plex is het `PlexServer.clientIdentifier` uit plex.tv's `/resources` (`plex_auth_service.dart:354`, gebruikt als clientsleutel op `multi_server_manager.dart:476`), voor Jellyfin `connection.serverMachineId` uit de `machineId` van de server zelf (`jellyfin_auth_service.dart:434`). Beide zijn op elk toestel gelijk. Alleen de local-folder- en Pleya Share-backends sleutelen op een lokaal gegenereerde `connection.id`. De bibliotheekfamilies zijn daarom niet local-only gezet maar krijgen een portabiliteitsfilter op de waarde-inhoud (`preference_value_portability.dart`): entries van een niet-portable backend gaan er vóór transport uit, per-bibliotheeksleutels waarvan de serverId niet portable is worden in hun geheel overgeslagen, en een remote apply mergt in plaats van te vervangen zodat de local-folder-entries die het andere toestel nooit zag blijven staan. `home_row_order` en `hidden_home_rows` blijven wél local-only, en niet vanwege `serverId`: het is `hub.identifier`, de tweede helft van `homeRowId`, die niet is aangetoond als stabiele server-side identiteit over toestellen. Wat wel vaststaat staat bij de registratie; de fallback naar `hub.id` en de meting op twee toestellen niet. Losse follow-up **Legacy store consolidation**: per service een datamigratieplan met terugrolstrategie, niet in deze ronde. `flutter analyze` schoon, `scripts/ci_checks.sh` groen op SDK 3.44.0, volledige suite 3959 groen en dezelfde 15 rood als op `8fea407`.

<a id="dec-060"></a>

## DEC-060: De v2-cutover maakt v1 read-only legacy, zonder dual-write

**Date:** 2026-08-21
**Status:** accepted
**Context:** DEC-059 bouwde de scoped namespace en de revisie-envelop maar liet ze uit staan: `v2CloudFormatEnabled` was `false`, dus de cloudinhoud was nog het oude platte formaat. Voor het aanzetten waren er drie routes. Dual-write (beide formaten schrijven) klinkt het veiligst en is het niet: v1 draagt geen revisie en geen profiel, dus een client die beide bijhoudt kan een nieuwere gebruikersactie in v1 niet onderscheiden van een oudere momentopname ervan. Dat is precies de dubbelzinnigheid waarvoor de envelop bestaat, en dual-write bouwt hem terug in een ingewikkelder vorm. Continu dubbel lezen heeft hetzelfde probleem plus een tweede leesronde. Blijft over: v1 bevriezen.
**Decision:** v1 wordt read-only legacy state. Eenmalig, bij de eerste start na de upgrade, importeert `bootstrapFromLegacyV1` de **ondubbelzinnig globale** v1-waarden naar v2 met `legacyRevisionAt = 0`, zodat de eerste echte wijziging op welk toestel dan ook wint; profiel-scoped v1-records worden niet geïmporteerd maar gequarantained, want het formaat heeft hun profiel gestript en niemand kan zeggen van wie ze zijn. De marker `pleya_pref_v1_bootstrap_done` blijft lokaal, en een mislukte read laat hem ongezet zodat de import het opnieuw probeert. Daarna schrijft de client nooit meer v1 en mergt hij geen inkomende v1-wijziging. De bevroren records blijven staan: verwijderen zou een werkende instelling weghalen bij een toestel dat nog de oudere build draait. Een v1-record dat ná de cutover verandert betekent dus dat er nog een oud Apple-toestel meedraait; dat wordt geteld als `legacyPeerDetected` en verschijnt als waarschuwing in Instellingen, niet als fout.
**Consequences:** De gemengde-versiegrens is bewust en tijdelijk: tot alle Apple-toestellen op de nieuwe build staan, delen oud en nieuw geen instellingen meer. Dat is zichtbaar gemaakt in plaats van stil gelaten. Twee dingen zijn gemeten in plaats van aangenomen. De gecombineerde voetafdruk van bevroren v1 plus geprojecteerde v2 is 23 KB + 33 KB = 56 KB van de 1024 KB die KVS per account geeft, op een zwaar account (`kvs_footprint_test.dart`), dus de dubbele opslag is geen quotarisico. En `icloud_rolling_upgrade_test.dart` draait het echte v1-codepad (`useV2CloudFormat: false`) in plaats van de inmiddels-v2 standaard, want een test die het oude algoritme naschrijft bewijst niets over de uitgebrachte client. De v1-implementatie blijft daarom bestaan, uitsluitend voor die test: `v2_only_invariant_test.dart` bewaakt dat geen enkel bestand in `lib/` het formaat nog kiest, dat een productiematig gebouwde coordinator alleen in `__pleya_pref_v2/` schrijft, en dat een volledige levenscyclus over een store vol v1-records die records ongemoeid laat. v2-only is daarmee een invariant, geen standaardwaarde van een omkeerbare vlag.

<a id="dec-061"></a>

## DEC-061: Reconciliatie heeft één scheduler, status heeft drie assen, en afgeleide schermstaat wordt gericht ongeldig verklaard

**Date:** 2026-08-21
**Status:** accepted
**Context:** Fase A blok 2 raakte vier dingen die elk op zichzelf klein lijken en samen bepalen of de sync merkbaar werkt. Er was geen plek die zei wánneer er gereconcilieerd wordt: boot deed het, inschakelen deed het, en een profielwissel deed niets, terwijl de scope per aanroep wél opnieuw werd gelezen. Er was één `state`-veld, dus een geslaagde losse write zette `success` en wiste daarmee een quotastop, een transportfout en de legacy-peer-waarschuwing uit beeld terwijl ze nog waar waren. Een remote apply schreef netjes naar `SharedPreferences` en stopte daar: `HiddenLibrariesProvider` had zijn set bij constructie gelezen, `HomeLayoutProvider` bewaakte zichzelf met `if (_isInitialized) return`, en `LibrariesProvider` bakte de volgorde in zijn lijst, dus de waarde klopte en het scherm niet tot een herstart. En de enige merge in de engine werd gedispatcht met een hardgecodeerde `if` op een sleutelprefix, waardoor niets anders ooit een merge kon krijgen.
**Decision:** `PreferenceReconcileScheduler` bezit alle triggers (`boot`, `enabled`, `foreground`, `accountChanged`, `profileChanged`, `imported`, `reset`). Triggers uit dezelfde turn worden één run; een trigger tijdens een lopende run levert precies één vervolgrun. Het coalescingvenster is een microtask, geen `Future.delayed`: deterministisch in een test en niet af te stellen tot een correctheidsbug. Wat een run doet volgt uit de trigger, niet uit de aanroepplek: een import of reset trekt de store niet eerst binnen, want lokaal is dan de bron. Een profielwissel wordt door de engine zelf opgemerkt aan een schrijfactie op `active_app_profile_id`, dus elk pad dat van profiel wisselt is gedekt, ook de bootstrap en de opruiming. `PreferenceSyncStatus` bestaat uit drie assen: `availability` (uit, niet beschikbaar, klaar), `activity` (idle, syncing) en `health` (healthy, warning, error, quota), plus `legacyPeerDetected` als eigenschap van het account. De acht toestanden uit het plan zijn een afgeleide getter, dus niets schrijft nog een toestand en niets kan er dus een overschrijven; `raise` verlaagt nooit, en alleen een geslaagde volledige reconcile mag health opschonen, want alleen die heeft alles bekeken. `PreferenceRefreshFamily` staat in de policy naast alles wat de registry al van een sleutel weet, en `PreferenceRefreshBus` meldt per batch wélke families verlopen zijn; de providers herladen hun eigen plak. `PreferenceMergeRegistry` vervangt de hardgecodeerde `if`: een familie registreert `merge(local, remote)` onder de naam die in de policy staat, en de engine leert nooit wat de waarden betekenen.
**Consequences:** De merge werkt nu ook uitgaand, en dat was de asymmetrie die fase B blokkeerde. Voor de serverlijsten betekent het: een lokale wijziging houdt de entries in de store die van een server zijn waar dit toestel niets over kan zeggen, terwijl een bewuste verwijdering op een gedeelde server gewoon doorreist. Een uitgaande merge die de store niet kan lezen schrijft niet: overschrijven op basis van een mislukte read is precies hoe je andermans data wist. Datzelfde nalopen bracht een echte bug boven die door de v2-sleutelvorm was ontstaan: de prune vergeleek een genamespacete cloudsleutel met een kale basissleutel, dus de bescherming "staat lokaal, alleen niet syncbaar" deed onder v2 helemaal niets en een lijst met uitsluitend local-folder-entries werd bij elke reconcile uit de store verwijderd. De vergelijking gaat nu over basissleutels; twee tests leggen beide takken vast en de test is rood op de oude vergelijking. Native is er alleen gewijzigd waar een contractgat aantoonbaar was, en dat waren er twee van de negen auditpunten: er was geen `deinit` met `removeObserver`, en `NSUbiquityIdentityDidChange` werd nergens waargenomen, waardoor uitloggen tijdens een sessie de status gezond liet terwijl elke write nergens heen ging. Het bufferen van notificaties die vóór de Dart-subscriptie binnenkomen is bewust **niet** gebouwd: elk pad dat abonneert reconcilieert ook, dus de eerstvolgende read draagt die informatie al. De volledige audit staat in `docs/qa/icloud-kvs-native-audit.md`. Wat dit alles niet bewijst blijft staan: een fake `MethodChannel` toont geen echte iCloud-sync tussen toestellen, en de matrix in `docs/qa/preference-sync-and-playback-matrix.md` is nog open. Volledige suite 4068 groen en dezelfde 15 rood als op `8fea407`; `ci_checks.sh` groen op SDK 3.44.0.
## DEC-062: Tautulli-kijkgeschiedenis als bron voor de bestaande smaakengine, servergebonden gekoppeld en profielgebonden verwerkt

**Date:** 2026-08-21
**Status:** accepted

**Context:** De on-device smaakengine uit DEC-004 leert alleen van wat er in Pleya zelf is afgespeeld. Wie zijn Plex-server al jaren via andere clients gebruikt houdt dus een leeg smaakprofiel terwijl Tautulli die geschiedenis compleet heeft. Drie fouten in de scorer moesten daarvoor weg, anders versterkt een import van een jaar geschiedenis de vertekeningen in plaats van ze op te lossen: elke uitgekeken aflevering leverde een volle `+1.0`-rij met de *show*-genres (twintig afleveringen telden als twintig onafhankelijke bewijzen), `isWarm` telde ruwe databaserijen inclusief negatieve, en één dismissal in een dimensie zonder positief signaal kwam via de `maxAbs`-deler precies op `-1.0` uit terwijl `maxOf`/`top2Of` datzelfde signaal daarna weggooiden.

**Decision:**

*Adapter, geen tweede engine.* Tautulli levert genormaliseerde kijkinteracties aan dezelfde `MediaInteractions`-tabel en dezelfde `AffinityEngine`. Er komt geen aanbevelingsengine op Pleya Server en geen tweede rangschikking.

*De koppeling is servergebonden, de data profielgebonden.* Een Tautulli-instance monitort een Plex-*server*, en de beheerder autoriseert hem één keer voor die server. `TautulliServerIntegration` staat daarom onder de ongeprefixte sleutel `tautulli_integration_{machineIdentifier}` in plaats van onder een `user_{uuid}_`-sleutel, zodat elk lokaal profiel dat die server heeft ervan profiteert zonder de admincredential te bezitten. De opslag is even goed beschermd als voorheen: `CredentialVault.protect`/`reveal` zijn profielloze statics op een willekeurige string, dus alleen de sleutelnaam verandert, niet het beschermingsniveau. Wat wél nodig was: `tautulli_integration_` is toegevoegd aan `SettingsExportService._denyPrefixes`, want een sleutel zonder `user_`-prefix valt anders rechtstreeks door naar `isExportable`.

*Configureren vraagt adminrecht, consumeren niet.* `isOwnerOrAdmin(serverId)` gate't het Tautulli-scherm, het koppelen, het wijzigen van de policy en het ontkoppelen, en dezelfde controle staat nog eens in `TautulliProvider.commit`/`disconnect`/`setHistoryForRecommendations` zodat een codepad de UI-gate niet kan omzeilen. Een gewoon profiel dat de server heeft, gebruikt de door de beheerder geautoriseerde integratie zonder zelf admin te zijn. Dat verzwakt de privacygrens niet: elke import blijft exact gebonden aan het plex.tv-account-id van het actieve profiel, dat `plexSelfAccountIdIn` per profiel oplost en dat `null` teruggeeft zodra het zou moeten raden. Geschiedenis van verschillende gebruikers wordt daardoor nooit gemengd.

*Vier zaken die apart moeten blijven.* Het integratierecord scheidt de adminpolicy (`useHistoryForRecommendations`, `bool?`), de verbindingsstand (`connectionState`), de aanwezigheid van de credential (`token`, nullable) en de bronserver (`machineIdentifier`). Ze lopen echt uiteen: raakt de vault-sleutel kwijt, dan is de token onleesbaar terwijl de policy nog geldig is. De oude per-profiel-store gooide in dat geval het hele record weg, waarmee een expliciete "uit" stilzwijgend terugviel op de default "aan"; `TautulliServerIntegration.decode` laat de credential vallen en houdt de rest.

*Default aan zonder migratiecode.* De policy is `bool?`. `null` betekent "nooit expliciet gekozen" en leest als aan, dus elke bestaande geldige koppeling blijft werken. Alleen een expliciete `false` wordt weggeschreven. Herkoppelen van dezelfde `machineIdentifier` behoudt die keuze (`fromSession(existing: …)`); alleen een werkelijk nieuwe server begint op de default.

*Uitsluiten in plaats van wissen, via een whitelist.* Het scoringsfilter is `NOT (source = 'tautulli' AND (source_server_id IS NULL OR source_server_id NOT IN (…)))`. Lokale rijen matchen het binnenste predicaat nooit en tellen dus altijd mee. Een lege verzameling levert `NOT (source = 'tautulli')` op, nooit een lege `IN ()`. Alles wat niet expliciet is ingeschakeld valt gesloten: policy uit, ontkoppeld, credential onleesbaar, onbekende server, `source_server_id` NULL. `AffinitySnapshots.enabledKey` bewaart de gesorteerde verzameling, want het omzetten van de vlag verandert de rijtelling noch de nieuwste timestamp; zonder die kolom zou de versheidscheck de wissel niet zien.

*Ontkoppelen sluit uit maar wist niet.* De credential verdwijnt, `connectionState` wordt `disconnected`, de policy blijft staan en de geïmporteerde rijen blijven bewaard. Cursors blijven ook staan, zodat herkoppelen incrementeel hervat in plaats van een jaar opnieuw te downloaden.

*Twee botsende legacy-koppelingen falen gesloten.* Meerdere profielen konden elk een eigen `user_{uuid}_tautulli_session` voor dezelfde server hebben. Prefs-sleutels dragen geen recency, dus "de nieuwste wint" bestaat niet en kiezen op profielvolgorde zou betekenen dat de URL en de credential van het huishouden afhangen van wie het eerst inlogt. Identieke koppelingen (zelfde URL, modus en token) zijn een duplicaat en worden weggegooid. Verschillende koppelingen zetten `hasUnresolvedConflict` op het overlevende record, wat import uitschakelt tot een beheerder opnieuw koppelt; credentials worden nooit samengevoegd en de log noemt alleen de categorie.

*Serieverzadiging in de pure scorer.* `TasteEvent.evidenceKey` is `seriesKey ?? globalKey`. Positieve events groeperen daarop, het n-de event telt `1/n`, cumulatief geplafonneerd op `kSeriesEvidenceCap = 3.0`. H(11) is ongeveer 3,02, dus een serie verzadigt rond aflevering twaalf en weegt nooit zwaarder dan drie titels. Een film heeft `evidenceKey == globalKey`, dus n=1 en factor 1,0; een rewatch wordt n=2 (0,5) en n=3 (0,33), wat meteen de gevraagde afnemende rewatch-bonus is, centraal geregeld in plaats van in de importer. Binnen een groep wordt op *gedempt* gewicht gesorteerd, dus de nieuwste afleveringen pakken de zwaarste plekken en een oude binge vervaagt met de bestaande 90-dagen-decay.

*Warmte op unieke titels.* `isWarm` telt voortaan `titleCount`, het aantal onderscheiden evidence-sleutels met netto positief bewijs, en de drempel is `kWarmDistinctTitles = 8`. `eventCount` blijft de ruwe rijtelling omdat de versheidscheck daarop staat. `AffinityVector.toJson` draagt `'v': 2`; een snapshot met een lagere versie geldt als stale, wat zelfhelend is en geen migratie vraagt.

*Negatieve affiniteit als apart, begrensd kanaal.* `dims` bevat uitsluitend positieve waarden, genormaliseerd op de sterkste positieve. Dislikes krijgen een eigen kanaal, `penalties`: `min(kPenaltyMax, magnitude / kPenaltyEvidenceUnit)` met `kPenaltyEvidenceUnit = 1.5` en `kPenaltyMax = 1.0`, rauw en niet genormaliseerd, want normaliseren op de grootste magnitude was precies de oorzaak van de `-1`-klap. Eén verwijdering uit Verder kijken (gewicht 0,3) geeft 0,2; vijf herhaalde signalen bereiken de cap. `recommendationScore` trekt een gedempte som af, geplafonneerd op `kMaxTotalPenalty = 2.0`, terwijl de genre-term positief al tot 4,5 levert. `topFeatures` vetot een feature met penalty vanaf `kTopFeaturePenaltyVeto (0.5)`. Een vroeg afgebroken Tautulli-playback levert nooit een negatief signaal.

*Het echte API-contract.* `get_history` krijgt `grouping: 0` (de standaard groepeert opeenvolgende plays tot één synthetische rij met `group_count`/`group_ids`, waardoor `row_id` onbruikbaar wordt als idempotentiesleutel), `include_activity: 0`, `order_column: date`, `order_dir: desc`, en `after`/`before` als inclusieve dagbounds. `start` blijft een pagination-offset en is nooit een datum.

*`duration` is speeltijd, niet mediaduur.* `plexpy/datafactory.py` schrijft binnen `get_history` letterlijk `'duration': item['play_duration']` naast `'play_duration': item['play_duration']`, en die waarde is `SUM(stopped - started) - SUM(paused_counter)`. De mediaduur zit niet in deze respons; die is alleen intern de noemer voor `percent_complete`. Omdat dezelfde sleutel in `get_activity` wél de mediaduur is (in milliseconden), heet het veld in het model `playSeconds` en leest het `play_duration` met `duration` als fallback. Het bestaande veld `duration` blijft ongewijzigd voor bestaande callers.

*Signalen.* `watched_status >= 1` of `percent_complete >= 85` wordt `completed` (+1,0); 50 tot 85 wordt `partial` (+0,4); daaronder wordt genegeerd. De OR is nodig, niet cosmetisch: de gemeten fixture bevat een rij met `watched_status: 1` bij `percent_complete: 82`, want `check_watched` gebruikt de drempel die de beheerder zelf instelt.

*Retentie: één eerlijk contract.* `insertMediaInteraction` snoeide al op 365 dagen én op de nieuwste 5000 rijen per profiel (`ORDER BY occurred_at DESC LIMIT -1 OFFSET 5000`). Een backfill loopt aflopend naar ouder, dus zodra het profiel vol staat ligt elke volgende backfillrij per definitie voorbij die offset en wordt hij in dezelfde call weer verwijderd. Het contract is daarom expliciet gemaakt: **Pleya bewaart de meest recente `kProfileInteractionCap` (5000) interacties per profiel, binnen een maximale leeftijd van 365 dagen; die 365 dagen zijn een bovengrens op de leeftijd, geen garantie dat een druk jaar er volledig in past.** Elke aflopende pass leest na elke pagina de ongefilterde telling en stopt op de cap met `backfillState = 'retentionCap'`, dus er wordt geen pagina opgehaald waarvan vaststaat dat hij weggeprund wordt. De forward pass stopt daar niet op: nieuwe events zijn de nieuwste en verdringen de oudste. Zakt de telling later onder `kBackfillResumeFraction (0.9)` van de cap doordat rijen verjaard zijn, dan hervat backfill.

*Het backfillvenster is bevroren.* De bovengrens wordt één keer vastgezet op de dag van het oudste verwerkte record en verschuift daarna nooit; `backfillOffset` is de enige cursor erbinnen. Daarmee bestaat het geval "een kalenderdag met meer records dan één pass aankan" niet meer als valkuil: de offset loopt over meerdere runs dwars door die dag heen in plaats van zich er opnieuw op te ankeren. Omdat de lijst aflopend op datum is, telt de offset vanaf de nieuwe kant, en de dagelijks stijgende 365-dagenbodem snoeit alleen aan de oude kant zonder de offset te verschuiven. Restrisico: wist een beheerder oude history tijdens een lopende backfill, dan schuiven rijen op en kan de offset er enkele overslaan. Gevolg is een gat in oude geschiedenis, geen corruptie.

*Idempotentie en cross-source-deduplicatie.* `sourceEventId = 'tautulli:{machineIdentifier}:{rowId}'` met een partiële unieke index op `(profile_id, source_event_id) WHERE source_event_id IS NOT NULL`. De importer vraagt bovendien vooraf op welke event-ids al bestaan: `insertOrIgnore` zou ze stilzwijgend laten vallen, en dan zou elke overlappende forward pass eruitzien als nieuwe data en een overbodige herbouw uitlokken. Een Tautulli-event wordt daarnaast onderdrukt door een semantisch equivalente positieve lokale playbackinteractie (`source = 'local' AND event_weight > 0`, zelfde profiel, zelfde `global_key`, binnen zes uur). De `event_weight > 0`-clausule is het punt: een dismissal mag nooit gelden als bewijs dat de view al geregistreerd was. Er gaat één gebundelde query per pagina uit, niet één per rij.

*Lifecycle-guards.* De import-lock is statisch op `'{profileId}|{serverId}'` en wordt in een `finally` vrijgegeven. Vóór elke schrijfactie worden twee dingen opnieuw gecontroleerd: of dit nog het actieve profiel is, en of de in-memory epoch-teller nog gelijk is aan die bij de start. Die tweede is nodig omdat `deleteProfile` eerst `deleteRecommendationDataForProfile` aanroept terwijl het profiel nog actief is, en omdat Plex Home-profielen nooit in de `Profiles`-tabel staan (`Profile.virtualPlexHome`), zodat een bestaanscheck daar niets bewijst. Dart is single-threaded per isolate en de check staat direct vóór de write, wat het venster tot het praktische minimum sluit; het is nadrukkelijk geen transactie over beide operaties heen. `fetchImportHistory` hercontroleert per pagina of import nog is toegestaan, zodat een beheerder die halverwege uitzet de lopende sync ziet stoppen zonder halve staat.

*De credentialgrens.* `TautulliImportAccess` biedt alleen `enabledImportServerIds()` en `fetchImportHistory(serverId, userId: …)`. Er is geen publiek veld en geen getter waarlangs UI-code of een ander profiel de token bereikt, en de enige uitgaande call is een `get_history` met vastgezet `user_id`. Binnen één Dart-isolate bestaat geen taalgrens die geheugen afschermt, dus dit is een API-grens en geen sandbox; die claim wordt niet groter gemaakt dan hij is.

*Addendum 24 september 2026 (DEC-132).* Twee namen in deze tekst zijn ingehaald door de code:
`SettingsExportService._denyPrefixes` is vervangen door de registry in
`lib/services/preferences/preference_sync_policy.dart` (onbekende sleutel is `localOnly`), en
`fetchImportHistory` neemt `profileId`, niet `userId` (`lib/services/tautulli/tautulli_import_access.dart`).
Het gedrag is zoals hier bedoeld; alleen de namen verschoven.

*Bredere kandidatenpool.* `CandidatePool` voegt per server vier lagen samen: de al geladen hub-items, `fetchRecentlyAdded` (12u TTL), top-rated per bibliotheek en een deterministisch roterende steekproef uit de oudste toevoegingen (beide 24u TTL). Dat is een bronreparatie: "Verborgen parels" eist items ouder dan 90 dagen maar kreeg uitsluitend recent-toegevoegd voer. Het budget is `1 + 2 * kMaxLibraries = 13` calls per server per 24u, gehaald door `totalCount` uit de top-rated pagina te hergebruiken voor de offset in plaats van er een probe-call aan te besteden. Top Picks-items worden nu ook uitgesloten van Verborgen parels.

*Serverpopulariteit blijft buiten scope.* `get_home_stats` wordt niet toegevoegd, ook niet als ongebruikte clientmethode, model of fixture. De integratie gebruikt uitsluitend de kijkgeschiedenis van de exact gekoppelde actieve gebruiker; geaggregeerd gedrag van andere servergebruikers wordt niet opgehaald en krijgt geen gewicht en geen verborgen prior.

**Consequences:**

Schema v19 voegt `source`, `sourceEventId`, `sourceServerId`, `completionPercent` en `playSeconds` toe aan `MediaInteractions`, `enabledKey` aan `AffinitySnapshots`, en de tabel `HistorySyncCursors`. Alle nieuwe kolommen zijn nullable of hebben een default, dus bestaande rijen blijven geldig. De partiële unieke index wordt met `customStatement` gemaakt in `onCreate` én in het v19-blok, want drift's `createAll()` kent geen partiële index. Er is geen `SchemaVerifier` in dit project; v19 wordt net als v14 tot en met v18 getest via een in-memory upgrade en `_ignoreAlreadyExists`.

Wat bewust open blijft staan:

- **Een adminbeslissing repliceert niet naar een tweede toestel.** Er bestaat geen laag die dat kan. Plex is voor prefs alleen-lezen (`/:/prefs` komt in heel `lib/` één keer voor, als GET), Tautulli's API kent geen generieke setter (alleen `sql`, `backup_config`, `backup_db`, `restart` en `update` schrijven, en Pleya heeft niets te zoeken in andermans database), en de Go-service in `server/` is de Pleya Share-relay zonder configuratie-endpoint. iCloud KVS gooit sleutels van een ander profiel weg en staat standaard uit. Een tweede toestel heeft dus een eigen adminkoppeling nodig en begint daarbij op de default (aan). Cross-device serverpolicy wordt niet geclaimd.
- Bestaande episode-interacties met rijke metadata hebben geen `seriesKey` en krijgen geen rollup met terugwerkende kracht; ze verdwijnen via decay en retentie.
- Er is geen batch-hydratie van rating keys in de codebase. De importer resolvet per distincte titel met begrensde concurrency: voor een binge van twintig afleveringen is dat één call (de serie), voor driehonderd losse films driehonderd. Vandaar de paginacap en de gescheiden backfill.
- Een legacy Tautulli-sessie zonder `pms_identifier` blijft profielgebonden werken voor de aanwezigheidsoppervlakken en importeert niet, tot iemand opnieuw koppelt.
- `settings.personalizedRecommendationsDescription` is niet herschreven: de bestaande tekst zegt al "Nothing leaves your device", wat sterker is dan de geplande formulering, en herschrijven zou veertien andere locales invalideren zonder winst.

<a id="dec-063"></a>

## DEC-063: Pleya Unified TV 2026 — architectuurbaseline, supersedes en afbakening

**Date:** 2026-08-29
**Status:** accepted
**Context:** [docs/tvos-unified-experience.md](tvos-unified-experience.md) is de goedgekeurde baseline voor een unified multi-server catalogus (Films/Series over alle geconfigureerde bronnen heen) met een nieuwe TV-shell erbovenop, uitgevoerd in tien fases (hoofdstuk 27). Fase 0 legt het contract vast vóórdat er productiecode wordt geraakt. Hoofdstuk 4 van dat document maakt zes architectuurbesluiten die niet per fase heropend mogen worden, en het document raakt daarnaast drie bestaande beslissingen: DEC-023 (mobiele navigatie) beschrijft alleen het huidige, niet-unified gedrag; DEC-002 noemt merkkleurwaarden die de code sinds hoofdstuk 34.1 al is voorbijgelopen; en DEC-020 (watchlist-verwijdering) moet expliciet worden afgebakend tegen de nieuwe source picker, want beide raken "welke bron" voor hetzelfde media-item.
**Decision:**

*De zes harde architectuurbesluiten uit hoofdstuk 4* (letterlijk overgenomen, niet heropend):

1. **MediaItem blijft één concrete bron** (4.1). Geen `List<Server>` of "active server" op `MediaItem`: playback, metadata-refresh, verwijderen, tracks/media-versies, play queues en watch-state-events blijven allemaal aan één concrete server gebonden.
2. **Een nieuwe projectielaag komt boven MediaItem, niet erin** (4.2). `UnifiedMediaSource` (één concrete bron plus server-/library-identiteit en availability) en `UnifiedMediaGroup` (identiteit, lijst van sources, representatieve bron, watch-state, coverage) zijn zuivere presentatie-/aggregatiemodellen.
3. **Eén centrale identiteitspijplijn** (4.3). Home, Films, Series, Search, Verder kijken en Watchlist krijgen geen eigen dedupalgoritme; candidate bucketing, externe-ID-verrijking, identiteitsbewijzen, conflictcontrole, grouping, bronresolutie en coverage lopen door één gedeelde service.
4. **Bronkeuze gebeurt vóór de bestaande route** (4.4). Een `UnifiedMediaGroup` met meerdere bronnen gaat via een picker naar één concreet `MediaItem`, en pas dán de bestaande Pleya-flow in. De speler blijft vrij van unified-cataloguslogica.
5. **Bibliotheken blijft bestaan** (4.5). Films en Series zijn de dagelijkse globale catalogus; Mijn Pleya ▸ Bibliotheken blijft de geavanceerde, brongebonden weergave (per-library selectie, Recommended, Browse, Collections, Playlists, backend-specifieke filters, folder browsing, metadata vernieuwen, scan/analyse/prullenbak, tonen/verbergen/ordenen).
6. **Writes zijn standaard brongebonden, en rangorde kent geen willekeur** (4.6 + 4.7 samengevoegd tot één besluit, want beide gaan over hetzelfde: een mutatie mag nooit per ongeluk op de verkeerde bron landen). Lezen mag gegroepeerd; afspelen, details, metadata-refresh en verwijderen werken altijd op de gekozen bron, behalve het expliciete groepscontract van hoofdstuk 13 (Verwijder uit Verder kijken) en de expliciete "Alle bronnen"-optie bij Markeer bekeken. De eerste server die antwoordt wordt nooit automatisch artwork-, playback- of destructive-actionbron; elke rangorde krijgt de vaste tie-break `preferred source → online state → metadata completeness → artwork completeness → quality information → server name → server id → item id`.

*PARTIAL supersede van [DEC-023](#dec-023), uitsluitend het TV/tvOS-deel.* DEC-023 legt vast dat op mobiel Mijn Pleya de enige persoonlijke ingang is, via `showsHeaderAccountMenu(isMobile:)`/`getVisibleTabs`, en dat desktop en tvOS het bestaande headermenu houden omdat hun sidebar Mijn Pleya nooit rendert. Pleya Unified TV 2026 vervangt op tvOS de bestaande sidebar-gebaseerde shell door de nieuwe TV-shell van hoofdstuk 6, met Mijn Pleya als geneste navigator (hoofdstuk 6.3) en een eigen focuscontract (hoofdstuk 7). Die TV-specifieke navigatiewijziging valt dus buiten wat DEC-023 beschreef toen `side_navigation_rail.dart` op tvOS `null` teruggaf voor Mijn Pleya. Deze supersede raakt **uitsluitend het TV/tvOS-gedeelte** van DEC-023: de mobiele bar-samenstelling, `showsHeaderAccountMenu`, `AccountUiActions` en de gehele redenering over `discover_screen.dart` op mobiel blijven ongewijzigd van kracht. Dit is geen correctie van een fout in DEC-023 — die beslissing was correct voor de situatie die hij beschreef — maar een scopewijziging op het tvOS-pad die met de nieuwe shell ontstaat.

*Supersede van uitsluitend het kleurwaardedeel van [DEC-002](#dec-002).* DEC-002 legt `kAccent = #F42B1F` en `kAccentAlt = #F68F16` vast als gesampled uit het Pleya-logo. `lib/theme/mono_theme.dart` draagt inmiddels `kAccent = #E5140F` en `kAccentAlt = #FFB020` (hoofdstuk 34, 34.1) zonder dat DEC-002 was bijgewerkt. Deze paragraaf haalt die drift in: de twee hexwaarden in DEC-002 zijn vervangen door `#E5140F`/`#FFB020` als de canonieke merkkleuren. Het **Pleya-brandprincipe** uit DEC-002 — kleuren gesampled uit het echte logo, rood plus amber als paar, spaarzaam toegepast op logo/progress/badges/selection/actieve navigatie en nooit als algemene knop- of paginafill, BuildMind-paars/-blauw bewust buiten de app-UI — blijft **onverkort geldig** en wordt hier bevestigd, niet heropend.

*Afbakening tegen [DEC-020](#dec-020).* DEC-020 legt vast dat watchlist-verwijdering een titel uit **alle** `WatchlistMembership`-records tegelijk haalt, zonder bronkeuze — dat blijft ongewijzigd. De source picker uit hoofdstuk 14 introduceert géén bronkeuze voor verwijderen uit de watchlist. De picker geldt uitsluitend voor: availability tonen (hoofdstuk 14.7/14.8), een item openen, de detailpagina met source switching (hoofdstuk 15), en afspelen. Watchlist-add/-remove, de partially-failed-afhandeling en de ordinale bronvolgorde uit DEC-020 lopen buiten de unified-picker om.

*Cross-server mergen van Pleya Server, local en Pleya Share.* Zoals hoofdstuk 11 en 33.6 (conflictpunt 3) al specificeren: een `UnifiedMediaGroup` mag een Pleya Server-, local- of Pleya Share-bron als **single-source** groep bevatten, maar die bronnen worden **niet** cross-server gemerged met Plex- of Jellyfin-bronnen, noch onderling met elkaar. Waar de goedgekeurde mockups "Emby" tonen is dat te lezen als Pleya Server of Pleya Share. *Bijgesteld door [DEC-141](#dec-141-emby-als-variant-van-de-jellyfin-backend):* Emby bestaat sinds oktober 2026 als variant van de Jellyfin-backend en merget zoals Jellyfin. *Bijgesteld door [DEC-192](#dec-192-pleya-server-voegt-mee-in-de-unified-bibliotheek-op-bewezen-providernummers):* Pleya Server merget sinds 29 oktober 2026 op bewezen providernummers; de local-uitzondering (Pleya Share) blijft.
**Consequences:** DEC-023, DEC-002 en DEC-020 blijven allemaal `accepted` en worden niet op `superseded` gezet: dit is per paragraaf een partiële supersede/afbakening, geen vervanging van de hele beslissing. Toekomstige lezers van DEC-002 moeten de kleurwaarden hier lezen, niet de oorspronkelijke hexcodes; toekomstige lezers van DEC-023 moeten voor tvOS naar hoofdstuk 6/7 van het unified-plan, voor mobiel blijft DEC-023 zelf de bron. De zes architectuurbesluiten hierboven zijn vanaf nu bindend voor elke fase van Pleya Unified TV 2026 en worden, net als de rest van dit besluit, niet per fase herwogen — een latere fase die een van deze punten wil heropenen heeft een nieuw ADR nodig, geen stille afwijking in code of plan.


<a id="dec-064"></a>

## DEC-064: Films en Series zijn twee niveaus — discovery landing en complete catalogus

**Date:** 2026-08-30
**Status:** accepted
**Context:** Hoofdstuk 10.2 van [docs/tvos-unified-experience.md](tvos-unified-experience.md) beschreef Films en Series als één gridpagina: "Geen grote hero op deze pagina's. Vaste topnav. Een compacte sticky page header. Grid met 6–7 kolommen." Fase 5 heeft dat gebouwd en is daar vrijwel mee klaar. Michel heeft daarna de actuele Netflix TV-interface 2025/2026 als primaire compositiereferentie aangeleverd, en die laat een fundamenteel ander model zien voor het rootniveau van een contentbestemming: row-based discovery waarin focus de compositie verandert, buren zichtbaar blijven en metadata voornamelijk bij het gefocuste item verschijnt. Dat botst frontaal met de gridformulering van 10.2. Het conflict is niet in de presentatielaag op te vangen: het verandert het aantal routes, de betekenis van de fase-5 Definition of Done en de status van negentien bestaande goldens. Het is bovendien vier keer eerder als "fase 5 ziet er niet Netflix-achtig genoeg uit" teruggekomen, terwijl de werkelijke oorzaak was dat twee dragende onderdelen van dat eindbeeld — discovery-projecties en horizontale rootnavigatie — bewust nog niet gebouwd waren.
**Decision:** Films en Series worden **twee niveaus**, geen twee alternatieven.

1. **`Films` / `Series` (root) = discovery landing.** Row-based, focus verandert de compositie, buren blijven zichtbaar, metadata verschijnt voornamelijk bij focus, landscape/wide presentatie waar de artwork dat toelaat. Minimale chrome: **geen** permanente `[Alle bronnen] [Filters] [Sorteren]` boven de eerste rail. Hoofdstuk 10.2a.
2. **`Films ▸ Alles bekijken` / `Series ▸ Alles bekijken` = complete catalogus.** Stabiel 2:3-postergrid, witte focusring met kleine scale en lift, géén expanded landscape-transformatie, volledige filters en sortering. Hoofdstuk 10.2b. Dit is exact wat fase 5 al gebouwd heeft.
3. **"Alles bekijken" is een eerste-klas route**, remote-first bereikbaar — geen minuscuul tekstlinkje.

*Fasegrens.* Fase 5 heet vanaf nu **Unified Complete Catalog** en levert niveau 2. Fase 6 heet **Unified Discovery** en levert niveau 1, plus Home-, Search- en Continue Watching-projecties, `TvDiscoveryRail` en de expanded-focuspresentatie. Discovery-rows komen **uitsluitend** uit de fase-6 projectielaag; een TV-widget mag nooit zelf een pseudo-discoveryhub uit de complete catalogus construeren.

*Fase-5 acceptatie geamendeerd.* De eis is niet langer "fase 5 moet eruitzien als de definitieve Netflix Films-pagina" — met de tweeniveaustructuur is dat de verkeerde eis. De eis is dat All Movies en All Series een uitstekende premium TV-catalogusgrid zijn: mooie posters, goede schaal, witte focus, sterke filtermodal, geen databasegevoel, goede typografie, snelle remote-navigatie. Er volgt **geen** nieuwe fase-5-ontwerpronde.

*Topnavvolgorde.* De Netflix-referentie is leidend voor de compositie: `[profiel] [Zoeken] Home Series Films [Live TV] Mijn Pleya [Pleya]`. **Series staat vóór Films.** De bestaande volgorde in `navigation_tabs.dart` wint hier niet louter omdat hij al gecommit is. Actieve bestemming is een lichte/witte capsule. Live TV verschijnt op capability, maar zijn positie blijft stabiel tijdens een tijdelijke serveroutage.

*Conflictregister 33.6 punt 7 en 8, beide beslist.* Punt 7: geen generieke "Gepland"/"Beschikbaar"-badge in Films/Series; aanvraagstatus blijft op de surfaces met betrouwbare requestdata. Punt 8: geen "Onthoud mijn keuze"-optie; er zijn precies twee contracten — `preferredServerId` (profielbreed, automatische selectie) en last-used title source (alleen picker-initiële focus) — en er komt geen derde bij.
**Consequences:** Hoofdstuk 10 is herschreven naar 10.1 / 10.2a / 10.2b; hoofdstuk 27 fase 5 en 6 zijn hernoemd en uitgebreid; 33.6 punt 7 en 8 staan niet langer op `Open`. Het reeds gebouwde fase-5-werk — `TvUnifiedCatalogScreen`, `TvUnifiedMediaGrid`, `TvUnifiedMediaCard`, filter- en sorteerpanelen, paging, query-preferences, source counts, image-prefetch, focusstabiliteit — behoudt volledig zijn waarde en wordt herbestemd, niet weggegooid: het is precies het gereedschap voor "laat me gewoon mijn 500 films zien". De negentien fase-5-goldens blijven geldig als goldens van de *Alles bekijken*-ervaring. Wat wél verschuift is de betekenis van `tv_movies_screen.dart` en `tv_series_screen.dart`: die zijn vanaf nu de tweedeniveaubestemming, en blijven tot fase 6 rechtstreeks aan de topnav hangen als bewuste tussenstate. Het risico dat deze beslissing draagt is dat fase 6 aanzienlijk groter wordt dan oorspronkelijk begroot — hij draagt nu ook twee volledige landingsschermen en een herbruikbare discovery-rail — en dat de Netflix-achtige eindindruk pas na fase 7 zichtbaar wordt, omdat tot dan de oude zijbalk technisch blijft bestaan. Dat is een tussenstate, geen eindbeeld, en dit besluit legt vast dat dat verwacht gedrag is en geen regressie.


<a id="dec-065"></a>

## DEC-065: Visuele north star TV 2026 bevroren — acht referentiebeelden bindend voor fase 6–8

**Date:** 2026-08-30
**Status:** accepted
**Context:** Na DEC-064 is het volledige schermenstelsel als high-fidelity mockups uitgewerkt tegen de echte designtokens (HTML op 1920×1080, headless-Chromium-renders, echt TMDb-artwork) en in meerdere correctierondes door Michel beoordeeld: verticale compositie Home, topnav-positie tegen de Netflix-referentie, raildichtheid, focus-subtiliteit in de grids, de filtercategorie, het merk-lockup. Michel heeft de definitieve set expliciet bevroren ("Bevriezen").
**Decision:** De acht beelden in `docs/assets/tvos-unified/northstar/` (01-home t/m 08-mijn-pleya) zijn de bindende compositie- en hiërarchiereferentie voor fase 6, 7 en 8. Hoofdstuk 33 is ernaar herschreven (33.1–33.8; het conflictregister is hernummerd naar 33.10 en blijft van kracht; de 2025-referentieset is historisch). De beelden dragen daarnaast zes expliciete, goedgekeurde afwijkingen van de eerdere baseline of de huidige implementatie, die anders stilzwijgend zouden blijven:

1. **Topnav:** de cluster (zoekicoon + items) staat horizontaal gecentreerd; profielchip los uiterst links; rechts het **wordmark-lockup** `assets/branding/pleya_wordmark.png` (het P-merk op de positie van de letter P, gevolgd door LEYA) op navhoogte — niet het losse P-icoon met tekst ernaast.
2. **Home:** featured card ~66% van de hoogte (in-page, ~2.4:1) met daaronder alléén de peek van de eerste rij; een aparte focus-state (33.2) waarin de hero wegschuift en de CW-rail zijn volle expanded band met metadata toont.
3. **Landings:** rails uitsluitend in de canonieke providervolgorde met de bestaande i18n-labels (CW eerst wanneer gevuld, dan de aanbevelingsrijen); het gefocuste CW-item draagt de episode-still van de concrete aflevering waar beschikbaar; onderaan de view-all-regel als typografische regel.
4. **Catalogusgrid-focus:** witte ring rond het **artwork alléén**, kleine scale, lift en shadow; de footer krijgt géén fill en géén elevated behandeling. Dit wijkt af van de huidige fase-5-implementatie (ring om kaart+footer met `cardFocusFooterFill`) en wordt als fase-6-polish geïmplementeerd; de betrokken fase-5-goldens verschuiven dan mee.
5. **Filters:** de actieve categorie is een subtiele band met smalle indicatorstreep; wit blijft gereserveerd voor het daadwerkelijk gefocuste control.
6. **Mijn Pleya:** de hoofdstuk-18.1-groepen als tegelrijen met de serverstatus in de header (18.4, authfout in amber); menutegels schalen niet bij focus.

**Consequences:** Fase 6–8-werk wordt visueel geaccepteerd tegen deze beelden; afwijken van de set is een nieuw besluit, geen implementatiedetail. Punt 4 raakt bestaande fase-5-code en -goldens en is daarmee een bewuste, geregistreerde visuele wijziging. De getoonde titels en hun artwork zijn niet bindend; de beelden bevatten echt TMDb-artwork en dienen uitsluitend als interne designreferentie. De HTML-bronnen van de mockups leven buiten de repo; hoofdstuk 33 bevat de maten om ze te reproduceren.


<a id="dec-066"></a>

## DEC-066: Search unified projectie TV-only; Home-hero-activatie via de fase-4-coördinator

**Date:** 2026-08-31
**Status:** accepted
**Context:** `lib/services/unified_catalog/search_projection.dart` en `lib/services/unified_catalog/featured_selector.dart` waren gebouwd en grondig unit-getest (hoofdstuk 27 fase 6) maar hadden geen enkele production consumer, waardoor ze de `check-unused-code`/`check-unused-files`-CI-gates rood hielden. Twee wiringvragen vroegen om een expliciet besluit voordat ze production-wired konden worden: (1) `search_projection.dart` raakt `lib/screens/search_screen.dart`, het ene gedeelde zoekscherm voor desktop, mobiel én TV — een wijziging daar heeft potentieel bereik buiten de TV-fase; (2) `featured_selector.dart` voedt de Home-hero, en de huidige hero speelt zijn representative source rechtstreeks af (`navigateToMediaItem(billboard, playDirectly: true)`), wat botst met hoofdstuk 4.4's verbod op een representative-source-shortcut zodra de hero een `UnifiedMediaGroup` representeert.
**Decision:**

1. **Search: unified projectie uitsluitend op de TV-tak.** Binnen de bestaande gedeelde `SearchScreen` vertakt de resultaatpresentatie op `PlatformDetector.isTV()`, net als `discover_screen.dart` dat al doet voor zijn hero. TV rendert `TvDiscoveryRail`-secties (Films/Series/Afleveringen) uit `searchProjection(...)`, geactiveerd via `TvDiscoveryActivationMixin.activateDiscoveryGroup` — dezelfde mixin als de discovery-landings, geen tweede activation-implementatie. Collecties, afspeellijsten en personen blijven source-concreet, zoals hoofdstuk 16.1 al voorschrijft. Desktop en mobiel blijven het bestaande source-concrete resultatenpad gebruiken, ongewijzigd. Unified search op alle platforms is een apart, later productbesluit — niet in deze wiring meegenomen.
2. **Home-hero-activatie loopt voor een featured titel via de fase-4-coördinator.** `TvHomeProjectionProvider` (nieuw, profiel-scoped, sibling van `TvDiscoveryLandingProvider`) re-projecteert `DiscoverProvider.latestMovies` via `HomeProjectionService.projectHubs` en rankt met `FeaturedSelector`; `DiscoverProvider.hubs` vult alleen aan wanneer de primaire pool `FeaturedSelector.maxCount` niet vult. Presentatie blijft ongewijzigd op `DiscoverProvider.latestMovies` leunen (zelfde volgorde, aantal, autorotatie, focusgedrag) — dit is een datalaagwissel, geen redesign. Wanneer het item op het scherm een geprojecteerde featured group is, routeren de Play- en Meer info-pillen voortaan via `TvDiscoveryActivationMixin.activateDiscoveryGroup` (uitgebreid met `intent`/`playDirectly`-parameters) in plaats van de representative source direct af te spelen. Gevolg: een single-source titel gedraagt zich identiek aan vandaag; een multi-source titel toont voortaan de source picker in plaats van stilzwijgend één server te kiezen — een bewuste, gewenste gedragswijziging, geen regressie.
3. **Rowfocus-op-hero-gedrag blijft in fase 6 ongewijzigd** (zie hoofdstuk 27 fase 6/8 DoD, geamendeerd). `_setSpotlightDebounced`/`_tvRailRevealed` in `discover_screen.dart` zitten onder de spotlight-presentatie die fase 8 volledig vervangt; loskoppelen in fase 6 zou tijdelijke code bouwen die één fase later weer verdwijnt. Fase 8's Definition of Done krijgt dit expliciet als eigen sluitpunt.

**Consequences:** `search_projection.dart` en `featured_selector.dart` hebben nu echte production consumers; `check-unused-code`/`check-unused-files` zijn groen zonder suppressie. `lib/providers/tv_home_projection_provider.dart` is nieuw en profiel-scoped naast `TvDiscoveryLandingProvider` in `ProfileSessionScreen`. `lib/screens/tv/tv_discovery_activation_mixin.dart`'s `activateDiscoveryGroup` kreeg twee optionele parameters (`intent`, `playDirectly`), default gelijk aan het bestaande fase-6-gedrag — bestaande callers zijn ongewijzigd. De vier fase-0 Home-focus-baselinetests (`test/screens/discover_screen_test.dart`) blijven ongewijzigd groen. Punt 2's multi-source-picker-gedrag is een zichtbare wijziging op de Home-hero die vóór een eventuele TestFlight-release nog handmatig op een toestel bevestigd moet worden (hoofdstuk 36 sluit geautomatiseerde tests hier niet voor uit, maar hardware-acceptatie blijft apart).


<a id="dec-067"></a>

## DEC-067: De TV-hero dedupliceert in fase 6 en toont uitsluitend recente films

**Date:** 2026-08-31
**Status:** accepted
**Context:** [DEC-066](#dec-066) punt 2 liet de hero-*presentatie* bewust op `DiscoverProvider.latestMovies` staan en leverde alleen activatieveiligheid; hoofdstuk 27's fase-6 DoD schoof "geen duplicate hero-slide" daarmee door naar fase 8. Twee dingen bleken daaraan niet houdbaar. Ten eerste is het zichtbaar fout: de lichte cross-serverdedup in `data_aggregation_service.dart` klapt alleen *identieke* guids samen, dus één film die op twee servers onder twee guids staat nam twee rotatieslots — een gebruiker ziet dezelfde titel twee keer langskomen. Ten tweede was het architectonisch fout: de weergavelijst (`_latestMovies`) en de activatie-opzoeklijst (`featuredGroupFor` over de geprojecteerde pool) waren twee verschillende objecten, zodat "welke slide staat er nu" door twee bronnen beantwoord kon worden. Daarnaast beschreef hoofdstuk 9.5 nog een kandidaatketen waarin Top Picks, recent toegevoegde series en hubs de hero aanvulden zodra er te weinig recente films waren. Michel heeft beide punten expliciet beslist.
**Decision:**

1. **Hero-deduplicatie is fase-6-werk, niet fase-8-werk.** `TvHomeProjectionProvider.heroGroups` is de ene geordende hero-lijst en bepaalt drie dingen tegelijk: welke slides bestaan, hun volgorde, en bij welke `UnifiedMediaGroup` iedere zichtbare slide hoort. `discover_screen.dart`'s TV-pad roteert daarover en leest de groep van de slide zelf; `featuredGroupFor` blijft bestaan voor de billboards die géén hero-slide zijn (railfocus, en het on-deck/hub-fallbackitem bij een lege hero). De concrete `MediaItem` die de bestaande hero-widgets krijgen is presentatie — backdrop, clearlogo, titel, metadata — en activeert nooit rechtstreeks.
2. **De hero toont uitsluitend recent uitgebrachte films zolang de gededupliceerde pool niet leeg is.** Deduplicatie mag het aantal slides verkleinen; dat gat wordt niet gevuld met Top Picks, gepersonaliseerde hubs of recent toegevoegde series, en er is geen ondergrens waar naartoe wordt aangevuld. `FeaturedSelector.maxCount` blijft hoofdstuk 9.5's bovengrens van acht — dat is een plafond, geen vulling. Alleen bij een echt lege pool geldt het bestaande fallbackgedrag van `DiscoverScreen` (Continue Watching, dan hubs); er komt geen nieuwe fallbacksemantiek bij. Gemengde hero-kandidaten in fase 8 zouden een nieuw expliciet productbesluit vragen.
3. **`Rowfocus verandert de hero` blijft wél fase-8-werk.** Dat gedrag zit onder de spotlight-presentatie die fase 8 volledig vervangt; de deferral daarvan uit DEC-066 punt 3 blijft ongewijzigd van kracht. Fase 6 verandert de hero-dataset en de activatiegrens, niet de presentatie: geometrie, `_setSpotlightDebounced`, autoplaytiming, paginatie, focus en animatie zijn onaangeraakt, en het phone/desktop-heropad (de `latestMovies`-`PageView`) verandert niet.

**Consequences:** Hoofdstuk 9.5 is herschreven (kandidaatketen vervangen door de exclusiviteitsregel), hoofdstuk 27's fase-6 DoD claimt "geen duplicate hero-slide" nu zelf, en de fase-8 DoD verwijst er alleen nog naar. `featuredCandidates` is vervangen door `heroGroups`; `hasProjectedHero` en `projectedLatestMovies` zijn erbij gekomen om een *authoritatief* lege hero ("elke recente film is ongeschikt") te onderscheiden van een nog niet afgeronde projectie — voor de tweede houdt `DiscoverScreen` de rauwe `latestMovies`-hero aan, zodat het billboard tijdens een koude load niet leegvalt. Een titel waarvan de identity-pijplijn de gelijkheid niet kán bewijzen (twee conflicterende guids, hoofdstuk 11.4) levert één slide met één bron; het verbreden daarvan blijft `resolveMoreSources`' werk op activatiemoment (hoofdstuk 12.8/14.5), niet dat van de hero. Zeven productiepad-tests in `test/screens/discover_screen_tv_hero_test.dart` en de provider-tests dekken dit; drie ervan zijn rood tegen de oude hero.


<a id="dec-068"></a>

## DEC-068: De complete-catalogusactie staat naast de paginatitel en is de enige launcher

**Date:** 2026-08-31
**Status:** accepted
**Context:** [DEC-064](#dec-064) punt 3 eiste dat "Alles bekijken" een eerste-klas route is en geen "minuscuul tekstlinkje waar focus moeilijk komt". Drie tvOS-patronen voldoen daaraan: een compacte header-actie, een tegel aan het eind van een rail, of een sectierij onderaan de pagina. Fase 6 koos de derde, met het argument dat een paginabrede rij het enige doel is dat een afstandsbediening zonder mikken raakt: één keer omlaag vanaf de laatste rail, geen horizontale beweging. Dat argument klopte over *mikken* en niet over *afstand*. Het optimaliseerde het pad vanaf de onderkant van de pagina — waar een bladerende gebruiker eindigt — en negeerde het pad vanaf de bovenkant, waar iedere gebruiker begint. Wie Films opent omdat hij al zijn films wil zien moest eerst door elke discovery-rail heen. Een variant met de actie rechtsboven uitgelijnd is ook afgewogen en afgewezen: die ligt ruimtelijk te ver van de natuurlijke focus-entry en kost onnodige horizontale remote-navigatie.
**Decision:**

1. **De actie staat direct naast de paginatitel**, niet rechts uitgelijnd en niet onderaan: `Films   Alle films ›` en `Series   Alle series ›`. Vaste tussenruimte (`TvDiscoveryLayout.pageTitleActionGap`), geen `Spacer` — een lange vertaling schuift de actie iets verder naar buiten in plaats van hem tegen de rechtermarge te parkeren.
2. **Hij is zeer rustig.** Tekstactie met een kleine chevron, secundaire typografie op ongeveer de helft van de titelgrootte, gedempte inkt in rust, volle witte focusbehandeling wanneer gefocust. Geen pill, geen boxed button, geen toolbar-chip, geen Settings-rij. De paginatitel blijft dominant.
3. **De onderste "Alles bekijken"-rij verdwijnt.** Er is nog één primaire route naar de complete catalogus op de landing: minder duplicate chrome, een korter focuspad, duidelijkere spatial navigation, en één canonieke launcher als restauratiedoel.
4. **Focuspad.** De paginatitel zelf is niet focusbaar; de actie wel. Omlaag vanaf de actie landt op de huidige tegel van de eerste rail (`focusCurrent`, niet "de eerste tegel" — wie de rail al gelopen heeft houdt zijn plek). Omhoog vanaf de eerste rail keert terug naar de actie. Boven de header ligt de topnav, en die is fase 7.
5. **Routing en state veranderen niet.** De actie pusht exact de bestaande fase-5-catalogus (`TvMoviesScreen` / `TvSeriesScreen`); geen tweede scherm, provider, catalog engine, query-state, paging of filterset. Er komt ook geen aparte `Ontdekken`-tab bij: de discovery-landing *is* de defaultpagina.

**Consequences:** `TvViewAllAction` is herschreven van een paginabrede rij naar een compacte tekstactie; `title`+`actionLabel` zijn één `label` geworden en de i18n-sleutel `unifiedCatalog.discovery.viewAll` ("Alles bekijken") is uit alle zestien locales verwijderd omdat hij nergens meer gerenderd wordt. `TvDiscoveryLayout` verliest `viewAllRowHeight`, `viewAllTitleFontSize` en `viewAllOutline` en wint `viewAllPaddingVertical` en `pageTitleActionGap`. De landing houdt zijn rails nu ook in een `GlobalKey<TvDiscoveryRailState>` bij, zodat omlaag vanuit de header de eerste rail kan bereiken. Eén bestaande testeigenschap is bewust vervallen: de landing bewaarde een niet-nul scrollpositie over een push+pop heen, en dat kán niet meer wanneer de teruggezette focus in de header ligt — de header in beeld brengen ís scrollen. De test bewijst nu wat er wél geldt: de focus keert terug op de actie, de rail onthoudt zijn eigen tegel, en de pagina staat weer bovenaan. De semantics-labels (`Alle films bekijken` / `Alle series bekijken`, al 16/16) zijn ongewijzigd gebleven; ze zeggen meer dan de zichtbare tekst en dat is precies wat een screenreader nodig heeft.

<a id="dec-069"></a>

## DEC-069: De TV-root heeft één geneste-routestapel die géén Navigator is, en Live TV is een onthouden capability

**Date:** 31 augustus 2026
**Status:** Accepted
**Phase:** Fase 7 (TV-root-shell en Mijn Pleya)

**Context.** Fase 7 vervangt op TV de verticale `SideNavigationRail` door een horizontale topnav
(hoofdstuk 6.2). Twee dingen die daar niet in de roadmap stonden bleken tijdens de bouw beslissingen
in plaats van implementatiedetails, en allebei zijn ze het soort keuze dat later opnieuw gemaakt
wordt als er geen reden bij staat.

### 1. Een geneste route binnen een bestemming is een expliciete stapel, geen `Navigator`

Hoofdstuk 6.3 vraagt om "een eigen geneste navigator" voor Mijn Pleya. De voor de hand liggende
lezing — een Flutter `Navigator` in de contentzone — is onjuist, en het kost een halve fase om erachter
te komen waarom.

`Navigator.push` zoekt de *dichtstbijzijnde* navigator. De helft van wat een TV-oppervlak pusht is
media-detail: een kaart in Bibliotheken, in de Kijklijst of in een discovery-rail roept
`navigateToMediaItem` aan. Met een navigator in de shell zou dát detailscherm er ook in gevangen
worden en *onder de topnav* renderen in plaats van full-bleed over de hele shell, zoals het vandaag op
elk ander oppervlak doet. Erger nog: hoofdstuk 7.5 wordt er dubbelzinnig van, want stap 2 (een
geneste Mijn Pleya-route poppen) en stap 3 (een detailroute poppen) zouden dan dezelfde pop op
dezelfde stapel zijn.

Dus nesten is expliciet en opt-in: `TvNestedRoute` op `TvNavigationCoordinator`. Wie binnen de shell
wil blijven pusht er één; al het andere gaat ongewijzigd naar de profielnavigator die
`ProfileSessionScreen` bezit. `media_navigation_helper.dart` hoefde daardoor niet aangeraakt te
worden.

**Gevolg dat wél de roadmap raakt.** De complete catalogus (`Alle films` / `Alle series`) verhuist
van een push op de profielnavigator naar zo'n geneste route. Dat is geen smaakkwestie: de gedeelde
shell van hoofdstuk 33 is **bindend op alle acht** referentiebeelden, en 33.5 en 33.6 tekenen die
pagina's mét de topnav erboven en de bestemming nog steeds opgelicht. Een fullscreen push had dat
onmogelijk gemaakt. De landing eronder blijft gemonteerd (offstage, met `TickerMode` uit), dus terug
kost geen herlaadbeurt (hoofdstuk 24).

Eén stapel voor alle bestemmingen, niet één voor Mijn Pleya en één voor de landings: twee
mechanismen zouden twee backketens en twee antwoorden op "wat staat er open" betekenen.
`tv_my_pleya_navigator.dart` is daarom de routetabel van Mijn Pleya geworden en niet een tweede
stapel.

### 2. Live TV-zichtbaarheid is een onthouden profielcapability, geen pollresultaat

`MultiServerProvider.hasLiveTv` is de uitkomst van `checkLiveTvAvailability()`, en die kan "dit
profiel heeft geen tuner" niet onderscheiden van "de server met de tuner antwoordde net niet": een
offline server komt de lus niet eens in, en een die gooit wordt gevangen en overgeslagen. Op een
verticale balk verdwijnt daardoor een rij; in een horizontale balk schuift Mijn Pleya en alles
ertussen zijwaarts weg onder de duim van de kijker, en de pil waar hij op mikte staat ergens anders.
Hoofdstuk 19 verbiedt dat met zoveel woorden.

De regel is bewust asymmetrisch, omdat het bewijs dat is:

- **Onthouden bij elke waarneming.** Eén bereikbare DVR bewijst de capability.
- **Vergeten alleen bij een sluitende meting.** Een poll die niets vond bewijst niets tenzij élke
  verwachte server online was én antwoordde — de nieuwe
  `MultiServerProvider.lastLiveTvCheckWasConclusive`. Alles daaronder is een uitspraak over het
  netwerk, niet over het profiel.

Opslag volgt `PreferredServerStore`: één `JsonPref`-entry per profielscope, en hij gaat mee met het
profiel als dat verwijderd wordt (hoofdstuk 22). `resolveLiveTvCapability` is een pure functie, omdat
het de productregel is en niet de opslag.

### Sluitingsamendement, 31 augustus 2026 — waar de plek van een geneste route woont

De zin hierboven, "de landing eronder blijft gemonteerd … dus terug kost geen herlaadbeurt", was
waar voor *poppen* en niet voor *van bestemming wisselen*. Alleen de actieve bestemming bouwt zijn
bovenste route, dus naar Series gaan en terugkomen bouwde `Alle films` opnieuw op. Dat kostte twee
dingen die hoofdstuk 7.4, 7.6 en 24 al vastleggen: de geladen pagina's, en de plek van de kijker.
Beide zijn bij het sluiten van fase 7 gerepareerd, en het amendement staat hier omdat het de
consequentie is van precies deze beslissing.

De keuze die eronder ligt is *waar* die plek woont. Elke geneste route mounten van elke bestemming
zou het probleem ook oplossen, en is verworpen: het houdt schermen in leven om state te bewaren die
in één record past, en het is precies de brute-force die deze architectuur elders vermijdt. De plek
gaat dus naar `TvNavigationCoordinator`, die de wissel al overleeft, als hoofdstuk 7.6's
`TvDestinationFocusMemory` — waarmee die memory ook zijn eerste productieconsument krijgt. De
pagina's blijven waar ze al stonden: `UnifiedCatalogProvider` leeft in de profielsubtree boven de
shell, en de enige reden dat een remount hem leegde was dat het scherm bij het opstarten
onvoorwaardelijk `setQuery` riep.

Eén regel volgt hieruit en staat in de code: **alleen een surface die de wissel niet overleeft
schrijft in die memory.** Een bestemmingsroot staat in de `IndexedStack` en bewaart zijn eigen
positie al; twee schrijvers per bestemming zouden twee antwoorden op dezelfde vraag zijn.

**Consequences.** `TvNestedRoute`, `TvNavigationCoordinator` en `TvLiveTvCapabilityStore` zijn nieuw;
`MultiServerProvider` krijgt er één afgeleide vlag bij en notificeert nu ook wanneer een meting
sluitend wórdt — dat ziet eruit alsof er niets gebeurde (geen Live TV ervoor, geen erna) maar het is
het enige moment waarop een onthouden capability met recht ingetrokken mag worden. De
`SideNavigationRail` blijft ongewijzigd de root van desktop; niets aan het niet-TV-pad is verlegd.

<a id="dec-070"></a>

## DEC-070: De Home-carousel roteert na inactiviteit, en Home-rijen zijn geen hero-invoer meer

**Date:** 31 augustus 2026
**Status:** Accepted
**Phase:** Fase 8 (Final TV Home Experience)

**Context.** Fase 8 vervangt de fullscreen `TvSpotlightBackground`-home door de afgeronde in-page
carousel van hoofdstuk 33.1. Drie dingen bleken daarbij beslissingen in plaats van
implementatiedetails, en alle drie zijn ze het soort keuze dat later opnieuw gemaakt wordt als er
geen reden bij staat.

### 1. Hoofdstuk 9.6's pauzelijst kan niet letterlijk gelden, en lost dat zelf op

9.6 vraagt om een automatische wissel per acht seconden en somt daarna de toestanden op waarin de
timer gepauzeerd blijft — waaronder "een hero-CTA focus heeft". Letterlijk gelezen is dat een
carousel die nooit draait: hoofdstuk 7.1 legt de rustfocus van Home juist op een hero-CTA
(topnav → hero actions), dus de pauzevoorwaarde is altijd waar. De eerste en de laatste zin van
diezelfde alinea kunnen dan niet allebei waar zijn.

De alinea draagt zijn eigen oplossing: "Na echte inactiviteit mag de carousel hervatten." Dat is
geïmplementeerd, en het is het enige punt waarop van de letterlijke tekst wordt afgeweken:

- iedere interactie — een slidewissel, een druk, aankomen op een CTA — stopt de rotatie en start een
  inactiviteitsvenster van dezelfde acht seconden;
- de rotatie hervat pas als dat venster verstrijkt zonder invoer;
- de toestanden uit 9.6 die *niet* over de handen van de kijker gaan — Home niet actief, app niet op
  de voorgrond, een overlay of source picker open, de feed niet op scrollpositie nul, een contentrij
  met focus — blijven onvoorwaardelijke pauzes, en die rapporteert `TvContentFeed` via één vlag.

**Wat expliciet géén pauzevoorwaarde is: focus op de topnavigatie.** Die zit buiten de feed, en een
kijker die op de balk staat terwijl het billboard doorloopt is precies het geval dat 9.6 beschrijft,
niet een dat het uitsluit. Een eerdere versie gebruikte "heeft de feed focus" als proxy voor "staat
er een overlay overheen"; dat leest als hetzelfde en is het niet. `ModalRoute.isCurrent` beantwoordt
die vraag wél, en is het predicaat dat de oude Home er al voor gebruikte.

Onder Reduce Motion draait de rotatie helemaal niet. Een automatische wissel van het grootste element
op het scherm is precies de beweging waar die instelling om vraagt hem niet te doen; links/rechts
blijft gewoon werken.

### 2. Rijfocus is geen hero-state, en dat is nu architectonisch waar

`TvBrowseRail.onFocusedItemChanged` voedde `DiscoverScreen._setSpotlightDebounced`, en 180 ms na een
D-pad-stap werd het billboard het gefocuste rij-item. Hoofdstuk 7.3 en 31.9 verbieden dat;
[DEC-066](#dec-066) punt 3 en [DEC-067](#dec-067) punt 3 stelden het verwijderen uit tot deze fase.

Het is niet uitgezet maar onmogelijk gemaakt op de plek die telt: de actieve slide is privéstate van
`TvHeroBillboardCarousel`, en die klasse heeft geen setter, geen callback en geen constructorveld
waarmee iets van buiten hem kan verzetten. `initialGroupId` wordt één keer bij mount gelezen; alles
daarna is `_index`, privé.

De precieze formulering is hier belangrijk, want de eerste versie van deze alinea beweerde te veel.
`TvContentRow` heeft wél een parameter die de identiteit van de gefocuste kaart draagt —
`onFocusedGroupChanged`, waarmee `TvDiscoveryRail` bij iedere focuswinst zijn `groupId` doorgeeft.
Die is nodig voor restauratie (hoofdstuk 7.6) en gaat in `TvContentFeed` naar
`_focusedGroupIdByRowId` en nergens anders heen; `_heroGroupId` wordt alleen door de carousel zelf
gevoed. De garantie is dus niet "er is geen parameter met die informatie" maar "de feed geeft hem
niet door, en de carousel zou hem niet kunnen ontvangen" — en die tweede helft is de harde: er is
geen ingang. Beide helften staan onder test.

### 3. De overlaid Home-actiebalk verdwijnt, en twee acties verhuizen mee

De oude TV-home tekende bovenop het billboard een `FocusableActionBar` (verversen, Watch Together,
Pleya Remote, gebruikersmenu). 33.1 tekent tussen de balk en de kaart niets, en hoofdstuk 7.3 zegt
"Up vanaf hero gaat naar de actieve topnavbestemming" — waarmee die balk na fase 8 op geen enkel
focuspad meer ligt. Hij was dus niet zozeer overbodig geworden als wel onbereikbaar.

Weghalen zonder meer zou werkende functies van TV af halen, dus **Watch Together** is een tegel in
Mijn Pleya geworden — de bestemming die hoofdstuk 18 al definieert als alles persoonlijks dat geen
browsen is. Het hergebruikt zijn bestaande scherm; de tegel kreeg één nieuwe ondertitelstring, in
alle zestien locales. Het gebruikersmenu was al gedekt door de profielchip in de topnav en door Mijn
Pleya zelf.

**Pleya Remote is bewust níet meeverhuisd**, en dat is de correctie die een onafhankelijke audit
afdwong. De actie op de balk vertakte op `PlatformDetector.shouldActAsRemoteHost`, en dat predicaat
is op TV waar — de balk opende daar dus de **host**-kant (`RemoteSessionDialog`: koppelstatus,
starten en stoppen), niet de client. Een tegel die `MobileRemoteScreen` opent geeft precies de
omgekeerde rol: een televisie die op zoek gaat naar een ander apparaat om te bedienen. De hostkant
bestaat alleen als dialoog en heeft geen schermvorm om als geneste route te pushen, en die maken is
functionele integratie — fase 9. Liever een geregistreerd gat dan het verkeerde scherm.

**Wat hierdoor vervalt, en waar het geregistreerd staat.** Twee dingen, allebei fase 9:

1. de expliciete verversknop op TV-Home — Home laadt bij mount en bij profielwissel, en hoofdstuk
   7.2 verbiedt uitdrukkelijk een netwerkrefresh bij het opnieuw kiezen van de actieve bestemming,
   dus er is geen plek waar hij vanzelf terugkomt;
2. de Pleya Remote **host**-sessie op TV. De capability zelf blijft aan/uit te zetten
   (`enableCompanionRemoteServer` in de afspeelinstellingen); alleen het statuspaneel is onbereikbaar.

### 4. Twee dingen die de visuele audit terecht rood maakte

Een onafhankelijke read-only visuele audit tegen `01-home.jpg` gaf elf van twaalf punten groen en
twee echte bevindingen, beide gecorrigeerd:

- **De scrim was een L, geen lokale linksonder.** Twee onafhankelijke full-card gradiënten — één
  ondoorzichtig langs de linkerrand, één langs de onderrand — tellen niet op tot "alleen lokaal
  linksonder": hun vereniging donkert de hele linkerkolom tot bovenaan en de hele onderrand tot
  rechts, waardoor de kaart zijn rechteronderhoek in de paginagrond verloor. De leesgradiënt is nu
  een *product* (horizontaal, gemaskeerd op hoogte) met daarnaast een duidelijk zwakkere onderrand
  die alleen de kaartrand in de pagina laat overlopen.
- **De witte `Afspelen`-capsule was grijs tot hij focus had.** `FocusableButton` dimt een
  ongefocuste knop in D-pad-modus naar 60%, wat juist is voor een muur van kaarten en verkeerd voor
  een control waarvan de rustkleur bindend is (33.1: "witte `▶ Afspelen`-capsule"). De knop heeft er
  een `dimWhenUnfocused`-opt-out bij die alleen de twee hero-pillen zetten; de acht andere
  `delegated`-aanroepers zijn byte-identiek gebleven.

Een derde, kleine bevinding: de "long locale"-golden was dood bewijs — slang's vertalingen zijn
deferred en een testbinary laadt alleen de basislocale, dus een Material-`Locale` veranderde niets en
de render was identiek aan `play_focused`. Vervangen door een render met werkelijk lange
fixture-titels en -prosa, die de gereserveerde hoogtes wél op de proef stelt.

**Consequences.** `lib/widgets/tv/tv_content_feed.dart`, `tv_content_row.dart`,
`tv_hero_billboard_carousel.dart`, `tv_hero_billboard_card.dart` en `tv_hero_artwork.dart` zijn
nieuw; `TvHomeLayout` staat naast `TvDiscoveryLayout` in `tv_unified_layout.dart`.
`TvHomeProjectionProvider` kreeg er één getter bij (`latestMovies`, de ongelimiteerde geprojecteerde
"Recent uitgebracht"-rij naast de op acht afgetopte `heroGroups`); `FocusableButton` kreeg er één
parameter bij (`dimWhenUnfocused`, default `true`, zie punt 4). `tv_browse_rail.dart` en
`tv_spotlight_background.dart` blijven bestaan en ongewijzigd: `library_recommended_tab.dart`,
`media_detail_screen.dart` en `seerr_poster_card.dart` gebruiken ze terecht nog. De vier fase-0
Home-focusbaselines uit `test/screens/discover_screen_test.dart` beweren hetzelfde als altijd en
wijzen nu naar de nieuwe knopen. Eén bevinding buiten de fase-8-scope is onderweg meegenomen omdat
Home hem blootlegde: `TvDiscoveryRail` liet RECHTS voorbij de laatste tegel door de geometrische
traversal vallen, die op een gestapelde feed de eerste tegel van de *volgende* rij is — de rij-uiteinden
zijn nu harde stops, ook op de fase-6-landings.

<a id="dec-071"></a>

## DEC-071: Bekeken is bekeken, dus markeren geldt voor alle bronnen

**Date:** 1 september 2026
**Status:** Accepted
**Supersedes:** de bronkeuze-zin van hoofdstuk 13.5

**Context.** Hoofdstuk 13.5 schreef voor dat "Markeer als bekeken" eerst om een bron vraagt: één
concrete bron of expliciet "Alle bronnen", met de zin "Geen impliciete mutatie van alle bronnen"
eronder. De code deed dat exact: `markWatched`/`markUnwatched` waren
`UnifiedActionScope.sourceSpecificWithAllSources`, en met twee bereikbare bronnen opende het
scope-paneel.

Die regel botst met de rest van het product. Kijkstatus is juist de ene eigenschap die Pleya al over
bronnen heen samenvoegt: een groep draagt één `UnifiedWatchState`, de kaart tekent één vinkje, en
G4/G5 leiden die staat af uit alle memberships samen. Een vraag "op welke server wil je dit bekeken
zetten?" vraagt dus naar een onderscheid dat nergens anders bestaat, en het antwoord "alleen deze"
levert een titel op die op de muur bekeken heet terwijl een zustermembership het tegendeel zegt. Dat
is geen keuze die de gebruiker maakt, het is een inconsistentie die hij erft.

**Decision.** Markeer bekeken en markeer onbekeken zijn `logical`: ze gelden altijd voor alle
bronnen van de titel en vragen niets. Bekeken is bekeken.

Een bron die op het moment van schrijven niet bereikbaar is wordt vastgehouden in plaats van
overgeslagen: `queuesUnreachableMemberships` geldt nu ook voor deze twee acties, en de onbereikbare
memberships gaan door dezelfde `OfflineWatchProvider`-ingang die offline-modus al gebruikt. De
wachtrij is niet voor deze beslissing verzonnen — de kijkstatuswachtrij draagt `watched`- en
`unwatched`-rijen al en speelt ze al terug bij reconnect, wat G11 aantoont. Zonder dat deel zou
"altijd alle bronnen" een belofte zijn die bij de eerste offline server stilletjes breekt.

**Wat bewust niet mee veranderde.** `rate` blijft `sourceSpecific`. Een cijfer dat naar elke kopie
wordt geschreven is niet vanzelfsprekend wat iemand bedoelt die een film waardeert, en dat is een
productbesluit dat niemand genomen heeft. De watchlist-acties blijven offline geweigerd in plaats van
gewachtrijd (DEC-020): een uitgestelde watchlist-schrijfactie heeft geen merge-regel tegen wat
hetzelfde account ondertussen op plex.tv deed, en kijkstatus heeft die wel.

**Consequences.** `UnifiedActionScope.sourceSpecificWithAllSources` verloor hiermee zijn enige
gebruiker en is **verwijderd**, samen met de hele keten eronder: `allowAllSources` op
`AskForActionScope` en op `TvActionScopePicker`, de `kAllSourcesRowKey`-pseudorij, het sealed
`UnifiedActionScopeChoice`-keuzetype (de picker geeft nu rechtstreeks een `UnifiedMediaSource` terug)
en de strings `tvContextMenu.allSources`, `allSourcesDetail`, `scopeTitleMarkWatched` en
`scopeTitleMarkUnwatched`. De laatste twee waren dezelfde soort dode copy: markeer bekeken/onbekeken
bereikt de scope-picker sinds deze DEC nooit meer, dus een paneeltitel voor die twee kon niemand meer
zien.

Het alternatief was de variant als vocabulaire laten staan zodat een toekomstige actie hem met één
regel kon krijgen. Dat is niet gedaan: een onbereikbare tak met een comment dat uitlegt waarom hij
onbereikbaar is kost een lezer meer dan hij een latere bouwer bespaart, en het herstellen ervan is
geen regel code maar een productbesluit over een specifieke actie — met een eigen DEC, precies zoals
deze er een is. `rate` is nu de enige actie die nog om een bron vraagt, en die vraagt uitsluitend
naar concrete servers.

`_queueDeferred` dispatcht nu per actie in plaats van altijd een Continue Watching-verwijdering weg
te schrijven. De register-rijen G12 en G13 beschrijven na deze DEC een schrijfactie die niet meer
vraagt; hun tests zijn meeverhuisd naar `rate`, dat de vraag wel nog stelt en daarmee de negatieve
controle op de reikwijdte van deze DEC is.

<a id="dec-072"></a>

## DEC-072: Spatial D-pad navigation volgt de gerenderde geometrie, niet de logische actievolgorde

**Date:** 1 september 2026
**Status:** Accepted
**Vult aan:** de RTL-paragraaf van hoofdstuk 25 (docs/tvos-unified-experience.md)

**Context.** Hoofdstuk 25 bindt twee dingen die onder een rechts-naar-links-directionality uit elkaar
lopen. De CTA-*volgorde* spiegelt logisch — Afspelen en Meer info wisselen van plek, wat `Row` gratis
doet zodra de `Directionality` omgaat — maar links/rechts voor de *carousel* blijft aan de visuele
richting gekoppeld. Wat het hoofdstuk niet noemde is de focusverplaatsing *tussen* die twee knoppen,
en die liep op lijstpositie: `onNavigateRight` op Afspelen sprong naar Meer info omdat Meer info het
volgende item in de lijst is. Zodra de volgorde spiegelt staat Meer info fysiek links, en landt
Rechts dus op een knop die de kijker links ziet liggen. Dat is bij het sluiten van J7 gevonden en
toen bewust niet zelf beantwoord: het was een ontbrekend productbesluit, geen scenario met vastgelegd
gedrag.

**Decision.** Voor TV en tvOS volgt D-pad Links/Rechts **de visuele geometrie na layout**, niet de
abstracte logische of semantische actievolgorde. Links verplaatst de focus naar de focusbare control
die visueel links ligt, Rechts naar die visueel rechts ligt — ook onder RTL.

Semantics en focus zijn daarmee expliciet twee verschillende contracten. RTL mag tekstalignment
spiegelen, de lees- en semantische volgorde aanpassen, en de CTA-compositie visueel spiegelen waar
hoofdstuk 25 dat voorschrijft. Wat het níet mag is de logische volgorde op de richtingstoetsen
leggen, want een afstandsbediening is een fysiek apparaat: de kijker drukt naar de knop die hij
daar ziet liggen, en een pijl die de andere kant op springt voelt kapot, hoe correct de leesvolgorde
er ook onder ligt.

**Wat hier niet onder valt.** Dit gaat uitsluitend over focus traversal tussen focusbare
CTA-controls. De carouselrichting, de slidevolgorde, de artworkrichting, de autoplay en de
CTA-semantiek blijven precies zoals ze contractueel vastliggen; dit is geen bredere RTL-herziening.
De carouselclausule verandert er ook niet door: Links vanaf de linkerrand van de rij blijft de vorige
slide en Rechts vanaf de rechterrand de volgende, in beide richtingen. Alleen wélke knop op die rand
ligt verschilt, en dat volgde altijd al uit de layout.

**Consequences.** Eén autoriteit, niet twee. `_actions` in `tv_hero_billboard_carousel.dart` leest de
`Directionality` in de subtree van de rij zelf — dezelfde die de pillen positioneert — en leidt daar
de linker- en rechterbuur uit af (`_stepFrom`). Twee onafhankelijke hardgecodeerde RTL-tabellen naast
elkaar zouden opnieuw uit elkaar kunnen lopen; de gerenderde volgorde is al beschikbaar en is dus de
bron. Vastgelegd in test/widgets/tv/tv_rtl_contract_test.dart met een echte `Directionality`-override
(geen locale nodig, en Pleya heeft er ook geen), en registerrij J17 draagt het bewijs. Twee van die
tests dekken de verkeerde soort fix af: wie de focusnodes verwisselt in plaats van de bedrading breekt
de binding tussen label en control, en die binding wordt apart geassert.


## DEC-073: De TV-shellkeuze is niet schakelbaar, en dat wordt bewaakt in plaats van aangenomen

**Date:** 2026-09-01
**Status:** accepted
**Context:** Fase 0 van Pleya Unified TV 2026 zette `DevFlags.tvUnifiedExperience` neer als
debug-only ontwikkelpoort ([DEC-063](#dec-063)), zodat de nieuwe shell lokaal aan kon terwijl hij
gebouwd werd. Hoofdstuk 32 van [docs/tvos-unified-experience.md](tvos-unified-experience.md) eist dat
die poort vóór productie weg is, en hoofdstuk 30 noemt als stopcriterium voor het risico *permanent
dubbele architectuur*: "releasebuild bevat nog een eindgebruikersschakelaar tussen beide shells".

Bij het openen van fase 10A was de poort al feitelijk dood — niets buiten zijn eigen rij in de
Debug-sectie van Instellingen las hem nog, want `MainScreen` kiest sinds fase 7 de TV-shell
onvoorwaardelijk op een TV. Dood is echter niet hetzelfde als weg, en "weg" is niet hetzelfde als
"blijft weg".

**Decision:**

1. **De poort is verwijderd**, inclusief `lib/config/` als geheel: `dev_flags.dart` was het enige
   bestand erin.
2. **Er is precies één rootnavigatie-autoriteit op TV**, en de volgorde in `MainScreen._buildContent`
   is het mechanisme: de TV-tak wordt vóór de zijbalktak beslist. Dat is geen stijlkeuze maar een
   noodzaak, want een TV is óók een `shouldUseSideNavigation`-oppervlak — dat was hij tot fase 7 — dus
   de twee takken overlappen echt.
3. **Beide punten worden bewaakt**, niet aangenomen, in
   `test/architecture/tv_shell_single_authority_test.dart`: brononderzoek voor de poort en de
   schakelaar, en een gedragstest voor de tak-volgorde. Die tweede helft draagt een expliciete
   negatieve controle — als een TV ooit ophoudt een zijbalkoppervlak te zijn, wordt de
   volgorde-assertie zinloos, en dan hoort die controle om te vallen in plaats van stilzwijgend groen
   te blijven.

**Consequences.** Een heringevoerde poort, een nieuwe schakelaar in Instellingen, of een omgedraaide
takvolgorde faalt vanaf nu in de testsuite in plaats van pas op een releasebuild op een echte Apple
TV. De Debug-sectie zelf blijft bestaan (Test Sentry, Test ANR); wat verdwijnt is uitsluitend de
shellschakelaar. DEC-063 blijft `accepted` en wordt niet gesuperseded: dit is de afsluiting van een
tijdelijk middel dat DEC-063 zelf al als tijdelijk aankondigde, geen herziening van een besluit.


<a id="dec-074"></a>

## DEC-074: Op het lichte thema krijgt het woordmerk donkere letters, en de P-mark blijft rood

**Date:** 2026-09-02
**Status:** accepted
**Context:** Registerrij J18 stond sinds fase 10A op klasse C. De TV-topnav tekent
`assets/branding/pleya_wordmark.png` ongewijzigd op de themakleur, en dat bestand draagt twee kleuren
tegelijk: de rode P-mark en witte "LEYA"-letters. De balk schildert zelf niets en staat op de
paginagrond van `TvRootShell`, die op het lichte palet uitkomt op ongeveer `#F2F2F3`. Gemeten staan de
witte letters daar op **1,12:1** — ze zijn er niet — terwijl de rode P op 4,23:1 blijft staan.

Hoofdstuk 8.2 vraagt op dat oppervlak twee dingen die op één asset uit elkaar lopen: "licht thema
krijgt ... donkere tekst", én Pleya-rood voor "subtiele branddetails". Geen enkel hoofdstuk, DEC of
north-starbeeld besliste hoe een tweekleurig lockup daar getekend hoort te worden; alle acht
referentiebeelden van hoofdstuk 33 zijn donker. Fase 10A heeft de rij daarom geclassificeerd in plaats
van hem zelf in te vullen.

Het is bovendien gewoon bereikbaar: `_buildAppearanceTile()` hangt zonder `!PlatformDetector.isTV()`
in het instellingenscherm — anders dan de tegels eromheen — en het thema volgt onder `system` ook nog
de appearance van het toestel.

**Decision:**

1. **De letters volgen de inkt van het thema** (`MonoTokens.text`), **de P-mark blijft Pleya-rood** op
   elk oppervlak. De letters zijn belettering en gedragen zich als de rest van de tekst in de balk; de
   mark is het merk en beweegt niet mee. Op licht komen de letters daarmee op 16,88:1.
2. **De splitsing zit in het asset, niet in een filter en niet in een marge.**
   `scripts/gen_brand_assets.py` schrijft twee lagen uit dezelfde handgemaakte bron, allebei op het
   **volledige bronkanvas** met de andere helft leeg. In één rect getekend zijn ze samen pixel voor
   pixel het origineel. De handgemaakte `pleya_wordmark.png` blijft de enige bron van waarheid; er komt
   geen tweede met de hand gemaakte variant bij.
3. **Alleen het lichte thema vorkt.** Donker en OLED blijven het onverdeelde bestand tekenen. De
   letters dragen compressieruis — zo'n vijftienduizend ondoorzichtige pixels staan op 253-255 in
   plaats van zuiver wit — dus ze op donker naar zuiver wit hertinten zou duizenden pixels onmerkbaar
   verschuiven en drieëntwintig donkere goldens ongeldig maken. Dat is veel ruis om een verandering
   vast te leggen die niemand ziet.
4. **De introsplash blijft buiten scope.** `intro_splash.dart` tekent hetzelfde bestand op een
   permanent zwarte ondergrond, waar witte letters juist goed zijn.

**Geamendeerd op 2 september 2026 — het lockup wordt samengesteld, en de vork vervalt.**

Bij het nakijken van het eerste lichte beeld bleek de P in `pleya_wordmark.png` een *oudere tekening*
dan `pleya_mark.png`: een dichte donkere binnenvorm en flauwe rode snelheidslijnen, tegenover een open
binnenvorm en amberkleurige lijnen. Omdat `lockup()` uit dat handgemaakte bestand werd opgebouwd, droeg
alles wat daaruit volgt die oude P mee — het tvOS-app-icoon, alle drie de Top Shelf-beelden, de Android
TV-banner en het OG-beeld van de site — terwijl de iOS-, macOS-, Android- en Linux-iconen via
`mark_canvas` de huidige droegen. Eén merk, twee P's, en niets dat ze bij elkaar hield.

Dat verandert twee dingen aan het besluit hierboven:

5. **Het lockup is een product van de generator, geen bewaard bestand.** `pleya_wordmark.png` wordt
   samengesteld uit `pleya_mark.png` plus `pleya_lettering.png` (de belettering, wat er van het
   handwerk overblijft). De mark bestaat daarmee nog op één plek en kan niet opnieuw los van zichzelf
   verouderen. De verhoudingen van het oude lockup blijven — dezelfde cap-height, dezelfde
   tussenruimte van 20px, dezelfde verticale uitlijning — en de huidige mark wordt *niet* platgedrukt
   om binnen de oude kanvasbreedte te passen: die groeit mee van 1452 naar 1516.
6. **De vork uit punt 3 vervalt.** Die bestond alleen om de donkere goldens byte-identiek te houden,
   en de merkverversing verandert die goldens sowieso. Er is dus nog één pad: [PleyaWordmark] tekent
   altijd de twee lagen, de merklaag houdt altijd zijn eigen kleuren, en de belettering krijgt de inkt
   die de aanroeper meegeeft. Licht en donker verschillen nog uitsluitend in wélke inkt dat is.

Wat daarbij *niet* verandert: "één codepad" betekent niet dat het hele lockup naar de themakleur gaat.
De merklaag wordt nooit hertint. De topbar en de introsplash zijn twee gebruiksmodi van dezelfde
compositie — de eerste geeft de themakleur mee, de tweede geen, omdat die op een permanent zwarte
ondergrond staat en de belettering daar zijn eigen wit hoort te houden.

Dat de huidige mark een *doorzichtige* binnenvorm heeft in plaats van een dichtgeschilderde is
overigens precies waarom hij op een themavlak werkt: de ondergrond schijnt erdoor. De oude zou ook na
deze fix nog als donkere vlek op het lichte palet hebben gestaan.

**Consequences.** Twee gegenereerde assets erbij onder `assets/branding/`, zonder pubspec-wijziging —
die map staat als geheel aangegeven. J18 gaat van klasse C naar `covered`. De splitskolom wordt in het
script *afgeleid* en niet vastgezet: raken de twee kleuren in een toekomstige bron verstrengeld, dan
klapt de generator eruit in plaats van er stil middendoor te snijden. De assetinvarianten staan in
`test/assets/brand_wordmark_layers_test.dart`, omdat de gevaarlijkste faalwijze — een laag die op zijn
eigen alpha-bbox gecropt wordt, een andere aspect ratio krijgt en het lockup uit elkaar laat schuiven —
door geen enkele widgettest of golden wordt gezien. `_Wordmark` blijft privé in
`lib/widgets/pleya_wordmark.dart` als gedeelde widget, met een bronbewaking zoals `PleyaLogo` die heeft:
geen enkel ander bestand in `lib/` mag een lockup-asset noemen, zodat er één plek blijft die weet hoe
het merk getekend wordt. Consumenten geven een bedoelde *hoogte* mee en nooit een breedte — het kanvas
is met deze verandering breder geworden, en een aanroeper die een breedte had vastgezet zou het lockup
stilzwijgend hebben ingedrukt of afgesneden.

<a id="dec-075"></a>

## DEC-075: Een cijfer geldt voor de titel, niet voor de kopie

**Date:** 2 september 2026
**Status:** Accepted
**Supersedes:** de alinea "Wat bewust niet mee veranderde" van [DEC-071](#dec-071), voor zover die
over `rate` gaat
**PARTIAL supersede van [DEC-063](#dec-063), uitsluitend punt 6**, en dan alleen de opsomming van
welke acties brongebonden zijn

**Context.** Na DEC-071 was `rate` de laatste actie met een bronvraag. Met twee bereikbare servers
opende het scope-paneel "Rate on", de gebruiker koos er één, en de andere kopie hield het cijfer dat
er stond. Op de detailpagina en in het telefoonmenu werd niet eens gevraagd: daar landde het cijfer
stil op de bron waar die pagina toevallig aan gebonden was.

Dat is dezelfde incoherentie die DEC-071 uit de kijkstatus haalde, één laag dieper. Dezelfde film op
twee servers had twee verschillende cijfers, en welk cijfer je zag hing af van welke kaart je opende.
DEC-071's eigen redenering hiervoor was dat "een cijfer op elke kopie schrijven niet vanzelfsprekend
is wat iemand bedoelt, en dat is een productbesluit dat niemand genomen heeft". Dat besluit is nu wel
genomen, en het luidt: waarderen doe je een film, niet een bestand.

**Decision.** `rate` is `logical`. Eén handeling in de waarderingssheet schrijft het cijfer naar elke
bereikbare membership van de titel, vanaf elk oppervlak waar je kunt waarderen: het TV-contextmenu en
de detailpagina. Het telefoonmenu ligt op dezelfde naad maar krijgt zijn zusterbronnen alleen als het
oppervlak eromheen ze kent, wat vandaag nergens zo is.

**De grenzen, expliciet.**

1. **Geen wachtrij.** De offline-wachtrij kent de actietypes progress, watched, unwatched en
   removed-from-Continue-Watching, en geen van die rijen draagt een waarde. Een cijfer heeft daar dus
   geen plek, en er een schema voor bouwen is afgewezen. Een bron die op het moment van schrijven
   onbereikbaar is wordt daarom **gemeld, niet vastgehouden**: hij telt mee in de noemer ("Gelukt op
   1 van 2 bronnen") en daar houdt het op.
2. **De afbeelding naar Jellyfin is lossy, en niet alleen in precisie.** Jellyfin kent alleen
   like/dislike, dus 7/10 wordt daar een like. Opent iemand later de sheet gebonden aan die
   Jellyfin-bron en tikt hij hem aan, dan schrijft de sheet 10.0, en die 10 reist via deze
   beslissing terug naar Plex over de 7 heen. Een gemengde groep schuift dus richting 10 of 0 bij
   elke bewerking vanaf een binaire bron. Dat is bewust geaccepteerd en niet weggeregeld: een
   merge-regel die een binaire bron een numerieke zusterwaarde laat behouden is een eigen
   productbesluit met een eigen DEC. Wat er wél tegen gedaan is: het TV-menu bindt de sheet bij
   voorkeur aan een bron die een getal bewaart, zodat het pad zeldzaam wordt.
3. **De belofte geldt in de servers, niet in de interface.** `UnifiedMediaGroup` draagt een
   `watchState` en geen ratingtegenhanger; geen kaart tekent een samengevoegd cijfer. Wie een titel
   op 7 zet en daarna de Jellyfin-kopie opent ziet een duimpje, niet een 7. Het cijfer is overal
   geschreven en nergens samengevoegd getoond. Een `UnifiedRatingState` is de vervolgstap en staat
   hier als bekende beperking, niet als iets wat deze DEC oplost.

**Wat de partiële supersede van DEC-063 punt 6 precies raakt.** Punt 6 citeert hoofdstuk 4.6
woordelijk, inclusief "en de expliciete 'Alle bronnen'-optie bij Markeer bekeken", en sluit af met de
regel dat een latere fase die een van deze punten wil heropenen een nieuw ADR nodig heeft en geen
stille afwijking in code of plan. 4.6 aanpassen zonder deze paragraaf zou precies die stille
afwijking zijn. Wat verandert is de opsomming: markeer bekeken/onbekeken (sinds DEC-071) en rate
(sinds deze DEC) staan niet meer in de brongebonden lijst. Het **principe** van punt 6 wordt
bevestigd, niet heropend: een mutatie mag nog steeds nooit per ongeluk op de verkeerde bron landen.
Overal waarderen is geen ongeluk maar een breder expliciet groepscontract, dezelfde vorm die
hoofdstuk 13.4 en 13.5 al hebben. Afspelen, details, metadata-refresh en verwijderen blijven
onveranderd brongebonden, en de tie-break van 4.7 blijft woord voor woord staan.

Deze DEC ruimt daarbij het restant van DEC-071 op. Die veranderde de inhoud van 4.6 wel maar de tekst
niet, waardoor hoofdstuk 23 markeer bekeken/onbekeken tot vandaag onder "Acties die bronkeuze
vereisen" bleef zetten. Beide verouderde formuleringen zijn nu weg.

**Consequences.** `UnifiedActionScope` had nog één waarde over en is **verwijderd**, samen met de
`scope`-getter, `ApplyActionToSource` (inclusief de `chosen`-vlag), `AskForActionScope`,
`TvActionScopePicker`, `_askForActionScope`, `_scopeTitleFor`, `_ScopeSession` en de string
`tvContextMenu.scopeTitleRate`. Dat is dezelfde afweging die DEC-071 maakte en met dezelfde uitkomst:
een enum met één waarde is een switch die altijd dezelfde kant op gaat, en een onbereikbare tak met
een comment erboven kost een lezer meer dan hij een latere bouwer bespaart. `resolveUnifiedActionTarget`
geeft nu altijd een `ApplyActionToAllSources`.

Nieuw is `ApplyActionToAllSources.unreachableSources`: de spiegelvorm van `deferredSources` voor een
actie zonder wachtrij. Precies één van de twee lijsten is ooit gevuld, en ze delen de noemer, want
dat is het deel dat de gebruiker leest.

De fan-out zelf staat in `RatingMirror` (`lib/services/rating_actions.dart`) en niet op
`WatchActions`, waarvan de eigen doc vier taken opsomt die rating geen van alle heeft. Twee dingen
daarin zijn niet cosmetisch. `RatingBottomSheet` kreeg een tweede callback,
`onServerRatingWritten`, omdat de bestaande `onServerRatingChanged` de wis-sentinel `-1` naar `0`
plat voor weergave: die waarde spiegelen zou elk "wis mijn cijfer" veranderd hebben in een 0/10 op
elke andere server. En de mirror lost zijn clients op bij constructie, niet bij het schrijven, omdat
de sheet een openstaand cijfer flusht vanuit `dispose()` — de laatste schrijfactie van een handeling
gebeurt nadat de context weg is.

Meegenomen, en onafhankelijk van deze beslissing een echte bug: het telefoonmenu waardeerde via
`getMediaClientWithFallback`, die terugvalt op de eerste online server. Plex-ratingsleutels zijn per
server unieke integers, dus een item waarvan de server was weggevallen schreef een cijfer op een
willekeurige andere titel elders. Stil, permanent en onzichtbaar, oftewel precies het faalgeval
waartegen `tv_unified_context_actions.dart` geschreven is. Dat pad gebruikt nu de strikte lookup en
weigert als die niets oplevert.

Ten slotte is `unifiedActionOutcomeMessage` verhuisd naar `lib/services/unified_action_outcome.dart`.
De regel is geen TV-regel meer zodra de detailpagina hem gebruikt, en een detailpagina die een
TV-contextmenu importeert om aan een string te komen is hoe zo'n helper een tweede keer gekopieerd
wordt.

<a id="dec-076"></a>

## DEC-076: Een backend-badge is een bronglyph, en neemt de inkt van zijn regel

**Date:** 2026-09-02
**Status:** accepted
**Verhoudt zich tot [DEC-074](#dec-074):** die gaat over het lockup dat de app zichzelf noemt, deze
over de glyph die een bron noemt. Geen supersede; de grens tussen de twee staat hieronder.

**Context.** Registerrij J19 kwam uit het J18-werk en is toen bewust blijven liggen: `BackendBadge`
tekent vier glyphs uit één `switch`, en drie ervan nemen de inkt van de regel waar ze in staan. De
Plex-chevron en de Jellyfin-mark zijn `currentColor`-SVG's die hun tint via `SvgTheme` krijgen, de
lokale map is een `Icon` met `color:`. De Pleya-P was de enige tak die de `tint` liet liggen, terwijl
het doccommentaar van de widget zelf belooft dat `color` gehonoreerd wordt en vijf van de achttien
callsites er een meegeven — `MediaCard`'s metadataregel geeft gedempte inkt op 60% alpha mee,
`side_navigation_rail.dart` geeft `textMuted`.

Er stond geen productbesluit onder. Hoofdstuk 8.2 noemt Pleya-rood voor "badges", maar dat gaat over
de TV-oppervlakken, en juist daar komt deze widget niet voor: hoofdstuk 10.3 zegt over de kaart
letterlijk "geen serverlogo's op de poster", en de multi-sourcebadge die er wél staat is een donkere
capsule met witte tekst. `BackendBadge` leeft buiten de TV-shell — in de bibliotheeklijsten, de
profiel- en verbindingsschermen, de waarderingssheet, `MediaCard`'s metadataregel en de zijbalk.

**Decision.**

1. **Alle vier de takken nemen de inkt van hun regel**, de Pleya-P dus ook, getint via
   `BlendMode.srcIn` zodat de alpha van die inkt overeind blijft. Het onderscheid is niet "PNG versus
   SVG" maar wat de glyph zegt: een merk dat zegt *deze app is Pleya* houdt zijn kleur, een glyph die
   zegt *dit item komt van een Pleya-server* is bronnotatie en gedraagt zich als de tekst ernaast.
2. **De grens ligt bij de widget, niet bij het asset.** `PleyaLogo` heeft geen kleurparameter en
   houdt merkrood; `BackendBadge` heeft er wel een en honoreert hem. `side_navigation_rail.dart`
   toont allebei de regels in één scherm: een rode `PleyaLogo` in de kop, een gedempte badge in de
   serverrijen eronder. `PleyaWordmark` trekt dezelfde grens sinds de merkverversing van diezelfde
   dag, alleen binnen één widget: de merklaag houdt zijn eigen kleuren, de belettering krijgt de inkt
   die de aanroeper meegeeft.
3. **De set is de eenheid, niet de tak.** `MediaBackend.local` is een kale Material-map en kan nooit
   iets anders dan inkt dragen; de twee SVG's zijn als `currentColor` getekend, dus Plex-amber en
   Jellyfin-blauw waren hier allang opgegeven. Eén glyph die daar wél kleur voert leest op 10 tot
   28 pixels niet als merk maar als toestand — rood is in dit thema progress en actief.

**Wat er in dezelfde drie regels nog mis bleek, en waarom het meeging.** De badge tekende
`assets/branding/pleya_mark.png`, de handgemaakte bron, en niet het gegenereerde
`assets/branding/pleya_logo.png`. De alpha-bbox van die bron is (39, 128, 931, 938) op een kanvas van
1024x1024: de P vult er 87% van de breedte en 79% van de hoogte van, en zijn midden ligt 27 pixels
naar links en 22 pixels omlaag ten opzichte van het kanvasmidden. In een `size x size`-doos naast
twee SVG's die hun viewBox vullen tekende de Pleya-badge dus kleiner en scheef naast zijn buren. Dat
vraagt geen productbesluit — niemand pleit voor een badge die kleiner is dan de rest — dus het is een
gebrek en geen klasse-C-rij, en het zat in precies de regels die deze DEC toch aanraakt. Het
gegenereerde bestand is gecentreerd en vult 95% van zijn breedte, en staat al in de image-cache omdat
`PleyaLogo` het tekent: de badge trok er tot nu toe een tweede decode van 1024x1024 bij voor een
glyph van twaalf pixels.

**Consequences.** J19 gaat van klasse C naar `covered`. Geen asset gewijzigd, geen generator
aangeraakt, `pubspec.yaml` ongemoeid. Het bewijs staat op drie plekken, omdat geen van de drie de
andere twee kan zien: `test/widgets/backend_badge_test.dart` toetst over álle vier de `MediaBackend`-
waarden tegelijk, zodat een vijfde backend die zonder tint wordt toegevoegd hier ook omvalt;
`test/assets/brand_logo_asset_test.dart` bewaakt op de bytes dat de mark vierkant, gecentreerd en
gevuld blijft, want een `Image` rapporteert de doos die hij kreeg en niet wat hij erin tekent; en
`test/goldens/backend_badge_golden_test.dart` legt op beide paletten vast dat de inkt ook echt
aankomt, want een verkeerde blend mode is een gevuld vierkant en dat is in geen van de andere twee
tests zichtbaar. Negatieve controle gedraaid: met de oude tak terug vallen precies de vijf
Pleya-tests en allebei de goldens om, terwijl de dertien tests van de andere drie backends groen
blijven — inclusief "vult dezelfde doos als de andere drie", wat precies aantoont waarom de
assetinvarianten er los naast moeten staan. Daar zijn na de gate drie tests bij gekomen die de
grens van punt 2 van deze beslissing vastpinnen in plaats van hem alleen op te schrijven: dat de
badge dezelfde cachesleutel gebruikt als `PleyaLogo` (wat "geen tweede decode" werkelijk betekent),
dat `PleyaLogo` zelf ongetint tekent, en dat de badge zijn doos ook boven de assetresolutie vult.

**Wat de post-merge gate er nog uit haalde.** Twee dingen, allebei onzichtbaar in de eerste ronde.

`pleya_logo_test.dart` draagt een bronbewaker: het assetpad mag alleen in `pleya_logo.dart` staan,
zodat elke callsite door de widget gaat en het no-clip/no-fill-contract dekt. Deze beslissing maakt
`BackendBadge` een tweede tekenaar, en de bewaker wist dat niet — canonical stond daardoor rood op
precies één test. Opgelost in `61952a6`: de bewaker kent de badge bij naam, met het besluit erbij,
zodat een derde rauwe callsite nog steeds omvalt. Een tweede tekenaar is hier dus expliciet toegestaan
en een derde is een merkbeslissing, geen refactor.

En de badge stond op `Image`'s standaard `BoxFit.scaleDown`, die verkleint maar nooit vergroot. Boven
de 512 pixels van het asset zou de P stoppen met groeien terwijl de twee SVG's hun doos wel bleven
vullen, en dan valt de set juist uiteen op de maten waar hij het meest opvalt. Nu expliciet
`BoxFit.contain`, zoals `PleyaLogo` zelf al deed. De doos-test ziet dat niet: een `Image` rapporteert
de doos die hij kreeg en niet wat hij erin tekent, en dat is dezelfde reden waarom de assetinvarianten
er los naast staan.

Wat hier bewust buiten blijft: de introsplash, `about_screen`, `auth_screen`, `discover_screen` en de
zijbalkkop tekenen de P via `PleyaLogo` en veranderen niet. En de merkkleur is niet uit de app
verdwenen: hij staat nog waar hij hoort, in het lockup en in progress.

**Eén bekend gevolg dat hier níet wordt opgelost.** `pleya_mark.png` was de laatste callsite van dat
bestand; het is nu alleen nog invoer voor `gen_brand_assets.py`, terwijl `pubspec.yaml`
`assets/branding/` als hele map aangeeft en de app die 1,3 MB dus blijft meenemen. Er losse
bestandsregels van maken zou dat terugwinnen, maar ruilt een megabyte in voor een klasse fouten die
pas bij het uitvoeren opvalt: een asset die niet in de lijst staat, ontbreekt in de bundel. Dat is een
eigen afweging over de hele map — `pleya_wordmark.png` is met dezelfde redenering een bronbestand dat
de topnav op donker wél tekent — en hoort niet in een badge-besluit thuis.


## DEC-077: Het ident is het lockup op de paginagrond, en niets anders

**Date:** 2026-09-02
**Status:** accepted
**Context:** Bij het nakijken van de merkverversing ([DEC-074], amendement) vroeg Michel of de intro
ook beter bij het nieuwe ontwerp kon passen. De trace liet drie merkmomenten achter elkaar zien die
het niet met elkaar eens waren: de tvOS-launch (zwart), daaroverheen het `IntroGate`-ident (zuiver
zwart, 2800 ms, een roterende waaier van veertien rode lichtstralen, een 5x-inslag met overshoot, een
glansveeg, een rechthoekige rode gloed, het lockup, een tagline), en daaronder de bootsplash van
`SetupScreen` (warme radiale `#26100D`, een ademende rode halo, de losse P-mark plus "PLEYA" als
gespatieerde tekst, dezelfde tagline op een andere spec, een voortgangsbalk). Drie gronden, twee
logo-vormen, twee taglines. De cross-dissolve op 88% van het ident was de zichtbare naad.

De bron van het ident noemde zichzelf "Netflix-style ident". Hoofdstuk 31 #10 verbiedt precies dat.
Hoofdstuk 8.4 en 24.1 sluiten doorlopend schalen uit, hoofdstuk 34 houdt rood van vlakvullingen, en
in de bevroren north star ([DEC-065]) komt dit register nergens voor: `#141414`, geen blur, geen
grading, terughoudende beweging, dissolves in plaats van transities.

**Decision:**

1. **Eén grond.** Het ident speelt op de paginagrond — `bg` van het donkere of OLED-palet, en op
   het lichte thema alsnog `#141414`, want het ident is geen themavlak. Daarmee blijft de grond
   permanent donker en blijft [DEC-074]'s "geen inktoverride" kloppen, én lost het ident op in een
   pagina van dezelfde kleur in plaats van een stap uit zwart te maken.
2. **De filmische laag verdwijnt**: de lichtstralen, de glansveeg, de rechthoekige gloed, de inslag
   en de doorlopende push. Wat overblijft is het lockup dat zich zet (0,96 naar 1,0 op de focuscurve,
   onder de 1,05 die de app als grootste schaal kent), even staat, en oplost. In en uit duren elk 460
   ms — de hero-crossfade, die "als een dissolve leest en niet als een transitie". De hele run duurt
   1800 ms in plaats van 2800.
3. **De tagline volgt de spec van de generator.** `lockup(tagline=True)` legt hem al vast voor de Top
   Shelf, de TV-banner en het OG-beeld: Inter Medium, 12% van de lockuphoogte, tracking 0,30 maal de
   grootte, tussenruimte 12%, wit op 0,40. `PleyaBrandLockup` tekent exact dat, dus het ident op het
   scherm is hetzelfde beeld als op de shelf.
4. **De bootsplash wordt hetzelfde beeld.** `SetupScreen` tekent dezelfde grond en hetzelfde
   `PleyaBrandLockup`, met alleen de voortgangslijn en de serverstatus erbij. Zodra het ident oplost
   ligt eronder hetzelfde plaatje; de naad is weg. De ademende halo, de warme radiale en de losse P
   met gespatieerde tekst vervallen.
5. **Wat meeliep omdat het gebreken waren, geen ontwerp**: de twee lockuplagen worden vooraf
   gedecodeerd (de eerste frames toonden anders een lege grond); Select, Enter, Escape en spatie
   slaan het ident over, want een afstandsbediening heeft geen tik en een TV-kijker moest de volle
   2800 ms uitzitten; en het ident heeft nu tests en twee goldens, waar het er nul had.

**Wat niet verandert.** Het ident speelt één keer per proces, is over te slaan, en wordt overgeslagen
onder Reduce Motion en op de gereduceerde prestatietier — met de bestaande uitzondering voor Apple
TV, waar de engine de vlag verkeerd rapporteert. De merklaag wordt nergens hertint; het ident en de
topbar zijn twee gebruiksmodi van dezelfde compositie ([DEC-074]).

**Consequences.** `_LightRaysPainter` en `GradientTranslation` zijn weg. `SetupScreen` verliest zijn
`AnimationController` en de ticker-mixin. `PleyaBrandLockup` en `identGround` staan in
`lib/widgets/pleya_wordmark.dart` naast `PleyaWordmark`, zodat er één plek is die weet hoe het merk
op een groot vlak staat. Een latere wens voor méér beweging in het ident is een nieuw besluit tegen
hoofdstuk 8.4, geen aanpassing van een constante.

<a id="dec-078"></a>

## DEC-078: Een mislukt afspelen zegt wat er mis is, en de melding gaat vanzelf weg

**Date:** 2026-09-02
**Status:** accepted
**Context:** Staat de externe schijf van de server na een herstart niet gemount, dan levert Plex de
metadata en de part-key gewoon uit, maar is het bestand er niet. De speler bouwde daar een URL van,
mpv kreeg een 404 en de gebruiker las "Afspelen gestopt", zonder tekst eronder. Dat is de enige
uitkomst waar de gebruiker niets aan heeft: de server is bereikbaar, de titel bestaat, het bestand
niet, en dat laatste is precies wat de melding verzweeg.

Twee dingen werkten daarbij tegen elkaar. Plex vertelt met `checkFiles=1` per part of hij het bestand
kan lezen, en `MediaPart.isPlayable` legde dat al vast — maar het werd alleen gebruikt om een betere
versie te kiezen. Stond élke versie op onleesbaar, dan viel de keuze terug op de eerste en werd die
alsnog geopend. En de classificatie aan de andere kant las maar één logregel: ffmpeg logt de 404,
mpv logt daarna een algemene "Failed to open", en alleen die laatste overleefde. Een 404 werd
bovendien als HLS-segmentprobleem gelezen, want dat patroon stond eerder in de reeks.

Los daarvan bleef de melding staan. Een fout heeft in dit systeem bewust geen looptijd, want een fout
wil een handeling. Bij afspelen klopt die aanname niet: de speler is al gesloten voordat de kaart in
beeld komt, er valt niets te doen, en op een tv klikt niemand hem weg. Drie mislukte pogingen lieten
dus drie kaarten achter die over de video bleven hangen die daarna wél startte.

**Decision:** `PlaybackFailureKind` krijgt `fileUnavailable` als eigen uitkomst, met een eigen kop
("Bestand niet beschikbaar") en een regel die zegt wat er te controleren valt. De classifier leest de
laatste vier fout-logregels samen in plaats van de laatste, en scheidt een 404 op het bestand van een
404 op een segment of playlist. `PlexVideoPlaybackData.hasPlayableVersion` maakt de vlaggen van
`checkFiles=1` opvraagbaar, en `PlexClient.getPlaybackInitialization` weigert daarop met
`PlaybackFileUnavailableException` vóór er een URL geopend wordt. Alle afspeelmeldingen delen het
groepsvoorvoegsel `playback:`, krijgen twaalf seconden looptijd, en worden weggehaald zodra er een
beeld staat. Een herhaalde blijvende melding telt op bij de kaart die er al staat in plaats van er
een tweede naast te zetten.

**Consequences:** De weigering gebeurt op de vlaggen van de server, niet op een eigen inschatting;
stuurt Plex ze niet mee (`checkFiles` niet gevraagd, of een oudere server), dan zijn ze null en blijft
alles zoals het was. Jellyfin kent zo'n vlag niet, dus daar blijft de 404 van de stream de bron van de
diagnose — vandaar dat de classifier het ook zonder voorkennis moet kunnen zien. Twaalf seconden is
een keuze en geen meting: lang genoeg om twee zinnen op een tv te lezen, kort genoeg om de volgende
video niet te overleven. Meldingen buiten het afspelen blijven wél staan tot ze weggeklikt worden;
daar is de aanname dat een fout een handeling wil nog steeds waar.

<a id="dec-079"></a>

## DEC-079: De merkgenerator schrijft op pixels, en zijn omgeving staat vast

**Date:** 2026-09-02
**Status:** accepted
**Context:** Een kale `python3 scripts/gen_brand_assets.py` herschreef zevenenveertig getrackte
iconen die pixel voor pixel gelijk bleven. Twee changelogregels noemen het al als "omgevingsdrift" en
hebben het allebei laten staan, met het gevolg dat elke generatorrun een vuile tree opleverde en
niemand meer kon zien wat er in zo'n diff wél echt veranderde. Fase 9 heeft de generator zelf
gewijzigd, dus het hoort hier opgelost te worden en niet doorgeschoven.

Gemeten in plaats van aangenomen. De bytes verschillen, de pixels niet: de IHDR is gelijk, de IDAT
niet, en `Image.tobytes()` is over alle zevenenveertig identiek. De richting klopt ook niet met een
verschoven compressieniveau — sommige bestanden werden kleiner, andere groter. Dat wijst op een
andere deflate-implementatie, en dat is precies wat er aan de hand is: deze Pillow-wielen zijn
gebouwd tegen **zlib-ng 2.3.3**, de omgeving die de getrackte assets schreef gebruikte stock zlib.
De scheidslijn is exact te trekken in de git-historie: alles wat op 2 september in deze omgeving
opnieuw geschreven is, blijft stabiel; alles van 19 en 28 augustus, geschreven op de Mac, verschilt.

Byte-identieke PNG-uitvoer is dus niet draagbaar te maken. FreeType komt er nog bovenop: dat rastert
de taglinestrook, en daar verschillen de pixels wél tussen versies — dat zijn de drie tvOS-icoonlagen
uit de vorige changelogregel.

**Decision:** Determinisme wordt gedefinieerd op de tekening, niet op de bytes.

1. `save()` codeert eerst naar geheugen, vergelijkt de **pixels** met het bestand dat er al staat, en
   schrijft alleen als ze verschillen. Run #1 levert de bedoelde uitvoer, run #2 een schone tree — op
   elke omgeving, niet alleen op de gepinde. Voor de multi-size `.ico` gaat de vergelijking per
   subbeeld.
2. De encoderinstellingen staan expliciet in `PNG_SAVE` in plaats van op de Pillow-standaarden te
   leunen, zodat een nieuwe standaard de uitvoer niet stil verschuift. Ze staan op de waarden van de
   pin: een andere waarde zou zevenenveertig bestanden opnieuw comprimeren zonder dat er één pixel
   verandert, en dat is precies wat dit besluit wegneemt.
3. De canonieke generatieomgeving staat in `scripts/requirements-brand.txt` (`Pillow==12.3.0`). Het
   script drukt bij het starten af waar het op draait — Pillow, de deflate-implementatie én FreeType —
   en zegt het als dat niet de pin is. Het weigert niet: de pixels blijven gelijk, alleen nieuw
   geschreven bytes kunnen anders uitvallen.

Wat er *niet* gebeurt: de zevenenveertig bestanden worden niet blind opnieuw gecommit, er verandert
geen pixeldata, en er wordt geen gegenereerd asset uitgezonderd van een controle.

**Consequences:** Een generatorrun is voortaan leesbaar — wat erin verandert, is wat er echt
verandert. De valkuil die dit onderweg opleverde staat in het script zelf beschreven: de `print` van
een overgeslagen bestand mag niet binnen de `try` om het decoderen staan, want `BrokenPipeError` is
een `OSError`, en een afgekapte pipe (`| head`) viel daardoor stil in het schrijfpad — één bestand
werd zo alsnog herschreven. Dat is gerepareerd en met een afgekapte pipe nagelopen.

Bij dit werk kwamen twee afgeleiden boven water die nooit meebewogen met de P: de merkmarkeringen van
Pleya Web (`pleya_web/static/brand/pleya-mark-{64,256}.png`), die als handmatige `sips`-verkleining in
een README stonden en aan `app.html`, `NavRail.svelte`, `+layout.svelte`, `login/` en `setup/` de oude
handgemaakte P bleven leveren, en `assets/pleya.png`, het beeld bovenaan de repo. Allebei staan ze nu
in de generator, met dezelfde ondoorzichtige merkgrond als voorheen en alleen de P van nu. De
handmatige route is uit de README gehaald: een afgeleid merkbeeld hoort geen eigen recept te hebben.
<a id="dec-080-tvoslibraryfilters-is-deferred-geblokkeerd-door-het-pleya-server-cataloguscontract-g13"></a>

## DEC-080: `tvos.library.filters` is DEFERRED, geblokkeerd door het Pleya Server catalogus/filtercontract (G13)

**Date:** 2026-08-30
**Status:** accepted

**Context:** De Pleya Verify Definition of Done voor Fase 11 noemt vier scenario's, waaronder `tvos.library.filters`. De onafhankelijke Fase-11-audit (feat/testplane @ 02d038b) sloot de andere drie af maar kon dit scenario niet eerlijk end-to-end bouwen: het bevroren Pleya Server-cataloguscontract (`pleya_verify/contract/verify_api_v1.md`, gespiegeld aan het bevroren `docs/pleya-protocol/v1/openapi.yaml`) draagt op `/libraries/{id}/items` alleen `limit`, `cursor` en `sort`, geen filterparameter en geen filterendpoint. Dat gat staat als G13 in `docs/PLEYA-SERVER-REPLACEMENT-MATRIX.md`, toegewezen aan "een catalogusfase, of een contractvraag vóór PS-7", niet aan een fase die al gesloten is. Client-side filteren over een gecursorde lijst van duizenden items zou het scenario technisch laten slagen zonder dat het bewijst wat het beweert te bewijzen, en Verify mag geen productiegedrag verzinnen om een eigen gate groen te krijgen. Het bestaande scenario dat er wél is (`tvos.library.sort.yaml`) test de Sort-control van de bibliotheekheader, een volledig ondersteunde functie vandaag, en is als zodanig al eerlijk hernoemd van `tvos.library.filters` naar `tvos.library.sort`.

**Decision:** `tvos.library.filters` is voor Pleya Verify Core 1.0 **DEFERRED: blocked by Pleya Server catalog/filter contract G13**. Dit is geen ontbrekende runner- of driver-capability: de scenario-grammatica, `assert.state`, geometrie-assertions en de generieke runner-infrastructuur kunnen het scenario morgen dragen. Het is een productcontract dat nog niet bestaat. De requirement wordt niet geschrapt en niet stilzwijgend versimpeld: hij blijft in de Fase-11 Definition of Done staan als open item, en wordt actief zodra Pleya Server een echt filterendpoint levert (de catalogusfase of contractwijziging waar G13 in de matrix naar wijst). Tot die tijd bouwt Verify geen placeholder-scenario dat op PASS kan komen te staan voor een capability die niet bestaat, en dit besluit ontwerpt geen filterprotocol vooruit. Met deze formalisering is Fase 11 voor Verify Core 1.0 administratief gesloten met precies één expliciet gedeferred productcontract-requirement; Fase 12 kan beginnen zonder dat een volgende sessie opnieuw hoeft te bepalen of Fase 11 "bijna groen" of "rood" is.

**Aanvulling 23 september 2026 (TV6):** `tvos.library.sort` is ingetrokken, omdat LIB7 (DEC-092) de bibliotheekkop met de Sort-control op TV door bronbeheer heeft vervangen. De volgorde na een sortering heeft sindsdien geen Verify-dekking; die hoort bij de TV8-rij "filters en sorteren". De rest van dit besluit (`tvos.library.filters` DEFERRED op G13) blijft staan. Onderstaande Consequences beschrijven de stand van 30 augustus.

**Consequences:** `tvos.library.sort` blijft als aparte, geldige regressie-/acceptatiescenario staan en vervangt `tvos.library.filters` niet inhoudelijk. `pleya_verify/scenarios/README.md` benoemt de DEFERRED-status expliciet naast de bestaande uitleg over G13. Reactivering hoort bij het moment waarop het cataloguscontract een filterparameter of filterendpoint krijgt, niet bij een latere Verify-fase op eigen initiatief.

## DEC-081: Fase 12 gesloten, false-PASS-aanval op `tvos.sidebar.collapse` bewijst dat Verify een echte regressie rood maakt

**Date:** 2026-08-30
**Status:** accepted

**Context:** Fase 11 bewijst dat Pleya Verify een goede build groen kan verklaren. Dat bewijst niet dat een kapotte build ook echt rood wordt met een bruikbare FAILED-evidencebundel, en dat is precies het gat waar een niet-bestaand scenario of een timergebaseerde suppressie zich achter kan verschuilen, zoals de Fase-11-audit al bij Back/Menu vond. Fase 12 sluit dat gat met een echte, lokale, nooit-gecommitte sabotage tegen een scenario dat vóór de sabotage aantoonbaar groen was.

**Decision:** Gekozen gate: `tvos.sidebar.collapse` (2x PASS bewezen op tvOS in Fase 11, opnieuw bevestigd deze sessie op commit `d021ffd`, working tree schoon). Gekozen sabotage: `lib/widgets/side_navigation_rail.dart:120`. `state: () => {'selected': isSelected, 'collapsed': isCollapsed}` werd `state: () => {'selected': isSelected, 'collapsed': !isCollapsed}`. Dit breekt geen layout en geen navigatie; het laat `NavigationRailItem` zijn eigen automation-state omgekeerd rapporteren aan `AutomationNode`, hetzelfde booleaans veld dat het scenario op regel 28 toetst. Een echte automation-observatie-invariant, geen YAML-truc.

Cyclus, alle runs deze sessie zelf uitgevoerd:

1. Baseline PASS vóór sabotage: run `tvos-sidebar-collapse-1788112629069`, commit `d021ffd`, dirty=false.
2. Sabotage toegepast (ongecommit), app herbouwd (`scripts/tvos_sim.sh build && run`).
3. FAILED run `tvos-sidebar-collapse-1788112762601`: `assert failed: state(nav.discover.collapsed): 'nav.discover'.state.collapsed is false, expected true`. `manifest.json` toont commit `d021ffd`, dirty=true, target tvos-sim, het juiste app-instance, en alle zeven voorgaande stappen op ok=true met precies de falende stap als achtste. `ui-tree/final.json` bevat `nav.discover` met `bounds.width: 48.0` (de bekende collapsed-breedte) naast `state.collapsed: false`, de tegenstrijdigheid die de bug bewijst zonder de run opnieuw te hoeven zien. `focus-trace.json` (3 overgangen), `fixture/requests.jsonl` (41 echte paden), `app.log`, `driver.log` en `report.md` zijn alle aanwezig en niet leeg. Geen `screenshots/`: de scenario-stap die ze maakt (regel 29) komt na de falende assert op regel 28 en draait dus per scenariocontract niet, geen bundelgat.
4. Sabotage exact gereverteerd (`git checkout -- lib/widgets/side_navigation_rail.dart`); `git status` schoon; app herbouwd.
5. PASS run `tvos-sidebar-collapse-1788112895441`: commit `d021ffd`, dirty=false, ander run-id en ander instance-pid dan de FAILED run (geen hergebruikte evidence), alle drie de screenshots aanwezig, geverifieerd als echte 3840×2160 RGBA-captures met volle luminantierange (niet zwart/leeg), en de state-assertion op regel 28 toont weer `actual: true`.

False-PASS attack-matrix (bestaande hardening getoetst, geen nieuwe infrastructuur nodig: alle negen categorieën zijn al gedekt):

| Aanval | Guard | Bewijs | Status |
| --- | --- | --- | --- |
| Verkeerde/stale app-instance | `instance_discovery.dart` verwerpt een announcement op de verkeerde poort of van vóór deze launch | `instance_discovery_test.dart` (13 tests) + Fase-11-fix `05e5e81` | gedekt |
| Launch failure | `runScenario` termineert het proces ook als `launch()` gooit; een run die nooit launchte roept nooit terminate | `run_scenario_test.dart`: "a launch() that throws still gets terminated", "a run that never launched does not call terminate" | gedekt |
| Zwarte/lege screenshot | `screenshot_probe.dart` verwerpt een capture met te weinig distincte pixelwaarden | `screenshot_probe_test.dart` (7 tests, incl. "rejects the all-black capture") + handmatige luminantiecheck op de PASS-bundel van vandaag (0–255 op alle drie) | gedekt |
| Stale UI tree | elke `assert`/`wait_until`/eindbundel haalt `driver.uiTree()` opnieuw op; geen cachelaag in `run_scenario.dart` | codeonderzoek vandaag (`run_scenario.dart:253,380,406`) + `media-detail.episode-refresh` (Fase-11-audit: child_count 10→11 na fixture-mutatie tijdens playback) | gedekt |
| Lege focus trace | `AutomationFocusLog` start vóór het eerste frame, één persistente callback per proces | `automation_focus_log_test.dart` (4 tests) + niet-lege focus-trace.json in zowel de FAILED- als de PASS-bundel van vandaag | gedekt |
| Ontbrekende fixture requests | `requestsSince()`-castfix (`7c20720`) | echte requestpaden in de FAILED-bundel van vandaag (41 regels) | gedekt |
| Overgeslagen scenario-stap | een onbekend verb faalt hard in plaats van te no-oppen; het manifest legt elke uitgevoerde stap in volgorde vast | `run_scenario_test.dart`: "an unimplemented verb fails cleanly instead of silently no-opping" + FAILED-manifest van vandaag toont alle voorgaande stappen plus precies de falende stap | gedekt |
| Wait/event meldt te vroeg succes | `wait_until` pollt elke 150ms tegen live staat; een event-wacht leest altijd `eventsSince(0)`, dus geen gemist-en-toch-aangenomen event | codeonderzoek (`run_scenario.dart:336-354`) + `run_scenario_test.dart`: "wait_until times out and the run fails with a clear message" | gedekt |
| Onvolledige evidencebundel | elke schrijver produceert zijn bestand ook als de onderliggende inhoud leeg is | `evidence_bundle_test.dart`: "an empty log still produces the file, so a bundle is never silently incomplete" + handmatige inspectie van alle acht bewijsklassen in de FAILED-bundel van vandaag | gedekt |

Testbewijs, alle drie deze sessie zelf gedraaid: `flutter test` 4787 passed / 9 skipped / 0 failed. `pleya_verify/runner`: `dart test` 198/198. `pleya_verify/fixture_server`: `dart test` 75/75.

**Consequences:** Fase 11 en Fase 12 zijn beide gesloten voor Verify Core 1.0. `tvos.sidebar.collapse` blijft de referentiegate voor een toekomstige false-PASS-regressietoets op een ander scenario. Er is geen productcode of testinfrastructuur bijgekomen: de negen aanvalscategorieën waren al gedekt, en de sabotage van vandaag bestaat nergens meer buiten deze DEC en de niet-ingecheckte `.build/pleya-verify/`-evidencebundels op deze machine. `working tree` was bij het schrijven van deze DEC schoon op `d021ffd` plus deze documentatiewijziging.

## DEC-082: Pleya Verify MCP is een dunne adapter boven de bestaande CLI, geen tweede implementatie

**Date:** 2026-08-30
**Status:** accepted

**Context:** Fase 13 vroeg om een MCP (Model Context Protocol) laag waarmee een agent een bestaand Verify-scenario kan starten, zonder dat er een tweede scenario-engine, driver-laag of PASS/FAIL-beslissing naast de bestaande CLI ontstaat. De bindende architectuur was vooraf vastgelegd: MCP praat uitsluitend met `pleya_verify/runner/bin/verify.dart` als subprocess, en gebruikt de bestaande `--json`-modus.

Het bestaande `run --json`-contract had daarvoor één klein gat: het gaf alleen `ok`, `result`, `bundle` en `failureMessage` terug, nooit `scenario`, `target`, het echte proces-exitcode of het pasteable CLI-commando, en foutpaden (ontbrekend bestand, parse-fout, validatiefout, geen driver voor het target) schreven alléén platte tekst naar stderr, ook met `--json` aan. Zonder die velden had de MCP-laag zelf opnieuw moeten bepalen of een run een echte scenario-uitkomst was of een configuratiefout, precies de duplicatie die de opdracht verbood.

**Decision:** Twee wijzigingen, beide chirurgisch:

1. `pleya_verify/runner/bin/verify.dart`'s `run --json` geeft nu op elk exit-pad hetzelfde envelope terug: `ok`, `result` (`PASS`/`FAILED`/`ERROR`), `scenario`, `target`, `bundle_dir`, `failure_message`, eventueel `errors`, `exit_code` en `command` (de exacte argv om de run buiten MCP te herhalen). `ERROR` is een nieuwe, aparte waarde voor alles dat vóór of tijdens dispatch afbreekt (ontbrekend bestand, parse-/validatiefout, geen driver); die staat nooit gelijk aan `FAILED`. Er is geen scenario-, fixture-, driver- of assertion-logica bijgekomen: dit is uitsluitend het al bestaande resultaat consistent naar buiten brengen. `dart test` in `pleya_verify/runner`: 201/201 (198 bestaand + 3 nieuw, gericht op precies dit contract).
2. `pleya_verify/mcp/` is een nieuw, op zichzelf staand Dart-pakket met twee tools: `list_scenarios` (dunne wrap om `list scenarios --json`) en `run_scenario` (matcht de opgegeven naam tegen die lijst, start `run <pad> --json` als subprocess met een argv-lijst, nooit een shell-string, en geeft het CLI-envelope ongewijzigd door). `lib/src/mcp_server.dart` implementeert alleen het stdio-transport (newline-delimited JSON-RPC 2.0: `initialize`, `tools/list`, `tools/call`); een exception uit een tool-handler wordt `isError: true`, nooit een crash van de server. `dart test` in `pleya_verify/mcp`: 23/23, waarvan één test (`test/real_cli_integration_test.dart`) tegen de echte CLI-subprocess draait (`list scenarios --json`, bewust de goedkoopste subcommando, geen simulator of `flutter build` nodig) in plaats van tegen een fake.

**End-to-end bewijs, twee keer zelf gedraaid via de echte stdio MCP-server tegen `macos.smoke.boot`:**

Run 1: bundle `.build/pleya-verify/macos-smoke-boot-1788116256855` (pid 21265). Run 2: bundle `.build/pleya-verify/macos-smoke-boot-1788116458383` (pid 29543, dus een echt tweede, onafhankelijk app-instance, geen hergebruikte evidence). Beide runs: `reset_app`, `launch`, `sign_in`, `wait_until`, `assert` allemaal `ok: true`; beide falen deterministisch op exact dezelfde stap, `snapshot` (regel 10), met `Bad state: screencapture failed (exit 1): could not create image from window`. Een losse `screencapture -x` op dezelfde machine slaagt (volledig scherm, 2560×1440), dus het is geen ontbrekende Screen Recording-permissie in algemene zin; dit is een window-scoped capture (`-l<windowid>`) die in deze koppen-loze/remote sessie op een drie-schermen-opstelling niet lukt, exact de klasse fout die `macos_driver.dart`'s eigen foutmelding al benoemt. Dat is een omgevingsbeperking van deze sessie, geen defect in de MCP-laag of de CLI: de fixture server, de isolatie-build, de app-launch, sign-in, wachtcondities en de state-assertion werkten allebei de keren volledig, en de MCP-tool gaf het echte `FAILED`-resultaat (inclusief `bundle_dir` en `failure_message`) ongewijzigd door, met `isError: false`, precies zoals bedoeld: een echte CLI-uitkomst, geen MCP-infrastructuurfout, en geen false PASS.

**Consequences:** De architectuur `MCP -> CLI -> runner -> evidence` staat bewezen, inclusief de FAIL-tak: een echte, reproduceerbare FAILED-uitkomst komt via MCP net zo eerlijk binnen als via de CLI zelf. Een schone PASS-demonstratie van `macos.smoke.boot` op deze specifieke machine vereist eerst het window-capture-probleem op te lossen (buiten de scope van Fase 13, en geen MCP- of CLI-wijziging); wie dat wil narekenen kan het teruggegeven `command`-veld één-op-één in `pleya_verify/runner` draaien. `pleya_verify/mcp/README.md` documenteert de architectuur, de tools, agent-gebruik en de security-eigenschappen (geen path traversal, geen shell-interpolatie, stdout uitsluitend protocol). Fase 13 is hiermee gesloten.

## DEC-083: Pleya Verify CI, drie gescheiden gates, geen tweede execution-path

**Date:** 2026-08-30
**Status:** accepted

**Context:** Fase 14 vroeg om CI voor Pleya Verify volgens een vooraf vastgelegde richting: een verplichte, snelle Linux-gate voor alles dat geen simulator nodig heeft, een aparte macOS/simulator-gate, en tvOS aanvankelijk niet-verplicht. De bindende regel was dat CI uitsluitend orchestration is: de bestaande CLI/runner blijft de enige plek waar scenario's gedraaid en beoordeeld worden, en geen enkele scenario-FAIL of infrastructuur-ERROR als PASS mag verschijnen, ook niet om een run "groen genoeg" te krijgen.

Inventarisatie vooraf: `.github/workflows/ci.yml` (de bestaande Flutter-app-CI) raakt `pleya_verify/` nergens, en `scripts/ci_checks.sh` evenmin. De drie standalone Dart-pakketten (`fixture_server`, `runner`, `mcp`, alle drie `sdk: ">=3.12.0 <4.0.0"`, voldaan door de gepinde Flutter 3.44.0's gebundelde Dart 3.12.2) hadden geen CI-dekking. Er bestaat geen `.gitea/workflows/` in deze repository; Gitea (`origin`) is hier uitsluitend een git-remote, geen aparte CI-pipeline om mee te synchroniseren. Er is geen classic branch protection en geen ruleset op `main` of `feat/testplane` (`gh api repos/.../branches/.../protection` → 404, `gh api repos/.../rulesets` → `[]`): "required" is in deze repository dus een intentie die alleen via workflow-triggers en documentatie is af te dwingen, niet via GitHub-governance.

**Decision:** Eén nieuwe workflow, `.github/workflows/pleya-verify.yml`, drie jobs:

1. **`portable`** (ubuntu-latest, required-kandidaat). `dart test` in `pleya_verify/{fixture_server,runner,mcp}` plus een scenario schema-check (`list scenarios --json` en `validate` op elk bestand in `pleya_verify/scenarios/*.yaml`), puur parsen, geen driver-dispatch. Geen simulator, geen Xcode, geen secrets, geen netwerk. Triggers: push/PR naar `main`, `workflow_dispatch`, wekelijkse `schedule`.
2. **`macos-verify`** (macos-26, bewust buiten required omdat er geen governance is om het aan te hangen én omdat één scenario aantoonbaar niet draait, zie hieronder). Draait `macos.smoke.boot` (target `macos`) en `discover.hero.layout` (target `ios-sim`) elk via `dart run bin/verify.dart run <scenario> --json`, precies het bestaande CLI-commando uit `pleya_verify/mcp/README.md`. Geen los `flutter build`-commando in de workflow: `run_scenario.dart` roept `driver.build()` zelf al aan, dus CI voegt geen tweede build-pad toe.
3. **`tvos-verify`** (macos-26, `if: workflow_dispatch || schedule`, dus nooit op een gewone push/PR-check). Installeert `idb` via `brew tap facebook/fb && brew trust --tap facebook/fb && brew install facebook/fb/idb` (de actuele upstream-route uit de `facebook/idb`-README; `idb.rb` is een metapackage die `idb-cli` en `idb-companion` binnenhaalt), gevolgd door een harde verificatiestap (`which idb`, `which idb_companion`, `idb_companion --version`) en draait daarna `tvos.smoke.boot`. Dit is de enige driver die `idb` nodig heeft (`inputRoute => 'idb'`, hardcoded, `doctor()` eist `checks['input'] == 'idb'`); de andere twee targets hebben geen HID-tool nodig (macOS praat transport-HTTP, iOS-sim stuurt input via `xcrun simctl` direct).

Elke jobs' evidence (`.build/pleya-verify/*`, met de per-driver app-installcaches `*-app/` uitgesloten) gaat als `actions/upload-artifact@v7` mee, `if: always()`, `retention-days: 14`. Alle acties volgen de bestaande pin-conventie uit `ci.yml`/`build.yml`: `subosito/flutter-action` op exact SHA met versiecommentaar, first-party GitHub-actions op major-versietag (`@v7`/`@v6`), `flutter-version-file: .fvmrc`. `permissions: contents: read` op alle drie de jobs, geen secrets nodig voor `portable` of `macos-verify`.

**Echte GitHub Actions-runs, alle vier zelf getriggerd en geïnspecteerd (repo `michelknoop21/pleya`, branch `feat/testplane`, tijdelijk toegevoegd aan de `push`-trigger voor deze validatie, zie Consequences):**

| Run | Aanleiding | `portable` | `macos-verify` | `tvos-verify` |
| --- | --- | --- | --- | --- |
| `33330978192` | eerste push | FAILED: `dart pub get --enforce-lockfile`, elk `pleya_verify/*`-pakket gitignored zijn eigen `pubspec.lock` (library-conventie, anders dan het root-pubspec.lock); `--enforce-lockfile` eist een bestand dat hier nooit gecommit wordt | FAILED, zelfde oorzaak (`runner dependencies`-stap) | skipped (push, geen dispatch/schedule) |
| `33331085982` | fix: `--enforce-lockfile` weg voor de drie subpackages | **PASS**, 75+201+23 tests + 7/7 scenario's gevalideerd | job-conclusie failure, maar uiteengelegd: `macos.smoke.boot` **FAILED** op `flutter build macos` zelf (`No profiles for 'nl.michelknoop.pleya' were found`, automatische signing heeft geen Development Team/profiel op de hosted runner); `discover.hero.layout` **PASS**, echt, exit 0, bundel `discover-hero-layout-1788118612062` | skipped |
| `33332096402` | fix: evidence-upload sluit `*-app/` build-caches uit (de vorige run uploadde 155MB, waarvan bijna alles de geïnstalleerde `ios-app/Runner.app`-kopie was, geen evidence) | **PASS** (reproductie) | zelfde uitkomst als hierboven, reproductie: `macos.smoke.boot` FAILED (signing), `discover.hero.layout` PASS; evidence-artifact nu 253KB in plaats van 155MB | skipped |
| `33332644130` | handmatige `workflow_dispatch` (na drie push-runs registreert GitHub de workflow pas als dispatchbaar) | PASS (reproductie) | zelfde uitkomst als hierboven (reproductie) | FAILED, infrastructuurfout: de installatiestap deed `brew trust facebook/fb || true` gevolgd door een niet-gekwalificeerde `brew install idb-companion`, zonder eerst `brew tap facebook/fb` te draaien. Homebrew kon de formule daardoor niet resolven (`No available formula with the name "idb-companion"`, met de misleidende suggestie `brew install --cask companion`, een ander product). `tvos_sim.sh doctor` en `tvos.smoke.boot` werden om die reden overgeslagen. Dit was geen upstream-beperking: `facebook/homebrew-fb` bevat op controledatum 31 augustus 2026 nog steeds `idb-companion.rb` (v1.5.1) en de metapackage `idb.rb`, en de officiële `facebook/idb`-README schrijft `brew install facebook/fb/idb` voor |
| `33370765380` | correctieronde: `brew tap facebook/fb && brew trust --tap facebook/fb && brew install facebook/fb/idb` plus een harde `which`/`--version`-verificatiestap | PASS (reproductie) | zelfde uitkomst als hierboven (reproductie) | Voor het eerst voorbij de installatie: `which idb`/`which idb_companion`/`idb --help`/`idb_companion --version` slaagden alle vier, en `tvos_sim.sh doctor --json` bevestigde `"input":"idb"` (dus een echte idb-HID-verbinding, geen AppleScript-fallback). `tvos.smoke.boot` zelf **FAILED**, maar op een andere, eveneens corrigeerbare oorzaak: `xcodebuild` liep stuk op `Unable to load contents of file list: '.../Pods-Runner-frameworks-Debug-input-files.xcfilelist'`, omdat `tvos/Pods/` in `.gitignore` staat en op een verse checkout nooit bestaat; noch `tvos_sim.sh build`, noch de `tvos_beta`-fastlane-lane riep ooit het al aanwezige `tvos/scripts/pod_install.sh` aan. Gefixt door die aanroep toe te voegen aan `tvos_sim.sh build` (vóór `xcodebuild`, na `fetch_engine.sh`, want het Podfile leest `tvos/Flutter/Generated.xcconfig` dat `fetch_engine.sh` schrijft) |
| `33371859018` | correctieronde: `tvos_sim.sh build` roept nu `tvos/scripts/pod_install.sh` aan, ná `fetch_engine.sh` en vóór `xcodebuild` | PASS (reproductie) | zelfde uitkomst als hierboven (reproductie): `macos.smoke.boot` FAILED op dezelfde signingbeperking, `discover.hero.layout` PASS | `tvos.smoke.boot` **PASS**: `{"ok":true,"result":"PASS","scenario":"tvos.smoke.boot","target":"tvos-sim","exit_code":0}`, bundel `tvos-smoke-boot-1788164225236`. De scenariostap zelf liep van 08:16:58 tot 08:24:20 UTC, ruim zeven minuten reële simulatorboot- en assertietijd op een verse checkout zonder enige handmatige voorbereiding. Alle stappen van de job, inclusief `Upload evidence bundle`, groen |

`discover.hero.layout` (target `ios-sim`) is hiermee het eerste Apple-platform Verify-scenario met een bewezen, herhaalbare, echte PASS op een GitHub-hosted macOS-runner: geen `idb`, geen Apple-signing nodig (simulatorbuilds worden niet code-signed), driver praat via `xcrun simctl` en de bestaande transport-HTTP-laag. `macos.smoke.boot` faalt niet op de Fase-13-window-capture-beperking (die stap werd nooit bereikt) maar op een eerdere, even reële hosted-runner-beperking: de macOS Debug-scheme van `Runner.xcodeproj` vraagt automatische signing met een echt Apple Developer Team, en een hosted runner heeft er geen. Een Apple-signing-secret (team-ID, certificaat of een App Store Connect API-key) is één mogelijke oplossing, maar niet de enige: `MacosDriver.build()` kopieert de gebouwde app al naar een geïsoleerde Verify-bundel en tekent die kopie zelf al ad hoc met `codesign --force --deep --sign -` (`pleya_verify/runner/lib/src/driver/macos_driver.dart:141-145`), terwijl de bronbuild op zijn beurt draait onder `CODE_SIGN_STYLE = Automatic` met `"CODE_SIGN_IDENTITY[sdk=macosx*]" = "Apple Development"` en zonder `DEVELOPMENT_TEAM` (`macos/Runner.xcodeproj/project.pbxproj:785-786`). Er ligt dus ook een onderzoeksroute open waarin alleen de bronbuild voor Verify ongetekend of ad hoc gebouwd wordt, zonder secret en zonder de productie-signing aan te raken. Beide routes zijn een aparte, aanzienlijke beslissing die buiten de Fase-14-scope valt (Deel H: "geen secrets nodig voor deterministic gates"); dit blijft de niet-vereiste toestand tot een toekomstige sessie er expliciet voor kiest. Verify zelf gedroeg zich hier exact zoals ontworpen: een echte `FAILED` met `failure_message`, geen false PASS, geen verzwakte assertion.

**Consequences:**

- De `push`-trigger op `.github/workflows/pleya-verify.yml` kreeg tijdelijk `feat/testplane` naast `main` toegevoegd, uitsluitend om deze vier runs op deze branch te kunnen zien zonder een PR te openen of op `main` te werken (`workflow_dispatch` vereist dat het workflow-bestand al op de default branch staat, wat vóór de eerste merge niet het geval is). Die regel wordt uit de trigger verwijderd zodra deze DEC gecommit is; de definitieve trigger is push/PR naar `main` plus `workflow_dispatch` plus wekelijkse `schedule`, identiek aan de bestaande `ci.yml`-conventie.
- **Intended vs. enforced required status.** `portable` is de required-kandidaat: deterministisch, geen secrets, tweemaal reproduceerbaar groen. Er is geen branch protection of ruleset op deze repository (geverifieerd via de GitHub API, zie Context), dus niets in GitHub zelf dwingt dat vandaag af. Wie dat wil instellen, voegt `portable` toe als required status check in de branch-protection-instellingen van `main`, een repository-instelling die deze sessie bewust niet zelf heeft gewijzigd.
- `macos-verify` blijft buiten "intended required" tot de signing-beperking is opgelost (via een Apple-signing-secret, of via een Verify-only ad hoc/ongetekend buildpad zoals hierboven beschreven, beide buiten scope) of het `macos.smoke.boot`-scenario is losgekoppeld van een lokale Debug-build met automatische signing (een wijziging aan `macos_driver.dart`/`Runner.xcodeproj`, ook buiten scope). `discover.hero.layout` op zichzelf heeft nu wél een reproduceerbaar bewijs van betrouwbaarheid; een toekomstige sessie kan overwegen om alleen dát scenario naar een eigen, wél required job te verplaatsen; deze sessie doet dat niet, om niet vooruit te lopen op een scope die Fase 14 niet vroeg.
- `tvos-verify` is en blijft initieel niet-required per de oorspronkelijke Fase-14-beslissing; de trigger (`workflow_dispatch`/`schedule` only) zorgt daar al voor, niet een governance-instelling. Runs `33332644130` en `33370765380` waren allebei geen platformbeperking, maar twee losse, corrigeerbare fouten in onze eigen automatisering: eerst een ontbrekende `brew tap`, daarna een nooit aangeroepen `pod_install.sh` voor de niet-gecommitte `tvos/Pods/`. Beide zijn gerepareerd, en run `33371859018` bevestigt het resultaat: `tvos.smoke.boot` haalt een echte PASS op een verse GitHub-hosted runner, zonder enige handmatige voorbereiding. Fase 14 sluit hiermee met alle drie de gates aantoonbaar werkend: `portable` en `tvos-verify` allebei tweemaal reproduceerbaar groen, `macos-verify` met één bewezen PASS (`discover.hero.layout`) en één `FAILED` die op een hosted-runner-signingbeperking staat, niet op een fout in Verify zelf.
- Gitea (`origin`) draait geen eigen CI voor dit project; er is niets om mee te synchroniseren of te dupliceren.
- `pleya_verify/scenarios/README.md` noemt nu welke scenario's welke CI-job draait.

## DEC-084: Fase 15 gesloten, Pleya Verify heeft nu een documentatielaag naast de code

**Date:** 2026-08-31
**Status:** accepted

**Context:** Pleya Verify (`pleya_verify/`) draait sinds Fase 14 met een bewezen CLI, MCP-laag en CI, maar had geen enkel document dat het geheel uitlegt: `lib/automation/pleya_verify.dart:2` verwees al naar `docs/architecture/pleya-verify.md`, een pad dat nog niet bestond, en `CLAUDE.md`/`AGENTS.md`/`CONTRIBUTING.md` noemden Pleya Verify nergens. Het oorspronkelijke plan (`pleya-verify-refactored-seal.md`, Fase 15) noemde vijf deliverables: de architectuurdoc, een agent-imperatieve testdoc, referenties plus een agentregel in de drie instructiebestanden, deze DEC-entry, en `pleya_verify/README.md`. Twee aannames uit dat plan bleken achterhaald: het wilde `DEC-080` nemen (inmiddels al gebruikt door de G13-defer uit Fase 11; het eerstvolgende vrije nummer is dit, DEC-084), en het beschreef de Fase-13-MCP-laag als "TypeScript op bun", terwijl hij in Dart gebouwd is (`pleya_verify/mcp/lib/src/mcp_server.dart`), zoals `pleya_verify/mcp/README.md` ook al correct documenteerde.

**Decision:** Alle vijf deliverables geschreven, geverifieerd tegen de daadwerkelijke code in plaats van tegen het plan uit augustus:

- `docs/architecture/pleya-verify.md`: waarom Pleya Verify bestaat, de grens met `flutter test`/`tvos_sim.sh`/`pleya_web`-e2e, het `/v1/*`-transportcontract, de fixture-server, de scenariogrammatica (`setupVerbs`/`stepVerbs`), de tvOS-invoerinvariant ([C2]), de bewijsstructuur inclusief screenshot-source-of-truth ([C5]), en de bekende grenzen (G13-defer, macOS-signing in CI, MCP is Dart).
- `docs/testing/pleya-verify-for-agents.md`: imperatief, in het Engels zoals `AGENTS.md` en `pleya_verify`'s eigen README's/SPEC's: het eerste commando (`scripts/tvos_sim.sh doctor` voor tvOS; er bestaat geen los `verify.dart doctor`-subcommando), hoe je een scenario schrijft, wat je doet bij een `FAILED`/`ERROR`, en een expliciete "never do this"-lijst (geen tvOS-invoer via `/v1/input/*`, geen `/v1/screenshot` als visuele waarheid, geen verzonnen fixture-gedrag om een scenario groen te krijgen).
- `CLAUDE.md` (nieuwe sectie "Pleya Verify"), `AGENTS.md` (nieuwe bullets onder "Architecture That Matters" en "Working Rules For Future Agents"), `CONTRIBUTING.md` (nieuwe sectie vóór "tvOS testen in de simulator"): elk met de agentregel: een relevante UI-/focuswijziging is niet volledig geverifieerd zonder passende Pleya Verify-assertions en visuele evidence, tenzij de omgeving aantoonbaar geen ondersteund target kan draaien (dan expliciet rapporteren welk bewijs ontbreekt), en geen zware gate voor pure backendcode.
- Deze entry, `DEC-084`, in plaats van het door het plan veronderstelde `DEC-080`.
- `pleya_verify/README.md`: top-levelniveau, layout-tabel, quick start, en de drie CI-jobs uit DEC-083.

Taalkeuze, niet expliciet in het plan vastgelegd: `docs/architecture/pleya-verify.md` en deze entry in het Nederlands, zoals alle overige bestanden direct in `docs/` (`DECISIONS.md`, `pleya-server-architecture.md`); `docs/testing/pleya-verify-for-agents.md` en `pleya_verify/README.md` in het Engels, zoals `AGENTS.md` en de bestaande `pleya_verify/{scenarios,mcp,geometry,redact}`-README's/SPEC's. De toevoegingen in `CLAUDE.md`/`AGENTS.md`/`CONTRIBUTING.md` volgen de bestaande taal van elk bestand.

**Consequences:** Alle vijf Fase-15-deliverables staan op schijf, elk stuk feitelijk beweerde inhoud (endpointlijst, verbwoordenlijsten, MCP-toolnamen, CLI-subcommando's, testpaden) is teruggelezen tegen de daadwerkelijke bronbestanden en niet overgenomen uit het plan zonder controle. Op het moment van schrijven van deze entry was dat nog uitsluitend documentatie. Een audit ná deze entry, en vóór het committen ervan, vond alsnog tien reële hardening-gaten in de code eronder; die ronde en de definitieve Core 1.0-sluiting staan in [DEC-085](#dec-085-vijf-hardening-fixes-en-het-definitieve-hosted-ci-bewijs-sluiten-pleya-verify-core-10), niet hier.

## DEC-085: Vijf hardening-fixes en het definitieve hosted CI-bewijs sluiten Pleya Verify Core 1.0

**Date:** 2026-08-31
**Status:** accepted

**Context:** Ná DEC-084 (de vijf Fase-15-documentatiedeliverables), en vóór die entry gecommit werd, vond een aparte controleronde tien punten die vóór een echte Core 1.0-sluiting opgelost moesten zijn, allemaal in de code onder `pleya_verify/` en `lib/automation/`, niet in documentatie. Vijf commits losten ze op:

- `4595ebf`: `/v1/*` accepteerde elk verzoek zonder `Authorization` zodra `PLEYA_VERIFY_TOKEN` niet op build-tijd was gezet, wat in elke CI-build het geval was. `AutomationServer.start()` genereert nu per launch een eigen `Random.secure()`-bearer-token, vereist die zonder uitzondering op elk `/v1/*`-verzoek, en schrijft hem alleen in `instance.json` naast port/pid. Een tweede gat zat in dezelfde commit: een ongevalideerde `base_url` op `/v1/signin` en `/v1/connections/seed` maakte van een loopback-only endpoint een open SSRF-proxy; `rejectNonLoopbackBaseUrl` laat nu alleen een letterlijk `http://127.0.0.1`- of `http://[::1]`-adres door.
- `bb6d2fd`: evidence-redactie herkende een credentialveld alleen bij een exacte naam, zodat een samengestelde sleutel als `oldPassword` of `userAccessToken` ongeredacteerd doorheen liep. `_isSecretKey` matcht nu op woordgrenzen van de canonieke sleutelvorm; `fixture_mutate`-resultaten en teardown-exceptionstrings gaan voortaan door dezelfde redactie als elk ander stepresultaat.
- `62c3739`: subprocess- en fixture-controlcalls hadden geen eigen deadline, dus een vastgelopen simulator of een niet-antwoordende fixture blokkeerde een MCP-aanroep onbepaald en liet het kindproces achter. Elke call race't nu tegen een deadline en ruimt het kindproces op (`SIGTERM` dan `SIGKILL`) vóór de aanroep teruggeeft; een timeout is altijd een expliciete infrastructuurfout, nooit een scenario-uitkomst.
- `7a9c8c0`: een onverwachte exception boven de al afgehandelde paden (kapotte YAML die niet als `ScenarioParseException` binnenkwam) liet `main()` de fout ongevangen laten vallen, zonder JSON op stdout. `_runScenarioCommand` en `_runValidate` vangen dat nu af met een top-level catch die alsnog exact de envelope teruggeeft die `--json` voor elk ander pad al belooft.
- `3eac2d8`: `set_pref`, `focus` en `back` stonden in `setupVerbs`/`stepVerbs` zonder case in `run_scenario.dart` en zonder gedefinieerde semantiek; verwijderd in plaats van alsnog geïmplementeerd, bewaakt door een nieuwe structurele parity-test tussen de vocabulaire en de engine-switch.

Elk van de vijf is inhoudelijk uitgeschreven in `docs/architecture/pleya-verify.md`, sectie "Security-grens (Core 1.0)".

**Decision:** Ná de vijf fixes is hosted CI-run [`33391955462`](https://github.com/michelknoop21/pleya/actions/runs/33391955462) het definitieve hardening-bewijs, gedraaid op HEAD `d4459bd9ddebd74b047ddc8b209df3fa3371d756`:

- `portable` (Linux): **PASS**, alle drie testsuites (76+216+25 tests) en het schema-check op alle zeven scenario's.
- `discover.hero.layout` (target `ios-sim`): **PASS**, `exit_code: 0`.
- `tvos.smoke.boot` (target `tvos-sim`, `workflow_dispatch`, niet required): **PASS**, `exit_code: 0`, met echte `idb`-invoer en per-instance auth/discovery (dezelfde `instance.json`-mint als hierboven).
- `macos.smoke.boot` (target `macos`): **FAILED**, `Bad state: flutter build macos failed (exit 1)`, dezelfde reeds gedocumenteerde hosted-runner-signingbeperking als in [DEC-083](#dec-083-pleya-verify-ci-drie-gescheiden-gates-geen-tweede-execution-path) (geen Development Team/profiel op de hosted runner), geen nieuwe regressie.

De required-candidate `portable`-gate en de uitgevoerde iOS/tvOS Verify-scenario's zijn groen; de gecombineerde workflowconclusie van run `33391955462` blijft rood, uitsluitend door de expliciet non-required `macos.smoke.boot`-signingbeperking. Branch protection dwingt dit op dit moment niet af; er is geen required-status-check ingesteld op `feat/testplane` of `main` die dit garandeert.

**Consequences:** Pleya Verify Core 1.0 is hiermee compleet: deterministic fixture-backed scenario's, drie platformdrivers (macOS/iOS-sim/tvOS-sim), UI-boom/focus/events/geometrie-assertions, autoritatieve compositor-screenshots als visuele waarheid, complete evidencebundels, false-PASS-verdediging (Fase 12), CLI, MCP-laag (Fase 13), CI-orkestratie (Fase 14), fail-closed control-plane-auth, bounded execution, en redactie-/securityhardening (dit besluit). Bekende, niet-blokkerende grenzen: macOS-hosted-buildsigning in CI, `tvos.library.filters` (DEFERRED voor G13, [DEC-080](#dec-080-tvoslibraryfilters-is-deferred-geblokkeerd-door-het-pleya-server-cataloguscontract-g13)), en tvOS-D-pad-navigatie binnen het systeemtoetsenbord (niet simuleerbaar, zie CONTRIBUTING.md). Geen nieuwe featurescope geopend; een volgende sessie die verder wil dan Core 1.0 begint bij een expliciet nieuw besluit, niet bij het stilzwijgend heropenen van Fase 1 t/m 15.


## DEC-086: Verder kijken staat alleen op Home; de Films- en Series-landing tonen het niet

**Date:** 2026-09-02
**Status:** accepted

**Context:** `TvDiscoveryLandingProvider` zette een Continue Watching-rij vooraan op zowel de Films-
als de Series-landing, en 33.3 en 33.4 leggen dat allebei BINDEND vast ("CW eerst wanneer gevuld",
"zelfde systeem als 33.3 met CW bovenaan"). Op een echte Apple TV levert dat dezelfde rij op drie
pagina's op, en hij duwt op elke landing de rij weg waar die pagina voor bestaat.

Bij het weghalen bleek er een tweede, zwaardere reden onder te zitten die in de melding niet stond.
De rij was **niet kind-gesplitst**. Hij werd één keer geprojecteerd over de volledige
`DiscoverProvider.onDeck` en aan beide landingen voorgeplakt, terwijl de hubs ernaast wél in
`movieBackendHubs`/`seriesBackendHubs` werden gesorteerd. De Films-landing opende dus met
halfgekeken afleveringen en de Series-landing met films, precies wat de klassedoc van diezelfde
provider uitsluit ("split by [MediaKind] so a Films landing never shows a show and vice versa").
Dat is een zelfstandig defect, en het maakt "de rij hoort hier niet" een sterker argument dan
alleen herhaling.

**Decision:** Alle CW-plumbing is uit `TvDiscoveryLandingProvider` verwijderd: het
`continueWatchingTitle`-constructorargument, het veld, de `projectContinueWatching`-aanroep, de
`Future.wait`-positie, de `_withContinueWatching`-wrapper en de CW-tak van `hubById`. `movieRails`
is `_movieHubs` en `seriesRails` is `_seriesHubs`. `TvHomeProjectionProvider.continueWatching` is
de enige eigenaar van die rij, en dat was hij op Home al.

Dit overrulet 33.3 en 33.4; beide referenties hebben een afwijkingsnotitie gekregen.

De projectiecontracten die aan die rij hangen (hoofdstuk 11.8's exacte-aflevering-identiteit,
hoofdstuk 13.1's per-bron watch state, hoofdstuk 21.4's partial-gedrag) zijn niet vervallen maar
verhuisd: `test/providers/tv_discovery_landing_provider_test.dart` draait diezelfde groep nu tegen
`TvHomeProjectionProvider`. Ze staan nog in dat bestand omdat ze op de on-deck-fixtures daarvan
gebouwd zijn; wat ze beweren is ongewijzigd.

**Consequences:** De eerste rij van een landing is een aanbevelingsrij. Traversal is nagelopen en
niet aangenomen: rails zijn op `hubId` gesleuteld, niet op index, en
`test/screens/tv/tv_discovery_landing_screen_test.dart` bewijst dat ↑ vanaf de eerste rail nog
steeds op de paginakop uitkomt. Home is ongewijzigd. Registerrij B21 in
`docs/qa/tvos-unified-edge-cases.md`.

<a id="dec-087"></a>

## DEC-087: TV-discovery-dichtheid, `cardHeight` 220 en een kortere metaregel

**Date:** 2026-09-02
**Status:** accepted

**Context:** Op een echte Apple TV vulde één discovery-rij 64% van het scherm, stonden er in
ruststand vijf volle kaarten, en nam de gefocuste 16:9-kaart 42,3% van de bruikbare railbreedte met
drie volle buren ernaast. `TvDiscoveryLayout.cardHeight` (270) is de enige knop; al het andere is
daarvan afgeleid, want de gefocuste kaart is per constructie exact 2,67 posterbreedtes.

Doorgerekend op het canonieke canvas (1038×584, `scaleOf` klemt op 0,85, bruikbare railbreedte
964,9):

| cardHeight | poster | wide | ruststand | naast de gefocuste kaart |
|---|---|---|---|---|
| 270 | 153,0 | 408,0 | 5 vol + 89 px | 3 vol, gefocust 42,3% |
| 240 | 136,0 | 362,7 | 6 vol + 16 px | 3 vol, gefocust 37,6% |
| **220** | **124,7** | **332,4** | **6 vol + 84 px** | **4 vol, gefocust 34,5%** |
| 200 | 113,3 | 302,2 | 7 vol + 17 px | 4 vol, gefocust 31,3% |

**Decision:** `cardHeight` staat op **220**. Beide helften van de dichtheidseis moeten tegelijk
kloppen: zes volle kaarten in ruststand *met* een zichtbaar gedeeltelijke zevende, zodat de rij
leest als doorlopend in plaats van eindigend, en vier volle buren naast de gefocuste kaart, zodat de
expansie een klemtoonverschuiving is en geen overname van de rij. 240 haalt de eerste helft met 16
px peek (niet te onderscheiden van een clipping-fout) en houdt drie buren. 200 haalt de tweede
helft en zet er in ruststand zeven neer, wat de catalogusgrid-indruk is waar dit oppervlak tegen
bestaat.

Twee dingen horen bij dezelfde beslissing, omdat ze dezelfde verticale ruimte betreffen:

- **De metaregel wordt korter.** Het bronnenaantal gaat eruit (de kaart erboven draagt daar een
  `TvSourceCountBadge` voor, in dezelfde oogopslag) en een film krijgt zijn speelduur, het enige
  feit dat de regel niet had en dat een kijker vóór een avond wél weegt. Een aflevering krijgt die
  niet: zijn resterende tijd beantwoordt dezelfde vraag beter.
- **De onderrand krijgt de teruggewonnen ruimte.** `TvCatalogLayout.bottomSafeInset` is nieuw en
  staat op 81 referentiepixels, 7,5% van de referentiehoogte, tegen `topSafeInset`'s 56. Hoofdstuk
  8.1 noemt een *minimum* ("geen tekst of focusring binnen de buitenste 56 pixels"), en 56 is 5,2%
  van de hoogte, ongeveer precies de overscanband die een consumentenset opeet. Een pagina die op
  56 uitkomt zet zijn laatste leesbare regel en de focusring van de onderste rij dus *op* die band
  in plaats van erbuiten. Dit is een strengere marge, geen afwijking van 8.1, en hij is alleen
  betaalbaar omdat de rijen korter zijn.

Dit supersedet 33.2 (band 400 / gefocust 711 / buren 267), 33.3 (gefocust ≈40%, drie buren) en
33.4 (het metadataformaat inclusief bronnenaantal). Alle drie de referenties hebben een
afwijkingsnotitie gekregen.

**Consequences:** Eén rij zakt van 374,8 naar ≈332 logische pixels. `test/widgets/tv/tv_discovery_density_test.dart`
telt de kaarten op het canonieke canvas in beide toestanden in plaats van de constante te asserten.
Een test op `cardHeight == 220` zou groen blijven nadat iemand `itemGap` of `pageInset` veranderde
en de zevende kaart stilletjes kwijtraakte. `tvos.discovery.density` bewijst dezelfde compositie op
een echte build, voor zover het transportcontract dat kan: `insideViewport` heeft geen negatie, dus
"zes vol en een zevende ernaast" is wat een scenario kan zeggen en "de zevende is niet helemaal
zichtbaar" niet. Kijklijst en Aanvragen draaiden op een ander maatsysteem (`MediaGridGeometry` +
`GridSizeCalculator`, gestuurd door `SettingsService.libraryDensity`) en zijn op TV op de gedeelde
`TvCatalogGrid`-geometrie gezet; de zeven andere `MediaGridGeometry`-call-sites en alle niet-TV-paden
zijn ongemoeid. Registerrij B22.

## DEC-088: focus-entry en Back-eigendom van een geneste TV-route horen bij de shell, niet bij het scherm

**Date:** 2026-09-02
**Status:** accepted

**Context:** Op de echte Apple TV was Mijn Pleya onbedienbaar, en dat is met Pleya Verify in de
tvOS-simulator met echte HID-invoer gereproduceerd (`docs/tvos-my-pleya-audit-2026-09-02.md`, bewijs
in `.build/pleya-verify/tvos-my-pleya-sections-1788370856568`). SELECT op een tegel opende de route,
maar de focus landde op de content-`FocusScope` zelf, DOWN deed niets, en Menu verplaatste de ring
naar de tabstrip zonder de sectie te sluiten. Er was geen weg terug naar de hub.

Drie oorzaken stapelden. `tv_my_pleya_navigator.dart` maakte voor acht van de tien secties een
`GlobalKey` die aan geen widget werd gegeven, zodat de enige focus-entry van de shell
(`route.screenKey?.currentState is FocusableTab`) nooit matchte. Zes secties hebben sowieso geen
`FocusableTab`, en drie daarvan zijn `StatelessWidget`s, dus voor die drie kan een sleutel per
definitie geen `State` opleveren. En `focusActiveTabIfReady()` geeft `void` terug, dus de aanroeper
kon niet zien dat er niets gebeurde en consumeerde de gewapende focus-intentie met een aanroep die
niets deed.

De vastgelopen Menu is een vierde, aparte oorzaak. Flutter stuurt een toets eerst naar de gefocuste
node en loopt alleen omhoog zolang het antwoord `ignored` is. `TvBrowseRail` draait
`handleBackKeyAction` op zijn eigen `onBack`, en `LibrariesScreen` geeft daar `focusTabBar` aan mee:
een focusverplaatsing binnen het scherm. De rail antwoordt `handled`, de wandeling stopt, en de
`popNested`-stap komt nooit aan de beurt. Dat is precies wat `TvRootShell` in zijn eigen documentatie
verbiedt.

**Decision:** Focus-entry en Back-eigendom van een geneste TV-route liggen bij de shell.

`TvNestedSurface` omhult elke geneste route, ook die van de catalogus. Hij vraagt eerst het scherm
zelf, want een scherm dat zijn onthouden positie kent weet het beter dan een algemene regel, en valt
anders terug op de eerste focusbare afstammeling van de route. Daarmee werkt entry voor een
`StatelessWidget` net zo goed als voor een scherm met een volledig contract, en hangt hij niet langer
aan een sleutel die iemand vergat door te geven. `focusEntry()` geeft terug of er een echt doel om
focus gevraagd is, zodat een nog ladend scherm de gewapende intentie laat staan in plaats van hem op
te souperen. De herhaling is begrensd op vijf seconden, stopt zodra de focus binnen is, en wordt bij
`dispose` afgebroken: een herhaling die zijn widget overleeft is dezelfde soort fout als de
tijdelijke overrides waar `TemporaryOverride` voor bestaat.

`TvNestedBackOwner` markeert de subboom van een geneste route, en `handleBackKeyFocusMove` is de
variant van de backafhandeling voor een `onBack` die een focusverplaatsing is. Die trekt zich binnen
zo'n route terug. Een echte afwijzing (dialoog, sheet, overlay) blijft `handleBackKeyAction` gebruiken
en houdt dus voorrang, want dat is precies het geval waarin een afstammeling Back hóórt op te eten.
`TvBrowseRail` is de enige omgezette aanroepplek, omdat dat de enige is die aantoonbaar vastliep.

**Bewijs:** dezelfde route, dezelfde echte HID-invoer, na de wijziging. Logs en diagnose (geen
`FocusableTab`, sleutel hing nergens aan) opent op `ActionBar[0]`, RIGHT loopt naar `ActionBar[1]`,
en Menu zet `tvNestedRoute` terug op null met de tegel weer gefocust. Servers (een
`StatelessWidget`) doet hetzelfde. Bundels:
`.build/pleya-verify/tvos-my-pleya-section-logs-1788373241707` en
`tvos-my-pleya-section-servers-1788373614514`.

## DEC-089: verticale navigatie in het Mijn Pleya-raster volgt de rijen, niet een vaste stap

**Date:** 2026-09-02
**Status:** accepted

**Context:** In de simulator sprong DOWN vanaf Servers, de tweede tegel van een rij van drie, naar
Over, de derde tegel van de rij eronder. `_verticalNeighbour` stapte `TvMyPleyaLayout.tilesPerRow`
plaatsen door de platte sleutellijst. Dat is alleen "één rij omlaag" wanneer elke rij vol is, en de
platte lijst begint bovendien met de profielactie, die geen deel van het raster uitmaakt. Twee
fouten die optellen, en beide zichtbaar zodra een groep minder tegels heeft dan het raster breed is,
wat op elke fixture zonder Seerr en zonder downloads het geval is.

**Decision:** Een groep is een rij. De kolom is de index van de tegel binnen zijn eigen groep, en de
buur is dezelfde kolom in de aangrenzende groep, afgekapt op de breedte van die groep. Vanaf de
bovenste rij landt UP op de profielactie, die zelf verder omhoog naar de topnavigatie gaat; vanaf de
onderste rij blijft DOWN staan in plaats van naar de laatste tegel van de pagina te springen, wat
klemmen op `keys.last` vanuit elke kolom deed.

Drie regressietests in `test/screens/tv/tv_my_pleya_screen_test.dart` leggen dit vast, en ze zijn met
een negatieve controle nagelopen: alle drie worden rood zodra de oude implementatie wordt
teruggezet.

## DEC-091: Een TV-contentroute opent binnen de shell, via een registry en niet via een tweede Navigator

**Nummer.** DEC-090 is op `feat/netflix-mobile` al vergeven aan de iOS-northstar. Die branch is
niet samengevoegd, dus het nummer wordt hier overgeslagen in plaats van een tweede keer gebruikt.

**Context.** De mockups 09 tot en met 25 zijn op 3 september 2026 goedgekeurd
(`docs/tvos-redesign-09-25-approved.md`). PB-1 van het implementatiecontract zegt dat de
heringerichte TV-contentroutes de topnav houden: filmdetail, seriedetail, collectie, persoon en
de Instellingen-subpagina's. Die worden vandaag op de `ProfileSessionNavigator` gepusht en dekken
de shell volledig af.

**Wat DEC-069 hier al over zei.** Dat besluit weigerde een `Navigator` binnen de shell, met twee
argumenten. Het eerste is dat `Navigator.push` de dichtstbijzijnde navigator vindt, dus een
navigator in de contentbox zou elke `navigateToMediaItem` impliciet opvangen. Het tweede is dat
`Navigator.pop` dan stap 2 en stap 3 van de terugketen uit hoofdstuk 7.5 niet meer uit elkaar
houdt. Allebei gelden nog. De conclusie die DEC-069 eraan verbond, dat een detailpagina daarom
niet in de geneste stapel hoort, geldt niet meer: dat was een uitspraak over welke schermen erin
horen, niet over het mechanisme.

**Besluit.** Het mechanisme blijft de geneste routestapel die géén Navigator is. Wat verandert is
hoe een aanroeper erbij komt. `lib/navigation/tv/tv_content_route_registry.dart` is één
procesbrede registry waar `MainScreen` zijn push publiceert zolang de TV-shell staat. Een
aanroeper vraagt er expliciet om, en krijgt `null` wanneer er geen shell luistert. Dat null is de
kern van de vorm: elke aanroeper schrijft het shellpad en het gewone pad naast elkaar, en niemand
hoeft te weten wat een TV-shell is behalve dat hij er kan zijn.

**Waarom expliciet en niet impliciet.** Een tweede `Navigator` zou hetzelfde bereiken zonder dat
iemand het opschrijft, en precies daar zit het verschil. Bij een registry staat in de aanroeper
te lezen dat hij binnen de shell wil openen; bij een navigator gebeurt dat door de plaats in de
boom, en dan is de enige manier om te weten welk pad een push neemt, uitzoeken welke navigator
toevallig het dichtst bij staat.

**Gevolgen.** `TvNestedRoute` heeft een resultaat gekregen, zodat een aanroeper die eerst een
`Navigator.push` afwachtte dezelfde vorm houdt. `pushNested` geeft terug welke route bovenop komt
te liggen, want bij een genegeerde dubbele push is dat niet het object dat de aanroeper meegaf.
`clearNestedRoutes` sluit bij een profielwissel elk openstaand resultaat af.

**Uitzonderingen.** De speler in fullscreen, authenticatie, de profielselectiepoort, het native
tvOS-toetsenbord en echte modale presentatie houden de volledige-venster route.

**Bewijs.** `test/screens/tv/tv_content_route_test.dart`. De eerste test is de negatieve controle
en legt het oude gedrag vast: na een volledige-venster push is niets in de balk nog bereikbaar.

<a id="dec-092"></a>

## DEC-092: Mijn Pleya ▸ Bibliotheken wordt bronbeheer; bladeren per bibliotheek loopt via de unified catalogus

**Date:** 2026-09-04
**Status:** accepted
**Context:** §4.5 van `docs/tvos-unified-experience.md` houdt Bibliotheken als "de geavanceerde bronweergave": één library kiezen, Aanbevolen, Bladeren, Collecties, Afspeellijsten. Mockup 26 (`docs/assets/tvos-unified/mockups-2026-09-04/26-bibliotheken-*.png`) tekent precies dat in de nieuwe taal, en Michel wees het op 4 september af, letterlijk: "Ik vind de werking van deze pagina gewoon niet in lijn met wat we aan het bouwen zijn", met als toelichting "in kader van unified". De spec spreekt zichzelf hier tegen. §10.4 zet server en library al bij de globale filters van de unified catalogus, en de app heeft die knop als "Alle bronnen" op Alle films (`lib/widgets/tv/tv_catalog_header_bar.dart`). Bladeren per bibliotheek heeft dus al een unified thuis; §4.5 bouwt er een tweede, per bron, naast. Wat §1524 als "alleen in Bibliotheken" benoemt is beheer: scan, analyse, prullenbak, metadata-refresh op de hele library, mappen bladeren, verbergen en ordenen. De styling-audit van 2 september had Bibliotheken als klasse E gemarkeerd, het enige scherm waar het productcontract zelf in het geding is, en vroeg er apart akkoord voor. Dat akkoord is er nu niet gekomen; er kwam een andere richting voor terug.
**Decision:** Bibliotheken wordt bronbeheer en verliest het bladeren. (1) De pagina toont per server de bibliotheken als beheerregels met soort, aantal, zichtbaar of verborgen en volgorde; per regel de acties Openen in catalogus, Vernieuwen, Scannen, Verbergen, en waar de backend het draagt Mappen, Analyseren en Prullenbak. Openen in catalogus landt op de bestaande Alle films of Alle series met deze bibliotheek als bronfilter; dat is de enige bladerweergave. (2) De tabs Aanbevolen en Bladeren vervallen; aanbevelingen doen Home, Films en Series over alle bronnen heen. (3) Collecties en Afspeellijsten verlaten de pagina en worden eigen ingangen in de Mijn Pleya-hub, over alle bronnen, met mockup 24 als detail. Mockup 27 (`27-bronbeheer-a` tot en met `-e`) tekent dit in het systeem van 09 tot en met 26. Spec-wijzigingen die dit vraagt, pas door te voeren zodra dit besluit `accepted` is: §4.5 herschrijven naar bronbeheer; in de tabel van 18.2 de rij "Bibliotheken verbergen/ordenen" laten staan en "Bibliotheken" beschrijven als beheer; in §1524 collectionbeheer en playlistbeheer verplaatsen naar hun eigen ingangen. De twee acceptatie-eisen van Michel gaan mee: elke knop bereikbaar met de afstandsbediening, en geen afwijking van de andere schermen.
**Consequences:** `LibrariesScreen` op TV verliest de tabstructuur en de kiezer uit LIB1 tot en met LIB3; die drie bevindingen zijn gesloten op een contract dat verdwijnt, en dat is geen verspilling: de verzoening tussen selectie en lijst (LIB1) en de race bij snel wisselen (LIB2) gelden onverkort voor een beheerlijst die dezelfde bibliotheken laadt. iOS en macOS blijven buiten deze wijziging; hun bibliotheekinterface volgt DEC-090. Negatieve controle voor de bouwronde: een widgettest die de TV-route van Bibliotheken pompt en eist dat er geen tab Aanbevolen of Bladeren bestaat en dat elke bibliotheekregel een actie Openen in catalogus draagt, rood op de huidige code. Wat dit besluit niet doet: code raken. Dit is de correctieronde van 4 september; de bouw is een eigen ronde met eigen bewijs. LIB4 is vervangen door LIB7 in `docs/tvos-fysieke-correctieronde.md`. Geaccepteerd door Michel op 4 september 2026 op mockup 27, in zijn woorden: "Verder akkoord op de mockup alleen de filters nog bij alle films en series posities." Dat voorbehoud gaat over de positie van Bronnen, Filters en Sortering op de catalogus zelf, staat als CAT5 in de correctieronde en krijgt een eigen besluit; het raakt de werking van Bibliotheken niet.

<a id="dec-093"></a>

## DEC-093: De catalogusacties op TV zitten in een inklapbare rail links van het raster, en de gekozen filters staan als tags rechtsboven

**Date:** 2026-09-04
**Status:** accepted
**Context:** Hoofdstuk 10.2 van `docs/tvos-unified-experience.md` bindt de éénregelige kop met Bronnen, Filters en Sortering rechtsboven naast de paginakop, en de code volgt dat (`lib/widgets/tv/tv_catalog_header_bar.dart`). CAT3 zette die cluster op de canonieke rechterrand en CAT4 maakte hem bereikbaar; beide zijn dicht. Op een fysieke Apple TV met build 248 vond Michel de plek zelf verkeerd: klein, ver van het raster, en één UP te ver is de topnav. Zijn woorden bij het goedkeuren van mockup 27: "de filters moeten ook nog een betere positie krijgen zodat je deze makkelijker kan bereiken op tvos". Drie posities zijn getekend als mockup 28 (`docs/assets/tvos-unified/mockups-2026-09-04/28-catalogusfilters-*.png`): A de huidige, B de cluster links naast de kop met Play/Pause als snelkoppeling, C een verticale rail links van het raster. Hij koos C, met twee eisen: niet permanent in beeld, en de gekozen filters subtiel zichtbaar in het raster. Op de eerste uitwerking vroeg hij de tags naar rechtsboven, omdat die plek vrijkomt zodra er niets bedienbaars meer hoeft te staan.
**Decision:** De drie catalogusacties verhuizen naar een rail links van het raster die dicht is zolang de focus in het raster zit (D1) en opent op LEFT vanaf kolom 0 (D2). Dicht: zes kolommen, een stille streep aan de linkerrand als affordance, en de actieve keuzes als niet-bedienbare tags rechtsboven op de plek van de oude cluster, met de sortering gestippeld zodat hij niet als filter leest. Open: één paneel in de tegeltaal, per regel icoon, label en huidige waarde (Bronnen, Filters, Sortering), daaronder de keuzes als tags en Wissen; het raster schuift naar vijf kolommen. RIGHT of Menu sluit de rail en de focus keert terug op de kaart waar hij vandaan kwam. Het filterpaneel van 10.6 blijft bestaan en opent vanuit de rij Filters; de Play/Pause-snelkoppeling uit 10.6 blijft toegestaan en is geen vervanging. Dit geldt voor Alle films, Alle series, Kijklijst (mockup 14) en elke catalogus die de kop van 10.2 gebruikt, dus ook state D van mockup 27.
**Consequences:** 10.2 en 10.6 zijn aangepast en northstar 05, 06 en mockup 14 lopen achter op het besluit; ze worden bij de eerstvolgende herschietronde bijgetrokken en tot die tijd is 28 D1/D2 bindend voor de positie. De code verandert nog niet: dit is de correctieronde van 4 september en de bouw is een eigen ronde. Negatieve controle voor die ronde: een widgettest die Alle films pompt met de focus op kolom 0 en eist dat LEFT de rail opent met de focus op Bronnen, dat RIGHT hem sluit met de focus terug op dezelfde kaart, en dat de kop geen focusbare actie meer draagt; rood op de huidige code. De reachability-test van CAT4 (`test/screens/tv/tv_catalog_header_reachability_test.dart`) verliest zijn onderwerp en wordt herschreven op de rail, niet verwijderd. Wat open blijft: de exacte breedte van de rail tegen de 8.1-veiligheidsband, en of vijf kolommen op de 1280x918-ondergrens van CAT1 nog passen; beide zijn maten voor de bouwronde. Vastgelegd als CAT5 in `docs/tvos-fysieke-correctieronde.md`. **Gebouwd op 5 september 2026**, en beide maten zijn daar beantwoord: de rail is 330 referentiepixels breed en begint op de 8.1-grens van 56, zodat geen tekst en geen focusring in de buitenste band komt, en het kolomaantal is breedte-onafhankelijk omdat elke term in de som dezelfde fractie van de viewport is (6,04 dicht en 4,84 open, dus zes en vijf op elk canvas). De streep van de dichte stand ligt bewust wél in de band; dat is een haarlijn zonder betekenis die verloren gaat.

<a id="dec-094"></a>

## DEC-094: De hero vraagt artwork in de bronratio aan, en de uitsnede heeft één eigenaar

**Date:** 2026-09-04
**Status:** accepted
**Context:** HERO1 in `docs/tvos-fysieke-correctieronde.md`: op de Apple TV met build 248 zag Michel "halve afbeeldingen" in de hero op Home. `TvHeroArtwork` vroeg de backdrop aan in de pixels én de ratio van de kaart, 2,465:1, en tekende hem met `BoxFit.cover` en `Alignment.topCenter`. Plex' `/photo/:/transcode` vult met `minSize=1` de gevraagde box en snijdt het overschot gecentreerd weg, dus het beeld kwam al op 2,465:1 binnen en de uitlijning in Flutter deed niets. Jellyfin past met `maxWidth`/`maxHeight` in en snijdt niet, dus daar sneed Flutter wél, onderaan. Twee backends, twee uitsneden, geen van beide de bedoelde. De widget beriep zich op DEC-057, terwijl dat besluit precies het omgekeerde zegt: vraag de ratio van de bron, zodat de servercrop een no-op is; het liet alleen de brede box ongemoeid. Michel vroeg op 4 september of dit op te lossen was, en merkte terecht op dat het niet alleen om Plex gaat.
**Decision:** De aanvraag volgt de ratio van de bron, op elke backend. `OptimizedMediaImage` krijgt een optionele `requestSize`: de box die de server gevraagd wordt en waarop de decode-bucket wordt bepaald, los van `width`/`height` waarin het beeld getekend wordt; null betekent wat het altijd was, dus tegels en posters veranderen niet. `tvHeroRequestBox(card, sourceAspectRatio)` is een pure functie in `tv_hero_artwork.dart` die de box in de bronratio geeft die de kaart precies dekt: breedtegebonden voor een bron die hoger is dan de kaart, hoogtegebonden voor een bredere. `tvHeroArtFor` levert daarvoor de bronratio mee (16:9 voor widescreen, 1 voor vierkant). Daarmee snijdt geen enkele server meer, en heeft de uitsnede één eigenaar: `BoxFit.cover` plus `TvHomeLayout.heroArtAlignment`, een benoemd token op `Alignment(0, -0.3)`. Dat anker houdt de bovenste 35 procent heel en neemt de rest van beide kanten; het is dezelfde keuze die de mockupfamilie tekent als `object-position: 50% 35%`, en hij vervangt de losse `topCenter` die op Plex dood was.
**Consequences:** Een 16:9-backdrop in de 2,465:1-kaart verliest nog steeds 28 procent van zijn hoogte; dat is een eigenschap van de kaartratio uit de northstar en geen bug. Wat verandert is wélke 28 procent, en dat dit nu op Plex, Jellyfin en Pleya Server hetzelfde is. Of `-0,3` het juiste anker is, is alleen op hardware te zien: het is een token, dus een ander getal is één regel. Vierkante art zonder backdrop komt op de brede kaart nooit in de scherpe tak (`billboardArt` geeft dan `fallback`), dus de vierkante tak van `tvHeroRequestBox` is op de hero onbereikbaar en alleen als algemene afbeelding correct; de posterfill-tak vraagt zijn eiland nog in 2:3 aan, wat voor een echte poster klopt en voor een vierkante bron een kleine servercrop laat staan. Dat is buiten HERO1 en staat hier genoteerd, niet gerepareerd. Negatieve controle: `test/widgets/tv_hero_artwork_request_test.dart` vroeg op de oude code 3840 bij 1500 aan, ratio 2,56, en eist 16:9 binnen de bucket-tolerantie; rood vóór, groen na. Gerichte suite van 78 tests groen, `flutter analyze` schoon op de vier geraakte bestanden. Hardwarebewijs staat open in HERO1 en wordt met build 249 gehaald.

<a id="dec-095"></a>

## DEC-095: De Home-hero is full-bleed, de eerste rail piept eronder, en de railstapel wordt dichter

**Date:** 2026-09-04
**Status:** accepted
**Context:** HOME1 in `docs/tvos-fysieke-correctieronde.md`. Hoofdstuk 9.2 en 33.1 binden de hero als afgeronde kaart ín de pagina, 1770 bij 718 op inset 75, "nooit full bleed". Die kaart is 2,465:1 en toont 72 procent van een 16:9-backdrop; HERO1 (DEC-094) bepaalde wélke 72 procent, maar Michel wilde op 4 september het hele item in beeld: "volgens mij is in de hero namelijk nog niet hele item goed in beeld". Mockup 29 tekende vier richtingen (A northstar op maat, B kaart 2,0:1, C backdrop heel binnen de kaart, D full-bleed) en hij koos D. De eerste uitwerking van mockup 30 zette de railband op 654 achter de schermvullende backdrop en sneed het gezicht van het onderwerp af bij de mond; Michel: "dan moet wel het item goed in beeld zijn en niet half worden afgesneden door de volgende carroussel die erover heen staat. Dat neemt het effect van de hero weg." Vier landing-opties zijn getekend (`30-home-a1` tot en met `a4`): de rail piept, het beeld past rechts met geblurde vulling, alleen het label, en een mini-rail. Hij koos A1 en gaf akkoord op B tot en met E. Tegelijk is de rest van de pagina in de simulator gemeten: elk gefocust raillabel staat op ongeveer 372 referentiepixels met zwart erboven, het bijschrift reserveert twee regels synopsis, en samen met het volgende label past er precies één rail per scherm. Nieuw-markeringen zijn tekstpillen waar hoofdstuk 34 en 33.6 een amberpunt vragen (audit, divergentie 5), het raillabel "Recently Added Shows" staat in het Engels omdat `nl.i18n.json` de sleutel `discover.latestShows` mist (I18N5), en de topnav dimt niet mee onder een overlay (audit, divergentie 13).
**Decision:** (1) **De hero is full-bleed.** De backdrop staat op 16:9 schermvullend achter de topnav en de herotekst; op een 16:9-bron is er geen uitsnede meer, en voor een bron in een andere ratio blijft `TvHomeLayout.heroArtAlignment` uit DEC-094 de enige eigenaar van de uitsnede. De billboardkaart met ring, radius en schaduw uit 9.2 en 33.1 vervalt. Twee scrims: horizontaal van links voor de tekstkolom, verticaal boven voor de nav en onder naar de paginagrond, zodat de posters van de eerste rail op de grond staan en niet op het beeld. (2) **De landing is A1, de rail piept.** Op de 1080-referentie staat de tekstkolom op 579 tot 840 (titel 56, meta, synopsis van twee regels, CTA's van 60), het label van de eerste rail op 880 en de posters piepen 147 van 346 boven de onderrand. Het onderwerp van de backdrop staat daarmee heel in beeld; de eerste rail staat dat niet meer, en dat is de prijs die 9.2 hier betaalt. De rustfocus van 7.1 blijft de primaire CTA. (3) **Eén anker voor elke rij: het label van de gefocuste rail staat onder de navbalk.** Op DOWN uit de CTA's scrolt de feed daarheen, de herotekst dooft en de backdrop treedt terug; er blijft geen band voor de hero open. Northstar 02 zet het label van de eerste rail op 372, en die 242 referentiepixels onder de balk waren daar de zichtbare onderrand van de billboardkaart. Full-bleed heeft die kaart verwijderd, dus onder de nieuwe compositie hielden ze ruimte vrij voor iets dat er niet meer is: een railsectie is 524 hoog, dus bijna de helft van een rij ging op aan een backdrop waar de dim de contrasten al uit had gehaald, en op een donker beeld las dat als een lege band. Michel heeft dat op 4 september op de simulator gezien en gekozen om het anker helemaal weg te halen. De hero blijft bereikbaar: UP brengt hem terug in beeld (P1), en tijdens de scroll ernaartoe is hij zichtbaar; hij verandert daar niet (7.3, de rijfocus kiest de hero niet, en 9.6 pauzeert de rotatie zolang een rij focus heeft). (4) **Dieper op de pagina ankert het gefocuste label onder de nav.** Zodra de hero uit beeld is staat het label van de gefocuste rail op 132 in plaats van op 372, zodat de volgende rail er heel onder staat. (5) **Het bijschrift wordt korter.** Achttien referentiepixels boven de titel, titel 27, meta 20 met puntspatiëring, synopsis op één regel met ellipsis, 26 naar het volgende label. Dit amendeert DEC-087's "titel, meta en synopsis eronder" van twee regels naar één; de band 346, de 615-kaart en de 231-buren blijven. (6) **Styling en labels.** Nieuw is een amberpunt van 12 rechtsboven op de kaart, geen tekstpil; het vinkje is de witte schijf met donkere tick uit 33.5; `discover.latestShows` krijgt zijn Nederlandse vertaling "Recent toegevoegde series"; de topnav dimt naar 0,35 zodra een overlay open is. De profielchip toont de initiaal van het actieve profiel wanneer er geen beeld is, niet het merk. (7) **De poster-only fallback van 9.4 blijft** en werkt onder full-bleed als dezelfde poster sterk geblurd en donker als schermvulling met de scherpe poster als eiland rechts (`30-home-d`). Mockup 30 A1, B, C, D en E zijn bindend voor de compositie; `01-home.jpg` en `02-home-rail-focus.jpg` blijven bindend voor wat ze daarnaast vastleggen en krijgen een afwijkingsnotitie.
**Consequences:** Hoofdstuk 9.1, 9.2, 7.1 en 33.1/33.2 zijn aangepast; 9.3 en 9.6 staan er ongewijzigd naast en zijn nagelopen. De ambient tint van 9.3 blijft in fase 9 (`docs/tvos-unified-fase8-ambient-background-deviation.md`, goedgekeurd 1 september): mockup 30 B en C tekenen hem als eindstaat, de HOME1-bouwronde laat de paginagrond vlak en haalt hem niet naar voren. De code verandert nog niet; de bouw is een eigen ronde. Wat die ronde raakt: `TvContentFeed` legt de carousel niet meer in een `Padding` met `SizedBox` op `heroHeight`, maar schermvullend achter de kolom met de rijen als overlay en een scroll die op DOWN naar het anker gaat; `TvHeroBillboardCard` verliest ring, radius en schaduw en krijgt de twee scrims; `TvDiscoveryLayout.metaSynopsisMaxLines` gaat naar 1 en `railMetaGap` en de labelmarges volgen de maten hierboven; `NewContentBadge` krijgt op de TV-kaart de puntvorm; `nl.i18n.json` krijgt `latestShows`; `TvTopNavigation` krijgt de dim; de initiaal zonder profielbeeld tekent `ProfileAvatar` al, het merk verschijnt alleen zonder profiel. De bijschriftfonts volgen mockup 30 mee (titel 27, meta 20, synopsis 19 referentiepixels, raillabel 27 in plaats van 31,5: audit divergentie 6), en dat raakt ook de Films- en Serieslanding en Zoeken, die dezelfde rail tekenen. Voor de nav bovenop de content wisselt de shell zijn `Column` voor een `CustomMultiChildLayout` die de balk eerst uitmeet en als laatste tekent, en publiceert de gemeten bandhoogte via `TvShellSurface` zodat de feed de backdrop er precies achter kan trekken. Negatieve controle voor de bouwronde: een widgettest die `TvContentFeed` op het canonieke canvas pompt en eist dat de hero de volle contentbreedte en -hoogte inneemt zonder pagina-inset, dat het label van de eerste rail in de landing zichtbaar is met de band gedeeltelijk onder de viewport, en dat na DOWN het label op het anker staat; rood op de huidige code. Wat dit besluit niet doet: de featured selectie (9.5), het carouselcontract (9.6) en de late-data-regels (9.7) veranderen niet. Geaccepteerd door Michel op 4 september 2026: "Ik denk a 1 de rail piept en btme akkoord".

<a id="dec-096"></a>

## DEC-096: Taalvoorkeuren in vier lagen, met het Pleya-profiel als eigenaar

**Date:** 2026-09-04
**Status:** accepted
**Context:** LANG1 in `docs/tvos-fysieke-correctieronde.md`, sectie G van de personalisatie-opdracht van 4 september. Het per-serie taalgeheugen van 17 augustus (`TrackPreferenceStore`, de sticky-prioriteit in `TrackSelectionService`, de Plex-spiegeling) dekt de gevraagde journey grotendeels, maar de code legt drie dingen niet vast. De speler geeft bij de overgang naar de volgende aflevering de spelende track door als navigatiekeuze, en die staat boven de sticky keuze, dus een tijdelijke terugval wordt binnen de sessie permanent. De sleutel is een ratingKey op één server, terwijl hoofdstuk 14.8 de bronvoorkeur al op de canonieke identiteit sleutelt. En er is geen beheer: geen overzicht, geen terugzetten. Het voorstel van 4 september zette het serverprofiel als globale eigenaar; Michel heeft dat in de beslissingsronde van dezelfde dag afgewezen, omdat de eis luidt dat de voorkeur voor álle content geldt, ook over servers en backends heen. Dit besluit is de gecorrigeerde versie.
**Decision:** (1) **Vier lagen, in deze volgorde.** Een uitdrukkelijke keuze van de kijker tijdens de lopende playback; de serievoorkeur; de globale voorkeur op het Pleya-profiel; de terugval op bron en bestand. (2) **"Uitdrukkelijke keuze" is uitsluitend een echte handeling van de kijker.** Het is niet de spelende track, niet een automatisch gekozen terugval, niet een track die uit de vorige aflevering is doorgegeven, en niet een bron-default die toevallig aanstond. Iedere nieuwe aflevering resolveert de intentie opnieuw uit de lagen hierboven. (3) **Het terugvalcontract.** Audio: is de gewenste taal of de originele taal aanwezig, dan die; anders tijdelijk de bron- of standaardtrack. Ondertitels: is de gewenste taal aanwezig, dan die; anders de ingestelde terugvaltaal als die beschikbaar is; anders uit. Nooit "de eerste beschikbare ondertiteltrack". De terugvaltaal is een echte profielvoorkeur (`subtitleFallbackLanguage` op het Pleya-profiel, in de UI "Terugvaltaal ondertitels"), geen hardgecodeerd Engels; hij wordt bij eerste gebruik geseed uit de gerangschikte lijst van het serverprofiel waar die bestaat, en is daarna zelfstandig te wijzigen. Een terugval is tijdelijk: hij wijzigt de serievoorkeur niet, hij wijzigt de globale voorkeur niet, en hij reist niet mee naar de volgende aflevering. (4) **Geen driekeuzevraag.** Staat "Onthoud keuzes per serie" aan en wisselt de kijker bewust van audio of ondertitel, dan wordt dat direct toegepast, wordt de serievoorkeur bijgewerkt en bevestigt een korte toast dat. Staat de schakelaar uit, dan geldt de wissel alleen voor die playbacksessie en ontstaat er geen serie-override. De globale voorkeur verandert nooit automatisch vanuit de speler; die wijzig je uitsluitend in Mijn Pleya ▸ Instellingen ▸ Taal en ondertitels. (5) **Het Pleya-profiel is de eigenaar van de globale voorkeur.** `PleyaProfilePlaybackLanguagePreferences` draagt minimaal de audiovoorkeur, de ondertitelvoorkeur, het ondertitelbeleid, de terugvaltaal en `rememberPerSeries`. Serverprofielen zijn een spiegel, nooit de autoriteit. (6) **Spiegelen naar Plex blijft, capability-gated.** Het Pleya-profiel is canoniek, Plex is een optionele spiegeling waar de backend hem ondersteunt, en een andere backend krijgt zijn eigen capability als hij die later krijgt. Een mislukte schrijfactie naar Plex maakt de Pleya-voorkeur niet ongeldig en rolt niets terug. (7) **De serievoorkeur hoort bij de logische serie waar de identiteit betrouwbaar is.** Dezelfde logische serie op NAS, Zolder of een andere server deelt dan één voorkeur. Een onterechte samenvoeging is erger dan een gemiste: is er geen betrouwbare cross-source identiteit, dan valt de sleutel terug op de concrete server-en-serie-sleutel, en er komt geen samenvoeging op alleen titel en jaar bij die vandaag niet bestaat. De bestaande serversleutel blijft het migratie- en terugvalpad. (8) **Nooit track-id's bewaren.** Opgeslagen wordt de intentie: taal, de intentie "originele taal", en het ondertitelbeleid. Niet een trackindex, een track-id of een stream-id van één aflevering. Elke concrete playback resolveert opnieuw tegen de beschikbare tracks. (9) **Eén beheerplek.** Mijn Pleya ▸ Instellingen ▸ Taal en ondertitels toont de globale voorkeur met eigenaar, de serievoorkeuren met herkomst, en per serie de actie "Gebruik globale voorkeur", die de hele serie-override wist waarna het Pleya-profiel direct weer geldt. De taalschakelaars die nu onder Afspelen staan verhuizen hierheen; er blijven geen twee onafhankelijke eigenaren bestaan. Heeft het spelerinfopaneel later een beheeringang nodig, dan linkt het naar deze pagina in plaats van dezelfde instelling opnieuw lokaal te bouwen. (10) **De toast is een presentatiecontract.** Hij pakt geen focus, blokkeert geen afstandsbedieningsinvoer, verdwijnt vanzelf en staat in de bestaande spelerzone: `PlayerToastIndicator` in de `Positioned.fill` met `IgnorePointer` uit `video_controls.dart`, boven uitgelijnd. Ondertitels staan onderaan onder `SettingsService.subtitlePosition`, dus die zone raakt ze per constructie niet. Geen zelf gekozen Y-positie. Mockup 31 A tot en met D is bindend voor de compositie.
**Consequences:** `TrackSelectionService` krijgt een intentie in plaats van een doorgegeven track als prioriteit 1, en `episode_navigation.dart` geeft die intentie door in plaats van `currentAudioTrack` en `currentSubtitleTrack`. `TrackPreferenceStore` krijgt een logische sleutel met de serversleutel als terugval en een migratie bij de eerstvolgende schrijfactie; `TrackLanguageChoice` krijgt een manier om een veld te wissen zodat een regel weer leeg kan worden. Er komt een profielvoorkeurenmodel op het Pleya-profiel met een seed uit het serverprofiel, en de Plex-schrijfactie wordt een capability-gated spiegeling die bij mislukking alleen logt. `PlayerToastIndicator` krijgt een tweede regel en een langere standaardduur en blijft in zijn bestaande zone. De pagina is een nieuwe Instellingen-subpagina in de bestaande geneste route, en `playback_settings_screen.dart` verliest de twee taalschakelaars. De negatieve controles staan als CONTROL A tot en met I onder LANG1 en draaien rood voordat er een regel productiecode verandert. Wat dit besluit niet doet: het raakt de bronvoorkeur van hoofdstuk 14.8 niet, het verandert de identiteitsregels van hoofdstuk 11 niet, en het introduceert geen nieuwe samenvoegingsregel om taalvoorkeuren te kunnen delen. Goedgekeurd door Michel op 4 september 2026 in de beslissingsronde LANG1 / mockup 31, met de tien correcties hierboven als bindend.

**Aanvulling 27 december 2026:** lid 7 is voor series met hetzelfde TMDB- of TVDB-nummer uitgewerkt in [DEC-239 (seriekeuze gedeeld)](#dec-xxx-seriekeuze-gedeeld).

## DEC-097: "Recent uitgebracht" is een venster van 90 dagen op de releasedatum, en zonder datum hoort een titel er niet in

**Date:** 2026-09-05
**Status:** accepted
**Context:** HERO3 in `docs/tvos-fysieke-correctieronde.md`. Op de Apple TV (build 251) toonde de Home-hero films die niet recent uitgebracht waren. DEC-067 punt 2 en hoofdstuk 9.5 zeggen "uitsluitend recent uitgebrachte films", maar definiëren "recent" niet, en `getLatestMoviesFromAllServers` implementeerde alleen "op releasedatum geordend": de 100 laatst toegevoegde items, films eruit, sorteren, top 12. Niets weigerde een film uit 1998, en een film zonder releasedatum reed mee op `addedAt`. Voor een Pleya Server, een Pleya Share en een lokale map, die geen releasedatum over de lijn dragen, was de hero daardoor letterlijk "recent toegevoegd" onder de naam "recent uitgebracht".
**Decision:** (1) Een film hoort in de pool van "Recent uitgebracht", en dus in de hero en in de rij van die naam, als zijn releasedatum ten hoogste 90 dagen vóór nu ligt. De grens is inclusief. (2) Een film zonder releasedatum hoort er niet in, hoe recent hij ook is toegevoegd: "recent uitgebracht" is een uitspraak over de datum, en zonder datum is die uitspraak niet te doen. (3) Is de pool daardoor leeg, dan geldt het bestaande fallbackgedrag van DEC-067 (Verder kijken, dan hubs) en wordt er niet aangevuld uit oudere films. (4) Het venster heeft één eigenaar, `DataAggregationService.heroReleaseWindow`; `FeaturedSelector` herhaalt het niet.
**Consequences:** Pleya Server, Pleya Share en de lokale map leveren vandaag geen film aan de hero, omdat het `/v1`-contract en de andere twee geen releasedatum dragen. Dat is een protocolgat, gemeld naast het identiteitsgat van LANG1, voor de fase die het contract mag wijzigen; het wordt niet stil opgelost met `year` of `addedAt`. De Verify-fixture is een Pleya-fake-server, dus de hero-scenario's op de simulator zien de fallback in plaats van een film; wat ze bewijzen verschuift daarmee van "de hero rouleert" naar "de fallback staat". Doorgevoerd op 6 september 2026: `discover.hero.layout` en zijn macOS-variant zijn `discover.layout` en `discover.layout.macos` geworden en eisen `hero_visible == false` op `discover.continue_watching` (VER-CI in `docs/tvos-fysieke-correctieronde.md`). `test/services/data_aggregation_bridge_test.dart` legde het oude gedrag vast en is bijgewerkt; de HERO3-controles eisen de grens. Besluit van Michel, 5 september 2026, uit twee keuzes: 90 dagen boven 180 of 365, en "buiten de hero" boven "toegevoegd-binnen-venster als plaatsvervanger".

## DEC-098: Pleya Verify krijgt een `walk`-stap met een orakel dat alleen meldt wat de traversal niet had kunnen kiezen

**Date:** 2026-09-05
**Status:** accepted
**Context:** WALK in `docs/tvos-fysieke-correctieronde.md`. Elk scenario benoemde met de hand waar een druk hoort te landen (`press` gevolgd door `wait_until focused:`), dus focussprongen werden geval voor geval gevonden nadat iemand ze op het toestel tegenkwam. `discovered`-knopen in `/v1/ui_tree` hadden geen identiteit: `label` is `FocusableWrapper` voor het grootste deel van de app, `focused` is waar voor de hele voorouderketen, en een rect beweegt onder de druk die beoordeeld wordt.
**Decision:** (1) `walk` is een stap, geen assert-predicaat: een sprong is twee frames met een druk ertussen. (2) `AutomationRegistry` geeft elke `FocusNode` een procesnummer uit een `Expando` en draagt dat als `node` op declared, discovered en `/v1/focus`; additief, de runner valt terug op rects. (3) Het orakel (`focus_walk.dart`, puur) is geen kopie van `DirectionalFocusTraversalPolicy`; het houdt de geschiktheidstest en de band van de bron over, zodat het niets meldt wat het beleid nooit had kunnen kiezen. (4) Intentie gaat via het scenario: `expect` benoemt een landing, `allow` een kandidaat die gepasseerd mag worden; marges worden niet verruimd.
**Consequences:** 41 vectoren in `pleya_verify/focus_walk/cases.json`, twaalf engine-tests, acht validator-tests, runner-suite 320 groen (`c4ffcd16`). De stap vangt de dubbele druk uit de aanraaklaag niet: idb stuurt één druk zonder aanraakstroom, dus een groene walk over de navbalk bewijst NAV1 niet. Nog open: `nav.profile-id` op de profielchip, de vier scenario's op de simulator, de twee sabotagecontroles en de docs.

## DEC-099: De tvOS Menu-passthrough wordt pas aangezet als de remote los is, en de engine-fork wordt gelezen vóór er gebouwd wordt

**Date:** 2026-09-05
**Status:** accepted
**Context:** NAV1 in `docs/tvos-fysieke-correctieronde.md`. Acht toestelbuilds en vier logs zochten de dubbele pijlstap in de UIPress-fasen. De gepinde engine (`github.com/edde746/flutter-tvos`) is een patchreeks, geen bron, en was nooit gelezen. Gereconstrueerd staat er dat `setMenuPressPassthroughEnabled:YES` elke vastgehouden toets loslaat (`releaseAllSynthesizedPresses`) en dat `.ended` een losgelaten toets opnieuw tikt (`tapIfMissingKeyDown:YES`). De app zet die vlag precies op de druk die op de Home-tab landt.
**Decision:** (1) `TvosSystemNavigationService` stuurt een enable pas als `HardwareKeyboard.physicalKeysPressed` leeg is, op de eerstvolgende key-up; een disable gaat direct. De fix zit bij de afzender van het kanaalbericht, niet in `AppDelegate` en niet in een Dart-heuristiek. (2) `scripts/tvos_engine_source.sh` reconstrueert de engine-bestanden uit de patchreeks; `docs/tvos-remote-press-pipeline.md` legt het pad per station vast met een symptoomtabel en een meetprotocol. Een remote-melding begint daar, niet bij een build. (3) Een meetlog voor remote-input bevat naast fase en toets ook de kanaalberichten die de app in datzelfde venster verstuurt.
**Consequences:** Één pijldruk is weer één stap zodra build 259 dat op het toestel bevestigt. Menu kan een key-up later dan voorheen bij het systeem komen; dat is onmerkbaar, want Menu wordt niet ingedrukt terwijl een pijl vastzit. Een fout in het engine-contract zelf blijft een patch in de reeks plus een eigen engine-build en een bump van `tvos/engine.version`; dat pad is beschreven en bewust niet als eerste gok genomen. Pleya Verify kan de engine-helft niet raken (een idb-druk bereikt de swizzle-hook niet, gemeten); het app-contract wordt bewaakt door `tvos.nav.held-press-lands-once` op de state-node `tvos.menu_passthrough`, met een negatieve controle waarin de deferral uitstaat.

<a id="dec-100"></a>

## DEC-100: Eigen rijen op Home komen uit een bewaard filter, en Home laat zich vanuit Home zelf herschikken

**Date:** 2026-09-05
**Status:** accepted
**Context:** ROW1 in `docs/tvos-fysieke-correctieronde.md`. Michel op 5 september: "het idee is dat je zelf rails aan kan maken door middel van een filter toe te passen en dan de inhoud van de filtering in de rails weer te geven", "op de homescreen zelf" en "op een mooie manier"; de hero en Verder kijken "blijven wel statisch". Vandaag komt elke rij op Home uit een hub van de backend (`homeRowId` is `serverId:identifier`), `HomeLayoutProvider` bewaart per profiel alleen wat verborgen is en in welke volgorde, en `HomeLayoutScreen` doet dat onder Instellingen. Michel stuurde dezelfde dag een functieschets met zes schermen en twee eisen: "alle knoppen in tvos goed bereikbaar" en "puur de functie", niet de styling. Mockup 32 tekent die functie in de tokens van de set (`docs/assets/tvos-unified/mockups-2026-09-04/32-eigen-rails-*.png`). De eerste versie zette de ingang in de CTA-rij van de hero en de filterkeuzes als tags naast het raillabel; Michel schrapte beide, de ingang omdat hij de slidewissel van 7.3 kost en niet goed te bereiken is, de tags omdat "actieve filters niet weergeven hoeven te worden boven de rails".
**Decision:** (1) **Een eigen rij is een bewaard filter met een naam.** Soort (films of series), een `UnifiedCatalogFilterSelection`, een `UnifiedCatalogSort` en een optionele naam; is de naam leeg, dan volgt hij het filter en verandert mee. De inhoud is wat de catalogus van hoofdstuk 10 op dat filter teruggeeft, in die sortering. De rij is per profiel en staat naast de bestaande hide- en orderlijst van `HomeLayoutProvider`, met een eigen rij-id dat niet met `serverId:identifier` kan botsen. (2) **In rust is een eigen rij van een hubrij niet te onderscheiden.** Alleen zijn naam als label, geen tags, geen filtersamenvatting; de laatste kaart is een tegel "Alle N, in Alle films" die de catalogus met ditzelfde filter opent, de tegelvorm die DEC-064 toestaat. (3) **De ingang raakt de hero niet.** "Home aanpassen" staat als voetregel over de volle breedte onder de laatste rij, één DOWN vanaf die rij zonder horizontaal mikken (A1a), én als laatste regel in het contextmenu van elke kaart op Home, achter een scheidingslijn (A1b). 7.3 verandert niet. (4) **Het bewerken is één paneel over de gedimde Home** (B). Uitgelicht en Verder kijken staan bovenaan met een slot en het woord "vast" en zijn niet focusbaar; een hubrij krijgt omhoog, omlaag en Verbergen, een eigen rij omhoog, omlaag, Bewerken en Verwijderen, een verborgen rij staat gedimd met Tonen, onderaan een gestippelde regel "Nieuwe rij". Elke regel is een horizontale focusgroep, UP en DOWN houden de kolom vast, vaste regels worden overgeslagen, een uitgeschakelde pijl blijft focusbaar zodat de kolom niet springt. Verplaatsen gaat per stap met de pijlknoppen, niet met optillen. Klaar rechtsboven is UP vanaf de eerste regel; Menu doet hetzelfde. Wijzigingen gelden direct, er is geen aparte opslagstap. (5) **Een nieuwe rij in drie stappen** (C1 tot en met C3): naam en soort, filters met Sortering als vijfde regel, en een voorbeeld met teller en de eerste posters. De rij landt direct onder Verder kijken en het paneel sluit op Home met de focus op de eerste kaart van de nieuwe rij. (6) **Lege en korte uitkomsten.** Levert het filter niets op, dan is Rij toevoegen uitgeschakeld, kleurt de teller amber en staat de focus op Filters aanpassen (C4). Onder de zes titels blijft toevoegen mogelijk; zo'n rij krijgt op Home "korte rij" naast het label. Een bewaarde rij die later leeg raakt verdwijnt in rust van Home en blijft in het paneel staan met "leeg" als subregel. (7) **De teller volgt 10.7:** exact zodra alle bronnen uitgeput zijn, anders "N geladen".
**Consequences:** 9.1, 17.5 en 23 zijn aangepast. `HomeLayoutScreen` onder Instellingen blijft bestaan voor pointerplatforms en krijgt de eigen rijen erbij; op TV wordt het paneel van (4) de enige ingang. De code verandert nog niet; de bouw is een eigen ronde. Wat die ronde raakt: een model voor het bewaarde filter met opslag per profiel naast `getHomeRowOrder`; `TvContentFeed._rows` dat eigen rijen tussen de hubrijen plaatst op de bewaarde volgorde; een catalogusvraag die de eerste kaarten en een teller levert zonder de volledige paging van hoofdstuk 12; de tegel "Alle N" die `TvUnifiedCatalogScreen` opent met het filter al gezet; het paneel, de driestapsflow en de contextmenuregel; en `HomeLayoutProvider.apply` dat een rij-id van een eigen rij kent. Negatieve controle: een widgettest op `TvContentFeed` die een eigen rij uit een bewaard filter tussen de hubrijen eist, met de hero en Verder kijken op hun vaste plek, rood op de huidige code. Wat dit besluit niet doet: het verandert de filtervelden van 10.4 niet (bekeken en actief bezig blijven buiten het neutrale query-model, zie `UnifiedWatchFilter`), en het raakt de hubsemantiek van 17.2 niet. Goedgekeurd door Michel op 5 september 2026 op A1a, A1b, A2, B en C1 tot en met C4: "Ja dit is top akkoord". **Gebouwd op 6 september 2026** in `040c939a` (het model, de opslag per profiel, de loader en de rij op Home) en `db1bc994` (de twee ingangen, het bewerkpaneel en de driestapsflow). Twee dingen uit dit besluit staan daar bewust naast en hebben hun eigen regel in `docs/tvos-fysieke-correctieronde.md`: de tegel "Alle N" als laatste kaart van een eigen rij (ROW1c), omdat die een extra tegel in `TvDiscoveryRail` is en daarmee zijn `itemCount`, zijn randstop, zijn semantics en zijn goldens raakt; en de pointerkant (ROW1b), waar `DiscoverScreen` een eigen rijenpad heeft en `HomeLayoutScreen` op de pre-unified `homeRowId`-ruimte ordent. Eén afwijking van de tekst hierboven is bij de bouw gebleken en is doorgevoerd: Recent uitgebracht gaat mee de layout in, want mockup 32 B tekent hem met dezelfde verplaats- en verbergknoppen als een backendrij en punt (4) zet precies twee rijen vast.

<a id="dec-101"></a>

## DEC-101: Het infopaneel is op TV het enige spelermenu, en mockup 33 is zijn taal

**Date:** 2026-09-05
**Status:** accepted; punt (1) is voor Apple TV gewijzigd door DEC-200 (het tandwiel vervalt in de spelerbalk)
**Context:** PLR2 in `docs/tvos-fysieke-correctieronde.md`. Michel meldde dat de geluidsinstellingen in het veeg-omlaag-menu op de Apple TV niet goed leken te werken. De audit vond drie spelermenu's naast elkaar op TV (`TvInfoPanel` na een veeg, de 10-foot `VideoSettingsSheet` achter het tandwiel, de `TrackSheet` achter de sporenknop) die elkaar voor de helft overlappen en tegenspreken; een "Maximum volume"-rij die op TV alleen het plafond `volume-max` verhoogt terwijl de volumeregelaar daar verborgen is, dus hoorbaar niets doet (AUD1); een synchronisatie-subweergave die opent zonder gefocust element omdat `SyncOffsetControl._buildFull` de `sliderFocusNode` niet koppelt (AUD2); en een paneel zonder Select op de pills, zonder LEFT/RIGHT op waarderijen, zonder automation-ids en zonder tests (PNL2). Mockup 19 (PB-9) bevatte een Wachtrij-pill en een schakelaar "Onthouden voor deze titel" die met PB-9 en DEC-096 botsen, gaf de geluidsuitvoer geen plek, kopieerde de globale stijlpagina half en tekende één stand. Michel op 5 september: het paneel wordt het enige menu, een werkende volumeboost, mockup 19 opnieuw, de video speelt door, vier tabs.
**Decision:** (1) **Het veeg-omlaag-paneel is op TV het enige spelermenu.** Het tandwiel opent het op Video, de sporenknop op Geluid of Ondertitels, de hoofdstukkenknop op Video met de hoofdstukkenlijst open; de veeg blijft Info. `VideoSettingsSheet` en `TrackSheet` blijven voor desktop en mobiel en zijn op TV geen ingang meer. (2) **Vier tabs met secties:** Info; Video met Weergave (beeldverhouding, zoom, HDR, shaders, sfeerverlichting) en Afspelen (snelheid, hoofdstukken, versie en kwaliteit, slaaptimer, volgende aflevering automatisch, afspeelstatistiek); Geluid met Sporen en Uitvoer (volumeversterking, audio-synchronisatie, uitvoermodus, prioriteit, volume gelijkmaken, harde geluiden dempen); Ondertitels met Sporen (uit, sporen, online zoeken) en Stijl en timing (ondertitelvertraging, tekstgrootte, achtergrond, en een niet-focusbare verwijzing naar de globale stijlpagina). Geen Wachtrij-pill (PB-9), geen onthouden-schakelaar (DEC-096). (3) **Subweergaven in hetzelfde `FocusScope`:** synchronisatie, hoofdstukken, slaaptimer, versie en kwaliteit, shaders. Menu gaat één laag terug. (4) **Bediening:** LEFT en RIGHT stappen een waarderij, Select cyclet vooruit; Select op een pill kiest de tab en focust de eerste rij; rijen zijn tweeregelig met de secundaire labels van `TrackLabelBuilder`. Een rij die door een andere instelling zijn zin verliest (prioriteit buiten Auto, harde geluiden zonder gelijkmaken) wordt gedimd en niet-focusbaar in plaats van verwijderd, zodat de focus in het paneel blijft. (5) **Volumeversterking** (Uit, +50%, +100%, +200%) schrijft `volume-max` en daarna `volume`, en bewaart beide; tijdens een gemeten bitstream is de rij inert met de uitleg als subregel, net als de twee loudness-rijen (DEC-013). (6) **Stijl in het paneel** schrijft de bestaande globale voorkeuren (`subtitleFontSize`, `subtitleBackgroundOpacity`) en past ze live toe; positie blijft op de globale pagina omdat `sub-pos` van `VideoFilterManager` is; taal verandert nooit vanuit het paneel (DEC-096). (7) **De video speelt door** terwijl het paneel open is. (8) **Mockup 33 is de taal:** een zwevende kaart op de pagina-inset met blur op het beeld, per sectie één vlak met hairlines tussen de rijen, focus als witte vulling met donkere tekst (dezelfde `FocusIndicatorMode.fill` die `TvPanelRow` al gebruikt), witte schakelaars, geen rood of amber als actieve waarde (TOK-1 krijgt hier zijn antwoord: `TvPanelTheme.accent` verdwijnt uit het paneel).
**Consequences:** Mockup 19 staat in `docs/tvos-redesign-09-25-approved.md` als vervangen; mockup 33 is de gehashte set van `docs/assets/tvos-unified/mockups-2026-09-05/`. PB-9 in het implementatiecontract krijgt de zin dat de sheets op TV geen ingang meer zijn. De bouw volgt de volgorde van het plan: eerst een testharnas op `TvInfoPanel`, dan de strings (STR1, STR2, de "OK"-waarde), de rij-API (`subtitle`, `onStepLeft/Right`, `automationId`, `kind`), de secundaire labels (PNL1), pills op `FocusableWrapper`, LEFT/RIGHT op waarderijen met `onSetBoxFitMode` in `TrackControlsState`, de synchronisatie-subweergave zonder Material-slider plus de fix van `sliderFocusNode` bij de gedeelde eigenaar, de subweergave-enum met hoofdstukken, slaaptimer op `SleepTimerService` zelf (niet `SleepTimerContent`, die zonder overlay-scope de spelerroute popt), `VersionQualityPicker` met `onDismiss`, de Weergave- en stijlrijen, de volumeversterking, de routering van tandwiel en sporenknop, de automation-ids `player.panel`, `player.panel.tab` en `player.panel.row` met geregenereerde yaml, en een Pleya Verify-scenario `tvos.player.panel.yaml`. `SettingsService.volume` deelt zijn betekenis met de desktop-slider; op één toestel met TV-override kan een boost in de slider landen, en dat is aanvaard omdat voorkeuren per apparaat zijn. Hardware only blijven de veeg-opening, de bitstream-stand, de hoorbaarheid van de boost en de synchronisatiestap. Goedgekeurd door Michel op 5 september 2026 op A tot en met I, na twee correctierondes (selectors, chevrons, focusring, en de stap van losse dozen naar een glaskaart): "Akkoord".


<a id="dec-106"></a>

## DEC-106: `feat/netflix-mobile` wordt niet gemerged; Zoeken wordt opnieuw gebouwd als fase 4

**Date:** 2026-09-06
**Status:** accepted

**Context:** Bij het landen van de iOS Unified 2026-stack op `main` (PR #5, branch
`integration/ios-unified-main-sync`) kwam `feat/netflix-mobile` boven water. Die branch is geen
aanvulling en geen oudere kopie: hij takt af op `22a7674b`, precies het punt waar fase 1 sloot, en
heeft daarna fase 2, fase 3 én fase 4 (Zoeken) zelfstandig gebouwd, op 3 en 4 september. De tak die
in PR #5 zit deed fase 2 en fase 3 opnieuw op 5 en 6 september, met een adversariële reviewronde van
twintig bevindingen erachteraan. Het zijn dus twee implementaties van dezelfde twee schermen, met
eigen DEC-nummers (093, 094, 095 daar; 102 tot en met 105 hier) en een andere opdeling:
`feat/netflix-mobile` splitst de catalogus in `mobile_catalog_controller.dart`,
`mobile_catalog_grid.dart`, `mobile_catalog_header.dart`, `mobile_filter_categories.dart` en
`mobile_shell_scope.dart`, waar deze tak één `MobileCatalogScreen` met twee sheets houdt.
Zeventien bestanden botsen hard, waaronder `mobile_catalog_screen.dart` (343 tegen 635 regels) en
`mobile_landing_screen.dart` (117 tegen 225 regels), die aan beide kanten vanaf nul geschreven zijn.

**Decision:** `feat/netflix-mobile` wordt niet gemerged. De implementatie in PR #5 is de
gebouwde fase 2 en fase 3, en blijft dat. De branch blijft staan als historie en als leesbaar
referentiemateriaal, maar is geen bron meer voor een merge.

Zoeken op de projectie, wat daar fase 4 is (DEC-095 op die branch), is echte functionaliteit die
deze tak niet heeft en die niet vervalt. Het wordt opnieuw gebouwd als een eigen fase 4, op de
componenten van fase 1 tot en met 3, met een eigen plan en een eigen DEC. Overnemen kan niet
stukje voor stukje: `mobile_search_body.dart` importeert `mobile_catalog_header.dart`,
`focusable_filter_chip.dart` en `mobile_search_results.dart`, alle drie onderdelen van de andere
opdeling, dus een cherry-pick sleept die opdeling mee het scherm in dat er niet op gebouwd is.

**Consequences:** `docs/DESIGN-INDEX.md` beschrijft `feat/netflix-mobile` nog als de iOS-branch met
DEC-090 tot en met DEC-092; die paragraaf klopt historisch maar wijst niet meer naar de tak die
landt. Twee dingen die de andere branch wel had en deze niet, en die bij fase 4 opnieuw langs moeten
komen: de nieuwe i18n-sleutels zijn daar in alle veertien locales vertaald en hier alleen in `en` en
`nl`, en `search_text.dart` bevat een genormaliseerde zoekvergelijking die hier nog niet bestaat. Er
is niets weggegooid uit PR #5 om deze keuze mogelijk te maken; er is alleen niets uit
`feat/netflix-mobile` bijgekomen.

<a id="dec-105"></a>

## DEC-105: fase 3 zet Alle films/Alle series en de filtersheet, tap-by-id in Verify

**Date:** 2026-09-06
**Status:** accepted

**Context:** Fase 3 van [DEC-090](#dec-090-ios-unified-2026-northstar-bevroren-21-mockups-bindend-voor-de-iphone-interface)
bouwt de complete, bronoverstijgende catalogus achter de "Alle films ›"/"Alle series ›"-actie die
fase 2 getekend en inert liet staan, volgens
[docs/ios-unified-2026-fase3-plan.md](ios-unified-2026-fase3-plan.md). De bindende beelden zijn
`03-alle-films.png` en `04-filters-sheet.png`. Dit nummer was bij het schrijven op deze branch
DEC-101, niet het volgende getal na DEC-094 op deze branch: `origin/main` gebruikte DEC-091 tot en
met DEC-101 al, met eigen inhoud onder DEC-091, 092, 094 en 101, dus die vier botsten op naam bij de
merge naar main. De integratiebranch `integration/ios-unified-main-sync` heeft die botsing opgelost
door deze branch zijn DEC-090, 091, 092, 094 en 101 te hernummeren naar DEC-090 (ongewijzigd) en
DEC-102 tot en met DEC-105; main's eigen DEC-091 tot en met DEC-101 zijn ongemoeid gebleven. Dit
document draagt het nieuwe nummer.

**Decision:**

*Eén scherm voor Films en Series, een push en geen tabtoestand.* `MobileCatalogScreen(kind:
MobileCatalogKind)` leest `UnifiedCatalogs.forKind` en wordt vanaf `_TitleRow` in
`mobile_landing_screen.dart` met een gewone `Navigator.push` geopend, net als een detailpagina. Het
beeld `06-film-detail.png` toont de bestaande gepushte detailpagina mét onderbalk terwijl
`media_detail_screen.dart` die balk vandaag al niet laat doorschijnen; de onderbalk in de
northstar-set is dus generieke apparaatchrome voor de review, geen functionele eis. `open:` in
`automation_signin.dart` blijft daarom ongemoeid (die tabel is voor tabwissels); het scenario bereikt
het scherm met `tap` op `landing.view_all[series]`/`[movies]`.

*`tap` kan nu ook een automation-id.* De Verify-engine kende alleen `tap: {x, y}`, en vaste
coördinaten voor een gepushte, niet-tab-bestemming zijn precies de brosheid die
`ios.landing.northstar`'s eigen commentaar bij `open` al afwijst. `run_scenario.dart`'s `tap`-case
accepteert nu ook `tap: {id: "..."}`, opgelost via dezelfde `GET /v1/ui_tree`-oproep en dezelfde
rect-parser die `assert`'s geometriepredikaten al gebruiken (`geometry_assertions.dart`'s `_rectFor`,
hernoemd naar de publieke `rectForNode`). Geen nieuwe automation-capaciteit, één bestaande lookup op
een tweede plek toegepast, met drie eigen tests in `run_scenario_test.dart` (219 runnertests groen,
tegen 216 bij de nulmeting).

*Twee nieuwe sheets, geen uitbreiding van de Plex-gebonden `FiltersBottomSheet`.* `MobileCatalogFiltersSheet`
werkt op `UnifiedCatalogFilterSelection`/`UnifiedFilterOptions` en kent geen backend; een tweekoloms
rail-en-opties-paneel met draft-tot-Toepassen, gemodelleerd naar de TV-filterpanel-doc-comment
(gelezen via `git show origin/main:lib/widgets/tv/tv_catalog_filter_panel.dart`, want dat bestand
bestaat niet op deze branch). `MobileCatalogSortSheet` is klein en gemodelleerd naar
`WatchlistSortSheet`. Eén nieuwe i18n-sleutel na controle van de bestaande set:
`unifiedCatalog.filters.activeCount` voor de "N actief"-regel die mockup 04 toont en die de TV-sheet
niet had.

*De badge-chip is een lokale wrapper, niet een wijziging aan `FocusableFilterChip`.* Het getal op de
Filters-chip is een `_CatalogHeaderChip`-achtige `Stack`+`Positioned` om het bestaande, elders
hergebruikte chip-component heen, niet een nieuwe parameter erop.

*`UnifiedCatalogQueryStore.clearForProfileScope` kreeg zijn ene aanroeper*, in
`profile_delete_flow.dart`, met `storage.userScopeForProfileId(profile.id)` (niet
`activeUserScope()`: het te verwijderen profiel hoeft niet het actieve profiel te zijn).
`PreferredServerStore`/`SourcePreferenceStore`'s eigen `clearForProfileScope` blijven zelf ook
ongeroepen buiten hun tests; dat is opgeschreven, niet stilzwijgend meegepakt.

*`Provider<UnifiedCatalogs>` is geregistreerd* in `profile_session_screen.dart`, naast
`TvDiscoveryLandingProvider`/`TvHomeProjectionProvider`, met een expliciete `dispose:` zoals
`unified_catalogs.dart:86-89` voorschrijft: `UnifiedCatalogs` is geen `ChangeNotifier`. Deze ene
registratie, plus dat het scherm en de sheets `buildUnifiedCatalogQuery`, `UnifiedCatalogQueryStore`
en `loadUnifiedFilterOptions` nu echt aanroepen, en dat de prefetcher aan het grid hangt, laat acht
van de zeventien F0-meldingen uit DEC-104 verdwijnen: de `UnifiedCatalogs`-klasse en zijn bestand, de
`buildUnifiedCatalogQuery`-functie, de `UnifiedCatalogQueryStore`-klasse en zijn bestand, de
`loadUnifiedFilterOptions`-functie en zijn bestand, en `unified_artwork_prefetcher.dart` als bestand.
De overige negen (waaronder `eligibleSourceServers`, de source-picker-resolver van fase 5, en de
watchlist/search-projection-meldingen van andere fases) blijven open en wachten op de fase die ze
gebruikt.

*Een genuine testinfrastructuurhindernis, niet opgelost, en breder dan eerder in deze sessie
aangenomen.* Het nieuwe `test/screens/home/mobile_catalog_screen_test.dart` (9 tests) hangt
deterministisch na vijf van de negen tests wanneer het hele bestand in één `flutter test`-aanroep
draait in de containeromgeving van deze sessie. Een eerdere versie van dit besluit meldde dat elke
test afzonderlijk wel groen was; een latere, herhaalde poging om dat opnieuw te bevestigen met echte
tooloutput weerlegde dat. `a previously stored selection is restored on the next open`, die zijn
`await UnifiedCatalogQueryStore.write(...)` rechtstreeks in de testbody aanroept vóór
`pumpCatalog`, hing ook **los van elke andere test**, in drie aparte pogingen op rij, terwijl
`shows the populated grid, the count line and the chip labels once loaded` in dezelfde sessie
herhaaldelijk in ruim een seconde slaagde.

Met tijdelijke diagnostische `print`-regels (niet meegecommit) in `_locked`, `write`,
`BaseSharedPreferencesService.initializeInstance` en `sharedCache` bleek de vastloop niet, zoals
eerder aangenomen, in `UnifiedCatalogQueryStore`'s eigen schrijflock te zitten: die loste zijn
`previous`-future gewoon op en startte de actieclosure. De trace liep door tot en met een tweede,
al-gecachte aanroep van `StorageService.getInstance()` (vermoedelijk vanuit
`HiddenLibrariesProvider.ensureInitialized()`'s eigen `_loadFromStorage`, die in dezelfde `setUp`
wordt aangeroepen) en stopte daarna volledig, zonder enige verdere regel, exceptie of doorlopende
CPU-tijd. Dat is exact hetzelfde symptoom als het eerder gedocumenteerde patroon bij `_writeLock` (een
Future die als voltooid geldt maar wiens continuation nergens meer aankomt), alleen dan op een andere
aanroeplijn en zichtbaar bínnen één testbody in plaats van alleen tussen twee opeenvolgende tests. De
eerdere verklaring ("een schrijfactie via een gebaar in test N laat test N+1 hangen") is dus geen
volledige beschrijving van het probleem; het onderliggende gevaar zit dieper, in hoe deze
`flutter_tester`-sandbox een tweede aanroep op een van `BaseSharedPreferencesService`'s statische
async singletons afhandelt, ongeacht of die aanroep uit een vorige test of uit dezelfde test komt.

Onderzocht en verworpen als (volledige) verklaring: een lekkende `MultiServerManager` (bevestigd door
disposal te herstructureren zonder effect), een echte netwerkoproep via de prefetcher (bevestigd door
een test-only `debugPrefetcher`-naald op `MobileCatalogScreen` toe te voegen, die blijft, want hij is
sowieso de juiste beveiliging tegen een widgettest die per ongeluk `precacheImage` aanroept), en het
aantal voorgaande tests (een no-op-test ertussen verschuift het hangpunt niet). Toegevoegd:
`UnifiedCatalogQueryStore.resetForTesting()`, naar het voorbeeld van `SettingsService`'s eigen
`resetForTesting()`. Die blijft een zinnige beveiliging voor de duidelijk begrepen helft van het
probleem (een fire-and-forget schrijfactie die de volgende test in het bestand raakt), ook al is nu
aangetoond dat hij niet elke vorm van deze vastloop dekt. Dit is uitdrukkelijk geen codedefect in de
fase-3-code zelf: de geïsoleerde `test()`-herhaling zonder `testWidgets()` rondt in minder dan een
seconde af, en de vastloop zit in de teststack, niet in `UnifiedCatalogQueryStore`,
`HiddenLibrariesProvider` of `MobileCatalogScreen`.

*Opgelost op 6 september 2026, en de diagnose hierboven was op één punt mis.* De vastloop is niet
omgevingsspecifiek: hij reproduceerde onverkort op de Linux-runner van GitHub Actions, waar de
Unit Tests-job van PR #5 op drie tests van dit bestand tien minuten per stuk uitliep
(`6543 tests passed, 3 failed`). Daarmee verviel de aanname dat dit aan de sandbox van één sessie
lag en werd het een blokkerende, eigen bevinding.

De ontbrekende schakel was de zone, niet de sandbox. `setUp` maakt de statische prefs-cache aan via
`SettingsService.getInstance()` en `StorageService.getInstance()`, en dus in de echte zone. Een
`testWidgets`-body draait in de FakeAsync-zone. Een future die in de ene zone voltooide levert zijn
continuation in de andere nooit af, precies het symptoom dat hierboven correct beschreven maar aan
de sandbox toegeschreven werd. De drie tests die hingen zijn exact de drie met een kale
`await UnifiedCatalogQueryStore.write/read` in de body; de test die die aanroep niet doet slaagde
ook op CI. Ze gebruiken nu `tester.runAsync`, dat in de echte zone draait, hetzelfde idioom dat
`mobile_home_screen_test.dart` al voor `discover.load` gebruikt. Het bestand loopt daarmee in drie
seconden in plaats van drie keer tien minuten, en hoeft niet meer uit een testrun gesloten te worden.

`UnifiedCatalogQueryStore.resetForTesting()` blijft staan: hij dekt de andere helft, een
fire-and-forget schrijfactie via een gebaar die de volgende test raakt, en die helft is met deze fix
niet verdwenen. De "twee lege-toestandtests staan bewust achteraan"-ordening in het testbestand was
een omzeiling van dit probleem en is met de oorzaak vervallen.

**Consequences:** Zie het eindrapport voor de exacte analyze-, test- en ci_checks-cijfers en voor
welk Apple-platformbewijs in deze Linux-containeromgeving expliciet ontbreekt in plaats van gemeten.
De DEC-091/092/094/101-naamsbotsing met `origin/main` is opgelost op de integratiebranch
`integration/ios-unified-main-sync`: deze branch zijn DEC-091, 092, 094 en 101 zijn daar hernummerd
naar DEC-102 tot en met DEC-105. Fase 4 (Zoeken) begint bij een eigen plan.

## DEC-104: fase 2 maakt Series en Films bestemmingen, en scheidt de chip van de tab

**Date:** 2026-09-05
**Status:** accepted

**Context:** Fase 2 van [DEC-090](#dec-090-ios-unified-2026-northstar-bevroren-21-mockups-bindend-voor-de-iphone-interface)
is een navigatiefase, volgens [docs/ios-unified-2026-fase2-plan.md](ios-unified-2026-fase2-plan.md).
De bindende beelden zijn `01-series-landing.png`, `02-films-landing.png`, `05-zoeken.png` en
`home-comp-gefilterd.png`. DEC-093 is gereserveerd voor de F0-sessie en blijft hier ongebruikt.

**Decision:**

*De tabset.* `getVisibleTabs` krijgt een `isPhone`-parameter en die is de poort voor Films en Series.
De waarde reist mee in plaats van ter plekke afgeleid te worden, want `PlatformDetector.isPhone` heeft
een `BuildContext` nodig en de tablijst wordt op plekken gebouwd die er geen hebben. Dat is dezelfde
vorm als `TabBarPresentation` uit [DEC-103](#dec-103-fase-1-levert-de-iphone-home-als-eigen-scherm-en-de-ipad-houdt-zijn-bestaande-presentatie):
een enkele `PlatformDetector`-aanroep bij de schil, een expliciete waarde die meereist, en geen
platformcheck in het filter. De iPad is wel `isMobile` en niet `isPhone` en houdt daarmee alles wat hij
had, want fase 2 is een iPhone-fase.

Bibliotheken en Zoeken raken hun balkslot kwijt en blijven bestemming, via de set die dat mechanisme al
had. Aan `getVisibleTabs` trekken zou de fout herhalen die in `navigation_tabs.dart` zelf staat
opgeschreven: de pil verdween, `_buildScreens` bouwde het scherm nooit, en elke route erachter was
onbereikbaar. Beide zijn ook alleen op de telefoon uit de balk; de iPad zou anders twee slots verliezen
en er niets voor terugkrijgen.

De balkvolgorde op de telefoon is Home, Series, Films, Live TV, Mijn Pleya. `allNavigationTabs` houdt
de TV-volgorde met Films voor Series, want die lijst valt onder een TV-authority. Alleen de balk draait
om, en dat kan omdat de balk nergens op index werkt.

*De chip en de tab zijn twee oppervlakken.* De chip op Home filtert `homeProjection.hubs` en zet de
titel `Voor jou`; de tab opent de landing. Ze verschillen in titel, hero, chipbalk, databron en welke
tab oplicht, precies zoals `home-comp-gefilterd.png` en `01-series-landing.png` het naast elkaar tonen.
Bleef de chip de landingrijen lezen, dan was de een een tweede deur naar de ander.

Filteren gebeurt **per rij** op `UnifiedMediaHub.kind`, niet op `MediaKind`, dat in deze codebase geen
soort van een rij is. Het is dezelfde regel die `TvDiscoveryLandingProvider` al toepast als hij dezelfde
projectie splitst: `mixed`, `episode` en `other` horen bij geen van beide landings en worden er niet
naartoe geraden. Er komt dus geen tweede filtersemantiek bij. Het gevolg hoort erbij: op een server
waarvan de hubs grotendeels `mixed` zijn blijft er onder een chip weinig over, tot aan niets, en daarom
heeft de landing een lege toestand die Home niet had.

*De Alle-actie is getekend en inactief* tot fase 3. Hem zolang naar `LibraryBrowseTab` sturen is
afgewezen: dat opent een bibliotheekgebonden, serverspecifiek scherm terwijl de knop een
bronoverstijgende catalogus belooft.

*Zoeken is een tab gebleven, niet een schermlaag.* Het plan stelde een laag binnen `MainScreen` voor,
boven de `IndexedStack` en onder de `NavigationBar`. Dat is niet gebouwd. `SearchScreen` staat in
`getVisibleTabs` en wordt dus sowieso door `_buildScreens` gebouwd, dus een tweede exemplaar in een laag
erboven zou elke `search.*`-automation-id op hetzelfde moment twee knopen laten aanwijzen, wat de
botsing is die bij `AutomationIds.myPleyaSectionTile` staat beschreven. Het zou bovendien eigen
terugafhandeling vragen terwijl `_handleMainBack` al naar de eerste zichtbare tab teruggaat. Het icoon
roept nu `_selectTab(search)` aan, de balk blijft staan en Home blijft oplichten, zoals `05-zoeken.png`
het toont. De terugpijl en de titel `Zoeken` uit dat beeld horen bij de opmaak van het zoekscherm zelf
en zijn fase 4.

*De landing-automation-ids dragen de soort.* Alle zeven zijn instanceable en gesuffixeerd met `series`
of `movies`. Home, Series en Films zijn kinderen van dezelfde `IndexedStack` en dus alle drie tegelijk
gemount, en de registry houdt offstage schermen ook vast: zonder de soort zou `landing.rail[0]` op
hetzelfde moment twee rijen aanwijzen. Om dezelfde reden krijgen `MobilePageHeader` en `MobileMediaRail`
optionele id-parameters in plaats van dat de landing een eigen kopie van die widgets krijgt.

*Series en Films worden geen opstartsectie.* `_startupSectionOptions` is een platformonafhankelijke
lijst en op desktop bestaan die tabs niet, dus de keuze zou daar stilzwijgend op Home terugvallen. Een
opgeslagen sectie die niet zichtbaar is valt al terug via `resolveDefaultTab`, dus er is geen migratie
nodig.

*Addendum (fase-2-review, bevinding 10):* "dezelfde regel" hierboven stond bij het schrijven van dit
besluit nog drie keer onafhankelijk in code: een dode `MobileLandingKind.hubKind`-getter zonder
aanroepers, de chip-switch in `mobile_home_screen.dart`, en `TvDiscoveryLandingProvider._project()`'s
eigen `UnifiedHubKind`-switch. Alle drie lezen nu `UnifiedHubKind.singleKindSurface`
(`lib/media/unified/unified_media_hub.dart`), één plek die de partitie vastlegt, met een test die de
chip-uitkomst en de landing-uitkomst tegen elkaar controleert op dezelfde invoer.

**Consequences:** De F0-poort is **niet** groen. `claude/f0-unused-gate` bestaat niet op `origin`, dus er
viel niets te mergen. In plaats daarvan is er een nulmeting op de basiscommit `befc523c` gedraaid met de
gepinde SDK, en na afloop opnieuw. Beide keren exact dezelfde zeventien meldingen, dus fase 2 heeft er
geen enkele aan toegevoegd:

*10 unused code:* `isRetryableServerWriteFailure` (`media_server_exceptions.dart:106`), `UnifiedCatalogs`
(`unified_catalogs.dart:46`), `unifiedActionOutcomeMessage` (`unified_action_outcome.dart:3`),
`searchProjection` (`search_projection.dart:69`), `eligibleSourceServers` (`source_resolver.dart:130`),
`nextFocusAfterAvailabilityChange` en `mergeLateSources` (`unified_activation_coordinator.dart:444` en
`:480`), `buildUnifiedCatalogQuery` (`unified_catalog_filters.dart:358`), `UnifiedCatalogQueryStore`
(`unified_catalog_query_store.dart:41`), `loadUnifiedFilterOptions` (`unified_filter_options.dart:52`).

*7 unused files:* `providers/unified_catalogs.dart`, `services/rating_actions.dart`,
`services/unified_action_outcome.dart`, `services/unified_catalog/search_projection.dart`,
`services/unified_catalog/unified_artwork_prefetcher.dart`,
`services/unified_catalog/unified_catalog_query_store.dart`,
`services/unified_catalog/unified_filter_options.dart`.

Alle zeventien komen uit de F0-merge en blijven werk voor die sessie. Ze staan hier opgeschreven omdat ze
nergens anders stonden: `docs/F0-EVIDENCE.md` dekt analyze en de testsuite en heeft geen unused-sectie.

Wat wel gemeten is: `flutter analyze` nul errors en nul warnings op de bekende 40 info-lints,
`flutter test` 5596 geslaagd en 6 overgeslagen zonder enkele fout, de negen Verify-scenario's allemaal
`validate` OK, en de 216 runnertests groen. De twee `backend_badge`-goldens die het fase-2-plan als bekend
falend noemt slagen hier wel; die goldens draaien op Linux, net als CI, en het bekende falen was op macOS.

Wat **niet** gemeten is, en dus ontbrekend bewijs blijft: `ios.home.northstar`, `ios.landing.northstar` en
`discover.hero.layout` hebben target `ios-sim` en zijn in een Linux-container zonder Xcode niet uit te
voeren. Punt 4, 5 en 6 van de Definition of Done staan daarmee open, en het contactvel naast de twee
bevroren beelden ook. `scripts/format_native.sh --check` faalt om dezelfde soort reden, een ontbrekende
`swift-format`; fase 2 raakt geen enkel native bestand.

Twee dingen zijn onderweg opgelost die het plan niet voorzag. `screen.series` en `screen.movies` zijn aan
`_screenToTab` toegevoegd zodat `/v1/open` de landings bereikt en het scenario niet op coordinaten hoeft
te tikken. En `tool/generate_automation_ids_yaml.dart` loopt in deze omgeving vast in de FFI-transform van
de Dart VM, dus `pleya_verify/automation_ids.yaml` is met de hand in het formaat van de generator
geschreven; `test/architecture/automation_ids_yaml_test.dart` bewijst dat het exact met
`AutomationIds.catalog()` overeenkomt.

De twee open Home-details uit DEC-090 paragraaf 10 blijven open. Fase 3 begint bij een eigen plan en zet
een handler onder de Alle-actie.

## DEC-103: fase 1 levert de iPhone-Home als eigen scherm, en de iPad houdt zijn bestaande presentatie

**Date:** 2026-09-03
**Status:** accepted

**Context:** Fase 1 van [DEC-090](#dec-090-ios-unified-2026-northstar-bevroren-21-mockups-bindend-voor-de-iphone-interface)
bouwt de Home-verticale plak uit het bevroren beeldenpakket, volgens
[docs/ios-unified-2026-fase1-plan.md](ios-unified-2026-fase1-plan.md). Tijdens de bouw liepen drie
dingen anders dan het plan aannam, en één ervan vraagt een besluit van Michel in plaats van van de
implementatie.

**Decision:** De iPhone-Home is een eigen scherm, `lib/screens/home/mobile_home_screen.dart`, dat
`DiscoverScreen._buildContent` kiest op `PlatformDetector.isPhone`. De presentatiegrens is daarmee
één regel op één plek in plaats van breedtecondities door het bestaande Home-scherm heen. iPad,
desktop en TV lopen ongewijzigd door de bestaande tak. De kaarten, rijen, header, chips, hero en
bronkiezer staan onder `lib/widgets/mobile/`, delen de bestaande primitieven
(`MediaCardGridLayout`, `OptimizedMediaImage`, `Pressable`, `FocusableFilterChip`, `PleyaWordmark`,
`ProfileAvatar`, `MediaContextMenu`) en bouwen op de F0-catalogus in plaats van op een tweede
mobiel mediamodel.

Drie afwijkingen van het plan, alle drie bewust:

1. Het plan schreef stap 2 als een verplaatsing uit `lib/widgets/tv/`. Die map bestaat niet op deze
   branch: F0 heeft de platformneutrale kern gemerged en de TV-presentatie bewust niet. De inhoud is
   daarom vanuit `provenance/netflix-redesign-f8e0e59` overgezet naar de doelpaden uit het plan
   (`lib/services/unified_catalog/hero_text.dart`, `lib/media/unified/source_row_descriptor.dart`).
   Het resultaat is hetzelfde bestand op dezelfde plek; alleen de herkomst is een kopie, geen `git mv`.
2. F0 landde `TvHomeProjectionProvider` en `TvDiscoveryLandingProvider` wel als klasse, maar
   registreerde ze niet. `profile_session_screen.dart` doet dat nu, in dezelfde volgorde als de
   tvOS-branch.
3. De bottom bar is gedeeld met de iPad. Het plan noteert dat zelf (regel 61: een iPad krijgt
   dezelfde vijf slots als een iPhone) en schrijft de restyle in stap 9 toch ongescoped voor, terwijl
   het regressiepunt 8a een gelijk iPad-Home-screenshot vóór en na eist. Die twee kunnen niet allebei
   waar zijn. Het is opgelost in het voordeel van punt 8a: **fase 1 was een iPhone-fase, dus de iPad
   houdt de bar die hij vóór fase 1 had.** `TabBarPresentation` in `navigation_tabs.dart` heeft twee
   waarden, `classic` en `unified2026`, en die kiezen alleen verf: dezelfde tabset, dezelfde
   bestemmingen, dezelfde callbacks. De keuze valt op één plek, in `_buildBottomNavigationBar`, uit
   één `PlatformDetector.isPhone`-aanroep, en reist als waarde mee naar `toDestination`. Dat is
   dezelfde vorm als de Home-grens in `discover_screen.dart`: geen platformcheck in de tabitems, geen
   tweede navigatielogica, en geen iPad-herontwerp. De haptiek bij een tabwissel hangt aan dezelfde
   waarde, zodat de iPad zich ook in gedrag gedraagt zoals vóór fase 1. Of de iPad de nieuwe bar
   alsnog overneemt, is een besluit voor de fase die een eigen iPad-authority heeft.

**Consequences:** De twee open Home-details uit DEC-090 paragraaf 10 blijven open. `mobile_hero_actions.dart`
en `mobile_hero_indicator.dart` bevatten daarvoor een naam en een tijdelijke standaard, expliciet
gedocumenteerd als plaatshouder en niet als besluit: `HeroSecondaryAction.moreInfo` en
`HeroIndicatorStyle.persistentDots`. Ze zijn één regel te wisselen zodra het besluit valt. De tabset
is ongewijzigd; er is geen bestemming verplaatst of verwijderd. `ios.home.northstar` observeert de
Home met productcontracten en zonder verify-only gedrag. Fase 2 begint bij een eigen plan, niet bij
het uitbreiden van dit scherm.

Twee dingen zijn bij het sluiten van fase 1 gemeten in plaats van beredeneerd. Het eerste is de
iPad: `discover.hero.layout` is met dezelfde gepinde SDK, hetzelfde iPad-toestel, dezelfde fixture,
dezelfde route en dezelfde captureprocedure gedraaid op `2ec6ba4` en op de fase-1-tip, allebei PASS,
en van de 4.036.560 pixels verschillen er 1635, allemaal binnen een vak van 155 bij 26 pixels
linksboven: de klok in de statusbalk. De iPad-driver komt uit `PLEYA_VERIFY_IOS_UDID`, die de
ios-sim-driver al kende.

Het tweede is wat fase 1 *niet* end-to-end kan bewijzen. Het productpad is er, en het is op
code- en widgetniveau gedekt (`mobile_activation_test.dart`, `mobile_source_picker_sheet_test.dart`);
wat ontbreekt is de Verify-infrastructuur om het in één scenario te rijden. De juiste status is
daarom *productpad geïmplementeerd, gedekt op widgetniveau, volledige Verify-E2E geblokkeerd door
ontbrekende multi-backend-fixtureinfrastructuur*, en niet "ongetest".

Die blokkade is drieledig, en alle drie de delen zijn nodig. Wie er één bouwt, heeft nog niets:

1. **Een poolable-backendfixture (Plex of Jellyfin).** De huidige fixtureserver spreekt het
   Pleya-Server-protocol, en `_neverMergedBackends` in `grouping_service.dart` sluit
   `MediaBackend.pleyaServer` uit van elke samenvoeging. Dat is een **productcontract** zolang de
   external-id-ondersteuning van Pleya Server (PS-7) niet bestaat, geen technische hobbel die een
   scenario mag omzeilen: een fixture die toch laat mergen bewijst iets wat het product niet doet.
2. **Meer dan één fixtureserver per scenario.** `run_scenario.dart` start er precies één en kent één
   `{{fixture}}`-placeholder. Twee bronnen vragen twee servers met elk een eigen `base_url` en
   `server_id`.
3. **Een scenarioverb voor `connectionsSeed`.** `verify_client.dart` heeft de aanroep al en
   `/v1/connections/seed` staat al in de protocol-allowlist, maar geen enkele verb in
   `run_scenario.dart` roept hem aan, dus een scenario kan die tweede server niet registreren.

Dat is werk voor een eigen Verify-infrastructuurfase, of voor de productfase die deze E2E-poort
werkelijk nodig heeft. Het is geen openstaand fase-1-defect.

## DEC-102: de mobiele hero-presentatie heet mobileFeatured, en de chip-ambiguïteit is opgelost

**Date:** 2026-09-03
**Status:** accepted

**Context:** Twee punten uit het fase-1-plan vroegen een besluit voordat er gebouwd werd. Het eerste
is de hero. `home_hero_layout.dart` kent vandaag `island` (iPad-portret) en `fullWidth`
(iPhone-portret); de northstar vraagt een afgeronde billboard-kaart op inset 16. Hoofdstuk 9.4 van
`docs/tvos-unified-experience.md` op de tvOS-redesignbranch rechtvaardigt de eigen TV-billboard met
de belofte dat de bestaande mobiele geometrie byte-identiek blijft. Het tweede is de geselecteerde
chip, waarover de bevroren beelden elkaar tegenspraken: de Home-comp toont een donkerrode vulling,
mockup 15 een witte vulling, en mockup 05, 10, 11, 12 en 19 een rode omlijning.

**Decision:** De derde presentatie heet **`mobileFeatured`**, niet `phone`. De naam beschrijft de
layout en niet het apparaat, en `home_hero_layout.dart` blijft vrij van `PlatformDetector`-aanroepen:
de aanroeper kiest de presentatie. Daarmee kan de iPad hem later kiezen zonder dat de hero verbouwd
hoeft te worden, en zonder dat er nu een uitspraak over de iPad gedaan wordt. `island` en `fullWidth`
veranderen niet, dus de bestaande regressiepins in `test/utils/home_hero_layout_test.dart` blijven
zoals ze zijn. De belofte uit 9.4 versmalt van "de mobiele geometrie" naar "`island` en `fullWidth`".

De geselecteerde chip is een **rode omlijning met rode tekst**, de variant die vijf van de
eenentwintig bevroren beelden tonen. De comp heeft op dit punt geen mockup naast zich, dus de
mockups winnen zoals paragraaf 9 van het rapport voorschrijft. Geselecteerd en ingedrukt blijven
gescheiden semantiek: geselecteerd is een blijvende toestand met de rode omlijning, ingedrukt is de
momentane aanraakreactie van `Pressable`. Ze worden niet op één visuele eigenschap samengevoegd.

De drie headeracties op Home (Nu aan het kijken, Samen kijken, Afstandsbediening) blijven in fase 1
staan waar ze staan. De fase-1-header is daardoor voller dan de comp; dat is een goedgekeurde
afwijking en telt bij de visuele beoordeling van fase 1 niet als verschil met de northstar. Ze
vervalt in de fase die de rootnavigatie migreert.

**Consequences:** Paragraaf 9a van [het auditrapport](ios-unified-2026-audit.md) legt de chipkeuze en
de goedgekeurde afwijking vast. Een implementatie die `mobileFeatured` toevoegt raakt de twee
bestaande presentaties niet en houdt de bijbehorende tests ongewijzigd. De twee open Home-details uit
DEC-090 paragraaf 10, de secundaire hero-CTA en de carousel-indicator, blijven open.

<a id="dec-090"></a>

## DEC-090: iOS Unified 2026 northstar bevroren, 21 mockups bindend voor de iPhone-interface

**Date:** 2026-09-03
**Status:** accepted

**Context:** De iPhone-interface krijgt dezelfde productlaag als de tvOS Netflix-redesign (Pleya Unified TV 2026, DEC-063 op de branch `claude/netflix-redesign-b4x21v`; dat nummer verwijst daar naar de architectuurbaseline en hier naar iets anders, zie de nummeropmerking onderaan deze context). Michel leverde vijf Netflix-achtige iOS-comps aan als compositiereferentie (Home, Home gefilterd, Serie-detail, Mijn Pleya, profiel laden). Een audit van die comps tegen de redesign-branch, vastgelegd in [docs/ios-unified-2026-audit.md](ios-unified-2026-audit.md), vond zeven botsingen met de TV-baseline en telde 21 schermen die de comps niet dekten. Die 21 zijn als HTML tegen de echte tokens uit `lib/theme/mono_theme.dart` gebouwd, met de brandingassets van de redesign-branch en echt TMDb-artwork, op een iPhone 15 Pro-viewport geschoten, in één ronde op tekstmaten en uitlijning gecorrigeerd, en door Michel goedgekeurd ("Akkoord", 3 september 2026). Het nummer van deze entry is bewust DEC-090 en niet het eerstvolgende nummer op deze branch (DEC-069): de redesign-branch heeft de nummers tot en met DEC-089 al in gebruik, en de merge van `main` in die branch heeft eerder al een nummerbotsing moeten oplossen. DEC-090 is op beide branches vrij.

**Decision:** De 21 beelden in `docs/assets/ios-unified/northstar/` (`01-series-landing` tot en met `21-activiteit`) zijn de bevroren visuele implementatie-authority voor iPhone/iOS. Ze zijn als één samenhangende productfamilie goedgekeurd, niet als losse schermen en niet alleen Home: landings, complete catalogus, filters, zoeken, film- en seriedetail, bronkeuze, contextmenu, Live TV, kijklijst, downloads, meldingen, instellingen, bibliotheken, profielkeuze, inloggen, Mijn Pleya, aanvragen, speler en activiteit. Implementatie wordt tegen deze set beoordeeld; een zichtbare afwijking in compositie, hiërarchie of maatvoering is een nieuw besluit dat goedkeuring vraagt.

*Authority-volgorde* voor de iOS-interface, van hoog naar laag:

1. de goedgekeurde iOS-northstar-mockups in `docs/assets/ios-unified/northstar/`, en voor Home, Home gefilterd en het profiel-laadscherm de vijf aangeleverde comps, die sinds 3 september 2026 byte-identiek in diezelfde map staan onder een naam in plaats van een nummer (`home-comp`, `home-comp-gefilterd`, `profiel-laden-comp`, `serie-detail-comp`, `mijn-pleya-comp`; hashes in paragraaf 4.8 van het rapport). Waar een comp en een mockup elkaar raken wint de mockup. Het opnemen van die vijf verandert niets aan wat is goedgekeurd en niets aan deze rangorde: het repareert dat Home, de eerste surface die gebouwd wordt, anders een authority zou hebben die alleen op één machine bestond. De bevroren set blijft de 21 genummerde beelden;
2. het bijbehorende rapport `docs/ios-unified-2026-audit.md`, dat de tokens, de navigatie en de zeven beslispunten vastlegt;
3. voor Pleya-branding en de gedeelde Unified 2026-principes: de goedgekeurde tvOS-redesign-branch `claude/netflix-redesign-b4x21v` en zijn northstar-set (DEC-065 op die branch), met `mono_theme.dart`, `mono_tokens.dart`, `pleya_wordmark.dart` en hoofdstuk 8, 18, 33 en 34 van `docs/tvos-unified-experience.md` als bron;
4. de bestaande iOS-code voor functionele en platformcontracten: navigatie via `ProfileNavigationScope`, sheets via `OverlaySheetHost`, kaarten via `MediaCardGridLayout`, de mobiele hero-geometrie in `home_hero_layout.dart`.

De oude mobiele UI op `main` (de Home-header met los P-icoon en handgezette tekst, de tabbalk Home · Bibliotheken · Zoeken · Mijn Pleya, de platte Mijn Pleya-lijst) is geen visuele authority waar hij met deze set strijdig is. Hij blijft functionele referentie voor wat een scherm doet, niet voor hoe het eruitziet.

*Geen Netflix-kopie.* De Netflix iOS 2025/2026-screenshots waren compositiereferentie voor de comps. Vanaf dit besluit is de Pleya-northstar de maat: een implementatie wordt beoordeeld tegen de 21 beelden en het rapport, niet opnieuw rechtstreeks tegen Netflix. Waar de mockups van Netflix afwijken (het wordmark-lockup, de witte Play-capsule, de `2 bronnen`-capsule, de bronregel op detail, de drie groepen van Mijn Pleya) is die afwijking het product.

*Open design details, non-blocking.* Twee details op de Home-comp zijn niet beslist en staan in paragraaf 10 van het rapport: (A) de secundaire hero-CTA, `+ Mijn lijst` in de comp tegenover `Meer info` in het TV-contract, en (B) de vijf permanente carousel-dots tegenover de tijdelijke segmentindicator uit hoofdstuk 9.6. Ze blokkeren de implementatie van de overige schermen niet, ze worden niet stilzwijgend door een implementator beslist, ze vragen een expliciet besluit van Michel vóór de definitieve Home-implementatie, en ze maken de overige geometrie en compositie van Home niet voorlopig. De Home-compositie is goedgekeurd; alleen deze twee details zijn open.

**Consequences:** Deze commit bevat uitsluitend assets, het rapport en deze entry; `NavigationTabId`, de tabbalk, de landings, detail, sheets, Mijn Pleya en `TvDiscoveryLandingProvider` zijn niet aangeraakt. De bouw begint met een apart fase-1-plan tegen deze set. De HTML-bronnen van de mockups leven buiten de repository, zoals bij DEC-065; het rapport beschrijft hoe een beeld opnieuw gerenderd wordt. De getoonde titels en hun artwork zijn niet bindend en dienen uitsluitend als interne designreferentie. Een latere merge van `claude/netflix-redesign-b4x21v` naar `main` mag deze entry niet hernummeren: DEC-090 is op beide branches vrij gehouden.
<a id="dec-107"></a>

## DEC-107: Een waarderij van het spelerpaneel wordt eerst aangeklikt, en pas dan stappen links en rechts

**Date:** 2026-09-06
**Status:** accepted
**Context:** PLR5 in `docs/tvos-fysieke-correctieronde.md`. Michel op 6 september, op een fysieke Apple TV met build 264: vanaf Beeldverhouding kom je de linkerkolom niet uit zonder de beeldverhouding te veranderen. Dat klopt met de code. `TvPanelRow` geeft `onStepLeft` en `onStepRight` door aan `FocusableWrapper`, en die consumeert LEFT en RIGHT zodra er een callback hangt; `clampedSteps` levert alleen aan de uiteinden van de waardenlijst `null`, zodat de toets daar valt en de traversal de kolom mag verlaten. Staat de waarde in het midden, dan bestaat er geen weg naar de rechterkolom die de waarde ongemoeid laat. De linkerkolom van het tabblad Video heeft vijf zulke rijen, en drie ervan (beeldverhouding, zoom, sfeerverlichting) staan standaard midden in hun lijst. Michels voorstel is een rij die je eerst aanklikt: binnen die stand verstellen LEFT en RIGHT de waarde, daarbuiten navigeren ze tussen de kolommen. Dat is een ander interactiemodel dan punt (4) van [DEC-101](#dec-101), waarvan de voetregel letterlijk "Links en rechts stappen een waarde" belooft, dus het gaat als besluit en niet als stille correctie.

**Decision:** (1) **Een waarderij heeft twee standen.** In rust is een gefocuste waarderij een gewone rij: LEFT en RIGHT bereiken hem niet, de traversal krijgt ze, en de ring kan de kolom verlaten waar de waarde ook staat. Aangeklikt stapt LEFT de waarde omlaag en RIGHT omhoog, met dezelfde klem aan de uiteinden die `clampedSteps` nu al oplevert: aan het eind gebeurt er niets, de ring verlaat de rij niet. Alleen rijen met `onStepLeft` of `onStepRight` kennen deze stand; chevronrijen en schakelaars veranderen niet. (2) **Select wisselt de stand.** Select op een waarderij in rust klikt hem aan; Select op een aangeklikte rij laat hem los. Daarmee vervalt het huidige "Select cyclet vooruit" van DEC-101 (4) voor waarderijen: één toets kan niet allebei. Wie een lijst wil doorlopen doet dat met RIGHT, dat aan het eind stopt in plaats van rond te lopen; dat is een gedragswijziging en hij staat hier expliciet zodat hij niet later als bug terugkomt. (3) **Er zijn drie uitgangen, want een stand waar je in vast kunt komen te zitten is precies de klasse fout waar PLR6 over gaat.** Select laat los, Menu laat los, en UP of DOWN laat los én verplaatst de ring in één druk. Menu sluit het paneel alleen wanneer geen enkele rij is aangeklikt; dat is dezelfde laagsgewijze Menu die DEC-101 (3) voor subweergaven vastlegt, nu met een derde laag erboven. **Dit is de zwakke plek van dit voorstel** en de reden dat het naast PLR6 ligt: het maakt de weg naar buiten één druk langer op precies het oppervlak dat op hardware al niet te verlaten was. (4) **De stand is zichtbaar.** Een aangeklikte rij toont pijlen links en rechts van zijn waarde; in rust staan die er niet. Zonder dat verschil is de rij een `SegmentedButton` in `monoTheme`: de stand werkt en je ziet hem niet ([DEC-053](#dec-053)). (5) **De voetregel vertelt welke stand geldt.** In rust: "Choosing applies right away · Select opens a value row · Menu closes the panel". Aangeklikt: "Left and right step the value · Select or Menu is done". `hintBack` van een subweergave verandert niet. De Engelse basislocale krijgt daarvoor één nieuwe sleutel, `videoControls.tvPanel.hintValueRow`, en `hint` wordt herschreven; de veertien vertalingen vallen tot ze bijgewerkt zijn terug op het Engels, zoals `slang` dat altijd doet. (6) **De stand is per paneel, niet per rij.** Hoogstens één rij tegelijk is aangeklikt; een rij die de focus verliest laat automatisch los, zodat er geen aangeklikte rij buiten beeld achterblijft.

**Consequences:** `TvPanelRow` krijgt de stand en gaat van stateless naar stateful, of de stand komt bij `_TvInfoPanelState` te liggen met de gefocuste node als sleutel; dat laatste past beter bij (6) en houdt de rij dom. `FocusableWrapper` mag LEFT en RIGHT alleen nog consumeren wanneer de rij aangeklikt is, dus `onNavigateLeft` en `onNavigateRight` worden voorwaardelijk doorgegeven in plaats van vast. Het aanklikken en het loslaten moeten allebei `SelectKeyUpSuppressor.suppressSelectUntilKeyUp()` wapenen: op tvOS levert de engine KeyDown en KeyUp in één callback, en zonder wapening klikt één druk de rij aan en meteen weer los. De bestaande test `a value row clamps at its ends so the ring can leave the column (PNL2)` verandert van betekenis en moet worden gesplitst: één test dat een rij in rust LEFT laat vallen zodat de ring de kolom verlaat, en één dat een aangeklikte rij aan zijn uiteinde niets doet én de ring vasthoudt. De negatieve controle is de melding zelf: met de focus op Beeldverhouding, midden in zijn lijst, moet RIGHT de rechterkolom bereiken zonder dat de beeldverhouding verandert. Die test is rood op de huidige code. Elke waarderij van de drie tabbladen wordt geraakt (beeldverhouding, zoom, sfeerverlichting, afspeelsnelheid, volumeversterking, prioriteit, tekstgrootte, achtergrond), plus de subweergave voor synchronisatie, waarvan de eigen voetregel `syncStepHint` al een ander model beschrijft en die daarom buiten dit besluit blijft. DEC-101 (4) wordt door dit besluit vervangen voor waarderijen; de rest van DEC-101 blijft staan. Goedgekeurd door Michel op 6 september 2026: "Akkoord, zo bouwen". **Gebouwd op 6 september 2026** in `08814bac`. Eén afwijking van de tekst hierboven is bij de bouw gebleken en is doorgevoerd: het wapenen van `SelectKeyUpSuppressor` bij het aanklikken en loslaten is er niet gekomen, want `handleOneShotSelect` voert Select al uit op de KeyDown en consumeert de KeyUp, dus één druk klikt één keer; een tweede suppressor wapenen zou juist de vastgepinde onderdrukking opleveren waar `handleBackKeyAction` voor waarschuwt. Toegevoegd is `entersOnSelect`, de opt-out die de synchronisatie-subweergave gebruikt: één rij op een eigen pagina, geen kolom om te verlaten, en `syncStepHint` belooft een directe stap. De cyclus-callbacks en `stepValue` zijn met de cyclus mee verdwenen; `clampedSteps` en `stepValueClamped` blijven, nu als klem binnen een aangeklikte rij in plaats van als uitweg uit de kolom.

<a id="dec-108"></a>

## DEC-108: Kijklijst, Aanvragen en Zoeken krijgen de catalogustaal, en Alle aanvragen wordt een raster

**Date:** 2026-09-07
**Status:** accepted
**Context:** Michel meldde op 7 september drie dingen die op hetzelfde neerkomen: de filtering van Alle films en Alle series moet ook op de andere lijstvensters komen, de resterende goldens moeten uitgewerkt, en op de aanvragen- en zoekvensters zijn de items veel groter dan elders. Dat laatste heeft drie oorzaken naast elkaar en staat als CAT11 in `docs/tvos-fysieke-correctieronde.md`: zoeken tekent zijn resultaten op TV met `TvDiscoveryRail` en dus in de brede 16:9-tegels van de Home-feed (`search_screen.dart:810`), de Seerr-rasters rekenen hun kolommen uit met `MediaGridGeometry.resolve` en de dichtheidsschuif (`seerr_grid_sliver.dart:45`) in plaats van met `TvCatalogGrid.forWidth`, en `SeerrRequestRow` gebruikt een miniatuur van 44 tot 72 pixels op diezelfde schuif (`seerr_request_row.dart:55`) zonder de TV-schaal ooit te lezen. De mockups die deze drie schermen dekten (13, 14 en 15 uit `approved-2026-09-03/`) zijn van vóór [DEC-093](#dec-093), dat zelf al opschreef dat mockup 14 erop achterloopt. Michel koos vooraf dat de filters alleen visueel gelijkgetrokken worden en dat elk scherm zijn eigen filtermodel houdt: `UnifiedCatalogFilterSelection` is vastgeklonken aan het catalogusdomein (`CatalogLibrary`, en `UnifiedCatalogs.forKind` gooit voor alles buiten movie en show), dus kijklijst en aanvragen kunnen hem niet overnemen. Mockup 34 tot en met 36 zijn op 7 september voorgedragen en goedgekeurd; het manifest met de hashes staat in [`tvos-redesign-34-36-approved.md`](tvos-redesign-34-36-approved.md).
**Decision:** (1) **Kijklijst, Aanvragen en Zoeken tekenen in de catalogustaal.** Kaart 281 bij 422 op de rasterinset, dezelfde titel- en metaregel, en de CAT5-rail links met zijn dichte en open stand. Dat vervangt op die drie schermen `MediaGridGeometry`, de dichtheidsschuif en de brede feedtegel. (2) **Elk scherm houdt zijn eigen filtermodel** en leent alleen de presentatie. De kijklijst krijgt Soort, Beschikbaarheid en Sortering, en **geen Bronnen**: een kijklijstitem is één identiteit over alle servers heen (hoofdstuk 20), dus daar valt niets te kiezen. Aanvragen krijgen Soort, Genre uit de TMDB-lijst en Status, en ook geen Bronnen, want een aanvraag heeft nog geen bron. `TvCatalogFilterRailRow` draagt dat al zonder catalogusbegrip in zijn API. (3) **Alle aanvragen wordt een raster met de status als capsule op de kaart** (mockup 35 C1), niet de lijst van 35 C2. Bij de 389 aanvragen op het toestel toont C1 er twaalf per scherm tegen vijf, C2 zou een tweede kaarttaal in stand houden terwijl de melding juist over die afwijking ging, en het argument vóór een lijst — een rij die zijn eigen goedkeur- en afwijsknoppen draagt — telt op TV niet, want acties lopen daar via het unified contextmenu (PB-5). De prijs is de datum naast de aanvrager, die op 281 breed niet past, en die is bewust opgegeven. De aanvraagstatus blijft Seerr-state (PB-3). (4) **De statuskeuze wordt een subweergave van de rail** met de aantallen erbij, in plaats van de segmented tabbalk die als TOK3 in het register staat en op TV nergens anders voorkomt. Menu of LEFT gaat één laag terug, zoals in het spelerpaneel ([DEC-101](#dec-101) punt 3). (5) **SEARCH1 is gesloten:** de sectiekop op Zoeken heet "Films" met het aantal ernaast, en is een kop en geen railtitel, dus hij beweegt niet mee met de focus. (6) **`--focus-headroom` is een tokengrootheid in het mockupsysteem.** Een gefocuste kaart schaalt om zijn onderrand, dus de ring reikt 33 pixels boven de rustdoos; elke band waarin een kaart focus kan hebben reserveert dat. Het is dezelfde grootheid als `TvCatalogGrid.focusHeadroom` in `scrollPadding`, en beeld en code zeggen daarmee hetzelfde.
**Consequences:** MOC-13, MOC-14 en MOC-15 wijzen naar de nieuwe beelden; wat mockup 13, 14 en 15 over deze drie schermen zeiden vervalt, de rest van de 09-25-set blijft staan. `35-aanvragen-c2.png` blijft in de map als vastlegging van de afweging, zoals mockup 26 dat doet voor het afgewezen bibliotheekcontract; er wordt niet tegen gebouwd. Bibliotheken zit bewust niet in deze set: mockup 27 dekt bronbeheer in vijf standen, is goedgekeurd onder [DEC-092](#dec-092), en state D tekent het openen in de catalogus al mét de CAT5-rail, dus daar ontbreekt geen ontwerp maar een bouwronde, en die staat als LIB7. De bouw is een eigen ronde met eigen bewijs: per scherm reproduceren, root cause bij de gedeelde eigenaar, een negatieve controle die aantoonbaar rood was, gerichte tests, en een Verify-scenario. `WL2` (kijklijst) en `REQ1` (aanvragen) staan al als open Verify-dekking in het register en worden daarmee gesloten. Wat open blijft en niet stilzwijgend meegenomen mag worden: de kijklijst betaalt voor het filter Beschikbaar een volledige ronde langs alle servers (`watchlist_screen.dart:120`), en dat bestaande gedrag bepaalt wat de rail daar mag beloven.

<a id="dec-109"></a>

## DEC-109: De volledige synopsis krijgt een focusbare "Meer lezen"-actie die alleen bij echte overflow bestaat

**Date:** 2026-09-07
**Status:** accepted
**Context:** Twee fysieke meldingen op filmdetail en seriedetail: de synopsis wordt op een gemeten
viewport (1037,84 x 583,78 logisch, root 1920x1080, devicePixelRatio 2,0, DEC-028-schaal 1,85)
afgekapt zonder dat hij te openen is, en de pagina voelt opgeblazen omdat de resterende 54% van
het scherm onder de informatiegroep leeg blijft als er geen hubs zijn. Gemeten met de echte
`MediaDetailScreen` op die viewport: titel 75,5 referentie-px tegen mockup 64, synopsis 25,5
tegen mockup 23 (hoofdstuk 8.3 staat 22-24 toe), actierij 72,3 tegen mockup 60. Herleid naar het
canonieke 1920x1080-canvas draait het om: 56, 18 en 46 zijn daar te klein. `detailScale` leest de
contentbox (`media_detail_screen.dart:3917`) in plaats van `TvDisplayMetrics` zoals INV-1
voorschrijft, en dat is OVR1a (SYS-3a) op een tweede oppervlak. Noch mockup 09, noch mockup 10
heeft een affordance om de volledige synopsis te lezen; mockup 37 A tot en met D, goedgekeurd in
[`tvos-redesign-37-approved.md`](tvos-redesign-37-approved.md), legt die vast en corrigeert
daarnaast de regelklem (vier regels in 09 tegen drie die hoofdstuk 8.3 toestaat) en de onderrand
(09 en 10 eindigen circa zes pixels van de rand tegen `bottomSafeInset` 81 uit
[DEC-087](#dec-087) in). 37 volgt daarbij de herotaal van [DEC-095](#dec-095) en mockup 30
(Inter 56 in zinsvorm, puntgescheiden metadata, schermvullende backdrop), niet de letterlijke
ArchivoBlack-taal van 09 en 10, want de draaiende app tekent Home al in de nieuwe taal.
**Decision:** De synopsis blijft een compacte tekst van maximaal drie regels op TV. Zodra de tekst
op de gerenderde breedte echt afkapt, verschijnt een focusbare "Meer lezen"-actie in de taal van
`TvViewAllAction` (geen los tekstlinkje) die een scrollbaar paneel opent via
`OverlaySheetController.showAdaptive` met `OverlaySheetPresentation.panel` en
`restoreLauncherFocus: true`, hergebruikt van de bestaande sheet op deze pagina
(`media_detail_screen.dart:1645`) en zonder een tweede `OverlaySheetHost` (INV-1). Scrollen met
pijltjes zonder focusbare regels volgt het patroon uit `logs_screen.dart` (`_scroll`,
toetsafhandeling). Rustfocus blijft op de primaire afspeelactie; de "Meer lezen"-actie staat als
eigen focusstop tussen de synopsis en de actierij, en bestaat alleen bij echte overflow, zodat er
zonder overflow geen lege focuspositie ontstaat. UP vanaf de actierij bereikt de actie, nogmaals
UP de topnav, DOWN keert terug naar de actierij, SELECT opent het paneel, Menu sluit het en
herstelt focus exact op de actie.
`hideSpoilers` blijft in het paneel gelden. Het paneel gebruikt de bestaande i18n-sleutel
`discover.overview` als titel; alleen het actielabel is een nieuwe sleutel. Mobiel en desktop
behouden `CollapsibleText` en krijgen geen paneel. MOC-09 en MOC-10 dekken de rest van de
compositie: gedeelde TV-detailprimitives waar film en serie dezelfde regels hebben, gescheiden
geometrie waar 37 A en 37 C verschillen (serie heeft geen "Vanaf het begin"), en voor 10 de
horizontale seizoenchips met één actieve afleveringenrail uit PB-4.
**Consequences:** De Verify-fixture (`pleya_verify/fixture_server`, `addItem` in
`lib/src/pleya_fake_server.dart:209-231`) heeft geen synopsisveld en het bevroren `/v1`-protocol
ook niet, dus de fixtureroute kan de overflow-melding principieel niet tonen; deterministisch
bewijs voor de synopsis komt uit widgettests, visueel bewijs uit de simulator op de demoserver.
VER5 (geen Verify-scenario bereikt de TV-detailpagina) sluit als onderdeel van deze bouwronde.
In 37 C valt de synopsis van de gefocuste aflevering onder de schermrand; dat moet in beeld komen
zodra de rail focus krijgt en meescrolt, en is gedrag dat bij de bouw van MOC-10 hoort, geen
nieuwe mockup.

<a id="dec-110"></a>

## DEC-110: De twee open Home-details uit de iOS-audit worden gesloten

**Date:** 2026-09-11
**Status:** accepted

**Context:** [DEC-090](#dec-090) liet twee details op de Home-comp bewust open, vastgelegd in
paragraaf 10 van [ios-unified-2026-audit.md](ios-unified-2026-audit.md): de secundaire hero-CTA
(`+ Mijn lijst` in de comp tegenover `Meer info` in het TV-contract) en de carouselindicator (vijf
permanente dots in de comp tegenover de tijdelijke segmentindicator uit hoofdstuk 9.6 van
`tvos-unified-experience.md`). Beide staan sinds fase 1 als placeholder in de code, met een
commentaar dat expliciet zegt dat het geen ontwerpbeslissing is
(`mobile_hero_actions.dart:20-25`, `mobile_hero_indicator.dart:25-30`). Michel is akkoord gegaan
met de aanbeveling om beide te sluiten in lijn met de al vastgelegde Unified-taal, in plaats van
een aparte mobiele uitzondering te laten bestaan.

**Decision:** De secundaire hero-CTA is `Meer info`, zoals het TV-contract al gebruikt.
`mobileHeroSecondaryActionDefault` blijft op `HeroSecondaryAction.moreInfo` staan, en dat is vanaf
nu de bevroren keuze en geen placeholder meer. De carouselindicator wordt de tijdelijke
segmentindicator: `mobileHeroIndicatorStyleDefault` gaat van `HeroIndicatorStyle.persistentDots`
naar `HeroIndicatorStyle.transientSegment`. Er komen geen permanente dots op iOS. Paragraaf 10 van
de audit blijft bevroren en staat er als geschiedenis; deze entry is de sluiting ervan, niet een
herschrijving. Het bouwwerk (de constante omzetten, de widgettest die de default vastlegt) is
IOS-HOME-AB in [ios-unified-implementation-register.md](ios-unified-implementation-register.md).

**Consequences:** Er is geen mobiele uitzondering meer op de indicatortaal van hoofdstuk 9.6.
Resterend werk op Home valt daarmee samen met de rest van het functionele en visuele sluitwerk uit
[unified-2026-closure.md](unified-2026-closure.md).

<a id="dec-111"></a>

## DEC-111: Loudness speelt op elk platform dezelfde programmaketen, en Android bewijst dat in de tijd

**Date:** 2026-09-11
**Status:** accepted

**Context:** Pleya Unified Loudness Engine (plan `pleya-unified-loudness-engine`, fasen B1 t/m C3)
vervangt de losse normalisatie per engine: `loudnorm` op mpv, `audiofx` op Android. Die twee
landden ongeveer 8 dB uit elkaar. De proef in `scripts/loudness/` rendert elf fixtures met vaste
seeds door vijf kandidaatketens en meet het resultaat met `measure.sh`, een ebur128-meter die los
staat van de keten die hij beoordeelt. Een review van C3 vond dat de Android-compressor dezelfde
eindtoestand haalde als `ffmpeg acompressor`, maar in een ander tempo: 5 ms na een sprong +2,29 dB
tegen +0,39 dB, 200 ms na het loslaten -4,21 dB tegen 0,00 dB. Een I/TP/LRA-vergelijking zag dat
niet, omdat die alleen het gemiddelde meet.

**Decision:**
(1) **Programmaketen.** Een titel met loudnessbewijs krijgt één vaste gain, gepland in
`loudness_planner.dart` naar -22 LUFS, begrensd op -30 en +12 dB, met hooguit 6 dB belasting op een
true-peak-limiter op -2 dBTP. Daarna volgt optioneel de compressor van "harde geluiden dempen", en
dan de limiter. Op mpv is dat `volume`, `acompressor=threshold=-18dB:ratio=8:attack=5:release=250`
en `alimiter` op 192 kHz (kandidaat A4x). Op Android draait `LoudnessDsp.kt` hetzelfde in Kotlin.
Target, gain policy, compressorsemantiek en peak-contract zijn op dit pad gelijk tussen de engines.
Dat is een eis, geen streven.
(2) **Compressortijden volgen FFmpeg.** De coëfficiënt voor attack en release is
`min(1, 4000 / (ms * sampleRate))`, de formule uit `af_sidechaincompress.c`, en niet
`1 - exp(-1 / tau)`. De stap is daarmee vier keer zo groot als bij een klassieke eenpolige
tijdconstante, en daar zat het verschil uit de review.
(3) **De D-regel bewijst de dynamiek.** `prove.sh --android` vergelijkt de `drc`-fixture (zachte
dialoog, 1 s op +20 dB, weer zacht) in vensters van 10 ms met de ffmpeg-render van kandidaat D. De
Android-output wordt eerst terug geschoven met de limiterlatentie die de test wegschrijft (251
frames op 48 kHz). De tolerantie is 0,5 dB per venster. Gemeten spreiding met de fix: max 0,10 dB,
op de sprong in 0,08 en op het loslaten 0,08. Met de oude coëfficiënten werd het 2,18 dB op de
attack en 6,26 dB op de release, en de regel faalde. Wie de compressor aanraakt, draait
`fixtures.sh`, de Gradle-test en `prove.sh --android`.
(4) **Realtime is een benadering.** Zonder bewijs schat Android met een K-gewogen kortetermijnmeter
(3 s, +0,5 en -1 dB/s, bevroren in stilte en na een sprong van 8 LU) en mpv gebruikt `loudnorm`.
Die paden mogen per engine verschillen, zolang de productbelofte gelijk blijft: rustig bijsturen
naar -22, nooit boven het plafond. De status meldt dit pad als `estimated`.
(5) **Harde geluiden dempen werkt ook zonder volume gelijkmaken.** Op Android zet `reduce=true` de
PCM-keten aan, ook bij `level=false`. Tunneling en encoded passthrough vallen dan af. Een
geforceerde passthrough schort de verwerking op, en de melding `audioNormalizationSuspended` zegt
nu "audioverwerking staat uit" in plaats van alleen "volume gelijkmaken". Dit vervangt het deel van
[DEC-101](#dec-101) dat de rij "harde geluiden" dimde zonder gelijkmaken; de `active`-parameter van
`_loudnessRow` is weg. [DEC-013](#dec-013) blijft: passthrough wint.
(6) **Positieve gain vraagt true peak.** Een bron zonder betrouwbare true peak mag negatieve gain
krijgen, maar positieve gain wordt op 0 dB begrensd, met de reden in plan en status. Een verzonnen
TP is niet toegestaan. De limiter blijft een vangnet, geen vervanging. De regel staat gelijk in
`planProgrammeGain`, `LoudnessDsp.planGainDb` en `plan()` in `prove.sh`; `measure.sh` meldt een
ontbrekende true peak als `TP=nan`, en `plan()` leest dat als ontbrekend. De reden is een eigen veld op
het plan, `AudioLoudness.gainLimit`: `missingTruePeak` voor deze cap, `truePeakLoad` wanneer een
bekende true peak de gain inperkt, anders `none`. De diagnoseregel toont hem als `limit=`; de
Android-wire krijgt hem niet, want de keten leest alleen de gain.
(7) **Bewijs hoort bij één titel.** Bewijs en de programmagain die eruit volgt gelden voor één
logisch media-item. Ze vervallen voordat een ander item speelt, of daarvoor nu een nieuwe player komt
of dezelfde player in place wordt hergebruikt. De grens is `AudioOutputCoordinator.beginTitle`: die
wist het bewijs en zet de onthouden track-id terug, zodat het eerste track-event van het nieuwe item
de lookup opnieuw doet, ook als die track weer `"1"` heet. Het scherm roept hem aan bij de eerste
open, vóór `setAudioNormalization`, want die plant meteen en de lookup komt pas na loadfile; een wis
in `player.open()` kwam dus te laat. In `_reloadMediaInPlace` gebeurt het alleen bij `isItemChange`:
volgende of vorige aflevering en een itemwissel in Watch Together. Een heropening van hetzelfde item,
zoals de transcode-herstart of een audio- of ondertitelwissel, houdt zijn bewijs. Een versiewissel
valt nu ook buiten de grens, terwijl een andere versie een ander bestand met een eigen meting is; of
die een eigen grens krijgt wordt vóór E1 beslist.
`test/mpv/player_open_test.dart` laat zien dat B nooit de gain van A krijgt,
`test/services/audio_output_coordinator_test.dart` dat B met dezelfde track-id opnieuw wordt opgezocht
en dat een heropening zonder titelgrens het bewijs laat staan.

Drie bewuste afwijkingen van het oorspronkelijke plan, elk gemeten:
- De decodebasis is `pcm-native-tl31-drc0`. mpv decodeert AC-3 met `ad-lavc-ac3drc` 0, de ffmpeg-cli
  met `drc_scale` 1. De server meet daarom met `-drc_scale 0`.
- De compressor staat op -18 dB en niet op -38 dB. Achter een vaste gain naar -22 zakten de fixtures
  met -38 dB naar -39 LUFS.
- De limiter werkt op true peak (4x oversampled), niet op sample peak. Een sample-peak-limiter liet
  op de ISP-fixture +1,6 dBTP door; A4x houdt die op -2,0 dBTP, Android op -1,9.

**Fasering van het bewijs.** C3 en C4 bouwen en bewijzen het mechanisme: planner, keten en DSP.
Productiebewijs bestaat nog niet. `AudioOutputCoordinator.loudnessLookup` wordt nergens gezet, dus
tot E1 komt runtime altijd uit op realtime (`estimated`). E1 is de eerste fase die de lookup aan een
bewijsbron koppelt, en wacht daarvoor op het serverveld (D5). Dat de lookup nu leeg is, is geen
regressie. De titelwisseltest uit (7) bewijst alvast dat oud bewijs niet kan lekken zodra E1 dit pad
aanzet.

**Consequences:** Android en mpv landen op dezelfde fixtures binnen 0,1 LU van elkaar, en voor het
eerst is ook het verloop in de tijd getoetst. Open staan: een benchmark op de playback-thread voor
stereo, 5.1 en 7.1 op 48 kHz vóór de hardwareacceptatie (een operation count telt niet), daarna
pas `log10` alleen in `status()` en gecachte `dbToLin`, mits de fixtures binnen tolerantie blijven.
`stepRealtimeGain` mag na een verlopen hold geen verouderd target weer geldig maken; de test
daarvoor is geluid, stilte langer dan de hold, en weer geluid. De processor voegt ongeveer 5,5 ms
toe zonder compensatie en heeft geen tail-drain. Zonder bewijs klinkt Android ongeveer 8 dB zachter
dan met `audiofx`, en een zachte titel heeft tot een halve minuut nodig om op niveau te komen. Geen
van deze punten is op hardware gemeten.
## DEC-112: Personen in zoeken zijn een `MediaItem`, geen nieuw `MediaKind`

**Date:** 2026-09-11
**Status:** accepted

**Context:** I4 (iOS Zoeken, [unified-2026-closure.md](unified-2026-closure.md) §5) loste SRCH-2 op:
`UnifiedSearchProjection.people` bestond al als veld maar werd door geen enkele backend-client
gevuld, dus de people-sectie was altijd leeg (ook op TV, waar de rij er al stond maar dood was).
Voor het bouwen van een echte persoonresultaat moest gekozen worden hoe een persoon in het
resultaatmodel past: een nieuw `MediaKind`, een apart model naast `MediaItem`, of hergebruik van
`MediaItem` zelf. Michel koos tijdens de preflight expliciet voor bouwen binnen I4 in plaats van
uitstellen, met de aantekening dat live-serververificatie tegen een echte Plex-server in de
ontwikkelomgeving niet mogelijk was.

**Decision:** Een persoon-hit is een `MediaItem` met `kind: MediaKind.unknown` en alleen
id/title/thumbPath/serverId/serverName/backend gevuld. Er komt geen nieuw `MediaKind.person` en
geen apart model. De `people`-sectie van `UnifiedSearchProjection` is zelf al de
typediscriminator: activatie routeert op basis van *waar* het item vandaan komt (de people-lijst),
niet op een veld van het item. Backend-kant: nieuwe `PersonSearchClient`-capability
(`lib/media/media_server_client.dart`), Plex via `/hubs/search` (actor-hub, `Directory[]` met
fallback op `Metadata[]`), Jellyfin via `/Persons`, gefanout in
`data_aggregation_service.dart:searchAcrossServers` naast de bestaande item-search.

**Consequences:** Geen migratie van bestaande `MediaKind`-switches nodig, en TV's al bestaande
people-rij (`tv_search_view_test.dart`) hoeft niet aangepast te worden aan een nieuw kindtype. Hij
riep voorheen `_openConcrete` aan op een altijd-lege lijst en is nu gekoppeld aan `_openPerson`. Het
Jellyfin-pad is 2026-09-11 live geverifieerd tegen de Pleya Demo-server in de iOS-simulator: zoeken
op een acteursnaam uit de cast van een echte titel levert de PERSONEN-sectie op en `_openPerson`
opent `ActorMediaScreen` met de juiste titel. Het Plex-pad (`/hubs/search`) blijft ongeverifieerd
tegen een echte server: de aanname over de hub-key en de `Directory`/`Metadata`-vorm is alleen
onderbouwd met publieke API-kennis en de interne consistentie van hoe deze app al andere
Plex-tag-objecten leest (zie `lib/services/plex_client.dart`, nieuwe `searchPeople`). Faalt de
aanname, dan blijft de people-sectie op Plex stil leeg (gewrapt in try/catch), zonder crash maar ook
zonder resultaat: dit is de eerstvolgende falsificatie voor wie een Plex-server met cast-metadata
beschikbaar heeft.

## DEC-113: I7-child 18 (Mijn Pleya volledig) hergebruikt TV's tiletaxonomie en laat "Nieuw voor jou" weg

**Date:** 2026-09-12
**Status:** accepted

**Context:** Rij 8 (I7 Mijn Pleya, [unified-2026-closure.md](unified-2026-closure.md) §5) startte met
child 18, `my_pleya_screen.dart`. Northstar 18 (`18-mijn-pleya-volledig.png`) groepeert de secties in
drie blokken: een kaartrij "Mijn content" (Mijn lijst, Aanvragen, Downloads), een kaartrij
"Bibliotheken en bronnen" (Bibliotheken, Servers, Activiteit) en een lijst "Pleya" (Nieuw voor jou,
Samen kijken, Instellingen, Over Pleya). TV loste exact dezelfde taxonomie al op in
`buildTvMyPleyaGroups` (`tv_my_pleya_screen.dart`): welke tegel bestaat, met welk icoon, welke titel
en subtitel uit `t.tvMyPleya.*`, en de regel dat een teller van 0 geen teller toont. TV's eigen
doc-comment zegt dat een opgeschaalde telefoonlijst geen 10-voet-oppervlak is. Dat gaat over de
*widget*, niet over de brondata.

**Decision:** `my_pleya_screen.dart` roept `buildTvMyPleyaGroups` rechtstreeks aan (import van
`tv/tv_my_pleya_screen.dart` en `tv/tv_my_pleya_sections.dart`) en herverdeelt de tegels zelf over de
drie mobiele groepen. Dat is een bewuste afwijking van TV's eigen groepindeling: Samen kijken zit op
TV in de kaartrij "Bibliotheken en bronnen", op mobiel als lijstrij in "Pleya", precies zoals
northstar 18 het laat zien. Er komt geen tweede tiletaxonomie naast de bestaande.

`buildTvMyPleyaGroups` kent geen `TvMyPleyaSection` voor "Nieuw voor jou": dat is child 13
(Meldingen), en het register zegt daarover letterlijk "bestaat niet". Er is geen enkele
gebeurtenis-bron, geen ongelezen-status, niets om de rode stip uit de mockup te voeden. De rij is
dus weggelaten in plaats van gebouwd met nepdata of een rij die nergens naartoe gaat. Dit is een
zichtbare afwijking van de bevroren northstar (DEC-090 vraagt daar een DEC om), vandaar dit besluit:
de rij komt terug zodra child 13 een echte databron oplevert.

Servers krijgt op mobiel een nieuwe `ServersScreen` (`lib/screens/servers_screen.dart`), dezelfde
wrap-aanpak als TV's `TvServersPage`: een kale `Scaffold`/`FocusedScrollScaffold` om de bestaande
`ConnectionsSection`, geen tweede serverbeheer-implementatie.

**Consequences:** Widgettests (`test/screens/my_pleya_screen_test.dart`) volgen de nieuwe indeling;
de losse "Profielen"-lijstrij verviel omdat de header-identiteit al dezelfde `ProfileSwitchScreen`
opent (northstar 18 toont ook geen aparte rij daarvoor). Geen ios-sim Verify-run tegen
`18-mijn-pleya-volledig.png` vastgelegd deze sessie: widgettests en `flutter analyze` zijn het enige
bewijs. Children 11, 12, 13, 14, 15, 19, 21 van I7 blijven ieder een eigen branch met eigen bewijs;
dit besluit dekt alleen 18's eigen scherm.

## DEC-114: I7-child 15 (Bibliotheken) krijgt een eigen mobiel scherm naast de gedeelde `LibrariesScreen`

**Date:** 2026-09-13
**Status:** accepted

**Context:** Preflight van het workitem (`docs/unified-2026-closure.md`§4) op de vier vragen:

1. *Eigenaar:* geen. `LibrariesScreen` (2081 regels, gedeeld door desktop/mobiel/TV) selecteert op de
   telefoon automatisch de eerste zichtbare bibliotheek (`_resolveLibraryKey`) en toont meteen de
   inhoud; er bestaat geen picker-landing zoals northstar 15
   (`docs/assets/ios-unified/northstar/15-bibliotheken.png`) toont. Wisselen gaat via de long-press
   `LibraryQuickPickerSheet`, een lijst met servergroepen, geen kaartraster met serverfilterchips en
   een "Recent toegevoegd"-rij.
2. *Bestaand contract:* `MediaLibrary` draagt geen itemtelling; `TvLibrariesScreen` (DEC-092) haalt
   die lazy op via één `fetchLibraryPagedContent(..., query: LibraryQuery(limit: 1))` per rij, nooit
   herhaald bij falen. `LibraryQuery.sort` (`addedAt` descending) is het bestaande contract voor
   "recent toegevoegd" binnen één bibliotheek. `openMobileMediaGroup` (I5, rij 08) is het bestaande
   activatiepad voor een `UnifiedMediaGroup` vanaf mobiel.
3. *Tests/Verify:* `tv_libraries_screen_test.dart` dekt TV's eigen vervanging; niets dekt een mobiele
   picker, want die bestond niet.
4. *Abstractie:* `TvLibrariesScreen` naast `LibrariesScreen` is precies het precedent dat hier past
   (DEC-092: platform-specifiek scherm naast het gedeelde scherm, dat ongewijzigd blijft dienen waar
   het al werkt). Er komt geen tweede management-sheet naast `LibrariesScreen`'s eigen
   `_LibraryManagementSheet`: "Bewerken" opent de al bestaande, zelfstandige
   `LibraryVisibilityScreen` (show/hide per bibliotheek), niet een nieuwe kopie.

**Decision:** Nieuw `lib/screens/libraries/mobile_libraries_screen.dart`
(`MobileLibrariesScreen`), bestemming voor `NavigationTabId.libraries` alleen op de telefoon
(`when _isPhone` in `main_screen.dart`, hetzelfde patroon als de Films/Series-landings). Tikken op
een kaart persisteert de selectie via `StorageService.saveSelectedLibraryKey` en pusht de bestaande
`LibrariesScreen`, zonder tweede rendering van bibliotheekinhoud. De "Recent toegevoegd"-rij bouwt per
item een single-source `UnifiedMediaGroup` rechtstreeks (`UnifiedMediaSource.fromItem` +
`CanonicalMediaIdentity.opaque()`), zonder de volle `groupUnifiedMediaSources`-resolver: die lost
cross-server dubbelingen op, en één bibliotheek heeft er per definitie maar één bron.

`DesktopSliverAppBar` met een expliciete `leading: BackButton` vervangt `CustomAppBar.onBackPressed`:
die laatste toont een terugknop alleen als de omringende route zelf kan poppen
(`DesktopTopBar`'s `canPop`-check), en dit scherm is een tabinhoud in `MainScreen`'s ene rootroute,
die nooit popt. `SearchScreen` liep tegen exact hetzelfde aan (I4) en loste het al zo op; dit volgt
dat precedent in plaats van een tweede oplossing te verzinnen.

**Consequences:** `_librariesKey` (`GlobalKey<State<LibrariesScreen>>` in `main_screen.dart`) is niet
gekoppeld aan `MobileLibrariesScreen`, dus de `FullRefreshable`/`LibraryLoadable`/`FocusableTab`-hooks
die op die key pattern-matchen worden op de telefoon stille no-ops zolang deze tab actief is
(desktop/TV ongewijzigd). Geen van die hooks is vandaag D-pad- of aanraakgestuurd op dit scherm zelf,
dus geen zichtbare regressie, maar een volgende sessie die een "ververs alles"-actie aan de telefoon
toevoegt moet dit scherm er expliciet bij betrekken. `MobileMediaRail`'s eigen "Alles weergeven"-label
(`t.common.viewAll`, "Alles weergeven") wijkt tekstueel af van de mockup's "Openen"; niet overschreven
omdat dat een wijziging in het gedeelde railwidget voor alle aanroepers zou zijn voor één woord.
Widgettests (`test/screens/libraries/mobile_libraries_screen_test.dart`) dekken het kaartraster, de
serverfilterchips, verborgen bibliotheken, "Bewerken", de terugknop en de tik-naar-`LibrariesScreen`
overdracht. Geen ios-sim Verify-run tegen `15-bibliotheken.png` vastgelegd deze sessie.

## DEC-115: I7-child 14 (Instellingen) promoveert "Ondertitel opmaak" naar een eigen tegel in plaats van de Taal-tegel te hernoemen, en bouwt geen 1080p-downloadkwaliteit

**Date:** 2026-09-13
**Status:** accepted

**Context:** Northstar 14 (`14-instellingen.png`) toont in de kaart "App en afspelen" vijf tegels,
waaronder één "Ondertitels" met subtitel "Stijl en standaardtaal". De bestaande
`LanguageSettingsScreen` (DEC-096/mockup 31A) is een strak gechoreografeerde pagina
(Globale voorkeur/Onthouden/Series-secties) die alleen taalvoorkeuren dekt, geen stijl. De
gebruiker koos, via `AskUserQuestion`, de aanbevolen optie om de bestaande "Taal en
ondertitels"-tegel naar "Ondertitels" te hernoemen. Bij het bouwen bleek een kale hernoeming
misleidend: de tegel dekt ook audio-tracktaal, niet alleen ondertitels, en `SubtitleStylingScreen`
(al bestaand, genest onder Afspelen) zou dan een snelkoppeling middenin DEC-096's bevroren layout
moeten krijgen om "Stijl" te dekken. Northstar 14 noemt ook een tegel "Downloads · kwaliteit 1080p";
die instelling bestaat nergens in de downloadpijplijn (`DownloadOperations`/drift-tabellen kennen
geen kwaliteitskeuze), net zoals DEC-113 al deed met "Nieuw voor jou" voor Meldingen.

**Decision:** De "Taal en ondertitels"-tegel blijft ongewijzigd getiteld en blijft linken naar
`LanguageSettingsScreen`. `SubtitleStylingScreen` wordt gepromoveerd van genest-onder-Afspelen naar
een eigen top-level tegel in de kaart "App en afspelen", naast de Taal-tegel. Functioneel dekt dat
paar dezelfde twee dingen die de mockup in één tegel noemt ("Stijl" en "standaardtaal"), alleen als
twee tegels in plaats van één: een zichtbare afwijking van northstar 14's letterlijke vijf tegels
(zes in de kaart), gekozen omdat een kale hernoeming een tegel zou opleveren die zijn eigen subtitel
niet dekt. De 1080p-downloadkwaliteit wordt niet gebouwd: er is geen databron om hem aan te koppelen,
en er komt geen losse instelling die nergens op werkt.

**Consequences:** `PlaybackSettingsScreen`'s kopregel "Ondertitels en configuratie" is hernoemd naar
`t.settings.advanced` ("Geavanceerd"), omdat er na het weghalen van de Ondertitel-opmaaktegel alleen
nog de mpv.conf-tegel onder staat. `SettingsScreen`'s zoekindex is uitgebreid met de nieuwe
top-level tegel. Komt er ooit een echte downloadkwaliteitsinstelling, dan is dit de plek om de
mockup-tegel alsnog te bouwen; tot die tijd blijft dit gat bewust openstaand, net als Meldingen'
"Nieuw voor jou" (DEC-113).

<a id="dec-116"></a>

## DEC-116: Film- en seriedetail openen met een ingeklapte topnav, en detail reserveert onder de shell geen eigen bovenmarge meer

**Date:** 2026-09-13
**Status:** accepted

**Context:** DET3 in `docs/tvos-fysieke-correctieronde.md`. Op House S8E5 in de tvOS-simulator kreeg
de informatieband van seriedetail 127 px, terwijl titel, metaregel, genres, actierij en bronregel
samen al 151 px vragen. Een extra synopsistier (`fb7ceefe`) helpt daar niet: de ruimte is op voordat
de tiers aan de beurt zijn. Er lopen twee bovenreserveringen over elkaar heen. De topnav-band neemt
~83 px (28 inset, 33 balk, 22 gap op 1080). Daaronder zet `_buildTvDetailScreen` nog
`spotlightTop`, 8% van de box en minstens 44 px, wat onder de shell ~80 px is. Die marge stamt uit
de tijd dat detail als volledige push het hele venster had en zelf de overscan moest bewaken.

PB-1 van `docs/tvos-redesign-implementatiecontract.md` legde vast dat de topnav zichtbaar blijft op
film- en seriedetail. Michel koos op 13 september expliciet voor een ingeklapte topnav op die twee
schermen, met de dubbele marge als deel van hetzelfde contract.

**Decision:** Een geneste TV-route draagt een `TvTopNavPresentation`. De default is `persistent`,
het gedrag van vóór dit besluit. Alleen de detailopener in `media_navigation_helper.dart` (film en
serie) vraagt `collapsible`; collectie, persoon, instellingen en de catalogus blijven persistent.

Onder een collapsible route bovenop de actieve bestemming:

- de route krijgt het hele venster als box, doordat de shell hem met dezelfde `-topBand`-uitloop
  positioneert die de Home-hero al gebruikt (DEC-095). De destination-roots eronder houden hun
  contentbox, dus openen en sluiten verschuift niets onder water;
- de topnav schuift weg zolang `isNavFocused` onwaar is, en schuift over het detail heen terug zodra
  de focus in de balk staat. De focusauthority (`SidebarFocusCoordinator`) is daarmee de enige bron:
  een ingeklapte balk kan geen focus hebben, en de box van de route verandert niet bij UP of DOWN;
- de shell publiceert via `MediaQuery.padding.top` welke bovenrand de route zelf moet respecteren:
  0 onder een persistente balk (die heeft de overscan al besteed), `TvTopNavLayout.topInset` onder
  een collapsible balk.

`_buildTvDetailScreen` leest onder `TvShellSurface` die padding als `spotlightTop`. Zonder shell
(goldens, losse widgettests, een push op de profielnavigator) blijft de oude 8%-formule staan.

UP, DOWN, LEFT/RIGHT in de balk en de back-keten lopen via de bestaande callbacks
(`onFocusNav`, `onNavigateDown`, `onFocusDestination`, `tvBackStep`); daar verandert niets aan.

**Consequences:** PB-1 is voor film- en seriedetail aangescherpt: de shell blijft eigenaar en de
topnav blijft bereikbaar, maar hij staat daar standaard ingeklapt. Een geopende balk ligt tijdelijk
over de bovenrand van het detail, zonder eigen achtergrond behalve een scrim voor leesbaarheid. Een
volgend scherm dat dit gedrag wil, kiest het bij de opener; de shell kent geen schermnamen.

## DEC-117: De volumeversterking is een gain-stage in de loudnessketen, niet mpv's softwarevolume

**Date:** 2026-09-20
**Status:** accepted

**Context:** AUD3 in `docs/tvos-fysieke-correctieronde.md`. Michel hoorde op een fysieke Apple TV
vals geluid met Volumeversterking aan en leverde log `5r9eo` van build 289. De versterking schreef
tot nu toe mpv's `volume` en `volume-max` (`TvAudioTab.applyVolumeBoost`, AUD1). Dat is een
softwaregain die mpv in `ao_post_process_data` toepast, ná elk filter inclusief de limiter, en hij
schaalt cubisch: de log rekent +50% voor als `ao_gain=3.375 (+10,57 dBFS)`, met een clipdrempel van
-10,57 dBFS terwijl `loudnorm` tevreden is op -2 dBTP. +200% is +28,6 dB. De versterking deelde
daarbij één instelling met het normale volume, dus een boost verzette ook de volumeschuif.

Dezelfde log legde een tweede ding bloot. MPVKit 1.0.26 levert veertien audiofilters en
`acompressor`, `alimiter` en `astats` zitten er geen van drieën bij; `nm -gU` op de tvos-, ios- en
macos-slice van `Libavfilter.xcframework` geeft alle drie de platformen dezelfde lijst. mpv weigert
een `af`-string in zijn geheel om één onbekend filter, dus elke `af`-schrijf in die log kwam terug
met -4 en liet `af=none` achter. De programmaketen van [DEC-111](#dec-111) en "harde geluiden
dempen" zijn daarmee op Apple nooit hoorbaar geweest, en het meetprotocol waar die log uit voortkomt
mat in werkelijkheid alleen 100% tegen 150%.

**Decision:**
(1) **De versterking is een stage van de keten.** `AudioLoudness.boostPercent` draagt hem, en hij
staat ná de vaste gain en de compressor en vóór de limiter: dat is waar de limiter hem nog ziet.
mpv's `volume-max` blijft op 100 en `volume` is het normale volume, niets anders.
(2) **De percentages zijn lineair.** 150% is 1,5x, +3,52 dB; 300% is +9,54 dB. De rij op TV en de
instelling op desktop houden hun stappen, maar ze betekenen nu wat ze zeggen. Cubisch was een
eigenschap van mpv's softvol, geen productkeuze.
(3) **In de realtime-keten verhoogt de versterking het `loudnorm`-doel** in plaats van er een
`volume`-stage achter te hangen. Single-pass `loudnorm` limiteert op `TP` nadat het `I` heeft
gehaald, dus een hoger `I` is een luider programma onder hetzelfde plafond; een stage erachter zou
juist voorbij de enige limiter in die keten staan. `I=-22` wordt `I=-18.48` bij +50%.
(4) **De versterking is audioverwerking.** `isEnabled` telt hem mee, dus de arbiter behandelt hem
als de rest van de keten: hij vraagt gedecodeerde PCM en een lopende bitstream schort hem op
([DEC-013](#dec-013)), met dezelfde melding.
(5) **Een geweigerde keten wordt niet stilzwijgend geslikt.** `PlayerNative.applyNormalization`
leest `af` terug en valt bij een lege terugmelding terug op de keten zonder `acompressor` en
`alimiter`, met een waarschuwing in de log. Dat is slechter geluid dan bedoeld, maar hoorbaar en
zichtbaar, in plaats van drie instellingen die samen uitvallen. De structurele oplossing is een
MPVKit met die filters erin; zolang die er niet is, is dit de vangrail.
(6) **Android krijgt dezelfde stage.** `LoudnessDsp.Params.boostDb` gaat over de wire en wordt in
`process()` tussen de compressor en de limiter toegepast. Dat sluit een tweede gat: ExoPlayer's
eigen volume is op 1,0 geklemd (`ExoPlayerCore.setVolume`), dus een versterking boven 100% kwam daar
nooit aan.

**Consequences:** AUD1 uit de correctieronde is hiermee vervangen; zijn test bewaakte precies het
gedrag dat hier verdwijnt en is herschreven. Een opgeslagen `volume` boven 100 uit de oude opzet
wordt bij het lezen op 100 geklemd, en de volumeschuif loopt niet langer tot 300% met een
100%-markering. De sleutel `max_volume` blijft, want de opgeslagen getallen betekenen nog hetzelfde;
alleen het Dart-symbool heet nu `volumeBoost`. Negatieve controle voor (1): met de boost ná de
limiter meet `theLimiterStillHoldsAboveTheBoost` een true peak van 2,37, +7,5 dBFS; ervóór blijft
hij onder -2 dBTP. Open: `scripts/loudness/prove.sh` rendert de ketens zonder versterking, dus de
gemeten proef dekt (1) en (3) nog niet, en de hoorbaarheid op de Apple TV is HARDWARE ONLY.

## DEC-117: Refreshtokenrotatie krijgt een respijtvenster voor een verloren antwoord

**Date:** 2026-08-24
**Status:** accepted

**Context:** `RotateRefreshToken` trok het oude token in vóór het antwoord de client bereikte, in dezelfde transactie die de opvolger uitgaf. Een antwoord dat verloren ging (timeout, achtergrondwissel, netwerkwissel) liet de client dus met het oude token achter, en de eerstvolgende poging was per definitie hergebruik: de reuse-detectie legde de hele keten om, voor elk apparaat tegelijk, want `auth_refresh_tokens` draagt bewust geen apparaatkolom tot PS-9. Log jv19q op build 242 liet het gevolg zien: "Sessie verlopen voor Zolder" na een rotatie die niemand had ingetrokken, met een volledige herlogin als enige uitweg. De app verdubbelde de kans door direct na elke login nóg een rotatie te doen.

**Decision:** Migratie 6 voegt `replaced_by` toe: elke geslaagde rotatie wijst naar zijn opvolger. Biedt een client een ingetrokken token aan waarvan de opvolger *nooit is gebruikt* en de rotatie korter dan `PLEYA_SERVER_REFRESH_GRACE_WINDOW` (default twee minuten) terug ligt, dan is dat de vingerafdruk van een verloren antwoord en geen aanval: wie het antwoord wél ontving zou de opvolger uitgeven. De nooit-geziene opvolger wordt ingetrokken en de aanvrager krijgt een verse rotatie (`RefreshReplayed`, met een eigen logregel zodat de frequentie meetbaar is). De server bewaart alleen hashes, dus de oorspronkelijke opvolger opnieuw uitgeven kán niet; vervangen is het enige dat de hash-only-opslag toelaat. Het venster rekt niet op: `revoked_at` blijft het moment van de oorspronkelijke rotatie. Alles daarbuiten — een gebruikte opvolger, een herhaling buiten het venster, of het aanbieden van een nooit-uitgeleverde opvolger zelf — blijft de bestaande ketenintrekking.

**Consequences:** Een verloren rotatie-antwoord herstelt zichzelf in plaats van een herlogin op elk apparaat te kosten. De aanvalsruimte die erbij komt is smal en benoemd: een dief van het oude token moet binnen twee minuten na de rotatie toeslaan én de echte client mag het antwoord dan net niet ontvangen hebben; daarbuiten verandert er niets aan de detectie. De bestaande api-test kon niet blijven staan zoals hij was, want het scenario dat hij als hergebruik bestempelde ís het verloren-antwoord-scenario; hij toetst nu beide kanten, inclusief dat het aanbieden van de vervangen opvolger de keten alsnog omlegt.

## DEC-147: De `background_downloader`-pin wijst naar een eigen spiegel van dezelfde commit, niet naar een nieuwe revisie

Voorheen DEC-118. De commit 2723ad72 en de squash van PR #55 (4f9c69f2) noemen dit besluit nog DEC-118. Dit besluit schoof op en niet het PS-5-besluit, omdat acht ankerlinks en de lopende PS-5-stukken het serverbesluit onder dat nummer aanhalen; zie "Hernummering van de dubbele DEC-118 en DEC-119" verderop.

**Date:** 2026-09-22
**Status:** accepted

**Context:** `edde746/background_downloader` heeft zijn `main` op 17 september 2026 gerebased
(`1bcc9978 fix: post-rebase merge corrections`). Daarmee werd `b4d36f88`, de revisie waar
`pubspec.yaml` op pinde, vanaf geen enkele branch of tag meer bereikbaar. Pub haalt geadverteerde
refs op en doet daarna `rev-parse`; een losse `git fetch <sha>` slaagt nog wel, maar pub gebruikt
die route niet. Vanaf 19 september, toen een losse pubspec-wijziging de `actions/cache`-sleutel
brak en de warme pub-cache in CI verviel, faalde daardoor elke Flutter-job op
`Could not find a file named "pubspec.yaml"`: Code Analysis, Unit Tests, Dependency Validation,
Verify - macOS + iOS simulator en de wekelijkse Dependency health. Die laatste stierf op dezelfde
regel en kwam dus niet eens toe aan zijn eigen fork-rapport.

Meepinnen met de rebase kan niet zonder een tweede beslissing: elke revisie op de `main` van die
fork eist inmiddels Flutter >= 3.47.0, terwijl `.fvmrc` 3.44.0 pint, en het is bovendien een sprong
van 9.5.4 naar 9.6.2 (153 bestanden, ruim 17.000 regels, nieuwe transfer-widgets en mTLS). De
branches die 3.24.0 nog toestaan (`V8`, `dev`) dragen de patches van de fork niet: `V8` staat op
V8.9.5 van maart 2025.

**Decision:** De commit blijft ongewijzigd en wordt bereikbaar gemaakt onder eigen beheer.
`michelknoop21/background_downloader` is een GitHub-fork van `edde746/background_downloader` met
precies één extra ref: de lichte tag `pleya-pin-b4d36f88` op `b4d36f88`. In `pubspec.yaml` en
`pubspec.lock` verandert alleen de `url`; `ref` en `resolved-ref` blijven de volle SHA.

**Consequences:** De opgeloste code is dezelfde: een koude `flutter pub get --enforce-lockfile`
geeft exit 0 met een ongewijzigde `resolved-ref`, en een `diff -r` van de oude en de nieuwe
uitgecheckte boom verschilt alleen in Xcode's lokale `xcuserdata`. Wat beschermt is de SHA en niet
de tag: wordt de tag verplaatst, dan faalt pub luid op `bad object` in plaats van stil andere code
te trekken. Wat wél kwetsbaar is, is beschikbaarheid: de tag verwijderen of de fork verwijderen
herhaalt de storing, nu onder een eigen account. GitHub ruimt het object niet op zolang de ref
bestaat, want forks delen hun objectopslag.

`scripts/check_updates.sh` blijft bewust upstream volgen: nieuw werk landt bij `edde746`, de
spiegel draagt alleen deze commit. De regel heeft daar een comment gekregen zodat de url niet voor
een fout wordt aangezien.

**Update 2026-09-23: de twee toolinggaten zijn gesloten.** `check_forks` vergeleek de pin alleen
met de head van de gevolgde ref en meldde dus "loopt achter", nooit "niet meer oplosbaar", terwijl
dat laatste precies de vraag was die deze hele storing veroorzaakte. `scripts/check_updates.sh`
heeft nu een aparte `check_pin_reachability` (`--only pins`) die voor elke fork de eigen
`url`+`resolved-ref` uit `pubspec.lock` haalt en echt fetcht: een `git fetch` van alle branches en
tags gevolgd door `git cat-file -e <sha>^{commit}`, niet de blinde `git fetch <sha>` die pub zelf
ook niet gebruikt. Onbereikbaar levert UNKNOWN op, altijd exit 2, ongeacht
`--strict-through-ring`: een kapotte pin is geen "er is een nieuwere versie" en mag dus nooit
stilvallen achter een ring.

`scripts/classify_lock_diff.sh` sloot `url` inderdaad uit zijn identiteitssleutel: `identity_of`
keek voor git alleen naar `resolved-ref`, dus de pin-fix hierboven (dezelfde commit, andere host)
was voor dat script onzichtbaar. `from == to`, en de vergelijking stopte voor er ooit een ring werd
toegekend. `identity_of` zelf blijft ongewijzigd; `classify_pair` doet er nu, ná die vergelijking,
een aparte controle bovenop, met opzet beperkt tot git. Blijft de ref bij een git-pakket gelijk
terwijl de url verandert, dan classificeert het script dat bewust als UNKNOWN in plaats van via de
gewone plugin/native-diff-weg: de pub-cache benoemt een git-checkout naar
`<repo-basisnaam>-<ref>`, en twee url's met dezelfde basisnaam en dezelfde ref, precies
`edde746/background_downloader` en `michelknoop21/background_downloader`, wijzen naar hetzelfde
cachepad. Een `nativeDiff: identical` zou daar toeval in de naamgeving meten, geen bewijs; wie dit
ziet, verifieert zelf met twee koude checkouts en `diff -r`, zoals deze pin-fix zelf deed.

Voor een hosted pakket (pub.dev) blijft een url-wijziging bij gelijkblijvende versie onopgemerkt:
`resolved-ref` en `path` zijn daar in de lock allebei altijd leeg, en bash's `IFS=$'\t' read` smelt
twee opeenvolgende lege velden samen tot één scheiding, waardoor de echte url in het ref-veld
terechtkomt en niet betrouwbaar af te lezen is. Dat is bewust geen automatisch gecontroleerd geval:
een verkeerde detectie op basis van verschoven velden zou erger zijn dan geen detectie. Een hosted
pakket dat van registry wisselt zonder versiewijziging blijft dus een handmatig te herkennen geval.

De spiegel is een tussenstap, geen eindstand. `docs/upstream-decoupling-plan.md` noemt het
spiegelen van exacte commits expliciet als voorkeursstap en het vendoren naar `plugins/` als
eindbeeld; dat laatste haalt de laatste externe host uit het buildpad en heeft in deze repo al een
precedent in `plugins/pleya_aware`.

## DEC-118: het openstaande hardwarecriterium van PS-5 blokkeert PS-9 niet

**Date:** 2026-08-24
**Status:** accepted

**Context:** PS-5 (`DeviceCapabilities` in de client) is code complete: vier van de vijf acceptatiecriteria zijn gehaald, met build 242 al op TestFlight voor alle drie de platforms. Alleen criterium 4 staat open, geen regressie op bestaand afspeelgedrag bij Plex en Jellyfin, aangetoond op echte hardware voor minimaal tvOS plus één desktopplatform, en die ronde is nu bewust uitgesteld wegens gebrek aan tijd, niet gefaald of overgeslagen. Hoofdstuk 23.1 zegt dat een fase pas klaar is als alle acceptatiecriteria gehaald zijn, maar laat in het midden of het openstaan van één hardwarecriterium ook het starten van een latere fase blokkeert. Dat onderscheid bestond al impliciet: PS-4 bleef "opgeleverd, niet gesloten" met acceptatiecriterium 1 open toen PS-5 begon, zonder dat dat ooit als regel is vastgelegd. `docs/pleya-server-phase-order-deviation.md` maakt bovendien **Afhankelijkheden** bindend boven **Eerstvolgende fase**, en PS-9 hangt in de fasetabel alleen aan PS-4, niet aan PS-5.

**Decision:** Een acceptatiecriterium van een fase dat uitsluitend met fysieke hardware te bewijzen is, blokkeert het starten van een latere fase niet, mits alle vier volgende voorwaarden gelden: de afhankelijkheidsgraaf uit hoofdstuk 23.2 vraagt het openstaande criterium niet als invoer voor de latere fase; elk ander acceptatiecriterium van de eerdere fase is wel gehaald, de fase is met andere woorden code complete; het openstaande criterium blijft zichtbaar open in de fasetabel en in `STATUS.md`, in plaats van stilzwijgend te verdwijnen; en het starten van de latere fase wordt nergens gelezen of vermeld als bewijs dat de hardwareronde van de eerdere fase geslaagd is.

Voor PS-5 concreet: acceptatiecriterium 4 blijft **open** en **niet gehaald**. PS-9 mag beginnen. Deze afwijking dekt uitsluitend het starten van PS-9; ze sluit PS-5 niet af, verandert niets aan wat PS-5 moet bewijzen, en geldt niet automatisch voor een volgende keer dat dit patroon zich voordoet. Elke herhaling wordt opnieuw langs deze vier voorwaarden getoetst. De hardwareronde blijft schuld: ze moet uiterlijk vóór de eerstvolgende publieke release die PS-5- of PS-9-gedrag meeneemt alsnog gedraaid worden, een TestFlight-indiening naar App Review of een merge van `feat/pleyaserver` naar `main`, wat zich het eerst voordoet.

**Consequences:** PS-9 kan starten zonder op de deviceronde te wachten. `docs/pleya-server-architecture.md` en `STATUS.md` blijven PS-5's status tonen als "opgeleverd, niet gesloten" met criterium 4 expliciet open, en verwijzen hiernaartoe. Wie de PS-5-hardwareronde later draait en hem laat slagen, sluit PS-5 formeel af zoals elke andere fase: met een Roadmap Drift Check. Faalt de ronde, dan is dat een regressie op bestaand afspeelgedrag en gaat de reparatie voor PS-9-werk, ongeacht hoever PS-9 dan gevorderd is.

## DEC-148: tvOS gaat vóór de iOS-stappen I7 tot en met I10 naar TestFlight

Voorheen DEC-119. De commits 20cf7eac en 53756b16 (PR #63) noemen dit besluit nog DEC-119. Dit besluit schoof op en niet het rollenmodel, omdat migratie `0007_users_sessions.sql`, `openapi.yaml` en de daaruit gegenereerde code het rollenmodel als DEC-119 aanhalen en de checksum van een toegepaste migratie niet mag veranderen; zie "Hernummering van de dubbele DEC-118 en DEC-119" verderop.

**Date:** 2026-09-24
**Status:** accepted

**Context:** `docs/unified-2026-closure.md` §5 zet iOS en tvOS in één volgorde met één
hardware-eindronde en één releasegate (§6) voor beide platforms. Op 24 september, na de merge van
TV8 (`76b83521`), is de tvOS-kant op code- en simulatorniveau rond, op een handvol besluiten na.
Aan iOS-kant staan nog elf northstar-schermen en vier comps op OPEN of IN PROGRESS
(`docs/ios-unified-implementation-register.md`): I7-children 11, 12 en 13, I8, I9a, I9b,
IOS-HOME-AB en de visuele acceptatie I10. Wachten op dat spoor houdt een klare tvOS-build weken
van de Apple TV af.

**Decision:** Michel koos op 24 september voor tvOS eerst. Voor deze release geldt de releasegate
alleen in de tvOS-kolom van §6, plus de regels die voor beide platforms gelden. De
hardware-eindronde (§7) en de TestFlight-regel (§8) gelden onverkort: één SHA, één archive, en
exact die archive gaat naar TestFlight. Het plan staat in
`docs/superpowers/plans/2026-09-24-tv9-tvos-release.md`.

**Consequences:** De iOS-stappen I7 tot en met I10 worden het volgende spoor en krijgen later hun
eigen hardwareronde. Een iOS-build die in de tussentijd naar TestFlight gaat, valt niet onder deze
DEC en claimt geen redesign-acceptatie.

## DEC-119: Rollen- en rechtenmodel voor PS-9, vier rollen, een ladder, precies één owner

**Date:** 2026-08-24
**Status:** accepted

**Context:** Drie documenten claimden al "vier rollen, drie rechten" zonder ze ooit te definiëren: het
masterplan (gemarkeerd **VASTGELEGD**), de replacement matrix, en de PS-9-fasetabel zelf. Zonder een
opgeschreven model is elke schemakeuze in migratie 0007 een aanname. Vier vragen moesten beantwoord
worden: welke rollen bestaan er en wat mogen ze; omzeilen `owner` en `admin` de bibliotheekrechten of
krijgen ze rijen zoals iedereen; wat is het functionele verschil tussen `member` en `restricted`; en
impliceren `view`, `download` en `manage` elkaar.

**Decision:**

1. **Vier rollen.** `owner` (precies één, afgedwongen met een partiële unieke index
   `CREATE UNIQUE INDEX users_single_owner_idx ON users ((role)) WHERE role = 'owner'`, kan niet
   verwijderd of gedegradeerd worden), `admin` (nul of meer, kan door de owner worden teruggedraaid),
   `member` (nul of meer, eigen wachtwoord en sessies), `restricted` (nul of meer, als `member` met
   drie verschillen).
2. **`owner` en `admin` omzeilen bibliotheekrechten via de rol en krijgen geen permission-rijen.**
   Bibliotheken ontstaan tot PS-11A uit `PLEYA_SERVER_LIBRARIES` en een herstart, zonder beheerscherm;
   expliciete rijen zouden een nieuwe bibliotheek onzichtbaar maken voor de owner zelf, op een server
   zonder UI om dat recht te zetten. `internal/catalog` krijgt daarom precies twee rechtenfuncties,
   `VisibleLibraries(ctx, user)` en `MayAccess(ctx, user, libraryID, need)`, en elke query en handler
   gaat daarlangs. Geen tweede plek mag deze beslissing herhalen.
3. **`member` versus `restricted`, drie functionele verschillen:** `restricted` kan nooit `manage`
   krijgen (een CHECK op de permission-rij, niet alleen UI), `restricted` beheert zijn eigen
   wachtwoord niet (alleen `owner`/`admin` zet het, het Plex Home-kinderprofiel), en `restricted` ziet
   in `GET /users` alleen zichzelf. `member` is de gewone huisgenoot.
4. **Rechten vormen een geordende ladder**, niet drie booleans: `view < download < manage`, opgeslagen
   als één kolom `permission text NOT NULL CHECK (permission IN ('view','download','manage'))` per
   `(user_id, library_id)`. `download` impliceert `view`, `manage` impliceert beide, per constructie
   in plaats van als afspraak die elders afgedwongen moet worden. `view` en `download` krijgen in PS-9
   een echt handhavingspunt; `manage` wordt opgeslagen en teruggegeven maar handhaaft pas iets bij
   metadata-bewerken (PS-7) en bibliotheekbeheer (PS-11A), dezelfde vooruitgedragen-kolom-redenering
   als `watch_states.subject` in PS-4 (`0004_watch.sql:19-21`).
5. **Cascadegedrag:** bibliotheek of gebruiker weg → permission-rijen weg (`ON DELETE CASCADE` op
   beide FK's); gebruiker weg → sessies, refreshtokens (via sessions), kijkstatus en
   browserstreamsessies weg (`watch_states.subject` en `stream_sessions.subject` worden `uuid` met FK
   `ON DELETE CASCADE`, precedent: `watch_states.item_id` in `0004_watch.sql:22`); `owner` verwijderen
   wordt geweigerd door de partiële unieke index plus een expliciete controle in de handler.

**Consequences:** Migratie 0007 kan gebouwd worden tegen een vastliggend model in plaats van een
aanname. De rol-gebaseerde bypass voor `owner`/`admin` betekent dat een audit van bibliotheekrechten
altijd via de rol én de permission-tabel moet lezen, nooit via de tabel alleen; dat staat als
verwachting in de testmatrix (hoofdstuk 8, autorisatiematrix). `manage` bestaat vanaf PS-9 in het
schema maar handhaaft niets tot PS-7/PS-11A; de Roadmap Drift Check voor PS-9 bewaakt dat expliciet
zodat niemand die kolom per ongeluk als "af" leest.

## DEC-120: De DEC-081-referentiegate gaat over op de topnavigatiescenario's

**Date:** 2026-09-24
**Status:** accepted

**Context:** DEC-081 wees `tvos.sidebar.collapse` aan als referentiegate voor een toekomstige
false-PASS-toets. De zijbalk is sindsdien vervangen door de topnavigatie, en in de volledige
tvOS-suite van TV8 faalt het scenario op `"sidebar.rail" is not ready/present`
(correctieronde VER6). Een gate die altijd rood is, bewijst niets.

**Decision:** `tvos.nav.focus-switches-destination` wordt de referentiegate. Het scenario toetst
na elke echte HID-druk een automation-state (`state: {active: true}` op de pil met focus en
`active: false` op de vorige), dezelfde soort invariant die de sabotage in DEC-081 omdraaide.
`tvos.nav.walk` dekt de route over alle pillen. `tvos.sidebar.collapse.yaml` verdwijnt, en de
MCP-tests en docs die hem als voorbeeld noemen gaan naar het nieuwe scenario.

**Consequences:** De false-PASS-matrix van DEC-081 blijft geldig; die hangt aan de runner, niet aan
het scenario. Een nieuwe sabotageronde draait tegen de `active`-state van de navigatiepillen.

**Bijgewerkt door DEC-167 (A-24c):** de ring wisselt de pagina niet meer. Het scenario houdt zijn
naam en toetst na elke druk `active: false` op de pil met focus en `active: true` op de pagina die
blijft staan, en pas na Select `active: true` op de gekozen pil. De invariant voor de gate blijft de
`active`-state.

**Bijgewerkt door DEC-194 (topmenu wisselt bij focus, 4 november 2026):** de ring wisselt de pagina
weer. Het scenario toetst na elke druk `active: true` op de pil met focus en `active: false` op de
vorige, ook op Instellingen, en Menu op een andere pagina brengt ring en pagina naar Home.

## DEC-120: AC3 ("onmiddellijk ongeldig") wordt een in-process intrekkingsregister met een grens van twee seconden

**Date:** 2026-08-24
**Status:** accepted

**Context:** AC3 van PS-9 eist dat een ingetrokken sessie onmiddellijk ongeldig is, ook voor een
lopende stream met een streamtoken. "Onmiddellijk" was niet ingevuld: een generieke propagatielaag
(`LISTEN`/`NOTIFY`, pub/sub) is een andere klasse oplossing dan een booleaanse check per aanvraag, en
de keuze bepaalt of `copyRange` (`handlers_stream.go:216-227`) herschreven moet worden of niet.
`pleya_server/compose.yaml` draagt één `pleya-server`-service zonder `replicas` of `deploy`, en de
bestaande rate limiter is al "in het geheugen en per proces" (`README.md:308-310`); er is nergens in
de huidige deployment een aanname van meerdere instanties.

**Decision:** AC3 blijft ongewijzigd. De invulling is een in-process register: een set van
ingetrokken, nog niet verlopen sessie-ids in het geheugen, gevuld bij het opstarten uit de database en
bijgewerkt bij elke intrekking, met een O(1)-lookup zonder databaseronde per aanvraag. Geen
`LISTEN`/`NOTIFY`, geen pub/sub-laag; dat is de opvolger zodra er een tweede instantie komt, en past
dan binnen DEC-033 (Postgres als enige verplichte dependency). `copyRange` wordt een lus die per blok
het register raadpleegt en de context annuleert zodra de sessie ingetrokken is. **De maximale
revocatielatentie is vastgelegd op ten hoogste twee seconden**, gemeten met een tijdmeting in de test
(stap 6 van hoofdstuk 8), niet met een booleaanse assert. Dit geldt symmetrisch voor het accesstoken
(`sid`-check), het streamtoken en de browserstreamsessie: alle drie dragen `sid` en falen zodra hun
sessie in het register staat.

**Consequences:** Geen nieuwe infrastructuurdependency. Het risico dat dit ontwerp bewust niet oplost
, revocatie over meerdere serverinstanties, staat als vraag in de Roadmap Drift Check van PS-9: "Is
er een revocatiemechanisme gebouwd dat verder gaat dan sessie- en streamtokenintrekking? Een generieke
pub/sub-laag is PS-11 of later." Een tweede instantie zonder die opvolger zou intrekking onbetrouwbaar
maken; dat is voor nu een geaccepteerde grens van de huidige één-instantie-deployment, niet een gat dat
onopgemerkt zou blijven.

## DEC-121: PS-9 levert een gebruikersbeheer-API; het scherm is PS-11A

**Date:** 2026-08-24
**Status:** accepted

**Context:** `/admin/users` komt twee keer voor in het masterplan (`:803`, `:949`), beide keren als
Pleya Web-route in de doelarchitectuur van de webclient, nooit als endpoint in het protocol. Het
protocol kent nergens een route onder `/users` (`pleya-protocol-v1.md:893-910`, achttien endpoints op
dat moment). AC1 en het stopcriterium van PS-9 eisen twee echte gebruikers op de NAS; zonder API is de
enige weg handmatige SQL, wat geen ondersteund productpad is.

**Decision:** PS-9 levert de minimale gebruikersbeheer-API:

- `POST /pleya/v1/users` (`admin`): gebruiker aanmaken met `username`, `password`, `role`.
- `GET /pleya/v1/users` (`authenticated`): `owner`/`admin` zien iedereen, `member`/`restricted` zien
  alleen zichzelf.
- `PATCH /pleya/v1/users/{id}` (`admin`, of `owner` op zichzelf): rol wijzigen, wachtwoord zetten.
- `DELETE /pleya/v1/users/{id}` (`admin`): gebruiker verwijderen; de owner weigeren.
- `PUT /pleya/v1/users/{id}/permissions` (`admin`): bibliotheekrechten zetten als lijst van
  `(library_id, permission)`.

Een `member` die het id van een ander opvraagt krijgt `404`, dezelfde regel als overal
(`internal/catalog/store.go:25-29`). De sessie-endpoints (`GET/DELETE /pleya/v1/sessions` en
`POST /pleya/v1/auth/logout`) staan los van deze set en zijn vastgelegd in DEC-124.

Het ondersteunde pad in PS-9 is de API plus een gedocumenteerd `curl`-recept in
`pleya_server/README.md`, in dezelfde vorm als de bestaande recepten voor bladeren, zoeken en setup.
Er komt in PS-9 geen scherm, geen navigatie en geen beheeroverzicht; dat is PS-11A en wordt hier niet
vooruitgebouwd.

**Consequences:** AC1 is uitvoerbaar zonder handmatige SQL. De endpoints landen in het protocol als
wijziging 4 en 5 uit hoofdstuk 3 van het PS-9-ontwerp, onder het contractvenster van DEC-122. PS-11A
erft een werkende API en bouwt er alleen het scherm boven; PS-9 mag dat scherm niet vooruitbouwen
(Roadmap Drift Check).

<a id="dec-122"></a>

## DEC-122: Liquid Glass wordt de oppervlaktestijl op iPhone en Apple TV

**Date:** 2026-09-24
**Status:** accepted

**Context:** Apple's Liquid Glass is de systeemstijl van iOS 26 en tvOS 26. Flutter tekent hem niet
zelf (flutter/flutter#170310). Het pakket `liquid_glass_renderer` levert op Impeller echt glas met
breking; op tvOS bestaat dat niet en is alleen blur met tint en lichtlijn haalbaar. De acht
mockups in `docs/assets/liquid-glass/mockups-2026-09-24/` tonen beide gradaties, met de layout van
de iOS-northstar (DEC-090) en de goedgekeurde tvOS-mockups 30, 33 en 36.

**Decision:** De richting is goedgekeurd. Tabbalk, zoekveld, knoppen en spelerbediening worden
glas: echt glas op iPhone via `liquid_glass_renderer`, nepglas (BackdropFilter met tint en
lichtlijn) op Apple TV en als terugval op Skia. De twee layoutwijzigingen in LG-02 (hero over de
volle breedte achter de statusbalk, kijklijst als ronde knop naast Download) horen bij de
goedkeuring. LG-06 geldt in ruststand: zoekpil onder de topbalk, resultaten eronder. Eis bij de
goedkeuring: goed contrast, uitgewerkt in de sectie Contrast van
[liquid-glass-mockups-2026-09.md](liquid-glass-mockups-2026-09.md); tekst op glas haalt 4,5:1 op
de lichtste scène.

**Consequences:** De bouw begint met een proefversie achter een instelling (tabbalk en speler op
iPhone), met een toesteltest op prestaties voordat de rest van de app volgt. De iPad houdt zijn
presentatie tot een eigen northstar bestaat (DEC-103). DEC-121 is op `feat/unified-desktop-ipad`
in gebruik; daarom krijgt dit besluit nummer 122.

## DEC-122: het protocolvenster gaat open voor PS-9 en de vriezingsformulering ontkoppelt van PS-5

**Date:** 2026-08-24
**Status:** accepted

**Context:** `CLAUDE.md` en `docs/pleya-server-gates.md:26` zeiden allebei dat
`docs/pleya-protocol/v1/openapi.yaml` bevroren is "zolang PS-5 loopt". PS-5 is met DEC-118 bewust
opengelaten op alleen zijn hardwarecriterium en loopt dus voor onbepaalde tijd door, terwijl PS-9 zeven
protocoltoevoegingen nodig heeft: `capabilities.users` van `false` naar `true`, een nieuw
`capabilities.sessions`-veld op `/info`, optionele `device_id`/`device_name` op `LoginRequest` en
`SetupRequest` (DEC-123), de gebruikers-endpoints (DEC-121), de sessie-endpoints (DEC-124),
`POST /auth/logout` (DEC-124), en nieuwe foutcodes voor rolconflicten. Elk van de zeven is getoetst aan de zes
compatibiliteitsregels uit hoofdstuk 3 van de specificatie: geen enkele hernoemt, verwijdert of
verandert de betekenis van een bestaand veld; de nieuwe aanvraagvelden zijn optioneel en staan achter
een capability-vlag, met `watch_state_ownership` (`openapi.yaml:774-782`) als precedent voor exact dit
patroon. Zonder een expliciet besluit staat "bevroren zolang PS-5 loopt" en "PS-9 heeft
protocolwijzigingen nodig" tegenover elkaar.

**Decision:** Het contractvenster gaat open voor **precies de zeven wijzigingen** hierboven, op
dezelfde manier als het venster dat één keer eerder openging bij het sluiten van PS-3 voor de drie
poortbesluiten (DEC-049/050/051). Zodra `openapi.yaml`, `pleya-protocol-v1.md` en de fixtures zijn
bijgewerkt (stap 1 van de PS-9-implementatievolgorde) en `scripts/check_protocol.sh` slaagt, sluit het
venster weer.

Tegelijk wordt de vriezingsformulering losgekoppeld van een specifiek fasenummer: "bevroren zolang
PS-5 loopt" wordt "bevroren zolang de huidige ontwikkelfase loopt". PS-5's anker klopte al niet meer
sinds `faef53a` (PS-9 vrijgegeven met PS-5 nog open); een vriezing die aan een vast fasenummer hangt in
plaats van aan "de fase die nu loopt" veroudert stilzwijgend bij elke volgende fasewissel met een
opengelaten voorganger.

**Consequences:** `CLAUDE.md` en `docs/pleya-server-gates.md` zijn bijgewerkt: de vriezing volgt de
lopende fase, niet PS-5. `docs/pleya-server-gates.md` krijgt een zesde regel voor het PS-9-venster,
analoog aan de PS-3-sluiting. Elke toekomstige fase die protocoltoevoegingen nodig heeft, doorloopt
dezelfde procedure: expliciet venster, toetsing aan de zes regels, sluiten zodra `check_protocol.sh`
slaagt, geen stilzwijgende heropening. De volledige set PS-9-besluiten die dit venster invult staat in
DEC-119 (rollenmodel), DEC-120 (revocatie-architectuur en de 2-secondengrens), DEC-121
(gebruikersbeheer-API), DEC-123 (sessieketen en toestel-id), DEC-124 (sessie-inzage en -intrekking) en
DEC-125 (migratie van bestaande refreshketens); DEC-126 legt de autorisatiematrix vast die dit venster
moet dekken.

## DEC-123: `sid` loopt door de volledige authketen; sessie-intrekking wordt device-scoped

**Date:** 2026-08-24
**Status:** accepted

**Context:** `subject` identificeert de gebruiker, niet het toestel. Een intrekking die alleen op
`subject` kan controleren zet elk toestel van die gebruiker buiten de deur; dat is uitloggen op alle
apparaten, niet de sessie-intrekking die AC3 vraagt. `internal/auth/store.go:226` trekt vandaag een
refreshketen in met `UPDATE auth_refresh_tokens SET revoked_at = $1 WHERE revoked_at IS NULL`, zonder
enige scope, en DEC-117 noemt dat zelf al PS-9-werk: *"want er is geen apparaatkolom"*
(`0006_refresh_grace.sql:3-4`). Er moest daarom expliciet vastliggen hoe een stabiele sessie-identiteit
door elke stap van login tot streambytes reist, en hoe een toestel aan die sessie gekoppeld wordt.

**Decision:** Een nieuwe tabel `sessions` (`id`, `user_id`, `device_id`, `device_name`, `created_at`,
`last_seen_at`, `revoked_at`) is de ankerentiteit. `sid` loopt door de volledige keten:

| Stap | Draagt `sid` via |
| --- | --- |
| login / setup | maakt de `sessions`-rij aan |
| accesstoken | `Mint` krijgt een parameter erbij; `Claims` krijgt `sid` naast `sub` |
| refreshtoken | `auth_refresh_tokens.session_id uuid NOT NULL REFERENCES sessions(id) ON DELETE CASCADE` |
| refresh | zoekt het token op, leest `session_id`, **weigert als de sessie ingetrokken is**, roteert binnen dezelfde sessie, mint met dezelfde `sid` |
| streamtoken | `Mint` met `sub`, `sid` en `res` = version_id |
| browserstreamsessie | `stream_sessions.session_id` als FK, zodat intrekking van de sessie ook de browsersessies meeneemt |

`sid` in `Claims` is geen protocolwijziging: `Claims` is de inhoud van een ondoorzichtige string en
het protocol zegt uitdrukkelijk dat de client hem nooit hoeft te lezen (`pleya-protocol-v1.md:355-359`).
Na intrekking van sessie A faalt elk credential met `sid = A`: accesstoken, streamtoken en
browserstreamsessie. Sessie B van dezelfde gebruiker blijft geldig, want die draagt een andere `sid`.
De reuse-intrekking op `internal/auth/store.go:226` wordt daarom sessie-scoped:
`... WHERE revoked_at IS NULL AND session_id = $2`, in dezelfde commit als het schema, niet in een
opruimronde erna.

**Het toestel-id.** De client heeft al een stabiel, niet-Plex, niet-gesynchroniseerd toestel-id,
`PreferenceDeviceId` (`lib/services/preferences/preference_device_id.dart`), en dat wordt hergebruikt.
Een IP-adres of User-Agent is geen toestelidentiteit en wordt niet gebruikt. `device_id` en
`device_name` zijn optionele velden op `LoginRequest` en `SetupRequest`, alleen gestuurd wanneer
`capabilities.sessions` waar is (protocolwijziging 2 en 3 van DEC-122). Capability negotiation vóór
login bestaat al structureel: `GET /info` is `public` en draagt `capabilities`, en de client roept hem
vandaag al aan vóór elke login (`add_pleya_server_screen.dart:88-103` → `_findServer`/`probe` vóór
`_submit`/`login` op `:135-144`). Ontbreekt de capability, of stuurt een oudere client niets, dan maakt
de server een sessie met `device_id IS NULL` en `device_name` op een vaste plaatshouder, wat het oude
gedrag reproduceert (compatibiliteitsregel 4).

**Consequences:** Sessie-intrekking is vanaf PS-9 een echte device-scoped operatie in plaats van een
impliciete user-wide logout. Elke aanroeper van `Mint` krijgt een verplichte `sid`-parameter; er is
geen pad meer waarop een token zonder sessiebinding wordt uitgegeven. Migratie 0007 moet bestaande
actieve refreshketens van een sessie voorzien voordat deze keten geldt; dat is DEC-125.

## DEC-124: Sessie-identificatie, -inzage en -intrekking krijgen een eigen API; `logout` vervangt dat niet

**Date:** 2026-08-24
**Status:** accepted

**Context:** AC3 test "trek B's sessie in", maar zonder een API is er geen ondersteunde manier om dat
te doen. De sessieketen uit DEC-123 maakt sessies identificeerbaar; dit besluit legt vast hoe een
gebruiker en een beheerder daar via het protocol bij komen, en scheidt dat expliciet van
`POST /auth/logout`, dat een ander, kleiner doel dient.

**Decision:** Sessies zijn `sessions.id` (uuid).

- **Inzage:** `GET /pleya/v1/sessions` geeft per sessie `id`, `device_name`, `created_at`,
  `last_seen_at`, en `current: true` voor de sessie die de aanvraag zelf doet. Een gebruiker ziet zijn
  eigen sessies; `owner` en `admin` kunnen die van een ander opvragen met `?user_id=`.
- **Intrekken van precies één sessie:** `DELETE /pleya/v1/sessions/{id}`. Autorisatie: een gebruiker
  mag zijn eigen sessies intrekken, `owner` en `admin` die van iedereen. Een sessie-id dat niet van de
  aanvrager is en waar de aanvrager geen recht op heeft geeft `404`, dezelfde regel als overal
  (`internal/catalog/store.go:25-29`). Intrekken zet `revoked_at`, cascadeert naar de refreshtokens en
  de browserstreamsessies van die sessie, en meldt het id aan het intrekkingsregister uit DEC-120.
- **`POST /auth/logout` doet uitsluitend de huidige sessie.** Het is het gemak-endpoint voor "log mij
  hier uit" en vervangt `DELETE /pleya/v1/sessions/{id}` nadrukkelijk niet: een ander toestel intrekken
  kan er niet mee. Het stond in het masterplan als **voorstel** (`:764-768`), niet als vastgelegd
  besluit, en valt onder het contractvenster van DEC-122.

**Consequences:** De sessie-API landt als protocolwijziging 5 en 6 van DEC-122. `GET/DELETE
/pleya/v1/sessions/{id}` en `POST /pleya/v1/auth/logout` zijn drie afzonderlijke handlers met drie
afzonderlijke autorisatieregels; ze delen het intrekkingsmechanisme van DEC-120 maar niet de scope.
Regel 15 van de autorisatiematrix (DEC-126) toetst dit expliciet.

## DEC-125: Bestaande actieve refreshketens krijgen elk een eigen `legacy`-sessie

**Date:** 2026-08-24
**Status:** accepted

**Context:** DEC-123 maakt `session_id` verplicht op elke refreshketen, maar de bestaande rijen in
`auth_refresh_tokens` dragen geen toestelidentiteit, en die wordt niet verzonnen. Migratie 0007 moet
dus een regel hebben voor wat er met de rijen gebeurt die al bestaan, zonder een van beide fouten te
maken: bestaande sessies stuk laten lopen, of twee onafhankelijke toestellen stilzwijgend hetzelfde
revoke-domein laten delen.

**Decision:** Elke actieve tokenketen krijgt zijn **eigen** `legacy`-sessie. Voor elke rij met
`revoked_at IS NULL AND expires_at > now()` komt er één `sessions`-rij met `device_id = NULL` en
`device_name` op een vaste plaatshouder, en de tokenrij krijgt die `session_id`. Ingetrokken en
verlopen rijen houden `session_id NULL`; dat is geschiedenis en hoeft geen sessie. Eén sessie per
keten, niet één gedeelde sessie, is het hele punt: twee oude clients delen daarmee geen revoke-domein,
en hergebruik van de ene keten raakt de andere niet.

De koppeling aan een echt toestel volgt bij de eerstvolgende geslaagde refresh: stuurt de client dan
een `device_id` (capability-gated, zie DEC-123), dan vult de server `device_id` en `device_name` op de
bestaande sessierij in. Een client die niets stuurt houdt zijn `legacy`-sessie, en die blijft gewoon
werken. Gemeten op de NAS op 24 augustus 2026: 191 tokenrijen, waarvan 1 actief; in de praktijk is dit
dus één legacy-sessie, maar het ontwerp is algemeen en gaat over elk aantal actieve ketens.

**Consequences:** Migratie 0007 kan niet los van deze regel getest worden. De testmatrix voor stap 2
van de implementatievolgorde (hoofdstuk 8) vraagt drie dingen op een fixture-DB met een bestaande
`auth_owner`-rij: bestaande geldige clients kunnen na 0007 doorgaan, twee oude actieve ketens krijgen
twee aparte sessies, en reuse van de ene keten trekt de andere niet in. Zonder deze drie tests bewijst
een groene migratietest niets over het scenario dat er werkelijk toe doet.

## DEC-126: De endpoint- en autorisatiematrix is de bindende testmatrix, niet een beschrijving

**Date:** 2026-08-24
**Status:** accepted

**Context:** AC2 noemt expliciet "ook op stream- en plan-endpoints", en het risico dat autorisatie
alleen op lijstniveau zit (gefilterde catalogusquery) terwijl een direct id nog steeds toegang geeft is
de meest voorkomende fout in dit soort ontwerpen. Zonder een uitputtende, vooraf vastgelegde lijst is
"de catalogus is gefilterd, dus klaar" een aanname die niet getoetst wordt, en juist de subtiele paden
(streamtoken, streamsessie, kijkstatus na rechtverlies) worden dan gemist.

**Decision:** Onderstaande vijftien regels zijn de bindende autorisatiematrix voor PS-9 en tegelijk de
testmatrix: elke regel krijgt minimaal één test met een gebruiker zonder recht.

| # | Endpoint | Lekvector | Vereiste controle |
| --- | --- | --- | --- |
| 1 | `GET /libraries` | lijst | filter op `VisibleLibraries` |
| 2 | `GET /libraries/{library_id}/items` | direct id | `MayAccess(view)`, anders `404` |
| 3 | `GET /items/{item_id}` | direct id | bibliotheek van het item, anders `404` |
| 4 | `GET /items/{item_id}/children` | direct id | idem |
| 5 | `GET /search` | resultaten | filter; een verborgen titel komt niet terug |
| 6 | `GET /hubs/{hub_id}` | resultaten **en** `?library_id=` | filter, plus `404` op een verboden `library_id` |
| 7 | `GET /artwork/{artwork_id}` | direct id | via het item, anders `404` |
| 8 | `GET /subtitles/{subtitle_id}` | direct id, **plus streamtokenpad** | anders `404`, ook met een geldig streamtoken |
| 9 | `GET /stream/{version_id}` | direct id, **plus streamtoken en streamsessie** | anders `404`, op alle drie de paden |
| 10 | `POST /auth/stream-token` | `version_id` in de body | `404` bij geen recht, zodat het bestaan niet lekt |
| 11 | `POST /auth/stream-session` | `version_id` in de body | idem |
| 12 | `POST /watch-state` | `item_id` in de body | `404` bij geen recht |
| 13 | `GET /watch-state` | lijst met item-ids | filter op nu zichtbare items, niet alleen op `subject` |
| 14 | `GET /users` | lijst | `member`/`restricted` zien alleen zichzelf |
| 15 | `GET /sessions`, `DELETE /sessions/{id}` | sessie-id | eigen sessies, of `admin`; anders `404` |

Regel 8, 9, 10 en 11 zijn de subtiele: een streamtoken wordt gemint terwijl het recht bestaat en leeft
daarna twee tot vijf minuten zelfstandig. De rechtencontrole moet dus op het **aanvraagpad** staan, niet
alleen op het mint-moment, anders overleeft een ingetrokken recht precies zo lang als het token. Regel
13 is de gemakkelijkst vergetene: `GET /watch-state` is vandaag al per `subject` gescheiden, maar een
gebruiker die het recht op een bibliotheek verliest houdt zijn oude kijkstatusrijen, die item-ids uit
een voor hem niet meer bestaande bibliotheek dragen.

Plan-endpoints (`POST /playback/plan`) bestaan nog niet; die zijn PS-6 en geven vandaag `404`. De regel
uit AC2 blijft voor hen staan zodra ze er komen, en dat wordt vastgelegd in de PS-6-fasetabel, niet
hier vooruitgebouwd.

**Consequences:** Stap 5 van de implementatievolgorde (hoofdstuk 8) mag pas als voltooid gelden wanneer
alle vijftien regels een eigen test hebben, niet wanneer de catalogusfilter werkt en de rest impliciet
wordt aangenomen. Een nieuw endpoint dat een library-, item-, version-, file- of stream-identiteit
blootlegt en niet in deze tabel staat is een gat in dit besluit en moet er expliciet aan toegevoegd
worden voordat het endpoint als PS-9-compleet geldt.

## DEC-127: PS-4E, PS-7N en PS-7A komen erbij, PS-4W wordt geknipt, en de lege hubs zijn een PS-4-defect

**Date:** 2026-08-24
**Status:** accepted

**Context:** PS-3W-voorstel 5.4 belooft dat Pleya Web de primaire beheerinterface wordt, maar geen
enkele fase pakt die belofte op. De aanname eronder was dat webfunctionaliteit vanzelf meekomt met
latere fasen die de webclient toch al raken. Vijf bevindingen ondergraven die aanname, en ze staan
uitgeschreven in `docs/pleya-server-ps4e-proposal.md`. Twee ervan sturen dit besluit.

De eerste is een defect in een gesloten fase. `handleHub` (`internal/api/handlers_library.go`) geeft
voor `continue_watching` en `next_up` onvoorwaardelijk een lege `ItemPage`, met een commentaar dat
uitlegt dat dit de normale toestand is van een catalogusserver die nog niet kan afspelen. Dat
commentaar dateert van vóór PS-4. Sinds PS-4 gesloten is staat `capabilities.watch_state` op `true`
zodra de watch-store bestaat (`handlers_auth.go:65`), en dat is in elke productieconfiguratie het
geval. De server adverteert dus een capability die hij op dit ene punt niet levert.
`docs/PLEYA-SERVER-REPLACEMENT-MATRIX.md:160` zet "Verder kijken" al op Technisch gereed,
vooruitlopend op precies dat. In de Flutter-app valt de rij weg omdat `fetchGlobalHubs` lege hubs
filtert (`lib/services/pleya_server_client/parts/browse.dart:239`).

De tweede is een grensprobleem in PS-4W. Dat masterplanfase zet "de rijen Verder kijken en Nieuwe
afleveringen op Home, en voortgangsbalken op `MediaCard`" in zijn scope, naast de browserspeler, en
belooft tegelijk "Backendwijzigingen: geen". Acceptatiecriterium 5 van PS-4W ("de rijen vullen zich
na een kijksessie") is vandaag onhaalbaar zonder de bovenstaande reparatie, die qua onderwerp bij
PS-4 hoort en niet bij PS-4W. Een voortgangsbalk is bovendien presentatie van bestaande watch state
die al meekomt op elke item- en hubresponse via `hydrateItems`; wie op de webclient alleen bladert
en in de Flutter-app kijkt, zou zijn voortgang anders nooit in de browser zien.

**Decision:** Drie fasen komen erbij, één fase wordt geknipt, en één gat wordt als defect
gecorrigeerd.

**PS-4E (Pleya Web: app-paritaire beleving)** krijgt de schil, de hero-carrousel, de kaarten en de
detailpagina, plus het **tonen** van bestaande watch state. Afhankelijk van PS-3W en PS-4. **PS-7N**
is een uitsnede van PS-7 voor `summary`, `genres` en `content_rating` uit lokale sidecars,
voorwaardelijk op de coverage-gate uit 4.4 van het voorstel. **PS-7A** maakt `?width=` werkend.

**PS-4W behoudt zijn Phase ID en zijn doel.** Twee scope-items verhuizen naar PS-4E, en de grens is:
PS-4E leest bestaande watch state en toont die waar de app dat ook doet, en introduceert geen nieuwe
watch-state-writes vanuit de browser; PS-4W blijft verantwoordelijk voor seek- en playbackrapportage
en voor het bijwerken van die state tijdens browserplayback. Daarbovenop krijgt PS-4W een voorwaarde
die er nog niet was: zonder een gemeten percentage direct afspeelbare media op de echte bibliotheek
wordt de fase niet afgesloten met de claim dat Pleya Web media kan afspelen.

**De hub-implementatie is een defectcorrectie in PS-4, geen nieuwe fase.** Ze landt met haar eigen
tests en met de matrixcorrectie in dezelfde commit, conform onderhoudsregel 3 van de matrix.

**Het contractvenster gaat open voor precies één wijziging:** de `description` van `/hubs/{hub_id}`
in `docs/pleya-protocol/v1/openapi.yaml`, plus de bijbehorende normatieve tekst in hoofdstuk 15 van
`docs/pleya-protocol-v1.md`. Er verandert geen schema, geen enum, geen veld en geen statuscode.
Getoetst aan de zes compatibiliteitsregels uit hoofdstuk 3: geen ervan wordt geraakt, want een
`description` beschrijft gedrag dat het contract vandaag helemaal niet vastlegt. Het venster sluit
zodra `scripts/check_protocol.sh` daarna slaagt. Dit is dezelfde procedure als DEC-122, en de reden
dat een tekstwijziging hem doorloopt is dat de betekenis van een hub wél deel van het contract is:
web en Flutter-client mogen `next_up` nooit verschillend lezen.

De vastgelegde semantiek: per serie precies één rij, de laagst genummerde aflevering **vanaf** de
hoogst genummerde aflevering waar deze identiteit kijkstatus op heeft, die ongekeken is en waaraan
nog niet begonnen is. Specials (een seizoen met `item_index` nul) en ongenummerde afleveringen
tellen niet mee, niet als kandidaat en niet als ankerpunt. Een serie zonder enige kijkactiviteit
staat niet in de hub, en een serie die uit is verdwijnt eruit. `continue_watching` en `next_up` zijn
daarmee disjunct: een halfgekeken aflevering staat in de eerste, haar opvolger in de tweede, nooit
dezelfde in allebei.

**Gecorrigeerd tijdens de implementatie, 24 augustus 2026.** Dit besluit zei eerst "na" in plaats
van "vanaf", en noemde alleen `watched` als voorwaarde. Dat liet een gat vallen dat pas bij het
schrijven van de query zichtbaar werd: `applyExplicit` (`internal/watch/watch.go:239`) zet
`mark_unwatched` op `watched = false` met `position_ms = 0`. Zo'n aflevering is meteen het hoogst
genummerde ankerpunt, en met "strikt na" is zij dus zelf geen kandidaat meer. Zij viel daarmee uit
`continue_watching` (de positie is nul) én uit `next_up` (zij is het anker), terwijl iemand die iets
op ongekeken zet precies dat wil terugzien. "Vanaf", plus de eis dat er nog niet aan begonnen is,
sluit dat gat zonder de disjunctie tussen de twee hubs op te geven. De correctie staat hier en niet
alleen in de code, want deze alinea is de normatieve tekst.

**Consequences:** `docs/pleya-server-architecture.md` hoofdstuk 23 krijgt de drie fasen en het
diagram in 23.2 de vijf nieuwe pijlen. `docs/pleya-server-masterplan-proposal.md` 16.3 krijgt de
knip. De matrix krijgt de correctie plus nieuwe regels voor wat PS-4E, PS-7N en PS-7A afleveren.

Eén regel gaat expliciet **niet** mee. "Volgende aflevering bij een serie" (`:162`) blijft In
roadmap: de bewijskolom van die regel noemt het detailscherm, en dat is een per-item on-deck dat het
protocol niet kent en dat `fetchItemWithOnDeck` nog steeds als `null` beantwoordt. De hub krijgt een
eigen regel. Ze omkatten zou het gat onzichtbaar maken in plaats van sluiten.

PS-7N heeft later een eigen venster nodig voor zijn drie velden, met een eigen DEC eronder; dit
besluit opent dat venster niet. `pleya_web/src/lib/api/schema.d.ts` wordt uit de gewijzigde YAML
opnieuw gegenereerd (`pleya_web/scripts/gen-api-types.sh`), want `check-api-types.sh` slaat anders
aan op een achterlopend bestand.

---

## DEC-128: e-books worden een contentdomein van Pleya Server, als PS-14 en PS-15

**Date:** 2026-09-03
**Status:** accepted

**Context:** Op `feat/ebooks` staat sinds 3 september 2026 een goedgekeurd clientbesluit over de
mobiele primaire navigatie, met een vierde tabslot dat Boeken wint zodra het actieve profiel een
toegankelijke e-bookbibliotheek heeft, plus een goedgekeurde golden en een bindende twaalfpanelen-comp.
Aan de serverkant bestaat daar niets voor: `epub`, `ebook` en `boeken` komen niet voor in de
architectuurbaseline en niet in de replacement matrix, geen fase draagt boeken, en volgens
onderhoudsregel 2 van de matrix bestaat een functie zonder matrixregel voor de gate niet. De
navigatiepolicy stelt dus een vraag die niemand kan beantwoorden.

Plex levert geen e-books. De driedeling uit matrixhoofdstuk 3 (eigen equivalent, bewust anders
opgelost, bewust buiten scope) is daarom niet toepasbaar: er is geen Plex-verantwoordelijkheid om
over te nemen. Dit is een uitbreiding van de productscope zelf.

Een code-audit legde twee dingen vast die het besluit sturen. `LibraryKind` draagt in
`docs/pleya-protocol/v1/openapi.yaml` `x-unknown-safe: true` met de tekst dat er binnen v1 een soort
bij mag komen, dus `books` is geen breuk op compatibiliteitsregel 6. De clientkant voert die belofte
alleen niet uit: `PleyaLibraryKind.tryParse` geeft `null`, `libraryKindOf` maakt daar
`MediaKind.unknown` van (`lib/services/pleya_server_mappers.dart:61-65`), en dat is elders een
zichtbare bibliotheeksoort. Serverzijdig behandelt `handlers_library.go:87-90` elke soort die geen
`shows` is als `movies`.

> **Correctie van 3 september 2026, na verificatie. De tweede bevinding van die code-audit is
> onjuist, en was dat al toen dit besluit geschreven werd.** De clientkant voert de belofte wél uit:
> `fetchLibraries` filtert `library.kind != null` vóór de mapper
> (`lib/services/pleya_server_client/parts/browse.dart:36-51`), staat sinds `8342a8b` (19 augustus
> 2026) op `main`, en heeft als enige productieaanroeper van `PleyaServerMappers.library` geen
> tweede route naast zich; `pleya_server_api_cache.dart` cachet items en geen bibliotheken.
> `test/pleya_server/pleya_server_browse_test.dart:44` legt dat al vast met de fictieve soort
> `music`. De tak `null => MediaKind.unknown` is onbereikbaar via die route. De audit las de mapper
> en niet de aanroeper.
>
> De eerste bevinding en de serverzijdige bevinding blijven staan. De punten 1 tot en met 8 hieronder
> zijn ongewijzigd van kracht; wat verandert is de verwachte uitkomst van de poort in punt 7 en het
> vervallen van het werk onder de aanvulling hieronder.

**Decision:**

1. E-books horen tot het einddoel van Pleya Server, als contentdomein naast film en serie. De
   productscope is daarmee breder dan de Plex-vervanging.
2. Er komen twee fasen bij: **PS-14** (e-bookcatalogus en inhoud, afhankelijk van PS-2 en PS-9) en
   **PS-15** (reader en leesvoortgang, afhankelijk van PS-14). **PS-16** wordt begrensd tot offline
   EPUB-lezen en bladwijzers, en is niet vrijgegeven en niet ontworpen. Leesvoortgang zit bewust in
   PS-15 en niet in PS-14: de vorm van een leespositie volgt uit de readerengine, en dat veld eerder
   vastleggen is een datamodel afdwingen met kennis die PS-15 nog moet opleveren.
3. `libraries`, `storage_locations`, gebruikers, sessies, rechten en de scanprimitieven zijn
   generiek en worden hergebruikt. De `media_*`-tabellen blijven audiovisueel: geen `book` in
   `media_items.kind`, geen e-books in `media_versions` of `media_streams`, en geen tweede scanner
   naast de eerste.
4. De replacement matrix krijgt een sectie **"Buiten de Plex-vervanging"** (hoofdstuk 11) in plaats
   van een regel met bestemming A en een lege bronkolom. Die sectie telt niet mee in de Plex-off
   gate en niet in de telling in 9.1, en draagt verder dezelfde onderhoudsdiscipline: Phase ID,
   status, DEC-nummer en afhankelijkheden per regel. Dat staat als vierde onderhoudsregel in
   matrixhoofdstuk 10.
5. De mobiele beperking is clientgedrag en geen beveiligingsgrens. De server levert feiten
   (welke bibliotheken bestaan, van welke soort, en of deze gebruiker erbij mag via `MayAccess` en
   `library_permissions`); de client beslist over presentatie. Er komt **geen** zelfgerapporteerd
   platform- of readerveld aan login of `sessions`.
6. Een boekenserie is bibliografische metadata van het e-bookdomein en hoort bij PS-14, niet bij de
   collecties van PS-9C. `play_history` blijft audiovisueel: een boek krijgt in PS-15 een actuele
   leesstatus, en een volledige leesgeschiedenis valt buiten scope tot een eigen besluit.
7. Het protocolvenster voor PS-14 gaat pas open bij de uitvoering van PS-14, met een eigen DEC. Er
   hangt een poort vóór dat venster: er moet aantoonbaar vaststaan hoe bestaande clients een nieuwe
   unknown-safe `LibraryKind` daadwerkelijk behandelen, niet alleen hoe het schema zegt dat ze hem
   zouden moeten behandelen. Een pre-books client mag een `books`-bibliotheek nooit tonen als lege
   movie-bibliotheek of als zichtbare unknown-bibliotheek.
8. PS-14 bouwt geen infrastructuur vooruit voor PS-15 of PS-16 tenzij PS-14 die zelf aantoonbaar
   nodig heeft. Punt 2 legt de zichtbare grens (leesvoortgang hoort in PS-15), en de Roadmap Drift
   Check van PS-14 vraagt naar diezelfde zichtbare functie. De laag eronder valt door beide heen: een
   kolom, een tabel, een interface of een endpoint dat pas betekenis krijgt zodra er een reader is,
   ziet er tijdens PS-14 uit als vooruitziend ontwerp. De toets is niet of iets later van pas komt,
   maar of een acceptatiecriterium van PS-14 er vandaag om vraagt.

**Consequences:** PS-9 blijft de lopende fase; dit besluit voegt PS-14 en PS-15 aan de roadmap toe
en geeft ze niet vrij. Het vrijgeven van PS-14 is een apart besluit, en tot dat moment is
e-bookservercode te vroeg. PS-11A moet drie bibliotheeksoorten leren kennen in plaats van twee, en
PS-12 moet boeken uitsluiten van de Plex-migratie omdat er geen Plex-bron is. PS-16 mag de
PS-8-afhankelijkheid van PS-10 niet erven: een offline boek vraagt geen transcodering.

Een DEC-audit over alle branches op 3 september 2026 liet 23 nummers zien die twee of drie
verschillende besluiten dragen (DEC-030 tot en met DEC-039, DEC-049, DEC-117 tot en met DEC-127 en
DEC-091), veroorzaakt door drie lijnen die onafhankelijk vanaf dezelfde basis doortelden. Dit
besluit krijgt daarom DEC-128, het eerste nummer dat op geen enkele branch voorkomt. De bestaande
Pleya Server-DEC-123 blijft staan; de mobiele-navigatie-DEC op `feat/ebooks` (gecommit als
`f60f940`) wordt op die branch hernummerd, met een nieuwe audit op dat moment.

De client op `feat/ebooks` heeft voor `BooksLibraryProvider.available` een echt servercontract
nodig. Gaat die branch verder dan mockups en het navigatieskelet voordat PS-14 ontworpen is, dan
ontstaat er tijdelijke providerlogica die daarna weer weg moet.

**Aanvulling van 3 september 2026, na het ontwerp van PS-14.** Het ontwerp staat in
[docs/pleya-server-ps14-proposal.md](pleya-server-ps14-proposal.md) en is goedgekeurd met zeven
bindende beslissingen. Drie ervan raken dit besluit rechtstreeks:

- **PS-14 is goedgekeurd en niet actief.** De status is "goedgekeurd, geblokkeerd op PS-9" en
  uitdrukkelijk niet "vrijgegeven voor uitvoering". Er komt geen PS-14-productiecode voordat PS-9
  formeel gesloten is.
- **De clientkant die punt 7 aanwijst is een defect van het gesloten PS-3 en geen PS-14-werk.** Dat
  `libraryKindOf` een onbekende soort tot `MediaKind.unknown` maakt in plaats van hem te verbergen,
  is waar met of zonder e-books, en het spreekt de doc-comment in `pleya_wire.dart` tegen. De fix
  loopt onder hetzelfde precedent als de lege hubs in [DEC-127](DECISIONS.md) en mag landen vóór
  PS-14 en vóór het sluiten van PS-9. De regressietest gebruikt een fictieve toekomstige soort en
  niet `books`, zodat er unknown-safety wordt gerepareerd in plaats van e-booklogica vooruitgebouwd.

  > **Correctie van 3 september 2026, na verificatie. Dit punt vervalt en blijft zichtbaar staan
  > omdat het bij de aanvulling is vastgelegd.** Er is geen PS-3-defect: de bibliotheek wordt al
  > verborgen, één laag hoger dan waar de audit keek, en de generieke regressietest met een fictieve
  > soort bestaat al. Zie de correctie in de Context hierboven. Er komt dus geen fix en geen commit
  > onder het DEC-127-precedent uit voort, en er is met dit besluit geen toegestane codewijziging.
  > De poort uit punt 7 blijft bestaan en verandert alleen van verwachting: de meting bevestigt
  > naar verwachting dat een uitgeleverde build een `books`-bibliotheek werkelijk verbergt, in
  > plaats van dat zij een defect blootlegt. Serverzijdig blijft `handlers_library.go:87-90` staan
  > waar het staat, als acceptatiecriterium 4 van PS-14.
- **De DEC onder de sterke validator van de boekroute krijgt zijn nummer pas bij het committen.**
  Gezien de branchdrift hierboven is DEC-094 niet gereserveerd. Landt dat besluit eerder dan de
  hernummering van de mobiele-navigatie-DEC op `feat/ebooks`, dan schuift die laatste door.

## DEC-129: PS-11A is de eerstvolgende fase, PS-14 blijft gesloten en loopt er niet naast

**Date:** 2026-09-04
**Status:** accepted

**Context:** PS-9 is gesloten op 4 september 2026. De vastgelegde doorloop noemt PS-11A als
volgende fase, maar het sluiten van een fase geeft de volgende niet vrij; dat is een apart besluit,
en taak S0.8 van de masterlijst vraagt er expliciet om. Tegelijk staat PS-14 (boekencatalogus) sinds
[DEC-128](#dec-128-e-books-worden-een-contentdomein-van-pleya-server-als-ps-14-en-ps-15) als fase in
de roadmap, ook niet vrijgegeven. Er is dus een reële verleiding om beide tegelijk te openen: de
serverkant van boeken raakt scanner en catalogus, de beheerlaag raakt de API, en ze lijken elkaar
niet in de weg te zitten.

Ze zitten elkaar wel in de weg, en niet in de code. De branch is vanavond na 196 commits
achterstand weer met `main` samengevoegd, en die merge liet zien hoe duur het is als de
projectwaarheid en de werkelijkheid uit elkaar lopen: een verkeerd opgelost conflict zette
`CLAUDE.md` terug naar een stand waarin PS-5 de volgende fase was, en niets meldde dat. Twee fasen
tegelijk openzetten zou diezelfde waarheid meteen weer vertroebelen, deze keer met opzet.

**Decision:** PS-11A is de eerstvolgende vrijgegeven ontwikkelfase, en wordt gestart nadat alle
blokkerende S0-poorten groen zijn. PS-14 blijft gesloten en mag niet parallel aan PS-11A worden
gestart. Na afronding en integratievalidatie van PS-11A volgt een afzonderlijk vrijgavebesluit voor
PS-14.

> **Bijgesteld op 10 oktober 2026 door [DEC-149](#dec-149-ps-14-is-vrijgegeven-voor-uitvoering-en-geeft-s3-vrij-en-s6-niet).**
> Michel heeft PS-14 vrijgegeven; de bepaling dat PS-14 gesloten blijft en niet naast PS-11A mag
> lopen vervalt. De rest van dit besluit, inclusief de vrijgave van PS-11A, blijft staan.

De volgorde die daaruit volgt, en die bindend is:

1. S0.6, de NAS-migratiefixture.
2. S0.7, de contractdekking, als poort P9 in de masterlijst.
3. S0 volledig groen.
4. PS-11A.
5. Integratiebewijs op PS-11A.
6. Pas daarna een nieuw besluit over PS-14.

**Consequences:** Serverwerk aan de boekencatalogus is tot dat besluit te vroeg, ook wanneer het
klein lijkt of wanneer een PS-11A-taak er langs schuurt. De twee open S0-items zijn daarmee de
enige weg vooruit: zolang S0.6 en P9 rood staan, start PS-11A niet. Dit besluit verandert niets aan
de grenzen uit DEC-128 zelf: de `media_*`-tabellen blijven audiovisueel en de mobiele beperking
blijft clientgedrag.

Afgewezen: PS-14 vast openzetten met de afspraak dat er nog niets gecommit wordt. Een fase die open
staat maar niet gebruikt mag worden is geen fase maar een uitnodiging, en precies het soort
afspraak dat een volgende sessie leest als toestemming.

---

## DEC-130: TV-instellingen en detail volgen Apple's tvOS-HIG in punten

**Date:** 2026-09-24
**Status:** accepted

**Context:** Michel noemde de instellingenvensters, seriedetail en filmdetail op zijn 77 inch tv
"nog steeds enorm opgeblazen" (DENS1) en vroeg om eerdere eigen keuzes los te laten en te doen wat
voorgeschreven wordt. De oorzaak is één getal: `TvLayoutConstants.scaleOf` klemt op 0,85, terwijl
Flutter op een Apple TV een paneel van 584 logische pixels ziet (de wrapper vermenigvuldigt met
1,85). Alles wat door die schaal gaat, komt op het scherm 1,57 keer zijn nominale waarde uit. De
getallen tegen Apple's Human Interface Guidelines (Typography, Layout, Designing for games; ook via
Context7): tvOS-tekst is standaard 29 pt en nooit onder 23 pt, Title 1 is 76 pt, een tvOS-knop is
minstens 56x56 pt. Gemeten in de app: een instellingenrij van 138 pt rond 26/22 pt tekst, een
indextegel van 160 pt met een waarderegel van 19 pt, een detailtitel van 88 pt, een actieknop van
72 pt rond een label van 27 pt en een bronregel van 20 pt.

**Decision:** `TvHig` (`lib/utils/tv_hig.dart`) zet Apple's punten één op één om: `TvHig.of`
is de ongeklemde paneelhoogte gedeeld door 1080. De instellingenrijen (via `TvSettingsDensity` in
`TvPageSurface` en `SettingsPage`), de indextegels van `TvMenuGrid`, de categoriekolom van
Uiterlijk en het informatieblok en de actierij van seriedetail en filmdetail rekenen in die punten:
Body 29 pt voor titels en labels, Caption 1 25 pt voor waarde- en metadataregels, Caption 2 23 pt
voor de kleinste regel, Title 1 76 pt voor de detailtitel, knoppen van 60 pt. Mockups 20 en 37
zijn voor deze maten niet meer leidend; waar ze kleiner tekenden dan 23 pt wint de HIG.

**Consequences:** Rijen en tegels worden lager en de tekst erin wordt op een paar plekken groter
(instellingen van 26 naar 29 pt), zodat een instellingenpagina ongeveer twee keer zoveel rijen
toont. De globale klem van 0,85 blijft voor de rest van de app staan; de rails, catalogus en Home
zijn niet omgezet. Wie die schermen op dezelfde manier wil corrigeren, rekent ze om naar `TvHig`
in plaats van de klem te verlagen, want de klem verplaatst elk scherm tegelijk.

## DEC-131: iPhone-detail in één scroll, zonder de tabs van northstar 07

**Date:** 2026-09-24
**Status:** accepted

**Context:** Michel (24 september, met een schermfoto van het seriedetail op zijn iPhone): "maak het
meer zoals tvOS maar dan mobiel, dus met beschrijving enz, maar dan niet achter tabs", en "ook voor
films". Northstar 06 (filmdetail) is al één scrollende pagina: artwork, titel, metadata, Hervatten,
Downloaden, bron, beschrijving, cast, acties. Northstar 07 (seriedetail) zet de beschrijving, cast
en acties achter een tabstrip Afleveringen / Vergelijkbaar / Extra's / Details en laat de kop weg.
DEC-090 maakt de 21 northstar-beelden leidend en vraagt voor elke afwijking een DEC.

**Decision:** Film en serie krijgen op de iPhone dezelfde pagina, in de volgorde van northstar 06:
voorvertoning, titel, tags, Afspelen of Hervatten, Downloaden (alleen film), bron, audio,
beschrijving met cast- en regieregel, de actierij, en daaronder de blokken die het TV-detail als
rails stapelt: Afleveringen (seizoenpil en rijen, alleen serie), Trailers & Extra's, Acteurs en
"Meer zoals dit". De tabstrip van northstar 07 vervalt; `mobile_episodes_tab.dart` wordt
`mobile_episodes_section.dart`. Northstar 07 blijft de referentie voor de afleveringrij zelf.

**Consequences:** De seriepagina wordt langer en scrolt; niets staat meer twee tikken diep. De
vertalingen `mobileDetail.similarTab` en `mobileDetail.extrasTab` zijn niet meer in gebruik. De
Verify-scenario's `ios.detail.northstar` en `ios.detail-episodes.northstar` maken alleen
schermafbeeldingen en veranderen niet; de comp `serie-detail-comp` (register rij 63) is hiermee
achterhaald.

## DEC-132: Home-aanbevelingen seeden uit het eigen interactielog; Tautulli blijft één adapter naast een lokaal partieel signaal en een Jellyfin-import

**Date:** 2026-09-24
**Status:** accepted

**Context:** De audit van 24 september 2026 op de Tautulli-integratie vond drie defecten en vijf
verbeteringen. De seeds voor "Omdat je X gekeken hebt" kwamen uit `fetchRecentlyWatched` van elke
online client, dus een Pleya Server-kijkbeurt nam een van de drie plekken in zonder rij op te
leveren, en een lopende serie seedde nooit omdat `isWatched` voor een serie "alles gezien"
betekent. Op de detailpagina ging de adminclient van Tautulli mee voor elk beheerd Plex-item, ook
op een tweede server die Tautulli niet monitort. Het lokale log kende alleen "afgekeken" en "uit
Verder kijken gehaald", zodat Jellyfin- en Pleya Server-profielen koud bleven tot ze in Pleya
zelf hadden gekeken.

**Decision:**

*Seeds uit het log.* De drie seed-rijen komen uit `MediaInteractions` van het actieve profiel:
de nieuwste onderscheiden evidence-sleutels met gewicht >= 0,4 binnen 30 dagen, alleen voor
servers met de capability `relatedHubs`. Een `partial`-seed heet "Omdat je X kijkt", een
`completed`-seed "Omdat je X gekeken hebt". Levert het log minder dan drie seeds, dan vult
`fetchRecentlyWatched` aan tot drie, een seed per titel; een Jellyfin-verbinding die meer dan één profiel deelt,
doet daarin niet mee. Een titel die na de play uit Verder kijken is gehaald, seedt niet.
Seeds vier tot en met zes leveren alleen kandidaten voor Top Picks.

*Eén partieel signaal, lokaal en geïmporteerd gelijk.* Een eindstop tussen 50 procent en de
kijkdrempel van de client schrijft `partial` 0,4, hoogstens één per titel per zes uur. De
cross-source-deduplicatie van de importer onderdrukt een geïmporteerd event alleen door een lokale
rij met minstens hetzelfde gewicht.

*Jellyfin als tweede adapter op dezelfde tabel.* `source = 'jellyfin'`, eigen gebruikerstoken,
geen adminbeleid, watermark op `LastPlayedDate`, geen backfill voorbij de retentiecap. Een
Jellyfin-verbinding die meer dan één profiel gebruikt, importeert voor niemand geschiedenis. De
lener niet, want dat token is niet zijn eigen login; de uitlener ook niet, want zijn
Jellyfin-gebruiker draagt vanaf dat moment ook de plays van de lener (DEC-062).

*Eén persoonsrij, gedeelde cap.* Genre-, acteur- en regisseursrijen delen twee plekken; sorteren
op genormaliseerd gewicht, bij gelijkspel genre, dan acteur, dan regisseur. Persoonsdrempel 0,7.

*De Tautulli-client volgt de gemonitorde server.* `TautulliProvider.clientForServer` geeft de
adminclient alleen voor de server die `tautulliMonitoredServer` aanwijst. "Nu aan het kijken" op
detail vergelijkt server én rating key.

**Consequences:** `ServerCapabilities.relatedHubs` (Plex en Jellyfin `true`). `WatchStateEvent`
draagt `durationMs` en `isFinal`. Drie nieuwe i18n-sleutels (`discover.becauseYouAreWatching`,
`discover.moreWithActor`, `discover.moreFromDirector`), andere locales vallen terug op Engels.
`HistorySyncCursors` krijgt rijen met `source = 'jellyfin'`; geen schemawijziging. Buiten scope
blijven: `get_home_stats`, een engine op Pleya Server, een negatief signaal uit een afgebroken
play, een rewatch-rij, een nieuw instellingenscherm. Open: P4 (devicetoken verbruikt bij een
mislukte test), P7 (client per importpagina), P9 (`owned` voor een beheerd Home-profiel) en de
Pleya Server-follow-ups `GET /items/{id}/related` en per-gebruiker watch-state. Register:
`docs/recommendations-register.md`.

## DEC-133: De avatar in de mobiele header opent de profielwisselaar

**Date:** 2026-09-25
**Status:** accepted, scherpt [DEC-023](#dec-023) aan

**Context:** Michel (25 september): "iOS account switcher op Home werkt niet, het icoon rechtsboven
doet niks." Dat klopte: sinds `86f04463` (5 september) is de avatar in `MobilePageHeader` een
kaal plaatje met automation-rol `image`. De tik was toen weggehaald omdat geen aanroeper hem
doorgaf, met de notitie dat profielwisselen in fase 6 een eigen ingang zou krijgen; die ingang is
er nooit gekomen. DEC-023 verhuisde het accountmenu naar Mijn Pleya om te voorkomen dat een
telefoon twee wisselaars heeft.

**Decision:** Een tik op de avatar opent `AccountUiActions.openProfiles`, dus hetzelfde
`ProfileSwitchScreen` als "Profiel wisselen" in Mijn Pleya. Dat is geen tweede wisselaar en geen
tweede menu, maar een tweede ingang naar dezelfde lijst, met dezelfde PIN-flow. Het geldt voor
Home en voor de Series- en Filmslanding, want die delen de header. De automation-rol van
`home.header.avatar` en `landing.header.avatar` gaat terug naar `button`.

**Consequences:** Wisselen kost op mobiel weer één tik minder. Uitloggen en de overige
accountacties blijven in Mijn Pleya, zoals DEC-023 bepaalde.

## DEC-134: De revisie-envelop reist mee, verwijderingen zijn tombstones en de prune verdwijnt onder v2

**Date:** 2026-09-24
**Status:** accepted

**Context:** De leesaudit van 24 september ([`qa/icloud-sync-audit-2026-09-24.md`](qa/icloud-sync-audit-2026-09-24.md)) toonde dat van de vier beloften
van DEC-059 alleen de prune-bescherming bestond. `PreferenceSyncCoordinator.listen()` werd in
productie nergens aangeroepen, dus geen `didChangeExternallyNotification` bereikte Dart en de
engine was poll-on-foreground. De envelop werd lokaal gestempeld maar reisde niet en werd bij
toepassen niet geraadpleegd; `reconcile()` schreef elke sleutel opnieuw, ook gelijke, waardoor een
toestel dat later naar voren kwam een oudere waarde met een verse aankomsttijd over een nieuwere
zette. Een lokale verwijdering werd door het andere toestel teruggezet. `disable()` gooide de
transport weg en `enable()` maakte geen nieuwe. De status meldde "Last sent" terwijl iCloud
uitgelogd was en een geslaagde reconcile wiste een quota-melding. De taalvoorkeur van het
Pleya-profiel (DEC-096) stond als profiel-scoped geregistreerd terwijl haar opslag een global map
met het profiel in de sleutel is, zodat zij inkomend op `user_<uuid>_pleya_profile_language_preferences`
landde, een sleutel die niemand leest. Acht `JsonPref`-sleutels ontsnapten aan de registratieguard
door een regex die geen generiek type met komma verdroeg. Het ontwerp staat in
`docs/superpowers/specs/2026-09-24-icloud-sync-repair-design.md`.

**Decision:** (1) De subscriptie op de transport is onvoorwaardelijk en wordt door `start()` en
`debugCreate()` via één `_wire` gezet; `disable()` schakelt alleen de vlag en gooit niets weg. (2)
Een v2-record draagt zijn stempel: `{"type","value","t","d"}`; een tombstone is `{"x":true,"t","d"}`.
Een record zonder `t`/`d` is van de build vóór dit besluit en telt als `legacyRevisionAt`. De
uitgebrachte build leest het formaat ongewijzigd en slaat tombstones over. (3) Bij toepassen wint
een inkomend record alleen als zijn stempel wint volgens `PreferenceRevision.stampWins`; zijn
beide kanten ongestempeld dan wint de store, zoals bij inschakelen en bij de cutover. Een winnende
remote stempel wordt lokaal overgenomen. Merge-families blijven mergen; voor hen beslist de stempel
niet. (4) `reconcile()` schrijft alleen wat lokaal strikt wint of in de store ontbreekt, en voor
merge-families alleen bij een andere waarde. Een lokale `remove` schrijft een tombstone; reconcile
herhaalt tombstones waar de store nog een ouder levend record heeft. Een tombstone aan een van beide
kanten laat ook in een merge-familie de stempel beslissen: een inkomende tombstone moet nieuwer zijn
dan de lokale wijziging, een levend record nieuwer dan de lokale verwijdering. Mislukt de lezing van
de store, dan duwt reconcile niets, meldt een fout en herhaalt de volgende trigger de poging. Een
settings-import stempelt elke geschreven sleutel met bron `import`. (5) Onder v2 is er geen prune, alleen de opruiming van tombstones ouder dan 180 dagen:
`ownsCloudKey` geeft `false`, de prune-lus draait alleen voor het v1-pad dat
`icloud_rolling_upgrade_test` bewaart. Een sleutel die de store heeft en dit toestel niet, is "nog
niet gehad" en wordt overgenomen. (6) De guard die een lokale write tijdens een remote batch liet
vallen gaat weg: de stempel ordent. (7) `_runReconcile` leest eerst `refreshAvailability()` en
stopt buiten `ready`; `apply()` stopt na het lokale stempelen bij `unavailable`; `writeSucceeded`
en `reconcileSucceeded` forceren geen `ready`; `reconcileSucceeded` laat `quota` staan. (8) Bij
`accountChanged` (en beschikbaar) worden de lokale revisies en de v1-bootstrapmarker gewist, daarna
leest de engine de store (die wint alles wat hij heeft, in de twee taalkaarten per entry, ongeacht
`u`) en duwt alleen wat het nieuwe account mist, met stempel 0. Niets lokaal wordt gewist en er is
geen partitie per account. Een heuristiek "de store bevat een record van dit toestel, dus hetzelfde
account" is na de herreview teruggedraaid: bij A, B, A duwde die de stempels uit de B-periode naar A. Een `initialSync`-notificatie wordt gevolgd door een
reconcile onder de nieuwe trigger `ReconcileTrigger.initialSync`. (9)
`pleya_profile_language_preferences` en `track_language_preferences` zijn `global` met de
merge-familie `profileKeyedMap`: draagbaar is een mapsleutel waarvan de scope het volledige Plex
Home-profiel-id `plex-home-plex.<accountUuid>-<homeUuid>` is, met twee uuids van 16 hex-tekens (wat
`StorageService.activeUserScope()` in de praktijk teruggeeft, omdat `parsePlexHomeProfileId` alleen
een home-uuid van 36 tekens herkent); `local-<uuid>`, leeg en een accountverbinding die terugviel op
de client-id van het toestel blijven thuis. Samenvoegen gaat per entry op tijdstempel `u`, in beide
richtingen als vereniging; een verwijdering reist als tombstone (een lege keuze met alleen `u`) die
na 180 dagen vervalt. De seriekaart `track_language_preferences` heeft een eigen familie
`trackLanguageMap`: dezelfde merge met daarna de cap van `TrackPreferenceStore`, inkomend en
uitgaand. Die cap staat op 100 levende serie-uitzonderingen (was 250) plus hoogstens 100
tombstones; gemeten op de draad is dat in het slechtste geval 59 KB van de 100 KB per waarde, en de
groottegrens telt UTF-8-bytes. Een taalvoorkeur die onder de vorige build is geïmporteerd, landde op de dode
sleutel `user_<scope>_pleya_profile_language_preferences` en is weg tot ze opnieuw wordt
geïmporteerd. (10) De registratieguard gebruikt `Pref(?:<[^()]*>)?\(\s*'`. Nieuw geregistreerd:
`keyboard_shortcuts` en `keyboard_hotkeys` als global; `media_version_preferences`,
`unified_source_preferences`, `preferred_unified_server` en `custom_shader_presets` als
device-local; `tv_live_tv_capability` als runtime cache. `live_tv_default_favorites` wordt global.
`default_quality_preset`, `buffer_size`, `mpv_config_text`, `mpv_config_presets`,
`global_shader_preset`, `enable_discord_rpc`, `video_player_navigation_enabled` en
`auto_check_updates_on_startup` synchroniseren niet meer maar blijven exporteerbaar
(`_deviceBoundPref`). (11) De Swift-plugins leveren events via `DispatchQueue.main.async`.

**Consequences:** Wat een gebruiker anders ziet: een wijziging op de Mac verschijnt op de Apple TV
zonder herstart; een teruggezette instelling blijft teruggezet; de statusregel toont geen tijdstip
als iCloud uitgelogd is; uit en weer aan werkt binnen één sessie; de taal van het Pleya-profiel
volgt over toestellen heen; `hidden_libraries`, `library_order` en de `library_*`-sleutels reizen
voor een Plex Home-profiel met de echte scopevorm `plex-home-plex.<16hex>-<16hex>`
(`PreferenceSyncScope.forProfile` gebruikt dezelfde `isPortableProfileScope` als de taalkaarten,
eindreview I5), met een stempel per profiel (I1). KVS neemt sleutels van hoogstens 64 bytes UTF-8 en
bewaart langere niet (herreview N1), dus de cloudsleutel draagt geen volledig profiel-id en geen
`serverId:libraryId` meer: beide worden `PreferenceSyncScope.shortId`, de eerste tien tekens van
base64url(SHA-256), en een per-bibliotheekrecord noemt zijn volledige sleutel in `k`. Een profielsleutel
wordt `__pleya_pref_v2/profile/<shortId>/library_grouping_<shortId>`, de langste 62 bytes
(`kvs_footprint_test`). De transport weigert een langere sleutel (`maxKeyBytes`), de engine telt
dat als oversize. De lange vorm heeft KVS nooit bewaard, dus er valt niets te migreren. Na de upgrade
wint voor een Plex Home-profiel het toestel dat als eerste reconcilet `hidden_libraries` en
`library_order`: beide kanten zijn ongestempeld en de store wint, dus een bewust per toestel
afwijkende inrichting (een ingeperkt kinderprofiel op de Apple TV) wordt eenmalig overschreven. Een
accountverbinding die terugviel op de client-id van het toestel blijft thuis. Wat niet is gebouwd: profielscope voor Jellyfin- en Pleya
Server-profielen (`local-<uuid>` is per toestel; `hidden_libraries`, `library_order`, `library_*`
en de taalvoorkeur reizen voor die profielen niet), een per-account-scheiding van lokale
voorkeuren, een serverId-gefilterde familie voor `unified_source_preferences` en
`preferred_unified_server`. Bekende grenzen: een toestel dat langer dan 180 dagen offline was, kan
een gewiste serie-uitzondering terugbrengen omdat de tombstone dan vervallen is, en dat geldt ook
voor een verwijdering die buiten de 100 nieuwste tombstones van de seriekaart valt; wie meer dan 100
serie-uitzonderingen had, verliest de oudste; het lokale revisieblob groeit tot
één entry per ooit geziene sleutel (op het zware account uit `kvs_footprint_test` 654 sleutels,
circa 40 KB); een reset schrijft een tombstone voor elke resetbare voorkeur, ook een die nooit gezet
was, en een verdwenen bibliotheek laat haar tombstones achter; reconcile haalt tombstones van dit
toestel (globaal en het actieve profiel) na 180 dagen uit de store, dus zulke sleutels houden hun
plek van de 1024 hoogstens een half jaar bezet, en een toestel dat langer offline was kan de
verwijdering terugbrengen; de uitgebrachte build prunet nog sleutels die hij niet kent en schrijft levende
waarden over tombstones terug. Zijn kale remove wist op dit toestel geen gestempelde lokale waarde:
de waarde blijft staan en reconcile zet haar terug in de store, waarna de uitgebrachte build haar bij
zijn volgende reconcile weer prunet. Een tombstone die hij overschrijft, zet deze build terug. Tot
alle Apple-toestellen deze build hebben, schrijven de twee builds die sleutels dus heen en weer; de
waarde blijft op het bijgewerkte toestel bestaan maar bereikt het oude niet. De releasevoorwaarde
uit DEC-060 blijft. Een wijziging die uitgelogd
is gemaakt verliest bij de volgende aanmelding van de store voor elke sleutel die de store heeft,
ook bij terugkeer naar hetzelfde account: de engine kent geen accountidentiteit, dus elke aanmelding
wist de stempels. Een tombstone die de store niet meer heeft (een uitgebrachte build schreef eroverheen)
gaat daarbij ook verloren. Een sleutel die de store mist houdt de lokale waarde. Een wijziging op een toestel met
de vorige build wordt zonder stempel geschreven en verliest van elke sleutel die een nieuwer toestel
gestempeld heeft, dus alle Apple-toestellen moeten tegelijk worden bijgewerkt. Bewijs: unit tegen
`FakeTransport`; geen simulator kan cross-device KVS bewijzen; per punt geldt `CODE CLOSED · UNIT
VERIFIED · HARDWARE OPEN` tot het recept in de spec §7 op twee toestellen is gedraaid. Register:
`docs/icloud-sync-repair-register.md`.

## DEC-135: het protocolvenster gaat open voor S1, en `server` wordt het zesde foutdomein

**Date:** 2026-09-05
**Status:** accepted

**Context:** S0 is gesloten en PS-11A is vrijgegeven ([DEC-129](#dec-129-ps-11a-is-de-eerstvolgende-fase-ps-14-blijft-gesloten-en-loopt-er-niet-naast)).
De eerste slice ervan, S1 in `docs/pleya-server-rebaseline/I-master-implementation-plan.md`, is
beheer-basis, en die kan geen regel opleveren zonder het contract aan te raken: beheerendpoints
bestaan niet, de capability `administration` bestaat niet, en zelfs de eerste commitgrens
("recovery, limiet, headers") loopt er tegenaan, want een panic hoort volgens
`docs/pleya-server-rebaseline/J-api-schema-migratie.md` J.2 als `server.internal` terug te komen en
`server` is vandaag geen geldig foutdomein. Het venster staat dicht, en er is geen moment waarop het
vanzelf opengaat.

De zeventien wijzigingen van venster 1 staan al beschreven in J.2, met per wijziging het gedrag van
een oude client tegen een nieuwe server en omgekeerd. Dit besluit voegt daar niets aan toe; het opent
het venster voor precies die zeventien en legt de toetsing aan de zes compatibiliteitsregels uit
[hoofdstuk 12.3](pleya-server-architecture.md#123-versionering-en-compatibiliteitsregels) vast.

**De toetsing.** Zestien van de zeventien zijn nieuwe optionele antwoordvelden, nieuwe endpoints of
nieuwe optionele aanvraagvelden achter een capability. Regel 1 staat het eerste toe, regel 4 en 5 de
rest zolang het aanvraagveld optioneel is en de client het pas stuurt als een capability zegt dat de
server het kent; J.2 zet die vlag per regel in de kolom "Onderhandeling". Geen enkele van de
zeventien hernoemt een veld (regel 2), verandert de betekenis van een bestaand veld (regel 3) of
voegt een enum-waarde toe aan een veld dat niet unknown-safe is (regel 6). Twee gevallen verdienen
hun eigen redenering.

`SetupRequest.server_name` raakt regel 5 recht in het gezicht: de aanvraagbody is gesloten, dus een
oude server wijst een nieuwe client af die het veld stuurt. J.2 lost dat op met een nieuw optioneel
`setup_accepts_name` op `Info`, waar de client naar kijkt voordat hij het veld stuurt. Dat is exact
het patroon dat `watch_state_ownership` al gebruikt, en het is de reden dat regel 5 en regel 1 samen
werken in plaats van elkaar tegen te spreken.

`server.internal` is de enige wijziging die aan een bestaande regel zelf komt. Het patroon op
`ErrorEnvelope.error.code` is vandaag `^(auth|library|playback|session|storage)\\.[a-z0-9_]+$` en
krijgt `server` erbij. Dat is geen enum en dus geen regel 6, maar het is wel een verruiming van iets
dat bestond, en dat vraagt bewijs in plaats van een aanname. Het bewijs is dat beide clients een
onbekende code generiek afhandelen en er niet op takken. In Dart draagt `PleyaError` de code als
`String` en is `domain` niets meer dan de helft voor de punt (`pleya_wire.dart`); de enige plek die
op een domein test is `pleya_server_auth_service.dart`, die `startsWith('auth.')` vraagt en anders
doorvalt naar de generieke fout. Aan de webkant geeft `describeError` in `pleya_web/src/lib/api/errors.ts`
voor een onbekende code "Something went wrong (code)" terug. Datzelfde bestand draagt bovendien al
`client.transport` en `client.malformed_response`, twee codes in een domein dat het contract niet
kent: de client synthetiseert ze zelf, ze komen nooit over de lijn, en ze bewijzen dat het foutpad
een onbekend domein aankan zonder te breken.

**Decision:** Het contractvenster gaat open voor **precies de zeventien wijzigingen uit J.2**, op
dezelfde manier als bij het sluiten van PS-3 (DEC-049/050/051) en bij PS-9
([DEC-122](#dec-122-het-protocolvenster-gaat-open-voor-ps-9-en-de-vriezingsformulering-ontkoppelt-van-ps-5)).
`ErrorEnvelope.error.code` krijgt `server` als zesde domein. Zodra `openapi.yaml`, de fixtures en de
gegenereerde webclient zijn bijgewerkt en `scripts/check_protocol.sh` slaagt, sluit het venster weer;
dat is taak S1.6 in de masterlijst. Wijzigingen die niet in J.2 staan vallen buiten dit venster, ook
wanneer ze tijdens S1 handig blijken.

Twee dingen die bij het openen meteen mee moeten, omdat ze anders stil verouderen. De docstring van
`PleyaError.domain` noemt vandaag vijf domeinen bij naam en moet er zes worden. En
`scripts/check_protocol.py` heeft een negatieve controle "een foutcode buiten de vijf domeinen"; die
hoort mee te schuiven naar zes en een echt ongeldig domein te blijven weigeren, want een controle die
met het contract meebeweegt zonder te blijven bijten is geen controle.

**Consequences:** S1 kan starten. `docs/pleya-server-gates.md` krijgt een zevende regel voor dit
venster, analoog aan PS-3 en PS-9. De vriezing zelf verandert niet: buiten dit venster blijft
`openapi.yaml` bevroren, en venster 2 (S2, bibliotheken en scans) vraagt een eigen besluit ook al
staat het al beschreven in J.3. `feature_level` gaat niet omhoog; venster 1 is additief en
onderhandelt per capability, precies zoals hoofdstuk 12.3 dat bedoelt.

Afgewezen: het venster in één keer openzetten voor J.2 tot en met J.7. Dat zou het venster tot het
einde van het traject openhouden, waarmee het geen venster meer is maar een afgeschafte regel.

Geaccepteerd door Michel op 5 september 2026.

*Gecorrigeerd op één punt door [DEC-136](#dec-136-venster-1-voegt-twee-foutdomeinen-toe-niet-een-settings-komt-er-naast-server-bij):
venster 1 voegt twee foutdomeinen toe en niet één. `settings.invalid_value` uit rij 2 van J.2 vraagt
`settings` naast `server`. De rest van dit besluit blijft ongewijzigd van kracht.*

---

<a id="dec-136-venster-1-voegt-twee-foutdomeinen-toe-niet-een-settings-komt-er-naast-server-bij"></a>

## DEC-136: venster 1 voegt twee foutdomeinen toe, niet één; `settings` komt er naast `server` bij

**Date:** 2026-09-05
**Status:** accepted

**Context:** [DEC-135](#dec-135-het-protocolvenster-gaat-open-voor-s1-en-server-wordt-het-zesde-foutdomein)
opent het venster voor precies de zeventien wijzigingen uit J.2 en zegt daarbij dat
`ErrorEnvelope.error.code` er één domein bij krijgt: `server`. Diezelfde beslissing noemt
`server.internal` "de enige wijziging die aan een bestaande regel zelf komt". Bij het uitvoeren van
S1 bleek dat niet te kloppen. Rij 2 van J.2 schrijft voor `PATCH /settings` de foutcode
`settings.invalid_value` voor, met veld en grens erbij, en `settings` staat net zomin in het patroon
als `server`. `docs/pleya-server-rebaseline/K-security.md` regel 33 noemt dezelfde code als toets op
regel 13, de SSRF-grens op `public_url`.

Dat is geen wijziging buiten het venster: de code stond al in de zeventien. Het is een ondertelling
in de tekst van DEC-135. De toetsing daar redeneerde over `server.internal`, zag terecht dat dat de
enige rij is die aan een bestaande regel raakt, en trok de conclusie voor het patroon te smal.

**De toetsing, opnieuw en nu voor beide.** Het patroon is geen enum, dus regel 6 is niet aan de orde
en de vraag is regel 3: verandert de betekenis van een bestaand veld. Nee. Het bewijs dat DEC-135
voor `server` gaf geldt woordelijk voor `settings`, want het gaat niet over de code maar over het
foutpad eromheen. `PleyaError` draagt de code als `String` en takt er niet op; de enige domeintest in
de app vraagt `startsWith('auth.')` in `pleya_server_auth_service.dart` en valt anders door naar de
generieke fout; `describeError` in `pleya_web/src/lib/api/errors.ts` geeft voor een onbekende code
"Something went wrong (code)". Een client die `settings.invalid_value` niet kent gedraagt zich dus
precies als een client die `server.internal` niet kent.

**Waarom dit een besluit vraagt en geen correctie is.** De domeinlijst is de enige plek in het
contract waar een venster iets verruimt in plaats van iets toevoegt. Stilzwijgend een zevende domein
bijschrijven omdat het zo uitkwam is precies wat hoofdstuk 3 verbiedt, ook wanneer de code zelf al
was goedgekeurd.

**Decision:** Venster 1 voegt **twee** foutdomeinen toe. Het patroon wordt
`^(auth|library|playback|session|settings|storage|server)\.[a-z0-9_]+$`. De zin in DEC-135 dat
`server` het zesde en enige nieuwe domein is, is hiermee gecorrigeerd; de rest van DEC-135 blijft
ongewijzigd van kracht, inclusief de begrenzing tot de zeventien rijen en het sluitmoment op S1.6.

De domeinlijst is daarmee expliciet niet gesloten. J.3 brengt `job.not_cancellable` mee en J.5
`reading.locator_invalid`, dus venster 2 en venster 4 staan voor dezelfde vraag. De regel die hier
wordt vastgelegd: **een venster dat een foutdomein toevoegt zegt dat met zoveel woorden in zijn eigen
besluit, met de compatibiliteitstoets erbij.** Een venster dat er niets over zegt voegt er geen toe.

**De controle moet twee kanten op meten.** DEC-135 vroeg de negatieve controle in
`scripts/check_protocol.py` mee te schuiven en te blijven bijten. Dat is nodig maar niet genoeg:
`plex.not_found` blijft afgekeurd of het patroon nu vijf, zes of zeven domeinen kent, dus een venster
dat een domein toevoegt zonder het patroon te verruimen zou daar niet in opvallen. Er komt daarom een
tweede controle bij, `check_error_domains`, die van elk erkend domein eist dat het er ook echt
doorheen komt, met de lijst met de hand geschreven zodat hij niet met het patroon meebeweegt.
Bewezen: met het patroon teruggezet op vijf domeinen faalt hij met twee regels, `settings` en
`server`. De afkeuringsronde krijgt er ook een geval bij, `client.transport`: een code die de
webclient zelf verzint en die het contract nooit mag accepteren.

**Consequences:** `openapi.yaml` draagt zeven domeinen en twee fixtures die ze vastleggen
(`error_server_internal.json`, `error_settings_invalid_value.json`). De docstring van
`PleyaError.domain` noemt er zeven in plaats van de zes die DEC-135 vroeg, en zegt er nu bij dat de
lijst niet gesloten is. `docs/pleya-protocol-v1.md` hoofdstuk 7.1 krijgt beide codes in het
coderegister. `docs/pleya-server-gates.md` sectie 7 vermeldt beide domeinen in plaats van één.
`feature_level` gaat niet omhoog, om dezelfde reden als in DEC-135.

Afgewezen: `server.settings_invalid_value`, waarmee het venster op zes domeinen zou blijven en
DEC-135 letterlijk waar. Dat verplaatst het probleem twee vensters verderop naar `job` en `reading`,
en het maakt de code een samenstelling die niets meer over de resource zegt. Ook afgewezen: de code
weglaten tot een later venster, want dan is S1.2 niet af en kan het venster niet sluiten op S1.6.

Geaccepteerd door Michel op 5 september 2026, in de keuzeronde over het foutdomein van
`PATCH /settings`.

---

## DEC-137: protocolvenster 1 gaat dicht; de laatste drie rijen en wat ze wel en niet vastleggen

**Date:** 2026-09-05
**Status:** accepted

**Context:** [DEC-135](#dec-135-het-protocolvenster-gaat-open-voor-s1-en-server-wordt-het-zesde-foutdomein)
opende het venster voor precies de zeventien wijzigingen uit J.2 van het re-baseline-pakket, met het
sluitmoment op S1.6. [DEC-136](#dec-136-venster-1-voegt-twee-foutdomeinen-toe-niet-een-settings-komt-er-naast-server-bij)
corrigeerde die opening op één punt. Veertien van de zeventien rijen zijn geland in S1.1 tot en met
S1.5 en S1.8. Dit besluit landt de laatste drie en sluit het venster.

De drie zijn rij 1 (`capabilities.administration`), rij 10 (`SetupRequest.server_name` plus
`Info.server.setup_accepts_name`) en rij 15 (`capabilities.mcp` plus
`Server.mcp{enabled, url, tool_count}`).

**De compatibiliteitstoets langs de zes regels van hoofdstuk 3.**

Regel 1, een nieuw optioneel antwoordveld: `administration`, `mcp`, `setup_accepts_name` en
`Server.mcp` zijn alle vier antwoordvelden en geen ervan is verplicht om te lezen. `Capabilities`
draagt geen `additionalProperties: false`, `Info.server` en `ServerDetail` evenmin. Een client die
ze negeert werkt door; dat is gemeten en niet aangenomen, met een fixture die de Dart-wiretypes
parseren zonder dat `PleyaCapabilities` een veld erbij krijgt.

Regel 2 en 3: er wordt niets hernoemd, verwijderd of van betekenis veranderd. `Server.name` blijft
wat het was; `server_name` bij setup zet die naam en verandert hem niet van betekenis.

Regel 4, een nieuw verplicht aanvraagveld: `server_name` is optioneel, en de default reproduceert het
oude gedrag letterlijk. Zonder het veld blijft de omgevingswaarde gelden met bron `env`, precies
zoals vóór deze wijziging. Dat is getoetst met een test die de bron leest en niet alleen de waarde,
want een implementatie die bij elke setup de omgevingswaarde wegschrijft zou op de waarde groen staan
en de instelling voorgoed op `db` zetten.

Regel 5, de gesloten aanvraagbody: `SetupRequest` houdt `additionalProperties: false`, en daarom
bestaat `info.server.setup_accepts_name`. Een client stuurt `server_name` pas als die vlag waar is.
De vlag staat op `Info` en niet in `capabilities`, want het is geen functie die aan of uit staat maar
een eigenschap van één endpoint, en `Info` is wat een client vóór het inloggen ziet.

Regel 6, enums: geen van de drie rijen voegt een enumwaarde toe.

**Twee dingen die dit besluit expliciet niet doet.**

`capabilities.mcp` staat op `false` en `Server.mcp` draagt `enabled: false` met `tool_count: 0`. Er
komt geen MCP-endpoint bij, geen tool en geen route. De laag is slice S16, en die bouwen omdat de
vlag er nu staat zou vooruitbouwen zijn. Wat hier wél gebeurt is de **vorm** vastleggen, en dat is de
enige reden dat het in dit venster hoort: het contract is bevroren zodra dit venster sluit, en een
boolean plus een object van drie velden zou anders een eigen venster kosten. Het object staat er
daarom altijd voor een beheerder en niet pas wanneer de laag aanstaat: een afwezig object zegt "deze
server kent de vraag niet", en dat wordt straks onwaar terwijl het antwoord hetzelfde blijft.

`capabilities.administration` is één vlag voor zes routes en niet zes vlaggen. De routes kwamen in
vier slices maar binnen één venster, en een client die ze los zou moeten onderhandelen krijgt zes
vragen met altijd hetzelfde antwoord. De vlag is bovendien netheid en geen beveiliging: hij zegt of
een client een beheerscherm toont, en de server weigert daar los van met `404` voor wie er niet bij
mag (hoofdstuk 16.4, regel 16 tot en met 26).

**Waarom `server_name` bij setup gedrag krijgt en niet alleen een schema.** J.2 rij 10 noemt het veld
zonder te zeggen wat de server ermee doet. Een schema zonder gedrag is een belofte die niemand
nakomt, en de contractpoort zou hem doorlaten omdat hij alleen naar de vorm kijkt. De keuze is
daarom dat setup de instelling `server_name` werkelijk wegschrijft, met dezelfde grenzen als
`PATCH /settings` en via dezelfde parser, zodat de twee niet uit elkaar kunnen lopen. De controle
staat **vóór** het inwisselen van de setupcode: die code is eenmalig, dus een naam van
vijfenzestig tekens zou hem anders opbranden en een eigenaar zonder naam achterlaten.

Het bestaansrecht van het veld is dat setup het enige moment is waarop er nog geen beheerder is die
`PATCH /settings` kan doen. Een server die "Pleya" heet tot iemand hem hernoemt is precies het soort
ding dat niemand hernoemt.

**Decision:** protocolvenster 1 is **gesloten**. `docs/pleya-protocol/v1/openapi.yaml` is weer
bevroren tot een besluit een volgend venster expliciet opent, en de zeventien rijen van J.2 zijn
alle zeventien geland. Een wijziging die hierna nodig blijkt is een nieuw venster met een eigen
besluit en een eigen toetsing langs de zes regels, ook wanneer hij klein is en ook wanneer hij bij
S1 hoort.

`feature_level` blijft 1, om dezelfde reden als in DEC-135 en DEC-136: het niveau zegt wat de
implementatie begrijpt, en `capabilities` blijft leidend voor wat er werkelijk is.

**Consequences:** `openapi.yaml` draagt `Capabilities.administration` en `Capabilities.mcp`,
`Info.server.setup_accepts_name`, `SetupRequest.server_name` en `ServerDetail.mcp`. Twee fixtures
komen erbij (`info_administration.json`, `setup_request_with_name.json`) en
`server_detail_admin.json` draagt het mcp-object; de manifestlijst gaat van 62 naar 64, en de
telling in `test/pleya_server/pleya_wire_contract_test.dart` mee. `SetupRequest` komt op de lijst van
uitgestelde schema's in dat bestand: de Flutter-app stelt zijn setupbody als een letterlijke map
samen en heeft er geen wiretype voor, en op web hoort het veld bij de setup-wizard van slice S11.
De gegenereerde TypeScript maakt beide capability-vlaggen verplicht, dus de fixtures in
`Navigation.test.ts` en `navItems.test.ts` dragen ze. `docs/pleya-protocol-v1.md` hoofdstuk 5 toont
de drie nieuwe velden met hun uitleg, 6.1 beschrijft `server_name` met zijn volgorde-eis, en 17b
telt tien beheervelden in plaats van acht: `web_origin` was er met S1.8 al bij gekomen zonder dat de
prozatelling meebewoog, en regel 17 van de autorisatiematrix telt ze daarom niet meer op.

Afgewezen: `capabilities.mcp` pas met slice S16 toevoegen. Dat is verdedigbaar op scope maar duur op
proces: het kost een heel protocolvenster, met besluit en compatibiliteitstoets, voor één boolean en
één object waarvan de vorm nu al vastligt. Ook afgewezen: `server_name` als schema zonder handler,
waarbij S11 het gedrag zou bouwen. Dan staat er tot die slice een veld in het contract dat de server
aanneemt en weggooit, en dat is erger dan geen veld.

Geaccepteerd door Michel op 5 september 2026, met het vrijgeven van S1.6 als sluitstuk van S1.

---

## DEC-138: het protocolvenster gaat open voor S2, en `job` wordt het achtste foutdomein

**Date:** 2026-09-06
**Status:** accepted

**Context:** S1 is dicht en protocolvenster 1 is gesloten met [DEC-137](#dec-137-protocolvenster-1-gaat-dicht-de-laatste-drie-rijen-en-wat-ze-wel-en-niet-vastleggen).
De eerstvolgende slice, S2 (bibliotheken, opslag, scans), kan geen regel opleveren zonder het
contract aan te raken: al de eerste commit die dit venster nodig heeft (S2.2, CRUD op `/libraries`)
breidt `Library` uit en voegt drie endpoints toe. Het venster staat dicht, en er is geen moment
waarop het vanzelf opengaat.

De tien wijzigingen van venster 2 staan al beschreven in
`docs/pleya-server-rebaseline/J-api-schema-migratie.md` J.3, met per wijziging het gedrag van een
oude client tegen een nieuwe server. Dit besluit voegt daar niets aan toe; het opent het venster voor
precies die tien, op dezelfde manier als bij S1 (DEC-135): in één keer voor de hele tabel, ook al
landt de implementatie verspreid over S2.2 tot en met S2.6.

**De toetsing.** Alle tien zijn nieuwe optionele antwoordvelden, nieuwe endpoints of nieuwe optionele
aanvraagvelden achter de bestaande capability `administration` (regel 1, 4 en 5). Geen enkele
hernoemt een veld (regel 2), verandert de betekenis van een bestaand veld (regel 3) of voegt een
enum-waarde toe aan een veld dat niet unknown-safe is (regel 6): `Library.managed` en
`Scan.state`/`Job.state` zijn dat expliciet wel, met `x-unknown-safe: true`, precies zoals
`LibraryKind` dat al deed.

`POST /libraries` raakt regel 5 (gesloten aanvraagbody) recht: `title`, `kind`, `root_paths[]` en de
twee optionele scanvelden, en niets anders. `PATCH /libraries/{id}` is dezelfde vorm met alles
optioneel. Geen van beide voegt een verplicht veld toe aan een bestaande body (er is geen bestaande
POST/PATCH op `/libraries`), dus regel 4 is hier niet van toepassing in plaats van geschonden.

**`job` is het enige nieuwe foutdomein.** Het patroon op `ErrorEnvelope.error.code` gaat van
`^(auth|library|playback|session|settings|storage|server)\.[a-z0-9_]+$` naar diezelfde zeven plus
`job`. De overige nieuwe codes vallen binnen bestaande domeinen: `library.slug_taken`,
`library.not_empty`, `library.confirm_mismatch` en `library.not_config_managed` in `library`
(dat laatste komt met S2.5, adopt), `storage.root_not_offered` in `storage` (beide bestonden al
sinds vóór venster 1). Alleen `job.not_cancellable` (S2.4) opent het nieuwe domein. Dat is dezelfde
soort verruiming als `server` bij DEC-135: geen enum en dus geen regel 6, maar wel bewijsplichtig.
Het bewijs is identiek aan dat van DEC-135: beide clients behandelen een onbekend domein generiek
(`PleyaError.domain` in Dart is niets meer dan de helft vóór de punt, en `describeError` op web geeft
voor een onbekende code een generieke melding) en takken nergens op het domein zelf.

Een tweede geval verdient zijn eigen redenering: `library.scan_in_progress` staat al sinds vóór dit
venster in het register (het is de "dode code" die S2.4 zijn zender geeft, `POST
/libraries/{id}/scan`). Dat is geen contractwijziging: de code bestond al, alleen zonder route die
hem ooit stuurde, en dus geen aparte regel in deze toetsing.

**Decision:** Het contractvenster gaat open voor **precies de tien wijzigingen uit J.3**, op dezelfde
manier als bij S1 (DEC-135) en bij PS-3 en PS-9 daarvoor. `ErrorEnvelope.error.code` krijgt `job` als
achtste domein, pas van kracht zodra S2.4 `job.not_cancellable` daadwerkelijk stuurt.
`scripts/check_protocol.py` en de docstring van `PleyaError.domain` schuiven van zeven naar acht
domeinen mee op het moment dat die code landt, niet eerder: een domein reserveren vóór er een code in
zit zou de negatieve controle "een foutcode buiten de domeinen" een domein laten doorlaten dat het
register nog niet kent. Zodra `openapi.yaml`, de fixtures en de gegenereerde webclient zijn
bijgewerkt en `scripts/check_protocol.sh` slaagt voor de laatste van de tien, sluit het venster weer;
dat is taak S2.6 in de masterlijst. Wijzigingen die niet in J.3 staan vallen buiten dit venster, ook
wanneer ze tijdens S2 handig blijken.

`feature_level` gaat niet omhoog: venster 2 is additief en onderhandelt per capability, en de
bestaande `administration`-vlag dekt het hele oppervlak al sinds venster 1. Er komt geen nieuwe
capability bij; S2 voegt beheeroppervlak toe aan een klasse die al bestaat, net zoals gebruikersbeheer
en instellingen dat bij S1 deden.

**Consequences:** `docs/pleya-server-gates.md` krijgt een achtste regel voor dit venster, analoog aan
S1. De vriezing zelf verandert niet: buiten dit venster blijft `openapi.yaml` bevroren, en venster 3
(S3, boeken) vraagt een eigen besluit ook al staat het al beschreven in J.4.

Afgewezen: het venster per commitgrens apart openen (één besluit voor S2.2, één voor S2.3, enzovoort).
Dat zou zes besluiten kosten voor tien wijzigingen die J.3 al als één samenhangende tabel beschrijft,
en het is precies de reden dat DEC-135 het venster voor S1 ook in één keer opende.

Geaccepteerd door Michel op 6 september 2026, met het vrijgeven van S2.2 als eerste landing.

---
---

## Hernummering bij de completion-re-baseline van 20 september 2026

De serverintegratiebranch gebruikte DEC-096 tot en met DEC-113 terwijl het actuele `main` die
nummers inmiddels eveneens had uitgegeven. `main` blijft de nummerauthority. De dubbele
serverkopie van het taalbesluit (oud DEC-109) is niet opnieuw opgenomen; die verwijst voortaan
naar het oorspronkelijke DEC-096. De zeventien unieke serverbesluiten zijn als volgt verplaatst:

| Oude server-DEC | Nieuwe DEC | Onderwerp |
| --- | --- | --- |
| 096 | 117 | refreshtokenrotatie met respijtvenster |
| 097 | 118 | open PS-5-hardwarecriterium blokkeert PS-9 niet |
| 098 | 119 | rollen- en rechtenmodel voor PS-9 |
| 099 | 120 | intrekkingsregister |
| 100 | 121 | gebruikersbeheer-API |
| 101 | 122 | protocolvenster PS-9 |
| 102 | 123 | `sid` door de authketen |
| 103 | 124 | sessie-inzage en -intrekking |
| 104 | 125 | legacy-sessies |
| 105 | 126 | endpoint- en autorisatiematrix |
| 106 | 127 | PS-4E, PS-7N en PS-7A |
| 107 | 128 | e-books als serverdomein |
| 108 | 129 | PS-11A vóór PS-14 |
| 109 | 096 | taalvoorkeuren; duplicaat van `main` verwijderd |
| 110 | 135 | protocolvenster S1 open |
| 111 | 136 | foutdomeinen van venster 1 |
| 112 | 137 | protocolvenster 1 dicht |
| 113 | 138 | protocolvenster S2 open |

De laatste vier rijen zijn op 25 september 2026 twee keer opgeschoven, omdat `main` in dezelfde
periode ook nummers uitgaf. Bij de eerste main-sync werden ze DEC-133 tot en met DEC-136, omdat
`main` DEC-130, 131 en 132 al had gepubliceerd. Bij de tweede main-sync bleek `main` ook DEC-133
(avatar opent de profielwisselaar) en DEC-134 (iCloud-revisie-envelop) te gebruiken, en schoven ze
door naar DEC-135 tot en met DEC-138. De tabel toont de huidige nummers. Een verwijzing naar
DEC-133 of DEC-134 van vóór die tweede sync die over een protocolvenster of foutdomeinen gaat, bedoelt
dus DEC-135 of DEC-136.

### Hernummering van de dubbele DEC-118 en DEC-119

De tabel hierboven gaf de serverlijn op 20 september 2026 DEC-118 en DEC-119. `main` kende die
toewijzing nog niet en gaf dezelfde twee nummers op 22 en 24 september zelf uit, voordat PR #94 de
serverlijn op 25 september naar `main` bracht. Sindsdien stonden er vier besluiten onder twee
nummers. De serverbesluiten houden hun nummer: hun ankerlinks staan in `STATUS.md`,
`docs/CHANGELOG.md` en de serverdocumenten, en migratie `0007_users_sessions.sql` noemt DEC-119 in
tekst waarvan de checksum vastligt. De twee app-besluiten zijn verplaatst:

| Oude DEC | Nieuwe DEC | Onderwerp | Commits met het oude nummer |
| --- | --- | --- | --- |
| 118 | 147 | `background_downloader`-pin naar een eigen spiegel | 2723ad72, 4f9c69f2 |
| 119 | 148 | tvOS vóór de iOS-stappen I7 tot en met I10 naar TestFlight | 20cf7eac, 53756b16 |

DEC-118 is nu alleen nog het open PS-5-hardwarecriterium en DEC-119 alleen nog het rollen- en
rechtenmodel voor PS-9. Een kale "DEC-118" in tekst van vóór deze wijziging die over de
`background_downloader`-spiegel gaat, bedoelt DEC-147. Een kale "DEC-119" over tvOS vóór I7 tot en
met I10 bedoelt DEC-148, en een kale "DEC-119" over Home en Verder kijken bedoelt DEC-144 (zie de
regel onder die kop). DEC-146 is overgeslagen: het besluit over het sluiten van S2 stond onder dat
nummer klaar toen deze nummers werden toegekend.

## DEC-139: Apple TV blijft op 1,85; te grote vlakken worden gericht verdicht via `TvHig`

**Date:** 2026-09-25
**Status:** accepted. Amendement op [DEC-028](#dec-028-de-apple-tv-vergroting-gaat-van-200-naar-185-en-verder-verandert-er-niets) en [DEC-130](#dec-130-tv-instellingen-en-detail-volgen-apples-tvos-hig-in-punten)

**Context:** Michel fotografeerde build 303 op de 77 inch tv en vond de interface opnieuw
opgeblazen (VIS-0925-G). De vraag was of de wrapper van DEC-028 (1,85, canvas 1038x584) omlaag moest.

De hardwaremeting (log `ekeb2`, build 305, Apple TV 4K op 4K-uitvoer) legt de keten vast:
UIScreen 1920x1080 punten, nativeBounds 3840x2160, scale 2,0; de FlutterView is 3840x2160 fysiek
bij dpr 2,0; binnen `_AppleTvScale` 1037,8x583,8 logisch bij dpr 3,7; `scaleOf` 0,85 (ruw 0,54) en
`TvHig.of` 0,54. De effectieve maat op het scherm is daarmee per soort waarde verschillend: tokens
via `scaleOf` komen op 1,5725 keer hun nominale waarde, Material-onderdelen zonder TV-maatvoering op
1,85 keer, en `TvHig`-waarden en de `NoticeHost` (die buiten de wrapper stond) op 1,0 keer. De
opgeblazen indruk zit dus niet in de wrapper zelf maar in de schermen die nog op `scaleOf` rekenen
rond te kleine tekst of te veel lucht. DEC-028 leidde dpr 4 op een 4K-toestel af; de meting geeft
2,0 voor de FlutterView en 3,7 binnen de wrapper.
Gemeten in Apple-punten op het toestel staat Home al vrijwel op de HIG: zes posters van 231 pt met
41 pt ertussen, zijkant 75,5 pt, en de topnav is met 52 pt zelfs lager dan de tabbalk van 68 pt.
Instellingenrijen zijn sinds DENS1 60 en 92 pt rond tekst van 29 en 25 pt. Wat wel te groot of te
krap is: Mijn Pleya-tegels van 151 pt met een titel van 23,6 pt en een ondertitel van 18,9 pt,
cataloguskaarttekst van 22 en 18 pt, een hero-CTA-label van 25 pt, veel verticale lucht tussen
paginatitel, sectielabel en kaart in Instellingen, en `NoticeHost`, die buiten `_AppleTvScale`
staat en daardoor op 14 en 13 pt rendert. Drie globale opties zijn doorgerekend. Een wrapper van
1,5 verkleint alles met 19%, ook de tekst (Body naar ongeveer 23,5 pt). Een wrapper van 1,0 zet
Material-oppervlakken als OSD, dialogen en sheets op telefoonmaat. De klem van 0,85 eraf haalt 36%
van alle tokens af, wat DEC-130 al uitsloot. Alle drie breken `tv_discovery_density_test` en de
goldens op 1038x584. Ter vergelijking: Android TV en Fire TV rekenen op 960x540 dp, dus 2x, en
Plex, Infuse, Netflix en de Apple TV-app bieden geen zoom- of density-instelling.

**Decision:** De wrapper blijft 1,85 en de klem blijft staan. Wat te groot is, gaat per oppervlak
naar `TvHig`-punten, zoals DEC-130 voorschrijft:

- Instellingen: rijen van 60/92 naar 56/80 pt, minder ruimte tussen paginatitel, sectielabel en
  kaart, compactere categorieën.
- Mijn Pleya-tegels naar de maat van `TvMenuGrid` (ongeveer 100 pt) met Body- en Caption 1-tekst.
- Cataloguskaarttekst naar het HIG-minimum van 23 pt, het hero-CTA-label naar Body (29 pt).
- `NoticeHost` binnen `_AppleTvScale`. Buiten de wrapper stond hij op 1,0 keer: de TV-laag rekent
  met `scaleOf`, maar zag daar een canvas van 1080 hoog en kwam op 14 en 13 pt uit, ver onder het
  HIG-minimum van 23 pt. Binnen de wrapper komt dezelfde laag op 1,5725 keer, zo'n 22 en 20 pt.
  Dat is nog net onder 23 pt, maar in lijn met de rest van de app; een eigen HIG-omzetting van de
  meldingen is een aparte stap.

**Consequences:** De tekst blijft op HIG-maat en de lucht eromheen krimpt. Goldens van de geraakte
schermen worden stale en gaan via `goldens.yml` opnieuw. De meting van `ekeb2` bevestigt dat 1,85
op het toestel 1038x584 logische pixels geeft (DPR1); de engine, de DPR en de opbouw van
`_AppleTvScale` en `scaleForHeight` blijven ongewijzigd. Alleen de doc-comment bij `_AppleTvScale`,
die nog dpr 1,0 en een halvering beschreef, is naar deze meting gecorrigeerd.

**Amendement 25 september 2026 (VIS-0926-S1):** op de 77 inch tv (build 304) bleek de
verdichting van de instellingen te ver te gaan. Titel en waarderegel raakten elkaar bijna en de
kaart van Uiterlijk > Startscherm stopte op 836 van de 1020 pt die boven de veilige rand
beschikbaar zijn. De regels van dit besluit blijven staan: alleen `TvHig`-punten, geen wijziging
aan engine, DPR, `_AppleTvScale` of `scaleForHeight`, en de tekst blijft op Body en Caption 1.
Wat verandert is de lucht. Rijen worden 70 en 106 pt (16 pt inzet, titelregel 38 pt, waarderegel
36 pt), het sectielabel 28 pt erboven en 12 pt eronder, en de categorierail krijgt een pil van
92 pt met 16 pt ertussen. Op Uiterlijk komt er 12 pt tussen paginatitel en kolommen en 6 pt extra
tussen label en kaart. Apple geeft voor tvOS geen vaste rijhoogte; de maat volgt uit de ruimte op
1038x584: zes rijen vullen de kolom tot 20 pt boven de veilige rand. Rijen rekken niet mee met de
pagina, dus een pagina met meer rijen scrolt op dezelfde hoogte.

## DEC-140: iPhone film- en seriedetail naar de mockups D-01 tot en met D-03b, amendement op DEC-090 en DEC-131

**Date:** 2026-09-28
**Status:** accepted. Amendement op [DEC-090](#dec-090-ios-unified-2026-northstar-bevroren-21-mockups-bindend-voor-de-iphone-interface) en [DEC-131](#dec-131-iphone-detail-in-één-scroll-zonder-de-tabs-van-northstar-07)

**Context:** DEC-131 zette film en serie op de iPhone al in één scroll zonder de tabs van
northstar 07, maar de opbouw bleef verder die van northstar 06: een 16:9-voorvertoningskaart,
volle-breedte CTA-capsules, een losse Downloaden-capsule en bij series een inline afleveringenlijst
met seizoenpil. Vier nieuwe mockups (`D-01-film`, `D-02-audio-sheet`, `D-03-serie`,
`D-03b-serie-scroll`, gebouwd als HTML in de scratchpad) werken de pagina verder uit: een staande
poster die overloopt in een waas uit de poster zelf, echte scores per backend in plaats van alleen
de RT-chip, een activiteitskaart, een techniektabel waarin een audio- of ondertitelkeuze niets
afspeelt maar meegaat naar de volgende start vanaf de pagina, Plex-recensies en een seizoensrij die naar een eigen
seizoenspagina navigeert in plaats van de afleveringen inline te tonen. Michel bekeek de vier
mockups en reageerde met "akkoord" (28 september 2026). Op de vraag of de scores aantikbaar moeten
zijn: "nee scores hoeven niet aantikbaar te zijn".

**Decision:** De iPhone film- en seriedetailpagina krijgen de volgende opbouw:

- Poster-hero met waas: de staande poster loopt onderaan over in een vervaagde versie van
  zichzelf, die overgaat in de paginaondergrond.
- Scorerij met echte iconen per backend (IMDb, Rotten Tomatoes critic/audience, TMDB, community),
  niet aantikbaar.
- Hoofdknop (Afspelen of Hervatten) plus, zodra er voortgang is, een aparte "vanaf begin"-actie.
- Actierij film: Kijklijst, Trailer, Beoordeel, Bekeken, Downloaden, Meer. Actierij serie: dezelfde
  rij zonder Downloaden; seizoen downloaden, Delen en Aanvragen staan bij een serie onder Meer.
- Bronregel zoals die nu al bestaat.
- Activiteitskaart (alleen Plex, alleen voor de eigenaar of een beheerder).
- Techniektabel (video, audio, ondertiteling). Een audio- of ondertitelkeuze start niets. Ze gaat
  mee als voorkeursspoor wanneer je vanaf deze pagina afspeelt en telt dan in de volgorde van
  DEC-109 (vastgelegd in `test/services/detail_pick_precedence_test.dart`): sessie, dan de onthouden
  serievoorkeur, dan de profieltaal, dan de keuze op de pagina, dan de standaard van de server.
  Als serievoorkeur opgeslagen wordt de keuze alleen met "per serie onthouden" aan; dan staat ze
  zelf in de laag van de serievoorkeur. Bij ondertiteling gaat een gewenste profieltaal die niet op
  het bestand staat voor: dan de terugvaltaal van het profiel of uit, en de keuze op de pagina telt
  niet. De tabel toont wat de speler met die volgorde kiest, en het keuzevenster belooft alleen
  onthouden als dat ook gebeurt.
- Recensies (alleen Plex).
- Seizoensrij die per seizoen een eigen seizoenspagina opent, in plaats van de afleveringen en de
  seizoenpil inline te tonen.
- Titelbalk die bij scrollen verschijnt zodra de poster-hero uit beeld is.

**Consequences:** Dit vervangt de 16:9-voorvertoningskaart en de losse Downloaden-capsule van
northstar 06. Op de seriepagina vervallen de inline afleveringenlijst en de seizoenpil die DEC-131
nog aanhield; die afleveringen staan voortaan op de eigen seizoenspagina. Delen verhuist van de
actierij naar Meer. De vier mockups en hun HTML-bron staan vanaf deze taak in
`docs/assets/ios-unified/detail-2026/`.

## DEC-141: Emby als variant van de Jellyfin-backend

**Date:** 2026-10-02
**Status:** accepted. Stelt de laatste zin van de cross-server-paragraaf in [DEC-063](#dec-063) bij ("Pleya heeft geen Emby-backend").

**Context:** Michel wil Emby-servers kunnen toevoegen. Jellyfin is in 2018 geforkt van Emby 3.5 en
de twee delen nog steeds het grootste deel van hun REST-API. Een eigen `MediaBackend.emby` of
`ConnectionKind.emby` zou alle exhaustieve switches raken (ruim dertig bestanden, plus Drift,
downloads en watchlist). Een nieuwe `ConnectionKind` valt in `credential_vault.dart` bovendien
terug op onversleutelde opslag van het token.

De verschillen zijn op twee manieren vastgesteld. Eerst tegen de OpenAPI-specificatie van Emby 4.10.1
(`Resources/OpenApi/openapi_v3.json` in `MediaBrowser/Emby.SDK`), daarna met
`test/live/emby_live_test.dart` tegen een echte `emby/embyserver` 4.9.3 in Docker. Die test doorloopt
de echte auth-service en client: inloggen, bibliotheken, filters, details, extra's, zoeken, direct
play, transcode, ondertitels, voortgang, hervatten, kijkstatus, favorieten, playlists, collecties en
metadata bewerken. Eindstand 77 van 77 tegen Emby. Dezelfde test met `PLEYA_LIVE_EXPECT=jellyfin`
haalt 74 van 74 tegen Jellyfin 12.1, dus de Emby-takken laten Jellyfin ongemoeid.

**Decision:** Emby draait op `MediaBackend.jellyfin`. `JellyfinConnection` krijgt `isEmby`
(JSON-veld, ontbreekt het dan is het `false`), gevuld door de probe: Jellyfin stuurt
`ProductName: "Jellyfin Server"`, Emby 4.9 stuurt geen ProductName en dan beslist de versie (Emby
4.x, Jellyfin 10.x en hoger). De client vertakt alleen waar Emby aantoonbaar anders is:

| Jellyfin | Emby | Wat er live misging zonder vertakking |
| --- | --- | --- |
| `/Users/Me` | `/Users/{uid}` | 500, gezondheidscheck en validatie faalden |
| `/UserItems/Resume`, `/UserPlayedItems/{id}`, `/UserItems/{id}/Rating` | `/Users/{uid}/Items/Resume`, `/Users/{uid}/PlayedItems/{id}`, `/Users/{uid}/Items/{id}/Rating` | 404 |
| `/Items/{id}/LocalTrailers`, `/Items/{id}/SpecialFeatures` | onder `/Users/{uid}/Items/{id}/` | 404, extra's stil leeg |
| `/Items/Filters` | `/Genres`, `/OfficialRatings`, `/Tags`, `/Years` samengevoegd; een geweigerde lijst valt alleen zelf weg | 404 kwam als fout in de filterweergave |
| `PlaySessionId` optioneel | verplicht bij `/Sessions/Playing` en `/Progress` | 400 "Value cannot be null. (Parameter 'key')"; externe speler en offline-sync sturen er geen, Emby krijgt dan `pleya-{deviceId}-{itemId}` |
| geen verbergen uit Verder kijken | `POST /Users/{uid}/Items/{id}/HideFromResume?Hide=true` | nieuw: `continueWatchingRemoval` staat aan voor Emby |
| LAN `who is JellyfinServer?` | `who is EmbyServer?` (zelfde poort 7359, zelfde antwoordvorm) | Emby antwoordt niet op de Jellyfin-vraag |
| jaar, scores en kijkdatum komen vanzelf mee in een lijst | alleen als `Fields` erom vraagt (`_embyListFields`) | toegevoegd 22 december 2026: Verder kijken stond op toevoegdatum, unified had geen jaar |
| scrubbeelden met `ApiKey`; `api_key` staat uit vanaf 12.0 | kent alleen `api_key` | toegevoegd 22 december 2026: 401 op Jellyfin 12 |

De `MediaBrowser`-headerwaarde gaat voor Emby ook mee als `X-Emby-Authorization`, de header die
Emby documenteert. Emby 4.9 accepteert de gewone `Authorization` ook. `scrubThumbnails` staat uit
voor Emby; trickplay bestaat daar niet en BIF is nog niet aangesloten.

Een fout die beide servers raakte kwam ook boven: `uploadItemImage` stuurde ruwe bytes, terwijl
Jellyfin (`GetFromBase64Stream` in `ImageController`) en Emby de body als base64 lezen. Ruwe bytes
gaven op beide een 500. De upload stuurt nu base64.

Op tvOS is de nieuwe Emby-tegel bewezen met `tvos.settings.add-connection-grid` (vijf keer PASS op
de tvOS 26.5-simulator). Dat scenario assert de beginfocus nu pas na een `wait_until`: de focus komt
een frame na het openen van de route, en met een tegel meer verloor de directe assert die race in
twee van zes runs.

Omdat de backend gelijk blijft, lopen Emby-bronnen mee in grouping, identiteit, catalogus, zoeken en
bronkeuze. Een film op Plex, Jellyfin en Emby met hetzelfde TMDB-id wordt één groep met drie bronnen
(test in `unified_grouping_service_test.dart`). Alleen label en badge moeten het verschil zien:
`ConnectionRegistry` zet het server-id in `embyServerIds` zodra een opgeslagen Emby-verbinding wordt
ingelezen (dus ook bij een koude start of een offline server), `JellyfinClient` doet dat bij een
nieuwe verbinding, en `backendDisplayLabel` en `BackendBadge` lezen die set. De bronkiezer toont het backendwoord zodra de labels verschillen, dus ook bij alleen
Jellyfin plus Emby. De twee kopieën van `backendDisplayLabel` zijn samengevoegd.

**Consequences:** QuickConnect (`/QuickConnect/Enabled` geeft 404) en `/MediaSegments` vallen op
Emby stil terug: geen knop, geen markers. Niet gebouwd: Emby Connect, BIF-scrubthumbnails en
intro-markers via chapter `MarkerType`. Een Emby-server die vóór deze wijziging als Jellyfin is
toegevoegd, heeft `isEmby: false` en krijgt op `/Users/Me` een 500. De health check vraagt dan
`/System/Info/Public` op en zet de vlag alleen als dat antwoord van hetzelfde server-id komt en
Emby identificeert; de nieuwe vlag wordt direct opgeslagen. Een transportfout (timeout, DNS, TLS)
leidt nooit tot detectie en een echte Jellyfin met een falende `/Users/Me` blijft Jellyfin
(`jellyfin_emby_migration_test.dart`, live bewezen tegen beide servers). De Emby-teksten staan in
alle zestien talen, afgeleid van de bestaande Jellyfin-vertaling. Live TV is niet live getest
(geen tuner in de testserver); de gebruikte paden `/LiveTv/Channels` en `/LiveTv/Programs` staan wel
in de Emby-specificatie. Twee Emby-eigenaardigheden zonder gevolg voor de app: een collectie
aanmaken met de naam van een eerder verwijderde geeft een SQLite-500, en items korter dan de
minimale hervatduur (standaard 5 minuten) bewaren geen positie, net als bij Jellyfin.

## DEC-142: Pleya Assistant (Big P) als beheerassistent, en serverbeheer los van de owner-regel

**Date:** 2026-10-02
**Status:** accepted. Stelt de Pleya Server-regel in `docs/agents/architecture.md` ("only `role == owner`, after PS-9") bij voor serverbeheer; voor metadata blijft die regel staan.

**Context:** Michel wil beheer in natuurlijke taal: "Scan mijn filmbibliotheek opnieuw", "Maak Sam aan en geef hem alleen toegang tot Kids", ingesproken met de Siri Remote. Een taalmodel kiest welke Pleya-functie nodig is. Discovery op `github/main` liet drie dingen zien. Gebruikersbeheer bestond client-side voor geen enkele backend, terwijl Pleya Server het server-side al had (`/users`, `/users/{id}/permissions`, `/jobs`, `/libraries/{id}/scan`). De client gooide de Pleya-rol uit `/users/me` weg, waardoor elk beheerpad voor Pleya dicht zat. Een geleende Pleya Server-rij kwam niet in de restrictieset; dat lekte nog niet omdat het predicaat voor Pleya altijd `false` gaf.

**Decision:** Big P is het gezicht van de functie Pleya Assistant. Drie verantwoordelijkheden blijven gescheiden:

- *Modelprovider* (Ollama op het eigen netwerk, Ollama Cloud, OpenRouter) doet alleen inferentie, achter één OpenAI-compatibele chatclient. Het model ziet nooit een servertoken en kiest alleen uit tools die Pleya aanbiedt.
- *Serverautoriteit* bepaalt per server en per aanroep wat mag. Nieuw predicaat `canAdministerServer`: op Plex, Jellyfin en Emby gelijk aan `canManageServerMetadata`, op Pleya Server rol owner of admin, zoals de server zelf in `requireAdmin` doet. De rol staat op `PleyaServerConnection` en wordt bij elke health-probe ververst. Geleend is altijd `false`, ook voor Pleya Server.
- *Entitlement* bepaalt of iemand de Assistant mag gebruiken. Een abonnement geeft toegang tot Big P, nooit rechten op een server. Een eigen model of eigen API-key omzeilt de entitlement niet.

Beheer loopt via kleine optionele interfaces in `lib/media/server_administration.dart`, niet via `MediaServerClient`. Plex krijgt geen nep-`createUser`: een "gebruiker met alleen Kids" is daar een beheerde Home-gebruiker plus een server-share op plex.tv. Die plex.tv-API is niet officieel gedocumenteerd, draait alleen met het account-token van de Home-admin (nooit een `/switch`-token) en weigert elk antwoord dat niet herkend wordt.

Gevoelige acties (gebruiker aanmaken of verwijderen, libraryrechten wijzigen) voert Pleya pas uit na een bevestigingskaart die Pleya zelf opbouwt uit gevalideerde gegevens. Het model kan die bevestiging niet geven. Wachtwoorden gaan nooit via het model of via dictatie.

**Consequences:** Big P verschijnt voor elk profiel met minstens één zichtbare server of een ingestelde Seerr-koppeling, dus ook voor gezinsleden en Seerr-only-profielen. Bijgesteld door Michel op 3 oktober 2026 (optie A: het besluit volgt de code): zulke profielen gebruiken Big P voor zoeken, homerijen, downloads, ondertitels en Seerr-aanvragen. Beheertools (scan, jobs, gebruikers, libraryrechten, metadata, kijkcijfers) blijven per aanroep op `canAdministerServer` staan en weigeren zonder beheerrechten; zichtbaarheid geeft geen rechten. De vaste ingang is Mijn Pleya, groep Pleya, geen root-tab. Bijgesteld door Michel op 2 oktober 2026: Big P kan ook vanaf elk scherm buiten de speler worden opgeroepen met een lange druk op Play/Pause. Hij verschijnt dan zwevend rechtsonder met het dicteertoetsenbord klaar, kent het scherm als context en verdwijnt na het resultaat; een bevestigingskaart houdt hem in beeld tot die is afgehandeld. Permanent in beeld staat hij niet. Metadata-edit op Pleya Server blijft owner-only en heeft client-side nog steeds geen schrijfpad. Rol- en wachtwoordwijzigingen, vrienden uitnodigen per e-mail en media verwijderen zitten bewust niet in de eerste ronde. Plex-gebruikersbeheer geldt pas als ondersteund na een test tegen een echt Plex Home-account.

Big P is op de Assistant-surface een bewegende avatar en in de Mijn Pleya-tegel een stil portret dat bij focus één keer reageert. Big P is rustig wanneer Pleya hem niet nodig heeft en komt tot leven wanneer de gebruiker met de Assistant werkt; motion ondersteunt status en persoonlijkheid en concurreert nooit met de informatie of de beheeractie. De beweging is Flutter zelf op de bestaande lagen uit de big-p-skill (lichaam, mond, wenkbrauwen, getekende oogleden), zonder Rive, Lottie, video of sprite-reeks, en stopt bij minder beweging. De goedgekeurde set en de motion-spec staan in `docs/tvos-redesign-38-big-p-approved.md`; het prototype v2 is de motion-autoriteit.

Libraryrechten wijzigen van een bestaande Pleya Server-gebruiker weigert de client vóór het netwerk. De server heeft geen leesroute voor de grants van een member en `PUT /users/{id}/permissions` vervangt de hele lijst, dus elke wijziging zou een `download`-recht dat niemand noemde terugzetten naar `view`. Een leesroute toevoegen valt buiten protocolvenster 2 (DEC-138 dekt alleen de tien wijzigingen uit J.3) en vraagt een eigen besluit. Tot dan krijgt een Pleya Server-gebruiker zijn bibliotheken alleen bij het aanmaken, wanneer de lijst aantoonbaar leeg is.

## DEC-143: `GET /watch-history` als beheerroute buiten protocolvenster 2

**Date:** 2026-10-03
**Status:** accepted. Productbesluit van Michel op 3 oktober 2026; breidt het protocol uit buiten de tien wijzigingen waarvoor [DEC-138](#dec-138-het-protocolvenster-gaat-open-voor-s2-en-job-wordt-het-achtste-foutdomein) venster 2 opende.

Big P antwoordde op "wie heeft de afgelopen dagen het meest gekeken?" bij Pleya Server met "deze server bewaart geen kijkgeschiedenis", terwijl `watch_states` per gebruiker per item wel bijhoudt wat er is afgekeken; alleen `GET /watch-state` levert uitsluitend de eigen regels. Er komt daarom één leesroute bij, `GET /pleya/v1/watch-history?days=N` (1 tot en met 31, geklemd, standaard 7), klasse `admin` via `requireAdmin`, matrixregel 39 en hoofdstuk 17b.7 van de specificatie. Hij geeft per gebruiker de films en afleveringen met `watched` of `play_count` boven nul waarvan de kijkstatus binnen het venster is bijgewerkt, met gebruikersnaam, titel en bij een aflevering de serie, nieuwste eerst en ten hoogste 1000 regels met `truncated` als er meer waren. Het is geen afspeellog: een regel is de laatste aanraking, dezelfde lezing die de client al voor Jellyfin en Emby gebruikt, en `watch_stats` telt een periode op Pleya Server dus precies zoals bij Jellyfin. Een server zonder de route antwoordt de bestaande `404` `library.not_found` voor een onbekend pad, en dan valt Big P terug op het oude antwoord. Er komt geen migratie en geen nieuw foutdomein bij; venster 2 zelf blijft open voor zijn tien wijzigingen en sluit nog steeds met S2.6.

## DEC-144: Een Verder kijken-kaart draagt één statusregel, en de TV-focusregel van een aflevering noemt zichzelf in plaats van jaar en genre

Genummerd als DEC-144 bij het samenvoegen met main, waar DEC-119 al twee keer vergeven was. De commits 16428415, 80bb0706 en 199f88ab noemen dit besluit nog DEC-119.

Aangevuld op 16 oktober 2026 door DEC-177 (Verder kijken-volgorde): een volgende aflevering is alleen nog "nooit oud" als het een nieuwe aflevering of een nieuw seizoen is, en de statusregel kent `Nieuwe aflevering` en `Nieuw seizoen`.

4 oktober 2026. Mockups 38 A, 38 C en 22 (`docs/assets/tvos-unified/mockups-2026-10-04-home/`),
beoordeeld en vrijgegeven door Michel dezelfde dag. Dit is fase 1 van de overzichtsronde; het
volledige overzicht (38 D, 23), het opruimen (38 E) en de extra rijen (39, 24) volgen in eigen
fasen en krijgen dan hun eigen entry.

De rij Verder kijken liet op desktop en iPhone niet zien wat je kon hervatten: een poster, een
balk, en in het beste geval `S1 E2`. Films en volgende afleveringen waren alleen uit elkaar te
houden aan het ontbreken van die balk. Het besluit: elke kaart in die rij draagt één statusregel
onder de titel, op elk platform dezelfde.

| begonnen | volgende aflevering |
|---|---|
| `S3 E4 · 18 min over` met balk | `S3 E5 · Volgende aflevering` zonder balk |

Een film zegt `42 min over`, of zijn speelduur als er niets van gekeken is. De regel komt uit
één helper, `continueWatchingStatusLine` in `lib/utils/continue_watching_labels.dart`, en
`MediaCard` (raster en lijst), `MobileMediaCard` en de TV-focusregel lezen die. De staat is
voorlopig afgeleid van `hasActiveProgress`: een aflevering in de rij zonder voortgang is door de
constructie van elke fetcher de volgende aflevering van zijn serie. Fase 2 voegt de expliciete
herkomst (resume tegenover next_up) uit de bron toe en de helper wisselt dan van bron zonder dat
de kaarten veranderen. Afleveringstitel en "2 dagen geleden" staan bewust niet op de kaart; die
horen bij de focusregel en het volledige overzicht. Eén kaart per exacte aflevering (§11.8) blijft
staan: een serienaam op de kaart is geen groepering.

**Amendement op DEC-087.** Die legde de TV-focusregel vast als `S2 E4 · 18 min resterend · jaar ·
genre`. Voor een aflevering wordt dat `S3 E4 · Violet · 18 min over`: plaats, eigen titel, en wat
er nog over is. Jaar en genre vervallen voor afleveringen; ze zeggen niets dat iemand midden in
een serie afweegt. In Verder kijken zegt een aflevering zonder voortgang `S3 E5 · Volgende
aflevering`, buiten die rij blijft zo'n aflevering gewoon `S3 E5 · titel` zonder verzonnen staat;
de rail krijgt daarvoor `isContinueWatching` van `TvContentFeed`. De regel voor films is
ongewijzigd. Michel wees de eerste voordracht (met laatst gekeken, jaar en genre erbij) af als
"metadata-soep"; relatieve kijktijd hoort in het overzicht.

Eén vertaalsleutel erbij, `discover.nextEpisodeStatus`, in en en nl; de andere talen vallen terug
op en. De resterende tijd is overal `formatRemainingTime` met `nowWatching.remaining`, dezelfde
regel als de hervatknop op de detailpagina; de Nederlandse tekst daarvan is daarbij van "nog 18min"
naar "18min over" gegaan, zodat de kaart, de focusregel en de detailpagina één formulering delen.
De eenheid volgt `formatDurationTextual`, dus `18min` en `2h 46min`, dezelfde schrijfwijze als de
speelduur op elke andere kaart.

Twee bewuste grenzen van deze fase. De desktopkaart in de rij maakt het seizoen niet meer apart
klikbaar (dat deed de oude ondertitel met `S3`); de serietitel blijft klikbaar en het seizoen is
via de detailpagina bereikbaar. En een aflevering die een bron nog in de rij laat staan terwijl de
offset de duur al haalt, leest als "Volgende aflevering" omdat de staat uit de voortgang komt;
fase 2 lost dat op met de herkomst uit de bron.

Bewijs: `test/utils/continue_watching_labels_test.dart`, de nieuwe gevallen in
`test/widgets/mobile/mobile_media_card_test.dart` en `test/widgets/tv/tv_discovery_rail_test.dart`,
`scripts/ci_checks.sh` groen, en lokale renders van de TV-home-goldens, de iPhone-Home en de
desktopkaarten. De tvOS-goldens zelf zijn Linux-only en regenereren via `goldens.yml`; op macOS
falen ze op HEAD al identiek (6 van 30 groen), dus die 24 zijn geen regressie van deze wijziging.
Welke goldens door dit besluit verschuiven: `tv_home_production_*` waar de eerste rij een
aflevering focust, en `tv_discovery` "series landing, an episode-context item focused".

**Fase 2, 4 oktober 2026: het overzicht en de Alles-route** (mockups 38 D, 23 en 40, goedgekeurd
met de tekstfix "binnen elke sectie op laatst gekeken"). Verder kijken heeft nu een volledig
overzicht in vier vaste secties: Series hervatten, Films hervatten, Volgende afleveringen en
Eerder begonnen. Elk item staat in precies één sectie en een lege sectie verdwijnt
(`lib/utils/continue_watching_sections.dart`). De indeling leest de herkomst uit de bron, niet
alleen de voortgang: `MediaItem.continueWatchingKind` (resume of nextUp) wordt gezet door Plex
(uit de offset), door Jellyfin en Emby, en door Pleya Server, waarvoor de `next_up`-hub nu ook in
de rij gemerged wordt met dezelfde regel als Jellyfin (`lib/utils/continue_watching_merge.dart`,
uit de Jellyfin-client gelicht). Eerder begonnen is iets dat begonnen is en langer dan drie maanden
niet is aangeraakt; die grens is een productregel, geen instelling. Een volgende aflevering is
nooit oud, ook niet als de serie zelf lang stil lag, en zonder datum is niets oud. Niets wordt
automatisch verwijderd; de still dimt licht, de tekst niet.

De rijtitel draagt de echte teller na mergen, ontdubbelen en verbergen (`Verder kijken · 23`):
het aantal groepen van de volledige projectie, hetzelfde getal als het overzicht toont. Daarvoor
laadt `DiscoverProvider` de hele lijst in plaats van een proef van 21 (Plex laat `count` dan weg,
wat daar onbegrensd betekent en door `plex_home_retry_test` is vastgelegd; Pleya Server vraagt een
hubpagina van 200, want zijn hub kent geen onbegrensde vorm), houdt de eerste 20 voor de rij en
geeft het overzicht uit het geheugen.
Een snapshot bevatte alleen de rij en telt dus tot de netwerkronde landt als onvolledig: het
overzicht haalt dan alsnog op. De projectie draait één keer over de hele lijst en de rij is daar
de eerste 20 groepen van. Kijkgebeurtenissen (verwijderen, gekeken, hervat) gelden voor de hele
lijst, niet alleen voor de twintig in de rij; de onafhankelijke review van deze fase vond precies
die twee gaten en ze zijn met een test afgedekt. De ingang naar het overzicht: op de iPhone
"Alles weergeven" naast de titel (`MobileContinueWatchingScreen`, lijstrijen met still,
afleveringstitel, resterende tijd en laatst gekeken), op desktop en iPad de bestaande titel- en
hover-ingang van de rij naar een gesectioneerd `HubDetailScreen`, op TV de eindtegel "Alle N" naar
`TvContinueWatchingScreen` met gestapelde banden zoals de zoekweergave, met focusherstel per band
bij terugkeer. Nog open na deze fase: de focusbare Alles-ingang bij de rijtitel op TV (de
eindtegel is nu de enige ingang daar) en de 16:9-rustvorm van de TV-kaarten uit 38 A; beide raken
de focuschoreografie van Home en krijgen een eigen ronde. Verborgen items hoort bij fase 3.

**Fase 3, 4 oktober 2026: opruimen via één pad** (mockup 38 E, goedgekeurd met de correctie dat
"Op alle bronnen" alleen mag staan waar het letterlijk klopt). Een titel uit Verder kijken halen
gaat op elk platform door `WatchActions.removeFromContinueWatching`. Kan de bron het op de server
(Plex, Pleya Server), dan gebeurt het daar. Kan hij het niet (Jellyfin, Emby, lokale mappen), dan
wordt de titel op dit apparaat verborgen. Dat laatste was een echte fout: het tvOS-menu bood
verwijderen aan zonder de capability te lezen en de Jellyfin-client gooide dan `UnsupportedError`.
Het desktopmenu verborg de regel in dat geval helemaal; die staat er nu ook, met de juiste tekst.

De regel in het menu zegt wat er gebeurt en hoe ver het reikt
(`lib/utils/continue_watching_removal.dart`):

| bronnen van de titel | regel | reikwijdte |
|---|---|---|
| geen enkele kan het op de server | Verbergen uit Verder kijken | Alleen op dit apparaat |
| één bron, kan het op de server | Verwijderen uit Verder kijken | geen |
| meerdere, allemaal op de server én nu bereikbaar | Verwijderen uit Verder kijken | Op alle bronnen |
| meerdere, allemaal op de server, één onbereikbaar | Verwijderen uit Verder kijken | geen, want de wachtrij is geen garantie |
| gemengd | Verwijderen uit Verder kijken | "Zolder op de server, NAS alleen hier" |

Lokaal verbergen staat per profiel in `ContinueWatchingHiddenProvider` en synchroniseert nooit:
de sleutel `hidden_continue_watching` is in het syncbeleid als apparaatlokaal aangemerkt, want
"alleen op dit apparaat" is wat de regel belooft. Er wordt niets op een server gewist.
`DiscoverProvider` filtert de verborgen sleutels uit elke ophaalronde, laat de kaart bij verbergen
meteen vallen, en haalt hem bij herstel weer op. Een titel die je opnieuw afspeelt komt vanzelf
terug: dat is de kijker die zegt dat hij in de rij hoort. Een onbereikbare bron die het niet op de
server kan, wordt direct lokaal verborgen in plaats van in de wachtrij gezet; een rij die daar van
vóór deze wijziging nog stond, laat de replay nu vallen in plaats van hem bij elke herverbinding
opnieuw te laten falen. Hetzelfde geldt voor een bron die de aanmelding weigert, en een bron
zonder gebonden client (koude start) wordt op zijn backend beoordeeld, zodat een Jellyfin-bron
nooit een serververwijdering beloofd krijgt die niet komt.

De sleutels van verwijderingen die nog in de wachtrij staan leest `DiscoverProvider` nu bij elke
ophaalronde (`pendingContinueWatchingRemovalKeys` had tot nu toe geen enkele aanroeper) en houdt
ze in een eigen set. Niet in de set die zichzelf opschoont: een onbereikbare server meldt niets,
dus daar zou de sleutel bij de eerste ronde al verdwijnen en de kaart terugkomen zodra de server
herverbindt, vóór de replay. De eigen set loopt pas leeg wanneer de wachtrijrij weg is.

De eigen Verder kijken-rij van een bibliotheek haalt rechtstreeks bij haar server op en filtert
de lokaal verborgen titels nu ook; anders zou "Verbergen" daar niets zichtbaars doen.

Verborgen items: onderaan het overzicht op alle drie de platforms staat `Verborgen items · N`
zodra er iets verborgen is. Een item kiezen herstelt het. Het overzicht is daarom nu altijd
bereikbaar vanaf de rij, ook bij minder dan twintig titels: de TV-eindtegel en de desktopingang
hangen niet meer aan de overloop. Open na deze fase: is elke titel verborgen, dan verdwijnt de
rij en daarmee de ingang; terughalen kan dan alleen door de titel opnieuw af te spelen. Fase 4
raakt de Home-indeling toch aan en geeft Verborgen items daar een tweede ingang. Ook voor fase
4: een verborgen titel die elders is uitgekeken blijft in de lijst staan tot je hem herstelt, en
omdat het filter na het ontdubbelen over servers loopt kan een op desktop verborgen titel
terugkomen als de representatieve bron van een samengevoegde titel wisselt.

De Nederlandse menutekst zei nog "Doorgaan met kijken" terwijl de rij "Verder kijken" heet; beide
bestaande strings zijn gelijkgetrokken.

## DEC-145: iPhone-Home leest dezelfde rijenlijst als de TV, en Kijklijst en Nu op tv worden Home-rijen

**Date:** 2026-10-04

Mockups 39 en 24 (`docs/assets/tvos-unified/mockups-2026-10-04-home/`), door Michel beoordeeld op
4 oktober: Kijklijst mag standaard aan, Nu op tv alleen als de kijker hem aanzet, en "Beschikbaar
gekomen" (Aanvragen op Home) is uitgesteld. Dit is fase 4 van de ronde uit DEC-144.

**Eén rijenlijst.** De iPhone-Home tekende alleen `TvHomeProjectionProvider.hubs` en miste daardoor
de eigen rijen (DEC-100) en Recent uitgebracht. Hij leest nu `tvHomeOrderableRows`, dezelfde
functie als de TV-feed en het aanpaspaneel. De chips Films en Series filteren die lijst daarna per
rij, zoals ze al deden. Het bestand heet nog `tv_home_row_assembly.dart`; hernoemen is uitgesteld
omdat het alleen diff oplevert.

**Twee rijen van Pleya zelf.** `HomeExtraRowsProvider` levert Kijklijst (`#pleya:watchlist`) en Nu
op tv (`#pleya:livetv`) als gewone rijen in de indeling, onder Recent uitgebracht tot de kijker ze
verplaatst. De Kijklijst-rij toont de eerste twintig titels op volgorde van toevoegen, en alleen
titels die naar een bibliotheekitem resolven: een kaart die je niet kunt openen hoort op het
tabblad Kijklijst, niet op Home. Nu op tv toont wat nu loopt op een zender die af te stemmen is;
een druk op de kaart stemt af en opent geen detailpagina, en de kaart heeft geen contextmenu.

**Een verborgen rij haalt niets op.** De Kijklijst-rij vraagt de kijklijst pas op als hij zichtbaar
is, en Nu op tv kost een profiel dat hem nooit aanzet geen enkel verzoek.
`test/providers/home_extra_rows_provider_test.dart` legt beide vast.

**Opt-in zonder nieuwe opslag.** Nu op tv staat uit tot `HomeLayoutProvider` de markering
`#pleya:livetv:shown` in de bestaande set verborgen rijen vindt. Die set is apparaatlokaal, net
als de rest van wat hier verborgen wordt, en reset met de indeling. De keuze voor Nu op tv geldt
dus per apparaat. Een oudere build negeert een id die hij niet kent.

**Home-indeling.** Het instellingenscherm somt op iPhone en TV dezelfde unified rijen op als Home
tekent, inclusief Recent uitgebracht, Kijklijst en Nu op tv. Een samengevoegde rij verbergt en
verplaatst al zijn ids tegelijk. Onderaan staat `Verborgen items · N` zodra er iets uit Verder
kijken verborgen is. Dat is de tweede ingang die DEC-144 fase 3 openliet: zijn alle titels
verborgen, dan is de rij weg en was er geen weg terug behalve opnieuw afspelen.

**Opschonen niet gebouwd.** Een verborgen titel die elders is uitgekeken blijft in de verborgen
lijst staan. Een eerste versie ruimde hem op zodra zijn server hem niet meer meldde, en de review
liet zien dat dat signaal niet te vertrouwen is: de samengevoegde lijst mist ook titels uit een
verborgen bibliotheek, de verliezer van een ontdubbeling, en elke volgende aflevering van een
Jellyfin-server waarvan alleen de NextUp-aanroep faalde. Een regel te veel in de verborgen lijst
is goedkoper dan een titel die ongevraagd terugkomt. Het kan pas goed als de aggregatie de ruwe
sleutels per server teruggeeft.

**Wat desktop en iPad niet krijgen.** Desktop-Home tekent nog één rij per backend-hub in de oude
`MediaHub`-vorm, met een eigen hero. De Kijklijst-rij staat er wel, omgezet met
`mediaHubFromCustomRow`. Nu op tv niet: de kaarten van dat scherm openen een bibliotheektitel en
kunnen geen zender afstemmen. De hero op `heroGroups` en samengevoegde rijen horen bij de
werkstroom Unified 2026 voor desktop en iPad (branch `feat/unified-desktop-ipad`) en zijn hier
bewust niet dubbel gebouwd.

**Open.** Live TV heeft geen fixture, dus afstemmen vanaf Home is alleen op hardware te bewijzen.
Een titel die op desktop verborgen is kan terugkomen als de representatieve bron van een
samengevoegde titel wisselt; dat lost zich op zodra desktop unified rijen tekent. De focusbare
Alles-ingang bij de TV-rijtitel en de 16:9-rustvorm uit 38 A en D wachten op een eigen ronde.

## DEC-174: MPVKit komt uit een eigen fork, met een teardown-fix in de avfoundation-audio-output

Build 332 crashte op tvOS bij een wissel naar AirPods tijdens het afspelen (`EXC_BREAKPOINT` in
`_dispatch_sync_f`, crashrapport `Runner-2026-10-05-120055.ips`). Twee threads tegelijk: de
AVFoundation-queue draaide een feed-blok dat `[AVSampleBufferRenderSynchronizer currentTime]` aanroept,
terwijl mpv's core in `uninit()` diezelfde synchronizer vrijgaf. mpv herlaadt de audio-output bij een
routewissel, door onze `audio-channels`-update of door de eigen `OutputConfigurationDidChange`-restart.
Het is een timingrace, vandaar dat een tweede poging goed ging.

**Besluit.** De fix zit in `ao_avfoundation.m` en kan alleen in de MPVKit-fork. Upstream (`edde746/MPVKit`)
heeft hem niet, dus de pin gaat naar `michelknoop21/MPVKit` (patch `0026`, versie 1.0.29). In het PCM-pad
zet `stop()` een `pcm_stopped`-vlag waarop `feed()` meteen terugkeert, `uninit()` zet eerst `closing` en haalt
de restart-observer weg, laat daarna `p->queue` leeglopen en geeft pas dan renderer en synchronizer vrij.
De observer moest vooraf weg: `handleRestartNotification` roept `stop(); start();` aan, en `start()` na de
drain plant een nieuw feed-blok in. `closing` en de handler gebruiken dezelfde `@synchronized`-lock, zodat
`uninit()` wacht op een delivery die al loopt voordat hij iets vrijgeeft.

**Gevolg.** De pin op alle negen plekken, `tvos/scripts/wire_mpv.rb` en `scripts/check_mpvkit_update.sh`
wijzen naar de fork. De fork volgt upstream niet vanzelf: een nieuwe upstream-tag komt er alleen in als
iemand hem naar de fork haalt, en `check_mpvkit_update.sh` meldt alleen fork-tags. De binaries staan in de
rolling release `binaries` van de fork; 1.0.27 wees nog naar de upstream-URL's en resolvede niet
(`binary_keys.py` had de asset-base hardcoded), dat is met 1.0.28 hersteld. Libass en Libdav1d zijn uit hun
upstream-releases naar de fork gekopieerd, dezelfde bytes (sha256 gelijk aan de checksum in `Package.swift`);
Libdav1d bleef in 1.0.28 nog upstream en is met 1.0.29 verplaatst. De overige prebuilt libraries
(`mpvkit/*-build`) staan nog bij hun eigen releases.

**Meeliftende scope sinds 1.0.26.** Fork-main bevat meer dan 0026: patch 0025 (hwdec-herstel na een
decode-foutenreeks; een permanent kapotte hw-stream blijft tot 240 frames op het falende pad), patch 0024
(PiP-OSD op het frame, raakt iOS in PiP), `NDEBUG` in de meson-crossfile (asserts uit in libmpv) en een
herbouwde FFmpeg onder de content-addressed pijplijn (andere hash, compilerversie zit niet in de sleutel).
De hardwarematrix moet daarom ook algemene hw-decode (HEVC 4K), Dolby/Atmos, ondertitels en PiP dekken, niet
alleen het wisselen naar AirPods.

**Open.** Het bewijs is een stress-run met `ao-reload` in een lus op de tvOS-simulator en tien keer wisselen
tussen luidsprekers en AirPods op de Apple TV. Dat de 1.0.28-libmpv patch 0026 echt bevat is alleen via zo'n
run aan te tonen. De patch heeft geen reproduceerbare regressietest, want het is een timingrace.

## DEC-146: protocolvenster 2 gaat dicht, met de overname als tiende wijziging

**Date:** 2026-10-10
**Status:** accepted. Voltooit [DEC-138](#dec-138-het-protocolvenster-gaat-open-voor-s2-en-job-wordt-het-achtste-foutdomein); S2.5 en S2.6.

DEC-138 opende venster 2 voor precies de tien wijzigingen uit J.3 en zei dat het sluit zodra de
laatste erin staat en `scripts/check_protocol.sh` slaagt. De tiende is `POST /libraries/{id}/adopt`
(S2.5): `managed` gaat van `config` naar `db`, met dezelfde id en slug, en `library.not_config_managed`
is de enige foutcode erbij. Die code valt in het bestaande domein `library`, dus de acht foutdomeinen
uit DEC-138 veranderen niet.

**De toetsing.** Nieuw endpoint, geen aanvraagbody, achter de bestaande capability `administration`
(regel 1, 4 en 5); geen veld hernoemd of van betekenis veranderd (regel 2 en 3), geen enum uitgebreid
(regel 6). Matrixrij 40 (klasse `admin`, `404` voor de rest) staat in hoofdstuk 16.4.

**Wat de overname bewaakt.** `SyncLibraries` heeft een `WHERE managed = 'config'`-guard op de
upsert en slaat de roots van een overgenomen bibliotheek over. Een herstart met de oude regel in
`PLEYA_SERVER_LIBRARIES` levert dus dezelfde id, titel, soort en roots op, en het opstarten meldt in
de log welke bibliotheek wordt genegeerd. Bewijs: `TestAdoptedLibrarySurvivesEnvSync` en, op de
NAS-vangst (schema 7, drie bibliotheken), `TestNASFixtureStaysConfigManagedAndAdoptsWithSameIdentity`:
na migratie nog steeds `config`, na overname en herstart dezelfde ids, slugs, kijkstatus en roots.

**Decision:** venster 2 is gesloten met tien van tien wijzigingen. `openapi.yaml` is weer bevroren.
Het volgende venster is venster 3 (S3, boeken) en vraagt een eigen besluit. `GET /watch-history`
(DEC-143) en de loudness-migratie `0011` zaten buiten dit venster en blijven dat.

## DEC-149: PS-14 is vrijgegeven voor uitvoering, en geeft S3 vrij en S6 niet

**Date:** 2026-10-10
**Status:** accepted. Productbesluit van Michel op 10 oktober 2026; vervult het aparte vrijgavebesluit dat [DEC-128](#dec-128-e-books-worden-een-contentdomein-van-pleya-server-als-ps-14-en-ps-15) en [DEC-129](#dec-129-ps-11a-is-de-eerstvolgende-fase-ps-14-blijft-gesloten-en-loopt-er-niet-naast) voorbehielden, en stelt DEC-129 bij voor wat PS-14 betreft.

**Context:** PS-14 (e-bookcatalogus en inhoud) staat sinds 3 september 2026 als fase in de roadmap en
heeft een goedgekeurd ontwerp in `docs/pleya-server-ps14-proposal.md`. DEC-128 zei dat vrijgeven een
apart besluit is. DEC-129 voegde eraan toe dat PS-14 gesloten blijft tot PS-11A geïntegreerd bewezen
is en er niet naast mag lopen, en de masterlijst leidde daaruit af dat S3 pas na S7, S10 en S11
begint. Die volgorde was een gevolg van het besluit dat PS-14 dicht stond, niet van een technische
afhankelijkheid: in de fasetabel hangt PS-14 aan PS-2 en PS-9, en beide zijn gesloten.

Michel heeft PS-14 op 10 oktober 2026 per direct vrijgegeven, met drie voorwaarden. De vrijgave
raakt twee dingen die open blijven: het locatorbesluit (P5, taak S6.1) is niet genomen, en het
protocolvenster voor boeken is niet geopend.

**Decision:**

1. PS-14 is vrijgegeven voor uitvoering. De bepaling uit DEC-129 dat PS-14 gesloten blijft en niet
   naast PS-11A mag lopen vervalt. De afhankelijkheden uit de fasetabel (PS-2 en PS-9) en de
   uitvoeringsvolgorde binnen de slices blijven bindend.
2. De vrijgave komt met drie voorwaarden, die voor alle PS-14-werk gelden:
   - PS-14 gebruikt de bestaande architectuur en de Unified Library. Er komt geen tweede
     bibliotheekmodel, geen tweede scanner en geen tweede toegangslaag naast wat er is, in lijn met
     DEC-128 punt 3.
   - De functionaliteit moet later aansluiten op de Pleya-clients en op de webclient. Reader-integratie
     hoort bij het productscope; dit besluit legt de grens vast waarlangs PS-14 wordt gebouwd en
     verplaatst hem niet. Wat PS-15 en PS-16 inhoudelijk afbakenen blijft zoals in DEC-128.
   - Er komt geen nieuwe DRM-, winkel- of abonnementsfunctionaliteit zonder afzonderlijk besluit.
3. De vrijgave van PS-14 geeft slice S3 vrij en S6 niet. S6 (leesvoortgang, het servergedeelte
   van PS-15) hangt aan het locatorbesluit P5 en aan de vrijgave van PS-15, en beide staan open.
   P5 blijft open en S6 blijft ervan afhankelijk.
4. PS-15 en PS-16 zijn ongewijzigd: niet vrijgegeven. Dit besluit vervangt DEC-128 niet; alle acht
   punten daarvan blijven van kracht, inclusief de poort van punt 7 (aantoonbaar vaststellen hoe
   bestaande clients een nieuwe unknown-safe `LibraryKind` behandelen) en de regel van punt 8 (geen
   vooruitgebouwde onderlaag voor PS-15 of PS-16).
5. Het contractvenster voor S3 tot en met S6 wordt gebundeld ontworpen, met onafhankelijk
   vrijgeefbare onderdelen: het ontwerp mag S3 tot en met S6 in één keer beschrijven, zodat de
   wijzigingen niet per slice botsen, maar een onderdeel dat nergens van afhangt (S3) wordt niet
   vastgehouden door een onderdeel dat wel wacht (S6 op P5). Dit besluit opent het venster niet.
   `openapi.yaml` blijft bevroren tot een eigen DEC het venster opent, en `scripts/check_protocol.sh`
   blijft de poortwachter.

**Consequences:** S3 (taken S3.1 tot en met S3.6) is toegestaan en kan na S2 beginnen, zonder te
wachten op S7, S10 en S11. S5 hangt volgens de graaf aan S3 en S4 en volgt dus S3. S6 en alles wat
via S6 aan P5 hangt (S9, S12, S14, S16, S20 en S21) wacht op het locatorbesluit.
De masterlijst, `docs/agents/server.md`, de fasetabel in de architectuurbaseline en het PS-14-voorstel
zijn in dezelfde commit bijgewerkt; de taakstatus en de tellers staan niet anders dan voorheen, want
een vrijgave maakt geen taak af. De volgorde is vast: eerst het ontwerp van het contractvenster
voor S3 tot en met S6, met een eigen DEC (voorwaarde), en pas daarna S3.1.

## DEC-175: DEC-005 voor Trakt teruggedraaid, Trakt inlezen komt terug als BP-07 achter een poort

**Date:** 2026-10-11 (punt 1, 2 en 4: besluit van Michel van 5 oktober 2026, `docs/big-p-behaviour-contract.md` besluit 2; punt 3 is een aanscherping uit de planreview van 11 oktober die door het poortresultaat niet is ingegaan; punt 5 volgt uit het poortresultaat)
**Status:** accepted
**Context:** DEC-005 stelde de mapping van Trakt naar de bibliotheek uit omdat Trakt dormant was zonder sleutels en de matching live data nodig had. Big P heeft sindsdien titelidentiteit over servers heen (BP-03a tot en met BP-03c), zodat Trakt-titels op `ExternalIds` aan de bibliotheek te koppelen zijn. De Trakt-documentatie noemt `client_secret` verplicht bij `/oauth/device/token` en `/oauth/token` (refresh) en noemt daar geen PKCE (docs.trakt.tv/reference/postoauthdevicetoken en /postoauthtoken, geraadpleegd 11 oktober 2026). Release-builds krijgen bewust alleen `TRAKT_CLIENT_ID` (`docs/release-baseline.md`); `TraktConstants.isConfigured` eist id en secret, dus de Trakt-login is daar verborgen. De app stuurt `client_secret` nu altijd mee (`trakt_auth_service.dart`, `trakt_client.dart`).
**Decision:**
1. DEC-005 geldt niet meer voor Trakt: inlezen van Trakt-historie en -watchlist komt terug via BP-07. De ambient trailer-previews uit DEC-005 blijven uitgesteld.
2. BP-07 start pas na een geslaagde Trakt-poort: echte device activation met een Michel-account, tokenuitgifte, verversen zonder secret en correcte tokenrotatie (het oude refreshtoken is na gebruik ongeldig en het nieuwe paar wordt bewaard). Een probe met een nepcode of nep-refreshtoken telt niet als bewijs, want een foutstatus daarvan is niet te onderscheiden van een geweigerd secret. Een secret in een `--dart-define` of binary is uitgesloten.
3. Was bedoeld voor het geval dat de poort zonder secret faalt, en is niet ingegaan (zie punt 5). Slaagt de poort zonder secret niet, dan geldt contractbesluit 2 ("dan PKCE") alleen als PKCE met een echte code werkt. Is dat niet bewezen, dan beslist Michel tussen: (a) PKCE, alleen als de tokenwissel en het verversen zonder secret met een echte code slagen; (b) de OAuth-proxy op de Pleya-relay (`server/oauth.go`) uitbreiden met Trakt, met het secret aan serverzijde, ook voor refresh (nu alleen MAL en AniList, alleen de autorisatiecode-flow en geen refresh; of de proxy op de NAS is geconfigureerd is niet vastgesteld); (c) Trakt inlezen niet bouwen en BP-07 sluiten als geblokkeerd door Trakt. Tot die keuze volgt geen agent automatisch PKCE.
4. Trakt-aanbevelingen en -trending blijven uitgesteld (`docs/ROADMAP.md`, "Uitgesteld"). BP-07 leest alleen het eigen account, nooit voor kindprofielen.
5. De poort is op 11 oktober 2026 geslaagd zonder `client_secret`: device code aangevraagd met alleen het client id (200, 600 s geldig), door Michel geactiveerd op auth.trakt.tv/activate, tokenuitgifte via `/oauth/device/token` zonder `client_secret` (200, `expires_in` 604800, scope `public offline_access`), verversen via `/oauth/token` zonder secret (200, nieuw refreshtoken: geroteerd), hergebruik van het oude refreshtoken (400) en `/oauth/revoke` zonder secret (200). Daarmee is de bouw van BP-07 toegestaan zonder PKCE of proxy, en gaat `client_secret` uit de Trakt-aanroepen (Fase B). De beperkingen: één activatie van één account op één dag; de Trakt-documentatie noemt het secret nog altijd verplicht; een tweede refresh met het nieuwe paar en een refresh na de volle 7 dagen zijn niet gemeten, dus de rotatieketen is niet volledig bewezen; `redirect_uri` is bij het verversen meegestuurd terwijl de app dat nu niet doet en een refresh zonder is niet gemeten; 429 is niet gemeten. Valt het gedrag weg, dan geldt contractbesluit 2 alsnog en komt punt 3 terug bij Michel.
**Consequences:** BP-07 stond op "Trakt-poort geslaagd, bouw mag starten" en is sindsdien in twee delen gebouwd. De bouw (secret uit de Trakt-aanroepen, `isConfigured` op alleen het client id waardoor de Trakt-login, scrobble en sync in release-builds bereikbaar worden en kindprofielen daarvoor worden afgeschermd (deel 1 voegde de kindprofielcheck toe), privacylabel en privacyverklaring worden getoetst, leeskant via de bestaande provider-rebind, mapping op `ExternalIds`, Pleya Server als vastgelegd capaciteitsgat omdat die geen externe id's levert) krijgt een eigen adversariële review en volgt als eigen PR's: deel 1 (auth zonder secret, kindafscherming, `docs/release-baseline.md`) is gemerged (#278); deel 2 (leeskant, "gezien" met Trakt, `trakt_watchlist`) is gebouwd in een eigen PR.

**Consequences:** BP-07 staat op "wacht op Trakt-poort, Michel moet activeren"; er is geen code of branch voor gebouwd. De activatie kan alleen Michel doen. De bouw (leeskant via de bestaande provider-rebind, mapping op `ExternalIds`, Pleya Server als vastgelegd capaciteitsgat omdat die geen externe id's levert) krijgt een eigen adversariële review en volgt de poort.

## DEC-176: Pleya Share is alleen lokaal, de internetrelay staat uit

**Date:** 2026-10-11
**Status:** accepted
**Context:** Pleya Share is bedoeld voor lokaal delen: een iPhone met films als hotspot, iPads van de kinderen die ervan streamen zonder mobiele data. [DEC-006](#dec-006) voegde een terugval via `ice.pleya.app` toe voor apparaten op verschillende netwerken. Een meting op 11 oktober 2026 liet zien dat die terugval geen video kan dragen (de relay sluit de socket met code 1009 boven 64 KiB per bericht, een dataframe is ongeveer 116.000 tekens) en dat een guest er na een korte LAN-onderbreking ongevraagd op terechtkwam en bleef hangen. De host belde de relay bovendien zodra delen aanging, ook zonder guest.
**Decision:** `PleyaShareRelay.enabled` staat op `false`. De host start geen relay-listener en de guest slaat de relaystap over bij verbinden en bij QR-pairing. De relaycode blijft staan, net als de `relay`-id in de QR, die Wi-Fi Aware gebruikt om de host te herkennen. Watch Together is niet gewijzigd.
**Consequences:** Delen tussen verschillende netwerken vervalt; handleiding, site en de uitleg in de app noemen het niet meer. Een guest die de host niet lokaal bereikt, toont de opgeslagen catalogus en probeert het lokaal opnieuw. DEC-006 blijft `accepted` en wordt niet op `superseded` gezet: dit is een partiële supersede van alleen het relaydeel, de byte-pipe-keuze geldt onverkort voor Wi-Fi Aware. De eis aan `ice.pleya.app` uit DEC-006 (frames van ongeveer 90 KB) is hiermee van tafel. De hardwareronde met iPhone-hotspot, vergrendelde host en datateller staat open, zie [PLEYA_SHARE](PLEYA_SHARE.md#open-hardware).

## DEC-177: Verder kijken heeft één volgorde, en alleen een nieuwe aflevering of een nieuw seizoen gaat voor ouderdom

16 oktober 2026, besluit van Michel. Vult DEC-144 aan; hoofdstuk 11.8 van `docs/tvos-unified-experience.md` (groeperen op exacte aflevering) blijft ongewijzigd.

De lijst sorteerde op twee plekken op verschillende manieren (`DataAggregationService` op `lastViewedAt ?? addedAt`, `HomeProjectionService` op `lastViewedAt`), en kende geen signaal voor een nieuwe aflevering. Nu bepaalt `lib/utils/continue_watching_order.dart` de volgorde voor Home op alle platforms, de overzichten, Top Shelf en Watch Next:

1. De titel met de hoogste `lastViewedAt` staat vooraan.
2. Daarna hoogstens twee series met een nieuwe aflevering of een nieuw seizoen, de nieuwste eerst, ook als de serie maanden geleden is gekeken.
3. Dan de actieve titels op laatste activiteit.
4. Dan Eerder begonnen: meer dan 90 dagen niet aangeraakt.

Een half bekeken aflevering gaat alleen voor de volgende aflevering van dezelfde serie, niet voor andere titels. Een gewone volgende aflevering van een serie die meer dan 90 dagen stil ligt is niet meer "nooit oud" (DEC-144) en gaat naar Eerder begonnen; een nieuwe aflevering is dat wel.

Nieuw geldt alleen als de data het bewijst: een volgende-aflevering-item waarvan `addedAt` meer dan een dag na de laatste kijkbeurt van de serie ligt en niet ouder is dan 14 dagen (dezelfde 14 dagen als de hoekbadge). Het eerste item van seizoen 2 of later is een nieuw seizoen. Ontbreekt een van de twee datums, dan is er geen label en geen voorrang. Het label is `S2 E5 · Nieuwe aflevering` of `S3 E1 · Nieuw seizoen`; de rest blijft `Volgende aflevering`.

De laatste kijkdatum van de serie komt uit Jellyfin en Emby (`DateCreated` in NextUp, plus een opzoeking per serie, hoogstens zes per verversing) en uit Plex (één lichte `GET /library/metadata/<serie>`, hoogstens zes, alleen voor volgende afleveringen van de laatste 14 dagen). Mislukt zo'n aanroep, dan geen label. Pleya Server levert het veld pas na een eigen protocolvenster; lokale map en Pleya Share hebben geen volgende afleveringen. Plex laat een uitgekeken serie alleen terugkomen binnen zijn eigen OnDeckWindow. Een gewone volgende aflevering uit Plex heeft zonder die opzoeking geen kijkdatum van de serie: hij sorteert op `addedAt` en komt dus niet in Eerder begonnen terecht; alleen de nieuwe-afleveringsopzoeking (laatste 14 dagen) levert die datum.

Het label staat op Home, in de overzichten en in Top Shelf (contextregel, achteraan). Android TV Watch Next en iOS-widgets krijgen het bewust niet: ze volgen de lijstvolgorde, maar een eigen labelweergave vraagt platformspecifiek werk dat niet bij deze wijziging past. Bewust niet gebouwd: series samenvoegen over servers heen. Een voortgang per aflevering blijft de eenheid (11.8).

## DEC-178: Alle ontwikkeling is unified-first, met Pleya Server voorbereid en niet volledig

**Date:** 2026-10-17
**Status:** accepted. Productbesluit van Michel op 10 oktober 2026 ("zorg ook dat unified de basis is voor alle ontwikkelingen"), met de verduidelijking over Pleya Server van dezelfde dag; bindend gemaakt op 17 oktober 2026 via #218. De regel zelf staat in [`docs/ROADMAP.md#unified-first`](ROADMAP.md#unified-first); dit record legt het besluit en de afbakening vast en herhaalt de regel niet.

**Context:** Pleya leest uit Plex, Jellyfin, Emby, een lokale map, Pleya Share en Pleya Server en voegt dat samen tot één bibliotheek. Nieuwe functies werden soms eerst voor één server gebouwd, met het samenvoegen als later werk. De eerste versie van #218 (10 oktober) legde unified-first vast, maar bleef draft: een review op 17 oktober vond verwijzingen naar een vervangen ontwerpregel, een achterhaalde uitspraak over de volgorde van A-21 en een regel die op drie plekken in licht andere woorden stond. #218 is daarom op 17 oktober herschreven tot één tekst in de roadmap met een verwijzing vanuit AGENTS.md.

**Decision:**

1. De regel in [`docs/ROADMAP.md#unified-first`](ROADMAP.md#unified-first) is bindend voor alle ontwikkeling. Bij twijfel over de inhoud geldt die tekst, niet een samenvatting elders.
2. De afbakening voor Pleya Server (voorbereid, niet volledig) hoort bij het besluit van 10 oktober en staat in dezelfde roadmapsectie.
3. Dit besluit verandert de volgorde, prioriteiten, WIP-limiet en protocol- en releasepoorten van de roadmap niet en opent geen servervenster.

**Consequences:** Reviews mogen een PR zonder Unified impact, of met een nieuw featurepad per leverancier, terugsturen. De ontwerpbrief voor filters en vensters uit de eerste versie van #218 is niet aangenomen: hij leunde op tien screenshots die niet in de repo staan en komt, als hij terugkomt, als eigen voorstel met de beelden erbij. Verwant: [DEC-141](#dec-141-emby-als-variant-van-de-jellyfin-backend) (Emby als Jellyfin-variant, waar de roadmapregel naar verwijst) en [DEC-145](#dec-145-iphone-home-leest-dezelfde-rijenlijst-als-de-tv-en-kijklijst-en-nu-op-tv-worden-home-rijen).

## DEC-150: Volgorde van het resterende serverwerk, eerst een werkende keten, daarna de vervangingsgate, boeken direct erna

**Date:** 2026-10-19
**Status:** accepted. Productbesluit van Michel op 19 oktober 2026. Wijzigt de volgorde in masterlijst 2.1, niet de afhankelijkheden uit deel I en niet de fasetabel.

**Context:** S1 en S2 zijn gesloten en uitgerold. Wat een gebruiker nog niet kan is het geheel: er is geen
`.nfo`-, TMDB- of artworkcode, dus titels hebben geen poster of samenvatting, ook al scant en speelt de
server. De golfindeling in 2.1 stelde boeken (S3) vooraan, omdat die de kritieke lijn aanvoerde.

**Decision:**

1. Eerst één volledige keten (bibliotheek, scan, metadata en artwork, direct play, kijkstatus over twee
   toestellen), daarna browsen, daarna afspelen van wat direct play niet kan, de persoonlijke laag en
   beheer, en dan de gate. Boeken (S3, vrijgegeven met DEC-149) volgen direct na de gate en blijven in de
   roadmap. M7 vertraagt de gate niet; Michel kan hem naar voren halen zonder dat de rest verschuift.
2. Niets wordt geschrapt of op `[!]` gezet. Uitgesteld is niet geschrapt: elke rij blijft `[ ]` met zijn
   afhankelijkheid. S3-rijen blijven in het contractvoorstel voor venster 3 staan voor later.
3. Delen van slices die niet aan boeken hangen worden naar voren gehaald (S14.1 tot en met S14.3 en S14.5,
   S4, S5 behalve S5.4, S20 behalve 20.4, S23 behalve 23.4). De boekenvlaggen komen later additief.
4. Migratienummers volgen de werkelijke volgorde, niet de nummers uit deel I (S4 krijgt `0013`). De
   masterlijst wordt in dezelfde commit meegenummerd.
5. De bestaande voorwaarden blijven: `media_*` blijft audiovisueel (DEC-128), en `play_history` krijgt een
   onderwerp-verwijzing die later een publicatie aankan.

**Consequences:** Venster 3 opent voor de catalogusrijen van S4, S5 en S22 volgens
`docs/pleya-server-contract-window-3.md`, met een eigen besluit zodra de eerste rij erin landt.

## DEC-151: Inline uitvoering, een testinstance eerst, en de Plex Replacement Readiness Gate

**Date:** 2026-10-19
**Status:** accepted. Productbesluit van Michel op 19 oktober 2026.

**Decision:**

1. Uitvoering gebeurt in één sessie zonder standaard-subagents. Per taak code en test, per mijlpaal één
   review, een PR naar `main` en een compact rapport. Contractwijzigingen gaan per venster, niet per slice.
2. Nieuw werk wordt eerst uitgerold op een volledig geïsoleerde testinstance naast productie: eigen map,
   compose-project, containernamen, netwerk, poort, databasevolume, `.env`, signing key en gebruikers.
   Geen tunnelkoppeling, geen gedeelde secrets, media alleen read-only. Productie (`web.pleya.app`) wordt
   alleen met een aparte go van Michel aangeraakt.
3. `PLEX_OFFLINE_REPLACEMENT_GATE` heet voortaan de **Plex Replacement Readiness Gate**; de technische
   sleutel blijft staan. Plex blijft draaien en wordt nooit gestopt, gewijzigd of verwijderd, ook niet in
   acceptatietests. De gate is groen wanneer Pleya Server zelfstandig werkt (bibliotheken, metadata,
   artwork, playback, transcode, gebruikers, voortgang), veilig naast Plex op dezelfde bestanden draait
   (read-only) en geen verplichte Plex-koppeling of -migratie kent. Het bewijs komt van de testinstance.
4. De status van code, CI en hardware wordt apart gerapporteerd.

**Consequences:** Het "Plex-container stoppen" in hoofdstuk 9 van de vervangingsmatrix vervalt als
testhandeling; de zeven categorieën blijven.

## DEC-152: protocolvenster 3 opent voor de catalogusrijen, en M2a landt als eerste deel

**Date:** 2026-10-19
**Status:** accepted. Uitwerking van [DEC-150](#dec-150-volgorde-van-het-resterende-serverwerk-eerst-een-werkende-keten-daarna-de-vervangingsgate-boeken-direct-erna) en [DEC-149](#dec-149-ps-14-is-vrijgegeven-voor-uitvoering-en-geeft-s3-vrij-en-s6-niet) punt 5; Michel gaf akkoord op 19 oktober 2026.

**Decision:**

1. Venster 3 (`docs/pleya-server-contract-window-3.md`) opent voor de catalogusrijen: pakket B (S4.1 tot
   S4.3), pakket C (S4.4 tot S4.6) en pakket D1 (S5.1 tot S5.3, S5.5). De pakketten A, D2, E, F en G
   (boeken, boekzoeken, leesvoortgang) blijven in het voorstel staan en blijven dicht tot hun eigen besluit.
   Het venster sluit voor de catalogusrijen zodra D1 geland is (M3).
2. Het eerste deel is **M2a**: `Item.summary`, `Item.genres` en `Item.content_rating` uit pakket B
   (B1 tot B3), alle drie optioneel en nullable. De bron is voorlopig de metadata-provider (TMDB); de
   `.nfo`-bron en de dekkingspoort (B2 "alleen gevuld als de bibliotheek door de 80%-poort is") volgen met
   M2b, en tot dan geldt de poort niet omdat geen sidecar de waarde zet. `Item.people`, B5 en B6 blijven
   voor M2b.
3. Migratie `0013_metadata.sql` draagt de kolommen en de eerste helft van de kandidatenlaag
   (`metadata_candidates`, `provider_artwork`); `0014_metadata_failed.sql` voegt de kandidaattoestand `failed` toe, zodat een hardnekkig falende titel met oplopend uitstel achteraan komt in plaats van de ronde te blokkeren. Dat is het nummer dat J.6 aan S3 gaf; S3 neemt het
   eerstvolgende vrije nummer, zoals 8.1 van het voorstel al zegt.
4. De providerronde loopt nu als eigen werker in het serverproces en niet als job. De job-vorm met
   `GET /jobs`-zichtbaarheid hoort bij S22 (venster 8) en wijzigt het contract.

**Consequences:** Een client die de velden niet kent merkt niets (optioneel, additief, regel 1 tot 3 van
hoofdstuk 3). De velden zijn getoetst met `check_protocol.sh`, `verify-protocol.sh` (echte antwoorden) en de
Dart-parser. De TMDB-sleutel staat als `PLEYA_SERVER_TMDB_KEY` in de omgeving; zonder sleutel verandert er
niets aan het gedrag.

## DEC-179: Playback Handoff gaat over de Companion Remote-verbinding en speelt als expliciete startpositie

**Date:** 2026-10-19
**Status:** accepted; northstar `docs/assets/playback-handoff/` (45-a tot en met 45-t2) goedgekeurd door Michel op 19 oktober 2026, ter vervanging van het eerste voorstel
**Context:** Michel wil tijdens het kijken op een iPhone met één druk de film of aflevering naar Pleya op Apple TV overdragen, zonder AirPlay of schermspiegeling, en zonder dat een oude lokale kijkpositie de overdracht overschrijft. De codebase heeft al wat daarvoor nodig is: de Companion Remote (UDP-discovery op poort 48633, authenticatie op dezelfde Plex-home of Jellyfin-gebruiker, een WebSocket met commando's en `syncState`), `navigateToVideoPlayer` en `PlaybackResumeResolver`, waarvan de bovenste laag een expliciet gevraagde positie is.
**Decision:**
1. Transport is de bestaande Companion Remote. Nieuw is één commando, `RemoteCommandType.handoff`, achteraan in de enum (de draad draagt de index). Het draagt `serverId`, `itemId`, `positionMs`, titel en afzendernaam, dus dezelfde sleutel als de Top Shelf-links en geen leverancierspad: Plex, Jellyfin/Emby en Pleya Server werken zolang de ontvanger de server kent. Lokale bestanden, gedownloade items en live tv bieden de knop niet aan.
2. De ontvanger haalt het item op, sluit een openstaande speler en opent de speler met `startPosition`. Dat gaat als `requested` de resolver in en wint van elk lokaal en backend-record, dus een oude positie op de Apple TV kan de overdracht nooit overschrijven. `resolveWatchState` staat uit, zodat een refetch of cache niet meedingt.
3. De Apple TV meldt `syncState {handoffPlaying: id}` zodra de speler echt speelt (eerste `playing`), of `{handoffFailed: id}` bij een onbekende server, een niet-afspeelbaar item of een speler die niet start. De iPhone speelt door tot de eerste melding; bij `failed`, bij een verbroken verbinding of na 20 seconden zonder antwoord blijft hij spelen en toont hij een melding. Bij `playing` sluit hij de speler zoals de Stop van de afstandsbediening dat doet, dus met de gewone voortgangsrapportage.
4. Een Apple TV luistert standaard (`enableCompanionRemoteServer` staat nu ook op tvOS aan); op iPhone blijft de standaard uit, de afzender start geen host.
**Beperking tvOS (niet te omzeilen):** een iPhone kan Pleya op een Apple TV niet starten. tvOS kent geen app-start van een ander toestel (geen universal link of Handoff/NSUserActivity van iOS naar tvOS), en een geschorste app houdt zijn socket en UDP-beacon niet vast. De overdracht werkt dus alleen als Pleya open staat op de Apple TV (op elk scherm, ook in de speler). Is Pleya niet gevonden, dan zegt de sheet dat eerlijk en vraagt hij Pleya op de Apple TV te openen. Geen Apple TV-code of server in de weg: een wakker-maakpad via de mediaserver (Plex player-API, Jellyfin Sessions) valt om dezelfde reden weg.
**Naam en icoon:** voor gebruikers heet de functie Pleya Fly (Michel, 20 oktober 2026), toelichting "Verder kijken op een ander apparaat". Het icoon staat in `docs/assets/pleya-fly/` (app-asset `assets/icons/pleya-fly.svg`, widget `PleyaFlyIcon`). Klassen, sleutels en protocol houden hun interne namen.
**[A-23d] Pleya Fly van de Apple TV naar een iPhone of iPad** (besluiten Michel, 20 oktober 2026). Het protocol blijft gelijk, de rollen draaien om voor één fly: de iPhone of iPad host en de Apple TV verbindt als client. De iPhone luistert alleen zolang Pleya op de voorgrond staat (start bij `resumed`, stopt bij `paused`, want iOS laat de sockets van een geschorste app vallen) en standaard staat dat aan; de instelling Pleya Fly ontvangen zet het uit. Daarmee vervalt voor de iPhone punt 4 hierboven (de iPhone startte geen host). Die host is handoff-only: `main_screen` laat elk commando behalve `handoff` vallen (`routesHostCommand`), zodat een ander lid van de Home de iPhone niet met pijltjes kan bedienen, en de afstandsbediening op een andere iPhone toont geen iOS-hosts. Verbindt de iPhone zelf als client (de kiezer naar de Apple TV of de afstandsbediening), dan stopt de provider die host en start hem na `leaveSession` opnieuw; de zin hierboven dat een hostende iPhone de overdracht weigert, geldt niet voor deze host. Bij Annuleren tijdens het herverbinden en bij opgeven na vijf pogingen start de host meteen opnieuw. Een mislukte verbinding zonder `leaveSession` ruimt de provider op bij de volgende terugkeer naar de voorgrond; de kiezer naar de Apple TV roept `leaveSession` na een mislukte verbinding altijd aan. Zolang er een clientsessie bestaat, start geen host, en een host die nog bindt terwijl een andere sessie de peer service overneemt, of terwijl de iPhone naar de achtergrond gaat, sluit zijn server weer. Een handoff-only host telt niet als verbonden (`isConnected`), zodat geen verbonden-indicator blijft branden, en een zoekactie die de identiteit opnieuw afleidt, start een host die draaide opnieuw. De Apple TV stopt voor het verbinden zijn eigen host, want host en client delen één peer service, en start hem na elke uitkomst opnieuw; een iPhone die als afstandsbediening met de Apple TV verbonden is, valt tijdens een fly weg. De kiezer is een subweergave van het spelerpaneel (DEC-101), met de knop in de spelerbalk en een rij onder de slaaptimer; hij toont alleen beacons met platform `iOS`. Op de iPhone komt geen bevestiging: hij speelt meteen. Een ander profiel wisselt zoals in A-23b, met de pincode op de iPhone. De Apple TV stuurt geen `plexUserToken` mee, dus A-23c geldt alleen van iPhone naar Apple TV. Termijnen zijn die van A-23 en A-23b. Een kanaal waarvan de verbinding geweigerd werd, sloot nooit, waardoor `leaveSession` bleef hangen en de Apple TV daarna niet meer hostte; `disconnect` wacht daar nu hoogstens 2 seconden op. Niet op een toestel geverifieerd (A-22): de echte fly, de pincode op de iPhone, achtergrond en terugkeer van de iPhone, en of iOS zonder multicast-entitlement UDP-broadcast mag versturen.
**[A-23d] Vertrouwensgrens: de Home** (besluit Michel, 21 oktober 2026, accepted risk). Pleya Fly neemt de Plex Home of Pleya Home als vertrouwensgrens. De handshake bewijst dat een toestel het Home-geheim kent, dus dat het bij de Home hoort, en niet welke gebruiker het is: de `userUUID` in de handshake is een bewering die de host alleen tegen de ledenlijst van de Home controleert (bij Jellyfin zit de gebruiker in het geheim zelf en speelt dit niet). Een ander Home-lid op hetzelfde netwerk kan zich daardoor als het actieve profiel voordoen en een handoff forceren; de pincode en de profielwissel worden dan overgeslagen, omdat de host denkt dat de afzender al dat profiel is. Hetzelfde lid kan zich ook als ontvanger voordoen: een toestel met het Home-geheim kan beacons uitzenden en een fly aannemen die voor een ander toestel bedoeld was. Dat risico is aanvaard onder drie voorwaarden: alleen leden van de Home kennen het geheim, de aanval vraagt hetzelfde lokale netwerk, en in deze richting gaat geen token van de Apple TV naar de telefoon (A-23c blijft iPhone naar Apple TV). Opnieuw beoordelen bij een brede release, of zodra een Pleya Server meerdere huishoudens deelt en de Home dus niet meer één huishouden is. De Home-sleutel blijft zoals hij is; dit besluit vraagt geen codewijziging.
**Consequences:** De afzender neemt de positie op het moment van de druk; de iPhone speelt door tot het antwoord komt, dus de Apple TV kan enkele seconden terug beginnen. Het eindrapport van de iPhone (stop) en de eerste rapporten van de Apple TV gaan allebei naar de mediaserver; de laatste schrijver wint en dat is niet gegarandeerd de Apple TV (het stoprapport van de iPhone kan na de eerste voortgangsmelding van de Apple TV aankomen). De iPhone stuurt `handoffCancel` bij een time-out, zodat een late start op de Apple TV niet blijft spelen; een gepauzeerde iPhone wordt een spelende Apple TV, want de pauzestand gaat niet mee. Bekende grenzen na een adversariële Codex-ronde, bewust niet opgelost: (1) [opgelost na de hardwarefout van build 387] `handoffPlaying` volgde `pause == false`, en dat event kwam op tvOS niet aan; de oorzaak is een vermoeden uit de code, niet op een toestel bewezen: vermoedelijk komt het eerste pause-event bij het observeren tijdens init vóór de listener van `_wirePlayerStreams`, en verandert `pause` daarna niet meer, dus de iPhone bleef doorspelen. De Apple TV bevestigt nu op lopende positie: in de positielistener, terwijl de speler speelt en de positie minstens 1 seconde voorbij de eerste waargenomen positie is (`shouldAcknowledgeHandoff`), waarbij een sprong van meer dan 2 seconden of een stap terug de basis opnieuw zet (`nextHandoffBaselineMs`), zodat een seek geen voortgang is; het playing-event bevestigt niet meer. Een vastlopende stream bevestigt dus niet; (2) [gebouwd in A-23b] de handshake laat elke gebruiker van de Plex Home toe, maar een overdracht schrijft voortgang naar het account van het actieve profiel. Is de gebruiker van de iPhone een ander dan die van het actieve profiel (`handoffUserMatches`), dan wisselt de Apple TV eerst naar diens profiel: een Plex Home-profiel van die gebruiker op hetzelfde account, anders precies één lokaal profiel dat dat account voor die gebruiker via een koppelrij heeft (`profileForHandoffSender`). Geen of meer dan één treffer geeft de weigering met reden `profile`; een pincodedialoog die de gebruiker op de Apple TV annuleert geeft reden `pin` met een eigen tekst in de sheet (`activateProfileWithPin` meldt dat via `onPinCancelled`). Elke andere mislukte wissel (een uitzondering, `activate` die false geeft, een opslagfout, binden, `mayActivate` die weigert omdat de iPhone annuleerde of de pincodetermijn verliep) geeft een algemene mislukking zonder reden, met de bestaande melding voor mislukt. De iPhone speelt in beide gevallen door. Is het gevonden profiel al het actieve, dan weigert de Apple TV ook met `profile`: dat kan alleen bij tegenstrijdige gegevens, en een activatie van hetzelfde profiel bouwt de sessie niet opnieuw op, dus niemand zou het verzoek oppakken. Hoe: de Apple TV zet het verzoek eerst in `playbackHandoffLedger` (een object buiten de profielsessie; een tweede overdracht stuit daar meteen op en krijgt geen tweede dialoog), meldt `handoffSwitching` met de profielnaam en of er een pincode komt, en activeert dan met `activateProfileWithPin`, dat over de pincode beslist voordat er iets wisselt. `awaitBindingSettle` geldt dus niet meer als pincodesignaal en dient alleen om op de servers te wachten. De nieuwe sessie start de host opnieuw, neemt het verzoek uit de ledger en speelt het zodra de servers gebonden zijn; elke uitkomst gaat naar de iPhone en naar de ledger. De iPhone wacht na `handoffSwitching` 120 seconden in plaats van 20, behandelt de verbreking als verwacht, blijft tot het einde van die termijn om de paar seconden (hoogstens 4) herverbinden en vraagt met `handoffQuery` naar de uitkomst (`handoffPending`, `handoffPlaying` of `handoffFailed`). Termijnen op de Apple TV, zodat hij nooit nog start nadat de iPhone heeft opgegeven, ook al bereikt een `handoffCancel` hem tijdens de wissel niet: de pincode moet binnen 60 seconden na het melden van de wissel zijn aanvaard (de dialoog wordt niet gesloten, maar een latere pincode of een pincode na een `handoffCancel` wisselt niet), en het afspelen moet binnen 30 seconden na die aanvaarding beginnen, ook nog eens gecontroleerd vlak voor de start na het binden. Ook na het binden geldt die laatste starttijd: de ontvanger krijgt in dit pad de rest van het startvenster mee, opent de speler niet meer erna (gecontroleerd na het ophalen en vlak voor `navigateToVideoPlayer`), meldt dan `handoffFailed` en komt vrij, ook als `fetchItem` blijft hangen; een late uitkomst van die fetch wordt genegeerd. De laatste start ligt zo uiterlijk 90 seconden na de melding, en de iPhone houdt 30 seconden over voor het ophalen, de speler en het antwoord. De nieuwe host probeert poort 48632 vijf keer met 200 ms ertussen voordat hij een willekeurige poort neemt, omdat de host van de vorige sessie die poort nog kan vasthouden. Veiligheidsmodel: de `userUUID` in de handshake is een bewering. De auth-tag bewijst alleen kennis van het Home-geheim en de host controleert alleen of de uuid in de ledenlijst van de Home staat, dus elk toestel van de Home kan elke uuid noemen. Met een pincode beschermt de pincode op de Apple TV, zoals bij de profielkiezer; zonder pincode staat het gelijk aan de kiezer, die iedereen in de kamer met de afstandsbediening kan bedienen. [A-23c] Geen pincode op de Apple TV als de iPhone al in dat profiel zit (besluiten Michel, 20 oktober 2026). Is het actieve profiel op de iPhone beschermd (Plex Home `plexProtected`, of lokaal met pincode), dan stuurt de iPhone het Plex-gebruikerstoken uit de koppelrij van dat profiel voor het Plex-account van de handshake mee als `plexUserToken` (`plexUserTokenForHandoff`). De Apple TV vraagt met dat token `GET /api/v2/user` op bij plex.tv (hoogstens 8 seconden) en slaat de pincode alleen over als de uuid in het antwoord gelijk is aan die van het doelprofiel en aan de `userUUID` uit de handshake (`verifyPlexHomeTokenProof`). Het doelprofiel moet een beschermd Plex Home-profiel op dat account zijn, of een beschermd lokaal profiel met precies één koppelrij, en die rij wijst naar dat Plex-account en die gebruiker (`handoffTokenProofUuid`). Een lokaal profiel met een tweede koppelrij, ook als die naar Jellyfin of een ander account wijst, houdt zijn pincode: het token bewijst alleen die ene Plex-gebruiker. De controle loopt nadat het verzoek in de ledger staat en voordat `handoffSwitching` vertrekt, dat dan `handoffPin: false` meldt. `activateProfileWithPin` krijgt het bewezen token, vraagt eerst `mayActivate` en bewaart pas daarna iets. Bij Plex Home komt het token in de koppelrij en wordt het profiel als vooraf geverifieerd gemarkeerd, zoals na een pincode die op de Apple TV is ingetypt; weigert Plex het token later, dan vraagt de binder de pincode zoals voorheen. Een lokaal profiel wisselt via `activate(..., pinProven: true)` en zijn koppelrij blijft ongemoeid. Elke andere uitkomst (geen token, een token langer dan 128 tekens, een andere uuid, 401 of 403, plex.tv onbereikbaar of te traag, een fout bij het opzoeken) geeft de pincodedialoog van `activateProfileWithPin` op de Apple TV zoals in A-23b. Mislukt na een geldig bewijs het bewaren van het token, dan wisselt de Apple TV wel maar zonder de markering als vooraf geverifieerd; de binder vraagt dan de pincode via `/home/users/{uuid}/switch`, zoals hij doet wanneer Plex een bewaard token weigert. Het token komt in geen log: het verzoek heeft geen eigen `toString`, foutmeldingen op dit pad loggen alleen het fouttype, en de Apple TV registreert een token bij `LogRedactionManager` zodra plex.tv het heeft bevestigd. Een onbevestigd token komt niet op die begrensde lijst, zodat nep-tokens geen echte eruit kunnen drukken. Bewust aanvaarde restrisico's: het token reist over de Companion Remote-lijn, waarvan de sleutel uit het Home-geheim komt, dus een lid van de Home op hetzelfde netwerk of een valse host met dat geheim kan het lezen; het token staat daarna in de database van de Apple TV, versleuteld met `CredentialVault` zoals elk gebruikerstoken, maar de sleutel daarvan staat in de app-voorkeuren: dat beschermt tegen het inzien van een losse database, niet tegen iemand met toegang tot de hele app-container; en een Plex-token is niet aan een toestel gebonden, dus wie het onderschept kan het elders gebruiken tot de gebruiker het intrekt. De iPhone kan niet weten welk profiel op de Apple TV actief is en stuurt het token dus ook mee als dat al zijn eigen profiel is; de Apple TV doet er dan niets mee. Niet op een toestel geverifieerd. Voor Jellyfin zit de gebruiker in het geheim zelf (`deriveJellyfinSecret`), dus een andere gebruiker komt niet door de handshake en daar verandert niets. Grenzen van de wissel: na een gelukte wissel blijft de Apple TV op het nieuwe profiel, ook als binden of afspelen daarna faalt. De iPhone herverbindt op het laatst bekende adres en met dezelfde auth-context; blijft de poort toch bezet, of levert het nieuwe profiel geen Plex-context voor die Home op (bijvoorbeeld een lokaal profiel waarvan de Home-gegevens ontbreken), dan vindt de iPhone de host niet terug. Hij krijgt dan na 120 seconden de melding dat de overdracht niet lukte, terwijl de Apple TV binnen zijn termijn wel kan starten: dan spelen beide; (3) het stoprapport van de iPhone gebruikt de gewone Stop en trekt zijn schrijfrecht niet in; (4) twee overdrachten vlak na elkaar kunnen elkaar op de Apple TV kruisen, en [opgelost in A-23b] een vastlopende `fetchItem` op het gewone pad zonder wissel houdt de ontvanger niet meer bezet: hij krijgt 15 seconden om te starten (de iPhone wacht daar 20), meldt daarna `handoffFailed`, komt vrij en negeert een late fetch. Wel opgelost: het transcode-offset (het item krijgt de overdrachtspositie als view offset, anders start Plex en Jellyfin op de oude serverpositie), een laat succes sluit alleen de speler waar de overdracht begon, een geannuleerde overdracht sluit geen lopende speler, en de annuleerlijst is begrensd. Niet op een toestel geverifieerd: discovery op tvOS, de overgangstijd en het gedrag op een echt netwerk staan open voor de hardwareronde (A-22). Een Apple TV van een ander profiel wisselt eerst naar het profiel van de afzender en weigert alleen zonder passend profiel of na een geannuleerde pincode (zie grens 2); ook de wissel is niet op een toestel geverifieerd. Een iPhone die zelf host is, krijgt de knop wel maar weigert de overdracht, en een lopende remote-sessie van de iPhone wordt door de overdracht verlaten.

## DEC-153: Voorrang van bronnen per veld, en de .nfo als bron die ids en cast levert

**Date:** 2026-10-19
**Status:** accepted. Productbesluit van Michel op 19 oktober 2026. Wijkt op één punt af van RB-27 ("sidecar wint van provider").

**Context:** De bibliotheek bevat zo'n 2800 `.nfo`-bestanden (Radarr, Sonarr) met een TMDB-id, plot, genres,
kijkwijzer en cast. De tekst in die bestanden is Engels, de server levert via TMDB Nederlands. Volgde de regel
uit RB-27 letterlijk, dan werden de Nederlandse samenvattingen die de app al toonde bij de eerste scan
overschreven door Engelse.

**Decision:**

1. Voorrang per veld, hoog naar laag: handmatige correctie, dan de provider in de servertaal, dan de
   sidecar, dan wat technisch uit het bestand volgt. De sidecar vult alleen wat de provider niet vult.
2. De sidecar behoudt één taak waar hij wel voorgaat: een TMDB-id in de `.nfo` is een verwijzing en geen gok. Het
   is stap 1 van de driestapsregel en slaat het zoeken over. Een dubbelzinnige titel is met een id geen probleem.
3. Cast en regie (`Item.people`) komen uit de `.nfo`, want TMDB-credits halen we niet apart op. Afbeeldings-
   adressen uit een `.nfo` worden niet gevolgd: ze wijzen naar willekeurige hosts, en alleen de vaste
   providerhost mag worden aangeroepen.
4. Een rondenummer (`metadata_candidates.pass`) laat een nieuwe versie van de ronde elk item één keer
   opnieuw doorlopen, ook eerder gematchte en ambigue.

**Consequences:** Pakket B4 (`Item.people` met `character`) landt in venster 3. De Nederlandse teksten blijven
staan. Een titel die TMDB niet kent maar waarvoor een `.nfo` bestaat krijgt toch een samenvatting. RB-27 is op
punt 1 bijgesteld; de overige regels van RB-27 blijven.

## DEC-154: de artworkladder landt in venster 3 als pakket C1 tot C3, zonder het beheerpad

**Date:** 2026-10-19
**Status:** accepted. Uitwerking van [DEC-152](#dec-152-protocolvenster-3-opent-voor-de-catalogusrijen-en-m2a-landt-als-eerste-deel) punt 1 (pakket C).

**Decision:**

1. `GET /artwork/{artwork_id}` levert bij `width` een trede van een vaste ladder (poster 240, 480, 960, 1920;
   backdrop 480, 960, 1920, 3840), naar boven afgerond, nooit opgeschaald, als `image/jpeg`, met een eigen
   sterke ETag per trede. `capabilities.artwork_sizes` (C1) belooft dit en niets anders. De tekst bij `width` (C2) en de
   `Cache-Control`-tekst (C3, het werkelijke `public, max-age=300, must-revalidate`) volgen het gedrag.
2. De bewerking is een terugval-gedreven dienst: een mislukte of te trage ffmpeg-aanroep geeft het origineel
   met de validator van het origineel. De trede staat vast vóór de `If-None-Match`-controle, dus een 304 maakt niets.
3. De beheerroutes voor de cache (C4: `GET` en `DELETE /server/artwork-cache`) volgen in een eigen stap met hun
   autorisatiematrixregels (S4.6). De cache is tot dan niet beheerbaar vanaf de API; de afgeleide maten zijn
   herbouwbaar en staan onder `CacheDir/artwork-sizes`.

**Consequences:** de Flutter-app stuurt al `?width=` en krijgt na deze uitrol kleinere afbeeldingen zonder nieuwe
build. De boekcover (A5) gebruikt dezelfde ladder zodra pakket A landt; er is geen contractwijziging voor nodig.

## DEC-155: dekkingspoort, aandachtslijst en handmatige correcties landen in venster 3

**Date:** 2026-10-20
**Status:** accepted. Opdracht van Michel op 20 oktober 2026 ("de rest van M2b: dekkingspoort, correcties voor de 13 openstaande titels"). Verruimt [DEC-152](#dec-152-protocolvenster-3-opent-voor-de-catalogusrijen-en-m2a-landt-als-eerste-deel) met vier operaties en één foutcode.

**Decision:**

1. **B5, de dekkingspoort.** `GET /libraries/{id}/metadata-coverage` (klasse `admin`) meldt hoeveel films of series
   samenvatting, genres en sidecar-bijdrage hebben. Onder 80 procent genres laat de server `Item.genres` weg (B2);
   samenvatting en kijkwijzer vallen er niet onder. De uitslag staat vijf minuten in een geheugencache per
   bibliotheek; een mislukte meting sluit de poort niet.
2. **S22.5 in kleine vorm.** `GET /metadata/attention` toont wat niet vanzelf matcht, faalde of is afgewezen, met de beste
   vijf zoektreffers als alternatieven. `PUT /items/{id}/metadata-match` legt de keuze van een beheerder vast (die gaat voor
   op een `.nfo`-id en op zoeken) en wekt de ronde. `DELETE` wijst af: de velden en afbeeldingen van de provider gaan weg,
   sidecarwaarden blijven, en de titel komt nooit meer vanzelf aan de beurt, ook niet bij een nieuw rondenummer.
3. **Eén nieuwe foutcode, `library.invalid_match`** (400), in het bestaande domein `library`. Een `external_id` is een positief
   geheel getal tot tien cijfers en niets anders, want hij komt later in een providerpad.
4. **Migratie `0016`**: toestand `rejected` en de vlag `manual` op `metadata_candidates`. Rondenummer 3 zet elk item één keer
   opnieuw aan de beurt zodat de alternatieven ook voor de bestaande ambigue en niet-gevonden titels worden vastgelegd.
5. Tot het beheerscherm in de webclient (S10) bestaat, loopt dit via `curl` met een admintoken. Een app-scherm komt er niet.

**Consequences:** matrixregels 41 tot en met 44 (vierenvijftig operaties). Geen bestaand veld of enum verandert; alles is additief.

## DEC-156: D1 landt met filters, facetten en `library.filter_invalid`, en een backfill voor "laatst gekeken"

**Date:** 2026-10-20
**Status:** accepted. Opdracht van Michel op 20 oktober 2026 ("begin met het ontwerp van de contractrijen in docs/pleya-server-contract-window-3.md (pakket D1) en bouw daarna de server"). Werkt pakket D1 uit dat [DEC-152](#dec-152-protocolvenster-3-opent-voor-de-catalogusrijen-en-m2a-landt-als-eerste-deel) vrijgaf. De uitwerking staat in 4.4 van `docs/pleya-server-contract-window-3.md`.

**Decision:**

1. **Filters op `GET /libraries/{id}/items`.** `genre`, `year`, `year_from`, `year_to`, `watch`, `content_rating`, `audio_language`
   en `resolution`; OF binnen een herhaalde parameter, EN tussen parameters. De sorteringen `last_played_at` en `duration` komen
   erbij, met `null` achteraan in beide richtingen. Alles onder de nieuwe vlag `capabilities.filters`.
2. **`GET /libraries/{id}/facets`** (klasse `authenticated`, matrixregel 45): de waarden met tellingen over de hele bibliotheek,
   `watch` per aanvrager, genrefacet leeg zolang de dekkingspoort dicht staat. Het genrefilter zelf is niet gepoort.
3. **Eén nieuwe foutcode, `library.filter_invalid`** (400), met `details.parameter` en `details.value`. Een stil genegeerd
   filter geeft een lijst die niet is wat de client vroeg.
4. **De cursor draagt een vingerafdruk van sortering en filterset**; een cursor uit een andere combinatie is
   `library.cursor_invalid`. Na de challenge-review van 20 oktober draagt hij ook de bibliotheek, en de aanvrager zodra de
   lijst van die aanvrager afhangt (`last_played_at` of een `watch`-filter).
   `total_estimate` telt de gefilterde lijst, en `duration` sorteert een serie op zijn langste aflevering.
5. **Migratie `0017`** (`pg_trgm` in schema `public`, trigramindexen, `watch_states.last_played_at`) en **`0018`** (taalcodes in
   `media_streams` van de T-vorm naar de B-vorm). **Afwijking van 8.1 ("geen backfill"):** `0017` vult `last_played_at` voor
   bestaande rijen met positie of `watched` uit `updated_at`, want zonder die stap is de kijkgeschiedenis die er al is niet te
   sorteren.
6. **App (S14).** `PleyaCapabilities.filters`, de filterparameters in de browse-aanroep, `fetchLibraryFiltersWithValues` uit
   de facetten, en `refreshLibraryMetadata` als scan (admin). Zonder de vlag stuurt de client geen filters en geeft een
   gefilterde aanvraag een lege pagina, nooit een ongefilterde. `_postJson` gooit nu bij een mislukte schrijfactie (backlog 24.3),
   zodat de offline-wachtrij een 5xx op `POST /watch-state` ziet.

**Consequences:** vijfenvijftig operaties; geen bestaand veld of enum verandert. De `unified_catalog`-filtercapaciteit rekent
Pleya Server nu mee als filteruitvoerder; de lokale map is de bron die dat niet doet.

## DEC-157: Venster 5 deel 1 gaat open voor `POST /playback/plan`, en het plan levert voorlopig alleen direct play

**Date:** 2026-10-20
**Status:** accepted. Opdracht van Michel op 20 oktober 2026 om M4 (S17 en S18) door te bouwen volgens de masterlijst.

**Decision:**

1. **Eén operatie, regel 46.** `POST /playback/plan` (klasse `authenticated`, bibliotheekautorisatie van het item), onder
   `capabilities.playback_plan`. Body gesloten: `item_id`, `version_id?`, `capabilities?` (`DeviceCapabilities`, de vier lagen van
   PS-5 met per veld `{value, confidence, overridden}`). Antwoord `PlaybackPlan` met `delivery_mode`, `stream_url`, `container`,
   `video`/`audio`-besluit, `seekable`, `session_id` en `reason` plus `reasons`. De foutcode `playback.not_playable` (415) krijgt
   hiermee zijn zender; hij stond al in het register.
2. **De planner is een pure functie** (`internal/playback`) van versie-eigenschappen, capabilities en beleid, getest met een tabel
   die per rij levering én reden vastlegt. Onbekend keurt niets af (gedrag van vóór PS-5). De drempel verschilt per eigenschap:
   een `inferred` codec- of containerlijst telt mee, een `inferred` HDR-lijst niet. De bitrategrens geldt niet op het lokale netwerk.
3. **Goedkoopste passende versie**, niet de beste: eerst de lichtste levering, dan de laagste bitrate, een onbekende bitrate als
   duurste. Wie meer wil vraagt een `version_id`.
4. **Beleid.** Zolang S18 niet bestaat staan remux en transcode uit (`Policy{}`), dus de server levert alleen `direct_play`. Laat het
   harde filter niets over, dan is dat `415` met de redenen, de laatste `server.transcode_unavailable`. Zodra de transcoder er is,
   verhoogt alleen `playbackPolicy()` en verandert de planner niet.
5. **App.** `PleyaServerClient` stuurt de capabilities uit `DeviceCapabilitiesService` en volgt een `direct_play`-plan (versiekeuze).
   Een mislukt of onbekend plan houdt direct play van de gekozen versie: een verkeerd gemeld toestel mag afspelen niet blokkeren.
   De webspeler volgt in S8; het web heeft nog geen afspeelpad.

**Consequences:** zesenvijftig operaties; geen bestaand veld verandert. `ColorTransfer` en `DoviProfile` staan nu op `catalog.Stream`
(de kolommen bestonden al sinds 0002). S18 heeft het beleid en de sessiekant nog te doen.

## DEC-158: Omzetten (S18) draait ffmpeg per sessie naar HLS met fMP4, en de planner blijft ongewijzigd

**Date:** 2026-10-20
**Status:** accepted. Vervolg op DEC-157 binnen dezelfde opdracht (M4).

**Decision:**

1. **Een sessie is een ffmpeg-proces.** `POST /playback/plan` start bij `remux`, `direct_stream` of `transcode` een sessie en wacht
   tot het eerste segment bestaat. Uitvoer is HLS met fMP4-segmenten in `/transcode/<sessie>/`; `container` is `hls`, `seekable`
   is `false` (de lijst groeit mee, er is geen herstart op een zoekpositie). Dat laatste is een bekende grens, geen aanname: zoeken
   buiten het omgezette deel is een vervolg op S18.
2. **De argumenten zijn een vaste lijst** (`transcode.BuildArgs`). Het pad komt uit de catalogus; de audiocodec is `aac` of `eac3`,
   de kanalen 1 tot en met 8. Een test legt vast dat het pad precies één keer voorkomt, direct na `-i`.
3. **Levensduur.** Een sessie leeft zolang er een hartslag (`POST .../heartbeat`) of een bestandsaanvraag komt; na een minuut
   zonder beide stopt de server hem en ruimt de map op. `DELETE` stopt hem direct. Een herstart ruimt `/transcode` en zet achtergebleven
   rijen op `stopped`. Het maximum is `PLEYA_SERVER_TRANSCODE_MAX_SESSIONS` (standaard 2, 0 zet omzetten uit); een volgende sessie
   is `503 playback.transcode_busy`.
4. **Eigendom.** Een sessie is van de gebruiker die hem startte; voor ieder ander, ook een beheerder, is hij onvindbaar
   (matrixregel 47 tot en met 49, byte-gelijk aan een sessie die niet bestaat). Segmenten volgen de autorisatie van de stream, en
   bij een `stream_token` of `ss` krijgt elke verwijzing in de lijst die query mee, want een speler neemt hem niet over.
5. **Hardware.** Opstarten test VAAPI met een echte testcodering; slaagt die niet, dan is software het antwoord met een reden in het
   log. Alleen SDR-transcode gebruikt VAAPI, HDR gaat door een tone-mapping in software. De image krijgt `intel-media-va-driver`,
   `i965-va-driver` en `vainfo` uit de distributie (geen eigen ffmpeg-bouw nodig, dus geen compilatie op de Celeron);
   `compose.hwaccel.yaml` mapt `/dev/dri` en groep 937, en `deploy-nas.sh` voegt hem toe als `renderD128` bestaat.
6. **Gemeten op de NAS-testinstance (20 oktober 2026).** VAAPI werkt op `renderD128`: HEVC naar H.264, eerste segment na
   2,1 s, ongeveer 4,7 keer realtime (19 segmenten van vijf seconden in 20 s), `/transcode` leeg na het stoppen. De eerste opzet liet
   de GPU ook decoderen en faalde op de eerste testfilm ('requested VAProfile is not supported'); sindsdien decodeert software en codeert
   de GPU, en een mislukte hardwarestart wordt één keer in software herhaald.
7. **Buiten deze stap:** ondertitels inbranden en WebVTT-sidecars (matrix uit het plan), een kwaliteitsladder met bitratekeuze,
   zoeken met herstart, en `GET/DELETE /transcode-sessions` voor beheer met scherm 37 (S18.5).

**Consequences:** negenenvijftig operaties; nieuwe foutcodes `playback.transcode_busy` (503) en `playback.transcode_failed` (502).
Migratie `0019_transcode_sessions.sql` (de masterlijst noemde `0017`, dat was bezet).



## DEC-180: tvOS brede bibliotheek met volgende rij als doorkijk

**Date:** 2026-10-22
**Status:** accepted (Michel)
**Roadmap:** A-06/A-06b, A06B-WIDTH1.
**Context:** De tweerijen-fit maakte posters smaller, behield zes kolommen en voegde de vrijgekomen breedte aan de zijmarges toe. Michel keurde de Films-bladerstand van [de mockup](assets/tvos-library-width-2026-10-22/index.html) goed, inclusief de ruimere art/titelafstand, en gaf opdracht tot en met tvOS TestFlight.
**Decision:** De bibliotheekcatalogus (Alle films/series en dezelfde gedeelde catalogusroute voor een bron of Alles bekijken) gebruikt op standaarddensity het brede raster, met zes grote posters op het TV-referentiecanvas. De actieve rij blijft volledig zichtbaar; een volgende rij mag deels zichtbaar zijn. De dichtheidsvoorkeur blijft werken. De gemeenschappelijke TV-kaart krijgt vaste extra ruimte tussen art/focusring en titel; kaarten verschuiven niet bij focus.
**Consequences:** Dit vervangt voor de catalogus de eerdere eis van twee volledige rijen uit A06B-ROOM1. Andere rasters behouden hun expliciete tweerijen-fit. Gedeelde kaartafstand en veilige zijmarges gelden ook daar; hun bestaande acties, metadata, focus en rechten blijven behouden. Unified impact: alleen gedeelde TV-presentatie, geen leverancierspad, bron-/rechtensamenvoeging of backendwijziging. TestFlight en simulatorbewijs zijn geen fysieke Apple TV-acceptatie.

## DEC-181: Big P is eigen werk van Michel en valt niet onder de GPL

**Date:** 2026-10-25
**Status:** accepted (Michel)
**Roadmap:** E-05.
**Context:** Michel heeft Big P (naam, figuur, beelden en stem) zelf gemaakt en bedacht. De beelden en de stem staan in de publieke GPL-repo, zodat iedereen ze nu mag hergebruiken.
**Decision:** Beelden en stem van Big P krijgen "alle rechten voorbehouden" en verhuizen naar een aparte private repo; `NOTICE` sluit ze uit van de GPL, naast de bestaande uitzondering voor naam en logo van Pleya. Code en mockups rond Big P blijven GPL tenzij Michel daar apart over besluit. Merkbescherming voor naam en figuur wordt onderzocht.
**Consequences:** Builds halen de bestanden met leestoegang op; een build zonder toegang krijgt een placeholder. Eerst een juridische toets (herkomst, bijdragen van anderen, binary tegenover bron onder GPLv3, publieke website). Kopieën die al onder de GPL zijn verspreid, ook in de git-historie en forks, blijven onder de GPL. Unified impact: niet van toepassing, het raakt licentie en build en geen bibliotheekgedrag.

## DEC-159: De persoonlijke laag (S20) koppelt favoriet en waardering los van kijkstatus, en geschiedenis is een rij per afspeelsessie

**Status:** besloten, 20 oktober 2026 (M5, S20). Raakt het protocolvenster alleen voor de rijen 52 tot en met 60.

**Decision:**

1. **Geschiedenis.** `play_history` krijgt een rij per (gebruiker, item, sessie), geschreven door `watch.Apply` in dezelfde transactie
   als de kijkstatus. Alleen echt kijken telt: `mark_watched` en `mark_unwatched` maken geen rij, een geweigerde gebeurtenis ook niet
   (een backlog-melding wel, want die is echt gekeken). Bestaande `watch_states` worden bij de migratie met sessie `backfill` overgenomen.
2. **`Item.favorite` en `Item.rating` staan buiten `user_state`.** Kijkstatus is server-authoritative met een eigenaar en een
   lease (DEC-049); favoriet en waardering zijn gewone aantekeningen van de aanvrager. Door ze los te houden hoeft `user_state` niet
   te veranderen en ziet een ander ze nooit.
3. **Spoorvoorkeur met terugval.** Een keuze op een serie geldt voor haar seizoenen en afleveringen, tenzij daar een eigen keuze staat
   (aflevering, dan seizoen, dan serie). Het antwoord noemt `source_item_id`, zodat een app weet waar de keuze vandaan kwam.
4. **Nummering.** De migratie heet `0020_personal.sql`; de masterlijst noemde `0019`, dat was bezet door de omzetsessies.

**Consequences:** zeventig operaties; nieuwe foutcode `library.personal_invalid` (400, `details.field`); vier capabilityvlaggen
(`history`, `favorites`, `ratings`, `track_preferences`). Het web-scherm 19 en "Bekeken door" op detail (S20.4) volgen met de webslices.

## DEC-160: Downloads (S23) leveren een bestand met een door de server uitgerekende SHA-256, en de app controleert hem

**Date:** 2026-10-23
**Status:** accepted (mandaat M1 tot en met M7)
**Roadmap:** S23.1, S23.2, S23.3, S23.5.
**Context:** De bestaande downloadwachtrij van de app kent alleen een url en haalt die op. Plex en Jellyfin zetten hun token in de url; Pleya Server gebruikt een bearer-header, en een hervatting mag nooit een stuk van een ander bestand aan een onvolledig bestand plakken.
**Decision:**
1. Een download is een eigen rij (`POST /downloads`), eerst `preparing` terwijl de taak `download_digest` de SHA-256 uitrekent, dan `ready` of `failed`. De client leest de stand tot `ready`.
2. Levering heeft een sterke `ETag` (`"sha256-<hex>"`) en `Digest` en `Repr-Digest`. `Range` werkt alleen met een `If-Range` gelijk aan die ETag. Verandert het bestand na het hashen (grootte of wijzigingstijd), dan is het 409 `library.download_changed` en vraagt de client een nieuwe download.
3. Het recht `download` (tussen `view` en `manage`) wordt bij het aanmaken en bij elke byte-aanvraag getoetst. Een onzichtbare bibliotheek is 404, een zichtbare zonder recht 403 `library.download_not_permitted`, zodat de app de knop weglaat. De download van een ander bestaat niet.
4. In de app krijgt `DownloadResolution` een `headers`-veld en een `sha256`; de manager geeft de headers aan de taak en vergelijkt na afloop de digest. Een afwijkend bestand wordt verwijderd en de download mislukt.
**Gecorrigeerd 2026-10-23:** de drie codes heetten eerst `download.*`, een negende foutdomein dat het contract (acht domeinen) niet kent; een opgenomen antwoord had de validator laten falen. Ze heten nu `library.download_not_permitted`, `library.download_not_ready` en `library.download_changed`, en de drie antwoorden worden nu opgenomen en tegen het contract gevalideerd.
**Consequences:** Vijfenzeventig operaties; foutcodes `library.download_not_permitted` (403), `library.download_not_ready` (409, herhaalbaar), `library.download_changed` (409). Migratie `0021_downloads.sql`. Buiten deze stap: omgezette versies (de ladder) als downloadbron, sidecar-ondertitels en het scherm op Mijn Pleya (S23.4, bij de webslices). Na een herstart van de app is de verwachte digest niet meer in het geheugen, dus een in die tussentijd afgeronde download wordt niet gecontroleerd; de digest in de database opslaan is een vervolg als dat in de praktijk voorkomt. Bekende beperkingen uit de review: een nieuwe aanvraag voor dezelfde versie vervangt de vorige rij van die gebruiker; de bearer-header wordt bij het klaarzetten in de taak gezet, dus een transfer die langer dan de levensduur van het toegangstoken wacht of pauzeert krijgt een 401 en moet opnieuw worden klaargezet; de gecachete SHA-256 vertrouwt op grootte en wijzigingstijd; `capabilities.downloads` staat alleen aan met een jobrunner.

## DEC-161: Remote hardening (S24) telt in eigen tekstformaat en laat het subpad aan de proxy

**Date:** 2026-10-23
**Status:** accepted (mandaat M1 tot en met M7)
**Roadmap:** S24.1 tot en met S24.5.
**Context:** S1.8 had vertrouwde proxy's, publieke URL, CORS en de limiter op login al gebouwd, en de publieke-endpointlijst stond al als test. Wat ontbrak waren metrics, een Range-testset door proxy's en de recepten.
**Decision:**
1. Metrics zijn een kleine eigen implementatie in het Prometheus-tekstformaat, zonder bibliotheek, op een aparte listener die standaard op loopback staat (`PLEYA_SERVER_METRICS_ADDR`, `off` zet hem uit). Het endpoint is niet geauthenticeerd; het adres is de beveiliging. Er zijn twee tellers, zonder pad als label.
2. Het subpad is een taak van de proxy. De server kent geen voorvoegsel, want elke client plakt zijn basis-URL voor elk pad uit een antwoord.
3. De Range-testset gebruikt drie proxy-opstellingen in-process (`httputil.ReverseProxy`); de echte tunnel blijft een handmatige controle via `POST /server/connectivity-check`.
**Consequences:** Geen contractwijziging en geen migratie. Histogrammen voor latency en een gauge voor lopende omzetsessies ontbreken en zijn een vervolg als een operator ze nodig heeft.


## DEC-162: Back-up, restore en upgrade (S25) zijn één tar met versleutelde geheimen, een hersteltest in een eigen database en een guard vóór de migratie

**Date:** 2026-10-23
**Status:** accepted (mandaat M1 tot en met M7)
**Roadmap:** S25.1 tot en met S25.5. S25.6 (scherm 35, Dart-client) en S25.7 (off-site) vallen erbuiten.
**Context:** RB-26 vraagt een back-up met database, config en verpakte geheimen, een wekelijkse hersteltest die de echte database niet raakt, een restore met onderhoudsmodus en een bevestiging die noemt wat verloren gaat, een upgrade die eerst een back-up maakt en een nieuwere database weigert, en vier faalpaden met elk een code. De runtime-image had geen `pg_dump`, en Debian bookworm levert versie 15 tegen een database op 18.
**Decision:**
1. Een back-up is één tar in `PLEYA_SERVER_BACKUP_DIR` (standaard `/backups`): manifest, `pg_dump` als gzip, de gewone bestanden uit `/config` en de geheime versleuteld (Argon2id plus AES-256-GCM) met `PLEYA_SERVER_BACKUP_KEY`. Zonder sleutel blijven de geheimen weg; ze staan nooit leesbaar in een back-up. Dump en tellingen komen uit één geëxporteerde snapshot. Rechten 0600, en er is geen download-endpoint.
2. Doel, tijdstip (03:30) en bewaartermijn (14 dagen) zijn omgevingsvariabelen en geen `PATCH /settings`-sleutels, om dezelfde reden als de auditretentie van S1.5. De nieuwste geslaagde back-up blijft altijd staan.
3. `pg_dump` en `psql` komen met `COPY --from` uit `postgres:18.6-bookworm` op de digest die `compose.yaml` al pint, plus vijf Debian-bibliotheken; geen PGDG-bron ernaast. De testimage krijgt hetzelfde. Gemeten op linux/amd64 tegen de image van `main`: `docker image inspect` van 214,8 naar 216,2 MB, `du -sx /` in de container van 575 668 naar 579 192 KiB, dus 3,4 MiB erbij.
4. De hersteltest zet de dump terug in een eigen database `pleya_restoretest_<willekeurig>`, draait de migraties en telt titels, gebruikers, bibliotheken en kijkstatus na tegen het manifest; een naam zonder dat voorvoegsel of gelijk aan de echte database wordt geweigerd. Wekelijks na de geplande back-up, en op verzoek via `POST /backups/{id}/verify`.
5. Restore: bevestiging is de letterlijke zin uit `restore_confirmation` (tijdstip en wat verloren gaat), fout is `server.confirm_mismatch` met de zin in `details.expected`. Alles wat te toetsen valt gebeurt vóór de onderhoudsmodus; daarna gaat de dump in één `psql --single-transaction` terug, met psql gedood vóór de invoer sluit als het lezen faalt, en herstart het proces (exitcode 75).
6. Het register (`backups`, `backup_restore_tests`, migratie 0022) volgt de map en niet andersom: hun rijen gaan niet mee in de dump, en het opstarten registreert wat er in de map staat.
7. De upgrade-guard maakt vóór de eerste migratie een back-up en start niet als die mislukt; een database nieuwer dan de binary geeft een weigering met de uitleg wat te doen. `deploy-nas.sh` weigert zolang de back-upmap op de NAS ontbreekt.
8. Faalpaden: `storage.full` (volle schijf, ook via `writeInternal` op elk endpoint), `server.database_unavailable` (nieuw, 503, herhaalbaar), `playback.transcode_failed` (crashende omzetter) en `playback.file_corrupt` (nieuw, 422): mislukt een omzetting, dan beslist een tweede ffprobe van de bron of het bestand stuk is.
**Consequences:** Venster 7 krijgt vijf operaties (tachtig in totaal), matrixregels 66 tot en met 70, capability `backups` en vijf codes in bestaande domeinen (`server.maintenance`, `server.database_unavailable`, `server.backup_busy`, `server.backup_not_restorable`, `playback.file_corrupt`); geen nieuw foutdomein. Niet gebouwd uit J.5c: `POST /server/maintenance-mode` en `Server.upgrade{}`; de onderhoudsmodus bestaat alleen tijdens een restore, en de upgrade-informatie hoort bij scherm 35. Bekende beperkingen: na een restore is de geschiedenis van hersteltests van vóór de restore weg; de hersteltest heeft het recht `CREATEDB` nodig; de failure-domain-waarschuwing vergelijkt alleen apparaatnummers; een back-up met geheimen is zonder de wachtzin niet volledig terug te zetten.

## DEC-182: A-24b bouwt Instellingen en Mijn Pleya na volgens de northstars, met de groepen van de borden

**Date:** 2026-10-25
**Status:** accepted (Michel, ontwerpkeuzes 24 oktober 2026 en het A-24b-pakket)
**Roadmap:** A-24 (vervolgronde A-24b).
**Context:** De eerste A-24-ronde gaf Instellingen vooral een andere stijl op de oude indeling en liet Mijn Pleya ongemoeid. Het A-24b-pakket ([`docs/assets/a24b-northstars/`](assets/a24b-northstars/README.md)) maakt de gekozen borden tot de vorm om na te bouwen: Instellingen in richting 02 (Apple TV+ Studio), Mijn Pleya in richting 01 (Editorial), beide op iPhone en Apple TV.
**Decision:**
1. De categorieën en groepen van de borden vervangen de oude indeling. Op iPhone heeft de hoofdpagina Voor jou, Verbindingen en profielen en Systeem; op Apple TV een rail met Weergave, Afspelen, Taal en ondertitels, Bibliotheken, Home aanpassen, Koppelingen, Big P (in een build met Big P) en Geavanceerd. Elke bestaande instelling en Mijn Pleya-bestemming houdt een plek; de volledige mapping van oude naar nieuwe plek staat in [`docs/plans/PARITEIT_A24B.csv`](plans/PARITEIT_A24B.csv). De automation-ids van de bestaande rijen blijven gelijk, ook waar een rij naar een subpagina verhuisde; `settings.appearance.category` verviel met de oude TV-categorieën. Nieuw zijn `settings.back`, `settings.choice.option` en `my_pleya.watchlist_item`; de nieuwe rijen `settings.add.*` en `settings.sources.*` zijn instanties van het bestaande `settings.tile`.
2. Warm gebroken wit geldt alleen binnen Instellingen, ook op de onderliggende instellingenpagina's. Mijn Pleya, Home en de rest van de app houden monoTheme, ook in Licht.
3. De code beslist welke functies bestaan, met hun voorkeur, provider en voorwaarde; de borden beslissen waar en hoe ze verschijnen. Wat alleen op een bord staat wordt niet gebouwd zonder apart besluit, wat alleen in de code bestaat krijgt een plek in de groep die het best past.
4. Besluiten Michel van 25 oktober 2026 over de open afwijkingen: App-taal staat als eerste rij in Taal en ondertitels; de TV-schakelaar als getekende pil en de rechterkolom van 440 pt zijn geaccepteerd; op TV reserveert een kijklijstkaart twee titelregels, zodat een gefocuste titel tot twee regels heel leesbaar is zonder kleinere letter en zonder dat een kaart verschuift (een langere titel wordt nog afgekapt); de groepsnamen zijn in Licht dezelfde als in Donker en OLED.
**Consequences:** iPhone en Apple TV delen voor Mijn Pleya één indeling en dezelfde regels voor kijklijst en Big P-kaart. Resterende verschillen met de borden staan per acceptatieregel in [`docs/plans/AFWIJKINGEN_A24B.md`](plans/AFWIJKINGEN_A24B.md); de open punten daar wachten op Michel. Simulatorbewijs is geen hardware-acceptatie. Unified impact: alleen presentatie, geen backend-, bron- of rechtenpad.

## DEC-163: Edge-to-edge op iPhone, geen effen balk in paginakleur onder de statusbalk

**Date:** 2026-10-26
**Status:** accepted (Michel, 26 oktober 2026)
**Roadmap:** A-24 (vervolg op A-24b).
**Context:** Op iPhone (TestFlight 410) toonde de Instellingen-kop boven de Studio-kop een effen balk in paginakleur achter klok en Dynamic Island. De wash en het artworkpaneel begonnen op `top = MediaQuery.paddingOf(context).top`, dus de statusbalkstrook kreeg alleen de paginakleur.
**Decision:**
1. Achtergrond, wash en artwork van een scherm lopen door tot de bovenrand; alleen inhoud respecteert de safe area. Zie [`docs/agents/ui-and-tv.md`](agents/ui-and-tv.md#edge-to-edge-op-iphone).
2. De Studio-kop begint op y=0; een zachte verticale fade (statusbalk plus 12 pt) over het artwork houdt de glyphs leesbaar.
3. De ingeklapte Studio-balk is een `GlassSurface` met de paginakleur op 80%. Glas staat standaard uit, dus voor een standaardgebruiker blijft de balk effen; de iPad heeft geen Studio-kop en geen glas.
4. Het logo in het artwork blijft onder de statusbalk.
**Consequences:** De regel is alleen voor de Studio-kop en -balk gebouwd. De ingeklapte balk van de detailhero en de gewone instellingenbalken zijn nog effen en blijven open tot hun eigen pakket. Open punt: het artworkpaneel krijgt de statusfade nog niet zolang de serverclient niet is geregistreerd (de merkachtergrond staat er dan voor). Nieuwe schermen met een kop of artwork volgen dezelfde regel. Unified impact: alleen presentatie, geen backend-, bron- of rechtenpad. Hardware-acceptatie op een iPhone blijft open tot Michel het op toestel ziet.

## DEC-164: De server trekt toestelsessies met een dode verversketen zelf in, en Pleya Web logt uit op de server

**Date:** 2026-10-26
**Status:** proposed (gebreken uit productie, ter beoordeling in de PR)
**Roadmap:** herstel op S1.5/S1.8 (sessies) en S10.4/S10.5 (toestellenlijsten); masterlijst 3a, X4.
**Context:** Op productie had de enige gebruiker 19 toestellen in `GET /sessions`, waarvan 16 met de plaatshouder `Unknown device` en sommige 52 dagen niet gezien. Drie oorzaken. Pleya Web stuurde bij setup en login geen `device_id` of `device_name`, dus elke browsersessie kreeg de plaatshouder. Uitloggen in Pleya Web gooide alleen de tokens in de browser weg en riep `POST /auth/logout` niet aan, dus elke login daarna was een nieuwe rij naast de oude. En een toestelsessie heeft geen eigen einddatum (DEC-123): als haar laatste refreshtoken verloopt kan ze nooit meer ververst worden, maar `revoked_at` blijft leeg en de rij staat tot in lengte van dagen in de lijst.
**Decision:**
1. Een dagelijkse ronde (bij het opstarten en om 04:00 lokale tijd, een half uur na de standaard back-up) trekt een sessie in als aan alle vier voldaan is: soort `device` of `legacy`; niet ingetrokken; `last_seen_at` ouder dan de refreshlevensduur die nu geldt (`refresh_token_ttl`, per ronde gelezen, nooit korter dan 24 uur); en geen refreshtoken van die sessie dat nog niet ingetrokken en nog niet verlopen is. De laatste voorwaarde is de echte toets: wie de levensduur van 90 naar 30 dagen verlaagt heeft nog tokens met 90 dagen uitstaan, en die sessies blijven staan tot hun laatste token verloopt. API-tokens (`api`, eigen `expires_at`) raakt de ronde nooit. De cascade is die van `DELETE /sessions/{id}`, inclusief het intrekkingsregister.
2. Geen nieuwe omgevingsvariabele en geen instelling. De drempel volgt uit de refreshlevensduur; een tweede getal ernaast zou kunnen afwijken van wat de keten werkelijk doet.
3. Geen regel in `admin_audit`. Die tabel kent als bron alleen `http` en `mcp` (CHECK in migratie 0008), `operation` is volgens het contract een operationId, en `AuditSource` is in het bevroren `openapi.yaml` `[http, mcp]`. Een bron `system` vraagt een migratie plus een protocolwijziging, en het venster is dicht. De ronde logt daarom één regel per ronde met aantal, drempel en `source=system`, die in de ringbuffer achter `GET /server/log` belandt. Een auditbron `system` is een voorstel voor het volgende venster.
4. Pleya Web stuurt bij setup en login `device_id` en `device_name`, alleen onder `capabilities.sessions`. De id is `web-` plus een UUID v4 uit `crypto.getRandomValues` (`randomUUID` bestaat alleen in een secure context, en `http://nas:8832` is dat niet), bewaard in `localStorage` en anders voor de levensduur van de pagina. De naam is browser plus platform ("Safari op macOS"), nooit de volledige User-Agent, hooguit 64 tekens; het schema `DeviceName` noemt alleen een minimum.
5. Uitloggen in Pleya Web roept onder `capabilities.sessions` eerst `POST /auth/logout` aan. Lukt dat niet, dan meldt de browser toch af. Na het roteren van de ondertekensleutel blijft het lokaal, want dan zijn alle sessies al ingetrokken.
6. Login vervangt geen eerdere sessie met dezelfde `device_id`; dat blijft zo (`TestLoginWithAKnownDeviceIDAddsASession`). Stapelen voorkomen is de taak van uitloggen en van deze ronde, niet van login, omdat een native client met twee verbindingen naar dezelfde server elkaar anders zou uitloggen.
7. Beheer krijgt op scherm 27 en 31 "Oude toestellen opruimen" (30, 60 of 90 dagen, standaard 30) voor sessies die nog wel kunnen verversen maar niet meer gebruikt worden. Nooit het eigen toestel, nooit een API-token, altijd achter een bevestiging die aantal en toestellen noemt. Het zijn losse `DELETE /sessions/{id}`-aanvragen; een fout stopt de rij niet. "Overal uitloggen" gebruikt sindsdien dezelfde rij en stopt ook niet meer bij de eerste fout.
**Consequences:** De lijst toont na de eerstvolgende start alleen sessies die nog kunnen verversen. Voor de gebruiker verandert er verder niets: een ingetrokken sessie had geen werkend credential meer. De plaatshouder `Unknown device` verschijnt in het beheer als "Onbekend toestel" met de dag van aanmelden. Bestaande rijen zonder naam houden die naam; alleen nieuwe logins vanuit Pleya Web dragen er een. Open: de auditbron `system` (punt 3) en een toestelnaam voor native clients die nog niets sturen.


## DEC-165: BP-08b geheugensync krijgt een scoped protocolvenster

**Datum:** 26 oktober 2026
**Status:** accepted
**Roadmap:** BP-08b, samen naar TestFlight met A-08 / IOS-DL-BACK1.
**Besluit:** Michel kiest Pleya Server voor persoonlijke Big P-geheugensync en geeft daarna het
[concrete contract](plans/2026-10-26-big-p-geheugensync.md) en bijbehorende server/client-migraties
vrij met de opdracht door te gaan tot een TestFlight-build samen met de Downloads-terugknop.
Het venster omvat uitsluitend `assistant_memory`, GET/PUT `/users/me/memory`, POST
`/users/me/memory/clear`, hun nieuwe schemas/foutdomein en autorisatiematrix. De zes
compatibiliteitsregels staan in het contract getoetst; bestaande routes en enums veranderen niet.
**Gevolgen:** eigen fase BP-08b naast de bestaande serverstroom, geen algemene refactor of
chatsync. Geheugen blijft bij één expliciet gekozen eigen serveraccount; geen profielnaamkoppeling,
kind-/household-sync of MCP-toegang. CAS, duurzame ackgeneraties, wis-epoch/tombstones en
restorequarantaine beschermen tegen gegevensverlies/herleven. Onafhankelijke adversariële review,
gerichte tests, code-/protocolgates, simulatorbewijs en normale PR-CI blijven vereist. Het venster
sluit pas met het voorgeschreven bewijs; een TestFlight-upload is geen hardwareacceptatie.
Er is geen opdracht voor een productie-NAS-deploy, upload van bestaande gebruikersherinneringen
of externe/publicatie naar App Review.

## DEC-166: Instellingen op Apple TV zonder vaste bovenbalk, en de rail past in het venster

**Date:** 2026-10-26
**Status:** accepted (Michel, 26 oktober 2026); gewijzigd door DEC-199 (Aanvragen inklapbare balk) voor punt 1
**Roadmap:** A-24 (vervolg op A-24b).
**Context:** De density-audit van 26 oktober 2026 mat Instellingen op een Apple TV-canvas van 1920x1080 pt: bovenbalk 144 pt, vaste kop 175 pt en hintregel 70 pt, samen 36% van de hoogte. De rail van acht categorieën liep 876 pt (pitch 108 pt) in een kolom van 691 pt, waardoor Big P en Geavanceerd deels buiten beeld vielen tot ze gekozen waren. De tekst zelf staat op de tvOS-maten (minimum 23 pt, standaard 29 pt, Apple HIG, Typography); kleiner maken was geen optie.
**Decision:**
1. Instellingen (`tvMyPleyaNestedRoute` voor `TvMyPleyaSection.settings`) en elke pagina die vanuit Instellingen in de shell opent, krijgen `TvTopNavPresentation.collapsible` (`kTvSettingsTopNav`, `tvSettingsTopNavFor`). Zolang de focus in de pagina staat is de balk weg; UP vanaf de bovenste pil, rij of tegel brengt hem terug (op subpagina's zonder eigen weg omhoog via `tvExitUpToBar`), DOWN gaat de pagina weer in, Menu stapt terug zoals voorheen. Dit vervangt PB-1 alleen voor deze pagina's; de andere Mijn Pleya-secties, collectie en persoon houden de vaste balk.
2. Een pagina op `TvPageSurface` onder een route die het venster dekt, houdt zelf de bovenste overscanband (`TvCatalogLayout.topSafeInset`). Onder een vaste balk verandert er niets.
3. De rail krijgt een pilinzet en tussenruimte van 12 pt (was 18 en 16 uit DEC-139). De pil blijft boven de 56 pt van een tvOS-knop en het label blijft Body (29 pt). Met de balk weg passen acht pillen met ruimte over en staan de kop en vier tot vijf rijen van Weergave in beeld.
4. Geen tekst wordt kleiner en niets komt onder 23 pt. De Studio-eyebrow (`WEERGAVE`, `LIVE VOORBEELD`) kwam uit op 22 pt en heeft nu 23 pt als ondergrens.
**Consequences:** `nav.bar` meldt op TV `hidden`, zodat Verify de afwezigheid van de balk kan toetsen (`tvos.settings.no-top-bar`). Mijn Pleya zelf, catalogus, Home en speler blijven ongewijzigd; Mijn Pleya krijgt een eigen northstar. Simulatorbewijs is geen hardware-acceptatie. Unified impact: alleen presentatie, geen backend-, bron- of rechtenpad.

## DEC-167: A-24c, Mijn Pleya op Apple TV wordt de persoonlijke kijkomgeving en Instellingen krijgt een eigen ingang in het topmenu

**Date:** 2026-10-26
**Status:** accepted (Michel, eigen northstarpakket Mijn Pleya A v4.1)
**Roadmap:** A-24 (vervolgpakket A-24c, roadmapafwijking geregistreerd in de A-24-rij).
**Context:** De A-24b-pagina voor Mijn Pleya op Apple TV (twee kolommen, profielregel met serverstatus, Beheer met Instellingen, Logboeken, Over Pleya en Uitloggen) mengde kijken met beheer. Michel leverde op 26 oktober 2026 een eigen pakket met zes borden en een routetabel: [`docs/assets/a24c-northstars/02-Mijn-Pleya-v4/`](assets/a24c-northstars/02-Mijn-Pleya-v4/LEESMIJ-v4.md), met `pariteit-v4.csv` en de focusafspraken in `LEESMIJ-v4.md`.
**Decision:**
1. Mijn Pleya op tvOS toont alleen de persoonlijke kijkomgeving: de kop `Jouw wereld, <naam>.` met onderregel, links de Big P-kaart als één focusobject (alleen als Big P beschikbaar is), rechts eenmaal de kijklijst als posterpaneel met `Bekijk alles`, eronder één rij `Snel naar` met Samen kijken, Collecties, Afspeellijsten, Aanvragen, Bibliotheken en Activiteit. Elke tegel volgt zijn eigen voorwaarde uit `pariteit-v4.csv`; een ontbrekende optie laat geen lege plaats achter (`A15`). Downloads blijft weg op Apple TV en blijft als tegel op een Android TV.
2. Het topmenu krijgt één nieuwe bestemming, Instellingen, direct na Mijn Pleya. Volgorde: profiel, zoeken, Home, Series, Films, Live TV (alleen met de capability), Mijn Pleya, Instellingen, en rechts het woordmerk zonder focusstop. Dit vult de balkvolgorde van [DEC-064](#dec-064) aan. Offline blijft Instellingen staan naast Home en Mijn Pleya.
3. De ring in het topmenu verplaatst alleen de focus; de actieve pagina blijft staan tot Select, bij elke bestemming (LEESMIJ-v4: "Over een andere bestemming focussen verandert de actieve pagina niet"; borden `A13` en `A14`). Select op een andere bestemming wisselt de pagina en laat de ring op de pil, DOWN gaat de pagina in die op het scherm staat, en UP komt terug op de pil van die pagina. Menu met de ring op een andere pil zet de ring eerst terug op de pil van de pagina; alleen op die pil geeft Menu de app aan tvOS (afgeleid in review 557-M6). Dit vervangt het remotecontract van 2 september 2026, waarin de ring de pagina meteen wisselde, en werkt de referentiegate van DEC-120 bij. Zo staat het in LEESMIJ-v4 van Michel (Focusafspraken, regel 75: "Over een andere bestemming focussen verandert de actieve pagina niet"), een regel zonder uitzondering per bestemming; daardoor opent het accountmenu boven Mijn Pleya zoals `A14` tekent.
4. De avatar links opent een klein accountmenu met alleen `Wissel profiel` en `Uitloggen` (bord `A14`). Wissel profiel loopt via de bestaande shellcallback naar `AccountUiActions.openProfiles(asGate: true)`, Uitloggen via `AccountUiActions.logout` met de bestaande bevestiging. Back of Menu sluit het menu en zet de focus terug op de avatar; de achtergrond is zolang niet focusbaar.
5. Servers, Logboeken en Over Pleya staan onder Instellingen. Instellingen > Koppelingen > Servers opent dezelfde `TvServersPage` als voorheen, met de status eerst, Sluiten als standaardfocus en verwijderen achter de bestaande bevestiging; de kale verbindingenlijst eronder telt niet als vervanging. Het attentiepunt voor een verlopen serversessie verhuist van Mijn Pleya naar Instellingen.
6. Tekst op tvOS gaat niet onder 23 pt en wordt niet kleiner dan voorheen (besluit Michel, 26 oktober 2026). De kleine kapitalen die het bord op ongeveer 17 pt tekent, worden op 23 pt gebouwd en de layout schuift mee. Op het canvas van 1038 x 584 past de pagina zonder scrollen, met de laatste rij bereikbaar en heel.
**Consequences:** Dit vervangt het TV-deel van het A-24b-besluit voor Mijn Pleya (het besluit "A-24b bouwt Instellingen en Mijn Pleya na volgens de northstars": de Editorial-indeling op Apple TV, de rechterkolom van 440 pt en de twee titelregels op een kijklijstkaart). Het iPhone-deel blijft van kracht. Instellingen is op TV geen geneste route van Mijn Pleya meer maar een eigen bestemming; de Instellingen-subpagina's blijven geneste routes binnen de shell zoals [PB-1](tvos-redesign-implementatiecontract.md#pb-1-topnav-blijft-staan-op-tv-contentroutes) ze opent, nu onder Instellingen in plaats van onder Mijn Pleya. De bestemming Instellingen en haar subpagina's houden de inklapbare balk van [DEC-166](#dec-166-instellingen-op-apple-tv-zonder-vaste-bovenbalk-en-de-rail-past-in-het-venster): de ingang staat in het topmenu, op de pagina's zelf schuift de balk weg en UP haalt hem terug. De oude Beheer-tegels, de profielregel en de voetregel verdwijnen; elke route uit die tegels heeft een ingang in `pariteit-v4.csv`. Afwijkingen van de borden staan in [`docs/plans/AFWIJKINGEN_A24B.md`](plans/AFWIJKINGEN_A24B.md) onder "Mijn Pleya op Apple TV, v4". Simulatorbewijs is geen hardware-acceptatie; de Siri Remote-controle op een toestel staat open in [`docs/tvos-fysieke-correctieronde.md`](tvos-fysieke-correctieronde.md). Unified impact: alleen tvOS-presentatie en navigatie, geen backend, protocol of datamodel.

**Bijgewerkt door DEC-194 (topmenu wisselt bij focus, 4 november 2026):** punt 3 is vervallen. De ring op een bestemmingspil wisselt de pagina meteen, Menu in de balk volgt weer de regel van vóór A-24c, en de avatar blijft een bediening zonder paginawissel. De punten 1, 2, 4, 5 en 6 blijven van kracht.


## DEC-183: P5 en PS-15 vrijgegeven voor afronding van Pleya Server en apps

**Date:** 2026-10-29
**Status:** accepted. Michel koos expliciet “P5 en PS-15 vrijgeven” tijdens de uitvoering van het gezamenlijke plan.

**Decision:** Het bestaande voorstel `pleya-server-p5-locator-proposal.md` is geaccepteerd: Readium Locator plus de SHA-256-publicatiedigest, herstel-/conflictregels en validatie zoals daarin beschreven. PS-15 is vrijgegeven voor de reader en leesvoortgang uit S6/S9/S12/S14 binnen de bestaande Unified Library en goedgekeurde platformroutes. De overige voorwaarden van DEC-128/149 blijven gelden: audiovisuele tabellen niet als boekenmodel gebruiken, geen DRM/winkel/abonnement of nieuwe TV-reader, het boekencontractvenster afzonderlijk toetsen en openen, en vereiste hardwaremeting behouden. Dit besluit geeft geen productie-, merge-, migratie- of releaseautorisatie.

**Consequences:** P5 en de PS-15-fasevrijgave zijn geen open productbesluiten meer. Contractcompatibiliteit, S3-afhankelijkheden, fysieke acceptatie en de overige releasepoorten blijven hun eigen bewijs vragen.

## DEC-184: playbackvenster voor kwaliteit en audiokeuze vrijgegeven

**Status:** geaccepteerd door Michel op 29 oktober 2026.

Michel gaf expliciet het afgebakende venster uit
`docs/pleya-server-playback-selection-proposal.md` vrij: optionele kwaliteitslimieten
en een stabiel audiospoor-ID, aparte capabilities en effectieve antwoordvelden,
planner-/ffmpeg-consumptie, validatie en compatibiliteitsbewijs. Alleen dit venster
is geopend; productie, merge en release blijven afzonderlijk.

## DEC-185: ondertitelvenster voor HLS-levering en selectie vrijgegeven

**Status:** geaccepteerd door Michel op 29 oktober 2026.

Michel heeft de aanvulling `docs/pleya-server-subtitle-delivery-proposal.md` expliciet
vrijgegeven: ingebedde levering via de bestaande ondertitelroute en optionele
selectie/off/burn in playbackplannen, met eigen capabilities, begrensde extractie,
cache-/rechtenbewijs en behoud van gedeelde voorkeuren. Dit opent uitsluitend het
beschreven ondertitelvenster. Productie, merge en release blijven afzonderlijk.

## DEC-168: S15.9 eerst een afzonderlijk Plex-migratievoorstel afbakenen

**Status:** geaccepteerd door Michel tijdens de gezamenlijke uitvoering, vastgelegd op 30 oktober 2026.

Michel koos “Migratie eerst afbakenen”. Werk eerst de noodzakelijke scope, identiteit-/accountkoppeling, conflictregels, proefimport, herstelbaarheid en volgorde ten opzichte van S15.5 uit in een afzonderlijk voorstel. Dit is geen keuze om leeg te beginnen en geen vrijgave van PS-12 of een import. S15.9 blijft open totdat het voorstel en het definitieve besluit over de kijkgeschiedenis vaststaan. De bestaande PS-12-vrijgave na S15 moet vóór uitvoering expliciet met de S15.5-gate worden uitgelijnd; dit besluit verplaatst die vrijgave niet stilzwijgend. Productie, merge en release blijven afzonderlijk.

## DEC-186: ondertitelvenster voor doorlopende voorbereiding van ingebedde sporen vrijgegeven

**Status:** geaccepteerd door Michel op 30 oktober 2026, besluit 1 uit `docs/qa/2026-10-30-pleya-windows-docker-report.md`.

Michel gaf het venster voor alleen `getSubtitle` en de ondertitelvoorbereiding in het
playbackplan vrij. Extractie van een ingebed spoor loopt los van de aanvraag door, met een
grens van 10 minuten en één werker. De aanvraag antwoordt binnen 30 s met `200` of met
`503 playback.transcode_busy` en `Retry-After: 5`; een herhaling sluit aan op de lopende
extractie. Geen nieuw veld, geen nieuwe enum en geen nieuwe code: alleen de begrenzingszin in
het contract wijzigt, en dat past binnen de zes regels van hoofdstuk 3. Een oude client krijgt
op hetzelfde moment `503` in plaats van `502` en faalt zoals nu. Web en Flutter herhalen zolang
de kijker dat spoor gekozen houdt; Flutter geeft mpv daarvoor een lokaal tijdelijk bestand in
plaats van de URL. Alleen dit venster is geopend; productie, merge en release blijven
afzonderlijk.

## DEC-187: venster voor persoonlijke gegevens vrijgegeven

**Status:** geaccepteerd door Michel op 30 oktober 2026, besluit 2 uit `docs/qa/2026-10-30-pleya-windows-docker-report.md`.

Michel gaf vier toevoegingen vrij: `DELETE /history`, `DELETE /history/{id}`, `kind` op
`GET /history` en `GET /ratings`, plus de nieuwe vlag `capabilities.personal_data` die ze samen
aankondigt. Vraag 31 uit de vragenlijst wordt zo uitgevoerd: volledig of selectief wisbaar, alleen
eigen regels, een regel van een ander is `404`. Wissen raakt `play_history` en niets anders;
positie, gezien en Verder kijken staan in `watch_states` en blijven. `DELETE /history` wist ook
regels uit een bibliotheek die de aanvrager niet meer mag zien, want het zijn zijn eigen gegevens.

Een eigen vlag en niet `history` of `ratings`: een server van vóór dit venster zet die twee ook op
waar, negeert `kind` stil en levert dan een ongefilterde lijst. Regel 4 van hoofdstuk 3 staat de
optionele parameter toe, 3.1 eist de vlag, en `filters` loste hetzelfde geval zo op. Eén vlag voor de vier, omdat ze in één venster komen en een client ze nooit
los hoeft te onderhandelen. Geen veld hernoemd, geen enum uitgebreid, geen verplicht aanvraagveld.
Regel 77, 78 en 79 staan in de matrix van hoofdstuk 16.4. Alleen dit venster is geopend; productie,
merge en release blijven afzonderlijk.

## DEC-188: venster voor de velden van downloads en bibliotheken vrijgegeven

**Status:** geaccepteerd door Michel op 30 oktober 2026, besluit 3 uit `docs/qa/2026-10-30-pleya-windows-docker-report.md`.

Michel gaf twee optionele antwoordvelden vrij: `device_name` op `Download` en `permission` op
`Library`, zichtbaar op `/server/downloads`. Regel 1 van hoofdstuk 3 dekt allebei en er is geen vlag
nodig: een client die het veld mist toont zijn terugval. `permission` hergebruikt de gesloten enum
`Permission` zonder waarde erbij, en staat alleen op `GET /libraries`.

De toestelnaam volgt het patroon van `play_history`: migratie 0025 zet `auth_session_id` op
`downloads` en de naam komt bij het lezen uit `sessions`. Bestaande rijen krijgen geen backfill,
want wie ze aanvroeg is nergens vastgelegd; zij en een sessie zonder naam geven `null`, en de web
toont dan "Toestel onbekend". "Bekeken door" blijft klasse admin: wat een huisgenoot kijkt is privé.
Ruimte per toestel valt buiten dit venster. Alleen dit venster is geopend; productie, merge en
release blijven afzonderlijk.

## DEC-189: venster voor 429 op /auth/refresh vrijgegeven

**Status:** geaccepteerd door Michel op 30 oktober 2026, het `429`-deel van besluit 5 uit `docs/qa/2026-10-30-pleya-windows-docker-report.md`.

`POST /auth/refresh` kent nu `429 auth.rate_limited` met `Retry-After` in hele seconden en
`details.retry_after_ms`. De code bestond al en is herhaalbaar, dus geen nieuwe code en geen vlag: een
client hoeft niet vooraf te weten of de server hem stuurt. Oudere Flutter-builds zetten een 429 al om in
`PleyaRateLimitedException` en houden hun token. Een webbundel van vóór dit besluit logt bij een 429 lokaal
uit; in cookiemodus herstelt de volgende paginalading de sessie, en de server levert dan de nieuwe bundel mee.

De grens is 30 verversingen achter elkaar en daarna één per twee seconden, per sessie. De sessie is de
sleutel omdat zij één toestel of browserprofiel is: twee tabbladen delen hun emmer, een lus in één client
raakt geen huisgenoot achter dezelfde NAT of tunnel, en dat hangt niet af van een juiste
`PLEYA_SERVER_TRUSTED_PROXIES`. Het token zelf kan de sleutel niet zijn: dat roteert, dus juist een lus zou
steeds een volle emmer krijgen. Een token zonder sessie telt op het clientadres, uit `X-Forwarded-For` alleen
achter een vertrouwde proxy en rechts gelezen. De limiter is een eigen instantie, zodat verzonnen
gebruikersnamen op login zijn emmers niet verdringen.

De grens staat vóór `RotateRefreshToken`, die zelf niet is gewijzigd. De rotatie, het respijtvenster van
twee minuten en de sessie-scoped intrekking uit DEC-123 blijven dus zoals ze zijn; de sessie-drop uit
augustus zat daar en niet in een limiet. De wachttijd is hoogstens twee seconden, zodat een client die zijn
antwoord kwijtraakte en eerst een 429 krijgt nog binnen het respijt terugkomt. Een 429 laat de cookie staan.

Web en Flutter wachten volgens `Retry-After` en proberen het opnieuw met hun huidige token, de web met tot
750 ms verschil per tabblad zodat twee tabbladen niet tegelijk terugkomen. Geven ze op, dan blijft het token
staan: de web gaat naar de onbereikbaar-staat met zijn poging per 30 s in plaats van naar inloggen, Flutter
geeft `PleyaRateLimitedException` zonder `isRevoked`. De bekende race van twee tabbladen die zonder 429
tegelijk verversen (lage bevinding in het rapport) is niet opgelost en niet erger geworden.

De opruimjob voor `stream_sessions` ontbrak en draait nu mee in de dagelijkse sessieronde. Alleen dit venster
is geopend; productie, merge en release blijven afzonderlijk.

## DEC-190: venster voor verzamelingen en afspeellijsten vrijgegeven

**Status:** geaccepteerd door Michel op 30 oktober 2026, besluit 4 uit `docs/qa/2026-10-30-pleya-windows-docker-report.md`: één venster per onderdeel en S19 eerst. S21 en S16 blijven dicht.

Het contract krijgt twee resources, `/collections` en `/playlists`, met elk negen operaties (regel 80 tot en
met 97 van de matrix, hoofdstuk 14c), twee vlaggen en twee foutcodes: `library.list_invalid` en
`library.list_not_owner`. Alles is nieuw, dus regel 1 van hoofdstuk 3 dekt de antwoorden en de vlaggen de
routes. `Collection.visibility` is een nieuw enum-veld en staat als zevende in 3.2: er mag later een waarde
bij, en een client die hem niet kent toont de verzameling als gedeeld, stuurt de waarde nooit terug en laat
de zichtbaarheid bij bewerken ongemoeid. Geen veld hernoemd, geen bestaande enum uitgebreid, geen verplicht
aanvraagveld op een bestaande route.

Twee operaties staan niet in J.5b: `POST .../items` en `DELETE .../items/{item_id}`. Met alleen `PUT` moet
"Toevoegen aan" op een kaart eerst de hele lijst lezen, en dan verliest een tweede tabblad zijn toevoeging
aan de eerste. De app-members `addToPlaylist` en `removeFromPlaylist` vragen hetzelfde. `PUT` blijft de enige
route die herordent, en zij doet dat atomair.

Zichtbaarheid is per rij: privé, iedereen of per gebruiker, en een afspeellijst alleen de eigenaar (vraag
30). Geen rol opent een privélijst, ook `owner` en `admin` niet. Buiten zicht is `404`, ook bij schrijven;
zichtbaar en van een ander is `403`, dezelfde vorm als `library.download_not_permitted`. Een item dat de
kijker niet mag zien telt nergens mee, en de eigenaar die een bibliotheekrecht kwijtraakt verliest niets:
zijn `PUT` laat die rijen op hun plek staan, naar het voorbeeld van favorieten die onzichtbaar worden zonder
gewist te zijn.

`position` is een sleutel met gaten. De server berekent uit de volledige lijst de langste reeks die al goed
staat en schrijft alleen de rest, zodat criterium 2 van PS-9C geldt zonder het contract op een
verplaats-operatie te bouwen. Een afspeellijst neemt alleen `movie` en `episode` aan; uitklappen van een
serie gebeurt in de client, omdat een rij die zelf niet speelt "Alles afspelen" en de speelduur breekt.

`shared_with` vullen kan vanaf deze commit alleen wie `GET /users` volledig ziet: `owner` en `admin`. Regel 14
zegt dat een lid alleen zichzelf ziet, en een gebruikerslijst voor leden is een eigen privacybesluit dat dit
venster niet neemt. De app-implementatie (S19.4) en journey 11 volgen in een eigen ronde. Alleen dit venster
is geopend; productie, merge en release blijven afzonderlijk.

**Aanvulling van 31 oktober 2026, besluit van Michel: delen is voor `owner` en `admin`.** Eerder kon een lid wel
`everyone` kiezen, en alleen het kiezen van gebruikers was aan beheerders voorbehouden omdat de namen ontbraken.
Nu zetten alleen `owner` en `admin` een andere `visibility` dan `private` of `shared_with`, bij aanmaken en bij
wijzigen; `member` en `restricted` houden hun verzamelingen privé en krijgen anders `403`. Dit valt binnen dit
venster en wijzigt een nog niet uitgebrachte resource, dus `POST /collections` krijgt een `403` en de regels
van hoofdstuk 3 worden niet geraakt. De code is nieuw: `library.list_share_not_permitted`. `list_not_owner` zou
hier iets onwaars zeggen, want de aanvrager is juist de eigenaar van zijn lijst. Afspeellijsten veranderen niet.
De server leest de accountrol per aanvraag. Een gedegradeerde beheerder houdt wat hij deelde: de regel kijkt naar
de aanvraag en niet naar de bestaande rij, en een ingetrokken recht wist niets. In de app is dit de enige
uitzondering op de eis uit het plan om `canAdministerServer` niet te gebruiken: delen gaat over `owner` of
`admin` met de rol vers vóór de aanvraag, en beheer van een canonieke verzameling blijft bij de `owner`.

**Aanvulling van 31 oktober 2026, reviewronde op S19: de naam van een deler is zichtbaar.** `Collection.owner`
blijft verplicht en gaat ook naar `member` en `restricted`. Wie een lijst ziet, ziet door wie hij gedeeld is;
beeld 17 toont dat als "door Sanne", en een gedeelde lijst zonder afzender leest als iets dat de server zelf
aanbiedt. Dit is de enige uitzondering op regel 14 in hoofdstuk 14c en geldt alleen voor lijsten die de kijker
al ziet: `GET /users` blijft zoals het was en `shared_with` gaat alleen naar de eigenaar. De zin in 14c is
aangepast. Een lid dat zijn rol verloor mag een lijst die nog gedeeld staat wel op `private` zetten.

**Aanvulling van 31 oktober 2026, reviewronde op S19: schrijven met een API-token vraagt bereik `admin`.**
`allowListSharing` gebruikt `canAdminister` en niet de accountrol alleen, want een `read`-token van de owner
kon een privélijst op `everyone` zetten. `DELETE /history`, `DELETE /history/{history_id}` en de schrijfroutes
op `/collections` en `/playlists` geven een token onder `admin` `403` met de nieuwe code
`auth.scope_insufficient`, vastgelegd in 17c.2. Beide routes op `/history` en de hele resource zijn nog niet
uitgebracht, dus een extra `403` raakt geen bestaande client en de regels van hoofdstuk 3 worden niet geraakt.
`POST /playlists`, `DELETE /history` en `DELETE /history/{history_id}` kregen die `403` in het schema.
Favorieten, waarderingen en spoorvoorkeuren vallen erbuiten: die zijn terug te zetten en bestonden al. Een
wijziging van `visibility` of `shared_with` schrijft een auditregel met de `operationId`; bewaren zonder
wijziging niet, want de web stuurt de zichtbaarheid bij elke hernoeming mee. De overige correcties raken het
contract niet in betekenis: `limit` op de vijf lijstoperaties verwijst naar de gedeelde parameter met maximum
500, wat de server al deed, en een cursor van `GET /history` weigert nu aantoonbaar een andere `kind`, wat het
schema al beloofde.

**Aanvulling van 31 oktober 2026, tweede reviewronde op S19: geschiedenis wissen staat in het auditlog, en een
degradatie trekt geen token in.** `DELETE /history` en `DELETE /history/{history_id}` schrijven een regel met
de `operationId`, want dit is de enige eigen handeling die niet terug te draaien is en een gelekt `admin`-token
zou anders geen spoor achterlaten. Een geweigerde aanvraag en een `404` schrijven niets; de overige lijstroutes
blijven erbuiten. De zin in 17c.2 beweerde dat een `member` deze routes niet met een token bereikt, en dat
klopte alleen voor een token dat hij zelf aanvraagt: `UpdateUser` trekt geen tokens in en `ownDataWrite` leest
het bereik. Het gedrag blijft zoals het is, want het raakt alleen eigen gegevens; delen en de adminklasse lezen
de rol en gaan dicht. Alleen de zin is gewijzigd. Dit zijn twee passages in `pleya-protocol-v1.md`;
`openapi.yaml` wijzigt niet, en beide operationId's bestonden al.

## DEC-191: reviewronde op het ondertitelvenster, de refreshketen en herordenen

**Status:** geaccepteerd door Michel op 31 oktober 2026 ("Fix alles"), op de bevindingen uit de review van de proefmerge. Alleen de drie onderdelen hieronder zijn open; productie, merge en release blijven afzonderlijk.

**Ondertitelwerker.** Besluit 1 blijft staan: één werker, 10 minuten, `503` met `Retry-After: 5`. Eronder komt een
wachtrij in plaats van wie het eerst pollt. De werker gaat om de beurt naar een andere gebruiker, een gebruiker heeft
hoogstens twee sporen in behandeling, en daarboven krijgt hij dezelfde `503` zonder plek in de rij. Een job leeft
zolang iemand erop wacht en 15 s daarna, hetzelfde venster als het onthouden van een fout: een antwoord met
`Retry-After: 5` en een proxy die een stille aanvraag afkapt zijn op dat moment niet te onderscheiden van een kijker
die wegging, en een herhaling moet aansluiten. Komt die niet, dan stopt de job en is de werker vrij. Dat scherpt de
zin "loopt los van de aanvraag door" aan: los van de aanvraag, niet los van elke vraag. Geen veld, geen code.
De cache overleeft een herstart, een hit ververst de leeftijd, en wat net is uitgegeven blijft vijf minuten staan
zodat een omzetting die hem inbrandt hem nog kan koppelen. De cache gaat van 64 naar 512 MiB, want met 64 MiB per spoor verdrong één
PGS-spoor alles. Die grens stond als zin in het contract en is daar meegewijzigd; hij is geen wiregedrag.

**Refreshketen.** Een opvolger die door een herhaling vervangen werd is nooit aangeboden. Bood een client hem later
toch aan, omdat zijn antwoord als laatste binnenkwam, dan telde dat als hergebruik en ging de sessie eruit. Hij krijgt
nu een eigen markering (`superseded_at`, migratie 0028): zijn eerste aanbieding levert een nieuw paar zolang de keten
niet verder is, ook na het respijt. Een tweede aanbieding buiten zijn eigen respijt is gewoon hergebruik. Geen nieuwe
code en geen veld, dus de regels van hoofdstuk 3 worden niet geraakt.

Deze alinea zei eerst dat een vervangen token na een doorgeroteerde keten `auth.token_invalid` kreeg, zonder intrekking.
Dat is op 31 oktober teruggedraaid, op de review van `19720e15a`, omdat twee houders van één token er ongemerkt mee
doorkwamen. Elke herhaling gaf een nieuw token dezelfde uitzondering, dus twee houders konden om en om blijven roteren,
en een dief die doorrouleerde hield de sessie terwijl het slachtoffer alleen een weigering kreeg. De uitzondering geldt nu
één generatie: de kop die wijkt voor de eerste aanbieding van een vervangen token krijgt geen markering en geen
`replaced_by`, dus wie hem aanbiedt is een tweede houder, ook binnen het respijt. Hetzelfde geldt voor een vervangen
token na een doorgeroteerde keten. Beide geven `auth.refresh_token_reused` en trekken de sessie in. De race van twee
tabbladen en een verloren antwoord raken dit niet: één browserprofiel heeft één cookie of één `localStorage`-plek, dus
een vervangen token komt daar alleen terug als de keten nog op hem wacht.

De prijs is een smalle race zonder Web Locks of met een verlopen slot: drie verversingen die elkaar overlappen, waarbij
het antwoord dat een tweede herhaling verdrong als allerlaatste binnenkomt. Die browser logt dan opnieuw in. Dat is de
kant waarop dit hoort te falen, en een eigen kolom voor dat geval weegt er niet tegenop.

"Eén generatie" klopte daarna nog niet. De review van `02ac4148c` liet een dief op een echte Postgres 24 uur naast het
slachtoffer roteren: 3060 rotaties tegenover 95 verversingen, en de sessie leefde nog. `superseded_at` ging bij de eerste
aanbieding leeg, terwijl `replaced_by` bleef staan en het respijt opnieuw begon. De tweede aanbieding telde daardoor als
die van een gewoon token en markeerde de actuele kop, ook die van het slachtoffer. Wie één token zag kon zo elke kop in
een vervangen token veranderen en kwam nooit op de kop zonder markering uit, en daar zit de detectie.

`superseded_at` blijft nu staan. De eerste aanbieding is te herkennen aan `revoked_at = superseded_at`: alleen die verzet
`revoked_at`, dus het eigen respijt start één keer en herhalingen schuiven het niet op. Een herhaling binnen dat respijt
geeft nog een nieuw paar, want anders loggen twee tabbladen die een laat token samen aanbieden elkaar in beide volgordes
uit, maar wat ervoor wijkt krijgt geen markering en geen wijzer. Na dat respijt geeft een tweede aanbieding
`auth.refresh_token_reused`. Een grens per token sluit het gat niet: de oogst uit het respijt van het oorspronkelijke
token levert tientallen reserves op.

Wat dit bereikt, gemeten in `refresh_thief_test.go`: de dief uit de review valt in zijn eerste tik, wie ook begint. Een
zorgvuldigere dief die elke reserve één keer gebruikt komt verder, maar niet voorbij de tweede verversing van het
slachtoffer, want elke aanbieding laat de kop onherroepelijk vallen en een nieuwe markering vraagt een gewoon token dat
korter dan het respijt geleden roteerde. Roteert hij zelf gewoon, dan wees het token van het slachtoffer al naar de oude
kop en valt dat op hergebruik uit. Zolang het slachtoffer niet terugkomt ziet de server niets, en dat geldt voor elke
refreshketen.

De prijs is dezelfde klasse als hierboven, zonder Web Locks en alleen bij omgekeerde aankomst: twee tabbladen die samen
een laat token aanbieden en het antwoord van de eerste aanbieding overhouden, loggen opnieuw in. Dat antwoord is de kop
die wijkt, en die uitzondering is precies wat de dief gebruikte. De subtest `eerste antwoord blijft over` legt dat nu
vast. Verloren antwoorden binnen 2 minuten, zes aanvragen tegelijk, een ander toestel en de app raken dit niet: de app
biedt zelf geen vervangen token aan.

Die uitkomst gold alleen voor een aanvraag die de opslag bereikte. De limiter staat vóór de rotatie en telde per sessie,
ook voor een al gebruikt token, en wie de kop houdt kan die emmer onbeperkt leeg houden. In de review haalde het
slachtoffer in 90 seconden met 31 pogingen nul keer de opslag. Een ingetrokken token telt daarom op een eigen emmer per
token, en alleen de kop op die van de sessie. De dief kan die emmer niet leegmaken: buiten het respijt sluit de eerste
aanbieding die erdoor komt de sessie, en binnen het respijt duurt het hooguit 2 minuten. De prijs is een zwakkere grens
voor een houder die het erop aanlegt: om en om de kop roteren en het net gebruikte token herhalen levert per rotatie 30
extra aanbiedingen op. Gemeten via de handler: 1209 antwoorden `200` in 20 seconden, de eerste 930 uit de twee bursts en
daarna 15,5 per seconde in plaats van een halve. Dat vraagt een geldig token en is niet meer dan een ingelogde client
elders mag; een lus op één token blijft op 30 plus een halve per seconde. De kaart blijft op zijn 1024 emmers, gemeten
132 kB, en een verdrongen emmer begint weer vol.

Die grens was niet de hele rekening. Elke herhaling laat een vervangen token achter, en dat krijgt een eigen emmer: uit
één dood token komen zo 30 plus 29 keer 30 rijen, zonder de emmer van de sessie aan te raken. Gemeten tegen de echte
handler over HTTP: de lus van hierboven houdt 16 rijen per seconde vol, de eerdere 45 was het gemiddelde over de eerste
30 seconden met de burst erin, en de boom haalde 67 per seconde op één sessie en 145 op vier, waar de database de grens
was en niet de limiter. Bij die vier sessies liep een gewone `GET /libraries` van 9 naar 311 ms, met de pool vol
wachtend op sessieslots. Sessies zijn niet begrensd, dus een account kan dit vermenigvuldigen. Rotaties en herhalingen
vragen nu vlak voor het schrijven een emmer per account, elk een eigen: 120 achter elkaar, daarna twee per seconde. Die
emmers staan in een eigen kaart, want de sleutels in de andere kaart kiest de client. De beslissing valt in de
transactie, omdat alleen die weet of er een rij komt. Hergebruik van een token met een gebruikte opvolger schrijft er
geen en vraagt de grens niet. Een geweigerde herhaling houdt 429 zolang de emmer leeg is: daarna is een gewoon token na
het respijt hergebruik, en een vervangen, nooit aangeboden token heeft geen respijt en blijft wachten. Onder dezelfde
aanval bleef `GET /libraries` op 4,6 ms en kwamen er twee rijen per seconde bij, gemeten met één emmer van 120 en 2.

Eén emmer voor beide bleek fout: een gestolen token van een stilstaand toestel maakt hem leeg met herhalingen, en dan
krijgt elke andere sessie 429 op haar gewone rotatie, zonder einde als dat toestel uit blijft. Daarom hebben rotaties en
herhalingen elk een sleutel. Eén token haalt op de kop 0,5 per seconde en kan die emmer niet leegmaken. Wat blijft: een
verloren antwoord op hetzelfde account tijdens zo'n aanval krijgt 429 tot het respijt om is, en dan sluit zijn sessie;
vóór deze grens slaagde die herhaling. De som per account is daarmee hoogstens vier rijen per seconde, en die 4 is
gerekend, niet gemeten. Inloggen schrijft een tokenrij buiten deze grens om; dat kost een wachtwoord en Argon2 per rij.

Dat de grens eerst op 150 en 2,5 stond kwam door een test met een nepklok: de limiter volgde die klok niet, dus 125 rijen
over ruim twee uur testtijd vielen in 2,5 seconde. `SetClock` zet nu ook de klok van deze emmers.

`POST /auth/login` had hetzelfde gat zonder wachtwoord. Elke geweigerde aanvraag schreef een auditregel, met de naam
ongeknipt tot 8 KiB, 90 dagen bewaard, en elke verzonnen naam kreeg vijf keer Argon2 tegen de owner-hash, 64 MiB per stuk
zonder grens op gelijktijdigheid. De auditregel bleef bewust: het patroon over een nacht is wat een beheerder wil zien.
Een afgewezen `Origin` deed hetzelfde vóór de limiter, tot 1 MiB per regel. Naam en Origin worden nu op 64 tekens geknipt.
Verzonnen namen, volle emmers en afgewezen origins krijgen per proces 12 regels plus één per vijf seconden, de rest
alleen een logregel zonder naam. Een fout wachtwoord op een bestaande naam gaat buiten die emmer om: anders verbergt een
vloed op verzonnen namen de poging waar een beheerder naar zoekt, en die regel is al per naam begrensd. Er lopen hoogstens
twee controles tegelijk, een poging wacht maximaal 3 seconden op een plek en krijgt dan 429 met `Retry-After`, en per
clientadres komen 60 pogingen plus één per seconde bij die stap. Restrisico: een vloed op de login kan echte logins een
429 geven, en login is de uitweg voor wie zijn sessie kwijt is. `login:<naam>` is zonder wachtwoord leeg te houden met één aanvraag per 12 seconden; dat bestond al.

De emmer per adres geldt altijd op `clientAddress`: een doorgestuurd adres telt alleen achter een vertrouwde proxy. Staat
`PLEYA_SERVER_TRUSTED_PROXIES` leeg op een server achter een tunnel, dan delen alle tunnelclients één adresemmer en kan één
client de logins van anderen op 429 zetten. Dat is het bekende restrisico van een verkeerde opstelling, de bedoelde
opstelling staat in `docs/pleya-server-operator-remote.md`. De emmer overslaan als `X-Forwarded-For` aanwezig is, is geen
uitweg: die header schrijft de client zelf.

Op de foute-wachtwoordroute komt de auditregel na het antwoord. Een bestaande naam schrijft hem altijd en een verzonnen
naam niet als de emmer leeg is, en dat verschil in tijd zou verraden welke namen bestaan, wat de regel "kosten hetzelfde"
juist uitsluit. Het antwoord gaat daarom compleet en met `Content-Length` de deur uit vóór de INSERT. Wat overblijft: een volgende
aanvraag op dezelfde keep-alive-verbinding wacht wel op die INSERT, dus wie twee aanvragen achter elkaar stuurt kan het
verschil nog meten. Dat is één commit, niet gemeten, tegen de ruis van Argon2.

Migratie 0030 zet indexen op `session_id` en `replaced_by`. `replaced_by` is een foreign key op de eigen tabel, dus de
opruiming zocht per verwijderde rij de hele tabel door: 500 ms per rij bij een miljoen synthetische rijen, gemeten in
een lokale container onder amd64-emulatie. Met de indexen 0,2 ms. Dit is geen NAS-meting.

Twee gelijktijdige aanbiedingen van verschillende tokens met dezelfde kop liepen in een deadlock: elk hield zijn eigen rij
vast en wachtte op die van de ander, omdat een herhaling alles bijwerkt wat naar de kop wijst. In de review was dat 191 keer
`500` op 400 antwoorden, na een seconde wachten. Dezelfde test vond een tweede: een rotatie nam tokens en dan de sessie,
`RevokeSession` andersom, dus een afmelding tijdens een rotatie gaf ook een deadlock. De rotatie neemt nu eerst de rij van de
sessie, `FOR NO KEY UPDATE`, zoals `UPDATE sessions` zelf ook doet. Daarmee geldt overal één volgorde, en lopen rotaties van
één sessie achter elkaar. Opnieuw proberen na `40P01` was het alternatief; dat laat de seconde wachten staan en lost de
afmelding niet op.

`PurgeExpiredRefreshTokens` week daar nog van af: één DELETE over de hele tabel, zonder sessieslot. Met een
hulptransactie die de volgorde vastzet gaf dat een echte `40P01` op twee manieren: een herhaling binnen het respijt van
een verlopen token, en via de wijzer in `replaced_by` als de opvolger eerder verloopt dan zijn voorganger. Op het toeval
kwam hij in 400 runs niet. De opruiming werkt nu per sessie, met de sessie eerst, in een eigen transactie.

De kolomcomment in migratie 0028 zegt nog "Leeg na de eerste aanbieding". Die migratie is niet gewijzigd; de betekenis
staat op `RotateRefreshToken`.

**`cookie_upgrade`.** Een browser met een token in `localStorage` kon alleen via een nieuwe login op de cookie komen.
`POST /auth/refresh` kent daarom onder de nieuwe vlag `capabilities.cookie_upgrade` de waarde
`credential_mode: cookie_upgrade`. Getoetst in 17d.1: regel 1 voor de vlag, regel 5 omdat de waarde pas meegaat als de
vlag aanstaat, regel 6 omdat dit een aanvraag-enum is, regel 3 omdat `token` en `cookie` niets veranderen, en regel 2
en 4 raken niets. Een eigen waarde en geen versoepeling van "twee bronnen zijn geen bron", omdat de aanvraag zo zelf
zegt welk credential geldt, ook met een oude cookie ernaast. `CredentialMode` op login verandert niet; refresh krijgt
`RefreshCredentialMode`, want op login bestaat de waarde niet.

**Herordenen onder een revisie.** `PUT .../items` kreeg het optionele `base_revision`, met `revision` op `Collection`
en `Playlist` en de nieuwe code `library.list_conflict` (`409`, huidige revisie in `details.revision`). `memory.conflict`
past niet: die code hoort bij een ander domein. `updated_at` kan het niet, want die staat in hele seconden op de lijn.
De zes regels: regel 1 voor `revision`, regel 4 omdat `base_revision` optioneel is met het oude gedrag als default,
regel 5 omdat `capabilities.collections` en `capabilities.playlists` tegelijk met het veld ontstaan en geen uitgebrachte
server dus bestaat die het afwijst, regel 2 en 3 omdat `ListItemsRequest` voor `POST` ongewijzigd blijft en `PUT` een
eigen schema krijgt, en regel 6 is niet van toepassing. Dit valt binnen het S19-venster: de resource is nog niet
uitgebracht. `revision` loopt alleen op bij schrijven op de rijen, niet bij hernoemen, zodat een nieuwe titel geen
herordening weggooit. Een item dat de catalogus verlaat telt niet mee; dat vangen `PUT` (`404`) en het opnieuw lezen vlak
vóór het schrijven op. `openapi.yaml` en hoofdstuk 14c noemen die uitzondering sinds de review van `19720e15a`; alleen de
beschrijving wijzigde, dus de regels van hoofdstuk 3 worden niet geraakt.

## DEC-169: Activiteit van het huishouden krijgt een eigen protocolvenster, en `play_history` wordt leesbaar voor huisgenoten met een opt-out, en opt-in voor restricted

**Date:** 2026-10-30
**Status:** accepted (Michel, 30 oktober 2026, in het goedgekeurde plan voor het tvOS-detail). DEC-169 omdat DEC-168 al vergeven is op `feat/pleya-server-personal-apps`.
**Roadmap:** A-25.
**Context:** De tvOS-detailpagina toont wie een titel keek. Op Plex komt dat uit `/status/sessions/history/all`, en `ItemWatchersService` maakt er de rij "Bekeken door" van. Pleya Server bewaart sinds S20 dezelfde sessies in `play_history`, maar een lid kan ze niet lezen: `GET /history` geeft alleen de eigen regels en `GET /watch-history` is klasse `admin` (DEC-143). Michel besloot: zichtbaar voor iedereen in het huishouden, met een opt-out per gebruiker; restricted-gebruikers zien alleen zichzelf en staan bij anderen alleen als ze dat zelf aanzetten.
**Decision:**
1. **Het venster.** Dit besluit opent het bevroren contract voor precies dit: `GET /items/{item_id}/activity`, `GET` en `PUT /users/me/activity-sharing`, de schema's `ItemActivity`, `ItemActivityEntry`, `ActivitySharing` en `ActivitySharingRequest`, de vlag `capabilities.item_activity`, matrixregels 74 tot en met 76 en migratie `0024_share_activity.sql`. Het opent geen genummerd venster uit deel J en sluit met de merge.
2. **Wie wie ziet.** De aanvrager ziet altijd zijn eigen regel. Een `restricted` aanvrager ziet verder niemand. Een andere gebruiker staat erin wanneer hij deelt en de bibliotheek nu nog mag zien; die laatste voorwaarde is matrixregel 13 aan de kant van de bekeken gebruiker. Het item zelf volgt regel 3: buiten bereik is dezelfde `404` als niet-bestaand. Een serie en een seizoen tellen alles eronder op per gebruiker.
3. **De opt-out is een eigen route.** `share_activity` komt niet op `User`, want dat schema staat ook in `GET /users` en in elke beheerhandeling, en het veld zou daar de keuze van een ander lezen. De keuze werkt terug: ze wordt per aanvraag gelezen, dus er valt niets om te zetten in `play_history`.
4. **Restricted is opt-in, de rest opt-out.** `users.share_activity` is nullable en NULL betekent dat er niets gekozen is: dan beslist de rol, via `coalesce(share_activity, role <> 'restricted')`. Dat is het kleinste model dat ook bestaande accounts goed zet, want een vaste default kent de rol niet en elke rij start op NULL zonder backfill. Een rol die verandert neemt de terugval vanzelf mee. Alleen `true` uit een vorige rol zou een opt-in vervalsen, dus `UpdateUser` wist een `true` wanneer iemand restricted wordt. Een expliciete `false` blijft staan: die wissen zou na herstel naar `member` via `coalesce` weer `true` geven en de geschiedenis zonder actie zichtbaar maken. Dat geldt ook voor de beheerder en de owner: ook zij zien een restricted gebruiker pas na zijn opt-in, en `GET /watch-history` blijft voor hen de route om dat wel te weten.
5. **De bron is `play_history`.** Alleen als gezien markeren telt niet mee (DEC-159, punt 1), de rijen met sessie `backfill` uit migratie `0020` wel. Een titel die iemand alleen op gezien zette verschijnt hier dus niet. `completed_items` volgt `completed` uit diezelfde tabel, de vlag die de client meestuurt.
6. **Wat de keuze niet doet.** Ze raakt `GET /watch-history` niet. Die route is klasse `admin` en beantwoordt wat een beheerder al mocht weten; deze keuze gaat over wat huisgenoten elkaar laten zien. Een `restricted` gebruiker die deelt ziet zelf nog steeds alleen zichzelf.

**Toets aan de zes compatibiliteitsregels uit hoofdstuk 3.** Regel 1: de vlag is een nieuw optioneel antwoordveld. Regel 2 en 3: er verandert geen bestaand veld, `User` en `GET /users` blijven zoals ze zijn, en een `member` ziet daar nog steeds alleen zichzelf. Regel 4: geen bestaande aanvraag krijgt een verplicht veld; `share_activity` is verplicht op een route die nieuw is. Regel 5: `ActivitySharingRequest` is gesloten en een client stuurt hem pas onder de vlag. Regel 6: er komt geen enumwaarde bij. Foutcodes zijn de bestaande `library.personal_invalid`, `auth.user_not_found` en `library.not_found`.

**Consequences:** twee breuken met eerdere teksten, en beide zijn bedoeld. De kop van migratie `0020` belooft dat niemand anders de geschiedenis ziet; die migratie is toegepast en blijft ongewijzigd, `0024` noemt de breuk. De poort "meerdere gebruikers zien elkaars status niet" in de replacement matrix geldt nu voor de positie en niet voor het feit dat iemand iets keek. Hoofdstuk 14a blijft over de aanvrager zelf gaan; de uitzondering staat apart in 14b, en het is de enige route waarop een lid de naam van een andere gebruiker leest. Omdat gewone gebruikers zonder keuze delen, zijn hun bestaande rijen na de migratie meteen zichtbaar voor het huishouden. Een server zonder deze migratie geeft de vlag niet en de client valt terug op een lege lijst, dus de NAS loopt niets stuk zolang hij niet is bijgewerkt. De instelling in de app en de tvOS-regel horen bij A-25 en zijn hier niet gebouwd. Unified impact: alleen de Pleya Server-bron; Plex, Jellyfin en Emby veranderen niet. **Querymeting.** De eerste vorm joinde `play_history` op de recursieve scope en deed daardoor een Seq Scan over de hele tabel, omdat `play_history_item_idx` niet gekozen werd (410.000 rijen: serie 785 ms, seizoen 819 ms, aflevering 737 ms, gemeten in een amd64-container, dus absoluut trager dan op de NAS). Met de scope als `item_id = ANY (ARRAY(...))` gebruikt de planner die index: 10, 6 en 3 ms. Dezelfde antwoorden, geen nieuwe migratie.

## DEC-170: Alle films en Alle series op Apple TV vullen het beeld, met één paneel voor bron, filter, sortering en Spring naar

**Date:** 2026-10-30
**Status:** accepted (Michel, 30 oktober 2026, referentie `pleya-northstar-refs/2026-10-30-set2/`).
**Roadmap:** A-06c (roadmapafwijking geregistreerd in de A-06c-rij).
**Context:** Op 30 oktober vroeg Michel om Alle films en Alle series vol in beeld, zes bij twee, zonder balken. De catalogus toonde anderhalve rij, en een open filterbalk of rail verkleinde het raster. De referentiebeelden tonen het raster over de volle breedte en één paneel dat er bij een keuze overheen schuift (`02.png`: "Sorteren op", een kolom met rijen waarvan de gefocuste wit wordt en de actieve een richtingpijl draagt). Dat botst op vier plaatsen met eerdere besluiten.
**Decision:**
1. Alleen op de route `_openTvCompleteCatalog` (`fullBleed`) toont de catalogus zes kolommen bij twee hele rijen op het Apple TV-canvas van 1038 x 584 logisch, zonder paginakop en zonder vaste of zichtbare topbalk. Dit vervangt A06B-WIDTH1 (actieve rij hele hoogte met een aangesneden volgende rij) voor die route. De onderrand van de poster op rij twee onder focus zakt 5 px in de band van hoofdstuk 8.1; de bovenste ring valt daarin. Dat is de enige uitzondering op 8.1.
2. De controles zijn één paneel dat van links over een gedimde pagina schuift (de referentie spiegelt naar links, want de topnavigatie blijft bestaan): Bronnen, Filters, Sorteren, Spring naar en Wissen. Sorteer- en filterkiezers verhuizen van de gecentreerde modals naar hetzelfde paneel, als eigen pagina's. Filters blijven achter Apply gebundeld. Dit vervangt de rail van [DEC-093](#dec-093) en de centrale modals uit hoofdstuk 10.2b en 10.6 voor deze route; Kijklijst, Aanvragen, de offline-root, `tv_libraries_screen` en `tv_content_feed` houden de rail.
3. Remote: RIGHT sluit het paneel vanaf elke pagina en zet de ring terug op de kaart waar het begon. Menu gaat een pagina terug en sluit op het overzicht. Een keuze sluit het paneel en zet de ring op kaart 0, want de keuze heeft de wand veranderd. Dit vervangt CAT17 ("focus blijft op de rail") voor deze route. Omkeren blijft bereikbaar zonder extra gebaar: LEFT, de rij Sorteren, Select, en dezelfde rij nogmaals kiezen.
4. De sorteerpagina toont één rij per `UnifiedCatalogSortField`, met rechts een richtingpijl op de actieve rij wanneer dat veld een tegenrichting kent. Dezelfde rij opnieuw kiezen keert de richting om; een andere rij kiest zijn eigen standaardrichting. Een veld zonder tegenrichting houdt het vinkje en blijft bij herhaald kiezen gelijk. De rijen volgen de velden, niet een vast aantal. Bekeken en Voortgang lopen één kant op: oplopend op Voortgang begint bij elke titel die niemand begon, en geen backend heeft een gedocumenteerde manier om die achteraan te zetten. Leeftijd staat er alleen bij één bibliotheek, want een server sorteert die lexicaal (12, 16, 6, 9) en de merge vergelijkt numeriek; zie `_singleSourceSortFields`.
5. Spring naar is een rij in het paneel, alleen zichtbaar bij sorteren op titel (oplopend en aflopend), met `#` en A-Z. De letterindex is client-side over de geladen groepen, de ring springt via `focusItem`, en laden gaat door tot de letter bekend is, begrensd op de bestaande eager-grens van 3000.
6. De tweede regel onder de titel volgt de actieve sortering en is leeg bij een titel zonder die waarde, met gelijke hoogte: critici en publiek met bronicoon via `MediaRatingBadge` (tomaat plus percentage, `03.png`), jaar, datum, duur, positie, aantal keer afgespeeld, leeftijd, resolutie. De kaart toont het aantal ongekeken afleveringen uit bestaande modelvelden. Het overzicht van het paneel toont het gestippelde sorteerlabel niet zolang de sortering de standaard is en er geen filtertags zijn; filtertags en Wissen blijven.
7. Michel vervangt de voorwaarde uit hoofdstuk 10.5. Scores gaan vóór de merge naar één schaal van 0 tot 100 (`lib/media/catalog_score.dart`): Plex `rating`, `audienceRating` en `userRating` en Jellyfin `CommunityRating` vermenigvuldigd met tien, Jellyfin `CriticRating` ongewijzigd. Een unified score-sortering vergelijkt daarmee bewust verschillende bronnen: een Plex-criticusscore kan IMDb zijn waar Jellyfin Rotten Tomatoes geeft.
8. Volgorde, labels en groepering van Sorteren en Filteren staan op één plek, `lib/media/library_menu_definition.dart`, zonder afhankelijkheid van TV-widgets, zodat de iPhone dezelfde lijsten kan tekenen. Sorteren op: Titel, Jaar, Releasedatum, Critici, Publiek, Waardering, Leeftijd, Duur, Voortgang, Afgespeeld, Toegevoegd, Bekeken, Resolutie. Filteren op: Alles, HDR, Dolby Vision, HDR10+, Atmos, Ongekeken, Bezig, Niet gekoppeld, Dubbel en onderaan het bestaande Bekeken, dan een scheidingslijn, dan Genre, Jaar, Decennium, Leeftijd, Audiotaal, Servers, Bibliotheken. De actieve sorteerrij draagt de richtingpijl in accentkleur. Een snelle keuze werkt als een sortering: toepassen, paneel dicht, ring op kaart 0. Categorieën blijven achter Apply. Dit verfijnt punt 2.
9. Een optie verschijnt alleen als elke deelnemende bron hem echt kan uitvoeren, nooit client-side over geladen pagina's. `UnifiedFilterCapabilities` is de intersectie per backend en per soort. Voor Plex is die tabel een bovengrens: `LibraryMenuSupport` leest per bibliotheek `/library/sections/{id}/sorts` en `/filters`, en een sortering buiten de eerste vier en elke mediafilter verschijnt pas als elke Plex-bibliotheek de sleutel noemt. Jellyfin heeft volgens `ItemSortBy` en `GET /Items` (API-documentatie) geen sortering op eigen waardering, positie of resolutie en geen filter op HDR, Dolby Vision, HDR10+, Atmos, niet gekoppeld of dubbel. Voor Dolby Vision, HDR10+ en Atmos is ook bij Plex geen sleutel gedocumenteerd, dus die drie verschijnen nu op geen enkele backend. Pleya Server krijgt geen protocolwijziging. Decennium loopt als de tien jaren via `years`, dus op elke backend met jaarfilter.
10. Een opgeslagen sortering die na een bronwissel wegvalt, leest als Titel A-Z en wordt niet teruggeschreven: bij terugkeer van de bron komt hij terug. Een Home-rij die als Nieuwste release is opgeslagen valt op een bron zonder releasedatum terug op Jaar, omdat Pleya Server die altijd op jaar uitvoerde.
11. De merge zet titels zonder waarde achteraan als een server ze vooraan stuurt, binnen een budget van 500 titels per bibliotheek: dat is `maxRawItemsPerLoadMore`, tien pagina's vóór de eerste kaart. Past de reeks lege titels niet in dat budget, dan lopen ze in de volgorde van de server door. Vasthouden gebeurt alleen waar een lege sleutel bewijst dat de server ook geen waarde heeft (`unifiedCatalogKeyProvesNoValue`); een bibliotheek zonder één waarde houdt haar serievolgorde. Bij meer dan één bron valt een veld weg dat een bron niet kan lezen en leest de pagina titel: Recent bekeken op Jellyfin-series, Afgespeeld op Jellyfin-series, Recent bekeken en Duur op Pleya Server-series. Wat na een waarde komt, loopt door in streamvolgorde. Gelijke waarden lezen op titel, oplopend (`04.png`), behalve binnen een aflopende Jellyfin-bron: die krijgt één `SortOrder`, dus daar lopen gelijken Z-A. De merge popt niet meer langs een bibliotheek die kan leveren maar leeg staat; een buur die op een paginagrens leegliep liet de ander eerder vooruitlopen.
**Consequences:** De kaart is 145 x 217,5 logisch (268 x 402 pt), kleiner dan de 152 logisch die Michels 235 van 1600 vraagt: de hoogte van twee rijen op 584 is de grens. Bestaande opties als Willekeurig, Studio, Begindatum en Uitzendtijd hebben in een unified catalogus geen volgorde die twee bronnen delen. Ze blijven onderaan bij de bladerlijst per bibliotheek: `LibraryFilterSortLoader` geeft elk niet-TV-platform daar de vaste volgorde en woorden via `libraryMenuOrderedSorts` en `libraryMenuOrderedFilters`, en wat alleen Jellyfin of Pleya Server heeft (Tag, Resolutie) blijft staan. De telefoon en de Home-wizard houden de benoemde sorteringen, plus Jaar, gefilterd op wat de bronnen kunnen. Een opgeslagen releasesortering loopt op Pleya Server op het jaar. Bekende beperkingen: Leeftijd op één Plex-bibliotheek blijft staan en volgt de lexicale sortering van de server (12, 16, 6, 9). Een Jellyfin-film met `PlayCount` boven 0 en `Played=false` krijgt geen sleutel op Afgespeeld, omdat de mapper dan 0 leest; niet gemeten is of die toestand voorkomt. Pleya Server sorteert films op `last_played_at` en de client vergelijkt op `updated_at`, dus een film op ongekeken zetten laat die stream in een merge op Recent bekeken buiten de vergelijkerorde lopen. Open punt: Alle films op de telefoon heeft geen snelle filters; dat volgt in de iPhone-menuronde. Emby is niet live getest met `SortBy=...,SortName` en één `SortOrder`. Of Jellyfins eigen `PlayCount` op een serie 0 blijft is niet gemeten: de demo-server had op 31 oktober niets bekeken. Wat het beeld toont en dit besluit niet bouwt, staat per punt in `docs/design-audits/tvos-catalog-2026-10/PARITEITSCHECK.md`. Simulatorbewijs is geen hardware-acceptatie; de Apple TV-ronde staat in het rapport van die map. Unified impact: Plex, Jellyfin, Emby, Pleya Server en lokale mappen delen de ene tabel en de merge; `_browseFields` vraagt voortaan `DateCreated` op, want zonder dat veld kon een Jellyfin-titel niet tegen Plex op datum toegevoegd worden gezet. Geen protocolwijziging, geen rechtenpad.

## DEC-171: Het tvOS-detail volgt de referenties van 30 oktober 2026 en vervangt mockups 09, 10 en set 37 voor detail

**Date:** 2026-10-31
**Status:** accepted (Michel, 30 oktober 2026, in het goedgekeurde plan voor het tvOS-detail). DEC-170 is bezet door de catalogus op `feat/tvos-catalog-fullbleed`; DEC-171 staat op geen enkele remote branch.
**Roadmap:** A-25 (roadmapafwijking geregistreerd in de A-25-rij).
**Context:** Op 30 oktober legde Michel elf schermbeelden van een andere app op de Apple TV vast, `pleya-northstar-refs/2026-10-30/` 01 en 03 tot en met 12, en vroeg om filmdetail, serie-overzicht, seizoenenscherm en paneel Meer acties exact daarnaar. De TV-pagina scrolde niet, kende geen seizoenstabs en had geen paneel. Daarmee botst de opdracht met mockups 09 en 10 en met de correctieset 37 uit DEC-109.
**Decision:**
1. Voor film, serie, seizoen en Meer acties op tvOS zijn de referenties van 30 oktober bindend voor compositie en maten. Ze vervangen `09-film-detail.png`, `10-serie-detail.png` en set 37 voor detail op tvOS. De beelden blijven bestaan als historie, iPhone en desktop houden hun eigen sets. `docs/DESIGN-INDEX.md` volgt.
2. Geen zijbalk. De referenties tonen er een, Michel houdt de inklapbare topnavigatie. Alleen de linkermarge volgt het beeld.
3. Soundtrack valt weg, besluit Michel: geen Tracks-sectie, geen pagina van beeld 11, en de onderkant van beeld 10 is daarmee een onderbouwde afwijking.
4. Discussies komen van Trakt, gelezen met de publieke app-sleutel, dus zonder account en ook zonder Trakt-koppeling. Een titel gaat via zijn IMDb-id of via `/search/tmdb/:id`, nooit op naam. Geen id, geen sleutel of een fout betekent geen sectie. Reacties met de spoilervlag of een inline spoilertag vallen weg. Kinderprofielen zien niets, en het schild faalt dicht.
5. **Privacyregel.** Titel-id en IP-adres gaan naar Trakt, dus dat gebeurt pas als de kijker onder de hero komt en niet omdat een pagina opende. Instellingen, Geavanceerd, Privacy heeft een uitschakelaar, standaard aan, en de privacypagina noemt het.
6. Reacties op seizoenen staan op de tab Serie, in dezelfde rij als die op de serie, met het seizoen als context op de kaart. De seizoentab blijft de compositie van 01 houden: logo, rij, acties, activiteit, en verder niets.
7. De activiteitsregel leest per backend een eigen bron en de UI kent geen backend. Plex houdt `ItemWatchersService`. Pleya Server leest DEC-169 onder `capabilities.item_activity`, per item, dus een seizoenstab toont zijn eigen namen. De vlag `ownActivityLine` zet de eigen regel uit de kijkstatus aan op Jellyfin, Emby en elke Pleya Server, ook een oudere zonder de route. De zin is "Activity by" en niet "Watched by": een server telt een gestarte titel mee. Avatars zijn initialen, want het protocol kent geen avatar.
8. De rijen van Meer acties zijn de ingangen van het mediamenu, plus wat alleen de pagina kent: audio, ondertitels en bron. Een ingang die de volgorde niet noemt komt achteraan, dus er valt niets weg. Toevoegen aan afspeellijst of collectie volgt `capabilities.serverSidePlaylists` en niet meer de backend, waardoor Jellyfin en Emby de rij krijgen.

**Consequences:** Pleya Server krijgt in Meer acties geen Add to List en geen Add to Playlist / Collection. Afspeellijsten en collecties staan niet in het protocol (G1). Favorieten staan er wel in, maar de kijklijst eist een identiteit die over servers heen geldt (`watchlistKeyForItem`) en een Pleya Server-item draagt geen guid of externe id op de wire; dat oplossen is een protocolwijziging of een besluit over de kijklijst, en hoort niet in A-25. De NAS draait het nieuwe endpoint nog niet: tot de deploy ziet een Pleya Server-gebruiker alleen de eigen regel. Plex-reviews verschijnen alleen op films. Afwijkingen per beeld staan in `docs/design-audits/tvos-detail-2026-10/PARITEITSCHECK.md`.

## DEC-192: Pleya Server voegt mee in de unified bibliotheek, op bewezen providernummers

**Date:** 2026-10-29
**Status:** accepted (opdracht Michel, 29 en 30 oktober 2026; protocolvenster bekrachtigd op 30 oktober 2026, zie "Keuze" onderaan). Voorheen DEC-XXX (Pleya Server in unified).
**Roadmap:** A-07 (bronkeuze bij meerdere servers), met het serverdeel onder C-05 / S22. Geen volgordewijziging.
**Context:** DEC-063 hield Pleya Server uit elke cross-server samenvoeging (`_neverMergedBackends`), omdat de externe-id-ondersteuning (PS-7) nog niet bestond. Gevolg bij Plex en Pleya Server naast elkaar: dezelfde serie staat twee keer in Series, Films, Zoeken, Home en Verder kijken. De server legt sinds S22 al een bewezen TMDB-match vast (`metadata_candidates`, state `matched`), maar gaf hem niet door: `PleyaItem` had geen veld ervoor en `PleyaServerClient.fetchExternalIds` antwoordde leeg.
**Decision:**
1. **Pleya Server merget zoals Plex, Jellyfin en Emby**, op een identiek providergekwalificeerd token (`movie:tmdb:438631`, `show:tmdb:95396`). Dit vervangt de Pleya-Server-zin in de cross-server-paragraaf van [DEC-063](#dec-063); de zes architectuurbesluiten, de local-uitzondering en alles anders in DEC-063 blijven staan. Lokale mappen en Pleya Share (`MediaBackend.local`) blijven afzonderlijke bronnen en worden niet aangeraakt.
2. **Eén nieuw optioneel antwoordveld, `Item.external_ids`** (`{ "tmdb": 438631 }`), een toegestane uitbreiding volgens regel 1 van hoofdstuk 3 van het protocol. Het veld staat op films en series met een geslaagde match en is anders `null`. Ambigu, niet gevonden, mislukt en afgewezen leveren niets. Een seizoen of aflevering draagt geen eigen nummer: hun identiteit blijft de serie plus seizoen- en afleveringsnummer. Om het veld te lezen is geen capabilityvlag nodig: een server die het veld kent stuurt de sleutel altijd (ook als `null`), een oudere server stuurt hem niet, en de client leest dat verschil als "kan het niet bewijzen" tegenover "heeft geen bewijs". Een waarde die niet aan het contract voldoet telt als niet gestuurd. De capability `external_id_lookup` uit besluit 4 hoort bij de queryparameter; een server die hem meldt, stuurt het veld ook. `imdb` en `tvdb` komen als nieuwe optionele sleutels zodra de server ze bewaart; daar is nu geen bron voor en ze bestaan dus nog niet.
3. **Zonder bewijs geen samenvoeging.** Een paar waar een Pleya-Serverbron in zit, krijgt nooit de titel-plus-jaar-terugval van hoofdstuk 11.6. Dezelfde naam, hetzelfde jaar en geen identiek nummer blijven twee kaarten, elk herkenbaar aan zijn server. Tegenstrijdige nummers, remakes, een film en een serie met hetzelfde TMDB-getal, en een ketting die twee verschillende nummers zou verbinden blijven gescheiden (bestaande regels, nu ook voor Pleya Server getest). Plex met Jellyfin of Emby houdt de terugval zoals die was.
4. **Identiteitsvragen lopen op nummer, niet op titel.** Pleya Server beantwoordt `findByIdentity` en `findAllByIdentity` met de nieuwe optionele queryparameter `external_id=tmdb:<n>` op `GET /libraries/{id}/items` (alleen onder de nieuwe capability `external_id_lookup`), per bibliotheek van de juiste soort. Titel en jaar spelen geen rol, de bibliotheekrechten gelden zoals altijd, en elke treffer krijgt zijn bibliotheek mee zodat verborgen bibliotheken werken. Een titelzoekopdracht zonder resultaat bewijst niets over een nummer en wordt daarvoor niet meer gebruikt. Drie uitkomsten blijven gescheiden: een lijst (ook leeg) van een server die het veld kent is een echt antwoord; `IdentityLookupUnavailable` (offline, timeout, 429, 5xx, kapotte body) en `IdentityLookupUnsupported` (geen capability, identiteit zonder TMDB-nummer of soort) zijn "niet te controleren" en tellen nooit als volledig gecontroleerde afwezigheid. In de dekking staat zo'n server als `cannotBeAsked` (niet gecontroleerd); hij valt niet uit de noemer en telt niet als afwezig.
5. **Afspelen en rechten blijven brongebonden.** De bronkeuze, het afspelen, de kijkvoortgang, de beschikbaarheid en de versies blijven op de concrete bron (DEC-063 besluit 1, 4 en 6). Een offline bron maakt een andere bruikbare bron niet onbereikbaar. Deduplicatie voegt geen rechten of kijkstatus samen.
6. **Identiteit beslist, de titel verzamelt hoogstens kandidaten.** De nummers die het lijstantwoord al draagt (Plex `includeGuids=1`, ook op bibliotheekpagina's en zoeken; Jellyfin en Emby `ProviderIds` in de browsevelden; Pleya Server `external_ids`) worden direct als bewijs gebruikt, zonder verzoek per titel en zonder titel of jaar. Alleen items zonder meegestuurde nummers worden via een titel-zonder-jaar-emmer als kandidaat verzameld en dan opgezocht. Afleveringen gebruiken nooit hun eigen nummers als identiteit (`carried_external_ids.dart`).
**Protocolvenster en achterwaartse compatibiliteit.** Dit is een scoped venster in de zin van [DEC-165](#dec-165-bp-08b-geheugensync-krijgt-een-scoped-protocolvenster), geopend door de opdracht van Michel van 29 oktober 2026 om Pleya Server volwaardig in unified op te nemen; het omvat uitsluitend (a) het optionele antwoordveld `Item.external_ids`, (b) de optionele queryparameter `external_id` op de bibliotheeklijst en (c) de capability `external_id_lookup`. Getoetst aan de zes regels van hoofdstuk 3: (a) is regel 1; (b) is een optionele aanvraagparameter met een default die het oude gedrag geeft (regel 4) en gaat er pas in nadat de capability het zegt (regel 5), want een oudere server negeert hem stil; geen bestaand veld of enum verandert. Oude server met nieuwe app: geen veld, geen capability, dus de app vraagt niet en meldt "niet te controleren". Nieuwe server met oude app: de app negeert veld en vlag. **Bekrachtigd door Michel op 30 oktober 2026.** `pleya_server/CLAUDE.md` is daarvoor niet aangepast; welk venster open staat, staat in `docs/PLEYA-SERVER-MASTERLIST.md`. **Consequences:** Series, Films, Zoeken, Home, Verder kijken en kijklijst lopen door dezelfde `groupUnifiedMediaSources`; er is geen tweede samenvoeglogica. De id-lookup van de groepering gebruikt `resolutionKey` (titel zonder jaar), dus een ander jaar houdt een bewezen identieke titel niet meer tegen. Beperkingen die bewust blijven: een Pleya Server zonder match (ambigu, niet gevonden) of een oudere serverversie blijft eigen kaarten tonen tot de server matcht of is bijgewerkt; een titel zonder meegestuurde nummers wordt alleen bij gelijke genormaliseerde titel opgezocht; episode-identiteit vraagt het nummer van de serie, dus een aflevering zonder bewezen serie blijft apart. `scripts/check_protocol.sh` en de contracttest dekken het (fixture `item_show_with_external_ids.json`). Bewijs van de volledige keten op iPhone en Apple TV is runtimewerk dat in deze sessie niet kon draaien; zie het register. **Unified impact:** gedeelde eigenaar is `grouping_service.dart` met `identity_resolver.dart`; gekoppeld zijn Plex, Jellyfin, Emby en Pleya Server (Pleya Share bewust niet); bron- en rechtenscope blijft per concrete bron; bewijs staat in `test/services/unified_catalog/unified_pleya_server_test.dart` (zes paren, alle vier, meerdere servers van één type, paging, verversen, herstart, ontkoppelen, negatieve gevallen) en `test/pleya_server/pleya_server_external_ids_test.dart`.

**Keuze (Michel, 30 oktober 2026): optie 1, volledig venster.** Het scoped venster staat open voor het veld `Item.external_ids`, de parameter `external_id` en de capability `external_id_lookup`, en voor niets anders. De twee alternatieven (alleen het antwoordveld, of geen venster) vervallen daarmee. De kandidaat gaat na de toestelproef naar de normale merge.

## DEC-205: Eén titel over servers heen

**Status:** accepted (Michel Knoop, 30 en 31 oktober 2026)
**Roadmap:** A-07

**Context:** Op de Apple TV begon 21 Jump Street op Plex vanaf nul terwijl dezelfde film op Pleya Server op 50 minuten stond, en wisselden afbeeldingen en gegevens mee met de gekozen bron. Hoofdstuk 13.2 en 15 van `docs/tvos-unified-experience.md` en besluit 5 van de Pleya Server-unified-beslissing hielden voortgang en pagina op de concrete bron. Series bleven daarna achter: de pagina wisselde mee, en voortgang op de ene server bestond op de andere niet.

**Besluit:**
1. Een film of serie houdt één pagina: de hoofdbron (`group.representativeSource`, rangorde 4.7) levert beschrijving, afbeeldingen en de afleveringslijst. De keuze van een bron verandert alleen wat Afspelen start.
2. Afspelen koppelt een aflevering op seizoen- en afleveringsnummer aan de gekozen server, de voortgang loopt door. Een bron zonder eigen positie start op de positie van de bron die de voortgang draagt, zolang de runtimes vergelijkbaar zijn.
3. Ontbreekt een aflevering op de gekozen server, dan speelt Pleya zonder melding af vanaf een server die hem wel heeft. Geldt ook voor de volgende aflevering in de speler; daarna keert de speler terug naar de gekozen server.
4. Kijkvoortgang en gekeken-status gaan naar alle servers met die titel. Bij niet-vergelijkbare runtimes (`runtimesAreComparable`, G7) blijft het op de spelende bron. Dit herroept hoofdstuk 4.6 alleen hiervoor. De schrijfactie loopt via de bestaande kijkstatuswachtrij, zodat een fout op een tweede server de speler en de spelende bron niet raakt. Een sessie of markering zoekt de bronnen die de kaart niet toonde achteraf op, per server op bewezen guid of providernummer; afspelen wacht daar niet op, en een kinderprofiel zoekt niet. Eén markering telt één kijkbeurt: de andere kopieën krijgen alleen de servermarkering, nooit Trakt, trackers of interacties. Elke schrijfactie naar een kopie vraagt een gedeelde guid of een gedeeld providernummer, ook bij bronnen die de kaart al toonde: titel en jaar zijn genoeg voor één kaart en niet voor een schrijfactie. Een spiegeling verlaagt de positie van een kopie nooit, behalve als gekeken. Specials krijgen geen kopie. Een serie- of seizoenmarkering raakt alleen seizoenen die op beide servers staan. Spiegelen en zoeken gebeuren alleen op servers die de kijker zelf beheert (`canAdministerServer`): een server die bewezen van iemand anders is, krijgt geen zoekactie, schrijfactie of sessie, afspelen vanaf die server blijft kunnen. Een kopie krijgt nooit de start en stop van een kijksessie: op Jellyfin en Emby gaat de positie via `UserData`, op Plex via `/:/progress`, waarvan het effect op `viewCount`, `lastViewedAt` en een positie vlak bij het einde onbewezen is. Pleya Server kent geen schrijfactie zonder sessie; daar meldt een spiegeling zich met `reclaim`, zodat hij een lopende sessie haar schrijfrecht niet afneemt, en een gekeken kopie krijgt geen positie. Een eigen oorzaak in het protocol is een open besluit: tot dan telt zo'n spiegeling als afspelen in de geschiedenis, en zet een positie vanaf 90 procent de kopie op gekeken. Een lezing van de kopie beëindigt een rij alleen bij een bewezen 404; een geweigerde schrijfactie doet dat ook.
5. Technische gegevens en spoorkeuze op de detailpagina komen van de gekozen server. Beschrijving en afbeeldingen blijven van de hoofdbron. De extra ophaalactie gebeurt bij het kiezen van de bron.
6. Dit geldt voor Apple TV, iPhone, iPad en desktop, en voor Plex, Jellyfin, Emby en Pleya Server. Lokale mappen en Pleya Share worden niet samengevoegd (Pleya Server-unified-beslissing, besluit 1) en hebben dus geen tweede bron.

**Gevolg:** Wijzigen op de detailpagina vervangt de route niet meer zolang de hoofdbron de pagina houdt. Menu-acties op die pagina (verwijderen, metadata) werken op de gekozen bron, want de bron die de pagina toont is niet per se de bron die de kijker koos. Rechten worden per beslissing getoetst: een verborgen server, een verborgen bibliotheek of een auth-fout wordt niet aangesproken, en een kinderprofiel komt voor een ontbrekende aflevering niet bij een derde server. Downloaden op de detailpagina blijft op de hoofdbron; een externe speler schrijft niet door naar andere bronnen. Regels staan in hoofdstuk 4.6, 13.2 en 15. **Unified impact:** gedeelde eigenaar is `UnifiedTitlePlayback` met `SourceEpisodeIndex`, `UnifiedProgressMirror`, `UnifiedTitleDiscovery` en de wachtrijrijen `mirroredProgress`, `mirroredWatched` en `mirroredUnwatched`; gekoppeld zijn alle `MediaServerClient`-backends via `fetchPlayableDescendants`, zonder protocolwijziging.

## DEC-193: iPad Home krijgt liggend de tvOS-billboard en staand de iPhone-kaart

**Date:** 2026-10-31
**Status:** accepted (Michel, 31 oktober 2026)
**Roadmap:** A-17.
**Context:** Michel meldde dat de hero op iPad weg was. Op de iPad-simulator bleef `discover.hero` weg zodra de pool van films uit de laatste 90 dagen leeg was (DEC-097), in beide standen; met drie recente films stond hij er wel. tvOS toont in dat geval een vervangende slide, de bestaande iPad-tak had die niet. Pleya Server, Share en lokale mappen leveren geen releasedatum en voeden die pool nooit. Build 428 en Michels eigen bibliotheek zijn niet gemeten: de oorzaak is bewezen op de fixture en aannemelijk voor zijn toestel.
**Decision:**
1. iPad liggend toont `TvHeroBillboardCarousel` met touchbediening, iPad staand toont `MobileHeroCard`. Beide lezen dezelfde lijst slides, zodat draaien de huidige slide bewaart.
2. De keuze van slides is die van tvOS en staat in `homeBillboardGroups`. Bij een lege pool volgt iPad de vervangende slide van tvOS, ook staand.
3. Dit vervangt voor de iPad-hero het deel van DEC-103 dat de iPad zijn bestaande presentatie houdt. De rijen onder de hero en de rest van die tak blijven zoals ze waren.
4. De iPhone behoudt zijn gedrag: bij een lege pool blijft zijn hero weg. iPad staand wijkt daar bewust van af.

**Consequences:** De pauzeknop en de stippen van de oude iPad-hero vervallen; liggend heeft geen stippen meer, staand die van de iPhone-kaart. Bij een lege pool zonder Verder kijken en zonder eigen rijen kan de vervangende slide een Nu op tv-zender zijn, en die route heeft geen test. De iOS-app op een Mac telt niet als iPad (`PlatformDetector.isIPad`).

<a id="dec-206-voorstel-een-kopie-op-pleya-server-is-geen-kijkactie"></a>

## DEC-206: Een kopie op Pleya Server is geen kijkactie

**Date:** 2026-10-31
**Status:** accepted (Michel, 25 december 2026). Op de vraag "Mag deze wijziging blijven?", de laatste van vijf vragen in de regiesessie, antwoordde hij "Vijf keer ja, ga door". Vooraf was hem gemeld dat een overgenomen kijkpositie op Pleya Server niet meer als "gekeken" telt en dat de datum in zijn kijkgeschiedenis daardoor niet meer verandert, en wat nee betekent: een film die hij op Plex uitkeek telt op Pleya Server weer als gekeken in zijn geschiedenis, en de plek in een half gekeken film wordt niet meer overgenomen. Dit is een bekrachtiging achteraf: code en contract stonden al op `main` sinds PR #579 (`b74c630da`, 2 november 2026), zonder vastgelegd besluit van Michel; DEC-172 en DEC-173 dekten het niet. Het besluit geldt voor de omvang onder punt 1 en het gedrag in punt 2 tot en met 7, met de gewijzigde betekenis van `WatchHistoryEntry.updated_at` erbij, en opent geen ander venster. Dat productie het draait is afgeleid uit de uitrolverslagen (het [gapplan](plans/2026-11-01-server-gap/GAPPLAN.md) noemt `watch_state_copy` aan op 1 november), niet op de server nagekeken. De tekst hieronder is die van het voorstel van 31 oktober. Voorheen DEC-XXX (kopie zonder kijkactie).
**Roadmap:** A-07 (bronkeuze bij meerdere servers), met het serverdeel onder C-05. Geen volgordewijziging.
**Context:** `UnifiedProgressMirror` zet de stand van de bron die speelde op de andere bronnen van dezelfde titel. Op Pleya Server kon dat alleen als kijkbeurt: `playback_started` met `reclaim` plus een passieve melding. Dat geeft een rij in `play_history` en dus een naam in de activiteitsregel van DEC-169, zet vanaf 0,9 `watched` en `play_count` en schuift `last_played_at`. Uit 90 procent op een kopie valt niet af te leiden dat iemand de kopie keek. Overgenomen positie, bekekenstatus van de bron en kijkgeschiedenis zijn drie dingen, en het protocol kan ze niet uit elkaar houden. Een nieuwe enumwaarde is geen uitweg: `ExplicitAction` en `PlaybackCause` zijn `x-unknown-safe: false`.
**Voorstel:**
1. **Omvang.** Dit voorstel vraagt om een protocolvenster voor precies dit: het optionele aanvraagveld `copy` op `WatchStateEvent` (`type: boolean`, `default: false`) en `capabilities.watch_state_copy`, met de fixtures `watch_state_event_copy.json` en `info_watch_state_copy.json`. Geen genummerd venster uit deel J, geen migratie en geen generiek eventmodel.
2. **Vorm.** `copy: true` mag alleen met `explicit_action: none` en niet met `backlog: true`. Elke andere combinatie is `400 session.invalid` via de bestaande foutweg.
3. **Beslissing op de server.** `Decide` krijgt na de backlogregel en de causaliteitsregel een eigen tak. Een geldige lease, van welke sessie dan ook, wijst af met `ReasonLeaseHeld`: een kopie neemt nooit een kijkende sessie over. Zonder `completed` op een gezien item wijst af met de nieuwe reden `ReasonCopyOnWatched`, om dezelfde reden als de comment boven `applyExplicit`. Anders beweegt alleen de positie en eventueel de duur. `completed` zet gezien en positie 0. De drempel van 0,9 geldt hier niet, alleen de vlag telt. Revision plus één en `updated_at` nu. Eigenaar, lease, `last_explicit_at` en `last_explicit_kind` blijven staan, en `owned_by_this_session` is onwaar op een geaccepteerde kopie. Een weigering onder de eigen lease antwoordt waar, dus dat veld zegt op een kopie niet of hij landde.
4. **Eerste rij.** Zonder rij heeft `FOR UPDATE` niets om op te wachten, en een kopie is een nieuwe automatische schrijver: tegelijk met een `playback_started` op een item zonder rij kon hij de eigenaar wissen. `Apply` laat een schrijver zonder rij daarom wachten op `pg_advisory_xact_lock` en opnieuw lezen. Er komt geen lege rij, en het pad met een bestaande rij verandert niet.
5. **Geschiedenis en moment.** `recordsPlay` geeft onwaar, dus geen rij in `play_history`, ook niet bij een afwijzing. `last_played_at` schuift niet mee: een nieuwe rij krijgt NULL, een bestaande houdt zijn waarde. `updated_at` en `revision` bewegen wel, anders ziet een ander toestel de kopie niet.
6. **Een afgeronde kopie telt geen kijkbeurt.** `applyCopy` laat de opgeslagen `play_count` staan. De app leest gezien op een gewone itemlezing uit `play_count` (`PleyaServerMappers.mediaItem` zet het in `viewCount`, `MediaItem.isWatched` kijkt daarnaar), dus een oudere client zou een afgeronde kopie anders als ongezien tonen. Daarom impliceert `watched` waar op de lijn `play_count` minstens 1; `mapUserState` doet dat, en dat gold op de lijn altijd al. Het omgekeerde geldt niet: na `mark_unwatched` blijft de telling staan. Pleya Web leest `watched`. Gezien met telling 0 komt alleen uit een kopie, dus een echte kijkbeurt die daarop afrondt en een `mark_watched` tellen als eerste, en een afgeronde backlog ook: dat is de enige uitzondering op regel 6, en die verzet alleen de telling, `updated_at` en `last_played_at`, niet positie, `watched`, `revision`, eigenaar of lease. `GET /watch-history` selecteert op `last_played_at` en de opgeslagen telling, en niet meer op `updated_at` en `watched`.
7. **Client.** Met de vlag stuurt `writeCopyState` één melding met `copy: true`, `completed` gelijk aan gekeken, geen `base_revision` en een eigen sessie-id voor kopieën. Landing leest de client aan het antwoord: `watched` bij een afgekeken stand, anders `position_ms`. Zonder de vlag gaat een afgekeken stand als `mark_watched`, maar niet binnen 180 seconden na de laatste schrijfactie, en wordt een positie niet geschreven. `movesCopyWithoutViewing` blijft onwaar: een positie op een gezien item wijst de server af.

**Toets aan de zes compatibiliteitsregels uit hoofdstuk 3.** Regel 1: `watch_state_copy` is een nieuw optioneel antwoordveld. Regel 2: er verdwijnt of hernoemt niets. Regel 3: zonder `copy` verandert de betekenis van geen enkel event, en dat houden `TestWithoutCopyReclaimAndATickKeepTheirBehaviour` en `TestWithoutCopyReclaimStaysAViewing` vast. De betekenis van een bestaand veld verandert wel: `WatchHistoryEntry.updated_at` is het laatste echte moment, en de selectie van `GET /watch-history` leest `last_played_at` en de opgeslagen telling, dus ook een `mark_unwatched` verzet zo'n regel niet meer. `TestAPartialCopyLeavesOldViewingOld` houdt dat vast. Regel 3 verbiedt zo'n wijziging zonder geopend venster, dus dit punt vraagt Michels besluit over dat venster. Regel 4: `copy` is optioneel en `default: false` reproduceert het oude gedrag. Regel 5: `WatchStateEvent` accepteert geen onbekende velden, dus de client stuurt `copy` alleen onder de vlag en alleen wanneer hij waar is. Regel 6: er komt geen enumwaarde bij, ook niet in `ExplicitAction` of `PlaybackCause`. De foutcode is de bestaande `session.invalid`.

**Gevolgen als Michel dit overneemt:** Een kopie staat in Verder kijken van die server en komt bovenaan, want die hub sorteert op `updated_at`; dat blijft ongewijzigd. Sorteren op `last_played_at` beweegt niet mee. De opgeslagen `play_count` telt echte kijkbeurten en markeringen, want `mark_watched` telt ook. De app leest `lastViewedAt` op Pleya Server uit `updated_at`, en `fetchRecentlyWatched` loopt op diezelfde kolom, dus een afgeronde kopie staat daar wel tussen; die twee lezen de stand van de rij en geen kijkbeurt. Een event met `copy: true` staat niet in `GET /watch-history` en telt dus niet bij de assistent, want `_pleyaPlays` leest die route, en het dateert daar geen oud kijken op: `diag/history.go` leest `last_played_at`, dat zo'n event niet verzet. Een handmatige markering die naar een kopie waaiert en de terugval zonder capability blijven een gewone `mark_watched`, en die tellen en staan er wel in. Een titel die ooit echt gezien was, op ongezien is gezet en door een kopie weer op gezien komt, behoudt zijn telling; een echte herhaling daarna telt niet op, net als elke herhaling op een gezien item, en staat wel in `play_history`. Geen migratie, dus terugrollen raakt het schema niet. Een oudere serverbinary na deze versie stuurt wel `play_count` 0 bij `watched` waar voor titels die alleen door een kopie gezien staan, en een oudere client toont die dan als ongezien. Een server zonder de vlag, zoals de NAS nu, krijgt geen positie op een kopie, en een afgekeken stand wacht daar tot 180 seconden na de laatste schrijfactie, omdat `mark_watched` de lease negeert (regel 5). Een sessie die zo lang niets meldde en nog leeft, loopt dat risico nog. Unified impact: alleen de schrijfweg naar Pleya Server; Plex, Jellyfin en Emby veranderen niet. Hoofdstuk 14.1b van de specificatie en hoofdstuk 13.2 van `docs/tvos-unified-experience.md` beschrijven het voorgestelde gedrag.

**Lokale testuitkomsten:** alleen lokaal op branch `feat/unified-copy-cause`, niet op de NAS, niet op een toestel en niet in CI. De volledige `internal/watch` en `internal/api` tegen een wegwerp-Postgres gaven vóór de reviewronde 350 geslaagd, 0 gefaald en 0 overgeslagen; na de wijziging in `store.go` zijn `internal/watch` en de betrokken API-tests opnieuw gedraaid. `scripts/check_protocol.sh` slaagt. Mutaties aan de Go-fix en de clientfix maken de bijbehorende tests rood. `TestCopyAndAStartOnANewItemKeepTheOwner` raakte de eigenaar kwijt in 69 van 1000 rondes zonder de wachtstap in `Apply`, en in 0 van 1000 met.

<a id="metadata-venster-2026-11-01"></a>

## DEC-172: additief metadata-venster voor het server-gapplan

**Definitieve verwijzing:** DEC-172; het bestaande [metadata-anker](#metadata-venster-2026-11-01) blijft werken. Nummer toegewezen na de normale merge van [PR579](https://github.com/michelknoop21/pleya/pull/579), main `b74c630da4f0d1e6d6dc2b0cedb65b7d4b48dfab`, conform AGENTS.md. Bestaande besluiten zijn niet hernummerd.

1 november 2026. Michel koos op de concrete venstervraag: “Open dit additieve metadata-venster (aanbevolen)”. [Exacte scope en acceptatie](plans/2026-11-01-server-gap/METADATA-VENSTERVOORSTEL.md), Roadmap C-05/S4/S22/S14.5. Additief toegepast-identiteitsbewijs met capability en aparte lookup/status, itemzoekflow titel/jaar/kandidaat/veilige vaste-host-beeldpreview, afzonderlijke veld-overrides/locks en artworkkeuze/pins. Legacy `external_ids`/filter behouden hun betekenis. Nieuwe clients gebruiken bij capability true uitsluitend applied-bewijs, inclusief caches/opgeslagen identiteit. Benodigde lokale opslagmigraties krijgen synthetisch upgrade-/backup-/restorebewijs en onafhankelijke review.

Dit besluit opent uitsluitend de genoemde metadataoppervlakken; alle overige protocolbevriezing en zes compatibiliteitsregels blijven gelden. Geen uploads, nieuwe providers, nieuwe credentials, betaalde aanroepen, MCP-exposure, productie-/NAS-migraties of live-uitrol. Ontwerp en bestaande bronvoorrang blijven gelden. Goedkeuring is geen implementatie-, hardware- of releasebewijs.

<a id="cachebeheer-venster-2026-11-02"></a>

## DEC-173: begrensd artworkcache-beheervenster voor S4.6

**Datum:** 2026-11-02. **Status:** expliciet geopend door Michel. **Roadmap:** C-05/S4.6; bestaande richting uit deelJ (`GET /artwork/cache`, `DELETE /artwork/cache`). Definitieve verwijzing DEC-173, toegewezen na de normale merge van PR579 conform AGENTS; het bestaande [cachebeheer-anker](#cachebeheer-venster-2026-11-02) blijft werken. Geen bestaande nummers overschreven.

Michel koos op de concrete vraag bij het vooraf onafhankelijk gereviewde voorstel: “Open dit beperkte cachebeheer-venster (aanbevolen)”. [Exacte additieve scope en acceptatie](plans/2026-11-01-server-gap/CACHE-BEHEER-VENSTERVOORSTEL.md): admin GETomvang/aantal en DELETE met exacte purgebevestiging, optionele artwork_cache_admin-capability en één bestaande duurzamejob met zichtbare uitkomst in de bestaande Opslag-/takenbediening. Ontvangst202 is geen voltooide opschoning. Geen generiek cache-/operationsframework.

Alleen reproduceerbare ladderbestanden; media, originelen/providerbestanden, gepinde bronbytes en intentie, persoonlijke gegevens, config, sleutels, backups en andere cachetypen blijven behouden. Actieve render/openrespons, pad-/symlinkgrens, gedeeltelijke fouten, annulering, rollen/intrekking/origin, compatibiliteitsregels en onafhankelijke security-/visueleacceptatie blijven verplicht. Quota/automatischbeleid en andere cachevereisten uit het volledige gapplan blijven afzonderlijk open; ze worden niet geschrapt.

Dit opent geen andere routes/vensters, provider-/upload-/MCP-/credential-/betaaldeaanroeprechten of NAS/publicatie. Het aparte publieke GitHub-bestemmingsbesluit was bij deze vensteropening nog pending. De latere afzonderlijke toestemming voor de publieke GitHub-repository, NAS en TestFlight verandert de scope van dit venster niet; PR579 is inmiddels normaal gemerged, maar NAS- en TestFlightacceptatie blijven afzonderlijke gates. Goedkeuring is geen implementatie-/runtime-/releasebewijs; getest checkpoint e8aba921f blijft bewaard en pin-cache503herstel heeft zijn eigen bewijsgrens.

## DEC-194: Besluit Michel 4 nov 2026: topmenu wisselt pagina bij focus

**Date:** 2026-11-04
**Status:** accepted (Michel, 4 november 2026). Gemerged met PR #593; het nummer DEC-194 is toegekend in de bundel-PR van build 444.
**Roadmap:** A-24 (vervolg op A-24c).

**Context:** Sinds DEC-167 punt 3 verplaatste de ring in het topmenu op Apple TV alleen de focus en wisselde de pagina pas na Select. Michel vond de app daardoor traag aanvoelen: wie Films wil zien, moet na de pijl nog een keer klikken, en tussen ring en pagina zit steeds een verschil dat de kijker zelf moet onthouden.

**Decision:**
1. De ring op een bestemmingspil (Zoeken, Home, Series, Films, Live TV, Mijn Pleya, Instellingen) zet die pagina meteen op het scherm. De focus blijft in de balk. DOWN gaat de pagina in die op het scherm staat; UP komt terug op haar pil. Select op de pil waar je staat gaat de pagina in en start geen netwerkrefresh (de bestaande guard in `MainScreen._selectTvDestination`).
2. De avatar, het herverbindingsitem en het woordmerk zijn geen bestemmingen en wisselen niets bij focus.
3. Menu in de balk volgt weer de regel van vóór A-24c: op Home gaat Menu naar tvOS (passthrough), op een andere pagina gaat Menu naar Home en de ring gaat mee. De A-24c-stap "Menu zet de ring eerst terug op de pil van de pagina" (review 557-M6) vervalt, want ring en pagina vallen samen.
4. Een sweep wordt samengevoegd. Eén druk wisselt meteen. Een volgende pijl binnen 150 ms van de vorige herstart alleen het venster; de pagina volgt de pil waarop de ring tot rust komt (`TvRingSettle`, `lib/navigation/tv/tv_ring_settle.dart`). DOWN of Select binnen dat venster zet eerst de pagina onder de ring. 150 ms ligt boven de herhaling van 80 ms van een vastgehouden pijl in de engine-fork en onder een bewuste tweede klik. Alleen een pijl van pil naar pil opent dat venster: de ring die op de pil van de pagina zelf aankomt (UP uit de pagina, Menu naar Home, de startfocus) wisselt niets en opent geen venster, zodat de eerste pijl daarna weer meteen wisselt. Binnen het venster gaat Menu niet naar tvOS, omdat ring en pagina dan nog kunnen verschillen. Met VoiceOver aan wisselt elke pil meteen, zodat "huidige sectie" klopt op het moment dat het wordt voorgelezen. Een vastgehouden sweep van Home naar Instellingen kost zo twee paginawissels in plaats van vier. Een sweep die Home alleen passeert, slaat de refresh van Verder kijken en de lokale-mapscan (`DiscoverScreen.refresh`) over; begint de sweep op Home (RECHTS vanaf Zoeken, LINKS vanaf Series), dan wisselt die eerste pil wel en draait de refresh één keer. Losse klikken met meer dan 150 ms ertussen wisselen elk, Home inbegrepen. De meting staat in de PR.
5. De regel geldt voor de hele TV-shell: Android TV volgt dezelfde regel als Apple TV (Michel, 4 november 2026).
6. Het accountmenu onder de avatar opent boven de pagina van de laatste pil die de ring passeerde, meestal Zoeken. Bord `A14`, dat het menu boven Mijn Pleya tekent, is op dat punt geen doelbeeld meer (Michel, 4 november 2026).
7. Een pagina die buiten de balk wisselt terwijl de ring in de balk staat (Menu naar Home, een uitgestelde startsectie, de companion-remote), neemt de ring mee naar haar pil. Op Android TV, waar de pil van de pagina pas een frame na de balkscope focus krijgt, wisselt de pil die de scope onthield in dat frame niets (review 593). De eigen, uitgestelde paginawissel van de ring neemt de ring niet mee terug: staat hij na een snelle sweep al op de avatar, dan blijft hij daar (review 593 I-1).

**Consequences:** Punt 3 van DEC-167 is hiermee vervallen; de rest van DEC-167 blijft staan. Bord `A13` (ring op Instellingen terwijl Mijn Pleya actief blijft) is geen doelbeeld meer, en voor `A14` geldt punt 6. `tvos.nav.focus-switches-destination` en `tvos.nav.walk` toetsen na elke echte HID-druk `active: true` op de pil met focus; de referentiegate van DEC-120 houdt de `active`-state als invariant. De Verify-scenario's die na een pijl nog Select en DOWN drukten, drukken nu één van de twee. Simulatorbewijs is geen hardware-acceptatie: of een vastgehouden pijl op de Siri Remote soepel over de balk loopt, staat als HARDWARE ONLY in [`docs/tvos-fysieke-correctieronde.md`](tvos-fysieke-correctieronde.md). Unified impact: alleen TV-navigatie (Apple TV en Android TV), geen backend, protocol of datamodel.

## DEC-195: Eén kaart per serie in Verder kijken, de laatst bekeken aflevering wint

**Date:** 2026-11-06
**Status:** accepted (Michel Knoop, 6 november 2026).
**Roadmap:** A-07

**Context:** Op de Apple TV (build 446) stond een serie twee keer naast elkaar in Verder kijken: Plex en Pleya Server stonden op verschillende afleveringen. Hoofdstuk 11.8 groepeert op exacte aflevering, dus twee afleveringen waren twee kaarten. Binnen één server hield elke backend al maar één aflevering per serie over (`mergeContinueWatchingAndNextUp`), over servers heen niet. De identiteit was niet het probleem: log `zvu4o` toont dat de voortgangsspiegeling Plex en Pleya Server voor deze serie al op providernummer koppelt.

**Besluit:**
1. Verder kijken toont per serie één kaart, over alle servers heen. Van de afleveringen van een bewezen dezelfde serie blijft alleen de laatst bekeken staan (`recencySortKey`).
2. Bewezen betekent een gedeeld seriesnummer (tmdb, tvdb of imdb) en geen tegenstrijdig nummer. Dezelfde titel alleen is nooit genoeg, ook niet bij hetzelfde jaar.
3. Twee verschillende afleveringen worden geen groep: de oudere kaart valt weg en geeft haar bron niet aan de nieuwere. Dezelfde aflevering op twee servers blijft één kaart met twee bronnen, zoals hoofdstuk 11.8 al zei.
4. Om het seriesnummer te kennen, deelt een aflevering de opzoekemmer met haar serie in plaats van met haar exacte aflevering. De tokens blijven per aflevering. Een aflevering zonder seizoen- of afleveringsnummer koopt nog steeds geen seriesnummer.

**Consequences:** Een serie waarvan één server geen bewezen nummer heeft, blijft twee kaarten tonen tot die server matcht. Rij-ordening en labels (DEC-177) zijn ongewijzigd en lezen de overgebleven kaart. **Unified impact:** gedeelde eigenaar is `oneContinueWatchingCardPerSeries` in `identity_resolver.dart`, aangeroepen door `DataAggregationService` en `HomeProjectionService`; geldt voor Plex, Jellyfin, Emby en Pleya Server, lokale mappen en Pleya Share blijven ongemerged. Geen protocolwijziging. Bewijs in `test/services/unified_catalog/unified_pleya_server_test.dart` en `identity_resolver_test.dart`.

**Verduidelijking 10 november 2026 (Michel: “laatste voortgang wint”).** Een bekende
`lastViewedAt` bepaalt welke aflevering wordt getoond. `addedAt` is geen kijkactie en mag een
bekende kijktijd niet verdringen; `recencySortKey` blijft alleen een sorteertiebreak wanneer
kijktijden gelijk of onbekend zijn. Een hoger afleveringsnummer of percentage wint niet van een
recentere kijkactie. Dit verandert de bewijsregel voor serie-identiteit en de brongebonden
schrijfacties hierboven niet. De concrete nieuwe melding van een dubbele serie blijft open tot
serietitel/servergegevens of een diagnostisch log vaststellen welk bewijs ontbreekt.

**Aanvullende presentatiecorrectie 10 november 2026 (Michel: namen zonder mapjaartal).**
Een afsluitend jaartal tussen haakjes wordt alleen voor weergave en de gedeelde
Continue Watching-opzoekkandidaten verwijderd. Ruwe bronvelden, opgeslagen metadata,
beheerformulieren en het afzonderlijke jaarveld blijven behouden. Numerieke titels
zoals 1917 en niet-jaartal-kwalificaties blijven staan. MediaItem.displayTitle is de
gedeelde presentatie-eigenaar; hero en TV-context omzeilen die niet met grandparentTitle.

De sectie en het label van een samengevoegde Verder kijken-kaart volgen de concrete
houder van de gedeelde watchState, terwijl artwork zijn eigen representatieve bron
houdt. Daardoor wordt hervatten niet als volgende aflevering gepresenteerd. Voltooide
films/afleveringen zonder actieve herkijkvoortgang worden vóór kaartselectie verwijderd,
ook bij reconnect en opgeslagen Home-snapshots. Containers houden de bestaande
backend-gestuurde substitutie. Geen serverstatus wordt hierdoor gewijzigd; een bron die
zelf onterecht ongekeken rapporteert, vraagt nog bron-/syncdiagnose. De gemelde serie
blijft als praktijkmelding open totdat de echte bronstatus gecontroleerd is.

## DEC-207: Pleya Fly en Companion Remote op Pleya Server, met een ticket van de server als identiteit

**Date:** 2026-11-08
**Status:** accepted (besluit Michel, 8 november 2026). Raakt de vertrouwensgrens en het bevroren contract. Michel besloot op 8 november 2026 tot een echt serverticket in plaats van een afleidbaar geheim en bekrachtigde dezelfde dag zelf het begrensde protocolvenster voor uitsluitend `POST /companion/ticket`, de schema's `CompanionTicketRequest` en `CompanionTicket`, de foutcode `auth.device_key_invalid` en matrixregel 107. Eerst een onafhankelijke adversariële review van de exacte diff, daarna de bundelreview. Geen deploy in deze PR.
**Context:** Companion Remote leidde zijn auth-context alleen af uit een Plex Home of een Jellyfin-gebruiker, dus een huishouden met alleen Pleya Server had geen Pleya Fly en geen afstandsbediening. De eerste versie van deze PR leidde een geheim af uit server-id plus user-id en nam aan dat de user-id binnen het huishouden bleef. De adversariële review wees dat af: `GET /collections` geeft `owner.id` en `shared_with[].id` aan elke aanvrager, ook `restricted`, en elk access- en streamtoken is base64-JSON met `sub` = user-id (het streamtoken staat zelfs in een URL). Een kind met een restricted account kon zo het geheim van de owner afleiden, `userUUID` = owner-id claimen, als hostgebruiker tellen en de profielwissel met pincode overslaan. Verbindings-id's (`pleyaServer.<serverId>.<userId>`) stonden bovendien onversleuteld in app-logs, die op `ice.pleya.app/logs/<id>` openbaar zijn.
**Besluit:**
1. De server geeft een kortlevend companion-ticket uit over de aanvrager zelf: `POST /companion/ticket`, klasse `authenticated`, elke rol, geen API-token (`403 auth.scope_insufficient`). Het ticket is `plc1.<payload>.<handtekening>` met `kid`, `srv` (server-id), `sub` (user-id uit het accesstoken), `iat`, `exp` (tien minuten) en `cnf` (de publieke Ed25519-sleutel van het toestel uit de aanvraag), ondertekend met Ed25519. Er staat geen doel in de aanvraag, dus een lid kan alleen een ticket over zichzelf krijgen. Het antwoord draagt ook `key_id` en de publieke sleutel van de server.
2. De serversleutel komt uit de bestaande ondertekensleutel van de tokens: zaad = HMAC-SHA256(ondertekensleutel, `pleya-companion-ticket-v1`). Er komt geen tweede sleutelbestand en geen migratie. `POST /server/rotate-signing-key` roteert hem mee: de `kid` verandert en elk oud ticket verifieert niet meer. Een ingetrokken sessie krijgt geen nieuw ticket, dus intrekken werkt binnen de tien minuten van het laatste ticket.
3. De client maakt per account een Ed25519-sleutelpaar in het geheugen, vraagt daarmee een ticket en ondertekent bij elke handdruk het transcript (beide nonces, host-id, geclaimde gebruiker, toestel) met die sleutel. Ticket en handtekening gaan mee in het auth-bericht.
4. De host controleert bij elke Pleya Server-context, ook de `hostOnly`-contexten: de handtekening van de server met de sleutel uit zijn eigen ticket (een onbekende `kid` vraagt hoogstens eens per minuut een vers ticket), `srv` is deze server, `exp` niet voorbij en `iat` niet in de toekomst (60 seconden speling), `sub` is de geclaimde `userUUID`, en de toestelhandtekening over dit transcript klopt met `cnf`. Alleen dan telt de afzender, en hostgebruiker is hij alleen als die bewezen `sub` de gebruiker van het actieve profiel is. Een ontbrekend of kapot bewijs faalt dicht en telt mee voor de blokkade van het adres van de client. Kan de host zijn eigen ticket niet halen (de server onbereikbaar), dan weigert hij ook, maar dat telt niet tegen de client. Bij het opbouwen van de contexten haalt het toestel per eigen account één ticket; lukt dat niet (server zonder de route, account niet gebonden), dan krijgt dat account geen context en geen beacon, dus er verschijnt geen host waar elke fly op zou falen. De host neemt per verbinding één auth-bericht aan, weigert een client-nonce die geen 32 bytes is, en neemt na de controle geen verbinding meer over die intussen gesloten is.
5. Het HKDF-geheim over server-id en user-id blijft, maar alleen als contextkeuze en transportsleutel; het is geen geheim tegenover het huishouden en er hangt geen identiteit meer aan. De ledenlijst per context is de user-id van dat account. De host neemt de andere Pleya Server-accounts op dit toestel bij dezelfde server mee als `hostOnly`-context, zodat dat lid de host vindt en de host wisselt naar zijn profiel met pincode (A-23b); een client verbindt nooit met zo'n context.
6. De profielwissel zoekt bij Pleya Server het doelprofiel via de verbinding, want die is het account; de koppelrij bevat een naam en geen user-id (`connectionIsAccount`). Er gaat geen token tussen toestellen; A-23c blijft Plex.
7. Logs: `_redactSensitiveData` vervangt het user-id-deel van `pleyaServer.<serverId>.<userId>`, `ply1.`- en `plc1.`-tokens en de waarde van `stream_token=`.
**Afgewezen:** (a) het afleidbare geheim alleen (de eerste versie): user-ids zijn voor elk lid leesbaar, zie de context. (b) Een gedeeld Home-geheim van de server: elk lid kent het en kan dus nog steeds elke naam noemen. (c) Een eigen sleutelbestand met eigen rotatie: een tweede geheim op schijf voor wat de bestaande sleutel al kan. (d) Ticketverificatie bij de server tijdens de handdruk: dan hangt elke fly aan de bereikbaarheid van de server, terwijl de host de publieke sleutel al heeft.
**Consequences:** Een restricted of member account kan zich niet meer als een ander lid voordoen bij een host; dat bewijzen de tests hieronder met een negatieve controle. Wat blijft: (1) het transport is versleuteld met een sleutel die een lid kan afleiden, dus wie actief tussen twee toestellen op het netwerk zit, kan een sessie na de handdruk meelezen of er commando's in zetten. Dat gold al voor Plex en Jellyfin en wordt hier niet opgelost; een ECDH-stap in de handdruk is de route als dat nodig wordt. (2) De client controleert de host niet: een lid kan zich als ontvanger voordoen en een fly aannemen (aanvaard in A-23d); hij krijgt dan item-id, positie en titel, geen token. (3) Een ticket blijft tot tien minuten geldig na intrekken van de sessie, en een host leert een rotatie pas als hij een onbekende `kid` ziet. (4) Een lid zonder account op de host vindt de host niet. (5) Een oudere server zonder de route geeft `404`; dan is er geen Pleya Server-Fly. Niet op een toestel geverifieerd (A-22); de server is niet gedeployed. **Unified impact:** geen eigen pad; de overdracht gebruikt serverId plus item-id van de gedeelde bibliotheek en de identiteit hangt aan de verbinding. Bewijs: `pleya_server/internal/auth/companion_test.go` (vector gedeeld met de app), `pleya_server/internal/api/companion_test.go`, matrixregel 107, `test/services/companion_remote/pleya_server_remote_auth_test.dart`, `test/providers/companion_remote_provider_test.dart`, `test/utils/app_logger_test.dart`.

## DEC-208: Pleya Fly Meenemen, de Apple TV speelt door en een telefoon kijkt synchroon mee

**Date:** 2026-11-08
**Status:** accepted voor richting en gedrag (Michel, 8 november 2026); de beelden 45-h, 45-i en 45-t3 tot en met 45-t5 in `docs/assets/playback-handoff/` zijn door Michel goedgekeurd op 8 november 2026; de bouw loopt op `feat/a23e-fly-meenemen`. Voorheen DEC-XXX (Pleya Fly Meenemen).
**Roadmap:** A-23e.
**Context:** Met Pleya Fly verhuist het afspelen tussen Apple TV en iPhone (DEC-179, A-23d): het ene scherm stopt, het andere neemt over. Michel wil een tweede vorm. De Apple TV blijft spelen en een iPhone of iPad in dezelfde kamer speelt dezelfde titel mee, bijvoorbeeld om aan tafel verder te kijken terwijl de tv in de woonkamer doorloopt. Zijn eis: één tik, beeld op de telefoon binnen enkele seconden, geen code, geen koppelscherm en geen deelnamescherm. Samen kijken heeft de synchronisatie al: de relay op `ice.pleya.app` (`WatchTogetherPeerService`), `ClockSync`, `HostPlaybackCoordinator` op de host en `GuestPlaybackReconciler` op de gast. Wat ontbreekt is een manier om zonder code in die sessie te komen.

**Besluiten van Michel (8 november 2026):**
1. **Twee ingangen, telefoonkant eerst.** Op de telefoon staat een kaart "Speelt op <tv-naam>" met de knop Meenemen, op Home (45-h). Eén tik op de telefoon, nul handelingen op de tv. De telefoon verbindt met de Companion Remote-host die op tvOS altijd luistert (DEC-179 punt 4) en vraagt wat er speelt. De tv antwoordt met `serverId`, `itemId`, `positionMs` en de gegevens van een Samen kijken-sessie die hij daarvoor opent met een lange willekeurige id; de telefoon neemt deel en speelt. Als tweede ingang krijgt de Fly-kiezer op de Apple TV (subweergave van het spelerpaneel, A-23d) per toestel een rij Meenemen naast de bestaande rij, die Verplaatsen gaat heten (45-t3).
2. **Echte synchronisatie via Samen kijken**, geen losse kopie die op een startpositie begint en daarna uit de pas loopt.
3. **De telefoon start zonder geluid**, met een knop Geluid aan op de plek waar de duim al is (45-i). Het geluid van de kamer komt van de tv.

**Standaarden op aanbeveling (Michel kan elk punt terugdraaien):**
4. Modus `anyone` (`ControlMode.anyone`): pauzeren en spoelen op de telefoon gelden ook voor de tv, en andersom. De snelheidsknop staat niet in de meekijkende telefoonspeler, omdat die in deze modus de tv zou versnellen.
5. Een haperende telefoon pauzeert de tv nooit. `HostPlaybackCoordinator` wacht vandaag op gasten die vastlopen (`_stalledPeers`); een meekijkende telefoon krijgt een volgrol die niet in die wachtset komt. De telefoon haalt zelf weer in.
6. Telefoon op slot, app naar de achtergrond of speler dicht: de tv speelt door. Komt de telefoon terug terwijl de sessie loopt, dan synchroniseert hij opnieuw. Geen weergave op de achtergrond in v1.
7. De tv stopt: de telefoon stopt ook, op het bestaande `hostExitedPlayer`, met een melding dat de tv gestopt is.
8. Profiel en pincode zoals A-23b en A-23d. Vanaf de tv naar de telefoon wisselt de telefoon zo nodig naar het profiel van de tv, met de pincode op de telefoon (A-23d). Vanaf de telefoon blijft de telefoon in zijn eigen profiel, want de kijker zit daar al; kan dat profiel de server van het item niet bereiken, dan zegt de kaart dat eerlijk en is er geen knop.
9. **Vertrouwensgrens blijft de Home van A-23d.** De sessie-id van een fly-sessie is lang en niet te raden (minstens 128 bits uit een cryptografische bron) en gaat alleen over een geauthenticeerde Companion Remote-sessie. Een relay-adres in het antwoord van de tv wordt alleen binnen zo'n sessie aangenomen; elders gebruikt de telefoon de ingebouwde relay. Een lid van de Home op hetzelfde netwerk kan meekijken zonder dat de tv het vraagt; dat valt onder het risico dat A-23d al aanvaardde. A-23d noemt als moment om dat opnieuw te beoordelen dat een Pleya Server meerdere huishoudens deelt; voor Pleya Server besloot Michel op 8 november 2026 daarom dat de identiteit op een door de server ondertekend bewijs rust, niet op een af te leiden geheim; PR #634 wordt daarop omgebouwd en Meenemen voor Pleya Server wacht op die versie. De melding op de tv (45-t4) en het label in de inforegel (45-t5) laten zien wie meekijkt.
10. Telefoon naar tv in deze vorm (de telefoon speelt door en de tv doet mee) valt buiten v1.

**Unified impact:** Meenemen werkt op `serverId` plus item-id, net als DEC-179, dus voor Plex, Jellyfin/Emby en Pleya Server. Pleya Server hoort er volledig bij, ook in een huishouden met alleen Pleya Server, en dat geldt voor Verplaatsen en Meenemen (besluit Michel, 8 november 2026). De Companion Remote kent vandaag alleen de handshake op een Plex Home of een Jellyfin-gebruiker; de authenticatie voor een Pleya Server-identiteit (handshake en een door de server ondertekend identiteitsbewijs) wordt gebouwd in PR #634 (`feat/pleya-server-fly-auth`, met een eigen DEC), met een eigen adversariële securityreview, en is een afhankelijkheid van A-23e. Lokale map, Pleya Share en live tv worden niet ondersteund: de kaart op de telefoon toont de titel zonder knop en met de reden, en de Meenemen-rij op de tv is gedimd met dezelfde reden. Gedeelde eigenaren bij de bouw: de Companion Remote (`RemoteCommandType`, nieuwe commando's achteraan in de enum zoals bij `handoff`) en de Samen kijken-services; geen wijziging aan het protocol van Pleya Server.

**Bekende risico's:**
- Verbinden van de Apple TV naar de telefoon (A-23d) is nog niet op hardware bewezen; de laatste hardwarebevinding (21 oktober) liep vast op de ontvangstteller, de fix wacht op een toestelproef (A-22). De tweede ingang hangt daarvan af. De telefoonkant verbindt in de richting van A-23 (telefoon naar tv); ook die richting is nog niet volledig op hardware bewezen.
- De relay `ice.pleya.app` draait op de NAS achter de tunnel. Valt een van de twee weg, dan start Meenemen niet; de kaart moet dat binnen enkele seconden melden en de tv speelt ongestoord door.
- Twee streams tegelijk per account: limieten van Plex op streams buiten het netwerk, sessielimieten van Jellyfin en extra transcodeerlast op de NAS als de telefoon niet direct kan spelen.
- Onder passthrough zet `GuestPlaybackReconciler` de kleine snelheidscorrectie uit; drift wordt dan alleen met een sprong hersteld, wat op de telefoon zichtbaar is.

**Keuzes in de bouw-PR:** de beacon van de tv draagt alleen een vlag `playing` (buiten de HMAC, dus een hint); ziet de telefoon die vlag, dan vraagt hij over een geauthenticeerde Companion Remote-sessie wat er speelt (`RemoteCommandType.follow` met `peek`), en pas de tik vraagt de sessie zelf. Een vervalste vlag kost dus één vraag en toont niets. Zolang een andere telefoon met de tv verbonden is, laat de tv de vlag weg, want een nieuwe verbinding vervangt die client; de telefoon vraagt een tv die niet antwoordt pas na een wachttijd opnieuw, die per mislukking verdubbelt tot vijf minuten. De beacon van een telefoon met deze build draagt `follow`, en alleen zulke telefoons krijgen in de Fly-kiezer een rij Meenemen. Een telefoon die meekijkt gebruikt de relay die de tv noemt of de ingebouwde, nooit zijn eigen relay-instelling. Loopt op de telefoon al Samen kijken met een code, dan weigert Meenemen in plaats van die sessie te verlaten. De meekijkende telefoon schrijft geen kijkstatus naar de server: geen voortgang, geen tijdlijn en geen scrobbles; alleen de tv schrijft (besluit Michel, 8 november 2026). Zo krijgt een account nooit twee schrijvers met vrijwel dezelfde positie. De streefwaarde voor "beeld binnen enkele seconden" is nog niet gemeten: daar is een echt toestel voor nodig (A-22).

**Consequences:** De Fly-kiezer op de Apple TV krijgt twee rijen per toestel; Verplaatsen blijft de eerste, zodat de landingsfocus van A-23d niet verschuift. Home op de telefoon krijgt een kaart die alleen verschijnt zolang een tv in de Home een ondersteunde titel speelt. Samen kijken krijgt een volgrol en een ingang zonder code; de bestaande sessies met code blijven zoals ze zijn. Niets hiervan is gebouwd of op een toestel geprobeerd.

**Pleya Fly-herstel, 10 november2026 (log15api, iPhone19,2 build460):** een gesloten
LAN-listener na iOS-resume liet isListening=true staan. Socketerror/close/done wissen
nu uitsluitend de actuele listener en zijn hosts, zodat de bestaande15seconden-retry
opnieuw kan binden. Een generatie bewaakt dat een late bind na stop geen listener
terugbrengt. DiscoveryHMAC, crypto-contexten, ticketcontrole en profielbereik blijven
ongewijzigd. Drie regressies vooraf rood; echte tweetoestellenherhaling blijft open.

## DEC-209: Bibliotheekonderhoud op Pleya Server zoals bij Plex

**Date:** 2026-11-08
**Status:** besloten (Michel, 8 november 2026). Michel opende het venster voor precies deze uitbreiding van `openapi.yaml` (zijn antwoord: "Ja, beide", samen met `/companion/ticket` uit PR #634). Het venster opent niets anders en sluit met de merge van PR #636. Voorheen DEC-XXX (bibliotheekonderhoud).
**Roadmap:** C-05. Geen volgordewijziging.
**Context:** Michel wil dat elke bibliotheekactie die de app voor Plex heeft ook op Pleya Server werkt. PR #633 gaf Pleya Server de scan. Prullenbak legen, metadata vernieuwen en analyseren hadden geen route: "metadata vernieuwen" startte een scan, en een titel waarvan het bestand verdween bleef staan zodra een root bij de scan onvolledig was, want dan slaat de scanner het opruimen (`PruneEmpty`) voor de hele bibliotheek over.

**Besluit:**

1. `POST /libraries/{library_id}/empty-trash`, klasse admin, matrixregel 108. Zet een job `empty_library_trash` in de wachtrij met de dedupe key van de scan (`scan:<id>`), dus nooit naast een scan van die bibliotheek; anders `409 library.scan_in_progress`. De job verwijdert alleen versies waarvan elk mediabestand `missing_since` heeft en die op schijf ontbreken. Is een root waaronder de catalogus bestanden kent niet te lezen of een lege map, dan verwijdert de job niets en mislukt hij met die reden (een niet-gemounte share). Een bestand telt alleen als weg wanneer de dichtstbijzijnde bestaande map erboven de root is of een map met inhoud; onder een lege map (mogelijk een genest koppelpunt) telt het als aanwezig. Daarna gaan films en afleveringen zonder versie weg, en seizoenen en series die daardoor leeg werden. Antwoord `202` met `items` (kandidaten: titels waarvan bij de aanvraag elk bestand als verdwenen gemarkeerd stond; de job kan er minder verwijderen) en `job_id`. Een geplande scan van die bibliotheek slaat zijn beurt over zolang de job wacht of loopt.
2. `POST /libraries/{library_id}/refresh-metadata`, klasse admin, matrixregel 109. Zet elke film en serie van de bibliotheek meteen aan de beurt voor de bestaande metadataronde (`next_attempt_at`, `sidecar_checked_at`) en wekt die. Afgewezen en onbesliste titels blijven buiten; handmatige velden, locks en pins houdt de ronde zelf in stand. Antwoord `202` met `items`.
3. `capabilities.library_maintenance` zegt dat beide routes bestaan. Een oudere server zonder de vlag biedt in de app alleen de scan, en "metadata vernieuwen" valt daar terug op een scan zoals voorheen.
4. Geen "analyseren": de scan analyseert elk nieuw of gewijzigd bestand al, en ffprobe op ongewijzigde bytes met dezelfde gepinde ffmpeg geeft hetzelfde antwoord. Er is geen bestaande stap om te forceren.

**Gevolgen:** Legen verwijdert met dezelfde cascade als het opruimen na een volledige scan: kijkstatus, geschiedenis, favorieten, waarderingen, downloads en lijstregels van een verwijderde titel gaan mee. Een bestand dat later terugkomt wordt een nieuw item. Geen migratie, geen nieuwe tabel. Het takenpaneel in de app toont naast Plex-activiteiten de lopende jobs van een server die het profiel beheert.

## DEC-210: Drie servergaten voor de beheerschermen: een seizoen markeren, één titel verversen, de volgende scan

**Date:** 2026-11-13
**Status:** besloten (Michel, 13 november 2026). Michel gaf opdracht deze drie gaten in Pleya Server te dichten, met de aanvulling: "Als je nog meer van dit soort punten tegenkomt, zorg dan dat dit gewoon gebouwd wordt." Michel bekrachtigde het venster dezelfde dag expliciet: "Ja, open het protocolvenster voor de startpositie, de drie servergaten en verwijderen." Dat opent het protocolvenster voor precies de uitbreidingen hieronder en niets anders; een verdere bekrachtiging is niet nodig. Voorheen DEC-XXX (drie servergaten).
**Roadmap:** C-05. Geen volgordewijziging.
**Context:** De nieuwe webschermen liepen tegen drie dingen aan. Een seizoen als gezien markeren kostte één `POST /watch-state` per aflevering, na elkaar, en een fout halverwege liet het seizoen half gemarkeerd achter. De app markeert een seizoen nu met één melding op het seizoen zelf, en daarmee staan de afleveringen eronder op Pleya Server niet op gezien. Metadata verversen kon alleen voor een hele bibliotheek (DEC-209, bibliotheekonderhoud). En het tijdstip van de volgende geplande scan stond alleen in het geheugen van `schedule()` in `cmd/pleya-server/scanwork.go`, zodat een beheerscherm "Volgende" niet kon tonen.

**Besluit:**

1. `POST /items/{item_id}/watch-state`, klasse `authenticated`, matrixregel 110, vlag `watch_state_tree`. Body `{session_id, explicit_action}` met alleen `mark_watched` of `mark_unwatched`. Het item en elk seizoen en elke aflevering eronder gaan in één transactie door `watch.Decide`, met per item dezelfde rijvergrendeling als `Apply` (`watch.Store.ApplyTree`, vaste vergrendelvolgorde tegen deadlocks). DEC-049 blijft de eigenaar van de regel: een markering negeert de lease van een ander toestel, neemt het eigendom over, verhoogt `revision` per item en schrijft geen geschiedenis. Faalt één item, dan rolt alles terug.
2. Rechten: de controle is die van regel 12, op de bibliotheek van het gevraagde item; geen recht of een bibliotheek op Geen is dezelfde `404` als een item dat niet bestaat. Een seizoen of aflevering hangt altijd onder een serie uit dezelfde bibliotheek, dus een boom met deels verboden afleveringen bestaat niet. Onder het item telt wat `GET /items/{id}/children` toont; bonusmateriaal blijft buiten.
3. Een lege serie, een film en een aflevering zijn een boom van één: alleen het item zelf krijgt de markering.
   Een markering verwerft per item het eigendom met een lease voor `session_id`, net als een losse `mark_watched`. Op een hele serie houdt die sessie daarmee op elke aflevering de lease; een ander toestel dat binnen die lease voortgang meldt op een van die afleveringen wordt afgewezen tot de lease verloopt of het opnieuw `playback_started` met `user_started` stuurt. Een boom is in de praktijk een seizoen van enkele tientallen afleveringen, maar een lange reeks (dagelijkse soaps) telt tot ongeveer 1100 afleveringen in één transactie, met evenveel rijvergrendelingen.
   Het ankerpunt van `next_up` (hoofdstuk 15, stap 2) telt sinds dit besluit alleen een gezien of begonnen aflevering. Zonder die wijziging werd na een heel seizoen op ongezien de laatste aflevering het ankerpunt en de volgende.
4. `POST /items/{item_id}/refresh-metadata`, klasse admin, matrixregel 111, vlag `item_metadata_refresh`. Dezelfde ronde en dezelfde uitzonderingen als de bibliotheekroute: geen job, maar de titel meteen aan de beurt (`next_attempt_at`, `sidecar_checked_at`) en de ronde wekken. Een seizoen of aflevering ververst zijn serie, want zijn providergegevens komen uit de ronde van de serie. Bij een serie gaan seizoenen en afleveringen mee voor hun `.nfo`. Antwoord `202` met `items`, het schema `LibraryMaintenance`.
5. `Library.next_scan_at`, alleen voor klasse admin, vlag `scan_schedule`. Het moment waarop de planner de volgende periodieke scan in de wachtrij zet; `null` bij een effectief interval van 0, en ook zolang de planner de bibliotheek nog niet zag (tot 30 seconden na het opstarten of aanmaken). Een root die niet gemount is verandert het moment niet (de scan wordt ingepland en `GET /scans` zegt daarna hoe het ging), een opstartscan telt niet mee. Op de bibliotheek en niet op `GET /scans`, omdat de planning per bibliotheek bestaat en het beheerscherm daar al leest.

**Afgewezen:** (a) de markering als job in de wachtrij: ook een lange reeks van ongeveer 1100 afleveringen blijft één transactie (de duur is niet gemeten), en de client wil de nieuwe toestand in het antwoord. (b) De planning in de database: de planner zelf leeft in het geheugen, en een opgeslagen tijdstip zou na een herstart iets beloven wat de planner niet meer weet. (c) `restart` of een positie op een hele serie: dat heeft geen betekenis.

**Gevolgen:** Geen migratie, geen nieuwe tabel, geen nieuwe foutcode of enumwaarde op een bestaand veld. Een client zonder de vlaggen werkt zoals voorheen. Na een herstart van de server staat `next_scan_at` op nu plus het interval, en na een gewijzigd interval volgt het veld binnen 30 seconden. Pleya Web en de app sluiten in een eigen branch aan.

## DEC-196: De offline index slaat seizoenen en afleveringen op als lijstregel

**Date:** 2026-11-09
**Status:** besloten (Michel, 9 november 2026, antwoord "Yes, go ahead" op: "Offline index: seasons and episodes stored without cast, versions and their own still; offline episode lists show the season or show poster. Movies and shows unchanged."). Voorheen DEC-XXX (offline index als lijstregel).
**Roadmap:** A-06 (LIB-LOCAL1). Geen volgordewijziging.
**Context:** Het ontwerp van 23 oktober 2026 ([plan](plans/2026-10-23-local-library-cache.md)) sloeg elke titel op als volledige detailregel met cast, versies en eigen afbeelding. In de meting van 9 november op de Apple TV (build 452) waren seizoenen en afleveringen 15 280 van de circa 16 300 regels, besloeg de index 91,9 MB en kostte een eerste Series-scan op Pleya Server 6698 detailverzoeken. De postersweep bewaarde ook elke afleveringsstill, zodat de postermap per ronde tot 60 stills groeide zonder ooit kleiner te worden.

**Besluit:**

1. Een seizoen of aflevering komt uit het lijstantwoord van de server, zonder detailverzoek per titel. De index bewaart die regel zonder cast (`roles`) en versies (`mediaVersions`) (`lib/services/local_library/index_row.dart`); al het andere van de lijstregel blijft staan. Een regel die al met cast en versies was opgeslagen, krimpt bij de volgende scan.
2. De index bewaart geen eigen still van een aflevering. Wel bewaard blijven de poster van het seizoen en die van de serie. Een volledige scan ruimt opgeslagen stills op.
3. Een offline afleveringenlijst toont de poster die de index van het seizoen bewaart, en zonder die poster de serieposter. Online tekent de lijst de still zoals voorheen, van de server.
4. Films en series blijven ongewijzigd: films houden hun versies voor de sortering op resolutie en de groepering, films en series houden hun cast voor offline zoeken en detail.

**Gevolgen:** Offline zoeken op een acteur vindt films en series, geen afleveringen meer. Een offline geopende aflevering toont geen cast en geen versies. Afspelen zonder verbinding loopt via downloads en verandert niet. Het effect op opslag en scanduur is nog niet op hardware gemeten; dat gebeurt bij de hermeting na de TestFlight-build van deze bundel, op de Apple TV in de slaapkamer.

<a id="mcp-setting-window-2026-11-05"></a>

## DEC-197: begrensd venster voor de MCP-instelling

Michel opende op 5 november 2026 het [MCP-instellingenvenster](pleya-server-mcp-setting-window.md), Roadmap C-05/S16. Alleen `mcp_enabled`, types/fixtures en de bestaande MCP-status; standaard uit. Dit gaf geen vrijgave voor G1, credentialuitgifte, productie of publicatie. De onafhankelijke review van 9 november wees op ontbrekende menselijke goedkeuring en te ruime toolblootstelling. Het lokale pakket blijft een leesproef; beheertools wachten op G1. Het oorspronkelijke lokale bewijs geldt niet als integratie- of releasebewijs.

## DEC-199: Aanvragen op Apple TV krijgt de inklapbare bovenbalk

**Date:** 2026-11-09
**Status:** besloten (Michel, 8 november 2026, ontwerpkeuze richting B voor het tvOS-aanvraagoverzicht).
**Roadmap:** A-21. Geen volgordewijziging.
**Context:** [DEC-166](#dec-166-instellingen-op-apple-tv-zonder-vaste-bovenbalk-en-de-rail-past-in-het-venster) punt 1 liet alleen Instellingen en de pagina's daaronder de inklapbare balk houden; de andere Mijn Pleya-secties kregen de vaste balk. Richting B voor Aanvragen (zijpaneel met Alles tonen direct onder de actieve categorie) heeft de hoogte van het overzicht nodig die de vaste balk opeet.
**Besluit:**
1. Aanvragen op tvOS gebruikt `TvTopNavPresentation.collapsible`, zowel via Mijn Pleya (`tvMyPleyaNestedRoute` voor `TvMyPleyaSection.requests`) als via `SeerrDiscoverScreen.open`. Dit wijzigt DEC-166 punt 1 alleen voor Aanvragen.
2. De overige Mijn Pleya-secties, collectie en persoon houden de vaste balk. De rest van DEC-166 (punt 2 tot en met 4) blijft ongewijzigd.
**Gevolgen:** `docs/agents/ui-and-tv.md` noemt Aanvragen als tweede uitzondering. `settings_tv_no_top_bar_test` verwacht voor Aanvragen en Instellingen de inklapbare balk. Simulatorbewijs is geen hardware-acceptatie. Unified impact: alleen tvOS-presentatie, geen backend, protocol of datamodel.

## DEC-200: Apple TV heeft geen tandwiel meer in de spelerbalk

**Date:** 2026-11-08
**Status:** accepted (Michel, 8 november 2026)
**Roadmap:** A-11 (zie de Roadmap deviation van 8 november in `docs/ROADMAP.md`).
**Context:** [DEC-101](#dec-101) punt (1) laat het tandwiel het spelerpaneel op Video openen. Op Apple TV opende die knop hetzelfde paneel dat een veeg omlaag al opent, dus twee ingangen voor een scherm. Register: PLR-PANEL-ENTRY-1108 in `docs/tvos-fysieke-correctieronde.md`.
**Decision:** Op Apple TV verdwijnt het tandwiel uit de spelerbalk (`track_chapter_controls.dart`, `!PlatformDetector.isAppleTV()`). Video blijft bereikbaar via de veeg omlaag en via het tabblad Video naast Geluid en Ondertitels. De sporenknop (Geluid of Ondertitels) en de hoofdstukknop (Video met de hoofdstukkenlijst) blijven open zoals DEC-101 (1) ze beschrijft. Op alle andere platforms blijft het tandwiel.
**Consequences:** DEC-101 punt (1) geldt voor Apple TV zonder de tandwielzin; de rest van DEC-101 blijft staan. De PB-9-aanvulling in `docs/tvos-redesign-implementatiecontract.md` is aangepast. Bewijs: `tvos.player.osd` PASS op de tvOS 27-simulator (9 november, bundel `.build/pleya-verify/tvos-player-osd-1794251348774`) asserteert dat het tandwiel ontbreekt; hardware niet gedraaid.

## DEC-198: Eén kaart per bewezen titel, de guid is geen conflictbron

**Date:** 2026-11-09
**Status:** accepted (plan goedgekeurd door Michel, 9 november 2026).
**Roadmap:** A-07
**Context:** Op de Apple TV stond Brothers twee keer naast elkaar in Verder kijken. De code liet twee oorzaken zien die een bewezen film in twee kaarten splitsen. `_componentHasNamespaceConflict` in `grouping_service.dart` telde de guid als namespace: twee bronnen met hetzelfde imdb- of tmdb-nummer en een andere Plex-guid vielen uiteen. En `PlexClient.fetchExternalIds` las alleen de `Guid`-array, die een bibliotheek op een oude agent (`com.plexapp.agents.imdb://tt…`) niet meestuurt, dus zo'n titel kreeg geen nummer. Welke van de twee de foto verklaart, staat niet vast: de app logde geen identiteitsbeslissingen.
**Besluit:**
1. Een componentconflict is een verschil in imdb, tmdb of tvdb. De guid verbindt nog, maar splitst een film of serie niet. Bij een aflevering blijft de guid een conflict: haar nummer is dat van de serie plus `s1e2`, en twee bibliotheken met een andere afleveringsvolgorde geven één `s1e2` aan twee verschillende afleveringen. Het zwakke pad (`_hasConflictingToken`, titel en jaar) blijft de guid wel als conflict lezen.
2. Een kaart uit een gesplitst component krijgt `group:source:<sourceKey>`: uniek en onafhankelijk van de invoervolgorde. Andere groepen houden hun id; dubbele ids van zwakke tweelingen buiten deze split blijven het bestaande contract.
3. Geeft de Plex-opzoeking geen `Guid`-array en is het item een film of serie, dan leest `fetchExternalIds` het nummer uit de oude agent-guid (`externalIdsFromLegacyAgentGuid`). Een aflevering niet: `thetvdb://73141/1/2` is het nummer van de serie.
4. Verder kijken schrijft een debugregel per titelemmer die meer dan één kaart blijft: bronsleutel, kaartnummer, backend, soort, de token-namespaces en per namespace of de waarden gelijk zijn. Geen titel, geen providernummer en geen groupId: die verraden wat er gekeken is.
5. Het metadatablok van de Verder kijken-rail op tvOS leest bij een gelijke groupId de verse groep (poster en Select deden dat al), beschrijft niets zolang de focus op "Alle N" staat, en `focusGroup` meldt geen succes meer voor een tegel die uit de band is geschoven.
**Afgewezen:** samenvoegen op titel, poster of jaar (geen bewijs); een filter in de interface (lost alleen dit scherm op); een algemene slotpas voor unieke groupIds (breekt het bewuste contract in `unified_catalog_provider.dart`, test "groupId is not unique").
**Consequences:** Twee bronnen die een nummer delen en alleen in guid verschillen, zijn voortaan één kaart met twee bronnen, op elk scherm dat `groupUnifiedMediaSources` gebruikt. Een titel zonder bewezen nummer blijft apart, net als een mislukte opzoeking en een item met agent `none`. Niet bewezen op hardware; de Verify-run gebruikt de Pleya-protocolfixture en kan het Plex-guidgeval niet nabootsen. **Unified impact:** gedeelde eigenaar is `grouping_service.dart`; geldt voor Plex, Jellyfin, Emby en Pleya Server. De legacy-vertaling raakt alleen Plex. Geen protocolwijziging. Bewijs: `test/services/unified_grouping_service_test.dart`, `test/services/unified_catalog/home_projection_service_test.dart`, `test/services/plex_item_gone_test.dart`, `test/widgets/tv_discovery_rail_test.dart`, scenario `tvos.unified.continue-watching-one-card`.

**Aanvullende correctie 10 november 2026:** een niet-lege `Guid`-array kan uitsluitend een
Plex-catalogusguid bevatten en dus geen imdb/tmdb/tvdb-nummer opleveren. Ook dan geldt de bestaande
fallback naar een oude agent-guid voor film/serie. Een bruikbaar providernummer uit de array
blijft leidend. Dit is een reproduceerbaar codepad; zonder gegevens van de twee Brothers-kaarten
is niet bewezen dat dit het huidige praktijkgeval verklaart.

**Aanvullende correctie 10 november 2026, Brothers op iOS/tvOS:** de beelden tonen
`Brothers` en `Brothers (2026)`, beide S1 A8. `continueWatchingBucketKey` negeert nu
een afsluitend jaartal tussen haakjes bij het verzamelen van kandidaten voor een
provider-ID-opzoeking. Daarvoor kregen deze titels verschillende opzoekemmers en
werd hun serie-ID niet vergeleken. Dezelfde gedeelde functie bedient aggregatie,
reconnect en Home-projectie. Samenvoegen vereist nog steeds een gedeeld
providernummer zonder conflict; een ontbrekend nummer of mislukte lookup blijft
apart. Dit verklaart het aangetoonde codepad, maar de daadwerkelijke ID-antwoorden
van deze twee toestelbronnen zijn nog niet uitgelezen. Hardwarevalidatie blijft open.

<a id="dec-xxx-rijke-push-met-titel-en-poster-versleuteld-onder-een-toestelsleutel"></a>
## DEC-202: Rijke push met titel en poster, versleuteld onder een toestelsleutel

**Date:** 2026-11-10
**Status:** accepted (Michel, 10 november 2026)
**Roadmap:** A-21 (zie de Roadmap deviation van 10 november in `docs/ROADMAP.md`). Breidt het pushvenster van [DEC-201](#pushvenster-2026-11-08) uit.
**Context:** De pushmelding uit DEC-201 zegt alleen "Er staat iets nieuws in je bibliotheek." Dat was bewust: Apple krijgt de payload te zien, en een titel daarin vertelt Apple wat er in een privébibliotheek staat. Michel wil op de iPhone de echte titel met poster, zonder dat Apple de titel of de afbeelding ziet. Een Notification Service Extension kan de inhoud op het toestel aanvullen, maar heeft dan iets nodig om die inhoud te openen en de poster op te halen.
**Decision:**
1. Bij de registratie maakt de app per installatie een willekeurige AES-256-sleutel. Die staat in de keychain van het toestel (niet gesynchroniseerd, leesbaar na de eerste ontgrendeling) in de gedeelde toegangsgroep `<team>.nl.michelknoop.pleya.shared`, die app en extensie allebei in `keychain-access-groups` dragen. Bij de app staat die groep na de app-id, zodat de standaardgroep van bestaande keychainitems (ook de iCloud-items die tvOS leest) niet verschuift. Keychain-delen binnen het team vraagt geen extra capability op de App ID; een App Group is niet nodig. De app stuurt de sleutel mee als optioneel `content_key` in de PUT-body, alleen als de server `capabilities.push_rich_content` meldt; de body is gesloten, dus een oudere server krijgt het veld nooit. Elke PUT vervangt de sleutel, en een PUT zonder sleutel (een oudere app) wist hem.
2. Voor een melding beschrijft de server het eerst toegevoegde item van de batch: titel ("Nieuw: Dune", "Nieuw: The Bear en 9 meer"), een regel eronder (seizoen en aflevering, of "Nieuwe film in je bibliotheek."), het artwork-id van de poster (bij een aflevering die van de serie) en een artworktoken. De server schrijft de tekst al in de taal van de registratie, zodat de vertaling op één plek staat en de extensie geen eigen teksten heeft. Hij versleutelt dat JSON met AES-GCM onder de sleutel van de installatie (nonce, ciphertext, tag: de `combined`-vorm van CryptoKit), met `<installatie-id>|<notification_id>` als associated data. Een ciphertext die in een andere melding of bij een andere installatie belandt, gaat daardoor niet open.
3. De APNs-payload houdt de algemene tekst als alert en krijgt `mutable-content: 1` en `pleya: {i: <installatie-id>, c: <ciphertext>}`. Komt de payload boven de 4 KB van Apple, dan gaat alleen de algemene tekst. Collapse-id, apns-id en de batch van één melding per toestel en scanronde blijven zoals in DEC-201.
4. Het artworktoken is een nieuw tokentype `artwork` van de bestaande ondertekenaar: één artwork-id, hooguit 15 minuten geldig (`auth.ArtworkTokenTTL`), gebonden aan de sessie van de registratie. `GET /artwork/{artwork_id}` accepteert het als bearer-header, nooit in de URL. Een ingetrokken bibliotheekrecht weigert het bij de volgende aanvraag. Een ingetrokken sessie weigert het via het intrekkingsregister van DEC-120; dat onthoudt een sessie 125 minuten, en het token leeft korter, dus binnen zijn kwartier blijft de weigering staan, ook na een opruimronde of een herstart. De levensduur telt mee in `DefaultRevocationRetention`. Een sleutelrotatie maakt het token ongeldig. De extensie haalt de poster binnen seconden op en APNs bewaart de melding niet (`apns-expiration: 0`), dus een kwartier is ruim. *Gewijzigd op 24 december 2026:* Apple bewaart de melding sindsdien hooguit een uur, zie [DEC-228 (bewaartijd push)](#dec-xxx-push-bewaartijd); een melding die later dan een kwartier aankomt toont de titel zonder poster.
5. De extensie leest de sleutel, opent de inhoud, haalt de poster op met het artworktoken en zet titel, tekst en bijlage. Lukt het openen niet (geen sleutel, ander toestel, kapotte inhoud), dan blijft de algemene tekst staan. Lukt alleen de poster niet, of loopt de tijd af, dan gaat de titel zonder poster: de titel is dan al geldig ontsleuteld, en hem weggooien voor een ontbrekende afbeelding wint niets aan privacy.
**Afgewezen:** de sessie of het refreshtoken van de app delen met de extensie. Refreshtokenrotatie is op deze server bedrijfsbreed; een extensie die parallel aan de app ververst kan de sessie van de app laten intrekken. Ook afgewezen: de titel in de APNs-payload zelf (Apple ziet hem dan), een gedeelde App Group (vraagt een portalregistratie en deelt meer dan één sleutel) en het token in de querystring van de poster-URL (komt dan in proxy- en toegangslogs terecht).
**Consequences:** Het pushvenster groeit met `capabilities.push_rich_content`, `PushInstallation.content_key` en het artworktoken op `GET /artwork/{artwork_id}`; alle drie optioneel, en oudere servers en apps houden de algemene melding. Migratie 0037 voegt `push_installations.content_key` toe. Opt-out en afmelden wissen de sleutels op het toestel; een verwijderde of ingetrokken registratie neemt de sleutel op de server mee. Of de titel op het vergrendelde scherm staat, bepaalt iOS met **Toon voorvertoning**. De extensie heeft een eigen bundle-id (`nl.michelknoop.pleya.NotificationService`) en profiel; Pleya Verify haalt haar uit de geïsoleerde kopie, omdat haar bundle-id niet met de herschreven app-id begint. Bewijs: `internal/push/rich_test.go` en `TestRichDeliverySealsTitleAndPosterAndFallsBackWithoutAKey`, `TestArtworkTokenOpensOnlyItsPosterWhileSessionAndRightLast`, `TestPushInstallationBodyTakesAnOptionalContentKey`, de Swift-test die dezelfde vector (`internal/push/testdata/rich_vector.json`) opent. iOS en tvOS build 460 staan op VALID. De App Store-export van de extensie is met `codesign --verify --strict` gecontroleerd, met een automatisch Team Store-profiel; de gedeelde keychaingroep is in beide targets en hun Info.plist geverifieerd. Echte titel en poster op de iPhone blijven open. **Unified impact:** geen; push bestaat alleen voor Pleya Server (DEC-201), Plex, Jellyfin en Emby veranderen niet.

<a id="pushvenster-2026-11-08"></a>

## DEC-201: Opt-in push via de eigen Pleya Server

**Date:** 2026-11-08
**Status:** accepted (Michel, 7 en 8 november 2026)
**Roadmap:** A-21 (zie de Roadmap deviation van 7 november in `docs/ROADMAP.md`).
**Context:** Appnotificaties haalden hun brondata pas op bij het openen van het overzicht. Met een gesloten iOS-app moet een actieve server gebeurtenissen verzamelen, autoriseren en bezorgen, en de bestaande protocolvensters dekken geen toestelregistratie of opt-in. Michel koos op 7 november voor volledige selfhosting en gaf op 8 november het afzonderlijke protocolvenster voor A-21 vrij.
**Decision:** Een optionele `capabilities.push_notifications` en de eigen sessieroutes `PUT/DELETE /users/me/push-installations/{installation_id}`, plus `DELETE /users/me/push-installations` dat alle registraties van de aanroepende sessie intrekt. De eigen server praat rechtstreeks met APNs en bewaart de topicgebonden sleutel lokaal, buiten `/config`. Het begint met films en afleveringen uit de serverbibliotheken en een duurzame wachtrij. Een centrale Pleya-relay en distributie van een gedeelde pushsleutel vallen weg.
**Consequences:** V1 behoudt de bestaande velden, betekenis, aanvraagbody's en enums; de vlag staat standaard uit en clients gebruiken de nieuwe gesloten body pas als hij aan staat. Oudere servers en clients houden de in-appmeldingen. Seerr en releases volgen pas met een geverifieerde accountkoppeling en releasebron (A-21-PUSH-2). Vóór release volgt een proef met een getekende iOS-build en echte APNs-bezorging. Uitrol staat los van dit besluit.

## DEC-203: Regiekamer is de vorm van Aanvragen en Meldingen

**Date:** 2026-11-09
**Status:** accepted (Michel, 9 november 2026: "Ik ga voor regiekamer als je het nagekeken hebt akkoord, bouwen en door tot en met testflight").
**Roadmap:** A-20/A-21. Vervangt voor de lijst, het menu achter een aanvraag en Meldingen de vorm uit de goedgekeurde set [Requests 2.0](assets/requests-2.0/README.md); het gedrag uit die set (rechten, foutstaten, onbekende uitkomsten) blijft gelden.
**Context:** De lijst Alle aanvragen zag er in de app niet uit als Pleya ([afwijkingen](assets/requests-2.1-meldingen/AFWIJKINGEN.md)). Michel koos uit [drie richtingen](assets/requests-richtingen/README.md) richting C, Regiekamer: compact, beheer eerst.
**Decision:**

1. Boven de lijst van een beheerder staan teltegels: wachten op jou, onderweg, en meldingen open (waar de pagina Meldingen bestaat, anders alle aanvragen). Een tegel is een snelkoppeling naar zijn filter; de getallen staan alleen in de tegels, de statuschips zijn kale filters.
2. Onder Alle staat de lijst in beslisvolgorde: Wacht op jou (oudste eerst), Onderweg, Afgehandeld. Een gekozen filter is één lijst zonder koppen.
3. Een aanvraag is een compacte rij in één kaart: poster, titel, één feitenregel, wachttijd, en voor een open beslissing ronde knoppen Afwijzen en Goedkeuren. De rij zelf opent het menu; daarin staan de feiten (seizoenen, kwaliteit, aangevraagd, al in Pleya) en alle acties.
4. Een beheerder kan aanvragen aanvinken en ze met één Goedkeuren tegelijk goedkeuren (één verzoek per aanvraag, één herlaadactie). Vegen naar rechts keurt goed; vegen naar links vraagt eerst om bevestiging.
5. Meldingen volgen dezelfde vorm: tegels Open en Opgelost, compacte rijen met het type als icoon, het gesprek als berichten. Snelle antwoorden vullen het antwoordveld en versturen niets.

**Replaces:** de compacte iPhone-rij zonder knoppen uit PR #657 (REQ-PHONE-1109): op de iPhone staan Afwijzen en Goedkeuren weer op de rij, en de rij zelf opent het menu. De iPhone-titelbalk en de iPad- en Mac-afbakening uit die PR blijven.
**Not in this decision:** de limiet van een aanvrager in het menu (vraagt beheerrecht op gebruikers), notificaties met samenvatting (C4, serverwerk), de Apple TV-vorm (C5) en Probleem melden (open beslispunt in `docs/ROADMAP.md`).
**Consequences:** De goldens `test/goldens/seerr_regiekamer_*` bewaken de compositie op iPhone-breedte. De simulatorrun met Pleya Verify (`ios.requests.manage`, `ios.seerr.issues`) en de visuele review staan nog open.

## DEC-211: De binary mag TLS termineren op een thuislistener, het certificaat komt van buiten

**Date:** 2026-11-12
**Status:** accepted voor de richting (besluit Michel, 12 november 2026: TLS-terminatie in de serverbinary mag, als bewuste afwijking van [DEC-037](#dec-037-pleya-server-bouwt-geen-eigen-nat-traversal-en-geen-relay) en architectuur hoofdstuk 15). Voorheen DEC-XXX (TLS-listener thuisnetwerk). Het besluit opent geen protocolvenster (besluit B5 in het plan) en geeft geen code, NAS-wijziging of deploy vrij.
**Roadmap:** C-07 / S27.1, [plan](plans/2026-11-12-lan-first/PLAN.md).
**Context:** Thuis loopt elk toestel via de Cloudflare Tunnel, ook als de NAS in hetzelfde netwerk staat; op 11 november 2026 stokte daardoor een film op de Apple TV. Plat HTTP op het LAN en een TLS-proxy op de NAS vallen af. Onderdelen 1 tot en met 3 hieronder geven de aanname, de bevinding en de reden.
**Decision:** De binary mag TLS termineren op een tweede, optionele listener op het LAN-adres van de NAS, met een certificaat dat een sidecar buiten de binary aanvraagt. De uitwerking staat in onderdeel 4, de grenzen in onderdeel 6.
**Roadmap deviation proposal (architectuur 23.1):**
1. *Oorspronkelijke aanname.* DEC-037 en hoofdstuk 15: de binary werkt correct achter HTTPS en een omgekeerde proxy, en hoe die proxy er komt is een deploymentrecept. PS-0 bindt op `127.0.0.1`; openstellen gebeurt achter een proxy of tunnel (ook het commentaar in `pleya_server/compose.yaml:18-21`). Thuis loopt daardoor elk toestel via de Cloudflare Tunnel.
2. *Nieuwe bevinding.* Op 11 november 2026 stokte een film op de Apple TV toen de tunnel wegviel (`pleya-tunnel` logde `http2: stream closed`), terwijl de NAS in hetzelfde netwerk stond. Plat HTTP op het LAN is geen uitweg: streamtoken, cookiegeheim en accesstoken gaan dan in klare tekst, en DEC-051 zegt dat "transportvertrouwelijkheid op het LAN hoort bij de fase die de server buiten het LAN bereikbaar maakt".
3. *Waarom de roadmap niet meer klopt.* S24 is gesloten en kent alleen bereikbaarheid via tunnel, mesh-VPN of eigen proxy. Een TLS-proxy op de NAS (DSM-reverse-proxy, Caddy) wordt zelf een vertrouwde proxy: met het bridgebereik in `PLEYA_SERVER_TRUSTED_PROXIES` kan een LAN-client dan zijn eigen `X-Forwarded-For` en `X-Forwarded-Proto` kiezen (plan 1.4), en de DSM-proxy buffert, wat S24 voor Range en HLS verbiedt. Alleen een listener in de server zelf weet zeker dat een aanvraag rechtstreeks van een client komt.
4. *Concrete wijziging.* De binary krijgt een tweede listener die TLS termineert, alleen actief met `PLEYA_SERVER_TLS_ADDR`, `PLEYA_SERVER_TLS_CERT` en `PLEYA_SERVER_TLS_KEY`, gepubliceerd op het LAN-adres van de NAS via een aparte compose-laag. Die listener gelooft geen forwarded-headers en bedient alleen bekende `Host`-namen. Het certificaat vraagt een sidecar buiten de binary aan (Let's Encrypt, DNS-01, op een eigen domein los van S26); de server leest het alleen en houdt bij een laadfout het vorige goede paar. De platte listener op `:8080` en de loopbackpublicatie blijven ongewijzigd.
5. *Gevolgen voor latere fasen.* De S15-gate verandert niet en wacht niet op C-07. Het S26-werkpakket (C-06, commit `71200cd09`, niet gemerged) wil ook TLS in de binary en heeft een eigen DEC-XXX die DEC-037 gedeeltelijk vervangt; dit besluit gaat alleen over de thuislistener met een certificaat van buiten, niet over registratie, relay of uitgifte door een centrale dienst. Bij het samenvoegen worden beide aantekeningen op DEC-037 tot één status samengevoegd, en het routeveld van beide pakketten wordt dan afgestemd (plan hoofdstuk 2). Het commentaar in `compose.yaml` wordt in fase 1 bijgewerkt.
6. *Welke scope vervalt.* Voor het thuisnetwerk vervalt de regel dat openstellen alleen achter een proxy of tunnel gebeurt, en daarmee de TLS-proxy op de NAS als route. Niets anders: geen NAT-traversal, geen relay, geen certificaatuitgifte in de binary, `/metrics` op loopback, en de CGNAT-grens uit DEC-037 blijven staan. Bereikbaarheid buitenshuis via een eigen poort hoort niet bij dit besluit.
**Afgewezen:** (a) plat HTTP op het LAN, zie punt 2. (b) DSM-reverse-proxy of Caddy als TLS-sidecar, zie punt 3. (c) Een eigen CA of zelfondertekend certificaat met pinning: tvOS laat zonder MDM geen vertrouwensprofiel toe en pinning moet in drie spelerstacks apart.
**Consequences:** De binary spreekt voortaan op één optionele listener TLS; zonder de drie variabelen gedraagt hij zich als nu. Het certificaatbestand en de DNS-token staan op de NAS, met een token dat alleen de eigen zone kan wijzigen. Elke wijziging aan de listener is security-werk met een eigen adversariële review vóór de bundel (plan hoofdstuk 7). Hoofdstuk 15 van de architectuur verwijst naar dit besluit.

## DEC-212: Een beheerder kan een titel met zijn bestanden verwijderen, en dat staat standaard uit

**Date:** 2026-11-13
**Status:** accepted. Besluit van Michel op 13 november 2026: een beheerder moet op Pleya Server een film, serie, seizoen of aflevering kunnen verwijderen, en dan gaat het bestand echt van de opslag (keuze "a: het bestand echt wissen van de NAS", tegenover "alleen uit de bibliotheek halen"). Het protocolvenster is dezelfde dag door Michel geopend met de zin "Ja, open het protocolvenster voor de startpositie, de drie servergaten en verwijderen." Het venster geldt voor precies de toevoegingen onder Decision. Voorheen DEC-XXX (media verwijderen). Geen merge, NAS-uitrol of release door dit besluit.
**Roadmap:** C-05 (servergaten), met A-07 voor de Pleya Server-backend in de app.
**Context:** In de app kan een beheerder vanaf Alle films en Alle series een titel verwijderen op Plex en Jellyfin. Op Pleya Server gaf de client `false` terug (`lib/services/pleya_server_client/parts/unsupported.dart`), omdat er geen route was. Twee eerdere afspraken staan dat in de weg: de mediamounts zijn `:ro` en het dreigingsmodel steunt daarop (architectuur hoofdstuk 16 en 22, `compose.yaml`), en [DEC-050](#dec-050-de-etag-op-stream-is-een-zwakke-validator-en-pleya-belooft-geen-byte-identiteit) zegt dat Pleya de bestanden niet beheert. `DELETE /libraries/{id}` (17e.3) raakt bewust geen bestand.
**Decision:**

1. `DELETE /items/{item_id}` verwijdert een film, serie, seizoen of aflevering met alles eronder en wist de bestanden. Antwoord `200` met `ItemDeleted` (`removed_files`, `removed_items`).
2. Standaard uit. Aan alleen als de beheerder `PLEYA_SERVER_ALLOW_MEDIA_DELETE=true` zet én een mediamount zonder `:ro` koppelt. Bij het opstarten maakt de server in elke root uit `PLEYA_SERVER_MEDIA_DIRS` een leeg tijdelijk bestand aan en wist het weer; alleen roots waar dat lukt mogen gewist worden. `capabilities.media_delete` is waar als er minstens één zo'n root is. `compose.yaml` blijft `:ro`; de stappen staan in `pleya_server/README.md`.
3. Rechten: een beheerder, dus de klasse `admin` (owner of admin) én `manage` op de bibliotheek van het item. Buiten zicht `404`; zichtbaar voor iemand anders, ook een lid met `manage`, `403` `library.delete_not_permitted`. Michel: "als je beheerder bent"; `manage` alleen dwingt voor een lid nog niets af (specificatie 16.2). Een API-token krijgt `403` `auth.scope_insufficient`, ook onder bereik `admin`, en de MCP-laag blokkeert de operatie.
4. Gewist wordt alleen wat de catalogus aan het item hing: mediabestanden van elke versie, losse ondertitels van die versies, artwork van de items. Onbekende bestanden blijven, en een map die daardoor niet leeg raakt ook. Lege mappen gaan mee tot aan de bibliotheekroot. Mediabestanden eerst; blijft er één staan, dan blijven alle bijbestanden van het item ook staan.
5. Paden komen uit de database en worden geopend met `os.Root`: eerst de bij het opstarten gemeten schrijfbare root, daarbinnen de bibliotheekroot. Een root die met opgeloste symlinks overlapt met een andere opslaglocatie: `409` `library.media_delete_unavailable` met `root_overlap`, niets gewist. Daarnaast vergelijkt de server per bestand de mappen zelf met `os.SameFile` (apparaat en inode), zodat een andere root die een tweede bind-mount is van een map binnen deze root opvalt. Wat die controle niet ziet: een root die zelf binnen een andere ligt terwijl de paden dat niet tonen (het item staat in `/films`, en `/media` toont dezelfde NAS-map een niveau hoger), en dezelfde share die twee keer los over het netwerk gekoppeld is (andere apparaatnummers). Een bestand dat er niet is telt als gewist als de map van het bestand er is en gevuld is, of als de scanner het al als verdwenen had gemarkeerd; een weggevallen share telt niet, ook niet een share die binnen een gevulde root gemount was en een lege of verdwenen map achterliet. Bij het opruimen van lege mappen blijft een symlink naar een map staan. Een pad met `..`, een tussenliggende symlink naar buiten, een bestand dat zelf een symlink is, of iets dat geen gewoon bestand is: niet gewist, met de reden in het antwoord.
6. Database: de gewiste bestanden krijgen `missing_since`, daarna ruimt `pruneVersions` op, los van de aanvraagcontext (een client die ophangt laat de catalogus niet half staan), hetzelfde pad als de prullenbak (`EmptyTrash` gebruikt het nu ook). Kijkstatus, geschiedenis, favorieten, waarderingen, downloads en lijstregels volgen de bestaande cascade.
7. Halverwege fout: `409` `library.media_delete_incomplete` met `removed_files`, `removed_items` en `failed` (pad en reden) in `details`. Een versie waarvan een mediabestand bleef staan blijft in de catalogus. Is een root niet gemount of leeg: `503` `storage.unavailable`, niets gewist. Functie uit of root niet schrijfbaar: `409` `library.media_delete_unavailable` met `details.reason` `disabled` of `read_only`, niets gewist.
8. Lopende omzettingen van de versies stopt de server vóór het wissen. Een range die al loopt leest via de open bestandshandle uit tot het eind van dat bereik; de volgende range-aanvraag krijgt `404`. Wacht of loopt er een scan van de bibliotheek, dan `409` `library.scan_in_progress`, niets gewist. Een scan die net na die controle begint wordt niet tegengehouden: ziet hij een bestand vlak voor het wissen nog, dan staat er tot de volgende scan een item zonder bestand in de catalogus. Dat is een spookitem en geen dataverlies; er komt bewust geen advisory lock voor.
9. Audit: een regel `deleteItem` met aanvrager, item, bibliotheek en aantallen, ook bij een onvolledige poging en bij de `read_only`-weigering.

**De zes compatibiliteitsregels (specificatie hoofdstuk 3):** (1) `capabilities.media_delete` is een nieuw optioneel antwoordveld en wordt weggelaten als het uit staat; (2) geen veld hernoemd of verwijderd; (3) bestaande velden en `DELETE /libraries/{id}` houden hun betekenis; (4) geen nieuw verplicht aanvraagveld, de route heeft geen body; (5) een nieuwe route achter een eigen capability; (6) geen enum krijgt een waarde erbij. De drie foutcodes vallen in het bestaande domein `library`, waarvan de codelijst per venster groeit.
**Gevolgen voor het dreigingsmodel:** op een server waar de beheerder dit aanzet kan een overgenomen account met `manage` mediabestanden vernietigen, en een fout in de containmentcontrole zou bestanden buiten de bibliotheek kunnen raken. Een installatie die niets verandert houdt de read-only mount en daarmee de oude garantie. Architectuur hoofdstuk 16.2 en 22 zijn bijgewerkt.
**Restrisico's:** wissen is niet terug te draaien; er is geen prullenbak op schijf. Een bestand dat de scanner niet kende blijft achter. Tussen de controle en het wissen kan een ander proces een pad vervangen; `os.Root` houdt elke stap binnen de root, maar een bestand dat net vervangen werd door een ander gewoon bestand gaat weg. De schrijfmeting gebeurt bij het opstarten: wie een mount daarna omzet naar `:ro` krijgt `remove_failed` per bestand en geen `read_only` vooraf.
**Afgewezen:** (a) altijd aan op een schrijfbare mount, zonder variabele: een vergeten `:ro` zou dan stil een wisfunctie opleveren. (b) Alleen uit de bibliotheek halen: dat was keuze b, en de scan zet de titel er bij de volgende ronde weer in. (c) Ook onbekende bestanden in de map wissen: dan bepaalt de inhoud van een map wat er weggaat en niet de catalogus. (d) Een API-token met bereik `admin` laten wissen: een gelekt token zou dan de bibliotheek kunnen leeghalen.
**Not in this decision:** het scherm in Pleya Web (de webschermen staan in PR #694), een prullenbak of herstel op schijf, verwijderen van losse versies of bestanden binnen een titel.
**Consequences:** nieuwe bestanden `internal/catalog/store_delete.go` en `internal/api/handlers_item_delete.go`; `EmptyTrash` deelt zijn opruimtransactie via `pruneVersions`. Geen migratie. Bewijs: `internal/api/item_delete_test.go`, matrixregel 112, `TestErrorRegisterMatchesTheSpecification`, `scripts/check_protocol.sh`. **Unified impact:** de app biedt verwijderen op Pleya Server alleen aan als `media_delete` waar is; Plex en Jellyfin veranderen niet.

## DEC-213: Een afspeelplan kan op een startpositie beginnen

**Date:** 2026-11-13
**Status:** accepted (opdracht Michel, 13 november 2026: "Laat de server startpositie dan ondersteunen"; het protocolvenster bekrachtigde hij dezelfde dag uitdrukkelijk: "Ja, open het protocolvenster voor de startpositie, de drie servergaten en verwijderen."). Voorheen DEC-XXX (startpositie in het afspeelplan). Het opent een protocolvenster voor precies de drie toevoegingen onder Decision en voor niets anders. Geen merge, NAS-uitrol of release door dit besluit.
**Roadmap:** C-05 / S18.3, met S17 voor het plan. Sluit het gat "HLS hervatten op een later punt" uit [het gapplan](plans/2026-11-01-server-gap/GAPPLAN.md), dat hiervoor een eigen contractbesluit vroeg.
**Context:** Een omzetting begon altijd op nul: `transcode/args.go` gaf ffmpeg geen zoekpositie en de EVENT-afspeellijst groeit vanaf het begin. Wie op 1:10:00 van kwaliteit of audiospoor wisselde, of een omgezette titel hervatte, kreeg 0:00 en kon pas spoelen tot waar al omgezet was. De webspeler ving dat op met `ResumeFloor`, zodat het oude hervatpunt niet werd overschreven, maar de film begon nog steeds vooraan.
**Decision:**

1. `PlaybackPlanRequest` krijgt het optionele `start_position_ms` (geheel getal, minimaal 0): de positie in de titel waar de client wil beginnen. Zonder het veld blijven aanvraag, ffmpeg-argumenten en antwoord byte voor byte gelijk.
2. `capabilities.playback_start_position` zegt dat de server het veld kent. De vlag staat aan als er een omzetter is en ffprobe bij het opstarten gevonden is. De body is gesloten, dus een client stuurt het veld alleen achter deze vlag. Zonder de vlag negeert de server het veld; het antwoord draagt dan geen `start_position_ms` en de stream begint op nul.
3. `PlaybackPlan` krijgt het optionele `start_position_ms`, alleen aanwezig als de aanvraag het veld droeg. De segmenten dragen filmtijd (punt 4), en dit veld is hun eerste tijdstempel: de positie in de titel waar de stream begint. Een speler die de stream naar nul verschuift (hls.js, mpv standaard) meldt `start_position_ms + tijd van de speler` aan `/watch-state`; een speler die de tijdstempels houdt (mpv met `rebase-start-time=no`, zoals de app) meldt zijn eigen tijd, die al de positie in de titel is. De regels van [DEC-049](#dec-049-kijkstatus-heeft-een-eigenaar-met-een-lease-en-causaliteit-loopt-via-base_revision) veranderen niet: `position_ms` blijft de positie in de film.
4. ffmpeg krijgt `-ss <positie>` vóór `-i`, met `-copyts -start_at_zero`. Bij een volledige omzetting knipt ffmpeg op de positie zelf. Zodra een spoor gekopieerd wordt (`remux`, `direct_stream`, of een `transcode` die het geluid kopieert) komt `-noaccurate_seek` erbij en begint alles op het keyframe vóór de positie. Een volledige omzetting begint daardoor hooguit één frame later dan gevraagd: het eerste gedecodeerde frame op of na de positie.
5. De server meet waar de stream begint: ffprobe leest de starttijd uit het initsegment plus het eerste segment, en dat getal gaat in het antwoord. Lukt de meting niet, dan is het plan `502 playback.transcode_failed`.
6. Grenzen. Negatief, of op of voorbij de duur van de gekozen versie: `400 playback.selection_invalid` met `version_id` en `duration_ms` in `details`. In de laatste tien seconden: de start schuift naar tien seconden voor het einde. Een versie zonder bekende duur begrenst niets. Bij `direct_play` dwingt het veld geen omzetting af en meldt het antwoord `0`: de stream is het bestand en de client zoekt zelf.
7. Er komt geen hergebruik van sessies. Een plan met een andere positie is een nieuwe sessie en telt mee voor `PLEYA_SERVER_TRANSCODE_MAX_SESSIONS`; de client stopt de vorige met `DELETE` voordat hij het nieuwe plan vraagt.

**De zes compatibiliteitsregels (specificatie hoofdstuk 3):** (1) het antwoordveld is optioneel en een client die het negeert krijgt het alleen als hij er zelf om vroeg; (2) geen veld hernoemd of verwijderd; (3) `seekable`, `stream_url` en `position_ms` houden hun betekenis; (4) het aanvraagveld is optioneel en afwezig reproduceert het oude gedrag; (5) de body blijft gesloten en het veld zit achter een eigen capability; (6) geen enum krijgt een waarde erbij, en `playback.selection_invalid` bestond al.
**Waarom meten en niet rekenen:** waar het keyframe vóór een positie ligt hangt af van de bron. In de testbron met een keyframe per drie seconden begint een remux vanaf 7,3 s op 6,0 s. Een server die de gevraagde positie terugmeldt zou de kijkstatus in dat geval 1,3 seconde te ver zetten, en bij bronnen met lange GOP's meer.
**Waarom `-copyts`:** zonder die vlag zet ffmpeg de tijden na het zoeken terug op nul. Dan is de werkelijke start niet meer uit de uitvoer te lezen, en het `subtitles`-filter telt ook vanaf nul: een ingebrande regel van 8 tot 11 seconden verschijnt na een start op 7 seconden pas acht seconden later. Met `-copyts` staat hij op filmtijd 8 in beeld (`TestIngebrandeOndertitelVolgtDeFilmtijdNaEenStartpositie`).
**Afgewezen:** (a) `-ss` na `-i`: ffmpeg decodeert dan alles tot de positie, bij 1:10:00 de hele eerste helft van de film. (b) Een aparte seek-route op een lopende sessie: vraagt sessiestatus die de server nu niet heeft, terwijl een nieuw plan hetzelfde bereikt. (c) De gevraagde positie ongemeten terugmelden: zie hierboven. (d) Een positie voorbij het einde stil op nul laten beginnen: een expliciete keuze die niet kan krijgt een fout, zoals bij kwaliteit en audio (DEC-184).
**Not in this decision:** de aansluiting in de webspeler en in de Flutter-app, `seekable` op `true` voor een omzetting, het vervangen van een sessie in één aanvraag, en hardwaredecodering (VAAPI codeert alleen; het decoderen blijft software en `-ss` raakt dat niet).
**Bekende grens:** een bitmapondertitel (PGS, VobSub) die vóór de startpositie begon en erna nog loopt, verschijnt pas bij de volgende regel, omdat ffmpeg het pakket ervoor niet leest. Spelers krijgen segmenten waarvan de tijden niet op nul beginnen. Dat is bij live-HLS gebruikelijk, maar het is nog niet in hls.js, AVPlayer of mpv gezien.
**Consequences:** `transcode.Options` krijgt `FFprobePath` en `transcode.Session` krijgt `StartMs`. Geen migratie. Bewijs: `TestZonderStartpositieZijnDeArgumentenByteVoorByteGelijk`, `TestStartpositieStaatVoorDeInvoerEnVolgtDeModus`, `TestOmzettingBegintOpDeStartpositie` (echte ffmpeg, drie modi), `TestIngebrandeOndertitelVolgtDeFilmtijdNaEenStartpositie`, `internal/api/playback_start_test.go` en `scripts/check_protocol.sh`. **Unified impact:** geen; Plex, Jellyfin en Emby regelen hun startpositie zelf.

## DEC-214: Alle films en Alle series halen nieuwe titels op bij het openen

**Date:** 2026-12-04
**Status:** accepted (Michel, 4 december 2026: koos "tweede oorzaak fixen volgens het voorstel", met de afwijking van DEC-069 erbij genoemd).
**Roadmap:** A-06.
**Context:** Melding 4 december 2026: nieuwe films staan op Home maar niet in Alle films of Alle series. Drie oorzaken, alle drie in de code nagelopen:

1. De catalogus houdt zijn merge de hele profielsessie vast en laadde die maar één keer. Met de lokale index uit (de standaard, en zo staat hij bij Michel) kwam een nieuwe titel pas na een herstart of pull-to-refresh. Een Apple TV draait dagen door.
2. Met de lokale index aan las de catalogus uit een index die een recent gescande bibliotheek pas na een uur opnieuw scande. Het tweede signaal, een verschoven `updatedAt` van de bibliotheek, verandert bij Plex, Jellyfin en Pleya Server niet als er een titel bijkomt.
3. Een verversing die de zichtbare kaarten vasthoudt zette een nieuwe titel achteraan de geladen lijst, ook als hij volgens de sortering bovenaan hoort. Op Apple TV staat hij dan na honderd titels.

**Decision:**

1. Een scherm dat Alle films of Alle series opent met de query die al loopt, vraagt `UnifiedCatalogProvider.refreshIfStale`. Een andere query (een "Alle N"-filter van Home of een gewijzigde opgeslagen filter) laadt toch al opnieuw en slaat deze stap over. Is de merge ouder dan `kHomeRefreshOnReturn` (twee minuten, dezelfde drempel als Home bij terugkeer), dan laadt hij stil opnieuw: de zichtbare kaarten blijven, alleen dat deel wordt opnieuw gevraagd. Het scherm wacht daar hooguit drie seconden op voordat het raster verschijnt.
2. Kwam daarbij, of eerder op de achtergrond, een titel binnen die tussen de zichtbare kaarten hoort, dan publiceert `applyPendingOrder` bij het openen de volgorde die de merge al heeft. Geen extra aanvraag. Hetzelfde gebeurt als een titel een nieuwe sleutel kreeg of een groep is gesplitst, want ook dan staat er een kaart op een andere plek. Faalde een bibliotheek in die ronde terwijl er kaarten van die bibliotheek in beeld staan, dan wacht de nieuwe volgorde tot een volgende opening, zodat die kaarten niet verdwijnen. Een bibliotheek zonder kaart in beeld, zoals een server die offline blijft, houdt de volgorde niet tegen en breekt ook het herladen van het zichtbare deel niet af, zodat publiceren geen kaart weghaalt. Van welke bibliotheek een kaart komt weet de merge zelf (`UnifiedCatalogService.libraryOf`), want niet elke backend zet die op het item. Op Apple TV vervalt dan de onthouden plek (kaart en scrolpositie) en opent de pagina bovenaan; zonder nieuwe titel blijft de plek zoals DEC-069 en hoofdstuk 7.6 vragen.
3. Terwijl de pagina open staat verandert de volgorde niet: geen kaart schuift onder de afstandsbediening.
4. De lokale index vraagt bij elke synchronisatie per bibliotheek de nieuwst toegevoegde titel op (één item per soort, gesorteerd op `addedAt`). Ontbreekt die in de index, dan wordt de bibliotheek meteen gescand in plaats van na het uur. Pas een scan die is opgeslagen (ook gedeeltelijk) legt de nieuwste titel vast als behandeld; wordt de scan onderbroken of faalt hij, dan scant de volgende trigger opnieuw. Een titel die een scan niet kan opslaan telt daarna niet opnieuw als nieuw. Bij Plex stelt de probe dezelfde vraag als de scan, zonder collecties. Lokale mappen doen niet mee: die hebben geen goedkope nieuwste-eerst-vraag.

**Afwijking van DEC-069:** de onthouden plek in de complete catalogus geldt niet meer als er sinds het vorige bezoek een titel tussen de zichtbare kaarten is gekomen of verschoven. De regel dat een geneste route geen herlaadbeurt kost geldt binnen de twee minuten nog steeds; daarna kost het openen één stille herlaadbeurt van het zichtbare deel, zoals Home.
**Afgewezen:** (a) de volgorde meteen toepassen zodra een verversing klaar is: dat verplaatst kaarten terwijl de kijker erin staat. (b) Bij het openen altijd volledig herladen met skeleton: kost bij elke terugkeer alle pagina's en de plek. (c) Een timer zolang de pagina open staat: hetzelfde probleem als (a).
**Consequences:** nieuwe deelbestand `lib/providers/unified_catalog_provider/visible_order.dart` (de bestaande ordeningslogica, verplaatst). Bewijs: `test/providers/unified_catalog_provider_restart_test.dart`, `test/providers/local_library_provider_test.dart`, `test/screens/tv/tv_destination_restoration_test.dart` en Verify-scenario `ios.catalog.recently-added-refresh`. Geen tvOS-simulatorbewijs: op de bouwmachine is geen tvOS-runtime geïnstalleerd.

## DEC-215: Een seizoensnummer geldt alleen bij dezelfde indeling

**Date:** 2026-12-14
**Status:** accepted (Michel, 14 december 2026, plan goedgekeurd). Aangevuld door DEC-220 (Een aflevering koppelt op haar eigen bewijs, het nummer is de terugval), dat punt 3, eerste zin, en punt 5 vervangt.
**Roadmap:** A-07.
**Context:** Plex kan sinds 10 december 2026 series die bij TMDB gesplitst zijn als seizoenen van één serie tonen ([aankondiging](https://forums.plex.tv/t/new-options-for-matching-shows-split-across-multiple-tmdb-shows/947110)). Jellyfin en Emby kunnen dezelfde afleveringen als losse serie met seizoen 1 hebben. `UnifiedCopyProof` noemt twee series al dezelfde bij één gedeeld tmdb-, tvdb- of imdb-nummer, en besluit 2 van DEC-205 (Eén titel over servers heen) koppelt daarna alleen op seizoen- en afleveringsnummer. Welke nummers Plex de samengevoegde serie geeft staat niet in de aankondiging. Het probleem is in de code gevonden en met tests nagebouwd, niet op een echte server gezien.
**Decision:**

1. Twee bronnen zijn anders genummerd als in minstens één gewoon seizoen meer dan de helft van de afleveringen met een datum op beide bronnen meer dan 90 dagen uit elkaar ligt. Is er geen nummer met aan beide kanten een datum, dan zijn ze anders genummerd als hetzelfde afleveringsnummer in verschillende seizoenen op dezelfde dag is uitgezonden (hooguit een dag verschil). Seizoen 0 telt niet mee.
2. Een bron die anders nummert dan de bron van de aflevering doet niet mee bij afspelen, de volgende en vorige aflevering, waar de serie verdergaat, en kijkstatus.
3. Een aflevering krijgt alleen kijkstatus als ook zijn eigen datum niet afwijkt. Voor een seizoen of serie moeten beide afleveringslijsten gelezen zijn; anders wordt de kopie niet gemarkeerd en meldt het contextmenu op tv dat de markering onvolledig is.
4. Ontbreken datums, dan geldt het nummer zoals voorheen.
5. Verder kijken en zoeken zetten twee afleveringen met ver uiteenlopende datums niet op één kaart, tenzij ze dezelfde `plex://`-guid hebben. Alleen de afwijkende bron gaat van de kaart af.

**Afgewezen:** (a) afleveringen omnummeren tussen indelingen: dat vraagt een koppeling per aflevering en is een aparte functie. (b) Titels vergelijken: die verschillen per taal.
**Consequences:** Menendez S1 A1 op Jellyfin en S2 A1 op Plex delen geen kijkstatus. Pleya Server levert de app geen uitzenddatum, dus een afwijkende indeling daar blijft onopgemerkt. Verder kijken toont per serie nog steeds één kaart (DEC-195), dan die van de laatst bekeken aflevering. Is een van beide servers niet te lezen, dan wordt een seizoen daar niet meer later alsnog gemarkeerd. **Unified impact:** gedeelde eigenaar is `SourceEpisodes.numberedLike`, voor alle platforms. Bewijs: `test/services/unified_catalog/unified_season_numbering_test.dart`, `test/services/unified_grouping_service_test.dart` en `test/services/watch_actions_test.dart`.

<a id="dec-xxx-een-aflevering-koppelt-op-haar-eigen-bewijs-het-nummer-is-de-terugval"></a>

## DEC-220: Een aflevering koppelt op haar eigen bewijs, het nummer is de terugval

**Date:** 2026-12-22
**Status:** voorgesteld; gebouwd binnen Michels opdracht van 22 december, wacht op zijn bevestiging. Vult [DEC-215](#dec-215-een-seizoensnummer-geldt-alleen-bij-dezelfde-indeling) aan; vervangt daar punt 3, eerste zin, en punt 5.
**Roadmap:** A-07, onder A-26 (koppelingen).
**Context:** DEC-215 vergelijkt hele seizoenen op datums die meer dan 90 dagen uit elkaar liggen. Binnen een seizoen dat op het oog gelijk is, bleef het nummer beslissen. Met tests nagebouwd: dvd- tegenover uitzendvolgorde, een nummering die één aflevering verschoven is, een seizoen dat op één dag uitkwam, Specials, en twee afleveringen in één bestand. Kijkstatus, positie en afspelen kwamen daar bij een andere aflevering terecht. Een markering op een seizoen raakte op de andere server ook afleveringen die de eigen server niet heeft. Niet op een echte server gezien.
**Decision:**

1. `matchEpisodes` beslist of twee rijen één aflevering zijn: gelijk, anders of onbekend. Eerst een gelijke `plex://episode/`-guid, dan de tmdb-, tvdb- en imdb-nummers van de aflevering zelf, elk alleen met hetzelfde soort vergeleken, dan datums die meer dan 90 dagen uit elkaar liggen.
2. Een nummer telt alleen als het op de aflevering zelf stond. Het nummer van de serie telt nooit, ook niet als een server het op zijn afleveringen zet: een nummer dat binnen één lijst op meer afleveringen staat, valt weg.
3. Spreken twee nummers elkaar tegen (tmdb gelijk, imdb anders), dan is dat geen bewijs en beslissen de datums, daarna het nummer. Eén van de databases heeft een fout en niets zegt welke. "Gelijk" kiezen kan status op een andere aflevering zetten, "anders" kiezen kost een goede koppeling bij elke losse databasefout.
4. Zijn de afleveringslijsten bekend, dan bewijzen die ook een verschuiving. Staat een van de twee met haar eigen nummer op de andere server onder een ander afleveringsnummer, dan zijn het verschillende afleveringen, wat de datums ook zeggen. Hetzelfde geldt voor een datumtreffer onder een ander nummer, als de datums van de twee meer dan een dag verschillen. Heeft een van de twee geen datum, dan telt die treffer alleen in een seizoen dat elders al bewezen verschoven is.
5. *Anders*: die bron doet voor die aflevering niet mee bij afspelen, volgende en vorige, positie en kijkstatus, en krijgt in Verder kijken een eigen kaart. De titel blijft staan en speelt van een bron die de aflevering wel heeft. *Onbekend*: het nummer geldt zoals in DEC-215 punt 4, behalve bij een Special: die wisselt bij afspelen alleen van server als bewezen is dat het dezelfde is. Kopieën die onderling bewezen verschillen krijgen niet dezelfde positie of markering. Eén markering of één afgespeelde positie houdt één groep bij, over alle wegen die zij gaat: de bekende titel, de titel die daarna wordt opgezocht, en elke server in het contextmenu op tv. Wie er al in zit blijft; wat daarmee in tegenspraak is valt af. Binnen één ronde gaat een bewezen kopie voor, daarna telt de bronvolgorde. Afspelen en markeren kiezen elk hun eigen groep en kunnen dus een andere bron nemen, want niet elke bron doet bij beide mee.
6. Een markering (gezien of ongezien) op een seizoen of serie raakt op de andere server alleen de afleveringen die beide in dat seizoen hebben. Zijn dat ze allemaal, dan blijft het één markering op het seizoen. Een rij zonder afleveringsnummer telt daarbij mee, en een lege of mislukte lijst bewijst nooit dat alles gedeeld is: dan gaat er niets heen. Anders gaat elke aflevering apart, met haar eigen rij in de wachtrij als zij mislukt; de rest gaat door en het contextmenu op tv meldt dat niet alles gelukt is. Een nieuwere markering van de kijker wint: op een aflevering voor die aflevering, op het seizoen of de serie voor de rest van de ronde, ook op de servers die nog moeten. In het contextmenu op tv geldt dat vanaf de markering op de eerste server. Grens: komt de nieuwere markering voordat de oudere op de andere server geschreven is, of duurt haar opzoeking langer dan het schrijven van de oudere, dan kan de oudere op de andere server toch winnen (COMPAT-1222-OVERLAP). Verder kijken wordt per server één keer per seizoen ververst, na de laatste.
7. Een bestand met meer afleveringen op Jellyfin of Emby (`IndexNumberEnd`) telt voor al zijn nummers: daarna komt de aflevering erna.

**Afgewezen:** (a) omnummeren tussen seizoenen (Plex seizoen 2 naar Jellyfin seizoen 1), zoals in DEC-215. (b) Titels vergelijken, zoals in DEC-215. (c) Weigeren bij onbekend bewijs: dat zou gewone series zonder nummers en datums ontkoppelen.
**Consequences:** Plex krijgt bij de afleveringslijst `includeGuids=1` mee, dus geen extra aanvraag. Of een echte Plex-server dat op `/grandchildren` honoreert is niet bewezen; laat hij de nummers weg, dan beslissen datum en nummer. Het contextmenu op tv leest de afleveringslijsten van beide servers als twee losse afleveringen zelf geen uitsluitsel geven. **Grenzen, bewust zo:** (a) Zonder nummers en datums geldt het nummer: een extra aflevering vooraan, een andere volgorde, of een seizoen dat op één dag uitkwam zonder nummers blijft onopgemerkt. (b) Bij een dagelijkse serie zonder nummers geldt een dag verschil als tijdzone, dus een verschuiving van één aflevering ook. (c) Twee servers met dezelfde volgorde maar een andere datumbron (alles op dag één tegenover wekelijks, of een week verschoven), zonder nummers, lijken op een verschoven nummering: die afleveringen koppelen niet. Dat kost een koppeling, geen verkeerde stand. (d) Telt de ene server door en de andere per seizoen, zonder nummers, dan kan na de laatste aflevering van de een een eerdere van de ander volgen. (e) Staat een aflevering twee keer op de andere server en heeft dat seizoen ook een extra aflevering, dan krijgt de dubbele daar geen markering. (f) Een losse kaart op tv vergelijkt eerst alleen de twee rijen: zet een server het serienummer op elke aflevering, dan kan die markering daar uitblijven. Open: COMPAT-1222 in `docs/tvos-fysieke-correctieronde.md`. **Unified impact:** gedeelde eigenaars zijn `matchEpisodes` en `SourceEpisodes`, voor alle platforms en alle backends. Bewijs: `test/services/unified_catalog/unified_episode_match_test.dart`, `test/services/watch_actions_test.dart` en `test/services/plex_library_details_test.dart`.

<a id="dec-xxx-hetzelfde-bestand-is-dezelfde-aflevering-op-speelduur-alleen-wordt-niets-beslist"></a>

## DEC-221: Hetzelfde bestand is dezelfde aflevering; op speelduur alleen wordt niets beslist

**Date:** 2026-12-22
**Status:** voorgesteld; gebouwd binnen Michels opdracht van 22 december ("zorg voor een bewezen methode en bouw"), na twee reviewrondes versmald tot wat hieronder staat. Niet op een echte server gemeten. Vult DEC-220 (Een aflevering koppelt op haar eigen bewijs, het nummer is de terugval) aan en vervangt daar niets.
**Roadmap:** A-07, onder A-26 (koppelingen).
**Context:** Het besluit hierboven laat een paar "onbekend" als geen van beide rijen een eigen nummer of een sprekende datum heeft; dan geldt het afleveringsnummer. De opdracht was daar bewijs bij te vinden uit wat elke server in de afleveringslijst al meestuurt. Uit de code gelezen: Plex de speelduur in ms en per bestand grootte en duur; Jellyfin en Emby de speelduur (ticks, afgekapt op ms) en per bron de grootte; Pleya Server de speelduur van het item en van elke versie, geen grootte, geen bestandsnaam of pad; de lokale map alleen de grootte, geen duur. Plex stuurt de eigen nummers al mee (gemeten, 563 van 563 afleveringen, PR #769).
**Eis:** tegenover het nummer alleen mag geen goede markering van een aflevering of seizoen verdwijnen en geen foute bijkomen. Waar dat niet te garanderen is, verandert er niets.
**Decision:**

1. *Hetzelfde bestand* is dezelfde aflevering: de grootte gelijk tot op de byte en de speelduur hooguit een seconde uit elkaar. De grootte draagt het bewijs; de seconde is er omdat servers een duur elk op hun eigen manier afronden. Alleen als beide afleveringslijsten gelezen zijn en die grootte in elke lijst op precies één rij staat: Plex toont één bestand met twee afleveringen als twee rijen (echt gezien), en dan wijst het bestand geen van beide aan.
2. De regel maakt alleen van "onbekend" "gelijk". Hij zegt nooit "anders" en verandert geen uitkomst op nummer of datum. Over drie servers gaat een kopie die op nummer of datum bewezen is voor een kopie die hetzelfde bestand is, en die voor een onbekende.
3. Op speelduur alleen wordt niets beslist, ook niet op een exacte duur die in beide lijsten uniek is. Series met een vaste lengte herhalen een duur tot op de milliseconde, en "uniek" zegt niets als de server de echte tegenhanger niet heeft.

**Wat dit oplevert:** weinig, en dat is de eerlijke uitkomst. Bij een gewone aflevering koppelde het nummer al; daar verandert alleen de volgorde binnen een groep van drie servers. Bij een Special, waar het nummer zelf niet koppelt, kan dezelfde Special nu van server wisselen en meedoen in de volgorde en bij een markering, als beide servers hetzelfde bestand hebben. Dat kan tussen Plex, Jellyfin en Emby, en sinds 23 december 2026 ook met een Pleya Server die `Version.size_bytes` stuurt (specificatie 9.4c, alleen een versie van één bestand). Voor een oudere Pleya Server (geen grootte) en de lokale map (geen duur) verandert er niets.
**Afgewezen na bouwen en meten: de afdruk van een seizoen.** Gebouwd in `76ce42f7d` en `21885b82f` (branch `claude/aflevering-afdruk`): de speelduren van een seizoen op twee servers naast elkaar, een uitspraak alleen voor afleveringen die op beide servers alleen staan binnen 6 seconden en binnen 2 seconden passen. In een eigen simulatie (72.800 verzonnen seizoenen, 888.407 paren) noemde hij 0 paren onterecht anders en 23 onterecht gelijk, maar die simulatie mat alleen het oordeel over één nummer. De reviewer mat de markering van een seizoen tegenover het gedrag van `main` en vond drie achteruitgangen: (a) een verschoven aflevering met een bijna even lange buur verloor haar markering, in 1 tot 55% van de verschoven seizoenen naar gelang de spreiding; (b) twee servers met elk een ander deel van een seizoen kregen bij drie toevallige passingen een markering op niet-gekeken afleveringen, in ongeveer 1% van zulke seizoenen; (c) over drie servers kon een op nummer bewezen kopie haar seizoensmarkering verliezen. "Gelijk" bevestigen op hetzelfde nummer bleef over, maar dat doet het nummer al en het was in 0,2 tot 0,8% van de seizoenen met een afwijkend nummer fout. De eis hierboven is met speelduur alleen niet te halen zonder steeds meer uitzonderingsregels, dus de afdruk is geschrapt, niet uitgezet.
**Wat wel zou helpen:** Pleya Server stuurt in de afleveringslijst geen eigen nummers, geen datum en geen grootte. Elk van die drie maakt de bestaande regels daar bruikbaar; de eigen nummers het meest. Dat is een protocolwijziging en hoort in het plan voor Pleya Server, niet hier.
**Consequences:** Geen extra netwerkverzoek en geen protocolwijziging. **Grenzen, bewust zo:** (a) Een versie die uit meer bestanden bestaat doet niet mee. (b) Verder kijken en zoeken groeperen op de twee rijen zonder lijsten en gebruiken de regel niet. (c) Twee verschillende afleveringen met dezelfde grootte op de byte, elk maar één keer in hun lijst, en een duur binnen een seconde zouden gelijk heten; niet gezien en niet te verwachten, maar niet gemeten op echte servers. (d) Of Plex en Jellyfin voor één bestand dezelfde grootte melden is niet gemeten. **Unified impact:** gedeelde eigenaars zijn `SourceEpisodes.match` en `SourceEpisodes.matchOnProof`, voor alle platforms; geen UI. Bewijs: `test/services/unified_catalog/unified_episode_file_test.dart` en `unified_episode_file_group_test.dart`, per regel een negatieve controle, en daarin de acceptatietest: 1.500 verzonnen seizoenen op drie servers (extra aflevering vooraan, dvd-volgorde, halve seizoenen, geschud, Specials, een bestand op twee rijen), met vaste seed, die de markering van een seizoen en de volgorde vergelijkt met dezelfde lijsten zonder groottes (het gedrag van `main`) en met de waarheid: 0 goede markeringen verloren, 0 foute erbij.

## DEC-204: Een verloren refresh-antwoord is te herhalen met een pogingskenmerk, ook buiten het respijt

Voorheen DEC-XXX (refresh-pogingskenmerk) in broncommentaar en contractmetadata.

**Date:** 2026-12-20
**Status:** aanvaard op 21 december 2026 toen Michel uitdrukkelijk akkoord gaf voor de merge van [PR #724](https://github.com/michelknoop21/pleya/pull/724). Het protocolvenster geldt alleen voor het refresh-pogingskenmerk. Test en productie zijn daarna op afzonderlijk akkoord bijgewerkt.
**Roadmap:** C-05. Scherpt [DEC-117](#dec-117-refreshtokenrotatie-krijgt-een-respijtvenster-voor-een-verloren-antwoord) aan en laat [DEC-123](#dec-123-sid-loopt-door-de-volledige-authketen-sessie-intrekking-wordt-device-scoped) en [DEC-191](#dec-191-reviewronde-op-het-ondertitelvenster-de-refreshketen-en-herordenen) staan zoals ze zijn.
**Context:** Michel moet op Apple TV en iPhone telkens opnieuw inloggen bij Pleya Server. Het refreshtoken roteert bij elk gebruik (`internal/auth/refresh_rotation.go`). Raakt het antwoord op een verversing kwijt, doordat het toestel in slaap valt of de tunnel wegvalt, dan houdt de client het oude token. DEC-117 bedient die herhaling binnen twee minuten. Een Apple TV die een uur later wakker wordt, valt daarbuiten: het oude token is dan hergebruik en de hele sessie gaat eruit, terwijl alleen de eigenaar iets aanbood. Of dit de oorzaak is op Michels toestellen is niet gemeten: de server logde bij hergebruik geen sessie en bij een verlopen of onbekend token helemaal niets. Dat gat dicht dit besluit ook.
**Waarom een bewijs en geen langer venster:** binnen een tijdvenster is wie het oude token heeft niet van de eigenaar te onderscheiden. Een venster van een dag om een slapend toestel te redden geeft een dief met een onderschept oud token dezelfde dag. Een kenmerk dat alleen de client kent maakt het onderscheid wel: wie alleen het oude token heeft, wint niets.
**Decision:**

1. `RefreshRequest` krijgt het optionele `attempt_id`: 22 tot en met 128 tekens, `^[A-Za-z0-9_-]+$`, dus minstens 128 bits. Alleen in tokenmodus. Met `credential_mode: cookie` of `cookie_upgrade` weigert de server met `auth.token_invalid` en verandert hij niets; een waarde buiten de vorm wordt op dezelfde manier geweigerd, vóór de limiter en de rotatie. Pleya Web (cookiemodus) verandert niet.
2. `capabilities.refresh_attempt` zegt dat de server het veld kent. De body is gesloten, dus een client stuurt het veld alleen achter deze vlag. Geen nieuwe foutcode, geen nieuwe route, geen wijziging aan `TokenPair`.
3. Migratie `0038` voegt `auth_refresh_tokens.rotation_attempt_hash` toe. Een gewone rotatie zet daar, in dezelfde transactie, de hash van het kenmerk op het token dat week (SHA-256 met het voorvoegsel `pleya-refresh-attempt-v1`, zodat de hash niets zegt over `token_hash`). Zonder kenmerk blijft de kolom leeg. Het kenmerk zelf wordt nergens bewaard of gelogd.
4. Een al geroteerd token binnen het respijt volgt DEC-117 en DEC-191, met of zonder kenmerk. Het respijt gaat voor.
5. Buiten het respijt krijgt de aanvrager een verse rotatie als alle vijf kloppen: de aanvraag draagt een kenmerk; het token heeft een bewaarde hash; die twee zijn gelijk (`subtle.ConstantTimeCompare`); de sessie is niet ingetrokken; het aangeboden token is zelf niet voorbij zijn `expires_at`. Daarna beslist het bestaande `replayLostRotation`: is de opvolger aangeboden, ingetrokken of doorgeroteerd, dan is het hergebruik en gaat de sessie eruit, kenmerk of niet.
6. Faalt een van de vijf, dan is de uitkomst exact die van vóór dit besluit. Er is geen pad waarlangs een aanvraag zonder kenmerk iets anders krijgt dan vroeger.
7. De opvolger die voor een herhaling op het kenmerk wijkt, krijgt geen `superseded_at` en geen wijzer. Dat is strenger dan binnen het respijt, en met opzet: zie "DEC-191 in combinatie".
8. De hash blijft op het oude token staan. Raakt het antwoord op de herhaling ook kwijt, dan kan dezelfde poging nog eens. Een herhaling zet geen hash op het token dat zij uitgeeft of laat wijken.
9. Elke uitkomst van een refresh die geen gewone rotatie is krijgt één logregel met `session` en een vaste `reason`: `replayed_grace`, `replayed_attempt`, `reused`, `expired`, `unknown`, `session_revoked`, `rate_limited`, `write_limited`. Een gewone rotatie logt niets extra's. Geen token, geen hash en geen kenmerk in het log.

**DEC-191 in combinatie:** DEC-191 geeft een opvolger die door een herhaling vervangen werd één eigen herhaling, omdat twee tabbladen hun antwoorden in omgekeerde volgorde kunnen ontvangen. Zou een herhaling op het kenmerk die markering ook uitdelen, dan maakt elke aanbieding van oud token plus kenmerk een reserve met een gratis herhaling, de hele resterende looptijd van het oude token lang en niet twee minuten. Een houder van token en kenmerk kon zo een voorraad aanleggen en naast het slachtoffer blijven roteren. Daarom wijkt de opvolger op dit pad zonder markering: hij is definitief vervallen en zijn aanbieding is hergebruik. De prijs is dat een client die na een herhaling toch het antwoord van zijn eerdere, opgegeven aanvraag overneemt, bij zijn volgende verversing uitlogt. Dat is een eis aan de client (één verversing tegelijk, een opgegeven antwoord negeren) en staat normatief in hoofdstuk 17d.6 van de specificatie. Binnen het respijt blijft DEC-191 gelden zoals het er staat.
**Dreigingsanalyse:**

- *Dief met alleen het oude token* (uit een log of dump waar het kenmerk niet in staat): geen kenmerk, dus punt 6. Na twee minuten is zijn aanbieding hergebruik en gaat de sessie eruit, zoals altijd. Hij wint niets ten opzichte van vandaag.
- *Dief met een verkeerd of geraden kenmerk:* de vergelijking faalt, punt 6. Het kenmerk heeft minstens 128 bits en de eerste verkeerde poging buiten het respijt trekt de sessie in, dus raden levert één poging op.
- *Dief met oud token én kenmerk, het slachtoffer houdt de ongebruikte opvolger* (hij zag de aanvraag, niet het antwoord): begint de dief, dan krijgt hij een paar en is de opvolger van het slachtoffer dood; de eerstvolgende verversing van het slachtoffer is hergebruik en sluit de sessie. Begint het slachtoffer, dan is de opvolger gebruikt en is de aanbieding van de dief hergebruik. In beide volgordes is de tweede beurt de laatste, dezelfde grens als `TestTwoHoldersTakingTurnsEndInRevocation`. Nieuw ten opzichte van vandaag: de dief heeft hiervoor de resterende looptijd van het oude token in plaats van twee minuten, mits het slachtoffer zijn opvolger nog niet gebruikte. Dat venster sluit bij de eerste verversing van het slachtoffer, normaal binnen de looptijd van één accesstoken.
- *Dief en slachtoffer houden allebei oud token en kenmerk* (het antwoord ging echt verloren en de dief zag de aanvraag): hun aanbiedingen zijn voor de server gelijk, dus elk krijgt een paar en elk paar laat het vorige wijken. Het eindigt zodra een van de twee een token aanbiedt dat de ander liet wijken, en uiterlijk bij de tweede aanbieding van het slachtoffer. Blijft het slachtoffer weg, dan houdt de dief de sessie tot het slachtoffer terugkomt; dat is dezelfde stand als bij elk gestolen levend refreshtoken, en de terugkeer van het slachtoffer trekt de sessie in.
- *Ingetrokken sessie* (afmelden, `DELETE /sessions/{id}`, rotatie van de ondertekensleutel): de sessiecontrole staat vóór de herhaling en leunt niet op de stand van de opvolger. Geen nieuw token.
- *Looptijd rekken:* een verlopen oud token wordt niet herhaald, ook niet als de opvolger nog weken geldig is. Het kenmerk koopt geen dag.
- *Databasedump:* levert hashes op van token en kenmerk, geen van beide te gebruiken.
- *Rijen schrijven:* een herhaling op het kenmerk vraagt dezelfde schrijfgrens per account als elke herhaling (120 achter elkaar, daarna twee per seconde).

**De zes compatibiliteitsregels (specificatie hoofdstuk 3):** (1) `capabilities.refresh_attempt` is een optioneel antwoordveld met default `false`; (2) niets hernoemd of verwijderd; (3) `refresh_token`, `credential_mode` en `auth.refresh_token_reused` houden hun betekenis, en een aanvraag zonder het veld krijgt de oude uitkomst; (4) het aanvraagveld is optioneel en afwezig reproduceert het oude gedrag; (5) de body blijft gesloten en het veld zit achter een eigen capability; (6) geen enumwaarde, foutcode of route erbij.
**Afgewezen:** (a) het respijt verlengen: helpt de dief evenveel, zie boven. (b) Niet meer roteren, of een token dat meerdere keren geldig blijft: haalt de hergebruikdetectie van DEC-123 weg. (c) De opvolger bewaren en opnieuw uitgeven: de server bewaart alleen hashes (DEC-117), en dat blijft zo. (d) Het kenmerk afleiden uit toestel-id of sessie: die zijn niet geheim. (e) De DEC-191-markering ook op dit pad: zie "DEC-191 in combinatie". (f) Het veld ook in cookiemodus: een browser heeft geen plek voor een tweede geheim buiten bereik van script, en de cookie heeft dit probleem in de praktijk niet laten zien.
**Not in this decision:** de Flutter-client (kenmerk maken, bewaren naast het token, herhalen, de vlag lezen) is afzonderlijk uitgewerkt binnen dezelfde PR en beschikbaar vanaf build 471. Ook niet: een herhaling van een token dat zelf via DEC-191 roteerde (die rotatie bewaart geen kenmerk), en alles wat een aanvraag tegenhoudt vóór zij de server bereikt.
**Consequences:** `auth.Store` krijgt `RotateRefreshTokenWith` met `RefreshRotation` en `RefreshResult`; `RotateRefreshToken` en `RotateRefreshTokenGated` houden hun vorm en hun gedrag. Migratie `0038`, alleen een nullable kolom. De logregels maken voor het eerst zichtbaar welk toestel waarom zijn sessie verliest; dat is ook de meting die nog ontbreekt voor Michels eigen toestellen. Op de NAS-testinstance en productie is migratie `0038` toegepast en meldt `/pleya/v1/info` `capabilities.refresh_attempt: true`. De client is beschikbaar in interne TestFlight 2.8.1 (471) voor iOS en tvOS. De fysieke slaaptest blijft open. Lokaal bewijs op Postgres 16; CI draait de gepinde versie. Bewijs: `pleya_server/internal/auth/refresh_attempt_test.go`, `pleya_server/internal/api/refresh_attempt_test.go`, matrixregel 113, `scripts/check_protocol.py` en [het rapport](reports/2026-12-20-refresh-pogingskenmerk.md). **Unified impact:** geen; dit is de sessie van één Pleya Server-verbinding, Plex en Jellyfin hebben hun eigen tokens.

## DEC-216: Plex blijft naast Pleya Server draaien

**Date:** 2026-12-21
**Status:** accepted voor de richting (Michel, 21 december 2026, antwoord "Plex gaat niet uit" op de vraag wat er met de kijkgeschiedenis gebeurt bij de Plex-vervangingsgate). De gevolgen hieronder zijn voorgesteld en worden bekrachtigd of gecorrigeerd met de merge van deze PR. Voorheen DEC-XXX (Plex blijft).
**Roadmap:** C-05. Raakt S15.5, S15.9, P8 en PS-12 in `docs/PLEYA-SERVER-MASTERLIST.md`.
**Context:** De masterlijst plande na E6 een Plex Replacement Readiness Gate (S15.5, P8) en vroeg Michel sinds oktober te kiezen of de kijkgeschiedenis van het huishouden uit Plex wordt gemigreerd of dat Pleya Server leeg begint (S15.9). Die vraag ging uit van een moment waarop Plex uitgaat.
**Decision:**

1. Plex gaat in Michels eigen huishouden niet uit. Pleya Server draait daar naast Plex tot Michel anders besluit; er is geen productie-switch van Plex naar Pleya Server gepland.
2. S15.9 is hiermee beantwoord: zonder uitzetten is er geen kijkgeschiedenis die verloren gaat, dus een migratie is geen voorwaarde voor iets. PS-12 blijft een losse keuzefase die Michel apart kan vrijgeven.
3. S15.5 en P8 blijven staan als bewijs dat Pleya Server de keten zelf aankan op de testinstance, maar zijn geen stap naar uitzetten. Dit besluit schrapt geen regel; schrappen of herdefiniëren is een aparte wijziging met een eigen besluit.
4. Het productdoel verandert niet. De architectuurbaseline (`docs/pleya-server-architecture.md`) houdt als einddoel dat een gebruiker Plex kan uitschakelen, en de Plex-off gate in `docs/ROADMAP.md`, `docs/agents/server.md` en `docs/PLEYA-SERVER-REPLACEMENT-MATRIX.md` houdt zijn naam en zijn maatstaf. Dit besluit gaat over het eigen huishouden, niet over wat Pleya Server moet kunnen.

**Gevolgen:** het eerstvolgende werk aan Pleya Server is het afronden van de bezige regels in de masterlijst (plan van 21 december 2026, restlijst in `docs/qa/2026-12-21-server-restlijst.md`). Er start geen nieuwe fase door dit besluit.

<a id="dec-xxx-mandaat-zelfstandig-afronden"></a>
<a id="dec-xxx-mandaat-om-pleya-zelfstandig-af-te-ronden"></a>

## DEC-222: Mandaat om Pleya zelfstandig af te ronden

**Date:** 2026-12-21
**Status:** accepted (Michel, 21 december 2026, zijn antwoorden op vier vragen en zijn akkoord op het plan "Pleya afronden zonder tussenkomst van Michel"). Voorheen DEC-XXX (mandaat om Pleya zelfstandig af te ronden).
**Roadmap:** regie; raakt elk open werkpakket van het [plan Pleya afmaken](plans/2026-12-21-pleya-afmaken/PLAN.md).
**Context:** bijna elke stap van het afmaakplan wachtte op een los akkoord van Michel: een merge, een protocolvenster, een besluit uit de besluitenlijst, een uitrol. Michel wil dat het werk doorloopt zonder dat hij er steeds tussen moet.
**Decision:**

1. **Mergen.** De agent die het afmaakplan uitvoert merget zijn eigen PR's zodra de verplichte checks op de exacte head groen zijn en een onafhankelijke review akkoord is (Michel: "Alles na review en groen"). Een security-branch (authenticatie, rechten, credentials, betalingen, datamigraties) eerst na zijn eigen aanvalsgerichte review en de scoped re-review van de fixes. Nooit met `--admin`. Michel krijgt per bundel een verslag achteraf.
2. **Protocolvensters.** Het venster voor G1 is open, begrensd tot het [contractvoorstel](pleya-server-mcp-g1-contract-proposal.md). Voor elk volgend venster schrijft de agent een voorstel en laat het aanvalsgericht reviewen; is de review akkoord en voegt het voorstel alleen toe (de zes compatibiliteitsregels, niets hernoemd, verwijderd of van betekenis veranderd), dan geldt het venster als door Michel geopend (Michel: "Venster per goedgekeurd voorstel"). Een voorstel dat iets breekt, verwijdert of van betekenis verandert gaat naar Michel. G1 zelf bevat een bewuste uitzondering op de compatibiliteitsregels (de weigeringen voor API-tokens, contractvoorstel hoofdstuk 9); Michel opende het zelf, en het is geen precedent voor wat additief heet.
3. **Lokale sessie op de Mac.** Een sessie die Michel zelf op zijn Mac start mag zelfstandig: uitrollen naar de testinstance op de NAS, TestFlight-builds uploaden vanaf een gemergede SHA op `main`, een private tvOS-build op de Apple TV zetten, en Pleya Server in productie bijwerken. Productie alleen na een geslaagde ronde op de testinstance en een verse, geverifieerde back-up, met een beschreven terugweg; bij een mislukte stap stopt de sessie en zet ze terug. *Gewijzigd op 24 december 2026: de private tvOS-build vervalt en een ronde zonder Michel is geregeld, zie [DEC-229 (altijd TestFlight)](#dec-xxx-altijd-testflight-en-ronde-zonder-michel).*
4. **Besluiten.** Voor de punten in [`BESLUITEN.md`](plans/2026-12-21-pleya-afmaken/BESLUITEN.md) en de veertien ontwerpkeuzes van #720 geldt de aanbeveling van de regiestroom (Michel: "Mijn aanbeveling geldt"), vastgelegd met datum en "gedelegeerd door Michel". Michel kan elk besluit terugdraaien.

**Blijft van Michel:** prijs en Free/Pro (E-01), de juridische toets, indienen bij App Review, de acceptatieronde op echte toestellen, de Cloudflare-instellingen van `web.pleya.app`, zijn router en DNS, een venster dat niet zuiver additief is (zoals X6), en alles met zijn accounts of wachtwoorden. Wat op hem wacht staat op één lijst: [`VOOR-MICHEL.md`](plans/2026-12-21-pleya-afmaken/VOOR-MICHEL.md).

**Wat dit besluit niet opheft:** elke bewijs-, review- en hardwareregel uit `AGENTS.md` en `docs/ROADMAP.md`; het verbod op `--admin`, op het overslaan of uitzetten van tests en op `--ours`/`--theirs` bij autoriteitsbestanden; de regel dat tests en tooling nooit echte gebruikersdata, de vault, `web.pleya.app` of de NAS raken (de uitrol in punt 3 is geen test; acceptatieproeven op de testinstance zoals `chain-smoke.sh` en de MCP-clientproef zijn de bestaande praktijk, geautomatiseerde tests blijven op `test-db.sh`, en geen proef draait tegen productie); het verbod op het wijzigen van bestaande migraties. Een open bevinding uit een security-review houdt de merge tegen. Een wijziging van prioriteit, volgorde of scope blijft een roadmapdiff met onafhankelijke review; nieuwe productscope buiten de roadmap en de besluitenlijst blijft Michels keuze.

**Gevolgen:** `docs/ROADMAP.md` (roadmap rules) en `docs/agents/server.md` verwijzen naar dit besluit. De masterlijst krijgt het G1-venster.

<a id="dec-xxx-harde-regels-blijven-instructies"></a>

## DEC-223: Harde regels blijven instructies

**Date:** 2026-12-19
**Status:** accepted (Michel, 19 december 2026, bij het plan voor de agent-setup).
**Roadmap:** geen pakket; roadmapafwijking "agent-setup naar de richtlijn van Anthropic" onder Toevoegingen buiten de werkpakketten.
**Context:** De richtlijn van Anthropic voor Claude Code raadt aan elke regel waarvan een fout niet terug te draaien is als harde blokkade in te stellen (`permissions.deny` of een PreToolUse-hook), en tests vast te zetten zodat een agent ze niet kan aanpassen om zijn eigen werk te laten slagen. Pleya had geen van beide: alle "nooit"-regels in `AGENTS.md` zijn instructies.
**Decision:** Er komen geen harde blokkades en geen vastgezette tests in de repo. De regels in `AGENTS.md` (geen echte gebruikersdata, de NAS en `web.pleya.app` met rust laten, nooit `--admin`, geen `--ours` of `--theirs` op autoriteitsbestanden) blijven instructies, bewaakt door review en CI. Wel komt er een lichte Stop-hook (`scripts/agent_stop_check.sh`) die de agent terugstuurt bij fouten die snel te vinden zijn.
**Afgewezen:** (a) `permissions.deny` op release-, deploy- en git-noodgrepen. (b) `SKIP_HOOKS` afdwingen met een hook. (c) Goldens en Verify-contracten, of alle bestaande tests, alleen met akkoord laten wijzigen.
**Consequences:** De acties die niet terug te draaien zijn, hangen af van het oordeel van de agent en de auto-modecontrole op de Mac: een upload naar TestFlight (fastlane `ios_beta`, `tvos_beta`, `macos_beta`, `scripts/testflight_release.sh`), een deploy of schrijfactie op de NAS, en een merge op `main`. Bij een herziening: een blokkade op tekst vangt alleen die exacte tekst, een PreToolUse-hook is daar de betere vorm. **Unified impact:** geen, alleen agentgereedschap.

<a id="dec-xxx-de-titel-beslist-in-de-gedeelde-identiteitsketen-niet-meer-of-twee-kopieën-vergeleken-worden"></a>

## DEC-224: De titel beslist in de gedeelde identiteitsketen niet meer of twee kopieën vergeleken worden

**Date:** 2026-11-13
**Status:** accepted (opdracht Michel, 13 november 2026: "de unified problemen voor eens en voor altijd oplossen, alle gaps dichten, geen dubbele content meer").
**Roadmap:** A-07. Vult DEC-192, DEC-195 en DEC-198 aan.
**Context:** Een titel die op twee servers staat bleef op vier plekken twee kaarten, steeds omdat de titel bepaalde of de providernummers vergeleken werden. (1) Verder kijken zocht serienummers alleen op binnen één titelemmer (`continueWatchingBucketKey`); een serie die per server anders heet kreeg geen opzoeking, en de regel van DEC-195 kon niet werken. (2) Een Plex-bibliotheek op een oude agent draagt haar nummer in de guid; DEC-198 las dat alleen in de opzoeking, die bij een andere titel nooit gestart werd. (3) De assistent gaf een item met stabiele guid geen opzoekdoel mee, en de resolver gooide daarmee ook de meegegeven nummers weg. (4) Vier Plex-lijstverzoeken (verwante rijen, huboverzicht, afspeellijst, collectie) vroegen geen `Guid`-array.
**Besluit:**
1. Verder kijken: komt een soort (aflevering, seizoen, serie, film) van meer dan één server, dan delen alle items van die soort één opzoekemmer (`continueWatchingLookupKeys`) en worden hun nummers opgezocht. Op één server blijft de titelemmer gelden, dus daar verandert niets. Dit wijkt voor deze ene rij af van hoofdstuk 11.2 ("geen extra opzoeking buiten een mogelijke dubbele emmer").
2. De kosten daarvan vangt een sessiecache op (`identity_lookup_cache.dart`): één antwoord per server en doel, 30 minuten, hooguit 4000 regels. Een Pleya Server-antwoord wordt niet onthouden, omdat het alleen samen met de identiteitsbron van dat moment bewijs is en de client zijn eigen korte cache heeft; een mislukte opzoeking ook niet. Een aanroeper wacht hooguit 3 seconden op één antwoord. Na zo'n overschrijding falen verdere opzoekingen op die server 60 seconden lang direct, terwijl het lopende verzoek doorloopt en de cache vult. De rij toont dan twee kaarten in plaats van te wachten. Een hele rij begint hooguit 5 seconden lang nieuwe opzoekingen; wat dan nog open staat krijgt bij een volgende verversing zijn beurt (bij Plex en Jellyfin; Pleya Server: zie de beperkingen), omdat de eerdere antwoorden in de cache staan (toegevoegd bij de overname op 22 december 2026, geen keuze van Michel: zonder die grens kon een lange rij op een trage server Home alsnog ophouden).
3. `externalIdsCarriedBy` leest voor Plex het nummer uit een oude agent-guid wanneer de `Guid`-array geen providernummer geeft. Een bruikbaar nummer uit de array blijft leidend. Alleen film en serie, en een imdb-waarde telt alleen in de vorm `tt` plus cijfers.
4. Meegegeven nummers tellen ook wanneer de aanroeper geen opzoekdoel meegeeft. Zonder doel wordt nog steeds niets opgevraagd.
5. De vier Plex-verzoeken sturen `includeGuids=1`.
6. Een kaart in Verder kijken houdt zijn id zolang de app draait (`ContinueWatchingCardIds`, hoofdstuk 11.9). Zonder dat kregen kaarten zonder stabiele guid een ander id zodra een tweede server meedeed of wegviel, en raakte de afstandsbediening de kaart kwijt. De aggregatie en de Home-projectie delen de ids, omdat de aggregatie per kaart één bron doorgeeft en dat de volgende keer die van de andere server kan zijn. Een server die later online komt levert eerst een deellijst; daarop worden geen ids vastgelegd, zodat de kaart op het scherm zijn id houdt. Staan twee kaarten er al en blijken ze later dezelfde titel, dan blijft er één over en gaat de focus daarheen. Verdwijnt een kaart echt, dan gaat de focus naar de buurkaart, en bij een lege rij naar de dichtstbijzijnde rij of de hero. Terug vanaf een pagina volgt dezelfde weg. Een rij waar de afstandsbediening niet stond, trekt de focus nooit naar zich toe.
**Ongewijzigd:** de samenvoegregels van `groupUnifiedMediaSources` zelf. Een identiek providernummer of dezelfde guid voegt samen; de strikte titel-en-jaar-terugval van hoofdstuk 11.6 blijft waar hij was en geldt nooit voor een paar met Pleya Server en nooit in Verder kijken. Een mislukte opzoeking en een conflict in imdb, tmdb of tvdb blijven twee kaarten. Een lokale map en Pleya Share voegen niet samen.
**Afgewezen:** de titelterugval verruimen (een gok); een eigen ontdubbeling per scherm (DEC-063).
**Geprobeerd en teruggedraaid:** Home-rijen, hero en zoeken op iPad, desktop en Android-tablet tekenen losse items buiten de groepering om en tonen een titel op twee servers dus twee keer. Een eerste versie vouwde die lijsten tot één kaart per titel. De review wees uit dat de weggevouwen kopie daarna onbereikbaar was (de titelpagina zoekt voor een film geen andere kopieën op), dat de kijkstatus van die kopie verdween en dat de titelterugval meedeed. Dat is slechter dan twee kaarten. Deze schermen moeten op de groepen zelf overstappen, met bronkeuze; dat is werk van A-17 en blijft open.
**Niet in dit besluit:** de kijklijst met een Pleya Server-favoriet naast een Plex-kijklijstregel (de sleutel van de regel bepaalt ook het hartje); dezelfde titel in twee verschillende Home-rijen (hoofdstuk 17.4); het samenvoegen van lokale mappen; een cache-invalidering na een rematch op de server (een nieuw nummer wordt na hooguit 30 minuten gezien).
**Gevolg van een fout nummer:** hebben twee verschillende series op twee servers hetzelfde foute nummer, dan worden ze nu één kaart in Verder kijken en is de minst recent bekeken serie daar niet te zien, ook als de titels niets gemeen hebben. Eerder hield het titelverschil dat tegen. Spreekt een tweede nummer het tegen, dan blijven het twee kaarten; een ontbrekend nummer voegt nooit samen. Het herstel is de match op de server verbeteren. Dezelfde regel geldt voor twee vermeldingen van één serie op dezelfde server onder verschillende titels: die staan apart zolang er één server in de rij is, en worden één kaart zodra er een tweede bij komt.
**Bovengrens van het wachten:** de 5 seconden begrenzen het beginnen van opzoekingen, niet de hele ronde. De laatste begonnen vraag mag nog 3 seconden duren, dus een ronde duurt hooguit ongeveer 8 seconden. De Home-projectie doet daarna een eigen ronde over wat nog niet in de cache staat: samen hooguit ongeveer 16 seconden opzoeken per verversing. Dat zijn grenzen uit de code, geen metingen; voorheen was er geen grens.
**Bekende beperkingen:** een Pleya Server-antwoord wordt maar 60 seconden bewaard, dus op een trage Pleya Server begint elke verversing weer bovenaan en kan een dubbele kaart onderaan een lange rij blijven staan. De afkoeling van 60 seconden geldt voor alle gedeelde opzoekingen op die server, dus ook zoeken kan dan met Pleya Server even dubbele titels tonen.
**Consequences:** op een profiel met twee servers kost de eerste Verder kijken-lading één opzoeking per serie per server. Daarna komt het antwoord uit de cache tot die verloopt, behalve voor een Pleya Server (die vraagt elke verversing opnieuw, binnen de korte cache van de client) en voor een mislukte opzoeking. Verder kijken ververst sinds dezelfde wijziging niet meer bij elke voortgangsmelding van een lopende play (`ProgressRefreshGate`, roadmap A-06), wat het aantal verversingen sterk verlaagt. Een serie die servers verschillend indelen (DEC-215) blijft uit elkaar op uitzenddatum, ook nu de titels verschillen; dat is apart getest. Bewijs: `unified_cross_title_identity_test.dart` (ook via de echte aggregatie), `plex_carried_guids_request_test.dart` en `home_projection_service_test.dart`. Niet bewezen: geen toestel, simulator of Pleya Verify in deze sessie, en de echte nummers van de twee Brothers-bronnen zijn nog steeds niet uitgelezen.

<a id="dec-xxx-bestaande-sync-regels-nemen-subcollecties-niet-vanzelf-mee"></a>

## DEC-225: Bestaande sync-regels nemen subcollecties niet vanzelf mee

**Date:** 2026-12-22
**Status:** voorgesteld; geldt met de merge van de PR van `claude/jellyfin-emby-fixes`.
**Roadmap:** A-26, punt 2.
**Context:** Jellyfin en Emby 4.11 kennen collecties in collecties. Downloads en sync-regels sloegen ze over. Een sync-regel op een collectie heeft geen maximum aantal titels, dus na een update zou een bestaande regel op een hoofdcollectie ongevraagd honderden films kunnen ophalen.
**Decision:** Een nieuwe sync-regel en een losse download nemen subcollecties mee. Een bestaande regel blijft doen wat hij deed. Wie de subcollecties erbij wil, verwijdert de regel (de downloads blijven staan) en houdt de collectie opnieuw gesynchroniseerd; alleen het filter wijzigen doet dat niet. Welke regels meedoen staat per toestel in `nested_collection_rules`. Een regel die daar niet in staat, om wat voor reden ook, slaat subcollecties over. De wifi-instelling, het filter Ongezien en de downloadwachtrij gelden zoals altijd.
**Afgewezen:** (a) Bestaande regels meteen uitbreiden: een grote download zonder dat iemand erom vroeg. (b) Een databasekolom op de regel: een schemamigratie voor één vinkje. (c) Een tijdstip van de eerste start vergelijken met de aanmaakdatum: met een verkeerd staande klok lijkt een oude regel nieuw en begint de download toch. (d) Een melding in de app: bewust niet.
**Consequences:** De app zegt nergens dat een oude regel subcollecties overslaat; het staat alleen in het log.

<a id="dec-xxx-server-pariteit"></a>
<a id="dec-xxx-pleya-server-wordt-uitgebreid-waar-hij-gegevens-mist-die-plex-of-jellyfin-wel-leveren"></a>

## DEC-226: Pleya Server wordt uitgebreid waar hij gegevens mist die Plex of Jellyfin wel leveren

**Date:** 2026-12-22
**Status:** accepted (Michel, 22 december 2026: "Als we dit soort punten hebben zorg dan dat we pleya server uitbreiden", daarna "Maak totaal plan en begin maar", en later die dag "Vergeet ook niet zoals in plex de opensubtitels integratie in pleya server"). Drie punten uit de uitwerking kreeg hij daarna voorgelegd en hij antwoordde "Akkoord": plaatjes bij het spoelen met een schakelaar die standaard uit staat (door de regie gelezen als ja en zo aan hem teruggemeld; per bibliotheek is uitwerking van de regie), castfoto's naar voren, en ondertitels zoeken alleen door de beheerder. De rest van de uitwerking hieronder is van de regiestroom; die heeft Michel niet apart gezien en kan hij terugdraaien. Voorheen DEC-XXX (server-pariteit).
**Roadmap:** C-08 (slice S28). Raakt A-26 (koppelen van afleveringen) en verwijst naar S21, S22.5 en S27.1.
**Context:** Bij het koppelen van afleveringen tussen servers bleek dat Pleya Server per aflevering geen eigen nummer en geen uitzenddatum stuurt. Een inventaris van de broncode op 22 december vond 24 zulke punten: de app kan het tonen en Plex of Jellyfin levert het, maar Pleya Server niet. Michel zag een tabel van twaalf; de andere twaalf vond de inventaris daarna en vallen onder dezelfde vaste regel. De meeste stonden als gat zonder fase in de replacement matrix. Tot nu toe werd zo'n gat in de app opgevangen, bijvoorbeeld door castfoto's van een andere server te lenen.
**Decision:**

1. Mist Pleya Server een gegeven dat Plex of Jellyfin aan de app levert, dan wordt de server uitgebreid. Een omweg in de app is hooguit een terugval voor een oudere server.
2. Het werk loopt volgens [het plan](plans/2026-12-22-server-pariteit/PLAN.md), in golven, als werkpakket C-08 met slice S28 in de masterlijst.
3. De server stuurt niets wat hij niet kan bewijzen: een bevestigde match bij de provider, een waarde uit het bestand zelf, of een rij in de eigen database. Zonder bewijs blijft het veld leeg.
4. Het is uitbreiden van wat er staat. De architectuurbaseline verandert niet.
5. Ondertitels online zoeken hoort erbij, zoals bij Plex: de server zoekt en haalt op bij OpenSubtitles, de app gebruikt het zoekscherm dat hij voor Plex al heeft. Dit beantwoordt B8 uit de replacement matrix met optie A (de server bemiddelt).

**Grenzen:**

- Een protocolvenster gaat zonder Michel alleen open volgens punt 2 van het [mandaatbesluit](#dec-xxx-mandaat-zelfstandig-afronden): een voorstel dat alleen toevoegt, met een akkoorde aanvalsgerichte review, en eerst vastgelegd in de masterlijst. Een voorstel dat iets bestaands van betekenis verandert gaat naar hem. Dit besluit opent zelf geen venster.
- Productkeuzes blijven van Michel. Dat zijn nu: intro en aftiteling overslaan, trailers en extra's, live tv en opnemen, slimme lijsten en de Discord-status. Ze staan met een advies in [`VOOR-MICHEL.md`](plans/2026-12-21-pleya-afmaken/VOOR-MICHEL.md).
- Het OpenSubtitles-account of de sleutel is van Michel. Hij voert het in als beheerinstelling op de server; het staat nooit in de repository, in een log of in een antwoord van de server.
- Wie ondertitels mag zoeken is een rechtenkwestie. Alleen de beheerder zoekt, zoals bij Plex en zoals de app nu al afdwingt; Michel bevestigde dat op 22 december 2026 ("Akkoord"). Een ruimere variant (elk profiel binnen een daglimiet) is een keuze voor later waar hij niets over heeft gezegd; ze staat in `VOOR-MICHEL.md`.
- Plaatjes op de tijdbalk (matrix B6) kosten schijfruimte en rekentijd op zijn NAS. Michel kreeg op 22 december 2026 voorgelegd dat dit als voorstel op zijn lijst komt, met het advies ja en een schakelaar die standaard uit staat, en antwoordde "Akkoord". De regie leest dat als zijn ja en heeft hem die lezing teruggemeld; de schakelaar per bibliotheek is uitwerking van de regie. Aanzetten doet hij.
- Grens van de regie, niet door Michel gezegd: zijn "Akkoord" geldt alleen voor plaatjes op de tijdbalk. Ander werk dat op zijn NAS blijvend merkbare schijfruimte of rekentijd kost, zoals het vooraf maken van beelden of het analyseren van beeld of geluid, wordt eerst als voorstel aan hem voorgelegd, met een schakelaar die standaard uit staat. Gewone opslag van metadata en afbeeldingen in de bestaande cache valt hier niet onder.
- De app-release gaat voor en wacht op geen enkele golf. Plex gaat niet uit (DEC-216). Elke bewijs-, review- en hardwareregel uit `AGENTS.md` en `docs/ROADMAP.md` blijft gelden.

**Vervangt:** uit punt 8 van de [besluitenlijst van 21 december](plans/2026-12-21-pleya-afmaken/BESLUITEN.md) alleen de timing van het castfoto-venster ("na de app-release"); dat venster hoort nu bij golf 2. Dit is een herziene aanbeveling van de regie onder punt 4 van het mandaatbesluit, die Michel op 22 december 2026 heeft bevestigd ("Akkoord"). De rest van punt 8 blijft staan. Het open beslispunt C-05 van 11 november in de roadmap (castfoto's) is overgedragen aan C-08.
**Afgewezen:** (a) de gaten in de app blijven opvangen: elke omweg is eigen code per gat en werkt alleen als een tweede server dezelfde titel heeft. (b) Alles in één venster: te groot om te reviewen en het houdt golf 1 op. (c) Ook de vijf productkeuzes meteen bouwen: dat zijn keuzes over scope en kosten, niet over ontbrekende gegevens. (d) De app rechtstreeks met OpenSubtitles laten praten: dan staat de sleutel op elk toestel.
**Consequences:** vijftien nieuwe taken in de masterlijst (S28.1 tot en met S28.15). De replacement matrix krijgt een aantekening bij de gaten die nu een taak hebben; de tellingen daar zijn niet opnieuw gemaakt. **Unified impact:** de app-wijzigingen zitten in de Pleya Server-koppeling en gebruiken bestaande schermen; Plex, Jellyfin, lokaal en Pleya Share veranderen niet. Meer bewezen nummers (per aflevering, IMDb, TVDB) voeden de gedeelde koppeling tussen servers; die wijzigingen krijgen de volle review van gedeelde logica.

## DEC-217: Een bezoek aan de catalogus bewaart niets

**Date:** 2026-12-22
**Status:** accepted (Michel, 22 december 2026: keuze F10 in `docs/plans/2026-12-22-filters-en-sortering/PLAN.md`, volgens de aanbeveling); geldt met de merge van PR #772.
**Roadmap:** A-06. Vervangt het deel van Michels besluit van 6 september 2026 (register ROW1c) dat een bewuste wijziging tijdens zo'n bezoek wordt opgeslagen.
**Context:** Alle films/series opent soms op een meegegeven filter: één bibliotheek vanaf de tv-pagina Bibliotheken, of "Alle" van een eigen Home-rij. Een wijziging tijdens dat bezoek werd de vaste keuze voor de hele catalogus, met de bibliotheekbeperking erbij. Wie daarna Alle films opende zag één bibliotheek. "Filters wissen" hief tijdens het bezoek ook de beperking op waarmee je binnenkwam.
**Decision:** Een opening op een meegegeven filter is een bezoek. Wat de kijker tijdens een bezoek wijzigt, sortering of filter, geldt voor dat bezoek en wordt niet opgeslagen. Wissen keert terug naar de filter van binnenkomst, zonder een bron die sindsdien verdwenen is. De wisknop en de lege staat voor filters verschijnen pas als de kijker zelf iets heeft toegevoegd.
**Afgewezen:** de beperking van binnenkomst vastzetten zodat ze niet uit te vinken is: dan kan een bezoek aan een Home-rij nooit verbreed worden.
**Consequences:** Binnen een bezoek op een filter is "geen filters" niet te bereiken; daarvoor opent de kijker het gewone Alle films. Alleen de bibliotheek van binnenkomst uitvinken verandert niets, omdat een lege keuze en wissen voor het scherm hetzelfde zijn; samen met een andere keuze vervalt de beperking wel. De tellers tonen de filter van binnenkomst als actief terwijl er geen wisknop staat.



## DEC-218: De telefoon biedt in de catalogus aan wat het tv-zijpaneel aanbiedt

**Date:** 2026-12-22
**Status:** accepted (Michel, 22 december 2026: keuze F1 in `docs/plans/2026-12-22-filters-en-sortering/PLAN.md`, volgens de aanbeveling; dat plan staat in PR #758); geldt met de merge van PR #776.
**Roadmap:** A-06. Wijzigt de inhoud van het bevroren iPhone-beeld `04-filters-sheet.png` en van de sorteersheet: de vorm (rail links, keuzes rechts, Toepassen) blijft, het aanbod niet.
**Context:** Alle films en Alle series hadden op de telefoon negen vaste sorteringen en zes filtercategorieën; het tv-zijpaneel had dertien sorteervelden, snelle keuzes, decennium en de categorieën die de servers zelf noemen. Dezelfde bibliotheek gaf zo per toestel een ander antwoord op "waarop kan ik filteren".
**Decision:** Beide schermen tonen het aanbod van `lib/media/library_menu_definition.dart`, versmald tot wat elke deelnemende bron uitvoert (DEC-170) en tot wat de Plex-bibliotheken zelf noemen. Op de telefoon staan de snelle keuzes onder Status. Het gekozen sorteerveld nog eens kiezen draait de richting om.
**Afgewezen:** de negen benoemde sorteringen aanvullen tot vierentwintig rijen: te lang voor een telefoon, en een tweede lijst naast die van tv.
**Consequences:** De wizard voor eigen rijen houdt de vijf sorteervelden die hij had, omdat de rijlader de servers niet vraagt wat ze noemen. De drie tv-routes buiten Films en Series gebruikten nog het oude paneel; zie DEC-219 (één bediening op tv). De tv-wizard voor eigen rijen gebruikt het nog. De rail heet nog "Status"; een ander woord hoort bij keuze F5.

## DEC-219: Elke tv-route van de catalogus heeft het zijpaneel over het raster

**Date:** 2026-12-22
**Status:** accepted (Michel, 22 december 2026: keuze F1, en zijn antwoord "A" op de vraag of deze routes dezelfde pagina krijgen als Films en Series of alleen dezelfde inhoud); geldt met de merge van PR #778 (branch `a06-een-aanbod-tv`).
**Roadmap:** A-06. Wijzigt CAT5 (DEC-093) voor deze routes: de rail naast het raster met Bronnen, Filters en Sortering vervalt.
**Context:** Films en Series vanuit de shell hadden het zijpaneel over het raster. Offline Films en Series, één bibliotheek vanaf Bibliotheken en "Alle" van een eigen rij hadden een rail van drie rijen die de oudere filter- en sorteerpanelen opende. Dat waren twee bedieningen voor hetzelfde werk, met een verschillend aanbod.
**Decision:** `TvUnifiedCatalogScreen` toont op elke route `TvCatalogSidePanel` over het raster. LEFT vanaf kolom 0 opent het, RIGHT of Menu sluit het, een keuze sluit het en zet de focus op de eerste kaart. Het raster verliest geen kolom. De kop en de uitgang omhoog vanaf de eerste rij van het raster blijven per route zoals ze waren.
**Afgewezen:** variant B, de rail laten staan en het paneel erachter hetzelfde aanbod geven: dan blijven er twee vormen bestaan, terwijl F1 het oude paneel laat vervallen.
**Consequences:** Het paneel is omhoog niet te verlaten, dus UP vanaf de eerste rij van de bediening gaat niet meer naar de bovenbalk. Het railstreepje links op deze routes is weg. Na een keuze staat de focus op een kaart en niet meer op de rij die het paneel opende (E13 vervalt voor deze routes). Tijdens een bezoek op een meegegeven filter biedt het paneel geen "Filters wissen" aan (DEC-217, een bezoek bewaart niets). De tv-wizard voor eigen rijen houdt het oude paneel, en de kijklijst en Seerr houden hun rail: dat zijn andere oppervlakken.

<a id="dec-xxx-proeven-vervallen"></a>
<a id="dec-xxx-de-proef-met-een-echte-mcp-client-en-de-geoefende-volledige-terugweg-vervallen"></a>

## DEC-227: De proef met een echte MCP-client en de geoefende volledige terugweg vervallen

**Date:** 2026-12-23
**Status:** accepted (Michel, 23 december 2026). Hij kreeg drie opties voorgelegd (alsnog doen in bundel 2, alleen de MCP-proef laten vervallen, beide laten vervallen) en koos de derde, "Beide laten vervallen": "Geen MCP-proef en geen geoefende databasewissel. Productie gaat dan door met alleen de geoefende lichte terugweg; bij een mislukte uitrol is volledig terugzetten niet geoefend." Punt 1 onder Decision is die keuze. Punt 2 is uitwerking van de regie, niet apart door hem bevestigd; Michel kan haar terugdraaien. Voorheen DEC-XXX (proeven vervallen).
**Roadmap:** regie; C-05 (S16.3, S16.6) en C-08 (de uitrol van S28.1 tot en met S28.9). Vult de [S16-deviation](pleya-server-s16-scope-deviation.md) en punt 3 van het [mandaatbesluit](#dec-xxx-mandaat-zelfstandig-afronden) aan.
**Context:** Twee voorwaarden stonden nog open. De S16-deviation van 21 december liet S16 eindigen bij G1 plus één proef met een echte MCP-client op de testinstance (S16.6). De Mac-prompts lieten productie pas doorgaan als beide takken van de terugweg op de testinstance geoefend waren, ook de echte databasewissel van tak C. In de Mac-ronde van bundel 1 op 23 december zijn beide op verzoek van Michel overgeslagen ([bewijs](qa/2026-12-23-bundel-1-g1.md)). De vraag aan Michel was of ze alsnog gedaan worden.
**Decision:**

1. **Gekozen door Michel.** De proef met een echte MCP-client (S16.6) vervalt. De echte databasewissel van tak C wordt niet op de testinstance geoefend. Productie gaat door met alleen de geoefende lichte terugweg (tak B: de oude image op een database die nog niet gemigreerd is); bij een mislukte uitrol is volledig terugzetten niet geoefend.
2. **Uitwerking van de regie, niet apart door Michel bevestigd.**
   - *Sluiting van S16.* Voorwaarde 2 van de S16-deviation (de clientproef) houdt de sluiting van S16 niet meer tegen; dat het niet met een echte client is geprobeerd blijft als benoemde rest bij S16.6 staan. De zin "S16 sluit zonder proef met een echte client, met dat als benoemde rest in de masterlijst" stond bij de tweede optie, die Michel niet koos. Voor de gekozen optie is het een gevolgtrekking van de regie, en ze wijzigt zijn deviation van 21 december. Wie S16 sluit, beroept zich hiervoor dus niet op een uitspraak van Michel. Dit besluit sluit S16 niet: wat verder open staat bij S16.1 tot en met S16.6 blijft open.
   - *Back-up laden en vergelijken.* Het laden van de back-up naast de draaiende database en het natellen blijven wel geoefend. Dat is een waarborg van de regie; het stond niet in de optie.
   - *Stoppen en vragen.* Mislukt een uitrol op productie nadat de database is gemigreerd, dan stopt de sessie en vraagt ze Michel, ook als de server helemaal niet werkt. Dat wijkt voor dit ene geval af van punt 3 van het mandaat ("bij een mislukte stap stopt de sessie en zet ze terug"), omdat het terugzetten niet geoefend is.
3. **Wat blijft.** Klasse C (zware MCP-acties) telt pas als klaar met de hele keten over HTTPS en staat als open rest bij S16.3. Productie alleen vanuit de Mac-sessie, na een geslaagde ronde op de testinstance, een verse geverifieerde back-up en Michels uitdrukkelijke ja in die sessie.

**Waarom dit een keuze van de eigenaar is:** het eindpunt van S16 was een besluit van Michel, en de oefening was een waarborg vóór een uitrol op zijn eigen server met zijn eigen gegevens. Een voorwaarde of waarborg laten vallen doet de regie niet zelf.
**Risico:** (1) Voorbereiden door een agent, goedkeuren door een mens en de uitvoering in de audit zijn bewezen met geautomatiseerde tests en tegen een lokale server, niet met een echte client op de testinstance. Werkt een echte client anders dan de tests, dan blijkt dat pas bij het eerste gebruik. MCP staat standaard uit. (2) Mislukt een uitrol op productie nadat de database is gemigreerd, dan is volledig terugzetten (back-up laden, database wisselen, oude image starten) niet geoefend en gebeurt het voor het eerst op de echte server. Dat kan langer duren of misgaan, de server kan in die tijd weg zijn, en wat na de back-up veranderde is bij terugzetten weg. De sessie stopt dan en vraagt Michel (regel van de regie, punt 2).
**Terug te draaien:** door de proef of de wissel alsnog op de testinstance te doen. De stappen blijven beschreven in de [prompt van bundel 1](plans/2026-12-21-pleya-afmaken/prompts/bundel-1-g1-en-app-fixes.md) (stap 3 en 4).
**Consequences:** aanvulling in de S16-deviation; S16.3 en S16.6 in `docs/PLEYA-SERVER-MASTERLIST.md` noemen de rest, zonder statuswijziging; de [prompt van bundel 2](plans/2026-12-21-pleya-afmaken/prompts/bundel-2-server-pariteit.md) oefent tak B en het laden van de back-up, niet de wissel, en bevat geen MCP-proef.

**Volgorde, dezelfde dag.** Michel koos op 23 december 2026 ook "Nu mergen": de server-PR's van S28 worden gemerged zonder op de productie-uitrol van bundel 1 te wachten. Mergen rolt niets uit. De volgorde staat in het [pariteitsplan](plans/2026-12-22-server-pariteit/PLAN.md). In de optie die hij koos stond ook: "In de prompt van bundel 2 zet ik vooraan een controle: staat productie nog op de oude versie, dan eerst bundel 1 op productie afmaken". Die controle hoort dus bij zijn keuze; hoe de prompt haar uitvoert (stap 1a) is uitwerking van de regie.

<a id="dec-xxx-push-bewaartijd"></a>
<a id="dec-xxx-apple-mag-een-pushmelding-een-uur-bewaren-en-levert-haar-direct-af"></a>

## DEC-228: Apple mag een pushmelding een uur bewaren en levert haar direct af

**Date:** 2026-12-24
**Status:** accepted (Michel, 24 december 2026, drie antwoorden). Op de vraag hoe lang Apple een melding mag bewaren koos hij "Een uur". Nadat de review van PR #796 het gevolg onder Keerzijde 2 had gevonden, kreeg hij dat voorgelegd en koos hij "Een uur, gevolg akkoord". Op de vraag of het artworktoken langer moest leven koos hij "Zo laten". De hogere prioriteit (punt 2) is gebouwd op zijn opdracht "Bouw maar" van dezelfde dag en is hem niet als aparte keuze voorgelegd. De begrenzing in punt 3 is een uitwerking van de regie. Voorheen DEC-XXX (bewaartijd van pushmeldingen).
**Roadmap:** A-21. Wijzigt punt 4 van [DEC-202](#dec-202-rijke-push-met-titel-en-poster-versleuteld-onder-een-toestelsleutel) ("APNs bewaart de melding niet (`apns-expiration: 0`)") en daarmee de bezorging uit [DEC-201](#pushvenster-2026-11-08). De 0 stond sinds de eerste pushcode van DEC-201 in `internal/push/apns.go`, met als reden dat Apple na een latere opt-out niets meer mag vasthouden; in dit bestand stond zij alleen in dat punt 4.
**Context:** Meldingen kwamen laat of nooit aan. De server stuurde `apns-priority: 5`, waarmee Apple aflevert wanneer het het toestel uitkomt en meldingen mag bundelen. En met `apns-expiration: 0` doet Apple één poging: een iPhone die op dat moment niet bereikbaar is, krijgt de melding nooit.
**Decision:**
1. `apns-expiration` is het moment van verzenden plus een uur (`apnsRetention` in `internal/push/apns.go`). Apple bewaart de melding zo lang voor een onbereikbaar toestel en levert haar af zodra het toestel terug is.
2. `apns-priority` is 10. Dat is Apples waarde voor direct afleveren en ook de standaard als de header ontbreekt; voor het pushtype `alert` geldt geen beperking (alleen `background` moet 5 zijn). Bron: Apple, [Sending notification requests to APNs](https://developer.apple.com/documentation/usernotifications/sending-notification-requests-to-apns), gelezen op 24 december 2026.
3. De vervaltijd gaat nooit voorbij de 24 uur van de wachtrij: zij is het vroegste van verzendmoment plus een uur en de `expires_at` van de gebundelde leveringen. Van die leveringen telt de vroegste, zodat geen titel in de melding later aankomt dan 24 uur na het toevoegen van dat item; de keerzijde is dat een bijna verlopen item de bewaartijd van de hele melding verkort.
4. Collapse-id, apns-id, de batch van één melding per toestel en scanronde, de versleutelde inhoud, het artworktoken van een kwartier en de wachtrij van 24 uur blijven zoals ze waren.
**Keerzijde:**
1. Een melding die bij Apple ligt is niet terug te halen. Na een opt-out, afmelden, een ingetrokken sessie of een verwijderde registratie kan binnen een uur nog één melding nakomen die daarvoor is verstuurd. De server stuurt daarna niets meer; dat is ongewijzigd. Met vervaltijd 0 was dit venster de 8 seconden van de aanvraag aan Apple.
2. **Door Michel aanvaard ("Een uur, gevolg akkoord").** Houdt het toestel de sleutel, dan toont die nagekomen melding de titel en de regel eronder van een item dat bij het verzenden was toegestaan, zonder poster (de server weigert het artworktoken). Apple ziet de titel in geen van de gevallen. Het gaat om:
   - de server trekt de sessie in (beheerder, wachtwoordwissel, kwijtgeraakt toestel);
   - een bibliotheekrecht wordt afgenomen: de titel komt dan uit de zojuist afgenomen bibliotheek;
   - de gebruiker wordt verwijderd: de registratie verdwijnt met de sessie, de sleutel op het toestel niet;
   - één categorie gaat uit terwijl de andere aan blijft: de installatie en de sleutel blijven;
   - een profielwissel op hetzelfde toestel, of een ander account dat het toesteltoken overneemt: de sleutel blijft zolang een profiel de installatie bewaart, en een bewaarde melding van het ene profiel toont haar titel terwijl het andere actief is. Alleen als het toestel tijdens de wissel onbereikbaar was.
   Dit is niet weg te bouwen: de server kan een toestelsleutel niet op afstand wissen en een melding bij Apple niet terughalen. De enige knop is de bewaartijd.
3. Na een volledige opt-out of afmelden in de app toont een nagekomen melding alleen de algemene tekst, mits de app de sleutel heeft gewist. Dat doet zij zodra geen enkel profiel de installatie nog bewaart; mislukt het wissen, dan probeert de volgende ronde het opnieuw en staat de sleutel er tot dan nog. Een toestel dat na wissen van eigenaar wisselt heeft sleutel en token niet meer.
4. **Door Michel gekozen ("Zo laten").** Het artworktoken leeft een kwartier (DEC-202, punt 4). Een melding die later aankomt toont de titel zonder poster. Verlengen had gekund zonder DEC-120 te raken: het intrekkingsregister onthoudt een sessie 125 minuten door de browserstreamsessie van 120 minuten, en een artworktoken tot die 120 minuten verandert dat niet. Het zou alleen het kwartier uit DEC-202 punt 4 wijzigen en een token voor één afbeelding langer laten leven. Niet gebouwd.
5. Apple bewaart per app en toestel één melding; volgens Apple is dat meestal de laatste, zonder garantie. De collapse-id (het installatie-id) voegt een nieuwere melding samen met een eerdere, ook als die al op het scherm staat. Een herhaalde verzending na een tijdelijke fout draagt dezelfde collapse-id en hoort daardoor geen tweede melding op te leveren; het geluid kan wel opnieuw klinken. Wie een uur weg was ziet in de regel alleen de laatste batch; dat was voor getoonde meldingen al zo.
6. Apple houdt de vervaltijd naar beste vermogen aan en kan een melding kort erna nog afleveren. De vervaltijd komt van de klok van de server.
**Afgewezen:** 0 houden (de melding gaat verloren bij een onbereikbaar toestel), de header weglaten (dan geldt Apples eigen bewaarbeleid, zonder grens die de server kiest) en een kortere bewaartijd om Keerzijde 2 te verkleinen (aan Michel voorgelegd, hij hield het uur).
**Terug te draaien:** `apnsRetention` weghalen en de header weer op 0 zetten; meldingen die al bij Apple liggen vervallen binnen een uur.
**Consequences:** `internal/push/apns.go` en `internal/push/store.go`; `TestAlertIsSentAtOnceAndKeptByAppleForOneHour` (vaste klok; rood met prioriteit 5, rood met vervaltijd 0 en rood zonder de begrenzing van punt 3) en `TestDeliveryRequiresOptInAnActiveSessionAndLibraryAccess` (prioriteit, en een wachtrijrij met tien minuten over begrenst de vervaltijd; rood als de wachtrij haar `expires_at` niet doorgeeft). Het commentaar bij `ArtworkTokenTTL` in `internal/auth/token.go`, `pleya_server/README.md` en de alinea over bezorging in `docs/pleya-protocol-v1.md` noemen het uur. `docs/pleya-protocol/v1/openapi.yaml` en het schema wijzigen niet. Niet op een echt toestel beproefd.

<a id="dec-xxx-altijd-testflight-en-ronde-zonder-michel"></a>
<a id="dec-xxx-toestelbuilds-alleen-via-testflight-en-een-mac-ronde-zonder-michel"></a>

## DEC-229: Toestelbuilds alleen via TestFlight, en een Mac-ronde zonder Michel

**Date:** 2026-12-24
**Status:** accepted (Michel, 24 december 2026, drie korte aanwijzingen in de regiesessie en één antwoord op een uitgeschreven vraag, hier letterlijk): (a) "geen prive build meer altijd testflight", (b) "Geen stappen waar je mij voor nodig heb die overslaan", (c) "De echte bundels wel uitrollen", en (d) op de vraag of de nachtelijke back-up van zijn server mag tellen als verse back-up: "Ja, nachtback-up telt". De keuze bij (d) luidde: "Hooguit 24 uur oud. De sessie zet een kopie op je testserver, doet daar de hersteltest en proeft de update op je echte gegevens. Daarvoor staat tijdelijk een kopie van je volledige database op de testserver. Vlak voor de update van bundel 2 maakt de server zelf nog een back-up; voor bundel 3 niet, maar die verandert de database niet." Punt 1 is (a). Punt 2 is (b). Punt 3 en 4 zijn (c) en (d). Punt 5 tot en met 8 zijn uitwerking van de regie en niet apart door hem bevestigd: de grens na de migratie, de strengere regel voor de back-up van bundel 3, de verboden en de voorrangsregel. Michel kan elk punt terugdraaien. Voorheen DEC-XXX (altijd TestFlight en een ronde zonder Michel).
**Roadmap:** regie; raakt C-08 (de uitrol van bundel 2), C-05 (S2.15) en A-21 (bundel 3). Wijzigt punt 3 van het [mandaatbesluit](#dec-xxx-mandaat-zelfstandig-afronden) en bouwt voort op [DEC-227 (proeven vervallen)](#dec-xxx-proeven-vervallen).
**Context:** Het mandaat liet een lokale sessie een private tvOS-build rechtstreeks op de Apple TV zetten, en de Mac-prompts vroegen daar per bundel om. In de rondes van bundel 1 en 2 koos Michel telkens alleen TestFlight. Dezelfde prompts wachten op veel plekken op hem: kijken, afspelen, inloggen, een back-up starten, een ja. De ronde van bundel 2 bleef daardoor steken vóór zijn echte server; de proef met een kopie van zijn database liet hij die dag overslaan. Een back-up of hersteltest op de echte server starten kan alleen met een token van een beheerder (`POST /backups` en `POST /backups/{id}/verify`); de server heeft daar geen opdracht voor buiten de API. Zonder Michel kan een sessie dat dus niet. Wat de server wel zelf doet: elke nacht een geplande back-up (standaard 03:30) en vlak voor een migratie een back-up.
**Decision:**

1. **Altijd TestFlight.** Een build voor een toestel gaat alleen nog via TestFlight. Er komt geen private build meer die rechtstreeks op de Apple TV wordt gezet. De skill `pleya-tvbuild` is buiten gebruik; ze blijft als naslag staan. Prompts, skills en plannen die om een private build vroegen verwijzen naar een TestFlight-build.
2. **Een ronde zonder Michel.** Een ronde is zonder Michel als de prompt die hij plakt dat zegt. In zo'n ronde slaat de sessie elke stap over waar hij voor nodig is: iets bekijken of afspelen, inloggen, iets op zijn iPhone of Apple TV. Ze vraagt niets. Bij elke overgeslagen stap schrijft ze op dat hij open blijft en waarom. Wat open blijft komt op [`VOOR-MICHEL.md`](plans/2026-12-21-pleya-afmaken/VOOR-MICHEL.md). Een overgeslagen kijkstap houdt de uitrol niet tegen; een mislukte stap wel.
3. **Bundel 2 en bundel 3 gaan in zo'n ronde wel naar de echte server.** Michels ja voor de uitrol is voor deze twee bundels vooraf gegeven. Het geldt alleen voor bundel 2 en bundel 3 en alleen in een ronde zonder hem. Wat blijft: eerst geslaagd op de testserver, een geldige back-up (punt 4), een geslaagde hersteltest van die back-up, de proef met een kopie van die back-up op de testserver (stap 5 van bundel 2), de controles voor en na de uitrol, en de terugweg uit de prompt. Mislukt een stap, dan wordt er niet uitgerold. Bundel 3 begint pas als bundel 2 op de echte server staat en gezond is.
4. **De nachtelijke back-up telt.** Geldig is alleen een back-up die de server zelf 's nachts maakte en zelf als geslaagd vastlegde (`trigger` `schedule`, `status` `ok`), die op het moment van uitrollen hooguit 24 uur oud is en waarvan het bestand er staat. Ouder, mislukt of weg: niet uitrollen. De sessie stelt dat alleen lezend vast. De hersteltest gebeurt niet op de echte server maar op de testserver, met een kopie van dat bestand en de inlog van de testserver; die test draait de migraties over de echte gegevens. Michel is daarmee uitdrukkelijk akkoord dat er tijdelijk een kopie van zijn volledige database op de testserver staat. De testserver laadt haar alleen in een tijdelijke database voor de test en werkt er zelf niet mee. Na de test gaat de kopie weg, ook als de test mislukt. Wat er na de nachtelijke back-up veranderde dekt de back-up die de server zelf vlak voor de migratie van bundel 2 maakt.
5. **Bundel 3 heeft een eigen geldige back-up nodig.** Bundel 3 verandert de database niet en de server maakt er dus geen back-up voor. De nachtelijke back-up van vóór bundel 2 is van het oude schema en mist alles van na die uitrol; ze telt niet voor bundel 3. Voor bundel 3 geldt daarom: een nachtelijke back-up die gemaakt is nadat bundel 2 op de echte server stond (schema 42), hooguit 24 uur oud, met een geslaagde hersteltest op de testserver. In de praktijk gaat bundel 3 dus pas na de eerstvolgende nacht naar de echte server, in een volgende ronde. Dit is strenger dan de tekst van (d); Michel kan het versoepelen.
   **Aanvulling, 26 december 2026.** Michel liet deze eis voor bundel 3 vallen ("Laat de backup zitten"). Bundel 3 ging die dag naar de echte server zonder back-up van schema 42 en zonder hersteltest 42 naar 42. Dit geldt alleen voor die uitrol. Met bundel 2 en bundel 3 op de echte server zijn punt 3 tot en met 5 afgelopen; een volgende bundel vraagt opnieuw zijn ja, een back-up en een hersteltest. Vastgelegd in [DEC-236 (bundel 3 zonder back-up)](#dec-xxx-bundel-3-zonder-back-up). [Verslag](qa/2026-12-26-bundel-3.md).
6. **De grens na de migratie.** Gaat er iets mis voordat de database van de echte server is bijgewerkt, dan volgt de sessie zelf de terugweg zonder databasewissel: de vorige image terug (tak B in de prompt van bundel 2). Gaat er iets mis daarna, dan zet de sessie niet zelf terug uit de back-up. Die volledige terugweg is niet geoefend ([Michels keuze van 23 december](#dec-xxx-proeven-vervallen)). Ze doet wat de prompt van bundel 2 voor tak C op de echte server voorschrijft: stoppen, niets veranderen, een server die nog werkt laten draaien, de back-ups bewaren, en als eerste opschrijven of de server weg is.
7. **Verboden, met naam.** Zoeken naar een inlog of token van Michel. Een gebruiker, beheerder, sessie of token in de database van de echte server zetten of wijzigen. Zelf een token ondertekenen. De back-uptijd of een andere instelling van de echte server wijzigen om een back-up uit te lokken. Een eigen dump als back-up tellen. Kan de sessie niet langs de weg van punt 4 aan een geldige back-up en een geslaagde hersteltest komen, dan vervalt de uitrol in die ronde.
8. **Voorrang.** De prompt van de ronde zonder Michel gaat voor op de prompts van bundel 2 en 3 waar hij iets overslaat of een ja geeft. Op alle andere punten gaan die prompts voor, en bij twijfel geldt de strengste lezing. Vraagt een prompt Michel iets en staat het antwoord niet met naam als vooraf gegeven, dan is het antwoord nee of stop voor dat onderdeel. Een vraag overslaan is nooit doorgaan.

**Afgewezen:** de private build houden naast TestFlight (twee routes naar hetzelfde toestel, en Michel koos de eerste al twee rondes niet); in een ronde zonder Michel ook de back-up, de hersteltest of de proef met de kopie overslaan (dan is er geen bewijs dat teruggaan kan); een omweg naar een eigen back-up op de echte server (een beheerder of token maken is een schrijfactie op zijn server zonder back-up); de sessie na een mislukte migratie zelf laten terugzetten uit de back-up (niet geoefend, en het gooit weg wat er na de back-up veranderde).
**Terug te draaien:** Michel kan elk punt intrekken. Punt 1: de melding bovenaan de skill `pleya-tvbuild` weghalen en de verwijzingen terugzetten. Punt 3 tot en met 5 lopen vanzelf af als bundel 2 en bundel 3 op de echte server staan.
**Consequences:**

- Een tv-wijziging op echte hardware bekijken kost voortaan een TestFlight-build: uploaden, verwerken bij Apple en installeren via de TestFlight-app. Dat duurt langer dan een private build, en elke build gaat naar de hele interne testgroep in plaats van alleen naar Michels eigen Apple TV. De hardware-eindronde van de closure gebruikt dus ook een TestFlight-build.
- In een ronde zonder Michel wordt de echte server bijgewerkt zonder dat iemand kijkt. Wat alleen een mens ziet (labels, afspelen, ondertitels, de melding op de iPhone) is na zo'n uitrol niet bekeken en blijft open tot Michel het doet. Tot dan kan een fout die alleen op een scherm zichtbaar is op de echte server staan.
- Gaat de uitrol mis na de migratie, dan kan de echte server weg zijn of gegevens missen tot Michel antwoordt. Dat was al zo sinds 23 december; nieuw is dat hij er dan niet bij zit.
- De back-up waarop wordt uitgerold is hooguit een dag oud in plaats van een paar minuten. Wat daartussen veranderde staat alleen in de back-up die de server vlak voor de migratie maakt, en van die back-up is geen hersteltest gedaan.
- Tijdens de hersteltest staat een kopie van de volledige database van de echte server op de testserver, met alles wat daarin staat. Blijft de sessie halverwege steken, dan staat die kopie er nog tot iemand haar weghaalt; het verslag zegt dat dan.
- Bundel 3 komt in de regel een dag later dan bundel 2 op de echte server.
- `docs/DECISIONS.md` (dit besluit en de verwijzing in het mandaat), de prompts in `docs/plans/2026-12-21-pleya-afmaken/prompts/` (bundel 1 met een noot, bundel 2 stap 7.3, de nieuwe prompt `bundel-2-en-3-zonder-michel.md`), `PLAN.md`, `VOOR-MICHEL.md`, `docs/DESIGN-INDEX.md`, en de skills `pleya-tvbuild`, `pleya-verify` en `tvos-remote-input`.

<a id="dec-xxx-android-vier-keuzes"></a>
<a id="dec-xxx-android-bijwerken-vier-keuzes-inlog-companion-remote-titelmenu-en-drie-fouten-ook-op-apple-tv"></a>

## DEC-230: Android bijwerken, vier keuzes: inlog, Companion Remote, titelmenu en drie fouten ook op Apple TV

**Date:** 2026-12-24
**Status:** accepted (Michel, 24 december 2026, vier antwoorden op de vraagkaart, hier letterlijk): (a) K1, mag de knop Gebruik browser weg op het nieuwe inlogscherm van Android TV: "Ja, weg (Recommended)"; (b) K9, mogen drie fouten die ook op Apple TV zitten meteen op beide tv's worden hersteld, terwijl het goedgekeurde plan zei dat Apple TV niet verandert: "Ja, op beide tv's (Recommended)"; (c) K4, de rij voor de afstandsbediening in Mijn Pleya ook op de iPhone: "Ja, ook iPhone (Recommended)"; (d) K10, wat lang op OK drukken doet bij een titel in een collectie op tv: "Volledig menu, beide (Recommended)". Punt 5 is uitwerking van de regie en niet door hem bevestigd. Voorheen DEC-XXX (Android, vier keuzes).
**Roadmap:** A-27 (AN-6 en AN-8). Wijzigt de zin over iOS en tvOS in [het Android-plan](plans/2026-12-24-android/PLAN.md).
**Context:** De [dekkingskaart](plans/2026-12-24-android/DEKKINGSKAART.md) vergelijkt Android met Apple per scherm. Ze vond drie fouten die ook op Apple TV zitten, en acties die Android TV zou verliezen als het de nieuwe tv-schermen krijgt.
**Decision:**

1. **Eerste inlog op Android TV (K1).** Android TV krijgt het inlogscherm van Apple TV, met een QR-code en een code om over te typen. De knop Gebruik browser vervalt daar. *(Gecorrigeerd op 25 december 2026: voor Plex is er geen code om over te typen, zie de aanvulling onderaan.)*
2. **Drie fouten ook op Apple TV (K9).** Precies deze: de speler loopt vast bij Intro overslaan als de hoofdstukken open staan; Omlaag vanaf Afspelen of Shuffle doet niets in Collectie; bij Persoon ontbreekt het menu van lang op OK. Ze gaan op Apple TV mee met de volgende TestFlight-build. Een vierde fout valt hier niet onder. *(Uitgebreid op 24 december 2026, zie de aanvulling onderaan.)*
3. **Companion Remote (K4).** Mijn Pleya krijgt een rij Companion Remote op de Android-telefoon en op de iPhone. Op de iPhone komt die mee met de volgende TestFlight-build.
4. **Titelmenu in Collectie (K10).** Lang op OK opent op Android TV en Apple TV het volledige menu, met Verwijderen uit collectie als regel erin. Aan Michel voorgelegd gevolg: de instellingen lijstweergave en dichtheid gelden op Persoon en Collectie op Android TV dan niet meer, net als nu op Apple TV.

   **Aanvulling (Michel, 25 december 2026):** in Collectie klapt de kop op Apple TV en Android TV in zodra de focus in de titels staat, en gaat hij weer open bij de knoppen. Op Android TV begint de focus op Afspelen en sluit Terug het scherm meteen, zoals op Apple TV. Aanleiding: onder de hoge kop vielen naam en jaar van elke titel op Android TV buiten beeld, terwijl het oude scherm ze toonde. Antwoord op de vraagkaart, letterlijk: "Ja, op beide tv's (Recommended)". Gebouwd in AN-6d (#818).
5. **Volledige tv-kaarten blijft werken op Android TV.** Die instelling (`tvFullCardLayout`) is Michel niet voorgelegd. Het nieuwe scherm van Persoon en van Collectie moet haar op Android TV dus blijven volgen. Kan dat niet zonder onevenredig werk, dan gaat de vraag eerst terug naar Michel en blijft het oude scherm staan.

**Consequences:**

- AN-6a, AN-6b, AN-6c en AN-6d veranderen Apple TV. Elke zulke PR begint met een regel in `docs/tvos-fysieke-correctieronde.md` en levert tvOS-bewijs. Downloaden blijft op Apple TV weg.
- Wie op Android TV Persoon of Collectie als lijst of met een eigen dichtheid gebruikte, ziet daar straks het vaste raster.
- De test in `test/focus/secondary_action_focus_evidence_test.dart` die Gebruik browser op Android TV verwacht, verandert mee.
- Unified impact: gedeelde schermen voor alle bronnen; het titelmenu toont per bron wat die kan. Geen wijziging aan een protocol of server.

**Blijft open:** K2, K3, K5, K6, K7 en K8 in de dekkingskaart zijn niet voorgelegd. Ze staan daar met een aanbeveling voor later en houden dit werk niet op. Niets van dit besluit is al gebouwd of op een toestel gezien.

**Aanvulling op punt 1 (Michel, 25 december 2026):** punt 1 beloofde naast de QR-code een code om over te typen. Voor Plex is die er niet; de app toont daar alleen een QR-code, ook op Apple TV. Dat is aan Michel gemeld, met de vraag hoe hij het wil hebben nu de knop Gebruik browser weggaat. Hij antwoordde letterlijk: "Nu QR, code later (Recommended)". Zijn antwoord op K1 van 24 december ("Ja, weg (Recommended)") blijft gelden.

- Inloggen met Plex gaat bij de eerste inlog op Android TV nu alleen met de QR-code. De knop Gebruik browser is daar weg.
- Een korte code om over te typen komt later als aparte klus, voor Android TV en Apple TV samen. Daarvoor verandert de aanvraag bij Plex, dus die klus krijgt een eigen beveiligingsreview. In AN-6f verandert de aanvraag niet.
- Gevolg tot die tijd: wie geen telefoon of ander apparaat met camera heeft, kan bij de eerste inlog op Android TV niet inloggen met Plex, net als nu al op Apple TV. Jellyfin en Emby kunnen zonder camera, met naam en wachtwoord. Jellyfin heeft daarnaast Quick Connect, met een code om over te typen.

**Aanvulling op punt 2 (Michel, 24 december 2026):** bij het bouwen van AN-6b kwamen twee andere plekken boven waar de bediening in de speler vastloopt, op Apple TV en Android TV, en waar alleen Terug helpt. Op de vraag of die mee mochten, antwoordde Michel letterlijk: "Ja, en ook zulke fouten (Recommended)". De tekst van die optie: "Ik herstel beide op Apple TV en Android TV. Vind ik tijdens het Android-werk nog een plek waar de bediening vastloopt, dan herstel ik die ook op beide tv's en meld ik het achteraf. Vormkeuzes leg ik je nog steeds voor."

- De twee plekken: Omhoog vanaf de tijdlijn naar Intro overslaan zonder open strook (`PLR-SKIPBAR-1224`), en een hoofdstukgrens die passeert terwijl de selectie op een ver hoofdstuk staat (`PLR-STRIPSCROLL-1224`).
- Hiermee vervalt "Een vierde fout valt hier niet onder" uit punt 2, maar alleen voor plekken waar de bediening vastloopt. Een andere fout of een keuze over vorm of gedrag op Apple TV gaat nog steeds eerst naar Michel.
- Elke zulke fout krijgt een regel in `docs/tvos-fysieke-correctieronde.md`. Wat onder dit akkoord extra is gevonden, staat daar.

<a id="dec-xxx-korte-plex-code-op-tv"></a>

## DEC-231: Plex-inlog op tv met een korte code naast de QR, en eerst "Inloggen als <naam>?"

**Date:** 2026-12-25
**Status:** accepted (Michel, 25 december 2026, twee antwoorden op de vraagkaart, hier letterlijk): (a) hoe Plex-inlog op tv moet nu de knop Gebruik browser weggaat: "Nu QR, code later (Recommended)"; (b) of de tv na elke Plex-inlog eerst "Inloggen als [naam]?" mag vragen, met Doorgaan en Ander account, en pas na Doorgaan iets opslaat, op Apple TV en Android TV: "Ja, met bevestigvraag (Recommended)". Bij (b) stond als omschrijving: "Eén druk op OK extra per inlog". De punten 4 tot en met 7 zijn verdere uitwerking; de wachttijd, de vorm van naam en mailadres en het niet afmelden zijn niet door hem bevestigd.
**Roadmap:** A-27. Bouwt de "code later" uit de aanvulling op punt 1 van [DEC-230](#dec-xxx-android-vier-keuzes).
**Context:** De tv toonde alleen een QR-code; zonder camera kwam je er niet in met Plex. Plex kent twee soorten pins: een lange (`strong=true`) die alleen in een link past, en een korte van vier tekens die `plex.tv/link` vraagt. Een korte code is makkelijker te raden of mee te lezen. Wie hem als eerste invult, krijgt geen toegang tot het account van de kijker, maar koppelt zijn eigen account aan de tv.
**Decision:**

1. **Eén korte pin op tv.** Vraagt de tv een QR-code, dan maakt Pleya een gewone pin. De QR wijst naar `https://plex.tv/link/?pin=<code>` en dezelfde code staat er groot naast. Dat geldt bij de eerste inlog en bij Plex-account toevoegen. Telefoon, tablet, desktop en de browserweg houden de sterke pin.
2. **Eerst de vraag, dan pas opslaan.** Na elke Plex-inlog op tv, ook via de browser, staat er "Inloggen als <naam>?" met Doorgaan en Ander account. Tot Doorgaan staat de token alleen in het geheugen en wordt niets opgeslagen of geladen.
3. **Elke andere uitweg gooit de token weg.** Ander account, Terug, naar Jellyfin, het scherm sluiten en de app verlaten terwijl de vraag openstaat vergeten de token en melden hem af bij Plex. Staat er alleen nog een code, dan blijft die open als de app weg is; wordt hij dan gekoppeld, dan staat de vraag er bij terugkeer. Ander account toont daarna een nieuwe code. Lukt het ophalen van de naam niet, dan is er geen inlog, met de knop Opnieuw.
4. **De focus begint op Doorgaan, en de vraag luistert pas na 0,7 seconde rust.** Inloggen kost zo één druk op OK extra. Een druk voor het vorige scherm mag geen antwoord zijn. De wachttijd begint daarom bij het beeld waarin de vraag staat, begint opnieuw bij elke te vroege OK en ook bij terugkeer in de app. Dat geldt voor beide knoppen. Wie snel blijft doortikken geeft geen antwoord; na 0,7 seconde rust telt de eerstvolgende OK.
5. **De naam is niet te vertrouwen.** Hij komt van Plex: één regel, hooguit 24 tekens, zonder onzichtbare of richtingstekens. Eronder staat een afgeschermd mailadres (`s•••@e•••.com`), zodat een nagemaakte naam kan opvallen. Een volledig mailadres komt nooit op tv, ook niet als iemand het als naam gebruikt.
6. **Wat niet in logs en automation-gegevens komt.** De code, de token, de naam en het nummer van de pin. Wat in beeld staat, dus de code, de naam en het afgeschermde adres, is wel leesbaar voor VoiceOver en TalkBack; de code teken voor teken. Pleya schrijft die gegevens voor schermlezers nergens weg.
7. **Een account dat al op deze tv staat wordt niet afgemeld, ook niet als lid van een Plex Home.** Bij twijfel ook niet. Plex houdt sessies bij per account en apparaat; afmelden zou de bestaande verbinding kunnen meenemen. De nieuwe token wordt dan alleen vergeten.

**Consequences:**

- Inloggen kost op tv één druk op OK extra.
- De QR op tv is zo kort als de code ernaast. De bevestiging vangt dat op, niet de lengte.
- De wachttekst op tv noemt de browser niet meer. Verlopen en time-out hebben allebei een knop Opnieuw.
- Unified impact: alleen de Plex-inlog op tv. Jellyfin, Emby, Pleya Server en lokale mappen veranderen niet; geen protocol- of serverwijziging.

**Restrisico:** iemand kan een ander overhalen om de code van zíjn tv in te vullen en krijgt dan dat account. Dat hoort bij elke apparaatcode (RFC 8628, paragraaf 5.4) en een app kan het niet verhelpen. De tv noemt daarom alleen `plex.tv/link`. Het afgeschermde adres is een hulp bij het herkennen, geen bewijs.

**Nog niet bewezen:** alles is getoetst met een nagebootste plex.tv. Pas een echte proefinlog laat zien dat beide wegen de tv inloggen, hoe lang een code geldig is en of het afmelden (`DELETE /api/v2/users/signout`, bekend uit python-plexapi, niet uit de documentatie van Plex) de token intrekt.

<a id="dec-xxx-ok-op-een-film-in-verder-kijken-speelt-af"></a>

## DEC-232: Kort OK op een film in Verder kijken speelt op tv direct af

**Date:** 2026-12-25
**Status:** accepted (Michel, 25 december 2026, letterlijk antwoord "Vijf keer ja, ga door" op onder meer deze vraag: "mag kort op OK drukken bij een film [in Verder kijken op Apple TV] direct afspelen?"; en daarna op de vraag "Op Apple TV start kort OK op een film in Verder kijken straks direct het afspelen. Op Android TV opent nu nog de filmpagina. Wil je dat gelijk hebben?": "Ja, ook direct afspelen")
**Roadmap:** A-11.
**Context:** Een film in Verder kijken opende op tv zijn pagina; afspelen kostte een tweede druk. Een aflevering volgt de instelling Aflevering-actie, die standaard op afspelen staat.
**Decision:** Kort op OK drukken bij een film in Verder kijken op Apple TV en Android TV speelt die film direct af. Het gaat om films en om Verder kijken op tv, en om niets anders.
**Consequences:**

- Het geldt in de rij op Home en in "Alle N" van Verder kijken. De film begint op de bewaarde plek.
- De filmpagina blijft bereikbaar: OK ingedrukt houden en dan Meer info.
- Bestaande regels blijven gelden: de instelling voor Verder kijken op details opent de pagina, een titel met meer bruikbare bronnen zonder voorkeursserver vraagt eerst welke, en zonder bereikbare server verandert er niets.
- Met een afstandsbediening zonder lange druk en zonder menutoets start een film in Verder kijken altijd. De filmpagina is dan bereikbaar via Films, Zoeken of de instelling Actie voor Verder kijken op details.
- Afleveringen veranderen niet.
- Android TV deelt deze schermen en doet hetzelfde, ook de weg naar de filmpagina.
- Nog niet bewezen: niets is op een Apple TV of Android TV geprobeerd. Of ingedrukt houden met VoiceOver of TalkBack aan werkt, is niet bekend.

<a id="dec-xxx-melding-als-de-server-niet-antwoordt"></a>

## DEC-233: Melding als de server na 5 seconden niet antwoordt bij Afspelen

**Date:** 2026-12-25
**Status:** accepted (Michel, 25 december 2026, letterlijk antwoord "Vijf keer ja, ga door" op onder meer deze vraag: "mag Pleya na 5 seconden een melding tonen met 'Blijf wachten' en 'Nu afspelen'? Bij 'Nu afspelen' kun je een nieuwere kijkplek van een ander toestel kwijtraken."; en daarna op de vraag wat Pleya moet doen als de server na Blijf wachten helemaal niet antwoordt: "Opnieuw vragen")
**Roadmap:** A-12, RESUME-PLAY1.
**Context:** Afspelen vraagt eerst aan de server waar je gebleven was. Zwijgt die, dan gebeurde er 10 seconden tot enkele minuten niets.
**Decision:** Pleya toont na 5 seconden een melding met "Blijf wachten" en "Nu afspelen". Bij "Nu afspelen" kun je een nieuwere kijkplek van een ander toestel kwijtraken. Antwoordt de server na Blijf wachten helemaal niet, dan start Pleya niet vanzelf maar vraagt het nog een keer. Op telefoon, iPad en Mac is te zien dat Pleya nog wacht.
**Consequences:**

- De melding noemt dat nadeel zelf. Nu afspelen gebruikt de plek die het toestel kent.
- Komt het antwoord terwijl de melding staat, dan verdwijnt die en telt het antwoord. Op tv begint de focus op Blijf wachten. Terug of Menu stopt de start; op tv kan dat met Menu ook als de melding er niet staat.
- De 5 seconden tellen per start, vanaf de druk op de knop. Bij een serie met meer bronnen telt ook het wachten op de afleveringen van de gekozen server mee.
- Alleen Nu afspelen start zonder antwoord. Mislukt de vraag, ook binnen de eerste 5 seconden, dan start Pleya niet op de plek van het toestel maar vraagt het de server opnieuw: eerst elke seconde, na de melding hooguit eens per 5 seconden. Dit volgt uit Michels keuze "Opnieuw vragen": je raakt je kijkplek alleen kwijt als je zelf Nu afspelen kiest. Elke poging gebruikt de verbinding die er dan is, ook na een herverbinding.
- Offline kijken vraagt de server niets en start direct. Een film of aflevering die op het toestel is gedownload start direct als de vraag binnen 5 seconden mislukt. Van begin af start dan ook direct, want daar is geen kijkplek te verliezen.
- Gaat de app naar de achtergrond, dan vervalt een start die nog wacht; terug in de app staat er niets klaar en speelt er niets vanzelf. Dat geldt ook voor een verborgen of geminimaliseerd venster op de Mac. Het bedieningspaneel, een gesprek dat binnenkomt en een ander venster ervoor stoppen niets.
- Van begin af afspelen heeft geen kijkplek nodig, maar wacht bij een serie wel op de gekozen server. Zwijgt die, dan komt dezelfde melding met een eigen zin: Nu afspelen kan een andere server gebruiken.
- Een wachtende start vervalt voor wat de kijker daarna kiest: een andere titel, een download, een versie, van begin af, een zender of een film vanaf de telefoon. Alleen nog een keer gewoon Afspelen op dezelfde titel verandert niets.
- Niet veranderd: de speler vraagt het bestand aan dezelfde server; zwijgt die nog, dan komt er geen beeld.

**Nog niet bewezen:** alles is getoetst met een nagebootste server en nagebootste app-toestanden. Of de Mac een venster dat helemaal achter een ander ligt ook als verborgen meldt, is niet geprobeerd; dan vervalt een wachtende start daar ook. Geen toestel, geen VoiceOver of TalkBack, en `tvos.playback.silent-server` is niet gedraaid. Of dit de melding van 7 oktober (RESUME-PLAY1) verklaart, is niet bewezen.

<a id="dec-xxx-profielpoort"></a>

## DEC-234: Een profiel met pincode is pas na die pincode te beheren, en een Plex-pincode is ook offline te controleren

**Date:** 2026-12-25
**Status:** accepted (Michel, 25 december 2026, letterlijk antwoord "Vijf keer ja, ga door" op vijf vragen, waarvan deze twee hier gelden):

1. "mag je een profiel met pincode alleen nog na die pincode wijzigen of wissen? En mag je een Plex-account alleen afmelden na de pincode van de beheerder, als die er een heeft?"
2. "mag Pleya na een goede invoer een controlewaarde veilig op het toestel bewaren? Dan is de pincode van een Plex-profiel ook offline te controleren."

Voorheen DEC-XXX (profielpoort).

**Roadmap:** A-02, branch 1 van het [plan](plans/2026-12-22-a-02-rechten/PLAN.md) (K1 en K2).

**Decision:**

1. Een profiel met pincode is alleen na die pincode te wijzigen of te wissen. Een Plex-account is alleen af te melden na de pincode van de beheerder, als die er een heeft.
2. Na een goede invoer bewaart Pleya een controlewaarde veilig op het toestel, zodat de pincode van een Plex-profiel ook offline te controleren is.

**Uitwerking, niet door Michel gekozen.** Dit volgt de aanbeveling uit het plan of vult haar aan. Het is hem apart gemeld.

- Tot de eerste goede invoer online is er geen controlewaarde en verandert een offline start niet. Is de waarde er wel, dan vraagt een offline start de pincode van een beschermd Home-profiel ook als "profiel kiezen bij openen" uitstaat.
- De controlewaarde is er alleen om een profiel te openen. Beheren en afmelden controleert plex.tv. Is plex.tv onbereikbaar, dan is een beschermd Home-profiel niet te beheren en een account met een beschermde beheerder niet af te melden. Het scherm zegt dat.
- Is niet bekend wie de beheerder van een Plex Home is, en heeft iemand daarin een pincode, dan is het account niet af te melden.
- Accepteert Plex de aanmelding van een account niet meer, dan is opnieuw inloggen op datzelfde account mogelijk zonder pincode, ook vanuit de profielkiezer. De inlog is zelf het bewijs. Pleya vergelijkt het vaste account-id van Plex; een ander account wordt geweigerd en verandert niets. Opnieuw inloggen opent geen profiel: daarna geldt gewoon de pincode.
- Pincode vergeten betekent volledig uitloggen. Dat vraagt geen pincode.
- Een verbinding toevoegen, wijzigen of verwijderen voor een profiel telt als wijzigen, ook via Instellingen. Een gedeelde verbinding wijzigen, of een verbinding van het hele toestel verwijderen, vraagt de pincode van elk beschermd profiel dat haar gebruikt.
- Een gegeven pincode vervalt als de app op de achtergrond is geweest of als een ander profiel actief is geworden. Vlak voor een wijziging wordt dat opnieuw bekeken, ook als er nog een vraag of een vervolgscherm openstond.
- Na het wissen van het actieve profiel, of het afmelden van zijn account, is niemand actief en opent de profielkiezer. Wie daarna kijkt is een keuze, met de pincode van dat profiel.
- De verplichte profielkiezer sluit alleen met een gekozen profiel. Een afspeelstart die dan nog op de server wacht (DEC-233), vervalt.
- Een foute pincode offline vertraagt de volgende poging: de eerste is vrij, daarna 10 seconden, telkens verdubbeld tot hooguit 2 minuten.
- De controlewaarde is een trage afleiding (Argon2id) met een eigen salt per profiel, versleuteld in de bestaande kluis. Ze staat niet in de voorkeuren, de logs, iCloud, de inlogkopie op Apple TV of een export.
- Weigert Plex de pincode die op het toestel bekend was, dan vervalt de waarde en vraagt het profiel eerst een goede invoer online. Haalt iemand de pincode bij Plex weg, verdwijnt het profiel uit het Home of wordt het account afgemeld, dan gaat de waarde weg. Wijzigt iemand de pincode bij Plex, dan geldt op dit toestel offline de oude tot de nieuwe hier één keer online is ingevoerd, of tot Plex de oude hier online heeft geweigerd. Alleen weer verbinding hebben is niet genoeg: Plex meldt niet dat een pincode is gewijzigd. Een vervaltermijn is er niet.

**Consequences:**

- Een link vanaf het beginscherm van de tv wacht tot het profiel gekozen is en vervalt als een ander profiel gekozen wordt, ook bij een koude start.
- De database krijgt een tabel erbij (versie 24).
- Unified impact: profielen staan boven de backends. De pincode van Plex Home is het enige backendspecifieke pad. Pleya Server-profielen hebben geen pincode en veranderen niet.

**Nog niet bewezen:** getoetst met een nagebootste plex.tv. De pincode met de Siri Remote en offline starten op iPhone en Apple TV vragen een echt toestel. Ook hoe lang de afleiding van de controlewaarde duurt, is alleen daar te meten.

## DEC-235: Series ordenen op de laatst toegevoegde inhoud (Series-tab en Alle series)

**Date:** 2026-12-08
**Status:** accepted (Michel, 8 december 2026: een serie met een nieuw seizoen of een nieuwe aflevering hoort weer bovenaan de Series-tab, en Alle series krijgt een sortering op de nieuwste aflevering). Dat is zijn keuze: de volgorde in punt 1 en dat de sortering van punt 5 er is. Al het andere hieronder is technische uitwerking, niet door Michel gekozen. Het nummer volgt bij de merge (AGENTS.md).
**Roadmap:** A-06.

Voorheen DEC-XXX (Series ordenen op de laatst toegevoegde inhoud).

**Context:** Melding van Michel, 8 december 2026: "Nieuw seizoen en nieuwe aflevering" van drie bestaande series stond op Home in de Plex-rij "Onlangs toegevoegd in Series", maar niet bovenaan "Recent toegevoegde series" op de Series-tab. Die rij (`DataAggregationService.getLatestShowsFromAllServers`) sorteerde op de eigen `addedAt` van de serie, de dag dat de serie voor het eerst op de server kwam. Dat was bewust zo gebouwd (commit dabe6ad0e) om te voorkomen dat afleveringen de rij vullen, maar een nieuw seizoen veranderde daardoor niets aan de plek van de serie.

**Decision:**

1. De rij blijft één kaart per serie, nooit een seizoen of aflevering, met dezelfde ontdubbeling over servers en hooguit 12 kaarten. De volgorde is voortaan wanneer er voor het laatst iets bij de serie kwam: de serie zelf, een seizoen of een aflevering, over alle servers heen.
2. `MediaItem` krijgt het optionele veld `lastContentAddedAt` (epochseconden, zoals `addedAt`). `addedAt` blijft de dag dat de serie zelf binnenkwam, omdat andere schermen (onder meer de nieuw-markering) daarop leunen. De rij sorteert op `lastContentAddedAt`, en zonder dat veld op `addedAt`.
3. Per backend:
   - Plex heeft geen vraag op serieniveau. De client vouwt `/library/recentlyAdded` (100 items: afleveringen, seizoenen, films en series door elkaar) op de serie waar elk item bij hoort: een seizoen via `parentRatingKey`, een aflevering via `grandparentRatingKey`. Per serie telt de nieuwste `addedAt`. Een seizoen telt met zijn eigen `addedAt`, niet met `updatedAt`: die laatste verschuift ook bij een metadata-verversing en zou een serie zonder nieuwe inhoud naar boven halen. Of Plex een nieuwe aflevering in een bestaand seizoen als aflevering in de lijst zet of onder een seizoen met een oude `addedAt` schuift, is nog te verifiëren op een echte server. Alleen de series die de rij nodig heeft worden geladen: wat de rij toont plus een marge van 4 (16 bij 12 kaarten), na het weglaten van verborgen bibliotheken. Series die niet zelf in de lijst staan komen in één lichte aanvraag `/library/metadata/{k1,k2,...}` met `includeGuids=1`, zonder bestandscontrole, streams, recensies, hoofdstukken en markers. Weigert de server de gebundelde sleutels zelf (400, 404, 413 of 414, bijvoorbeeld een te lange URL), dan volgt per serie dezelfde lichte aanvraag. Hetzelfde geldt voor de series die in het antwoord ontbreken, en voor alle series als het antwoord geen lijst van Plex is. Bij een server die niet antwoordt, een time-out, 401, 403, 408, 429 of een 5xx volgen geen losse aanvragen. De 100 items kunnen vol staan met films of met afleveringen van één serie. Daarom vraagt de client er altijd de 50 series naast die zelf het laatst binnenkwamen (`/library/all?type=2`, de vraag van vóór dit besluit). Die staan allemaal in het antwoord, zonder dubbele, op hun nieuwste toevoeging uit de lijst of anders op hun eigen `addedAt`. De rij is daardoor nooit korter dan met de oude vraag alleen, ook als de lijst of het laden van series mislukt. Komt er niets terug terwijl de lijst wel series noemt, of terwijl een van de twee vragen mislukte, dan is dat een fout. Niet gekozen: de afleveringen per tv-bibliotheek vragen (`type=4`), want dat is op geen echte Plex gemeten.
   - Jellyfin en Emby vragen series op met `SortBy=DateLastContentAdded` en `Fields` met `DateLastMediaAdded`; dat veld wordt `lastContentAddedAt`. Jellyfin via `/Items?userId=`, Emby via `/Users/{id}/Items`, zoals `listPlayedItemsOf`. Verbergt het profiel een bibliotheek, dan gaat dezelfde vraag per zichtbare bibliotheek, met `ParentId`. Emby (4.10.3.0, gemeten) sorteert goed maar stuurt bij een serie geen datum; die leest de client uit de nieuwste afleveringen (`lib/services/episode_date_scan.dart`, tot 900, hooguit 6 seconden). Lukt dat niet, dan staan de series er zonder die datum, op de dag dat ze binnenkwamen. Jellyfin 10.10.7 (gemeten) werkt bij een nieuwe aflevering van een bestaande serie noch de datum noch de volgorde bij; daar blijft de serie staan waar ze stond.
   - De `recently_added`-hub van Pleya Server bevat films en afleveringen, nooit series. De oude filter op series gaf daardoor op een echte server een lege rij. Nu vouwt de client de afleveringen op dezelfde manier als bij Plex op hun serie (`lib/media/recent_show_additions.dart`, gedeeld). Elke serie kost daarna een eigen `GET /items/{id}`: de hub-pagina onthoudt de ouders wel, maar `fetchItem` leest daar niet uit. Daarom laadt ook deze client niet meer series dan de rij nodig heeft. Geen protocolwijziging.
   - Lokale mappen en Pleya Share blijven leeg teruggeven.
4. Faalt het ophalen bij een server, of is het antwoord geen lijst van de server, dan blijft de rij van de andere servers staan en komt de fout met de server erbij in het log. Die server telt niet als geslaagd, zodat een stille verversing de rij houdt die er stond. Op Home wacht de rest niet op deze rij: de hubs verschijnen zodra ze binnen zijn, de rij zodra hij binnen is. De ronde telt pas als volledig (en de persoonlijke rijen, die titels uit deze rij weglaten, starten pas) als ook deze rij binnen is.
5. Alle series krijgt de sortering "Nieuwste aflevering" (`UnifiedCatalogSort.latestEpisode`, veld `lastContentAdded`), alleen aflopend: de serie die het laatst iets nieuws kreeg staat bovenaan. De telefoon toont hem in het sorteerblad en Apple TV als rij op de sorteerpagina, zonder richtingpijl. Op Alle films verschijnt hij nooit.
   - Plex sorteert zelf op `episode.addedAt` ("Last Episode Date Added"), maar alleen als de bibliotheek die sleutel in `/library/sections/{id}/sorts` noemt (`LibraryMenuSupport`). Een Plex-serie draagt die datum niet. Een lijst van recent toegevoegd over de hele server (200 items, films inbegrepen) kan series onder dat venster niet dateren: elke grens die je daaruit afleidt, zet ze in één richting verkeerd. Daarom leest `PlexClient.fetchLibraryPagedContent` bij deze sortering de afleveringen van de bibliotheek zelf, nieuwste eerst: `/library/sections/{id}/all?type=4&sort=addedAt:desc`, in pagina's van 300 en zonder `includeGuids` (`lib/services/episode_date_scan.dart`). Dat gebeurt alleen als de vraag `LibraryQuery.dateLastContent` meegeeft. Alleen de catalogus van Alle series zet die vlag; de bibliotheektab gebruikt dezelfde Plex-sortering maar leest geen afleveringen, en de sectie `shared` heeft geen eigen afleveringenstroom en wordt overgeslagen. De eerste aflevering van een serie in die stroom is haar nieuwste, en Plex ordent de series in dezelfde volgorde als waarin ze daar voor het eerst voorkomen. De client leest maar zo ver als nodig is om elke serie op de huidige pagina te dateren, tot hooguit 3000 afleveringen per bibliotheek per catalogusronde. Tot die grens zijn de datums exact. Een serie die de leesronde niet heeft bereikt (grens, mislukte aanvraag of geen tijd meer) krijgt geen `lastContentAddedAt` en sorteert op de datum van de laatst gelezen aflevering (`lastContentSortKey`): de stroom loopt van nieuw naar oud, dus haar nieuwste aflevering is niet later dan die. Dat geldt zodra er in deze ronde één aflevering gelezen is, ook oplopend. Alleen als er nog geen enkele aflevering gelezen is, of als de hele stroom gelezen is zonder de serie tegen te komen (dan heeft ze geen aflevering), gaat een serie zonder datum en zonder sleutel mee. De eerste pagina van een catalogus begint een nieuwe leesronde, dus herladen leest opnieuw; volgende pagina's gaan verder waar de vorige stopte, ook als ze worden gevraagd terwijl de vorige nog leest. Een eerste pagina die op de time-out van de catalogus is gestrand (`AbortController.timedOut`) en binnen 30 seconden na die time-out opnieuw wordt gevraagd in dezelfde catalogusronde (`LibraryQuery.catalogRun`, nieuw bij elke reset of verversing), gaat verder met dezelfde leesronde in plaats van opnieuw te beginnen. Na een andere afbreking (verversen, scherm dicht), in een nieuwe catalogusronde of later dan 30 seconden na de time-out begint een nieuwe leesronde, zodat geen oude datums blijven hangen. Een nieuwe leesronde stopt de oude na de aanvraag die nog loopt. Een diepe pagina zonder eerste pagina in deze ronde leest niets en gaat zonder datums door. Een pagina wacht hooguit 6 seconden op de datums, en nooit langer dan tot één seconde voor de time-out van de pagina, gerekend vanaf het begin van haar eigen ophaling, binnen de 10 seconden die de catalogus een pagina geeft (`MediaServerTimeouts.unifiedCatalogLibraryPage`); wat dan nog niet gedateerd is gaat zonder datum mee, en de leesronde loopt door voor de volgende pagina. Elke leesaanvraag krijgt de afbreekknop van de pagina mee. Het einde van de stroom volgt uit `totalSize` van de server, niet uit een korte pagina. Lukt een aanvraag niet, dan houdt de pagina de datums die al gelezen waren, krijgen de andere series de datum van de laatst gelezen aflevering als sleutel en probeert de volgende pagina het opnieuw. Een kaart toont alleen een datum die de server gaf, en de afgeleide sleutel wordt nooit opgeslagen.
   - Jellyfin en Emby sorteren op `DateLastContentAdded` en krijgen `DateLastMediaAdded` in `Fields`. Voor Emby leest de client de datums uit de afleveringen van de bibliotheek, met dezelfde leesronde als bij Plex.
   - De merge over servers leest `lastContentAddedAt`, en zonder dat veld `addedAt`. Binnen één bibliotheek mag die datum nooit tegen de volgorde van de server zelf in gaan: aflopend stijgt hij nooit boven de titel ervoor, ook niet over een paginagrens (`UnifiedSourceCursor.monotonicKey`). Een titel die dat wel zou doen, wordt gesorteerd op de datum van de titel ervoor (`lastContentSortKey`); de datum op de kaart blijft die van de server. Een serie zonder enige datum (geen `lastContentAddedAt` en geen `lastContentSortKey`: van haar bibliotheek was nog geen aflevering te lezen, of Jellyfin stuurde geen `DateLastMediaAdded`) zegt niets over haar laatste aflevering, alleen over haar plek bij de server. Zij krijgt de sleutel van de titel ervoor, en aan de kop van de bibliotheek de laagste sleutel in de sorteerrichting (0 aflopend, 253402300799 oplopend). Ze verlaagt de vloer voor de titels erna nooit. Een bibliotheek waarvan de datums nog niet binnen zijn, komt zo na alles wat wel gedateerd is in plaats van erboven: een trage of falende Plex zette eerder een hele pagina bovenaan. Dat kost een juiste plek voor de series van die pagina zolang hun datums ontbreken; boven een andere server springen op een gok weegt zwaarder. De dag dat de serie binnenkwam telt hier niet: een mislukte leesronde trok zo de hele Plex-bibliotheek onder een Jellyfin-serie. Een titel die geen serie is (een collectie in de rij) verschuift de vloer ook niet. Hij krijgt de sleutel van de titel ervoor, en aan de kop van de bibliotheek die van de eerste gedateerde serie na hem op dezelfde pagina, zodat hij de series achter hem niet onder een andere server houdt. Alleen op een pagina zonder gedateerde serie krijgt hij de laagste sleutel. Apple TV toont onder de kaart van een groep de nieuwste datum die een van de bronnen meldt, en niets als geen bron er een meldt.
   - Pleya Server heeft geen sortering op de nieuwste aflevering in het protocol, en lokale mappen ook niet. Een catalogus waar een van die twee aan meedoet biedt de sortering niet aan: de mogelijkheden van de backends worden gedoorsneden, dus één Pleya Server-seriebibliotheek naast Plex verbergt hem voor de hele catalogus. Dat blijft zo; een sortering die alleen voor een deel van de bibliotheken werkt is een vervolgpunt. Een opgeslagen keuze valt daar, en op Alle films, terug op Recent toegevoegd (de dichtstbijzijnde volgorde) zonder te worden overschreven, en alleen als ook dat niet kan op titel.
   - De lokale index beantwoordt deze sortering niet (hij bewaart de datum niet) en laat de vraag aan de server.

**Afgewezen:** (a) `addedAt` van de serie overschrijven met de datum van de nieuwste aflevering: de nieuw-markering en andere sorteringen zouden dan een oude serie als nieuw zien. (b) Per Plex-serie de volledige `fetchItem` (`/library/metadata/{id}` met bestandscontrole, streams, recensies, hoofdstukken en markers): dat is de aanvraag van een detailscherm, en met tot twintig series per server werd de rij er traag van. De gebundelde lichte aanvraag levert alles wat een kaart nodig heeft. (c) Afleveringskaarten in de rij toelaten: dat is de rij die Home al heeft. (d) Voor Alle series per Plex-serie de afleveringen opvragen om de datum te vinden: een aanvraag per kaart, terwijl één lijst van recent toegevoegd de bovenkant al exact maakt. (e) Nieuwste aflevering ook oplopend aanbieden: een serie die jaren niets kreeg bovenaan heeft geen doel. (f) Voor een Plex-seizoen `updatedAt` gebruiken in plaats van `addedAt`: zie punt 3.
**Consequences:** nieuw `lib/media/recent_show_additions.dart`; `MediaItem` krijgt de velden `lastContentAddedAt` en `lastContentSortKey` (codegen). Bekende vervolgpunten: bij een koude start van Home kan de rij "Recent toegevoegde series" later binnenkomen dan de hubs en de rijen eronder iets laten verspringen; en `applyUpdatedSourceItem` in de catalogus vervangt een titel door de nieuwe versie van de server, waarmee de afgeleide `lastContentSortKey` verdwijnt tot de volgende pagina-ophaling. Uit de vierde reviewronde: de afleveringsronde is per bibliotheek gedeeld, dus twee catalogi die tegelijk dezelfde Plex-bibliotheek op deze sortering lezen, zetten elkaar bij pagina 0 opnieuw in en lezen dubbel (de datums blijven juist); en wordt tijdens een ronde een aflevering verwijderd, dan schuift de paginering een plek op en kan een serie op haar op een na nieuwste aflevering of op de leesgrens worden gedateerd. Bewijs: `test/services/data_aggregation_bridge_test.dart` (een oude serie met een nieuwe aflevering staat boven een nieuwere serie zonder nieuwe inhoud, over Plex en Jellyfin heen; faalt op de oude code. Verder: één lichte Plex-aanvraag voor 16 series bij 12 kaarten, per serie bij een geweigerde bundel of een onvolledig antwoord, op Plex nooit korter dan de nieuwste series alleen, een verborgen bibliotheek wordt niet geladen, Emby via `/Users/{id}/Items` zonder `userId`), `test/services/unified_catalog/catalog_sort_merge_test.dart` (datum stijgt niet binnen één bibliotheek, Plex en Jellyfin samen, over pagina's), `test/providers/discover_provider_test.dart` (hubs wachten niet op deze rij), `test/media/recent_show_additions_test.dart`, `test/pleya_server/pleya_server_browse_test.dart`, `test/services/catalog_latest_episode_sort_test.dart` (Plex dateert exact uit de afleveringen van de bibliotheek zonder `includeGuids`, stopt zodra de pagina gedateerd is, leesgrens, herladen leest opnieuw, oude serie met nieuwe aflevering tegen Jellyfin, een bibliotheek zonder gelezen aflevering komt onder Jellyfin en niet erboven, een serie die de leesronde niet bereikte sorteert onder de laatst gelezen aflevering (aflopend en oplopend), bibliotheektab, `shared` en een diepe pagina lezen niets; Jellyfin-aanvraag en datum), `test/services/episode_date_scan_test.dart` (tijdslimiet met een trage lezer en met een trage pagina-ophaling, alleen een recente time-out gaat verder en verversen of een oude time-out niet, sleutel van de laatst gelezen aflevering, een nieuwe ronde stopt de oude, afbreekknop per aanvraag, pagina 2 tijdens pagina 1 deelt de ronde, gedeeltelijke datums na een fout, einde op `totalSize`), `test/services/unified_catalog/unified_catalog_sort_test.dart` (aanbod per soort en backend, sleutel per server, merge over twee servers) en `test/widgets/mobile/mobile_catalog_sort_sheet_test.dart`. Op 26 december 2026 gemeten tegen echte servers in Docker met verzonnen media: Jellyfin 10.11.11 en Emby 4.10.3.0 zetten een serie met een nieuwe aflevering vooraan in de rij en in de sortering, Jellyfin 10.10.7 niet (zie punt 3). Niet tegen een echte Plex gecontroleerd, en niet op een toestel bekeken. **Unified impact:** de rij combineert alle servers op één tijdas, en de sortering van Alle series werkt over Plex, Jellyfin en Emby samen; met Pleya Server of een lokale map in de catalogus is hij er niet.

<a id="dec-xxx-bundel-3-zonder-back-up"></a>

## DEC-236: Bundel 3 ging naar de echte server zonder back-up van schema 42

**Date:** 2026-12-26
**Status:** accepted (Michel, 26 december 2026, 17:13 CET, in de Mac-sessie van bundel 3, letterlijk: "Laat de backup zitten"). Punt 1 is die keuze. Punt 2 en 3 zijn uitwerking van de regie, niet apart door hem bevestigd.
**Roadmap:** regie; raakt C-05 (S2.15) en A-21 (bundel 3). Wijkt voor één uitrol af van punt 5 van [DEC-229 (TestFlight en een ronde zonder Michel)](#dec-xxx-altijd-testflight-en-ronde-zonder-michel).

Voorheen DEC-XXX (bundel 3 zonder back-up).

**Context:** Punt 5 van DEC-229 vroeg voor bundel 3 een nachtelijke back-up van na bundel 2 (schema 42), hooguit 24 uur oud, met een geslaagde hersteltest op de testserver. Bundel 2 kwam op 26 december om 12:46 CET op de echte server. Om 17:08 CET was de nieuwste nachtelijke back-up die van 03:30 CET, met schema 40. Een back-up van schema 42 was er dus nog niet; die zou er op zijn vroegst de volgende nacht zijn. Bundel 3 was die dag al geslaagd op de testserver: ketenproef 24 van 24, de terugweg naar de vorige image geoefend, en opnieuw uitgerold ([verslag](qa/2026-12-26-bundel-3.md)).
**Decision:**

1. **Gekozen door Michel.** Bundel 3 gaat op 26 december naar de echte server zonder back-up van schema 42 en zonder hersteltest van 42 naar 42.
2. **Alleen deze uitrol.** De keuze geldt voor bundel 3 en voor niets anders. Punt 3 tot en met 5 van DEC-229 zijn afgelopen nu beide bundels op de echte server staan. Een volgende bundel vraagt opnieuw zijn ja, een geldige back-up en een geslaagde hersteltest.
3. **Wat open blijft.** Een volgende sessie gaat na of de eerstvolgende nachtelijke back-up geslaagd is en schema 42 heeft, en doet daarvan de hersteltest op de testserver.

**Afgewezen:** wachten tot na de eerstvolgende nacht, zoals punt 5 voorschreef (Michel koos anders); een eigen dump of een uitgelokte back-up als back-up tellen (verboden in punt 7 van DEC-229).
**Terug te draaien:** de keuze zelf niet, de uitrol is gedaan. Teruggaan naar de vorige image kan zonder herstel, want bundel 3 wijzigt de database niet; dat is op de testserver geoefend.
**Consequences:**

- Raakt de database beschadigd voordat er een nachtelijke back-up van schema 42 is, dan is alles van na 26 december 03:30 CET niet uit een nachtelijke back-up terug te halen. De server maakte op 26 december vlak voor de migratie van bundel 2 zelf nog een back-up (schema 40); wat daarna veranderde staat in geen enkele back-up tot de eerstvolgende nachtelijke.
- Van een back-up van schema 42 is nog geen herstel bewezen.
- De bestaande back-ups zijn behouden.
- Unified impact: geen. Dit gaat over de uitrol van Pleya Server, niet over de app of de backends.

<a id="dec-xxx-web-pwa"></a>

## DEC-237: Pleya Web is als app te installeren, en de service worker bewaart alleen de schil

**Date:** 2026-12-26
**Status:** accepted voor de richting (Michel, 26 december 2026, letterlijk: "Ik wil ook een pwa van pleyaserver maken."). De uitwerking hieronder koos hij niet; ze is hem apart gemeld, met vier open keuzes.
**Roadmap:** C-05, taak S7.7; roadmap deviation van 26 december 2026.

Voorheen DEC-XXX (web-app).

**Context:** Pleya Web draait in de browser. Wie hem op het beginscherm van een telefoon of in het dock wil, kreeg een bladwijzer met de adresbalk erbij. Een service worker kan daarnaast antwoorden bewaren, en dat is bij een mediaserver met meer profielen het risico: wat de een ophaalt, mag een ander op hetzelfde toestel niet terugvinden.

**Decision:** Pleya Web krijgt een manifest en een service worker, zodat een browser hem als app kan installeren. De worker bewaart alleen de statische schil van de build.

**Uitwerking, niet door Michel gekozen.**

- In de schil zitten de bestanden die de build zelf opsomt: `_app/immutable`, de letters, de merkbeelden en de stijl van de offlinepagina. Geen HTML en geen manifest.
- De worker antwoordt niet op een verzoek naar `/pleya/`, `/mcp`, `/healthz` of `/readyz`, niet op een verzoek met een Authorization- of Range-header, niet op iets anders dan GET en niet op een andere origin. De regel is een toelatingslijst: wat niet letterlijk in de lijst van de build staat en geen paginanavigatie is, gaat ongemoeid naar het netwerk. Artwork, streams, ondertitels en elk API-antwoord komen dus nooit in de Cache Storage.
- Afmelden en van profiel wisselen wissen daarom niets in die opslag. Een test leest haar na een sessie terug.
- Een paginanavigatie gaat eerst naar het netwerk. Alleen zonder netwerk komt er een korte pagina "Geen verbinding met de server", in het Nederlands of Engels naar de taal van de browser. De taalkeuze en het thema uit de app staan in localStorage en daar kan een worker niet bij; de pagina is donker.
- Installeren is alles of niets. De server geeft voor een pad dat geen bestand is de app terug met status 200, dus de worker keurt elk schilbestand zelf: een foutstatus, een omleiding of een inhoudstype dat niet bij het soort bestand past (HTML of JSON voor een codebestand bijvoorbeeld) laat de installatie mislukken. De soorten bestanden staan op een toelatingslijst; een soort dat er niet op staat komt niet in de schil. Een beeld mag elk beeldtype hebben, omdat een laag ervoor het mag omzetten. Er blijft dan geen halve cache achter, de vorige worker werkt door, en de browser probeert het bij een volgende laadbeurt opnieuw.
- Elke build heeft een eigen cache. Een nieuwe worker wacht niet op het sluiten van oude tabbladen, neemt ze over en gooit de schil van de vorige build weg. Omdat index.html nooit in de cache staat, levert een bijgewerkte server bij de eerste herlaadbeurt de nieuwe app; dat is dezelfde reden als `no-cache` op index.html.
- De server geeft `service-worker.js` en `manifest.webmanifest` `Cache-Control: no-cache`, en het manifest het type `application/manifest+json`. De worker staat in de wortel en beheert de wortel, dus er is geen `Service-Worker-Allowed`. Geen nieuw endpoint, geen capability, geen protocolwijziging.
- De CSP noemt `worker-src 'self'` en `manifest-src 'self'`. `default-src` dekte beide al; met naam volgt een worker een latere verruiming van `script-src` niet stil.
- De koppeling naar het manifest draagt `crossorigin="use-credentials"`. De server zelf geeft het manifest zonder inlog; staat er een toegangslaag met een cookie voor, dan is de app zonder dat attribuut daar niet te installeren.
- Op iPhone en iPad is de statusbalk `black`: ondoorzichtig boven de pagina, zodat niets onder de klok of de notch valt. De onderrand loopt al via `env(safe-area-inset-bottom)`.
- De iconen (192, 512, maskable 512 en 180 voor iOS) komen uit `scripts/gen_brand_assets.py`.

**Consequences:**

- De tweede laadbeurt haalt de schil uit de cache. Zonder netwerk is er geen app en geen catalogus, alleen de melding.
- Wie later iets van een gebruiker wil bewaren (offline kijken, artwork) heeft een nieuw besluit nodig, met wissen bij afmelden en profielwissel erbij.
- Bestaande e2e-tests draaien nu met een actieve worker. Een navigatie loopt daardoor via de worker; verzoeken naar de API niet.
- Unified impact: geen. Dit raakt alleen de webclient en twee headers in de webhandler van de server; de Flutter-app en de backends veranderen niet.

**Bekende grenzen:**

- Een service worker werkt alleen via https, of op het toestel zelf via localhost. Wie Pleya thuis opent via http en een IP-adres krijgt geen worker en geen offlinepagina, en kan in Chromium niet installeren. De web-app zelf werkt daar gewoon.
- Een worker ziet geen verschil tussen "geen netwerk" en "het certificaat wordt niet vertrouwd". Verloopt een certificaat nadat de worker geinstalleerd is, dan staat er "Geen verbinding met de server" terwijl de server draait, en de waarschuwing van de browser blijft uit.
- De schil is ruim 230 bestanden, ongeveer 3 MB, en wordt na elke nieuwe build opnieuw opgehaald, ook de beheerschermen.
- Manifest en offlinepagina gaan uit van de wortel. Onder een subpad klopt dat niet; de web-app draait nergens onder een subpad.
- Wie teruggaat naar een server van voor deze wijziging houdt de oude worker en zijn schil tot de sitegegevens gewist worden of er weer een nieuwere server staat. De app werkt in de tussentijd, omdat elke navigatie naar het netwerk gaat.

**Niet in deze versie, open keuzes voor Michel:** meldingen via web push, offline kijken of downloads, een eigen installatieknop in de web-app, en achtergrondsynchronisatie.

**Nog niet bewezen:** alles is gemeten in Chromium tegen de echte serverbinary op een testmachine. Op een echte iPhone of iPad is niets geprobeerd: toevoegen aan het beginscherm, de statusbalk en de veilige randen, of de inlog blijft staan in de geinstalleerde app, afspelen en volledig scherm, de offlinepagina in vliegtuigstand, en of een serverupdate doorkomt in een app die op de achtergrond stond. Dat staat als deel G in de toestelronde. Installeren achter een toegangslaag is ook niet geprobeerd.

<a id="dec-xxx-seriekeuze-gedeeld"></a>

## DEC-239: De seriekeuze voor audio en ondertitels geldt ook voor de kopie op een andere server, alleen bij hetzelfde TMDB- of TVDB-nummer

**Date:** 2026-12-27
**Status:** accepted (Michel, 27 december 2026). Op de vraag of de keuze per serie ook bewaard mag worden onder de gedeelde identiteit van de serie, "alleen als vaststaat dat het dezelfde serie is (zelfde TMDB- of TVDB-nummer), nooit op titel en jaar", antwoordde hij: "Ja, bouwen". Het geldt voor audio en ondertitels.
**Roadmap:** A-12.

Voorheen DEC-XXX (seriekeuze gedeeld).

**Context:** Melding van Michel op 27 december 2026 (build 473, Apple TV): bij een Nederlandse serie staat het Engelse spoor aan, hij zet het op Nederlands, en de volgende aflevering staat weer op Engels. Nagebootst in een test: de keuze stond op Plex onder de show-GUID en op Pleya Server onder server, account en serie-id, zodat de twee kopieen van dezelfde serie elkaars keuze niet vonden; de profieltaal (Engels, overgenomen uit het Plex-profiel) koos dan. Binnen een server ging het goed. Of dit het geval van de melding was, is niet op het toestel vastgesteld; Michel startte de volgende aflevering vanuit Verder kijken. [DEC-096](#dec-096) lid 7 wil een gedeelde voorkeur waar de identiteit betrouwbaar is, en verbiedt een samenvoeging op titel en jaar; Pleya Server-afleveringen droegen geen identiteit waarop dat kon.
**Decision:** (1) Een bewuste keuze wordt bewaard onder de sleutel van de server, zoals altijd, en onder elk nummer van de serie dat de server kent (`show:tmdb:<nummer>` en `show:tvdb:<nummer>`), in dezelfde opslag en in de tokenvorm die de identiteitslaag al gebruikt. Onder elk nummer, omdat de andere server er maar een van kan kennen. (2) Het nummer komt van de server die afspeelt (`fetchExternalIds` op de serie). Geen antwoord, geen nummer of alleen een IMDb-nummer: dan deelt de keuze niet en blijft alles zoals het was. Titel en jaar maken nooit een sleutel. Films delen niet. (3) Lezen: eerst de sleutel van de server, dan de nieuwste gedeelde regel. De gedeelde wint tenzij hij ouder is. (4) Afspelen en kiezen wachten niet op het nummer. De vraag gaat uit zodra de speler de aflevering opent. Komt het antwoord, dan worden de eigen en de gedeelde regel gelijkgetrokken: een nieuwere eigen keuze wordt gedeeld, een nieuwere gedeelde keuze wordt onder de eigen sleutel overgenomen, naar de server gestuurd zoals elke keuze (op Plex naar de instelling van de serie) en alsnog toegepast als de aflevering al zonder was gestart. (5) Het Pleya-profiel is de grens: een keuze geldt binnen het profiel waarin ze is gemaakt en nergens anders. Een regel die op een Pleya Server is geschreven hoort bij het account dat hem schreef; een ander account op die server leest die regel niet en neemt hem niet over. Een keuze die op een andere server is gemaakt of aangevuld, geldt voor het hele Pleya-profiel. (6) Alle regels van een keuze zijn in het beheer een rij; wissen, daar of met "Gebruik globale voorkeur", haalt ze allemaal weg, ook de overgenomen kopie op de andere server. Een nieuwe keuze vervangt de vorige overal waar die stond. Ook de regel van een server die maar een deel van de keuze bewaart hoort bij die rij: de rij toont de hele keuze, en wissen vraagt elke Pleya Server van de rij zijn deel te wissen. Een Pleya Server die dit toestel niet meer kent, die nu met een ander account verbonden is, of die heeft geantwoord dat hij de keuze niet bewaart, wordt daarbij overgeslagen. Een bekende server die weigert of sinds de start nog niet antwoordde houdt de rij tegen, met een melding. Een keuze op de Pleya Server neemt de regel van de andere kopie mee met wat nog klopt. Dit geldt voor keuzes op de Pleya Server; de omgekeerde richting staat bij de grenzen (aanvulling 28 december 2026). (7) Gelijktrekken gaat per veld: audio en ondertitels staan in een regel, dus de nieuwste regel wint en wat alleen de andere heeft blijft. (8) Een server die de keuze zelf bewaart (Pleya Server) houdt het laatste woord over wat hij heeft: hij geeft geen tijdstip mee, dus een keuze van de andere kopie is niet aantoonbaar nieuwer. Wat de server voor dit account heeft, wordt niet overgenomen; wat hij niet heeft wel. Bij overnemen gaat er niets naar die server; dat gebeurt alleen na een keuze van de kijker. Dan gaat alleen het veld mee dat hij koos, en de schrijf op het toestel begint bij de eigen regel van die server (aanvulling 27 december 2026, vervolg-PR). Antwoordt de server niet, dan wordt er niets overgenomen. (9) Spreken de nummers elkaar tegen (hetzelfde TVDB-nummer met een ander TMDB-nummer, of andersom), dan is het niet dezelfde serie en wordt er niet gedeeld, zoals de catalogus zulke titels ook niet samenvoegt. (10) Een overgenomen keuze wordt nooit toegepast over een spoor dat de kijker in die aflevering zelf koos.
**Consequences:** `TrackPreferenceStore` krijgt `sharedSeriesKeysFor` en `alignShared` en neemt de nummers als parameter; `TrackManager` vraagt ze een keer per serie via `readSeriesIds`, ook als het antwoord uitblijft, en geeft door wat het op dat moment weet. De detailpagina leest en schrijft met dezelfde nummers. Bestaande keuzes blijven werken zonder migratie en worden gedeeld zodra hun server de serie weer afspeelt. iCloud neemt de gedeelde regels mee als gewone regels in dezelfde kaart. De grens van honderd telt keuzes, niet regels: een keuze staat onder de eigen sleutel, onder de nummers en als kopie op de andere server, en die tellen samen als een. Onder een nummer staat alleen de keuze met server en account. De ruimte heeft daarnaast een eigen grens in bytes, zodat de kaart onder de grens van iCloud blijft; de keuze die net gemaakt is blijft altijd staan, en bij heel veel series vallen de oudste keuzes weg, zonder melding. Gemeten bij de hercontrole: van honderd series die op beide servers staan blijven er 46 tot 49 over; bij zeer lange titels minder. Grenzen: (a) kiest de server het spoor voor het openen (transcoderen) en zijn de nummers er dan nog niet, dan geldt de keuze van de andere kopie pas bij de volgende start; (b) bij direct afspelen kan het geluid in dat geval kort na de start nog wisselen; (c) een oudere eigen keuze op een server die de serie sindsdien niet afspeelde, blijft als eigen rij staan tot die server haar afspeelt of de rij gewist wordt. (d) Kiest de andere kopie iets anders nadat op een Pleya Server gekozen is, dan blijft de keuze van de Pleya Server als tweede rij staan tot die server de serie weer afspeelt. Wie in die tussentijd alleen de rij van de andere kopie wist, krijgt de keuze van de Pleya Server bij afspelen terug op beide; beide rijen wissen haalt alles weg. (e) Wat een Pleya Server zelf bewaart zonder keuze op dit toestel, staat als eigen rij van die server. (f) Regels die een deel van een keuze zijn tellen voor de grens van honderd apart: bij de review van 28 december 2026 bleven van 110 series met zulke regels er 34 over. Unified impact: dit is de Unified-regel voor de seriekeuze; Plex, Jellyfin, Emby en Pleya Server doen mee via hun eigen nummers, lokale mappen en Pleya Share geven geen nummers en delen niet.

<a id="dec-xxx-streamsessie-teruggeven-en-vervangen"></a>

## DEC-238: De grens voor streams telt toestellen die kijken, en een plaats komt vanzelf vrij

**Date:** 2026-12-27
**Status:** accepted (Michel, 27 december 2026, letterlijk "Ja, zo bouwen" op de vijf punten onder "Bevestigd door Michel" en "Tien minuten" voor de pauzetijd). De uitwerking staat in het [venstervoorstel](pleya-server-streamsessie-venstervoorstel.md), vijfde versie. Dat voorstel is in vier rondes aanvalsgericht gereviewd: de eerste, de derde en de vierde versie waren niet akkoord, de vijfde (`e4ff53a6f`) is akkoord zonder kritieke of belangrijke punten; het akkoord staat niet op GitHub maar in de sessie van de regie. Het protocolvenster is daarmee open, op grond van Michels ja en niet volgens punt 2 van het mandaatbesluit, en staat in de masterlijst. Het akkoord geldt voor het voorstel; de bouw krijgt een eigen aanvalsgerichte review. Die review is op 27 december 2026 gedaan en akkoord, voor server, contract en Pleya Web en voor de app (zie "Nog niet bewezen" onderaan).
**Roadmap:** C-05, regel S14.8 in de masterlijst. Vult DEC-051 aan.

Voorheen DEC-XXX (streamsessie per toestel).

**Context:** Op een server met `max_stream_sessions` op 1 startte de volgende aflevering wel, maar viel het beeld na ongeveer een kwartier weg. De app houdt per versie een streamsessie vast en het protocol kent geen route om er een te beëindigen. De sessie voor de volgende aflevering werd daarom geweigerd met `429 session.stream_session_limit`, waarna de app het accesstoken gebruikte, dat een kwartier leeft. Met de standaardgrens van acht gebeurt hetzelfde bij de negende titel binnen een half uur. DEC-051 koos bewust voor weigeren: een levende stream wordt niet beëindigd om plaats te maken. Die regel beschermt een ander toestel, maar hield ook het eigen toestel tegen, omdat de server sessies telde en geen toestellen.

**Wat Michel zei (27 december 2026):**

1. Op de vraag welke van twee oplossingen hij wilde (een client geeft zijn sessie terug; de server vervangt op de grens een oude sessie van hetzelfde toestel), met als gevolgen erbij dat twee tabbladen van Pleya Web elkaar bij een lage grens kunnen onderbreken en dat de protocoltekst wijzigt: "Beide".
2. Op de vraag wat de app moet doen als een ander toestel de grens vult: "Dit is bij plex toch ook niet zorg gewoon dat het werkt waarom heb je steeds nieuwe sessie nodig tijdens het afspelen".
3. Daarna: "Kijk dan bij emby of jellyfin hoe het daar werkt en mee wordt omgegaan en maak op basis daarvan een plan".

**Wat zijn keuze is:** teruggeven en vervangen op hetzelfde toestel (uitspraak 1); dat afspelen gewoon werkt en niet om een nieuwe sessie struikelt (uitspraak 2); dat het plan volgt uit hoe Jellyfin en Emby het doen (uitspraak 3).

**Wat uitleg van de regie is:** het model hieronder is de uitleg van de regie van die drie uitspraken. De vijf punten die de betekenis van de grens veranderen zijn Michel daarna voorgelegd en door hem bevestigd. Wat hij niet letterlijk voorgelegd kreeg blijft uitleg van de regie: de hartslag van 30 seconden, dat een open verbinding zonder verkeer niet als gebruik telt, dat Pleya Web ook bij een omgezette film een sleutel houdt, en wat de grens niet telt. Uitleg van de regie is ook wat uit punt 4 hieronder volgt: bij grens 1 kijkt een tweede toestel niet mee, en wie het wil zoals bij Plex en Jellyfin zet de grens hoger. En dat de hartslag na zeven minuten pauze stopt, zodat de plaats na de tien minuten die hij koos vrij is.

**Bevestigd door Michel (27 december 2026):**

1. De instelling `max_stream_sessions` betekent voortaan "toestellen die tegelijk kijken". Wie 8 laat staan, laat meer toe dan nu.
2. Een browser is één toestel: meer films in tabbladen tellen als één.
3. Wie drie minuten weg is (telefoon op de achtergrond, tv in slaap) kan bij een volle grens zijn plaats kwijtraken.
4. Kijken er echt genoeg andere toestellen, dan start de app niet en toont hij een melding.
5. Hoe lang een pauze een plaats mag bezetten: tien minuten.

De punten 1 tot en met 4 zijn hem letterlijk zo voorgelegd: "Het plan: de grens telt toestellen die tegelijk kijken (niet meer sleutels), een browser met al zijn tabbladen is een toestel, een toestel dat drie minuten niets ophaalt kan bij een volle grens zijn plek verliezen en pakt die zelf weer op, en als er echt zoveel toestellen kijken als de grens toelaat start de app niet en toont hij een melding. Wie de grens op 8 laat, laat daarmee meer toe dan nu. Akkoord?" Zijn antwoord: "Ja, zo bouwen". Op de vraag hoe lang een film op pauze zijn plaats bezet mag houden: "Tien minuten".

**Decision:**

1. **De sessie per bestand blijft**, om de reden van DEC-051: een gelekte sleutel opent één bestand en verloopt vanzelf.
2. **De grens telt toestellen die kijken.** Een toestel is een login-sessie; een andere login-sessie van dezelfde gebruiker met hetzelfde `device_id` is hetzelfde toestel. Een toestel kijkt als het een sessie heeft die korter dan drie minuten geleden is aangemaakt of gebruikt. De grens telt alleen toestellen die een streamsessie gebruiken; de nieuwe app en Pleya Web doen dat bij elke manier van afspelen. `max_stream_sessions` is voortaan het aantal toestellen van één gebruiker dat tegelijk kijkt. Een toestel heeft hooguit acht sessies.
3. **Tellen alleen bij het starten.** Een toestel dat al kijkt krijgt de sessie voor de volgende aflevering altijd. Een film die loopt op een client die de hartslag volgt, stopt niet door de grens; de randen die blijven staan in hoofdstuk 5.4 en 16 van het voorstel.
4. **Een plaats komt vanzelf vrij:** door teruggeven via een nieuwe route, door drie minuten stilte, en doordat hetzelfde toestel opnieuw inlogt. Een nieuwe client gebruikt zijn sessie elke 30 seconden en stopt daarmee na zeven minuten pauze, zodat een vergeten pauze een plaats hooguit tien minuten bezet houdt.
5. **Een speler die zijn sessie kwijt is terwijl hij hem nog nodig heeft**, vraagt zelf een nieuwe en gaat verder op zijn plek, niet vaker dan één keer achter elkaar.
6. **Een echte weigering** (er kijken zoveel andere toestellen als de grens toelaat) blijft `429`. Tegen een server met de nieuwe vlag start de app dan niet op het accesstoken, maar toont hij een melding met de grens, zonder keuzevenster en zonder een wachttijd te beloven.
7. **Tellen gebeurt onder een rijvergrendeling op de gebruiker** en leest altijd alle sessies; lukt plaats maken niet volledig, dan is er niets beëindigd en volgt na één herhaling `429`. De server legt gebruik pas vast nadat de sessie gecontroleerd is, en een verlenging die geen rij raakt geeft `401`. Intrekken blijft een lopende stream raken.
8. **Een oudere app werkt op een nieuwe server; een nieuwe app houdt op een oudere server het gedrag van nu.**

**Gevolgen:**

- De betekenis van `max_stream_sessions` verandert. Acht was acht sessies en wordt acht toestellen met elk hooguit acht sessies. Dat is ruimer voor wie de waarde laat staan.
- Twee films tegelijk in één browser tellen als één toestel, ook bij grens 1. Tabbladen onderbreken elkaar daardoor niet meer; het gevolg dat Michel bij uitspraak 1 aanvaardde doet zich in deze uitwerking alleen nog voor bij een negende sessie in één browser.
- Een toestel dat op een ander toestel langer dan drie minuten stil is (telefoon op de achtergrond, tv in slaap) kan zijn plaats verliezen als de grens vol is en een ander wil starten. Het herstelt zichzelf als er weer plaats is.
- De belofte uit DEC-051 dat een levende stream nooit wordt beëindigd om plaats te maken, geldt voortaan voor een toestel dat kijkt.
- Het hele voorstel is als één venster geopend op 27 december 2026, na Michels ja en een akkoorde aanvalsgerichte review, en staat in de masterlijst. Het is geen venster onder punt 2 van het [mandaatbesluit](#dec-xxx-mandaat-zelfstandig-afronden), omdat het de betekenis van iets bestaands verandert.
- Wie zonder streamsessie kijkt telt niet mee: een externe speler met een streamtoken, een oudere app op het accesstoken, een oudere webversie bij een omgezette film. De grens is een huisregel voor de eigen clients en geen slot op de bytes.
- Geen migratie. `docs/pleya-protocol/v1/openapi.yaml` verandert pas bij de bouw.
- Het oudere [voorstel voor beheerde streamsessies](pleya-server-managed-stream-session-proposal.md) wijkt voor dit besluit op het punt van beëindigen en de grens.
- De terugval van de app op het accesstoken bij andere fouten dan `429` blijft staan.
- Unified impact: geen. Alleen de bron Pleya Server; Plex, Jellyfin en lokale bestanden veranderen niet.

**Afgewezen:** alleen een melding in de app (op een server met grens 1 is dan een half uur lang geen volgende aflevering te starten); een token van het toestel in het adres van de video, zoals Plex en Jellyfin (een gelekt token opent dan alles); een plaats per tabblad; een rusttijd van 90 seconden (korter dan de hartslag van oudere apps).

**Nog niet bewezen:** server, contract en Pleya Web zijn gebouwd en met tests gedekt (de controles uit hoofdstuk 14 van het voorstel die server en Web raken, elk met een negatieve controle), tegen een testdatabase en met nagebootste browseronderdelen. Niet gemeten: een echte browser tegen een echte server, de app, en het gedrag onder echte gelijktijdige belasting. De bouw van server, contract en Pleya Web is aanvalsgericht gereviewd: contract en server akkoord, en één belangrijk punt in Pleya Web (een film op pauze wacht met zijn herstel tot de kijker hervat) is hersteld met een test; de hercontrole van dat herstel is akkoord. Daarna is ook de app gebouwd en aanvalsgericht gereviewd: akkoord. Alles is op 27 december 2026 gemerged (PR #894, #897 en #898). Niet uitgerold: de testserver en de echte server draaien deze code niet, en de app is niet gemeten op een simulator of een toestel. De vergelijking met Jellyfin, Emby en Plex is het onderzoek van de regie en is bij het schrijven van het voorstel niet opnieuw nagelopen.

<a id="dec-xxx-open-vragen-beantwoord-door-de-regie"></a>

## DEC-240: Open vragen beantwoord door de regie op verzoek van de eigenaar, 28 december 2026

**Date:** 2026-12-28
**Status:** accepted voor de 36 vragen over de app (opdracht Michel, 28 december 2026); voor de andere 39 antwoorden: zeven zijn advies tot Michel ze zelf bevestigt (Decision punt 5), de overige antwoorden zijn werkaanname van de regie. Michel typte die dag in de regiesessie, in deze volgorde en hier letterlijk: (1) "Ja maak een plan voor alles wat nog open staat"; (2) "Kijk ook naar grote opensource projecten hoe we om moeten gaan met matching en voortgang van boeken en verschillende formaten van boeken qua extensies."; (3) "Ga door met het plan"; (4) "36 vragen moet joj zo goed mogelijk voor mij beantwoorden"; (5) "Doe ondersoek naar wat het beste antwoord is en beantwoord ze dan zelf". Bericht (1) en (2) zijn de aanleiding voor het plan en het boekenonderzoek, geen delegatie. Bericht (4) en (5) zijn de delegatie. Tussen (4) en (5) gaf de regie voorlopige antwoorden op de 36 appvragen en schreef ze erbij dat ze de 19 vragen over de server en de vragen over boeken op dezelfde manier zou beantwoorden. Zijn woorden gaan letterlijk over de 36 appvragen. Dat ook de 19 servervragen, de 15 boekenvragen en de 5 onderzoeksvragen zijn beantwoord, is de lezing van de regie op grond van die aankondiging; hij heeft die vragen en antwoorden niet apart gezien of bevestigd. Hij kan elk antwoord terugdraaien.
**Roadmap:** regie; raakt A-02, A-09, A-12, A-22, A-26, C-03, C-05, C-08, D-01 tot en met D-06, E-01, E-03 en REG-02.

Voorheen DEC-XXX (open vragen beantwoord).

**Context:** op de lijst [Voor Michel](plans/2026-12-21-pleya-afmaken/VOOR-MICHEL.md) en in zes onderzoeken van 28 december stonden 75 open vragen: 36 over de app, 19 over Pleya Server en Pleya Web, 15 over e-books en audioboeken en 5 uit het onderzoek naar opensourceprojecten. Veel bouwwerk wachtte erop. Het [mandaatbesluit](#dec-xxx-mandaat-zelfstandig-afronden) (DEC-222) liet de regie al de aanbeveling volgen voor de besluitenlijst van 21 december, maar hield een aantal punten bij Michel.
**Decision:**

1. De regie heeft per vraag onderzocht wat de documenten, de code en openbare bronnen zeggen en daarna een antwoord gegeven. Alle antwoorden staan, met reden en zekerheid, in [`ANTWOORDEN.md`](plans/2026-12-28-alles-open/ANTWOORDEN.md). De werkvolgorde die eruit volgt staat in het [plan voor alles wat open staat](plans/2026-12-28-alles-open/PLAN.md); het onderzoek naar boeken in [`BOEKEN-ONDERZOEK.md`](plans/2026-12-28-alles-open/BOEKEN-ONDERZOEK.md).
2. De 36 antwoorden over de app gelden als "gedelegeerd door Michel op 28 december 2026, terug te draaien". De andere 39 gelden als "antwoord van de regie in dezelfde lijn, niet apart door Michel bevestigd, terug te draaien". Wie zich bij een volgende stap op een antwoord beroept, verwijst naar dit besluit, noemt het nummer van de vraag en zegt bij welke groep het hoort.
3. Een antwoord geeft richting en geen toestemming. Mergen, een protocolvenster openen, uitrollen en uitbrengen houden hun eigen poort.
4. Twee antwoorden zijn een werkaanname en vervangen niets tot Michel heeft gekeken: "de eerste publieke release is gratis" (App 1) en "het inlogscherm volgens voorstel I10" (App 6).
5. Zeven van de 39 antwoorden voegen nieuwe productscope toe of wijzigen een eerdere keuze van Michel of een advies dat hij zag: Server 5 (passkeyregel), Server 9 (namen koppelen, DEC-153), Server 12a (intro overslaan), Server 12b (trailers en extra's), Server 19 (S28.1 smaller), Boek 1 (boeken eerder bouwen dan DEC-150) en Boek 4 (drie formaten in golf 1 in plaats van alleen EPUB). Server 12a en 12b zijn twee delen van dezelfde vraag; de zeven antwoorden komen dus uit zes van de 39 vragen. Deze zeven zijn advies. Zolang Michel een antwoord niet zelf heeft bevestigd, wordt er niets van gebouwd en wordt er geen masterlijstregel op aangepast; de regie legt elke bevestiging met datum vast op [Voor Michel](plans/2026-12-21-pleya-afmaken/VOOR-MICHEL.md#bevestigen-voor-we-bouwen). Documenten, voorstellen en specs mogen eerder, en de lezerproef op een eigen branch ook. Werk dat niet van zo'n bevestiging afhangt gaat door.
6. De overige antwoorden buiten de appvragen voegen geen productscope toe buiten een bestaand werkpakket en wijzigen geen eerdere keuze (nee, later, de bestaande stand, ja op iets binnen een bestaand pakket, of een punt dat al bij Michel ligt). Ze zijn werkaanname van de regie, terug te draaien.

**Grenzen. Dit blijft bij Michel, ook na deze opdracht:**

- elke uitrol naar zijn echte server, per bundel, na de testserver, een back-up van hooguit 24 uur en een hersteltest ([DEC-229](#dec-xxx-altijd-testflight-en-ronde-zonder-michel));
- instellingen op zijn echte server, zijn router en DNS, de bestemming en de sleutelplek van de back-up buiten huis;
- alles met zijn accounts en wachtwoorden, waaronder de privacylabels en het indienen bij Apple;
- de jurist benaderen en betalen;
- proeven op echte toestellen, waaronder de hardwareronde P7 en de boekenmeting;
- het afzonderlijke besluit om het boekenvenster te openen;
- prijs en Free of Pro (E-01): hij bevestigt die zelf voor het indienen bij Apple;
- het vervangen van een goedgekeurd ontwerp, zoals northstar 17;
- een protocolvenster dat niet alleen toevoegt, en nieuwe productscope; voor de twee nieuwe punten in S28 (Server 12a en 12b) geldt Decision punt 5.

De antwoorden App 32, 33 en 34 gelden als zijn ja voor het sluiten van #534, #469 en #802 en het mergen van #883 na review. Voor geen andere PR van een andere sessie of van Dependabot.

**Eerdere besluiten die dit raakt.** Deze besluiten zijn voor dit record nagelezen.

1. **DEC-150, punt 1 (volgorde van boeken).** Boeken volgden direct na de vervangingspoort voor Plex; het recht om ze naar voren te halen lag bij Michel. Nu: de voorbereiding (branch herijken, venstervoorstel, lezerproef) begint direct, en het bouwen komt na serverbundels 4 tot en met 6, in de rij van het plan na bundel 8. Golf 4 en 5 van C-08 en de afsluiting van C-05 komen daardoor later. Het bouwen is advies tot zijn bevestiging (Decision punt 5). De rest van DEC-150 blijft staan.
2. **DEC-153, punt 3 (cast en regie uit de eigen bestanden).** De namen blijven uit de eigen bestanden komen. Nieuw is dat de server er een persoon van de metadatabron aan koppelt, alleen als de naam precies een keer voorkomt in de credits van de bevestigde titel. Foto's worden pas opgehaald bij eerste gebruik. De regel over afbeeldingsadressen uit die bestanden blijft staan.
3. **DEC-222, "Blijft van Michel", de prijs (E-01).** Dit voorbehoud wordt niet vervangen. "De eerste publieke release is gratis, aankoop en herstel (E-03) na de release" is een werkaanname waarop gepland wordt, zodat er nu geen aankoopcode gebouwd hoeft te worden. Er bestaat geen uitgewerkt prijsvoorstel en de site zegt dat Pleya gratis is tijdens de beta. Michel bevestigt prijs en Free of Pro zelf voor het indienen; dat staat op zijn lijst.
4. **DEC-128, DEC-149 en DEC-183 (de boekenmeting en het boekenvenster).** Niet gewijzigd. De meting op hardware blijft de poort (DEC-128 punt 7, DEC-149 punt 4, DEC-183), en het boekenvenster blijft een afzonderlijk besluit van Michel, na die meting. Nieuw is alleen dat een Mac-sessie de meting eerst op nagebootste toestellen voorbereidt; die voormeting sluit de poort niet. Voorbereiden zonder venster (de branch herijken, het venstervoorstel schrijven, de lezerproef) mag nu. De andere voorwaarden blijven: geen beveiligde boeken, winkel of abonnement, geen lezer op tv, de filmtabellen blijven voor film en serie.
5. **Het voorstel voor de eerste boekenfase (alleen EPUB).** Golf 1 is EPUB, PDF en CBZ, met een model van werk, editie en bestand. De sterke controlewaarde uit dat voorstel en de vingerafdruk uit DEC-183 blijven nodig; de volledige hash wordt als achtergrondtaak berekend.
6. **DEC-220 (afleveringen koppelen op eigen bewijs).** Stond op "voorgesteld, wacht op zijn bevestiging". Het antwoord App 23 bevestigt het, als gedelegeerd antwoord.
7. **DEC-075 (een cijfer geldt voor de titel).** Met K6 gaat een cijfer niet meer naar kopieën op de server van een ander.
8. **De besluitenlijst van 21 december, punt 12 en keuze 4.** De spec voor audioboeken mag nu, niet pas in fase 5. De eerste toestelronde is een tussenronde; er komt een slotronde op de versie die naar Apple gaat, voor alles wat daarna is gebouwd.
9. **De roadmapafwijking van 22 december, punt 5 (A-26).** De release wacht niet op de hele lijst, alleen op de pakketcontrole en de beveiligingsmeldingen; de reparaties voor Plex, Jellyfin en Emby zijn al gemerged.
10. **Northstar 17 (inlogscherm iPhone).** Niet vervangen. Bouwen volgens voorstel I10 (vier soorten servers gelijkwaardig) is een werkaanname, omdat het oude ontwerp tot afwijzingen bij Apple leidde. Het goedgekeurde ontwerp wordt pas vervangen nadat Michel de twee beelden naast elkaar heeft gezien. De bouw (REL-5) begint na zijn blik.
11. **Masterlijstregel S28.1.** De regel zegt dat de app het nummer gebruikt bij het koppelen. Het antwoord Server 19 is smaller: de datum tonen, het nummer niet gebruiken zolang het alleen van de plaats is afgeleid. De regel wijzigt pas bij de stap die dit uitvoert.

**Afgewezen:** (a) de vragen laten staan tot Michel ze een voor een beantwoordt; dat houdt het bouwwerk op en hij vroeg het anders. (b) De adviezen alleen als voorstel opschrijven; dan verandert er niets aan de wachtrij. (c) Ook de punten onder Grenzen beantwoorden; die raken zijn server, zijn accounts, zijn geld, zijn toestellen of een poort die hij zelf heeft gezet.

**Niet apart aan Michel gevraagd.** De 39 antwoorden buiten de appvragen als geheel. En binnen en buiten die groep de antwoorden die een eerdere keuze van hemzelf raken of afwijken van een advies dat hij eerder zag: de prijs (werkaanname); boeken eerder bouwen dan DEC-150; het inlogscherm (werkaanname); de wijziging van DEC-153 punt 3 en van DEC-075; de twee nieuwe punten in S28 (intro overslaan en extra's), want nieuwe productscope hield DEC-222 bij hem; de passkeyregel (Server 5), die afwijkt van het advies dat op zijn lijst stond; en het smaller maken van S28.1 (Server 19). Ze staan op zijn lijst; de zeven uit Decision punt 5 onder "Bevestigen voor we bouwen".

**Nog niet bewezen:** geen enkel antwoord is uitgevoerd. De zekerheid per antwoord staat in ANTWOORDEN. Middel is de zekerheid onder meer bij het inlogscherm, de passkeyregel en de herkenning op een gedeeltelijke hash. De uitspraken over licenties in het boekenonderzoek zijn een inschatting en niet juridisch getoetst.

**Consequences:** `docs/ROADMAP.md` krijgt een afwijkingsnotitie. De lijst Voor Michel markeert de beantwoorde vragen en zet bovenaan wat op hem wacht. De masterlijst, de registers en `docs/agents/server.md` wijzigen niet; een regel wijzigt pas bij de stap die een antwoord uitvoert, met zijn eigen review. Nieuwe regels voor intro overslaan en voor extra's uit lokale mappen komen in een aparte roadmapdiff. **Unified impact:** dit besluit wijzigt geen gedrag. Per antwoord dat gebouwd wordt noemt de PR de Unified impact; boeken komen alleen van Pleya Server.
