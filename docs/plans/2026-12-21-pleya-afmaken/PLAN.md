# Plan: Pleya afmaken

> **Aangevuld op 28 december 2026** door het [plan voor alles wat open staat](../2026-12-28-alles-open/PLAN.md).
> Dat plan geeft de werkvolgorde per bundel en de [antwoorden](../2026-12-28-alles-open/ANTWOORDEN.md) op de open vragen.

Datum: 21 december 2026. Status: voorstel van een volgorde.

**`docs/ROADMAP.md` blijft de autoriteit.** Tot stap 0 gemerged is gelden de roadmap en haar
WIP-regel ongewijzigd. Dit plan wijzigt zelf geen volgorde, prioriteit of status; het beschrijft
wat de roadmapdiff van stap 0 moet bevatten en hoe het werk daarna loopt. De registers blijven
de status dragen. Het plan maakt zelf geen nieuw werkpakket; A-26 is op 22 december met een eigen
roadmapdiff toegevoegd.

## Keuzes van Michel (21 december 2026)

1. **Eindpunt:** alles wat nu in de roadmap open staat, ook e-books, audiobooks en de uitbreidingen.
2. **App eerst, server daarna:** de eerste publieke release is de app met Plex, Jellyfin en lokaal.
   Het afbouwen van Pleya Server/Web houdt die release niet op. Uitzondering: de hardwareronde P7
   (S15.6) blokkeert de publieke clientrelease wel en hoort dus in fase 3, niet in fase 5.
3. **Drie stromen tegelijk:** app, server/web, en regie (documentatie, besluiten, bewijsprompts,
   commercieel), zolang ze geen bestanden delen. Dit is een voorgestelde roadmapwijziging (stap 0).
4. **Eén grote acceptatieronde** op toestellen en NAS aan het eind van de codefase, niet per PR.
   Dit bundelt alleen het toestelbewijs. Pleya Verify en visueel bewijs per UI-branch blijven
   verplicht volgens AGENTS.md, en bewijs dat ontbreekt wordt per PR exact benoemd.

## Waar we staan

Bron: inventaris van `origin/main` op 21 december. Getallen zijn tellingen op vrije statustekst
en dus bij benadering.

- De roadmap loopt achter op main. Ongeveer twintig rijen zeggen nog "in review" of "op branch"
  terwijl de PR gemerged is (onder meer BP-03c, BP-11c tot BP-11p, A-06c, A-24b/c, A-25).
- Het meeste open werk is bewijs, geen code. In `docs/tvos-fysieke-correctieronde.md` heeft de
  hoofdtabel ongeveer 153 open rijen, waarvan ongeveer 116 alleen op hardware; de latere tabellen
  (vanaf UX23) tellen er ruwweg 110 open bij, waarvan ongeveer 85 op hardware. Samen dus rond de
  200 tv-rijen voor de toestelronde. iCloud-sync: 16 van 20 open, 15 op hardware. A-22 noemt
  daarnaast nog andere registers.
- Echte code is over in: A-03, A-04, A-09, A-21 (Requests), zeven open iOS-schermen (10, 11, 12,
  13, 16, 17, 20), A-11/A-12 (speler, uitgesteld), BP-07 (Trakt), BP-08b, BP-11i, de server
  (masterlijst: 39 bezig, 34 open) en alles in D (boeken, audiobooks), E (commercieel) en F.
- Twee blokkers staan al maanden:
  - PLR6: Menu sluit het spelerpaneel niet (Michel, 6 september, build 264).
  - P7, de PS-5-hardwareronde: OVERDUE sinds 25 september. Hij blokkeert de publieke clientrelease,
    elke indiening bij App Review of Beta App Review met PS-5- of PS-9-gedrag, en de eerste
    publieke serverrelease (`docs/PLEYA-SERVER-MASTERLIST.md`, regel P7).

## Stap 0: regie rechtzetten (alleen documentatie, vóór alle nieuwe code)

