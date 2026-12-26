# Koppelingen: compatibiliteit en onderhoud (A-26)

Onderdeel van het [plan Pleya afmaken](PLAN.md). Opdracht van Michel, 22 december 2026: de tien punten uit
zijn compatibiliteitsmonitor van 14 en 21 december afhandelen en uitzoeken wat er voor alle andere
koppelingen nog moet gebeuren. Status van een werkpakket staat in de roadmap en de registers; dit
bestand legt omvang, volgorde en het bewijs van het onderzoek vast.

**Regels uit de opdracht:** eerst reproduceren, alleen verbeteren waar een tekortkoming is
vastgesteld, bestaande compatibiliteit en tests behouden, geen nieuwe architectuur. Per punt staat
wat automatisch, met een echte server en op een toestel bewezen is. Geen productie-update zonder
uitdrukkelijk akkoord van Michel.

## Hoe het onderzocht is

Code gelezen op `dd5339239`. Voor Jellyfin en Emby draaide de echte client met een gewone gebruiker
tegen vier geïsoleerde servers met eigen testbestanden: Jellyfin 12.4.0 en 13.0.0-dev, Emby 4.10.3.0
en 4.11.0.27-beta. Dat zijn protocoltests; er is niets op een scherm afgespeeld. Voor Plex is
met vaste testdata gewerkt, niet met een echte server.

## De tien punten uit de monitor

| # | Punt | Uitkomst | Wat er gebeurt |
| --- | --- | --- | --- |
| 1 | Plex: afwijkende afleveringsindeling | **Tekortkoming, hoog.** Een samengevoegde serie zoals Monster is afgevangen door DEC-215. Binnen 90 dagen koppelt Pleya nog op nummer: bij een andere volgorde of verschoven nummering komt kijkstatus, positie of afspelen bij een andere aflevering, kan één kaart in Verder kijken twee afleveringen zijn, en raakt een seizoen markeren afleveringen die de bron niet heeft. Uit de code gelezen, niet getest: Trakt krijgt serienummer plus seizoen en nummer, dus een samengevoegde serie kan daar verkeerd landen. | Bouwen (branch `claude/afleveringskoppeling`) |
| 2 | Emby: geneste collecties | **Tekortkoming, middel.** Openen, alles afspelen, dubbele items en kringen zijn in orde. Sync-regels en downloads slaan subcollecties over. Jellyfin heeft dit nu al. Een Emby-collectie met alleen een subcollectie erin is niet zichtbaar, en subcollecties staan ook op het hoogste niveau. Pleya Server kent geen subcollecties (`collection_items` verwijst alleen naar media). Plex is niet met een server getest; een collectie in een Plex-collectie wordt overgeslagen, zoals altijd. | Gebouwd (`claude/jellyfin-emby-fixes`), met de echte client getest. **Gevolg:** alleen een nieuw gemaakte sync-regel neemt subcollecties mee (DEC-225, sync-regels en subcollecties) |
| 3 | Jellyfin: TrickPlay | De server accepteert beide schrijfwijzen; een hoofdlettergevoelige proxy of cache is niet getest. **Wel een andere tekortkoming, hoog:** Jellyfin 12 weigert de previewbeelden bij de standaardinstelling (401) omdat Pleya `api_key` stuurt in plaats van `ApiKey`. | Gebouwd, zelfde branch. `ApiKey` werkt ook op 10.11.11 (gedraaid) en 10.10 (broncode gelezen), dus geen keuze op versie. De andere adressen (afspelen, ondertitels, live tv) werken op 12.4 en 13.0-dev ook met de oude vorm uit |
| 4 | Jellyfin: gerichte updates | In orde aan de kant van Pleya: posters en nieuwe SRT verversen, geen dubbele items. Een gewijzigde titel in een NFO las Jellyfin zelf in de proef niet opnieuw in. Een lijst die al openstaat ververst niet vanzelf; dat was al zo. | Niets |
| 5 | Jellyfin: autorisatie | 12.4 in orde. In 13.0-dev (build 2026122112) krijgt een gewone gebruiker 403 op `POST /UserItems/{id}/UserData`; Pleya schrijft daar een positie naar een andere kopie mee. Gewoon afspelen en hervatten werkt. | **Herhaalpunt:** bij de 13.0 release candidate opnieuw proberen met een gewone gebruiker. Is het dan nog 403, dan heeft Pleya een andere route nodig. Er is niets bij Jellyfin gemeld |
| 6 | Jellyfin: OpenAPI 3.1, ontbrekende velden | Ontbrekende, lege en onbekende waarden gaan goed. Eén veld van een verkeerd type laat de hele lijst mislukken; geen van de vier servers stuurt dat. | Niets; een vangnet per regel kan later |
| 7 | Emby: AV1 | Protocol in orde. **Klein:** Pleya meldt `DirectStream` bij direct afspelen. Emby zette 4K HDR in de proef om naar H.264 zonder kleuromzetting (tone mapping). Beeld, kleur, hardwaretranscoding en zoeken tijdens transcoderen zijn niet beoordeeld. | Melding gebouwd, zelfde branch; de rest is toestelbewijs |
| 8 | Emby: extra's | In orde, geen dubbele, alles afspeelbaar. | Toestel: trailer starten en teruggaan |
| 9 | Emby: Verder kijken | Voortgang in orde. **Tekortkoming, hoog:** Emby stuurt de datum laatst bekeken niet ongevraagd mee, dus de volgorde klopt niet. Uit de code gelezen: staat dezelfde titel ook op een andere server, dan verliest de Emby-kopie altijd en kan de kaart een oudere positie tonen; Emby telt ook niet mee voor aanbevelingen op basis van wat je keek. | Gebouwd, zelfde branch |
| 10 | Emby: jaar en datum | Sorteren en vergrendelen in orde. **Tekortkoming, hoog:** jaar en scores ontbreken in lijsten, zelfde oorzaak als 9. | Gebouwd met 9. Een lijst wordt ongeveer 10% groter; de extra tijd hooguit 15% (4.11, 4000 films) |

