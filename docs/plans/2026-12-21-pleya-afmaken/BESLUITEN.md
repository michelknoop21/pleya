# Besluiten die werk tegenhouden

Datum: 21 december 2026. Bij het [plan Pleya afmaken](PLAN.md). Status: besloten op
21 december 2026. Michel delegeerde deze besluiten met zijn antwoord "Mijn aanbeveling geldt"
([mandaatbesluit](../../DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden)): per punt geldt de
aanbeveling, zoals uitgewerkt in de regel "Besloten". Uitzonderingen: punt 13 (E-01) blijft van
Michel, en bij punt 8 (X6, bestemming van S25.7) en punt 10 (B2) gaat een deel naar hem. Michel kan elk besluit terugdraaien. Waar een besluit een roadmaprij of register
raakt, volgt die wijziging in de PR die het werk oppakt, met de gewone review.

Per punt: de vraag, de opties, wat elke optie kost en een aanbeveling. "Kost" gaat over werk en
over wat er blijft liggen, niet over geld, behalve bij E-01.

## 1. A-16, activiteit ACT1

- **Vraag:** bouwen, uitstellen of schrappen. De rij zegt alleen "Besluit nodig"; roadmap Phase 1
  staat bouwen alleen toe met correcte autorisatiesemantiek of een protocolgetrouwe testidentiteit.
- **Opties:** (a) bouwen in fase 2; (b) uitstellen tot na de app-release; (c) schrappen.
- **Kost:** (a) een eigen ontwerp- en rechtenronde, mogelijk een protocolvenster; (b) niets nu,
  de rij blijft open; (c) niets, de rij sluit met datum.
- **Aanbeveling:** (b). A-25 levert op tvOS al de activiteit van het huishouden op Pleya Server;
  eerst zien of dat de behoefte dekt.
- **Besloten (21 december 2026, gedelegeerd door Michel):** (b) uitstellen tot na de app-release. De rij blijft open.

## 2. A-20, familie 10 "Probleem melden"

- **Vraag:** hoort `POST /issue` vanaf titelpagina en speler bij Requests (open sinds 9 november)?
- **Opties:** (a) ja, als roadmapafwijking binnen A-21; (b) later, na A-21; (c) nee.
- **Kost:** (a) nieuwe scope in fase 2 plus mockups uit de voorstelset; (b) A-21 kan zonder
  afsluiten; (c) niets.
- **Aanbeveling:** (b). A-21 schuift al achter de correctheidspakketten; nieuwe scope erbij
  verlengt het pakket dat nu het langst open staat.
- **Besloten (21 december 2026, gedelegeerd door Michel):** (b) later, na A-21. Familie 10 komt niet in A-21.

## 3. A-23b, tekst van de wisselstaat bij Fly

- **Vraag:** volstaat de tekstvariant van 45-c zonder eigen mockup voor de profielwissel op de
  iPhone?
- **Opties:** (a) ja; (b) eerst een mockup.
- **Kost:** (a) niets; (b) één beeld in de UI-ontwerpronde vóór de acceptatieronde.
- **Aanbeveling:** (a), en de tekst meenemen in de toestelronde van fase 3.
- **Besloten (21 december 2026, gedelegeerd door Michel):** (a) de tekstvariant volstaat; de tekst gaat mee in de toestelronde van fase 3.

## 4. #720, veertien ontwerpkeuzes voor iOS en tvOS

- **Vraag:** welke van de veertien voorstellen (galerij bij de PR) worden gebouwd.
- **Opties:** per keuze ja, nee of later.
- **Kost:** elke ja is UI-werk in fase 2 met Pleya Verify en visueel bewijs; samen het grootste
  ontwerpblok van het plan.
- **Aanbeveling:** eerst de keuzes die een bestaand register-item oplossen, de rest na de
  release. Geen nieuwe navigatie vóór de acceptatieronde.
- **Besloten (21 december 2026, gedelegeerd door Michel):** per keuze de aanbeveling uit het plan bij #720. Keuzes die een bestaand register-item oplossen of bijdragen aan een open register-item dat fase 2 al bouwt (alleen keuze 5) worden in fase 2 gebouwd; de rest na de release. De navigatievarianten worden vóór de acceptatieronde niet gebouwd. De uitkomst per keuze, met fase 2 of na de release, staat in de [README van de galerij](../../assets/ui-herziening-2026-12/README.md#keuzes-en-uitkomst): fase 2 zijn keuze 3 (actielabels filmdetail), 5 (één sporensheet in de iPhone-speler) en 10 (vier knoppen op tvOS-detail, TVUX-22); bij beide navigatiekeuzes blijft A.

