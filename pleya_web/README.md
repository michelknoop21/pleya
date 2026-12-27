# Pleya Web

De meegeleverde webclient van Pleya Server, opgeleverd in **PS-3W**. De fase staat in
[docs/pleya-server-architecture.md](../docs/pleya-server-architecture.md#fase-3w-pleya-web-schil-bladeren-en-zoeken),
het afwijkingsvoorstel in [docs/pleya-server-ps3w-proposal.md](../docs/pleya-server-ps3w-proposal.md).

**Pleya Web is een gewone Pleya Protocol-client** die toevallig samen met de server wordt
uitgeleverd. Alles wat hier op het scherm komt, komt via `/pleya/v1`. Geen tweede API, geen
`/internal/`-route, geen directe database, ook niet nu de bundel in dezelfde binary zit. Dat is
[DEC-046](../docs/DECISIONS.md#dec-046-pleya-web-is-een-protocolclient-en-co-distributie-geeft-geen-extra-rechten),
en het geldt vanaf de eerste regel code.

## Wat er staat

Setup en inloggen, een schil met navigatie die op capabilities draait, Home met
`recently_added`, bibliotheken met cursorpaginering en sortering, zoeken volgens
[DEC-045](../docs/DECISIONS.md#dec-045-zoeken-levert-standaard-films-series-en-afleveringen-geen-seizoenen),
een detailpagina voor film, serie, seizoen en aflevering, en een serveroverzicht uit
`GET /server` en `GET /info`.

Wat er níét staat, en waarom: afspelen en `<video>` horen bij PS-4, en poort 3 en poort 4 uit
[docs/pleya-server-gates.md](../docs/pleya-server-gates.md) staan nog open. Kijkstatus bestaat niet
in dit protocol (`capabilities.watch_state` is `false`), dus `continue_watching` en `next_up`
worden niet eens opgevraagd. Samenvatting, genres, cast en beoordelingen zitten niet in `Item` en
komen in PS-7. Scans, jobs, opslag en bibliotheekbeheer hebben geen endpoint; dat zijn G6 en G7 en
die krijgen eerst een fase. Er staat daarom nergens een knop die niets doet.

## Draaien

```sh
bun install
bun run dev                     # tegen een server op http://127.0.0.1:8832
PLEYA_SERVER_ORIGIN=http://nas:8832 bun run dev
```

De ontwikkelserver proxyt `/pleya` naar de echte server. In de uitrol staan bundel en API op
dezelfde origin, dus de client gebruikt altijd relatieve paden en heeft nooit CORS nodig; die
proxy houdt dat in ontwikkeling waar.

```sh
bun run check                   # svelte-check in TypeScript strict
bun run test                    # unit- en componenttests (vitest)
bun run api:check               # de gegenereerde client tegen het contract
bun run build                   # statische bundel in build/
scripts/build-into-server.sh    # bouwen én in pleya_server/internal/web/dist zetten
```

## De bundel in de binary

`pleya_server/internal/web` embed `dist/` met `//go:embed all:dist` en serveert hem achter de
protocolroutes. `/pleya/v1/*`, `/healthz` en `/readyz` houden altijd voorrang; alleen een pad dat
geen bestand is en niet onder een van die prefixen valt krijgt `index.html`. Dat is een Go-test in
`internal/web` en `internal/api/web_routes_test.go`, geen aanname.

De frontend wordt hier gebouwd en niet in de containerbuild. De uitvoer is architectuurloos, en de
NAS bouwt de Go-binary zelf omdat hij amd64 is; een Bun-toolchain op een Celeron zou hetzelfde
resultaat opleveren voor meer tijd en meer geheugen. `pleya_server/deploy-nas.sh` roept
`scripts/build-into-server.sh` zelf aan.

**Een release bevat nooit stil een lege frontend.** De ontwikkel- en testbuild compileert zonder
bundel, zodat `go test ./...` geen Bun nodig heeft; de releasebuild draagt `-tags release` en
daarmee een `//go:embed dist/index.html`, die zonder bestand op de compiler faalt:

```
internal/web/release.go:18:12: pattern dist/index.html: no matching files found
```

## Het designsysteem

De Flutter-app is de enige designbron. `src/styles/tokens.css` neemt letterlijk over:

| Groep | Bron in de app |
| --- | --- |
| kleur per themamodus, accent, success, error | `lib/theme/mono_theme.dart` |
| radii, ruimte, de drie duren, scrim-gedrag | `lib/theme/mono_tokens.dart` |
| breekpunten, poster- en aflevering-aspecten | `lib/utils/layout_constants.dart` |
| knop-padding en -radius | `monoTheme()`, `buttonStyle` |
| kaartmaten en regelhoogtes | `lib/widgets/media_card_grid_layout.dart` |
| zijbalk 80/220, rode balk op het actieve item | `lib/widgets/side_navigation_rail.dart` |
| bottom bar met indicator van 18×3 | `lib/screens/main_screen.dart` |

Het donkere thema (`dark`) is de standaard. De app start op OLED, maar de northstar van het web
tekent donkergrijs, en OLED zet het paneel zo dicht bij de achtergrond dat de diepte verdwijnt.
OLED blijft kiesbaar (zie "Thema's" hieronder).

Wat web-eigen is: `prefers-reduced-motion`, `:focus-visible`, CSS Grid, `aspect-ratio`,
browser-eigen schuiven, en een hero die met de breedte meebeweegt. Hover staat overal achter
`@media (hover: hover)`. Raakvlakken zijn minstens 44 px. Het TV-focusmodel uit `lib/focus/` en de
1080p-schaalfracties uit `TvLayoutConstants` zijn **niet** overgenomen: een browservenster is geen
televisie.

Twee kleuren uit de app staan bewust niet in de tokens: het teal `#54B9C5` in
`lib/widgets/hub_section.dart:547` en het rood `#F42B1F` in
`lib/widgets/video_controls/tv_info_panel/tv_panel_widgets.dart:15`, dat net naast `kAccent`
`#E5140F` zit. Ze staan als design debt in hoofdstuk 24.3 van de architectuur en worden in app en
web samen rechtgetrokken, niet eenzijdig hier.

### Kaart, hero en rail

`MediaCard` is één item in een raster of rij, met de staten van northstar-scherm 16: rust, hover
met acties, toetsenbordfocus, voortgang, gezien, nieuw, aflevering in Verder kijken, volgende
aflevering (`shape="wide"`), geen artwork en versies. `Hero` staat bovenaan Home op de geometrie
van beeld 01 (21:9 vanaf 1200, 16:9 vanaf 900, daaronder een portret); Afspelen verschijnt alleen
met een `playHref`, synopsis alleen met een `summary`. `HubRail` is een horizontale rij met kop,
"View all", een fade rechts en pijlen vanaf 900 met een muis, en tekent zich niet zonder items.

`Artwork.svelte` vraagt per vlak een trede van de artworkladder (`src/lib/util/srcset.ts`: 240 tot
1920 voor poster, 480 tot 3840 voor backdrop), gemeten aan de getekende breedte maal de
`devicePixelRatio`. Alleen als de server `capabilities.artwork_sizes` meldt gaat die trede als
`?width=` over de lijn; zonder de vlag komt het origineel terug. Een vervangbare loader loopt via de
Svelte-context in `artworkLoader.ts`; de galerij en de tests gebruiken hem om zonder server beeld
te hebben, productie zet hem nergens.

### Letters

De app levert Inter in 400, 500 en 700 (`pubspec.yaml`) en gebruikt daarnaast op tientallen
plekken `w600`, `w800` en `w900`, die Flutter naar het dichtstbijzijnde bestand afrondt. De
CSS-fontmatching doet hetzelfde. Er is geen variabele Inter in de repository, en er een toevoegen
zou web juist van de referentie laten afwijken.

De drie bestanden zijn wel omgezet naar woff2: samen 1,8 MB aan OTF is over een LAN de eerste
seconde van elk bezoek, en 548 kB is dat niet. Dat is een hercodering en geen andere letter.
ArchivoBlack, de displayletter van de hero-titel, komt op dezelfde manier uit
`assets/fonts/ArchivoBlack-Regular.ttf`. Opnieuw maken uit `assets/fonts/`:

```sh
docker run --rm -v "$PWD/static/fonts:/f" -v "$PWD/../assets/fonts:/src:ro" -w /f \
  python:3.12-slim sh -c "pip install --quiet fonttools brotli && python3 -c \"
from fontTools.ttLib import TTFont
for n, ext in [('Inter-Regular','otf'),('Inter-Medium','otf'),('Inter-Bold','otf'),('ArchivoBlack-Regular','ttf')]:
    f = TTFont(f'/src/{n}.{ext}'); f.flavor = 'woff2'; f.save(f'/f/{n}.woff2')
\""
```

Beide families vallen onder de SIL Open Font License 1.1, zo staat het in de naamtabel van de
bronbestanden: Inter van The Inter Project Authors (Rasmus Andersson), ArchivoBlack van The
Archivo Black Project Authors (Omnibus-Type). De OFL staat omzetten naar woff2 en herverdelen
toe, op voorwaarde dat de licentietekst meegaat (https://openfontlicense.org). Die staat in
`static/fonts/OFL.txt` en gaat mee in de bundel; `src/fonts.test.ts` bewaakt dat elk lettertype
er een regel in heeft.

De merkmarkeringen in `static/brand/` komen uit `scripts/gen_brand_assets.py`, net als elk ander
afgeleid merkbeeld:

```sh
python3 scripts/gen_brand_assets.py   # vanuit de repo-root
```

Ze stonden hier eerder als handmatige `sips`-verkleining, en dat is precies misgegaan: toen de P
veranderde bewogen ze niet mee, dus `app.html`, `NavRail.svelte`, `+layout.svelte`, `login/` en
`setup/` tekenden maandenlang nog de oude, handgemaakte P. Een afgeleid merkbeeld hoort geen eigen
handmatig recept te hebben.

De navigatieglyphs staan inline in `src/lib/components/NavIcon.svelte`, met de paden letterlijk uit
`assets/icons/nav/`. Wijzigt daar een glyph, dan hoort hij hier mee te wijzigen.

### Primitieven

De bouwstenen staan in `src/lib/components/`, elk met een eigen test. Eén regel per component:

- `Field`: tekstveld met label, hint en foutregel; `label`, `error`, `hint`, `type`, `mono`, `hideLabel`, en een `children`-snippet voor een eigen invoer.
- `Select`: keuzelijst in dezelfde omhulling als `Field`; `options`, `placeholder`, `error`.
- `Toggle`: schakelaar met `role="switch"`; `label`, `description`, `checked`, `onchange`.
- `Choice`: één keuze uit tegels of een lijst (radiogroep); `legend`, `options`, `layout`, `columns`.
- `Panel`: kaart met kop en acties; `title`, `actions`, `flush`, `tone` (`danger` of `warn`).
- `StatTile`: getal met label en optioneel een lijntje; `label`, `value`, `unit`, `sub`, `spark`.
- `StatusPill`: korte status als capsule of stip; `label`, `tone`, `size`, `variant`.
- `Alert`: melding in toon `warn`, `err` of `info`; `title`, `children`, `actions`, `live`.
- `Chips`: filterchips als groep; `options`, `selected`, `multiple`, `variant`.
- `DataTable`: tabel die onder de breekpunt stapelt; `columns`, `rows`, `cell`, `empty`, `stack`.
- `Steps`: voortgang in stappen; `steps`, `current`.
- `ConfirmDialog`: bevestiging van een ingrijpende actie, met `requirePhrase` om een zin over te typen en `busy`.
- `Skeleton`: één wachtvlak; `kind` (block, line, title, card of hero), `shape`, `width`, `height`.
- `SkeletonPage`: een hele pagina aan wachtvlakken; `variant` (home, grid, detail of compact).
- `StorageMeter`: gesegmenteerde balk met legenda; `segments`, `total`, `format`, `empty`.
- `StateView`: alleen nog leeg en fout. Laden is `Skeleton` of `SkeletonPage`.

### Diepte en kleurgebruik

Diepte komt vooral uit lagen in één neutrale tint. Een vlak is `--panel`, een verzonken veld erin
is `--inset-bg`, een verhoogd element binnen een paneel is `--panel-2`, en `--hairline` is de
randlijn. `--ring-shadow` legt daar een ring van 1 px plus een zachte schaduw onder, op `Panel`,
`StatTile` en de dialoog; op OLED valt de schaduw weg en doet de ring het werk. Focus heeft er niets
mee te maken: dat is de globale `:focus-visible` in `src/styles/base.css`, 3 px (`--ring`) in
`--ink` op een gap van 3 px.

Tekst die een toestand draagt gebruikt een `ink`-token (`--danger-ink`, `--warn-ink`,
`--ok-ink`). Grafische vlakken, zoals een segment van de opslagbalk of de lijn van een sparkline,
gebruiken een `graphic`-token (`--amber-graphic`, `--blue`). De twee groepen vallen in het donker
samen, maar niet in het lichte thema: tekst moet daar 4,5:1 halen op wit, een vlak 3:1. Een amber dat
als vlak 3:1 haalt, haalt als tekst geen 4,5:1, dus er zijn er twee. Gebruik nooit `--amber` of `--ok`
voor tekst.

### Thema's

`dark` is de standaard (`data-theme="dark"` in `src/app.html`). `oled`, `light` en `system` zijn
kiesbaar in Mijn Pleya (`ThemePicker`); de keuze staat in `localStorage` en valt bij geweigerde
opslag terug op `dark`. Een eigen kleur hoort in `tokens.css` onder elk van de drie paletten, niet
in het component.

### Galerij en opnamen

`/dev/primitives` toont alle primitieven in alle staten en bestaat alleen onder `bun run dev`: in
een build geeft hij 404 (`+page.ts`, bewaakt door `guard.test.ts`). De opnamen in
`docs/qa/s7-primitives/` komen uit `scripts/primitives-shots.ts`:

```sh
bun run dev
PLEYA_DEV_URL=http://localhost:5173 bun run scripts/primitives-shots.ts
PLEYA_SHOTS_THEME=light PLEYA_DEV_URL=http://localhost:5173 bun run scripts/primitives-shots.ts
```

`PLEYA_SHOTS_THEME` (`light` of `oled`) maakt alleen de opnamen van dat thema opnieuw.

### Geen inline stijl

De CSP laat geen `style`-attribuut toe (zie "Content Security Policy"). Variatie loopt via klassen
en tokens. Voor een waarde die per instantie verschilt, zoals de breedte van een segment in
`StorageMeter`, gebruik je een Svelte-`style:`-directive: die zet de eigenschap via de CSSOM en
valt niet onder de regel.

## Taal

Er zijn twee catalogi, Engels en Nederlands, en elke zichtbare tekst gaat door `t()`. Elke
catalogus heeft twee helften: `shared.ts` wordt gegenereerd uit `lib/i18n/en.i18n.json` en
`nl.i18n.json` van de app (`bun run scripts/gen-i18n.ts`, alleen de expliciet gekozen sleutels),
`web.ts` en `web.nl.ts` bevatten wat alleen de webclient kent. Ontbreekt een sleutel in het
Nederlands, dan valt `t()` per sleutel terug op Engels, en ontbreekt hij ook daar dan komt de
sleutel zelf terug.

De taal volgt deze volgorde: de bewaarde keuze (`localStorage`, sleutel `pleya.locale`), dan de
browsertalen, dan Engels. Een browser op Duits krijgt dus Engels. `initLocale()` bepaalt dit
bovenaan de layout, vóór de eerste markup, en zet `<html lang>`.

Een taalwissel herlaadt de pagina. `t()` leest een gewone variabele en geen `$state`, en labels die
in een `<script>`-blok worden berekend (`ThemePicker`, `navItems`) zouden anders in de oude taal
blijven staan. De sessie wordt na herladen hersteld via de HttpOnly-cookie, of via het bestaande tokenpad op oudere servers en legacy-sessies.
Weigert de opslag, dan gaat de taal alleen in het geheugen om.

`web.nl.ts` gebruikt `satisfies Record<WebKey, string>`: een ontbrekende of overtollige sleutel is
een compileerfout in `bun run check`. `src/lib/i18n/parity.test.ts` bewaakt dat geen
Nederlandse tekst stilzwijgend een kopie van de Engelse is (uitzonderingen staan in
`SAME_ON_PURPOSE`) en dat plaatshouders in beide talen gelijk zijn; `literals.test.ts` weigert vaste
`aria-label`-, `title`-, `placeholder`- en `alt`-teksten in de componenten (de dev-galerij is
uitgezonderd).

De northstar (`docs/assets/pleya-web-northstar`) bepaalt de terminologie. Gedeelde app-termen die
daarvan afwijken, worden in web niet overgenomen maar als eigen webtekst gevoerd.

De opnamescripts (`screenshots.ts`, `primitives-shots.ts`) nemen `--locale nl|en`: dat zet de
browsertaal van de context en wist `pleya.locale` vóór elk script van de pagina draait, zodat een
eerdere keuze de vlag niet overschrijft. De opnamen staan in `docs/qa/s7-locale/`.

## Het contract

`src/lib/api/schema.d.ts` wordt gegenereerd uit `docs/pleya-protocol/v1/openapi.yaml` en wordt
nooit met de hand aangeraakt. `scripts/check-api-types.sh` genereert opnieuw en vergelijkt
byte-voor-byte; `src/lib/api/schema.test.ts` doet de goedkope helft door de bron-hash in de kop te
toetsen. Samen is dat wat de codegen-sectie van `scripts/ci_checks.sh` voor Dart doet.

Een pad dat het contract niet kent bestaat in `client.ts` niet, want dan compileert het niet.

## Auth

Achter `capabilities.cookie_auth` vragen nieuwe setup/logins de bestaande cookiemodus: access
blijft in geheugen, refresh staat in een HttpOnly/SameSiteStrict-cookie. Herladen vraagt een
nieuwe access via die cookie. De browser-POST moet van een toegestane origin komen; er is geen
stille terugval op een JavaScript-refreshcredential wanneer cookieherstel wordt geweigerd.

Oude servers krijgen geen `credential_mode`. Een bestaande token-sessie gebruikt zijn huidige
opslag (access per tab in `sessionStorage`, refresh in `localStorage`) tot zijn eerstvolgende
verversing. Staat `capabilities.cookie_upgrade` aan, dan ruilt die verversing het token in voor de
cookie en wist hij het uit `localStorage`. Weigert de server de origin, dan blijft de sessie op het
token. Niemand hoeft daarvoor opnieuw in te loggen, en een ander tabblad volgt bij zijn volgende
verversing.

Eén verversing tegelijk tussen tabbladen loopt over `navigator.locks` (`tokenRefresher.ts`). Die API
bestaat alleen in een secure context, dus op `http://` blijft het bij het respijt van de server.

Vernieuwen wordt per accountgeneratie samengevoegd. Late antwoorden mogen een nieuw account
niet vervangen of een oude aanvraag met diens credential herhalen. Afmelden gebruikt het bestaande
`POST /auth/logout` achter `capabilities.sessions` en wist daarna de eigen lokale toestand.

## Browserspeler

De bestaande `PlayerSession` volgt het playbackplan; `Player` rapporteert pas na werkelijk
spelen via `WatchProgress`, met vaste kijkronde-ID, serverrevision en passieve voortgang.
Bladeren schrijft geen kijkstatus. Sluiten verstuurt de laatste stand met keepalive; een
concurrerende verouderde CAS mag de server veilig weigeren.

Externe SRT/VTT gebruikt de bestaande geautoriseerde ondertitelroute en blob-URLs. SRT wordt
begrensd naar WebVTT omgezet; ingebedde tekst verschijnt alleen achter de leveringscapability.
Laden/vervangen is annuleerbaar, mislukken behoudt het actieve spoor en Uit ruimt het op.
ASS/bitmap-burnconsumptie en andere open acceptatie staan in de servermasterlijst; deze
tekst sluit geen fase, hardware- of releasepoort.

## Artwork

`GET /pleya/v1/artwork/{id}` is klasse `authenticated` en accepteert alleen een
Authorization-header. Een `<img src>` kan die niet zetten, en een service worker die hem injecteert
vraagt een secure context, wat `http://nas:8832` op een LAN niet is. `Artwork.svelte` haalt de
bytes daarom met `fetch` op en hangt ze als object-URL aan het element: luie strategie via
`IntersectionObserver`, annuleren bij verdwijnen, en elke object-URL precies één keer intrekken.

De meting uit acceptatiecriterium 6 draait met `scripts/measure-artwork.ts` tegen een raster van
vijfhonderd posters. De uitkomst: 28 van 104 cellen laden bij binnenkomst, tijdens het
raster staan er 500 object-URL's uit bij 7,3 MB heap, erna 0 en 1,8 MB, en tien keer heen en weer
scheelt 0,2 MB tussen de eerste en de tweede helft. Alle drie de voorwaarden gehaald.

Het script stopt met een fout zodra de grootste bibliotheek kleiner is dan het doelaantal. Een raster
van twee posters ruimt altijd netjes op, dus zonder die grens levert een te kleine bibliotheek een
oordeel op dat er geslaagd uitziet en niets bewijst.

## Content Security Policy

De CSP staat in `pleya_web/csp.ts` en komt als meta-tag in de gegenereerde HTML, niet als
Go-header. SvelteKit schrijft één bootstrapscript inline en zet de hash daarvan in die meta-tag;
een browser doorsnijdt alle policies, dus een Go-header met `script-src 'self'` zou datzelfde
script alsnog blokkeren. De Go-laag stuurt `frame-ancestors 'none'`, de enige directive die een
meta-tag niet mag dragen, plus de headers buiten CSP.

`style-src` is `'self'` zonder `'unsafe-inline'`, en dat vraagt dat geen enkele component een
`style`-attribuut zet. Enige uitzondering is SvelteKit's eigen routeaankondiging
(`#svelte-announcer`): die stijlt zichzelf inline na hydratie, buiten Kits hashmechanisme om. Daarom
staat naast `'unsafe-hashes'` de hash van die ene stijltekst in `pleya_web/csp.ts`; elk ander
inline stijlattribuut blijft geblokkeerd. `src/csp.test.ts` rekent die hash uit Kits broncode na
en faalt bij een Kit-versie die de tekst wijzigt. Browsers zonder `unsafe-hashes`-ondersteuning
melden een schendingsregel in de console, zonder functioneel effect: `base.css` houdt het element
dan alsnog verborgen.

`worker-src 'self'` en `manifest-src 'self'` horen bij de installeerbare web-app hieronder.

## Installeerbare web-app

Pleya Web is als app te installeren (DEC-237 in `docs/DECISIONS.md`): `static/manifest.webmanifest`,
de tags voor het beginscherm van iPhone en iPad in `src/app.html`, en een service worker in
`src/service-worker/`. De iconen komen uit `scripts/gen_brand_assets.py`.

De worker bewaart alleen de statische schil van de build: `_app/immutable`, de letters, de
merkbeelden en `offline.css`. Geen HTML, geen API, geen artwork, geen stream, geen ondertitel.
Afmelden en van profiel wisselen hoeven daarom niets te wissen. De regel is een toelatingslijst en
staat als pure functie in `src/lib/pwa/shellPolicy.ts`; wie daar iets aan toevoegt dat van een
gebruiker is, heeft eerst een besluit nodig.

Een navigatie gaat eerst naar het netwerk; zonder netwerk komt er een korte pagina in het
Nederlands of Engels. Wat de server antwoordt gaat ongewijzigd door, ook een 401 of een 5xx. Elke
build heeft een eigen cache en een nieuwe worker gooit de vorige weg. De Go-laag geeft
`service-worker.js` en het manifest `no-cache`.

Installeren is alles of niets (`src/lib/pwa/shellWorker.ts`). De server geeft voor een pad dat geen
bestand is de app terug met status 200, dus de worker keurt elk schilbestand zelf: een foutstatus,
een omleiding of een inhoudstype dat niet bij het soort bestand past (HTML of JSON voor een
.js-bestand bijvoorbeeld) laat de installatie mislukken, zonder halve cache, en de vorige worker
werkt door. Code, stijl en letters hebben een vast type; een beeld mag elk beeldtype hebben, omdat een laag
ervoor het mag omzetten. De lijst van soorten staat in `shellWorker.ts`; een nieuw soort bestand in
de build voeg je daar toe, anders installeert de worker niet. `bun run shell:check` loopt de
gebouwde bundel daarop na en draait in CI na de build.

Wat je moet weten voor je het ergens neerzet:

- De worker heeft https nodig, of localhost op het toestel zelf. Via `http://<ip>` thuis is er geen
  worker, geen offlinepagina en in Chromium geen installatie; de web-app zelf werkt daar gewoon.
- Hij werkt alleen in de wortel van een origin. Manifest en offlinepagina gebruiken absolute paden.
- Een nieuwe build haalt de hele schil opnieuw op: ruim 230 bestanden, ongeveer 3 MB.
- Een certificaat dat niet (meer) vertrouwd wordt, toont ook "Geen verbinding met de server". Een
  worker ziet het verschil met een weggevallen netwerk niet.

In `vite dev` wordt de worker niet gebundeld; meten doe je tegen de gebouwde bundel
(`tests/e2e/pwa.spec.ts`, ook los te draaien tegen een verse server). Die tests draaien niet in CI;
wat de worker doet staat daarom ook als gewone test in `src/lib/pwa/shellWorker.test.ts`. De worker
heeft een eigen `tsconfig.json`, en `bun run check` controleert hem apart.

**Wie `src/service-worker/index.ts` wijzigt, draait `tests/e2e/pwa.spec.ts` met de hand** tegen de
gebouwde bundel en noemt de uitslag in de PR. Dat bestand hangt de geteste functies aan de
gebeurtenissen van de browser, en die koppeling ziet vitest niet: `waitUntil` weglaten, een header
niet doorgeven of de lijst van de schil anders opbouwen blijft daar groen. Hetzelfde geldt voor een
wijziging in `shellWorker.ts` of `shellPolicy.ts` die verandert wat de worker bewaart of
beantwoordt.

```sh
eval "$(scripts/e2e-stack.sh up)"
bunx playwright test tests/e2e/pwa.spec.ts
scripts/e2e-stack.sh down
```

## De NAS bereiken

De server luistert op de NAS alleen op `127.0.0.1`, dus geen enkele machine op het LAN komt erbij;
openstellen hoort bij PS-11. De gewone omweg, `ssh -L`, werkt daar niet: de sshd van DSM weigert
poortdoorgifte met `administratively prohibited: open failed`, ongeacht wat `authorized_keys`
toestaat.

`scripts/nas-tunnel.ts` overbrugt dat zonder iets aan de NAS te veranderen. Per verbinding start hij
over SSH een `python3` op de NAS die stdin en stdout aan `127.0.0.1:8832` koppelt. Geen poort open,
geen bestand, geen configuratie, en niets dat een herstart overleeft.

```sh
bun run nas:tunnel            # daarna http://127.0.0.1:18832 in de browser
PORT=19000 bun run nas:tunnel
```

De end-to-end-suite draait er ook tegen, met de inloggegevens uit de omgeving:

```sh
PLEYA_E2E_BASE_URL=http://127.0.0.1:18832 \
PLEYA_E2E_USER=... PLEYA_E2E_PASS=... \
  bun run test:e2e
```

**Playwright legt bij een fout geen trace en geen schermafbeelding vast.** Elke test die inlogt typt
een wachtwoord in een veld, en dat veld staat in leesbare tekst in de ARIA-boom die Playwright
opslaat. Tegen de wegwerpstack is dat een testwachtwoord, tegen een echte server een credential op
schijf. Aanzetten kan bewust met `PLEYA_E2E_ARTIFACTS=1`, en dan alleen tegen de wegwerpstack.

## Tests

```sh
bun run test                                    # unit en component
eval "$(scripts/e2e-stack.sh up)"               # echte stack: binary, Postgres, ffprobe
bun run test:e2e                                # end-to-end plus axe
bun run scripts/measure-artwork.ts              # de artworkmeting
scripts/e2e-stack.sh down
```

De end-to-end-tests draaien tegen de echte binary met de echte API, niet tegen `vite dev` en niet
tegen mocks. Dat is het punt: ze meten of de bundel geserveerd wordt, of de protocolroutes
voorrang houden, en of de flow tegen het echte contract werkt.

`tests/e2e/a11y-routes.spec.ts` draait axe (`wcag2a` tot en met `wcag22aa` plus `best-practice`)
op elke route en staat, in het Engels en het Nederlands, op de breedtes uit `WIDTHS` in
`tests/e2e/helpers.ts`: 320, 390, 768, 1024, 1280, 1440, 1600 en 1920 (die laatste op 1080
hoog). Per meting eist hij nul overtredingen, hooguit 1 px horizontale overloop, de juiste
`lang` en een hoofdnavigatie met naam. De setupmeting heeft een server zonder eigenaar nodig en
draait dus alleen op een verse stack; de spec staat daarom alfabetisch vóór `auth.spec.ts`.

`scripts/routes-shots.ts` legt elke route en de staten 12 (inloggen met een fout), 13 (lege
bibliotheek), 14 (server onbereikbaar) en 15 (laden) vast op 1920, 1440, 1280, 390 en 320, en
naast het northstar-beeld op de breedtes waarop dat bestaat. De staten komen uit `page.route`,
niet uit een nagebootste server. Uitvoer en toelichting staan in `docs/qa/s7-routes/`.

```sh
bun run scripts/routes-shots.ts ../docs/qa/s7-routes --locale nl
```

Op Apple silicon bouwt de runtime-image van de server niet: `intel-media-va-driver` bestaat
alleen voor amd64. Een compose-override met `platform: linux/amd64` op de dienst `pleya-server`
(via `COMPOSE_FILE=compose.yaml:<override>`) laat de stack onder emulatie draaien; de database
blijft native.
