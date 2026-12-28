# Lezerproef B2p: het cloud-deel

Roadmap: D-01. Unified impact: geen (onderzoek). Hoort bij het
[plan voor alles wat open staat](PLAN.md), rij B2p, en bij het
[venstervoorstel](BOEKEN-VENSTERVOORSTEL.md) (vragen V9 tot en met V12).

Dit is het verslag van een wegwerpproef, gedraaid op 28 december 2026 in een cloudsessie. Er staat
geen proefcode op `main`; de proef is bewaard op een eigen branch die niet gemerged wordt (zie
[Herhalen](#herhalen)). Het boekenvenster is niet geopend en `openapi.yaml` is niet aangeraakt.
Het toesteldeel van B2p (iPhone, iPad, Android, Mac) is niet gedaan en blijft open.

Bij elke bewering staat hoe ze is vastgesteld: **[gedraaid]** is hier uitgevoerd en gemeten,
**[gelezen]** komt uit documentatie, een pakketpagina of broncode en is niet uitgevoerd.

## In het kort

1. **Web: de ts-toolkit werkt in SvelteKit, maar niet onder de huidige CSP van Pleya Web, en hij
   schermt boekinhoud niet zelf af.** Laden, bladeren, de plek uitlezen en terugzetten werken. De
   `href` is het pad in de zip, zonder voorvoegsel. Scripts uit het proefboek liepen niet, maar dat
   hangt aan twee voorwaarden die wij zelf moeten afdwingen. Valt een van de twee weg, dan las een
   script uit het proefboek de proefsleutel van de proefpagina en bereikte het een proefadres van
   de API. Boeken bestaan in Pleya nog niet: dit is een eis aan de bouw, geen bevinding over het
   huidige Pleya Web. Waar de lezer draait is een keuze voor Michel.
2. **App: `flutter_readium` is actief en niet meer versie 0.2, maar past niet op de gepinde
   toolchain.** Met Flutter 3.44.0 kiest pub versie 0.3.3 van augustus; alles vanaf 0.4.0 vraagt
   Flutter 3.44.8 of nieuwer. Voor Android vraagt het pakket bovendien een nieuwere bouwketen dan de
   repo nu heeft. Bouwen en draaien op een toestel is hier niet gedaan.
3. **Mac: de weblezer blijft de eerlijke weg**, in de browser of in een webvenster in de app. Dat
   erft wel het afschermingsvraagstuk van punt 1.

## Vraag 1: werkt de ts-toolkit in SvelteKit

### Wat ik deed

Alles in deze paragraaf is **[gedraaid]**.

- Een kale SvelteKit-app met de versies uit `pleya_web/package.json`: `@sveltejs/kit` 3.0.0,
  `svelte` 5.57.2, `vite` 8.2.4, `@sveltejs/adapter-static` 4.0.0, `@sveltejs/vite-plugin-svelte`
  7.3.0, `typescript` 6.0.3. Zelfde opzet als Pleya Web: SPA met `index.html` als terugval, de
  Kit-config in `vite.config.ts`, CSP in `mode: 'hash'`. `csp.ts` is letterlijk gekopieerd.
- Daarbij `@readium/navigator` 2.19.1 en `@readium/shared` 2.11.0 (npm, beide van december 2026).
- Een pagina `/lezer` van ongeveer 80 regels: het manifest ophalen, een `Publication` maken met een
  `HttpFetcher` die een bearer meestuurt, een `EpubNavigator` in een `div`, en de plek via
  `positionChanged` en `currentLocator`.
- Een eigen proefboek, gemaakt met een Python-script: twee hoofdstukken van veertig alinea's eigen
  tekst, een stijlblad, een plaatje, en acht pogingen om een script te laten lopen (zie
  [Afscherming](#afscherming-eis-64)). 6504 bytes.
- Een proefserver in Node op `127.0.0.1` die de vorm van pakket E nabootst
  (`/pleya/v1/ebooks/files/f1/publication/manifest.json` en `.../publication/{pad in de zip}`), de
  bundel op dezelfde oorsprong serveert, en elke aanvraag vastlegt met kopregels.
- Dertien scenario's in de voorgeïnstalleerde Chromium (158.0.8127.88) via Playwright 1.63.0,
  `chromium.launch()` zonder opties. Per scenario: laden, vooruit bladeren tot in hoofdstuk twee,
  terug naar een eerdere plek, de pagina herladen met alleen `href`, `type`, `progression` en
  `totalProgression`, en de plek vergelijken.
- `svelte-check` 4.7.6 op de proefpagina: 0 fouten onder `strict` en `noUncheckedIndexedAccess`.

Opdrachten, in de proefmap: `python3 maak_epub.py boek`, `./bouw-alles.sh` (roept per bundel
`vite build` aan onder Node 24.22.3), `node proef.cjs <naam> '<opties>'`, en `./alles.sh` voor alle
scenario's achter elkaar. De proef is na de review opnieuw gebouwd en gedraaid; de uitkomsten waren
gelijk en de bewaarde uitvoer is van die tweede keer.

### Wat ik mat

| Scenario | Uitkomst |
| --- | --- |
| CSP van Pleya Web letterlijk | **Werkt niet.** De lezer blijft op laden staan. Chromium weigert het kader (`frame-src` valt terug op `default-src 'self'`, het kader is een `blob:`) en weigert de `<base>` (`base-uri 'none'`) |
| CSP met vijf toevoegingen (zie hieronder) | **Werkt.** Tekst, stijlblad en plaatje zichtbaar; in 12 stappen in hoofdstuk twee; terugzetten in de sessie en na herladen geeft exact dezelfde `href`, `progression` en `totalProgression` |
| Zonder positielijst (geen link in het manifest, dus een lege lijst) | **Werkt niet.** `load()` faalt met `TypeError: Cannot read properties of undefined (reading 'href')` |
| Elke boekroute van de proefserver eist een bearer | De tekst komt, **stijlblad en plaatje krijgen `401`**. De hoofdstukken haalt de toolkit met onze `fetch` op; de rest haalt het kader zelf op, zonder `Authorization` |
| Boek op een andere poort, met CORS | Werkt. Een `OPTIONS` vooraf per aanvraag met bearer (manifest, positielijst, elk hoofdstuk) |
| Boek op een andere poort, zonder CORS | Werkt niet: `Failed to fetch` op het manifest |
| Kopregels van eis 6.4 punt 7 op elk onderdeel aan of uit | Geen verschil voor de lezer |
| Bereikverzoeken | In geen enkel scenario stuurde de lezer een `Range` |

**Bundel.** De route `/lezer` laadt 491.051 bytes JavaScript en CSS (137.602 gzip). Daarvan is
411.543 bytes (106.861 gzip) niet nodig op de startpagina van de proefapp; dat is de lezer.
Telwijze: elk bestand onder `/_app` dat de browser bij het openen van `/lezer` ophaalde, uit het
logboek van de proefserver, ongecomprimeerd en met gzip op stand 9. Kit
splitst het af, dus andere routes betalen het niet. Niet geoptimaliseerd.

**De vijf toevoegingen aan de CSP**, en wat er zonder elk gebeurde:

| Toevoeging | Zonder |
| --- | --- |
| `frame-src blob:` | Geen lezer |
| `base-uri 'self'` in plaats van `'none'` | Tekst zonder stijlblad en zonder plaatjes |
| `script-src` erbij `blob:` | Bladeren en plek werkten; drie hulpscripts van de toolkit geblokkeerd, waaronder de maker van CSS-selectors. Gevolg voor markeringen niet gemeten |
| `style-src-elem 'self' blob: 'unsafe-inline'` | Bladeren en plek werkten; twee `<style>`-blokken van de toolkit geblokkeerd. Zichtbaar gevolg niet gemeten |
| `style-src-attr 'unsafe-inline'` | Bladeren en plek werkten; een stijlattribuut geblokkeerd |

Als invoer voor `bouw.sh` (een sleutel met `!` vervangt de directive, de rest komt erbij):

```json
{"frame-src": ["blob:"], "base-uri!": ["self"], "script-src": ["blob:"], "style-src": ["blob:"],
 "style-src-attr": ["unsafe-inline"], "style-src-elem": ["self", "blob:", "unsafe-inline"]}
```

De vier bundels van de tweede tabel laten elk een regel weg; de bundel voor de andere poort voegt
die oorsprong toe aan `base-uri`, `connect-src`, `img-src`, `font-src` en `style-src-elem`. Per
bundel staat de invoer bewaard in `uit/csp-extra-<bundel>.json`.

De CSP van Kit is een meta-tag in de ene `index.html` van de SPA. Een verruiming geldt dus voor heel
Pleya Web, niet alleen voor de leespagina. De gastpagina moet de kaders ook zelf een maat geven
(klasse `readium-navigator-iframe`); zonder dat zijn ze 300 bij 150 pixels.

### Wat het van de server vraagt

- **Manifest.** Een Readium Web Publication Manifest met `metadata` (met `conformsTo` voor EPUB),
  een `self`-link, `readingOrder` met `href`, `type` en `title`, `resources` en `toc`. Verwijzingen
  relatief aan de map van het manifest. Dat past op E1. **[gedraaid]**
- **Een positielijst. Bevinding, geen besluit.** De navigator start niet met een lege
  positielijst: `load()` faalt dan. **[gedraaid]** Hij krijgt de lijst als parameter; is die leeg,
  dan zoekt hij zelf in het manifest een link van het type
  `application/vnd.readium.position-list+json`, en zonder link blijft de lijst leeg. **[gelezen]**
  in `EpubNavigator.ts` en `Publication.ts`. De eis is dus een niet-lege lijst, niet een link. In
  de proef kwam de lijst uit zo'n link: de proefserver leverde `positions.json` naast het manifest,
  een positie per 1024 bytes van elk hoofdstuk, en de proefpagina haalde hem met
  `positionsFromManifest()`. **[gedraaid]** De andere weg is dat de client de lijst zelf rekent en
  aan de navigator geeft; dat vraagt de grootte van elk hoofdstuk en is niet geprobeerd. Het
  venstervoorstel noemt geen positielijst; of er een aanvulling komt is een voorstel voor later.
  Een bestand met die naam in de wortel van een boek botst op dezelfde manier als het manifest
  (4.4, tweede punt).
- **`totalProgression` en `position` hangen aan die lijst.** Rekenen web en app de lijst anders,
  dan verschilt het totaal tussen toestellen. `href` en `progression` hangen er niet aan.
  **[gedraaid]** voor web; niet vergeleken met een andere leesmotor.
- **Inloggen (V10).** De bearer bereikt manifest, positielijst en hoofdstukken, maar niet de
  stijlbladen, plaatjes en lettertypen: die haalt de browser zelf op vanuit het kader.
  **[gedraaid]** De proefcookie op dezelfde oorsprong ging wel mee. Vier wegen, geen ervan
  gebouwd: de inhoudsroute aanvaardt een cookie (die is er nu niet: de server kent alleen cookies
  voor verversen en voor een stream, elk aan een eigen pad gebonden, **[gelezen]** in
  `pleya_server/internal/auth/`); een kort levende sleutel in het pad voor de
  map `publication` (eis 6.4 punt 6 laat dat toe, de `href` blijft zonder voorvoegsel); de service
  worker zet de kopregel; of de lezer haalt alles zelf op en geeft het door. Voor het laatste biedt
  de toolkit geen haak. **[gelezen]** in `FrameBlobBuilder.ts` van 2.19.1.
- **CORS.** Op dezelfde oorsprong, zoals Pleya Web nu draait: geen. **[gedraaid]**, nul
  `OPTIONS`. Op een andere oorsprong: `Access-Control-Allow-Origin`, en `authorization` in
  `Access-Control-Allow-Headers`, plus die oorsprong in `connect-src`, `img-src`, `style-src-elem`,
  `font-src` en `base-uri`.
- **Bereikverzoeken.** Voor EPUB via het manifest niet nodig. **[gedraaid]** Voor PDF en CBZ niet
  onderzocht.
- **Kopregels.** `nosniff`, `Cache-Control: private, no-store`, een `sandbox`-beleid en
  `Cross-Origin-Resource-Policy: same-origin` op elk onderdeel hinderen de lezer niet.
  **[gedraaid]**

### De Locator

**[gedraaid]** De navigator gaf:

```json
{"href": "OEBPS/tekst/h2.xhtml", "type": "application/xhtml+xml", "title": "Hoofdstuk twee",
 "locations": {"fragments": [], "progression": 0.3333, "totalProgression": 0.6471, "position": 23}}
```

- `href` is letterlijk de `href` uit het manifest, dus het pad in de zip, zonder voorvoegsel en
  zonder schuine streep vooraan. Dat is de regel uit 4.4.
- `href`, `type`, `locations.progression` en `locations.totalProgression` zijn er altijd. `text`
  zat er niet in. `fragments` en `position` zijn extra velden in `locations`, het enige open object.
- Terugzetten met alleen de vier verplichte velden uit 4.5 kwam op exact dezelfde plek uit.

Dit past op het model van 4.5 voor EPUB.

### Afscherming (eis 6.4)

De toolkit zet elk hoofdstuk als `blob:` in een kader met `sandbox="allow-same-origin
allow-scripts"`. Het kader heeft dus de oorsprong van Pleya Web. De eigen CSP van de toolkit in dat
kader staat scripts toe (`script-src ... blob: 'unsafe-inline'`), en hij levert hulpscripts mee om
scripts uit een boek gecontroleerd te starten. Een schakelaar om scripts uit te zetten vond ik niet.
**[gelezen]** in `FrameManager.ts`, `FrameBlobBuilder.ts` en `epubInjectables.ts` van 2.19.1.
Chromium meldt zelf dat zo'n kader uit zijn zandbak kan.

Wat scripts in de proef tegenhield was niet de toolkit maar de CSP van de pagina, die het kader
erft, plus de server. **[gedraaid]**:

| Poging in het proefboek | Onder de werkende CSP, server levert geen script |
| --- | --- |
| `<script>` in het hoofdstuk | Geblokkeerd (`script-src` zonder `'unsafe-inline'`) |
| `onclick` en `onerror` | Geblokkeerd, zelfde reden |
| `<script>` in een SVG in de tekst | Geblokkeerd, zelfde reden |
| `<script src>` naar een bestand in het boek | Niet geladen: de server gaf `404` |
| Kader met `srcdoc` en een script | Liep niet |
| Kader naar een ander hoofdstuk | Geblokkeerd (`frame-src blob:`) |
| SVG met script als `<img>` en als `<object>` | Als beeld geladen, het script liep niet; `<object>` geblokkeerd (`object-src 'none'`) |
| Plaatje van een externe host | Geblokkeerd (`img-src`) |
| Plaatje dat een API-adres van de eigen server opvraagt | Geblokkeerd door de CSP van de toolkit, die beelden tot de boekmap beperkt |

**De tegenproef.** Leverde de server het scriptbestand uit het boek als `text/javascript`, dan
liep het (`script-src 'self'` laat de eigen oorsprong toe). Het schreef in de proefpagina, las
de proefsleutel uit `localStorage` van de proefpagina, en haalde via `window.parent.fetch` een
proefadres op dat met de proefcookie `200` gaf. **[gedraaid]** Sleutel, adres en cookie zijn van de
proefopstelling; dit zegt niets over hoe Pleya Web nu inlogt of iets bewaart.

**Als eis voor de bouw:** boekinhoud mag nooit in een kader met de oorsprong van de web-app
draaien op een manier waarop een script uit het boek kan lopen. Wie de lezer bouwt, bewijst dat
met een test die een script uit een boek probeert te laten lopen, zoals deze tegenproef.

Wat dat betekent voor de eisen:

- **Eis 1** (scripts lopen niet) hield in de proef, onder twee voorwaarden: `script-src` van Pleya
  Web krijgt nooit `'unsafe-inline'`, en de inhoudsroute levert nooit iets met een scripttype. Het
  tweede is de vaste lijst van mediatypen uit 6.4 punt 4.
- **Eis 2** (boekinhoud kan de sessie niet gebruiken) hangt geheel aan eis 1. Er is geen tweede
  laag: het kader deelt de oorsprong met de web-app.
- **Eis 3 en 8** hielden voor wat getest is, en dat zijn alleen plaatjes en kaders. Niet getest:
  `url()` en `@import` in een stijlblad, lettertypen, tekenen over de bediening van de lezer, en
  navigeren buiten het kader.
- **Eis 7** kan zonder de lezer te hinderen.

Het venstervoorstel zegt: werkt de leesmotor alleen als eis 1 of 2 wijkt, dan gaat de keuze naar
Michel. Ze wijken niet, maar eis 2 staat op een enkele laag en de CSP van heel Pleya Web moet
ruimer. Dat hoort bij hem, en het is security-gevoelig: een eigen aanvalsgerichte review voor B8.

### Niet vastgesteld

- Safari en Firefox. Alleen Chromium is gedraaid. Safari op iPhone en iPad telt voor Pleya Web.
- Of de lezer in een eigen document met een eigen CSP kan draaien (een tweede HTML-ingang of een
  aparte oorsprong), zodat de CSP van de rest van Pleya Web dicht blijft. Niet gebouwd.
- Navigatie vanuit het boek (`javascript:`-links, een link naar buiten, `meta refresh`), en
  lettertypen uit een boek.
- Het echte inlogpad. De proef gebruikte een vaste bearer en een eigen proefcookie op `/`. Pleya
  Web heeft zo'n cookie niet; of en hoe een inhoudsroute een cookie zou aanvaarden is niet
  ontworpen.
- Een andere oorsprong die ook een andere site is. De tweede poort was dezelfde site, dus de
  proefcookie ging mee.
- PDF en CBZ op het web (V12). De ts-toolkit toont geen PDF; dat blijft pdf.js uit het onderzoek.
- Een echt, groot boek: duur van de positielijst, geheugen, vaste opmaak, rechts-naar-links.
- De standaard `upgradeInsecureRequests: 'always'`; de proef draaide op http met `'never'`.
- Installeren met bun. De proef gebruikte npm. De Readium-pakketten vragen Node 24 of nieuwer in
  `engines`; onder Node 22 gaf npm een waarschuwing en installeerde wel.
- Hoe vaak een kleine versie iets breekt. Tussen 11 en 18 december verschenen 2.19.1 en zes
  betaversies van 2.20.0. **[gelezen]** op de registry.

### Advies

De ts-toolkit kan de weblezer voor EPUB zijn. Zet de versie exact vast. Leg voor B8 drie dingen aan
Michel voor, in deze volgorde:

1. Waar de lezer draait: in de bestaande SPA met een ruimere CSP voor alles, of in een eigen
   document met een eigen CSP. Het tweede is eerst een korte vervolgproef waard.
2. Hoe onderdelen inloggen (de vier wegen hierboven). Dit bepaalt de vorm van E2.
3. De positielijst: een latere aanvulling op pakket E, of rekenen in de client. Niet besloten, en
   de tweede weg is niet gemeten.

De twee voorwaarden onder eis 1 horen als test in B7 en B8: een onderdeel krijgt nooit een
scripttype, en `script-src` krijgt nooit `'unsafe-inline'`.

## Vraag 2: hoe volwassen is `flutter_readium`

### Wat ik deed

- **[gedraaid]** Flutter 3.44.0 met Dart 3.12.0, gelijk aan `.fvmrc`. Een lege app
  (`flutter create --platforms=ios,android,macos`), dan `flutter pub add flutter_readium`, daarna
  `flutter pub add flutter_readium:0.11.0`, daarna `flutter pub add flureadium pdfrx`.
- **[gelezen]** De pakketpagina's en de API van pub.dev, de documentatie via Context7, het
  wijzigingslog, de repo-pagina en de lijst open problemen op GitHub, `Package.swift` van het
  pakket, en de Android- en iOS-instellingen van deze repo.

### Wat ik vond

| | `flutter_readium` | `flureadium` | `pdfrx` |
| --- | --- | --- | --- |
| Laatste versie | 0.11.0, 24 december 2026 | 0.19.7, 25 december 2026 | 3.9.1, 26 december 2026 |
| Eerste versie | 0.0.1, 1 juni 2026; 26 versies | 0.1.0, 9 februari 2026; 54 versies | 2024; 310 versies |
| Licentie volgens pub.dev | BSD-3-Clause | LGPL-3.0 | MIT |
| Uitgever | kb.dk | mulev.dev | espresso3389.jp |
| Platforms volgens pub.dev | iOS, Android, web | iOS, Android, web, macOS | iOS, Android, web, macOS, Windows, Linux |
| Eist | Dart 3.8, Flutter 3.44.8 | Dart 3.8, Flutter 3.3 | Dart 3.14, Flutter 3.50 |
| Met Flutter 3.44.0 kiest pub | **0.3.3** (4 augustus 2026) | 0.19.7 | 2.4.8 |
| pub-punten, downloads per 30 dagen | 160 van 160; 1.845 | 140 van 160; 967 | 160 van 160; 896.288 |

De rij "kiest pub" is **[gedraaid]**, de rest **[gelezen]**.

- **De pin.** `flutter pub add flutter_readium:0.11.0` faalt onder de pin, met exit 65: "Because
  b2pflapp depends on flutter_readium >=0.4.0 which requires Flutter SDK version >=3.44.8, version
  solving failed." **[gedraaid]**, twee keer; de uitvoer van de tweede keer staat in
  `flutter-uit/pub-add.txt` op de proefbranch. Zonder versie kiest pub stil 0.3.3,
  zeventien versies achter. De Dart-grens uit `pubspec.yaml` (3.12 of nieuwer) is geen bezwaar.
- **Onderhoud.** Ongeveer een versie per week sinds juni. 40 sterren, 21 forks, 2.119 commits, 14
  open problemen en 12 open PR's op 28 december. **[gelezen]** Het aantal gesloten problemen en het
  aantal bijdragers kon ik niet lezen.
- **Open problemen die ons raken**, van de 14: locators valideren volgens de regels van Readium
  (#114, open sinds mei); echte uitkomsten van `goToLocator` op Android en web (#370); een
  controle van netwerkverkeer bij gestreamde boeken (#395); een crash bij een app-bundel uit de
  Play Store sinds 0.6.0, niet gereproduceerd door de beheerder (#254). **[gelezen]**
- **Brekende wijzigingen.** Het wijzigingslog markeert ze in 0.7.0, 0.8.0 en 0.11.0, drie van de
  elf versies sinds 0.6.0, vooral op Android en web (daarvoor in 0.1.1 en 0.3.0). **[gelezen]** in
  het log in het pakketarchief van 0.11.0.
- **Wat het inpakt.** Readium Swift 3.11.1 en Readium Kotlin 3.4.0. iOS vanaf 15.0; deze repo
  staat op 15.5. **[gelezen]**
- **Android.** Sinds 0.7.0 vraagt het pakket `compileSdk` 37, Android Gradle Plugin 9.1.1, Gradle
  9.3.1 en Kotlin-plugin 2.3; sinds 0.11.0 `minSdk` 25. **[gelezen]** Deze repo heeft Android
  Gradle Plugin 8.12.1, Gradle 8.13, Kotlin-plugin 2.2.0 en `minSdk` 25. **[gelezen]** in
  `android/`. Dat is een upgrade van de bouwketen voor de hele Android-app, en valt onder de regels
  voor afhankelijkheden.
- **De plek.** De documentatie toont `onTextLocatorChanged`, `locator.toJson()` en een
  `initialLocator`, en `setCustomHeaders` voor een bearer op alle aanvragen. **[gelezen]** Voor
  gestreamde boeken is `position` per hoofdstuk, en `totalProgression` per hoofdstuk op Android en
  doorlopend op iOS (0.8.0). **[gelezen]** Dat raakt de opmerking over de positielijst bij vraag 1.
- **`flureadium`** is een fork van `flutter_readium` en noemt macOS, met Readium Swift 3.5.0.
  **[gelezen]** Dat staat haaks op de beheerder van Readium Swift, die macOS niet ondersteunt en
  dat niet plant (probleem 783, gesloten als "not planned"). **[gelezen]** Niet gedraaid.
- **Een eigen koppeling** op Readium Swift en Kotlin, het alternatief uit het onderzoek: niet verder
  onderzocht. Het lost de Flutter-pin op en niet de Android-bouwketen, als Readium Kotlin 3.4.0
  die zelf vraagt. Dat laatste is niet nagegaan.

Licenties zijn hier als feit genoemd. Of BSD-3-Clause, LGPL-3.0 of MIT in een GPL-3.0-app in de
App Store past, is een vraag voor de jurist: zie het [juristdossier](JURIST-DOSSIER.md), vraag 1.
Die vraag gaat over GPL in de winkels; LGPL-3.0 staat er niet in. Komt `flureadium` in beeld, dan
is dat een nieuwe vraag aan de jurist, via de regie.

### Niet vastgesteld

- **Bouwen voor iOS kan hier niet** (geen Mac, geen Xcode). Bouwen voor Android is niet geprobeerd.
  Er is dus niets op een toestel of simulator gezien.
- Of de koppeling scripts uit een boek kan blokkeren (V11, eis 6.3 punt 4). De documentatie zegt er
  niets over; sinds 0.5.0 kan de app zelf scripts in elk hoofdstuk zetten, wat erop wijst dat
  scripts in de weergave aan staan. Dat is een afleiding, geen meting.
- De vorm van de `href` op iOS en Android, bij het bestand zelf openen en bij lezen via het
  manifest. Dit is de kern van "de plek reist" en moet op een toestel.
- De Locator voor PDF en CBZ (V12).
- Wat een plugin zonder tvOS doet met de tvOS-build van deze repo, en met de macOS-build.
- Of 0.3.3 bruikbaar is. Het wijzigingslog noemt een kapotte iOS-build met Flutter 3.44, hersteld
  in 0.3.1; verder niet bekeken.
- De groei van de app in megabytes.

### Advies

Volwassen genoeg om serieus te proberen, niet om blind op te bouwen: een half jaar oud, wekelijks
een versie, en in drie van de laatste elf een brekende wijziging.
Kies het niet voordat het toesteldeel is gedaan. De volgorde die het minste kost:

1. Eerst het besluit of de pin naar Flutter 3.44.8 of nieuwer gaat. Eigenaar: de regie bereidt
   het voor, Michel beslist (het staat op de lijst Voor Michel). Zonder dat is alleen 0.3.3 te
   krijgen, en dat is geen basis.
2. Doe het toesteldeel in een Mac-sessie op een losse proefapp met het proefboek uit deze proef
   (`boek/proefboek.epub` op de proefbranch):
   de `href` naast die van de weblezer leggen, en de scriptpogingen uit het proefboek herhalen.
   Blokkeert de koppeling scripts niet, dan valt ze af volgens 6.3 punt 4.
3. Android (B12) pas na een besluit over de bouwketen. Eigenaar: de regie; of het een eigen
   werkpakket wordt is een roadmapvraag.

## Vraag 3: de Mac

**[gelezen]** Readium Swift is alleen voor iOS; de beheerder plant geen macOS. `flutter_readium`
registreert zich niet voor macOS: de app bouwt, maar een aanroep van de lezer geeft
`MissingPluginException`. `pubspec.yaml` van deze repo heeft `url_launcher` en geen webview-pakket.
**[gedraaid]** is alleen de weblezer zelf, in Chromium (vraag 1).

| Optie | Voor | Tegen |
| --- | --- | --- |
| A. Geen lezer in de Mac-app; "Lezen" opent Pleya Web in de browser | Geen nieuwe afhankelijkheid. De plek reist via de server. Een lezer om te onderhouden. De browser draagt de afscherming | De lezer verlaat de app. Opnieuw inloggen in de browser. Werkt alleen als de server Pleya Web serveert en bereikbaar is |
| B. De weblezer in een webvenster in de Mac-app | Blijft in de app. Dezelfde lezer als het web | Een nieuw pakket met eigen code voor macOS. De sessie moet het webvenster in zonder dat boekinhoud erbij kan; dat is het vraagstuk van vraag 1 opnieuw, met minder hulp van de browser. Safari-techniek, en die is in de proef niet gedraaid |
| C. De iPad-app op de Mac ("Designed for iPad") | De echte lezer, zonder extra werk aan de lezer | Alleen Apple Silicon. Pleya heeft al een eigen Mac-app; twee apps op een Mac. Raakt uitbrengen en de Mac-build buiten de App Store |
| D. `flureadium` voor macOS | Een lezer in de app, als het klopt | LGPL-3.0, dus een vraag voor de jurist. Een fork met een enkele beheerder, op een oudere Readium Swift, tegen de lijn van Readium in. Niets gedraaid |
| E. Een eigen lezer voor macOS | Volledige controle | Groot. Geen ondersteuning van Readium. Een tweede lezer om te onderhouden |

**Advies, geen keuze.** Begin met A. Het is de enige optie die niets toevoegt dat we niet al
moeten bouwen, en het volgt wat het plan al zegt: op de Mac via de weblezer. B is de logische
tweede stap als lezen buiten de app te veel stoort, maar pas nadat de afscherming van de weblezer
is besloten en op Safari is gezien. C en D zijn geen technische keuzes maar keuzes over uitbrengen
en licentie, en horen bij Michel en de jurist. A vraagt wel een besluit over wat de Mac-app toont:
een boek zonder leesknop, of een knop die naar buiten gaat.

Niet vastgesteld: of de weblezer in Safari en in een webvenster op macOS werkt; hoe de sessie van
de app naar de browser kan zonder een sleutel in een adres (eis 6.4 punt 6); wat de Mac-app toont
als de server geen Pleya Web serveert.

## Wat dit raakt in andere documenten

Dit verslag wijzigt ze niet. Voorstellen voor wie ze bijhoudt:

- **Venstervoorstel, V9:** beantwoord voor Chromium: ja, met een ruimere CSP, en met een
  positielijst waarvan de herkomst nog open is.
- **V10:** half beantwoord. De feiten staan hierboven; de keuze van de vorm is aan Michel.
- **V11:** niet beantwoord voor scripts; het toesteldeel moet dat doen. De Mac: zie vraag 3.
- **V12:** niet beantwoord.
- **Venstervoorstel 4.4:** open: de navigator vraagt een niet-lege positielijst; of die in pakket E
  komt of in de client wordt gerekend is niet besloten (advies bij vraag 1, punt 3).
- **Onderzoek, tabel Lezers:** `flutter_readium` staat er als versie 0.2; het is 0.11.0.
  `flureadium` noemt nu macOS.

### Open punten, met eigenaar en vervolgstap

| Open punt | Eigenaar | Vervolgstap |
| --- | --- | --- |
| **De Flutter-pin.** De lezer in de app via `flutter_readium` vraagt Flutter 3.44.8 of nieuwer (vanaf 0.4.0); de pin staat op 3.44.0. Dit raakt B10 en B12. De catalogus (B9) gebruikt het pakket niet en hangt er alleen aan als catalogus en lezer samen uitkomen | Michel beslist; de regie bereidt voor | Staat op [Voor Michel, punt 13](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md#boeken-in-de-app). Een hogere pin valt onder de regels voor afhankelijkheden en raakt elke build, niet alleen boeken |
| **De Android-bouwketen.** Vanaf 0.7.0 vraagt het pakket Android Gradle Plugin 9.1.1, Gradle 9.3.1, Kotlin-plugin 2.3 en `compileSdk` 37; de repo heeft 8.12.1, 8.13 en 2.2.0. Dit raakt B12 | De regie | Roadmapvraag: een eigen werkpakket voor B12 begint, of een andere koppeling. Niet besloten |
| **Waar de weblezer draait.** In de bestaande SPA met een ruimere CSP voor heel Pleya Web, of in een eigen document met een eigen CSP. Dit is niet alleen toevoegen en gaat volgens rij B2p naar Michel. Dit raakt B8 en de Mac | Michel beslist; de regie zet het op zijn lijst | Eerst een korte vervolgproef met een eigen document, dan de keuze. Komt die proef niet, dan gaat de keuze nu naar hem. Security-gevoelig: eigen aanvalsgerichte review |
| **De Mac.** Lezen in de browser, of in een webvenster in de app (vraag 3) | Michel | Staat op Voor Michel, punt 13 |
| **Venstervoorstel 4.4 en 6.4.** Een aanvulling (positielijst, de vorm van E2, hoe onderdelen inloggen) | De regie | Een wijziging daar vraagt opnieuw een aanvalsgerichte review; het akkoord gold voor `d70512841` |

## Herhalen

De proef staat op de branch `claude/b2p-lezerproef-code-2812`, commit
`25f5d74ca6ea33fd5673691a2f5c9d70c80ddf04`, in de map `spikes/b2p-lezer/`. **Die branch wordt niet
gemerged** en heeft geen PR; zo vraagt rij B2p van het plan het. Er staat: `maak_epub.py` (het
proefboek, het manifest en de positielijst), het proefboek zelf (`boek/proefboek.epub`, 6504 bytes,
sha256 `43682a100b87ca00...`), `proefserver.mjs` (de routes van pakket E, met schakelaars voor
inloggen, scripttype, CORS, kopregels en positielijst), de SvelteKit-app met de pagina `/lezer`,
`bouw.sh`, `bouw-alles.sh`, `proef.cjs` en `alles.sh`, en de bewaarde uitvoer: per scenario een
JSON met de plek, de consolemeldingen en elke aanvraag, per bundel het bouwlog en de CSP, vier
schermbeelden, en de uitvoer van `flutter pub add`. Het toesteldeel gebruikt dat proefboek, zodat
de `href` en de scriptpogingen vergelijkbaar blijven met de weblezer.

## Bronnen

Geraadpleegd op 28 december 2026.

1. Readium ts-toolkit, documentatie van de navigator (via Context7) en de broncode in het
   npm-pakket `@readium/navigator` 2.19.1: https://github.com/readium/ts-toolkit
2. npm: https://www.npmjs.com/package/@readium/navigator en
   https://www.npmjs.com/package/@readium/shared
3. `flutter_readium`: https://pub.dev/packages/flutter_readium, het wijzigingslog aldaar, en
   https://github.com/notalib/flutter_readium (documentatie ook via Context7)
4. `flureadium`: https://pub.dev/packages/flureadium en https://github.com/mulev/flureadium
5. `pdfrx`: https://pub.dev/packages/pdfrx
6. Readium Swift, probleem 783: https://github.com/readium/swift-toolkit/issues/783
