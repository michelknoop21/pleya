# Plan: alles wat open staat

Roadmap: regie. Datum: 28 december 2026. Status: voorstel van een werkvolgorde.

**[`docs/ROADMAP.md`](../../ROADMAP.md) blijft de autoriteit voor volgorde en prioriteit.** De stand
van elk werkpakket staat in de registers en in de
[servermasterlijst](../../PLEYA-SERVER-MASTERLIST.md), niet hier. Dit plan wijzigt geen status.

Dit plan **vervangt als werkvolgorde** het
[plan Pleya Server afmaken](../2026-12-21-server-afmaken/PLAN.md) en **vult** het
[plan Pleya afmaken](../2026-12-21-pleya-afmaken/PLAN.md) **aan**. Bij dit plan horen:

- [Antwoorden](ANTWOORDEN.md): de 75 beantwoorde vragen en wat bij Michel blijft.
- [Boekenonderzoek](BOEKEN-ONDERZOEK.md): wat grote opensourceprojecten doen met boeken.
- [Herijking van de boekenbranch](BOEKEN-HERIJKING.md): de uitkomst van B0.
- [Venstervoorstel boeken](BOEKEN-VENSTERVOORSTEL.md): het voorstel van B2. Aanvalsgericht
  gereviewd, akkoord op 28 december 2026 op de gemergede versie (`d70512841`). Niet geaccepteerd; het
  opent geen venster. Dat doet alleen Michel, na de meting op echte toestellen.
- [Verslag van de lezerproef](BOEKEN-LEZERPROEF.md): het cloud-deel van B2p. Het kiest niets; de
  open punten staan er met eigenaar. Het toesteldeel is niet gedaan.
- [Spec audioboeken](AUDIOBOEKEN-SPEC.md): de spec van AB1. Niet geaccepteerd; ze geeft geen
  bouwrecht en opent geen venster.
