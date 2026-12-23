# A-06, F1 deel 3: de tv-wizard in de stijl van het zijpaneel

Roadmap: A-06. Branch `a06-een-aanbod-wizard`. Datum: 23 december 2026.

## Aanleiding

Keuze F1 van Michel (één bediening voor filteren en sorteren) en zijn opmerking van 23 december dat het sorteermenu niet bij de rest van de stijl past. Op de vraag welke kant het op moest koos hij de stijl van het zijpaneel.

## Wijziging

- De tv-wizard voor eigen rijen opent voor Status, Genre, Jaar, Bronnen en Sortering de filter- en sorteerpagina van `TvCatalogSidePanel`, als pagina van zijn eigen venster (`showTvCatalogFilterPage`, `showTvCatalogSortPage`).
- Sorteren: één rij per veld, de richting op de gekozen rij, dezelfde rij opnieuw kiezen draait de richting om. De wizard biedt de vijf velden die een rij kan draaien.
- De pagina opent met de focus op de rij die bij de aangeklikte regel hoort (`entryFocusNode`); zonder die wijziging nam het venster de bovenste rij.
- Verwijderd: `lib/widgets/tv/tv_catalog_filter_panel.dart` en het sorteervenster. `TvCatalogOptionRow` blijft voor het contextmenu en de andere vensters.

## Unified impact

Geen wijziging in query, filters of opslag. De wizard gebruikt hetzelfde `TvCatalogFilterModel` als de catalogus.

## Bewijs

- `flutter test test/screens/tv test/widgets/tv test/goldens test/screens/watchlist_screen_test.dart test/widgets/option_picker_dialog_test.dart test/widgets/mobile`: zie de uitslag in de PR-beschrijving, bijgewerkt na de fixronde.
- `test/widgets/tv/tv_catalog_side_panel_page_test.dart`: acht tests voor de pagina (beginrij, RIGHT en LEFT, aanvinken en toepassen, terug, "geen waarden"). Negatieve controle: drie worden rood tegen de code van vóór de fixronde.
- Negatieve controle: de wizardtest voor de vijf velden wordt rood zonder de versmalling in `_openSort`.
- Gate groen op native format na (`swift-format` ontbreekt in de cloudomgeving).

## Beelden

Testbeelden op 1038x584, niet van een toestel. Alle zes na de fixronde opnieuw bekeken.

| Scherm | Bestand |
| --- | --- |
| Sorteerpagina, focus op het gekozen veld | `test/goldens/tv_catalog_sort_panel.png` |
| Filterpagina, alle categorieën | `test/goldens/tv_catalog_filter_panel_available.png` |
| Filterpagina, categorieën weggelaten met toelichting | `test/goldens/tv_catalog_filter_panel_suppressed.png` |
| Filterpagina, tellers bij Servers en Bibliotheken, focus op Servers | `test/goldens/tv_catalog_filter_panel_multi.png` |
| Categorie Bibliotheken geopend | `test/goldens/tv_catalog_filter_panel_libraries.png` |
| Categorie met waarden | `test/goldens/tv_catalog_filter_panel_values.png` |

## Review

Onafhankelijke review: geen Critical, vier Important, alle vier verwerkt.

1. De beginrij stond na het laden één of twee rijen te laag (op "Alles wissen" in het slechtste geval). De rij wordt nu bij elke opbouw uit de categorie afgeleid zolang de pagina niet verlaten is.
2. RIGHT en LEFT sloten de pagina en gooiden het concept weg. Op een pagina van een venster zijn ze nu een rand.
3. Het beeld van Bibliotheken toonde geen paneel; de test opent nu de categorie en eist dat het paneel er staat.
4. D-pad-tests voor de pagina toegevoegd; J14 in de randgevallenmatrix bijgewerkt.

Controle van de fixronde door een nieuwe stoel: geen Critical, één Important (de test voor de beginrij legde de volgorde op een toestel niet vast; nu een test met een server die pas antwoordt nadat de focus staat) en kleine punten, verwerkt. Twee open risico's staan in registerrij CAT-F1b.

Niet verwerkt: het vermoeden dat een categorie die leeg opent tijdens het laden de focus kwijtraakt als de waarden binnenkomen (bestaande gedeelde code, niet gereproduceerd).

## Niet gedaan

- Pleya Verify en een run op Apple TV of Android TV: deze omgeving heeft geen simulator.
- De regel "laden" heeft geen test meer; "niet beschikbaar" staat alleen op een referentiebeeld.
- Tests van de oude tweezone-opmaak (scrollen, vervagen, zonegrootte, LEFT/RIGHT tussen zones) zijn vervallen met het venster.

## Gedrag dat anders is dan in het oude venster

- Een snelle keuze onder Status past direct toe en sluit de pagina; in het oude venster zat Status achter Toepassen.

## Open

- De kijklijst en Seerr hebben nog een rail naast het raster.
- De pagina staat in de wizard in het midden van het scherm, niet aan de zijkant: de wizard is zelf een venster in het midden.
