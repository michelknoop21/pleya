# A-06: één bediening op tv (F1, deel 2, variant A)

Roadmap: A-06. Branch `a06-een-aanbod-tv`, gestapeld op `a06-een-aanbod` (#776). Keuze van Michel, 22 december 2026: variant A.

## Wat er verandert

Offline Films en Series, één bibliotheek vanaf Bibliotheken en "Alle" van een eigen rij tonen nu het zijpaneel van Alle films over het raster. De rail van drie rijen en de twee oudere panelen erachter zijn van dit scherm af.

- LEFT vanaf kolom 0 opent het paneel, RIGHT of Menu sluit het. Een keuze sluit het en zet de focus op de eerste kaart.
- Het raster houdt zes kolommen als het paneel open staat; de rail kostte er één.
- Het paneel is omhoog niet te verlaten. Naar de bovenbalk ga je vanaf de eerste rij van het raster.
- Het railstreepje links is weg, zoals op Alle films.
- Tijdens een bezoek op een meegegeven filter toont het paneel geen "Filters wissen" (F10). Daarvoor kreeg `TvCatalogSidePanel` de parameter `canClear`.

Unified impact: deze routes draaien op dezelfde samengevoegde catalogus; alleen de bediening verandert.

## Bewijs

- Tweeëntwintig tests beschreven de oude rail en zijn herschreven naar het paneel. Eén is vervallen omdat het gedrag niet meer bestaat (UP uit de rail naar de balk brengt de eerste rij terug). De wandeling langs de rijen en de plaats van het paneel in het venster zijn na de review opnieuw getoetst, nu op het paneel.
- Nieuw: het paneel biedt geen "Filters wissen" tijdens een bezoek, en wel op een gewone pagina met een bewaard filter. Negatieve controle: zonder `canClear` staat de rij er en wordt de test rood.
- Referentiebeelden: achttien bestaande beelden verschilden elk 195 pixels (0,03 procent), het railstreepje links; opnieuw gemaakt in deze omgeving. `tv_catalog_films_rail_open.png` is verwijderd: dat beeld bouwde de oude rail met de hand na. Nieuw: `tv_catalog_side_panel_under_heading.png`, het echte scherm met het paneel open onder de kop, met een controle dat het paneel onder de kop en binnen het venster staat.
- `flutter test test/screens/tv test/widgets/tv test/goldens test/screens/watchlist_screen_test.dart`: 1394 geslaagd, 36 overgeslagen (bestaand). De gate is groen op native format na (`swift-format` ontbreekt in deze omgeving).

## Review

Eén onafhankelijke ronde op de exacte diff: geen Critical, twee Important, acht Minor. Verwerkt:

- Het open paneel op een route met kop had geen beeld en geen controle op zijn plaats. Beide staan er nu; de handgebouwde rail is uit de catalogusgoldens.
- De randgevallenmatrix noemde E13 nog gedekt door een test die niet meer bestaat. De rij noemt nu de nieuwe test en het nieuwe gedrag.
- Verouderd commentaar over de rail in het scherm en het paneel is herschreven.
- Het paneel toonde op deze routes de standaardsortering nog als tag onder de rij Sortering; dat is weg.
- De herschreven tests toetsen weer op welke rij de focus staat.

Niet verwerkt: `TvUnifiedMediaGrid.reservedLeading` heeft geen aanroeper meer, een mogelijke afsnijding onder een scroll-away-host die geen productieroute gebruikt, en de verwijzing in DEC-093 (die volgt bij het toekennen van het nummer). De fixronde is niet opnieuw nagelezen.

## Niet gedaan

- Pleya Verify en een run op Apple TV of Android TV: deze omgeving heeft geen simulator of toestel. Er is ook geen nieuw Verify-scenario geschreven; de bestaande catalogusscenario's lopen via Alle films. Registerrij CAT-F1 staat op TVOS SIM/HARDWARE OPEN.
- De referentiebeelden zijn op Linux gemaakt, niet via de workflow `goldens.yml`. Als CI ze afwijst, moeten ze daar opnieuw gemaakt worden.
- De tv-wizard voor eigen rijen gebruikt het oude paneel nog; de kijklijst en Seerr hun rail.

## Voor Michel

Bekijk op de Apple TV één bibliotheek vanaf Bibliotheken: open het paneel met links, kies een filter, en ga daarna vanaf de eerste rij omhoog naar de balk. Het streepje links dat aangaf dat daar een rail zat is weg; zeg het als je dat mist. Kijk ook naar `test/goldens/tv_catalog_side_panel_under_heading.png`: de kop blijft helder terwijl het vlak eronder dimt. Zeg het als de kop mee moet dimmen.
