# A-06: een bezoek aan de catalogus bewaart niets (keuze F10)

Roadmap: A-06. Branch `a06-catalogusstate`. Plan: `docs/plans/2026-12-22-filters-en-sortering/PLAN.md`, fase 1 punt 5 en 6, keuze F10 (Michel, 22 december 2026: volgens de aanbeveling).

## Wijziging

Alle films/series kan openen op een meegegeven filter: één bibliotheek vanaf de tv-pagina Bibliotheken, of "Alle" van een eigen Home-rij. Tot nu toe werd een wijziging tijdens zo'n bezoek de vaste keuze voor de hele catalogus, met de bibliotheekbeperking erbij, en hief "Filters wissen" ook die beperking op. Dat was een vastgelegde keuze van 6 september 2026; F10 vervangt haar.

- Een wijziging tijdens een bezoek geldt voor dat bezoek en wordt niet opgeslagen.
- Wissen brengt je terug naar de filter waarmee je binnenkwam. De wisknop en de lege staat "Niets voldoet aan deze filters" verschijnen pas als je zelf iets hebt toegevoegd.
- De regel staat op één plek, `lib/services/unified_catalog/catalog_visit.dart`, en geldt voor telefoon en tv.

Unified impact: alleen de samengevoegde catalogus, voor elke backend gelijk. De gewone opening zonder meegegeven filter is ongewijzigd.

## Bewijs

- `flutter test test/services/unified_catalog/catalog_visit_test.dart test/screens/home test/screens/tv`: 1004 geslaagd, 37 overgeslagen.
- Nieuw: vijf tests voor de regel, en één schermtest op de telefoon die tijdens een bezoek een sortering kiest en daarna de opslag leest.
- Negatieve controle: met het opslaan weer aan faalt die schermtest.
- `scripts/ci_checks.sh`: groen op native format na (`swift-format` ontbreekt in de cloudomgeving).

## Wat ontbreekt

- Geen schermtest op tv voor het wissen en voor de wisknop die pas verschijnt na een eigen toevoeging; dat deel is gelezen en door de bestaande tv-tests niet gebroken.
- Geen Pleya Verify en geen toestelrun: dat draait niet in de cloudomgeving. Op tv verandert wanneer de rij Wissen in de rail staat, en dat raakt de focusvolgorde.
- Een bezoek dat op een lege filter begint (een Home-rij zonder filter) gedraagt zich als een bezoek: ook daar wordt niets opgeslagen.
- Een leeg resultaat op alleen de filter van binnenkomst toont de algemene lege staat, zonder wisknop.
