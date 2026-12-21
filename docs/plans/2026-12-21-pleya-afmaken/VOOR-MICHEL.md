# Voor Michel

Bij het [plan Pleya afmaken](PLAN.md) en het
[mandaatbesluit](../../DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden). Hier staat alleen wat op
Michel wacht. Al het andere loopt door zonder hem. De lijst wordt per bundel bijgewerkt; status van
werk staat in de registers, niet hier.

Stand: 21 december 2026.

## Nu

| Punt | Wat je doet | Wat erop wacht |
| --- | --- | --- |
| Build 471 | Apple TV: slaaptest van de inlog. iPhone: opnieuw inloggen bij Pleya Server en kijken of het blijft. | Bevestiging dat de inlog-fix op toestellen werkt |
| Cloudflare | Controleren dat `/pleya/v1/*` op `web.pleya.app` langs geen inlogpoort (Access) gaat. | Zekerheid dat inlogverversing via `web.pleya.app` niet door een poort wordt omgeleid (zie [restlijst](../../qa/2026-12-21-server-restlijst.md)) |
| Mac-rapport | De controleprompt uit PR #721 (agent-setup, nog niet gemerged) op de Mac draaien en het rapport terugsturen. | Het Mac-deel van de agent-setup |
| E-01 | Prijs en Free/Pro kiezen ([BESLUITEN.md](BESLUITEN.md), punt 13). | E-03 (aankoop en herstel) en daarmee de release |
| X6 | Het protocolvenster voor X6 (kopie is geen kijkactie) openen of niet; het verandert de betekenis van `WatchHistoryEntry.updated_at` ([BESLUITEN.md](BESLUITEN.md), punt 8). | X6 in de masterlijst |
| B2 (C-07) | Lokale DNS-regel of publiek A-record voor LAN first, na de NAS-metingen (punt 10). | Fase 1 van C-07 |
| S25.7 | Bestemming van de off-site back-up en de plek van de sleutel kiezen. | Het venster voor S25.7 |

## Per bundel

Zodra een bundel gemerged is staat hier de prompt voor de lokale sessie op je Mac (map
[`prompts/`](prompts/)). Jij start de sessie en plakt de prompt; de sessie doet testinstance,
builds en, na een geslaagde testronde en een geverifieerde back-up, productie.

Nog geen bundel klaar.

## Aan het eind

- De grote acceptatieronde op Apple TV, iPhone, iPad en Mac (fase 3), in één keer.
- De juridische toets (E-05) en het indienen bij App Review.
