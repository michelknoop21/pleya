# Voor Michel

Bij het [plan Pleya afmaken](PLAN.md) en het
[mandaatbesluit](../../DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden). Hier staat alleen wat op
Michel wacht. Al het andere loopt door zonder hem. De lijst wordt per bundel bijgewerkt; status van
werk staat in de registers, niet hier.

Stand: 26 december 2026.

<a id="nu"></a>

Vier delen, in de volgorde waarin je ze het handigst afhandelt:

1. [Plakken op de Mac](#1-plakken-op-de-mac): nu P1, P2 en P6. Verder één keer herhalen, met een
   aanvulling (P3), en één kleine (P4).
2. [Vragen](#2-vragen): antwoorden kan met alleen het nummer, bijvoorbeeld "V4 ja, V5 nee".
   "Alles volgens advies, behalve ..." is ook goed.
3. [Toestelronde](#3-toestelronde): kijken en proberen op je toestellen.
4. [Buiten de code](#4-buiten-de-code): wat alleen jij kunt regelen.

Heb je weinig tijd? Plak P1, P2 en P6 en beantwoord V20 en V2. Daar wacht het meeste op.

## 1. Plakken op de Mac

Je start een sessie op je Mac, plakt de prompt en hoeft er niet bij te blijven.

| # | Wanneer | Prompt | Wat er gebeurt |
| --- | --- | --- | --- |
| P1 | Nu | [Bundel 2 en 3](prompts/bundel-2-en-3-zonder-michel.md) | De sessie zet bundel 2 (gegevens van Pleya Server in de app) op je echte server. Je ja daarvoor is [vooraf gegeven](../../DECISIONS.md#dec-xxx-altijd-testflight-en-ronde-zonder-michel). Nieuw serverwerk wacht tot na P3: #841 (ondertitels) en #833 (de bijgewerkte versie uit V10) |
| P2 | Nu, in een eigen sessie | [Android, fase 4](prompts/android-fase-4-zonder-michel.md) | De sessie bouwt de Android-app, proeft hem op een nagebootste telefoon en tv en zet hem klaar naast de versie die er nu staat. Niemand krijgt een melding en de downloadknop verandert niet |
| P3 | Een dag na P1 | [Bundel 2 en 3](prompts/bundel-2-en-3-zonder-michel.md), dezelfde prompt nog een keer. **Plak de [aanvulling](#aanvulling-p3) mee** | Bundel 3 (snellere meldingen) komt op je echte server. Zonder de aanvulling slaat de sessie bundel 3 over |
| P4 | Wanneer het uitkomt | De controleprompt uit PR #721 | Rapport over de instellingen voor agents op je Mac; stuur dat terug |
| P5 | Later, je krijgt de prompt | Metingen op de NAS voor thuis rechtstreeks kijken (C-07, fase 0) | Daarna kun je V21 beantwoorden |
| P6 | Nu, in een eigen sessie | [Volgende TestFlight-build](prompts/volgende-build-testflight.md) | De sessie draait eerst drie proeven op een nagebootste Apple TV. Gaan die goed, dan maakt ze één build voor iPhone, iPad, Apple TV en Mac met alles van na build 473, zet hem met testtips in TestFlight en noemt je het buildnummer. Faalt de app in een proef, dan komt er geen build en krijg je een verslag. Hierop wachten de toestelronde, de site en het openzetten van de nieuwe Android-versie |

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
- Waarom P3 een aanvulling nodig heeft: de prompt stopt bundel 3 als er meer serverwerk meegaat dan was
  afgesproken (stap 1.4 van [bundel 3](prompts/bundel-3-snelle-meldingen.md)). Sinds #797 kwamen er in de
  mappen van de server en Pleya Web drie bij: #806, #821 en #845. Dat zijn alleen leesmij-teksten, een
  licentietekst en een test. De regel blijft staan; met de aanvulling zeg jij dat deze drie mee mogen.

  <a id="aanvulling-p3"></a>Zet deze tekst onder de prompt:

  ```text
  Eén aanvulling voor bundel 3, stap 1.4 van die opdracht: naast #794, #795, #796 en #797 mogen ook #806, #821 en
  #845 mee. Die wijzigen op de server en in Pleya Web alleen README-teksten, de licentietekst van de lettertypen en
  een test daarvoor. Controleer dat zelf met git diff --stat voordat je verdergaat. Staat er nog iets anders bij, dan
  geldt de regel uit het bestand: bundel 3 niet uitrollen en opschrijven wat het is.
  ```

- Tot P3 klaar is, komt er geen ander serverwerk op `main`. Daarom wachten #833 en #841 op P3.
- Wil je er wel bij zijn, dan zijn er de losse prompts voor [bundel 2](prompts/bundel-2-server-pariteit.md) en
  [bundel 3](prompts/bundel-3-snelle-meldingen.md). Daarin maak je zelf de back-up, start je de hersteltest
  en geef je apart je ja voor je echte server. De vergelijking met Plex zit alleen in de prompt van
  bundel 2; daarvoor zet je zelf een bestand met je Plex-token klaar.

**Goed om te weten bij P2.** Je weet niet of je de sleutel van de vorige versie nog hebt. De sessie kijkt
dat na op de vaste plek in de projectmap en stopt als hij er niet is of niet past. Dan hoor je wat er kan.

**Goed om te weten bij P6.** De sessie zet bij elke build die uitgaat een tag op de broncode. De knop Broncode in de app
wijst dan altijd naar iets wat te vinden blijft. De teksten op de
site lopen voor op build 473. De volgorde is: eerst deze build naar TestFlight, dan de site, dan pas de nieuwe
Android-versie open voor iedereen. Je Android-proef (E1 en F1) kan al eerder. De voorwaarde staat in rij E-04 van
[de roadmap](../../ROADMAP.md).

**Waar de bundels staan**

| Bundel | Stand |
| --- | --- |
| 1. G1 en de app-fixes van 21 en 22 december | Test en echte server bijgewerkt (de echte volgens PR #798, die nog open staat), build 472 in TestFlight. Alleen de toestelcontroles zijn open. [Verslag](../../qa/2026-12-23-bundel-1-g1.md), [prompt](prompts/bundel-1-g1-en-app-fixes.md) |
| 2. Gegevens van Pleya Server in de app, en de ondertitelgrootte | Volgens PR #798: de testserver is bijgewerkt en build 473 staat in TestFlight voor iPhone, Apple TV en Mac, met bijgewerkte testtips. Open: je echte server (P1) en het kijken op toestellen |
| 3. Snellere meldingen | Gemerged, nergens uitgerold (P3, met de aanvulling). Geen nieuwe build nodig |

## 2. Vragen

Zolang je niet antwoordt blijft alles zoals het nu is, tenzij er iets anders bij staat. Een nummer dat ontbreekt
(V1, V3, V19, V27 en V28) heb je op 25 december beantwoord.

### Ja of nee

| # | Vraag | Advies | Wat er gebeurt |
| --- | --- | --- | --- |
| V2 | **Opnames met een geleende Plex-verbinding (K5).** Een profiel kan de Plex-verbinding van iemand anders lenen. Mag zo'n profiel dan ook opnames van live tv maken, wijzigen, wissen en annuleren? | Nee, alleen kijken | Bij nee bouwen we die grens. Zolang je niet antwoordt blijft opnames beheren zoals het is. Wie zelf toegang heeft tot een Plex-server van een ander, beheert zijn eigen opnames; dat verandert niet |
| V2b | **De andere vijf keuzes over profielen (A-02).** Akkoord met de aanbevelingen bij [K3, K4, K6, K7 en K8](../2026-12-22-a-02-rechten/PLAN.md#keuzes-voor-michel)? Ze gaan over: het kinderprofiel uitzetten, "profiel kiezen bij openen" uitzetten, een cijfer geven op andermans server, of een lokaal profiel op Plex als de geleende persoon telt, en de startrijen bij een geleende Plex-verbinding | Akkoord met alle vijf (bij K7 is dat: nee, zo laten). Noem de K's die je anders wilt | Vervolgpunten van A-02; ze houden niets anders op. Met K6 geef je een cijfer niet meer door aan kopieën op andermans server; dat herroept DEC-075 op dat punt |
| V29 | **Wachten op een server die niet antwoordt.** Je drukt op Afspelen en Pleya wacht nog op de server. Open je intussen een andere pagina, mag het starten dan vervallen? | Ja | Bij ja begint er niet ineens een film terwijl je ergens anders kijkt. Bij nee blijft het zoals nu: antwoordt de server alsnog, dan start de film ook als je al op een andere pagina bent |
| V30 | **Donker thema: de titel op een licht filmbeeld.** Achter de tekst op een filmbeeld ligt een donkere waas. Bij een heel licht beeld begint die te laag om de titel goed te lezen. Mag hij hoger beginnen, achter de hele titel? Op Home (telefoon en iPad rechtop) en op de titelpagina (tablet en computer) | Ja | Het filmbeeld wordt rond de titel iets donkerder. Bij nee blijft het zoals nu |
| V32 | **Series naar voren bij een nieuwe aflevering (#715).** Een andere sessie van jou bouwde dit: een serie met een nieuw seizoen of een nieuwe aflevering komt vooraan in Recent toegevoegde series, en Alle series krijgt de sortering Nieuwste aflevering. Mag ik deze PR overnemen, bijwerken, opnieuw laten nakijken en bij een goede uitslag mergen? | Ja | Met alleen Pleya Server is die rij nu leeg; dan vult hij zich. De sortering zie je alleen als geen van je series op Pleya Server of in een lokale map staat. Bij nee blijft de PR open en verandert er niets |
| V33 | **Zoeken: zeggen dat er iets kan ontbreken.** Weet Pleya na een tweede poging nog niet zeker of de uitslag compleet is, mag het zoekscherm dan een korte regel tonen, zoals de kijklijst al doet? | Ja | Je weet dan dat een titel er toch kan zijn. Bij nee blijft het zoals nu: je ziet alleen wat gevonden is |
| V34 | **Afmelden van Plex: downloads.** Meld je een Plex-account af, dan blijven de downloads van dat account op het toestel staan en ruimte innemen. Mag de vraag "Afmelden bij Plex?" dat zeggen? | Ja | Er komt één zin bij; het afmelden zelf verandert niet. Bij nee blijft de tekst zoals hij is |
| V35 | **Emby op de privacypagina.** De privacypagina op de site noemt Plex en Jellyfin als mediaservers. Mag Emby er op dezelfde manier bij? | Ja | De pagina beschrijft dan ook hoe Pleya met een Emby-server werkt. De tekst gaat mee als de site live gaat. Bij nee blijft de pagina zoals hij is |
| V4 | **Filters en sortering.** Akkoord met de aanbevelingen bij [F4 tot en met F9](../2026-12-22-filters-en-sortering/PLAN.md#fase-2-één-bediening-keuzes-voor-michel)? Ze gaan over: richting en pijl, één woord per begrip, wegtikbare filters boven het raster, zoeken in lange lijsten, je keuze onthouden per profiel, en Alle films en series op iPad en desktop | Akkoord met alle zes aanbevelingen. Noem de F's die je anders wilt | F9 (iPad en desktop) is het meeste werk. Bij nee blijft dat deel zoals nu |
| V5 | **Links van Tautulli en Aanvragen.** Mogen die, met de sleutel erin, via iCloud mee tussen je apparaten? | Ja, maar alleen via de iCloud-sleutelhanger en met een aangepaste tekst op de site | Dan hoef je ze niet per apparaat in te vullen. De rest van PR #623 wacht hierop |
| V6 | **Oude PR's #534 en #469 sluiten?** In #534 is gebouwd dat de gekozen kaart op Apple TV links blijft staan en de rij eronderdoor schuift, ook bij de laatste kaart. #469 is alleen een meting | Ja, tenzij je dat gedrag van #534 wilt | De branches blijven staan. Maar het gedrag van #534 staat niet in de app en komt er dan niet. Wil je het later toch, dan is dat veel werk, want de code eromheen is sindsdien veranderd |
| V7 | **Afleveringen zonder bewijs.** Kan Pleya niet zien of twee afleveringen dezelfde zijn, dan koppelt het op nummer. Zo laten? | Ja | Bij nee, dus strenger, verliezen veel gewone series hun gedeelde kijkstatus. Je antwoord bevestigt DEC-220 |
| V8 | **Ondertitels bij breedbeeld op Android.** Bij een breedbeeldfilm (2,39:1) zijn gewone ondertitels op Android TV ongeveer een kwart kleiner dan op Apple TV; op een gedraaide telefoon scheelt het ongeveer 7%. Even groot maken? | Ja, op tv en een gedraaide telefoon, niet op een telefoon rechtop | Kleine aanpassing na de Android-uitgave. De sessie van P2 maakt er beelden van, dus wachten mag |
| V9 | **Android, zes keuzes voor later** ([K2, K3 en K5 tot en met K8](../2026-12-24-android/DEKKINGSKAART.md#later-met-aanbeveling)). K2: Android TV standaard vindbaar als ontvanger voor de afstandsbediening. K3: Pleya Fly op Android. K5: kleine verschillen in de speler op Android TV, en de balk laten staan tijdens pauze. K6: de schuivende capsule in de bovenbalk. K7: de vormgeving van iPhone en iPad overnemen. K8: geluid laten doorspelen op de achtergrond. Akkoord om hier nu niets aan te doen? | Ja | Het blijft zoals nu en houdt de Android-uitgave niet op. K2 vraagt eerst een eigen proef met Android TV als ontvanger; stap F2 van de [toestelronde](TOESTELRONDE.md) is dat niet, want daar luistert de Apple TV. Lukt die proef, dan leggen we K2 opnieuw aan je voor; hij gaat niet vanzelf aan. K5 leggen we voor bij het werk aan de speler. K3 en K8 zouden eigen projecten zijn |
| V10 | **Server bijwerken.** Mag de bijgewerkte versie van Pleya Server uit het onderhoud ([A-26](KOPPELINGEN.md)) naar je echte server zodra hij klaar is? Voor de relay gaf je op 22 december al akkoord | Ja (advies van de regie) | Alleen na een geslaagde testronde, een verse back-up en een hersteltest, net als bij elke bundel. Je ja geldt voor deze ene versie. Bij nee vragen we het opnieuw als de versie er is |
| V11 | **Pleya Server: intro en aftiteling overslaan.** Erbij? | Ja, als eigen pakket na de hoofdstukken, en eerst de hoofdstuknamen uit het bestand benutten | Punt 1 van het [plan server-pariteit](../2026-12-22-server-pariteit/PLAN.md) |
| V12 | **Pleya Server: een rij trailers en extra's.** Erbij? | Ja, uit lokale extras-mappen | Punt 3 van hetzelfde plan |
| V13 | **Pleya Server: live tv en opnemen.** In de eerste versie? | Nee, later | Punt 15 van hetzelfde plan |
| V14 | **Pleya Server: lijsten die zichzelf vullen.** Nu erbij? | Nee, later | Punt 22 van hetzelfde plan |
| V15 | **Discord-status** ook als je iets van Pleya Server kijkt? | Nee | Punt 24 van hetzelfde plan |
| V16 | **Pleya Server: "meer van deze acteur".** Je besloot eerder dat acteurs en regisseurs uit je eigen .nfo-bestanden komen (DEC-153). Daardoor weet de server niet welke persoon bij TMDB bedoeld is, en werkt die pagina alleen voor titels zonder acteurs in de .nfo. Mogen we de namen uit de .nfo houden en er de gegevens van TMDB aan koppelen? | Ja, na de Mac-ronde | Bij ja vervangt het besluit DEC-153 punt 3 deels, en kunnen de persoonspagina en foto's van acteurs er komen (S28.5, S28.6). Bij nee blijft het zoals nu |
| V17 | **Pleya Server: plaatjes bij het spoelen.** Je zei op 22 december "Akkoord"; wij lezen dat als ja, met een schakelaar die uit staat tot jij hem aanzet. Klopt dat? | Ja | Alleen antwoorden als je het anders bedoelde (S28.11) |
| V18 | **Ondertitels zoeken op Pleya Server, ook voor andere profielen?** Nu alleen de beheerder, zoals bij Plex; dat bevestigde je op 22 december. Een gevonden ondertitel komt bij de titel voor iedereen en telt mee voor de limiet van jouw account | Voorlopig nee | Bij ja krijgt elk profiel een eigen daglimiet. Beter te beoordelen als de functie een tijd draait (golf 4 van hetzelfde plan) |

### Kiezen

| # | Vraag | Advies | Wat erop wacht |
| --- | --- | --- | --- |
| V31 | **Licht thema: een wit filmlogo.** Sommige films tonen hun titel als wit logo. Op de lichte waas over het filmbeeld is dat slecht te lezen. Wat wil je dan zien: de titel in gewone letters, een schaduw achter het logo, of een vlak achter het logo? | De titel in gewone letters; die is altijd te lezen | Bij zo'n film zie je het logo dan niet in het lichte thema. Zonder antwoord blijft het zoals nu. Het donkere thema verandert niet |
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

<a id="eerst-dit"></a>

Alles wat je zelf moet zien of proberen staat in één document, met stappen per toestel:
**[Toestelronde](TOESTELRONDE.md)**. Je doet hem één keer, zodra een sessie zegt dat de build klaarstaat;
ruim vierenhalf uur plus het klaarzetten, te verdelen over een paar dagen. Drie stukken staan los:

- **Nu al, 5 minuten:** [stap A1](TOESTELRONDE.md#a-apple-tv-102-min), Menu in de speler op je Apple TV.
- **Na P2:** [Android TV](TOESTELRONDE.md#e-android-tv-28-min) en
  [Android-telefoon](TOESTELRONDE.md#f-android-telefoon-17-min). E1 en F1 zijn nodig voordat de nieuwe versie op
  de downloadpagina komt.
- **Alleen als je het vraagt (T4): kijken op de Mac tegen de testserver.** Een sessie zet eerst de verbinding en een
  aparte, lege Pleya klaar ([prompt van bundel 2](prompts/bundel-2-server-pariteit.md), stap 8). Log daar zelf in bij
  Plex en haal die verbinding daarna weg. Goed is: de labels, de voorgeselecteerde server en dezelfde aflevering
  op beide servers kloppen. **Markeer niets en speel niets af, van geen enkele server:** de app zet je stand
  door naar je echte Plex.

Een proef met je echte Plex-account voor [A-02](../2026-12-22-a-02-rechten/PLAN.md) (F9 in dat plan) volgt later;
daar krijg je een eigen opdracht voor.

## 4. Buiten de code

| # | Wat | Wanneer | Waarvoor |
| --- | --- | --- | --- |
| R1 | **Cloudflare.** Controleer dat `/pleya/v1/*` op `web.pleya.app` langs geen inlogpoort (Access) gaat | Nu, een paar minuten | Dan weten we dat het verversen van je inlog niet wordt omgeleid ([`STATUS.md`](../../../STATUS.md)) |
| R2 | **Je eigen monitor.** Voeg Trakt, Simkl, Seerr, Tautulli, OpenRouter en Ollama toe aan je compatibiliteitsmonitor | Wanneer het uitkomt | Wijzigingen bij die diensten op tijd zien ([koppelingen](KOPPELINGEN.md)) |
| R3 | **OpenSubtitles.** Maak een gratis account op opensubtitles.com, maak in je profiel een API-sleutel en voer die zelf in bij het beheer van Pleya Server. Niet in een chat of bestand | Pas als de functie er is | Ondertitels zoeken op Pleya Server ([voorstel](../../pleya-server-ondertitels-venstervoorstel.md)) |
| R4 | **OpenSubtitles bij een publieke release.** Krijgen anderen Pleya Server, dan eist OpenSubtitles één sleutel voor Pleya zelf; gebruikers mogen er niet zelf een hoeven maken. Met een gratis sleutel moet "Subtitles provided by OpenSubtitles.com" in de app staan | Voor een publieke serverrelease | Tot dat geregeld is blijft ondertitels zoeken uit in elke versie die anderen krijgen |
| R5 | **Juridische toets** (E-02, E-05) | Voor de publieke release | Dossier ligt klaar bij Michel. Licenties, voorwaarden en privacy. De tien vragen voor de jurist staan in de [licentiefeiten](../../reports/2026-12-26-licentiefeiten.md#vragen-aan-de-jurist), met een aanvulling in de [inventaris](../../reports/2026-12-22-licentie-inventaris.md). Advies: laat ze beantwoorden vóór je over Free en Pro beslist (E-01, V20) en vóór we aankopen bouwen (E-03); vraag 10 gaat precies daarover |
| R6 | **App Review en de privacylabels** in App Store Connect | Aan het eind, na de acceptatieronde | Indienen bij Apple |

**Beveiligingsmeldingen van GitHub.** Die stonden nog nergens ingepland. Ze worden uitgezocht; je hoeft
er nu niets voor te doen.
