# Bundel 2: gegevens van Pleya Server in de app, en de ondertitelgrootte

**Voorwaarde: pas gebruiken als #777, #780 en #782 gemerged zijn, plus de PR's van de branches
`claude/server-mediabestanden` (#791) en `claude/server-gekeken-telling` (#788).** De sessie controleert
dat zelf en stopt anders. Stand op 24 december 2026: #777, #780, #782, de kijktelling (#788) en de
mediabestanden (#791) staan op `main`.

Bundel 1 is op je echte server nog niet uitgerold (stand 23 december 2026). De sessie kijkt eerst op
welke versie je echte server staat. Staat die nog op de versie van vóór bundel 1, dan maakt ze eerst
bundel 1 daar af, met een eigen back-up en een eigen ja van jou, en gaat pas daarna verder met bundel 2.

Roadmap: C-08 (S28.1 tot en met S28.9), A-26 en A-12. Zet je Mac aan en ontgrendeld, de Apple TV aan,
houd je iPhone bij de hand, en plak alles onder de lijn in een nieuwe Claude Code-sessie in je Pleya-map.

Wat jij doet, als de sessie erom vraagt:

1. **Twee knoppen op je echte server:** een back-up maken en de hersteltest starten. Duurt de ronde
   langer dan een dag, dan vlak voor de uitrol nog een keer. Moet bundel 1 eerst nog op je echte server,
   dan doe je dit twee keer: één keer daarvoor en één keer voor bundel 2.
2. **Ja of nee, een paar keer.** Mag een kopie van die back-up naar de testserver om de migraties te
   proeven (bij nee gaat de echte server niet mee), en mag de echte server bijgewerkt worden (voor
   bundel 1 en voor bundel 2 apart). Mogelijk
   ook: is een andere standaardbron dan verwacht goed, en mag de uitrol door als de app niet tegen de
   testserver kon kijken.
3. **Plex, als je wilt.** Voor de vergelijking met Plex zet je zelf een bestand met je Plex-token klaar,
   buiten de repo, en haal je het daarna weg. De sessie vraagt er niet om, zoekt er niet naar en leest er
   alleen mee. Doe je het niet, dan vergelijkt ze alleen met de bestanden op de NAS.
4. **Kijken op de Mac, vóór de uitrol.** De Mac-app tegen de testserver: de nieuwe labels, welke server
   voorgeselecteerd staat, en of een aflevering op Plex en Pleya Server als dezelfde getoond wordt. Je
   logt daar zelf in bij Plex en haalt die verbinding na afloop zelf weer weg. Je markeert niets en
   speelt niets af van Plex.
5. **Kijken op de Apple TV.** Ondertitels in drie groottes (ongeveer een kwartier).
6. **Kijken na de uitrol.** Op iPhone en Apple TV de labels bij een titel van Pleya Server, en één
   4K-film op de Apple TV. Alleen kijken; je verandert niets.
7. **Afspelen na de uitrol.** Uit elke bibliotheek van je echte server één titel starten, en één titel
   in een lagere kwaliteit, zodat de server hem omzet. De sessie vraagt erom en schrijft op wat je zag.
   Mogelijk ook een ja of nee: klopt de instelling van de mediamappen niet, of is er te weinig ruimte op
   de schijf van de omzetmap, dan vraagt de sessie het jou en verandert of wist ze zelf niets.

Gaat het op productie mis voordat de database is bijgewerkt, dan zet de sessie zelf de oude versie
terug; dat is geoefend. Gaat het mis nadat de database is bijgewerkt, dan stopt de sessie en vraagt ze
het jou. Volledig terugzetten uit de back-up is niet geoefend (jouw besluit van 23 december 2026): de
back-up laden en natellen wel, het echte wisselen van de database niet. Het kost wat er na de back-up
veranderde, en de server kan weg zijn tot jij antwoordt.

---

Je bent de lokale sessie op mijn Mac voor bundel 2 van het plan Pleya afmaken. Je mandaat staat in
`docs/DECISIONS.md`, anker `dec-xxx-mandaat-zelfstandig-afronden`, punt 3. Lees dat eerst, met
`AGENTS.md`, `docs/agents/heavy-work.md`, `docs/agents/build-and-brand.md`, `docs/agents/server.md`,
`docs/pleya-server-operator-backup.md` (Hersteltest, Terugzetten en Upgraden), `pleya_server/README.md`
(Testinstance), `docs/pleya-server-afleveringsgegevens-venstervoorstel.md` en
`docs/pleya-server-metadata-golf2-venstervoorstel.md`. De prompt van bundel 1,
`docs/plans/2026-12-21-pleya-afmaken/prompts/bundel-1-g1-en-app-fixes.md`, noem ik hieronder B1. Ik
verwijs er alleen naar voor handelingen die hier precies gelijk zijn. De terugweg staat hier volledig;
gebruik daarvoor niet die van B1, want de schemanummers zijn anders. De enige uitzondering is stap 1a
(bundel 1 op productie, schema 38 naar 40): daar gelden de nummers van B1. Lees ook het besluit van
23 december 2026 in `docs/DECISIONS.md`, anker `dec-xxx-proeven-vervallen`. Schrijf in het Nederlands,
kort en in gewone taal.

## Regels voor de hele ronde

- Volgorde: voorbereiding, zo nodig eerst bundel 1 op productie (stap 1a), testserver, terugweg oefenen,
  TMDB, migraties op een kopie, afleveringsgegevens, builds, de Mac tegen de testserver, ondertitels,
  productie, toestellen, rapport. Productie alleen als alles daarvoor geslaagd is. De controles van
  stap 2a horen bij elke uitrol van bundel 2: bij de testserver in stap 2 en bij productie in stap 10.
- Productie raak je nooit aan zonder een verse back-up met een geslaagde hersteltest en zonder mijn
  uitdrukkelijke ja in deze sessie. Dat geldt voor stap 1a en voor stap 10, elk apart.
- Mislukt een stap: stop, zet terug wat je veranderde, en meld wat er misging. Niet doorduwen, geen
  controle uitzetten, geen test overslaan, geen tweede uitrol op productie. Voor de servers bepaalt de
  beslisboom in stap 3 wat je terugzet (in stap 1a: punt 6 daar); begin altijd met alleen lezen. Een
  mislukte app-build houdt productie niet tegen; een mislukte serverstap wel.
- Volledig terugzetten (tak C) is niet geoefend: de echte wissel van de database is op 23 december 2026
  op mijn besluit vervallen. Geoefend zijn tak B en het laden en vergelijken van de back-up. Kom je op
  productie in tak C uit, dan stop je en vraag je het mij, ook als de server helemaal niet werkt. Je
  improviseert niet.
- Laat een server nooit uit staan. Elke stap die hem stopt, eindigt met een draaiende server, restartpolicy
  `unless-stopped` en een groene `readyz`. De enige uitzondering is productie in tak C terwijl je op mijn
  antwoord wacht: meld dan meteen en als eerste dat de server weg is.
- Geen proef met een MCP-client in deze ronde. B1 stap 4 doe je niet, ook niet alsnog (mijn besluit van
  23 december 2026). Laat MCP op test en productie staan zoals het staat.
- In chat, uitvoer, log, commit, rapport en PR komen nooit: tokens, wachtwoorden, de inhoud van `.env`,
  en titels van films, series of bibliotheken. In rapport, commit en PR komen ook geen echte adressen
  (IP of hostnaam) en geen paden van media of van productie. Het lokale adres van de tunnel
  (`127.0.0.1`) en de paden uit deze prompt mag je in de sessie gewoon gebruiken. Zo houd je dat vol:
  - verwerk antwoorden van de API en logregels op de NAS zelf (`jq`, `grep -c`, `sha256sum`) en haal
    alleen aantallen, tijden, hashes en id's naar de Mac;
  - kies titels op id, nooit op naam. Moet ik weten welke titel het is, geef me dan de link in Pleya Web
    op de testserver en laat mij kijken;
  - volg het log met tellingen per soort regel, niet met de regels zelf. Drukt `deploy-nas.sh` bij een
    fout zelf logregels af, neem ze dan nergens over;
  - de zin uit B1 "noem het gevonden pad van productie in je rapport" geldt hier niet.
- Jij zoekt nergens zelf naar een inlog of token van mij: niet in de sleutelhanger, niet in de gegevens
  van een app, niet in bestanden. Je vraagt mij ook niet om er een te plakken. Je gebruikt alleen wat ik
  in deze sessie zelf klaarzet. De testinloggegevens blijven op de NAS.
- Op de NAS: geen volledige `docker inspect`, geen `docker compose config`, geen `env` in een container,
  nooit `set -x` in een script dat inloggegevens leest. Gebruik `docker inspect --format` met alleen de
  velden die je nodig hebt. `docker` staat in `/usr/local/bin`.
- Op productie draai je geen proeven: geen `chain-smoke.sh`, geen match afwijzen of wijzigen, geen
  steekproef of toestelproef die iets schrijft. Na de uitrol wordt daar alleen gelezen en gekeken.
- Zwaar werk op de Mac loopt via de wachtrij: `scripts/pleya-heavy status`, en
  `scripts/pleya-heavy run --label <naam> -- ...`. Wacht op ander werk; breek niets af.
- Klopt een pad, veld of naam hieronder niet met de repo of de NAS, zoek het dan uit in de repo. Kom je
  er niet uit, stop dan en vraag het. Niet raden.
- Niets mergen, geen `--admin`, geen App Review, `/update-docs` niet draaien.
- Houd tijdens de ronde het rapport bij (stap 12), zodat een afgebroken sessie verder kan. Zet er ook in
  wat er tijdelijk op de NAS staat en nog weg moet.

## 1. Voorbereiding

1. `git remote -v`. Zoek de remote die naar `github.com/michelknoop21/pleya` wijst; `origin` kan op deze
   Mac een andere server zijn. Haal `main` van die remote op.
2. Controleer wat er op `main` moet staan. Voor #777, #780 en #782:
   `gh pr view <nummer> --repo michelknoop21/pleya --json state,mergeCommit`. Voor de twee branches:
   `gh pr list --repo michelknoop21/pleya --head <branch> --state all --json number,state,mergeCommit`
   met `claude/server-mediabestanden` en `claude/server-gekeken-telling`; per branch moet er minstens één
   gemergede PR zijn. Dat zijn de vaste vijf. Elk moet `MERGED` zijn en zijn mergecommit moet in `main`
   zitten (`git merge-base --is-ancestor`). Voor `claude/server-mediabestanden` is dat #791: staat de
   merge van #791 niet op `main`, stop. Controleer hetzelfde voor `00544fa92` (#774, de
   ondertitelfix). Ontbreekt er één: stop en zeg welke. Bij het schrijven, op 24 december 2026, stonden
   #777, #780, #782, #788 (`claude/server-gekeken-telling`) en #791 (`claude/server-mediabestanden`)
   op `main`. Ga daar niet van uit: kijk zelf wat er nu op `main` staat.
3. Neem de kop van `main` als vaste SHA voor de hele ronde en noteer hem. Kijk met
   `gh run list --repo michelknoop21/pleya --commit <sha>` naar `CI - Sanity Checks`,
   `CI - Server en Web` en `Pleya Verify`: alle drie groen. Loopt er nog een, wacht dan. Rood is stoppen;
   afgebroken telt niet als groen.
4. Het rapport van bundel 1 staat op `main`: `docs/qa/2026-12-23-bundel-1-g1.md`. Daarin staat de
   testserver op schema 40 en productie nog op schema 38. Ga niet uit van schema 40 op productie: op
   welk schema productie nu staat meet je in stap 1a.
5. Zoek in dat rapport de bron-SHA en het nummer van de build van bundel 1. Maak de lijst van deze
   bundel: `git log --first-parent --oneline <bron bundel 1>..<sha>`. Bepaal per PR uit de gewijzigde
   bestanden welke platforms geraakt zijn. Alleen wat in deze lijst staat telt mee.
6. **Een extra PR die de server raakt, gaat niet zomaar mee.** Dat is elke PR in de lijst buiten de vaste
   vijf die iets wijzigt in `pleya_server` of `pleya_web`, of een migratie meebrengt. Kies dan de laatste
   commit van `main` van vóór die PR als vaste SHA, als de vaste vijf en #774 daar allemaal in zitten, doe
   punt 3 en 5 daarvoor opnieuw en meld wat er niet meegaat. Kan dat niet: stop en meld het.
7. Controleer dat `0042` de hoogste migratie is in `pleya_server/internal/migrate/sql`. Staat er een
   hogere: stop en meld het. De terugweg hieronder is geschreven voor schema 40 naar 42.
8. De twee branches uit punt 2 hebben hier geen eigen proef. Voor hen geldt alleen: ze staan op `main`,
   de drie controles uit punt 3 zijn groen op de vaste SHA, en `chain-smoke.sh` is groen op de testserver
   (stap 2). Ontbreekt een van die drie: stop. Voor #791 komen daar de controles van stap 2a bij, vóór
   en na elke uitrol.
9. Gebruik een schone, aparte release-worktree op een eigen branch vanaf de vaste SHA (kijk eerst met
   `git worktree list` of er al een schone is). Verder zoals B1, stap 1.5 tot en met 1.7: wachtrij,
   schijfruimte met `scripts/prune_old_builds.sh --dry-run`, `gh auth status --hostname github.com`,
   `scripts/check_flutter_version.sh`, `ssh -o BatchMode=yes synology true` en `.env`.

## 1a. Eerst: op welk schema staat productie?

Deze controle hoort bij mijn besluit van 23 december 2026 om de server-PR's te mergen zonder op de
productie-uitrol van bundel 1 te wachten: staat productie nog op de oude versie, dan eerst bundel 1 op
productie afmaken. Productie gaat niet in één keer van schema 38 naar 42:
elke stap op productie is dezelfde stap die eerst op de testserver is gedaan, en de beslisboom van B1
(38 naar 40) en die van stap 3 hier (40 naar 42) blijven dan elk kloppen.

1. Stel vast waar de servers draaien (stap 2.1) en meet alleen-lezen het schema en de aantallen op
   `pleya-server-db` en op `pleya-server-test-db` (stap 2.2).
   - Productie op 40 en de test op 40: sla de rest van deze stap over en ga naar stap 2.
   - Productie op 38 en de test op 40: doe de punten hieronder.
   - Iets anders: stop en meld het.
2. Wat voor deze uitrol bewezen is, staat in het rapport van bundel 1: de testserver ging van schema 38
   naar 40 met dezelfde serverbron, `chain-smoke.sh` was groen, tak B is geoefend, en de back-up van
   schema 38 is in een aparte database geladen en nageteld. Niet gedaan en op mijn besluit van
   23 december 2026 vervallen: de proef met een MCP-client (B1 stap 4) en de echte wissel van de database
   (B1 tak C). Haal die hier niet in. De openingszin van B1 stap 6 lees je daarom als: B1 stap 2, tak B
   en het laden en vergelijken van de back-up zijn geslaagd.
3. Neem de bron-SHA van bundel 1 uit dat rapport (de regel "Bron"). In deze stap heet die de B1-SHA.
   Het is niet de vaste SHA van stap 1.3: die is van bundel 2 en migreert naar 42. Maak voor de B1-SHA
   een eigen schone worktree, los van de release-worktree van stap 1.9. Controleer dat `0040` daar de
   hoogste migratie is in `pleya_server/internal/migrate/sql`. Rol in deze stap alleen uit vanuit die
   worktree.
4. Draai `pleya_server/scripts/chain-smoke.sh` op de testserver, die nog op schema 40 staat. De laatste
   regel moet `KETEN: alles groen` zijn. Zo niet: stop, productie blijft op 38. Stuur de uitvoer naar
   een bestand zoals stap 2.7 beschrijft.
5. Doe B1 stap 6, punt 1 tot en met 6 en punt 8, vanuit de worktree van punt 3: de beginmeting
   (schema 38), mijn verse back-up met een geslaagde hersteltest, de kopie in een eigen map, mijn
   uitdrukkelijke ja, de uitrol met `PLEYA_INSTANCE=prod`, en de controles achteraf (schema 40). B1 punt
   7 doe je niet; daarvoor geldt punt 6 hieronder. Waar B1 stap 6 `<sha>` of "de vaste SHA" zegt, is dat
   hier de B1-SHA. De draaiende image bewaar je onder de naam die B1 gebruikt,
   `pleya-server-terugweg:prod-<datum>`: dat is de image waar tak B naar grijpt. Geef de map met de
   kopie een naam met `b1` erin, zodat stap 10 hem niet overschrijft. Zeg bij het vragen om akkoord
   erbij dat volledig terugzetten niet geoefend is. Zonder back-up van vandaag met hersteltest `ok`, of
   zonder mijn ja: geen uitrol.
6. Gaat het mis, begin dan met alleen lezen en gebruik de tabel van B1 stap 3, met de nummers van B1
   (38 is niet gemigreerd, 39 of 40 is gemigreerd) en de image `pleya-server-terugweg:prod-<datum>` uit
   punt 5.
   - Tak A, wachten en D: zoals B1.
   - Tak B (schema 38): doe je zelf, zoals B1.
   - Tak C (schema 39 of 40, en de server wordt niet gereed of mist gegevens): stop, ook als de server
     helemaal niet werkt. Verander niets, meld als eerste of de server weg is, vertel me wat je las en
     wat teruggaan kost, en wacht. De zin in B1 stap 3 "Alleen als hij helemaal niet werkt, ga je meteen
     terug" en de zin in B1 stap 6.7 "tenzij de server helemaal niet werkt" gelden hier niet: de wissel
     van de database is niet geoefend. Pas na mijn ja in deze sessie volg je de punten van B1 tak C,
     precies zoals ze er staan, met één toevoeging: draai na het vergelijken in `pleya_terug` een
     `ANALYZE;`, zoals tak C punt 4 in stap 3 van deze prompt. Wijkt iets af: stop opnieuw en vraag het.
   - Na tak B of C stopt de hele ronde. Bundel 2 gaat dan niet door en je rolt niet opnieuw uit.
7. Is de uitrol geslaagd, vraag mij dan of Pleya Web en de app normaal werken en zet de uitkomst in het
   rapport van stap 12, onder een eigen kop "Bundel 1 op productie". Geef de bewaarde image een tweede
   naam, `docker tag pleya-server-terugweg:prod-<datum> pleya-server-terugweg:prod-b1-<datum>`: stap 10
   gebruikt `prod-<datum>` opnieuw voor de image van dat moment, en zo blijft de oude bewaard. Ga dan
   naar stap 2. De back-up van deze stap telt niet voor stap 10: daar is een nieuwe nodig, van na deze
   uitrol.

## 2. Testserver bijwerken

**Let op: zonder `PLEYA_INSTANCE=test` is productie het doel van `deploy-nas.sh`.** Schrijf de variabele
op dezelfde regel als de opdracht.

1. Stel vast waar de servers draaien, zoals B1 stap 2.1 (labels, image, health, restartpolicy), zonder het
   pad in het rapport. De test moet in `/volume1/docker/pleya-server-test` staan. Zo niet: stop.
2. Meet op de testdatabase (`docker exec pleya-server-test-db psql -U pleya -d pleya`) de hoogste
   `version` in `schema_migrations` en de aantallen in `users`, `libraries`, `media_items` en
   `watch_states`, en het aantal titels zonder ouder (`parent_id IS NULL`). Meet hetzelfde alleen-lezen op
   `pleya-server-db`. Verwacht op beide schema 40, op productie zo nodig pas na stap 1a. Staat de test al
   op 41 of 42, dan is de oude image niet meer bruikbaar voor de terugweg: stop en meld het. Staat
   productie na stap 1a niet op 40: stop.
3. Bewaar de draaiende image: `docker tag <image-id> pleya-server-terugweg:test-<datum>`. Vergelijk
   `git diff --stat <bron bundel 1> <sha> -- 'pleya_server/compose*.yaml' pleya_server/Dockerfile`. Is dat
   niet leeg, bewaar dan de composebestanden die nu op de NAS staan en gebruik die in tak B en C.
4. Controleer met `df -h` op de NAS dat er ruimte is voor minstens vier keer de grootte van de
   productiedatabase (`pg_database_size`), niet alleen van de testdatabase. Stap 5 zet er een kopie neer.
5. Oefen eerst **tak B** uit stap 3 op deze testserver: hij staat nog op schema 40, dus start hem opnieuw
   met het extra composebestand en de image van punt 3. Lukt dat niet, dan werkt de kleinste terugweg
   niet: breng de test terug met de gewone composebestanden en stop.
6. Doe de voormeting van de cast uit stap 4 en de controles vóór de uitrol uit stap 2a (punt 1 tot en
   met 4) voor de testserver. Kijk dan of de worktree nog klopt: `git status --short` is
   leeg en `git diff --quiet <sha> -- pleya_server pleya_web` geeft 0. Rol uit vanuit de release-worktree:

   ```sh
   cd pleya_server && PLEYA_INSTANCE=test sh deploy-nas.sh
   ```

   Het einde moet `klaar (testinstance)` zeggen. Controleer schema 42, dezelfde aantallen gebruikers,
   bibliotheken en kijkstatussen als vooraf, en in `backups` een rij met `trigger` `upgrade`, `status`
   `ok` en `schema_version` 40. Noteer hoe lang de server weg was. **Noteer ook het tijdstip van deze
   uitrol: daar begint de meting van stap 4.** Stopt het script met een fout, volg dan
   de beslisboom in stap 3: het wacht maar ongeveer een minuut op `readyz`, en de back-up of migratie kan
   dan nog lopen.
7. Draai `pleya_server/scripts/chain-smoke.sh`. De laatste regel moet `KETEN: alles groen` zijn. Het
   script drukt namen van bibliotheken en titels af en zijn uitvoer komt via `ssh` op de Mac. Stuur
   die daarom naar een bestand buiten de repo met modus 600 (`umask 077`), toon alleen de laatste regel
   en het aantal regels dat met `FAIL` begint, en wis het bestand. Dat geldt ook in stap 1a.4. Doe
   daarna de controles na de uitrol uit stap 2a (punt 5 tot en met 7) voor de testserver.
8. Kopieer de upgrade-back-up (schema 40) uit de back-upmap van de test naar een eigen map met modus 700
   op de NAS. Die gebruik je in de oefening van stap 3 (laden en vergelijken).

## 2a. De mediabestanden (#791): controles vóór en na elke uitrol

#791 verandert wat de server van de mediashare leest en hoe hij de schijf van de omzetmap bewaakt. Er
komt geen migratie en geen nieuwe map bij. Er komt één instelling bij, die je niet hoeft te zetten:
`PLEYA_SERVER_TRANSCODE_QUOTA_GB`, de limiet van de omzetmap, standaard 20 GB (2 tot en met 10000).
Aan die limiet begint geen nieuwe omzetting; een omzetting die al loopt stopt er niet door. Wat
hieronder staat doe je twee keer: eerst voor de testserver (stap 2.6 en 2.7), later voor productie
(stap 10.1 en 10.5). De achtergrond staat in `docs/qa/2026-12-22-server-k2-matrix.md`, onder de
secties B1 en A2 van die matrix (niet de prompt van bundel 1, die hier ook B1 heet), en in
`pleya_server/.env.example`; beide staan sinds #791 op `main`.

**Alles hier valt onder de regel over bewijs.** Een bibliotheekroot, een mediamap, de naam van een
bibliotheek en een adres komen niet in chat, rapport, commit of PR. De logregels van punt 5 dragen de
naam van de bibliotheek en het pad van de root: tel ze, neem ze niet over. Vergelijk op de NAS zelf en
haal alleen aantallen, percentages en ja of nee naar de Mac.

**Vóór de uitrol, alleen lezen.** Je verandert hier niets.

1. **Elke bibliotheekroot ligt binnen een mediamap.** De roots staan in de database
   (`SELECT root_path FROM storage_locations`). De mediamappen zijn de paden in
   `PLEYA_SERVER_MEDIA_DIRS` in de `.env` van die instance, gescheiden door komma's. Is die variabele
   leeg of afwezig, dan zijn het de roots uit `PLEYA_SERVER_LIBRARIES`; is die ook leeg, dan is het
   `/media/library`. Het zijn paden zoals de container ze ziet. Een root telt als hij gelijk is aan een
   mediamap of eronder ligt. Noteer: het aantal roots, het aantal binnen een mediamap en het aantal
   erbuiten. Is er één erbuiten: stop vóór de uitrol en vraag het mij, met alleen de aantallen. Op
   productie verander je de instelling niet zonder mijn ja. Ligt een
   root dieper dan het koppelpunt van de share (in de container `/media/library` of `/media/library2`)
   en staat `PLEYA_SERVER_MEDIA_DIRS` niet op dat koppelpunt, noteer dat dan en meld het mij;
   `.env.example` raadt het koppelpunt aan.
2. **Een root die zelf een mediamap is, is geen symbolische koppeling.** Controleer voor elke root die
   gelijk is aan een mediamap (zonder `PLEYA_SERVER_MEDIA_DIRS` is dat elke root uit
   `PLEYA_SERVER_LIBRARIES`) in de servercontainer `test -L <pad>`. Noteer het aantal dat een koppeling
   is. Is dat niet 0: stop vóór de uitrol en vraag het mij, met alleen de aantallen. Op productie
   verander je de instelling niet zonder mijn ja.
3. **Koppelingen die een bibliotheek verlaten.** Draai de leesopdracht die in de matrix staat, sectie
   "B1. Mediabestanden blijven binnen hun bibliotheek" (niet de prompt van bundel 1), alinea "Vóór de
   uitrol, koppelingen", op de NAS, met de echte mediamap en de map van elke bibliotheek van die
   instance. Vang de uitvoer op de NAS op en tel alleen per soort: `BUITEN`, `KAPOT`, `VOLLEDIG`,
   `MAP binnen` en `MAP BUITEN`. Wat de soorten betekenen staat in de matrix. Is `BUITEN` of
   `MAP BUITEN` op productie niet 0, dan valt er na de uitrol iets weg: stop en vraag het mij, met de
   aantallen. Op de testserver noteer je de aantallen en ga je door. Geeft de opdracht leesfouten, tel
   die dan ook. Is dat op productie niet 0: meld het mij als niet volledig te verifiëren en vraag of de
   uitrol door mag. De opdracht loopt de hele bibliotheek door en kan lang duren; breek hem niet af.
   Wis het opgevangen bestand.
4. **Vrije ruimte op de schijf van de omzetmap.** In de container is dat `/transcode`
   (`docker exec <container> df -k /transcode`). Reken de ondergrens uit: 5% van de grootte van die
   schijf, minstens 1 GiB en hooguit 5 GiB. Onder de ondergrens stopt de server het omzetten. Een nieuwe
   omzetting begint pas als er meer dan het dubbele vrij is (dat dubbele is hooguit 10 GiB); daaronder
   werkt alleen direct afspelen. Is er vóór de uitrol minder vrij dan het dubbele van de ondergrens:
   stop en vraag het mij. Ruim niets op en verplaats niets op eigen gezag, ook geen oude omzettingen, back-ups of
   images. Noteer verder ja of nee: staat de omzetmap op dezelfde schijf als de database of de
   back-ups. Meet voor productie opnieuw vlak voor stap 10.4; de kopie uit stap 5 kan de ruimte
   veranderd hebben.

**Na de uitrol.**

5. **Het opstartlog.** Tel in het log van de servercontainer, vanaf het tijdstip van de uitrol
   (`docker logs --since <tijdstip> <container> 2>&1 | grep -c '<tekst>'`), de regels met elk van deze
   teksten. Verwacht overal 0.
   - `bibliotheekroot ligt niet binnen een mediamap; de server opent er niets uit.`
   - `bibliotheekroot is zelf een mediamap en is een koppeling; de server opent er niets uit.`
   - `bibliotheekroots niet te controleren tegen de mediamappen`
   - `schijf van de transcodemap is bijna vol`
   - `vrije ruimte van de transcodemap niet te meten`

   Is een van de eerste twee niet 0, ga dan naar "Toont een bibliotheek niets meer". Is de derde niet
   0, dan heeft de server de roots niet kunnen controleren: meld het en ga pas door als punt 6 goed is.
   Is een van de laatste twee niet 0: meet punt 4 opnieuw en meld het mij.
6. **Eén titel per bibliotheek speelt.** Op de testserver: `chain-smoke.sh` (stap 2.7) speelt één film
   direct af. Vraag daarnaast voor elke andere bibliotheek één titel op id een afspeelplan en de eerste
   bytes van de stream, zoals het script dat doet (plan, dan een Range op de stream; goed is 206). Op
   productie start jij niets: vraag mij uit elke bibliotheek één titel te starten in Pleya Web of de
   app en te zeggen of hij speelt. Dat is gewoon gebruik. Noteer per bibliotheek alleen ja of nee, met
   een volgnummer en zonder naam.
7. **Eén omzetting loopt.** Op de testserver doet `chain-smoke.sh` dat (stap 7 van dat script): groen
   is genoeg. Op productie vraag je mij één titel te starten in een kwaliteit die omzetten vraagt, en
   lees je mee in `transcode_sessions`: een nieuwe rij met `state` `running` en later `finished` of
   `stopped`. `failed` is niet goed: meld het. Krijg ik de melding dat er geen ruimte is (507
   `storage.full`), meet dan punt 4 opnieuw en de grootte van de omzetmap
   (`docker exec <container> du -sk /transcode`) tegen de limiet (20 GB, of de waarde van
   `PLEYA_SERVER_TRANSCODE_QUOTA_GB` in `.env`; 1 GB is hier 1.000.000.000 bytes), en meld mij welke
   van de twee het is; wis niets. Speel ik in punt 6 of 7 niets af, noteer dat deel dan als niet
   kunnen verifiëren; start zelf niets op productie.

**Toont een bibliotheek niets meer, of speelt er niets meer uit.** Begin met alleen lezen: de tellingen
van punt 5 en de vergelijking van punt 1. Er is niets verloren: de titels en de kijkstatus blijven in
de database staan, de server leest die root alleen niet tot de instelling klopt. Het herstel is de
instelling van de mediamappen (`PLEYA_SERVER_MEDIA_DIRS` in `.env`, of de root van de bibliotheek) en
daarna de server opnieuw starten. Dat is een wijziging in de configuratie van de server.

- Op de testserver mag je dat zelf doen. Leg vast wat je veranderde (welke variabele, en "gezet op het
  koppelpunt" of iets dergelijks, zonder het pad), start de server opnieuw, controleer `readyz` en
  doe punt 5 en 6 opnieuw. Neem de uitkomst mee naar punt 1 voor productie.
- Op productie verander je niets zonder mijn ja. Meld meteen wat je zag (welke telling, hoeveel
  bibliotheken) en wat je voorstelt, en wacht. Na mijn ja: de wijziging, de server opnieuw starten,
  `readyz`, en punt 5 en 6 opnieuw.
- Dit is geen reden voor de terugweg uit stap 3. Zet niets terug, tenzij ik dat kies.

## 3. De terugweg: beslisboom en oefening

De migraties 0041 en 0042 voegen een kolom toe en verruimen een controle. Een oude server start daarna
niet meer op deze database: hij weigert een schema dat nieuwer is dan hijzelf. Is er al gemigreerd, dan
kan terug alleen met de back-up van vóór de upgrade plus de oude image, en dan is alles van na die
back-up weg. Is er niet gemigreerd, dan is de oude image genoeg.

**In deze bundel is schema 40 de oude stand: niet gemigreerd. Schema 41 of 42 is gemigreerd.**

**Eerst alleen lezen.** Welke image draait de servercontainer (`{{.Image}}`), draait hij
(`{{.State.Status}}`, `{{.RestartCount}}`), wat zegt `readyz`, wat zegt het log, en welk schema heeft de
database. Is de databasecontainer zelf gestopt: alleen `docker start` en opnieuw lezen. Bestaat de
servercontainer niet meer maar de database wel: schema 40 is tak B, schema 41 of 42 is tak C, en
`docker stop` en `docker start` van die container sla je over. Lukt lezen echt niet: niets aanraken,
melden en vragen.

| Wat je ziet | Wat je doet |
|---|---|
| **A.** De oude container draait nog, schema 40 | De uitrol is niet begonnen. Niets terugzetten. |
| **Wachten.** Nieuwe container, het log laat zien dat de back-up of migratie loopt en er is geen fout | Elke 30 seconden opnieuw kijken, hooguit 30 minuten. Niet stoppen of herstarten. Loopt het dan nog: mij vragen. |
| **Nog even wachten.** Schema 42, de container draait, geen fout en geen herstarts, maar nog niet gereed | Nog vijf minuten blijven kijken. Pas daarna is het tak C. |
| **B.** Schema 40, en de server is niet gereed of herstart steeds | Alleen de oude image terug. De database blijft zoals hij is. |
| **C.** Schema 41 of 42, en de server wordt niet gereed of mist gegevens | Volledige terugweg. |
| **D.** De server is gereed en de gegevens kloppen, maar er is iets anders: een fout in het log, een metadataronde die `onvolledig` eindigt, `web.pleya.app` onbereikbaar, de tunnel hangt niet | Niets terugzetten. Melden wat je ziet en mij laten kiezen. Voor de tunnel: `pleya_server/README.md`. |

"Mist gegevens" betekent: minder gebruikers, bibliotheken of kijkstatussen dan vooraf. Een paar titels
verschil na de scan bij het opstarten is tak D.

**Eerst vragen, altijd.** Tak C is niet geoefend: het laden en vergelijken van de back-up wel (punt 1
tot en met 4), de wissel van de database en de start van de oude image daarna niet (punt 6 tot en met
8). Dat is mijn besluit van 23 december 2026. Op productie doe je tak C daarom nooit uit jezelf, ook
niet als de server helemaal niet werkt. Stop, verander niets, vertel me wat je las (image, schema,
`readyz`, aantallen), wat er weg is en wat er door teruggaan bij komt, en wacht op mijn antwoord. Tak C
gooit weg wat er na de back-up veranderde: kijkstatus, instellingen, nieuwe gebruikers. Werkt de server
nog en mist hij alleen gegevens, laat hem dan draaien. Pas na mijn ja volg je de punten van tak C,
precies zoals ze er staan. Wijkt daarbij iets af van wat er staat: stop opnieuw en vraag het. Op de
testserver vraag je het ook eerst, behalve als hij helemaal niet werkt: dan mag je tak C daar zelf doen.

**Elke tak eindigt zo:** de server draait, `readyz` is groen, het schema past bij de image (oude image:
40), de policy is `unless-stopped`, en je meldt welke tak het was. Buiten de oefening stop je daarna met
de ronde. Lukt groen niet, dan heeft niemand een server: meld dat meteen en als eerste. Dat geldt ook
zolang je in tak C op mijn antwoord wacht.

**Meld na tak B of C ook dit:** de nieuwe code staat nog klaar op de NAS. Een gewone `docker compose up`
start de nieuwe versie en migreert opnieuw. Niemand mag dat dus draaien zonder het extra composebestand
uit tak B. Bewaar dat bestand.

`SRV` is de servercontainer, `DB` de databasecontainer, `TAR` de upgrade-back-up met `schema_version` 40.
`W` is een lege map met modus 700 op `/volume1`, naast de map van de instance. Nooit onder `/tmp`: die is
op de NAS te klein.

**Tak B, alleen de oude image.**

1. `docker stop $SRV`. Lees het schema nog een keer. Is het nu 41 of 42, dan heeft hij net nog
   gemigreerd: `docker start $SRV` en begin opnieuw bij het lezen.
2. Zet in `W` een klein extra composebestand:

   ```yaml
   services:
     pleya-server:
       image: pleya-server-terugweg:<test of prod>-<datum>
   ```

   Voer dit uit in de map van de instance, met dezelfde composebestanden als de uitrol (het label
   `com.docker.compose.project.config_files` uit stap 2.1) en dit bestand erachter:
   `docker compose -f ... -f "$W/<bestand>" up -d --no-build --no-deps --pull never pleya-server`.
3. Controleer het einde hierboven, met schema 40 en de oude image.

**Tak C, volledig terug. Niet geoefend vanaf punt 6; op productie alleen na mijn ja.** Laad de back-up
eerst naast de draaiende database. Gaat dat mis, dan is er nog niets veranderd.

1. Controleer of er al een database `pleya_terug` of `pleya_na_upgrade` bestaat (dat kan van bundel 1
   zijn). Zo ja: niet wissen, maar gebruik hieronder overal een naam met de datum erachter, en meld het.
2. Haal `manifest.json` en `database.sql.gz` uit `TAR` naar `W`. Controleer `schema_version` 40 en
   `gzip -t`, en pak dan uit naar `$W/database.sql`. Doe dat in een losse stap: breekt uitpakken in een
   pijp af, dan bewaart `psql` toch een halve database.
3. Laad in een nieuwe database:

   ```sh
   docker exec $DB psql -U pleya -d postgres -v ON_ERROR_STOP=1 \
     -c 'CREATE DATABASE pleya_terug OWNER pleya TEMPLATE template0'
   { echo 'DROP SCHEMA IF EXISTS public CASCADE;'
     cat "$W/database.sql"
     echo 'UPDATE public.assistant_memory_states SET epoch = gen_random_uuid();'
   } | docker exec -i $DB psql -U pleya -d pleya_terug --no-psqlrc --quiet \
     --single-transaction --set=ON_ERROR_STOP=1 --output=/dev/null
   ```

   De eerste en laatste regel van de invoer doet de server bij een gewone restore ook
   (`pleya_server/internal/backup/pg.go`). Zag je de exitcode 0 van deze opdracht niet zelf, bijvoorbeeld
   omdat de verbinding wegviel, verwijder dan `pleya_terug` en begin opnieuw bij dit punt.
4. Controleer in `pleya_terug` schema 40 en vergelijk `users`, `libraries` en `watch_states` met `counts`
   in het manifest. Vergelijk `counts.titles` alleen met titels zonder ouder, niet met heel `media_items`.
   Draai daarna in `pleya_terug` een `ANALYZE;` met `psql`. Een dump neemt de tabelstatistieken niet mee,
   en zonder is een grote bibliotheek na de terugweg traag. De server doet dit na een gewone restore ook
   (`refreshStatistics` in `pleya_server/internal/backup/restore.go`). Mislukt alleen dit, dan is dat een
   waarschuwing: meld het en ga door.
5. **Mislukt punt 2, 3 of 4:** verwijder `pleya_terug` en laat de container en `pleya` met rust. Is er nog
   een tweede goede back-up van schema 40 (op productie mijn handmatige back-up uit stap 10.2), probeer
   het daar één keer mee. Mislukt ook die: `docker start $SRV`, controleer policy en `readyz`, en meld
   het. Er is dan niets verloren.
6. Is het laden goed: `docker stop $SRV` en wissel de namen in één transactie:

   ```sh
   docker exec $DB psql -U pleya -d postgres --single-transaction -v ON_ERROR_STOP=1 \
     -c 'ALTER DATABASE pleya RENAME TO pleya_na_upgrade' \
     -c 'ALTER DATABASE pleya_terug RENAME TO pleya'
   ```

   Mislukt dit: er is niets gewisseld. `docker start $SRV`, controleer policy en `readyz`, en meld het.
7. Start de oude image zoals in tak B, punt 2, en controleer het einde met schema 40.
8. Wordt de oude image niet gereed, lees dan het log. Werkte de nieuwe server hiervoor nog wel, stop dan
   de container, wissel de namen terug (`pleya` naar `pleya_terug`, `pleya_na_upgrade` naar `pleya`) en
   start de nieuwe image met de gewone composebestanden, zonder het extra bestand en met dezelfde
   vlaggen. Werkte de nieuwe ook niet, laat de oude image dan aan staan en meld het meteen.

Na tak C moeten toestellen die na de upgrade hun inlog vernieuwden waarschijnlijk opnieuw inloggen, en
meldingen op de telefoon kunnen stil blijven tot de app zich opnieuw aanmeldt. Zeg dat erbij. Wis
`$W/database.sql` als je klaar bent. Laat `pleya_na_upgrade` op productie staan: daar staan de
wijzigingen van na de back-up nog in.

**Oefenen op de testserver.** Zonder geslaagde oefening gaat productie niet door. Je oefent tak B en
het laden en vergelijken van de back-up. De echte wissel van de database oefen je niet. Tak B deed je in
stap 2.5. Doe nu dit op de testserver, die op schema 42 staat, met de kopie uit stap 2.8:

1. Laat het laden één keer mislukken: zet `SELECT 1/0;` als extra laatste regel in de invoer van punt 3.
   `psql` moet een fout geven, `pleya_terug` moet leeg blijven, en `readyz` op `127.0.0.1:8833` moet de
   hele tijd groen zijn. Verwijder `pleya_terug` weer.
2. Doe dan tak C punt 1 tot en met 4: laden in `pleya_terug` naast de draaiende database, schema 40
   controleren en de aantallen vergelijken met het manifest. De server blijft draaien, `readyz` blijft
   groen, en de database `pleya` houdt schema 42 en dezelfde aantallen als ervoor.
3. Stop daar. Punt 6, 7 en 8 doe je niet: geen `docker stop`, geen wissel van namen, geen oude image.
   Verwijder `pleya_terug` en `$W/database.sql`. Zet in het rapport: tak B geoefend, laden en
   vergelijken geoefend, volledig terugzetten niet geoefend.

Tak A, wachten en D oefen je niet; daar verander je niets.

## 4. Echte TMDB op de testserver

De metadataronde begint vanzelf als de nieuwe server opstart en loopt elke gematchte film en serie één
keer na. Je meet de ronde na de uitrol van stap 2.6; de oefening van stap 3 herstart de server niet en
wisselt geen database, dus die ronde loopt door. Herstart de testserver niet tot die ronde klaar is.

**Voormeting, vóór de uitrol (stap 2.6),** met de testinlog op de NAS:

- van twee titels mét cast (die komt tot nu toe alleen uit een `.nfo`) een hash van `people` op het
  detail (`GET /items/<id>`), en hun id;
- de id's van twee titels zonder cast.

Na de uitrol:

1. Tel in het log van `pleya-server-test` de regels `metadata-ronde klaar` (einde van een ronde),
   `metadata-ronde onvolledig` (gestopt na fouten) en `provider vraagt te wachten` (begrenzing door
   TMDB). Zoek in `pleya_server/internal/metadata/runner.go` op hoe je ziet dat geen titel meer aan de
   beurt is (het rondenummer in `metadata_candidates.pass`).
2. Noteer: de duur van de uitrol tot klaar, het aantal keren `provider vraagt te wachten`, het
   aantal mislukte titels, en het aantal aanvragen. De server telt aanvragen niet zelf. Reken het uit:
   per film één detailaanvraag en hooguit één logo, per serie één detailaanvraag, één per seizoen en
   hooguit één logo. Zet erbij dat het een berekening is. Stopt de ronde door begrenzing en komt hij
   binnen een uur niet vanzelf verder: meld het en ga niet naar productie.
3. Steekproef op 10 films en 10 series met een toegepaste match, uit verschillende bibliotheken, gekozen
   op id. Lees per titel het detail en tel per onderdeel hoeveel van de tien het hebben: publiekscijfer
   (`audience_rating`), titellogo (`artwork.logo_id`, en de afbeelding komt echt terug via
   `GET /artwork/<id>`), studio (`studios`), tagline, originele titel (`original_title`), landen
   (`countries`), verwante titels (`GET /items/<id>/related`), IMDb-nummer en bij series het TVDB-nummer
   (`external_ids`). Leeg is niet meteen fout: TMDB heeft niet alles, en verwante titels zijn alleen
   titels uit de eigen bibliotheek. Fout is een onderdeel dat bij alle tien ontbreekt, of een logo-id
   zonder afbeelding. In het rapport alleen de aantallen.
4. Cast (DEC-153 punt 3). De twee titels met `.nfo`-cast: de hash van `people` is gelijk aan die van
   vooraf en geen persoon heeft `external_ids`. De twee titels zonder cast: het detail heeft nu `people`
   met een `external_ids.tmdb` per persoon. Verandert een `.nfo`-cast: stop, productie gaat niet door.
5. Titels van één persoon (S28.6). Neem een persoonsnummer uit punt 4 en vraag
   `GET /people/tmdb:<nummer>/items`. Met de testeigenaar: minstens de titel waar je het nummer vond.
   Heeft de testserver een gebruiker die niet bij elke bibliotheek mag, vraag het dan ook als die
   gebruiker voor een persoon uit een bibliotheek waar hij niet bij mag: een lege lijst, geen `404`. Is
   er zo'n gebruiker niet, maak er dan geen aan en noteer dit deel als niet kunnen verifiëren.
6. Match afwijzen en wijzigen, alleen op de testserver. Kies op id twee titels zonder `.nfo`-cast die nu
   cast en een logo van TMDB hebben, en bewaar hun huidige match op de NAS, buiten het rapport. Het
   scherm staat in Pleya Web onder `/admin/metadata/match`; via de API is het `DELETE` en
   `PUT /items/<id>/metadata-match`, en `GET` op hetzelfde pad geeft de stand.
   - Wijs bij de eerste de match af. Meteen daarna heeft het detail geen cast, geen `logo_id`, geen
     cijfer, geen tagline en geen studio meer.
   - Kies bij de tweede een andere titel. Zodra de stand `applied` is, zijn cast en logo die van de
     nieuwe titel en is er niets van de oude over. Tot de ronde de nieuwe match heeft toegepast mag het
     oude logo er nog staan; noteer hoe lang dat duurde.
   - Zet beide titels terug op hun oude match en controleer dat cast en logo terugkomen.

Castfoto's (S28.5) zijn niet gebouwd. Die rij in de masterlijst blijft zoals hij is.

## 5. De migraties op een kopie van de echte database

De testdatabase is klein. De hersteltest van de server zet een back-up in een tijdelijke database, draait
daar de migraties van de draaiende versie overheen en telt na (`pleya_server/internal/backup/verify.go`).
Doe dit pas als de ronde van stap 4 klaar is, want dit punt herstart de testserver twee keer.

1. Vraag mij: open Pleya Web op de echte server, `/admin/diagnostics/maintenance`, klik op **Nu een
   back-up maken**, wacht tot hij klaar is en klik bij die back-up op **Hersteltest**. Controleer daarna
   alleen-lezen in `backups` en `backup_restore_tests` van productie: `trigger` `manual`, van vandaag,
   beide `status` `ok`, `titles_found` gelijk aan `titles_expected`, en de tar staat echt in de
   back-upmap. Waar die map is lees je uit de `.env` van productie met alleen de sleutel
   `PLEYA_SERVER_BACKUP_HOST` (zoals `pleya_server/deploy-nas.sh` dat doet; ontbreekt ze, dan is het
   `data/backups` in de map van de instance); toon de rest van het bestand niet. Is een van deze niet
   waar: stop. Dit is ook de verse back-up voor stap 10, als die dezelfde dag volgt.
2. Vraag mij of een kopie van die back-up naar de testserver mag. Er zit de hele echte database in.
   **Zeg ik nee, dan gaat productie niet door:** ga verder met de stappen 6 tot en met 9, sla stap 10 en
   11 over, en meld in het rapport en aan mij dat het bewijs van de migraties op echte gegevens
   ontbreekt.
3. Controleer de ruimte opnieuw (stap 2.4): de tar plus een tijdelijke database van productiegrootte.
4. Kopieer de tar naar de back-upmap van de test, met modus 600 en dezelfde eigenaar als de bestanden die
   er al staan. Zet meteen in het lopende rapport dat de kopie er staat en nog weg moet. Herstart
   `pleya-server-test` en wacht op `readyz`. De server neemt bij het opstarten elke tar met een leesbaar
   manifest op in zijn lijst (`Sync` in `pleya_server/internal/backup/create.go`).
5. Start op de NAS, met de testinlog, `POST /backups/<id>/verify` en wacht op `last_restore_test`. De
   vorm van de aanvragen staat in `pleya_server/scripts/offsite-restore-test.sh`. Neem de manier van
   inloggen daar niet uit over: die zet het wachtwoord in de proceslijst. Laat `jq` het bestand met de
   testinloggegevens zelf lezen en geef aanvraag en header aan `curl` met `-d @bestand` en `-H @bestand`
   (`umask 077`, wissen bij het einde), zoals B1 stap 4.2.
6. Goed is: `status` `ok`, `schema_from` 40, `schema_to` 42, `titles_found` gelijk aan `titles_expected`.
   Noteer de duur (`finished_at` min `started_at`; dat is laden plus migreren) en de uitkomst. Mislukt
   het: productie gaat niet door.
7. Haal de kopie weg uit de back-upmap van de test en herstart de testserver; de rij staat dan op
   `missing` en dat klopt. Controleer dat er in `pleya-server-test-db` geen database meer is waarvan de
   naam met `pleya_restoretest_` begint; de server ruimt die bij het opstarten niet zelf op. Staat er
   nog een: meld het en vraag het mij. Draai `offsite-restore-test.sh` niet zolang de kopie er staat: dat
   script wist alle tars in die map.

## 6. Afleveringsgegevens: Plex naast Pleya Server

1. Start hier al de tunnel naar de testserver, zoals stap 8.1 beschrijft, met het bewijs dat je op de
   test zit. Zoek op de testserver de series met een seizoen 0 en geef mij hun links in Pleya Web via die
   tunnel. Ik kijk welke ook op Plex staat en zeg welk nummer uit je lijst het wordt.
2. Lees van de testserver per aflevering de grootte (`size_bytes` van de versie) en de duur
   (`duration_ms`), en tel hoeveel afleveringen een `air_date` en een `episode_external_ids` hebben.
   Specials (seizoen 0) horen die twee niet te hebben.
3. Plex. Je zoekt niet naar mijn Plex-inlog en vraagt er niet om. Zeg alleen dat je bij dit punt bent.
   Zet ik zelf een bestand met modus 600 buiten de repo klaar en zeg ik waar het staat, lees het dan
   alleen binnen een opdracht, toon het nergens, en herinner mij eraan het weg te halen als je klaar
   bent. Met dat bestand doe je alleen leesaanvragen, en alleen voor deze ene serie. Zet ik niets klaar,
   vergelijk de grootte dan met het bestand op de NAS en noteer de vergelijking met Plex als niet kunnen
   verifiëren.
4. Vergelijk per aflevering. In het rapport alleen: aantal afleveringen, aantal met gelijke grootte,
   aantal met gelijke duur (binnen een seconde), aantal ongelijk, en hetzelfde apart voor de Specials.

## 7. Builds

Zoals B1 stap 5.2 tot en met 5.4, vanaf de vaste SHA en alleen voor de platforms uit stap 1.5.

1. **TestFlight.** `scripts/testflight_release.sh beta platforms:<lijst>` vanuit de schone
   release-worktree, zodat alle platforms één buildnummer krijgen. Noteer nummer, SHA en uitkomst per
   platform.
2. **Notities.** Schrijf op de bewijsbranch uit stap 12 een sectie voor de nieuwe build in
   `docs/RELEASES.md`, in het Engels en in de vorm van de bestaande secties, en zet ze per gelukt
   platform op de build met `fastlane notes build:<nummer> platform:<ios, appletvos of osx>`.
3. **Apple TV.** Geen private build: toestelbuilds gaan alleen nog via TestFlight (mijn besluit van
   24 december 2026, `docs/DECISIONS.md`, anker `dec-xxx-altijd-testflight-en-ronde-zonder-michel`). B1
   stap 5.4 en de skill `pleya-tvbuild` gebruik je niet. De Apple TV krijgt de TestFlight-build van
   punt 1. Vraag mij die te installeren en te zeggen of Home normaal laadt en ik nog ingelogd ben.

## 8. De Mac tegen de testserver, vóór productie

De testserver luistert alleen op de NAS zelf. De Mac komt er toch bij, via de omweg die B1 in stap 4.1
gebruikte. Zo bewijs je de servervelden, de labels, de bronkeuze en de koppeling vóór de echte server
verandert.

1. `pleya_web/scripts/nas-tunnel.ts` **wijst vast naar poort 8832, dus naar productie.** Maak een kopie
   buiten de repo, vervang daarin elke `8832` door `8833` (controleer met `grep`; de standaardpoort wordt
   dan 18833) en start de kopie met `bun run`. Bewijs dat je op de test zit: het server-ID (`server.id`)
   in `/pleya/v1/info` via `http://127.0.0.1:18833` is gelijk aan dat van poort 8833 op de NAS en anders
   dan dat van 8832.
2. **Pleya Web.** Laat mij `http://127.0.0.1:18833` openen en inloggen (de inloggegevens lees ik zelf in
   een eigen terminal). Ik bekijk één film en één serie uit de steekproef: cijfer, logo, studio, tagline
   en verwante titels. Schrijf op wat ik zie.
3. **De Mac-app.** De app neemt een `http`-adres aan (`lib/services/pleya_server_auth_service.dart`,
   scherm `lib/screens/settings/add_pleya_server_screen.dart`); dat is uit de code gelezen en nog nooit
   zo gedaan. Gebruik niet mijn eigen app-gegevens: start de Mac-app van de vaste SHA als
   Verify-installatie (`nl.michelknoop.pleya.verify`, zie `docs/testing/pleya-verify-for-agents.md`) of
   met een leeg profiel. Ik voeg daar zelf de testserver toe op `http://127.0.0.1:18833`. Bij Plex log ik
   zelf in, in de app. Dat is mijn eigen handeling: jij ziet, leest en bewaart daar niets van, ook niet
   uit de opslag van die installatie, en je noemt het zo in het rapport. Lukt het starten of toevoegen op
   de Mac niet, probeer het dan één keer met de Verify-installatie op de iOS-simulator, op dezelfde
   tunnel. Lukt ook dat niet: verzin geen omweg, noteer wat er gebeurde, sla punt 4 en 5 over en doe
   punt 6 op de lezende manier die daar staat.
4. **Labels.** Bij een titel van de testserver met HDR en een met Dolby Vision: het HDR- of DV-label, de
   bitrate en de grootte op de titelpagina, in de bronkeuze, in de versiekeuze en op de afleveringskaart.
5. **Standaardbron.** Zoek vooraf in de code op welke server de app kiest als dezelfde film op twee
   servers staat (begin bij `lib/services/unified_catalog/unified_title_playback.dart`) en schrijf op
   welke je verwacht, en waarom, voor een film die op Plex en op de testserver hetzelfde bestand is.
   Vraag mij dan, zonder dat ik iets kies of start: welke server staat voorgeselecteerd. Ik speel hier
   niets af, ook niet van de testserver: de app draagt een positie zelf over naar de andere bronnen van
   dezelfde titel (`lib/services/unified_catalog/unified_progress_mirror.dart`), dus ook naar mijn echte
   Plex. Van welke server de film echt speelt komt uit stap 11.3. Wijkt de voorgeselecteerde af van je
   verwachting: productie gaat niet door tot ik zeg dat het goed is.
6. **Afleveringen koppelen, zonder iets te schrijven.** Met de serie uit stap 6. Niemand markeert iets
   als gezien of ongezien, ook ik niet, en er wordt niets afgespeeld.
   - In de app: ik open de bronkeuze van drie gewone afleveringen en van één Special. Vraag per
     aflevering: staan beide servers erbij, en tonen ze dezelfde grootte en duur. Leg alleen aantallen en
     ja of nee vast, geen titels. Dat de bronkeuze grootte en duur per server toont is een aanname; het
     is niet op een scherm gezien. Staan ze er niet, dan is "beide servers bij één aflevering" het bewijs
     uit de app en komt de gelijkheid uit de antwoorden van de testserver (stap 6.2 en 6.4); noteer het
     zo. Staan ook de twee servers niet bij één aflevering en is er geen lezend bewijs, dan is het
     "koppeling niet bewezen".
   - Staan er twee losse afleveringen in plaats van één met twee bronnen, of hoort een bron bij een
     andere aflevering: stop, productie gaat niet door.
   - Kon de app niet (punt 3): bewijs het lezend. Neem voor dezelfde vier afleveringen de grootte en de
     duur uit het antwoord van de testserver (stap 6.2) en vraag mij wat mijn gewone app bij dezelfde
     aflevering op Plex laat zien. Gelijk is ja. Dit bewijst dat de gegevens gelijk zijn, niet dat de app
     koppelt; zet dat er zo bij.
   - Lukt ook dat niet, dan staat in het rapport letterlijk "koppeling niet bewezen" en beslis ik in
     stap 10.
7. Stop de tunnel. Laat mij in die installatie de testserver verwijderen en mij afmelden bij Plex, of het
   profiel wissen. Vraag mij te bevestigen dat de lijst met servers daar leeg is. Dit is mijn eigen
   handeling; noem haar zo in het rapport. Zolang ik dat niet bevestigd heb, staat in het lopende rapport
   dat er nog een Plex-inlog in de Verify-installatie staat.

## 9. Ondertitels op de Apple TV

Dit hoort bij de ondertitelfix (#774) en heeft de nieuwe server niet nodig. De rij is
`PLR-SUBKIND-1222` in `docs/tvos-fysieke-correctieronde.md`; lees daar wat goed en fout is.

Ik kijk, jij vraagt en schrijft op. Vier soorten titels:

- een los SRT-spoor;
- een ingebed tekstspoor;
- een ASS-spoor dat van een SRT gemaakt is (een omzetting door FFmpeg of door een server). Dit is het
  herstelde geval: het hoort de gekozen stand nu te volgen. De rij zegt hoe je zo'n bestand maakt;
- een ASS-spoor met eigen opmaak, zoals bij anime. Dat volgt de stand bewust niet; dat is geen fout.

Welk soort spoor het is staat in het paneel Audio en ondertitels. Per titel de standen Klein, Middel en
Groot (de app noemt de middelste Middel), eerst op gewoon beeld, dan beeldvullend, dan na zoomen. Vraag
per combinatie:

- volgt de tekst de gekozen stand;
- blijft de grootte gelijk tijdens het afspelen, ook na spoelen en na een andere stand van het beeld;
- is de tekst bij dezelfde stand even groot als bij de vorige titel.

Noteer per titel het soort spoor en mijn antwoord, zonder titel. Heb ik een van de vier soorten niet,
noteer die dan als niet bekeken. Wijkt iets af, bewaar dan het spelerlog buiten de repo. Vink de
registerrij niet af; zet alleen de uitkomst met datum en buildnummer in het rapport.

## 10. Productie

Alleen als de stappen 2 tot en met 6 geslaagd zijn, tak B en het laden en vergelijken van de back-up
geoefend zijn (stap 2.5 en 3), de hersteltest op de kopie (stap 5) `ok` gaf, en ik in deze sessie
uitdrukkelijk ja zeg. Zei ik in stap 5 nee tegen de kopie: geen productie.

Voor stap 8 geldt één van twee:

- het appbewijs is geslaagd: labels, standaardbron en koppeling in de app tegen de testserver; of
- het appbewijs ontbreekt geheel of deels. Dan zeg je mij dat uitdrukkelijk, apart van het akkoord in
  punt 4: wat ontbreekt, en of de koppeling lezend bewezen is of "koppeling niet bewezen". Pas na mijn ja
  daarop ga je verder. Wat ontbreekt komt als open rij in de lijst van stap 11.4.

Een stop uit stap 8 (een bron bij een andere aflevering, een onverwachte standaardbron zonder mijn
akkoord) blijft een stop.

1. Meet de beginstand op `pleya-server-db` met alleen leesopdrachten. Verwacht schema 40. Bewaar de
   draaiende image als `pleya-server-terugweg:prod-<datum>`. Controleer de ruimte op de NAS. Doe de
   controles vóór de uitrol uit stap 2a (punt 1 tot en met 4) voor productie, alleen lezend. Een stop
   daar is een stop hier.
2. De back-up uit stap 5.1 telt als hij van vandaag is, de hersteltest `ok` is en de tar er nog staat.
   Anders vraag je mij om een nieuwe, met dezelfde twee knoppen, en controleer je hem opnieuw zoals in
   stap 5.1. Vraag meteen of er iemand kijkt. Zo ja, wacht met uitrollen.
3. Maak naast de gewone back-ups een map met modus 700 op de NAS, met een kopie van die tar, `.env`, de
   composebestanden en `data/config`, met behoud van rechten. Toon de inhoud niet.
4. Kijk of de worktree nog klopt: `git status --short` is leeg en
   `git diff --quiet <sha> -- pleya_server pleya_web` geeft 0. Na TestFlight staat er een commit met het
   buildnummer bovenop de vaste SHA; dat mag, zolang `pleya_server` en `pleya_web` gelijk zijn. Vertel
   mij dan: wat de testronde opleverde en wat niet te verifiëren was, dat het werk van
   `claude/server-mediabestanden` en `claude/server-gekeken-telling` meegaat zonder eigen proef (voor de
   mediabestanden alleen de controles van stap 2a, met de uitkomst voor productie erbij), dat er met
   #791 voor het eerst een limiet op de omzetmap geldt (`PLEYA_SERVER_TRANSCODE_QUOTA_GB`, standaard
   20 GB: aan die limiet begint geen nieuwe omzetting, wat al loopt stopt er niet door), hoe lang
   de server weg is, dat teruggaan na de migratie alles van na de back-up kost, en dat volledig
   terugzetten niet geoefend is: mislukt de uitrol na de migratie, dan stop je en vraag je het mij.
   Vraag om akkoord en wacht. Zonder ja rol je niet uit. Duurde het antwoord langer dan een uur, kijk dan opnieuw of er
   iemand kijkt en of de back-up van vandaag is. Daarna, met de bovenliggende map die je in stap 2.1 voor
   productie vond:

   ```sh
   cd pleya_server && PLEYA_INSTANCE=prod PLEYA_DEPLOY_ROOT=<bovenliggende map> sh deploy-nas.sh
   ```

5. Controleer: `readyz` op 8832, schema 42, `users`, `libraries` en `watch_states` niet lager dan vooraf,
   `media_items` ongeveer gelijk, een nieuwe `upgrade`-back-up met `status` `ok` en `schema_version` 40,
   container `healthy`, policy `unless-stopped`, het aantal foutregels in het log, en de regel dat
   `pleya-tunnel` aan `pleya-server_default` hangt. `https://web.pleya.app/pleya/v1/info` moet antwoorden.
   Vraag mij of Pleya Web en de app normaal werken. Doe daarna de controles na de uitrol uit stap 2a
   (punt 5 tot en met 7) voor productie; afspelen doe ik, jij leest mee.
6. De metadataronde loopt nu over de echte catalogus. Tel het log zoals in stap 4.1 en noteer duur,
   aantal keren wachten en aantal mislukte titels. Tot de ronde klaar is zijn de nieuwe velden leeg; dat
   is geen fout. Eindigt de ronde `onvolledig`, dan is dat tak D: niets terugzetten, melden, en mij laten
   kiezen.
7. Stopt het script met een fout, of klopt iets uit punt 5 niet: zet niet meteen iets terug. Ga naar de
   beslisboom in stap 3 van deze prompt, begin met alleen lezen en volg de tak die past. Onthoud: schema
   40 is hier niet gemigreerd en dus tak B; schema 41 of 42 is tak C. Gebruik `pleya-server`,
   `pleya-server-db`, poort 8832, `prod-<datum>` en voor tak C de nieuwste `upgrade`-back-up met schema
   40; is die er niet, dan de kopie uit punt 3. Tak B doe je zelf. Is het tak C, dan stop je en vraag je
   het mij, ook als de server helemaal niet werkt: volledig terugzetten is niet geoefend. Rol daarna
   niet opnieuw uit.
8. Laat na een geslaagde uitrol de oude image, de map uit punt 3 en de back-ups staan. Na een terugweg
   blijft ook `pleya_na_upgrade` staan.

## 11. Toestellen na de uitrol: alleen kijken

Wat een echte iPhone of Apple TV vraagt kan pas nu. Hier wordt niets veranderd: geen match, geen
instelling, en ik markeer niets als gezien of ongezien voor een proef. Wacht tot de ronde uit stap 10.6
klaar is. Ging productie niet door, noteer dit hele blok dan als niet kunnen verifiëren. Ik kijk met de
builds uit stap 7; jij vraagt en schrijft op.

1. **Labels op iPhone en Apple TV.** Dezelfde plekken als stap 8.4, bij een titel van Pleya Server met
   HDR en een met Dolby Vision. Op de Apple TV ook: is er tekst afgekapt of staat er iets over elkaar.
2. **4K boven 40 Mbps.** Eén 4K-bestand van Pleya Server boven 40 Mbps op de Apple TV, eerst direct en
   dan als remux. Zoek in de speler uit hoe je dat kiest; kom je er niet uit, vraag het. Noteer of het
   start, of het blijft spelen na tien minuten en na spoelen, en het geheugengebruik. Hoe dat gemeten
   wordt staat bij `PLR12-FOOTPRINT` in `docs/tvos-fysieke-correctieronde.md`. Stopt de app vanzelf,
   bewaar het log buiten de repo.
3. **Standaardbron en bronkeuze op iPhone en Apple TV.** Dezelfde vraag als stap 8.5, zonder iets te
   kiezen: welke server staat voorgeselecteerd bij een film die op Plex en op Pleya Server staat, en van
   welke start hij. Vergelijk met je verwachting. Afspelen zet hier voortgang op beide servers, zoals
   altijd. Op productie en op mijn eigen Plex is dat gewoon gebruik, en ik doe het zelf; jij start
   niets. Laat mij ook de bronkeuze van één aflevering en één Special uit stap 8.6 openen: beide servers,
   gelijke grootte en duur. Alleen kijken.
4. Zet per punt een rij in een nieuwe lijst "Toestelcontroles van bundel 2" in
   `docs/unified-2026-closure.md`, op de bewijsbranch, met toestel, wat ik zag, datum en buildnummer. Wat
   ik niet bekeken heb blijft HARDWARE OPEN. Vink geen registerrijen af.

## 12. Bewijs en afsluiting

1. Maak een aparte worktree met een eigen branch vanaf `main` en schrijf `docs/qa/<datum>-bundel-2.md`,
   hooguit twee pagina's. Per onderdeel van elke stap (niet per stap) één van drie, met wat erbij hoort:
   - **geautomatiseerd getest**: een script of opdracht gaf de uitkomst;
   - **echt afgespeeld of bekeken**: ik zag het op een toestel of scherm, met welk toestel;
   - **niet kunnen verifiëren**: met de reden.
   Verder: de vaste SHA, buildnummers per platform, schema en aantallen voor en na op test en productie,
   de duur en uitkomst van de migraties op de kopie, de cijfers van de metadataronde, de aantallen van de
   steekproef en van de afleveringsvergelijking, de tellingen van stap 2a voor test en productie
   (aantallen, de vrije ruimte als percentage en ja of nee; geen paden, namen of adressen), de verwachte en de geziene standaardbron, wat van de
   terugweg geoefend is en wat niet, de uitkomst van stap 1a als die nodig was, en wat ik zelf deed (inloggen bij Plex in de Verify-installatie en
   die verbinding weer weghalen). Controleer het rapport voor de commit op tokens, adressen, paden en
   titels, en controleer dat er op de NAS niets tijdelijks meer staat.
2. Zet `pubspec.yaml` op die branch op het hoogste gebruikte buildnummer
   (`scripts/bump_build_number.sh --to <nummer>`). Werk de rijen S28.1 tot en met S28.9 in
   `docs/PLEYA-SERVER-MASTERLIST.md` alleen bij met wat je echt gezien hebt, en verwijs naar het rapport.
   S28.5 blijft zoals hij is. Draai `scripts/masterlist_counts.sh --check`.
3. Open een **draft-PR** naar `main` op GitHub, met `Roadmap: C-08, A-26, A-12`. Niet mergen.
4. Vertel me in gewone taal: wat er nu draait op test, op productie en op de toestellen, wat ik nog moet
   bekijken, en wat niet gelukt is.
