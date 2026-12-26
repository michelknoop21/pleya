<!-- anti-slop: off -->
# Pleya Verify transport contract v1

Autoritatieve spec voor het `/v1/*` control-plane dat de app aanbiedt
(`lib/automation/automation_server.dart`) en de runner-client die ertegen
praat (`pleya_verify/runner/lib/src/transport/verify_client.dart`). Beide
kanten hebben een test die dit bestand parseert en tegen de eigen
implementatie legt — zie `test/automation/transport_contract_test.dart` en
`pleya_verify/runner/test/transport_contract_test.dart`. Een endpoint dat hier
niet staat, bestaat niet op het control-plane; een endpoint dat hier wel
staat maar ontbreekt in een van beide kanten, is een falende test.

## Auth

Elk `/v1/*`-verzoek:

- `Host` moet `127.0.0.1[:port]` of `localhost[:port]` zijn, anders 403.
- `X-Pleya-Verify: PleyaVerify/1` is verplicht — een constante protocolmarker,
  nooit een geheim. Ontbreekt hij of klopt hij niet, dan 403.
- `Authorization: Bearer <token>` is altijd verplicht, zonder uitzondering.
  `AutomationServer.start()` genereert per launch een eigen, cryptografisch
  willekeurige token (`Random.secure()`, base64url, hetzelfde patroon als
  `FixtureHttpServer.generateControlToken` in `pleya_verify/fixture_server`)
  en schrijft die alleen in `instance.json` naast `port`/`protocolVersion`/
  `pid`. Er bestaat geen bouwtijd-token en geen pad waarop deze check
  overgeslagen wordt. Ontbreekt de header of klopt hij niet, dan 401.
  `X-Pleya-Verify` wordt nergens als tokenwaarde gelezen, en de token zelf
  komt nooit terug in een `/v1/*`-respons, het manifest of een andere
  evidencebundel — alleen `instance.json` draagt hem, en `AutomationServer.
  stop()` verwijdert dat bestand weer.

Elk pad hieronder heeft precies één toegestane HTTP-methode (`GET` of `POST`,
zie de kop per endpoint). Een bestaand pad met de verkeerde methode (bv.
`POST /v1/health`) geeft 405, ná de drie auth-checks hierboven maar vóór de
route zelf draait. Een pad dat niet in deze spec staat geeft 404.

## Endpoints

### `POST /v1/input/drag`

Body bevat `start_x`, `start_y`, `end_x`, `end_y` in logische pixels en
`duration_ms` (1–5000). Stuurt een echte pointer down/move/up-reeks door de
Flutter gesture pipeline. 200 met de reguliere input-resultaatvorm; onvolledige
of ongeldige invoer geeft 400.

### `POST /v1/window`

Verification endpoint for a target's view. On macOS, body
`{"width": 1280, "height": 800}` resizes the app window in logical pixels and
returns the applied dimensions; other targets and non-positive or missing
dimensions return 400. On iOS, body `{"orientation": "landscapeLeft"}` (or
`portrait`, `landscapeRight`) locks the app to that orientation through iOS and
returns `{"ok": true, "orientation": ...}`; other targets and unknown names return
400. An answer is a request, not evidence: the runner measures `/v1/viewport`. On
iPad, iOS honors the request because the driver's isolated app copy sets
`UIRequiresFullScreen`.
Triggert geen events.

### `GET /v1/health`

Geen parameters. 200 met JSON:

```json
{
  "protocolVersion": 1,
  "commit": "<git sha, leeg buiten CI>",
  "platform": "<TargetPlatform.name>",
  "port": 47317,
  "booted": true,
  "bootedAt": "<ISO8601>",
  "frames": {
    "available": true,
    "built": 812,
    "rasterized": 806,
    "lifecycleState": "resumed",
    "framesEnabled": true,
    "hasScheduledFrame": false
  }
}
```

