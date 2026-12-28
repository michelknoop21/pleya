# Antwoorden op de open vragen

Roadmap: regie. Hoort bij het [plan voor alles wat open staat](PLAN.md) en bij het
[besluit van 28 december, DEC-240](../../DECISIONS.md#dec-xxx-open-vragen-beantwoord-door-de-regie).

**Deze antwoorden gaf de regie op verzoek van de eigenaar op 28 december 2026.** Michel typte die dag:
"36 vragen moet joj zo goed mogelijk voor mij beantwoorden". De regie gaf daarop voorlopige antwoorden
op de 36 vragen over de app en schreef erbij dat ze de 19 vragen over de server en de vragen over boeken
op dezelfde manier zou beantwoorden. Daarna typte hij: "Doe ondersoek naar wat het beste antwoord is en
beantwoord ze dan zelf".

- **De 36 appvragen vallen onder zijn opdracht.**
- **De andere 39 antwoorden** (19 over Pleya Server en Pleya Web, 15 over e-books en audioboeken, 5 uit
  het onderzoek naar opensourceprojecten) gaf de regie in dezelfde lijn. Dat is de lezing van de regie,
  gebaseerd op haar aankondiging. Hij heeft die vragen niet apart gezien of bevestigd.
- **Zeven van die 39 zijn advies tot zijn bevestiging:** Server 5, 9, 12a, 12b en 19, Boek 1 en Boek 4.
  Ze voegen een nieuwe functie toe of wijzigen een eerdere keuze van hem. Server 12a en 12b zijn twee
  delen van dezelfde vraag. Zolang hij een antwoord niet zelf heeft bevestigd, wordt er niets van
  gebouwd. De lijst staat op
  [Voor Michel](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md#bevestigen-voor-we-bouwen). Documenten,
  voorstellen en specs mogen eerder, en de lezerproef op een eigen branch ook.
- **De overige antwoorden** voegen geen productscope toe buiten een bestaand werkpakket en wijzigen
  geen eerdere keuze (bijvoorbeeld nee, later, de bestaande stand, of ja op iets binnen een bestaand
  pakket). Ze zijn een werkaanname van de regie.
- **Michel kan elk antwoord terugdraaien.** Noem het nummer, bijvoorbeeld "App 6 anders" of "Boek 4
  alleen EPUB".

Per vraag is eerst onderzocht wat de documenten, de code en openbare bronnen zeggen.

Vaktermen zoals venster, additief, Readium Locator en hash staan uitgelegd onder
[Woorden](PLAN.md#woorden) in het plan.

Zekerheid: **hoog** betekent dat documenten en code hetzelfde zeggen. **Middel** betekent dat een deel
een schatting is of dat het een smaakkeuze blijft. Een antwoord geeft geen toestemming om te mergen,
uit te rollen of uit te brengen; de regels daarvoor staan in het plan onder Harde grenzen.

## Blijft bij Michel

Deze punten kan niemand anders doen. De regie zet ze klaar, hij voert ze uit of zegt ja.

| Wat | Waarom alleen hij | Wat de regie klaarzet |
| --- | --- | --- |
| De proef op de Apple TV: sluit Menu het spelerpaneel (App 4) | Alleen op zijn toestel te zien | Niets; het is stap A1 van de [toestelronde](../2026-12-21-pleya-afmaken/TOESTELRONDE.md), 5 minuten |
| De toestelronde, de ronde op de Mac en de hardwareronde P7 (Server 17) | Echte toestellen | De stappen zo opgeschreven dat een doorloop voor beide telt |
| Privacylabels invullen en indienen bij Apple (App 10) | Zijn account en zijn verklaring | Een invullijst per label en bijgewerkte notities voor de beoordelaar |
| De jurist benaderen en betalen (App 3) | Kost geld, opdracht aan een externe partij | Het dossier met de tien vragen, verzendklaar |
| De Android-prompt plakken op de Mac (App 26) | De sessie draait op zijn Mac | De prompt staat klaar |
| De controle bij zijn netwerkdienst en zijn eigen monitor (App 36) | Zijn accounts | Niets; R1 gaat mee in de P7-ronde |
| Elke uitrol naar zijn echte server, per bundel (Server 1, 3) | Zijn server; per bundel een eigen ja | Testserver, back-up van hooguit 24 uur, hersteltest |
| Geplande scans aanzetten op zijn echte server (Server 2) | Instelling op zijn server | Een meting op de testserver en de ene zin met waar de instelling staat |
| Bestemming en sleutelplek van de back-up buiten huis (Server 4) | Zijn opslag en zijn kluis | Een stappenlijst en een hersteltest vanaf de kopie |
| Thuis rechtstreeks kijken: lokale regel of publiek record (Server 14) | Zijn router en DNS | De meetprompt P5 |
| De sleutel voor ondertitels zoeken invoeren | Zijn account | De functie tegen een nagebootste dienst |
| Prijs en Free of Pro bevestigen, voor het indienen bij Apple (App 1) | Zijn inkomen; DEC-222 hield dit bij hem | De werkaanname "eerste release gratis"; daar wordt op gepland |
| De boekenmeting op zijn iPhone, Apple TV en Mac (Boek 2) | Eerdere besluiten eisen echte toestellen | Een voormeting op nagebootste toestellen en de stappen in de toestelronde |
| Het boekenvenster openen: ja of nee, na de meting (Boek 3) | DEC-183 vraagt een afzonderlijk besluit | Het venstervoorstel met een akkoorde aanvalsgerichte review |
| Een blik op het inlogscherm: northstar 17 naast voorstel I10 (App 6) | Het goedgekeurde ontwerp is van hem | De twee beelden naast elkaar |
| De proef met zijn echte Plex-account voor A-02 | Zijn account | Een eigen opdracht, later |

## App (36)

| # | Vraag in gewone taal | Antwoord | Reden in een regel | Zekerheid | Wat het vrijmaakt |
| --- | --- | --- | --- | --- | --- |
| 1 | Wat kost Pleya en wat is gratis? (V20) | **Werkaanname, wacht op zijn bevestiging:** de eerste publieke release is gratis. Prijs en Free of Pro bevestigt Michel zelf voor het indienen | Er bestaat geen uitgewerkt prijsvoorstel; de site zegt al gratis tijdens de beta; het is omkeerbaar | hoog voor de inhoud; middel of Michel het zo wil | Er hoeft nu geen aankoopcode gebouwd te worden |
| 2 | Mag aankoop en herstel (E-03) na de release? | Ja | Een gratis versie heeft geen aankoopcode nodig; die meesturen is juist een risico bij de beoordeling | hoog | Het grootste bouwblok valt uit het pad |
| 3 | De jurist nu inschakelen? (R5) | Ja. Benaderen en betalen blijft bij Michel; de regie zet de tien vragen klaar | Negen van de tien vragen gelden ook voor een gratis app | hoog | E-02 kan door; indienen wacht op de toets |
| 4 | Sluit Menu het spelerpaneel op de Apple TV? (A1) | Blijft bij Michel | Alleen op zijn toestel te zien | n.v.t. | Tot de uitslag start er geen spelerwerk |
| 5 | Is de eerste toestelronde de eindronde? | Nee, het is een tussenronde, op de build na 474. Er komt een slotronde op de versie die naar Apple gaat, voor alles wat daarna is gebouwd | Na 474 kwam er al code bij; de ingediende versie moet de geaccepteerde zijn | hoog | De toestelronde kan beginnen zonder te wachten op de laatste code |
| 6 | Inlogscherm iPhone: welk ontwerp? (V23) | **Werkaanname:** bouwen volgens voorstel I10, vier soorten servers gelijkwaardig, elk met een regel uitleg. Northstar 17 blijft het goedgekeurde ontwerp tot Michel de twee beelden heeft gezien | Northstar 17 noemt Emby niet en maakt een server de hoofdknop; dat leidde eerder tot afwijzingen bij Apple | middel | Scherm 17 en het iPhone-deel van A-09, na zijn blik |
| 7 | Mag een geleende Plex-verbinding opnames beheren? (V2) | Nee, alleen kijken | Lenen is kijken; anders kan iemand opnames van een ander wissen | hoog | De rest van A-02 |
| 8 | Akkoord met de vijf profielkeuzes K3, K4, K6, K7, K8? (V2b) | Ja, alle vijf | Elk punt maakt het strenger of gelijker tussen servers | hoog | De vervolgpunten van A-02; K3 en K4 voor de release |
| 9 | Wacht de release op alle reparaties voor Plex, Jellyfin en Emby? | Gesplitst. De reparaties zijn gemerged. De release wacht alleen op de pakketcontrole en de beveiligingsmeldingen | De rest van de lijst raakt geen gegevens en geen veiligheid | hoog | A-26 houdt de release niet langer breed op |
| 10 | Wie vult de privacylabels in en dient in? (R6) | Blijft bij Michel | Zijn account en zijn verklaring | hoog | De regie maakt de invullijst |
| 11 | Akkoord met F4 tot en met F9 voor filters? (V4) | Ja. F9 (iPad en desktop) na de release | Zelfde patroon als zijn vier eerdere keuzes; F9 is nieuw schermwerk | hoog | A-06 en A-13 |
| 12 | Een audiospoor zonder taalcode onthouden op naam? (V41) | Ja, alleen bij een exact gelijke en unieke naam | Hij gaf de richting al; de strikte regel voorkomt een verkeerd spoor | middel | Een kleine bouw onder A-12 |
| 13 | Een serie altijd als een rij, ook over twee servers? (V43) | Nee, na de release opnieuw bekijken | Het kost opslagruimte en is niet netjes terug te draaien, voor een randgeval | hoog | Geen werk nu |
| 14 | Melden dat de lijst met taalkeuzes vol is? (V44) | Ja | Wat stil wegvalt hoort gemeld | hoog | Een regel tekst |
| 15 | Mag het starten vervallen als je naar een andere pagina gaat? (V29) | Ja | Het maakt de bestaande regel rond | hoog | A-12 |
| 16 | Mag de donkere waas achter de titel hoger beginnen? (V30) | Ja | Leesbaarheid | hoog | Home en titelpagina. Niet gebouwd (REL-7): hoger beginnen blijkt niet genoeg; de open keuze is de dichtheid, zie V30 in [VOOR-MICHEL](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md) |
| 17 | Licht thema bij een wit filmlogo? (V31) | Gewone letters | De enige vorm die altijd te lezen is | hoog | A-10 |
| 18 | Mag Zoeken melden dat er iets kan ontbreken? (V33) | Ja | De kijklijst doet het al | hoog | A-13 |
| 19 | Mag de afmeldvraag zeggen dat downloads blijven staan? (V34) | Ja | Het gaat om ruimte op het toestel | hoog | Een zin |
| 20 | Downloads aanvullen over mobiel? (V38) | Alleen ondertitels over mobiel | Klein en nodig om te kijken; plaatjes kunnen wachten | middel | A-08 |
| 21 | Externe spelers: tussenkoppen boven de kaart? (V45) | Ja | Gelijke opbouw op gelijke schermen | hoog | Een klein schermpunt |
| 22 | Links van Tautulli en Aanvragen mee via iCloud? (V5) | Ja in principe, na de release en niet via de oude PR | Het is gemak; het raakt inloggegevens en vraagt een eigen opzet | middel | Niets voor de release |
| 23 | Afleveringen zonder bewijs op nummer blijven koppelen? (V7) | Ja | Strenger zou gewone series ontkoppelen | hoog | DEC-220 kan bevestigd worden |
| 24 | Simkl: ombouwen of schrappen? (V25) | Niet ombouwen. Schrappen na de release | Het staat uit in elke uitgave; schrappen raakt veel gedeelde code | hoog voor niet ombouwen, middel voor het moment | Geen werk voor de release |
| 25 | Geldt "eigen werk" voor Big P ook voor code en mockups? (E-05) | Nee, alleen beelden en stem (en naam en figuur) | De code is verweven met de rest van de app | hoog voor code, middel voor mockups | Het papieren deel van E-05 |
| 26 | Plakt Michel de Android-prompt? (P2) | Blijft bij Michel | De sessie draait op zijn Mac | hoog | Android wacht hierop, de release niet |
| 27 | Ondertitels bij breedbeeld op Android even groot? (V8) | Ja | Gelijk aan Apple TV | hoog | Klein werk na de Android-uitgave |
| 28 | Aan de zes Android-keuzes voor later nu niets doen? (V9) | Ja | Bijwerken, niet uitbreiden | hoog | Geen werk |
| 29 | Een vaste proefbouw voor Windows? (V40) | Ja | Anders zie je een breuk pas bij de uitgave | hoog | Een kleine workflow |
| 30 | Nieuwere spelerbouw voor Windows? (V39) | Wachten | Een eigen kopie is blijvend onderhoud | hoog | Geen werk |
| 31 | Is Windows een doel van de eerste release? | Nee, Windows komt erna | De keuze van 21 december noemt de App Store | hoog | Windows staat los van de release |
| 32 | Oude PR's #534 en #469 sluiten? (V6) | Ja | Het gedrag staat niet in de app; de branches blijven staan | hoog | REG-02 |
| 33 | Mag het verslag van de Mac-ronde (#883) gemerged? (V42) | Ja, na review | Een verslag merget niet zonder review van een andere stoel | hoog | REG-02 |
| 34 | Mag #802 dicht? | Ja, sluiten zonder mergen | Het verslag is achterhaald door de uitrol van 26 december | hoog | REG-02 |
| 35 | Mag Emby op de privacypagina erbij? (V35) | Ja | De app kan het al; de pagina hoort dat te zeggen | hoog | E-04, gaat mee in de juridische toets |
| 36 | Controle bij de netwerkdienst en de monitor gedaan? (R1, R2) | Blijft bij Michel | Zijn accounts | hoog | R1 gaat mee in de P7-ronde |

De antwoorden 32, 33 en 34 gelden als het ja van Michel voor #534, #469, #883 en #802. Ze zijn in deze
PR niet uitgevoerd; ze staan in het plan als volgende stap.

## Pleya Server en Pleya Web (19)

| # | Vraag in gewone taal | Antwoord | Reden in een regel | Zekerheid | Wat het vrijmaakt |
| --- | --- | --- | --- | --- | --- |
| 1 | Mag de nieuwe versie naar de echte server? | Blijft bij Michel, per bundel. Advies: ja, na een volledig geslaagde proef op de testserver | Het ja van eerder gold alleen voor bundel 2 en 3 | hoog | Bundel 4 kan tot aan de uitrol worden klaargezet |
| 2 | Geplande scans aanzetten, elke 6 uur? (V36) | Aanzetten blijft bij Michel. Advies: ja | Zonder dit werken direct scannen en de snelle melding daar niet | middel, de belasting is niet gemeten | De meting op de testserver |
| 3 | Bijgewerkte serverpakketten uitrollen? (V10) | Uitrollen blijft bij Michel. Advies: ja, als eigen stap na bundel 4 | Dan is bij een fout duidelijk wat de oorzaak is | middel | Review, merge en proef op de testserver |
| 4 | Back-up buiten huis: waarheen, en waar de sleutel? (V22) | Blijft bij Michel. Advies: automatisch en versleuteld; de sleutel in een kluis die niet op de server staat, plus een papieren kopie | Alleen een automatische kopie blijft vers | hoog op de vorm | Een stappenlijst en een hersteltest |
| 5 | Een passkey verwijderen: wat is nodig? (V24) | **Advies, wacht op zijn bevestiging.** Wachtwoord, plus 24 uur wachttijd voor zware acties met een nieuwe passkey, en een melding aan alle beheerders. **Dit wijkt af van het advies dat eerder op zijn lijst stond** (ook een bevestiging met een passkey, met een herstelroute) | Niemand raakt buitengesloten na een verloren toestel | middel | S16.3, als de review het zuiver toevoegend noemt; anders terug naar Michel |
| 6 | Profielfoto in Pleya Web? (S7.2) | Na de app-release, als eigen regel | De timing was al gedelegeerd; schrappen is niet nodig | hoog | S7.2 kan sluiten zonder de avatar |
| 7 | Mag S16 dicht zonder proef met een echte agentclient? | Ja, sluiten met twee benoemde resten | Zijn twee eerdere uitspraken laten geen andere lezing toe; de functie staat uit | middel tot hoog | S16 in bundel 10 |
| 8 | Wie beoordeelt de vier webschermen? (S8.7) | Een onafhankelijke beoordelaar, met een veto voor Michel in de toestelronde | Het ontwerp is al door hem goedgekeurd | middel | S8.7 |
| 9 | Namen uit eigen bestanden koppelen aan de metadatabron? (V16) | **Advies, wacht op zijn bevestiging.** Ja, alleen bij een eenduidige naam. Foto's pas bij eerste gebruik | Geen verkeerde persoon, geen blijvende last op de server | middel tot hoog | S28.5 en de rest van S28.6 |
| 10 | Ondertitels zoeken: met of zonder account? (V26) | Variant A, alleen een sleutel | B kan later; C nooit | hoog | S28.15 in vorm A |
| 11 | Spoelplaatjes met een schakelaar uit; zoeken voor andere profielen? (V17, V18) | V17 klopt. V18 nee, voorlopig alleen de beheerder | Het is de bestaande stand | hoog | S28.11 |
| 12a | Intro en aftiteling overslaan? (V11) | **Advies, wacht op zijn bevestiging.** Ja, alleen via hoofdstuknamen in het bestand | De zware vorm kost blijvend rekentijd op de server | middel | Nieuwe regel in S28, na de hoofdstukken |
| 12b | Een rij trailers en extra's? (V12) | **Advies, wacht op zijn bevestiging.** Ja, alleen uit lokale mappen | Geen trailers van internet | middel | Nieuwe regel in S28, na golf 3 |
| 12c | Live tv en opnemen? (V13) | Nee | Zeer groot; Plex blijft draaien | hoog | Uitkomst met datum |
| 12d | Lijsten die zichzelf vullen? (V14) | Later | Eerst de gewone lijsten sluiten | middel | Uitkomst met datum |
| 12e | Discord-status bij Pleya Server? (V15) | Nee | Het deelt wat je kijkt met een dienst van buiten | hoog | Uitkomst met datum |
| 13 | Wat moet er bij de web-app? (V37) | Installatieknop ja. Meldingen later. Offline kijken en bijwerken op de achtergrond nee | De knop bewaart niets; de rest vraagt nieuwe opslag of geheimen | hoog | Een kleine taak onder S7.7 |
| 14 | Thuis rechtstreeks: lokale regel of publiek record? (V21) | Blijft bij Michel, na de metingen | Router en DNS | hoog voor eerst meten | De meetprompt P5 |
| 15 | Welke volgorde na de bewijsronde? | Eerst bundel 6, met het venstervoorstel voor golf 3 ernaast. Dan S28 | Het volgt de regel van een implementatie per stroom | hoog | Bundel 6, dan bundel 8 |
| 16 | De proef zonder Plex houden? | Ja, als sluitstuk op de testserver | Het is het enige bewijs dat de server op eigen benen staat | hoog | S15.5 in bundel 10 |
| 17 | De hardwareronde P7 meedoen in de toestelronde? | Blijft bij Michel. Advies: ja | Zelfde toestellen, zelfde avond | hoog | De release bij Apple |
| 18 | Realtime, server delen, meldingen van Aanvragen, geluidssterkte? | De eerste drie niet nu. Geluidssterkte: alleen het meetdeel, na bundel 6, standaard uit | Het volgt de besluiten van 21 december | middel tot hoog | C-04 D3 en D4 |
| 19 | Uitzenddatum tonen en nummer gebruiken bij koppelen? | **Advies, wacht op zijn bevestiging.** Datum tonen: ja. Nummer bij koppelen: nee. Dat is smaller dan regel S28.1 in de masterlijst nu zegt | Het nummer is nu alleen van de plaats afgeleid en bewijst niets | hoog voor het nee, middel voor het ja | Het app-deel van S28.1 |

Vraag 12 telt in de lijst als een vraag met vijf delen.

## E-books en audioboeken (15)

| # | Vraag in gewone taal | Antwoord | Reden in een regel | Zekerheid | Wat het vrijmaakt |
| --- | --- | --- | --- | --- | --- |
| 1 | Wanneer beginnen we aan boeken? | **Het bouwen is advies, wacht op zijn bevestiging.** Voorbereiden nu: de oude branch herijken, het venstervoorstel, de lezerproef. Bouwen na serverbundels 4 tot en met 6; in de rij van het plan na bundel 8 | Voorbereiden is documentwerk en mag vooruitlopen | hoog | Bundels B0, B2 en B2p |
| 2 | De meting op toestellen | **Blijft bij Michel.** De meting op een echte iPhone, Apple TV en Mac blijft de poort; ze gaat mee in de toestelronde. Advies van de regie: een Mac-sessie doet eerst een voormeting op nagebootste toestellen, als voorbereiding. Die sluit de poort niet | Eerdere besluiten eisen echte toestellen; de toestelronde komt ruim voor de bouw | hoog | De voormeting van bundel B1 |
| 3 | Mag het boekenvenster open zonder apart ja? | **Blijft bij Michel:** ja of nee, na de meting. Advies van de regie: ja, zodra de meting binnen is en een aanvalsgerichte review het voorstel akkoord vindt, alleen additief | DEC-183 vraagt een afzonderlijk besluit; het voorstel voegt alleen toe, achter eigen vlaggen | hoog voor het advies | Het venstervoorstel schrijven mag nu; bundel B3 wacht op zijn ja |
| 4 | Welke formaten? | **Advies, wacht op zijn bevestiging.** Golf 1: EPUB, PDF en CBZ. Golf 2: CBR, vaste opmaak, MOBI en AZW3 via omzetten. Nooit KFX, AAX of ontsleutelen | Het is de gedeelde set van de grote projecten, met vrije lezers | hoog | Het model is vanaf het begin werk, editie, bestand |
| 5 | Beveiligde boeken? | Niet ondersteunen, met een nette melding | Geen enkel onderzocht project ontsleutelt zelf | hoog | De spec van de boekenlezer op de server |
| 6 | Waar lees je in de eerste versie? | Eerst browser, iPhone en iPad. Daarna Android. Op de Mac via de weblezer. Geen lezer op tv in golf 1 | De leesbibliotheek uit het onderzoek kent geen Mac en geen tv | middel | Bundels B8, B9, B10 |
| 7 | Offline lezen in de app? | Eerst alleen online. Offline later, met een eigen ontwerp en vrijgave | Het is niet ontworpen en niet vrijgegeven | hoog | Geen werk in golf 1 |
| 8 | Downloaden in de browser? | Ja | Het staat zo in het goedgekeurde ontwerp | hoog | Bundel B5 |
| 9 | De drie schermen zonder ontwerp? | Alleen boekeninstellingen nu ontwerpen; de andere twee later | Downloads hangt aan offline, aanbevelingen staat buiten de eerste fase | hoog | Bundel B11 |
| 10 | De oude boekenbranch? | Overzetten naar een verse branch, niet mergen | De branch loopt 4798 commits achter | hoog | Bundel B0 en B9 |
| 11 | Boekgegevens van internet? | Later, als apart besluit. Dan Open Library eerst. Geen Google Books en geen ComicVine zolang de voorwaarden een betaalde app uitsluiten | De gegevens uit het bestand zijn genoeg om te beginnen | hoog | Geen werk in golf 1 |
| 12 | Audioboeken: welke bron? | Alleen de eigen Pleya Server | Een externe server mag niet worden aangenomen | hoog | De spec D-04 |
| 13 | Audioboeken: wat in de eerste versie? | Afspeelsnelheid en slaaptimer ja. Bladwijzers later | De eerste twee zijn klein en gangbaar | middel | De spec D-04 |
| 14 | Audioboeken: plek in de app? | Onder Boeken | Een werk kan een leesuitgave en een luisteruitgave hebben | middel | Het ontwerp D-05 |
| 15 | Mag de spec voor audioboeken nu geschreven worden? | Ja | Het is alleen documentatie en raakt geen venster | hoog | Bundel AB1 |

## Uit het onderzoek naar opensourceprojecten (5)

De onderbouwing staat in het [boekenonderzoek](BOEKEN-ONDERZOEK.md).

| # | Vraag in gewone taal | Antwoord | Reden in een regel | Zekerheid | Wat het vrijmaakt |
| --- | --- | --- | --- | --- | --- |
| 1 | Gaat audio mee in golf 1? | Nee | Audioboeken hebben een eigen spoor met spec en ontwerp | hoog | Golf 1 blijft klein |
| 2 | Hoe herkent de server een boek dat verplaatst is? | Op grootte plus een gedeeltelijke hash, met een prullenbak voor verdwenen boeken. Volledig hashen als achtergrondtaak. **Dit wijkt af van het onderzoek,** dat grootte plus volledige hash adviseert; de review van het venstervoorstel toetst de kans dat twee verschillende boeken dezelfde uitkomst geven | Volledig hashen is zwaar op een grote bibliotheek en mag de zichtbaarheid niet ophouden | middel | Het venstervoorstel |
| 3 | Hoe bewaren we de leespositie? | Als Readium Locator, per gebruiker en editie. De nieuwste tijdstempel wint; een oudere schrijfactie wordt geweigerd. Bijgesteld op 28 december 2026: de beslisregel blijft die van DEC-183, zie het [venstervoorstel, 4.5](BOEKEN-VENSTERVOORSTEL.md#45-pakket-f-leespositie-en-verder-lezen) | Het is het enige model dat meerdere servers en lezers delen | hoog | Het venstervoorstel, pakket F |
| 4 | OPDS en KOSync? | Na golf 2 | Eerst de eigen lezers | hoog | Geen werk in golf 1 |
| 5 | Wat moet de lezerproef beantwoorden? | Drie vragen: werkt de leesbibliotheek voor de browser in Pleya Web, is het pakket voor de app volwassen genoeg, en wat doen we op de Mac | De keuze van de lezer verschilt per platform | hoog | Bundel B2p |

**Licenties.** Pleya valt zelf onder GPL-3.0. Wat dat betekent voor de leesbibliotheken staat in het
[boekenonderzoek](BOEKEN-ONDERZOEK.md#lezers-en-licenties). Dat is een inschatting van de regie en geen
juridisch advies; het gaat mee in de vragen aan de jurist.

## Waar een antwoord een eerder besluit raakt

Het volledige overzicht staat in het
[besluit DEC-240](../../DECISIONS.md#dec-xxx-open-vragen-beantwoord-door-de-regie). Geen van deze punten is apart
aan Michel gevraagd. Kort:

- App 1 en 2: de prijs bleef in DEC-222 bij Michel en blijft daar. "Eerste release gratis" is een
  werkaanname; hij bevestigt prijs en Free of Pro zelf voor het indienen.
- App 5: vult keuze 4 van 21 december aan (een grote acceptatieronde) met een slotronde.
- App 6: bouwt als werkaanname volgens voorstel I10; northstar 17 wordt pas vervangen na zijn blik.
- Server 5: wijkt af van het advies over de passkey dat eerder op zijn lijst stond.
- Server 19: versmalt regel S28.1 van de masterlijst (het nummer niet gebruiken bij koppelen).
- App 8: K6 vervangt DEC-075 voor kopieën op de server van een ander.
- App 9: vervangt punt 5 van de roadmapafwijking van 22 december (A-26).
- App 23: bevestigt DEC-220.
- Server 9: vervangt DEC-153 punt 3 deels.
- Server 12a en 12b: nieuwe scope in S28.
- Boek 1: boeken eerder voorbereiden dan de volgorde van DEC-150. Dat besluit gaf het naar voren halen
  aan Michel zelf.
- Boek 2 en 3: wijzigen niets. De meting op echte toestellen en het besluit over het venster blijven
  bij hem.
- Boek 4: meer formaten dan het voorstel voor de eerste boekenfase noemt (alleen EPUB).
- Boek 15: de spec voor audioboeken nu, niet pas in fase 5.
