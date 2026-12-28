# Dossier voor de jurist

## Voor de eigenaar, niet meesturen

Werknotities. De tekst om door te sturen begint onder de streep, bij "De situatie".

- Roadmap: E-02, met E-05 voor Big P. Unified impact: geen. Hoort bij rij REL-9 en REL-10 van het
  [plan voor alles wat open staat](PLAN.md).
- Stand: `main` op `228966082`, 28 december 2026. Verzendklaar, nog niet verzonden.
- **Benaderen en betalen doe je zelf.** Niemand anders verstuurt dit, vraagt een offerte aan of geeft
  een opdracht.
- Vul bij het verzenden zelf je naam, de datum en de aanhef aan. De naam van de jurist en het advies
  zelf komen niet in de repo.
- De documenten spreken van "de tien vragen". Het zijn er meer: tien in de licentiefeiten, vijf in de
  inventaris (waarvan één dezelfde is als vraag 1) en vier punten voor Big P in de roadmap. Met de vier
  nieuwe van 28 december telt dit dossier 22 vragen.
- De vragen in deel 1, 2 en 3 stonden al in de repo en zijn overgenomen. Namen zijn vervangen en een
  inschatting tussen haakjes bij vraag 12 is weggelaten. Deel 4 is nieuw en zo gemarkeerd.
- **Open: privacy en voorwaarden.** Die horen bij de toets (R5 op je lijst; Emby op de privacypagina
  gaat volgens App 35 mee), maar er staan nog geen vragen over op papier. Het dossier zegt dat en vraagt
  de jurist mee te kijken. Wil je er zelf vragen bij, zet ze erbij voor je verstuurt.
- **Bevestig dit zelf voor je het verstuurt.** De repo toont deze punten niet aan; ze komen van jou.
  Ze staan in de verzendtekst met "eigen opgave" erbij. Klopt er een niet, pas de zin dan aan.
  - Google Play gebruik je nu niet (situatie, punt 5). De roadmap noemt alleen je eigen downloadpagina;
    nergens staat dat Google Play geen kanaal is.
  - Naam, figuur, beelden en stem van Big P heb je zelf bedacht en gemaakt (punt 8). De enige bron is je
    eigen besluit DEC-181. Welke tools je gebruikte staat niet in de repo; vraag 15 gaat daarover.
    Schrap de halve zin over externe tools als je er geen gebruikte.
  - De repo is openbaar (punt 1). Dat is in deze ronde niet gecontroleerd.
  - De eerste release is gratis (punt 4). Dat is een werkaanname tot jij hem bevestigt.
- De tekst tutoyeert de jurist. Pas dat aan als je dat anders wilt.

---

## De situatie

Ik maak Pleya. Het is een app om je eigen films en series te kijken, op iPhone, iPad, Apple TV, Mac,
Android, Windows en Linux. Ik ben een eenmanszaak. Ik ben geen ontwikkelaar en geen
jurist. Ik geef zelf geen juridisch oordeel. Waar ik iets inschat, staat dat erbij.

Leeswijzer:

- **[nagekeken]** betekent: op 28 december 2026 in de code of de bestanden gecontroleerd.
- **[gelezen]** betekent: overgenomen uit een document, niet opnieuw gecontroleerd.
- De **repo** is de openbare plek waar de broncode staat. Paden in dit stuk zijn paden in die repo.
- Een **commit** is één vastgelegde stand van de broncode. Een **tag** is een naam bij zo'n stand. Een
  **build** is de app zoals hij uit één commit is gemaakt. Een **podspec** is een bestandje met
  gegevens over een pakket, waaronder de licentie die de maker opgeeft.

1. **Waar Pleya vandaan komt.** De code van Pleya is begonnen als kopie (fork) van Plezy, een
   opensourceproject dat onder GPL-3.0 staat. Ik breng Pleya uit onder GPL-3.0. De broncode staat in een
   openbare repo. [nagekeken: `LICENSE`, `NOTICE` regel 4 tot en met 7; dat de repo openbaar is: eigen
   opgave]
2. **Wat er van mij bij kwam.** Veel eigen code in de app, en drie losse programma's die niet uit Plezy
   komen: Pleya Server, Pleya Web en een kleine deelserver. [gelezen: de inventaris van 22 december]