`frames` is alleen diagnose en optioneel: een runner die het veld niet kent negeert het, en een
runner die het verwacht maar niet krijgt (oudere app) behandelt het als onbekend, nooit als fout.
`built` telt de frames waarvoor het framework sinds de start van de verify-server heeft gebouwd,
`rasterized` de frames die de engine als getekend meldde (komt in batches en loopt dus iets achter).
`lifecycleState` (`null` zolang het platform er geen meldde), `framesEnabled` en `hasScheduledFrame`
zijn de waarden van de scheduler. `available` is `false` zolang de teller niet gestart is; het zegt niet of het
registreren bij de binding gelukt is (de app maakt de binding altijd eerder aan). Het antwoord vraagt zelf geen frame aan.

Triggert geen events.

### `POST /v1/warmup`

Geen velden. Laat de app één keer per proces een vervaagd plaatje buiten beeld tekenen, zodat de simulator zijn
Metal-compiler aan het werk zet voordat een scenario begint. De eerste aanroep start het tekenen, elke volgende aanroep
geeft alleen de stand; het antwoord wacht nooit op het tekenen. 200 met JSON:

```json
{"state": "running", "elapsedMs": 412, "frames": {"available": true, "built": 3, "rasterized": 2}}
```

`state` is `running`, `done` of `failed` (dan met `error`). `frames` heeft dezelfde vorm als in `/v1/health`. Er
verandert niets op het scherm. Na afloop vraagt de app één gewoon frame aan, zodat te zien is dat het scherm weer tekent. Een app zonder dit
endpoint geeft 404; de runner slaat het opwarmen dan over. Triggert geen events.

### `GET /v1/ui_tree`

Geen parameters. 200 met JSON:

```json
{
  "declared": [{"id": "nav.discover", "role": "...", "label": "..."}],
  "discovered": [{"label": "...", "focused": false, "canRequestFocus": true, "bounds": {"x": 0, "y": 0, "width": 0, "height": 0}}],
  "duplicates": ["<declared id die dubbel geregistreerd was>"]
}
```

`declared` is leeg totdat widgets een `AutomationDeclaredNode` registreren (zie
A.2/A.8 in het Pleya Verify-plan); `discovered` komt uit een live walk van
`FocusManager.instance.rootScope.traversalDescendants` en is dus altijd
gevuld zodra er een gefocust widget bestaat. `bounds` ontbreekt op een node
zonder gemount `RenderBox` (bv. niet zichtbaar). Labels lopen door
`LogRedactionManager.redact()`. Triggert geen events.

### `GET /v1/focus`

Geen parameters. 200 met JSON in dezelfde vorm als een `discovered`-node uit
`/v1/ui_tree` (`label`, `focused`, `canRequestFocus`, optioneel `bounds`), of
`{"focused": false}` wanneer er niets gefocust is of er nog geen
`WidgetsBinding` bestaat. Triggert geen events.

### `GET /v1/focus/log?since=N`

`since` (optioneel, default `0`): alleen entries met `seq > since`. 200 met
JSON:

```json
{"entries": [{"seq": 1, "at": "<ISO8601>", "from": "...", "to": "...", "cause": "key:Select"}]}
```

`from`/`to` zijn `debugLabel`s van de betrokken `FocusNode`s, `cause` is
best-effort (de laatste early-key-event-beschrijving vóór deze wissel; kan
ontbreken). `seq` is monotoon binnen het app-proces — geen terugblikprobleem.
Triggert geen events (het is zelf al de bron van `focus.changed`).

### `GET /v1/events?since=N`

`since` (optioneel, default `0`): alleen events met `seq > since`. 200 met
JSON:

```json
{"events": [{"seq": 1, "name": "focus.changed", "data": {"from": "...", "to": "..."}, "at": "<ISO8601>"}]}
```

Emitted vandaag, met de bron per naam:

- `focus.changed` (`{"from": "...", "to": "..."}`) — `AutomationFocusLog`, elke
  focuswissel.
