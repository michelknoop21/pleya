# Design-index: welke northstar geldt, waar staat hij, en wat is de volgende stap

Aangemaakt op 5 september 2026. Dit bestand beantwoordt drie vragen die tot nu toe
alleen te beantwoorden waren door vier branches en dertien documenten naast elkaar te
leggen:

1. Welke beeldenset is bindend voor welk oppervlak, en welke is geschiedenis.
2. Waar staat die set, en op welke branch.
3. Wat is de eerstvolgende stap, en wie bezit hem.

Het vervangt geen enkel bestaand document. Het wijst ze aan en zegt welke autoriteit
heeft. Bij tegenspraak wint het document waar hier naar verwezen wordt, niet deze index.

---

## 1. Vier oppervlakken, vier sets

| Oppervlak | Set | Aantal | Staat | Waar | Branch |
|---|---|---|---|---|---|
| **tvOS** | `docs/assets/tvos-unified/` | 7 beeldmappen plus bron en historische references | **actief** | zie §2 | `main` |
| **iOS en mobiel** | `docs/assets/ios-unified/northstar/` | 21 schermen plus 5 comps | **staat op `main`** sinds `011ffdbf`; fase 1 tot en met 3 gebouwd via PR #5 (`70ec21b5`) | §3 | `main` |
| **Pleya Web** | `docs/assets/pleya-web-northstar/` | 46 schermen plus bron | getekend, niet geland | alleen op de branch | `integration/pleya-server-rebaseline` |
| **Ebooks** | `docs/assets/ebooks/northstar/` | 9 schermen plus bron | getekend, niet geland | alleen op de branch | `feat/ebooks` |

