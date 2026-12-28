# Boeken in grote opensourceprojecten: wat ons ontwerp stuurt

Roadmap: regie, voor D-01 tot en met D-06 en de boekenregels van de servermasterlijst. Hoort bij het
[plan voor alles wat open staat](PLAN.md).

Michel vroeg op 28 december 2026: "Kijk ook naar grote opensource projecten hoe we om moeten gaan met
matching en voortgang van boeken en verschillende formaten van boeken qua extensies." Dit is de korte
versie van dat onderzoek. Er is alleen openbare documentatie en broncode gelezen. Er is niets
uitgevoerd tegen eigen systemen.

Een getal tussen haken verwijst naar de [bronnenlijst](#bronnen). Wat niet nagelezen kon worden staat
onder [Niet geverifieerd](#niet-geverifieerd).

## In het kort

1. Niemand gebruikt het pad als identiteit van een boek. Komga herkent een verplaatst bestand aan grootte
   plus hash, Audiobookshelf aan het bestandsnummer op schijf, KOReader aan een gedeeltelijke hash. [12, 20, 30]
2. Gegevens in het bestand winnen van de bestandsnaam. Wat een mens corrigeert wordt per veld
   vastgezet. [5, 6, 14]
3. Het Readium Locator-model is het enige positiemodel dat meerdere servers en lezers delen. Het dekt
   EPUB, PDF, strips en audio. [1, 2, 16]
4. Bij twee toestellen wint de nieuwste tijdstempel en wordt een oudere schrijfactie geweigerd. [17, 23, 36]
5. De gedeelde formaatset is EPUB, PDF en CBZ. [7, 11, 34, 35, 43]
6. De leesbibliotheken van Readium hebben een BSD-3-licentie. [28, 34, 35] Of en hoe dat past bij Pleya,
   dat zelf onder GPL-3.0 valt en in de App Store komt, is onze inschatting en gaat mee in de vragen aan
   de jurist. De servers zelf gebruiken we als voorbeeld; hun code nemen we niet over.

## Identiteit en matching

**Hoe projecten een boek herkennen**

| Project | Herkent een boek aan | Gegevens uit het bestand | Externe bronnen |
| --- | --- | --- | --- |
| Calibre | Eigen database; een record met meerdere formaten [40, 42] | Leest bij toevoegen | Zoekt op ISBN voor titel en auteur [41] |
| Kavita | Serienaam; geen match is een nieuwe serie [5] | Wint van de bestandsnaam; leest serie, volgnummer en ISBN uit de EPUB [5, 6, 9] | Alleen in de betaalde dienst [10] |
| Komga | Map is serie, bestand is boek [13] | ComicInfo, EPUB, ISBN ook uit een streepjescode [13] | Geen ingebouwde, voor zover gelezen |
| Audiobookshelf | Map of bestand; valt terug op het bestandsnummer op schijf [20] | Audiotags, bijbestanden, eigen gegevensbestand, in een instelbare rangorde [21] | Meerdere, met een drempel op gelijkenis [22] |
| Jellyfin | Pad in de bibliotheek | EPUB ingebed; andere formaten met een bijbestand [37] | Open Library en andere [37, 38] |
| KOReader | Gedeeltelijke hash van de inhoud [30] | n.v.t. | n.v.t. |

**Wat dit voor ons betekent**

- Drie lagen: **werk** (titel, auteurs met rol, reeks met decimaal volgnummer), **editie** (een uitgave
  in een vorm, met een lijst kenmerken zoals ISBN) en **bestand** (pad, grootte, wijzigingstijd, hash,
  formaat). Geen van de servers heeft dit volledig, voor zover gelezen; Calibre (een boek, meerdere formaten) en
  Audiobookshelf (audio plus een e-book onder een item) zijn de ondergrens. [24, 42]
- Volgnummers zijn decimaal, met een los weergavelabel, zoals bij Komga en Calibre. [14, 42]
- Rollen zijn een lijst van persoon en rol, met vertaler en voorlezer. [6, 25]
- De rangorde bij het vullen van gegevens, van hoog naar laag: een vastgelegde keuze van een mens, een
  bijbestand naast het boek, gegevens in het boek, map en bestandsnaam, een externe bron op kenmerk, een
  externe bron op titel en auteur. Die laatste alleen boven een drempel; anders naar een
  beoordelingslijst. [14, 21, 22, 41, 46]
- Een verdwenen boek gaat eerst naar een prullenbak. Komt er een bestand met dezelfde grootte en hash
  terug, dan is het hetzelfde boek en blijven gegevens en voortgang. [12, 15]
- Het bestandsnummer op schijf is hooguit een extra aanwijzing; het werkt niet over schijven heen. [20]
- Komga waarschuwt dat volledig hashen zwaar is op een grote bibliotheek. [15]

**Externe bronnen en hun voorwaarden**

| Bron | Sleutel nodig | Voorwaarde |
| --- | --- | --- |
| Open Library | nee | Geen bulkgebruik via de API; een herkenbare afzender geeft een hogere limiet [48] |
| Google Books | ja | Geen betaalde app zonder aparte afspraak [50] |
| ComicVine | ja | Alleen niet-commercieel gebruik [51] |
| Hardcover | ja | Voorwaarden niet uit eerste hand gelezen [54] |
| Goodreads | geen nieuwe sleutels | Niet bruikbaar [53] |

Readarr is in 2025 gestopt omdat zijn ene metadatabron onbruikbaar werd. Leun dus nooit op een bron. [52]

## Voortgang

| Model | Wat het bewaart | Sterk | Zwak |
| --- | --- | --- | --- |
| EPUB CFI | Een pad door het boek plus een tekstpositie | Exact binnen hetzelfde bestand [26, 27] | Breekt bij een andere uitgave of een andere lezer [26] |
| Readium Locator | Bestand in het boek, voortgang binnen dat deel, totale voortgang, positie, en de tekst eromheen [1, 3] | Meerdere uitdrukkingen van dezelfde plek, dus een lezer kan terugvallen | De positie hangt af van hoe de lijst berekend is [4] |
| KOSync | Hash, positie van KOReader, percentage, toestel [31, 32] | Eenvoudig, veel lezers | Alleen het percentage is uitwisselbaar [43] |
| Komga | Pagina, gelezen, datum, toestel, en de hele Locator [16] | Bewaart de Locator letterlijk | Zet de positie terug naar pagina 1 als het aantal pagina's verandert [18] |
| Audiobookshelf | Tijd, duur, voortgang, klaar, plus een aparte positie voor het e-book [24] | Luistertijd los van positie | De e-bookpositie is vrije tekst |

**Wat dit voor ons betekent**

- De leespositie is een Readium Locator, per gebruiker en per editie, met de totale voortgang als losse
  kolom voor lijsten en "Verder lezen". Dit sluit aan op het eerdere besluit over de leespositie
  (DEC-183).
- De client stuurt zijn tijd mee. De server weigert een oudere stand en geeft de actuele terug. [17, 36]
- Bij openen vraagt de lezer of je wilt springen naar een nieuwere positie van een ander toestel. Hij
  springt nooit stil terug. KOReader doet het ook zo. [31]
- Niemand gebruikt "de verste positie wint" als enige regel. [31]
- Na een vervangen bestand blijft "gelezen" staan en zoekt de lezer de plek terug, eerst op de tekst
  eromheen, dan op deel en voortgang, dan op totale voortgang. Nooit stil naar pagina 1. Dat herstel op
  tekst is ons ontwerp op basis van het model; een bestaande uitwerking is niet nagelezen.
- Tussen verschillende lezers is alleen een boek met vaste pagina's exact. Bij gewone EPUB valt Komga
  terug op het begin van het hoofdstuk. [18, 19]
- Een e-book en een audioboek van hetzelfde werk krijgen elk een eigen positie. Omrekenen op percentage
  klopt niet. Echte overdracht kan alleen met een boek waarin tekst en tijd aan elkaar gekoppeld zijn;
  dat is een latere golf. [24, 57]

## Formaten en extensies

| Formaat | Extensies | Wie ondersteunt het | Valkuil | Golf bij ons |
| --- | --- | --- | --- | --- |
| EPUB, gewone tekst | `.epub` | iedereen | Scripts in een boek zijn een risico; lezers blokkeren ze [26, 46] | 1 |
| EPUB, vaste opmaak | `.epub` | Readium, Komga, foliate-js | Gedraagt zich als een strip, niet als tekst [18, 26] | 1 herkennen, 2 goed tonen |
| PDF | `.pdf` | iedereen | Slecht om te zetten; grote scans zijn zwaar [40] | 1 |
| Strip in zip | `.cbz`, `.zip` | iedereen | Paginavolgorde volgt de bestandsnaam [13] | 1 |
| Strip in rar | `.cbr`, `.rar` | Kavita, Komga, Stump, Jellyfin; Readium niet | Alleen uitpakken met een bestaande bibliotheek en de licentie naleven [61] | 2, de server pakt uit |
| MOBI | `.mobi`, `.prc` | Audiobookshelf, Jellyfin, KOReader, foliate-js | Verouderd; Readium kan het niet [34, 40] | 2, via omzetten |
| AZW en AZW3 | `.azw`, `.azw3` | Audiobookshelf, Jellyfin, foliate-js | Gekochte boeken zijn vaak beveiligd | 2, via omzetten |
| KEPUB | `.kepub`, `.kepub.epub` | Komga, Kavita, calibre-web | Alleen zinvol met een Kobo | niet nu |
| FB2 | `.fb2`, `.fbz` | Calibre, KOReader, foliate-js | Kleine doelgroep | niet nu |
| Strip in 7z of tar | `.cb7`, `.cbt` | Kavita, Jellyfin, KOReader | Zeldzaam | niet nu |
| KFX | `.kfx` | niemand direct [46] | Alleen via een losse uitbreiding van Calibre | nooit |
| DjVu, tekstbestanden | `.djvu`, `.txt`, `.rtf`, `.docx` | KOReader, Calibre | Geen structuur, of een beperkende licentie | niet |
| Audioboek, een bestand | `.m4b` | Audiobookshelf, Jellyfin | Hoofdstukken zitten in het bestand [21] | eigen spoor |
| Audioboek, een map | `.mp3`, `.m4a` | Audiobookshelf, Jellyfin | Volgorde op schijf- en tracknummer [21] | eigen spoor |
| Audible | `.aax`, `.aa` | niemand | Beveiligd | nooit |

De scanner herkent op inhoud en niet alleen op extensie: een zip met alleen afbeeldingen is een strip,
een zip met het kenmerk van een EPUB is een boek. [13]

**Beveiligde boeken.** Calibre opent ze niet. [40] Geen van de onderzochte servers ontsleutelt zelf,
voor zover gelezen. [46] Dat de gangbare lijn herkennen, melden en niet ontsleutelen is, is onze
samenvatting; de juridische kant is niet getoetst.

## Lezers en licenties

| Waar | Lezer | Licentie | Opmerking |
| --- | --- | --- | --- |
| Web | Readium ts-toolkit voor EPUB | BSD-3 [28] | Kleine versies kunnen iets breken; de versie vastzetten [28] |
| Web | pdf.js voor PDF | Apache-2.0 [47] | Standaardkeuze |
| Web | foliate-js | MIT [26] | Terugvaloptie; richt zich op de nieuwste browsers |
| Web | epub.js | BSD-2 [27] | Weinig onderhouden; alleen als noodoplossing |
| iPhone, iPad, Android | `flutter_readium` | BSD-3 [35, 63] | Jong (versie 0.2); kent EPUB, PDF, CBZ en audio; geen macOS [35] |
| iPhone, iPad, Android | Readium Swift en Kotlin via een eigen koppeling | BSD-3 [34] | Het alternatief als de Flutter-koppeling te jong blijkt |
| Alle platforms | `pdfrx` voor PDF | MIT [66] | Actief onderhouden; noemt tvOS niet |
| macOS | De weblezer in een webvenster | BSD-3 [28] | Readium heeft geen macOS-lezer en plant er geen [34, 35] |
| tvOS | Geen lezer voor gewone tekst | n.v.t. | Readium kent alleen iOS [34] |

**Wat de licenties voor Pleya betekenen.** Onze inschatting, geen juridisch advies. De licenties zelf
zijn nagelezen [7, 28, 32, 33, 45, 63]; de uitleg hieronder niet.

- Pleya valt zelf onder GPL-3.0 (het bestand `LICENSE` in de repo). Pleya is dus geen gesloten app.
- **BSD, MIT en Apache-2.0** gelden als verenigbaar met GPL-3.0. Zulke bibliotheken mogen mee, met
  naamsvermelding en de licentietekst in de app.
- **GPL-3.0** (Kavita, calibre-web) is dezelfde licentie als die van Pleya. Juridisch staat dat
  overnemen niet in de weg. We doen het toch niet: het is andere techniek, en we gebruiken die projecten
  als voorbeeld. Een protocol nabouwen mag.
- **LGPL-3.0** (`flureadium`) is verenigbaar met GPL-3.0. Het bezwaar is praktisch: de BSD-versie van
  hetzelfde pakket bestaat, en elke extra licentievoorwaarde telt mee in de vraag hieronder.
- **AGPL-3.0** (KOReader en zijn syncserver) stelt een extra eis bij gebruik over een netwerk. Code
  daaruit nemen we niet over in de server of de clients zonder antwoord van de jurist.
- **Vraag voor de jurist, niet getoetst:** hoe een app onder GPL-3.0 met deze bibliotheken in de App Store
  mag staan, en wat een latere betaalde versie daaraan verandert. Dat sluit aan op de vragen die al
  klaarliggen.

## Het advies

1. **Model:** werk, editie, bestand. De voortgang hangt aan editie plus gebruiker.
2. **Identiteit:** nooit het pad. Het onderzoek raadt aan: grootte plus volledige hash voor een verplaatst
   bestand, met de gedeeltelijke hash van KOReader ernaast, en een prullenbak voor verdwenen boeken.
   **Het plan kiest lichter:** grootte plus gedeeltelijke hash als eerste herkenning, en de volledige
   hash als achtergrondtaak. Die volledige hash blijft wel nodig, want het eerdere besluit over de
   leespositie (DEC-183) en het voorstel voor de eerste boekenfase rekenen erop.
3. **Matching:** de rangorde hierboven. Geen automatische koppeling op titel en auteur onder een drempel.
4. **Voortgang:** de Readium Locator letterlijk, geen eigen variant. Nieuwste tijdstempel wint, oudere
   schrijfactie geweigerd, nooit stil terugspringen. Dit is wat het onderzoek vond, niet de gekozen
   regel: de beslisregel blijft die van DEC-183, zie het
   [venstervoorstel, 4.5](BOEKEN-VENSTERVOORSTEL.md#45-pakket-f-leespositie-en-verder-lezen).
5. **Formaten:** golf 1 is EPUB, PDF en CBZ. Golf 2 is CBR, vaste opmaak, MOBI en AZW3 via omzetten.
   Nooit KFX, AAX of ontsleutelen.
6. **Lezers:** web met de ts-toolkit en pdf.js; iPhone, iPad en Android met `flutter_readium` als de proef
   slaagt; de Mac via de weblezer; geen lezer op tv in golf 1.
7. **De proef beantwoordt drie vragen:** werkt de ts-toolkit in SvelteKit, is de Flutter-koppeling
   volwassen genoeg op iPhone en Android, en wat doen we op macOS. De proef blijft op een eigen branch.
8. **Poorten.** De meting op echte toestellen en het besluit om het boekenvenster te openen blijven bij
   Michel. Dit onderzoek verandert daar niets aan.
9. **API:** de eigen API blijft de hoofdweg, met een manifest per boek voor de eigen lezers. OPDS en
   KOSync komen na golf 2. De Kobo-koppeling niet. [39, 71]
10. **Externe bronnen:** later, als apart besluit. Dan Open Library eerst, altijd via de server en nooit
   rechtstreeks vanuit een client. Geen Google Books en geen ComicVine zolang de voorwaarden een betaalde
   app uitsluiten.
11. **Niet doen:** beveiliging verwijderen, scripts uit boeken uitvoeren, bestanden van de gebruiker
    wijzigen of verwijderen bij het inlezen, voortgang wissen na een vervangen bestand.

**Unified impact:** de lezer verschilt per platform, het positiemodel en de voortgangsroute zijn gelijk.
Boeken komen alleen van Pleya Server (DEC-128); Plex, Jellyfin, Emby en lokale mappen leveren geen
boeken en veranderen niet.

## Niet geverifieerd

- Dat tvOS geen webvenster en geen ingebouwde PDF-lezer heeft. De pagina's van Apple gaven de
  beschikbaarheid niet terug.
- De onderhoudsstatus van epub.js in jaren en commits.
- De datalicentie van Open Library en de voorwaarden van Hardcover en Audible.
- Hoe Kavita zijn onderdelen intern noemt in de huidige versie; de gelezen bron is een oudere commit.
- De juridische duiding van het omzeilen van beveiliging, en van BSD, MIT, Apache, LGPL en AGPL in een
  app onder GPL-3.0 in de App Store. Dat is een vraag voor de jurist.
- Dat Komga geen ingebouwde externe bronnen heeft, en dat geen van de servers een volledig model van
  werk en editie heeft: aangenomen, niet uitputtend nagelezen.
- Het herstel van een positie via de tekst eromheen: dat is de bedoeling van het model, een uitwerking
  is niet in broncode nagelezen.
- De documentatiesite van Audiobookshelf gaf alleen navigatie terug; daarom is de broncode gebruikt.
- Harde cijfers over laatste commits ontbreken; de GitHub-API was niet bereikbaar.
- AniList, MangaDex, Mylar en LANraragi zijn niet onderzocht.

## Bronnen

De nummers zijn die van het volledige onderzoek; nummers die hier niet gebruikt worden zijn weggelaten.

1. Readium Locator-model: https://readium.org/architecture/models/locators/
2. Readium, aanbevelingen per formaat: https://github.com/readium/architecture/blob/master/models/locators/best-practices/format.md
3. Readium, uitbreiding voor HTML: https://github.com/readium/architecture/blob/master/models/locators/extensions/html.md
4. Readium positielijst: https://github.com/readium/architecture/blob/master/models/locators/positions/README.md
5. Kavita scanner: https://wiki.kavitareader.com/guides/scanner/
6. Kavita EPUB-metadata: https://wiki.kavitareader.com/guides/metadata/epubs/
7. Kavita README: https://github.com/Kareadita/Kavita/blob/develop/README.md
9. Kavita EPUB-scanner: https://wiki.kavitareader.com/guides/scanner/epub/
10. Kavita+: https://wiki.kavitareader.com/kavita+/
11. Komga README en introductie: https://github.com/gotson/komga/blob/master/README.md en https://komga.org/docs/introduction/
12. Komga, verplaatste bestanden en prullenbak: https://github.com/gotson/komga/blob/master/komga/src/main/kotlin/org/gotson/komga/domain/service/LibraryContentLifecycle.kt
13. Komga scannen en analyseren: https://komga.org/docs/guides/scan-analysis-refresh/
14. Komga gegevens bewerken en vastzetten: https://komga.org/docs/guides/edit-metadata/
15. Komga bibliotheekopties: https://komga.org/docs/guides/libraries/
16. Komga leesvoortgang: https://github.com/gotson/komga/blob/master/komga/src/main/kotlin/org/gotson/komga/domain/model/ReadProgress.kt
17. Komga, weigeren van een oudere stand: https://github.com/gotson/komga/blob/master/komga/src/main/kotlin/org/gotson/komga/domain/service/BookLifecycle.kt
18. Komga en KOReader: https://komga.org/docs/guides/koreader/
19. Komga en Kobo: https://komga.org/docs/guides/kobo/
20. Audiobookshelf scanner: https://github.com/advplyr/audiobookshelf/blob/master/server/scanner/LibraryScanner.js
21. Audiobookshelf boekscanner, rangorde: https://www.audiobookshelf.org/guides/book-scanner/
22. Audiobookshelf ondersteunde typen en zoeken: https://github.com/advplyr/audiobookshelf/blob/master/server/utils/globals.js en https://github.com/advplyr/audiobookshelf/blob/master/server/finders/BookFinder.js
23. Audiobookshelf sessies: https://github.com/advplyr/audiobookshelf/blob/master/server/managers/PlaybackSessionManager.js
24. Audiobookshelf voortgang: https://github.com/advplyr/audiobookshelf/blob/master/server/models/MediaProgress.js
25. Audiobookshelf API-documentatie: https://api.audiobookshelf.org/
26. foliate-js README: https://github.com/johnfactotum/foliate-js/blob/main/README.md
27. epub.js README en licentie: https://github.com/futurepress/epub.js/blob/master/README.md
28. Readium ts-toolkit: https://github.com/readium/ts-toolkit/blob/develop/README.md
30. KOReader, gedeeltelijke hash: https://github.com/koreader/koreader/blob/master/frontend/util.lua
31. KOReader KOSync: https://github.com/koreader/koreader/blob/master/plugins/kosync.koplugin/main.lua
32. koreader-sync-server: https://github.com/koreader/koreader-sync-server
33. KOReader README: https://github.com/koreader/koreader/blob/master/README.md
34. Readium Swift en Kotlin: https://github.com/readium/swift-toolkit en https://github.com/readium/kotlin-toolkit
35. flutter_readium README: https://github.com/Notalib/flutter_readium/blob/main/README.md
36. OPDS Progression 1.0 (concept): https://drafts.opds.io/opds-progression-1.0.html
37. Jellyfin boeken: https://jellyfin.org/docs/general/server/media/books/
38. Jellyfin Bookshelf: https://github.com/jellyfin/jellyfin-plugin-bookshelf
39. OPDS-PSE 1.2: https://github.com/anansi-project/opds-pse/blob/master/v1.2.md
40. Calibre FAQ: https://manual.calibre-ebook.com/faq.html
41. Calibre gegevens bewerken: https://manual.calibre-ebook.com/metadata.html
42. Calibre databaseschema: https://github.com/kovidgoyal/calibre/blob/master/resources/metadata_sqlite.sql
43. Stump: https://www.stumpapp.dev/docs/guides/integrations/koreader en https://github.com/stumpapp/stump/blob/main/README.md
45. calibre-web README: https://github.com/janeczku/calibre-web/blob/master/README.md
46. Calibre-Web-Automated README: https://github.com/crocodilestick/Calibre-Web-Automated/blob/main/README.md
47. pdf.js: https://github.com/mozilla/pdf.js
48. Open Library API: https://openlibrary.org/developers/api
50. Google Books API-voorwaarden: https://developers.google.com/books/terms
51. ComicVine API: https://comicvine.gamespot.com/api/
52. Readarr (gearchiveerd): https://github.com/Readarr/Readarr
53. LazyLibrarian: https://lazylibrarian.gitlab.io/
54. Hardcover API (gaf geen toegang bij het lezen): https://docs.hardcover.app/api/getting-started/
57. Storyteller: https://storyteller.sh/
61. RAR-licentie: https://www.rarlab.com/license.htm
63. flutter_readium en flureadium: https://pub.dev/packages/flutter_readium en https://pub.dev/packages/flureadium
66. pdfrx: https://pub.dev/packages/pdfrx
71. OPDS 2.0 en 1.2: https://specs.opds.io/opds-2.0.html en https://specs.opds.io/opds-1.2
