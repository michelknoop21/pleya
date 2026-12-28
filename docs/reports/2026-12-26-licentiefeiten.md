# Licentiefeiten: pakketten, meegebouwde bibliotheken en beelden

Roadmap: E-02, alleen het feitelijke deel. Unified impact: geen.
Dit rapport vult aan wat [de inventaris van 22 december](2026-12-22-licentie-inventaris.md) zelf als
niet nagelopen noemde. Het geeft geen juridisch oordeel. Wat een licentie voor Pleya betekent, is
voor de jurist (R5 in [VOOR-MICHEL](../plans/2026-12-21-pleya-afmaken/VOOR-MICHEL.md)).
Stand: `main` op `cef010ae7`, 26 december 2026.

## Kort

- Pleya is zelf GPL-3.0: een fork van Plezy, met code van edde746 en andere bijdragers (`LICENSE`, `NOTICE`).
- De speler gebruikt een **GPL-build** van mpv en FFmpeg op Apple en Android; dat staat in de gepinde
  binaries. Op Windows x64 staat het voor mpv in de DLL en voor FFmpeg alleen in het recept van de
  bouwer; de ARM64-DLL is niet geopend. Voor de Linux-tarball zegt alleen het bouwscript het. De deb-,
  rpm- en pacman-pakketten gebruiken de libmpv van de distributie; die is niet bekeken.
- Naast MIT, BSD en Apache-2.0 zitten er in de Dart-pakketten van de app vier onder GPL-3.0 en twee
  onder MPL-2.0.
- Op Android zitten twee onderdelen van Google met eigen voorwaarden: ML Kit (QR-scan) en Cronet via
  Play Services.
