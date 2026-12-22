# A-06: één aanbod, telefoon (F1, deel 1)

Roadmap: A-06. Branch `a06-een-aanbod`, gestapeld op `a06-catalogusstate` (#772). Keuze F1 van Michel, 22 december 2026: één aanbod op elk scherm, met het tv-zijpaneel als maat.

## Wat er verandert

Alle films en Alle series op de telefoon bieden nu hetzelfde aan als het tv-zijpaneel.

- **Sorteren:** de dertien velden van `library_menu_definition.dart` in plaats van negen vaste rijen. Een veld begint in zijn eigen richting; het huidige veld nog eens kiezen draait het om, met een pijl op die rij.
- **Filters:** de sheet draait op `TvCatalogFilterModel`, het model achter het tv-zijpaneel. Onder Status staan de snelle keuzes (Alles, Ongekeken, Bezig, en HDR, Dolby Vision, Atmos, Dubbel en Niet gematcht zodra elke bibliotheek ze noemt). Decennium is een eigen rij. Categorieën die de servers zelf noemen (regisseur, acteur, studio en dergelijke) krijgen een rij. De volgorde is die van de gedeelde definitie.
- **Live versmalling:** de telefoon vraagt de Plex-bibliotheken wat ze aanbieden, zoals tv al deed. Een sortering die een server niet noemt staat er niet en wordt niet gevraagd.
- **Eigen rijen:** de samenvatting van een rij noemt nu ook een decennium.

## Bewijs

- `flutter test test/widgets/mobile test/screens/home test/services/unified_catalog test/utils test/screens/tv/tv_catalog_side_panel_test.dart`: 1903 geslaagd.
- Nieuw of herschreven: vier tests voor de sorteersheet, drie voor de filtersheet, één schermtest voor de versmalling.
- Negatieve controle: zonder `narrowedTo` in `MobileCatalogScreen._capabilities` biedt de sheet "Duration" aan en wordt de schermtest rood.
- De bestaande test "two screens on one catalog" werd rood op de eerste versie: het antwoord van de servers startte de samenvoeging altijd opnieuw. Nu alleen als het de vraag van dit scherm verandert.
- `scripts/ci_checks.sh`: groen op native format na (`swift-format` ontbreekt in deze omgeving).

## Unified impact

Raakt alleen de samengevoegde catalogus. Een optie staat er alleen als elke deelnemende bron hem kan (DEC-170); dat blijft zo.

## Wat ontbreekt

- Geen Pleya Verify en geen schermbeelden. De sheets wijken af van de iPhone-referentiebeelden (`04-filters-sheet.png` en de sorteersheet): meer rijen, een andere volgorde in de rail, een pijl op de gekozen sortering.
- De rail heet nog "Status" terwijl er ook HDR onder kan staan. Een nieuw woord vraagt een vertaalsleutel in elke taal; dat hoort bij keuze F5.
- De tv-wizard voor eigen rijen en de drie tv-routes buiten Films en Series gebruiken nog het oude paneel. Dat is deel 2 van F1.
- De wizard voor eigen rijen op de telefoon gebruikt de vaste tabel, zonder live versmalling: daar staan geen HDR of servercategorieën, wel Decennium.
- `TvCatalogFilterModel` heet naar tv en dient nu beide. Hernoemen is een eigen mechanische wijziging.
