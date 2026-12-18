# Ondertitelgrootte bij zoom en beeldvullend (PLR-SUBSIZE-1218)

Roadmap: A-12. Melding Michel, 18 december 2026: ondertitels op de Apple TV vaak te groot bij zoom of beeldvullend, en kleiner zetten helpt niet.

## Oorzaak (uit de code)

- iOS en tvOS vergroten bij beeldvullend de hele videolaag 1,33 keer (`updateVideoGravityIfNeeded` in `shared/apple/MpvPlayer/MpvPlayerCoreBase.swift`). De ondertitels gaan mee; de positie werd daarvoor al gecorrigeerd (`subtitlePositionForScale`), de grootte niet.
- Het Apple TV-paneel kon niet kleiner dan Klein (30). Klein op beeldvullend oogde als 40, groter dan Normaal.
- Op iPhone, iPad en Mac werkte een andere grootte pas bij de volgende titel.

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
- Zoom wordt bewust niet gecompenseerd: niet vastgesteld of mpv de ondertitels bij zoom meeschaalt (PLR8 zegt van niet). Blijft het bij zoom te groot, dan is dat de volgende stap, met een meting in `tvos.player.zoom`.
- ASS volgt de grootte-instelling nog niet zelf; beeldondertitels (PGS, VobSub) zijn niet aanpasbaar en het paneel zegt dat nog niet.
