# Voor Michel

Bij het [plan Pleya afmaken](PLAN.md) en het
[mandaatbesluit](../../DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden). Hier staat alleen wat op
Michel wacht. Al het andere loopt door zonder hem. De lijst wordt per bundel bijgewerkt; status van
werk staat in de registers, niet hier.

Stand: 25 december 2026.

<a id="nu"></a>

Vier delen, in de volgorde waarin je ze het handigst afhandelt:

1. [Plakken op de Mac](#1-plakken-op-de-mac): twee prompts nu, één keer herhalen, één kleine.
2. [Vragen](#2-vragen): antwoorden kan met alleen het nummer, bijvoorbeeld "V1 ja, V2 nee".
   "Alles volgens advies, behalve ..." is ook goed.
3. [Toestelronde](#3-toestelronde): kijken en proberen op je toestellen.
4. [Buiten de code](#4-buiten-de-code): wat alleen jij kunt regelen.

Heb je weinig tijd? Plak de twee prompts en beantwoord V2 en V20. Daar wacht het meeste op.

## 1. Plakken op de Mac

Je start een sessie op je Mac, plakt de prompt en hoeft er niet bij te blijven.

| # | Wanneer | Prompt | Wat er gebeurt |
| --- | --- | --- | --- |
| P1 | Nu; niet vóór 25 december 04:00 | [Bundel 2 en 3](prompts/bundel-2-en-3-zonder-michel.md) | De sessie zet bundel 2 (gegevens van Pleya Server in de app) op je echte server. Je ja daarvoor is [vooraf gegeven](../../DECISIONS.md#dec-xxx-altijd-testflight-en-ronde-zonder-michel) |
| P2 | Nu, in een eigen sessie | [Android, fase 4](prompts/android-fase-4-zonder-michel.md) | De sessie bouwt de Android-app, proeft hem op een nagebootste telefoon en tv en zet hem klaar naast de versie die er nu staat. Niemand krijgt een melding en de downloadknop verandert niet |
| P3 | Een dag na P1 | [Bundel 2 en 3](prompts/bundel-2-en-3-zonder-michel.md), dezelfde prompt nog een keer | Bundel 3 (snellere meldingen) komt op je echte server |
| P4 | Wanneer het uitkomt | De controleprompt uit PR #721 | Rapport over de instellingen voor agents op je Mac; stuur dat terug |
| P5 | Later, je krijgt de prompt | Metingen op de NAS voor thuis rechtstreeks kijken (C-07, fase 0) | Daarna kun je V21 beantwoorden |

**Goed om te weten bij P1 en P3**

- De sessie gebruikt de back-up die je server 's nachts zelf maakte, als die geslaagd is en hooguit
  24 uur oud. Voor de hersteltest staat tijdelijk een kopie van je hele database op de testserver; daarna
  haalt ze die weg.
- Gaat het mis nadat de database is bijgewerkt, dan stopt ze en zet ze niet zelf terug. Volledig
  terugzetten is niet geoefend, want die proef is op jouw verzoek
  [vervallen](../../DECISIONS.md#dec-xxx-proeven-vervallen).
- Bundel 3 bevat twee dingen. De server scant een bibliotheek kort nadat er een videobestand bij kwam
  (#797), en Apple levert de melding direct af en bewaart haar een uur
  ([besluit](../../DECISIONS.md#dec-xxx-push-bewaartijd), #796). Tot dan scant je server op vaste
  tijden, standaard elke 6 uur. Eerder sneller kan: in Pleya Web, onder beheer bij een bibliotheek, kun je
  het scaninterval korter zetten, tot elk uur.
- Wil je er wel bij zijn, dan zijn er de losse prompts voor [bundel 2](prompts/bundel-2-server-pariteit.md) en
  [bundel 3](prompts/bundel-3-snelle-meldingen.md). Daarin maak je zelf de back-up, start je de hersteltest
  en geef je apart je ja voor je echte server. De vergelijking met Plex zit alleen in de prompt van
  bundel 2; daarvoor zet je zelf een bestand met je Plex-token klaar.

**Goed om te weten bij P2.** Je weet niet of je de sleutel van de vorige versie nog hebt. De sessie kijkt
dat na op de vaste plek in de projectmap en stopt als hij er niet is of niet past. Dan hoor je wat er kan.

**Waar de bundels staan**

| Bundel | Stand |
| --- | --- |
| 1. G1 en de app-fixes van 21 en 22 december | Test en echte server bijgewerkt (de echte volgens PR #798, die nog open staat), build 472 in TestFlight. Alleen de toestelcontroles zijn open. [Verslag](../../qa/2026-12-23-bundel-1-g1.md), [prompt](prompts/bundel-1-g1-en-app-fixes.md) |
| 2. Gegevens van Pleya Server in de app, en de ondertitelgrootte | Volgens PR #798: de testserver is bijgewerkt en build 473 staat in TestFlight voor iPhone, Apple TV en Mac, met bijgewerkte testtips. Open: je echte server (P1) en het kijken op toestellen |
| 3. Snellere meldingen | Gemerged, nergens uitgerold (P3). Geen nieuwe build nodig |

## 2. Vragen

Zolang je niet antwoordt blijft alles zoals het nu is, tenzij er iets anders bij staat.

### Ja of nee

| # | Vraag | Advies | Wat er gebeurt |
| --- | --- | --- | --- |
| V1 | **Afspelen als de server niet antwoordt.** Druk je op Afspelen, dan vraagt Pleya eerst aan de server waar je gebleven was. Antwoordt die niet, dan wacht je nu 10 seconden of langer, in het ergste geval een paar minuten. Mag Pleya na 5 seconden een melding tonen met twee knoppen: "Blijf wachten" en "Nu afspelen"? | Ja | Bij "Nu afspelen" begint hij op de plek die het toestel zelf kent. Keek je op een ander toestel verder, dan kan die nieuwere plek verloren gaan als je doorkijkt. Blijft de server stil, dan speelt de film niet, wat je ook kiest. Kleine aanpassing op elk toestel (RESUME-PLAY1). Niet bewezen is dat dit jouw melding van 7 oktober verklaart |
| V2 | **Profielen en rechten (A-02).** Akkoord met de aanbevelingen bij [K1 tot en met K8](../2026-12-22-a-02-rechten/PLAN.md#keuzes-voor-michel)? Ze gaan over: wie een profiel beheert, een Plex Home-pincode offline, het kinderprofiel uitzetten, "profiel kiezen bij openen" uitzetten, opnameregels bij Live TV, een cijfer geven op andermans server, of een lokaal profiel op Plex als de geleende persoon telt, en de startrijen bij een geleende Plex-verbinding | Akkoord met alle acht aanbevelingen (bij K7 is dat: nee, zo laten). Noem de K's die je anders wilt | K1 en K2 zijn nodig voor de volgende stap van A-02 (de profielpoort). De andere zijn voor Live TV en vervolgpunten. Met K6 geef je een cijfer niet meer door aan kopieën op andermans server; dat herroept DEC-075 op dat punt |
| V3 | **Verder kijken op Apple TV.** Moet kort Select op een film direct afspelen? Nu opent de filmpagina | Ja | Kleine aanpassing na PR #754 |
| V4 | **Filters en sortering.** Akkoord met de aanbevelingen bij [F4 tot en met F9](../2026-12-22-filters-en-sortering/PLAN.md#fase-2-één-bediening-keuzes-voor-michel)? Ze gaan over: richting en pijl, één woord per begrip, wegtikbare filters boven het raster, zoeken in lange lijsten, je keuze onthouden per profiel, en Alle films en series op iPad en desktop | Akkoord met alle zes aanbevelingen. Noem de F's die je anders wilt | F9 (iPad en desktop) is het meeste werk. Bij nee blijft dat deel zoals nu |
| V5 | **Links van Tautulli en Aanvragen.** Mogen die, met de sleutel erin, via iCloud mee tussen je apparaten? | Ja, maar alleen via de iCloud-sleutelhanger en met een aangepaste tekst op de site | Dan hoef je ze niet per apparaat in te vullen. De rest van PR #623 wacht hierop |
| V6 | **Oude PR's #534 en #469 sluiten?** In #534 is gebouwd dat de gekozen kaart op Apple TV links blijft staan en de rij eronderdoor schuift, ook bij de laatste kaart. #469 is alleen een meting | Ja, tenzij je dat gedrag van #534 wilt | De branches blijven staan. Maar het gedrag van #534 staat niet in de app en komt er dan niet. Wil je het later toch, dan is dat veel werk, want de code eromheen is sindsdien veranderd |
| V7 | **Afleveringen zonder bewijs.** Kan Pleya niet zien of twee afleveringen dezelfde zijn, dan koppelt het op nummer. Zo laten? | Ja | Bij nee, dus strenger, verliezen veel gewone series hun gedeelde kijkstatus. Je antwoord bevestigt DEC-220 |
| V8 | **Ondertitels bij breedbeeld op Android.** Bij een breedbeeldfilm (2,39:1) zijn gewone ondertitels op Android TV ongeveer een kwart kleiner dan op Apple TV; op een gedraaide telefoon scheelt het ongeveer 7%. Even groot maken? | Ja, op tv en een gedraaide telefoon, niet op een telefoon rechtop | Kleine aanpassing na de Android-uitgave. De sessie van P2 maakt er beelden van, dus wachten mag |
| V9 | **Android, zes keuzes voor later** ([K2, K3 en K5 tot en met K8](../2026-12-24-android/DEKKINGSKAART.md#later-met-aanbeveling)). K2: Android TV standaard vindbaar als ontvanger voor de afstandsbediening. K3: Pleya Fly op Android. K5: kleine verschillen in de speler op Android TV, en de balk laten staan tijdens pauze. K6: de schuivende capsule in de bovenbalk. K7: de vormgeving van iPhone en iPad overnemen. K8: geluid laten doorspelen op de achtergrond. Akkoord om hier nu niets aan te doen? | Ja | Het blijft zoals nu en houdt de Android-uitgave niet op. K2 leggen we na een geslaagde proef (T9) opnieuw aan je voor; hij gaat niet vanzelf aan. K5 leggen we voor bij het werk aan de speler. K3 en K8 zouden eigen projecten zijn |
| V10 | **Server bijwerken.** Mag de bijgewerkte versie van Pleya Server uit het onderhoud ([A-26](KOPPELINGEN.md)) naar je echte server zodra hij klaar is? Voor de relay gaf je op 22 december al akkoord | Ja (advies van de regie) | Alleen na een geslaagde testronde, een verse back-up en een hersteltest, net als bij elke bundel. Je ja geldt voor deze ene versie. Bij nee vragen we het opnieuw als de versie er is |
| V11 | **Pleya Server: intro en aftiteling overslaan.** Erbij? | Ja, als eigen pakket na de hoofdstukken, en eerst de hoofdstuknamen uit het bestand benutten | Punt 1 van het [plan server-pariteit](../2026-12-22-server-pariteit/PLAN.md) |
| V12 | **Pleya Server: een rij trailers en extra's.** Erbij? | Ja, uit lokale extras-mappen | Punt 3 van hetzelfde plan |
| V13 | **Pleya Server: live tv en opnemen.** In de eerste versie? | Nee, later | Punt 15 van hetzelfde plan |
| V14 | **Pleya Server: lijsten die zichzelf vullen.** Nu erbij? | Nee, later | Punt 22 van hetzelfde plan |
| V15 | **Discord-status** ook als je iets van Pleya Server kijkt? | Nee | Punt 24 van hetzelfde plan |
| V16 | **Pleya Server: "meer van deze acteur".** Je besloot eerder dat acteurs en regisseurs uit je eigen .nfo-bestanden komen (DEC-153). Daardoor weet de server niet welke persoon bij TMDB bedoeld is, en werkt die pagina alleen voor titels zonder acteurs in de .nfo. Mogen we de namen uit de .nfo houden en er de gegevens van TMDB aan koppelen? | Ja, na de Mac-ronde | Bij ja vervangt het besluit DEC-153 punt 3 deels, en kunnen de persoonspagina en foto's van acteurs er komen (S28.5, S28.6). Bij nee blijft het zoals nu |
| V17 | **Pleya Server: plaatjes bij het spoelen.** Je zei op 22 december "Akkoord"; wij lezen dat als ja, met een schakelaar die uit staat tot jij hem aanzet. Klopt dat? | Ja | Alleen antwoorden als je het anders bedoelde (S28.11) |
| V18 | **Ondertitels zoeken op Pleya Server, ook voor andere profielen?** Nu alleen de beheerder, zoals bij Plex; dat bevestigde je op 22 december. Een gevonden ondertitel komt bij de titel voor iedereen en telt mee voor de limiet van jouw account | Voorlopig nee | Bij ja krijgt elk profiel een eigen daglimiet. Beter te beoordelen als de functie een tijd draait (golf 4 van hetzelfde plan) |
| V19 | **Kopie is geen kijkactie (X6).** Kijk je iets op Plex, dan neemt Pleya Server je stand over zonder dat als kijkbeurt te tellen. Deze wijziging staat al in de server, zonder dat jij erover besliste. Mag hij blijven? | Ja; het gaat om kloppende gegevens ([BESLUITEN.md](BESLUITEN.md), punt 8) | Bij ja leggen we het vast ([DEC-206](../../DECISIONS.md#dec-206-voorstel-een-kopie-op-pleya-server-is-geen-kijkactie)). Bij nee halen we het eruit, eerst uit de code en daarna van je servers. Dan telt een film die je op Plex uitkeek op Pleya Server weer als kijkbeurt, en neemt Pleya Server de plek van een half gekeken film niet meer over. Het kwam op 2 november op `main` met PR #579. Dat je echte server het draait leiden we af uit de verslagen; het is niet op de server nagekeken |

### Kiezen

| # | Vraag | Advies | Wat erop wacht |
| --- | --- | --- | --- |
| V20 | **Prijs en Free of Pro (E-01).** Wat kost Pleya en wat is gratis? ([BESLUITEN.md](BESLUITEN.md), punt 13) | Geen advies over de prijs; wel om dit als eerste zakelijke punt te kiezen | Aankoop en herstel (E-03), en daarmee de acceptatieronde en de release |
| V21 | **Thuis rechtstreeks kijken (B2, C-07).** Een lokale DNS-regel in je router of een publiek A-record? | Nog niet kiezen; eerst de metingen van P5 | Fase 1 van C-07 |
| V22 | **Back-up buiten de deur (S25.7).** Waar gaat de kopie heen, en waar bewaar je de sleutel? | Nog geen; het hangt af van welke opslag je hebt. Bewaar de sleutel in elk geval niet alleen op de NAS | S25.7. Zonder kopie buiten de NAS ben je bij brand of diefstal de database en de instellingen van Pleya Server kwijt |
| V23 | **Inlogscherm iPhone.** Northstar 17 zoals hij is (Plex, Jellyfin en Pleya Server als knoppen, Pleya Share en Lokale map eronder), of voorstel I10 (vier duidelijke keuzes met één regel uitleg en een herstelstaat, [UI-herziening](../2026-12-19-ui-herziening-plex.md))? | Nog geen; leg de twee beelden naast elkaar: [northstar 17](../../assets/ios-unified/northstar/17-inloggen.png) en [I10](../../assets/ui-herziening-2026-12/ios/I10b-inloggen.png) | Rij 17 van het [iOS-register](../../ios-unified-implementation-register.md) en het iPhone-deel van A-09 |
| V24 | **Een passkey verwijderen (G1).** Vraagt dat alleen je wachtwoord, zoals het contract nu zegt, ook een bevestiging met een passkey, of komt er een wachttijd of een melding aan de andere beheerders bij? | Ook een bevestiging, met een herstelroute via een andere beheerder | Dan is je wachtwoord alleen niet genoeg om een passkey te verwijderen. Vraagt een wijziging van het [G1-contract](../../pleya-server-mcp-g1-contract-proposal.md). Zonder herstelroute kan een huishouden met één beheerder na verlies van de passkey geen zware acties via een agent meer goedkeuren |
| V25 | **Simkl.** Ombouwen of schrappen? De huidige inlogvorm stopt naar verwachting rond april 2027 | Geen; Simkl staat uit in releases, dus niemand merkt het | Een regel van [A-26](KOPPELINGEN.md) |
| V26 | **OpenSubtitles, met of zonder je account.** A: alleen de sleutel, 5 ondertitels per dag, gedeeld met andere programma's bij jou thuis die OpenSubtitles gebruiken. B: de server gebruikt je wachtwoord één keer en bewaart alleen een tijdelijke inlog; af en toe log je opnieuw in. C: de server bewaart je wachtwoord, dat dan leesbaar op de server en in elke back-up staat | B; C raden we af | Zonder jouw keuze bouwen we A; B kan er later bij. Hoofdstuk 9 van het [voorstel](../../pleya-server-ondertitels-venstervoorstel.md) |

**Je hoeft nog niets te kiezen over** Aanvragen op de Apple TV in de vorm van de Regiekamer (A-21, onderdeel
C5): daar maken wij eerst een schermvoorstel voor.

## 3. Toestelronde

Alles wat je zelf moet zien of proberen. Wat nu kan staat bovenaan. Eén regel terug per punt is genoeg;
bij een fout graag met het lognummer.

### Kan nu

| # | Toestel | Wat je doet | Goed is |
| --- | --- | --- | --- |
| T1 | Apple TV | **Menu in de speler (PLR6).** Speel een aflevering van Plex of Jellyfin (Pleya Server levert geen intromarkers). Open het paneel, wacht tot Intro overslaan verschijnt en druk op Menu | Menu sluit het paneel. Dan was #439 de oplossing; anders volgt een eigen onderzoek |
| T2 | Apple TV | **Inlog na slaap.** Laat de Apple TV slapen en open Pleya daarna weer. Kan met build 471 of nieuwer | Je bent nog ingelogd |
| T3 | iPhone | **Inlog bij Pleya Server.** Log opnieuw in en gebruik de app een paar dagen | Je blijft ingelogd |
| T5 | Apple TV | **Ondertitels, build 473.** Speel een film met ondertitels en wissel de grootte | De gekozen grootte blijft staan. Ondertitels met eigen opmaak, zoals bij anime, volgen de grootte bewust niet; dat is geen fout |

### Eerst klaar laten zetten

Zeg het als je dit wilt doen. De testserver is alleen op de NAS zelf te bereiken; een sessie op je Mac zet
eerst de verbinding en een aparte, lege Pleya klaar ([prompt van bundel 2](prompts/bundel-2-server-pariteit.md), stap 8).
Je gebruikt hier dus niet je gewone app.

| # | Toestel | Wat je doet | Goed is |
| --- | --- | --- | --- |
| T4 | Mac | **Kijken tegen de testserver.** Log in die aparte app zelf in bij Plex en haal die verbinding daarna weg. Bekijk de labels, welke server voorgeselecteerd staat en of een aflevering op beide servers als dezelfde getoond wordt. **Markeer niets en speel niets af, van geen enkele server:** de app zet je stand door naar je echte Plex | De gegevens van Pleya Server kloppen |

### Na P1 en P3

| # | Toestel | Wat je doet | Goed is |
| --- | --- | --- | --- |
| T6 | iPhone en Apple TV | Na P1: bekijk de labels, speel één 4K-film op de Apple TV, start uit elke bibliotheek één titel en speel één titel in een lagere kwaliteit | Alles speelt en de labels kloppen |
| T7 | iPhone | Na P3: zet zelf één nieuw videobestand in een bibliotheek en noteer wanneer de melding komt. Doe het nog een keer met je iPhone een paar minuten in vliegtuigstand | De melding komt snel, met titel en poster, en na de vliegtuigstand alsnog |

<a id="eerst-dit"></a>

### Na P2: Android

T8 is nodig voordat de nieuwe versie op de downloadpagina komt. T9 en T10 kunnen in dezelfde ronde.

| # | Toestel | Wat je doet | Goed is |
| --- | --- | --- | --- |
| T8 | Eén Android TV en één telefoon | Zet de nieuwe versie over de oude heen | Je bent nog ingelogd en een film speelt |
| T9 | Android-telefoon en Apple TV | Open Pleya op de Apple TV. Open op de telefoon, op dezelfde wifi en met hetzelfde account, Mijn Pleya en dan Afstandsbediening. Verbind en druk een paar knoppen | De Apple TV staat binnen tien seconden in de lijst en luistert. Blijft de lijst leeg, zeg dat dan |
| T10 | Android TV en telefoon | Zet ondertitels tijdens een film op Groot, stop, en start een andere film met ondertitels | Die staan meteen groot |

### Zodra je een build met #826 hebt

| # | Toestel | Wat je doet | Goed is |
| --- | --- | --- | --- |
| T11 | Apple TV of Android TV | **Korte code voor Plex.** Neem een tv waar opnieuw inloggen geen kwaad kan. Log twee keer in: één keer door op je telefoon of computer naar `plex.tv/link` te gaan en de code van vier tekens van de tv in te vullen, en één keer met de QR. Kies bij één van de twee eerst Ander account. Druk ook een keer op Menu (Android TV: Terug) terwijl de vraag er staat. Stuur geen foto van de code mee | De tv vraagt beide keren "Inloggen als" met jouw naam en na Doorgaan ben je ingelogd. Ander account geeft een nieuwe code. Na Menu ben je niet ingelogd |

### Later, in één grote ronde

Fase 3 van het plan. Je krijgt daar één lijst voor; nu hoef je niets te doen.

- De [toestelcontroles van bundel 1](../../unified-2026-closure.md#toestelcontroles-bundel-1) op iPhone,
  iPad, Apple TV en Mac.
- De [macOS-acceptatielijst](../../unified-2026-closure.md#macos-acceptatielijst). Nieuw sinds 25 december.
- De [PS-5-ronde](../../qa/ps5-hardware-round.md) (P7). Die is over tijd en houdt de publieke release tegen.
- Een proef met je echte Plex-account voor [A-02](../2026-12-22-a-02-rechten/PLAN.md) (F9 in dat plan).
- De acceptatieronde zelf, op Apple TV, iPhone, iPad en Mac.

## 4. Buiten de code

| # | Wat | Wanneer | Waarvoor |
| --- | --- | --- | --- |
| R1 | **Cloudflare.** Controleer dat `/pleya/v1/*` op `web.pleya.app` langs geen inlogpoort (Access) gaat | Nu, een paar minuten | Dan weten we dat het verversen van je inlog niet wordt omgeleid ([`STATUS.md`](../../../STATUS.md)) |
| R2 | **Je eigen monitor.** Voeg Trakt, Simkl, Seerr, Tautulli, OpenRouter en Ollama toe aan je compatibiliteitsmonitor | Wanneer het uitkomt | Wijzigingen bij die diensten op tijd zien ([koppelingen](KOPPELINGEN.md)) |
| R3 | **OpenSubtitles.** Maak een gratis account op opensubtitles.com, maak in je profiel een API-sleutel en voer die zelf in bij het beheer van Pleya Server. Niet in een chat of bestand | Pas als de functie er is | Ondertitels zoeken op Pleya Server ([voorstel](../../pleya-server-ondertitels-venstervoorstel.md)) |
| R4 | **OpenSubtitles bij een publieke release.** Krijgen anderen Pleya Server, dan eist OpenSubtitles één sleutel voor Pleya zelf; gebruikers mogen er niet zelf een hoeven maken. Met een gratis sleutel moet "Subtitles provided by OpenSubtitles.com" in de app staan | Voor een publieke serverrelease | Tot dat geregeld is blijft ondertitels zoeken uit in elke versie die anderen krijgen |
| R5 | **Juridische toets** (E-02, E-05) | Voor de publieke release | Licenties, voorwaarden en privacy |
| R6 | **App Review en de privacylabels** in App Store Connect | Aan het eind, na de acceptatieronde | Indienen bij Apple |

**Beveiligingsmeldingen van GitHub.** Die stonden nog nergens ingepland. Ze worden uitgezocht; je hoeft
er nu niets voor te doen.
