# STATUS · Pleya

## Stand 27 december 2026

Bijgewerkte uitgangsstand voor het [plan Pleya afmaken](docs/plans/2026-12-21-pleya-afmaken/PLAN.md);
de volgorde staat in `docs/ROADMAP.md`, de detailstatus in de registers. Deze stand is opgemaakt
tegen `origin/main` `f6cc609ad` (merge van #899, 28 december) en vervangt die van 26 december.

- **Builds.** Laatste build: 2.8.1 (474) van 28 december voor iOS, tvOS en Mac, bron `1fb227087`, tag
  `build-474`; geüpload, verwerkt en met testtips in TestFlight. Het
  [verslag](docs/qa/2026-12-28-testflight-474.md) en het record in `docs/RELEASES.md` zijn gemerged (#907). Niemand zag de build op een toestel. Wat na die bron is gemerged (#908 en #899) zit er niet
  in. De build daarvoor was 2.8.1 (473) van 24 december, broncommit `45867a77a`. De Mac-ronde voor een nieuwe build
  stopte op 26 december op de eerste van drie proeven op een nagebootste Apple TV (`tvos.profile.manage-gate`).
  De fout zat in de meting, niet in de app, en is hersteld (#882); het verslag staat in #883, nog open. Er is
  geen build gemaakt. Daarna faalde de tweede proef (`tvos.playback.silent-server`); ook dat lag aan de meting
  en is hersteld (#885, #886, #887). Op een nagebootste Apple TV bij GitHub zijn alle drie de proefscenario's daarna
  geslaagd (run 52019222551 op `32ac4b9a3`, 26 december, met alle drie de herstellen; run 52013800600 slaagde
  ook, nog zonder #887). Op 28 december slaagden de drie proeven ook op de Mac. De
  [prompt voor de build](docs/plans/2026-12-21-pleya-afmaken/prompts/volgende-build-testflight.md) is op
  28 december vrijgegeven (PR #903) en uitgevoerd: hij rekende op #900, #901, #902 en #904, en die zitten in build 474. #899 ging niet
  mee; de voorcontrole gaf RunnerTests 13 van 13 groen en de tegenproef rood, de telling in het log ontbreekt. #899 is
  daarna akkoord bevonden en op 28 december gemerged (`f6cc609ad`). Het zit, net als #908, pas in de build na
  474. Het is niet bewezen op een toestel: de iPhone-proef I2 van de toestelronde is verplicht, en tot die is
  geslaagd geldt de fout niet als opgelost. Geen publieke
  release. `docs/RELEASES.md` heeft nog geen record voor 469 en 470 (REG-03).
- **Gemerged sinds 21 december.** App: van A-02 stap 0, 1, 2, 3 en 5 (#760, #835, #762; #829, #838, #844 en #855; #851) en delen van
  stap 4 en 6 (#839, #851), het scherm Pleya Server toevoegen (#847, #852), de rij Recent toegevoegde series op
  Jellyfin en Emby (#850), hele labels op de titelpagina (#849), de melding als een server niet antwoordt (#834, #860),
  personen en verwante titels van Pleya Server (#858), de titelgegevens van Pleya Server (#830), kort OK op een film in Verder kijken (#832), de streepjes op Home (#840), leesbare tekst in het lichte
  thema (#842, #846), licentieteksten in de app (#843, #845), de
  filterfouten en de gekozen onderdelen F1, F2, F10 en een deel van F3 onder A-06 (#768, #770, #772, #773, #776, #778), Trakt en
  geblokkeerde titels in Aanvragen (#756 via #766), Verder kijken (#754) en van Android fase 1 tot en
  met 3 (A-27; stand per punt in het [plan](docs/plans/2026-12-24-android/PLAN.md)). Op 26 december
  kwamen erbij: restpunten van A-02 bij profielwissel, downloads en Pleya Server toevoegen (#863, #867, #874),
  Verder kijken op Jellyfin 10.10 en de bundel eromheen (#861), films uit de kijklijst die gevonden blijven
  (#872), de wachttijden van de Verify-runner op een koude simulator (#875, met #865) en voor Windows een
  nieuwere mpv-build en een herstelde installatie van Flutter in CI (#876, met #873). Later die dag: de
  kijklijst telt een server die erbij komt, wegvalt of terugkomt meteen mee (#877), een serie met een nieuwe
  aflevering staat vooraan in Recent toegevoegde series en Alle series heeft de sortering Nieuwste aflevering
  (#715), de Windows-app bouwt weer (#879) en Pleya Verify kiest bij een dubbele naam de pagina in beeld (#882).
  Op 26 en 27 december testgereedschap voor de proef `tvos.playback.silent-server` (#885, #886, #887; met #886
  meldt een bevestigingsvraag haar focus ook aan Verify) en een opvolging van Pleya Web als app (#889).
  Later op 27 december: een trage of weggevallen server houdt de andere downloads niet meer op (#888, met #881
  daarin), het filter Beschikbaar in de kijklijst volgt een wissel van servers (#890), een foutpagina van Plex
  telt als hetzelfde antwoord als JSON (#891), downloads tellen een geweigerde aanmelding en fouten per server en
  account (#895), een race in een test van Pleya Server is weg (#893), en de streamsessie per toestel staat op
  main: het voorstel (#894), server, contract en Pleya Web (#897) en de app (#898). Daarna: de taalkeuze per
  serie geldt ook op de kopie van een andere server (#900, DEC-239), Jellyfin onthoudt een taalwissel via de
  bronlijst (#901), Pleya Server krijgt alleen de taalkeuze die de kijker net maakte (#902) en een serie staat een
  keer in Taal en ondertitels, waar wissen de hele keuze weghaalt (#904).
  Niets daarvan is op een toestel geaccepteerd.
- **Pleya Server.** Migraties op main tot en met `0042`. De testserver en de echte server draaien sinds
  26 december bundel 2 en 3 (schema 42; verslagen in #798 en #871, beide gemerged). Bundel 3 ging naar de
  echte server zonder back-up van schema 42, op verzoek van Michel. Geplande scans staan er uit, dus nieuwe
  bestanden worden er niet vanzelf opgemerkt ([verslag](docs/qa/2026-12-26-bundel-3.md)). Open: nagaan of de
  nachtelijke back-up van schema 42 geslaagd is, met een hersteltest. Op main staat sinds 26 december ook
  het herstel voor een ondertitelspoor dat twee keer werd uitgepakt (#841); dat draait sinds 28 december op de testserver en nog niet op de echte server. Sinds 27 december staat ook de
  streamsessie per toestel op main (S14.8, DEC-238: de grens telt toestellen die tegelijk kijken; #894, #897 en
  #898). De reviews van de bouw zijn akkoord. Op 28 december is die code op de testserver gezet; die draait gezond en
  de ketencontroles waren groen. In een echte browser is daar gezien dat twee tabbladen tegelijk spelen bij een
  grens van 1. De volgende aflevering liet de server toe, maar de browserproef toonde het afspelen niet aan door
  een fout in de proef zelf; de ronde stopte daar. Niet bewezen: een tweede toestel weigeren, een plaats
  vrijgeven en de terugweg. De echte server is niet gewijzigd en draait bundel 3 ([verslag](docs/qa/2026-12-28-server-afspeelsessie.md), #906). De
  proefstap is herschreven; de serverronde moet opnieuw. Masterlijst: 184 taken, 93 gereed,
  50 bezig, 41 open. De restlijst van 21 december staat in `docs/qa/2026-12-21-server-restlijst.md`.
- **Blokkers.** P7 (PS-5-hardwareronde) is nog altijd OVERDUE sinds 25 september en blokkeert de
  publieke clientrelease, een indiening bij App Review of Beta App Review met PS-5- of
  PS-9-gedrag en de eerste publieke serverrelease. PLR6 (Menu sluit het spelerpaneel niet, 6
  september, build 264) staat open en wacht op de proef op de Apple TV. De Mac-acceptatie (A-18a) heeft
  sinds 25 december een [lijst](docs/unified-2026-closure.md#macos-acceptatielijst); er is niets van gedraaid.
  De Windows-app bouwt weer op x64 en ARM64 (#879). Er komt geen Windows-uitgave tot de volledige bouw met
  installer (`build.yml`) een keer groen is.
- **Open bij Michel.** Alles staat op volgorde van afhandelen in
  [`VOOR-MICHEL.md`](docs/plans/2026-12-21-pleya-afmaken/VOOR-MICHEL.md): plakken op de Mac, vragen,
  toestelronde en wat buiten de code ligt, waaronder de Cloudflare-controle voor `web.pleya.app`
  (`/pleya/v1/*` mag niet achter een poort). De besluiten van 21 december staan in
  [`BESLUITEN.md`](docs/plans/2026-12-21-pleya-afmaken/BESLUITEN.md).
- **Open PR's.** Het aantal staat op GitHub en niet hier. Zeven zijn voor pakketten.
  #833 (server) wacht op de proef op de testserver en op Michels ja op V10. #878 (Pleya Web als app) en de
  opvolging #889 zijn gemerged en staan sinds 28 december op de testserver, nog niet op de echte server. Op 28 december gemerged: #899 (iPhone en
  iPad: de decoder vernieuwen na beeld-in-beeld; nagekeken en akkoord na de voorcontrole (tests 13 van 13 groen, tegenproef rood; de telling in het log is niet gedaan; de reviewer van #899 liet die voorwaarde op 28 december 2026 na de voorcontrole vallen, omdat ze werking voorspelt en niet veiligheid, en de regie nam dat over); gemerged op 28 december (`f6cc609ad`); zit in de build na 474, niet in 474; niet bewezen op een toestel; pas opgelost na de verplichte iPhone-proef I2 van de toestelronde). Nog open: #896 (niet akkoord bevonden en in de wacht; voor #899 niet nodig). #883 is het
  verslag van de gestopte Mac-ronde en wacht op Michels ja. #715 is gemerged; een echte Plex en een toestel staan nog open. #802 is ingehaald door #798 en #871; sluiten is aan Michel. De indeling van de
  oudere is werk voor REG-02.

Niet opnieuw nagelopen in deze stand: de blockers uit de secties van augustus en september
hieronder. Ze blijven staan tot een register ze sluit.

## Stand 10 oktober 2026

**S2 is gesloten en daarmee golf 1.** S2.5 (`POST /libraries/{id}/adopt`, `SyncLibraries` laat een
overgenomen bibliotheek met rust, het opstarten logt dat de `.env`-regel wordt genegeerd) en S2.6
(migratietest op de NAS-vangst, protocolvenster 2 dicht met DEC-146) zijn gereed op
`feat/pleya-server-s2-sluiten`, vanaf `origin/main` `347ef589`. Bewijs: volledige Go-suite groen in de
gepinde image, `verify-protocol.sh` (30 schema's gedekt), `check_protocol.sh` (acht foutdomeinen),
`check-api-types.sh`, `svelte-check` 0 fouten en 115 webtests. De Dart-contracttest en `ci_checks.sh`
zijn niet lokaal gedraaid (geen gepinde Flutter-SDK in deze sessie); CI beslist.

De masterlijst is gereconcilieerd: loudness (`0011`), `GET /watch-history` (DEC-143) en de
migratiereparatie `0012` staan in hoofdstuk 3a. De CSP-fix voor Kits route-announcer lag sinds 7
september alleen op `feat/pleyaserver` en is als PR #219 naar `main` gegaan.

Volgende stap: S7 (webshell en designsysteem), dat los van de rest kan beginnen. PS-14 is op 10 oktober
vrijgegeven ([DEC-149](docs/DECISIONS.md)), dus S3 (boeken) wacht niet meer op S7, S10 en S11. Wat S3
wel tegenhoudt: de laag C-meting op hardware (DEC-128 punt 7, bevestigd in DEC-149 punt 4), het besluit
dat het contractvenster voor S3 tot en met S6 opent (voorstel in
`docs/pleya-server-contract-window-3.md`, nog niet geaccepteerd) en het validator-besluit onder de
sterke validator van de cover- en bestandsroute. S4 (sidecars en artworkladder) heeft geen vrijgave
nodig maar wacht op hetzelfde venster-besluit en, voor de `.nfo`-velden, op de coverage-gate van 80
procent per bibliotheek (PS-7N, S4.2). S5 hangt aan S3 en S4. S6 (leesvoortgang) wacht op het
locatorbesluit P5 én op de vrijgave van PS-15 (DEC-149 punt 3).

**PS-5-hardwareronde: achterstallig en een releaseblokkade.** De ronde (acceptatiecriterium 4) is niet
gedraaid en staat in de masterlijst als P7 en S15.6 op `[!]` OVERDUE. DEC-118 is ongewijzigd: de grens
"merge van `feat/pleyaserver` naar `main`" is op 25 september 2026 gepasseerd met `638e7524` (PR #94).
Michel heeft op 10 oktober 2026 vastgelegd wat dat blokkeert, tot een geslaagde hardwareacceptatie: een
publieke clientrelease, een indiening bij App Review of Beta App Review met PS-5- of PS-9-gedrag, en de
eerste publieke release van Pleya Server. Een mislukte ronde volstaat daarvoor niet. De macOS-opstartregel
van build 246 is een historische PASS zonder teruggevonden artefact en telt niet als actueel bewijs.
Simulator, Pleya Verify en een groene CI tellen hier niet. De open rijen staan in
`docs/qa/ps5-hardware-round.md`; in de roadmap blijft C-05 op Gepland staan.

## Stand 24 september 2026

S2.4 is gereed op `integration/pleya-server-completion`: scans en jobs over HTTP (zes endpoints), annuleren
binnen één walk-stap, retry, `job.not_cancellable` als achtste foutdomein en backoff op
`probe_attempts`. De rescue-migratie is als `0010` geland en de loudness-migratie als `0011`. De
rondes-2-gates zijn gedraaid op `9c5ee266`: codegen, `ci_checks.sh`, `flutter test test/pleya_server/`,
Go volledig zonder FAIL of SKIP, de relaysuite, `check_protocol.sh`, `verify-protocol.sh`, de webgates
en `verify-local.sh`. Bewijs staat in `.superpowers/sdd/2026-09-24-pleya-server-completion-afronding/gates-ronde-2.md`. Pleya Verify en de volledige
`flutter test` zijn bewust niet gedraaid: dit werk raakt geen UI. Er is geen rollout gedaan.

Eén punt staat bewust open en is geen resultaat van dit werk: goldentests die op macOS falen, falen
daar ook op de main-tip. Het is rendering per platform (bijvoorbeeld `tv_shell_my_pleya.png` wijkt
2,03 procent af), geen layoutwijziging. Linux-CI beslist, en die draait pas op deze branch zodra de
PR er is.

De authority-poort is groen (`scripts/check_authority_merge.sh 0b08bcba`: exit 0). De merges
`4e78b160` en `0b9699ec` namen authority-bestanden van één ouder over; dat verlies is hersteld in
`b020d648` en `778315dc`, en die twee merges staan nu per merge-sha en pad in `ALLOW_MERGES`, met
het herstelcommit als reden. De bestandsbrede `ALLOW` blijft leeg.

Volgende stap: S2.5 (`.env`-overname met dezelfde id en slug), daarna S2.6 (migratietest op de
NAS-fixture en sluiting van protocolvenster 2). PS-11A blijft geblokkeerd op S0.6 en S0.7.

_Laatst bijgewerkt: 2026-09-20. De nieuwe Pleya Server-authority
`integration/pleya-server-completion` wordt vanaf actueel `main` (`bc6bff47`) opgebouwd. Het lokale
S2.4-werk is veiliggesteld op `rescue/pleya-server-s2.4-2026-09-20` (`6047fb00`); de oude
integratie- en featurebranches blijven behouden. De merge van
`integration/pleya-server-rebaseline` is inhoudelijk opgelost en wordt opnieuw geverifieerd voordat
S2.4 en de loudnesscommits worden overgenomen. De volledige productscope en volgorde staan in
`docs/PLEYA-SERVER-MASTERLIST.md` en `docs/pleya-server-rebaseline/`._

_Laatst bijgewerkt: 2026-09-18. TV0, de administratieve reconciliatie van de tvOS-closure-werkstroom,
is afgerond op `feat/superpowers-tvos-redesign`; geen coderegel gewijzigd. De feiten over `main` en
`feat/pleyaserver` hieronder zijn ongewijzigd overgenomen uit de vorige sessie-update (7 september)
en in deze sessie niet opnieuw geverifieerd._

## Waar was ik

**20 september: Pleya Server completion-re-baseline, R0.** `origin/main`, lokaal `main` en de
bronbranch van de nieuwe authority wezen bij de start alle drie naar `bc6bff47`. De oude
integratiebranch stond 663 commits achter en 94 vóór `main`; `feat/pleyaserver` 875 achter en 54
vóór. De re-baseline bewaart eerst het onvoltooide S2.4-werk, merge daarna het eerder bewezen
beheerfundament en herstelt vervolgens codegen, DEC-nummers, migratienummers en de clean-checkoutgate.
Er is nog geen productie- of NAS-rollout uitgevoerd.

**18 september: TV0, de administratieve reconciliatie van de tvOS-closure-werkstroom.** Twaalf
taken losten de tegenstrijdigheden op tussen de correctieronde, het implementatieregister en de
closure-spec (`docs/superpowers/specs/2026-09-18-tvos-redesign-closure-design.md`): MOC-09 t/m 12
kregen één status (`CODE/SIM CLOSED · HARDWARE OPEN`), de drie contextmenu-gaten kregen eigen ID's
(CTX1-3), de offline-tab-routingbug werd OFF5, de verouderde REQ1-noot bij MOC-15 is geschrapt, de
PS-9F-verwijzing naar een nooit bestaand voorstel is uit de closure gehaald, de drie umbrella's
SYS-1/5/6 zijn per kind beoordeeld (SYS-5 gesloten, SYS-6 enkel TOK2 open), LANG1 is gelijkgetrokken
met MOC-31, de koppeltekenconventie tussen register en correctieronde is vastgelegd (21 alias-paren),
VER2 is bevestigd als DEFERRED, en CTA1/HTTP1 zijn als cross-platform gate debt naar GATE0
geclassificeerd. Geen codewijziging.

De laatste twee taken legden de gereconcilieerde open-set naast hoofdstuk 3 van de closure-spec en
draaiden de eindcontrole. Dat leverde twee nieuwe vondsten op. De controle op SYS-1 vond een
aangetoond defect: twee tvOS-contentroutes openen `TvUnifiedCatalogScreen` met een kaal
`Navigator.push` in plaats van via de content-route-registry
(`lib/screens/tv/sections/tv_libraries_screen.dart:220` en `lib/widgets/tv/tv_content_feed.dart:369`).
Vastgelegd als SYS-1d en toegewezen aan TV1, terwijl SYS-1's drie oorspronkelijke kinderen wel
`DONE` blijven. De dubbele-ID-controle ving daarnaast een echte botsing op: twee verschillende
bevindingen droegen allebei het ID FOC1, de overlay-focusring uit de eerste correctieronde en de
verdwijnende topnav-bestemming uit een latere ronde. De topnav-bevinding hield het nummer (register
FOC-1, gepland in TV1), de oudere en al gesloten overlaybevinding is hernoemd naar FOC2. De
eindcontrole raakte ook twee vals-positieve controleregels uit de eigen brief: de
`MOC-(09|10|11|12)…IN PROGRESS`-grep matcht ook losstaand proza binnen een andere rij (MOC-12's
tekst noemt SYS-3a's status), en `fixture-blocked` matcht ook WL2's eigen, actuele status, niet
alleen de al-gecorrigeerde REQ1-noot. Beide beoordeeld en geen defect.

**7 september: DEC-108 van voordracht tot gebouwd, in drie sessies.** Michel vroeg om bij alle
series-rijen omlaag en weer omhoog te navigeren om focusgedrag te controleren, en dat leverde
meteen vier nieuwe hardwarebevindingen op (CAT10, CAT11, ROW1p, ROW1r) naast de bestaande CAT9
(iOS-chips die niets deden op Alle films). CAT11 (de aanvraag- en zoekvensters gebruikten veel
grotere kaarten dan de rest van de catalogustaal) bleek geen bugfix maar een ontwerpvraag: mockup
34 (kijklijst), 35 (aanvragen) en 36 (zoeken) zijn dezelfde dag voorgedragen en goedgekeurd als
DEC-108, met "Alle aanvragen" als raster in plaats van lijst. Daarna gebouwd in drie stappen:
`TvWatchlistView` (mockup 34, met de gedeelde `TvCatalogCardGrid`/`TvCatalogCard`), `TvSeerrRequestsView`
+ `TvSeerrDiscoverView` (mockup 35, met `TvCatalogCardRail` als de horizontale broer van het
raster), en `TvSearchView` (mockup 36, sluit ook SEARCH1). Een onafhankelijke Codex-challenge over
de hele DEC-108-diff vond daarna nog acht bevindingen in de gedeelde primitives, vooral
losgekoppelde `FocusNode`'s die `canRequestFocus` bleven teruggeven nadat de `ListView` ze
virtualiseerde, en die zijn dezelfde sessie gesloten (CAT16). Build 268 staat op TestFlight; alle
nieuwe schermen dragen `FIXED, hardware open`, want de bevindingen zelf kwamen van hardwarefoto's
maar de fixes zijn alleen in de simulator nagemeten.

**Wat er nog open staat uit die ronde.** ROW1r (rijenlijst van het Home-aanpaspaneel lijkt onder de
paneelrand door te lopen) is `NOT REPRODUCED`: het is geen bug maar een ontbrekend fade/scroll-hint
signaal, en gaat als ontwerpvraag mee in een volgende mockupronde. GOLD2 (de golden voor de
vertaalde voetregel) staat `OPEN, wacht op een runner-run`, want lokaal bijwerken kan niet: macOS
rasteriseert tekst anders dan de Linux-CI-runner. I18N6 (64 resterende Engelse strings in
`nl.i18n.json`, van de 119 die ROW1q blootlegde) staat als eigen werklijst met een baseline-test die
alleen mag krimpen. LIB7 (Bibliotheken naar bronbeheer, mockup 27, DEC-092) is goedgekeurd maar nog
niet gebouwd. En PLR6 (Menu sluit het spelerpaneel niet op hardware) staat nog steeds
`HARDWARE ONLY, blokkerend`, met een aantoonbaar groene Dart-kant, dus de verdachte zit in het
native drukpad.

**`feat/pleyaserver` is ongewijzigd sinds 2026-09-01.** Er is deze week niet aan gewerkt; de
DEC-118-hardwareronde (zie "Volgende stap") staat nog open op precies dezelfde vier testtitels als
vorige week.

_Hersteld uit `d4af0122`, weggevallen in merge `0b9699ec`. De DEC-nummers hierin zijn die van vóór de hernummering van 20 september; de tabel onderaan `docs/DECISIONS.md` geeft de huidige._

**S1 is gesloten (5 september).** De acht taken van de tweede slice staan alle op gereed. S1.1 tot en
met S1.5 en S1.8 landden eerder op de dag; deze sessie sloot S1.7 (de drie-rollen-ronde over de
autorisatiematrix, plus K rij 1) en S1.6 (de laatste drie rijen van protocolvenster 1, en het venster
dicht met [DEC-112](docs/DECISIONS.md)). `openapi.yaml` is weer bevroren. De eerstvolgende slice is
**S2** en die is niet gestart; hij vraagt zijn eigen venster, venster 2, met een eigen besluit.

Drie dingen die deze sessie opleverde en die de volgende sessie moet weten.

De byte-gelijke weigering stond op zes plekken tegen twee verschillende referenties: vier tests
vergeleken met een beheerhandeling op een *bestaande* ander, één met de weigering van een lid op
`/settings`, terwijl K rij 2 letterlijk een *niet-bestaand* id noemt. Er is er nu één,
`e.canonicalNotFound()`, en het is de sterkste van de twee: `PATCH /users/{id}` op een id dat niet
bestaat, gedaan door de owner. De vijf verspreide `ThreeRoles`-tests zijn vervangen en niet
aangevuld.

K rij 1 had geen eigen taakregel en is toegewezen aan S1.7, met de reden erbij in de masterlijst.
Om hem uitputtend te maken vult `routes()` de mux nu uit `routeTable()` en is dat de enige plek die
`s.mux.Handle` aanroept; `publicPatterns` is de ene regel die het securityplan vraagt. Bevinding
onderweg: status plus foutcode onderscheidt de publieke POST's niet van een beveiligde route, want
login, setup en refresh antwoorden op een leeg lichaam ook 401.

`SetupRequest.server_name` heeft gedrag gekregen en niet alleen een schema. J.2 noemt het veld
zonder te zeggen wat de server ermee doet, en de contractpoort zou een schema zonder handler
doorlaten. Setup schrijft nu werkelijk de instelling `server_name`, en toetst hem vóór het
inwisselen van de eenmalige setupcode.

### Roadmap Drift Check op S1

Is er iets gebouwd dat niet in scope stond? Twee dingen, allebei met een reden en allebei klein. De
routetabel in `server.go` is een herstructurering zonder gedragswijziging, en hij is de enige manier
om K rij 1 uitputtend te meten in plaats van tegen een handgeschreven lijst. En `Server.mcp` staat in
het contract terwijl er geen MCP-laag is: dat is de vorm en niet de functie, en hij hoort in dit
venster omdat het contract er met dezelfde commit weer op slot gaat. Er is geen MCP-code bijgekomen;
die is slice S16.

Is er scope blijven liggen? Nee binnen S1. Wel staat er iets naast: de matrixregels 1 tot en met 15
zijn niet in de tabelvorm van S1.7 gegoten. Die zijn de bindende matrix van DEC-105 en worden
elders bewezen, elk met een opstelling die niet in deze vorm past; de dekkingstest begint daarom bij
regel 16 en dat staat er in het bestand zelf bij.

Klopt de volgende slice nog? Ja. S2 is de eerstvolgende, met dezelfde afhankelijkheid als in deel I,
en S1 heeft er geen bij gemaakt. S2 vraagt protocolvenster 2 en dat is een eigen besluit; venster 1
is dicht en er staat er nu geen open.


**S0 is gesloten (4 september, avond).** De acht taken van de eerste slice staan alle op gereed en
poort P9 is groen. Daarmee is de voorwaarde uit [DEC-108](docs/DECISIONS.md) gehaald en mag PS-11A
starten; PS-14 blijft gesloten. *(Bijgesteld 10 oktober 2026: PS-14 is vrijgegeven, S3 is vrij en S6 wacht op P5, zie [DEC-149](docs/DECISIONS.md).)*

Drie dingen die de dag opleverde en die de volgende sessie moet weten.

De dagelijkse merge van `main` (`a1734ead`, `main` op `9b181ff5`) bracht meteen een dertiende
DEC-botsing: `main` gaf 096 uit aan LANG1, hetzelfde nummer waar de hernummering van die middag de
refreshtokenrotatie naartoe had geschoven. Deze keer week het jongste besluit, niet de gevestigde
reeks: LANG1 staat als DEC-109. Zeven verwijzingen tegen ruim driehonderd, en die driehonderd elke
dag opnieuw verzetten maakt elke bestaande verwijzing telkens ongeldig. De nieuwe regel staat
onderaan `docs/DECISIONS.md`.

De authority-poort van gisteren viel over die merge, en het was de poort zelf: een bestand dat maar
aan één kant bestaat hoorde in de skip te vallen, maar de blob-helper gaf bij een onbekend pad niet
`-` terug maar het argument. Gerepareerd in `6915e4d5`, met een negatieve controle in dezelfde
CI-job.

S0.7 was groter dan hij leek. De dekkingslijst van de contractpoort werd met de hand bijgehouden en
stond nog op de acht schema's van PS-2, dus gebruikers, sessies en rechten konden ongedekt zijn
terwijl de poort groen meldde. Nagemeten: de oude poort geeft exit 0 op een vangst zonder die drie.
De lijst komt nu uit `openapi.yaml` en de eis ging van 8 naar 15. Het tweede deel van de taak, de
fake server uit `pleya_verify` tegen het contract houden, bestond nog niet en vond bij zijn eerste
run meteen drift.

### Roadmap Drift Check op S0

Is er iets gebouwd dat niet in scope stond? Eén ding, en bewust: `scripts/check_authority_merge.sh`
is gerepareerd en heeft een zelftest gekregen. Dat is geen S0-taak maar de poort die S0.3 bewaakt en
die op deze merge vals alarm gaf; hem laten staan zou betekenen dat de CI-job van onze eigen slice
rood blijft op een fout in de meting. `--subset` in `check_server_responses.py` is er ook bij
gekomen, en dat hoort wel bij S0.7: zonder die vlag was de enige manier om de fake server te toetsen
het verlagen van de eis voor iedereen.

Is er scope blijven liggen? Ja, en het staat er expliciet bij. De migratiestap van
`TestNASFixtureSurvivesMigrationToHead` is vandaag leeg, want de NAS en de code staan allebei op
schema 7; de test bewijst nu dat de fixture laadt, compleet is en de bemonsterde vormen draagt, en
vanaf `0008` pas dat een migratie ze overleeft. Dat staat in de code en in
`docs/pleya-server-nas-fixture.md`, niet alleen hier. Buiten de fixture zijn er geen migraties
geschreven, geen tabellen ontworpen, geen endpoints toegevoegd en is `openapi.yaml` niet aangeraakt.

Klopt de volgende fase nog? Ja. PS-11A is de eerstvolgende, precies zoals DEC-108 hem vastlegt, en
S0 heeft er geen afhankelijkheid bij gemaakt. PS-14 blijft gesloten en loopt er niet naast. *(Bijgesteld 10 oktober 2026: PS-14 is vrijgegeven, S3 is vrij en S6 wacht op P5, zie [DEC-149](docs/DECISIONS.md).)*


**Correctieronde na een adversariële review (4 september, laat).** Codex kreeg de merge voorgelegd
met de opdracht hem te breken. Drie bevindingen, alle drie geverifieerd voordat er iets aan
veranderde.

De ernstigste was van mij. `git checkout --ours <bestand>` neemt het **hele** bestand, niet de
conflicterende hunk. Ik gebruikte het op `CLAUDE.md` en `docs/RELEASES.md` en beschreef het in de
merge-commit als een keuze over één regel. Er verdween 128 regels projectwaarheid: de
geïntegreerde boom zei daarna weer dat PS-5 de volgende fase is en dat de protocolvriezing aan
PS-5 hangt, precies wat de branch had rechtgezet. Niets meldde dat. Opnieuw gedaan als echte
driewegmerge tegen de merge-base, waar precies één werkelijk conflict blijkt te zitten;
`docs/RELEASES.md` is geregenereerd.

Daarnaast testte `TestFailureRetriesThenGivesUp` geen retries en geen opgeven: `max_attempts` is 3,
dus de eerste mislukking schrijft altijd `pending`, en de test accepteerde dat. Nu twee tests, met
een negatieve controle die aantoont dat de nieuwe rood wordt als het gedrag ontbreekt.

De derde is geen defect maar een gat: de dekkingslijst van de contractpoort eist alleen de acht
schema's van de PS-2-leeskant, terwijl de PS-9-antwoorden wel worden vastgelegd. Dat staat nu als
**poort P9** en is blokkerend: PS-9 en de integratie heten niet contractueel compleet zolang hij
open is.

Om de eerste fout mechanisch onmogelijk te maken draait `scripts/check_authority_merge.sh` in CI.
Hij faalt zodra een authority-bestand byte-identiek is aan één merge-ouder terwijl beide kanten het
wijzigden. De check die je zou verwachten, `gen_release_notes.sh` gevolgd door een schone diff, kan
niet: gemeten voegt elke run het onderwerp toe van een commit die na de laatste schrijfbeurt
landde, dus dat bestand kan zichzelf nooit beschrijven.

**S0 uitgevoerd: de branch staat weer op `main` (4 september, avond).** Er is een integratiebranch
`integration/pleya-server-rebaseline`, afgetakt van `main` `a21b43c`, met `feat/pleyaserver` erin
gemerged. De worktree staat op `/Volumes/SSD/Projects/PlexFlixNetwork/pleya-integration`; dat is
vanaf nu de werkplek, niet `feat/pleyaserver`.

Wat de merge leerde en wat het pakket niet voorzag: de vijf conflicten die in productiecode
verwacht werden, kwamen er niet. Ze mergeden tekstueel schoon, en juist dat was het risico. De
samengevoegde boom droeg `main`'s `app_database.g.dart` van 9379 regels onder een bron die er
11706 vraagt, zonder dat git iets meldde. Codegen bracht het aan het licht en herstelde het. Aan
de webkant hetzelfde patroon: `openapi.yaml` mergede schoon en kreeg een nieuwe bron-hash terwijl
`schema.d.ts` van één kant kwam. Eén echte regressie: de capability `sessions` van de branch
ontbrak in twee testfixtures van `main`.

`docs/DECISIONS.md` mergede zonder conflictmarkering en hield twaalf dubbele nummers over, met
per nummer twee verschillende besluiten. `main` houdt zijn nummers; de twaalf van de branch staan
nu op 096 tot en met 107, met een mappingtabel onderaan dat bestand. De 242 verwijzingen elders
zijn per regel geclassificeerd in plaats van met een blinde vervanging, en twee soorten blijven
bewust staan: letterlijke citaten van commit-onderwerpen, en verwijzingen die vóór deze merge al
naar iets anders wezen dan het nummer nu betekent.

Bewijs op de samengevoegde boom, met de gepinde SDK: `flutter analyze` 0 errors en 0 warnings,
`flutter test` 6263 geslaagd met 83 bekende falers (78 goldens die op macOS horen te falen, en 5
in `tv_discovery_rail_test.dart` die op `a21b43c` zelf net zo hard falen, nagemeten in een
wegwerp-worktree), `drift_relations_test` groen, alle Go-pakketten groen tegen een echte
Postgres, `check_protocol.sh` groen, en aan de webkant check, api:check, 112 tests en build.

**De northstar-set is goedgekeurd**, 46 schermen en 91 beelden, met `SHA256SUMS` over de beelden,
de bronnen, `web.css` en `build.mjs`. Poorten P0 tot en met P4 staan daarmee dicht.

Open in S0: de gehoste CI-run (S0.5), de NAS-migratiefixture (S0.6), de contracttest voor de
fake-server (S0.7) en het vrijgavebesluit voor PS-14 en PS-11A (S0.8, een besluit van Michel).

**P0b en de designreview gesloten, S0 gemeten (4 september, avond, tweede sessie).** Het
re-baseline-pakket staat gecommit op `feat/pleyaserver`. Drie dingen erbij:

1. **P0b** (`ab83a27`): de twintig afwijkingen uit `VRAGENLIJST.md` hoofdstuk 8 zaten al in E, I,
   J, K, L, M en N en zijn nu ook doorgetrokken in D, F, H en O. De zwaarste vier: de
   Readium-manifestlaag met een Readium-compatible Locator in plaats van CFI plus spine-index, de
   HttpOnly-refreshcookie met `web_origin` en `external_url` als aparte instellingen, per-field
   metadata-overrides met provenance, en drie hwaccel-backends met runtime-detectie. De zes nog
   ontbrekende schermen hebben een nummer gekregen (11b, 36, 37, 38, 50, 51).
2. **Reviewronde 3 op de webnorthstar** (`f3d99e8`): de vijf schermen van de uitgebreide scope
   (17, 18, 19, 28, 35) waren gebouwd maar nooit gereviewd. 22 bevindingen, alle gecorrigeerd,
   uitgeschreven in `C-northstar-review.md` C.5. Drie ervan zaten in `web.css` en raakten elk
   beeld, dus de hele set van 40 schermen is opnieuw gerenderd. Eén daarvan corrigeert ronde 2:
   `05@393` liep wel degelijk buiten de viewport. Drie schermen botsten met een bindend antwoord
   uit de vragenlijst (waarderingen als duim in plaats van 1 tot 10, alleen VAAPI in plaats van
   drie backends, back-updoel als constante in plaats van instelling).
3. **S0.1, de proefmerge** (`429fc7f`): gemeten in een wegwerp-worktree, uitgeschreven in
   `docs/pleya-server-rebaseline/merge-log.md`. 196 commits aan de kant van `main` tegen 49 aan
   deze kant, 14 conflictbestanden, 26 die schoon auto-mergen. De vijf voorspelde conflicten in
   productiecode zijn er geen: die mergen tekstueel schoon, wat lastiger is dan een conflict,
   want alleen codegen met een lege diff plus `drift_relations_test` bewijst dat de gegenereerde
   bestanden de merge overleefd hebben. `docs/DECISIONS.md` mergt zonder markering en houdt
   twaalf dubbele nummers over (063 tot 073 plus 093).

Open en wachtend op Michel: P2 (akkoord op de vijf gecorrigeerde schermen), P3 (de zes nog te
tekenen mockups) en het aftakmoment voor `integration/pleya-server-rebaseline`. `main` bewoog
tijdens de meting zelf van `0ad49ec` naar `64b0105`, dus de branch wordt pas afgetakt als hij
stilligt; vraag 58 vraagt dat expliciet.

**Re-baseline van Pleya Server geschreven, ongecommit (4 september, avond).** Het pakket
`docs/pleya-server-rebaseline/` (A tot O, C-review, HANDOFF.md) en de webnorthstar
`docs/assets/pleya-web-northstar/` (40 schermen, 80 beelden, bron en `DESIGN.md`) staan in de
werkboom. Michel besloot: set akkoord, boeken op web akkoord, scope is het totaalplan (transcode,
downloads, verzamelingen, persoonlijke laag, realtime, remote hardening, back-up, metadata-
providers met automatisch matchen en artwork), Plex-migratie als losse keuzefase, alles via MCP
beheerbaar, en de branch moet weer schoon met `main` mergen. De delen B, D tot O staan nog op de
scope van vóór die besluiten; HANDOFF.md zegt wat achterhaald is en waar de volgende sessie begint.

**PS-5 is opgeleverd: het toestel vertelt de backend eindelijk wat het aankan.**
`DeviceCapabilities` staat er met vier lagen (decoder, weergave, audio, verbinding), detectie per
platform met de host als injecteerbaar argument, en de vier overrides die er al waren plus één
nieuwe. De hardgecodeerde Jellyfin-`DeviceProfile` en de vaste Plex-clause-lijst zijn weg; beide
komen nu uit twee pure builders. `ci_checks.sh` volledig groen, 4697 tests geslaagd en 1 overgeslagen,
met de gepinde SDK uit `.fvmrc` vooraan in PATH.

De regel die de fase veilig maakt: een unknown capability levert exact de string op die de app vóór
PS-5 stuurde. Vijf van de acht codecommits veranderen daardoor geen byte op de lijn. Er zijn twee
bewuste gedragswijzigingen, elk in een eigen commit en los terug te draaien: `truehd` in de Jellyfin
direct-play-audiolijst op mpv-platforms, en de nieuwe `display_max_resolution` als `Width`- en
`Height`-conditie. Plex `location` blijft `lan` en HDR blijft volledig van de lijn.

**PS-5 heet "opgeleverd" en niet "gesloten".** Acceptatiecriterium 4 vraagt geen regressie op echte
hardware, minimaal tvOS plus één desktopplatform. **Build 242 staat klaar** en draagt PS-5 plus het
werk van `main`, dus die ronde kan nu, samen met de drie andere blokkades hieronder die op een build
nieuwer dan 240 wachtten. Per toestel dezelfde vier: een Plex-titel die vandaag direct playt, een
Jellyfin-titel die vandaag direct playt, een titel die vandaag transcodeert met een niet-originele
preset, en een TrueHD- of Dolby-titel op een AVR. Die laatste is de enige plek waar de gewijzigde
Jellyfin-audiolijst zichtbaar wordt.

**Vooraf ging de volgorde-afwijking erdoor.** De fasetabellen droegen zowel "Afhankelijkheden" als
"Eerstvolgende fase" zonder dat ergens stond wat het tweede veld betekent zodra de graaf vertakt.
`docs/pleya-server-phase-order-deviation.md` maakt "Afhankelijkheden" bindend en legt de doorloop
vast: PS-5, PS-9, PS-11A, daarna PS-6 tot en met PS-8. De eerstvolgende fase na PS-5 is dus **PS-9**
(gebruikers, profielen en rechten), en daarna PS-11A (serverbeheer via het protocol), het grootste
enkele productgat richting Plex.

**Pleya Verify Core 1.0 is klaar en zit nu in `main`.** Vijftien fasen, afgesloten met een tweede
hardening-pass ([DEC-068](docs/DECISIONS.md#dec-068)) en de documentatielaag
([DEC-067](docs/DECISIONS.md#dec-067)). `feat/testplane` was 53 commits vóór en 13 áchter `main`
(gedivergeerd); een gewone merge (geen rebase, om bestaande DEC- en CI-runverwijzingen navolgbaar te
houden) trok ze samen, volledige gate groen (`flutter analyze`, 4826 Flutter-tests,
317 `pleya_verify`-subpackage-tests, alle zeven scenario's, lege codegen-diff), en het resultaat staat
nu op `183d694` op `origin` én `github`. Zie `docs/architecture/pleya-verify.md` en
`docs/CHANGELOG.md` voor de details.

**`feat/pleyaserver` is een aparte, verder gevorderde werkboom die `main` nog niet kent.** Een
integratie-gereedheidsaudit wees uit dat die branch al PS-5 (`DeviceCapabilities`) compleet en getest
heeft en inmiddels op PS-9 (gebruikers, sessies, rollen) werkt, met
[DEC-118](docs/DECISIONS.md#dec-118-het-openstaande-hardwarecriterium-van-ps-5-blokkeert-ps-9-niet)
als geldige, geaccepteerde toestemming daarvoor. Diezelfde DEC-118 vraagt wél de openstaande
PS-5-hardwareronde vóór een merge naar `main` (dat is een van de drie triggers in de decision-tekst
zelf). Die merge is later zonder de ronde gebeurd (25 september 2026, zie bovenaan). Begin september
was de ronde in voorbereiding: een release-build draait lokaal op macOS, en dezelfde bron staat
gebouwd en gelanceerd op de echte Apple TV. De vier testtitels en de fysieke playbackbeoordeling
(inclusief de TrueHD/Dolby-check via een echte AVR) wachten op Michel; zie de "Volgende stap" hieronder
en het `feat/pleyaserver`-eigen `STATUS.md` voor de volledige stand.

**De twee bevindingen uit de PS-4-deviceronde zijn dicht, en de releasenotes staan weer live.**
Het verlaten van de speler wachtte op de afsluitrapportage van de kijkstatus, dus een connect-timeout
werd seconden zwart scherm; die schrijving is nu losgekoppeld, binnen vijf seconden begrensd, en wat
niet landt gaat naar de offline-wachtrij. De log-uploadknop vuurde elf requests in zeven seconden op
een relay die er één per minuut accepteert; die houdt nu vast tot wanneer er weer gevraagd mag worden
en leest ook de datumvorm van `Retry-After`. Beide met testdekking, `ci_checks.sh` groen en de
volledige suite op 4617 geslaagd en 1 overgeslagen, met de gepinde SDK uit `.fvmrc` vooraan in PATH.

Onderweg kwam er iets onder vandaan dat groter is dan allebei: `_postJson` in de Pleya-client vangt
elke fout af en geeft `null` terug, dus een mislukte `POST /watch-state` bereikt de aanroeper niet.
Bij de PS-4-ronde bleef dat verborgen omdat de verbinding in een timeout liep en de deadline van de
speler alsnog aansloeg. Een 404, een 5xx en een snelle verbindingsweigering vallen nog steeds stil
weg. Het staat als bevinding in hoofdstuk 24 van het architectuurdocument, niet als PS-5-werk.

De documentatiedoorloop heeft daarnaast een terugkerende val gesloten. De Engelse releasenotes stonden
altijd ín het gegenereerde blok van `docs/RELEASES.md`, dat `gen_release_notes.sh` bij elke run
overschrijft en dat de site sowieso wegknipt. Daarom walste de pre-push hook ze drie keer plat. Ze
staan nu ónder `<!-- END GENERATED -->`, build 240 is afgesloten tot een echte versiekop, en een
tweede run van het script geeft een lege diff.

**PS-4 staat: je kunt afspelen vanaf een Pleya Server, en de server bewaart waar je gebleven bent.**
De app haalt bytes met HTTP-range, seekt zonder de stream opnieuw op te bouwen, en meldt kijkstatus
als gebeurtenis. De server beslist wat die gebeurtenis betekent, met een eigenaarsmodel eronder zodat
een achtergrondrapportage nooit stil de positie overneemt van het toestel waar iemand naar zit te
kijken. Vier commits deze ronde, 182 Go-tests, 214 Dart-tests in `test/pleya_server/`, de volledige
suite op 3721 en groen.

Wat er vóór PS-4 dicht moest: drie poorten. **DEC-049** legt het conflictmodel vast (revision,
eigenaarssessie, lease, `base_revision`). **DEC-050** haalt de byte-identiteitsbelofte uit het
contract: de `ETag` is zwak en `If-Range` levert altijd het hele bestand, want Pleya beheert de
bestanden niet en RFC 9110 vraagt daar strict revision control of een hash over alle bytes voor.
**DEC-051** geeft de browser een streamsessie met een cookienaam per sessie, omdat één cookie op één
pad breekt zodra er twee tabbladen zijn.

**PS-4 heet "opgeleverd" en niet "gesloten".** Acceptatiecriterium 1 vraagt een film die op desktop,
mobiel en TV speelt met werkende seek, en die ronde is er niet geweest. Alles wat er staat is gemeten
op de lijn: 32 controles tegen de draaiende server op de DS920+, waaronder een seek naar 73% van een
bestand van 1,87 GB die in 164 ms een megabyte teruggaf. De volgende stap is die apparaatronde, en
daarna sluit de fase.

**Twee dingen om te weten voor de volgende ronde.** De `MediaServerClient`-beoordeling uit criterium
5 is gedaan en valt negatief uit: 28 van de 84 members zijn in drie of meer van de vijf
implementaties structureel leeg, tegen een drempel van 21. De klasse is te breed volgens haar eigen
criterium, en dat vraagt een aparte opsplitsingsronde; hoofdstuk 5.3 noemt de members. En de NAS
draait nu schema 5 met twee nieuwe tabellen; er staat een `pg_dump` van vóór de migratie in
`/volume1/docker/pleya-server/backups-pleya-20260821-155814.dump`.

**PS-3 is gesloten**, met de meting die eraan ontbrak: een live test tegen de DS920+ die inlogt, drie
bibliotheken haalt (Films 461, Kids 5, Series 97), artwork ophaalt, zoekt, en daarna met het bewaarde
refreshtoken opnieuw begint alsof de app herstart is. Bladeren, zoeken, bibliotheeklijsten, hubs en
artwork werken; 188 tests plus drie die alleen met de NAS erbij draaien.

Twee dingen kostten de meeste aandacht. Het eerste is dat de app in offsets telt en het protocol met
cursors pagineert, en dat die twee niet in elkaar om te rekenen zijn: een ledger onthoudt welke
cursor welke offset opende en de client loopt de rest, met een grens van tien pagina's. Het tweede is
artwork. `GET /artwork/{id}` accepteert alleen een bearer-header en het contract laat geen token in
de querystring toe, terwijl de app zijn afbeeldingen met een kale URL tekent. De header hecht nu aan
op het ene punt waar elke artwork-download langs komt; dat is [DEC-048], en het protocol is niet
aangeraakt.

**PS-2 en PS-3W zijn gesloten en bevroren.** Beide fasen stonden inhoudelijk af
zonder formele afsluiting: PS-2 droeg `opgeleverd, ter goedkeuring` en had geen Roadmap Drift Check,
PS-3W had geen statusrij en geen Uitkomst. Die staan er nu, met de acceptatiecriteria per stuk en de
drift check langs de code in plaats van langs het geheugen.

De replacement matrix is bijgewerkt en beweegt voor het eerst: zeventien capabilities op
`Technisch gereed`, acht Plex-off blockers dicht, en de zin dat er nog geen regel servercode bestaat
is eruit. Twee tellingen klopten al langer niet en zijn opnieuw uit de tabel geteld. G5, G9 en G11
zijn uit de gattenlijst omdat de PS-1-afwijking ze een fase gaf. Er kwam er één bij: **G13**, filters
op een bibliotheek. Die regel stond op PS-1 en PS-3, en het bevroren contract kent geen
filterparameter, dus geen van beide fasen kan hem leveren. Hetzelfde geldt voor de alfabetische
sprongbalk, die al als gap stond en nu ook zonder fase.

**Het bewijs onder PS-3W staat nu op de DS920+ zelf.** De NAS draait de binary met de bundel erin.
De protocolroutes houden voorrang, de cache- en securityheaders kloppen en er staat geen CORS-header,
want bundel en API delen hun origin. Door de tunnel heen bladert een browser de drie echte
bibliotheken (Films 461, Kids 5, Series 97) en levert zoeken op `sea` 24 treffers zonder seizoenen.
Dezelfde 62 end-to-end-tests die tegen de wegwerpstack draaien zijn ook daar groen.

De artworkmeting uit acceptatiecriterium 6 draaide op een raster van vijfhonderd posters: 28 van 104
cellen bij binnenkomst, 500 uitstaande object-URL's en 7,3 MB heap tijdens het raster, 0 en 1,8 MB
erna, en 0,2 MB verschil over tien keer heen en weer. Alle drie de voorwaarden gehaald. De meting
zelf is aangescherpt: de eerste ronde koos een bibliotheek van twee items en kwam vrolijk op GEHAALD
uit, dus hij stopt nu met een fout zodra de grootste bibliotheek kleiner is dan het doelaantal.

Het eigenaarswachtwoord van de NAS-instantie was kwijt en is opnieuw ingericht via de bootstrap; het
staat nu als `PLEYA_WEB_USER` en `PLEYA_WEB_PASS` in de vault.

**Pleya kan een bibliotheek tonen zonder Plex.** PS-2 staat in `pleya_server/`: een Go-service die een
bestandsboom scant, de catalogus in Postgres bijhoudt, en de leeskant van het protocol serveert.
Bladeren, zoeken, seizoenen en afleveringen, meerdere versies per film, artwork en losse ondertitels.
Wat er nog niet is: afspelen.

De verandersdetectie werkt in de drie lagen uit hoofdstuk 7.3, en de twee acceptatiecriteria die
daarover gaan staan als test. Een tweede ronde zonder wijzigingen draait ffprobe nul keer, ook over
duizend bestanden. Een hernoemd bestand behoudt zijn item-id, en dat werkt zowel via de inode als,
op een mount waar die niets betekent, via de scan-signature die daar toch al berekend wordt.

Het protocol is niet aangeraakt. Dat wordt apart gemeten: `scripts/verify-protocol.sh` legt de
antwoorden van een draaiende server vast en houdt ze tegen hetzelfde `openapi.yaml` waar ook de
fixtures tegen valideren. Negentien antwoorden, acht schema's, allemaal gedekt. De validator staat
bewust in Python en niet in Go, want een Go-validator zou de server tegen zijn eigen lezing van het
contract houden.

Zes besluiten erbij, `DEC-040` tot en met `DEC-045`. De grouping key is geen identiteit en heet
daarom niet zo: hij hangt een nieuw gevonden bestand aan een bestaand item en komt nooit langs bij
een bestand dat al bekend is. Media, ondertitels en artwork delen één bestandstabel, want de 5578
losse `.srt`-bestanden hebben dezelfde goedkope detectie nodig als de media ernaast. De jobtabel is
eigen werk en beantwoordt de open vraag uit 17.1 niet. De inodebetrouwbaarheid staat per root in
de database, wordt gemeten, en een gunstige ronde zet een root niet vanzelf op vertrouwen.

De laatste twee zijn de nazorg van het opleveren. **`DEC-044`: Debians `ffmpeg` blijft in de image.**
Zelf bouwen met `--disable-avdevice` scheelt 159 MB en is scope-neutraal, maar het verlegt de
CVE-bewaking van Debian naar ons; PS-8 raakt de ffmpeg-bouw toch aan voor QuickSync, en daar kost het
meenemen bijna niets extra. **`DEC-045`: zoeken levert standaard geen seizoenen meer.** Zonder `kind`
komen er `movie`, `show` en `episode` uit; met `kind=season` komen seizoenen gewoon terug. Dat is één
regel in de handler plus een zin in hoofdstuk 10 en in `openapi.yaml`, getoetst langs de zes
compatibiliteitsregels: er komt geen veld bij, er gaat er geen weg, en `kind` blijft optioneel.

**Wat er bewust niet in zit.** `GET /pleya/v1/stream/{version_id}` en beide kijkstatus-endpoints geven
een 404, en `capabilities.watch_state` staat op `false`. Poort 3 (het conflictmodel voor kijkstatus)
en poort 4 (de byte-validator achter de `ETag`-belofte) zijn niet aangeraakt en staan nog steeds open;
ze horen dicht vóór PS-4. Er is geen `users`-tabel, geen `sessions`-tabel en geen `external_ids`, en
`scripts/verify-local.sh` controleert dat ook zo.

**Uitgerold en gemeten op de DS920+.** 28.986 bestanden, 6.951 analyses, 7.300 items, nul fouten. De
tweede ronde draaide ffprobe geen enkele keer en de ids waren na een herstart byte-identiek. Het
verschil tussen de twee mounts is precies wat het model voorspelt: Kids staat op btrfs en was in nul
seconden klaar, Films en Series staan op de NTFS-schijf en lezen daar samen 10,7 GB aan
kop-en-staart-hashes. Blijkt de inode daar een aankoppeling te overleven, dan haalt
`PLEYA_SERVER_INODE_TRUST` die hele ronde weg; dat vraagt een reboot of een umount om te meten, want
een herstart van de container laat de mount staan.

Die ronde legde ook 5.841 losse bestanden bloot die nergens aan hingen, en dat waren drie fouten in
de naamherkenning: de afleveringsminiatuur `-thumb.jpg` (5.001 stuks), een taal met een teller
erachter, en een onbekend woord dat de ontleding afbrak. Gerepareerd met tests op precies die namen.

**Wat het kostte.** De image gaat van 81 MB naar 543 MB, gemeten met `du -sx /` in de amd64-image.
Daarvan is 459 MB gedeelde bibliotheken, en 159 MB daarvan zijn Mesa, LLVM, z3 en de DRI-drivers die
Pleya nergens voor gebruikt. Ze komen mee via een keten van harde `Depends` vanaf `ffprobe` via
`libavdevice59` naar `libgl1` en verder, dus `--no-install-recommends` verandert er niets aan.

**Wat zoeken opleverde.** Op de echte bibliotheek gaf `sea` 24 bruikbare treffers naast 396
seizoenen, en `season` er 5 naast dezelfde 396. Dat is nu weg: seizoenen blijven eruit tenzij er met
`kind=season` om gevraagd wordt. Geverifieerd tegen de draaiende container, geauthenticeerd: `sea`
geeft 24 treffers zonder seizoen, `kind=season` levert ze alsnog, en zonder token is het `401` tegen
`200` met token.

## Volgende stap

_Hersteld uit `d4af0122`, weggevallen in merge `0b9699ec`. De DEC-nummers hierin zijn die van vóór de hernummering van 20 september; de tabel onderaan `docs/DECISIONS.md` geeft de huidige._

**Eerst HANDOFF.md in `docs/pleya-server-rebaseline/`; de stand per taak staat in
`docs/PLEYA-SERVER-MASTERLIST.md`.** Volgorde: mergebaarheid met `main` meten
en als S0 uitvoeren op een integratiebranch, mockups 17, 18, 19, 28 en 35 reviewen, extra mockups
voor metadata-match, transcode-sessies, downloads en realtime, dan de delen B tot O bijwerken op
het totaalplan. Niets committen zonder Michels go.

**PS-9 is gesloten op 2026-09-04, met de huishoudronde op de draaiende NAS als laatste bewijs.**
Migratie 0007 staat er sinds 2026-09-03 (schemaversie 7, back-up ervóór op de NAS zelf onder
`/volume1/docker/pleya-server/backups/`), en `GET /info` op `web.pleya.app` meldt nu `users: true` en
`sessions: true`.

De ronde zelf: als owner ingelogd, een tweede gebruiker aangemaakt met `POST /users` zonder één regel
handmatige SQL, haar met `PUT /users/{id}/permissions` precies één van de drie bibliotheken gegeven
(Films, niet Series en niet Kids), en als haar ingelogd. Ze zag één bibliotheek. De andere twee gaven
`404` op een direct id, en een echt item uit elk van die twee gaf `404 library.not_found` met dezelfde
body als een id dat niet bestaat, terwijl de owner op datzelfde id `200` kreeg. Daarna is haar sessie
ingetrokken met `DELETE /sessions/{id}`: haar accesstoken gaf binnen 0,4 seconde `401 auth.token_invalid`
met bericht `session revoked`, haar refreshtoken eveneens `401`, en het token van de owner bleef
gewoon `200` geven. Opgeruimd met `DELETE /users/{id}`, waarna de server weer op één owner en drie
bibliotheken stond. Ook meegenomen: sanne die met `?user_id=` de sessies van de owner opvraagt krijgt
`404`, matrixregel 15.

Eén ding uit de ronde was een fout in de meetopstelling en niet in de server. `GET /sessions` geeft de
eigen sessies en draagt geen `user_id`; een owner of admin die andermans sessies wil zien vraagt
`?user_id=`. Dat is precies wat DEC-103 en matrixregel 15 voorschrijven.

Vier kleine bevindingen uit de audit zijn in dezelfde commit gerepareerd: er was geen test op een
foute of verlopen setupcode (AC4 leunde alleen op eenmaligheid, dus een server die elke code
accepteerde was hier groen), `capabilities.sessions` werd nergens geassert, het commentaar bij
`harness_test.go`'s `createUser` beweerde nog dat er geen aanmaakendpoint bestond, en één matrixregel
stond met het verkeerde nummer in het commentaar.

En twee gaten in het contract die PS-9 heeft blootgelegd en die het gesloten protocolvenster niet mag
repareren. Er is geen foutcode voor "restricted mag geen manage krijgen": hoofdstuk 16.1 legt het
verbod vast, het coderegister in 7.1 heeft er niets voor, en `handleSetPermissions` gebruikt daarom
`auth.user_not_found`, wat klopt onder de 404-regel maar het geval niet benoemt. En er is geen
endpoint waarmee een client zijn eigen account-id opvraagt: `GET /users` filtert voor `member` en
`restricted` tot alleen zichzelf, maar een `admin` krijgt iedereen terug en kan zichzelf er niet uit
halen. De client omzeilt dat nu door op gebruikersnaam te identificeren. Allebei horen in het
eerstvolgende protocolvenster, met een compatibiliteitstoets langs de zes regels uit hoofdstuk 3.

**DEC-118's hardwareronde afmaken, dan pas naar `main` mergen.** *Stand 11 oktober 2026: de merge naar `main` is op 25 september 2026 al gebeurd zonder de ronde; deze alinea beschrijft de aanpak van begin september. De ronde is achterstallig en blokkeert de releases, zie het blok bovenaan.* Twee builds staan al klaar: de
macOS-app draait (`pgrep -f "Pleya.app/Contents/MacOS/Pleya"` bevestigt), en de tvOS-app is
geïnstalleerd op de echte Apple TV (`nl.michelknoop.pleya`, gelanceerd via `xcrun devicectl device
process launch`). Per toestel dezelfde vier titels beoordelen (een Plex- en een Jellyfin-titel die
vandaag direct playen, een titel die transcodeert, en een TrueHD/Dolby-titel via een echte AVR) en het
resultaat vastleggen. Simulator- of Pleya Verify-bewijs telt hier niet: AC4 is expliciet een
hardware-only criterium. Alles slaagt: AC4 sluiten met een Roadmap Drift Check, dan de branch
(inclusief de vijf nog ongepushte lokale commits) mergen naar `main`. Eén regressie: niet mergen,
eerst repareren op deze branch.

**PS-5 is code complete; PS-9 is gesloten en PS-11A is niet gestart**, volgens de doorloop in
`docs/pleya-server-phase-order-deviation.md`. PS-5 blijft
**opgeleverd, niet gesloten**: acceptatiecriterium 4, geen regressie op echte hardware voor minimaal
tvOS plus één desktopplatform, staat expliciet open. Begin september was er geen tijd voor die ronde,
dus de test was uitgesteld; hij is niet gehaald en niet geschrapt, en sinds 25 september 2026 is hij
achterstallig. Build 242 draagt PS-5 en staat al op TestFlight; alleen
de deviceronde zelf ontbreekt, met de bestaande testmatrix van vier titels per toestel (zie de
PS-5-fasetabel in het architectuurdocument).

Het sluiten van PS-9 verandert daar niets aan: die twee criteria staan los van elkaar, en de
hardwareronde is niet gedraaid. Dat een openstaand hardwarecriterium het starten van PS-9 niet
blokkeerde, is vastgelegd als een
beperkte governance-afwijking, [DEC-118](docs/DECISIONS.md#dec-118-het-openstaande-hardwarecriterium-van-ps-5-blokkeert-ps-9-niet).
Ze geldt uitsluitend voor het starten van een volgende ontwikkelfase en is geen bewijs dat Plex- of
Jellyfin-afspelen op echte hardware geverifieerd is; die verificatie ontbreekt gewoon nog. De
hardwareronde blijft als openstaande schuld op de PS-5-fasetabel staan. Ze moest uiterlijk vóór de
eerstvolgende publieke release die PS-5- of PS-9-gedrag meeneemt gedraaid worden; het moment van de
merge naar `main` is op 25 september 2026 gepasseerd en de ronde is sindsdien achterstallig, zie
"PS-5-hardwareronde: achterstallig en een releaseblokkade" bovenaan.

De `_postJson`-bevinding hierboven hoort niet in PS-9: die raakt elke aanroep van
`PleyaServerClient` en vraagt een eigen ronde, met een regressietest voor een snelle 5xx door de
client heen.

**Eerst de DEC-108-hardwareronde: build 268 op de fysieke Apple TV langs kijklijst, aanvragen en
zoeken.** Alle drie zijn gebouwd en simulator-geverifieerd, maar `FIXED, hardware open` is de
status van bijna elke regel uit deze week. Loop CAT10 (focusring rij 1 na scroll), CAT11/CAT12/CAT13
(rail openen en sluiten op elke nieuwe pagina, ook op een lege of gefilterde staat), CAT14 (lege
catalogus op Alle films/series), CAT15 (verticale navigatie tussen gestapelde rails), CAT16 (acht
Codex-bevindingen, onder meer weggescrolde kaarten die de focus claimen) en ROW1p/ROW1q (het
Home-aanpaspaneel) na op het toestel, en werk de tabel in `docs/tvos-fysieke-correctieronde.md` bij
van "hardware open" naar `VERIFIED` per regel die standhoudt. Daarna GOLD2: de golden opnieuw
genereren via `workflow_dispatch` op `.github/workflows/goldens.yml` en het artifact terugcommitten,
want lokaal bijwerken kan niet op macOS. I18N6 (64 resterende Engelse strings) en LIB7 (Bibliotheken
naar bronbeheer, mockup 27 al goedgekeurd) staan daarna in de rij, in die volgorde uit
`docs/tvos-fysieke-correctieronde.md`. PLR6 blijft `HARDWARE ONLY, blokkerend` en heeft een eigen
devicerun nodig met de console meelezend, zie `docs/tvos-remote-press-pipeline.md`.

**Daarna, ongewijzigd sinds 2026-09-01: niet PS-5 vanaf `main` beginnen, die fase bestaat al,
compleet en getest, op `feat/pleyaserver`.**
Dat was de aanname tot 2026-09-01; de integratie-gereedheidsaudit die dag wees uit dat die branch al
verder is dan `main` zelf weet. De echte volgende stap was de DEC-118-hardwareronde afmaken (zie "Waar
was ik" hierboven; de ronde is niet gedraaid en sinds 25 september 2026 achterstallig, zie het blok bovenaan): op de macOS-release-build en de tvOS-build op de echte Apple TV, per toestel vier
titels beoordelen (Plex direct-play, Jellyfin direct-play, een transcoderende titel, en een
TrueHD/Dolby-titel via een echte AVR). Alle acht controles slagen: AC4 sluiten, een Roadmap Drift
Check vastleggen, en `feat/pleyaserver` (inclusief de vijf nog ongepushte lokale commits) met dezelfde
gate-discipline als vandaag naar `main` mergen. Eén regressie: niet mergen, eerst repareren op
`feat/pleyaserver`. Pas ná die merge bepalen wat echt "next" is voor Pleya Server, want dat is
vermoedelijk PS-9 verder afmaken, niet PS-5 opnieuw beginnen. De `_postJson`-bevinding hierboven hoort
daar niet in: die raakt elke aanroep van `PleyaServerClient` en vraagt een eigen ronde, met een
regressietest voor een snelle 5xx door de client heen.

**Twee dingen die niet op de code wachten.** Er staat geen iOS-build 240 bij App Store Connect, dus
`fastlane notes build:240` faalt daar terwijl tvOS en macOS de tekst wél dragen; upload die build of
laat iOS bewust achterlopen. En de vier fixes onder "In development" op pleya.app zitten in geen
enkele build: ze reizen mee met de eerstvolgende upload.

**Het zwarte scherm en de 429-storm zijn op de lijn opgelost, niet op een toestel.** Ze kwamen uit een
deviceronde, dus ze horen ook op een toestel terug: de speler verlaten met een server die niet
antwoordt (het scherm hoort meteen terug te komen en de positie hoort na herstel alsnog te kloppen),
en twee keer snel achter elkaar een log uploaden.

**PS-0 tot en met PS-4 zijn gesloten en bevroren, en alle vijf de poorten staan dicht.** De
boekhouding die hier stond is afgehandeld: G5, G9 en G11 hebben hun Phase ID, de tellingen in de
matrix kloppen weer, en de zin dat er nog geen regel servercode bestaat is eruit. De stand per poort
staat in `docs/pleya-server-gates.md`, de stand per fase in hoofdstuk 23 van het architectuurdocument.

Wat er niet mag gebeuren binnen PS-9: geen gedeelde bibliotheken tussen huishoudens, geen
e-mailuitnodigingen, geen leeftijdsgrenzen, geen herstructurering van de bestaande Plex- en
Jellyfin-profielpaden, geen playbackplanner (PS-6). Legt implementatiewerk een echt probleem in het
protocol bloot, dan is dat een protocolwijziging met een compatibiliteitstoets langs de zes regels uit
hoofdstuk 3, niet een aanpassing in `openapi.yaml` omdat het zo uitkomt.

**Besluiten wat er met de 26 blockers zonder fase gebeurt.** Twaalf
gegroepeerde gaten staan in
[hoofdstuk 7 van de matrix](docs/PLEYA-SERVER-REPLACEMENT-MATRIX.md#7-roadmap-gaps), met per gat de
plek waar hij logisch zou horen. Het zijn geen dertien nieuwe fasen: verzamelingen en afspeellijsten
passen bij een catalogusfase, de persoonlijke laag bij PS-9, en beheer, back-up en de faalpaden bij
PS-11. Elk voorstel vraagt wel een Roadmap deviation proposal met de zes onderdelen uit 23.1, en die
wordt niet automatisch doorgevoerd. Los daarvan liggen er 11 productbesluiten
([hoofdstuk 8](docs/PLEYA-SERVER-REPLACEMENT-MATRIX.md#8-open-productbesluiten)), waarvan Live TV en
DVR de zwaarste zijn: die bepalen of iemand die via Plex televisie kijkt Plex überhaupt uit kan
zetten.

**Een TestFlight-build met de nieuwe schaal, en die op een echte televisie beoordelen.** De A/B/C tussen 2,00, 1,90 en 1,85 is alleen in de simulator gedaan, op een bureau, en dat is precies het oordeel dat niet telt voor een 10-voets interface. Ga op het toestel langs Home, Libraries op beide tabs, een detailscherm, Instellingen met een subpagina, Mijn Pleya, Zoeken, de spelerbediening en de audio- en ondertitelsheets. Let daarbij op twee dingen die de schaalwijziging kan raken: tekst die net niet meer in een knop past, en alles wat een vaste hoogte tegen een schermfractie afzet, zoals dialogen met een maximumhoogte en de alpha-sprongbalk die met `viewportHeight * 0.25` rekent. Voelt 1,85 goed, dan pas opnieuw meten wat er nog werkelijk te groot is; de kans is groot dat er van de componentronde weinig overblijft.

**Eerst de hero-crop fix afronden: screenshot op een smal scherm (simulator volstaat, 353 of 402pt breed) dat het vierkante of 16:9-frame nu ongecropt staat.** De code is gecommit en getest; alleen de verplichte visuele check ontbreekt nog. `docs/CHANGELOG.md` krijgt zijn entry zodra die check gedaan is.

**Daarna de deviceronde op de nieuwe build, in deze volgorde.** Eerst de twee dingen die al sinds build 230 wachten en de echte server vragen: de aanvraaglijst op de iPhone (staan er echte titels en posters, klopt de status per regel, met debuglogging gefilterd op `seerr: could not resolve`), en de ondertiteltaal op de Apple TV terwijl Plex transcodeert. Daarna één wegwerpaanvraag met bewust gekozen server, kwaliteitsprofiel en rootmap, in Radarr of Sonarr controleren dat exact die waarden zijn opgeslagen, en de aanvraag verwijderen.

**Daarna een nieuwe TestFlight-upload voor de kijklijst, want build 221 is er nooit gekomen.** Daarna de kijklijst op een toestel doorlopen. Vier dingen, in deze volgorde. Op de Apple TV via de sidebar naar Watchlist: staat de focusring op de eerste rij, werkt randnavigatie, sluit Menu de sheet, en kloppen de focusvolgorde van de nieuwe detailknop en het contextmenu-item. Daarna wisselen tussen twee Plex Home-gebruikers: de lijst moet meewisselen en geen enkel item van de vorige gebruiker tonen. Dan dezelfde film die zowel Plex-watchlist als Jellyfin-favoriet is verwijderen, en kijken of hij uit beide verdwijnt. En tot slot netwerk uit met een gedownloade titel: die moet speelbaar blijven, sorteren en de typefilters moeten blijven werken, en alleen het filter Beschikbaar hoort te vervallen. De volledige lijst staat in `~/.claude/plans/wat-ik-wel-echt-synchronous-piglet.md` onder Verificatie.

De favorieten van Live TV kun je in dezelfde ronde niet meenemen: dat vraagt een Plex-account met een tuner, en dit account heeft er geen. Zie de blocker daarover.

**Daarna de rest van de tvOS-regressieronde, op de fysieke Apple TV met build 219 of nieuwer.** De vijf fixes van 14 augustus zijn allang gemaakt en zitten in build 219, met unit- en widgetdekking; het toetsenbord is daarnaast op het toestel bevestigd (`6bab0ca`, zie [DEC-019](docs/DECISIONS.md#dec-019)). Wat overblijft is wat alleen een echte Siri Remote kan aantonen: tijdens een intro omhoog naar de skip-knop en er weer uit, tijdens de aftiteling tellen hoeveel volgende-aflevering-knoppen er staan, en een aflevering uitkijken om te zien of hij vanzelf doorgaat, ook ná een eerdere seek in dezelfde sessie, want dat was het no-op-scenario. Scrubben hoort daarbij: pauzeren en met de balk een positie kiezen. En als laatste een log uploaden na een lange kijksessie, plus direct nog eens drukken voor de "te snel"-melding; die is 14 augustus gerepareerd maar nooit op een echte sessielengte gemeten. De volledige volgorde staat in `~/.claude/plans/ik-wil-dat-je-starry-possum.md`.

Neem het typen in zoeken, inloggen, server-URL en Seerr onderweg wel even mee, niet als los testpunt maar als waarschuwingslampje: reageert de remote na het sluiten van het toetsenbord nergens meer op, dan is dat het resterende native risico uit [DEC-017](docs/DECISIONS.md#dec-017) en geen los raadsel.

**Pleya Server loopt tot en met PS-2 los van de app.** PS-0 en PS-1 zijn gesloten, PS-2 is vrijgegeven en blijft binnen `pleya_server/` en `docs/`. Fase 3 is de eerste die `lib/` raakt, en die wil je niet naast een lopende indiening hebben. De werkregels voor elke Pleya Server-sessie staan in `CLAUDE.md`, zodat ze niet van het contextvenster afhangen.

**Daarna pas de oude sporen hieronder.** Die staan ongewijzigd stil.

**De reviewroute op de iPad naspelen met build 220, en daarna indienen.** Installeer schoon, kies bewust "Sign in with Plex" en voer het demo-account in: de Jellyfin-uitweg hoort meteen zichtbaar te zijn, niet pas na vijf minuten. Daarna dezelfde route via de Jellyfin-knop (`demo.pleya.app`, `applereview`) en afspelen tot beeld. Klopt dat, dan het antwoord uit `docs/app-review-reply-2026-08.md` versturen via Resolution Center en 2.8.0 opnieuw indienen, op alle drie de platforms. Het koppelen is al gedaan: iOS, tvOS en macOS dragen build 220 en staan op `PREPARE_FOR_SUBMISSION`, dus alleen de indien-knop resteert.

Daarna macOS koud starten (verschijnt er nu een spinner, een lege staat mét knop, of een expliciete fout? en wat zegt de nieuwe `profiles_view`-regel in Instellingen → Logs), met als tegenproef een pijltje omlaag in plaats van Esc.

**Tweede spoor, ongewijzigd: de meting op de Apple TV zelf.** Alle audiologs tot nu toe komen van de iPhone.

Correctie van 14 augustus op de aanname hieronder: de uploadknop wérkte niet, ook niet nadat de host live ging. De client las de statuscode nooit en verstuurde tot 5 MB terwijl de relay 1 MB accepteert, dus een lange kijksessie liep gegarandeerd op een 413 die als generieke fout aankwam. Dat is opgelost, maar het vraagt wel **build 216 of nieuwer** op het toestel. Tweede voorbehoud: mpv-regels bereiken `appLogger` alleen op error- en fatal-niveau (`parts/errors.dart`, gevoed door het filter in `parts/playback_services.dart`), dus zelfs een geslaagde upload bevat de `spdif_eac3`- en `JOC=yes`-regels hieronder waarschijnlijk niet. Wil je die meting echt doen, dan moet dat filter eerst info en verbose doorlaten zolang debug-logging aanstaat, of je haalt de log rechtstreeks op met `devicectl` (zie Quick start).

Zet normaliseren uit, audiomodus op Doorvoeren, speel Ted Lasso S4E1, en upload de log via Instellingen, Logs, upload-icoon. Dat geeft een code van vijf tekens; daarmee is de log op te halen met `curl https://ice.pleya.app/logs/<id>`. In die log moet staan: `Selected decoder: spdif_eac3`, `AO: [avfoundation] … spdif-eac3`, `EAC3 config: … JOC=yes`, plus wat `supported output channel layouts` en `audio rendering mode` op tvOS teruggeven. Werkt Atmos daar aantoonbaar, dan gaat het implementatieplan door; blijft het weg terwijl die regels er wél staan, dan ligt het buiten de app.

Het uitgewerkte implementatieplan (arbiter, badge uit de beslissing, `auto` op digitale poorten) staat in `~/.claude/plans/pleya-v2-8-0-211-ios-smooth-frog.md`.

Nieuw erbij op deze build: op een echt toestel met trackpad of muis de zijbalk naderen en meteen een menu-item aanklikken. Dat is de ene helft van de fix die niet met de hand te automatiseren was, want `cliclick` levert geen synthetische hover aan deze app. Kijk daarbij ook of de content in de strook tussen 80 en 220 pixels prettig blijft: die schuift nu weg zodra je hem nadert, en dat is bewust.

## Blockers

- [ ] **DEC-108 (kijklijst, aanvragen, zoeken in de catalogustaal) is niet op een toestel gezien**:
  build 268 draagt `TvWatchlistView`, `TvSeerrRequestsView`, `TvSeerrDiscoverView` en `TvSearchView`,
  simulator-geverifieerd maar `hardware open` op elke regel: CAT10, CAT11, CAT12, CAT13, CAT14,
  CAT15, CAT16 en ROW1p/ROW1q in `docs/tvos-fysieke-correctieronde.md`.
- [ ] **GOLD2**: de golden voor de vertaalde Home-voetregel (`tv_home_production_long_titles.png`)
  staat nog op de oude Engelse tekst. Regenereren kan alleen via `workflow_dispatch` op
  `.github/workflows/goldens.yml`, niet lokaal op macOS.
- [ ] **I18N6**: 64 Engelse strings in `nl.i18n.json` staan nog open, bewaakt door
  `test/i18n/nl_locale_parity_test.dart`'s krimpende baseline.
- [ ] **LIB7**: Bibliotheken naar bronbeheer (mockup 27, DEC-092 goedgekeurd) heeft nog geen
  bouwronde gehad.
- [ ] **PLR6, blokkerend**: Menu sluit het spelerpaneel niet op een echte Apple TV, dwingt de app af
  te sluiten. De Dart-kant is aantoonbaar niet de oorzaak (contracttest groen); verdachte is het
  native drukpad. Vraagt een devicerun met Xcode's console meelezend.
- [x] ~~**Er is geen iOS-build 240 bij App Store Connect**~~ achterhaald: build 268 staat inmiddels
  op alle drie de platforms op TestFlight, ruim voorbij 240.
- [ ] **De client verzwijgt een mislukte schrijving**: `_postJson` in
  `lib/services/pleya_server_client.dart` vangt elke fout af en geeft `null` terug, dus een `POST
  /watch-state` die op een 404, een 5xx of een verbindingsweigering strandt, komt als geslaagd terug
  bij de aanroeper en de kijkpositie verdwijnt zonder spoor. Alleen de timeout-route is bewezen, want
  daar sloeg de deadline van de speler alsnog aan. Raakt elke aanroep van de client, dus een eigen
  ronde met een regressietest voor een snelle 5xx, niet iets voor binnen PS-5.
- [ ] **Het zwarte scherm en de 429-storm zijn niet op een toestel teruggezien**: beide fixes hebben
  testdekking, maar ze kwamen uit een deviceronde en horen daar ook bevestigd te worden. Build 242
  draagt ze; de ronde zelf moet nog.
- [ ] **De terugzetter is niet op hardware gecontroleerd**: de Mutiny-regressie is met `fakeAsync`
  vastgelegd en aantoonbaar rood op de oude code, maar twee Apple-toestellen die hetzelfde item
  openen is de enige manier om te zien dat het gedrag in het echt weg is. Vraagt een build met
  fase C erin.
- [ ] **De ingetrokken schrijfautoriteit is nog dood hout**: `ObservedPlaybackAuthority` wordt
  aangemaakt en gerespecteerd, maar niets trekt hem in tot fase D de serverevents levert. Tot dan
  leunt de bescherming volledig op het wegvallen van de heartbeat en op het onderdrukken van
  herhaalde rapporten.
- [ ] **Een lokale voortgangsactie is niet als bewuste handeling vast te leggen**: de wachtrij in
  `offline_watch_progress` heeft geen veld dat een gebruikersseek van een trackertik onderscheidt,
  dus `getLocalResumeProgress` meldt elk record als passief. Laag 2 van `PlaybackResumeResolver`
  ondersteunt het geval wel, er is alleen nog geen bron die het levert.
- [ ] **De hero-crop fix is niet visueel geverifieerd**: `homeHeroArtGeometry()` en `HomeHeroArtwork` zijn compleet getest (73 tests, inclusief de frame/fade-rects), maar niemand heeft nog een screenshot bekeken op een echt smal scherm om te zien dat de gezichten/compositie nu wél in beeld staan in plaats van gecropt. Build 234 staat sinds 20 augustus op TestFlight voor iOS, dus dat kan nu op een toestel. Zie [DEC-057](docs/DECISIONS.md#dec-057).
- [ ] **De hover-band van de zijbalk is niet met de hand geverifieerd**: `cliclick` levert geen synthetische hover- of scrollevents aan deze app, dus dat de balk uitklapt zodra de cursor binnen 220 pixels komt leunt volledig op de widgettest met een echte pointer-gesture. Wat wél met de hand is gezien: een klik op x=150 in het hero-gebied levert de detailpagina op in plaats van een film, en de Afspelen-pil speelt. Vraagt de nieuwe build op een toestel met muis of trackpad.
- [ ] **`RIGHT OVERFLOWED BY 16 PIXELS` op de tvOS-hero**: de knoppenrij met Resume en View details loopt over. Gezien in de simulator, bestond al vóór het zijbalkwerk en bewust niet in die commit meegenomen. Eigen UI-fix.
- [ ] **De tvOS-select-asymmetrie blijft open als onderzoeksnotitie**: `NavigationRailItem` is de enige plek die op Select activeert, daarna focus verplaatst en `SelectKeyUpSuppressor.suppressSelectUntilKeyUp()` niet wapent, terwijl elf andere plekken dat wel doen. Niet gerepareerd omdat het aantoonbaar niet lekt (beide ontvangers in de content weigeren een losse key-up) en het in de simulator niet te reproduceren was. Drie contracttests leggen het gedrag vast; komt er een nieuwe melding, begin dan bij het focus- en key-eventpad.
- [ ] **De aanvragen-flow is niet tegen de echte server gezien**: titel- en posterverrijking, en of een gekozen kwaliteitsprofiel echt zo in Radarr of Sonarr landt. Alles eromheen is gedekt (aanvraagregel, seizoenen, statuschips, badge, filterbalk, i18n, plus vier tests die de kosten van de verrijking meten), maar de verrijking zelf praat met Overseerr en dat is alleen op een toestel te zien. Build 229 of nieuwer.
- [ ] **Het taalgeheugen bij transcoding is alleen door tests gedekt**: het opzoeken van de taal bij een stream-id en de Plex-mapping zijn getest, de echte wissel op een Apple TV niet. Vraagt build 231, die sinds 19 augustus op TestFlight staat. Let op: met **Ook de taal naar Plex schrijven** uit kan de volgende aflevering niet goed openen zodra Plex de ondertitels inbrandt, want dan is er lokaal geen spoor meer om te kiezen.
- [ ] **`SeerrProvider` heeft geen injecteerbare http-client**: `SeerrClient` accepteert er wel een (de client-tests gebruiken `MockClient`), maar de provider bouwt zijn eigen. Daardoor is de aanvraag-sheet met de server-, profiel- en rootmapkeuze niet met gestubde HTTP te testen. Afgesproken: niet nu refactoren, wel eerst dependency injection bij de volgende substantiële Seerr-uitbreiding.
- [ ] **Twee gaten in het taalgeheugen die los staan van de gemelde bug**: een ondertitelspoor zonder taalcode wordt niet onthouden (`track_manager.dart:450`, raakt losse SRT-bestanden; de audio-tegenhanger op :439 verdedigt hetzelfde gedrag met een reden die voor ondertitels niet opgaat, dus een titel-gebaseerde sleutel is de fix), en de iCloud-synchronisatie vervangt de hele voorkeurenkaart in één keer in plaats van per titel samen te voegen, dus een verouderde snapshot op een tweede Apple-toestel kan nieuwere keuzes overschrijven.
- [ ] **De lange App Store-productbeschrijving en keywords blijven handwerk**: alleen de App Store "What's New"-tekst is nu geautomatiseerd (DEC-058), de vaste marketingcopy op de App Store-pagina bewust niet, want die verandert zelden en per ongeluk overschrijven van bestaande ASO-copy is duurder te herstellen dan handmatig zetten.
- [ ] **Build 234 heeft nog geen "What's New" op de App Store-versie**: `fastlane whats_new build:234` moet nog draaien; `whats_new_show platform:ios` bevestigde dat het veld voor de bewerkbare 2.8.0-versie leeg staat. Zie [DEC-058](docs/DECISIONS.md#dec-058).
- [ ] **229 en 230 staan op TestFlight zonder "What to Test"**: de releasenotes zijn pas na de lane gepubliceerd en het gat liep door tot 231. Beide zijn vervangen door 231, dus bewust niet los nagelopen; hun inhoud staat samengevoegd in de 231-sectie van `docs/RELEASES.md`. De stap zelf zit niet vanzelf in de lane: na een build eerst de sectie publiceren, dan `fastlane notes build:<n>`.
- [ ] **De schaal van 1,85 is niet op een televisie beoordeeld**: de vergelijking tussen 2,00, 1,90 en 1,85 komt van schermafdrukken uit de simulator. Op rijniveau is 1,90 nauwelijks van 1,85 te onderscheiden, dus als 1,85 te ver blijkt is 1,90 de eerstvolgende kandidaat. Vraagt een TestFlight-build.
- [ ] **`MediaQuery.size` en `devicePixelRatio` zijn nooit op echte hardware gelogd**: de 960x540 volgt uit `_AppleTvScale` en is in de simulator gemeten, met dpr 4 op een 4K-toestel. Elk getal in de densityaudit hangt aan die aanname.
- [ ] **De schermsweep voor de schaalwijziging is niet af**: Home, Libraries Aanbevolen en Instellingen hebben een volledige vergelijking over de drie varianten, de rest niet. Het aansturen van de TV-UI met blinde toetsaanslagen liep uit de rails, opende het filterpaneel en dook daarna telkens dieper in detailschermen. Bladeren, media detail, kijklijst, zoeken, de spelerbediening en de sheets moeten op het toestel.
- [ ] **`textTheme.copyWith` vervangt twee stijlen volledig**: `mono_theme.dart:129-136` zet `displayLarge` en `titleMedium` met `copyWith`, wat de stijl vervángt in plaats van aanvult, dus die twee verliezen hun `fontSize` en `height` uit `Typography.englishLike2021` en vallen terug op de omringende `DefaultTextStyle`. Losse opruiming, bewust niet tijdens de densityronde gedaan omdat typografie dan tegelijk met de schaal verandert.
- [ ] **De NEW-badge leest de verkeerde bron**: `lib/widgets/new_content_badge.dart:36` bepaalt het label voor films en afleveringen met `(item.viewCount ?? 0) == 0`, dus een titel die half bekeken is maar nooit uitgekeken toont "NEW". De juiste bron is de afgeleide kijkstatus. Gevonden tijdens het Pleya Server-onderzoek en daar bewust niet gerepareerd, want dat spoor was document-only.
- [ ] **Twee tests falen op de Linux-runner en niet lokaal op macOS**: `side_navigation_rail_test.dart: Apple TV D-pad focus skips hidden downloads item` (verwacht `NavigationTabId.settings`, krijgt `null`) en `pleya_share_pair_any_test.dart: pairAny pairs via a later candidate when the first IP is dead`. Aantoonbaar niet van het dependency-werk: de controle-run op `main` van vóór die branch geeft exact dezelfde twee (branch [32031692723](https://github.com/michelknoop21/pleya/actions/runs/32031692723), controle op main [32032784299](https://github.com/michelknoop21/pleya/actions/runs/32032784299)). Ze zijn nooit eerder gezien omdat GitHub Actions op deze repo nog nooit had gedraaid; `origin` is een Gitea-instance. Bewust niet gerepareerd in de dependency-ronde.
- [ ] **`softprops/action-gh-release@v3` is niet in een echte run bewezen**: `build.yml` leidt `tag_name` af uit een tag-ref, en een `workflow_dispatch` op een branch heeft die niet, dus de stap faalt met `Missing tag_name parameter` voordat de actie iets doet. Dat is een eigenschap van het dispatchen, niet van de versiebump. Alle andere bijgewerkte actions zijn wél groen gedraaid, inclusief de artefact-heenweg `upload-artifact@v7` naar `download-artifact@v8` (Build-run [32031695034](https://github.com/michelknoop21/pleya/actions/runs/32031695034), alleen Linux). Er is daardoor ook geen draft release aangemaakt om op te ruimen.
- [x] ~~**Kijklijst op een toestel**~~ achterhaald: dit betrof de oude, niet-TV-catalogustaal
  implementatie. De kijklijst is 7 september herbouwd als `TvWatchlistView` (DEC-108, mockup 34);
  de hardwareverificatie staat nu onder de DEC-108-blocker hierboven.

- [ ] **`textTheme.copyWith` vervangt vier stijlen volledig**: `mono_theme.dart:149-156` zet `displayLarge`, `titleMedium`, `bodyMedium` en `bodySmall` met een kale `TextStyle` in `copyWith`, wat de stijl vervángt in plaats van aanvult. Alle vier verliezen `fontSize` en `height` uit `Typography.englishLike2021`; `displayLarge` en `titleMedium` verliezen daarbij ook de kleur uit `.apply()`. Oplossing per stijl: `Typography.englishLike2021.<stijl>.copyWith(...)`. Losse opruiming, bewust niet tijdens de densityronde gedaan omdat typografie dan tegelijk met de schaal verandert.
- [x] ~~**Twee tests falen op de Linux-runner en niet lokaal op macOS**~~ opgelost 2026-08-18 in `c00ab9d`. De railtest drukte drie keer omlaag terwijl er met Downloads verborgen op Apple TV maar drie items staan; op Windows en Linux zet `_showFullscreenToggle` er een vierde achter Settings, dus de focus schoof daarheen en Enter bereikte `onDestinationSelected` nooit. Twee stappen is het juiste aantal en bewijst pas echt dat Downloads is overgeslagen. De dode host in de share-test was `127.0.0.2`, wat Linux gewoon beantwoordt; nu `192.0.2.1` uit TEST-NET-1. Blijft staan als voetnoot: `_showFullscreenToggle` leest `dart:io Platform` rechtstreeks (`side_navigation_rail.dart`) en is voor een test niet te overrulen, dus een volgende test die stappen telt voorbij Instellingen loopt opnieuw per platform uiteen.
- [ ] **`softprops/action-gh-release@v3` is nog niet in een echte run bewezen**: de oorzaak is weg. De stap kreeg helemaal geen `tag_name` mee en leunde op een tag-ref, die een `workflow_dispatch` op een branch niet heeft, dus hij faalde met `Missing tag_name parameter` voordat de actie iets deed. Sinds 19 augustus staat er een expliciete `tag_name` uit de pubspec-versie die dezelfde stap al leest, dezelfde waarde waar de appcast-enclosures naar wijzen. Een groene run heeft dat nog niet bevestigd. Dat is een eigenschap van het dispatchen, niet van de versiebump. Alle andere bijgewerkte actions zijn wél groen gedraaid, inclusief de artefact-heenweg `upload-artifact@v7` naar `download-artifact@v8` (Build-run [32031695034](https://github.com/michelknoop21/pleya/actions/runs/32031695034), alleen Linux). Er is daardoor ook geen draft release aangemaakt om op te ruimen.
- [x] ~~**Kijklijst op een toestel**~~ achterhaald, zelfde reden als hierboven.
- [ ] **De scope van `favoriteChannels` is niet gemeten**: dit Plex-account heeft geen provider met het `livetv`-protocol, dus er bestaat geen geldige `source` en een synthetische regel wordt geweigerd met 400. Of die lijst per account of per Home-gebruiker is, blijft daarmee open. De proef die het beslist: een account met een echte tuner, favoriet zetten als gebruiker A, teruglezen als B. Het meetscript kan dat al zodra er een tuner is. Geen blocker voor de gedichte credentialgrens, wel voor de vraag of de gekozen profielscope semantisch klopt met wat Plex opslaat.
- [ ] **Live TV-favorieten zijn niet te verifiëren zonder tuner**: dezelfde reden. Bewuste achteruitgang die daarbij hoort: een Home-gebruiker van wie de binding nog loopt ziet geen favorieten, waar de servertoken vandaag wél een antwoord gaf. Zie [DEC-021](docs/DECISIONS.md#dec-021).
- [ ] **Regressieronde op de fysieke Apple TV**: de vijf fixes van 14 augustus zitten inmiddels in tvOS build 219 en zijn unit- en widget-gedekt, maar de Siri Remote is niet te simuleren. Het toetsenbord is los bevestigd (zie hierboven); de skip-knoppen, autoplay en het scrubben nog niet.
- [ ] **Autoplay-vlaggen na een overgenomen herlaadpoging zijn niet door een test gedekt**: de opruiming zit in een `finally` in `_reloadMediaInPlace`, maar die logica leeft in een private extensie op de schermstaat en testen vraagt een volledig spelerharnas. Bewust overgeslagen; de dekking leunt hier op de deviceronde.
- [ ] **Scrubben: hervatten wacht niet op de seek**: bij bevestigen volgt `player.play()` direct op `onSeekEnd`, want die geeft geen future terug. Op mpv landen de commando's in volgorde, maar of er een frame op de oude positie doorschemert is alleen op een toestel te zien.
- [x] ~~**Log-upload werkte niet**~~ opgelost 2026-08-14. Niet de host: de client las de statuscode nooit en verstuurde tot 5 MB terwijl de relay 1 MB accepteert. Zie de CHANGELOG-entry van 14 augustus.
- [x] ~~**macOS-builds bereikten geen tester sinds 196**~~ opgelost 2026-08-14, zie [DEC-018](docs/DECISIONS.md#dec-018).
- [ ] **App Review-antwoord nog niet verstuurd en 2.8.0 nog niet opnieuw ingediend**: de tekst staat klaar in `docs/app-review-reply-2026-08.md`. Alles eromheen is af: build 220 hangt aan alle drie de versies, de reviewnotities waarschuwen tegen "Sign in with Plex", en de demoserver is vandaag nagemeten. Verstuur de reply samen met de herindiening, niet los, anders blijft er niets veranderd voor de reviewer.
- [ ] **Toestelverificatie van de twee fixes van 10 augustus**: iPad (Jellyfin-uitweg tijdens het pollen) en macOS (koude start van het profielscherm). Beide zitten in build 220, de build die nu ook aan de reviewversies hangt; tot die check is de fix alleen door tests gedekt.
- [ ] **Welke van de vier profielbronnen stilvalt op macOS is nog onbewezen**: de nieuwe `profiles_view`-logregel moet het bij de eerstvolgende koude start noemen. Verdachte: `ConnectionRegistry.watchConnections()`.
- [ ] **Apple TV-meting**: geen enkele log komt van het toestel zelf, dus stap 4 van het audioplan (`auto` weer laten bitstreamen) staat geblokkeerd op bewijs.
- [x] ~~**Pleya Share tegen de productierelay**~~: gemeten op 2026-10-11. Rooms en object-payloads werken, maar de relay sluit de socket met code 1009 boven 64 KiB per bericht en een dataframe is ongeveer 116.000 tekens, dus video past er niet door. De relay staat voor Pleya Share uit, zie [PLEYA_SHARE](docs/PLEYA_SHARE.md#internetrelay-staat-uit).
- [ ] **Pleya Share op hardware**: iPhone als hotspot en host, iPad als guest, vergrendelde host, twee streams, datateller. Zie [PLEYA_SHARE](docs/PLEYA_SHARE.md#open-hardware).
- [ ] **OAuth redirect-URI's**: `OAUTH_BASE_URL` staat op `ice.pleya.app`, dus MyAnimeList en AniList moeten `https://ice.pleya.app/auth/<service>/callback` geregistreerd hebben voordat tracker-koppelen werkt.
- [x] ~~**ice.pleya.app** bestond niet~~, opgelost 2026-08-10. Draait op de NAS achter een Cloudflare Tunnel; `/health` en de volledige log-upload-route publiek geverifieerd.
- [ ] **Wi-Fi Aware iOS**: alleen compile-bewezen (Xcode 26.3/SDK 26.2); echte verbinding vereist iPhone 12+ op iOS 26.
- [ ] **32 schermafbeeldingen voor de handleiding**: eigen contentronde, niet mengen met nieuwe documentatiefuncties. De techniek eromheen staat klaar: `docs/manual/SCREENSHOTS.md` heeft per schot het bestand, het scherm, het toestel en wat erop moet, de paden liggen vast op `/docs-media/<naam>.png`, en een ontbrekend bestand tekent een plaatshouder in plaats van een kapotte afbeelding. Klaar is: alle 32 in `website/static/docs-media/` en geen plaatshouder meer op `/docs`. Voorgestelde eerste helft: de vijftien schoten van de acht meestbezochte hoofdstukken. Vraagt een ingelogd toestel per vormfactor en alleen Blender-content in beeld, dezelfde grens als bij de ASC-screenshots.
- [x] ~~**`ScrollReveal` kan content onzichtbaar laten op de landingspage**~~ opgelost 2026-08-17. De observer is eruit; `.scroll-reveal` draait nu dezelfde CSS-only `fade-in-up` als de hoofdstukindex op `/docs`, met `animation-delay` voor de stagger en `animation: none` onder `prefers-reduced-motion`. Twee correcties op de melding hieronder. De blanco pagina in het schot van 1440×3000 was misleidend: de hero vult `100vh`, dus bij die vensterhoogte begint `Screenshots` op y=3120 en valt de rest simpelweg buiten de capture. En met JavaScript aan vuurde de observer wél, 28 van de 37 wrappers kwamen op `opacity: 1` na langzaam doorscrollen. Wat er echt stuk was, blijft twee dingen. Zonder JavaScript bleef 37 van de 37 permanent op `opacity: 0`, met volle hoogte aan lege ruimte, want de gebouwde HTML draagt de inline `opacity: 0`. En de negen telefoons die horizontaal buiten de schermenrail staan werden nooit zichtbaar, ook niet met JavaScript, omdat ze nooit in beeld komen zonder de rail zelf te schuiven. Bewijs: paginahoogte gelijk voor en na (5155 px bij 1440, 5936 px bij 390), en een pixeldiff van de volledige pagina met JavaScript aan verschilt op 0,03% van de pixels, allemaal in de band van de pulserende hero-gloed. `animation-timeline: view()` bewust niet gekozen: dat hangt de voortgang weer aan de scrollpositie en laat een fullpage-capture onder de vouw opnieuw leeg.

## Toolchain-valkuil

Na een Xcode-update faalt **élke** build (ook fastlane) tot Xcode één keer handmatig is gestart, want de systeemcomponenten in `/Library/Developer/PrivateFrameworks/` blijven anders achter bij Xcode.app. `xcodebuild -runFirstLaunch` lost het niet op. Check: `pkgutil --pkg-info com.apple.pkg.XcodeSystemResources` moet dezelfde versie tonen als `xcodebuild -version`. Zie [DEC-010](docs/DECISIONS.md#dec-010).

## Openstaand plan

Near-realtime sync van kijkvoortgang tussen apparaten: WebSocket-push van Plex/Jellyfin naar de bestaande `WatchStateNotifier` plus directe voortgangsrapportage bij seek. Richting goedgekeurd, nog niet gestart. Plan: `~/.claude/plans/is-er-een-manier-snoopy-snowglobe.md`.

## Quick start

```bash
cd /Volumes/SSD/Projects/PlexFlixNetwork/plezy-main
flutter test test/services/audio_output_decision_test.dart test/services/audio_output_coordinator_test.dart
scripts/ci_checks.sh                                           # volledige CI-gate
scripts/testflight_release.sh tvos_beta                        # TestFlight-upload (~10 min)
server/deploy-nas.sh                                           # relay naar de NAS
```

Log van de Apple TV rechtstreeks binnenhalen zonder de relay (het toestel is al gekoppeld):

```bash
xcrun devicectl device process launch --console --terminate-existing \
  --device AppleTV nl.michelknoop.pleya 2>&1 | tee /tmp/atv.log
```

## Recente sessies

### 2026-09-03
_Hersteld uit `d4af0122`, weggevallen in merge `0b9699ec`. De DEC-nummers hierin zijn die van vóór de hernummering van 20 september; de tabel onderaan `docs/DECISIONS.md` geeft de huidige._

PS-9 afgemaakt op alle drie de open stappen. De implementatievolgorde waar DEC-099, DEC-104 en
DEC-105 naar verwijzen als "hoofdstuk 8" stond in geen enkel bestand; hij is uit commit-onderwerpen en
codecommentaar gereconstrueerd en staat nu bij de PS-9-fasetabel in het architectuurdocument.

Stap 4 bracht de vijf endpoints onder `/users` (DEC-100) en een inlogpad dat elke rij in `users`
verifieert in plaats van alleen `auth_owner`; zonder dat tweede stuk kon een tweede gebruiker wel
bestaan maar niet binnenkomen. Stap 6 bracht het intrekkingsregister uit DEC-099, een `copyRange` die
per blok van 64 KiB kijkt of zijn sessie nog leeft, `GET`/`DELETE /sessions` en `POST /auth/logout`.
De clientkant kreeg `ProfileKind.pleyaServer` met een resolver die weigert in plaats van naar een
ander token terug te vallen, en stuurt `device_id`/`device_name` mee zodra de server zegt dat hij ze
kent.

Bewijs: de Go-suite is groen zonder overgeslagen tests, `verify-protocol.sh` valideert 34 antwoorden
tegen `openapi.yaml`, `verify-local.sh` doet 78 controles waaronder een tweede gebruiker die één
bibliotheek ziet en na intrekking meteen buiten staat, `ci_checks.sh` is volledig groen en
`flutter test` telt 4782 geslaagd. De gemeten revocatielatentie tegen een lopende stream was 446 ms.

### 2026-09-07
- Bevindingsronde op verzoek van Michel (bij elke series-rij van rij 1 naar rij 2 navigeren en
  terug): leverde CAT10 (focusring afgeknipt na scroll, `57b6e611`), CAT11 (aanvraag/zoek-kaarten
  te groot, geen bug maar een ontwerpvraag), ROW1p (focusindicator blijft op een oude node hangen na
  een keyless lijstherschikking, `87e5c7c9`) en ROW1r (rijenlijst lijkt onder de paneelrand door te
  lopen, `NOT REPRODUCED`, ontwerpvraag) op.
- Mockup 34 (kijklijst), 35 (aanvragen) en 36 (zoeken) voorgedragen in
  `docs/assets/tvos-unified/mockups-2026-09-07/` en dezelfde dag goedgekeurd als DEC-108
  (`docs/tvos-redesign-34-36-approved.md`). Bij Alle aanvragen gekozen voor het raster (C1).
- Gebouwd in drie stappen: `TvWatchlistView` (`81db408d`), `TvSeerrRequestsView` +
  `TvSeerrDiscoverView` (`110ee763`), `TvSearchView` (`30aae55b`). Onderweg CAT12 (rail sluiten op
  een lege pagina laat de focus nergens staan), CAT13 (gepushte catalogustaalpagina komt zonder
  gefocust item op) en CAT14 (lege catalogus op Alle films/series had niets om op te staan) gevonden
  en gesloten, en `be482a24` haalde de catalogustegel en het catalogusraster los van de unified
  catalog zodat de nieuwe schermen ze konden hergebruiken.
- ROW1q gesloten (`06c7148a`): het Home-aanpaspaneel bleek voor 55 zichtbare sleutels Engels te
  tonen op een Nederlandstalige app, gevonden met een volledige sleutelvergelijking tussen `en` en
  `nl` (119 gaten in totaal). De overige 64 staan als I18N6 met een baseline-test die alleen mag
  krimpen (`test/i18n/nl_locale_parity_test.dart`). GOLD2 (de golden voor de vertaalde voetregel)
  staat open en wacht op een `workflow_dispatch`-run.
- Een onafhankelijke Codex-challenge over de hele DEC-108-diff (`ab2b6d7a..HEAD`) vond acht
  bevindingen in de gedeelde primitives, waaronder losgekoppelde `FocusNode`'s in
  `TvCatalogCardRail` die na virtualisatie nog `canRequestFocus: true` gaven. Alle acht gesloten
  dezelfde sessie als CAT16 (`2fbf3ac6`).
- Build 268 naar TestFlight, releasenotes bijgewerkt. `flutter analyze` en de gerichte tests groen
  op elke stap; geen enkele regel uit deze ronde heeft nog een hardwarebevestiging.

### 2026-09-01
- Integratie-gereedheidsaudit van `feat/pleyaserver` (read-only, geen schrijfacties): de vijf lokale
  ongepushte commits stuk voor stuk gekarakteriseerd, [DEC-118](docs/DECISIONS.md#dec-118-het-openstaande-hardwarecriterium-van-ps-5-blokkeert-ps-9-niet)
  volledig gelezen, en PS-9 starten terwijl PS-5's AC4 openstond bevestigd als geen roadmapschending
  (alle vier voorwaarden van DEC-118 onafhankelijk geverifieerd). Verdict B: eerst DEC-118's
  hardwareronde, dan pas mergen, want DEC-118's eigen triggerclausule noemt "een merge van
  `feat/pleyaserver` naar `main`" letterlijk als een van de drie momenten waarop die ronde uiterlijk
  moet zijn gedraaid.
- Hardwareronde gestart: `feat/pleyaserver`'s huidige bron gebouwd als macOS-releasebuild en lokaal
  gestart (254,6MB), en apart gebouwd, geïnstalleerd en gelanceerd op de echte, gepairde Apple TV 4K
  (3e generatie) via `xcodebuild` + `xcrun devicectl` (het toestel bleek al bereikbaar, geen
  simulator of TestFlight-omweg nodig). Testtitels en de fysieke playbackbeoordeling, inclusief de
  TrueHD/Dolby-check via een echte AVR, wachten op Michel.
_Hersteld uit `d4af0122`, weggevallen in merge `0b9699ec`. De DEC-nummers hierin zijn die van vóór de hernummering van 20 september; de tabel onderaan `docs/DECISIONS.md` geeft de huidige._


### 2026-09-01
- DEC-118's PS-5-hardwareronde gestart, vanuit een integratie-gereedheidsaudit die op `main`'s
  `STATUS.md`/`docs/CHANGELOG.md` staat (deze branch was zelf niet het onderwerp van schrijfacties
  tijdens de audit). macOS-releasebuild lokaal gestart; tvOS-build gebouwd, geïnstalleerd en
  gelanceerd op de echte, al bereikbare Apple TV via `xcodebuild -destination
  'platform=tvOS,id=1528384F-B1C1-5688-BA78-15EE0C57F788'` + `xcrun devicectl device install/launch`.
  Testtitels en de fysieke playbackbeoordeling (inclusief de TrueHD/Dolby/AVR-check) staan nog open.

### 2026-08-31
- Pleya Verify Core 1.0 formeel gesloten: [DEC-068](docs/DECISIONS.md#dec-068) (vijf hardening-fixes
  plus hosted CI-bewijs op run `33391955462`) en [DEC-067](docs/DECISIONS.md#dec-067)
  (documentatielaag: `docs/architecture/pleya-verify.md`, `docs/testing/pleya-verify-for-agents.md`,
  `pleya_verify/README.md`, agentregel in `CLAUDE.md`/`AGENTS.md`/`CONTRIBUTING.md`).
- `feat/testplane` (53 vóór, 13 áchter `main`, gedivergeerd) samengevoegd met een gewone merge, geen
  rebase, om bestaande DEC- en CI-runverwijzingen navolgbaar te houden. Alleen `docs/RELEASES.md` en
  één sessielog botsten; beide inhoudelijk samengevoegd. Volledige gate erna groen: `flutter analyze`,
  4826 Flutter-tests, 317 `pleya_verify`-subpackage-tests, alle zeven scenario's, lege codegen-diff.
- Gemerged naar `main` en gepusht naar `origin` (gitea) én `github`, SHA-parity bevestigd op `183d694`
  na een kleine correctie: een lokale sessielog-entry dreigde verloren te gaan doordat de eerste
  `git push` de pre-push-hook's automatische `RELEASES.md`-commit niet meer meenam (opzettelijk
  hook-gedrag, tweede push loste het op).

### 2026-08-22
- Twee fixes uit de PS-4-deviceronde gecommit (`d5d1fcd`, `19a7701`) plus de bijgewerkte bevindingenlijst (`d5addfb`). Het afsluitpad van de speler wacht niet meer op de kijkstatusschrijving, de tracker begrenst die op vijf seconden en zet weg wat niet landt; de log-upload houdt een 429-venster vast en leest ook de datumvorm van `Retry-After`.
- `main` erin gemerged (`50966a2`). Alleen `playback_progress_tracker_test.dart` botste, twee keer aanbouw aan het eind van hetzelfde bestand, dus beide groepen staan er nu naast elkaar. Bewijs op de samengevoegde boom: `ci_checks.sh` volledig groen, 4617 tests geslaagd en 1 overgeslagen.
- `origin/main` bleek al op de oude tip van deze branch te staan, dus de push was een fast-forward (`673d298..cf39291`). De lokale `main`-ref loopt achter en heeft een tweede sessie met ongecommit werk eroverheen staan.
- `/update-docs` gedraaid: build 240 afgesloten tot een versiekop met het anker op de bump-commit, `settings-reference.md` en `the-home-screen.md` bijgewerkt, site gebouwd, op 390, 1024 en 1440 bekeken en live gezet op pleya.app. tvOS en macOS dragen de nieuwe notes; er is geen iOS-build 240 om ze op te zetten.
- Structurele oorzaak gevonden achter drie eerdere reverts: de Engelse notes stonden in het gegenereerde blok van `docs/RELEASES.md`, dat het script bij elke run overschrijft en dat de site wegknipt. Ze staan nu eronder, en `gen_release_notes.sh --check` geeft exit 0.

### 2026-08-20
- De home-hero croppte op een smalle telefoon de zijkanten van het gekozen artwork weg, want de server-aanvraag volgde de containerratio in plaats van de bronratio. `homeHeroArtGeometry()` (`lib/utils/home_hero_layout.dart`) koppelt de framehoogte nu los van `heroHeight` en laat de aanvraag altijd de ratio van de bron (vierkant of 16:9) volgen; de artworklaag verhuisde naar `HomeHeroArtwork` (`lib/widgets/home_hero_artwork.dart`). Zie [DEC-057](docs/DECISIONS.md#dec-057).
- Onderweg ook het vaste 400×120-herologo responsive gemaakt op telefoon (`homeHeroLogoConstraints()`).
- Een onafhankelijke `/code-review` op de diff ving een echte bug: de fade-gradient onder het frame stond op de onderkant van de hele hero in plaats van op de onderkant van het (kortere) frame. Gefixt, met een regressietest die de fade-rect tegen de frame-rect toetst.
- 73 gerichte tests groen, `flutter analyze` en `scripts/ci_checks.sh` schoon voor de geraakte bestanden. Gecommit als `40d9608` op `main`. Nog open: visuele verificatie op een echt smal scherm.

### 2026-08-19
- **Vier integriteitsgebreken uit de PS-2-servercode zitten er nu in**, van `fix/ps2-integriteit` fast-forward op `feat/pleyaserver` (`b0283fc`, `340e61c`). Een externe review vond ze en geen ervan werd door een test gedekt. Een root die halverwege een onleesbare map tegenkwam ruimde de rest van de bibliotheek op; een bestand dat vervangen werd door iets onanalyseerbaars bleef de versie, de duur en de sporen van de vorige inhoud serveren; een ondertitel die naar een andere film verhuisde bleef aan de oude hangen; en een cursor met een verkeerd getypeerde sleutel gaf 500 op invoer van de client in plaats van 400.
- Alle vier hebben een regressietest, en de drie randgevallen die de eindreview nog open zag zijn er los bij getest: een verplaatste sidecar die op zijn nieuwe plek geen eigenaar vindt, een gestapelde versie waarvan één deel onanalyseerbaar wordt, en de vraag of het cursorvangnet niets anders maskeert. Acht tests in totaal, alle acht eerst zien falen.
- [DEC-047](docs/DECISIONS.md#dec-047-een-mislukte-analyse-laat-de-versie-los) is geaccepteerd: een mislukte analyse laat de versie, de duur en de sporen los. Probe-backoff hoort er bewust niet bij en staat als vervolgpunt in hoofdstuk 24.3 van de architectuur.
- Bewijs: 23 tests in `internal/scanner` en `internal/catalog` zonder één overgeslagen test, `go test ./...` en `go vet ./...` schoon, en `verify-local.sh` op 62 geslaagd en 0 gefaald. Het protocol is niet aangeraakt; `docs/pleya-protocol/` staat ongewijzigd tegenover de basis van vóór de integratie.
- G11 (edities) getoetst na een voorstel om er een aparte roadmap deviation voor te maken. Dat voorstel is niet nodig: `docs/pleya-server-ps1-scope-deviation.md` gaf G11 op 18 augustus al aan PS-2, begrensd tot de `{edition-...}`-conventie, en de implementatie blijft binnen die grens.
- Bewijs: `0002_catalog.sql:97` draagt de kolom, `nameparse.go:38` leest de marker, `scanner.go:562` en `:631` geven hem door aan `ResolveVersion`. `TestParseMovie` en `TestMultipleVersionsAndEditions` slagen, die laatste tegen een echte Postgres met ffprobe. Protocolimpact is nul: `edition` staat al in het bevroren `openapi.yaml` en in de fixtures.
- Besluit: de matrix blijft ongewijzigd tot PS-2 sluit, want onderhoudsregel 1 verspringt de status bij het afsluiten van een fase en PS-2 loopt nog. Geen bestand gewijzigd, geen commit.
- `docs/CHANGELOG.md` liep tot 3 juli terug en stond op 740 regels. Alles van vóór 10 augustus staat nu in [docs/archive/CHANGELOG-tot-2026-08-06.md](docs/archive/CHANGELOG-tot-2026-08-06.md); het hoofdbestand houdt 569 regels over.

De sessies van 18 en 19 augustus staan in
[docs/archive/CHANGELOG-2026-08-07-tot-19.md](docs/archive/CHANGELOG-2026-08-07-tot-19.md).
