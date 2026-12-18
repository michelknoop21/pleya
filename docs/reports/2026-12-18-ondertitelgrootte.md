# Ondertitelgrootte bij zoom en beeldvullend (PLR-SUBSIZE-1218)

Roadmap: A-12. A-12 is sinds 9 oktober uitgesteld, maar wordt volgens `docs/ROADMAP.md` (Current direction) hervat bij nieuw bewijs; deze melding is dat bewijs. Unified impact: alleen de gedeelde speler, geen backend- of bronpad. Melding Michel, 18 december 2026: ondertitels op de Apple TV vaak te groot bij zoom of beeldvullend, en kleiner zetten helpt niet.

## Oorzaak (uit de code)

- iOS en tvOS vergroten bij beeldvullend de hele videolaag 1,33 keer (`updateVideoGravityIfNeeded` in `shared/apple/MpvPlayer/MpvPlayerCoreBase.swift`). De ondertitels gaan mee; de positie werd daarvoor al gecorrigeerd (`subtitlePositionForScale`), de grootte niet.
- Het Apple TV-paneel kon niet kleiner dan Klein (30). Klein op beeldvullend oogde als 40, groter dan Normaal.
- Op iPhone, iPad en Mac werkte een andere grootte pas bij de volgende titel.

## Waarom het soms wel en soms niet gebeurt (uit de MPVKit-bron)

De ondertitellaag is in `michelknoop21/MPVKit` (`Sources/BuildScripts/patch/libmpv/0004-avfoundation-video-output.patch`) een zusterlaag van de videolaag, geen kind. `sync_osd_layer_frame` zet zijn kader gelijk aan `displayLayer.frame`, en dat is bij een vergrote videolaag het vergrote kader. Die synchronisatie loopt alleen bij `VOCTRL_SET_PANSCAN` (beeldvullend aan of uit), `VOCTRL_VO_OPTS_CHANGED`, `reconfig` (nieuwe titel) en bij een gewijzigde `bounds` of `contentsScale`; een gewijzigde transform alleen triggert hem niet.

Gevolg: de ondertitel neemt de vergroting over die gold bij de laatste synchronisatie. Beeldvullend synchroniseert altijd, dus daar groeien de ondertitels 1,33 keer mee. Zoom alleen gaat niet naar mpv en verandert dus niets, tot het volgende synchronisatiemoment, zoals een nieuwe titel met een bewaarde zoom; dan neemt de ondertitel de zoom ineens wel mee. Bevestigd uit de bron, niet gemeten op een toestel.

## Wijziging

- `VideoFilterManager` schrijft op het laagpad `sub-scale` = 1 / laagfactor, met dezelfde factor als de positiecorrectie. Bij gewoon beeld blijft het 1.
- Apple TV zet `sub-ass-override` op `scale` (mpv's eigen standaard) in plaats van `yes`, zodat ook ASS meekrimpt. Bij `sub-scale` 1 tekent dat identiek.
- Paneelstap Extra klein (24) toegevoegd, met tekst in EN en NL.
- De speler luistert naar `subtitleFontSize` en past een wijziging direct toe (`applySubtitleFontSize`).

## Bewijs

- Gericht: `video_filter_manager_test.dart`, nieuw `test/screens/video_player/subtitle_font_size_test.dart`, plus `test/screens/video_player`, `tv_info_panel_test.dart`, `player_density_dens1_test.dart`: 156 groen.
- Negatieve controle: zonder het schrijven van `sub-scale` en zonder de override-wijziging falen de twee nieuwe tests in `video_filter_manager_test.dart`; met de oude paneelstappen faalt de paneeltest.
- `scripts/ci_checks.sh`: alles groen behalve native format, dat hier niet kan draaien (`swift-format` ontbreekt op Linux; geen native bestand gewijzigd).

## Open

- Geen Pleya Verify en geen hardware: deze sessie draaide op Linux zonder tvOS-simulator. Te controleren op de Apple TV: Klein op beeldvullend gelijk aan Klein op gewoon beeld, voor een SRT- en een ASS-spoor.
- Deze fix klopt voor beeldvullend met zoom 100%. Bij een zoom anders dan 100% hangt de werkelijke ondertitelgrootte af van de zoom bij de laatste synchronisatie, en die kent de app niet. De duurzame oplossing is native: de ondertitellaag na elke transform in de pas laten lopen met de videolaag, en dan in Dart compenseren voor zoom maal beeldvullend. Dat vraagt een Mac-build en een toestelproef.
- iPhone en iPad krijgen dezelfde `sub-scale`-compensatie voor tekstsporen; ASS krijgt hem daar niet, omdat de ASS-override daar op `no` blijft.
- Een opgeslagen grootte van 25 tot en met 27 uit het instellingenscherm toont het paneel nu als Extra klein (24) in plaats van Klein (30).
- De listener in het spelerscherm heeft geen eigen widgettest; alleen de functie die hij aanroept is getest.
- ASS volgt de grootte-instelling nog niet zelf; beeldondertitels (PGS, VobSub) zijn niet aanpasbaar en het paneel zegt dat nog niet.
