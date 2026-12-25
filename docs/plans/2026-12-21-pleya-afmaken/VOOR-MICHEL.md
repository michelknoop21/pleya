# Voor Michel

Bij het [plan Pleya afmaken](PLAN.md) en het
[mandaatbesluit](../../DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden). Hier staat alleen wat op
Michel wacht. Al het andere loopt door zonder hem. De lijst wordt per bundel bijgewerkt; status van
werk staat in de registers, niet hier.

Stand: 25 december 2026.

## Eerst dit

**Eén vraag: de rest van de privacypagina.** De zin over de Android-app staat er in, zoals je goedkeurde.
Vier andere plekken op de pagina kloppen daardoor niet meer. Mag ik ze zo aanpassen? Eén ja is genoeg.
Advies: ja. De uitrol van de site wacht hierop, en die is nodig voordat de nieuwe Android-versie opengaat. De
Android-prompt wacht er niet op.

1. **Waarvoor we gegevens gebruiken.** De lijst zegt "alleen hiervoor" en noemt de updatecontrole niet. Er
   komt een regel bij:

   > Tell you when there is a new version of the Android app from our download page

   In het Nederlands: Je laten weten dat er een nieuwe versie is van de Android-app van onze downloadpagina.
2. **Wat we niet doen.** De regel over onze eigen servers krijgt een uitzondering erbij:

   > Transmit your data to our own servers (except crash/diagnostic reports, the relay uses and the update check of the Android app, all described under Data Storage and Security)

   In het Nederlands: Je gegevens naar onze eigen servers sturen (behalve crash- en diagnoserapporten, het
   gebruik van de relay en de updatecontrole van de Android-app, die allemaal onder Data Storage and Security
   staan).
3. **Hoe lang we gegevens bewaren.** Er staat niets over het logboek van de webserver. Er komt een regel bij:

   > The log of our web server (pleya.app), which includes IP addresses, is rotated by size

   In het Nederlands: In het logboek van onze webserver (pleya.app) staan IP-adressen. Het logboek heeft een
   maximale grootte; is die bereikt, dan verdwijnt het oudste deel.

   Deze regel klopt pas met een kleine instelling erbij. Nu staat nergens in het project hoe lang dat
   logboek blijft; dat hangt af van hoe Docker op je NAS staat. Voorstel: de website krijgt dezelfde
   grens als de relay al heeft, drie bestanden van hooguit 10 MB (het blok `logging` in
   `website/docker-compose.yml`). Je ja geldt ook daarvoor. Een vast aantal dagen is het niet.
4. **Waar onze servers staan.** De pagina noemt er twee en vergeet de webserver. De eerste zin wordt:

   > The app uses three servers of our own: a web server (pleya.app), an error tracking server (bugs.pleya.app) and a relay (ice.pleya.app), all described under Data Storage and Security.

   In het Nederlands: De app gebruikt drie servers van onszelf: een webserver (pleya.app), een server voor
   foutmeldingen (bugs.pleya.app) en een relay (ice.pleya.app). Ze staan alle drie beschreven onder Data
   Storage and Security.

   De zin erna blijft staan: ze staan in Nederland en zijn bereikbaar via Cloudflare. Met je ja bevestig je
   ook dat alle drie in Nederland staan, zoals de pagina nu al van twee zegt; dat is in het project niet na
   te gaan.

**Twee prompts om te plakken.**

- Nu: [bundel 2 en 3](prompts/bundel-2-en-3-zonder-michel.md). Vanaf 25 december na 04:00. Zie de eerste
  rij hieronder.
- Ook nu te plakken: [Android](prompts/android-fase-4-zonder-michel.md), in een eigen sessie. Alles wat erin
  moest staat op `main`; de sessie controleert dat zelf.
  Je weet niet of je de sleutel van de vorige versie nog hebt; de sessie kijkt dat na op de vaste plek in de
  projectmap en stopt als hij er niet is of niet past. Dan hoor je wat er kan.
  Lukt het, dan zet jij de nieuwe versie zelf op één Android TV en één telefoon. Pas als dat goed gaat, komt
  hij op de downloadpagina.

**Jouw proef na de Android-prompt.** Het eerste punt is nodig voordat de versie opengaat; de andere twee
kun je in dezelfde ronde doen.

