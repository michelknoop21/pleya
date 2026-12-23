# A-06: meerdere waarden per categorie in de bibliotheek (keuze F2, deel van F3)

Roadmap: A-06. Branch `a06-bibliotheek-meerkeuze`, gestapeld op `a06-bibliotheek-en-hub` (#770) en met `a06-filterlogica` (#768) erin gemerged: zonder de genrefix uit #768 las de lokale index twee genres als "en". Plan: `docs/plans/2026-12-22-filters-en-sortering/PLAN.md`, keuzes F2 en F3 (Michel, 22 december 2026).

## Wijziging

- In een categorie van het bibliotheekfilter (genre, jaar, leeftijd, enzovoort) kun je meerdere waarden aantikken. Ze gelden als alternatieven: Actie of Drama. Een tweede tik haalt een waarde weer weg; "Alle" zet de categorie uit.
- De sheet blijft op de waardelijst staan terwijl je aantikt, en het raster erachter laadt mee zonder de focus te pakken. Voorheen sloot de sheet na elke waarde.
- De rij van de categorie toont alle gekozen namen, met komma's ertussen.
- Snelle keuzes (Ongekeken, Bezig) sluiten de sheet nog zoals het referentiebeeld van de iPhone voorschrijft; dat deel van F3 is niet gebouwd.

Onder de motorkap blijft de keuze één tekst per categorie, zoals ze wordt opgeslagen en gesynchroniseerd. Meerdere waarden staan daarin gescheiden door een teken dat in geen waarde voorkomt (`lib/media/library_filter_values.dart`). Een komma kon niet: buiten Plex is een genre een naam, en een naam kan een komma bevatten.

Unified impact: geen; dit is het filter per bibliotheek. Per backend: Plex krijgt zijn komma, Jellyfin en Emby hun streepje, Pleya Server herhaalde parameters, de lokale index een lijst. Lokale map en Pleya Share hebben geen filtermenu.

## Bewijs

- `flutter test test/media test/screens/libraries test/services/library_query_translator_test.dart test/services/local_library test/pleya_server/pleya_server_filters_test.dart`: 710 geslaagd.
- Nieuw: vier logicatests en drie sheettests (twee waarden op de telefoon, twee waarden op iPad en desktop, en welke melding een waarde en een snelle keuze geven).
- Negatieve controle: met de oude enkelvoudige vertaling faalt de logicatest.
- `scripts/ci_checks.sh`: groen op native format na (`swift-format` ontbreekt in de cloudomgeving).

## Review

Eén onafhankelijke ronde op de exacte diff: geen Critical. Verwerkt:

- De lokale index las twee genres als "en". De fix daarvoor staat in #768 en is in deze branch gemerged.
- Na een wijziging in de open sheet kreeg het raster geen focus meer bij het sluiten. De sheet meldt nu dat hij weg is, en het scherm geeft de focus dan aan het raster zoals na elke filterwissel, ook als de lading nog onderweg was.
- Tests voor de nieuwe melding en voor de lijst op iPad en desktop.
- Twee commentaren rechtgezet.

Deze fixronde is niet opnieuw nagelezen.

## Voor Michel

Een oudere appversie die een filter met twee waarden via de sync ontvangt, toont niets tot het filter gewist is. Het alternatief is de meerkeuze onder een nieuwe sleutel bewaren en onder de oude alleen de eerste waarde laten staan; een oude versie ziet dan een smaller maar geldig filter. Dat is niet gebouwd.

## Wat ontbreekt

- Geen test bouwt de bibliotheektab: het doorgeven aan het laden, het focusherstel na sluiten en de omgezette map voor de alfabetbalk zijn gelezen, niet getest.
- Pleya Server splitst een waarde nog op komma's, dus een genre met een komma in de naam wordt daar twee genres. Dat bestond al.
- Elke tik is een opslag en dus een syncwijziging; er is geen vertraging ingebouwd.

- Geen Pleya Verify, geen schermbeelden, geen toestel. Dit wijkt af van het goedgekeurde iPhone-referentiebeeld op één punt: de waardelijst sluit niet meer na een keuze. `ios.library.phone-look` is niet gedraaid.
- Het laden achter een open sheet met toetsenbord of afstandsbediening is gelezen (`preserveFocus`), niet gemeten.
- Niet tegen een echte server gedraaid: of Plex, Jellyfin en Emby meerdere waarden van elke categorie als alternatieven lezen, volgt uit hun bestaande vertaling in de samengevoegde catalogus.
- Een oudere versie van de app die een keuze met twee waarden via de voorkeurensync ontvangt, kent het scheidingsteken niet en toont dan niets voor die bibliotheek tot het filter gewist is.
- De teller "Filters (n)" telt categorieën, niet waarden.
