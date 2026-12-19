# UI-herziening iOS en tvOS, december 2026

**Status van elk beeld: proposed.** Geen enkel beeld is een goedgekeurde northstar. Michel kiest
per scherm; pas daarna wordt er gebouwd, binnen het roadmappakket uit de tabel. De onderbouwing per
scherm, met Plex ernaast, staat in
[docs/plans/2026-12-19-ui-herziening-plex.md](../../plans/2026-12-19-ui-herziening-plex.md).

De Plex-beelden waar dit tegen is gelegd staan niet in de repo.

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
