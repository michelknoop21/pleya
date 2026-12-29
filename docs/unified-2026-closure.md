# Unified 2026: afronding van iOS en tvOS

Vastgelegd op 11 september 2026 als UNI0, op `main` = `76492ec2` (build 269). tvOS fase 0 tot en
met 10A en iOS fase 1 tot en met 3 staan op dat moment op `main`. Wat er nog moet gebeuren voordat
de redesign naar TestFlight gaat, staat hier. De productprioriteit en keuze van samenhangende
werkpakketten volgen `docs/ROADMAP.md` (besluit Michel, 8 oktober 2026); de bewijs-,
afhankelijkheids- en releasevolgorde binnen een gekozen pakket hieronder blijft gelden.

Dit document bezit de werkvolgorde, de statusladder, de werkwijze per workitem, de releasegate,
het protocol van de hardware-eindronde en de TestFlight-regel. De registers verwijzen hierheen en
kopiëren die onderdelen niet. Staat er in een register iets anders over bewijs-/afhankelijkheidsvolgorde of gate, dan
wint dit document; productprioriteit blijft bij de roadmap.

**Uitgangspunt.** De fysieke hardwareronde is de allerlaatste testfase. Hij draait op één vaste
SHA en één binary, en precies die goedgekeurde build gaat naar TestFlight. Er komt geen eerdere
hardware- of RC-ronde.

## 1. Welk document wat bezit

| Document | Bezit |
|---|---|
| dit document | werkvolgorde, statusladder, werkwijze per workitem, releasegate, hardware-eindronde, TestFlight-regel |
| [DESIGN-INDEX.md](DESIGN-INDEX.md) | welke beeldenset bindt, waar hij staat, en de verwijzing naar de registers |
| [ios-unified-implementation-register.md](ios-unified-implementation-register.md) | de iOS-workitems met hun status |
| [tvos-redesign-register.md](tvos-redesign-register.md) | de tvOS-workitems met hun status |
| [tvos-fysieke-correctieronde.md](tvos-fysieke-correctieronde.md) | de masterlijst van hardwarebevindingen, met haar eigen statussen |
| [DECISIONS.md](DECISIONS.md) | besluiten, append-only |
| [ios-unified-2026-audit.md](ios-unified-2026-audit.md) | bevroren; paragraaf 10 wordt niet meer aangeraakt, DEC-110 sluit hem |

## 2. Statusladder

Beide registers gebruiken dezelfde ladder:

```
OPEN → IN PROGRESS → CODE CLOSED · VERIFY/SIM OPEN → CODE/SIM CLOSED · HARDWARE OPEN → DONE
```

Buiten de ladder staan `DEFERRED`, `BLOCKED` en `VERVANGEN`, met hun bestaande betekenis.

Een stap die voor een item geen bewijs vraagt wordt overgeslagen. Een puur visueel item zonder
focus- of navigatiegedrag hoeft geen Verify-scenario, een iPhone-scherm zonder hardwarepunt geen
device-run. Wat overgeslagen wordt, staat in de bewijskolom met de reden. `DONE` vraagt alle
bewijssoorten die voor dat item gelden.

De correctieronde houdt `FIXED`, `VERIFIED`, `HARDWARE ONLY` en de rest. Vertaald naar deze ladder
is `FIXED` daar hooguit `CODE CLOSED · VERIFY/SIM OPEN` hier, tenzij er een Verify-run bij staat.

## 3. Bewijsregel

Drie soorten bewijs, en elk register noteert ze apart:

| Soort | Wat telt | Wat niet telt |
|---|---|---|
| `CODE` | een SHA op `main`, met de tests die het gedrag vastleggen | een branch die niet gemerged is |
| `VERIFY/SIM` | een groene Pleya Verify-run of simulatorrun, met bundel en de SHA waarop hij draaide | het bestaan van een scenario-YAML |
| `HARDWARE` | een device-run op een genoemde build | een simulatorrun, een golden |

Ontbreekt een soort, dan blijft de status eronder. Een run op een oudere SHA telt alleen als de
bestanden die het item raakt sindsdien niet gewijzigd zijn, en dat staat er dan bij met het
`git log`-commando waarmee het is nagegaan. Liever een lagere status die aantoonbaar klopt dan de
status die een latere fase moet halen.

## 4. Werkwijze per workitem

### Branch-preflight

Vóór elk workitem, en na elke merge opnieuw:

```bash
git status --porcelain                      # leeg, op ongetrackte sessielogs na
git fetch --prune origin && git fetch --prune github
git rev-parse HEAD github/main             # twee gelijke SHA's
git rev-list --left-right --count HEAD...github/main   # 0 0 (GitHub is de canonical remote; Gitea/origin kan achterlopen)
```

Dan een verse branch vanaf die `main`. Werk stapelt nooit op de baseline van een vorig workitem.

### Umbrella en children

I7 (Mijn Pleya) en T2b (tvOS-rest) bestaan alleen in de volgorde. Gebouwd wordt in de
child-workitems, elk op een eigen branch vanaf de actuele `main` en elk tussentijds gemerged.
Een umbrella is klaar als al zijn children klaar zijn; hij heeft zelf geen commits.

### Preflight van het workitem

Voordat er code verandert, vier vragen, en de antwoorden gaan in het register:

1. Wie is de eigenaar: welk bestand, welke functie?
2. Welk contract bestaat er al, en wat belooft het?
3. Welke tests en Verify-scenario's dekken het vandaag?
4. Bestaat de abstractie die het werk nodig heeft? `UnifiedActivationCoordinator`,
   `OverlaySheetHost` met `OverlaySheetController` en `searchProjection` bestaan op `76492ec2`,
   maar bestaan is niet hetzelfde als een passend contract. Past hij niet, dan volgt een expliciet
   besluit met contracttests. Er komt nooit een tweede infrastructuur naast de bestaande.

### Volgorde binnen een workitem

Preflight, bewijs dat het probleem er is, fix bij de gedeelde eigenaar, gerichte tests en de
Verify-stap die het item vraagt, commit. Het register krijgt de SHA in een volgende commit en niet
met een amend, want een amend verandert de hash die je er net in zette. Dan de review volgens
AGENTS.md ("Review and release bundling"), en dan pas mergen.

Voor tvOS-bevindingen uit de correctieronde gelden daarbovenop de zes stappen bovenaan dat
document, inclusief de negatieve controle die aantoonbaar rood was.

### NOT REPRODUCED

Mag alleen met: de SHA, de fixture of toestand, de stappen, de logs, en het aantal pogingen.
Het betekent dat het met die middelen niet te zien was, niet dat de bug niet bestaat. Een melding
die op hardware gezien is en in de simulator niet, blijft `HARDWARE ONLY` en schuift naar de
eindronde.

## 5. Werkvolgorde