## 5. #729, zijbalk van Pleya Web

- **Vraag:** ligt de uitgeklapte zijbalk over de inhoud heen (zoals goedgekeurd op 4 november) of
  schuift de inhoud opzij?
- **Opties:** (a) over de inhoud, zoals nu gebouwd; (b) inhoud schuift mee.
- **Kost:** (a) niets; (b) een layoutwijziging in `+layout.svelte` en nieuw bewijs op drie
  breedtes.
- **Aanbeveling:** (a). Het is goedgekeurd, gebouwd en gemeten.
- **Besloten (21 december 2026, gedelegeerd door Michel):** (a) de zijbalk blijft over de inhoud liggen, zoals gebouwd.

## 6. BP-07, Trakt

- **Vraag:** wanneer wordt de Trakt-login zichtbaar? Open zijn vier punten onder "BP-07
  afronding" in de roadmap: een refresh na de volle 7 dagen en een 429 meten, een accountcheck
  op een toestel, het privacylabel in App Store Connect, en de toestemmingsvraag met de
  afstandsbediening.
- **Opties:** (a) de vier punten in de acceptatieronde, login aan bij de release; (b) login uit
  in de eerste release.
- **Kost:** (a) punt 1 vraagt een week doorlooptijd, punt 3 handwerk in App Store Connect;
  (b) niets, de functie wacht.
- **Aanbeveling:** (b) voor de eerste release, (a) direct daarna. Zo hangt de release niet aan
  een meting van zeven dagen.
- **Besloten (21 december 2026, gedelegeerd door Michel):** (b) de Trakt-login staat uit in de eerste release; de vier punten volgen direct daarna.

## 7. Big P, bevestigkaart op de iPhone

- **Vraag:** de afwijking van 10 oktober (achteraf vastgelegd, nog niet goedgekeurd) bekrachtigen.
- **Opties:** (a) bekrachtigen onder BP-06; (b) een eigen werkpakket; (c) terugdraaien.
- **Kost:** (a) en (b) alleen documentatie; (c) code verwijderen en opnieuw bewijzen.
- **Aanbeveling:** (a). De code staat op main en draagt al `Roadmap: BP-06`.
- **Besloten (21 december 2026, gedelegeerd door Michel):** (a) bekrachtigd onder BP-06.

## 8. C-05, protocolvensters

- **Vraag:** welke vensters gaan open: castfoto's, X6 (kopie is geen kijkactie), het avatarveld
  voor S7.2, realtime (venster 7 deel 1, voor S21), en waar gaat de off-site back-up heen (S25.7).
- **Opties:** per venster open, later of vervallen; voor S25.7 een bestemming en de plek van de
  back-upsleutel.
- **Kost:** elk venster is een contractwijziging met eigen review en NAS-uitrol; S21 is het
  grootste.
- **Aanbeveling:** X6 en S25.7 eerst (correctheid en dataverlies), castfoto's en avatar na de
  app-release, realtime in fase 5.
- **Besloten (21 december 2026, gedelegeerd door Michel):** volgorde X6 en S25.7 eerst, castfoto's en avatar na de app-release, realtime in fase 5. Een venster gaat volgens het mandaatbesluit alleen zelf open als het voorstel zuiver additief is en de aanvalsgerichte review akkoord is. X6 is dat niet: de betekenis van `WatchHistoryEntry.updated_at` verandert (masterlijst, regel X6). X6 gaat daarom naar Michel en staat in `VOOR-MICHEL.md`. Voor S25.7 blijft de bestemming van de off-site back-up en de plek van de sleutel een keuze van Michel (zijn account, zijn opslag); dat punt staat in `VOOR-MICHEL.md`.
- **Aanvulling (22 december 2026, herziene aanbeveling van de regie onder punt 4 van het mandaatbesluit, door Michel bevestigd met "Akkoord"):** het castfoto-venster wacht niet meer op de app-release; het hoort bij golf 2 van het [plan server-pariteit](../2026-12-22-server-pariteit/PLAN.md). De rest van dit punt is ongewijzigd.
- **Correctie (25 december 2026):** X6 stond bij dit besluit al op `main`, gemerged met PR #579 (2 november 2026) zonder vastgelegd besluit van Michel. De vraag aan hem is daarom niet of het venster open mag, maar of de wijziging mag blijven. Hij antwoordde dezelfde dag ja ([DEC-206](../../DECISIONS.md#dec-206-een-kopie-op-pleya-server-is-geen-kijkactie)).