- De licentieteksten van mpv, FFmpeg, libass en andere meegebouwde bibliotheken staan sinds 26 december
  in het licentiescherm, per platform. Wat nog ontbreekt staat in [punt 5](#5-checklist-voor-de-publieke-release).
- Van Inter, Archivo Black, Noto, ArtCNN en twee Anime4K-shaders ontbrak de tekst in dat scherm. Die
  is met dit rapport toegevoegd, met een test.

## 1. Dart-pakketten

Bron: `pubspec.lock` (202 pakketten). Per pakket is het `LICENSE`-bestand van de gepinde versie uit de
pub-cache gelezen. "In de app" is alles wat via `dependencies` in `pubspec.yaml` bereikbaar is, ook
wat maar op één platform meedoet. De volledige lijst staat in de [bijlage](#bijlage-alle-dart-pakketten).

| Licentie | In de app, direct | In de app, indirect | Bouwen en testen |
| --- | --- | --- | --- |
| BSD-3-Clause | 29 | 60 | 39 |
| BSD-2-Clause | 0 | 0 | 1 |
| MIT | 22 | 15 | 12 |
| Apache-2.0 | 2 | 2 | 4 |
| Twee licenties in één bestand (BSD met MIT, Apache-2.0 of zlib) | 1 | 3 | 0 |
| GPL-3.0 | 4 | 0 | 0 |
| MPL-2.0 | 0 | 2 | 0 |
| Verzamelbestand van Flutter (`sky_engine`) | 0 | 1 | 0 |
| Geen eigen bestand | 1 | 2 | 2 |
| **Totaal** | **59** | **85** | **58** |

Niet MIT, BSD of Apache-2.0:

| Pakket | Licentie | Bijzonderheid |
| --- | --- | --- |
| `win_http` 0.2.3 | GPL-3.0 | Van edde746, van pub.dev |
| `dart_discord_presence` 1.2.1 | GPL-3.0 | Van edde746, van pub.dev |
| `os_media_controls` 0.2.4 | GPL-3.0 | Kopie in `third_party/`, van edde746 |
| `universal_gamepad` 1.5.7 | GPL-3.0 | Kopie in `third_party/`. Het `LICENSE`-bestand is GPL-3.0, maar beide podspecs zeggen `MIT` |
| `dbus` 0.7.15, `nm` 0.5.0 | MPL-2.0 | Indirect, voor Linux. In de bronbestanden staat geen vermelding "Incompatible With Secondary Licenses" |
| `vector_math` 2.2.0 | BSD-3-Clause en zlib | Deels overgenomen code met een eigen vermelding |
| `sky_engine` | Verzameling | Bundelt de licenties van de Flutter-engine, waaronder MPL- en GPL/LGPL-teksten. Niet per onderdeel uitgesplitst |
| `flutter_localizations`, `flutter_web_plugins`, `flutter_test` | Geen eigen bestand | Onderdeel van de Flutter-SDK (BSD-3-Clause) |
| `pleya_aware`, `pleya_verify_fixture_server` | Geen eigen bestand | Eigen code. De podspec van `pleya_aware` zegt GPL-3.0; het pakket komt niet in het licentiescherm. `pleya_verify_fixture_server` zit niet in de app |

**Git-forks.** Alle uit de vastgelegde commit in `pubspec.lock` gelezen:

| Pakket | Repo | Licentie |
| --- | --- | --- |
| `auto_updater`, `_platform_interface`, `_windows` | `edde746/auto_updater` @ `9e150f71` | MIT |
| `background_downloader` | `michelknoop21/background_downloader` @ `b4d36f88` | BSD-3-Clause en MIT |
| `connectivity_plus` | `edde746/plus_plugins` @ `2b614414` | BSD-3-Clause |
| `material_symbols_icons` | `edde746/material_symbols_icons` @ `1d8cd832` | Apache-2.0 |
| `sentry`, `sentry_flutter` | `edde746/sentry-dart` @ `711f54f3` | BSD-3-Clause en MIT |
| `wakelock_plus` | `edde746/wakelock_plus` @ `8595fee5` | BSD-3-Clause |

De vijf kopieën in `third_party/` hebben elk hun `LICENSE`: `cupertino_http` (BSD-3-Clause),
`auto_updater_macos` en `screen_retriever_macos` (MIT), en de twee GPL-pakketten hierboven.

## 2. Meegebouwde bibliotheken

### Welke licentie geldt door de bouw

| Platform | Bron en versie | mpv / FFmpeg | Bouwvlaggen | Waar het bewijs vandaan komt |
| --- | --- | --- | --- | --- |
| iOS, tvOS, macOS | [MPVKit](https://github.com/michelknoop21/MPVKit) 1.0.29 (`dedb0624`) | 0.41.0 / 8.0.1 | mpv `-Dgpl=true`; FFmpeg `--enable-gpl --enable-version3` | Gelezen uit `Libmpv` en `Libavutil` met de checksum uit `Package.swift`. FFmpeg meldt daar "GPL version 3 or later". MPVKit noemt zijn eigen code en build GPL-3.0 (`LICENSING.md`) |
| Android, speler | [libmpv-android](https://github.com/edde746/libmpv-android) v1.0.7 | 0.41.0 / 8.0.1 | FFmpeg `--enable-gpl --enable-version3`; mpv met `gpl` in de lijst functies | Gelezen uit de AAR die `android/app/build.gradle.kts` ophaalt (arm64). FFmpeg meldt "GPL version 3 or later". De repo en de POM-opzet zeggen MIT; dat gaat over de verpakking |
| Android, audiodecoder | `org.jellyfin.media3:media3-ffmpeg-decoder` 1.9.0+1 | geen mpv / FFmpeg uit de 6.0-reeks (`37c90f55`) | Geen `--enable-gpl` in `build_ffmpeg.sh` van de vastgelegde Media3-commit | POM en repo zeggen GPL-3.0 voor het geheel |
| Windows x64 en ARM64 | [mpv-player-windows](https://sourceforge.net/projects/mpv-player-windows/files/libmpv/), 20261108, `55d3feb45c` | 0.42.0-5 / ontwikkelversie `1ddef7d76` van 7 november 2026 | mpv met `gpl` in de lijst functies | Gelezen uit `libmpv-2.dll` (x64). De FFmpeg-vlaggen staan niet in de DLL; het recept van de bouwer van 30 oktober 2026, het laatste van voor deze build ([`bda10a28`](https://github.com/shinchiro/mpv-winbuild-cmake/blob/bda10a2816ce9908d419b3f4b564227330457e76/packages/ffmpeg.cmake)) heeft `--enable-gpl --enable-version3` met onder meer x264, x265 en rubberband |
| Linux x64 en ARM64, alleen de tarball | `linux/packaging/build-libmpv.sh` | 0.40.0 / 7.1.6 | FFmpeg `--enable-gpl --enable-version3`; mpv zonder `-Dgpl`, dus de standaard | Het script. mpv is volgens zijn `Copyright` standaard GPL-2.0-or-later. Geen gebouwd pakket bekeken |

In geen van deze vlaggen staat `--enable-nonfree`. Voor Windows geldt dat voor het recept, niet voor
de DLL zelf.

### Wat er verder meekomt

De licentie komt uit de licentietekst van de genoemde bovenstroomse versie, tenzij anders vermeld.

| Platform | Onderdelen |
| --- | --- |
| iOS, tvOS, macOS via MPVKit | libass 0.18.3 (ISC), dav1d 1.5.3 (BSD-2-Clause), uavs3d 1.2.1 (BSD), libplacebo 7.351.0 en libbluray 1.4.0 (LGPL-2.1-or-later), libdovi 3.3.2 en lcms2 2.17 (MIT), MoltenVK 1.4.1, shaderc 2025.5.0 en OpenSSL 3.3.5 (Apache-2.0), uchardet 0.0.8, fribidi (LGPL-2.1-or-later), harfbuzz (MIT), libunibreak (zlib), freetype (FTL of GPL-2.0). Alleen macOS: LuaJIT 2.1 (MIT). Licenties van uavs3d, libbluray, uchardet en libdovi volgens `LICENSING.md` van MPVKit |
| iOS en macOS via Swift-pakketten | Sentry Cocoa 8.58.0 (MIT), SQLite (publiek domein). iOS: DKImagePickerController, DKPhotoGallery, DKCamera, SDWebImage 5.21.7, SwiftyGif 5.4.5 en TOCropViewController 2.8.0 (alle MIT). macOS: Sparkle 2.9.0 (MIT, met vermeldingen van derden) |
| Android | libmpv-android: libass 0.17.4 (ISC), dav1d 1.5.3 (BSD-2-Clause), libplacebo 7.360.0 en fribidi 1.0.16 (LGPL-2.1-or-later), Mbed TLS 3.6.5 (Apache-2.0 of GPL-2.0-or-later), Lua 5.2.4 en harfbuzz 12.3.2 (MIT), freetype 2.14.1 (FTL of GPL-2.0), libunibreak 6.1 (zlib). Daarnaast een tweede libass, 0.18.1, uit [edde746/libass](https://github.com/edde746/libass) met fontconfig en expat; dat archief bevat de licentieteksten in `licenses/`, de app neemt ze niet over. libdovi 2.3.1 (MIT), Media3 1.9.2 (Apache-2.0), Sentry Android 8.37.1 (MIT), SQLite 3.52.0 |
| Android, eigen voorwaarden van Google | `com.google.mlkit:barcode-scanning` 17.3.0 via `mobile_scanner` ("ML Kit Terms of Service") en `play-services-cronet` 18.1.0 via `cronet_http` ("Android Software Development Kit License"). `cronet-embedded` 143.7445.0 staat rechtstreeks in `build.gradle.kts` ("Chromium and built-in dependencies"). Zo staan ze in de POM. Beide pakketten kennen een andere instelling; die staat niet aan |
| Windows | simdutf 6.4.2 (MIT of Apache-2.0), SDL 3.2.8 (zlib), WinSparkle 0.9.2 (MIT), Vulkan Loader 1.4.370.0 van LunarG (Apache-2.0, delen MIT; `VulkanRT-License.txt` uit het pakket), sentry-native 0.13.3 met crashpad (MIT; crashpad niet nagelopen), SQLite 3.52.0. In `libmpv-2.dll` zitten daarbij tientallen codecbibliotheken, en sinds build 20261108 ook libcurl met onder meer nghttp2 en ngtcp2, en subrandr |
| Linux | simdutf, sentry-native en SQLite als bij Windows, shaderc 2024.4 (Apache-2.0), libplacebo 7.351.0 (LGPL-2.1-or-later). `bundle-libs.sh` kopieert daarnaast GTK, libass, GnuTLS en andere bibliotheken van de bouwmachine; versies staan niet vast |
| tvOS | De Flutter-engine komt van `edde746/flutter-tvos` (BSD-3-Clause). De app-assets, ook `NOTICES`, komen uit de iOS-build |

De deb-, rpm- en pacman-pakketten bevatten geen eigen libmpv: `build-packages.py` maakt ze voordat libmpv
in de bundel komt en noemt `libmpv2` of `libmpv1`, `mpv-libs` en `mpv` als afhankelijkheid.

De GitHub-repo van Pleya heeft op 26 december geen releases. Windows en Linux staan wel in `build.yml`.

## 3. Lettertypen, shaders en beelden

| Onderdeel | Licentie | In `NOTICE` | In het licentiescherm |
| --- | --- | --- | --- |
| Inter 4.001 (3 bestanden) | OFL-1.1, volgens de naamtabel | Nee | Ontbrak, nu toegevoegd |
| Archivo Black 1.006 | OFL-1.1, volgens de naamtabel | Nee | Ontbrak, nu toegevoegd |
| Go Noto Universal (`go-noto-current-regular.ttf`) | OFL-1.1, volgens de naamtabel | Nee | Ontbrak, nu toegevoegd |
| Material Symbols (3 bestanden in het pakket) | Apache-2.0 | Nee | Ja, onder `material_symbols_icons` |
| Material Icons (uit de Flutter-SDK) | Apache-2.0 | Nee | Niet onder een eigen naam gevonden |
| Anime4K, 7 van de 9 shaders | MIT, in elk bestand | Nee | Ja |
| Anime4K, 2 `AutoDownscalePre`-shaders | Unlicense, in elk bestand | Nee | Ontbrak, nu toegevoegd |
| ArtCNN (6 shaders) | MIT, in elk bestand | Nee | Ontbrak, nu toegevoegd |
| NVScaler | MIT, in het bestand | Nee | Ja |
| `player_icons/celluloid.svg` | CC BY-SA 4.0, GNOME Design Team, volgens de metadata in het bestand | Nee | Ontbrak, nu met maker en link toegevoegd |
| Overige spelericonen (7) en beoordelingsiconen van IMDb, Rotten Tomatoes en TMDB (6) | Geen licentie in de bestanden; komen uit de Plezy-basis. TMDB heeft een bronvermelding in Over | Nee | Nee |
| Logo's van Plex, Jellyfin, Trakt, Simkl, MyAnimeList en AniList | Geen licentie in de bestanden; komen uit de Plezy-basis | Alleen als merk genoemd | Nee |
| Navigatie-iconen (14) | Herkomst niet vastgesteld, zie de inventaris van 22 december | Nee | Nee |
| Naam en logo van Pleya | Uitgezonderd van de GPL | Ja | Nee |
| Big P, beelden en stem | Zie E-05 en DEC-181; nog niet uitgevoerd | Nee | Nee |

De iconen en winkelbadges voor de README zitten niet in de app. In een testbuild van de app-assets
staan alle GPL- en MPL-pakketten uit punt 1 in het verzamelbestand `NOTICES`, en geen vermelding van
FFmpeg, mpv of libass. Die teksten staan daarom apart in `assets/licenses/`; welke bibliotheek bij welk
platform hoort staat in `lib/utils/native_licenses.dart`.

De teksten zijn de ongewijzigde bestanden van de versies uit punt 2, op deze punten na: Lua 5.2.4 komt uit
`doc/readme.html`, uavs3d uit de hoofdbranch omdat de tag niet is nagegaan, en freetype, harfbuzz en
libunibreak uit de versie van libmpv-android. Gelijke teksten van Apache-2.0 en LGPL-2.1 staan er één keer.
Waar een bibliotheek in de binary van een ander platform een andere versie heeft, geldt dezelfde tekst;
voor mpv, libplacebo, shaderc en libass is vergeleken dat die gelijk is.

## 4. Pleya Server, Pleya Web en overige onderdelen

- **Pleya Server** (`pleya_server/go.mod`): 27 modules, licentietekst uit de gepinde versie gelezen.
  13 MIT, 12 BSD-3-Clause, 1 Apache-2.0 en 1 in overgang van MIT naar Apache-2.0
  (`modelcontextprotocol/go-sdk`). Geen copyleft. De tekst van deze licenties zit niet in de image en
  niet in Pleya Web.
- **Servercontainer:** Debian bookworm met `ffmpeg` 7:5.1.9-0+deb12u1 (GPL, zie de inventaris), de
  vrije variant `intel-media-va-driver`, `i965-va-driver`, en `pg_dump`, `psql` en `libpq` uit de
  image van PostgreSQL 18.6. De licenties van de overige Debian-pakketten zijn niet nagelopen.
- **Pleya Web** (`pleya_web/bun.lock`): 207 pakketten, licentieveld van de gepinde versie uit het
  npm-register. 165 MIT, 13 Apache-2.0, 4 BSD. Verder 5 ISC, 2 MIT-0, 1 CC0-1.0, 1 MIT of CC0-1.0,
  1 BlueOak-1.0.0, 1 Python-2.0 en 14 MPL-2.0. De MPL-pakketten zijn `axe-core`,
  `@axe-core/playwright` en 12 pakketten van `lightningcss`: gereedschap voor testen en bouwen. De
  runtime-pakketten `hls.js` (Apache-2.0) en `openapi-fetch` (MIT) gaan mee in de bundel, met delen
  van Svelte en SvelteKit (MIT). Of de bundel hun vermeldingen behoudt, is niet nagegaan.
- **Lettertypen van Pleya Web:** Inter en Archivo Black als woff2, met copyright en licentieverwijzing
  in de naamtabel. De OFL-tekst staat sinds 26 december in `static/fonts/OFL.txt`.
- **Relay** (`server/`): alleen `gorilla/websocket` 1.5.3 (BSD-2-Clause).
- **Share-server:** `crypto` (BSD-3-Clause) en `cryptography` (Apache-2.0). Er is geen lockfile, dus de
  indirecte pakketten liggen niet vast.
- **Website:** 165 pakketten. Bijzonder is `gsap` 3.15.0, met een eigen gratis licentie van GSAP. De
  14 pakketten met LGPL-3.0 zijn varianten van `sharp`, voor het verkleinen van beelden tijdens de
  bouw.
- **Lettertypen van de website:** Bricolage Grotesque en Hanken Grotesk (OFL-1.1) en een subset van
  Material Symbols Rounded (Apache-2.0) staan sinds 26 december als woff2 in `website/src/lib/assets/fonts`.
  De licentieteksten gaan mee op de site als `/fonts/OFL.txt` en `/fonts/Apache-2.0.txt`.
  Versie, adres en hash per bestand staan in `SOURCES.json` in dezelfde map.

## 5. Checklist voor de publieke release

Feitelijk werk. Of iets verplicht is, hangt af van de antwoorden hieronder.

- [x] Licentietekst van de lettertypen en shaders in het licentiescherm van de app.
- [x] Licentieteksten van mpv, FFmpeg, libass en andere bibliotheken uit punt 2 in de app, per platform.
  `NOTICE` en de veelgestelde vragen op de website zeggen nu wat er in het scherm staat.
- [ ] Nog niet in het scherm: codecs en andere bibliotheken in de Windows-DLL (onder meer x264, x265,
  rubberband, uavs3d, MuJS en libarchive), de van de bouwmachine gekopieerde bibliotheken in de Linux-tarball, en op Android ML Kit, Cronet,
  AndroidX en Kotlin. Hun lijst of versie staat niet vast. `NOTICE` zegt dit ook.
- [x] De knop Broncode opent de commit waaruit de build is gemaakt (`GIT_COMMIT`, die elke releaselane al
  meegeeft). Zonder commit opent hij de voorpagina van de repo. Een tv zonder browser, zoals Apple TV,
  toont het adres met een QR-code.
- [ ] Zorgen dat die commit openbaar is voordat een build uitgaat. Een tag per uitgeleverde build houdt hem
  vindbaar; die is er nog niet.
- [ ] Vastleggen welke broncode van MPVKit, libmpv-android en de recepten van Windows en Linux bij welke
  uitgeleverde build hoort.
- [ ] Android: besluiten over ML Kit en Cronet van Google na vraag 2.
- [x] `celluloid.svg`: maker en licentie staan in het licentiescherm.
- [ ] Herkomst van de overige spelericonen, beoordelingsiconen en navigatie-iconen vastleggen.
- [ ] `pleya_aware` een `LICENSE` geven, en de licentie van `universal_gamepad` laten bevestigen door
  de maker (bestand GPL-3.0, podspec MIT).
- [x] Pleya Web: OFL-tekst bij de lettertypen.
- [x] Website: licentieteksten bij de lettertypen.
- [ ] Pleya Web: een plek voor de vermeldingen van de meegebouwde pakketten. Pleya Server: hetzelfde voor de Go-modules en de container.
- [ ] Windows, bij uitlevering: `windows/runner/Runner.rc` zegt "Copyright (C) 2025 edde746. All
  rights reserved." Linux, bij uitlevering: de lijst en versies van de gekopieerde bibliotheken.
- [ ] Share-server, bij uitlevering: een lockfile.
- [ ] Big P in `NOTICE` en de repo-splitsing: E-05, na de juridische toets.

### Stand op 28 december 2026

Roadmap: E-02, rij REL-9 van het [plan voor alles wat open staat](../plans/2026-12-28-alles-open/PLAN.md).
Nagelopen op `main`, commit `228966082`. Dit zegt wat er staat, niet of het genoeg is; dat is voor de
jurist. **Nagekeken** is in code of bestanden gecontroleerd, **gelezen** komt uit dit rapport of een
ander document.

| Punt | Stand | Bewijs | Hoe |
| --- | --- | --- | --- |
| `LICENSE` staat er en is GPL-3.0 | Ja. De ongewijzigde tekst van versie 3, 674 regels | `LICENSE` regel 1 en 2, slot op regel 621 | Nagekeken |
| Overzicht van afhankelijkheden, app | Klopt met `pubspec.lock`: 202 pakketten, waarvan 181 van pub.dev, 9 uit git, 7 uit een map en 5 uit de SDK. Van de 181 is het `LICENSE`-bestand van de vastgelegde versie opnieuw ingedeeld: 124 BSD, 43 MIT, 7 Apache-2.0, 2 GPL-3.0, 2 MPL-2.0 en 3 met twee licenties (`hive_ce`, `url_launcher_web` en `vector_math`). Dat is gelijk aan [punt 1](#1-dart-pakketten). `pubspec.lock` is sinds 26 december niet gewijzigd | `pubspec.lock`; `git diff cef010ae7..228966082 -- pubspec.lock` is leeg | Nagekeken |
| Overzicht van afhankelijkheden, Pleya Server | Klopt met `pleya_server/go.mod`: 27 modules. Opnieuw ingedeeld uit de vastgelegde versie: 14 MIT (waaronder het MCP-SDK, dat in overgang is naar Apache-2.0), 12 BSD, 1 Apache-2.0. Geen GPL, LGPL, AGPL of MPL. De inventaris van 22 december noemt 26 modules; dit rapport en `go.mod` zeggen 27 | `pleya_server/go.mod` | Nagekeken |
| Overzicht van afhankelijkheden, Pleya Web | Klopt met `pleya_web/bun.lock`: 207 pakketten (216 regels, 207 unieke versies). Steekproef van zes uit het npm-register: `hls.js` Apache-2.0, `openapi-fetch` MIT, `svelte` MIT, `axe-core` en `lightningcss` MPL-2.0, `argparse` Python-2.0. Gelijk aan [punt 4](#4-pleya-server-pleya-web-en-overige-onderdelen). `package.json` noemt twee runtime-pakketten en zegt zelf `GPL-3.0-only` | `pleya_web/bun.lock`, `pleya_web/package.json` regel 5 en 41 tot en met 44 | Nagekeken, de licenties als steekproef |
| Overzicht van afhankelijkheden, website | 165 pakketten in `website/bun.lock`. Steekproef van drie: `gsap` eigen gratis licentie, `sharp` Apache-2.0, een `sharp-libvips`-variant LGPL-3.0-or-later | `website/bun.lock` | Nagekeken, de licenties als steekproef |
| De app toont de licenties | Ja. Instellingen, Over, Open Source Licenses, ook op tv. Het scherm leest alles uit het register van Flutter; de eigen toevoegingen staan in twee bestanden, met tests | `lib/screens/settings/licenses_screen.dart` regel 31, `lib/utils/bundled_licenses.dart` regel 12, `lib/utils/native_licenses.dart`, `lib/screens/settings/about_screen.dart` regel 166 tot en met 176, `lib/screens/tv/sections/tv_about_screen.dart` regel 71; `test/utils/bundled_licenses_test.dart`, `test/utils/native_licenses_test.dart` | Nagekeken, niet op een toestel |
| Het scherm is compleet | Nee. 33 tekstbestanden in `assets/licenses/`. Fontconfig en Expat staan er nu ook in. Wat ontbreekt staat in het derde punt van de checklist en in `NOTICE` | `assets/licenses/`, `lib/utils/native_licenses.dart` regel 48 tot en met 51, 76 en 77, `NOTICE` regel 20 tot en met 26 | Nagekeken |
| Broncode-aanbod | Staat in de app: de knop Broncode opent de commit van de build, of de voorpagina van de repo als er geen commit is meegegeven. De releaselanes en de CI geven de commit mee | `lib/screens/settings/about_screen.dart` regel 23 tot en met 40 en 128 tot en met 131, `fastlane/Fastfile` regel 570, `.github/workflows/build.yml` regel 29 | Nagekeken, niet op een toestel |
| Naamsvermelding van Plezy | Staat op drie plekken: `NOTICE`, de README en het scherm Over, met een link naar het bovenstroomse project | `NOTICE` regel 4 tot en met 7, `README.md` regel 8, `lib/screens/settings/about_screen.dart` regel 24, 46 tot en met 51 en 135 | Nagekeken |
| Een tag per uitgeleverde build | Deels. Er staat één tag in de repo, `build-474`. Of elke uitgeleverde build er een krijgt is niet vast te stellen uit de repo | `git ls-remote --tags origin` | Nagekeken |
| Lettertypen in de app | Inter (3 bestanden), Archivo Black en Go Noto. De OFL-tekst staat in het licentiescherm. Niet in `NOTICE` | `pubspec.yaml` regel 185 tot en met 195, `assets/fonts/`, `assets/go-noto-current-regular.ttf`, `lib/utils/bundled_licenses.dart` regel 88 tot en met 99 en 142 | Bestanden en scherm nagekeken; de licentie volgens de naamtabel is gelezen |
| Lettertypen van Pleya Web en de website | De bestanden en de licentieteksten staan er | `pleya_web/static/fonts/OFL.txt`, `website/src/lib/assets/fonts/SOURCES.json`, `NOTICE` regel 28 tot en met 30 | Nagekeken dat ze er staan |
| Iconen | 14 navigatie-iconen, 8 spelericonen en de beoordelingsiconen. Alleen `celluloid.svg` heeft een vermelding in het scherm. Van de rest is de herkomst niet vastgelegd | `assets/icons/nav/`, `assets/player_icons/`, `lib/utils/bundled_licenses.dart` regel 100 | Aantallen nagekeken; herkomst gelezen |
| Merkbeelden van Pleya | Naam en logo zijn in `NOTICE` uitgezonderd van de GPL. De bestanden staan in de repo | `NOTICE` regel 9 en 10, `assets/branding/` | Nagekeken |
| Big P, beelden en stem | Staan in de openbare repo: 19 bestanden met beelden, 29 met stem. `NOTICE` noemt Big P niet. Volgens DEC-181 heeft Michel ze zelf gemaakt; welke met externe tools zijn gemaakt staat niet in de repo. De uitzondering geldt voor naam, figuur, beelden en stem, niet voor code en mockups ([App 25](../plans/2026-12-28-alles-open/ANTWOORDEN.md#app-36)) | `assets/branding/bigp`, `assets/audio/bigp`, `NOTICE` | Aantallen nagekeken; herkomst gelezen |
| Gepinde git-forks | 9 pakketten uit 6 repo's, gelijk aan de tabel onder [punt 1](#1-dart-pakketten). Het `LICENSE`-bestand van elke vastgelegde commit is opnieuw gelezen: `auto_updater` MIT, `background_downloader` BSD-3-Clause met MIT, `connectivity_plus` BSD-3-Clause, `material_symbols_icons` Apache-2.0, `sentry` BSD-3-Clause en `sentry_flutter` MIT, `wakelock_plus` BSD-3-Clause. `pubspec.yaml` noemt voor `sentry` en `sentry_flutter` een branchnaam en voor twee repo's (vier pakketten: de drie van `auto_updater` en `material_symbols_icons`) een korte commit; de volledige commit staat in `pubspec.lock` | `pubspec.lock` (de regels `resolved-ref`), `pubspec.yaml` regel 35 tot en met 49, 73 tot en met 84 en 131 tot en met 154 | Nagekeken |
| Kopieën in `third_party/` | Vijf, elk met een `LICENSE`: twee GPL-3.0, twee MIT, één BSD-3-Clause. `os_media_controls` staat in `pubspec.yaml` als git-pakket en komt volgens `pubspec.lock` uit `third_party/`. De twee podspecs van `universal_gamepad` zeggen nog MIT | `third_party/*/LICENSE`, `third_party/upstream.json`, `third_party/universal_gamepad/ios/universal_gamepad.podspec` regel 10 | Nagekeken |
| `pleya_aware` | Nog geen `LICENSE`. Welke licentie het krijgt is een keuze, geen invuloefening | `plugins/pleya_aware/`, `plugins/pleya_aware/ios/pleya_aware.podspec` regel 7 | Nagekeken |
| `Runner.rc` op Windows | Ongewijzigd | `windows/runner/Runner.rc` regel 98 | Nagekeken |
| Shaders in het licentiescherm | Anime4K, NVScaler en ArtCNN staan erin | `lib/utils/bundled_licenses.dart` regel 15, 40, 42 en 65 | Nagekeken |
| De commit is openbaar voor een build uitgaat | Open, ongewijzigd sinds 26 december. Of de repo voor iedereen zichtbaar is, is in deze ronde niet gecontroleerd | geen | Niet nagekeken |
| Broncode van MPVKit, libmpv-android en de recepten van Windows en Linux per build | Open, ongewijzigd sinds 26 december. Er is geen document gevonden dat dit per build vastlegt | geen | Niet nagekeken |
| Android: besluit over ML Kit en Cronet | Open. Wacht op vraag 2 | geen | Gelezen |
| Plek voor de vermeldingen in Pleya Web en bij Pleya Server en de container | Open, ongewijzigd sinds 26 december | geen | Niet nagekeken |
| Linux: lijst en versies van de gekopieerde bibliotheken | Open, ongewijzigd sinds 26 december | geen | Niet nagekeken |
| Share-server: een lockfile | Open. Er staat geen `pubspec.lock` in de map | `share_server/` | Nagekeken |

Nieuw gezien, hier is geen vraag over gesteld, nog niet gedaan:

- [ ] De README noemt Plezy als fork-bron (regel 8), maar de badges, downloadlinks en installatieregels
  (regel 11 tot en met 49 en 123) wijzen nog naar het bovenstroomse project, en regel 168 zegt "Plezy is
  licensed under GPL-3.0". Bijwerken hoort bij de site en de release-informatie (E-04).

Onderwerpen voor de jurist uit deze ronde, zonder oordeel: de vier GPL-3.0-pakketten en de twee
MPL-2.0-pakketten in de app, MPL-2.0 en Python-2.0 in het gereedschap van Pleya Web, de eigen licentie
van `gsap` en LGPL-3.0 bij `sharp` op de website, en de voorwaarden van Google voor ML Kit en Cronet.
De GPL-pakketten, `gsap` en ML Kit en Cronet staan in vraag 1, 8 en 2. MPL-2.0, Python-2.0 en
LGPL-3.0 bij `sharp` staan in vraag N4 van het dossier.

In deze ronde is niets aan code, `LICENSE`, `NOTICE`, `pubspec.yaml` of een lockfile gewijzigd.

### Vragen aan de jurist

Het verzendklare dossier, met deze tien vragen, de vragen uit de inventaris, de punten voor Big P en
een aanvulling van 28 december (22 vragen samen), staat in het
[dossier voor de jurist](../plans/2026-12-28-alles-open/JURIST-DOSSIER.md).

Aanvulling op de vragen in de inventaris van 22 december.

1. Pleya is een GPL-3.0-fork van Plezy, met code van edde746 en andere bijdragers. De app bevat ook
   GPL-builds van mpv en FFmpeg en vier GPL-pakketten. Past dat bij de voorwaarden van de App Store,
   TestFlight en Google Play, en is daar toestemming van rechthebbenden voor nodig? Van wie?
2. Mogen ML Kit en Cronet via Play Services, met voorwaarden van Google, in dezelfde Android-app als
   GPL-3.0-code?
3. Wat moet Pleya aanbieden als bijbehorende broncode bij kant-en-klare binaries van derden, en is een
   link naar de commit van Pleya in de app genoeg?
4. Volstaat één licentiescherm in de app voor de vermeldingen, en welke teksten moeten daar per
   platform minimaal in?
5. Is de OFL-tekst als los bestand naast de lettertypen van Pleya Web genoeg? Wat geldt voor een samengesteld lettertype als Go Noto?
6. Welke voorwaarden gelden voor de logo's van andere diensten en spelers in de app, en is de
   vermelding van het CC BY-SA-icoon van Celluloid in het licentiescherm genoeg?
7. Welke licentie geldt als het bestand en de metadata van een pakket elkaar tegenspreken, zoals bij
   `universal_gamepad`?
8. Mag de website `gsap` gebruiken onder zijn eigen licentie terwijl de broncode in de GPL-repo staat?
9. Wat moet er bij de servercontainer met `ffmpeg` en Debian-pakketten worden geleverd als anderen hem
   krijgen?
10. Past een betaalde ontgrendeling (E-01 en E-03 in de roadmap) bij een app onder de GPL? Wat betekent
    het als anderen de code zelf bouwen, zonder te betalen?

## Niet vastgesteld

- Welke FFmpeg-vlaggen precies in de Windows-DLL zitten, en alles over de ARM64-variant.
- De bibliotheken en versies in een echt gebouwd Linux-pakket.
- De versies van freetype, fribidi, harfbuzz en libunibreak in MPVKit; die komen kant-en-klaar uit
  `mpvkit/libass-build` 0.17.4.
- Of alle letters in het samengestelde Go Noto-bestand onder dezelfde vermelding vallen; de naamtabel
  noemt alleen het Latijn-Grieks-Cyrillische project.
- Indirecte Android-bibliotheken via Gradle (AndroidX, Kotlin); er is geen lockfile. Er is geen APK
  of IPA geopend.
- Per onderdeel wat er in `sky_engine` en in de tvOS-engine zit.

## Bijlage: alle Dart-pakketten

Met een sterretje: rechtstreeks genoemd in `pubspec.yaml`.

### In de app (144)

**BSD-3-Clause (89)**: `args` 2.7.0, `async` 2.13.1, `characters` 1.4.1, `code_assets` 1.2.1, `collection` 1.19.1*, `connectivity_plus` 7.1.1*, `connectivity_plus_platform_interface` 2.1.0*, `convert` 3.1.2, `cronet_http` 1.6.0*, `cross_file` 0.3.5+5, `crypto` 3.0.8*, `cupertino_http` 2.4.0*, `device_info_plus` 12.4.0*, `device_info_plus_platform_interface` 7.0.3, `duration` 4.0.3*, `ffi` 2.2.0, `file` 7.0.1, `fixnum` 1.1.1, `flex_color_picker` 3.8.0*, `flex_seed_scheme` 4.0.1, `flutter` 0.0.0*, `flutter_plugin_android_lifecycle` 2.0.33, `flutter_shaders` 0.1.5, `hooks` 2.0.2, `http` 1.6.0*, `http_parser` 4.1.2, `http_profile` 0.1.0, `intl` 0.20.2*, `isolate_channel` 0.6.1, `jni` 0.14.2, `json_annotation` 4.9.0*, `logging` 1.3.0, `meta` 1.18.0, `mime` 2.1.0, `mobile_scanner` 7.4.0*, `objective_c` 9.5.0, `package_config` 2.2.0, `package_info_plus` 9.0.1*, `package_info_plus_platform_interface` 3.2.1, `path` 1.9.1*, `path_provider` 2.1.5*, `path_provider_android` 2.2.22, `path_provider_foundation` 2.6.0, `path_provider_linux` 2.2.1, `path_provider_platform_interface` 2.1.3*, `path_provider_windows` 2.3.0, `platform` 3.2.0, `plugin_platform_interface` 2.1.8*, `pub_semver` 2.2.1, `qr` 3.0.3, `qr_flutter` 4.1.0*, `record_use` 0.6.0, `saf_stream` 2.0.0*, `saf_util` 2.0.0*, `sentry` 9.16.0*, `share_plus` 12.0.2*, `share_plus_platform_interface` 6.1.0, `shared_preferences` 2.5.4*, `shared_preferences_android` 2.4.21, `shared_preferences_foundation` 2.5.6, `shared_preferences_linux` 2.4.1, `shared_preferences_platform_interface` 2.4.2*, `shared_preferences_web` 2.4.3, `shared_preferences_windows` 2.4.1, `source_span` 1.10.2, `stack_trace` 1.12.1, `stream_channel` 2.1.4, `string_scanner` 1.4.1, `term_glyph` 1.2.2, `typed_data` 1.4.0, `url_launcher` 6.3.2*, `url_launcher_android` 6.3.28, `url_launcher_ios` 6.4.1, `url_launcher_linux` 3.2.2, `url_launcher_macos` 3.2.5, `url_launcher_platform_interface` 2.3.2, `url_launcher_windows` 3.1.5, `vector_graphics` 1.2.5, `vector_graphics_codec` 1.1.13, `vector_graphics_compiler` 1.3.4, `wakelock_plus` 1.4.0*, `wakelock_plus_platform_interface` 1.7.0, `watcher` 1.2.1, `web` 1.1.1, `web_socket` 1.0.1, `web_socket_channel` 3.0.3*, `win32` 5.15.0, `win32_registry` 2.1.0, `xdg_directories` 1.1.0.

**MIT (37)**: `auto_updater` 1.0.0*, `auto_updater_macos` 1.0.0*, `auto_updater_platform_interface` 1.0.0*, `auto_updater_windows` 1.0.0*, `cached_network_image_ce` 4.6.4*, `cached_network_image_platform_interface_ce` 5.2.0, `cached_network_image_web_ce` 2.1.2, `drift` 2.31.0*, `equatable` 2.1.0, `file_picker` 11.0.3*, `flutter_svg` 2.3.2*, `freezed_annotation` 3.1.0*, `liquid_glass_renderer` 0.2.0-dev.4*, `logger` 2.8.0*, `motor` 1.1.0, `nested` 1.0.0, `octo_image` 2.1.3, `path_parsing` 1.1.0, `petitparser` 7.0.2, `provider` 6.1.5+1*, `rate_limiter` 1.0.0*, `screen_retriever` 0.2.0, `screen_retriever_linux` 0.2.0, `screen_retriever_macos` 0.2.0*, `screen_retriever_platform_interface` 0.2.2, `screen_retriever_windows` 0.2.0, `sentry_flutter` 9.16.0*, `serial_csv` 0.5.2, `slang` 4.14.0*, `slang_flutter` 4.14.0*, `sqlite3` 2.9.4, `sqlite3_flutter_libs` 0.5.42*, `string_similarity` 2.2.0*, `uuid` 4.6.0*, `window_manager` 0.5.1*, `xml` 6.6.1*, `yaml` 3.1.4.

**Apache-2.0 (4)**: `clock` 1.1.2, `cryptography` 2.9.0*, `material_color_utilities` 0.13.0, `material_symbols_icons` 4.2906.0*.

**GPL-3.0 (4)**: `dart_discord_presence` 1.2.1*, `os_media_controls` 0.2.4*, `universal_gamepad` 1.5.7*, `win_http` 0.2.3*.

**geen eigen LICENSE-bestand (3)**: `flutter_localizations` 0.0.0, `flutter_web_plugins` 0.0.0, `pleya_aware` 0.1.0*.

**MPL-2.0 (2)**: `dbus` 0.7.15, `nm` 0.5.0.

**BSD-3-Clause en Apache-2.0 (2)**: `hive_ce` 2.22.0, `url_launcher_web` 2.4.2.

**BSD-3-Clause en MIT (1)**: `background_downloader` 9.5.4*.

**verzamelbestand van Flutter (1)**: `sky_engine` 0.0.0.

**BSD-3-Clause en zlib (1)**: `vector_math` 2.2.0.

### Alleen voor bouwen en testen (58)

**BSD-3-Clause (39)**: `_fe_analyzer_shared` 93.0.0, `analyzer` 10.0.1, `analyzer_plugin` 0.14.1, `boolean_selector` 2.1.2, `build` 4.0.7, `build_config` 1.3.3, `build_daemon` 4.1.7, `build_runner` 2.13.0*, `built_collection` 5.1.2, `built_value` 8.13.0, `charcode` 1.4.0, `checked_yaml` 2.0.4, `cli_util` 0.4.2, `code_builder` 4.13.0, `csslib` 1.0.2, `dart_style` 3.1.7, `flutter_lints` 6.0.0*, `glob` 2.2.0, `globbing` 1.0.0, `graphs` 2.3.2, `http_multi_server` 3.2.3, `io` 1.1.0, `json_serializable` 6.11.4*, `leak_tracker` 11.0.2, `leak_tracker_flutter_testing` 3.0.10, `leak_tracker_testing` 3.0.2, `lints` 6.1.0, `matcher` 0.12.19, `pool` 1.5.3, `process` 5.0.6, `properties` 2.1.1, `pubspec_parse` 1.7.0, `shelf` 1.4.3, `shelf_web_socket` 3.0.0, `source_gen` 4.2.4, `stream_transform` 2.1.2, `system_info2` 4.2.0, `test_api` 0.7.11, `vm_service` 15.4.0.

**MIT (12)**: `archive` 4.6.0, `dart_code_linter` 4.0.2*, `drift_dev` 2.31.0*, `flutter_launcher_icons` 0.14.4*, `freezed` 3.2.5*, `html` 0.15.7, `image` 4.12.0, `posix` 6.5.4, `pub_updater` 0.5.0, `sentry_dart_plugin` 3.4.0*, `slang_build_runner` 4.14.0*, `sqlparser` 0.43.1.

**Apache-2.0 (4)**: `ansicolor` 2.0.3, `fake_async` 1.3.3*, `injector` 3.0.0, `source_helper` 1.3.13.

**geen eigen LICENSE-bestand (2)**: `flutter_test` 0.0.0*, `pleya_verify_fixture_server` 0.1.0*.

**BSD-2-Clause (1)**: `recase` 4.1.0.