**Bijgewerkt 17 september 2026:** de iOS-set staat op `main` sinds PR #5, en `feat/netflix-mobile`
is niet meer de tak die landt ([DEC-106](DECISIONS.md#dec-106)). De tvOS-index is bijgewerkt met
de later goedgekeurde sets 33, 34 tot en met 36 en detailset 37. Wat er van iOS en tvOS nog moet
gebeuren voor deze redesign af is, staat in
[unified-2026-closure.md](unified-2026-closure.md), met de iOS-status in
[ios-unified-implementation-register.md](ios-unified-implementation-register.md) en de tvOS-status
in [tvos-redesign-register.md](tvos-redesign-register.md).

Alleen tvOS en iOS staan op `main`. Web en Ebooks leven uitsluitend op hun eigen branch, en
dat is de spreiding die dit document zichtbaar maakt. Zie §9 voor wat daaraan te doen is.

`feat/pleyaserver` draagt een oudere kopie van de webset en mist 91 tvOS-bestanden die
`main` wel heeft. `integration/pleya-server-rebaseline` is de nieuwere van de twee: die
staat op `main` plus de webset, zonder achterstand.

Drie branches dragen **geen enkel** uniek designbestand en lopen alleen achter:
`provenance/netflix-redesign-f8e0e59`, `shared/unified-media-core` en `fix/tvos-art1`.
Daar valt niets te redden.

---

## 2. tvOS, de bindende beeldenset op `main`

Zeven beeldmappen onder `docs/assets/tvos-unified/`, en ze zijn niet gelijkwaardig. Twee tabelrijen staan buiten die map: A-24b (Instellingen en Mijn Pleya, iPhone en Apple TV) in `docs/assets/a24b-northstars/`, en A-24c (Mijn Pleya op Apple TV) in `docs/assets/a24c-northstars/`.

| Map | Beelden | Rol | Autoriteit |
|---|---|---|---|
| `northstar/` | 01 tot en met 08 | de oorspronkelijke acht, **deels superseded** | [DEC-065](DECISIONS.md#dec-065), plus hoofdstuk 33 van [tvos-unified-experience.md](tvos-unified-experience.md) |
| `approved-2026-09-03/` | 09 tot en met 25 | goedgekeurd doelbeeld | [tvos-redesign-09-25-approved.md](tvos-redesign-09-25-approved.md) |
| `mockups-2026-09-04/` | 26 tot en met 31 | goedgekeurd | DEC-092 tot en met DEC-096 |
| `mockups-2026-09-05/` | 33, spelerpaneel in negen standen | goedgekeurd; vervangt mockup 19 | DEC-101 |
| `mockups-2026-09-07/` | 34 kijklijst, 35 aanvragen, 36 zoeken | goedgekeurd | DEC-108 en [tvos-redesign-34-36-approved.md](tvos-redesign-34-36-approved.md) |
| `mockups-2026-09-07-detail/` | 37 A tot en met D | goedgekeurde detailcorrectie voor film, serie en volledige synopsis; **op tvOS vervangen** door de referenties van 30 oktober | DEC-109, [DEC-171](DECISIONS.md) en [tvos-redesign-37-approved.md](tvos-redesign-37-approved.md) |
| `mockups-2026-09-02/` | Mijn Pleya-secties, zonder Instellingen | goedgekeurd voor die secties; de Instellingen-beelden (`settings-a`, `settings-b`, `compare/settings`, `before/40`, `42`, `02-hub-entry`) zijn verwijderd | de audits in §7 |
| root, vier `*-reference.png` | los | **historisch**, voorloper van de northstar (`my-pleya-reference.png` is verwijderd) | alleen `home-reference` en `source-picker-reference` worden nog genoemd |
| **Instellingen (Studio) en Mijn Pleya (Editorial), iPhone en Apple TV** | `docs/assets/a24b-northstars/` | **actief**, A-24b; vervangt de oudere Instellingen- en Mijn Pleya-beelden in de tvOS- en iOS-sets. Mijn Pleya op Apple TV is sinds A-24c historisch, zie de volgende rij | [`docs/assets/a24b-northstars/README.md`](assets/a24b-northstars/README.md) |
| **Mijn Pleya v4 op Apple TV, Instellingen in het topmenu, accountmenu** | `docs/assets/a24c-northstars/02-Mijn-Pleya-v4/` (A10 tot en met A15) | **actief**, A-24c; vervangt de tvOS-borden 01 tot en met 05 van A-24b Mijn Pleya | [`docs/assets/a24c-northstars/README.md`](assets/a24c-northstars/README.md), routes in `pariteit-v4.csv`, besluit DEC-167 (A-24c) |
| **Alle films en Alle series op Apple TV, vol in beeld** | `pleya-northstar-refs/2026-10-30-set2/` (`01.png` tot en met `03.png`, buiten de repo op de SSD) | **actief voor de route `_openTvCompleteCatalog`**, A-06c; vervangt A06B-WIDTH1, de rail van mockup 28 (DEC-093) en de vaste topnavigatie uit 10.2b en 33.5/33.6 voor alleen die route. Afwijkingen per punt in de pariteitscheck | [`docs/design-audits/tvos-catalog-2026-10/PARITEITSCHECK.md`](design-audits/tvos-catalog-2026-10/PARITEITSCHECK.md), besluit DEC-170 |
| `src/` | HTML-bron | waar de beelden uit gerenderd worden | `build.mjs` en `tv.css` |

### Aanvragen, meldingen en notificaties (alle platforms)

Deze twee sets staan buiten `docs/assets/tvos-unified/` en tekenen TV, telefoon, tablet en desktop. Elke set heeft een eigen `src/gen.mjs`.

| Map | Families | Rol | Autoriteit |
|---|---|---|---|
| `docs/assets/requests-2.0/` | 1 tot en met 8 | goedgekeurd, A-20 (8 oktober 2026) | [`requests-2.0/README.md`](assets/requests-2.0/README.md) |
| `docs/assets/requests-2.1-meldingen/` | 9 tot en met 12 | **voorstel**, niet goedgekeurd en niet bindend; vult Requests 2.0 aan. Probleem melden (familie 10) wacht op een besluit van Michel | [`requests-2.1-meldingen/README.md`](assets/requests-2.1-meldingen/README.md), afwijkingen van de app in `AFWIJKINGEN.md` |

### Statusautoriteit

Een PNG of oude README kan nog `candidate` of `kandidaat` zeggen terwijl de set later formeel
is goedgekeurd. Voor 09 tot en met 25, 34 tot en met 36 en 37 is het approval-manifest de
statusautoriteit, niet de tekst in het beeld of een oudere begeleidende README.

### Wat er superseded is, en waardoor

Dit is het stuk dat het vaakst misgaat, want de beelden zelf zeggen het niet.

| Beeld | Wat vervalt | Waardoor | Notitie staat in |
|---|---|---|---|
| `01-home.jpg` | de hero als afgeronde kaart ín de pagina, "nooit full bleed" | [DEC-095](DECISIONS.md#dec-095) | hoofdstuk 33.1 |
| `02-home-rail-focus.jpg` | de onderste strook met afgeronde hoeken, het raillabelanker op 372 | [DEC-095](DECISIONS.md#dec-095) | hoofdstuk 33.2 |
| `02-home-rail-focus.jpg` | de drie absolute maten: band 400, gefocust 711, buren 267 | [DEC-087](DECISIONS.md#dec-087) | hoofdstuk 33.2 |
| `03-films-landing.jpg` | de kaarttaal op de landing | [DEC-064](DECISIONS.md#dec-064) | hoofdstuk 33.3 |
| `04-series-landing.jpg` | idem | [DEC-064](DECISIONS.md#dec-064) | hoofdstuk 33.4 |
| `19-speler-infopanel.png` | speler-infopaneel als doelbeeld | DEC-101 / mockup 33 | `mockups-2026-09-05/` |
| `09-film-detail.png` en `10-serie-detail.png` | het hele detail op tvOS | [DEC-171](DECISIONS.md) | `pleya-northstar-refs/2026-10-30/` buiten de repo, afwijkingen in [`design-audits/tvos-detail-2026-10/PARITEITSCHECK.md`](design-audits/tvos-detail-2026-10/PARITEITSCHECK.md) |

Elk van de afwijkingen voor 01 tot en met 04 staat als blockquote onder de betreffende paragraaf
in hoofdstuk 33. De beelden zijn bewust **niet** opnieuw gerenderd: de tekst in de PNG en de hash
eronder zouden dan wijzigen, terwijl de rest van wat het beeld vastlegt gewoon geldig blijft.

**De vuistregel.** Voor Home is `mockups-2026-09-04/30-home-*` bindend voor de compositie.
Voor alles wat 01 en 02 daarnaast vastleggen zijn die twee nog steeds bindend. Voor 09 tot en
met 25 is het approval-manifest de statusautoriteit. Voor detail op tvOS gelden de referenties
van 30 oktober 2026 (`pleya-northstar-refs/2026-10-30/`, [DEC-171](DECISIONS.md)) in plaats van 09,
10 en 37. Voor het speler-infopaneel geldt 33 in plaats van 19.

---

## 3. iOS en mobiel

**Branch:** `main`, sinds PR #5 (`70ec21b5`, 6 september 2026).
**Autoriteit:** [DEC-090](DECISIONS.md#dec-090), "iOS Unified 2026 northstar bevroren, 21 mockups
bindend voor de iPhone-interface".

| Wat | Waar |
|---|---|
| 21 genummerde beelden, bevroren op `011ffdb` | `docs/assets/ios-unified/northstar/01-…` tot en met `21-activiteit.png` |
| 5 Home-comps, met een naam en geen nummer zodat de bevroren set de 21 blijft | `home-comp`, `home-comp-gefilterd`, `profiel-laden-comp`, `serie-detail-comp`, `mijn-pleya-comp` (verwijderd, vervangen door `a24b-northstars`, A-24b) |
| hashes | `SHA256SUMS` in dezelfde map |
| de audit die de set vaststelde | `docs/ios-unified-2026-audit.md`, 266 regels, status bevroren |
| de gebouwde fasen 1 tot en met 3 | `docs/ios-unified-2026-fase1-plan.md`, `-fase2-plan.md`, `-fase3-plan.md` |
| de iOS-status per scherm en de resterende bouwronden | [ios-unified-implementation-register.md](ios-unified-implementation-register.md) |

**De Home-compositie zit niet in de 21-set.** De autoriteit daarvoor zijn de vijf comps
plus paragraaf 10 van het auditrapport. Waar comp en mockup elkaar raken wint de mockup.

### Archeologie: `feat/netflix-mobile`

Die branch bouwde fase 2 tot en met 4 zelfstandig, los van de tak die uiteindelijk in PR #5 landde,
en wordt niet gemerged: zie [DEC-106](DECISIONS.md#dec-106) voor de volledige reconstructie. Hij
blijft staan als leesbaar referentiemateriaal, niet als bron voor een merge. Zoeken, wat op die
branch fase 4 was, is opnieuw gebouwd op de componenten die wel op `main` staan.

### Stand en volgende stap

Fase 1 tot en met 3 zijn gebouwd en staan op `main`: de iPhone-Home als eigen scherm (DEC-102,
DEC-103), Series- en Films-landing als eigen bestemming (DEC-104), en Alle films/Alle series met
de filtersheet (DEC-105). De twee open Home-details uit paragraaf 10 van de audit zijn gesloten
door [DEC-110](DECISIONS.md#dec-110).

De volledige werkvolgorde voor wat er nog moet gebeuren, van de resterende views tot de fysieke
hardware-eindronde, staat in [unified-2026-closure.md](unified-2026-closure.md) (§5). De
schermstatus per nummer staat in
[ios-unified-implementation-register.md](ios-unified-implementation-register.md).

---

## 4. Ebooks

**Branch:** `feat/ebooks`.
**Autoriteit:** DEC-094 op die branch plus het manifest in
`docs/assets/ebooks/northstar/README.md`, dat per beeld de status draagt.

**Bijgewerkt 28 december 2026**, nageteld op `origin/feat/ebooks` `0680777c5`. De herijking van de
branch tegen `main` staat in
[BOEKEN-HERIJKING.md](plans/2026-12-28-alles-open/BOEKEN-HERIJKING.md). Het nummer DEC-094 geldt
alleen op die branch: op `main` is [DEC-094](DECISIONS.md#dec-094) een ander besluit, over het artwork van de
hero. Het navigatiebesluit van de branch heeft op `main` dus geen nummer.

Deze set hangt bewust onder de iOS-set: waar de e-bookscomp en de iOS Unified 2026-set
elkaar raken, **wint de iOS-set voor de uitvoering** (shell, tabbalk, header, kaarten,
chips, typografie, tokens) **en de comp voor de e-bookinhoud**. Ebooks kan dus niet vóór
iOS landen zonder die volgorde om te draaien.

### Drie soorten beeld, en ze zijn niet hetzelfde

Het manifest onderscheidt ze zelf, en dat onderscheid is de kern van deze set:

1. **Design north star**, `ebooks-northstar-comp.png`: twaalf iPhone-panelen, door Michel
   op 3 september aangeleverd als bindende inhoudelijke bron. Bron, niet ter goedkeuring.
2. **Schermgolden**: één mockup per venster op de echte iPhone 15 Pro-viewport
   (1179 bij 2556). Dit is het ontwerpcontract voor dat ene venster, en het gaat pas op
   `approved` na een expliciet akkoord van Michel. `proposed` betekent: nog niet bouwen.
3. **Executable golden**: een screenshot uit de draaiende app onder een Pleya
   Verify-fixture. Die staat niet in deze map maar in de evidencebundel van het scenario,
   en bewaakt de regressie ná het bouwen.

### Stand

Van de 31 manifestrijen staan er **29 op approved**, één is vervangen (`01-books-home`
door `01b`) en één is de bron. Negen schermen zijn op de branch tegen hun goedgekeurde golden
gebouwd, tegen demogegevens en zonder leesmotor:

| Golden | Scherm | Gebouwd |
|---|---|---|
| 01b | Boeken-home | ja |
| 02 | Alle boeken | ja |
| 03 | Filtersheet | ja |
| 04 | Boeken zoeken | ja |
| 05 | Boekdetail | ja |
| 06 | Inhoudsopgave | ja |
| 07 | Reader | ja |
| 08 | Leesinstellingen | ja |
| 09 | Zoeken in boek | ja (`d6a3fbbf5`, 5 september 2026) |

Golden 00, de telefoonbalk met Boeken, is ook goedgekeurd en op de branch gebouwd. Het is geen
scherm en telt hierboven niet mee.

De comp tekent twaalf panelen, dus drie onderwerpen uit de north star hebben nog geen
schermgolden: downloads, aanbevelingen en boekeninstellingen.

### Volgende stap

Werkaanname van de regie (Boek 10, [DEC-240](DECISIONS.md#dec-xxx-open-vragen-beantwoord-door-de-regie),
niet apart door Michel bevestigd): de branch wordt niet gemerged en het werk gaat in kleine stappen
naar een verse branch vanaf `main`. Het voorstel daarvoor staat in
[BOEKEN-HERIJKING.md](plans/2026-12-28-alles-open/BOEKEN-HERIJKING.md). Van de drie resterende
vensters komt volgens het [plan van 28 december](plans/2026-12-28-alles-open/PLAN.md#spoor-3-e-books)
eerst boekeninstellingen aan de beurt (Boek 9, zelfde besluit en groep); downloads en aanbevelingen
volgen later, elk met een eigen besluit. De werkwijze blijft: `proposed`, akkoord, `approved`, bouwen tegen de golden.

---

## 5. Pleya Web

**Branch:** `integration/pleya-server-rebaseline`, dat is main plus de webset zonder
achterstand. `feat/pleyaserver` draagt een oudere kopie en mist 91 tvOS-bestanden.

46 schermen in `docs/assets/pleya-web-northstar/`, met de HTML-bron ernaast, plus
`DESIGN.md` en `README.md` in dezelfde map. De set is op 4 september compleet verklaard:
de zes ontbrekende schermen (downloads, metadata-match, transcodesessies, realtime,
browserspeler en webreader) zijn toen getekend.

**Deze set is hier niet in dezelfde diepte in kaart gebracht als tvOS, iOS en ebooks.**
Hij hoort bij de Pleya Server-roadmap en niet bij de Netflix-redesign, en heeft zijn eigen
review- en specdocumenten in `docs/pleya-server-rebaseline/`.

---

## 6. Waar de volgende stap staat, en wie welk document bezit

De werkvolgorde voor zowel iOS als tvOS, de statusladder, de bewijsregel, de releasegate en het
protocol van de fysieke eindronde staan sinds 11 september 2026 in één document:
[unified-2026-closure.md](unified-2026-closure.md). Dit is de canonical volgorde; geen ander
document in deze kaart bezit hem nog.

Drie andere documenten dragen de status per workitem, en verwijzen voor volgorde en gate terug naar
de closure:

| Document | Wat het bezit |
|---|---|
| [ios-unified-implementation-register.md](ios-unified-implementation-register.md) | de iOS-status per scherm uit de 21-set en de 5 comps |
| [tvos-redesign-register.md](tvos-redesign-register.md) | het bouwen van de tvOS-redesignmockups plus de systemische eigenaren eronder |
| [tvos-fysieke-correctieronde.md](tvos-fysieke-correctieronde.md) | de masterlijst van alles wat op hardware gezien is, en elk los verzoek van Michel |

**Twee rijen staan in zowel het tvOS-register als de correctieronde**: SYS-1 en SYS-4. Het
register bezit ze als workitem, de correctieronde als hardwarebevinding. Dat is de afgesproken
werkverdeling en geen dubbeling, maar reken ze niet twee keer.

`tvos-unified-experience.md` hoofdstuk 27 blijft de historische vastlegging van de fasen 0 tot en
met 10A; die fasen zijn gesloten en het hoofdstuk beschrijft geen open werk meer.

### Wat alleen op hardware kan

Vijf rijen uit het edge-caseregister die geen enkele test kan afsluiten: J2 4K-output,
J4 overscan, J8 VoiceOver, J9 Reduce Motion en I17 de Android TV-terugknop. Ze horen bij de
hardware-eindronde uit de closure. Zie [qa/tvos-unified-edge-cases.md](qa/tvos-unified-edge-cases.md).

De route naar dat bewijs is een TestFlight-build op de Apple TV; de hardware-eindronde uit de
closure gebruikt die voor de finale kandidaat. Tot 24 december 2026 was dat een private build
rechtstreeks op het toestel; die route is vervallen
([besluit](DECISIONS.md#dec-xxx-altijd-testflight-en-ronde-zonder-michel)).

---

## 7. Documenten die af zijn

Deze zijn geschiedenis. Ze blijven staan omdat ze het bewijs en de redenering dragen,
maar er staat geen werk meer in dat nog gedaan moet worden. Zoek de actuele stand in de
registers uit §6.

- `tvos-my-pleya-audit-2026-09-02.md`
- `tvos-my-pleya-styling-audit-2026-09-02.md`
- `tvos-my-pleya-styling-plan.md`
- `tvos-my-pleya-handoff-2026-09-02.md`
- `tvos-my-pleya-handoff-2026-09-03.md`
- `tvos-my-pleya-handoff-2026-09-03b.md`

Twee afwijkingsvoorstellen horen bij een fase die gesloten is en zijn daarmee ook
afgerond: `tvos-unified-fase6-home-rows-deviation.md` en
`tvos-unified-fase8-ambient-background-deviation.md`.

---

## 8. De volledige documentenkaart, tvOS en iOS

| Document | Rol | Levend |
|---|---|---|
| [unified-2026-closure.md](unified-2026-closure.md) | canonical werkvolgorde, statusladder, releasegate, hardware-eindronde en TestFlight-regel voor beide platforms | ja |
| [ios-unified-implementation-register.md](ios-unified-implementation-register.md) | de iOS-status per scherm | ja |
| [ios-unified-2026-audit.md](ios-unified-2026-audit.md) | de iOS-northstarautoriteit, tokens en beslispunten | bevroren |
| `ios-unified-2026-fase1-plan.md`, `-fase2-plan.md`, `-fase3-plan.md` | de gebouwde iOS-fasen 1 tot en met 3 | nee, historisch |
| [tvos-unified-experience.md](tvos-unified-experience.md) | architectuurbaseline, fasen, focuscontract, hoofdstuk 33 met de referentiemapping | ja |
| [tvos-netflix-ia-plan.md](tvos-netflix-ia-plan.md) | de IA- en UX-vertaling van de Netflix-referentie | ja |
| [tvos-redesign-implementatiecontract.md](tvos-redesign-implementatiecontract.md) | productbesluiten onder de tvOS-redesignmockups | ja |
| [tvos-redesign-09-25-approved.md](tvos-redesign-09-25-approved.md) | approval-manifest voor 09 tot en met 25 | ja |
| [tvos-redesign-34-36-approved.md](tvos-redesign-34-36-approved.md) | approval-manifest voor kijklijst, aanvragen en zoeken | ja |
| [tvos-redesign-37-approved.md](tvos-redesign-37-approved.md) | approval-manifest voor de detailcorrectie 37 A tot en met D | ja |
| [tvos-redesign-register.md](tvos-redesign-register.md) | de voortgangsadministratie van het tvOS-bouwwerk | ja |
| [tvos-fysieke-correctieronde.md](tvos-fysieke-correctieronde.md) | de masterlijst van alles wat op hardware gezien is | ja |
| [qa/tvos-unified-edge-cases.md](qa/tvos-unified-edge-cases.md) | het edge-caseregister van de fasen 0 tot en met 10A | ja |
| `assets/tvos-unified/approved-2026-09-03/01-code-parity-audit.md` | per mockup de bestaande code, met regelnummers | ja |
| de zes documenten uit §7 | sessiebewijs | nee |

---

## 9. Wat nog niet op één lijn staat, en het recept ervoor

### De DEC-nummers botsen op historische branches

Gemeten over de vier lijnen waren meerdere nummers met tegenstrijdige inhoud in omloop.
Main heeft de Verify-besluiten uit de oude branches bij de reconciliatie naar DEC-080 tot en
met DEC-085 verplaatst en de Unified TV-besluiten op 063 tot en met 068 gehouden.
`feat/netflix-mobile` en oudere branchkopieën blijven archeologie, geen mergebron.

De latere iOS-merge heeft de conflicterende iOS-besluiten hernummerd naar DEC-102 tot en
met DEC-105; DEC-090 bleef het bevroren iOS-northstarbesluit. Zie [DEC-105](DECISIONS.md#dec-105)
en [DEC-106](DECISIONS.md#dec-106) voor de merge- en archeologieregels.

### De twee andere sets staan niet op `main`

Web en Ebooks leven elk op hun eigen branch. iOS en tvOS staan inmiddels allebei op `main`.
Zolang Web en Ebooks apart blijven, kan een besluit op het ene oppervlak ongemerkt in strijd
zijn met het andere. Hun assetmappen kunnen later inert naar `main` worden gebracht wanneer dat
binnen hun eigen roadmap gewenst is.

### De landingsvolgorde ligt vast door de sets zelf

Ebooks verklaart in zijn eigen manifest dat de iOS-set wint voor de uitvoering. **Ebooks
kan dus niet vóór iOS landen** zonder die afhankelijkheid om te draaien. iOS staat inmiddels
op `main`; Ebooks kan daar bij een latere landing tegen reconciliëren. Web staat daar los van
en hangt aan de Pleya Server-roadmap.

### Twee registers delen twee ID's

SYS-1 en SYS-4 staan in het redesign-register én in de correctieronde. De werkverdeling is
afgesproken: het register bezit ze als workitem, de correctieronde als hardwarebevinding.

### De vijf losse `*-reference.png`

In de root van `assets/tvos-unified/` staat de voorloper van de northstar-set. Drie ervan
worden nergens meer genoemd. Ze zijn hier als historisch gemarkeerd en niet verwijderd,
want de repo verwijdert geen bewijs.