## 9. C-04, loudness D5

- **Vraag:** krijgt D5 een eigen venster nadat D1 tot en met D4 bewezen zijn?
- **Opties:** (a) ja, in fase 5; (b) vervallen.
- **Kost:** (a) een venster en clientwerk op alle backends; (b) niets.
- **Aanbeveling:** (a), maar eerst C-04 herijken: de rij staat op "Status herijken".
- **Besloten (21 december 2026, gedelegeerd door Michel):** (a) D5 krijgt een eigen venster in fase 5, na het herijken van C-04 en na bewezen D1 tot en met D4.

## 10. C-07, LAN first

- **Vraag:** de besluiten B2 en B4 tot en met B8 uit het [LAN first-plan](../2026-11-12-lan-first/PLAN.md).
- **Opties:** per besluit volgens het plan.
- **Kost:** zonder deze besluiten start fase 1 van C-07 niet; daarna drie security-branches.
- **Aanbeveling:** de besluiten nemen zodra de NAS-metingen van fase 0 er zijn, niet eerder.
- **Besloten (21 december 2026, gedelegeerd door Michel):** alleen de timing: B2 en B4 tot en met B8 worden genomen zodra de NAS-metingen van fase 0 er zijn, niet eerder. De inhoud is nog niet besloten. B2 (lokale DNS-regel of publiek A-record) raakt Michels router en DNS en gaat naar Michel; de andere punten legt de regiestroom na de metingen voor als voorstel met een aanvalsgerichte review, omdat B6 en B7 security raken.

## 11. C-06/S26, delen

- **Vraag:** krijgt C-06 een rij in de roadmap? De C-07-rij noemt C-06 als gereserveerd door het
  S26-werkpakket (commit `71200cd09`), maar die commit staat niet in deze repository en de roadmap
  heeft geen C-06-rij.
- **Opties:** (a) een rij met de scope van S26; (b) de reservering laten vervallen.
- **Kost:** (a) eerst het werk van die commit terugvinden en afstemmen met de routevelden van C-07;
  (b) niets.
- **Aanbeveling:** (a) als de commit nog ergens bestaat; anders (b).
- **Besloten (21 december 2026, gedelegeerd door Michel):** (a). De commit `71200cd09` bestaat op `origin/claude/happy-brown-l9so1b`; C-06 krijgt een rij met de scope van S26 in een eigen roadmapdiff met review, afgestemd op de routevelden van C-07.

## 12. D-03 en D-04, routes en audiobooks

- **Vraag:** eigen routes voor muziek en boeken (D-03), en de scope van audiobooks (D-04).
- **Opties:** per route bouwen in fase 5 of laten vallen; voor D-04 een spec laten schrijven.
- **Kost:** D-04 is een nieuw contentdomein met server, client, web en toestelbewijs.
- **Aanbeveling:** D-04 een spec laten schrijven in fase 5; D-03 pas na de boekenfase.
- **Besloten (21 december 2026, gedelegeerd door Michel):** D-04 krijgt een spec in fase 5; D-03 pas na de boekenfase.

## 13. E-01, Free en Pro

- **Vraag:** het verdienmodel en de prijs.
- **Opties:** het voorstel in de roadmap aannemen, aanpassen, of de eerste release gratis.
- **Kost:** zonder besluit geen E-03 (aankoop en herstel), en E-03 moet vóór de acceptatieronde.
- **Aanbeveling:** dit besluit als eerste van de commerciële punten nemen; het houdt E-03 en
  daarmee de acceptatieronde tegen.
- **Niet gedelegeerd:** prijs en verdienmodel blijven van Michel. E-03 wacht hierop; de rest van het plan loopt door.

## 14. A-18a, macOS-acceptatielijst

- **Vraag:** welk document draagt de acceptatielijst voor de Mac?
- **Opties:** (a) een sectie in `docs/unified-2026-closure.md`; (b) een eigen register.
- **Kost:** (a) klein; (b) een nieuw register naast de bestaande.
- **Aanbeveling:** (a). De releasegate staat daar al voor iOS en tvOS.
- **Besloten (21 december 2026, gedelegeerd door Michel):** (a) een sectie in `docs/unified-2026-closure.md`.
