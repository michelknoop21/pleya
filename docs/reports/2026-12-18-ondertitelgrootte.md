# Ondertitelgrootte bij zoom en beeldvullend (PLR-SUBSIZE-1218)

Roadmap: A-12. A-12 is sinds 9 oktober uitgesteld, maar wordt volgens `docs/ROADMAP.md` (Current direction) hervat bij nieuw bewijs; deze melding is dat bewijs. Unified impact: alleen de gedeelde speler, geen backend- of bronpad. Melding Michel, 18 december 2026: ondertitels op de Apple TV vaak te groot bij zoom of beeldvullend, en kleiner zetten helpt niet.

## Oorzaak (uit de code)

- iOS en tvOS vergroten bij beeldvullend de hele videolaag 1,33 keer (`updateVideoGravityIfNeeded` in `shared/apple/MpvPlayer/MpvPlayerCoreBase.swift`). De ondertitels gaan mee; de positie werd daarvoor al gecorrigeerd (`subtitlePositionForScale`), de grootte niet.
- Het Apple TV-paneel kon niet kleiner dan Klein (30). Klein op beeldvullend oogde als 40, groter dan Normaal.
- Op iPhone, iPad en Mac werkte een andere grootte pas bij de volgende titel.

## Waarom het soms wel en soms niet gebeurt (uit de MPVKit-bron)

De ondertitellaag is in `michelknoop21/MPVKit` (`Sources/BuildScripts/patch/libmpv/0004-avfoundation-video-output.patch`) een zusterlaag van de videolaag, geen kind. `sync_osd_layer_frame` zet zijn kader gelijk aan `displayLayer.frame`, en dat is bij een vergrote videolaag het vergrote kader. Die synchronisatie loopt alleen bij `VOCTRL_SET_PANSCAN` (beeldvullend aan of uit), `VOCTRL_VO_OPTS_CHANGED`, `reconfig` (nieuwe titel) en bij een gewijzigde `bounds` of `contentsScale`; een gewijzigde transform alleen triggert hem niet.

Gevolg: de ondertitel neemt de vergroting over die gold bij de laatste synchronisatie. Beeldvullend synchroniseert altijd, dus daar groeien de ondertitels 1,33 keer mee. Zoom alleen gaat niet naar mpv en verandert dus niets, tot het volgende synchronisatiemoment, zoals een nieuwe titel met een bewaarde zoom; dan neemt de ondertitel de zoom ineens wel mee. Bevestigd uit de bron, niet gemeten op een toestel. Dit spreekt de aanname bij PLR8 tegen dat de OSD zoom "nooit" ziet.

## Wijziging

