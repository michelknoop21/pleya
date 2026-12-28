# Lezerproef B2p: de proef zelf

Roadmap: D-01. Unified impact: geen (onderzoek).

**Deze branch wordt niet gemerged.** Hij bewaart de wegwerpproef van 28 december 2026, zoals rij B2p
van het plan vraagt ("De proef blijft op een eigen branch en wordt niet gemerged"). Het verslag staat
op `main` in `docs/plans/2026-12-28-alles-open/BOEKEN-LEZERPROEF.md`, via PR #918. Er is niets
gewijzigd in `pleya_web/`, `lib/`, `pubspec.yaml` of een lockfile van de repo.

Alles hier is een proefopstelling. De server, het boek, de sleutel (`proef.access_token`, waarde
`GEHEIM-TOKEN`), de bearer (`proef-token-123`) en de cookie (`proef_sessie`) zijn verzonnen voor de
proef. Geen ervan bestaat in Pleya Web of Pleya Server.

## Wat er staat

| Pad | Wat |
| --- | --- |
| `maak_epub.py` | Maakt het proefboek met eigen tekst, het manifest en de positielijst. Geeft altijd hetzelfde bestand |
| `boek/` | Het proefboek (`proefboek.epub`, sha256 `43682a10...`), `manifest.json` en `positions.json`. De uitgepakte boom maakt het script opnieuw |
| `proefserver.mjs` | Bootst de vorm van pakket E na en serveert de bundel op dezelfde oorsprong. Schakelaars: `AUTH`, `JS`, `CORS`, `BELEID`, `POS` |
| `app/` | De SvelteKit-app met de pagina `/lezer`. `csp.ts` is een kopie van `pleya_web/csp.ts` op `3ea7d0e30` |
| `bouw.sh`, `bouw-alles.sh` | Bouwt een bundel met extra CSP-bronnen. De extra CSP per bundel staat in `bouw-alles.sh` |
| `proef.cjs`, `alles.sh`, `toon.py` | Een scenario draaien, alle scenario's draaien, een uitkomst tonen |
| `uit/` | Bewaarde uitvoer: per scenario een JSON met de plek, de consolemeldingen en elke aanvraag; `samenvatting.txt`; per bundel het bouwlog, de extra CSP en de CSP in de pagina; vier schermbeelden |
| `flutter-uit/pub-add.txt` | De uitvoer van `flutter pub add` in een lege app onder Flutter 3.44.0 |

Het scenario `d-js-lever` is de tegenproef op afscherming: de proefserver levert daar een script uit
het proefboek met een scripttype. Het toont wat de proefopstelling dan toelaat, niet iets over het
huidige Pleya Web.

## Herhalen

Gedraaid met Node 24.22.3 voor de bouw, Playwright 1.63.0 en Chromium 158.0.8127.88. De paden naar
Node en Playwright in `bouw.sh` en `alles.sh` zijn die van de cloudsessie; pas ze aan.

```sh
python3 maak_epub.py boek
(cd app && npm ci)
./bouw-alles.sh
./alles.sh
```

Voor het Flutter-deel: `flutter create --no-pub --platforms=ios,android,macos` in een lege map, dan
de drie opdrachten uit `flutter-uit/pub-add.txt`.