Oude sync-regels nemen subcollecties pas mee als ze opnieuw worden aangezet: verwijder de synchronisatieregel
(de downloads blijven staan) en houd de collectie daarna opnieuw gesynchroniseerd. De app meldt dat niet; dat is
een bewuste keuze. Niet getest: een verwijderde subcollectie op Emby, en Emby ouder dan 4.10.3.

Nagelopen: metadata bewerken van een film met previewbeelden. Jellyfin 10.11.11, 12.4 en 13.0-dev geven een 500
als ze hun eigen veld `Trickplay` terugkrijgen, en alleen dat veld. Het bewerkscherm laat het al sinds het
begin weg, dus gebruikers merken hier niets van. Previewbeelden, hoofdstukken, mensen, externe nummers en
vergrendelingen staan er na opslaan nog, ook op Emby 4.10.3.0 en 4.11.0.27. Een test legt dat nu vast.

Blijft open bij punt 1, omdat het meer vraagt dan deze reparatie: een wachtende offline rij waarvan het
item-id een andere aflevering is geworden (vraagt een databasekolom), een lokaal bestand dat op
serietitel en nummer koppelt, en Pleya Server, die per aflevering geen datum of extern nummer
meegeeft (vraagt een protocolveld). Bij onbekend bewijs blijft Pleya op nummer koppelen, behalve bij
het afspelen van specials: strenger kost gewone series zonder nummers hun gedeelde kijkstatus. Zo wordt
het gebouwd, met een aanvulling op DEC-215; Michel kan het terugdraaien ([VOOR-MICHEL](VOOR-MICHEL.md)).

Open vervolgpunt voor de aansluiting op Pleya Server (22 december 2026): de server geeft het nummer en
de datum per aflevering straks mee met `episode_facts_basis: position`, afgeleid van de plek en niet
waargenomen ([venstervoorstel](../../pleya-server-afleveringsgegevens-venstervoorstel.md), hoofdstuk
4). De app moet aan de eis daar voldoen, waaronder: zonder afdruk beslist een `position`-nummer nooit
"anders" tegen een gelijk afleveringsnummer.