- `screen.changed` (`AutomationRouteObserver`) — een routetransitie.
- `route.changed` (`{"destination": "...", "nested": "...", "tab": "..."}`,
  `AutomationRouteState`) — de TV-shell of de hoofdtab verplaatst zich. Alleen
  bij een echte verandering, zodat een `ChangeNotifier` die om andere redenen
  afgaat de ring niet volschrijft. Het bijbehorende opvraagbare antwoord staat
  in `GET /v1/route`.
- `screen.ready` (`{"id": "..."}`, `AutomationScreen`) — het moment dat een
  gemount scherm z'n readiness-transitie naar `ready` maakt.
- `navigation.tab_changed` (`{"from": "...", "to": "..."}`, `main_screen.dart`)
  — de navigatietab wisselt.
- `library.items_loaded` (`{"count": N}`, `LibraryBrowseTab._loadItems()`) —
  een library-grid-fetch is voltooid (filter/sort/paginatie).
- `media_detail.ready` (`{"id": "screen.media_detail"}`,
  `MediaDetailScreen._detailReadiness()`) — dezelfde
  `_isTvDetailReadyToReveal`-transitie die ook `screen.ready` triggert, als
  eigen genoemd event zodat een scenario er direct op kan wachten zonder de
  generieke schermregistratie te hoeven kennen.
- `input.received` (`{"source": "hardware"|"transport", "key": "..."}` of
  `{"source": "transport", "x": ..., "y": ...}`) — **twee producers**, niet
  één: `AutomationFocusLog`'s early-key-event-handler ziet elke echte
  hardware-/HID-press (het pad dat een tvOS-scenario via idb gebruikt, zie
  [C2]), en `dispatchAutomationKey`/`dispatchAutomationPointerTap`
  (`lib/automation/automation_input.dart`) zien een via `/v1/input/*`
  geïnjecteerde toets/tap. Geen van beide paden verandert focusgedrag.

Zie de event-vocabulaire in het Pleya Verify-plan voor de volledige lijst.
Triggert geen events zelf (het is zelf de bron).

### `GET /v1/screens`

Geen parameters. 200 met JSON:

```json
{"screens": [{"id": "screen.discover", "state": "ready", "ready": true}]}
```

Eén entry per gemount `AutomationScreen`. `state` is `loading`/`ready`/`error`,
`reason` (optioneel) staat erbij zolang `state != "ready"`. Readiness wordt
lui berekend — pas geëvalueerd op het moment van deze call, geen achtergrond-
polling. Elke transitie naar `ready` heeft al een `screen.ready`-event in
`/v1/events` achtergelaten op het moment dat hij daadwerkelijk plaatsvond.

### `GET /v1/automation_ids`

Geen parameters. 200 met JSON:

```json
{"ids": [
  {"id": "screen.discover", "role": "screen", "instanceable": false},
  {"id": "nav.discover", "role": "nav", "instanceable": false},
  {"id": "library.grid.item", "role": "grid.item", "instanceable": true}
]}
```

