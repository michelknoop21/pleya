# A-06: bibliotheek en hub, drie fouten in filteren en sorteren

Roadmap: A-06. Branch `a06-bibliotheek-en-hub`. Plan: `docs/plans/2026-12-22-filters-en-sortering/PLAN.md`, fase 1 punt 4, 7 en 8.

## Wijzigingen

- **Sortering wissen blijft gewist.** De bibliotheek bewaarde een gekozen sortering maar niet het wissen ervan, dus de oude kwam bij het volgende bezoek terug. `StorageService.clearLibrarySort` schrijft een lege keuze. Verwijderen van de sleutel was niet genoeg: dan valt het lezen terug op de waarde van vóór de profielen.
- **Gefilterde lege bibliotheek.** Met actieve filters en geen resultaat stond er "Deze bibliotheek is leeg". Nu "Niets voldoet aan deze filters" met de knop "Filters wissen", dezelfde teksten als in Alle films/series.
- **Hub "alles bekijken".** Het scherm bood de volledige sorteerlijst van de server aan, maar kon er vier uitvoeren; de rest sorteerde stil op titel. Nu worden alleen sorteringen aangeboden die het scherm kan uitvoeren (`lib/media/hub_item_sort.dart`): titel, toegevoegd, releasedatum, jaar, beoordeling, duur, laatst bekeken, aantal keer afgespeeld. Titel volgt de sorteertitel en negeert hoofdletters; releasedatum gebruikt de volledige datum; titels zonder waarde staan achteraan.

Unified impact: de bibliotheek en de hub zijn per bron; de samengevoegde catalogus is niet geraakt. De gewiste sortering reist mee met de voorkeurensync zoals een gekozen sortering.

## Bewijs

- `flutter test test/media/hub_item_sort_test.dart test/services/storage_service_test.dart test/screens/libraries test/screens/continue_watching_overview_test.dart`: geslaagd.
- Nieuwe tests: vijf voor de hub-sortering, twee voor het wissen (waarvan één met een waarde van vóór de profielen).
- `scripts/ci_checks.sh`: groen op native format na (`swift-format` ontbreekt in de cloudomgeving; geen native code geraakt).

## Wat ontbreekt

- Geen test bouwt `LibraryBrowseTab`. De aanroep van `clearLibrarySort` en de nieuwe lege staat zijn gelezen, niet door een test of Pleya Verify bewezen.
- Geen Pleya Verify en geen schermbeelden: dat draait niet in de cloudomgeving. De lege staat is een zichtbare wijziging op telefoon, iPad, desktop en tv en vraagt dat bewijs vóór de merge. Op tv krijgt de knop "Filters wissen" focus via dezelfde `StateView` die Alle films/series gebruikt; dat is niet op een toestel bekeken.
- Een hub waarvan de server alleen niet-ondersteunde sorteringen opsomt, valt terug op de vier standaardsorteringen.