- Het [besluit van 28 december, DEC-240](../../DECISIONS.md#dec-xxx-open-vragen-beantwoord-door-de-regie).

## Context

Michel typte op 28 december 2026, in deze volgorde:

1. "Ja maak een plan voor alles wat nog open staat". Dat is de aanleiding voor dit plan.
2. "Kijk ook naar grote opensource projecten hoe we om moeten gaan met matching en voortgang van boeken
   en verschillende formaten van boeken qua extensies." Dat is de aanleiding voor het boekenonderzoek.
3. "Ga door met het plan".
4. "36 vragen moet joj zo goed mogelijk voor mij beantwoorden". Dat gaat over de 36 vragen over de app.
5. "Doe ondersoek naar wat het beste antwoord is en beantwoord ze dan zelf". Dat typte hij nadat de regie
   voorlopige antwoorden op de 36 appvragen had gegeven en had aangekondigd de vragen over de server en
   over boeken op dezelfde manier te beantwoorden.

De 36 appvragen vallen dus onder zijn opdracht. De andere 39 antwoorden (server, boeken, onderzoek) gaf
de regie in dezelfde lijn. Dat is haar lezing en is niet apart door hem bevestigd. Hij kan elk antwoord
terugdraaien.

De regie liet zes onderzoeken doen: de server, de app, de e-books, de opensourceprojecten, en de
antwoorden voor server en app. Dit plan voegt ze samen. Er waren twee plannen van 21 december. Het
serverplan liep achter: het kent de uitrol van bundel 1 tot en met 3 niet, en ook niet het werk dat
daarna op opdracht van Michel is toegevoegd.

## Stand op 28 december

Gelezen op `main`, commit `35acd2596`. Drie soorten feiten, strikt gescheiden.

**Gebouwd (staat op `main` of op een genoemde branch)**

- De app staat op versie 2.8.1 met build 474. Twee herstellen zijn daarna gemerged en zitten in geen
  build: beeld-in-beeld op iPhone (#899) en de dubbele rand op de bronnenschermen (#908).
- Er zit geen aankoopcode in de app.
- Server: bundel 1, 2 en 3 zijn uitgerold. De grens per toestel (S14.8), de installeerbare web-app (S7.7)
  en het ondertitelherstel (#841) staan op `main`.
- Boeken: op `main` staat niets voor boeken, niet in de app, niet in de server, niet in het contract. Er
  is een oude branch `feat/ebooks` met schermen tegen demogegevens, zonder echte boeken en zonder echte
  lezer.
- Audioboeken: geen code.

**Nagekeken (in code, git of op GitHub, bij het schrijven van dit plan)**

- Versie en tag van build 474; geen aankooppakket in `pubspec.yaml`.
- De masterlijst telt 184 taken: 93 gereed, 50 bezig, 41 open (het telscript bevestigt dit).
- Het contract `docs/pleya-protocol/v1/openapi.yaml` bevat niets over boeken.
- De boekenbranch heeft 59 eigen commits en loopt 4798 commits achter op `main`.
- Er staan 18 PR's open. #534, #469, #883, #802, #833 en #623 staan open zoals de onderzoeken zeggen.
- De site zegt dat Pleya gratis is tijdens de beta.
- De rest van de feiten is overgenomen uit de zes onderzoeken en niet opnieuw nagelopen.

**Gemeten (op een toestel, een server of een nagebootst toestel)**

- Build 474: drie proeven op een nagebootste Apple TV zijn geslaagd. **Niemand heeft de build op een
  echt toestel gezien.**
- De testserver draait de nieuwe versie gezond. De proef in de browser stopte bij de volgende
  aflevering; een tweede toestel weigeren, een plaats vrijgeven en de terugweg zijn niet gemeten.
- Niet gemeten: de toestelronde, de ronde op de Mac, de hardwareronde P7, de boekenmeting (laag C), de
  belasting van een geplande scan op de echte server, en alles wat in de registers op hardware open staat.

Er is geen publieke release. Het meeste open werk is bewijs op toestellen, geen code.

## Wie is aan zet

- **Cloudsessie:** documenten, code met tests, de PR tot groen, review. Geen toestel, geen testserver.
- **Mac-sessie:** een sessie die Michel op zijn Mac start. Builds, nagebootste toestellen, TestFlight,
  de testserver, en na zijn ja de echte server.
- **Eigenaar:** echte toestellen, zijn accounts, zijn ja per uitrol, ontwerpakkoord.

Omvang: klein is uren tot een dag, middel is dagen, groot is een week of meer.

## Spoor 1: naar de eerste publieke release

De eerste publieke release is de app met Plex, Jellyfin en lokaal, in de App Store. **Werkaanname:** hij
is gratis en heeft geen aankoop in de app ([App 1](ANTWOORDEN.md#app-36)). Daar wordt op gepland en
gebouwd. Prijs en Free of Pro bevestigt Michel zelf voor het indienen (REL-14). De site zegt nu "gratis
tijdens de beta" en belooft dat de prijs ruim voor het einde van de beta bekend is; of de eerste publieke
release nog beta heet, hoort bij die bevestiging. Hieronder staat wat de documenten zelf blokkerend noemen, in volgorde.

| Stap | Wat | Omvang | Poort ervoor | Bewijs erna | Wie | ID |
| --- | --- | --- | --- | --- | --- | --- |
| REL-1 | De proef van 5 minuten: sluit Menu het spelerpaneel op de Apple TV | klein | geen | goed of fout, met datum, build en toestel | eigenaar | A-11 (PLR6) |
| REL-2 | De build na 474 naar TestFlight, met #899 en #908 | klein | de drie proeven op een nagebootste Apple TV | verslag en buildrecord met tag | Mac-sessie | REG-03 |
| REL-3 | Tussenronde op toestellen, op de build na 474: deel A, B, C, D, H en I van de [toestelronde](../2026-12-21-pleya-afmaken/TOESTELRONDE.md), de lijst voor de Mac, en de hardwareronde P7. Stap A1 en deel H kunnen al op build 474. In dezelfde ronde: de boekenmeting op iPhone, Apple TV en Mac (B1) | groot | REL-2; voor de boekenmeting de voormeting van B1 | per rij goed of fout, met build en toestel | eigenaar | A-22, A-18a, P7 (S15.6) |
| REL-4 | Rechten en profielen afmaken: geleend is alleen kijken; K3 en K4 voor de release | middel | geen (App 7 en 8) | gerichte tests, negatieve controle, eigen aanvalsgerichte review | cloudsessie | A-02 |
| REL-5 | Inlogscherm iPhone volgens voorstel I10, als werkaanname | middel | Michel heeft de twee beelden naast elkaar gezien (een minuut) of zegt dat de regie mag kiezen. Tot dan blijft northstar 17 het goedgekeurde ontwerp (App 6) | eigen aanvalsgerichte review, Pleya Verify met beeld; nagaan wat tv en tablet tonen | cloudsessie, Mac-sessie voor Verify | A-09 |
| REL-6 | De open iPhone-schermen 10, 11, 12, 13 en 20 | groot | REL-4 en REL-5 lopen eerst (een implementatie per stroom) | bundelreview, Pleya Verify met beeld, visuele beoordeling | cloudsessie, Mac-sessie voor Verify | A-08, A-10 |
| REL-7 | Kleine verbeteringen met een ja: App 12, 14 tot en met 21; Emby op de privacypagina (App 35) | klein per stuk | het antwoord in [ANTWOORDEN](ANTWOORDEN.md) | per branch tests en waar nodig Verify met beeld | cloudsessie | A-12, A-13, A-08, A-10, E-04 |
| REL-8 | Koppelingen: de pakketcontrole weer groen en de beveiligingsmeldingen uitgezocht | klein | toegang tot de meldingen | groene controle; verslag van de meldingen | cloudsessie | A-26 |
| REL-9 | Licenties: de checklistpunten die geen jurist vragen, en het dossier met de tien vragen verzendklaar. Het [dossier](JURIST-DOSSIER.md) ligt klaar sinds 28 december 2026 en telt 22 vragen; de [stand per checklistpunt](../../reports/2026-12-26-licentiefeiten.md#stand-op-28-december-2026) staat in de licentiefeiten. De open checklistpunten zijn nog niet uitgevoerd. Open: over de privacyverklaring en voorwaarden staan nog geen vragen op papier; het dossier vraagt de jurist mee te kijken, en of er vragen bij komen beslist Michel (App 35 gaat mee in de toets) | middel | geen | bijgewerkte checklist | cloudsessie | E-02 |
| REL-10 | De jurist benaderen; de toets is binnen voor het indienen | extern | REL-9 | de antwoorden | eigenaar | E-02, E-05 |
| REL-11 | Een fixronde op wat in REL-3 fout ging, met herbewijs van alleen dat | middel | uitslag van REL-3 | per fix een negatieve controle | cloudsessie, Mac-sessie | A-18 |
| REL-12 | De finale versie: een commit, een build, het versierecord | klein | de releasepoort uit de [closure](../../unified-2026-closure.md) is waar | versierecord | Mac-sessie | REG-03, A-18 |
| REL-13 | Slotronde op de finale versie: alles wat sinds de tussenronde is gebouwd (REL-4 tot en met REL-7 en REL-11), per scherm, plus een rooktest per toestel | middel | REL-12 | per rij goed of fout | eigenaar | A-22, A-18 |
| REL-14 | Prijs en Free of Pro bevestigen; privacylabels en indienen bij Apple | klein | REL-10 en REL-13; de invullijst van de regie | goedkeuring van Apple | eigenaar | E-02, E-04 |
| REL-15 | Site en storetekst, passend bij de versie die uit is | middel | REL-14 | de site staat live | Mac-sessie | E-04 |

Niet in dit pad, volgens de antwoorden: aankoop en herstel (E-03), F9 voor iPad en
desktop, de serie als een rij (App 13), de links via iCloud (App 22), Simkl schrappen (App 24),
Trakt (BP-07), Activiteit (A-16), Windows, en de na-releaselijst.

Opruimen, als volgende stap en niet in deze PR: #534 en #469 sluiten, #883 mergen na review, #802
sluiten zonder mergen (REG-02). De antwoorden App 32, 33 en 34 gelden daarvoor als het ja van Michel.

## Spoor 2: Pleya Server afmaken

De nummering loopt door op bundel 1 tot en met 3, die zijn uitgerold. De server houdt de app-release
niet op, behalve P7.

| Bundel | Wat | Omvang | Poort ervoor | Bewijs erna | Wie | ID |
| --- | --- | --- | --- | --- | --- | --- |
| 4 | Wat op `main` staat naar de echte server: grens per toestel, web-app, ondertitelherstel | klein | volledige proef op de testserver, de lichte terugweg geoefend (terug naar de vorige versie zolang de database niet is bijgewerkt; de volledige terugweg is sinds 23 december niet meer geoefend), back-up van hooguit 24 uur, hersteltest, **ja van Michel** | controles na uitrol; daarna twee toestellen tegelijk en deel G van de toestelronde | Mac-sessie, eigenaar | S14.8, S7.7 (C-05) |
| 5 | Bewijsronde op de testserver, geen nieuwe code: de regels die alleen op bewijs wachten | middel | testserver gezond; voor de scanmeting het antwoord op Server 2 | per regel datum, versie en verwijzing naar het bewijs; een fout wordt een gewone herstel-PR | Mac-sessie | C-05, C-08 |
| 6 | Kleine bouwrest: reis 9 als vaste proef, opruimen van verlopen voorstellen, de lopende herreviews, de vangregel voor afleveringen, lijsten delen in de app, de foutcode in het contract | middel | niets open in de server/web-stroom; het app-deel afgestemd met de app-stroom; voor de foutcode een klein additief venster; het smaller maken van S28.1 (Server 19) wacht op de bevestiging van Michel op [Voor Michel](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md#bevestigen-voor-we-bouwen). De rest van de bundel wacht daar niet op | bundelreview, groene checks; uitrol met de poort van bundel 4 | cloudsessie; Mac-sessie voor de uitrol | S18.6, S16.3, S16.5, S13.3, S28.1, S28.2, S28.7, S19.4, S15.3 |
| 6b | Geluidssterkte: alleen het meetdeel, standaard uit | middel | bundel 6 gemerged | servertests; een meting op de testserver; aanzetten op de echte server blijft bij Michel | cloudsessie, Mac-sessie | C-04 (D3, D4) |
| 7 | Serverpakketten bijwerken (#833) | klein | review en proef op de testserver; eigen stap na bundel 4; **ja van Michel** | uitrol met de volle poort | cloudsessie, Mac-sessie, eigenaar | A-26 |
| 8 | S28 golf 3: hoofdstukken, plaatjes bij het spoelen (schakelaar uit), alfabetbalk, bladeren per map, de datum van de nieuwste aflevering. Daarna intro overslaan via hoofdstuknamen | groot | bundel 6 gemerged; venstervoorstel met akkoorde aanvalsgerichte review, vastgelegd in de masterlijst. Het voorstel wordt tijdens bundel 6 al geschreven. Intro overslaan (Server 12a) is advies en heeft een eigen poort: eerst de bevestiging van Michel op [Voor Michel](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md#bevestigen-voor-we-bouwen) (die is er nog niet), en daarna een eigen roadmapdiff en een regel in de masterlijst. De rest van golf 3 wacht daar niet op | eigen aanvalsgerichte review voor mappen, tellingen en spoelplaatjes; testserver; uitrol met de volle poort; toestel | cloudsessie, Mac-sessie, eigenaar | S28.10 tot S28.13 (C-08); intro overslaan is nieuw werk |
| 9 | S28 golf 4 en 5: ondertitels zoeken in variant A, metadata bewerken in de app, castfoto's bij een eenduidige naam, de rij extra's uit lokale mappen | groot | een venster per golf; voor de echte proef van ondertitels de sleutel van Michel; de rij extra's (Server 12b) en de castfoto's (Server 9) zijn advies en hebben een eigen poort: eerst de bevestiging van Michel per antwoord op [Voor Michel](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md#bevestigen-voor-we-bouwen) (die is er nog niet); de rij extra's heeft daarna een eigen roadmapdiff en een regel in de masterlijst nodig. De rest van de bundel wacht daar niet op | als bundel 8; ondertitels zoeken blijft uit in elke versie voor anderen | cloudsessie, Mac-sessie, eigenaar | S28.15, S28.14, S28.5 (C-08); extra's is nieuw werk |
| 10 | Afsluiten: S16 sluiten met twee benoemde resten, de passkeyregel (Server 5), de back-up buiten huis, de vensters sluiten, de vier webschermen laten beoordelen, alle reizen groen, de proef zonder Plex op de testserver | groot | de toestelronde en P7; de keuze van Michel voor de back-up; voor de passkeyregel (Server 5): eerst de bevestiging van Michel op [Voor Michel](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md#bevestigen-voor-we-bouwen), dan een akkoorde aanvalsgerichte review. De rest van de bundel wacht daar niet op | de masterlijst zonder bezige regels: elke regel gereed met bewijs, vervallen met reden, of geblokkeerd met reden | alle drie | S16, S25.7, S8.7, P6, S15.2, S15.5, S15.7, S15.8 |

**Later, elk met een eigen besluit:** thuis rechtstreeks kijken (C-07, na de metingen en de keuze van
Michel), realtime (S21), server delen (C-06), meldingen van Aanvragen (A-21-PUSH-2), het veld voor
geluidssterkte naar de app (C-04 D5), de profielfoto in Pleya Web (na de app-release), meldingen via de
web-app, live tv, en lijsten die zichzelf vullen.

**Niet:** offline kijken in de web-app, bijwerken op de achtergrond, Discord-status bij Pleya Server,
het wachtwoord van een ondertiteldienst bewaren.

Een kleine taak die los kan: de installatieknop in Pleya Web (onder S7.7, zonder venster, met Verify en
beeld). Hij gaat mee met een gewone bundel.

## Spoor 3: e-books

Uitgangspunten, uit de [antwoorden](ANTWOORDEN.md#e-books-en-audioboeken-15) en het
[boekenonderzoek](BOEKEN-ONDERZOEK.md):

- **Formaten.** Golf 1: EPUB, PDF en CBZ. Golf 2: CBR, vaste opmaak, MOBI en AZW3 via omzetten. Nooit
  KFX, AAX of ontsleutelen. Een beveiligd boek krijgt een nette melding.
- **Model.** Contract en model zijn vanaf het begin werk, editie, bestand. De lezer komt in stappen:
  eerst EPUB, dan PDF, dan CBZ.
- **Identiteit.** Nooit het pad. Grootte plus een gedeeltelijke hash, met een prullenbak voor verdwenen
  boeken. De volledige hash loopt als achtergrondtaak.
- **Voortgang.** Een Readium Locator per gebruiker en editie. De nieuwste tijdstempel wint; een oudere
  schrijfactie wordt geweigerd. Dit is het patroon uit het onderzoek, niet de gekozen regel: de
  beslisregel blijft die van DEC-183, zie het
  [venstervoorstel, 4.5](BOEKEN-VENSTERVOORSTEL.md#45-pakket-f-leespositie-en-verder-lezen).
- **Waar.** Eerst browser, iPhone en iPad. Daarna Android. Op de Mac via de weblezer. Geen lezer op tv
  in golf 1. Eerst alleen online.
- **Open na de lezerproef (B2p).** Drie punten, geen ervan besloten; eigenaar en vervolgstap staan in
  het [verslag](BOEKEN-LEZERPROEF.md#open-punten-met-eigenaar-en-vervolgstap). De lezer in de app
  (B10, B12) vraagt Flutter 3.44.8 of nieuwer; de pin staat op 3.44.0. Android (B12) vraagt daarbij
  Android Gradle Plugin 9 met Gradle 9. En de weblezer (B8) werkt niet onder de huidige CSP van Pleya
  Web: ruimer voor alles, of een eigen document voor de lezer. Het eerste en het derde gaan naar
  Michel; het tweede is een roadmapvraag voor de regie.
- **Unified impact.** Boeken komen alleen van Pleya Server. Plex, Jellyfin, Emby en lokale mappen
  leveren geen boeken. Een app die boeken niet kent hoort de bibliotheek te verbergen; dat moet de
  meting op echte toestellen bewijzen.
- **Twee poorten blijven bij Michel.** De meting op echte toestellen, en het afzonderlijke besluit om
  het boekenvenster te openen (DEC-183). Geen reviewer en geen bouwer sluit die poorten.

**Nu, als voorbereiding (documenten en een proef, geen venster open)**

| Bundel | Wat | Omvang | Poort ervoor | Bewijs erna | Wie | ID |
| --- | --- | --- | --- | --- | --- | --- |
| B0 | De oude branch herijken tegen `main`: wat blijft, wat vervalt, wat mist. De ontwerpindex bijwerken | klein | geen | onafhankelijke review van de documenten | cloudsessie | D-01, D-02 |
| B1 | De meting: toont een app die boeken niet kent een boekenbibliotheek nergens? Een Mac-sessie doet een voormeting op nagebootste toestellen met een releasebuild. Dat is voorbereiding en sluit de poort niet. De meting zelf is op een echte iPhone, Apple TV en Mac, in de toestelronde (REL-3) | klein | de testserver, nooit de echte server; voor echte toestellen een apart bereikbaar testadres op het thuisnetwerk, zonder wijziging aan router of DNS; vraagt het meer, dan is dat een vraag aan Michel. De stappen komen voor REL-3 in de toestelronde te staan | schermbeelden en een verslag met de vier meetpunten per platform, van echte toestellen | Mac-sessie voor de voormeting; **eigenaar** voor de meting | C-03 (S3). De meting heeft nog geen regel in de masterlijst; of die er komt is een besluit van Michel |
| B2 | Het venstervoorstel voor boeken, bijgewerkt met model, formaten, identiteit en voortgang hierboven; het besluit over de sterke controlewaarde; de melding voor een beveiligd boek | middel | B0 | aanvalsgerichte review akkoord. Het voorstel schrijven opent geen venster | cloudsessie | C-03 (S3, S6) |
| B2p | De lezerproef, met drie vragen: werkt de ts-toolkit in SvelteKit, is de Flutter-koppeling volwassen genoeg, wat doen we op macOS. De proef beantwoordt ook hoe de weblezer inlogt en hoe een boek afgeschermd wordt getoond. Verslag van het cloud-deel: [BOEKEN-LEZERPROEF.md](BOEKEN-LEZERPROEF.md); het toesteldeel staat open | middel | geen; tegen een proefboek dat we zelf maken. De proef blijft op een eigen branch en wordt niet gemerged; hij telt niet als implementatie in een stroom | verslag met een keuze per platform; vraagt de uitkomst iets dat niet alleen toevoegt, dan gaat het naar Michel | cloudsessie; Mac-sessie voor het toesteldeel | S12.2, D-01 |

**Bouwen, na de meting op echte toestellen, het ja van Michel op het venster, en serverbundel 8**

Elke uitrol van een boekenbundel naar de echte server vraagt de volle poort en een eigen ja van Michel
(harde grens 1).

| Bundel | Wat | Omvang | Poort ervoor | Bewijs erna | Wie | ID |
| --- | --- | --- | --- | --- | --- | --- |
| B3 | Server: boekencatalogus. Tabellen, het lezen van EPUB, PDF en CBZ met grenzen, de scanner per soort, lijst en detail, cover en bestand, de vlag | groot | B1 volledig binnen, met het deel op echte toestellen uit de toestelronde (iPhone, Apple TV en Mac), en wat de meting vond is opgelost; de bevestiging van Michel op Boek 1 en Boek 4 (die is er nog niet); B2 akkoord; **Michel heeft het boekenvenster geopend** en het staat in de masterlijst; serverbundels 4 tot en met 6 en bundel 8 klaar | servertests met zelfgemaakte boeken, negatieve controles op kwaadaardige bestanden, bestaande scannertests ongewijzigd groen, contractcontroles; eigen aanvalsgerichte review; testserver met een echt boek | cloudsessie; Mac-sessie voor de testserver; ja van Michel voor de echte server | S3.1 tot S3.6 |
| B4 | Server: covers op de maatladder en zoeken op titel, auteur en reeks | middel | B3 | servertests; zoektijden op de testserver | cloudsessie, Mac-sessie; ja van Michel voor de echte server | S4.5, S5.4 |
| B5 | Web: boeken bekijken en downloaden | middel tot groot | B3, en B4 voor zoeken | componenttests, browsertests, schermbeelden naast het goedgekeurde ontwerp | cloudsessie; eigenaar kijkt een keer mee en geeft het ja voor de echte server | S9.1 tot S9.4 |
| B7 | Server: leespositie, "Verder lezen", manifest per boek, toestelnaam | groot | B3, B2p; het venster voor deze pakketten, geopend door Michel | servertests op de regels voor een oudere stand en een vervangen bestand; eigen aanvalsgerichte review | cloudsessie, Mac-sessie; ja van Michel voor de echte server | S6.2 tot S6.5 |
| B8 | Web: de lezer. Eerst EPUB, dan PDF, dan CBZ | groot | B5, B7 | de positie reist heen en terug tussen twee browsers; toetsenbord; schermbeelden naast het ontwerp | cloudsessie; eigenaar leest een hoofdstuk op de testserver en geeft het ja voor de echte server | S12.3, S9.4 |
| B9 | App: boekenbron en catalogus op iPhone en iPad, overgezet naar een verse branch | groot | B3 en B4 op de testserver; de app-stroom heeft geen releasewerk dat wacht | tests tegen de nagebootste server, Pleya Verify met beeld; controle dat tv en Mac de bibliotheek niet als bestemming tonen | cloudsessie, Mac-sessie, eigenaar | S14.4 tot S14.6, D-01 |
| B10 | App: de echte lezer op iPhone en iPad. Eerst EPUB, dan PDF, dan CBZ | groot | B7, B2p; het besluit over de Flutter-pin (open, zie het [verslag van B2p](BOEKEN-LEZERPROEF.md#open-punten-met-eigenaar-en-vervolgstap)) | de positie reist tussen web en iPhone; Verify met beeld; een echt boek op een echte iPhone | cloudsessie, Mac-sessie, eigenaar | D-01, D-02 |
| B11 | Het scherm boekeninstellingen: ontwerp, akkoord, bouw | middel | ontwerpakkoord van Michel | zoals B9 | cloudsessie, eigenaar | D-02 |
| B12 | Android: catalogus en lezer; de Mac via de weblezer | middel | B10; het besluit over de Android-bouwketen (open, zie het verslag van B2p) | zoals B9 en B10 | cloudsessie, Mac-sessie, eigenaar | D-01 |
| B13 | Routes per bibliotheeksoort: een bestemming of een nette melding | klein tot middel | na de boekenfase | Verify per soort en per bron | cloudsessie, Mac-sessie | D-03 |

**Golf 2 en later, elk met een eigen besluit:** CBR, vaste opmaak, MOBI en AZW3 via omzetten; daarna
OPDS en KOSync; offline lezen met eigen ontwerp en vrijgave; de schermen downloads en aanbevelingen;
gegevens van internet (dan Open Library eerst).

De namen in de masterlijst gaan uit van alleen EPUB en van twee tabellen. Het venstervoorstel (B2)
schrijft op hoe werk, editie en bestand daarop passen. De masterlijst wijzigt pas met dat voorstel.

## Spoor 4: audioboeken

De volgorde in de roadmap is strikt: eerst een spec, dan ontwerp met akkoord, dan bouw.

| Bundel | Wat | Omvang | Poort ervoor | Bewijs erna | Wie | ID |
| --- | --- | --- | --- | --- | --- | --- |
| AB1 | De spec. Vast uitgangspunt: alleen de eigen Pleya Server als bron; afspeelsnelheid en slaaptimer in de eerste versie, bladwijzers later; de plek is onder Boeken. De spec: [AUDIOBOEKEN-SPEC.md](AUDIOBOEKEN-SPEC.md) | middel | geen; mag nu (Boek 15) | onafhankelijke review van de spec | cloudsessie | D-04 |
| AB2 | Het ontwerp voor elke app waar het komt en voor Pleya Web | groot | AB1 akkoord | een aparte reviewer; **akkoord van Michel voor de bouw** | cloudsessie, eigenaar | D-05 |
| AB3 | De bouw: eerst de server, daarna app en web | groot | AB2 akkoord; een eigen venster | servertests, veilige migratie, echt afspelen met voortgang, een eigen release | alle drie | D-06 |

De spec beslist nog: welke bestandsvormen (een bestand met hoofdstukken, een map met losse bestanden),
welke toestellen, offline luisteren, en of een e-book en zijn audioboek aan elkaar gekoppeld worden.

## Spoor 5: los van de rest

| Bundel | Wat | Omvang | Poort ervoor | Bewijs erna | Wie | ID |
| --- | --- | --- | --- | --- | --- | --- |
| AND-1 | Android bouwen met de bestaande sleutel, proeven op een nagebootste telefoon en tv, klaarzetten | middel | Michel plakt de prompt op zijn Mac | een kandidaat met gecontroleerde ondertekening | Mac-sessie, eigenaar | A-27 |
| AND-2 | Proef op echte Android-toestellen, dan openzetten op de downloadpagina | klein | AND-1; de site staat live | deel E en F van de toestelronde | eigenaar, Mac-sessie | A-27 |
| AND-3 | Ondertitels bij breedbeeld even groot als op Apple TV | klein | na de Android-uitgave | beelden | cloudsessie, Mac-sessie | A-12, A-27 |
| WIN-1 | Een vaste proefbouw voor Windows, wekelijks en bij wijzigingen aan Windows | klein | geen (App 29) | een groene run | cloudsessie | A-26 |
| WIN-2 | Windows uitgeven: de volledige bouw met installer groen, de installer hernoemen, licentieteksten, een proef op een echte machine | middel | na de eerste release (App 31) | het bewijs van zijn register | cloudsessie, eigenaar | A-17, A-26, E-02 |
| NA-1 | De na-releaselijst uit de [closure](../../unified-2026-closure.md), per punt onder een werkpakket | klein per punt | de release is uit | per punt het bewijs van zijn register | cloudsessie | per punt |
| NA-2 | Na de release: aankoop en herstel als de prijs er is, F9, de links via iCloud in een nieuwe opzet, Simkl schrappen, Trakt, Activiteit | per punt | de release is uit; voor aankoop de prijs en het antwoord van de jurist | per punt | per punt | E-03, A-17, A-14, A-26, BP-07, A-16 |

## Volgorde en WIP

De regels uit de [roadmap](../../ROADMAP.md#roadmap-rules) gelden onveranderd:

- Drie stromen tegelijk: app, server/web en regie. Per stroom een implementatie tegelijk. De app-stroom
  is de hoofdstroom.
- Twee stromen die dezelfde code raken lopen na elkaar.
- Ontwerp- en specwerk mag vooruitlopen, zolang het geen stapel onbeoordeelde code oplevert.
- Een volgende golf van C-08 begint pas als de server/web-stroom geen implementatie heeft lopen en geen
  PR die op review of een fixronde wacht.

Zo passen de sporen daarin:

1. **App-stroom:** Spoor 1 gaat voor. Het app-deel van boeken (B9, B10) begint pas als er in die stroom
   geen releasewerk wacht.
2. **Server/web-stroom,** een implementatie tegelijk, in deze rij: 4, 5, 6, 6b, 8, B3, B4, B5, 9, B7,
   B8, 10. Bundel 4, 5 en 7 zijn uitrol en bewijs in een Mac-sessie, geen bouw; bundel 7 volgt als
   eigen stap op bundel 4. Regels van bundel 10 sluiten eerder zodra hun bewijs er is. Is de poort van
   een bundel nog dicht (bijvoorbeeld het boekenvenster voor B3), dan schuift de volgende in de rij
   naar voren. Deze rij is een uitleg van de regie en geen keuze van Michel.
3. **Regie-stroom:** dit plan, de voorbereiding van boeken (B0, B2), de spec voor audioboeken (AB1), de
   venstervoorstellen en het opruimen van PR's.

**Waar dit plan afwijkt van de roadmap of van een eerder besluit.** Elk punt staat als afwijking in de
[roadmap](../../ROADMAP.md) en in het
[besluit DEC-240](../../DECISIONS.md#dec-xxx-open-vragen-beantwoord-door-de-regie).

1. Boeken worden nu voorbereid en gebouwd na serverbundel 8, niet pas na de vervangingspoort voor Plex
   (DEC-150). DEC-150 gaf het recht om boeken naar voren te halen aan Michel; dit is niet apart aan hem
   gevraagd.
2. Intro overslaan via hoofdstuknamen en de rij extra's uit lokale mappen zijn nieuw werk in S28.
3. Golf 1 van boeken heeft drie formaten; het voorstel voor de eerste boekenfase noemde alleen EPUB.
4. Het inlogscherm wordt gebouwd volgens voorstel I10; northstar 17 blijft het goedgekeurde ontwerp tot
   Michel de twee beelden heeft gezien.
5. Aankoop en herstel (E-03) komt na de release, als werkaanname; prijs en Free of Pro (E-01) bevestigt
   Michel voor het indienen (REL-14).
6. De spec voor audioboeken mag nu, niet pas in fase 5.
7. De eerste toestelronde is een tussenronde; er komt een slotronde bij voor alles wat daarna is gebouwd.
8. De release wacht bij A-26 alleen op de pakketcontrole en de beveiligingsmeldingen.
9. In de vaste rij van de server/web-stroom komen golf 4 en 5 van C-08 (bundel 9) na de boekencatalogus
   (B3 tot en met B5), en de afsluiting van C-05 (bundel 10) na leespositie en weblezer (B7, B8). Reden:
   een implementatie tegelijk, en de catalogus maakt het appwerk voor boeken vrij. Is het boekenvenster
   nog dicht, dan gaat golf 4 eerst. Niet apart aan Michel gevraagd.
10. Zeven antwoorden buiten de 36 appvragen voegen iets nieuws toe of wijzigen een eerdere keuze van
    Michel. Ze zijn advies tot hij ze zelf bevestigt; tot dan wordt er niets van gebouwd. De lijst staat
    op [Voor Michel](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md#bevestigen-voor-we-bouwen). Ander werk
    gaat door.

## Wat bij de eigenaar blijft

De volledige lijst staat in [ANTWOORDEN](ANTWOORDEN.md#blijft-bij-michel) en bovenaan
[Voor Michel](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md). Kort: de proef op de Apple TV, de
toestelronde met P7, de jurist, de privacylabels en het indienen, de Android-prompt, elke uitrol naar
zijn echte server, de instellingen op zijn server en in zijn netwerk, de back-up buiten huis, de
boekenmeting op zijn toestellen, het besluit om het boekenvenster te openen, een blik op het
inlogscherm, en de bevestiging van prijs en Free of Pro voor het indienen.

## Harde grenzen

1. **Productie.** Naar de echte server alleen vanuit een Mac-sessie, na een geslaagde ronde op de
   testserver, een back-up van hooguit 24 uur, een hersteltest, en een eigen ja van Michel per bundel
   ([DEC-229](../../DECISIONS.md#dec-xxx-altijd-testflight-en-ronde-zonder-michel)).
2. **Het contract.** `docs/pleya-protocol/v1/openapi.yaml` is bevroren. Wijzigen kan alleen binnen een
   geopend, vastgelegd, additief venster
   ([DEC-222](../../DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden), punt 2). Het boekenvenster is een
   afzonderlijk besluit van Michel, na de meting op echte toestellen (DEC-183).
3. **Security-gevoelige branches** (inloggen, rechten, inloggegevens, betalingen, migraties van
   bestaande gegevens) krijgen eerst hun eigen aanvalsgerichte review. Een open bevinding houdt de merge
   tegen.
4. **UI.** Elke wijziging aan scherm, focus of navigatie krijgt Pleya Verify en beeld. Kan dat niet, dan
   staat er precies welk bewijs ontbreekt.
5. **PR's van anderen.** Geen PR van een andere sessie van Michel of van Dependabot aanraken zonder zijn
   ja. Dat ja is er voor #534, #469, #883 en #802, en voor geen andere.
6. **Tests en gereedschap** raken nooit echte gebruikersgegevens, zijn publieke adres of de echte server.
7. **Mergen** na review en groene checks, nooit met `--admin`. Autoriteitsbestanden nooit met `--ours`
   of `--theirs`.
8. **Een antwoord is geen toestemming.** Een antwoord in ANTWOORDEN geeft richting. Mergen, een venster
   openen, uitrollen en uitbrengen houden hun eigen poort.

## Woorden

- **Venster (protocolvenster):** een afgesproken moment waarop het vaste contract tussen app en server
  mag veranderen. **Additief** betekent: er komt alleen iets bij, niets bestaands verandert.
- **Readium Locator:** een open, gedeelde manier om op te schrijven waar je in een boek bent.
- **Hash:** een vingerafdruk van een bestand. Een **gedeeltelijke hash** leest alleen een paar stukjes en
  is snel; een volledige leest het hele bestand.
- **ts-toolkit, SvelteKit, Flutter-koppeling:** de leesbibliotheek van Readium voor de browser, de
  techniek waarmee Pleya Web is gebouwd, en het pakket dat die leesbibliotheek in de app bruikbaar maakt.
- **Aanvalsgerichte review:** een review die probeert het werk stuk te krijgen.

## Verificatie

- Dit plan en zijn bijlagen zijn documentatie. Er is geen build of test voor gedraaid.
- Gecontroleerd voor de PR: `scripts/check_authority_merge.sh`, `scripts/masterlist_counts.sh --check`,
  de links in de gewijzigde bestanden, en `git diff --check`.
- Dit plan stuurt toekomstig werk en merget daarom niet zonder een inhoudelijke review van een stoel
  die het niet schreef. Dat geldt ook voor het besluit, de roadmapnotitie en de lijst Voor Michel.
- Per bundel geldt het bewijs uit zijn rij. Gemerged, tests geslaagd en op een toestel geaccepteerd
  zijn drie verschillende standen.