1. Zet de nieuwe versie over de oude heen op één Android TV en één telefoon. Goed: je bent nog ingelogd en
   een film speelt.
2. Afstandsbediening. Open Pleya op de Apple TV. Open op de Android-telefoon, op dezelfde wifi en met
   hetzelfde account, Mijn Pleya en dan Afstandsbediening. Kijk of de Apple TV binnen tien seconden
   verschijnt, verbind en druk een paar knoppen. Blijft de lijst leeg, zeg dat dan.
3. Ondertitels, op de tv en de telefoon. Zet ze tijdens een film op Groot, stop, en start een andere film
   met ondertitels. Goed: die staan meteen groot.

## Nu

| Punt | Wat je doet | Wat erop wacht |
| --- | --- | --- |
| Mac-ronde zonder jou | De prompt [`bundel-2-en-3-zonder-michel.md`](prompts/bundel-2-en-3-zonder-michel.md) plakken in een sessie op je Mac; je hoeft er niet bij te blijven ([besluit van 24 december](../../DECISIONS.md#dec-xxx-altijd-testflight-en-ronde-zonder-michel)). Op zijn vroegst op 25 december na 04:00, omdat je server die nacht pas de eerste back-up van de huidige versie maakt. De sessie rolt bundel 2 uit op je echte server. Zelf een back-up maken kan ze niet; ze gebruikt de back-up die je server vannacht zelf maakte, als die geslaagd is en hooguit 24 uur oud. Daarvoor staat tijdelijk een kopie van je hele database op de testserver, voor de hersteltest; daarna haalt ze die weg. Bundel 3 komt een dag later: plak de prompt de volgende dag nog een keer. Gaat het mis nadat de database is bijgewerkt, dan stopt ze en zet ze niet zelf terug. Wat daarna op jou wacht is alleen kijken en afspelen: op de Mac tegen de testserver, de ondertitels op de Apple TV, na de uitrol de labels en het afspelen op iPhone en Apple TV, en de twee proeven met je iPhone voor de meldingen. | Bundel 2 en bundel 3 op je echte server |
| Build 473: testtips in TestFlight | Gedaan op 24 december (volgens PR #798): de tekst van 473 is aangepast en teruggelezen voor iOS, tvOS en macOS. Je hoeft hier niets meer voor te doen. | Niets; de tekst in de repo komt mee met PR #798 |
| Snellere meldingen | Niets, tenzij je het nu al sneller wilt. Twee verbeteringen staan op `main` en komen met bundel 3 op je server: de server scant een bibliotheek kort nadat er een videobestand bij kwam (#797), en Apple levert de melding direct af en bewaart haar een uur ([besluit](../../DECISIONS.md#dec-xxx-push-bewaartijd), #796). Tot dan scant je server op vaste tijden, standaard elke 6 uur. Wil je het eerder sneller: in Pleya Web, onder beheer bij een bibliotheek, kun je het scaninterval per bibliotheek korter zetten; de kortste keuze in de lijst is elk uur. | Bundel 3, en die wacht op bundel 2 op je echte server |
| Ondertitels bij breedbeeld op Android | Later, houdt niets op. Bij een breedbeeldfilm (2,39:1) zijn gewone ondertitels op Android TV ongeveer een kwart kleiner dan op Apple TV; op een gedraaide telefoon scheelt het ongeveer 7%. Even groot maken op tv en gedraaide telefoon? Advies: ja, maar niet op een telefoon rechtop. De Android-sessie maakt er beelden van. | Een kleine aanpassing na de uitgave |
| Korte code voor Plex op tv: vraagt de tv eerst om je naam? | Later, houdt niets op. Mag de tv na elke Plex-inlog eerst `Inloggen als <naam>?` vragen, met Doorgaan en Ander account? Advies: ja. De korte code is makkelijker te raden dan de code in de QR, waardoor je tv anders op het account van een ander zou kunnen landen. Is het gebouwd, dan vraag ik je op een tv twee keer in te loggen: één keer met de code en één keer met de QR. | De korte code voor Plex op Android TV en Apple TV, een aparte klus na deze uitgave |
| Build 471 | Apple TV: slaaptest van de inlog. iPhone: opnieuw inloggen bij Pleya Server en kijken of het blijft. | Bevestiging dat de inlog-fix op toestellen werkt |
| PLR6-proef | Op de Apple TV, met een aflevering van Plex of Jellyfin (Pleya Server levert geen intromarkers): speler open, paneel open, wachten tot Intro overslaan verschijnt, dan Menu. Goed: Menu sluit het paneel. Fout: het paneel blijft staan. Eén regel terug is genoeg, bij fout graag met het lognummer. | Of PLR6 al opgelost is met #439, of een eigen onderzoek vraagt |
| Cloudflare | Controleren dat `/pleya/v1/*` op `web.pleya.app` langs geen inlogpoort (Access) gaat. | Zekerheid dat inlogverversing via `web.pleya.app` niet door een poort wordt omgeleid (zie [`STATUS.md`](../../../STATUS.md), open bij Michel) |
| Mac-rapport | De controleprompt uit PR #721 (agent-setup, gemerged op 21 december) op de Mac draaien en het rapport terugsturen. | Het Mac-deel van de agent-setup |
| E-01 | Prijs en Free/Pro kiezen ([BESLUITEN.md](BESLUITEN.md), punt 13). | E-03 (aankoop en herstel) en daarmee de release |
| X6 | Het protocolvenster voor X6 (kopie is geen kijkactie) openen of niet; het verandert de betekenis van `WatchHistoryEntry.updated_at` ([BESLUITEN.md](BESLUITEN.md), punt 8). | X6 in de masterlijst |
| B2 (C-07) | Lokale DNS-regel of publiek A-record voor LAN first, na de NAS-metingen (punt 10). | Fase 1 van C-07 |
| S25.7 | Bestemming van de off-site back-up en de plek van de sleutel kiezen. | Het venster voor S25.7 |
| Inlogscherm iPhone | Kiezen tussen northstar 17 zoals hij is (Plex, Jellyfin en Pleya Server als knoppen, Pleya Share en Lokale map eronder) en voorstel I10 (vier duidelijke keuzes met één regel uitleg en een herstelstaat, [UI-herziening](../2026-12-19-ui-herziening-plex.md)). I10 valt niet onder de veertien gedelegeerde keuzes. | Rij 17 van het [iOS-register](../../ios-unified-implementation-register.md) en het iPhone-deel van A-09 |
| Passkey verwijderen (G1) | Kiezen of het verwijderen van een eigen passkey alleen het wachtwoord vraagt, zoals het contract nu zegt, of ook een bevestiging met een passkey. Nu kan iemand met je sessie en wachtwoord je passkey verwijderen en zonder bevestiging een eigen passkey registreren. Strenger maken vraagt een contractwijziging en een herstelroute waarmee een andere beheerder passkeys verwijdert; zonder die route kan een huishouden met één beheerder zware acties via een agent niet meer goedkeuren als de passkey kwijt is. Een lichtere derde optie: een wachttijd na het verwijderen, of een melding aan de andere beheerders. Aanbeveling: strenger, met herstelroute. | Het open punt in het [G1-contractvoorstel](../../pleya-server-mcp-g1-contract-proposal.md) |
| Links van Tautulli en Aanvragen | Mogen die links, met de sleutel erin, via iCloud tussen je apparaten mee? Advies: alleen via de iCloud-sleutelhanger, met een aangepaste tekst op de site. | De rest van PR #623 |
| Verder kijken op Apple TV | Moet kort Select op een film direct afspelen? Nu opent de filmpagina. Advies: ja. | Een kleine aanpassing na PR #754, de opvolger van PR #602 |
| Oude PR's #534 en #469 | Mogen ze dicht? De branches blijven staan. Advies: ja. | Opruimen |
| Afleveringen zonder bewijs | Kan Pleya niet zien of twee afleveringen dezelfde zijn, dan koppelt het op nummer, zoals nu. Strenger is veiliger, maar kost veel gewone series hun gedeelde kijkstatus. Advies: zo laten; het wordt zo gebouwd. | Alleen iets als je het anders wilt |
| Je eigen monitor | Trakt, Simkl, Seerr, Tautulli, OpenRouter en Ollama toevoegen aan je compatibiliteitsmonitor. | Wijzigingen bij die diensten op tijd zien |
| Simkl | De inlogvorm stopt naar verwachting rond april 2027. Ombouwen of schrappen? Simkl staat nu uit in releases, dus niemand merkt het. | Een regel van [A-26](KOPPELINGEN.md) |
| A-02, acht keuzes over profielen en rechten | Kiezen bij K1 tot en met K8 in het [A-02-plan](../2026-12-22-a-02-rechten/PLAN.md#keuzes-voor-michel): wie een profiel beheert, een Plex Home-pincode offline, het kinderprofiel uitzetten, "profiel kiezen bij openen" uitzetten, opnameregels bij Live TV, een cijfer geven op andermans server, of een lokaal profiel op Plex als de geleende persoon telt, en de startrijen bij een geleende Plex-verbinding. De aanbeveling staat erbij. | De branches voor de profielpoort en Live TV, en drie vervolgpunten; de rest van A-02 loopt door |
| A-06, zes keuzes over filters en sortering | F1, F2, F3 en F10 zijn op 22 december 2026 gekozen. Nog kiezen bij F4 tot en met F9 in het [plan voor filters en sortering](../2026-12-22-filters-en-sortering/PLAN.md#fase-2-één-bediening-keuzes-voor-michel): één aanbod op elk scherm, meerdere waarden per categorie, direct toepassen, richting en pijl, één woord per begrip, wegtikbare tags, zoeken in lange lijsten, onthouden per profiel, Alle films/series op iPad en desktop, en wat een tijdelijke filter bewaart | |
| Server bijwerken | Akkoord op de uitrol zodra de bijgewerkte versie klaar is. Voor de relay gaf je op 22 december akkoord. | Onderhoud in [A-26](KOPPELINGEN.md) |
| Pleya Server: intro en aftiteling overslaan | Moet Pleya Server dit krijgen? Advies: ja, als eigen pakket na de hoofdstukken, en eerst de hoofdstuknamen uit het bestand benutten. | Punt 1 van het [plan server-pariteit](../2026-12-22-server-pariteit/PLAN.md) |
| Pleya Server: trailers en extra's | Moet Pleya Server een rij trailers en extra's tonen? Advies: ja, uit lokale extras-mappen. | Punt 3 van het [plan server-pariteit](../2026-12-22-server-pariteit/PLAN.md) |
| Pleya Server: live tv en opnemen | Hoort dit bij Pleya Server? Advies: buiten de eerste versie. | Punt 15 van het [plan server-pariteit](../2026-12-22-server-pariteit/PLAN.md) |
| Pleya Server: slimme lijsten | Moeten lijsten die zichzelf vullen erbij? Advies: later. | Punt 22 van het [plan server-pariteit](../2026-12-22-server-pariteit/PLAN.md) |
| Discord-status | Moet je Discord-status ook meelopen als je iets van Pleya Server kijkt? Advies: nee. | Punt 24 van het [plan server-pariteit](../2026-12-22-server-pariteit/PLAN.md) |
| Pleya Server: "meer van deze acteur" | Je besloot eerder dat acteurs en regisseurs uit je eigen .nfo-bestanden komen (DEC-153). Daardoor weet Pleya Server bij die titels niet welke persoon bij TMDB bedoeld is, en werkt de pagina "meer van deze acteur" alleen voor titels zonder acteurs in de .nfo. Kiezen: zo laten, of de namen uit de .nfo houden en er de persoonsgegevens van TMDB aan koppelen. Dat laatste is een apart besluit dat DEC-153 punt 3 deels vervangt. Advies: koppelen, na de Mac-ronde. Foto's van acteurs (S28.5) hangen hieraan vast. | De persoonspagina en castfoto's op Pleya Server (S28.5, S28.6) |
| Pleya Server: plaatjes bij het spoelen | Je zei op 22 december "Akkoord"; wij lezen dat als ja, met een schakelaar die uit staat tot jij hem aanzet. | Alleen iets als je het anders bedoelde (S28.11) |
| Ondertitels zoeken: ook voor andere profielen | Alleen de beheerder zoekt, zoals bij Plex; dat heb je op 22 december bevestigd. Wil je later dat elk profiel mag zoeken, binnen een eigen daglimiet? Een gevonden ondertitel komt bij de titel voor iedereen en telt mee voor de limiet van jouw account. Advies: voorlopig niet; pas bekijken als de functie een tijd draait. | Alleen iets als je het ruimer wilt (golf 4 van het [plan server-pariteit](../2026-12-22-server-pariteit/PLAN.md)) |
| OpenSubtitles: sleutel | Een gratis account maken op opensubtitles.com, daar in je profiel een API-sleutel aanmaken en die zelf invoeren in het beheer van Pleya Server, zodra de functie er is. Niet nu, en niet in een chat of bestand. | Ondertitels zoeken op Pleya Server (golf 4 van het [plan server-pariteit](../2026-12-22-server-pariteit/PLAN.md), [voorstel](../../pleya-server-ondertitels-venstervoorstel.md)) |
| OpenSubtitles: met of zonder je account | Met alleen de sleutel haalt de server 5 ondertitels per dag op (A). Die 5 gelden per internetaansluiting en zijn dus gedeeld met andere programma's bij jou thuis die OpenSubtitles gebruiken. Wil je meer, dan moet de server met je account inloggen. Dat kan zo dat hij je wachtwoord één keer gebruikt en alleen een tijdelijke inlog bewaart; af en toe log je dan opnieuw in (B). Of hij bewaart je wachtwoord (C); dat raden we af, want het staat dan leesbaar op de server en in elke back-up, ook in oude. Advies van de review: B. Zonder jouw keuze bouwen we A; B kan er later bij zonder iets te veranderen. | Meer dan 5 ondertitels per dag (hoofdstuk 9 van het [voorstel](../../pleya-server-ondertitels-venstervoorstel.md)) |
| OpenSubtitles: bij een publieke release | Voor je eigen server mag je je eigen sleutel gebruiken. Krijgen anderen Pleya Server, dan eist OpenSubtitles één sleutel voor Pleya zelf; gebruikers mogen er niet zelf een hoeven maken. Tot dat geregeld is blijft ondertitels zoeken uit in elke versie die anderen krijgen. Ook: met een gratis sleutel moet "Subtitles provided by OpenSubtitles.com" in de app staan. | Ondertitels zoeken in een publieke release van Pleya Server |

## Per bundel

Zodra een bundel gemerged is staat hier de prompt voor de lokale sessie op je Mac (map
[`prompts/`](prompts/)). Jij start de sessie en plakt de prompt; de sessie doet testinstance,
builds en, na een geslaagde testronde en een geverifieerde back-up, productie.

| Bundel | Stand | Prompt | Wat jij doet |
| --- | --- | --- | --- |
| 1. G1 en de app-fixes van 21 en 22 december | **Deels gedaan** (22 en 23 december, [verslag](../../qa/2026-12-23-bundel-1-g1.md)). Gedaan: de testserver is bijgewerkt naar de versie van bundel 1 en groen, build 472 staat in TestFlight voor iPhone en Apple TV, twee controles op de iPhone-simulator zijn geslaagd, en de notities van build 471 zijn aangevuld. Op 24 december is je echte server bijgewerkt naar de versie van bundel 1, na jouw back-up, hersteltest en akkoord (volgens PR #798, die nog open staat). Nog open: de toestelcontroles. Een eigen Mac-build van bundel 1 komt er niet; build 473 bevat bundel 1 ook. Een private build op de Apple TV komt er ook niet: toestelbuilds gaan sinds 24 december alleen nog via TestFlight ([besluit](../../DECISIONS.md#dec-xxx-altijd-testflight-en-ronde-zonder-michel)). Vervallen op jouw besluit van 23 december: de proef met een echte MCP-client en het oefenen van de databasewissel ([besluit](../../DECISIONS.md#dec-xxx-proeven-vervallen)). Volledig terugzetten is daardoor niet geoefend. | [`bundel-1-g1-en-app-fixes.md`](prompts/bundel-1-g1-en-app-fixes.md) | Niets meer voor de server. Alleen de toestelcontroles, zie onder de tabel. |
| 2. Gegevens van Pleya Server in de app, en de ondertitelgrootte | **Loopt** (24 december; de stand hieronder komt uit PR #798 van je Mac-sessie, die nog open staat). Gedaan: de ronde staat vast op `45867a77`, met #777, #780, #782, #788, #791 en #774. De testserver is bijgewerkt naar bundel 2 en groen, de kleine terugweg is daar geoefend en het laden van de back-up is nagerekend. De metadataronde op de testserver is klaar. Build 473 staat in TestFlight voor iPhone, Apple TV en Mac. Nog open: bundel 2 op je echte server. De proef met een kopie van je echte database is op jouw verzoek overgeslagen, en daarom is de uitrol op je echte server niet gedaan. Ook open: kijken op de Mac tegen de testserver, de vergelijking met Plex, de ondertitels op de Apple TV en de toestelcontroles. Niets daarvan is op een toestel bekeken. | [`bundel-2-server-pariteit.md`](prompts/bundel-2-server-pariteit.md) | Voor de uitrol op je echte server: een nieuwe back-up maken en de hersteltest starten. Ja of nee: mag een kopie van die back-up naar de testserver (bij nee gaat de echte server niet mee), en mag de echte server bijgewerkt worden. Gaat de uitrol mis nadat de database is bijgewerkt, dan stopt de sessie en vraagt ze het jou. Als je de vergelijking met Plex wilt, zet je zelf een bestand met je Plex-token klaar; de sessie vraagt er niet om. Vóór de uitrol kijken op de Mac tegen de testserver (labels, welke server voorgeselecteerd staat, of een aflevering op beide servers als dezelfde getoond wordt); je logt daar zelf in bij Plex en haalt die verbinding daarna weg, en je markeert niets en speelt niets af van Plex. Op de Apple TV kijken naar ondertitels. Na de uitrol alleen kijken: de labels op iPhone en Apple TV en één 4K-film op de Apple TV. Na de uitrol ook: uit elke bibliotheek één titel starten en één titel in een lagere kwaliteit. Mogelijk, vóór of na de uitrol, een ja of nee over de instelling van de mediamappen of de ruimte op de schijf van de omzetmap. |
| 3. Snellere meldingen van Pleya Server | #796 en #797 zijn gemerged (24 december) en nergens uitgerold. De prompt staat klaar. Plakken zodra bundel 2 op je echte server staat; de sessie controleert dat zelf en stopt anders. Geen nieuwe app-build en geen wijziging van de database. | [`bundel-3-snelle-meldingen.md`](prompts/bundel-3-snelle-meldingen.md) | Op je echte server een back-up maken en de hersteltest starten. Ja of nee: mag de echte server bijgewerkt worden; mogelijk ook wat je wilt als de NAS te weinig mappen tegelijk mag bewaken. Daarna zelf één nieuw videobestand in een bibliotheek zetten en zeggen wanneer de melding op je iPhone kwam, met of zonder titel en poster. En nog een keer met je iPhone een paar minuten in vliegtuigstand. |
| 2 en 3 zonder jou | Nieuw op 24 december. De sessie slaat over waar ze jou voor nodig heeft en rolt bundel 2 uit op je echte server, op de nachtelijke back-up; bundel 3 volgt in een tweede ronde na de volgende nacht. Je ja daarvoor is vooraf gegeven ([besluit](../../DECISIONS.md#dec-xxx-altijd-testflight-en-ronde-zonder-michel)). De voorwaarden uit de prompts van bundel 2 en 3 blijven gelden. | [`bundel-2-en-3-zonder-michel.md`](prompts/bundel-2-en-3-zonder-michel.md) | De prompt plakken, en de volgende dag nog een keer voor bundel 3. Daarna, wanneer het je uitkomt: kijken op de Mac tegen de testserver, de ondertitels op de Apple TV, kijken en afspelen na de uitrol op iPhone en Apple TV, en de twee proeven met je iPhone voor de meldingen. |
| Android, fase 4 | Nieuw op 25 december en nu te plakken. De sessie bouwt de app, proeft hem op een nagebootste telefoon en tv en zet hem klaar naast de versie die er nu staat. Niemand krijgt een melding en de downloadknop verandert niet. | [`android-fase-4-zonder-michel.md`](prompts/android-fase-4-zonder-michel.md) | De prompt plakken. Daarna de nieuwe versie over de oude heen zetten op één Android TV en één telefoon, en de [korte proef](#eerst-dit) hierboven doen. |

De toestelcontroles van bundel 1 (iPhone, iPad, Apple TV en Mac) hoeven niet meteen. Ze staan in de
[lijst voor de acceptatieronde](../../unified-2026-closure.md#toestelcontroles-bundel-1).

## Aan het eind

- De grote acceptatieronde op Apple TV, iPhone, iPad en Mac (fase 3), in één keer.
- De juridische toets (E-05) en het indienen bij App Review.