Gebouwd op 23 december 2026 (branch `claude/app-server-afleveringsgegevens`): de app leest het nummer,
de datum en de basis en weegt ze niet. Een nummer dat overeenkomt zou in de volgorde van drie servers
boven "hetzelfde bestand" komen en zo het gelijke nummer van de derde server wegduwen; elke lezer van
een datum beslist alleen "anders" of "verplaatst". Pleya Server koppelt daarom op grootte en duur (de
regel "hetzelfde bestand", ook bij Specials) en verder op het afleveringsnummer, zoals voorheen. Open:
een eigen rang voor een positienummer onder "hetzelfde bestand", als dat de moeite blijkt.

Tweede vervolgpunt voor de aansluiting op Pleya Server (23 december 2026): een castlijst die de
server van TMDB heeft gaat alleen op het detail mee
([venstervoorstel metadata golf 2](../../pleya-server-metadata-golf2-venstervoorstel.md), hoofdstuk
8). `people: null` op een item uit een lijst betekent "niet meegeleverd" en niet "geen cast". De app
haalt voor de cast het detail op en overschrijft een eerder opgehaald detail nooit met een
lijstitem.

## Recent toegevoegde series (26 december 2026)

Jellyfin en Emby gemerged, PR #850 (`8d739b821`); toestelbewijs open. Nagespeeld met echte servers in testcontainers en verzonnen media.

| Bron | Uitkomst | Wat er gebeurt |
| --- | --- | --- |
| Jellyfin | **Tekortkoming.** 10.11.11 geeft met `GroupItems` aan een enkele serie per tv-bibliotheek, en voor de hele server ook als een tv-bibliotheek op alfabet vooraan staat (zonder lidwoord; de map Collections telt mee, de eigen volgorde van de kijker niet); 10.10.7 niet | De rij vraagt zonder groepering en krijgt de series terug, ook op 10.10.7. 10.11.11 liet daarbij een serie weg zodra de kijker er een aflevering van zag; 10.8.13 en Emby pas als alles bekeken is. **Opgelost in PR #715:** de rij vraagt de gewone lijst op nieuwste aflevering, ook per bibliotheek; gemeten op 10.11.11 en Emby 4.10.3.0. Op 10.10.7 komt een bestaande serie na een nieuwe aflevering niet naar voren: de server werkt haar datum niet bij |
| Emby | **Tekortkoming.** 4.10.3.0 geeft series alleen gegroepeerd en films per bibliotheek alleen ongegroepeerd. Verborg het profiel een bibliotheek, dan vroeg de app per bibliotheek ongegroepeerd en was de rij leeg | Films per bibliotheek worden ongegroepeerd gevraagd. **Opgelost in PR #715:** series komen uit de gewone lijst op nieuwste aflevering, zodat films er niet meer in meetellen. Emby stuurt daar geen datum bij; die leest de app uit de nieuwste afleveringen |
| Pleya Server | **Tekortkoming.** De rij is altijd leeg: de hub `recently_added` geeft films en afleveringen, nooit series | **Opgelost in PR #715:** de app zoekt bij die afleveringen de serie op. Toestel open |
| Plex | De app vroeg series op toevoegdatum, dus een nieuwe aflevering bracht een serie niet naar voren | Sinds PR #715 staat zo'n serie vooraan, aangevuld met de nieuwste series. Niet op een echte Plex gemeten; zie stap A16 van de [toestelronde](TOESTELRONDE.md) |

## Niet-begonnen series in Verder kijken (26 december 2026)

Nagespeeld met echte servers in testcontainers en verzonnen media; per stand een eigen, verse gebruiker.

