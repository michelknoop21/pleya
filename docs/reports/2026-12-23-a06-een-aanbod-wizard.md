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

- Gerichte tv-testset: zie de PR voor de laatste uitslag.
- Negatieve controle: de wizardtest voor de vijf velden wordt rood zonder de versmalling in `_openSort`.
- Zes referentiebeelden opnieuw gemaakt en bekeken: pilrijen zonder kaders, focus op de gekozen rij.
- Gate groen op native format na (`swift-format` ontbreekt in de cloudomgeving).

## Niet gedaan

- Pleya Verify en een run op Apple TV of Android TV: deze omgeving heeft geen simulator.
- De drie regels `someUnavailable`, `noValues` en `loading` worden nu via het model getoetst; alleen `someUnavailable` staat ook op een referentiebeeld.
- Tests van de oude tweezone-opmaak (scrollen, vervagen, zonegrootte, LEFT/RIGHT tussen zones) zijn vervallen met het venster.

## Open

- De kijklijst en Seerr hebben nog een rail naast het raster.
- De pagina staat in de wizard in het midden van het scherm, niet aan de zijkant: de wizard is zelf een venster in het midden.
