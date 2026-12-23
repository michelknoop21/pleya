# Voor Michel

Bij het [plan Pleya afmaken](PLAN.md) en het
[mandaatbesluit](../../DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden). Hier staat alleen wat op
Michel wacht. Al het andere loopt door zonder hem. De lijst wordt per bundel bijgewerkt; status van
werk staat in de registers, niet hier.

Stand: 22 december 2026.

## Nu

| Punt | Wat je doet | Wat erop wacht |
| --- | --- | --- |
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
| 1. G1 en de app-fixes van 21 en 22 december | **Klaar.** Alles is gemerged. De sessie neemt de nieuwste versie van `main`, wacht tot de controles daarop groen zijn, stopt als er een rood is, en vraagt vlak voor je echte server nog één keer om akkoord. | [`bundel-1-g1-en-app-fixes.md`](prompts/bundel-1-g1-en-app-fixes.md) | Drie keer Goedkeuren op de testserver, op je echte server een back-up maken en de hersteltest starten, akkoord geven vóór de uitrol, en even op de Apple TV kijken. |
| 2. Gegevens van Pleya Server in de app, en de ondertitelgrootte | Mac-prompt bundel 2 staat klaar; plakken na bundel 1 en na de merge van #777, #780, #782. De sessie controleert dat zelf, ook voor twee serverbranches die nog volgen, en stopt als er iets ontbreekt of als er ander serverwerk tussen zit. | [`bundel-2-server-pariteit.md`](prompts/bundel-2-server-pariteit.md) | Op je echte server een back-up maken en de hersteltest starten. Ja of nee: mag een kopie van die back-up naar de testserver (bij nee gaat de echte server niet mee), en mag de echte server bijgewerkt worden; mogelijk ook of een andere standaardbron dan verwacht goed is, en of de uitrol door mag als de app niet tegen de testserver kon kijken. Als je de vergelijking met Plex wilt, zet je zelf een bestand met je Plex-token klaar; de sessie vraagt er niet om. Vóór de uitrol kijken op de Mac tegen de testserver (labels, welke server voorgeselecteerd staat, of een aflevering op beide servers als dezelfde getoond wordt); je logt daar zelf in bij Plex en haalt die verbinding daarna weg, en je markeert niets en speelt niets af van Plex. Op de Apple TV kijken naar ondertitels. Na de uitrol alleen kijken: de labels op iPhone en Apple TV en één 4K-film op de Apple TV. |

De toestelcontroles van bundel 1 (iPhone, iPad, Apple TV en Mac) hoeven niet meteen. Ze staan in de
[lijst voor de acceptatieronde](../../unified-2026-closure.md#toestelcontroles-bundel-1).

## Aan het eind

- De grote acceptatieronde op Apple TV, iPhone, iPad en Mac (fase 3), in één keer.
- De juridische toets (E-05) en het indienen bij App Review.
