# Plan: Pleya afmaken

Datum: 21 december 2026. Status: voorstel, bekrachtigd door Michel bij de merge van deze PR.
Dit plan legt een volgorde voor over de bestaande werkpakketten in `docs/ROADMAP.md`. Het maakt
geen nieuw werkpakket en geen tweede statusadministratie: de registers blijven de status dragen.

## Keuzes van Michel (21 december 2026)

1. **Eindpunt:** alles wat nu in de roadmap open staat, ook e-books, audiobooks en de uitbreidingen.
2. **App eerst, server daarna:** de eerste publieke release is de app met Plex, Jellyfin en lokaal.
   Pleya Server/Web loopt door en blokkeert die release niet.
3. **Drie stromen tegelijk:** app, server/web, en regie (documentatie, besluiten, bewijsprompts,
   commercieel), zolang ze geen bestanden delen. Dat wijzigt de WIP-regel in de roadmap (stap 0).
4. **Eén grote acceptatieronde** op toestellen en NAS aan het eind van de codefase, niet per PR.

## Waar we staan

Bron: inventaris van `origin/main` op 21 december (roadmap, registers). Getallen zijn tellingen op
vrije tekst en dus bij benadering.

- De roadmap loopt achter op main. Ongeveer twintig rijen zeggen nog "in review" of "op branch" terwijl
  de PR gemerged is (onder meer BP-03c, BP-11c tot BP-11p, A-06c, A-24b/c, A-25).
- Het meeste open werk is geen code maar bewijs. De tvOS-correctieronde heeft 153 open rijen,
  waarvan 116 alleen op hardware open staan. iCloud-sync: 16 van 21 open, 15 op hardware.
- Echte code is over in: A-03, A-04, A-09, A-21 (Requests), zeven open iOS-schermen (10, 11, 12,
  13, 16, 17, 20), A-11/A-12 (speler, uitgesteld), BP-07 (Trakt), BP-08b, BP-11i, de server
  (masterlijst: 39 bezig, 34 open) en alles in D (boeken, audiobooks), E (commercieel) en F.
- Twee blokkers staan al maanden: PLR6 (Menu sluit het spelerpaneel niet, sinds 6 september) en
  P7, de PS-5-hardwareronde (OVERDUE sinds 25 september, blokkeert elke indiening bij App Review).

## Stap 0: regie rechtzetten (stroom Regie, alleen documentatie)

Eén docs-PR met onafhankelijke review, voordat er nieuwe code start.

- Roadmaprijen gelijk trekken met main: elke rij die "in review" of "op branch" zegt krijgt zijn PR
  en mergecommit; wat op hardware open staat blijft open.
- WIP-regel aanpassen naar drie stromen (keuze 3), met de voorwaarde "geen gedeelde bestanden".
- REG-01 (dekkingskaart per venster), REG-02 en REG-03 herijken; `STATUS.md` (laatst 11 oktober)
  en `docs/RELEASES.md` (build 471 ontbreekt) bijwerken.
- De elf ongenummerde besluiten plus "Plex blijft" een DEC-nummer geven.
- Roadmap noemt daarna expliciet de primaire stroom en de fase.

## Besluiten die Michel in één keer kan nemen

Deze houden nu werk tegen. Per punt levert stroom Regie een voorstel met een aanbeveling.

| Punt | Vraag |
| --- | --- |
| A-16 | Activiteit ACT1: bouwen, uitstellen of schrappen |
| A-20 | Familie 10 "Probleem melden" (open sinds 9 november) |
| A-23b | Tekst van de wisselstaat bij Fly |
| #720 | Veertien ontwerpkeuzes voor de zwakste iOS- en tvOS-schermen |
| #729 | Zijbalk van Pleya Web: over de inhoud heen of inhoud opschuiven |
| BP-07 | Trakt-punten 1 tot 4 en de vraag of de login zichtbaar wordt |
| Big P | Bevestigkaart (afwijking van 10 oktober) |
| C-05 | Protocolvensters: castfoto's, X6, avatar (S7.2); off-site back-up (S25.7) |
| C-07 | LAN first: B2 en B4 tot B8 |
| D-03, D-04 | Routes muziek en boeken; scope audiobooks |
| E-01 | Free en Pro, prijs |
| A-18a | Welk document de macOS-acceptatielijst draagt |

## Fase 1: correctheid (ongeveer bundel 1)

- **App:** A-03 (snelkiezer bewaart selectie), A-04 (verborgen Plex-bibliotheek op TV), A-09 (login,
  profiel, pincode, eerst herijken). Daarna de speler heropenen: PLR6 en RESUME-PLAY1 uit A-11/A-12.
  Beide hebben eerst een reproductie nodig; daarvoor bestaat de skill `tvos-remote-input` en een
  private tvOS-build. Zonder reproductie geen fix.