De **statische, autoritatieve** `AutomationIds`-catalogus
(`AutomationIds.catalog()`) — niet een dump van de op dat moment gemounte
`AutomationRegistry` (dat is `/v1/ui_tree`'s `declared`). Het verschil is
bewust: de runtime-registry bevat alleen wat toevallig gemount is (nooit alle
schermen tegelijk), terwijl scenariovalidatie zonder simulator (Fase 6) een
volledige, schermonafhankelijke bron nodig heeft. `instanceable: true`
markeert een base-id die een scenario als `id[instance]` mag aanspreken (bv.
`library.grid.item[3]`) — hetzelfde bestand staat, gegenereerd, ook in
`pleya_verify/automation_ids.yaml` (`tool/generate_automation_ids_yaml.dart`,
bewaakt door `test/architecture/automation_ids_yaml_test.dart`). Triggert
geen events.

### `GET /v1/viewport`

Geen parameters. 200 met JSON:

```json
{"available": true, "width": 1920.0, "height": 1080.0, "devicePixelRatio": 2.0, "safeArea": {"top": 0.0, "right": 0.0, "bottom": 0.0, "left": 0.0}}
```

`{"available": false}` wanneer er nog geen gemounte `Navigator` is (vroege
boot, of een test zonder widget-tree) — nooit een crash. Waarden komen uit
`MediaQuery` op `rootNavigatorKey`'s huidige context, dezelfde
"overleeft-profielsessie-remounts"-seam die `main.dart`'s `_rootPinPrompt`
gebruikt. Nodig voor `insideViewport`-geometrie (Fase 7). Triggert geen
events.

### `GET /v1/route`

Geen parameters. 200 met JSON:

```json
{"activeTab": "myPleya", "tvDestination": "myPleya", "tvNestedRoute": "tvMyPleya_watchlist", "navigatorDepth": 0, "navigatorStack": []}
```

Waar de app *nu* staat, als opvraagbare waarde in plaats van een gebeurtenis.
Alle vier de bestaande antwoorden op die vraag schieten tekort: `screen.changed`
en `navigation.tab_changed` zijn transities, dus wie een moment te laat kijkt
ziet niets; `/v1/screens` noemt de vier gemounte `AutomationScreen`s, en in een
shell van `IndexedStack`en is gemount iets anders dan zichtbaar; en de
`nav.*`-knopen in `/v1/ui_tree` dragen wel `state: {active: true}`, maar alleen
voor de hoofdbalk — wat er *binnen* een bestemming open staat zeggen ze niet.

Daardoor was een geneste TV-route onzichtbaar voor automatisering: SELECT op een
Mijn Pleya-tegel en helemaal niets indrukken leverden dezelfde waarneembare
staat op, en "heeft Back echt de hub teruggebracht?" was met bewijs niet te
beantwoorden. `activeTab` is `NavigationTabId.name`, `tvDestination` is
`TvDestinationId.name` (null buiten TV), `tvNestedRoute` is `TvNestedRoute.id`
van wat de actieve bestemming boven haar wortel toont (null bij de wortel zelf).
`navigatorStack` is de profiel-`Navigator`, waarvan de meeste routes naamloos
zijn: de diepte is het betrouwbare deel, de namen zijn meegenomen waar ze
bestaan.

Een echte verandering emit `route.changed`; een herhaling niet, zodat een
`ChangeNotifier` die om andere redenen afgaat (een focusring die langs de balk
loopt) de gebeurtenissenring niet volschrijft.

### `GET /v1/logs?since=N`

`since` (optioneel, default `0`): alleen entries met `seq > since`. 200 met
JSON:

```json
{"entries": [{"seq": 1, "at": "<ISO8601>", "level": "debug", "message": "...", "error": "..."}]}
```

`error` ontbreekt wanneer de entry er geen had. Bron is `MemoryLogOutput`
(dezelfde ringbuffer als het instellingenscherm `LogsScreen` toont); `seq` is
monotoon binnen het app-proces en blijft geldig als oude entries uit de
ringbuffer vallen (in tegenstelling tot lijstpositie). `message`/`error` zijn
al ge-redact bij het schrijven (`MemoryAwareLogPrinter`) en worden hier nog
een keer door `LogRedactionManager.redact()` gehaald — verdediging in
diepte tegen een waarde die pas ná het bufferen geregistreerd werd. Triggert
geen events.

### `POST /v1/wait`

Body (alle velden optioneel, precies één van `event`/`node` gebruiken, anders
valt de call terug op `stableFrames`):

```json
{"event": {"name": "focus.changed", "since": 0}, "timeoutMs": 5000}
{"node": {"id": "nav.discover", "visible": true, "focused": true}, "timeoutMs": 5000}
{"stableFrames": 2, "timeoutMs": 5000}
```

200 altijd (nooit een HTTP-timeoutstatus) met `{"ok": true, ...}` zodra het
predicaat voldaan is, of `{"ok": false, "reason": "timeout"}` na `timeoutMs`
(default 5000). `event` matcht op naam (weggelaten = elk event) sinds
`since` (default 0) en pollt `/v1/events`'s bron elke 100ms. `node` matcht op
`id`/`visible` (afgeleid van `bounds != null`)/`focused` tegen `/v1/ui_tree`'s
`declared`+`discovered` nodes. `stableFrames` wacht dat aantal frames via
`SchedulerBinding.endOfFrame` (no-op zonder `WidgetsBinding`). Triggert geen
events zelf.

### `POST /v1/input/key`

Body: `{"key": "select"}`. Sleutelwoorden: `up`, `down`, `left`, `right`,
`select`, `menu`, `delete` — dezelfde vocabulaire als `scripts/tvos_sim.sh
key`. Loopt via `lib/utils/key_event_simulator.dart` (hetzelfde pad als
gamepad/companion-remote), en respecteert `NativeInputSession.isActive`.

200 `{"result": "dispatched"}`; 409 `{"result": "blockedByNativeSession"}`
wanneer een native invoersessie (bv. het tvOS-systeemtoetsenbord) de remote
bezit; 400 `{"result": "unknownKey"}` op een onbekend sleutelwoord.

**Verboden als uitvoeringsroute voor een tvOS-scenariostap** — zie de
tvOS-invoerroute-invariant hierboven. `TvosSimulatorDriver.press()` roept dit
endpoint nooit aan.

### `POST /v1/input/pointer`

Body: `{"x": 100.0, "y": 200.0, "hold_ms": 600}` (`hold_ms` optioneel,
logische pixels voor `x`/`y`). Synthetiseert een tap (down + up) via
`GestureBinding.handlePointerEvent`, door de echte hit-test-pipeline — geen
directe callback-aanroep. Forceert eerst pointer-mode via
`AutomationInput.onPointerModeRequested` (`InputModeTracker`'s hook, naar het
model van `GamepadService.onGamepadInput`), anders zou de app-brede
`IgnorePointer` tijdens D-pad-navigatie de tap slikken.

Zonder `hold_ms`: `PointerDownEvent` en `PointerUpEvent` volgen synchroon op
elkaar, zoals altijd. Met `hold_ms`: de pointer blijft die tijd ingedrukt
tussen down en up — dezelfde pijplijn, alleen een echte wachttijd ertussen —
en dat is precies wat een `GestureDetector.onLongPress` nodig heeft om te
herkennen; down-direct-gevolgd-door-up kan die nooit triggeren. Moet een
positief geheel getal zijn, hoogstens 5000; een scenariostap die groter vraagt
of een niet-numerieke waarde geeft krijgt 400 in plaats van een run die
minutenlang hangt op een tikfout.

200 `{"result": "dispatched"}`; 409 bij een actieve native invoersessie; 400
wanneer `x`/`y` ontbreken of `hold_ms` ongeldig is. Geen pointer-equivalent op
tvOS (geen aanraakvlak in de zin van deze API) — het endpoint bestaat er wel,
maar een scenario-stap roept het net als `/v1/input/key` nooit aan op een
tvOS-target.

### `POST /v1/input/text`

Body: `{"text": "batman"}`. Voegt `text` in op de huidige selectie van het
op dit moment focused tekstveld — dezelfde bewerking als
`tv_virtual_keyboard.dart`'s `_insert`, maar dan rechtstreeks op de
`TextEditingController` achter `FocusManager.instance.primaryFocus`. Een
synthetische toetsdruk (de `/v1/input/key`-route) bereikt het platform-IME-
kanaal van een `EditableText` niet, dus tekeninvoer kan niet via
`dispatchAutomationKey` lopen; dit endpoint bestaat naast dat endpoint,
specifiek voor tekst.

200 `{"result": "dispatched"}`; 409 bij een actieve native invoersessie, of
wanneer er geen `EditableTextState` in de focus-chain zit (`{"result":
"noEditableTarget"}` — er staat dus geen tekstveld gefocust).

**Verboden als uitvoeringsroute voor een tvOS-scenariostap**, net als
`/v1/input/key` — zie de tvOS-invoerroute-invariant hierboven.
`TvosSimulatorDriver.typeText()` roept dit endpoint nooit aan; tvOS typt via
idb HID (`scripts/tvos_sim.sh type`).

### `POST /v1/overlay`

Body (alle velden optioneel, ontbrekend = ongewijzigd):
`{"enabled": true, "showIds": true, "showBounds": true}`. 200 met
`{"enabled": <huidige staat>}`.

Zet/toggelt de diagnostic-overlay — een `IgnorePointer`+`CustomPaint`-laag die
exact dezelfde `AutomationRegistry.snapshot()` tekent als `/v1/ui_tree`
teruggeeft (declared node-ids altijd, discovered-labels alleen bij
`showIds`). De **flow** voor autoritatieve diagnostic evidence:

1. `POST /v1/overlay {"enabled": true}`
2. platform-/simulatorscreenshot (buiten deze API — `xcrun simctl io …
   screenshot` op tvOS/iOS, macOS-capture op desktop)
3. `POST /v1/overlay {"enabled": false}`

De screenshot zelf komt **altijd** van de driver/simulator, nooit van
`/v1/screenshot` — zie [C5] in het Pleya Verify-plan.

### `GET /v1/screenshot`

Geen parameters. 200 met `image/png`, of 404 wanneer de
`RepaintBoundary` nog niet gemount is. Een Flutter-`RepaintBoundary`-capture
van de hele app — slaat platformcompositing, mpv/native player-lagen en
systeem-chrome over. **Nooit de bron voor een visual-PASS.** Uitsluitend
diagnostisch: bevestigt Flutter's eigen renderstate (bv. dat de overlay
tekende wat `/v1/ui_tree` rapporteerde), of als terugvaloptie op een target
zonder simulator-equivalent. Een vergelijking die hierop leunt draagt
expliciet `"source": "flutter_repaint_boundary"`.