Eén docs-PR met een expliciete roadmapdiff en onafhankelijke review. Er start geen nieuwe
implementatiestroom uit dit plan voordat deze PR gemerged is. Wat al loopt onder de huidige
roadmap (#728, #729) gaat door onder de huidige roadmapregels.

De roadmapdiff bevat deze volgordewijzigingen, elk als roadmap deviation met Michels akkoord:

1. **WIP-regel:** van één hoofdstroom plus één nevenstroom naar drie stromen (app, server/web,
   regie) zonder gedeelde bestanden. De passage bij C-07 (de bouw van fase 1 neemt de parallelle
   plek, Michel legt dat bij de start vast, fasen 1 tot 3 zijn security-branches) wordt daarop
   aangepast.
2. **A-11/A-12 heropenen** voor PLR6 en RESUME-PLAY1. Dat pakket is op 9 oktober door Michel
   uitgesteld; alleen de roadmapdiff kan het terugzetten.
3. **A-21** is nu de eerstvolgende primaire stroom en schuift in dit plan achter de
   correctheidspakketten. De roadmap noemt daarna expliciet de primaire stroom en de fase.

Verder in dezelfde PR:

- Roadmaprijen gelijk trekken met main: elke rij die "in review" of "op branch" zegt krijgt zijn PR
  en mergecommit; wat op hardware open staat blijft open.
- REG-01 (dekkingskaart per venster, ook Android, Android TV, Windows en Linux), REG-02 en REG-03
  herijken; C-06/S26 een rij of een besluit geven; `STATUS.md` (laatst 11 oktober) en
  `docs/RELEASES.md` (build 471 ontbreekt) bijwerken.
- De elf ongenummerde besluiten plus "Plex blijft" een DEC-nummer geven.
- Het serverplan van 21 december in de repo zetten (`docs/plans/2026-12-21-server-afmaken/`), zodat
  fase 1 ernaar kan verwijzen. De restlijst staat al in `docs/qa/2026-12-21-server-restlijst.md`.

## Besluiten die werk tegenhielden

Michel delegeerde deze besluiten op 21 december 2026 ([mandaatbesluit](../../DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden)); E-01 blijft van hem, en bij B2 en S25.7 gaat een deel naar hem (over X6 besliste hij op 25 december), zie [`VOOR-MICHEL.md`](VOOR-MICHEL.md). Per punt staan vraag, opties, kosten, aanbeveling en uitkomst in
[`BESLUITEN.md`](BESLUITEN.md).

| Punt | Vraag |
| --- | --- |
| A-16 | Activiteit ACT1: bouwen, uitstellen of schrappen |
| A-20 | Familie 10 "Probleem melden" (open sinds 9 november) |
| A-23b | Tekst van de wisselstaat bij Fly |
| #720 | Veertien ontwerpkeuzes voor de zwakste iOS- en tvOS-schermen |
| #729 | Zijbalk van Pleya Web: over de inhoud heen of inhoud opschuiven |
| BP-07 | Trakt-punten 1 tot 4 en de vraag of de login zichtbaar wordt |
| Big P | Bevestigkaart (afwijking van 10 oktober) |
| C-05 | Protocolvensters: castfoto's, X6, avatar (S7.2), realtime (venster 7 deel 1, voor S21); off-site back-up (S25.7) |
| C-04 | Loudness D5: eigen venster na bewezen D1 tot D4 |
| C-07 | LAN first: B2 en B4 tot B8 |
| C-06 | S26 (delen): een rij in de roadmap of de reservering laten vervallen |
| D-03, D-04 | Routes muziek en boeken; scope audiobooks |
| E-01 | Free en Pro, prijs |
| A-18a | Welk document de macOS-acceptatielijst draagt |

## Fase 1: correctheid

- **App:** A-02 (rechten, geleende verbindingen en profielen, P0: bewijs afronden en het
  rechtenrisico inhoudelijk vergelijken), A-03, A-04, A-09 (eerst herijken). Daarna de speler:
  - PLR6: begin met de goedkoopste proef. PLR13 (gefixt in #439, hardware open) geeft hetzelfde
    symptoom en kan PLR6 verklaren: paneel open, Intro overslaan verschijnt, Menu, op de huidige
    build. Pas als PLR6 daarna nog optreedt volgt het onderzoek met de skill `tvos-remote-input`.
  - RESUME-PLAY1: geen fix zonder reproductie.
- **Server/web:** het resterende bouwwerk uit `docs/qa/2026-12-21-server-restlijst.md`: MCP G1
  (S16.3), attributie in de app (S22.7), lijsten delen in de app (S19.4), journey 9 (S18.6) en
  securitymatrix K.2 (S15.3). #728 en #729 zijn op 21 december gemerged.
- **Regie:** de besluitenlijst, en de prompt voor NAS-bewijs van wat al gebouwd is.

Toegevoegd op 22 december 2026 in opdracht van Michel: **A-26, de koppelingen** (Plex, Jellyfin, Emby,
Trakt en de andere diensten). De afleveringskoppeling en de geneste collecties lopen naast A-02,
de rest komt vóór fase 2; zie
[KOPPELINGEN.md](KOPPELINGEN.md).

## Fase 2: het resterende bouwwerk

- **App:**
  - A-21 Requests afbouwen (rollen, Regiekamer, C4/C5).
  - De zeven open en vier lopende iOS-schermen; A-06, A-08 en A-17 (iPad liggend, desktop);
    de gekozen schermen uit #720.
  - Fly (A-23 tot A-23e) waar code ontbreekt; BP-07, BP-08b en het vervolg van BP-11i.
  - **E-03 aankoop en herstel, met entitlement, verloop, intrekking en offline gedrag.** Dit hoort
    vóór de acceptatieronde, zodat de ingediende SHA de geaccepteerde is. Betalingen zijn een
    security-branch met een eigen adversariële review. Voorwaarde: besluit E-01.
- **Server/web:** de open masterlijstregels die geen venster vragen; dan C-07 LAN first (na de
  besluiten en de NAS-metingen uit fase 0 van het LAN first-plan, als security-branches); S21
  realtime na zijn venster; C-03 en C-04 volgens de masterlijst.
- **Regie:** E-02 (publicatie, licenties, accountcheck) en van E-05 alleen het papieren deel
  (juridische toets, `NOTICE`, merk). De opzet van de acceptatieronde: één checklist per toestel,
  opgebouwd uit alle registers die A-22 noemt, niet uit dit plan.

De buildwijziging van E-05 (beelden en stem naar een private repo, placeholder in de build) raakt
`pubspec.yaml`, de laadcode, CI en de releaselanes. Die gaat volgens de roadmap niet in een lopende
releasebundel en is werk voor de app-stroom, niet voor Regie. Hij landt tussen twee bundels in en
vóór de build van fase 3, zodat de geaccepteerde SHA hem al bevat; lukt dat niet, dan bewust pas
na de release.

## Fase 3: de grote acceptatieronde (keuze 4)

Eén ronde, voorbereid als één lokale prompt en één checklist per toestel. Wat Michel zelf doet staat in de
[toestelronde](TOESTELRONDE.md).

- **Build en NAS:** één TestFlight-build voor iOS, tvOS en macOS; server op test en daarna
  productie; `pleya_server/scripts/chain-smoke.sh`, back-up en herstel.
- **Echte servers en accounts** (Phase 3 van de roadmap): A-05, A-07, A-10, A-13, A-14 (iCloud),
  A-15 (aanbevelingen, Tautulli), met Plex, Jellyfin en Pleya Server naast elkaar waar de rij dat
  vraagt.
- **Toestellen:** A-22 (iPhone, iPad, Apple TV), A-18a (Mac), P7 (PS-5-ronde), alle hardware-open
  rijen van de tvOS-correctieronde (hoofdtabel en latere tabellen), HOME-R1, BP-03c, BP-09, Fly met
  twee toestellen, Pleya Share, push, en de aankoopflow in de sandbox.
- **Model:** de live evalruns voor Big P op de huidige set.
- **Daarna één fixronde** met een scoped herbewijs van alleen wat faalde, en dan pas de registers op
  gereed.

Eerlijk over het risico van deze keuze: fouten die alleen op een toestel zichtbaar zijn komen pas
hier boven water, en bij rond de 200 open tv-rijen zal de fixronde niet klein zijn. Tegenwicht
zonder de keuze te verlaten: na elke bundel komt de stand via een TestFlight-build op de Apple TV,
zodat grove fouten opvallen bij gewoon gebruik. Dat is geen acceptatie. Tot 24 december 2026 stond
hier een private tvOS-build; die is vervallen
([besluit](../../DECISIONS.md#dec-xxx-altijd-testflight-en-ronde-zonder-michel)).

## Fase 4: release van de app

- Releasegate uit `docs/unified-2026-closure.md` (21 van 21 iOS-schermen, tvOS-ronde, analyze, suite,
  goldens), QR-smoketest op hardware, versierecord volgens `docs/TESTFLIGHT.md`.
- Privacylabels in App Store Connect; het oude App Review-antwoord uit `STATUS.md` nagaan.
- Exact de in fase 3 geaccepteerde SHA indienen (A-18). Trakt-login blijft uit tot BP-07 dicht is.
- E-04 (site, screenshots, storetekst) als laatste, passend bij de build die echt uit is.

## Fase 5: server en uitbreidingen

- **Pleya Server/Web af:** de rest van de masterlijst met een eigen, kleinere acceptatieronde, en
  de eerste publieke serverrelease. C-06/S26 (delen) volgens het besluit uit stap 0, afgestemd
  met C-07.
- **Boeken:** D-01 en D-02 (branchmanifest, herijking), server S3, S6, S9, S12, webreader.
- **Audiobooks:** D-04 (spec), D-05 (ontwerp), D-06 (bouw).
- **Later:** F-01 (Apple Intelligence), F-02, PS-12 alleen als Michel hem vrijgeeft, en de
  platforms uit de dekkingskaart die geen releasedoel zijn.

## Werkwijze

- Cloudsessies bouwen tot een groene PR volgens AGENTS.md: gerichte tests, een negatieve controle
  per fix, `scripts/ci_checks.sh`, en voor UI Pleya Verify met beoordeelde schermbeelden. Een
  lokale sessie op de Mac doet builds, NAS en toestellen, met één prompt per bundel.
- Reviews per bundel volgens AGENTS.md; security-branches houden hun eigen adversariële review.
- Geen protocolwijziging zonder open venster (door Michel, of volgens het mandaatbesluit). Voor wat tests en tooling mogen raken geldt
  AGENTS.md (Always retain) ongewijzigd.

### Aanvulling, 22 december 2026

Na een terugblik op de sessie van 21 en 22 december zei Michel "Is goed" op vier punten. Die staan
hieronder onder "Akkoord van Michel". Wat onder "Uitwerking van de regie" staat is de invulling
daarvan; Michel heeft die niet apart gezien en kan haar terugdraaien. AGENTS.md blijft boven dit
plan staan.

**Akkoord van Michel**

1. Fouten die al bestonden gaan naar een lijst voor na de release, tenzij hij er last van heeft.
2. Eerst de open PR's dicht, daarna nieuw werk.
3. Pas melden als de review binnen is.
4. Alle open vragen in [VOOR-MICHEL.md](VOOR-MICHEL.md).

**Uitwerking van de regie**

- **Bij punt 1.** Het gaat alleen om bevindingen buiten de diff van de branch: code die de branch
  niet wijzigt en niet erger maakt. Voor alles binnen de diff geldt "Fix and close" uit AGENTS.md
  ongewijzigd. Een bevinding buiten de diff wordt toch nu opgelost als Michel er last van heeft of
  erom vroeg, als zij security, safety, data-integriteit of een projectinvariant raakt, als zij
  een releasegate of een open roadmap-werkpakket blokkeert, of als de branch in zijn besluit of
  changelog belooft dat de fout weg is. De rest krijgt een regel "na release" in het register van
  zijn domein; heeft het domein geen register, dan in
  [`docs/unified-2026-closure.md`](../../unified-2026-closure.md).
- **Bij punt 2.** Een stroom begint geen nieuwe bouwbranch zolang die stroom zelf een PR heeft die
  op een fixronde of review wacht. Dat is de WIP-regel uit de roadmap (Roadmap rules), niet een
  nieuwe grens; het maximum blijft drie stromen.
- **Bij punt 3.** Wat een bouwer over zijn eigen werk zegt heet tegenover Michel "gebouwd, nog niet
  nagekeken" tot een onafhankelijke review het bevestigt. Per bundel krijgt hij één verslag.
- **Opdrachten aan bouwers** noemen vooraf de lastige gevallen die de reviewer zal proberen. De
  testomvang blijft die van AGENTS.md: gerichte tests, en breder zodra de wijziging gedeelde code
  raakt of gerichte tests breekt.

**Vaste afspraak (Michel, 22 december 2026).** Mist Pleya Server gegevens die Plex of Jellyfin
wel aan de app leveren, dan wordt de server uitgebreid. Een omweg in de app is hooguit een
terugval voor een oudere server.
Het totaalplan daarvoor staat in het
[plan server-pariteit](../2026-12-22-server-pariteit/PLAN.md) (roadmap C-08).

## Klaar is

Elk werkpakket in de roadmap is gereed met het bewijs dat zijn register eist, of heeft een benoemd
besluit (uitgesteld of geschrapt) met datum. De app staat publiek in de App Store; Pleya Server/Web
heeft zijn eigen release; boeken en audiobooks zijn gebouwd of bewust geparkeerd.

## Wat dit plan niet weet

- Of de gemergde PR's de restpunten van hun roadmaprij echt dichten; stap 0 zoekt dat per rij uit.
- Of de blockers in `STATUS.md` van augustus en september nog gelden.
- Hoe groot A-09 is; de rij vraagt eerst een herijking.
- De tv-tellingen zijn schattingen op vrije tekst; de checklist van fase 3 telt opnieuw.
- Doorlooptijd: die hangt vooral af van de toestelrondes en de besluiten, niet van de code.
