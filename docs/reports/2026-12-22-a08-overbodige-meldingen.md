# A-08: overbodige bevestigingsmeldingen weg

Roadmap: A-08. Branch `a08-meldingen-opruimen`. Aanleiding: Michel, 22 december 2026: op iOS
staat de melding voor de knoppen, terwijl de knop zelf al omslaat.

## Regel

Geen melding als het resultaat zichtbaar is op de plek waar je tikte. Fouten, offline-varianten,
acties waarvan het resultaat niet in beeld is en gebeurtenissen op de achtergrond houden hun melding.

## Weggehaald (18 aanroepen weg, 2 kijklijstknoppen stil, 2 downloadmeldingen voorwaardelijk)

| Plek | Melding | Wat de bevestiging nu is |
| --- | --- | --- |
| Detailpagina (mobiel, desktop, tv offline) | gemarkeerd als bekeken of onbekeken | de knop slaat om, met de bestaande tik |
| Detailpagina | download gestart waarbij precies één titel in de wachtrij komt (ook een seizoen met één aflevering), opnieuw gestart (2), hervat, gewist (2) | de downloadknop toont de stand; meerdere afleveringen, synchronisatieregels en "niets in de wachtrij gekomen" melden nog wel |
| Detailpagina, tv en mobiel | op of van de kijklijst | de knop slaat om (`announce: false`) |
| Collectie | item verwijderd; collectie verwijderd | het item verdwijnt; het scherm sluit en het overzicht ververst |
| Afspeellijst | item verwijderd | het item verdwijnt |
| Metadata bewerken | metadata en artwork bijgewerkt | het scherm sluit en toont het resultaat |
| Plex-match | match toegepast | idem |
| Profiel | naam gewijzigd | de naam staat er |
| Logs | logs gewist | de lijst is leeg |
| mpv-configuratie | preset gewist | de lijst |
| Downloadlocatie | gewijzigd, hersteld | het pad in de instelling |
| Sneltoetsen | aangepast | de lijst |

## Bewust gelaten

Markeren vanuit het contextmenu (dat menu opent ook op de tv-detailpagina, een afspeellijstregel
en een seriekaart zonder teller, waar geen bekeken-teken staat), afspeellijst gewist (het overzicht
ververst niet aantoonbaar), preset geladen, sneltoetsen hersteld, kijklijst vanuit het contextmenu, toegevoegd aan collectie of afspeellijst, gekopieerd, export,
cache geleegd, slaaptimer, synchronisatieregels, Live TV-opnames, Seerr, media gewist, download
gewist vanuit het contextmenu, collectie of lijst gewist vanuit het contextmenu: daar is het
resultaat niet zeker in beeld. Positie en opmaak van de kaart zijn een apart voorstel.

## Bewijs

- `flutter test test/screens/playlist_detail_screen_test.dart test/widgets/media_context_menu_test.dart
  test/widgets/media_context_menu_capabilities_test.dart test/widgets/mobile test/screens/media_detail
  test/screens/settings`: 764 geslaagd, 125 overgeslagen.
- Nieuwe test `clearing the logs empties the list without a notice`; rood met de oude code.
- Nieuwe test `test/utils/download_result_test.dart` voor wanneer een download nog meldt.
- Review door een onafhankelijke stoel: geen Critical, zes Important. Vier meldingen teruggezet, de
  gewone download van één titel alsnog stil gemaakt. Herreview van de fixronde: één Important (bij nul
  items viel de melding weg terwijl de knop niet verandert), verwerkt met een test.
- `scripts/ci_checks.sh`: groen op native format na (`swift-format` ontbreekt in de cloudomgeving).

## Zorgen

- Geen Pleya Verify en geen schermbeeld: er is geen iOS- of tvOS-doel in deze omgeving. Niet op een
  toestel bekeken.
- Alleen het logscherm heeft een test die het wegvallen bewijst; de rest is gelezen, ook door de review.
- Markeren vanuit het contextmenu meldt nog overal, ook op een kaart met een zichtbaar vinkje. Dat
  per aanroeper onderscheiden is vervolgwerk.
- Na wissen op desktop en Android TV wisselt de downloadknop alleen van kleur en tooltip.
- Een tiental vertaalsleutels is nu ongebruikt en staat nog in de bronnen.
- Unified impact: geen; de meldingen staan boven de backends.
