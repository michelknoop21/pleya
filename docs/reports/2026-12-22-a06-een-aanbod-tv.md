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

- Tweeëntwintig tests beschreven de oude rail. Ze zijn herschreven naar het paneel; twee zijn vervallen omdat hun gedrag niet meer bestaat (UP uit de rail naar de balk).
- Nieuw: het paneel biedt geen "Filters wissen" tijdens een bezoek. Negatieve controle: zonder `canClear` staat de rij er en wordt de test rood.
- Referentiebeelden: `tv_catalog_state_error.png`, `tv_catalog_state_filter_empty.png`, `tv_catalog_state_loading.png`, `tv_shell_all_movies.png` en `tv_shell_all_series.png` verschilden elk 195 pixels (0,03 procent), het railstreepje. Opnieuw gemaakt in deze omgeving en naast het oude beeld bekeken.
- `flutter test test/screens/tv test/widgets/tv test/goldens test/screens/watchlist_screen_test.dart`: 1392 geslaagd, 36 overgeslagen (bestaand). De gate is groen op native format na (`swift-format` ontbreekt in deze omgeving).

## Niet gedaan

- Pleya Verify en een run op Apple TV of Android TV: deze omgeving heeft geen simulator of toestel. Registerrij CAT-F1 staat op TVOS SIM/HARDWARE OPEN.
- De referentiebeelden zijn op Linux gemaakt, niet via de workflow `goldens.yml`. Als CI ze afwijst, moeten ze daar opnieuw gemaakt worden.
- De tv-wizard voor eigen rijen gebruikt het oude paneel nog; de kijklijst en Seerr hun rail.

## Voor Michel

Bekijk op de Apple TV één bibliotheek vanaf Bibliotheken: open het paneel met links, kies een filter, en ga daarna vanaf de eerste rij omhoog naar de balk. Het streepje links dat aangaf dat daar een rail zat is weg; zeg het als je dat mist.
