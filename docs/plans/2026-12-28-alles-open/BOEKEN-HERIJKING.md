# Boeken: de oude branch herijkt tegen main

Roadmap: D-01, D-02. Bundel B0 uit het [plan](PLAN.md#spoor-3-e-books). Datum: 28 december 2026.
Status: herijking en voorstel. Dit document bouwt niets. De PR werkt alleen de statuskolom van D-01 en
D-02 bij; zie [onderdeel 5](#5-de-roadmap).

Gemeten op `origin/main` `d2427a524` en `origin/feat/ebooks` `0680777c5`. Gemeenschappelijke
voorouder: `183d69403` (31 augustus 2026). Laatste commit op de branch: 6 september 2026.

**Grenzen.** Dit opent geen protocolvenster. `docs/pleya-protocol/v1/openapi.yaml` is niet gewijzigd.
De oude branch is niet gemerged en niet gerebased. De masterlijst is niet gewijzigd.

De poorten van Michel blijven staan: de meting op echte toestellen, het besluit over het boekenvenster
(DEC-183), en zijn bevestiging op Boek 1 (boeken eerder bouwen) en Boek 4 (drie formaten, model werk,
editie, bestand). Die bevestiging is er nog niet
([DEC-240](../../DECISIONS.md#dec-xxx-open-vragen-beantwoord-door-de-regie), punt 5; ze staat op
[Voor Michel](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md#bevestigen-voor-we-bouwen)). Tot dan wordt er
niets van gebouwd.

**Unified impact.** Boeken komen alleen van Pleya Server (DEC-128). Plex, Jellyfin, Emby, de lokale
map en Pleya Share leveren geen boeken en veranderen niet. Er komt geen tweede boekenbron in de
Unified-laag. Een app die boeken niet kent hoort de bibliotheek te verbergen.

## Hoe dit te lezen

- **[code]**: zelf nagekeken in code of met git, op de twee commits hierboven.
- **[doc]**: gelezen in een document. Niet in code getoetst.
- **[beeld]**: zelf bekeken in een afbeelding op de branch.
- **[voorstel]**: mijn eigen afleiding. Geen besluit.

Wat niet is gedaan: geen tests, geen builds, geen Pleya Verify. "Gebouwd" betekent hier: er staat
code met tests op de branch. Het betekent niet: het is gezien op een toestel. De branch is alleen via
`git show` gelezen. Van de beelden is alleen de samengestelde mockup geopend, niet de 30 losse
schermontwerpen.

**Welk gezag "het plan" hier heeft.** Dit document beroept zich op antwoorden uit
[DEC-240](../../DECISIONS.md#dec-xxx-open-vragen-beantwoord-door-de-regie). Ze horen alle bij de groep
van 39: antwoord van de regie, niet apart door Michel bevestigd, terug te draaien.

- Boek 4 (drie formaten, en daarmee het model werk, editie, bestand) is **advies**. Er wordt niets van
  gebouwd tot Michel het zelf bevestigt.
- Boek 6 (waar je leest, geen lezer op tv in golf 1), Boek 7 (eerst alleen online), Boek 9
  (boekeninstellingen eerst), Boek 10 (overzetten, niet mergen), Onderzoek 2 (identiteit) en Onderzoek
  3 (Locator) zijn **werkaannames** van de regie.

Waar hieronder "het plan" staat over formaten en model, is dat dus Boek 4. De oordelen "opnieuw
bouwen" in 1.2 en de stappen 9.1, 10.7 en 10.8 gelden onder die voorwaarde. Zegt Michel nee op Boek
4, dan blijft het model dichter bij de branch en vervallen 10.7 en 10.8.

Dit document noemt geen titels uit de demogegevens. Zie [onderdeel 1.3](#13-demogegevens).

## In het kort

1. De boekenmap van de branch staat grotendeels los van de rest van de app. Hij leunt op een klein
   aantal gedeelde bestanden. Vijf daarvan zijn op `main` ongewijzigd. **[code]**
2. De navigatie van de branch past niet meer. `main` heeft de telefoonbalk zelf opnieuw gebouwd. Het
   bestand met de keuzeregel van de branch bestaat op `main` niet. **[code]**
3. Het model van de branch is plat: een boek. **[code]** Het plan gaat uit van werk, editie en
   bestand. Dat is advies tot Michel het bevestigt (Boek 4, DEC-240). Onder die voorwaarde wordt het
   model opnieuw gebouwd.
4. De lezer van de branch tekent een vaste pagina uit de demogegevens. Er is geen leesmotor. De schil
   blijft bruikbaar, de pagina zelf vervalt. **[code]**
5. De ontwerpindex liep achter. De branch telt 31 manifestregels, negen gebouwde schermen en drie
   onderwerpen zonder ontwerp. **[code] [beeld]**

De cijfers, zelf nageteld **[code]**:

| Wat | Waarde |
| --- | --- |
| Eigen commits op de branch | 59 |
| Commits achter op `main` | 4804 |
| Commits van de branch die al gelijk op `main` staan (`git cherry`) | 0 |
| Gewijzigde bestanden | 192, met 22.721 regels erbij en 267 eraf |
| Boekencode in `lib/books`, `lib/screens/books` en twee providers | 44 bestanden, 8741 regels |
| Testbestanden over boeken | 21 |
| Andere gewijzigde testbestanden | 15 |
| Pleya Verify-scenario's voor boeken | 10, plus een voor de telefoonbalk |

Het eerdere inventarisverslag noemde 4798 commits achterstand. Dat was gemeten op een oudere `main`.
De rest van dat verslag klopte waar ik het natelde.

## 1. Per onderdeel

Oordeel per regel, een van vier: **zoals het is**, **met aanpassing**, **opnieuw bouwen**,
**vervalt**. "Overzetten" betekent altijd: het bestand overnemen op een verse branch vanaf `main`.
Nooit mergen of rebasen.

### 1.1 Wat er op main veranderde

Dit is de lijst waar de rest van onderdeel 1 naar verwijst. Alles **[code]**.

| # | Wat | Op de branch | Op main |
| --- | --- | --- | --- |
| V1 | Keuzeregel telefoonbalk | `lib/navigation/primary_mobile_destination_policy.dart`, klasse `PrimaryMobileDestinationPolicy`: Home, Series, Films, een wisselende vierde plek (Boeken, anders Live TV, anders Kijklijst, anders Downloads), Mijn Pleya | Het bestand bestaat niet. De balk komt uit `mainScreenBottomNavigationTabs`, `_tabsWithoutBarSlot` en `_phoneBarOrder` in `lib/screens/main_screen.dart`. Vaste volgorde: Home, Series, Films, dan de rest. Geen wisselende plek |
| V2 | Tab-id's | `NavigationTabId` met `books` | `lib/navigation/navigation_tab_id.dart` zonder `books` |
| V3 | Zichtbare tabs | `getVisibleTabs` met `hasBooks` en `_mobileOnlyTabs`. Series, Films en Boeken op elk mobiel toestel, dus ook de iPad | `NavigationTab.getVisibleTabs` met `isPhone`. Series en Films alleen op iPhone en tv. De iPad houdt zijn eigen balk (DEC-103, DEC-104 **[doc]**) |
| V4 | De schil | Alles in `main_screen.dart` (2197 regels) | `main_screen.dart` is 3465 regels. De balk staat in `lib/screens/main/mobile_tab_bar.dart` (`MobileTabBar`) en zweeft als glas. `mobileTabBarExtent` geeft de hoogte |
| V5 | Paginakop | Eigen `_BooksHeader` in `books_home_screen.dart` met logo, zoekglyph en avatar | Gedeelde `MobilePageHeader` in `lib/widgets/mobile/mobile_page_header.dart`, met eigen automation-id's per bestemming |
| V6 | Bladen | `showModalBottomSheet` voor filters en leesinstellingen | De catalogus gebruikt `OverlaySheetHost` en `OverlaySheetController` (`lib/screens/home/mobile_catalog_screen.dart`, `lib/widgets/mobile/mobile_catalog_filters_sheet.dart`). `showModalBottomSheet` komt in `lib/` nog zeven keer voor, niet in de catalogusschermen |
| V7 | Rand tot rand | Niet aanwezig | Regel voor nieuwe iPhone-schermen: achtergrond loopt door onder de statusbalk, vaste balk via `GlassSurface` (DEC-163, `docs/agents/ui-and-tv.md` **[doc]**) |
| V8 | Thematokens | `kAccent` uit `lib/theme/mono_theme.dart` | `mono_theme.dart` is gelijk gebleven. `mono_tokens.dart` kreeg 22 regels erbij. `lib/theme/glass/` is nieuw |
| V9 | Route openen in Verify | `AutomationNavigationHooks.registerRouteOpener` en `openRoute`, type `AutomationRouteOpener` | Bestaan niet. `selectTab` geeft nu `bool?` terug. Scenario's tikken op id: `tap: {id: ...}` |
| V10 | Scherm als knoop in Verify | `AutomationScreen` meldt zich ook in `AutomationRegistry`, met een veld `visible` | Niet aanwezig. `AutomationScreen` meldt alleen gereedheid |
| V11 | Automation-id's | 341 regels, met 36 id's voor boeken (9 schermen, 27 onderdelen) | 1315 regels, geen id's voor boeken. `pleya_verify/automation_ids.yaml` ging van 221 naar 830 regels |
| V12 | Vertalingen | Naamruimte `books` (53 sleutels) en `navigation.books`, alleen in `nl` en `en` | 16 talen. Geen naamruimte `books` |
| V13 | Beslisnummers | De branch noemt zijn navigatiebesluit DEC-094 (eerst DEC-069) | Op `main` zijn DEC-069 en DEC-094 andere besluiten (tv-routestapel en hero-artwork) |
| V14 | Bibliotheeksoort | n.v.t. | `PleyaLibraryKind` kent `movies` en `shows`. `fetchLibraries` in `lib/services/pleya_server_client/parts/browse.dart` laat een onbekende soort weg |

Ongewijzigd tussen branch en `main` **[code]**: `lib/widgets/app_icon.dart`,
`lib/focus/focusable_text_field.dart`, `lib/automation/pleya_verify.dart`,
`lib/widgets/pleya_logo.dart`, `lib/theme/mono_theme.dart`. De pakketnaam is op beide `pleya`.
`lib/automation/automation_node.dart` kreeg op `main` alleen regels erbij.

### 1.2 Model en bron

| Onderdeel | Wat het doet [code] | Past het op main | Oordeel |
| --- | --- | --- | --- |
| `lib/books/book.dart` (`Book`, `BookSeries`, `BookArtwork`) | Een plat boek: id, titel, een auteur als tekst, reeks, voortgang als getal van 0 tot 1, hoofdstuklabel, genres, taal, `isDownloaded`, jaar, pagina's, beschrijving. `BookArtwork` tekent een cover uit kleuren en een vorm | Compileert los. Maar het model heeft geen werk, editie, bestand of formaat | **Opnieuw bouwen** volgens het venstervoorstel (B2), onder de voorwaarde van Boek 4 (advies, nog niet bevestigd). Zonder die bevestiging: **met aanpassing**, zoals H.4 zei. `BookArtwork` overzetten **zoals het is** als terugval wanneer een cover niet laadt |
| `lib/books/books_source.dart`, `BooksSource` | De naad tussen schermen en bron: `books()`, `series()`, `tableOfContents`, `readerPage`, `textSearch` | De naad is goed. `readerPage` geeft een pagina terug; dat hoort bij een leesmotor en niet bij de bron | **Met aanpassing**: `books()` krijgt bladeren, filteren en zoeken via de server. `readerPage` vervalt in B10 |
| `EmptyBooksSource` | Een lege bron. De standaard in een gewone build | Past | **Zoals het is** |
| `DemoBooksSource` en `kBooksEnabled` (`PLEYA_BOOKS`) | Twaalf demoboeken, alleen in een build met de schakelaar | Past technisch. De schakelaar is een compileertijdkeuze; op `main` volgt zichtbaarheid de vlaggen van de server | **Met aanpassing**: alleen nog als proefgegevens voor tests en Verify. Voorstel: met verzonnen titels, zie [2.9](#29-afwijkingen-van-goedgekeurde-ontwerpen). De schakelaar **vervalt** zodra de serverbron er is |
| `lib/providers/books_library_provider.dart` | Drie standen: onbekend, geen boeken, wel boeken. Voorkomt dat de balk bij opstarten twee keer wisselt | Leunt op het weggevallen bestand uit V1 | **Met aanpassing**: de drie standen houden. De bron wordt de servervlag plus minstens een zichtbare boekenbibliotheek ([H.4](../../pleya-server-rebaseline/H-ebooks-gap.md) **[doc]**) |
| `lib/providers/books_home_provider.dart` | Laadt de drie rijen van Boeken-home uit de bron | Past | **Met aanpassing**: rijen van de server, met een echte fout- en laadstand |
| Aansluiting in `lib/navigation/profile_session_screen.dart` | Hangt bron en twee providers per profiel in de boom | `main` is hier 286 regels verder | **Opnieuw bouwen** op de huidige plek |

**Dit wijkt af van H.4.** [H.4](../../pleya-server-rebaseline/H-ebooks-gap.md) **[doc]** wilde de
balkregel (`PrimaryMobileDestinationPolicy`) behouden, de demobron houden voor ontwerpen en Verify,
vijf Verify-scenario's behouden en `book.dart` aanpassen tot een `@freezed`-model. Dit document zegt:
de balkregel vervalt (1.7), de demotitels gaan eruit (1.3), tien scenario's gaan mee met aanpassing
(1.10) en het model wordt opnieuw gebouwd (onder de voorwaarde van Boek 4). H.4 is geschreven voordat
`main` de telefoonbalk zelf bouwde (V1) en voor het advies over werk, editie en bestand. Waar de twee
verschillen, is dit het nieuwere voorstel. H.4 zelf wijzigt hier niet; dat gebeurt pas met het
venstervoorstel (B2).

### 1.3 Demogegevens

| Onderdeel | Wat het doet [code] | Oordeel |
| --- | --- | --- |
| De twaalf boeken en vier reeksen in `books_source.dart` | Titels en auteurs van bestaande, uitgegeven boeken. De covers zijn eigen tekenwerk, geen gekopieerd beeld | Voorstel: **opnieuw bouwen** met verzonnen titels en auteurs. De goedgekeurde ontwerpen tekenen dezelfde titels; zie [2.9](#29-afwijkingen-van-goedgekeurde-ontwerpen) |
| `lib/books/demo_book_reader.dart` | Een leespagina. De tekst is voor de repo geschreven en niet uit het boek geciteerd; dat staat in het bestand zelf. Titel en personages zijn wel van een bestaand boek | **Vervalt**. Een proefboek dat we zelf maken komt ervoor in de plaats (B2p, B3) |
| `lib/books/demo_book_tocs.dart`, `demo_book_text_search.dart` | Inhoudsopgave en zoektreffers bij dezelfde demoboeken | **Vervalt** met de demopagina. De vorm van de gegevens blijft bruikbaar als voorbeeld voor tests |

De regel "geen gekochte boeken in tests" staat in het plan **[doc]**. De demogegevens zijn geen
bestanden en geen citaten. Ze dragen wel bestaande titels. Verzonnen titels halen die vraag weg.

### 1.4 Logica zonder scherm

Deze bestanden importeren alleen Flutter, elkaar en de vertalingen. **[code]**

| Onderdeel | Wat het doet [code] | Oordeel |
| --- | --- | --- |
| `book_filter.dart` (`BookFilter`, `BookFilterOptions`, `BookStatusFilter`) | Filtert de lijst in de app op status, genre, reeks, auteur en taal. Bouwt de keuzes uit wat de plank bevat | **Met aanpassing**: de vorm van een filterkeuze blijft. Het filteren zelf gaat naar de server. De keuze "Gedownload" past niet bij "eerst alleen online" (Boek 7); ontwerp 03 tekent haar wel. Dat is een vraag, zie [2.9](#29-afwijkingen-van-goedgekeurde-ontwerpen) |
| `book_search.dart` (`BookSearchRanking`, `LocalBookSearchRanking`) | Zoekt in de app op een stuk tekst in titel, auteur en reeks | `BookSearchResults` en de naad **zoals het is**. `LocalBookSearchRanking` **vervalt** voor de serverbron en blijft alleen voor proefgegevens |
| `book_toc.dart`, `book_toc_view.dart`, `book_toc_layout.dart` | Boom van delen en hoofdstukken, de rijen die daaruit volgen, en de maten. `BookTocLocator` is een id plus een getal | **Met aanpassing**: de boom en de rijen blijven. De positie komt uit de Readium Locator. De boom wordt gevuld door de leesmotor |
| `book_text_search.dart` (`BookLocator`, `BookSearchHit`, `BookTextSearch`) | Een treffer in een boek. `BookLocator` is een ondoorzichtige tekst die alleen vergeleken wordt | **Met aanpassing**: `BookLocator` wordt de Readium Locator. De naad `BookTextSearch` blijft |
| `book_text_search_layout.dart`, `book_detail_layout.dart`, `book_reader_layout.dart` | Maten per scherm, gemeten op het goedgekeurde ontwerp van 393 punten breed | **Met aanpassing**: opnieuw meten onder de kop en de zwevende balk van `main` (V4, V5, V7) |
| `book_detail_view.dart` | Zet een boek om in de regels van het detailscherm. Laat een lege kolom weg | **Met aanpassing** aan het nieuwe model |
| `book_reader_page.dart` (`BookReaderPosition`, `BookReaderPage`) | De voetregel: procent, en een paginalabel alleen als het boek een paginalijst heeft. Houdt de voortgang tussen 0 en 1 | `BookReaderPosition` **met aanpassing** (gevoed uit de Locator). `BookReaderPage` en `BookReaderParagraph` **vervallen**: de leesmotor tekent de pagina |
| `reader_page_fit.dart` | Rekent uit hoeveel alinea's op de pagina passen | **Vervalt**. Dat is paginering, en die doet de leesmotor |
| `reader_settings.dart` (`ReaderSettings`) | Zes lettergroottes, drie regelafstanden, vier marges, drie thema's. Leeft alleen in het geheugen; er wordt niets bewaard. Verticaal scrollen is getekend en staat uit | **Met aanpassing**: de keuzes vertalen naar de instellingen van de leesmotor en bewaren. Voor PDF en CBZ gelden lettergrootte en regelafstand niet |
| `book_reader_theme.dart` | Drie leesthema's met hun kleuren | **Zoals het is** |
| `reader_typography.dart` | Zet het leeslettertype met de juiste optische maat | **Met aanpassing**, afhankelijk van de lezerproef. Tekent de leesmotor de tekst zelf, dan gaat het lettertype daarheen |

### 1.5 Schermen

Alle zeven schermen zijn alleen voor aanraken gebouwd. In `lib/screens/books` staat geen
`FocusableWrapper` en geen controle op tv. Navigeren gaat met `Navigator.push` en
`MaterialPageRoute`; dat doet `main` voor telefoonschermen ook (`mobile_landing_screen.dart`). **[code]**

| Scherm | Wat het doet [code] | Wat botst met main | Oordeel |
| --- | --- | --- | --- |
| `books_home_screen.dart` (ontwerp 01b) | Kop, titel met "Alle boeken", drie rijen: verder lezen, recent, reeksen | Eigen kop (V5). Route-openers (V9). Onderrand rekent niet met de zwevende balk (V4) | **Met aanpassing**: kop naar `MobilePageHeader`, openers eruit, onderrand uit `mobileTabBarExtent` |
| `all_books_screen.dart` (02) | Raster van drie kolommen, pillen voor filter en sorteren | Opent het filterblad met `showModalBottomSheet` (V6). Openers (V9). Laadt de hele lijst in een keer | **Met aanpassing**: bladeren per pagina van de server, blad via de huidige bladlaag |
| `widgets/book_filter_sheet*.dart` (03) | Blad met vijf groepen. Een keuze voor status, meer keuzes voor de rest | V6. `main` heeft een vergelijkbaar blad voor films en series (`MobileCatalogFiltersSheet`) | **Met aanpassing**. De review van B9 weegt of het blad op de gedeelde bladlaag komt of op het bestaande blad wordt gebouwd. Niet twee bladen naast elkaar zonder reden |
| `books_search_screen.dart` (04) | Zoekveld, vier pillen, drie soorten resultaat. `autocorrect: false` | Zoeken gebeurt in de app | **Met aanpassing**: zoeken via de server (B4), met een stand voor niets gevonden |
| `book_detail_screen.dart` (05) | Cover, voortgang, twee acties, drie feiten, beschrijving. Twee tikken openen een lezer | De actie Downloaden is getekend zonder betekenis | **Met aanpassing**. De actie Downloaden past niet bij "eerst alleen online"; ontwerp 05 tekent haar wel. Dat is een vraag, zie [2.9](#29-afwijkingen-van-goedgekeurde-ontwerpen). De feitenrij toont formaat en editie waar dat past |
| `books_toc_screen.dart` (06) | Inhoudsopgave als boom, met "Ga naar pagina" alleen bij een paginalijst | Krijgt zijn boom uit de demogegevens | **Met aanpassing** in B10 |
| `book_reader_screen.dart` (07) | Leespagina met kop, bediening die verschijnt en verdwijnt, voetregel. Bladwijzer en schuifbalk zijn getekend en doen niets. Er is geen paginering | De pagina is een lijst alinea's uit de demogegevens | Schil **met aanpassing**, pagina **opnieuw bouwen** op de gekozen leesmotor |
| `widgets/reader_settings_sheet.dart`, `reader_settings_controls.dart` (08) | Blad met vijf bedieningen | V6 | **Met aanpassing** in B10 |
| `book_text_search_screen.dart` (09) | Zoeken in het open boek, treffers met hoofdstuk en uitsnede | Zoekt in vaste demotreffers | **Met aanpassing** in B10 |

### 1.6 Widgets

| Onderdeel | Wat het doet [code] | Oordeel |
| --- | --- | --- |
| `book_cover.dart` | Tekent een cover uit `BookArtwork`. Breekt een titel niet midden in een woord | **Met aanpassing**: eerst het echte coverbeeld, dit als terugval |
| `book_rail.dart`, `continue_reading_card.dart` | Rijen en de kaart voor verder lezen. De maten volgen de tekstschaal | **Met aanpassing**: naast `MobileMediaRail` en `MobileMediaCard` van `main` leggen. Alleen een eigen widget houden waar een boek echt anders is (staande cover, voortgang in procent) |
| `book_search_row.dart`, `book_text_search_row.dart`, `book_toc_rows.dart` | Rijen voor zoekresultaat, treffer in boek en inhoudsopgave | **Met aanpassing** aan het nieuwe model |
| `book_detail_actions.dart`, `book_detail_ambience.dart`, `book_description.dart` | Actieblok, de kleurgloed achter de cover, en de beschrijving die inkort op de gemeten letter | **Met aanpassing**: de gloed moet doorlopen onder de statusbalk (V7) |
| `book_reader_chrome.dart` | De bediening van de lezer | **Met aanpassing**: vaste balk via `GlassSurface` waar de regel dat vraagt (V7) |
| `assets/icons/nav/book.svg` | Het pictogram voor Boeken | **Zoals het is** |

### 1.7 Navigatie en schil

| Onderdeel | Wat het doet [code] | Oordeel |
| --- | --- | --- |
| `primary_mobile_destination_policy.dart` en zijn test | V1 | **Vervalt** als bestand. De regel "onbekend is niet hetzelfde als geen boeken" blijft als eis |
| Wijzigingen in `main_screen.dart` (374 regels), `navigation_tabs.dart`, `main_screen_scope.dart`, `side_navigation_rail.dart`, `my_pleya_screen.dart`, `discover_screen.dart`, `discover_scope.dart`, `search_screen.dart` | De vijfdelige balk, Series en Films als tab, zoeken in de kop, Bibliotheken en Live TV in Mijn Pleya | **Vervalt**. `main` heeft dit zelf gebouwd, anders (V1 tot en met V5). `discover_scope.dart` bestaat op `main` niet |
| `NavigationTabId.books` en de tab in `allNavigationTabs` | De bestemming Boeken | **Opnieuw bouwen** op `main`: een regel in de lijst, een regel in `getVisibleTabs`, en een plek in de balk |
| De plek in de balk | Op de branch wint Boeken de vierde plek van Live TV | **Open keuze**. Zie [onderdeel 2.8](#28-de-plek-in-de-balk) |
| Het navigatiebesluit op de branch (DEC-094, eerst DEC-069) | Legt de vijfdelige balk vast | **Vervalt** als nummer (V13). De inhoud die blijft, komt in een nieuw besluit met een `DEC-XXX` |

### 1.8 Lettertype

| Onderdeel | Wat het doet [code] | Oordeel |
| --- | --- | --- |
| `assets/fonts/Literata-Variable.ttf`, `OFL-Literata.txt`, `assets/fonts/README.md` | Het leeslettertype met herkomst, versie, hash en licentietekst. `lib/main.dart` meldt de licentie aan bij de app | **Met aanpassing**. Past op `main`: `pubspec.yaml` kent daar Inter en ArchivoBlack, geen Literata. Pas overzetten in B10 (stap 10.3), na het antwoord van de jurist, en alleen als de leesmotor een eigen lettertype aanneemt |

De controle in dat README gaat uit van een gesloten app **[doc]**. Het boekenonderzoek zegt dat
Pleya onder GPL-3.0 valt **[doc]**. Of dat iets verandert voor dit lettertype is niet beoordeeld. Het
hoort bij de vragen aan de jurist.

### 1.9 Tests

| Onderdeel | Wat het doet [code] | Oordeel |
| --- | --- | --- |
| `test/books/*` (7 bestanden) | Logica: filter, zoeken, inhoudsopgave, lezer, detailmaten, rijen van Boeken-home | **Met aanpassing**, samen met het model. Ze importeren alleen de boekenmap |
| `test/screens/*book*`, `reader_settings_sheet_test.dart`, `books_text_scale_test.dart` (11 bestanden) | Widgettests per scherm, op 393 bij 852. Ook tekstschaal 1,15 | **Met aanpassing**, per scherm mee. De maten opnieuw vaststellen onder de kop en balk van `main` |
| `test/providers/books_library_provider_test.dart` | De drie standen | **Met aanpassing** |
| `test/automation/books_search_result_ids_test.dart` | Elke soort zoekresultaat heeft een eigen id | **Met aanpassing** aan het nieuwe model, na de id's |
| `test/architecture/books_back_glyph_test.dart` | Elke terugknop in de boekenschermen is dezelfde glyph | **Zoals het is** |
| `test/navigation/primary_mobile_destination_policy_test.dart`, `account_entry_point_test.dart`, `watchlist_navigation_test.dart` | De balk van de branch | **Vervalt**. Nieuwe tests horen bij `mainScreenBottomNavigationTabs` |
| De overige twaalf gewijzigde tests (automation, discover, Mijn Pleya, zoeken, opstarten) | Horen bij schilwerk dat vervalt | **Vervalt** voor B9. Zie [onderdeel 1.12](#112-bijvangst-op-de-branch) |

De widgettests van de branch gebruiken geen gedeelde testhulp. `main` heeft die wel, onder meer
`test/test_helpers/glass_phone.dart` en `golden.dart`. Nieuwe schermtests horen daarop te leunen.
**[code]**

### 1.10 Pleya Verify

| Onderdeel | Wat het doet [code] | Oordeel |
| --- | --- | --- |
| Tien scenario's `books.*.yaml` | Per scherm: openen, wachten, onderdelen binnen beeld, schermbeeld. Ze openen schermen met `open: screen.book_detail` en vragen `PLEYA_VERIFY_BOOKS=1` | **Met aanpassing**: de stappen `open` op een gepushte route worden `tap` op een id (V9). De omgevingsvariabele vervalt met de schakelaar |
| `mobile.nav.primary.yaml` | De vijfdelige balk van de branch | **Vervalt** |
| De 36 id's voor boeken in `automation_ids.dart` en het yaml-bestand (daar 37, met `nav.books`) | Schermen, rijen, acties | **Met aanpassing**: opnieuw toevoegen op `main` en het yaml-bestand opnieuw genereren. Het kopje in `automation_ids.dart` noemt een gesloten lijst domeinen zonder `books`. `main` heeft al id's buiten die lijst (`catalog.*`, `landing.*`), dus de lijst wordt niet afgedwongen; het kopje moet wel mee |
| Wijzigingen aan de runner en het contract (`verify_api_v1.md`, `ios_simulator_driver.dart`, `ambiguous_ids.dart`, `node_assertions.dart`) | Typen in de simulator, het veld `visible`, een dubbel id weigeren | **Vervalt** voor B9. `main` kan typen (`typeText` in de driver) en tikken op id. Het veld `visible` en het weigeren van een dubbel id staan niet op `main`; zie 1.12 |

Een fixture met boeken voor de nagebootste server bestaat nergens. Dat is nieuw werk in B9. **[code]**

### 1.11 Ontwerpbestanden en documenten

| Onderdeel | Wat het is [code] | Oordeel |
| --- | --- | --- |
| `docs/assets/ebooks/northstar/*.png` (31 beelden) | De samengestelde mockup en 30 schermontwerpen | **Zoals het is** naar `main`, als eerste stap van het overzetten. Zie de kanttekening hieronder |
| `docs/assets/ebooks/northstar/src/` (tien mappen met html en een renderscript) | De bron van elk goedgekeurd ontwerp | **Zoals het is** |
| `docs/assets/ebooks/northstar/README.md` (1697 regels) | Het manifest met status per beeld, de regels per ontwerp, en per scherm wat ertegen gebouwd is | **Met aanpassing**: de verwijzingen naar DEC-094 en DEC-069 kloppen op `main` niet (V13). De verwijzing naar `feat/netflix-mobile` wordt `main`. De hoofdstukken "wat ertegen gebouwd is" beschrijven de branch en krijgen die kop |
| Wijzigingen in `STATUS.md`, `docs/DECISIONS.md`, `docs/CHANGELOG.md`, `docs/RELEASES.md` | Autoriteitsbestanden, stand september | **Vervalt**. Nooit overnemen. Wat nodig is wordt opnieuw geschreven op `main` |
| `docs/sessions/2026-09-03.md` tot en met `09-05.md` | Sessieverslagen | **Vervalt** voor de app. Blijven op de branch als geschiedenis |
| `docs/testing/pleya-verify-for-agents.md`, `pleya_verify/contract/verify_api_v1.md` | Tekst bij de Verify-wijzigingen | **Vervalt** met 1.10 |
| `website/src/lib/content/manual/*.md` | Handleiding: zoeken en instellingen | **Vervalt**. De handleiding wordt bijgewerkt als boeken uitkomen |

Kanttekening bij de beelden. De samengestelde mockup toont covers die op bestaande uitgaven lijken
**[beeld]**. Het manifest zegt zelf dat commerciële covers niet als ontwerp in de repo horen en dat
de schermontwerpen daarom eigen tekenwerk gebruiken **[doc]**. De dertig schermontwerpen heb ik niet
geopend. Het manifest en de schermontwerpen noemen wel dezelfde bestaande titels als de demogegevens; het
manifest noemt ze in zijn tabel **[code]**. Stap V-b zou ze naar `main` brengen; zie
[2.9](#29-afwijkingen-van-goedgekeurde-ontwerpen). Of de mockup zo naar `main` mag, is niet
beoordeeld, en een reviewer beslist dat niet. Het is een vraag voor Michel: ze staat op
[Voor Michel](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md#boeken-in-de-app) en hoort bij stap V-a. Tot
zijn antwoord blijft de mockup op de oude branch.

### 1.12 Bijvangst op de branch

Twintig van de 59 commits dragen geen boekenlabel (`ebooks` of `boeken` als scope): Verify, automation,
navigatie, zoeken, gereedschap en documenten. Een van de twintig is de commit die de balk met Boeken
invoert (`95b1108aa`). Geen ervan staat gelijk op `main` (`git cherry`).
**[code]** Ze horen niet bij D-01. Dit is alleen een melding; er volgt hier geen werk uit.

| Wat | Stand op main [code] |
| --- | --- |
| Het algemene zoekveld corrigeert de zoekterm niet meer (`57cd5865b`) | `lib/screens/search_screen.dart` zet `autocorrect` niet uit; de standaard van `FocusableTextField` is aan. Of dit op `main` nog speelt is niet getest |
| Verify: het veld `visible` en een scherm als knoop (`f8fe52677`) | Niet aanwezig |
| Verify: een assertie op een dubbel id wordt geweigerd (`a36160575`) | Niet aanwezig in de runner |
| Verify: typen in de iOS-simulator (`23fd3875e`) | `main` heeft een eigen `typeText` |
| De generator van automation-id's raakt Flutter niet (`6c7689661`) | `main` heeft `navigation_tab_id.dart` in eigen vorm |
| Navigatie: balk, Mijn Pleya, zoekingang op de iPad | Door `main` zelf opgelost, anders |

Voorstel: wie de eerste drie nog wil, legt ze voor als eigen klein werk onder het pakket dat erbij
hoort. Dat is een keuze voor de regie, niet voor B9.

## 2. Wat mist tegenover het plan

Het plan staat in [spoor 3](PLAN.md#spoor-3-e-books) en de [antwoorden](ANTWOORDEN.md#e-books-en-audioboeken-15)
**[doc]**. Wat de branch heeft is **[code]**. Het model en de drie formaten (2.1, 2.2) zijn Boek 4:
advies tot Michel het bevestigt. Voortgang (2.3, Onderzoek 3), identiteit (2.4, Onderzoek 2), geen
lezer op tv (2.5, Boek 6) en online alleen (2.7, Boek 7) zijn werkaannames van de regie. Alles volgens
DEC-240, groep van 39. Dit onderdeel beschrijft een verschil; het maakt geen omvang vast.

### 2.1 Werk, editie, bestand

- De branch heeft een klasse `Book`. Er is geen werk, geen editie en geen bestand.
- Taal, jaar en pagina's staan op het boek zelf. In het uitgangspunt van het plan horen ze bij de editie.
- Er is een auteur, als een tekst. Geen lijst van makers, geen rol.
- Een reeks is een id plus een volgnummer. Dat past.
- Het detailscherm kan niet kiezen tussen twee edities of twee bestanden van hetzelfde werk. Daar is
  ook geen ontwerp voor.

### 2.2 Drie formaten

- Er is geen veld voor het formaat.
- Alle begrippen komen uit EPUB: paginalijst, tekst die meeschuift met de lettergrootte, hoofdstukken.
- PDF en CBZ hebben vaste pagina's. Lettergrootte, regelafstand en marge gelden daar niet. Het blad
  leesinstellingen heeft daar geen stand voor.
- De inhoudsopgave gaat uit van delen en hoofdstukken. Een stripbestand heeft alleen pagina's.
- De voetregel "pagina x van y" mag op de branch alleen bij een paginalijst. Bij PDF en CBZ is het
  paginanummer juist de gewone positie.
- Er is geen ontwerp voor een PDF-lezer of een striplezer.
- Er is geen pakket voor EPUB, PDF of archieven in `pubspec.yaml`, op de branch niet en op `main`
  niet.

### 2.3 Voortgang als Readium Locator

- `Book.progress` is een getal. `BookLocator` is een ondoorzichtige tekst. `BookTocLocator` is een id
  plus een getal. Geen van de drie heeft de vorm van een Readium Locator (`href`, `type`, `locations`,
  `text`).
- De voortgang hangt aan het boek, niet aan gebruiker plus editie.
- Er is geen regel voor twee toestellen. De regel wordt die van DEC-183 (`base_revision`), zie het
  [venstervoorstel, 4.5](BOEKEN-VENSTERVOORSTEL.md#45-pakket-f-leespositie-en-verder-lezen).
- Er wordt nergens geschreven. De bron kan alleen lezen.
- De leesinstellingen worden niet bewaard.
- Wat wel klopt: de branch navigeert nooit op een tekenpositie of een schermpagina. Dat is dezelfde
  gedachte als de Locator. De regel "naar beneden afronden" en de grens van 99,5 procent voor
  "uitgelezen" zijn keuzes van de branch; het venstervoorstel moet zeggen of ze blijven.

### 2.4 Identiteit op grootte plus hash

- `Book.id` is een tekst. De demogegevens gebruiken leesbare namen als id.
- Er is geen grootte, geen hash en geen pad. De app hoeft die ook niet zelf te rekenen: de identiteit
  ontstaat op de server.
- Wat de app nodig heeft is een stabiel id per werk, per editie en per bestand, en de kenmerken van
  het bestand waar de leespositie aan hangt (DEC-183 **[doc]**). Dat ontbreekt.
- Een test die vastlegt dat de voortgang een verplaatst bestand volgt, bestaat niet.

### 2.5 Geen lezer op tv

- De branch toont Boeken alleen op mobiel (`_mobileOnlyTabs` plus `isMobile`). Op tv en desktop is er
  geen bestemming. Dat past bij het plan.
- De schermen hebben geen focusgedrag. Dat is goed zolang ze op tv niet bereikbaar zijn.
- Er is geen test die bewijst dat tv en Mac de lezer niet kunnen openen, ook niet via een diepe link
  of via zoeken.
- Op `main` laat `fetchLibraries` een onbekende bibliotheeksoort weg (V14). Zodra de app de soort
  boeken kent, valt die bescherming weg. Dan moet de app zelf zorgen dat de bibliotheek op tv en Mac
  geen bestemming wordt. Dat is een eis voor B9 en staat zo in het plan.
- "iPhone en iPad" in het plan botst met de gate op `main`: daar krijgt alleen de iPhone eigen
  catalogustabs (V3). Waar Boeken op de iPad komt, is niet beslist.

### 2.6 Schermen zonder ontwerp

Zelf bekeken in de samengestelde mockup **[beeld]**: twaalf panelen. Negen hebben een goedgekeurd
schermontwerp, drie niet.

| Onderwerp | Stand | In het plan |
| --- | --- | --- |
| Downloads (paneel 10) | Geen schermontwerp | Later, hangt aan offline lezen |
| Aanbevelingen (paneel 11) | Geen schermontwerp | Later, buiten de eerste fase |
| Boekeninstellingen (paneel 12) | Geen schermontwerp | Bundel B11. Het paneel toont ook instellingen voor offline downloads; die horen niet in golf 1 |

Verder ontbreekt, volgens het manifest zelf **[doc]** en de code **[code]**:

- Elk ontwerp voor de iPad en voor de liggende stand. Het manifest noemt "de vijf iPad-goldens die nog
  komen".
- De lege stand, de stand "niets gevonden", de laadstand en de foutstand, voor elk scherm.
- De melding voor een beveiligd boek.
- Een PDF-lezer en een striplezer.
- De keuze tussen edities of bestanden op het detailscherm.
- Wat een tik aan de rand van de pagina doet, en bladeren in het algemeen.
- De bladwijzer en de schuifbalk in de lezer: getekend, zonder gedrag.
- Android.

### 2.7 Online alleen

Het plan zegt: eerst alleen online. De branch heeft drie sporen van offline: het veld
`Book.isDownloaded`, de filterkeuze "Gedownload" en de actie Downloaden op het detailscherm. De tab
staat op de branch ook als bruikbaar zonder verbinding. Onder de werkaanname van Boek 7 passen die
vier niet in golf 1. Twee ervan staan in een goedgekeurd ontwerp; zie
[2.9](#29-afwijkingen-van-goedgekeurde-ontwerpen).

### 2.8 De plek in de balk

Op `main` is de telefoonbalk: Home, Series, Films, dan wat overblijft (Live TV als die er is), en Mijn
Pleya. **[code]** Komt Boeken erbij, dan zijn er zes kandidaten voor vijf plekken zodra een profiel
ook Live TV heeft. De branch loste dat op met een wisselende vierde plek. Het goedgekeurde ontwerp 00
tekent Boeken op die vierde plek. Het besluit daarover draagt op `main` een nummer dat iets anders
betekent (V13). Er is dus een nieuw besluit nodig: geldt ontwerp 00 nog, en waar gaat Live TV dan
heen. Dat is een productkeuze en hoort bij Michel. De vraag staat op
[Voor Michel](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md#boeken-in-de-app), samen met de vraag waar
Boeken op de iPad komt ([2.5](#25-geen-lezer-op-tv)). Ze blokkeren nu niets; ze zijn nodig voor B9
begint.

### 2.9 Afwijkingen van goedgekeurde ontwerpen

Een goedgekeurd ontwerp vervangen blijft bij Michel (DEC-240, Grenzen). Dit document beslist hier
niets. Vier punten wijken af van wat de goedgekeurde ontwerpen tekenen:

| # | Afwijking | Ontwerp | Waarom het speelt |
| --- | --- | --- | --- |
| A1 | Geen actie Downloaden op het detailscherm | 05 | Eerst alleen online (Boek 7, werkaanname) |
| A2 | Geen filterkeuze "Gedownload" | 03 | Zelfde reden |
| A3 | Geen voortgang in de catalogus zolang B7 er niet is: geen rij verder lezen, geen voortgangsbalk, geen keuze gelezen of ongelezen, geen actie die een lezer opent | 01b, 03, 05 | De leespositie komt met B7 en de lezer met B10; zie onderdeel 3 |
| A4 | Verzonnen titels en eigen covers in plaats van de titels in de ontwerpen | 01b tot en met 09 | De demogegevens en de ontwerpen dragen titels van bestaande boeken |

Voor A1 en A2 is een akkoord van Michel nodig, of een bijgewerkt ontwerp. Voor A3 is de vraag of de
catalogus zonder lezer naar gebruikers mag, of achter de servervlag blijft tot B10 klaar is. Voor A4
is het voorstel: de ontwerpen opnieuw renderen uit `src/` met de verzonnen titels, waarna de visuele
review vastlegt dat alleen tekst en cover verschillen. Alle vier staan als vraag op
[Voor Michel](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md#boeken-in-de-app).

**Beeldbewijs ontbreekt tot dat is beslist.** Zolang een afwijking open staat, kan Pleya Verify een
scherm niet gelijk aan zijn ontwerp tonen. Verify vergelijkt dan op opbouw en maten, niet op inhoud,
en de PR zegt welk beeldbewijs ontbreekt. Een visuele review keurt geen afwijking goed die niemand
heeft besloten.

## 3. Voorstel: overzetten in kleine stappen

Dit is een voorstel. Er wordt hier niets gebouwd. De stappen horen bij B9 en B10 uit het plan en
houden de poorten van die bundels. Uitvoerder van schermwerk is de UI-ontwerpronde; de visuele review
komt van een andere stoel (`docs/agents/ui-and-tv.md` **[doc]**).

Vaste regels voor elke stap:

- Een verse branch vanaf `main`. Bestanden overnemen met `git show origin/feat/ebooks:<pad>`. Niet
  mergen, niet rebasen, geen autoriteitsbestand van de branch overnemen.
- Per stap: gerichte tests, een negatieve controle per gedragsregel, een groene `scripts/ci_checks.sh`.
- Schermwerk krijgt Pleya Verify met beeld naast het goedgekeurde ontwerp. Dat kan alleen een
  Mac-sessie. Kan het niet, dan staat erbij welk bewijs ontbreekt. Waar een afwijking uit
  [2.9](#29-afwijkingen-van-goedgekeurde-ontwerpen) open staat, is "naast het ontwerp" een vergelijking
  op opbouw en maten.
- Elke PR noemt het roadmap-ID en de Unified impact.
- Elke stap laat `main` heel achter. Geen stap merget een soort, een tab of een actie die nog nergens
  heen leidt of die een toestel iets laat tonen dat het niet hoort te tonen.
- Wie zich op een antwoord beroept, noemt DEC-240, het vraagnummer en de groep.

### Vooraf, buiten B9

| Stap | Wat | Poort ervoor | Bewijs |
| --- | --- | --- | --- |
| V-a | Besluit over de plek in de balk en over Boeken op de iPad ([2.8](#28-de-plek-in-de-balk), [2.5](#25-geen-lezer-op-tv)), over de afwijkingen A1 tot en met A4 ([2.9](#29-afwijkingen-van-goedgekeurde-ontwerpen)), en over de vraag of de samengestelde mockup met zijn covers naar `main` mag ([1.11](#111-ontwerpbestanden-en-documenten)) | Michel | Een besluit met `DEC-XXX` |
| V-b | De ontwerpmap inert naar `main`, met het manifest bijgewerkt (1.11) | V-a voor A4 (de titels) en voor de mockup: zonder het ja van Michel gaat de mockup niet mee; docs-review | Linkcontrole; de reviewer legt het manifest naast de beelden. De reviewer beslist niet over de mockup |

### B9: bron en catalogus

Poort uit het plan: B3 en B4 draaien op de testserver, en de app-stroom heeft geen wachtend
releasewerk. Daarbovenop: de bevestiging van Michel op Boek 1 en Boek 4, en V-a.

**B9 heeft niets uit B7 nodig.** Zonder B7 is er geen leespositie. In B9 blijven daarom verborgen: de
rij verder lezen, de voortgangsbalk, de filterkeuze gelezen of ongelezen, en de actie die een lezer
opent. Elk met een test dat het niet getoond wordt. Ze gaan aan in 10.2, samen met de lezer, niet
eerder: stap 10.1 levert alleen de leespositie en toont niets. De catalogus leest
geen voortgang uit proefgegevens of eigen opslag; dat zou een tweede bron zijn.

| Stap | Wat | Uit de branch | Bewijs |
| --- | --- | --- | --- |
| 9.1 | Model volgens het goedgekeurde venstervoorstel: werk, editie, bestand en formaat als Boek 4 is bevestigd | `book.dart` als voorbeeld, `BookArtwork` zoals het is | Unittests op het model. Negatieve controle: een editie zonder bestand wordt niet als leesbaar getoond |
| 9.2 | De naad en de lege bron. Proefgegevens voor tests | `books_source.dart` met aanpassing | Unittests. Met A4 besloten: zoeken op de oude demotitels in `lib/` en `test/` geeft niets |
| 9.3 | In een PR, in deze volgorde: eerst de gate (een boekenbibliotheek is op tv en Mac geen bestemming), dan de soort `books`, de vlaggen en de serverbron met bladeren, filteren en zoeken. De soort merget nooit zonder de gate | Nieuw | Test per platform dat er geen tab, geen rij en geen zoekresultaat naar boeken leidt; die test faalt als de gate weg is. Tests tegen de nagebootste server. Negatieve controle: zonder vlag geen boeken; een onbekende soort blijft verborgen (de bestaande test in `test/pleya_server/pleya_server_browse_test.dart` blijft groen) |
| 9.4 | Vertalingen in zestien talen | `books` en `navigation.books` uit `nl` en `en` | `scripts/codegen.sh`; de poort toont verse gegenereerde bestanden |
| 9.5 | Automation-id's voor boeken en het yaml-bestand | De 36 id's, opnieuw toegevoegd | `test/architecture/automation_ids_test.dart` en `automation_ids_yaml_test.dart` groen; de test op eigen id's per soort zoekresultaat |
| 9.6 | Cover en rijen. De kaart verder lezen niet; die komt in 10.2 | `book_cover.dart`, `book_rail.dart` | Widgettests op tekstschaal 1,0 en 1,15; de covertitel breekt niet midden in een woord |
| 9.7 | Boeken-home en de bestemming in de balk, samen in een PR, volgens V-a. De bestemming verschijnt alleen waar de server de vlag en een boekenbibliotheek meldt | `books_home_screen.dart` op `MobilePageHeader`; `books_library_provider.dart` met aanpassing | Widgettest met de veilige rand op 59 (achtergrond begint op 0). Tests op `mainScreenBottomNavigationTabs`; negatieve controle: bij "onbekend" wisselt de balk niet twee keer. Test dat de rij verder lezen niet getoond wordt. Lege, laad- en foutstand getoetst. Verify met beeld naast 00 en 01b |
| 9.8 | Alle boeken en het filterblad, zonder de statusgroep | `all_books_screen.dart`, `book_filter_sheet*.dart` | Widgettests; test op bladeren per pagina; test dat de statusgroep niet getoond wordt. Verify met beeld naast 02 en 03 |
| 9.9 | Boeken zoeken | `books_search_screen.dart`, `book_search_row.dart` | Test tegen de nagebootste server; test "niets gevonden". Verify met typen en beeld naast 04 |
| 9.10 | Boekdetail: cover, feiten en beschrijving. Geen voortgang en geen actie die een lezer opent | `book_detail_screen.dart` en widgets | Widgettests; test dat voortgang en leesactie niet getoond worden. Verify met beeld naast 05 |
| 9.11 | Slot: Verify-scenario voor de boekenbron (S14.6), de controle op tv en Mac op een draaiende build | Scenario's met aanpassing | Bewijsbundel met beeld. Daarna een echte iPhone, door de eigenaar |

Stap 9.1 tot en met 9.6 hebben geen heel scherm en kunnen in een cloudsessie. Vanaf 9.7 is een
Mac-sessie nodig voor het beeld. Na B9 kan een gebruiker boeken vinden en nog niet lezen; of dat zo
naar gebruikers mag is afwijking A3.

### B10: de lezer

Poort uit het plan: B7 en de lezerproef B2p. Stap 10.6 wacht daarnaast op de weblezer (B8); het plan
noemt B8 niet als poort voor B10.

| Stap | Wat | Uit de branch | Bewijs |
| --- | --- | --- | --- |
| 10.1 | De Readium Locator als type, en lezen en schrijven van de leespositie. Niets zichtbaars: "verder lezen", de voortgangsbalk en de filterkeuze blijven verborgen tot 10.2, want zonder lezer leidt een kaart verder lezen nergens heen | `BookLocator` en `BookReaderPosition` als voorbeeld | Tests tegen de nagebootste server. Negatieve controle: een schrijfactie die de server niet toepast (`applied: false`, de regel van DEC-183) laat de app niet stil terugspringen. Een mislukte schrijfactie verdwijnt niet stil ([H.5](../../pleya-server-rebaseline/H-ebooks-gap.md), punt 5 **[doc]**). Test dat de rij verder lezen, de voortgangsbalk en de filterkeuze nog steeds niet getoond worden |
| 10.2 | De leesmotor voor EPUB in de schil, volgens de uitkomst van B2p, en de actie op het detailscherm die de lezer opent. In dezelfde PR, na de lezer: wat in B9 verborgen bleef, dus de kaart en de rij verder lezen, de voortgangsbalk en de filterkeuze gelezen of ongelezen | De schil van `book_reader_screen.dart` en `book_reader_chrome.dart`; `continue_reading_card.dart`. De eigen pagina vervalt | Widgettests op de schil: de kolom verschuift niet als de bediening verschijnt. De test "twee tikken, een lezer". Test dat een tik op de kaart verder lezen de lezer opent op de bewaarde plek. Widgettests voor gelezen en ongelezen. Verify met beeld naast 07. Een zelfgemaakt proefboek |
| 10.3 | Leesinstellingen: vertalen naar de motor en bewaren. Het leeslettertype met licentiemelding, na het antwoord van de jurist | `reader_settings*.dart`, `book_reader_theme.dart`, het lettertype uit 1.8 | Test dat een instelling een herstart overleeft. Verify met beeld naast 08 |
| 10.4 | Inhoudsopgave uit het boek | `book_toc*.dart`, `books_toc_screen.dart` | Tests op een boek met en zonder paginalijst. Verify met beeld naast 06 |
| 10.5 | Zoeken in boek via de motor | `book_text_search*.dart` | Tests; test "niets gevonden". Verify met beeld naast 09 |
| 10.6 | De positie reist. Wacht op B8 | Nieuw | Web naar iPhone en terug op de testserver. Een echt boek op een echte iPhone, door de eigenaar |
| 10.7 | PDF, als Boek 4 is bevestigd | Nieuw; eerst ontwerp en akkoord | Zoals 10.2, met de positie als pagina |
| 10.8 | CBZ, als Boek 4 is bevestigd | Nieuw; eerst ontwerp en akkoord | Zoals 10.7 |
| 10.9 | Melding voor een beveiligd boek | Nieuw; eerst ontwerp | Test met een proefbestand dat als beveiligd is gemarkeerd; geen poging tot openen |

De gate uit 9.3 loopt in B10 mee: geen route naar de lezer op tv.

### Wat niet wordt overgezet

De balkregel en zijn tests, de wijzigingen aan de schil, de route-openers, de schakelaar
`PLEYA_BOOKS`, de demopagina en de demotreffers, de eigen paginering, de
wijzigingen aan autoriteitsbestanden, de sessieverslagen en de handleidingteksten. Over de vier
offline-sporen beslist V-a.

## 4. De ontwerpindex

Bijgewerkt in [`docs/DESIGN-INDEX.md`, hoofdstuk 4](../../DESIGN-INDEX.md#4-ebooks). Zelf nageteld in
het manifest op de branch **[code]** en in de samengestelde mockup **[beeld]**:

| | De index zei | De branch toont |
| --- | --- | --- |
| Manifestregels | 26 | 31 |
| Op goedgekeurd | 24 | 29 |
| Vervangen | 1 | 1 |
| Bron | 1 | 1 |
| Schermen gebouwd tegen hun ontwerp | 8 | 9 (zoeken in boek erbij, commit `d6a3fbbf5`) |
| Onderwerpen zonder schermontwerp | 4 | 3: downloads, aanbevelingen, boekeninstellingen |

Ook bijgewerkt: de volgende stap, en de opmerking dat het nummer DEC-094 op `main` een ander besluit
is. De tabel in hoofdstuk 1 van de index zei al "9 schermen" en is niet gewijzigd.

Niet gewijzigd, omdat ik het niet kon aantonen: of elk gebouwd scherm nog gelijk is aan zijn ontwerp.
Dat vraagt een draaiende build.

## 5. De roadmap

In [`docs/ROADMAP.md`](../../ROADMAP.md) stond bij D-01 "Status herijken" en bij D-02 "Volgens actueel
branchmanifest vast te stellen". Beide regels zeggen nu dat de herijking is gedaan en verwijzen
hierheen. "Herijkt" geldt pas na de onafhankelijke review van deze PR; dat is de poort van B0.
Prioriteit, volgorde en omvang zijn niet gewijzigd. Wat onderdeel 2 noemt als verschil met het advies
van 28 december, rekt D-02 niet op. Er is niets gebouwd en niets
afgerond; dat staat er ook. De masterlijst is niet aangeraakt.

## Niet vastgesteld

- Of de schermen op de branch vandaag nog bouwen en hun tests halen. Er is niets gedraaid.
- Of de gebouwde schermen gelijk zijn aan hun ontwerp. Alleen de samengestelde mockup is bekeken.
- Of de samengestelde mockup met zijn covers naar `main` mag. Dat is een vraag voor Michel (V-a).
- Of het leeslettertype past bij een app onder GPL-3.0.
- Welke leesmotor het wordt. Dat is de lezerproef (B2p). Hoeveel van de lezerschil blijft, hangt
  daarvan af.
- Hoe het venstervoorstel (B2) werk, editie en bestand precies noemt. Het voorstel staat in
  [BOEKEN-VENSTERVOORSTEL.md](BOEKEN-VENSTERVOORSTEL.md#22-de-drie-lagen-voor-boeken); het is niet
  gereviewd en niet geaccepteerd. Stap 9.1 wacht op het geaccepteerde voorstel.
- Of de zoekfout met autocorrectie op `main` nog speelt.
- Het gedrag op de iPad. Er is geen ontwerp en geen besluit.
- Of Michel Boek 1 en Boek 4 bevestigt. Daar hangen het model en de stappen 9.1, 10.7 en 10.8 aan.