- Native (`syncOverlaySiblingFrames` in `MpvPlayerCoreBase.swift`, ook aangeroepen vanuit `updateFrame` in `ios/Runner/MpvPlayer/MpvPlayerCore.swift`): na elke transform krijgt elke zuster-`AVSampleBufferDisplayLayer` van de videolaag hetzelfde kader. Dat is wat `sync_osd_layer_frame` ook doet, alleen nu altijd. De container bevat alleen de videolaag en de OSD-laag van mpv. macOS raakt dit niet.
- `VideoFilterManager` schrijft op het laagpad `sub-scale` = 1 / laagfactor, met laagfactor = zoom maal beeldvullend (`layerScaleForSubtitles`). Dezelfde factor stuurt de `sub-pos`-correctie, ook onder 1 bij uitzoomen. Bij gewoon beeld op 100% blijft alles zoals het was. Op het mpv-native pad (macOS) verandert er niets: daar blijft uitzoomen de positie ongemoeid.
- Apple TV zet `sub-ass-override` op `scale` (mpv's eigen standaard) in plaats van `yes`, zodat ook ASS meekrimpt. Bij `sub-scale` 1 tekent dat identiek.
- Paneelstap Extra klein (24) toegevoegd, met tekst in EN en NL.
- De speler luistert naar `subtitleFontSize` en past een wijziging direct toe (`applySubtitleFontSize`).

## Bewijs

- Gericht: `video_filter_manager_test.dart`, nieuw `test/screens/video_player/subtitle_font_size_test.dart`, plus `test/screens/video_player`, `tv_info_panel_test.dart`, `player_density_dens1_test.dart`: 160 groen.
- Negatieve controle beeldvullend: zonder het schrijven van `sub-scale` en zonder de override-wijziging falen de twee nieuwe tests in `video_filter_manager_test.dart`; met de oude paneelstappen faalt de paneeltest.
- Negatieve controle zoom: met een laagfactor zonder zoom falen vier tests (zoom 75/150/100%, beeldvullend plus zoom, de factorhelper en de herziene PLR8-test).
- `scripts/ci_checks.sh`: alles groen behalve native format, dat hier niet kan draaien (`swift-format` ontbreekt op Linux). De Swift-wijziging is daarom niet lokaal gecompileerd of geformatteerd; CI doet dat in Native Formatting en de Verify-job op de iOS-simulator. tvOS bouwt in CI niet verplicht.

## Open

- Geen Pleya Verify en geen hardware: deze sessie draaide op Linux zonder tvOS-simulator. Te controleren op de Apple TV, met een SRT- en een ASS-spoor: Klein even groot bij 100%, 150%, 75% en beeldvullend; daarna een nieuwe titel starten met een bewaarde zoom. Verwachte positie: bij 100%, 150% en beeldvullend onderin beeld. Bij 75% staat de ondertitel onderin het verkleinde beeld, op ongeveer 87,5% van de schermhoogte, niet onderin het scherm: de positie mag niet verder dan de rand van de OSD-laag, en die krimpt mee met het beeld.
- De Swift-wijziging heeft geen geautomatiseerde test en is niet lokaal gebouwd. Alleen de Dart-kant is unit-bewezen.
- Mogelijke flits: bij een zoomwijziging kan een ondertitel die al in beeld staat heel even op de oude grootte verschijnen, tot mpv de nieuwe `sub-scale` tekent. Bij beeldvullend wist mpv de OSD-buffer, bij zoom niet. Op het toestel letten op een zichtbare sprong.
- Risico native: mpv's eigen `sync_osd_layer_frame` loopt asynchroon op de main queue en zet hetzelfde kader; beide schrijven `displayLayer.frame`, dus ze kunnen elkaar niet tegenspreken. Een PiP-laag hangt niet in deze container.
- Code-review (Michel, 18 dec), twee bevindingen:
  - **Verwerkt: ASS op iPhone en iPad.** De zoomfix laat de OSD-laag op heel iOS meegroeien. iPhone en iPad hielden `sub-ass-override=no`, waarbij mpv `sub-scale` en `sub-pos` voor ASS negeert. Een ASS-spoor op 2x zoom werd zo twee keer te groot en zakte onder de rand. Nu krijgt heel iOS `scale` in plaats van `no`/`yes`, via de gedeelde voorwaarde `VideoFilterManager.platformScalesVideoLayer`. Gevolg: ook een expliciete keuze `no` wordt op iPhone en iPad `scale`, zoals op Apple TV al gebeurde. Bij zoom 100% tekent dat zoals `yes`, en ASS volgt dan ook de lift en de positie van tekstsporen.
  - **Negatieve controle niet mogelijk:** de fout zat in een platformvoorwaarde, en op Linux is `Platform.isIOS` altijd false. De helper is getest, de voorwaarde alleen gelezen. Op de iPhone te controleren: een ASS-spoor bij zoom 2x.
  - **Verworpen: geheugen van de OSD-buffer.** De rastermaat van de ondertitels komt uit `displayLayer.bounds × contentsScale`, dus de bounds zonder transform (`update_avfoundation_geometry` in `0004-avfoundation-video-output.patch`). Het grotere kader van de OSD-laag rekt dezelfde buffer alleen uit (`videoGravity = Resize`) en alloceert niets extra.
- Een opgeslagen grootte van 25 tot en met 27 uit het instellingenscherm toont het paneel nu als Extra klein (24) in plaats van Klein (30).
- De listener in het spelerscherm heeft geen eigen widgettest; alleen de functie die hij aanroept is getest.
- ASS volgt de grootte-instelling nog niet zelf; beeldondertitels (PGS, VobSub) zijn niet aanpasbaar en het paneel zegt dat nog niet.