### `POST /v1/signin`

Body: `{"base_url": "...", "username": "...", "password": "...", "setup_code": "..."}`
(`setup_code` alleen nodig wanneer `GET /info` op `base_url`
`auth.setup_required: true` teruggeeft). Drijft exact de keten die
`lib/screens/settings/add_pleya_server_screen.dart`'s `_submit()`/
`_persist()` ook gebruiken: probe → login of setup (de server beslist welke)
→ `persistAndBindConnection` → bij het eerste profiel: `Profile.local(...)`
aanmaken en activeren → `rebindIfActive` wanneer het gebonden profiel het
actieve is. Geen tweede verbindings- of profielarchitectuur.

Gebruikt `rootNavigatorKey`'s context (`lib/main.dart`), niet
`profileNavigationRegistry`'s: dit endpoint kan het allereerste profiel
aanmaken, dus draait per definitie vóórdat een profielsessie bestaat.

Conventie voor scenario's: `verify-owner` / `verify-password` — publiek en
waardeloos, zodat een screenshot van het inlogscherm per constructie geen
geheim bevat. Werkt tegen een verse fixture (`setupRequired: true`, het
standaardgeval) via `PleyaFakeServer.setupCode` als `setup_code`.

200 `{"ok": true, "profileId": "...", "connectionId": "..."}`; 400
`{"ok": false, "error": "..."}` op een ontbrekend veld, een falende
probe/login/setup, of een nog niet gebootstrapte app (geen root-context).