| Bron | Uitkomst | Wat er gebeurt |
| --- | --- | --- |
| Jellyfin 10.10.7 | **Tekortkoming.** Heeft een kijker nog geen enkele aflevering bekeken, dan geeft `/Shows/NextUp` S01E01 van elke serie, ook op een kale server en ook als hij alleen films kijkt. Na één bekeken aflevering is dat weg. De webapp van Jellyfin toont hetzelfde, maar in een eigen rij Next Up | De vraag achter Verder kijken stuurt `DisableFirstEpisode=true` mee. Met een bekeken aflevering is het antwoord gelijk aan dat zonder, als de server er een kijkdatum bij heeft. Zonder die datum gaf 10.10.7 ook S01E01 van een andere serie; met de parameter niet meer. Wie alleen een special bekeek, ziet S01E01 van die serie niet meer |
| Jellyfin 10.11.11 | Doet dit niet. Het antwoord is met en zonder de parameter gelijk | Niets |
| Emby 4.10.3.0 | Doet dit niet. Een volgende aflevering komt mee in de lijst van begonnen titels; `NextUp` was in elke stand leeg | Niets |

De titelpagina vraagt de eerste aflevering wel, en de rij Volgende van een bibliotheek toont hem op 10.10.7 nog, net als de
webapp.

## De andere koppelingen