- **Server/web:** het plan van vanochtend afmaken (golf 2: MCP G1, attributie in de app, lijsten
  delen in de app, journey 9, securitymatrix K.2). #728 en #729 mergen.
- **Regie:** stap 0, de besluitenlijst, en de prompt voor NAS-bewijs van wat al gebouwd is.

## Fase 2: het resterende UI-werk (bundels 2 en 3)

- **App:** A-21 Requests afbouwen (rollen, Regiekamer, C4/C5); de zeven open en vier lopende
  iOS-schermen; A-06, A-08 en A-17 (iPad liggend, desktop); de gekozen schermen uit #720; Fly
  (A-23 tot A-23e) waar code ontbreekt; BP-07, BP-08b en het vervolg van BP-11i.
- **Server/web:** de open masterlijstregels die geen venster vragen, dan C-07 LAN first (na de
  besluiten en de NAS-metingen uit fase 0 van het LAN first-plan), dan S21 realtime.
- **Regie:** E-02 (licenties), E-04 (site, screenshots), E-05 (juridische toets, NOTICE, merk) en de
  opzet van de acceptatieronde: één checklist per toestel, opgebouwd uit de registers.

## Fase 3: de grote acceptatieronde (keuze 4)

Eén ronde, voorbereid als één lokale prompt en één checklist per toestel.

- **Build en NAS:** één TestFlight-build voor iOS, tvOS en macOS; server op test en daarna productie;
  `chain-smoke.sh`, back-up en herstel.
- **Toestellen:** A-22 (iPhone, iPad, Apple TV), A-18a (Mac), P7 (PS-5-ronde), de 116 hardware-open
  rijen van de tvOS-correctieronde, iCloud-sync, Fly met twee toestellen, Pleya Share, push.
- **Model:** de live evalruns voor Big P (BP-11a tot BP-11n) op de huidige set.
- **Daarna één fixronde** met een scoped herbewijs van alleen wat faalde, en dan pas de registers op
  gereed.

Eerlijk over het risico van deze keuze: fouten die alleen op een toestel zichtbaar zijn komen pas
hier boven water, en bij 116 open tv-rijen zal de fixronde niet klein zijn. Tegenwicht zonder de
keuze te verlaten: na elke bundel zet een private tvOS-build de stand op de Apple TV, zodat grove
fouten opvallen bij gewoon gebruik. Dat is geen acceptatie en vraagt geen checklist.

## Fase 4: release van de app

- Releasegate uit `docs/unified-2026-closure.md` (21 van 21 iOS-schermen, tvOS-ronde, analyze, suite,
  goldens), QR-smoketest op hardware, versierecord volgens `docs/TESTFLIGHT.md`.
- E-01 en E-03 (aankoop en herstel) gebouwd en bewezen in de sandbox; privacylabels in App Store
  Connect; de oude App Review-reactie uit `STATUS.md` nagaan.
- Exact de geaccepteerde SHA indienen (A-18). Trakt-login blijft uit tot BP-07 dicht is.

## Fase 5: server en uitbreidingen

- **Pleya Server/Web af:** de rest van de masterlijst met een eigen, kleinere acceptatieronde, en
  de eerste publieke serverrelease.
- **Boeken:** D-01 en D-02 (branchmanifest, herijking), server S3, S6, S9, S12, webreader.
- **Audiobooks:** D-04 (spec), D-05 (ontwerp), D-06 (bouw).
- **Later:** F-01 (Apple Intelligence), F-02, PS-12 alleen als Michel hem vrijgeeft.

## Werkwijze

- Cloudsessies bouwen tot een groene PR met gerichte tests en een negatieve controle per fix. Een
  lokale sessie op de Mac doet builds, NAS en toestellen, met één prompt per bundel.
- Reviews per bundel volgens AGENTS.md; security-branches houden hun eigen adversariële review.
- Geen protocolwijziging zonder venster van Michel. Tests raken geen echte data, de NAS alleen via
  de testinstance.

## Klaar is

Elk werkpakket in de roadmap is gereed met het bewijs dat zijn register eist, of heeft een benoemd
besluit (uitgesteld of geschrapt) met datum. De app staat publiek in de App Store; Pleya Server/Web
heeft zijn eigen release; boeken en audiobooks zijn gebouwd of bewust geparkeerd.

## Wat dit plan niet weet

- Of de gemergde PR's de restpunten van hun roadmaprij echt dichten; stap 0 zoekt dat per rij uit.
- Of de blockers in `STATUS.md` van augustus en september nog gelden.
- Hoe groot A-09 is; de rij vraagt eerst een herijking.
- Doorlooptijd: die hangt vooral af van de toestelrondes en de besluiten, niet van de code.