Met `"backend": "jellyfin"` in de body loopt dezelfde stap langs de keten van
`add_jellyfin_screen.dart` (`/System/Info/Public`, `/Users/AuthenticateByName`),
tegen `{{fixture_jellyfin}}`. Pleya Protocol kent geen scores, dus een scenario
over scores heeft die backend nodig. De loopback-grens blijft dezelfde.

### `POST /v1/connections/seed`

Body: `{"base_url": "...", "server_id": "...", "user_id": "...", "server_name": "...", "user_name": "...", "refresh_token": "..."}`.
`user_id` is optioneel voor oude single-userfixtures; nieuwe multi-userfixtures
geven hem mee zodat twee accounts op dezelfde server aparte connection-ids krijgen.
De snelle route voor een scenario dat alleen een werkende verbinding nodig
heeft en niet elke run opnieuw de sign-in-UI wil bewijzen: slaat de
probe/login-HTTP-omweg over en bouwt de `PleyaServerConnection` rechtstreeks
uit velden die de aanroeper al kent (typisch: net teruggegeven door de
fixture na een eigen `/__verify/seed`). Deelt daarna dezelfde
persist-en-bind-staart als `/v1/signin` — de twee endpoints verschillen
alleen in hoe de connection gebouwd wordt.

200/400-vorm gelijk aan `/v1/signin`.

