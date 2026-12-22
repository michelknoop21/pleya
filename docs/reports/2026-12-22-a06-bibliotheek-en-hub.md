# A-06: bibliotheek en hub, drie fouten in filteren en sorteren

Roadmap: A-06. Branch `a06-bibliotheek-en-hub`. Plan: `docs/plans/2026-12-22-filters-en-sortering/PLAN.md`, fase 1 punt 4, 7 en 8.

## Wijzigingen

- **Sortering wissen blijft gewist.** De bibliotheek bewaarde een gekozen sortering maar niet het wissen ervan, dus de oude kwam bij het volgende bezoek terug. `StorageService.clearLibrarySort` verwijdert de bewaarde keuze van het actieve profiel.
- **Gefilterde lege bibliotheek.** Met actieve filters en geen resultaat stond er "Deze bibliotheek is leeg". Nu "Niets voldoet aan deze filters" met de knop "Filters wissen", dezelfde teksten als in Alle films/series.
- **Hub "alles bekijken".** Het scherm bood de volledige sorteerlijst van de server aan, maar kon er vier uitvoeren; de rest sorteerde stil op titel. Nu worden alleen sorteringen aangeboden die het scherm kan uitvoeren (`lib/media/hub_item_sort.dart`): titel, toegevoegd, releasedatum, jaar, beoordeling, duur, laatst bekeken, aantal keer afgespeeld. Titel volgt de sorteertitel en de lezing van de catalogus; releasedatum gebruikt de volledige datum; titels zonder waarde staan achteraan.

Unified impact: de bibliotheek en de hub zijn per bron; de samengevoegde catalogus is niet geraakt. Het wissen gaat door hetzelfde verwijderpad als andere voorkeuren.

## Bewijs

- `flutter test test/media/hub_item_sort_test.dart test/services/storage_service_test.dart test/screens/libraries test/screens/continue_watching_overview_test.dart`: geslaagd.
- Nieuwe tests: zes voor de hub-sortering, twee voor het wissen (waarvan één met een waarde van vóór de profielen).
- Negatieve controle: de nieuwe functies bestonden niet, dus de tests compileren niet zonder de wijziging. De fout zelf zat in de tab, die het wissen niet doorgaf aan de opslag; daar is geen test voor (zie onder).
- `scripts/ci_checks.sh`: groen op native format na (`swift-format` ontbreekt in de cloudomgeving; geen native code geraakt).

## Review

Eén onafhankelijke ronde op de exacte diff: geen Critical. Verwerkt:

- Op tv staat er geen knop "Filters wissen" in de lege staat. Omlaag vanaf een chip doet niets boven een leeg raster, dus de knop was zichtbaar maar onbereikbaar. De focus blijft op de chips, waar Filters ze wist.
- Met een gekozen Jellyfin-letter blijft de oude tekst staan: dan kan de letter de oorzaak zijn.
- Het laden start nu vóór het opslaan, zodat er geen moment is waarop "Deze bibliotheek is leeg" staat tussen twee filtersets.
- De hub kent ook `productionYear` en `runtime`, en leest titels zoals de catalogus.

Na de review is het wissen vereenvoudigd van een lege waarde naar verwijderen: een proef liet zien dat de waarde van vóór de profielen al bij het eerste lezen verhuist, zodat de lege waarde niets toevoegde.

Deze fixronde is niet opnieuw nagelezen.

## Wat ontbreekt

- Geen test bouwt `LibraryBrowseTab`. De aanroep van `clearLibrarySort`, de volgorde van laden en opslaan en de lege staat zijn gelezen, niet door een test of Pleya Verify bewezen.
- Geen Pleya Verify en geen schermbeelden: dat draait niet in de cloudomgeving. De lege staat is een zichtbare wijziging op telefoon, iPad, desktop en tv en vraagt dat bewijs vóór de merge.
- Of het wissen op een ander apparaat aankomt is niet getest.
- Met een Jellyfin-letter en filters samen zegt een leeg resultaat nog "Deze bibliotheek is leeg".
- Een hub waarvan de server alleen niet-ondersteunde sorteringen opsomt, valt terug op de vier standaardsorteringen.