3. **Wat er van anderen in zit.** De speler is gebouwd op mpv en FFmpeg, in een GPL-variant. Daarnaast
   202 Dart-pakketten, waarvan 144 in de app. Van die 144 staan er vier onder GPL-3.0 en twee onder
   MPL-2.0. [nagekeken: telling op
   `pubspec.lock`; gelezen: de bouwvlaggen van mpv en FFmpeg in de licentiefeiten]
4. **Geld.** De eerste publieke release is gratis. Dat is een werkaanname; de prijs bevestig ik zelf
   voor het indienen. Later wordt Pleya mogelijk betaald, of krijgt het een betaald deel. Er is nog geen
   aankoopcode gebouwd. [gelezen: [ANTWOORDEN](ANTWOORDEN.md#app-36), App 1 en 2]
5. **Hoe het bij mensen komt.** Via de App Store en TestFlight voor Apple. Voor Android via een eigen
   downloadpagina op mijn site, nu als testversie. Google Play gebruik ik nu niet. Windows komt na de
   eerste release.
   [nagekeken: `website/src/routes/install/+page.svelte`; gelezen: ANTWOORDEN, App 31; dat ik Google
   Play niet gebruik: eigen opgave]
6. **De server.** Pleya Server is een programma dat iemand zelf thuis draait, in een container. Er zit
   een FFmpeg uit Debian in. [nagekeken: `pleya_server/Dockerfile`]
7. **Diensten van anderen.** De app praat met Plex, Jellyfin en Emby, en met diensten als Trakt en
   TMDB. Pleya is van geen van die partijen en belooft niets namens hen. `NOTICE` zegt dat voor de
   merken die het noemt. [nagekeken: `NOTICE` regel 9 tot en met 12]
8. **Big P.** De mascotte van Pleya. Naam, figuur, beelden en stem heb ik zelf bedacht en gemaakt; bij
   een deel heb ik mogelijk externe tools gebruikt (zie vraag 15). Dat is mijn eigen opgave; de repo
   toont het niet aan. Ik wil ze buiten de GPL houden. De beelden en de stem staan sinds oktober 2026 in de openbare repo, en
   in de geschiedenis daarvan. Volgens mijn eigen besluit blijven kopieën die al onder de GPL zijn
   verspreid onder de GPL. [gelezen: DEC-181 in `docs/DECISIONS.md` en E-05 in `docs/ROADMAP.md`;
   nagekeken: `assets/branding/bigp`, `assets/audio/bigp`, `website/src/lib/assets/bigp`,
   `docs/assets/tvos-unified/src/assets/bigp`, en de datum van de eerste commit]

## Wat ik vraag

Een antwoord per vraag, zo kort als het kan. Bij elke vraag staat waarom ik het wil weten, welke
stukken erbij horen, en wat ik doe zolang er geen antwoord is. Als een vraag verkeerd gesteld is, hoor
ik dat ook graag.

Indienen bij Apple wacht op deze toets. Vraag 1 tot en met 9 gaan ook over een gratis app. Vraag 10 en
N3 gaan over later geld vragen. Wat volgens jou kan wachten, hoor ik graag.

## Deel 1: de tien vragen

Bron: [licentiefeiten van 26 december, Vragen aan de jurist](../../reports/2026-12-26-licentiefeiten.md#vragen-aan-de-jurist).
[gelezen]

### Vraag 1: GPL in de App Store, TestFlight en Google Play

Pleya is een GPL-3.0-fork van Plezy, met code van de maker van Plezy en andere bijdragers. De app bevat
ook GPL-builds van mpv en FFmpeg en vier GPL-pakketten. Past dat bij de voorwaarden van de App Store,
TestFlight en Google Play, en is daar toestemming van rechthebbenden voor nodig? Van wie?

- **Waarom:** zonder dit antwoord dien ik niet in bij Apple.
- **Stukken:** `LICENSE`, `NOTICE`, [licentiefeiten](../../reports/2026-12-26-licentiefeiten.md) punt 1
  en 2, [inventaris](../../reports/2026-12-22-licentie-inventaris.md) (Indeling en Auteurs).
- **Tot er antwoord is:** testversies gaan door zoals nu. Indienen voor de publieke release wacht.

### Vraag 2: onderdelen van Google in de Android-app

Mogen ML Kit en Cronet via Play Services, met voorwaarden van Google, in dezelfde Android-app als
GPL-3.0-code?

- **Waarom:** ML Kit leest de QR-code bij het koppelen, Cronet doet netwerkverkeer. Als het niet mag,
  haal ik ze eruit of vervang ik ze.
- **Stukken:** licentiefeiten punt 2 (Wat er verder meekomt), `android/app/build.gradle.kts`.
- **Tot er antwoord is:** ik verander niets aan Android. Het punt staat open op de checklist.

### Vraag 3: broncode van kant-en-klare onderdelen

Wat moet Pleya aanbieden als bijbehorende broncode bij kant-en-klare binaries van derden, en is een link
naar de commit van Pleya in de app genoeg?

- **Waarom:** de speleronderdelen komen als gebouwd pakket binnen. Ik wil weten wat ik daarvan zelf moet
  bewaren en aanbieden.
- **Stukken:** `lib/screens/settings/about_screen.dart` (de knop Broncode), licentiefeiten punt 2.
- **Tot er antwoord is:** de knop Broncode opent de commit van de build. Build 474 heeft een tag in de
  repo. Welke broncode van de speleronderdelen bij welke build hoort is nog niet vastgelegd.

### Vraag 4: één licentiescherm

Volstaat één licentiescherm in de app voor de vermeldingen, en welke teksten moeten daar per platform
minimaal in?

- **Waarom:** het scherm is niet compleet. Ik wil weten wat er minimaal in moet voor ik uitbreng.
- **Stukken:** `lib/screens/settings/licenses_screen.dart`, `lib/utils/native_licenses.dart`,
  `lib/utils/bundled_licenses.dart`, `assets/licenses/`, `NOTICE` regel 20 tot en met 26.
- **Tot er antwoord is:** ik vul het scherm aan waar de lijst en de versie vaststaan. `NOTICE` zegt
  wat nog ontbreekt.

### Vraag 5: lettertypen

Is de OFL-tekst als los bestand naast de lettertypen van Pleya Web genoeg? Wat geldt voor een
samengesteld lettertype als Go Noto?

- **Waarom:** de lettertypen gaan mee in de app, in Pleya Web en op de site.
- **Stukken:** `assets/fonts/`, `assets/go-noto-current-regular.ttf`, `pleya_web/static/fonts/OFL.txt`,
  `website/src/lib/assets/fonts/SOURCES.json`, licentiefeiten punt 3.
- **Tot er antwoord is:** het blijft zoals het is. De teksten staan in het licentiescherm en naast de
  bestanden.

### Vraag 6: logo's van anderen

Welke voorwaarden gelden voor de logo's van andere diensten en spelers in de app, en is de vermelding
van het CC BY-SA-icoon van Celluloid in het licentiescherm genoeg?

- **Waarom:** de app toont logo's van Plex, Jellyfin, Trakt en andere, en iconen van externe spelers.
  In de bestanden zelf staat geen licentie.
- **Stukken:** `assets/player_icons/`, `assets/rating_icons/`, de logobestanden in `assets/`,
  licentiefeiten punt 3.
- **Tot er antwoord is:** er verandert niets. De herkomst van de overige iconen is nog niet vastgelegd.

### Vraag 7: bestand en metadata spreken elkaar tegen

Welke licentie geldt als het bestand en de metadata van een pakket elkaar tegenspreken, zoals bij
`universal_gamepad`?

- **Waarom:** het licentiebestand zegt GPL-3.0, de twee podspecs zeggen MIT.
- **Stukken:** `third_party/universal_gamepad/LICENSE`,
  `third_party/universal_gamepad/ios/universal_gamepad.podspec` regel 10, en dezelfde regel in `macos/`.
- **Tot er antwoord is:** ik reken het pakket tot de GPL-3.0-pakketten, zoals het rapport doet. De
  vraag aan de maker is nog niet gesteld.

### Vraag 8: gsap op de website

Mag de website `gsap` gebruiken onder zijn eigen licentie terwijl de broncode in de GPL-repo staat?

- **Waarom:** `gsap` heeft een eigen gratis licentie, geen gangbare opensourcelicentie.
- **Stukken:** `website/package.json`, licentiefeiten punt 4.
- **Tot er antwoord is:** de site blijft zoals hij is.

### Vraag 9: de servercontainer

Wat moet er bij de servercontainer met `ffmpeg` en Debian-pakketten worden geleverd als anderen hem
krijgen?

- **Waarom:** Pleya Server is bedoeld om zelf te hosten. Dan krijgen anderen de container.
- **Stukken:** `pleya_server/Dockerfile`, `pleya_server/go.mod`, licentiefeiten punt 4, inventaris
  punt 5.
- **Tot er antwoord is:** er gaat nog niets extra mee met de container. Dat punt staat open op de
  checklist.

### Vraag 10: betaalde ontgrendeling

Past een betaalde ontgrendeling in de app (een gratis en een betaalde versie, met aankoop in de app;
E-01 en E-03 in de roadmap) bij een app onder de GPL? Wat betekent het als anderen de code zelf bouwen,
zonder te betalen?

- **Waarom:** dit bepaalt of en hoe ik er later geld voor kan vragen.
- **Stukken:** `docs/ROADMAP.md` (E-01 en E-03), ANTWOORDEN App 1 en 2.
- **Tot er antwoord is:** de eerste release is gratis, als werkaanname. Er wordt geen aankoopcode
  gebouwd.

## Deel 2: vier vragen uit de inventaris

Bron: [inventaris van 22 december, Open vragen voor een jurist](../../reports/2026-12-22-licentie-inventaris.md#open-vragen-voor-een-jurist).
[gelezen] De inventaris telt vijf vragen. De vijfde is dezelfde als vraag 1 hierboven en staat hier niet
nog een keer.

Deze vier gaan over een andere wens: delen van de code later gesloten kunnen houden. Met "de
kandidaten" bedoel ik Pleya Server, Pleya Web en de deelserver: programma's die niet uit Plezy komen.
Voor alle vier
geldt hetzelfde zolang er geen antwoord is: er verandert geen licentie en er verhuist geen code. Alles
blijft onder GPL-3.0 in de openbare repo.

### Vraag 11: wie is rechthebbende

Ben ik enige rechthebbende op de kandidaten, gegeven dat een deel met AI-hulp geschreven is?

- **Waarom:** alleen een rechthebbende kan een andere licentie kiezen.
- **Stukken:** inventaris (Indeling, Auteurs).

### Vraag 12: zijn server en app aparte werken

Maakt de koppeling via het Pleya-protocol de server en de app tot afzonderlijke werken in de zin van de
GPL?

- **Waarom:** de inventaris noemt dit de vraag waar het op aankomt.
- **Stukken:** `docs/pleya-protocol-v1.md`, inventaris (Indeling, Wat dit betekent).

### Vraag 13: overgenomen stukken

Wat betekenen de overnames uit punt 3 van de inventaris voor de kandidaten, en zijn overgenomen waarden
(kleuren, maten, een lijst veldnamen) überhaupt beschermd?

- **Waarom:** in de nieuwe programma's zitten een paar stukken die uit de app zijn overgezet.
- **Stukken:** inventaris, Aandachtspunten punt 3, met de bestanden die daar genoemd staan.

### Vraag 14: vertalen en opnieuw bouwen

Klopt de aanname dat een vertaling naar een andere taal afgeleid werk blijft, en wat is er nodig voor
een houdbare clean-room herbouw?

- **Waarom:** ik wil weten of Pleya nog onder de GPL valt als de app in een andere programmeertaal
  wordt herschreven.
- **Stukken:** inventaris (Aanleiding, Wat dit betekent).
- **Daarbij:** de roadmap sluit een herbouw van de app uit. Er wordt niets herbouwd.

## Deel 3: Big P

Bron: [E-05 in de roadmap](../../ROADMAP.md#e-05-big-p-als-eigen-werk) en DEC-181 in
`docs/DECISIONS.md`. [gelezen] De roadmap noemt vier punten voor de juridische toets. Ze staan daar als
onderwerpen, niet als vragen. Ik heb ze hier als vraag opgeschreven.

Het gaat om naam, figuur, beelden en stem. Niet om de code en de ontwerpschetsen rond Big P; die blijven
onder de GPL. [gelezen: ANTWOORDEN, App 25]

Voor alle vier geldt zolang er geen antwoord is: beelden en stem blijven in de openbare repo, `NOTICE`
blijft ongewijzigd, en er wordt niets verhuisd.

### Vraag 15: auteurschap en herkomst

Welke beelden of stemfragmenten zijn met externe tools gemaakt, wat zeggen de voorwaarden van die tools,
en wat betekent dat voor mijn recht op het resultaat?

- **Waarom:** ik kan alleen iets voorbehouden waar ik het recht op heb.
- **Stukken:** `assets/branding/bigp`, `assets/audio/bigp`, DEC-181.
- **Daarbij:** de lijst van gebruikte tools staat niet in de repo. Die lever ik zelf aan, met de
  gedateerde originelen.

### Vraag 16: bijdragen van anderen

Hebben anderen bijgedragen aan het materiaal van Big P, en wat betekent dat?

- **Waarom:** een bijdrage van een ander kan een eigen recht geven.
- **Stukken:** inventaris (Auteurs), DEC-181.

### Vraag 17: app met de beelden, bron zonder

Past een uitgeleverde app met de beelden bij GPLv3, als de broncode ze niet meer bevat?

- **Waarom:** dat is het plan: de beelden naar een besloten plek, de app haalt ze bij het bouwen
  op.
- **Stukken:** roadmap E-05 (Scope), `NOTICE`.

### Vraag 18: de beelden op de openbare website

Wat geldt voor de beelden van Big P op de openbare website?

- **Waarom:** de site toont Big P, en de broncode van de site staat in dezelfde repo.
- **Stukken:** `website/src/lib/assets/bigp`, roadmap E-05.

Merkbescherming voor naam en figuur staat ook in E-05. Dat is een eigen onderzoek en geen vraag in dit
dossier.

## Deel 4: aanvulling van 28 december

**Nieuw.** Deze vier vragen stonden nog niet in een vragenlijst. Ze komen uit het
[boekenonderzoek](BOEKEN-ONDERZOEK.md#lezers-en-licenties) en de [antwoorden](ANTWOORDEN.md) van
28 december. Er is nog niets van gebouwd.

### Vraag N1: leesbibliotheken in een GPL-app in de App Store

Pleya krijgt een lezer voor e-books. Mogen bibliotheken onder BSD, MIT en Apache-2.0 (zoals Readium,
pdf.js en `pdfrx`), onder LGPL-3.0 (zoals `flureadium`) en onder AGPL-3.0 (zoals KOReader en zijn
syncserver) mee in een app onder GPL-3.0, en mag die app daarmee in de App Store staan?

- **Waarom:** de keuze van de lezer hangt hiervan af. Wat er eenmaal in zit, haal je er niet snel uit.
- **Stukken:** [boekenonderzoek, Lezers en licenties](BOEKEN-ONDERZOEK.md#lezers-en-licenties) en de
  bronnenlijst daaronder.
- **Tot er antwoord is:** ik kies de BSD-versie waar die bestaat. Code onder AGPL neem ik niet over,
  niet in de server en niet in de apps. Van de andere servers bekijk ik alleen hoe ze werken; hun code
  neem ik niet over. Beveiligde boeken ontsleutelt Pleya niet.

### Vraag N2: gegevensbronnen voor boeken

Onder welke voorwaarden mag Pleya boekgegevens ophalen bij Open Library, Google Books, ComicVine,
Hardcover en Audible, en wat verandert daaraan als de app betaald wordt?

- **Waarom:** volgens het onderzoek sluit Google Books een betaalde app uit zonder aparte afspraak, en
  staat ComicVine alleen niet-commercieel gebruik toe. De datalicentie van Open Library en de
  voorwaarden van Hardcover en Audible zijn niet uit eerste hand gelezen.
- **Stukken:** [boekenonderzoek, Externe bronnen en hun voorwaarden](BOEKEN-ONDERZOEK.md), met de
  bronnen 48, 50, 51 en 54 in de bronnenlijst; ANTWOORDEN, Boek 11.
- **Tot er antwoord is:** geen boekgegevens van internet. De gegevens uit het bestand zelf zijn genoeg
  om te beginnen. Geen Google Books en geen ComicVine.

### Vraag N3: eerst gratis, later betaald

De eerste release is gratis, als werkaanname. Wat betekent het voor een app onder GPL-3.0 als ik hem later betaald maak?
Wat verandert er dan voor de bibliotheken en gegevensbronnen uit N1 en N2, en voor de mensen die de
gratis versie al hebben?

- **Waarom:** vraag 10 gaat over de betaalde ontgrendeling zelf. Deze vraag gaat over de overstap, en
  over wat ik nu al moet vermijden om die overstap niet dicht te zetten.
- **Stukken:** ANTWOORDEN App 1 en 2, `docs/ROADMAP.md` (E-01, E-03), boekenonderzoek.
- **Tot er antwoord is:** hetzelfde als bij vraag 10. Ik neem niets op waarvan de voorwaarden een
  betaalde app uitsluiten.

### Vraag N4: MPL-2.0, Python-2.0 en LGPL-3.0

Over deze licenties was nog geen vraag gesteld. In de app zitten twee pakketten onder MPL-2.0 (`dbus`
en `nm`, alleen voor Linux). In het gereedschap waarmee Pleya Web wordt getest en gebouwd zitten 14
pakketten onder MPL-2.0 en één onder Python-2.0. Bij het bouwen van de website doen 14 varianten van
`sharp` mee onder LGPL-3.0. Vraagt een van deze licenties iets van mij, in de app, in wat ik uitlever of
in de repo?

- **Waarom:** ze staan in de telling, maar in geen enkele vraag.
- **Stukken:** [licentiefeiten](../../reports/2026-12-26-licentiefeiten.md) punt 1 en 4, `pubspec.lock`,
  `pleya_web/bun.lock`, `website/bun.lock`.
- **Tot er antwoord is:** er verandert niets.

## Wat er niet in staat

- **Privacy en voorwaarden.** Die horen bij deze toets, maar hierover heb ik nog geen vragen op
  papier. De privacyverklaring staat in bijlage 10; Emby komt daar nog bij. Voorwaarden voor gebruikers
  heb ik nog niet. Wil je meekijken of daar vragen over nodig zijn?
- **Geen oordeel over de afhankelijkheden.** De tellingen in bijlage 2 zeggen wat er in zit, niet of het
  mag.
- **Niet nagekeken in een gebouwde app.** Er is geen uitgeleverd pakket geopend. Wat niet kon worden
  vastgesteld staat in de licentiefeiten onder Niet vastgesteld.

## Bijlagen

Alle paden zijn paden in de openbare repo.

1. `LICENSE` en `NOTICE`.
2. [Licentiefeiten van 26 december](../../reports/2026-12-26-licentiefeiten.md): pakketten, meegebouwde
   bibliotheken, lettertypen, beelden, de checklist en de stand van 28 december.
3. [Licentie-inventaris van 22 december](../../reports/2026-12-22-licentie-inventaris.md): wat van Plezy
   komt en wat niet.
4. [Boekenonderzoek](BOEKEN-ONDERZOEK.md): lezers, licenties en gegevensbronnen.

   De uitleg over wat een licentie betekent in bijlage 3 en 4 is een eigen inschatting, niet getoetst.
5. [Antwoorden van 28 december](ANTWOORDEN.md): App 1, 2, 3 en 25, Boek 5 en 11.
6. `docs/ROADMAP.md`: E-01 tot en met E-05.
7. `docs/DECISIONS.md`: DEC-181 over Big P.
8. De licentieteksten die de app toont: `assets/licenses/` en `lib/utils/bundled_licenses.dart`.
9. De vastgelegde versies: `pubspec.lock`, `pleya_server/go.mod`, `pleya_web/bun.lock`,
   `website/bun.lock`, `third_party/upstream.json`.
10. De privacypagina: `website/src/routes/privacy/+page.svelte`.

## Verzonden

| | |
| --- | --- |
| Verzonden op | |
| Antwoord binnen op | |