| # | Workitem | Kern | Exit |
|---|---|---|---|
| 1 | UNI0 | de documenten laten zeggen wat er op `main` staat | dit document, beide registers bijgewerkt, DEC-110 |
| 2 | I4 iOS Zoeken (05) | mobiele presentatie op de gedeelde search, identity en activation; SRCH-2 in de gedeelde eigenaar | widgettests, ios-sim Verify, screenshot tegen 05, activation vanuit elke resultaatgroep bewezen |
| 3 | T1 tvOS-blockers | PLR6 (eerst de fork lezen met `scripts/tvos_engine_source.sh`), LAND5, VER3, VER5, I18N1-4 en I18N6, STR3-5, GOLD2 via `goldens.yml`, LIB5 (reproductie of onderbouwd NOT REPRODUCED) | per item de stappen van de correctieronde; PLR6 komt niet verder dan `CODE/SIM CLOSED · HARDWARE OPEN`. **`CODE/SIM CLOSED`**: gemerged in `main` via `314d5207`, LIB5/STR3-5/I18N1-4/I18N6/LAND5/VER3/VER5/GOLD2 elk `FIXED` in de correctieronde; PLR6 blijft `HARDWARE ONLY, blokkerend` tot §7 |
| 4 | I5 bronkeuze (08) en contextmenu (09) | `UnifiedActivationCoordinator` beslist; sheets via de bestaande `OverlaySheetHost`; markeer-bekeken met groepssemantiek | geen tweede sheet-stack; contracttests. Gemerged in `main` via `025b400b` (contextmenu) en `68f98bbb` (bronkeuze/Wijzigen/failure-re-entry), widgettests groen. **09 `CODE CLOSED · VERIFY/SIM CLOSED (met bevinding)`** (18 sep, `e01fe36b`): `ios.contextmenu.northstar.yaml` PASS op een echte long-press (nieuwe `holdMs`-capability in de Verify-transport); de mobiele sheet mist de posterheader en drie rijen die TV al heeft, gedetailleerd in het register, niet gefixt (menu-uitbreiding, geen Verify-taak). **08 blijft `CODE CLOSED · VERIFY/SIM OPEN`**: de picker vraagt twee echte serverId's, wat de huidige Verify-transport niet kan zonder nieuwe testinfrastructuur, zie het register |
| 5 | I6 film- en seriedetail (06, 07) | gedeelde data, identity en activation, eigen mobiele widget; volledige synopsis; seizoenstaat blijft bewaard | widgettests en ios-sim Verify. **`CODE CLOSED · VERIFY/SIM CLOSED (met bevinding)`**: gemerged in `main` via `6c86a335` (14 sep, initiële bouw) en `309f6a82` (18 sep, ronde B regressiefixes). Widgettests groen, `ios.detail.northstar.yaml`/`ios.detail-episodes.northstar.yaml` beide PASS. De eerder gevonden afwijking, een losse volle-breedte "Downloaden"-knop naast "Afspelen" bij een serie waar de mockup alleen een download-icoon per episoderij toont, is in ronde B gefixt: `mobile_detail_view.dart` gate't die CTA nu op `!metadata.isShow`, zie register 06/07 |
| 6 | T2a tvOS detail en LIB7 | MOC-09 en MOC-10 compositie tegen mockup 37, MOC-11, MOC-12, LIB7 | per MOC eigen bewijs. **`CODE/SIM CLOSED`**: MOC-09/MOC-10 (`1805c75e`), MOC-11 (`968d794e`), MOC-12 (`62e48d12`) en LIB7 (`eb5de4c9`) elk eigen bewijs op CODE/SIM-niveau; hardwareronde voor alle vijf blijft `HARDWARE OPEN` tot §7, en MOC-12's drie visuele gaten (metadata-subregel, resterende tijd, iconen per actierij) blijven bewust ongebouwd deze ronde |
| 7 | T3a fixtures | drie van de vier gebouwd: `seerr.requests.v1`, `catalog.long-rails.v1` (beide gesloten), `activity.active-session.v1` (klaar, geblokkeerd op een productbesluit); `catalog.watchlist.v1` niet gebouwd | VER4 en REQ1 dicht op de simulator (`f5fda145`..`08120ee2`, `f72466f2`..`2be95338`). WL2 is ACCEPTANCE GAP: de naad rond `WatchlistSourceFactory` bestaat en is gedekt op unit-niveau, het gat zit op het bevroren `/v1`-transport dat geen watchlist of favorieten kent, en de dekking hoort daarmee op een echte Jellyfin-aanmelding, de meting die de WL2-rij van de correctieronde vastlegt (TV2, 18 september). ACT1 blijft open: `MultiServerManager.isOwnerOrAdmin` blokkeert de Tautulli- en Activiteit-tegel voor elk Pleya-Server-only profiel, los van de fixture; de fake Tautulli-server (`f72466f2`, `0aa71164`) staat klaar voor zodra die poort een besluit krijgt. MYP1 blijft daarom open, toegewezen aan T2b-child MOC-16 voor de activiteitshelft (dat child noemt deze zelfde bevinding al) en aan TV2 voor de kijklijsthelft, dat WL2 als verificatie-infrastructuurgat behandelt, niet aan I7-child 18 |
| 8 | I7 Mijn Pleya (umbrella) | children, elk met eigen branch en tussentijdse merge: 18, 11, 12, 13 (projectie van bestaande events), 14, 15 (mobiel ontworpen, niet de TV verkleind), 19, 21 | elk child los naar `CODE/SIM CLOSED`. **18 `CODE/SIM CLOSED (met bevindingen)`** (18 sep, `99aab374`): het scherm had geen automation-ids, nu hergebruikt het de bestaande TV-ids; `ios.mypleya.northstar.yaml` PASS op de echte tik op `nav.myPleya`. Twee echte, nergens gebouwde bevindingen (de Plex-familie-waarschuwing en de Servers-statuspunt), gedetailleerd in het register, niet gefixt. **19 `CODE CLOSED · VERIFY/SIM CLOSED (met bevindingen)`** (20 sep, `c3d0504f` plus reviewronde `05466190`): de sectie "Mijn aanvragen" ververst nu bij een ander account of na een aanvraag en toont een foutregel met opnieuw proberen in plaats van te verdwijnen; een wachtende aanvraag heet niet meer "Goedgekeurd"; de kop opent voor een manager de eigen aanvragen; `/v1/open` wacht op de profielsessie. `ios.requests.northstar.yaml` PASS, verschillen met `19-aanvragen.png` (posters, telling, belicoon) staan in het register. **15 `CODE CLOSED · VERIFY/SIM CLOSED`** (18 sep, `8c80b2df`): de picker had ook geen enkele automation-node; nieuwe ids `screen.library_picker`/`library.picker.card[<index>]`; `ios.libraries.northstar.yaml` PASS langs de echte route (tik `nav.myPleya`, dan `my_pleya.tile[libraries]`). Screenshotvergelijking tegen `15-bibliotheken.png` toont geen nieuwe afwijkingen (de ontbrekende serverfilterchips volgen uit de fixture's ene server, "Alles weergeven" i.p.v. "Openen" was al DEC-114). **14 `CODE CLOSED · VERIFY/SIM CLOSED (met bevinding)`** (18 sep, `88a438e1`): de hoofdlijst had ook geen automation-ids; nieuwe `screen.settings`/`settings.tile[<slug>]`; `ios.settings.northstar.yaml` PASS langs de echte route (tik `nav.myPleya`, dan `my_pleya.tile[settings]`). Eén echte, onbeantwoorde bevinding: een "Bibliotheekzichtbaarheid"-tegel die northstar 14 niet toont, gedetailleerd in het register, niet gefixt (geen DEC beantwoordt de vraag). Koppelingen/Verbindingen staan buiten beeld op de simulator; deze Verify-DSL heeft geen scroll-stap, hetzelfde transportgat als I7-08. **21 `CODE CLOSED · VERIFY/SIM OPEN (ACT1 ACCEPTANCE GAP)`** (20 sep, `cd40a532`/`8c3ffd0a`): de goedgekeurde mobiele Activity-sheet heeft nu ids en een scenario; widgettests zijn groen en de echte simulator-run bouwt, installeert, logt in en bereikt Home, maar `activity.button` blijft afwezig omdat een Pleya-Server-only profiel nooit door `isOwnerOrAdmin` komt. Dit is de al geregistreerde ACT1-beslissing uit rij 7; geen predicate versoepeld of fixture gefaket. 11, 12 en 13 blijven `OPEN` |
| 9 | T2b tvOS restschermen ronde 1 (umbrella) | children: MOC-16, MOC-20, MOC-21, MOC-23, MOC-24, MOC-25, SEL1-preflight, MOC-18 | per child eigen bewijs |
| 10 | I8 account | 16, 17 en de profiel-laadcomp; PIN, toevoegen en wisselen, server offline, deels verbonden multi-server, eerste start, geen sessie, sessieherstel | widgettests en Verify |
| 11 | I9a Live TV (10) | Nu op TV, Gids, Opnames; bestaande gids- en opnamefuncties blijven | widgettests en Verify |
| 12 | I9b Speler (20) | landschap is het primaire acceptatiedoel; geen functie verdwijnt | widgettests en Verify |
| 13 | T3b fixtures | de capabilities die de afronding daarna nog mist | per fixture het scenario dat erop wachtte |
| 14 | IOS-HOME-AB | de indicator wordt de segmentindicator; A staat al op `moreInfo` | een test op de default |
| 15 | T2c uitgestelde goedgekeurde surfaces | MOC-17 (met LIVE-1), MOC-22 | per child eigen bewijs |
| 16 | Functionele closuregate | alle open Verify- en testschuld van gebouwde schermen dicht: 01 tot en met 04, de widgettest van de filtersheet, de landing-Verify voor 02 | geen open functionele schuld |
| 17 | I10 visual acceptance | 21 schermen en 5 comps, per scherm huidige screenshot, northstar, verschil, fix, Verify; iPhone SE-klasse en iPhone 15 Pro; iPad als regressiegrens | alleen visueel werk; een functionele fix betekent dat die Verify opnieuw draait |
| 18 | Hardware-eindronde | zie paragraaf 7 | |
| 19 | TestFlight | exact de goedgekeurde archive | |

**Afwijking sinds 24 september 2026 (DEC-148).** tvOS gaat vóór iOS-stap 8 tot en met 17 door
stap 18 en 19, volgens `docs/superpowers/plans/2026-09-24-tv9-tvos-release.md`. Voor die release
geldt de tvOS-kolom van §6 plus de gedeelde regels. iOS volgt daarna met een eigen hardwareronde.

Vóór stap 18 moeten implementatie, tests, Verify, de simulatorgates, visual acceptance en de
iPad-regressie klaar zijn, en `main` groen en schoon.

Stap 17 controleert per scherm: marges, tekstgrootte, kaartverhouding en -dichtheid, koppen, de
tabbalk, gekozen en inactieve staat, sheets, safe areas en Dynamic Island, licht, donker en OLED
waar dat telt, lange Nederlandse strings, lege, laad- en foutstaten, en tekstschaal voor
toegankelijkheid.

## 6. Releasegate

De redesign is pas af als elke regel in deze tabel waar is:

| iOS | tvOS |
|---|---|
| 21 van 21 northstar-schermen beoordeeld | alle geldende mockup-oppervlakken beoordeeld |
| 5 comps beoordeeld | fysieke Apple TV-ronde voltooid |
| de 2 Home-besluiten gesloten (DEC-110) en gebouwd (IOS-HOME-AB) | geen release-blocking hardwarebevinding |
| Zoeken unified | geen route zonder uitweg voor de focus |
| detail unified | Verify-journeys groen |
| Mijn Pleya compleet | hardware-open items gesloten |
| speler gecontroleerd | speler en Menu volledig bruikbaar |
| iPad niet onbedoeld gewijzigd | overscan, 4K en afstandsbediening gecontroleerd |
| ios-sim Verify groen | tvos-sim en hardware groen |

De Mac heeft een eigen lijst: de [macOS-acceptatielijst](#macos-acceptatielijst) (A-18a). Die blokkeert een
publieke release met een Mac-build, niet de lopende ontwikkeling.

Voor beide platforms daarbovenop:

- `flutter analyze` zonder waarschuwingen;
- de volledige testsuite groen tegen de geldende baseline;
- `scripts/codegen.sh` levert een lege gegenereerde diff;
- de unused-code- en unused-files-checks uit CI groen;
- goldens bijgewerkt via `.github/workflows/goldens.yml`, geen enkele bewust stale;
- geen afwijking van een northstar of goedgekeurde mockup zonder DEC.

## 7. Hardware-eindronde

De release-identiteit is vier dingen samen: de SHA, de versie met buildnummer, de
Release-configuratie met de compile-time flags, en de archive.

1. Kies één finale SHA op `main`. Leg SHA, versie, buildnummer, configuratie en flags vast in de
   correctieronde.
2. Maak per Apple-target één finale `.xcarchive` vanaf die SHA en leg de hash van de archive vast.
   Tel de binary markers vóór de run, zodat een build van vóór een feature niet alles groen
   afvinkt.
3. Zet de devicebuild vanuit diezelfde archive op de apparaten. De distributievorm mag verschillen
   in signing en verpakking, niet in compilatie.
4. Test op de Apple TV 4K de volledige route Home, Films, Series, alle catalogi, filters,
   sorteren, detail, bronkeuze, speler, spelerpaneel, Zoeken, Mijn Pleya, Bibliotheken, Kijklijst,
   Aanvragen, Activiteit, Instellingen, profielwissel, offline en herstel. Per route: de vier
   pijlen, SELECT, MENU of BACK, lang SELECT, PLAY/PAUSE waar relevant; de focusring nooit
   afgesneden, de kolompositie behouden, de juiste focus na terugkeer, nooit twee focusindicatoren,
   geen doodlopende route, geen paneel zonder uitweg. Daarbij overscan, 4K-output, Reduce Motion,
   VoiceOver, PLR6, MOC-31, MOC-33, de edge-cases J2, J4, J8 en J9, en elke `HARDWARE ONLY` uit de
   correctieronde. Voor iPhone de hardwarepunten die het iOS-register noemt.
5. Vraagt een bevinding een codewijziging of een nieuwe compilatie, dan gaat de gate weer open:
   nieuwe SHA, de regressies opnieuw, een nieuwe archive, en de relevante delen van de matrix
   opnieuw. Acceptatie van de vorige archive gaat niet mee.

<a id="macos-acceptatielijst"></a>

### macOS-acceptatielijst (A-18a)

Deze lijst hoort bij A-18a en staat hier volgens
[besluit 14](plans/2026-12-21-pleya-afmaken/BESLUITEN.md) (21 december 2026, gedelegeerd door Michel).
Opgesteld op 25 december 2026 uit wat de registers en plannen voor de Mac open hebben staan; het is
geen dekkingskaart per venster. Wat voor de Mac automatisch bewezen is staat in de
[dekkingskaart](qa/2026-12-25-dekkingskaart-platforms.md#macos); Michel loopt deze lijst in deel C van de
[toestelronde](plans/2026-12-21-pleya-afmaken/TOESTELRONDE.md#c-mac-62-min). Elke rij is **HARDWARE OPEN**: er is
niets gedraaid.

Alleen een run op een echte Mac telt. Een simulator, Pleya Verify, een widgettest of een geslaagde
TestFlight-upload is geen hardwarebewijs (A-18a). De ronde volgt het protocol hierboven: één finale
SHA, één archive voor de Mac en de app zoals hij via TestFlight geleverd wordt. De uitkomst komt met
datum, buildnummer en Mac in de rij. Zonder deze lijst is A-18 niet af en komt er geen publieke
release met een Mac-build.

| # | Onderdeel | Wat je doet | Goed is | Bron |
|---|---|---|---|---|
| M1 | Netwerk en speler in de sandbox | Installeer via TestFlight, log in en speel van elke soort server die je gebruikt een film: starten, hervatten, spoelen, andere audio en ondertitels | Alles laadt en speelt, zonder melding over rechten of netwerk | [masterplan](master-completion-plan.md), stap 4 |
| M2 | Bestand openen vanuit Finder | Open een mkv, mp4, mov en avi met "Open met" en Pleya | De speler opent en het bestand speelt | [RELEASES](RELEASES.md), build 453 |
| M3 | Vensters en maten | Loop Home, Films, Series, Bibliotheken, Zoeken, detail, Mijn Pleya, Aanvragen, Instellingen, inlog en speler langs op 900×600, 1280×800, 1440×900 en 1920×1080, en op volledig scherm; versleep daarbij de vensterrand | Niets valt weg of loopt over de rand; de indeling past zich aan | A-17 en DENS1, [viewport-audit](ui-viewport-density-audit.md) |
| M4 | Toetsenbord, muis en zijbalk | Loop dezelfde schermen langs met alleen het toetsenbord en daarna met alleen de muis, ook panelen, menu's en de zijbalk | Alles is te bereiken en te sluiten, en je ziet steeds waar je bent | A-17, [ROADMAP](ROADMAP.md) onder REG-01 |
| M5 | Home indelen | Verplaats een rij, verberg er een en maak een eigen rij | De volgorde klopt meteen en na een herstart | HOME-R1, [iOS-register](ios-unified-implementation-register.md) |
| M6 | Contextmenu | Open het menu op een film, serie en aflevering; probeer Kijken, Delen, Toevoegen aan en Beoordelen | Elke rij die er staat werkt, en wat de server niet kan staat er niet | MENU-ACTIONS1, [iOS-register](ios-unified-implementation-register.md) |
| M7 | Speler in de stijl Filmbeeld | Speel een film en een aflevering; gebruik de bediening, de panelen en de overslaanknoppen, in een venster en op volledig scherm | Alles is leesbaar en werkt, en de ring sluit rond om de gekozen knop | PLAYER-FILMBEELD-1108 en PLAYER-FILMBEELD-RING-1112, [correctieronde](tvos-fysieke-correctieronde.md) |
| M8 | Ondertitelgrootte | Verander de grootte tijdens het afspelen, bij gewoon beeld en bij beeldvullend | De grootte verandert direct en blijft gelijk bij beeldvullend | PLR-SUBSIZE-1218, [correctieronde](tvos-fysieke-correctieronde.md) |
| M9 | iCloud tussen de Mac en een ander toestel | Loop S1, S2, S12, R1, R2, H1, H2, H8 en H9 na, en de rijen zonder vast toestel zodra de Mac een van de twee is | Zoals per rij in de matrix staat | [sync-matrix](qa/preference-sync-and-playback-matrix.md) en [iCloud-register](icloud-sync-repair-register.md) |
| M10 | Punten uit bundel 1 die de Mac noemen | A-04 eigen rij na verbergen, A-26 scrubbeelden Jellyfin en A-26 Emby direct afspelen | Zoals per rij in de tabel van bundel 1 staat | [toestelcontroles bundel 1](#toestelcontroles-bundel-1) |

De Mac-regels van de PS-5-ronde (P7) staan in [`qa/ps5-hardware-round.md`](qa/ps5-hardware-round.md) en
worden daar afgetekend, niet hier. Een nieuw punt voor de Mac krijgt eerst een rij in zijn eigen
register en daarna een verwijzing in deze tabel.

<a id="toestelcontroles-bundel-1"></a>

### Toestelcontroles van bundel 1 (21 tot en met 23 december 2026)

De onderstaande wijzigingen zijn gemerged in broncommit `cae7a77d5` voor TestFlight-build 472 op iOS en tvOS. Elke rij blijft **HARDWARE OPEN**. Mac-hardwarecontroles wachten op een passende Mac-build; er is geen private tvOS-build gemaakt. Rijen met een bestaande, niet in deze build opgeloste fout blijven restwerk. Deze lijst hoort bij A-22; wat Michel zelf doet staat in de [toestelronde](plans/2026-12-21-pleya-afmaken/TOESTELRONDE.md), de overige rijen blijven hier open. De uitkomst komt met
datum en buildnummer in de rij; de status in het register of de roadmap volgt daarna.

| Wijziging | Toestel | Wat je doet | Goed is |
|---|---|---|---|
| A-03, snelkiezer (#736) | iPhone | Mijn Pleya, houd Bibliotheken ingedrukt en kies een andere bibliotheek | Die bibliotheek opent, niet het overzicht met alle kaarten |
| A-04, verborgen bibliotheek (#737) | Apple TV | Verberg een bibliotheek in Plex, en een andere op je profiel. Open bij beide het actiemenu in Bibliotheken | "Openen in Alle films" of "Openen in Alle series" staat er niet bij. Bij een zichtbare bibliotheek wel |
| A-04, eigen rij na verbergen (#741) | Apple TV, iPhone en Mac | Maak een eigen Home-rij op één bibliotheek en verberg die bibliotheek daarna | De rij verdwijnt meteen van Home, met de tegel "Alle N" op de Apple TV en "Alle in ..." in het menu op de iPhone |
| A-09, profielpoort (#739) | iPhone | Start de app met meer dan één profiel, kies een profiel met pincode en wissel daarna van profiel, in het donkere en het lichte thema | Titel "Wie kijkt er?" op één regel, het slotje binnen de tegel, een laadscherm met naam en avatar van het gekozen profiel, en alles leesbaar |
| M-1, schermmaat (#744) | iPhone XR of 11 | Open Home, Mijn Pleya en de profielpoort | De iPhone-weergave, niet die van de iPad, en buiten de speler blijft het scherm staand |
| M-1, schermmaat (#744) | iPad | Zet Pleya in Split View, smal en breed | De iPad gedraagt zich zoals vóór deze wijziging |
| A-07, afleveringen koppelen (#757) | Apple TV en iPhone, met een serie op Plex en op Jellyfin of Emby die daar anders genummerd is | Start een aflevering, kies de andere server en speel hem nog eens. Laat hem doorlopen naar de volgende | Steeds dezelfde aflevering, en daarna de juiste volgende: niets dubbel en niets overgeslagen |
| A-07, seizoen markeren (#757) | Apple TV of iPhone, met een seizoen dat op de ene server meer afleveringen heeft | Zet het seizoen op de server met de minste afleveringen op gezien en daarna weer op ongezien. Kijk na elke stap op de andere server | De gedeelde afleveringen gaan mee, de extra afleveringen veranderen niet |
| C-05 (FOLLOWUP-1220 (b)) en A-22 (AUTH-PIN416), inlog blijft (#743) | Apple TV | Gebruik de app gewoon door, ook na een paar dagen niet gebruiken. Log daarna uit en start de app opnieuw. Verwijder de app niet: na opnieuw installeren hoor je weer in te loggen | Je blijft ingelogd nadat de opslag gewist is, en na uitloggen blijf je uitgelogd. Sluit je de app af tijdens het eerste laden na zo'n wis, dan start hij gewoon en vraagt hij opnieuw om in te loggen. Het wissen doet tvOS zelf en kan niet op commando; zonder een log van een echte wis blijft dat deel open |
| A-05/A-25, detailpagina (#747) | iPhone en Apple TV; Android (telefoon en TV) pas bij een Android-build, die zit niet in bundel 1 | Open een film en een serie waar je halverwege bent. Bekijk de knoppen, open Meer, zet Gezien aan en uit en geef een cijfer. Op tv met de afstandsbediening | De hoofdknop noemt de resterende tijd, bij een serie ook de aflevering. iPhone: Kijklijst, Trailer, Gezien, Download en Meer, voor zover ze voor die titel kunnen. Tv: Opnieuw, Kijklijst en Meer, op Android TV ook Download. Beoordelen staat in Meer, en op tv keert de focus daarna terug op Meer |
| A-10, spelerpaneel (#748) | iPhone | Open tijdens het afspelen de knop voor audio, ondertitels en kwaliteit en wissel in elk tabblad iets. Kies ook een kwaliteit vóór het eerste beeld er is. Doe het nog een keer met VoiceOver. Ga ook met het paneel open, en daarna met Afspeelinstellingen open, naar beeld-in-beeld en terug | Eén paneel met Ondertitels, Audio en Kwaliteit. Elke keuze werkt, ook die van vóór het eerste beeld, en het afspelen gaat door. VoiceOver leest tabbladen en keuzes voor en zegt wat gekozen is. Na beeld-in-beeld is het open blad dicht, en opnieuw geopend werken Kwaliteit en beide vertragingen |
| BP-07, Trakt-inlog via het nieuwe adres (#766) | iPhone, een build met `TRAKT_CLIENT_ID` | Is er al een koppeling van vóór deze build, laat die dan staan en open Pleya ruim een week later. Koppel daarna los en koppel opnieuw met de code | De oude koppeling blijft bestaan. De code werkt op de pagina die Trakt opent, en daarna staat je naam er weer. Moest je opnieuw koppelen, noteer dan de regel "Trakt: refresh" uit het logboek |
| BP-07, alles gezien op Trakt (#766) | iPhone, met een Trakt-account met meer dan 250 gekeken films | Vraag Big P om een film die je nog niet zag, en open de beoordeling van een film die je lang geleden een cijfer gaf | Een film die je lang geleden op Trakt afvinkte wordt niet als ongezien aangeboden, en je oude cijfer staat er |
| A-21, geblokkeerde titel (#766) | iPhone en Apple TV | Zet in Seerr (versie 2 of hoger) een film op de blokkeerlijst en zoek die in Aanvragen | De kaart en de detailpagina zeggen "Geblokkeerd" en er is geen aanvraagknop. Op tv staat de focus op Status verversen |
| A-11, Meer info in Verder kijken (#754) | Apple TV, Android TV | Houd Select ingedrukt op een aflevering in Verder kijken en kies Meer info. Druk daarna op Menu. Doe hetzelfde in "Alle N" van Verder kijken. Druk ook één keer kort op Select op een film, kijk hem uit en ga terug. Zet daarna VoiceOver aan en probeer op een film Meer info te openen met ingedrukt houden | Meer info opent de serie en speelt niets af. Menu brengt je terug op dezelfde kaart. Kort Select op een film speelt hem direct af vanaf de bewaarde plek (CW-SELECT1); zijn pagina staat onder Meer info. Na het uitkijken staat de selectie op de volgende kaart. Met VoiceOver is ingedrukt houden nog niet bewezen: lukt het niet, dan opent de pagina via Films of Zoeken, of met Actie voor Verder kijken op details |
| BP-09, limietmelding Big P (#754) | iPhone of Apple TV, met een grote bibliotheek | Vraag Big P om alle ontbrekende afleveringen in al je bibliotheken | Komt de controle niet rond, dan zegt Big P dat hij zijn limiet haalde en vraagt hij om een kleiner deel. Komt hij wel rond, dan is er niets te zien en blijft de rij open |
| A-07, dubbele titels in Verder kijken (#754) | Apple TV en iPhone, met twee servers | Begin op twee servers aan dezelfde serie, liefst een die per server anders heet (bijvoorbeeld Brothers en Brothers (2026)), en open Home | Eén kaart per serie, met de laatst bekeken aflevering. Zie je er toch twee, noteer dan de serie en de servers. Home verschijnt niet merkbaar later dan eerst. Sta op Apple TV op een kaart in Verder kijken terwijl de tweede server online komt of een kaart uit de rij verdwijnt: de selectie blijft in de rij en springt niet naar de hero |
| A-26, scrubbeelden Jellyfin (#755) | iPhone, Apple TV en Mac, met Jellyfin 12 en previewbeelden aan op de server | Speel een film en scrub heen en weer | Boven de balk staat een beeld van die plek |
| A-26, Emby op Home (#755) | iPhone en Apple TV, met Emby naast Plex of Jellyfin | Kijk op Emby een stuk van een film en open Home. Kijk dezelfde film verder op de andere server en open Home weer | Die film staat vooraan in Verder kijken, één keer, op de laatste positie. In Alle films staat bij Emby-titels een jaar |
| A-26, subcollecties (#755) | iPhone, met een collectie in een collectie op Jellyfin of Emby 4.11 | Zet vóór de update een synchronisatieregel op de hoofdcollectie. Open na de update de drie niveaus heen en terug. Verwijder daarna de regel en houd de collectie opnieuw gesynchroniseerd. Verwijder op Emby een keer een subcollectie en open de hoofdcollectie weer (niet op een server getest) | De oude regel start vanzelf geen extra downloads. Na het verwijderen van de regel staan de downloads er nog. De nieuwe regel neemt de titels uit de subcollecties mee, elke titel één keer. Zonder de verwijderde subcollectie blijft de rest werken |
| A-26, Emby direct afspelen (#755) | iPhone, Apple TV en Mac | Speel op Emby een bestand dat het toestel zelf aankan, daarna AV1 in 1080p en 4K HDR, en zoek en hervat tijdens het transcoderen. Kijk mee in het dashboard | Het dashboard zegt direct afspelen als er niets wordt omgezet. Beeld en kleur kloppen |
| A-11, focus als een Home-rij verandert (CW-FOCUS1, #766) | Apple TV | Sta op een film in Verder kijken en open hem, of open een aflevering met Meer info (niet afspelen). Kijk die titel intussen uit op een ander toestel, of haal hem daar uit Verder kijken, en gebruik de pijlen terwijl de pagina laadt | De pagina houdt de bediening en er beweegt niets op Home eronder. Terug zet je op een kaart in de rij |
| A-12, server antwoordt niet (RESUME-PLAY1) | Apple TV, iPhone en iPad | Zet de server in slaap of haal zijn netwerkkabel los en druk op Afspelen. Kies één keer Blijf wachten, één keer Nu afspelen en druk één keer op Menu of tik naast de melding. Sluit de server tijdens de melding ook een keer weer aan. Laat hem ook een keer weg na Blijf wachten, en zet tijdens het wachten een film vanaf de telefoon door. Ga ook een keer tijdens het wachten naar het beginscherm van het toestel en terug | Na 5 seconden staat de melding er, met de focus op Blijf wachten. Blijft de server weg, dan komt de melding terug en start er niets vanzelf; iPhone en iPad tonen intussen "Wachten op de server" met Annuleren. De film vanaf de telefoon speelt. Terug uit het beginscherm staat er niets klaar en speelt er niets vanzelf. Menu gaat terug naar dezelfde knop. Antwoordt de server weer, dan verdwijnt de melding en start de film op de juiste plek |
| A-12/A-26, ondertitels (#774, #781) | iPhone en Apple TV | Speel een film met omgezette tekstondertitels af; wissel formaat en grootte | De gekozen grootte blijft gelden, ook na wisselen |
| A-07/A-26, bestandsbewijs (#775, #781) | iPhone en Apple TV, twee bronnen met dezelfde aflevering en een bron met afwijkende nummering | Open en hervat dezelfde aflevering via andere bron; controleer ook een aflevering met ander bewijs | Geen verkeerde aflevering of onterechte synchronisatie |
| A-02, eigen kijkgeschiedenis (#762) | iPhone en Apple TV, twee testprofielen | Wissel profiel en laat Big P een advies op basis van eigen geschiedenis geven | Geen geschiedenis van het andere profiel in het advies |
| A-02, geleend is alleen kijken (REL-4) | iPhone en Apple TV, een server met een DVR en drie profielen: een lokaal profiel met een geleende Plex-verbinding, een Plex Home-profiel met zijn eigen account en daarnaast een geleend Plex-account, en een lokaal profiel dat zelf bij Plex is ingelogd | Open met elk profiel Live tv en Opnames. Open een programma vanuit de gids en vanuit het serieschema, en tik op een bestaande opname en een regel | Geleend: de lijst staat er, zonder Opnemen (ook niet op het programmablad uit de gids of het serieschema) en zonder Regels opnieuw beoordelen; een tik op een opname of regel meldt dat het een geleende verbinding is. Het Plex Home-profiel beheert de opnames op de server van zijn eigen account en niet op die van het geleende account. Het lokale profiel met een eigen Plex-login telt voor de app als geleend en beheert daar geen opnames; noteer of dat zo gewenst is. Een eigen verbinding werkt als voorheen |
| A-02, pincode bij twee schakelaars (REL-4) | iPhone en Apple TV, een profiel met pincode en een zonder; daarna twee profielen met pincode; een Plex Home-profiel met pincode; een toestel zonder enig profiel met pincode. Draai eerst `ios.settings.profile-choice-pin` en `tvos.settings.profile-choice-pin` (geschreven, nog niet gedraaid) | Zet in het profiel met pincode Profielkeuze bij opstart uit; kies daar ook Instellingen herstellen en, op de iPhone, importeren. Zet in het profiel zonder pincode Kinderprofiel aan en weer uit, met de Siri Remote en met de vinger. Geef een foute pincode en ga terug met Menu. Herhaal met twee profielen met pincode, met het Plex Home-profiel zonder internet, en zonder enig profiel met pincode | Uitzetten vraagt de pincode; een foute pincode of teruggaan laat de schakelaar aan, en op de Apple TV staat de focus daarna weer op de schakelaar. Herstellen op de Apple TV en herstellen en importeren op de iPhone vragen dezelfde pincode zolang Profielkeuze bij opstart aanstaat. Met twee profielen met pincode is de keuzelijst bij Kinderprofiel met de Siri Remote te bedienen en sluit Menu hem. Het Plex Home-profiel zonder internet geeft een melding en de schakelaar blijft aan. Zonder enig profiel met pincode staat bij Kinderprofiel de regel dat iedereen dit kan uitzetten, leesbaar op de Apple TV. Aanzetten vraagt niets |
| A-12, een wachtende start vervalt op een andere pagina (REL-7, App 15) | iPhone, iPad en Apple TV, een server die niet antwoordt (of `tvos.playback.silent-server` als basis; een Verify-stap voor deze regel is nog niet geschreven) | Druk op Afspelen en open binnen 5 seconden een andere titel, wissel van tab of, op de Apple TV, ga in de bovenbalk naar een andere bestemming. Laat de server daarna antwoorden. Herhaal met alleen een menu of sheet open boven de pagina | Er start geen film op de andere pagina, de melding dat Pleya start of wacht verdwijnt binnen 5 seconden en er komt geen vraag. Met alleen een menu of sheet open start de film wel. Noteer of een pagina die op de Apple TV over de hele app heen opent ook telt |
| A-13, Zoeken zegt dat er iets kan ontbreken (REL-7, App 18) | iPhone, iPad, Mac en Apple TV, een profiel met een verborgen bibliotheek en een server die traag of niet zegt in welke bibliotheek een titel staat | Zoek een titel en wacht ruim 5 seconden. Zoek daarna iets anders | Na de tweede poging staat er een regel dat de resultaten mogelijk niet compleet zijn: op de Apple TV boven de eerste rij, op een regel, leesbaar op kijkafstand en geen stop voor de afstandsbediening; op telefoon, iPad en Mac onder het zoekveld. Bij de nieuwe zoekopdracht is de regel weg. Niet in beeld bekeken, geen Pleya Verify gedraaid |
| A-12, de lijst met serievoorkeuren is vol (REL-7, App 14) | iPhone en Apple TV, een profiel met 100 of meer serievoorkeuren (nagebootst of echt) | Open Instellingen > Taal en ondertitels en ga naar het einde van de lijst | Onder de lijst staat dat de lijst vol is en dat bij een nieuwe keuze de oudste wegvalt; op de Apple TV leesbaar en geen stop voor de afstandsbediening, ook in de versie binnen Instellingen. Niet in beeld bekeken, geen Pleya Verify gedraaid |
| Afmeldvraag bij Plex noemt downloads (REL-7, App 19) | iPhone en Apple TV | Kies bij een profiel Afmelden van een Plex-account | De vraag zegt dat de downloads van dit account op het toestel blijven staan; de tekst past in de dialoog, ook op de Apple TV en in het Nederlands. Niet in beeld bekeken |
| A-12, volgende aflevering via Pleya Server | Apple TV en iPhone, een serie die via Pleya Server speelt en maar één bron heeft; daarnaast een serie met Specials. Draai in de Mac-ronde eerst `tvos.player.next-episode-continue-watching` (geschreven en gevalideerd, nog niet gedraaid) | Start een aflevering vanaf de titelpagina en laat hem uitlopen. Start er daarna een vanuit Verder kijken. Doe het bij de laatste aflevering van een seizoen en bij de laatste van de serie. Probeer ook de knop voor de vorige aflevering | De knop voor de volgende aflevering staat in de bediening, op de Apple TV met de afstandsbediening te bereiken zoals bij Plex en Jellyfin. Bij de aftiteling en aan het eind komt de kaart en speelt de volgende vanzelf, ook over de seizoensgrens, en de server weigert de start niet. Na de laatste gewone aflevering volgt de eerste Special als de serie die heeft, anders sluit de speler. Niet in beeld bekeken, geen Pleya Verify gedraaid |
| A-06, Recent toegevoegd op Bibliotheken | iPhone, twee servers met elk een filmbibliotheek, waarvan een Plex met collecties | Open Mijn Pleya > Bibliotheken, tik van Alles naar de andere server en terug. Open daarna Films, tab Aanbevolen. Voeg een film toe en ga terug naar Bibliotheken | De titels wisselen mee met de serverknop en zijn bij films op Pleya Server dezelfde als op Aanbevolen (op Jellyfin en Emby kan Aanbevolen bekeken films weglaten). Zet daarna de wifi uit, open een andere tab en kom terug: de rij blijft staan. Er staat geen collectie in de rij. De nieuwe film verschijnt zonder de app te herstarten. Niet in beeld bekeken, geen Pleya Verify gedraaid |
| A-08, downloads aanvullen over mobiel (REL-7, App 20) | iPhone met een simkaart, "Alleen via wifi downloaden" aan, een server die van buiten bereikbaar is; een film met een los ondertitelbestand en hoofdstukken. Elke soort server een keer: Plex, Jellyfin of Emby, Pleya Server | Start een download op wifi en zet wifi uit vlak voordat de video klaar is, of sluit de app tijdens de download en open hem op mobiel. Kijk in Downloads en speel de titel af. Zet daarna wifi aan en wacht een minuut | Op mobiel: de titel is klaar en speelt met ondertitels; poster en achtergrond kunnen nog ontbreken, hoofdstukbeelden ook. Na wifi: de plaatjes komen vanzelf, zonder herstart. Noteer of het mobiele verbruik klopt met alleen ondertitels. Sluit de app ook een keer op mobiel voordat er wifi is en open hem later op wifi: de plaatjes en hoofdstukbeelden komen dan ook, zodra de server verbonden is. Niet op een toestel gezien, geen Pleya Verify gedraaid |
| A-24, externe spelers: koppen boven de kaart (REL-7, App 21) | iPhone, iPad, Mac en een Android TV of Android-telefoon (op de Apple TV bestaat het scherm niet) | Open Instellingen > Afspelen > Externe speler en zet de schakelaar aan. Voeg een eigen speler toe. Loop op Android TV met de afstandsbediening door de rijen | De schakelaar staat alleen in zijn kaart. Speler selecteren en Aangepaste spelers staan als kop boven een eigen kaart, met dezelfde afstand als op de andere instelschermen. De focus blijft op de schakelaar als de lijsten verschijnen en loopt daarna rij voor rij omlaag. Niet in beeld bekeken, geen Pleya Verify gedraaid |
| A-08, minder meldingen (#767) | iPhone en Apple TV | Markeer gezien, zet op kijklijst en download een titel | Geen overbodige bevestiging waar het resultaat al zichtbaar is |
| A-06, bibliotheekfilters en sorteren (#768, #770, #773) | iPhone en Apple TV | Kies jaar en meerdere genres per categorie, wijzig sortering, wis filters, open een hub | Alle aangeboden filters werken, sortering en lege staat kloppen |
| A-06, catalogusbezoek en één aanbod (#772, #776, #778) | iPhone en Apple TV | Open Alle films/series, één bibliotheek, offline catalogus en Alle van een eigen rij; wijzig filter of sortering | Telefoon biedt hetzelfde aanbod als tv; tv-zijpaneel over raster, geen streepje links; bezoek onthoudt geen onbedoelde instellingen |
| A-06/A-17, diagnostiek (#753, #758) | iPhone en Apple TV | Scroll en navigeer in een grote bibliotheek, controleer log bij gemelde vertraging | Geen nieuw merkbaar navigatieprobleem; meetdiagnostiek beschikbaar zonder persoonsgegevens in het verslag |
| A-11, focus als een rij of groep verdwijnt (CW-FOCUS2; in Verder kijken hersteld, op Films en Series na de release) | Apple TV, Android TV | Verberg in "Alle N" van Verder kijken de laatste kaart van een groep, en sta op Films op een rij die verdwijnt (bijvoorbeeld als een server wegvalt). Kijk ook een aflevering uit vanaf Verder kijken en ga terug. Kijk in "Alle N" even naar een film uit Eerder begonnen en ga terug | Verder kijken: de selectie staat op de volgende kaart, of op de dichtstbijzijnde groep of rij. De film uit Eerder begonnen staat nu bij Films hervatten en is daar geselecteerd. Films en Series: nu nog is er soms niets geselecteerd tot je een pijl indrukt of teruggaat. Meld het als je er last van hebt, dan gaat het voor |

Is er geen iPhone XR of 11, dan telt een simulatorrun als simulatorbewijs en blijft de rij open.

### Toestelcontroles van bundel 2

| Toestel | Proef | Uitkomst | Datum / build |
|---|---|---|---|
| iPhone en Apple TV | HDR/DV, bitrate en grootte; tekstafkapping/overlap op tv | HARDWARE OPEN: nog niet op een toestel bekeken | 26 december 2026 / 473 |
| Apple TV | 4K >40 Mbps direct en remux, 10 minuten, spoelen, geheugen | HARDWARE OPEN: nog niet op een toestel bekeken | 26 december 2026 / 473 |
| iPhone en Apple TV | Film: verwachte standaardbron en daadwerkelijke bron; aflevering en Special met twee bronnen, grootte en duur | HARDWARE OPEN: koppeling niet bewezen | 24 december 2026 / 473 |
| Apple TV | Vier ondertiteltypen, Klein/Middel/Groot, normale weergave/beeldvullend/zoom en spoelen | HARDWARE OPEN: geen fysieke proef | 24 december 2026 / 473 |

Zie [bewijs bundel 2](qa/2026-12-24-bundel-2.md). Installatie van 473 op hardware niet bevestigd; geen acceptatiestatus gewijzigd.

## 8. TestFlight

TestFlight is het versturen van exact de archive uit de hardware-eindronde naar App Store Connect.
Tussen de hardwareacceptatie en de upload wordt er niets gecompileerd en niets vanaf source
gebouwd.


### Begrensde interne testdistributie — eigenaarbesluit 8 oktober 2026

Michel vraagt expliciet: “Commit push merge en build naar testflight”, nadat de open fysieke
Apple TV-, echte-server- en volledige rol-/platformacceptatie van de gerichte tvOS-/Requests
wijzigingsset zijn gerapporteerd. Voor uitsluitend deze set (REG-01, A-07/A-10/A-11/A-12 en
A-19/A-20/A-21) is daarmee interne TestFlight-testdistributie vóór volledige hardwareclosure
geautoriseerd. Dit is een beperkte uitzondering op de uploadvolgorde hierboven, geen
hardwareacceptatie, volledige redesignclosure of externe/store-release.

Commit-/PR-review, negatieve controles, gerichte tests, codegate, verplichte groene GitHub-checks
vóór merge, finale main-SHA en herleidbare Release-archives blijven vereist. Elke archive wordt
van de gemergede bron gebouwd en met platform, buildnummer en bron-SHA geregistreerd. De
resterende acceptatiepunten blijven open in hun bestaande registers; deze interne build
vervangt die waarnemingen niet. Voor de volledige eindacceptatie blijven §7–§8 ongewijzigd gelden.

### Begrensde interne kroonproef — eigenaarbesluit 23 oktober 2026

Michel vraagt in de sessie voor A-06 / IOS-CROWN-CAL1 expliciet: “Ga door tot en
met build naar testflight”. De snelheids- en afstandskandidaten zijn fysiek
afgekeurd. De nieuwe opdracht is dezelfde draaiende kroon als directe
schuifbalk: begin bovenaan, einde onderaan in één haal; precies bijstellen in
de lijst zelf. Alleen voor deze wijziging is interne iOS-TestFlight-distributie
vóór de nieuwe fysieke acceptatie toegestaan. Dit is geen fysieke acceptatie,
volledige redesignclosure of externe/store-release.

Onafhankelijke diff-/beeldreview, negatieve controles, gerichte tests,
projectgate, groene verplichte PR-checks en een gemergede bron blijven vereist.
De iOS-archive wordt van die gemergede bron gebouwd en met buildnummer en SHA
vastgelegd. De fysieke acceptatie en live-providercontrole blijven open in
`docs/ios-unified-implementation-register.md`. De algemene regels van §7–§8
blijven voor andere wijzigingen en eindacceptatie gelden.

<a id="voor-na-de-release"></a>

## Voor na de release

Restpunten uit reviews van 23 tot en met 25 december 2026 waarvoor geen eigen rij in een register staat (regel
van [het afmaakplan](plans/2026-12-21-pleya-afmaken/PLAN.md), bij punt 1). Stand gelezen op `main`
`a51851c15`, voor #817 op `508688ae2`, voor #819
en #820 op `075f3b2dc`. Op 27 december 2026 aangevuld met de laatste negen rijen (stand `main` `b575b02aa`), en op 28 december met een tiende. De audiosporen van Pleya Server bij direct afspelen staan hier bewust niet: Michel gaf daar opdracht voor, dus dat punt staat open in [VOOR-MICHEL](plans/2026-12-21-pleya-afmaken/VOOR-MICHEL.md#audiotaal-bijvangsten). De rijen hieronder houden de release niet tegen en niemand bouwt ze zonder werkpakket uit de roadmap.

Al in een register: `PLR-GUESTCONTROL-1224` (een gast zonder bedienrecht kan op drie plekken toch iets
bedienen, #808) en `CW-FOCUS2` (alleen nog Films en Series) in de [tvOS-correctieronde](tvos-fysieke-correctieronde.md), en F7 (wissel van
iCloud-account, #815) in het [iCloud-register](icloud-sync-repair-register.md).

| PR | Punt | Waar |
|---|---|---|
| #775 | Drie codecommentaren noemen nog DEC-XXX; het is DEC-221 | `source_episode_index.dart` en twee tests |
| #784 | De vrije ruimte wordt per zichtbare poster op de hoofdthread gevraagd, ook in de release. Niet gemeten. Voorstel: op de achtergrond, en het antwoord 2 seconden hergebruiken | `ios/Runner/AppDelegate.swift`, `visible_artwork.dart` |
| #784 | De oorzaak van de bevriezing op de iOS-simulator is op 26 december gevonden: de tekenthread wachtte op de Metal-compilerdienst van de simulator, de app zelf antwoordde. De runner warmt die dienst nu op en geeft een wait dan begrensd extra tijd. Nog te bewijzen: of het opwarmen een volgende bevriezing voorkomt. Kijk bij een run met `render_stall` of `Read this first` | Pleya Verify, ios-sim |
| #784 | Verify bouwt de iOS-app per scenario; één keer per job scheelt naar schatting 4 minuten | `ios_simulator_driver.dart` |
| #784 | Geen test voor de grens van 3 seconden bij het ophalen van de status, en geen test dat het starten van de framemeting zelf geen frame aanvraagt | `run_scenario.dart`, `automation_frame_stats_test.dart` |
| #796 | Geen test voor het vroegste en laatste `expires_at`; een vervaltijd in het verleden is niet tegen het echte Apple geprobeerd (A-21-PUSH) | `pleya_server/internal/push` |
| #797 | Een map hernoemen kost ongeveer 4 ms per gebeurtenis bij 50.000 bewaakte mappen (S2.15) | `pleya_server/internal/fswatch` |
| #813 | Jellyfin: een antwoord 200 zonder lijst telt als een lege server in plaats van een fout | `jellyfin_client/parts/browse.dart` |
| #813 | Zichtbaarheid van bibliotheken zegt bij een laadfout "Geen bibliotheken gevonden" | `library_visibility_screen.dart` |
| #813 | De telefoon toont "0 bibliotheken" in de kop naast de foutmelding | `mobile_libraries_screen.dart` |
| #813 | Een herhaling kan zelden zoekraken als de timer afgaat tijdens een volledige verversing (8 van 3000 in een stresstest). Het commentaar over 404 klopt niet voor een verwijderd account | `libraries_provider.dart` |
| #816 | Vervalt het beheerrecht, dan blijven al geladen aanvragen zichtbaar tot je herlaadt | `seerr_requests_screen.dart` |
| #816 | Bijschriften van tegels worden afgekapt op smalle telefoons | Mijn Pleya |
| #818 | Collectie op tv, meer dan 200 titels: komt een pagina binnen vóór het antwoord op verwijderen en mislukt daarna ook het herlezen, dan ontbreekt er één titel tot je de collectie opnieuw opent | `collection_detail_screen.dart`, `_rereadOnTv` |
| #818 | Collectie op tv, vanaf 200 titels: elke verwijdering leest alle geladen pagina's na elkaar opnieuw (7 verzoeken bij 1400 titels). Merkbaar bij heel grote collecties | `paginated_item_loader.dart`, `rereadPages` |
| #818 | Collectie op tv: verdwijnt een film op zijn eigen pagina, dan staat de focus daarna op Afspelen in plaats van op de titel ernaast. Omlaag brengt je wel bij die titel | `collection_detail_screen.dart`, `_openOnTv` |
| #818 | Collectie op Android TV: een collectienaam van twee regels past bij tekstgrootte 1,3 niet onder de balk | `tv_collection_screen.dart` |
| #817 | De inlog zegt "Meld je aan via je browser", ook waar een QR-code staat. Ook op Apple TV, en van voor deze PR. De te donkere fouttekst is op beide tv's hersteld in #817 | `auth_screen.dart`, `tv_auth_view.dart`, `nl.i18n.json` |
| #817 | Start de Plex-dienst niet, dan blijven de knoppen uit op telefoon, tablet en desktop, en bij Plex toevoegen in Instellingen, ook op tv. Bestond al; de eerste inlog op tv is hersteld. Het commentaar dat nog een druk op de Plex-rij het opnieuw probeert, klopt alleen daar | `plex_pin_auth_flow.dart`, `_initService` |
| #817 | Opnieuw en binnen 100 ms naar Jellyfin start achter het Jellyfin-scherm toch een nieuwe Plex-poging. Met een afstandsbediening vrijwel niet haalbaar. Twee keer Opnieuw binnen 100 ms geeft een extra aanvraag; alleen de laatste blijft lopen. Bestond al | `plex_pin_auth_flow.dart`, `_retry` |
| #817 | Een Plex-account wordt opgeslagen zonder controle of het inlogscherm er nog is. Geen gewone weg hierheen gevonden, want dat scherm is altijd het onderste. Bestond al | `auth_screen.dart`, `_connectToAllServersAndNavigate` |
| #819 | De teksten van de afstandsbediening noemen Plex, Jellyfin en Pleya Server, maar niet Emby; met alleen Emby werkt hij ook | `en.i18n.json` en `nl.i18n.json`, `companionRemote` |
| #819 | De multicast-vergrendeling op Android heeft geen eigen test | `BeaconMulticastLock.kt` |
| #820 | Geen test voor het vangnet dat de kop meldt als een spoor pas ontstaat nadat het gekozen is. Onschadelijk: de spoorwissel meldt hem ook | `AssHandler.kt`, `createTrack` |
| #830 | iPad: de onderrand van het genreblokje op de titelpagina is afgesneden, bij elke bron. Bestond al | `media_detail_screen.dart` |
| A-26 | Linux: de deb-, rpm- en pacman-pakketten gebruiken de libmpv van de distributie; alleen de tarball bevat de libmpv die Pleya zelf bouwt. Welke speler een gebruiker heeft, verschilt dus per pakket. Bestond al | `linux/packaging/build-packages.py`, `build.yml` |
| A-26 | Linux: AV1 geeft geen beeld zonder hardwaredecoder, want de eigen libmpv heeft geen softwaredecoder voor AV1. De app meldt AV1 daar wel als ondersteund. Bestond al | `linux/packaging/build-libmpv.sh`, `device_capability_baseline.dart` |
| A-26 | Windows: mpv-build 20261210 speelt in de proeven gelijk aan 20261108 en heeft reparaties tegen haperende decodering. Alleen op de GitHub-releases van de bouwer, die er 30 bewaart; een vaste link vervalt dus. Overnemen zodra hij op SourceForge staat, of een eigen kopie bewaren (keuze voor Michel) | `windows/CMakeLists.txt` |
| A-26 | Windows: de installer heet nog Plezy, met `edde746` als uitgever, en de updatefeed die `build.yml` maakt wijst naar `edde746/plezy`. De app leest die feed nu niet: er is geen feedadres ingesteld. Bestond al | `windows/build-installer.ps1`, `.github/workflows/build.yml` |
| #895 | Downloads: wacht een geweigerd account op een server, dan kan dat wachten de rem van drie fouten voor een ander account op die server losmaken. Er mislukken dan meer downloads voordat die server stopt | downloadwachtrij |
| #898 | App: start dezelfde versie van een titel twee keer kort na elkaar, dan komt de plaats op Pleya Server niet meteen terug. Hij komt vanzelf vrij na drie minuten stilte | speler, streamsessie van Pleya Server |
| #898 | App: staat er een vraag over een verloren stream open en volgt er bij een andere titel een tweede, dan kan het antwoord op de eerste voor de tweede tellen. In de praktijk ligt de nieuwe vraag bovenop | `lost_stream_recovery.dart` |
| #898 | App: meldt een nieuwe stream een fout in de laatste stap van een wissel, binnen enkele milliseconden, dan kan de vraag aan de kijker uitblijven | `lost_stream_recovery.dart` |
| #898 | App: twee regels in het opruimen van de hersteldienst hebben geen test | `lost_stream_recovery.dart` |
| #898 | App: zoeken op pauze na meer dan zeven minuten. De app merkt pas bij hervatten dat de streamsessie weg is; tot dan kan het beeld stilstaan | speler, streamsessie van Pleya Server |
| #897 | Pleya Web: een zoekactie in de speler gaat verloren als er op dat moment een herstel van de streamsessie wacht | `pleya_web`, speler |
| #897 | Pleya Web: "Opnieuw kijken" op een eindscherm dat lang open stond; het gedrag daar is nog na te lopen | `pleya_web`, speler |
| #878 | Codecommentaar in negen bestanden noemt nog DEC-XXX; het is DEC-237 (Pleya Web als app) | `pleya_server/internal/web/web.go` en acht bestanden onder `pleya_web/` (`csp.ts`, `src/app.html`, `src/csp.test.ts`, `webOffline.ts`, `shellPolicy.ts`, `shellWorker.ts`, `src/service-worker/index.ts`, `tests/e2e/pwa.spec.ts`) |
| #900 | Het commentaar bovenaan een test noemt nog DEC-XXX; het is DEC-239 (seriekeuze gedeeld) | `test/services/track_preference_shared_series_test.dart` |
| #908 | Bronnenscherm: laden en een lege lijst zien er hetzelfde uit; een kijker kan ze niet uit elkaar houden | `connection_sources_screen.dart` |
| #908 | De tests bij het bronnenscherm dekken Plex niet letterlijk; een test met een Plex-bron ontbreekt | `test/screens/settings/connections_section_test.dart` |
| REL-7, App 16 | Donker thema: de titel op een wit filmbeeld is niet leesbaar, op Home en op de titelpagina. Niet gebouwd: alleen hoger beginnen helpt niet genoeg (de titel blijft op 1,0 tot 1,8 op 1); leesbaar vraagt een dichtheid achter de titel van ongeveer 0,55, zoals de lichte waas heeft. Dat verandert het uiterlijk en is een keuze voor Michel (V30 in `VOOR-MICHEL.md`), met beelden voor en na uit een Mac-ronde | `mobile_hero_card.dart`, `detail_header_light_scrim.dart`, `media_detail_screen.dart` |
| REL-7, App 17 | Licht thema: gewone letters bij een wit filmlogo is niet gebouwd. De app weet niet of een logo wit is. Keuze voor Michel (V31 in `VOOR-MICHEL.md`): altijd letters in het lichte thema, de kleur van het logo meten (nieuwe beeldanalyse), of de server de kleur laten meesturen | `mobile_hero_card.dart`, `tv_hero_billboard_card.dart`, `mobile_detail_view.dart`, `media_detail_screen.dart` |
| REL-7, App 20 | Downloads: zet je "Alleen via wifi downloaden" uit terwijl je op mobiel zit, dan komen de wachtende plaatjes pas bij de volgende ronde (server verbindt opnieuw, wifi, of een herstart), niet meteen. Een verbinding die het toestel niet als wifi, kabel of mobiel meldt (vpn, bluetooth, onbekend) telt als niet mobiel, gelijk aan de bestaande regel voor video | `download_manager_service.dart` |
| REL-7, App 35 | Site: de andere pagina's (voorpagina, handleiding, iPhone, Mac, installeren, veelgestelde vragen) noemen alleen Plex en Jellyfin | `website/src/routes`, `website/src/lib/content` |
