# UI-herziening iOS en tvOS, december 2026

**Status van elk beeld: proposed.** Geen enkel beeld is een goedgekeurde northstar. Gebouwd wordt
alleen wat een besloten keuze hieronder vrijgeeft, binnen het roadmappakket uit de tabel. De onderbouwing per
scherm, met Plex ernaast, staat in
[docs/plans/2026-12-19-ui-herziening-plex.md](../../plans/2026-12-19-ui-herziening-plex.md).

De Plex-beelden waar dit tegen is gelegd staan niet in de repo.

De veertien keuzes uit het plan zijn op 21 december 2026 besloten; zie
[Keuzes en uitkomst](#keuzes-en-uitkomst). De beelden houden hun status proposed: een besloten
keuze maakt een beeld het startpunt voor de UI-ontwerpronde, geen goedgekeurde northstar.

## Keuzes en uitkomst

Michel delegeerde deze keuzes op 21 december 2026 met "Mijn aanbeveling geldt"
([mandaatbesluit](../../DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden),
[BESLUITEN.md punt 4](../../plans/2026-12-21-pleya-afmaken/BESLUITEN.md#4-720-veertien-ontwerpkeuzes-voor-ios-en-tvos)).
Per keuze geldt de aanbeveling uit het plan: het voorstel van het scherm, en bij de twee
navigatiekeuzes het advies "A houden". Wat een keuze bouwt staat per scherm in het
[plan](../../plans/2026-12-19-ui-herziening-plex.md). Fase 2 alleen als de keuze een bestaand
register-item oplost of bijdraagt aan een open register-item dat fase 2 al bouwt (alleen keuze 5);
de rest na de release. Geen nieuwe navigatie vóór de acceptatieronde. Bouwen
gaat per scherm via de UI-ontwerpronde, met Pleya Verify en visueel bewijs, binnen het pakket uit
de tabellen hieronder. "Fase 2" is fase 2 van het [afmaakplan](../../plans/2026-12-21-pleya-afmaken/PLAN.md#fase-2-het-resterende-bouwwerk), niet een fase uit de tvOS-roadmap.

| # | Keuze | Uitkomst | Wanneer |
|---|---|---|---|
| 1 | iPhone-Home zonder chipbalk, kop van drie elementen (I1) | Besloten (21 december 2026, gedelegeerd door Michel): ja, volgens het voorstel van I1. | Na de release. Lost geen open register-item op; de kop is een goedgekeurde afwijking en de chipbalk is net naar de scope-chip omgezet (home-comp). |
| 2 | Lagere hero op iPhone-Home (I1) | Besloten (21 december 2026, gedelegeerd door Michel): ja, hero op 226 punten. | Na de release. IOS-HOME-AB gaat over de indicator, niet over de hoogte; IOS-HOME-FOLD-GEOMETRY is gesloten. |
| 3 | Vijf acties met korte labels, Beoordeel onder Meer, resttijd op de knop (I2) | Besloten (21 december 2026, gedelegeerd door Michel): ja, volgens het voorstel van I2. | Fase 2. Lost de leesbaarheidsbevinding over afgekapte actielabels op filmdetail op ([viewport-audit](../../ui-viewport-density-audit.md), iOS-register rij 06 "met bevindingen"). |
| 4 | Afleveringen terug op de seriepagina (I3) | Besloten (21 december 2026, gedelegeerd door Michel): ja, volgens het voorstel van I3. | Na de release. Draait een expliciete keuze uit DEC-140 terug en lost geen open register-item op. |
| 5 | Eén sheet voor sporen en kwaliteit in de speler (I8) | Besloten (21 december 2026, gedelegeerd door Michel): ja, één sheet met de tabs Ondertitels, Audio en Kwaliteit; mockup A blijft. | Fase 2. Hoort bij iOS-register rij 20 (Speler, OPEN, northstar 20), een van de open schermen die het afmaakplan in fase 2 zet; de sheet lost die rij niet op zichzelf op. |
| 6 | Mijn Pleya herschikt of als zijmenu (I6a tegen I6b) | Besloten (21 december 2026, gedelegeerd door Michel): I6a, de tab blijft en wordt herschikt. I6b hoort bij navigatievariant B en valt af met keuze 7. Het plan geeft bij I6 zelf geen advies; de uitkomst volgt uit het advies bij IN, dat de winst van B binnen A haalt door Mijn Pleya te herschikken (I6a). | Na de release. Lost geen open register-item op. |
| 7 | Navigatie iPhone: A of B (IN) | Besloten (21 december 2026, gedelegeerd door Michel): A houden, zoals het plan adviseert. | Niets te bouwen; B komt niet vóór de acceptatieronde. |
| 8 | iPad met zijbalk (I11) | Besloten (21 december 2026, gedelegeerd door Michel): ja als startpunt voor het iPad-ontwerp, zoals het plan het voorstelt; geen volledige set. | Na de release. Een nieuwe shell is nieuwe navigatie en komt niet vóór de acceptatieronde. |
| 9 | Bron en aantal in de rijkop en een startpil op tvOS-Home (T1) | Besloten (21 december 2026, gedelegeerd door Michel): ja, volgens het voorstel van T1. | Na de release. De rijkop lost geen eigen open register-item op. De startpil is een ontwerpuitbreiding bovenop TVUX-10/21, die al gebouwd zijn (code en simulator klaar, hardware open, `docs/tvos-fysieke-correctieronde.md`); niet opnieuw bouwen. |
| 10 | Vier knoppen op tvOS-detail, rest in Meer (T2) | Besloten (21 december 2026, gedelegeerd door Michel): ja, volgens het voorstel van T2. | Fase 2 voor de knoppen en de sporenregel. Lost TVUX-22 op ([klantbeleving-audit](../../qa/2026-10-08-tvos-klantbeleving-audit.md)); de roadmap vraagt daarvoor eerst actuele screenshots. De startmelding van TVUX-21 is al gebouwd; een bezig-staat op de knop zelf is uitbreiding en komt na de release. |
| 11 | Mijn Pleya op tvOS: eigen paneel verder kijken, Big P smal (T4) | Besloten (21 december 2026, gedelegeerd door Michel): ja, volgens het voorstel van T4. | Na de release. TVUX-31 is al beantwoord; geen open register-item. |
| 12 | Navigatie tvOS: A of B (TN) | Besloten (21 december 2026, gedelegeerd door Michel): A houden, zoals het plan adviseert. | Niets te bouwen; B komt niet vóór de acceptatieronde. |
| 13 | Bibliothekenbeheer op tvOS als dichte tabel (T11) | Besloten (21 december 2026, gedelegeerd door Michel): ja, volgens het voorstel van T11. | Na de release. LIB-CINEMA1 is CODE/SIM CLOSED; het ontbrekende `items`-label is een niet-blokkerende kleine afwijking, geen open register-item. |
| 14 | Servers op tvOS als twee kolommen zonder statusdialoog (T6) | Besloten (21 december 2026, gedelegeerd door Michel): ja, volgens het voorstel van T6. | Na de release. TVUX-56 is gebouwd (hardware open); geen open register-item. Bouwen vraagt de eigen adversarial review uit AGENTS.md. |

Bij keuze 6 volgt de uitkomst uit het advies bij IN; bij de andere dertien gaf het plan zelf een aanbeveling. Er gaat niets naar
[VOOR-MICHEL.md](../../plans/2026-12-21-pleya-afmaken/VOOR-MICHEL.md). Michel kan elke uitkomst
terugdraaien.

## iOS (`ios/`)

iPhone op 402x874, geschoten op @2x. De iPad op 1194x834, de speler in landschap op 874x402.

| Beeld | Scherm | Formaat | Zou vervangen of wijzigen | Roadmap | Status |
|---|---|---|---|---|---|
| `I1-home.png` | Home | 402x874 | Home-comps, audit §9a | A-06 | proposed |
| `I2-filmdetail.png` | Filmdetail | 402x874 | DEC-140, D-01 tot D-03b | A-05 | proposed |
| `I3-seriedetail.png` | Serie- en afleveringdetail | 402x874 | DEC-140, serie-detail-comp | A-05 | proposed |
| `I4-persoon.png` | Persoon | 402x874 | geen northstar | A-08 | proposed |
| `I5-contextmenu.png` | Contextmenu | 402x874 | maakt northstar 09 af | A-08 | proposed |
| `I6a-mijn-pleya.png` | Mijn Pleya, tab | 402x874 | A-24b `02-Mijn-Pleya` | A-08 | proposed |
| `I6b-gebruikersmenu.png` | Mijn Pleya, als zijmenu | 402x874 | hoort bij navigatievariant B | A-08 | proposed |
| `I7a-kijklijst.png` | Kijklijst | 402x874 | northstar 11 | A-08 | proposed |
| `I7b-downloads.png` | Downloads | 402x874 | northstar 12 | A-08 | proposed |
| `I8a-speler.png` | Speler, landschap | 874x402 | northstar 20 | A-10 | proposed |
| `I8b-speler-sporen.png` | Speler, sheet voor sporen | 402x874 | northstar 20 | A-10 | proposed |
| `I9-live-tv.png` | Live TV | 402x874 | northstar 10 | A-10 | proposed |
| `I10a-profielen.png` | Profiel kiezen met PIN | 402x874 | northstar 16 | A-09 | proposed |
| `I10b-inloggen.png` | Inloggen | 402x874 | northstar 17 | A-09 | proposed |
| `I11-ipad-home.png` | iPad, shell en Home | 1194x834 | DEC-103, DEC-193 | A-17 | proposed |
| `IN-navigatie.png` | Navigatie iPhone, A tegen B | 1000x1010 | DEC-104 bij keuze B | A-06 | proposed |

## tvOS (`tvos/`)

Alles op 1920x1080, @1x. Elk beeld toont één gefocust element.

| Beeld | Scherm | Focus op | Zou vervangen of wijzigen | Roadmap | Status |
|---|---|---|---|---|---|
| `T1-home.png` | Home, rij in focus na Select | kaart Verder kijken | mockup 30 | A-06 | proposed |
| `T2-detail.png` | Seriedetail | Hervatten | detailset 37, northstars 30 okt | A-25 | proposed |
| `T3a-persoon.png` | Persoon | eerste poster | mockup 25 | A-08 | proposed |
| `T3b-collectie.png` | Collectie | Verder met deel 4 | mockup 24 | A-08 | proposed |
| `T4-mijn-pleya.png` | Mijn Pleya | eerste poster kijklijst | A-24c v4, DEC-167 punt 1 | A-08, A-24 | proposed |
| `T5-instellingen-subpagina.png` | Instellingen, diepe pagina | rij Grootte | A-24b `01-Instellingen` | A-24 | proposed |
| `T6-servers.png` | Servers | eerste server | mockup 27, DEC-167 punt 5 | A-07 | proposed |
| `T7a-speler.png` | Speler | Ondertitels | mockup 18, concept 10 nov | A-11 | proposed |
| `T7b-speler-paneel.png` | Spelerpaneel | Nederlands | mockup 33 | A-11 | proposed |
| `T8-live-tv.png` | Live TV, gids | programmablok | mockup 17 | A-10 | proposed |
| `T9a-profielen.png` | Profiel kiezen | huidig profiel | mockup 21 | A-09 | proposed |
| `T9b-offline.png` | Offline | Opnieuw verbinden | mockup 23 | A-09 | proposed |
| `T10-zoeken.png` | Zoeken | eerste resultaat | mockup 36 | A-13 | proposed |
| `T11-bibliotheken.png` | Bibliothekenbeheer | schakelaar Op Home | mockup 26, Cinema A (LIB-CINEMA1) | A-06 | proposed |
| `TN-navigatie.png` | Navigatie, A tegen B | Films | DEC-167, DEC-194 bij keuze B | A-11 | proposed |

## Bekende beperkingen van de beelden

- Posters, stills en portretten zijn getekende plaatshouders met verzonnen titels en namen.
  TMDb-beeld hoort niet in git. Beoordeel indeling, hiërarchie en tekst, niet het artwork.
- De profielfoto en het woordmerk komen uit `docs/assets/tvos-unified/src/assets/`.
- De telling in `TN-navigatie.png` is uit de code geteld en niet gemeten op een Apple TV. De varianten verschillen per taak één druk.
- `T10-zoeken.png` toont drie keer de titel Zoutwater, omdat alleen die titel op "zou" past.
- Een mock bewijst geen focusgedrag en geen gedrag op hardware.

## Bouwen

```
cd docs/assets/ui-herziening-2026-12/src
node build.mjs            # alles
node build.mjs T7         # alleen de pagina's met T7 in de naam
```

`build.mjs` zet om elk fragment in `src/tvos/` en `src/ios/` een document, schrijft dat naar
`src/out/` (niet in git) en schiet de PNG naar `tvos/` of `ios/`. Het gebruikt het `playwright`-
pakket dat op de machine staat; `PLEYA_MOCKUP_PLAYWRIGHT` wijst een ander pad aan. Tokens en
basiscomponenten voor tvOS komen uit `docs/assets/tvos-unified/src/tv.css`; `src/tv.css` en
`src/ios.css` voegen alleen toe wat deze ronde nodig heeft. De macro's (`{{icon:}}`, `{{cards:}}`,
`{{art:}}`, `{{nav:}}`, `{{tabbar:}}`) staan bovenin `build.mjs`.