| Koppeling | Wat er speelt | Wanneer | Wat er gebeurt |
| --- | --- | --- | --- |
| Trakt | GitHub-verificatie, verplicht vanaf 1 januari 2027 | Klaar | Michel is sinds 5 oktober 2026 geverifieerd (schermbeeld 22 december) |
| Trakt | [Inloggen moet via `auth.trakt.tv`](https://github.com/trakt/trakt-api/discussions/1031), handhaving vanaf 1 februari 2027 | Vóór die datum voor elke build waarin de Trakt-login aanstaat. De eerste publieke release heeft hem uit ([BESLUITEN](BESLUITEN.md), punt 6) en wordt hierdoor niet opgehouden | Bouwen (`claude/trakt-2027`), eigen security-review |
| Trakt | "Gezien" en beoordelingen lezen alleen de eerste pagina (100) | Voor de Trakt-release (BP-07) | Bouwen, zelfde branch |
| Trakt, Simkl | Verplichte User-Agent ontbreekt | Voor de Trakt-release (BP-07) | Bouwen, zelfde branch |
| Seerr | Geblokkeerde titel (status 6) toont toch Aanvragen | A-21 | Bouwen als eigen commit; status in A-21 |
| AniList, MyAnimeList, Simkl | Een mislukte kijkmelding verdwijnt stil bij 429 of time-out | Later | Eerst meten hoe vaak het voorkomt |
| Simkl | De huidige inlogvorm stopt naar verwachting rond april 2027; staat nu uit in releases | Besluit | Zie [VOOR-MICHEL](VOOR-MICHEL.md) |
| Big P, OpenRouter | Webzoeken gebruikt een afgeschreven plugin, zonder einddatum | Later | Vervangen als Big P aan de beurt is |

In de gaten houden, zonder bewezen gevolg: betaald op afstand kijken bij Plex, de nieuwe
JWT-inlog van Plex, andere zoekresultaten in Jellyfin 12, modellen die Ollama Cloud weghaalt, gratis
Trakt-accounts die hooguit twee community-apps koppelen, en Tautulli 2.19, dat niet-lokale bezoekers zonder
ingesteld wachtwoord weigert (effect op de API-sleutel niet getest).
Niet onderzocht: Discord, Apple push en iCloud. De TMDB-changelog en de AniList-documentatie waren niet te openen.

## Onderhoud van pakketten

De 181 pakketten van pub.dev in de app hadden op 22 december geen bekende meldingen. De eigen forks, mpv en
ffmpeg zijn daarin niet meegenomen. Dit onderhoud hoort bij stroom 2 (server/web), behalve fastlane.

- Relay (`server/`): naar een ondersteunde Go-versie, plus de oude naam op de foutpagina. Eerst.
- Pleya Server: dezelfde en nieuwste Go-versie in CI en in de image.
- Pleya Server: de Go-pakketten en de meegeleverde ffmpeg bijwerken naar een actuele versie, met de volledige
  Go-suite. Uitrollen op de echte server pas na akkoord van Michel (V10 in [`VOOR-MICHEL.md`](VOOR-MICHEL.md)).
- Speler in de app: de mediabibliotheken achter de speler (mpv, ffmpeg en de eigen forks daarvan) per platform
  nalopen en bijwerken. Elke stap volgt de regels voor afhankelijkheden in
  [`dependencies.md`](../../agents/dependencies.md), met een afspeelproef op een toestel. Linux: ffmpeg in
  `linux/packaging/build-libmpv.sh` staat op de laatste patchversie (7.1.6); de afspeelproef op een echte
  Linux-machine staat nog open. Windows: mpv-build 20261108 (mpv 0.42.0-5) met een controlesom, en de
  Vulkan-loader die deze build nodig heeft; de afspeelproef op een echte Windows-machine staat nog open. De
  andere platforms: nog niet begonnen.
- `pleya_web`, `website`, fastlane en `scripts/requirements-brand.txt`: bijwerken; eerst nagaan wat er in
  een gebouwd product terechtkomt.
- **De wekelijkse controle (`dependency-health.yml`) is van 2 november tot en met 21 december acht keer op rij
  rood.** Uitgezocht op 25 december in de logs; nog niet opgelost. Er zijn twee oorzaken:
  - De taak `report` wordt rood zodra er één kleine update klaarligt, en die lag er elke week. Hij draait
    naast de taak die de updates verwerkt en wacht daar niet op.
  - De taak `onderhoud` opende op 9 november PR #650 met vier pakketten. Alle controles waren groen, maar
    `main` ging tijdens de run verder (#647), en dan merget de taak bewust niet. Zolang #650 open stond sloeg
    hij elke week over en werd hij rood. Op 21 december lagen er vijftien kleine updates klaar.
  - Vervolg: #650 is op 25 december gesloten (akkoord van Michel), zodat de volgende run op maandag een
    nieuwe kan maken; controleer dat. Daarna beslissen of de
    taak bij een verschoven `main` zelf opnieuw mag proberen, en of `report` rood hoort te zijn voor updates die
    `onderhoud` dezelfde ochtend verwerkt.

De relay en de server live bijwerken voor A-26 is een productie-update en wacht op akkoord van Michel. Dat
is strenger dan punt 3 van het mandaat; voor dit werk geldt zijn opdracht van 22 december.

## Bewaking

Michels eigen monitor dekt Plex, Jellyfin en Emby; uitbreiden kan alleen hij. Voorstel, na de reparaties: Trakt, Simkl, Seerr,
Tautulli, OpenRouter en Ollama aan die monitor toevoegen, en de bestaande live-test wekelijks draaien
tegen Jellyfin en Emby (stabiel en beta), zonder pull requests te blokkeren.

De proef voor stabiele versies staat op `main` (PR #854, 26 december 2026): `media-server-proof.yml` draait elke dinsdag en met de
hand `test/live/emby_live_test.dart` tegen Jellyfin 10.10.7 en 10.11.11 en Emby 4.10.3.0, met verzonnen media en vaste
versies. Rood opent het issue "Proef tegen Jellyfin en Emby", groen sluit het. Lokaal gedraaid; de eerste run op GitHub
moet nog komen. Jellyfin 12 en beta's zitten er niet in.

## Toestelbewijs

In de acceptatieronde (A-22). Elke bouwbranch zet zijn punten in de lijst in
[`unified-2026-closure.md`](../../unified-2026-closure.md): scrubben op
Jellyfin 12, Emby naast Plex op Home, drie niveaus collecties heen en terug, een Emby-trailer, en AV1
1080p en 4K HDR op iPhone, Apple TV en Mac, met zoeken en hervatten tijdens transcoderen en de serverlogs ernaast. Een geïsoleerde Plex-testserver
met een samengevoegde serie moet nog uitwijzen welke nummers Plex daar per aflevering meegeeft.

## Klaar is

Elke regel met "Bouwen" is gemerged met een regressietest die zonder de reparatie rood is, de
toestelpunten staan in de acceptatielijst, en de uitkomst per punt is aan Michel gemeld.