### `POST /v1/seerr/seed`

Body: `{"base_url": "...", "api_key": "..."}`. De snelle route voor een
scenario dat een geconfigureerde Seerr-verbinding nodig heeft zonder het
connect-formulier in Instellingen opnieuw te bewijzen: roept
`SeerrProvider.test()` en daarna `.commit()` aan, dezelfde methodes als de
Test- en Save-knoppen op dat formulier. `NavigationTab.getVisibleTabs`
verbergt Aanvragen zolang geen Seerr-server geconfigureerd is.

Gebruikt `profileNavigationRegistry`'s context omdat `SeerrProvider` binnen
de profielsessie wordt aangemaakt; `/v1/signin` moet dus eerst zijn gelukt.

200 `{"ok": true}`; 400 `{"ok": false, "error": "..."}` op ontbrekende
velden, een niet-loopback-URL, een ontbrekende profielsessie of een falende
test/commit.

### `POST /v1/profiles/seed`

Body: `{"display_name": "...", "pin": "1234"}`. `pin` is optioneel en bestaat
uit precies vier cijfers; alleen de hash wordt opgeslagen. Voegt een tweede
lokaal profiel toe dat elke verbinding van het actieve profiel leent, en laat het actieve profiel actief.
Elke gekopieerde rij is geleend (`borrowed`), ook die van Pleya Server: het tweede profiel heeft dus
geen eigenaars- of beheerrechten. De app zelf leent een Pleya Server-verbinding nooit uit; de fixture
heeft geen andere.
Dezelfde toestand als Profiel toevoegen plus Verbinding lenen, zonder een naam
op het Apple TV-toetsenbord te typen. Voor scenario's die twee profielen op
dezelfde server nodig hebben (zoekgeschiedenis per profiel).

Gebruikt de context van `rootNavigatorKey`; `/v1/signin` moet eerst zijn gelukt.

200 `{"ok": true, "profileId": "..."}`; 400 `{"ok": false, "error": "..."}` bij
een lege naam, ongeldige PIN, geen actief profiel of een actief profiel zonder verbinding.

### `POST /v1/open`

Body: `{"screen": "screen.discover", "timeoutMs": 5000}`. `screen` is een id
uit `GET /v1/automation_ids`. Op dit moment ondersteund: `screen.main` (geen
tabwissel nodig, altijd gemount), `screen.discover` en `screen.libraries`
(wisselen via dezelfde `_selectTab` als de zijbalk/tabbar, nooit een tweede
navigatiepad). `screen.media_detail` heeft nog geen item-parameter en geeft
dus een duidelijke 400 in plaats van te raden.

Gebruikt `profileNavigationRegistry`'s context (`lib/navigation/
profile_navigation_scope.dart`), niet `rootNavigatorKey`'s: die registry
bestaat pas zodra een profielsessie gemount is, wat precies de voorwaarde is
om "open een scherm" betekenis te geven. Vóór een sessie gemount is: 400,
geen crash op een null-context.

Keert pas terug als het doelscherm `ready` is via `GET /v1/screens`
(gepolld, dezelfde stijl als `POST /v1/wait`) — nooit een sleep.

200 `{"ok": true, "screen": "..."}`; 400 `{"ok": false, "error": "..."}` op
een onbekend/nog-niet-ondersteund scherm, een niet-gemounte
`MainScreen`-hook, of een timeout tijdens het wachten op readiness.
