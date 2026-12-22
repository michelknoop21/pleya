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
| 1 | Plex: afwijkende afleveringsindeling | **Tekortkoming, hoog.** Een samengevoegde serie zoals Monster is afgevangen door DEC-215. Binnen 90 dagen koppelt Pleya nog op nummer: bij een andere volgorde of verschoven nummering komt kijkstatus, positie of afspelen bij een andere aflevering, en een seizoen markeren raakt afleveringen die de bron niet heeft. | Bouwen (branch `claude/afleveringskoppeling`) |
| 2 | Emby: geneste collecties | **Tekortkoming, middel.** Openen, alles afspelen, dubbele items en kringen zijn in orde. Sync-regels en downloads slaan subcollecties over. Jellyfin heeft dit nu al. | Bouwen (`claude/jellyfin-emby-fixes`) |
| 3 | Jellyfin: TrickPlay | De hoofdletters zijn geen probleem. **Wel een andere tekortkoming, hoog:** Jellyfin 12 weigert de previewbeelden (401) omdat Pleya `api_key` stuurt in plaats van `ApiKey`. | Bouwen, zelfde branch |
| 4 | Jellyfin: gerichte updates | In orde: posters, metadata en nieuwe SRT verversen, geen dubbele items. | Niets |
| 5 | Jellyfin: autorisatie | 12.4 in orde. In 13.0-dev geeft een positie naar een kopie schrijven 403. | Herhalen bij de 13.0 release candidate |
| 6 | Jellyfin: OpenAPI 3.1, ontbrekende velden | In orde. | Niets |
| 7 | Emby: AV1 | Protocol in orde. **Klein:** Pleya meldt `DirectStream` bij direct afspelen. Beeld, kleur en hardwaretranscoding zijn hier niet te bepalen. | Melding bouwen; de rest is toestelbewijs |
| 8 | Emby: extra's | In orde, geen dubbele, alles afspeelbaar. | Toestel: trailer starten en teruggaan |
| 9 | Emby: Verder kijken | Voortgang in orde. **Tekortkoming, hoog:** Emby stuurt de datum laatst bekeken niet ongevraagd mee, dus de volgorde klopt niet. | Bouwen, zelfde branch |
| 10 | Emby: jaar en datum | Sorteren en vergrendelen in orde. **Tekortkoming, hoog:** jaar en scores ontbreken in lijsten, zelfde oorzaak als 9. | Bouwen met 9 |

Blijft open bij punt 1, omdat het meer vraagt dan deze reparatie: een wachtende offline rij waarvan het
item-id een andere aflevering is geworden (vraagt een databasekolom), een lokaal bestand dat op
serietitel en nummer koppelt, en Pleya Server, die per aflevering geen datum of extern nummer
meegeeft (vraagt een protocolveld). Bij onbekend bewijs blijft Pleya op nummer koppelen, behalve bij
het afspelen van specials: strenger kost gewone series zonder nummers hun gedeelde kijkstatus
(gedelegeerd besluit, terug te draaien).

## De andere koppelingen

| Koppeling | Wat er speelt | Wanneer | Wat er gebeurt |
| --- | --- | --- | --- |
| Trakt | GitHub-verificatie, verplicht vanaf 1 januari 2027 | Klaar | Michel is sinds 5 oktober 2026 geverifieerd (schermbeeld 22 december) |
| Trakt | [Inloggen moet via `auth.trakt.tv`](https://github.com/trakt/trakt-api/discussions/1031), handhaving vanaf 1 februari 2027 | Versie met de wijziging moet dan bij gebruikers zijn | Bouwen (`claude/trakt-2027`), eigen security-review |
| Trakt | "Gezien" en beoordelingen lezen alleen de eerste pagina (100) | Voor de release | Bouwen, zelfde branch |
| Trakt, Simkl | Verplichte User-Agent ontbreekt | Voor de release | Bouwen, zelfde branch |
| Seerr | Geblokkeerde titel (status 6) toont toch Aanvragen | A-20/A-21 | Bouwen, zelfde branch |
| AniList, MyAnimeList, Simkl | Een mislukte kijkmelding verdwijnt stil bij 429 of time-out | Later | Eerst meten hoe vaak het voorkomt |
| Simkl | De huidige inlogvorm stopt naar verwachting rond april 2027; staat nu uit in releases | Besluit | Zie [VOOR-MICHEL](VOOR-MICHEL.md) |
| Big P, OpenRouter | Webzoeken gebruikt een afgeschreven plugin, zonder einddatum | Later | Vervangen als Big P aan de beurt is |

In de gaten houden, zonder bewezen gevolg: betaald op afstand kijken bij Plex, de nieuwe
JWT-inlog van Plex, andere zoekresultaten in Jellyfin 12, en modellen die Ollama Cloud weghaalt.
Niet onderzocht: Discord, Apple push en iCloud. De TMDB-changelog en de AniList-documentatie waren niet te openen.

## Onderhoud van pakketten

- Relay (`server/`): naar een ondersteunde Go-versie, plus de oude naam op de foutpagina. Eerst.
- Pleya Server: dezelfde en nieuwste Go-versie in CI en in de image.
- `pleya_web`, `website`, fastlane en `scripts/requirements-brand.txt`: bijwerken; eerst nagaan wat er in
  een gebouwd product terechtkomt.

De relay en de server live bijwerken is een productie-update en wacht op akkoord van Michel.

## Bewaking

Michels eigen monitor dekt Plex, Jellyfin en Emby. Voorstel, na de reparaties: Trakt, Simkl, Seerr,
Tautulli, OpenRouter en Ollama aan die monitor toevoegen, en de bestaande live-test wekelijks draaien
tegen Jellyfin en Emby (stabiel en beta), zonder pull requests te blokkeren.

## Toestelbewijs

In de acceptatieronde, via de lijst in [`unified-2026-closure.md`](../../unified-2026-closure.md): scrubben op
Jellyfin 12, Emby naast Plex op Home, drie niveaus collecties heen en terug, een Emby-trailer, en AV1
1080p en 4K HDR op iPhone, Apple TV en Mac met de serverlogs ernaast. Een geïsoleerde Plex-testserver
met een samengevoegde serie moet nog uitwijzen welke nummers Plex daar per aflevering meegeeft.

## Klaar is

Elke regel met "Bouwen" is gemerged met een regressietest die zonder de reparatie rood is, de
toestelpunten staan in de acceptatielijst, en de uitkomst per punt is aan Michel gemeld.
