# A-08: overbodige bevestigingsmeldingen weg

Roadmap: A-08. Branch `a08-meldingen-opruimen`. Aanleiding: Michel, 22 december 2026: op iOS
staat de melding voor de knoppen, terwijl de knop zelf al omslaat.

## Regel

Geen melding als het resultaat zichtbaar is op de plek waar je tikte. Fouten, offline-varianten,
acties waarvan het resultaat niet in beeld is en gebeurtenissen op de achtergrond houden hun melding.

## Weggehaald (21 aanroepen)

| Plek | Melding | Wat de bevestiging nu is |
| --- | --- | --- |
| Detailpagina | gemarkeerd als bekeken of onbekeken | de knop slaat om, met de bestaande tik |
| Detailpagina | download gestart (2), hervat, gewist (2) | de downloadknop toont de stand |
| Detailpagina, tv en mobiel | op of van de kijklijst | de knop slaat om (`announce: false`) |
| Contextmenu op een kaart | gemarkeerd als bekeken of onbekeken | het vinkje op de kaart |
| Collectie | item verwijderd; collectie verwijderd | het item verdwijnt; het scherm sluit |
| Afspeellijst | item verwijderd; lijst verwijderd | idem |
| Metadata bewerken | metadata en artwork bijgewerkt | het scherm sluit en toont het resultaat |
| Plex-match | match toegepast | idem |
| Profiel | naam gewijzigd | de naam staat er |
| Logs | logs gewist | de lijst is leeg |
| mpv-configuratie | preset geladen, preset gewist | het tekstveld en de lijst |
| Downloadlocatie | gewijzigd, hersteld | het pad in de instelling |
| Sneltoetsen | aangepast, hersteld | de lijst |

## Bewust gelaten

Kijklijst vanuit het contextmenu, toegevoegd aan collectie of afspeellijst, gekopieerd, export,
cache geleegd, slaaptimer, synchronisatieregels, Live TV-opnames, Seerr, media gewist, download
gewist vanuit het contextmenu, collectie of lijst gewist vanuit het contextmenu: daar is het
resultaat niet zeker in beeld. Positie en opmaak van de kaart zijn een apart voorstel.

## Bewijs

- `flutter test test/screens/playlist_detail_screen_test.dart test/widgets/media_context_menu_test.dart
  test/widgets/media_context_menu_capabilities_test.dart test/widgets/mobile test/screens/media_detail
  test/screens/settings`: 764 geslaagd, 125 overgeslagen.
- Nieuwe test `clearing the logs empties the list without a notice`; rood met de oude code.
- `scripts/ci_checks.sh`: groen op native format na (`swift-format` ontbreekt in de cloudomgeving).

## Zorgen

- Geen Pleya Verify en geen schermbeeld: er is geen iOS- of tvOS-doel in deze omgeving. Niet op een
  toestel bekeken.
- Alleen het logscherm heeft een test die het wegvallen bewijst; de andere twintig zijn gelezen.
- Twaalf vertaalsleutels zijn nu ongebruikt en staan nog in de bronnen.
- Unified impact: geen; de meldingen staan boven de backends.
