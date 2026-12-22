# Bundel 1: G1 en de app-fixes van 21 en 22 december

**Voorwaarde: pas gebruiken als PR #745 (het akkoordscherm in Pleya Web) gemerged is.** De sessie
controleert dat zelf en stopt anders.

Roadmap: C-05/S16 (G1), A-03, A-04 en A-09. Zet je Mac aan en ontgrendeld, de Apple TV aan, en plak
alles onder de lijn in een nieuwe Claude Code-sessie in je Pleya-map.

Wat jij doet, als de sessie erom vraagt:

1. **Drie keer goedkeuren** op de testserver (ongeveer tien minuten, achter elkaar). De sessie geeft
   je het adres. De inloggegevens lees je zelf in je eigen terminal, niet in de chat.
2. **Twee knoppen op je echte server:** een back-up maken en de hersteltest starten.
3. **Even kijken** naar de Apple TV.

---

Je bent de lokale sessie op mijn Mac voor bundel 1 van het plan Pleya afmaken. Je mandaat staat in
`docs/DECISIONS.md`, anker `dec-xxx-mandaat-zelfstandig-afronden`, punt 3. Lees dat eerst, met
`AGENTS.md`, `docs/agents/heavy-work.md`, `docs/agents/build-and-brand.md`,
`docs/pleya-server-operator-mcp.md`, `docs/pleya-server-operator-backup.md` (Terugzetten en Upgraden) en
`pleya_server/README.md` (Testinstance). Schrijf in het Nederlands, kort en in gewone taal.

## Regels voor de hele ronde

- Volgorde: voorbereiding, testserver, terugweg oefenen, MCP-proef, app-builds, productie, rapport.
  Productie alleen als alles op de testserver geslaagd is.
- Mislukt een stap: stop, zet terug wat je veranderde, en meld wat er misging. Niet doorduwen, geen
  controle uitzetten, geen tweede poging op productie. Een mislukte app-build houdt productie niet
  tegen; een mislukte serverstap wel.
- Wachtwoorden, tokens en de inhoud van `.env` komen nooit in chat, uitvoer, log, commit of rapport.
  De testinloggegevens blijven op de NAS. Zet nooit `set -x` aan in een script dat ze leest.
- Jij keurt nooit zelf een voorstel goed, ook niet met de testinloggegevens. Dat doe ik in de browser.
- Klopt een pad, vlag of naam hieronder niet met de repo of de NAS, zoek het dan uit in de repo. Kom je
  er niet uit, stop dan en vraag het. Niet raden.
- Niets mergen, geen `--admin`, geen App Review, `/update-docs` niet draaien (dat zet de website live).
- Houd tijdens de ronde het rapport bij (stap 7), zodat een afgebroken sessie verder kan.

## 1. Voorbereiding

1. `git remote -v`. Zoek de remote die naar `github.com/michelknoop21/pleya` wijst; `origin` kan op
   deze Mac een andere server zijn. Haal `main` van die remote op.
2. `gh pr view 745 --repo michelknoop21/pleya --json state,mergeCommit`. Niet `MERGED`: stop en zeg dat.
   Controleer met `git merge-base --is-ancestor` dat die mergecommit en `a60975cfd` (#744) in `main`
   zitten. Neem de kop van `main` als vaste SHA voor de hele ronde en controleer met
   `gh run list --commit <sha>` dat de CI erop groen is.
3. Maak de lijst van deze bundel: `git log --first-parent --oneline 7739bb64b..<sha>`. `7739bb64b` is de
   bron van build 471. Bij het schrijven van deze prompt waren dit de wijzigingen in app en server:
   - Server en web: #728, #729, #738 (G1), #745.
   - App: #736 snelkiezer iPhone, #737 en #741 verborgen bibliotheek, #739 profielpoort iPhone, #744
     iPhone XR en 11.
   Staat er meer op, lees die PR's en neem ze mee in builds, notities en controles.
4. Gebruik een schone, aparte release-worktree op een eigen branch vanaf die SHA. Kijk eerst met
   `git worktree list` of er al een release-worktree is die schoon en ongebruikt is. Raak werk in andere
   worktrees niet aan. `git status --short` moet leeg zijn.
5. `scripts/pleya-heavy status`. Wacht op ander werk; breek niets af. Zware opdrachten lopen via
   `scripts/pleya-heavy run --label <naam> -- ...`, de releasescripts gaan zelf in de wachtrij.
6. Schijfruimte: `df -h` voor de interne schijf en voor `/Volumes/SSD`. Is een van beide krapper dan
   30 GB, draai dan `scripts/prune_old_builds.sh` (eerst met `--dry-run`). Nog te krap: stop.
7. `gh auth status --hostname github.com` (nooit `--show-token`), `scripts/check_flutter_version.sh` en
   `ssh -o BatchMode=yes synology true` moeten slagen. Controleer dat `.env` in de release-worktree
   bestaat; zo niet, kopieer hem uit de hoofdcheckout zonder hem te tonen.

## 2. Testserver bijwerken

**Let op: zonder `PLEYA_INSTANCE=test` is productie het doel van `deploy-nas.sh`.** Schrijf de variabele
op dezelfde regel als de opdracht.

1. Stel vast waar de servers draaien. Op de NAS staat `docker` in `/usr/local/bin`. Lees van de
   containers `pleya-server-test` en `pleya-server` het label
   `com.docker.compose.project.working_dir` en `com.docker.compose.project.config_files`, de image
   (`{{.Image}}`) en `{{.State.Health.Status}}`. Noem het gevonden pad van productie in je rapport: de
   documenten noemen zowel `/volume1/docker` als `/volume1/pleya-private`.
   De test moet in `/volume1/docker/pleya-server-test` staan, want daar kijken de testscripts. Zo niet: stop.
2. Meet op de testdatabase (`docker exec pleya-server-test-db psql -U pleya -d pleya`) de hoogste
   `version` in `schema_migrations` en de aantallen in `users`, `libraries`, `media_items` en
   `watch_states`. Verwacht schema 38. Staat er al 39 of 40, dan is de oude image niet meer bruikbaar
   voor de oefening in stap 3: stop en meld het.
3. Bewaar de draaiende image: `docker tag <image-id> pleya-server-terugweg:test-<datum>`.
4. Controleer met `df -h` op de NAS dat er ruimte is voor minstens drie keer de databasegrootte
   (`pg_database_size`).
5. Rol uit vanuit de release-worktree:

   ```sh
   cd pleya_server && PLEYA_INSTANCE=test sh deploy-nas.sh
   ```

   Het einde moet `klaar (testinstance)` zeggen. Controleer daarna schema 40, dezelfde aantallen als
   vooraf, en in de tabel `backups` een rij met `trigger` `upgrade`, `status` `ok` en `schema_version` 38.
6. Draai `pleya_server/scripts/chain-smoke.sh`. De laatste regel moet `KETEN: alles groen` zijn.
7. Kopieer de upgrade-back-up uit de back-upmap van de test naar een eigen map met modus 700 op de NAS.
   De volgende test gooit de originelen even weg. Draai dan
   `pleya_server/scripts/offsite-restore-test.sh`. De laatste regel moet `OFF-SITE: alles groen` zijn.

## 3. De terugweg oefenen op de testserver

De migraties 0039 en 0040 maken de weg terug smal: een oude server start daarna niet meer op deze
database. Terug kan alleen met de back-up van vóór de upgrade plus de oude image. Het gewone Terugzetten
is hiervoor niet genoeg: de nieuwe server start dan vanzelf weer en migreert opnieuw. Oefen daarom deze
route hier; zonder geslaagde oefening gaat productie niet door.

`C` is de servercontainer, `DB` de databasecontainer, `TAR` de upgrade-back-up (schema 38), `W` een lege
map met modus 700 op de NAS.

1. Haal `manifest.json` en `database.sql.gz` uit `TAR` naar `W`. Controleer `schema_version` 38 en
   `gzip -t`. Klopt een van beide niet: niets veranderen en stoppen.
2. `docker update --restart=no $C`, controleer dat de policy `no` is, dan `docker stop $C`.
3. Zet de database opzij in plaats van haar te wissen, en laad de back-up in een lege:

   ```sh
   docker exec $DB psql -U pleya -d postgres -v ON_ERROR_STOP=1 \
     -c 'ALTER DATABASE pleya RENAME TO pleya_na_upgrade' \
     -c 'CREATE DATABASE pleya OWNER pleya'
   { echo 'DROP SCHEMA IF EXISTS public CASCADE;'
     gunzip -c "$W/database.sql.gz"
     echo 'UPDATE public.assistant_memory_states SET epoch = gen_random_uuid();'
   } | docker exec -i $DB psql -U pleya -d pleya --no-psqlrc --quiet \
     --single-transaction --set=ON_ERROR_STOP=1 --output=/dev/null
   ```

   De eerste en laatste regel van de invoer doet de server bij een gewone restore ook
   (`pleya_server/internal/backup/pg.go`). Gaat het laden mis: gooi de nieuwe lege database weg, geef de
   oude haar naam terug en stop.
4. Controleer schema 38 en vergelijk `users`, `libraries` en `watch_states` met `counts` in het manifest.
5. Start de oude image met een klein extra composebestand in `W`:

   ```yaml
   services:
     pleya-server:
       image: pleya-server-terugweg:test-<datum>
   ```

   Voer dit uit in de map van de instance. Gebruik dezelfde composebestanden als de uitrol (het label uit
   stap 2.1) en zet dit bestand erachter:
   `docker compose -f ... -f "$W/<bestand>" up -d --no-build --no-deps --pull never pleya-server`.
6. Controleer `readyz` op `127.0.0.1:8833`, schema nog steeds 38, de container op de oude image, policy
   weer `unless-stopped`, en geen fouten in het log.
7. Rol de testserver opnieuw uit met `PLEYA_INSTANCE=test` en draai `chain-smoke.sh` nog eens. Is alles
   groen, verwijder dan de testdatabase `pleya_na_upgrade`.

## 4. Proef met een echte MCP-client (S16.6)

De client is een aparte `claude -p`, niet jijzelf. Hij krijgt alleen een API-token van de testserver.

1. De server luistert alleen op de NAS zelf en `ssh -L` wordt daar geweigerd.
   `pleya_web/scripts/nas-tunnel.ts` lost dat op, maar **wijst vast naar poort 8832, dus naar productie.**
   Maak een kopie buiten de repo, vervang daarin elke `8832` door `8833` (controleer met `grep`; de
   standaardpoort wordt dan 18833) en start de kopie met `bun run`. Bewijs dat je op de test zit: het
   server-ID (`server.id`) in `/pleya/v1/info` via `http://127.0.0.1:18833` is gelijk aan dat van poort 8833 op de NAS
   en anders dan dat van 8832.
2. Maak een script dat op de NAS draait (`ssh synology 'sh -s'`, zelfde opzet als `chain-smoke.sh`), daar
   inlogt met `test-credentials.txt`, en dan:
   - `PATCH /settings` met `{"mcp_enabled":true}`; onthoud hoe het stond;
   - `POST /auth/api-tokens` met naam `mcp-proef-bundel-1`, `scope` `admin`, `expires_in_days` 1;
   - hetzelfde met naam `mcp-leesproef-bundel-1` en `scope` `read`.
   Stuur het antwoord rechtstreeks naar een bestand buiten de repo (`umask 077`). Maak daar per token een
   MCP-configuratie van met `type` `http`, `url` `http://127.0.0.1:18833/mcp` en de header
   `Authorization: Bearer ...`. Toon die bestanden niet.
3. Draai de client vanuit een lege map: `claude -p "<opdracht>" --mcp-config <bestand>
   --strict-mcp-config --allowedTools "mcp__pleya" --output-format stream-json --verbose`, met de uitvoer
   naar een bestand buiten de repo. Controleer de vlaggen met `claude --help`.
4. Lezen: laat de client met beide tokens de tools opvragen en `listLibraries` aanroepen. De bibliotheken
   moeten gelijk zijn aan die van het testaccount. Laat hem met het leestoken `createPlaylist`
   voorbereiden: dat moet geweigerd worden.
5. Vraag mij of ik tien minuten heb voordat je iets voorbereidt; een voorstel verloopt na ongeveer
   15 minuten. Geef me dan dit:
   - open `http://127.0.0.1:18833/server/approvals`;
   - lees de inloggegevens zelf met
     `ssh synology cat /volume1/docker/pleya-server-test/test-credentials.txt` in een eigen terminal;
   - vergelijk wat er staat met wat jij zegt dat het moet zijn, en klik op Goedkeuren, niet op Nu
     uitvoeren.
6. Doe met het beheertoken drie rondes, één tegelijk:
   - klasse A: `createPlaylist`, titel `MCP-proef bundel 1`;
   - klasse A2: `deletePlaylist` van die ene afspeellijst (het scherm vraagt een extra bevestiging);
   - klasse B: `recheckStorageRoots`.
   Per ronde: de client bereidt voor. Er is dan nog niets veranderd, en `executeOperation` geeft
   `operation.not_approved`. Probeer één keer zelf goed te keuren met het API-token
   (`POST /management/operations/<id>/approve`): dat geeft `operation.approval_channel_forbidden`. Dan klik
   ik. Daarna voert de client uit en controleer je het resultaat. Een tweede `executeOperation` mag niets
   extra doen.
7. Omweg via REST: `POST /pleya/v1/storage/roots/recheck` met het beheertoken moet
   `403 operation.approval_required` geven. Lees de header uit een bestand (`curl -H @bestand`), niet van de
   opdrachtregel.
8. Klasse C blijft dicht zonder HTTPS-adres. Controleer dat de testserver geen `web_origin` met `https`
   heeft. Laat de client `patchSettings` voorbereiden met de huidige `server_name`: dat geeft
   `operation.secure_context_required`. Laat mij `http://127.0.0.1:18833/server/passkeys` openen; daar moet
   staan: "Kan niet via deze verbinding." Vraag wat ik zie. Zet hiervoor geen HTTPS aan en wijk niet uit
   naar productie.
9. Audit: lees `GET /audit` met de testinlog op de NAS. Bij de drie rondes horen `prepareOperation` en
   `executeOperation` met bron `mcp`, en `approveOperation` met bron `http`. De geweigerde pogingen staan er
   als `denied`.
10. Intrekken: `DELETE /sessions/<token-id>` voor beide tokens, met de testinlog op de NAS. De client moet
    daarna een 401 krijgen. Zet `mcp_enabled` terug zoals het stond, stop de tunnel en verwijder de bestanden
    met tokens. Zoek in je uitvoer en rapport naar `plyat1_`: dat mag nergens meer staan.

## 5. App-builds

1. **iPhone 11 of XR op de simulator** (#744). Zoek met `xcrun simctl list devicetypes` en
   `xcrun simctl list runtimes -j` een geïnstalleerde runtime die iPhone 11 of iPhone XR ondersteunt. Is die
   er niet, installeer dan niets en noteer dit als ontbrekend bewijs. Anders: maak zo'n simulator, start hem,
   zet `PLEYA_VERIFY_IOS_UDID` op zijn UDID en draai vanuit `pleya_verify/runner`:
   `dart run bin/verify.dart run ../scenarios/ios.library.quick-picker.yaml --json` en daarna hetzelfde met
   `ios.glass.tabbar.yaml`. Beide moeten `PASS` geven. Bekijk de schermbeelden zelf: het moet de
   iPhone-weergave zijn, niet die van de iPad.
2. **TestFlight.** Alleen de geraakte platforms: iOS, tvOS en macOS. De Mac hoort erbij omdat #741 in de
   gedeelde Home-code zit. Controleer dit tegen de lijst uit stap 1.3 en pas het zo nodig aan. Vanuit de
   schone release-worktree, op de vaste SHA:

   ```sh
   scripts/testflight_release.sh beta platforms:ios,tvos,macos
   ```

   Zo krijgen alle drie één buildnummer. Draai geen losse lanes na elkaar. Het script zet het nummer in
   `pubspec.yaml`, commit dat op de releasebranch en pusht naar `origin`. Noteer nummer, SHA en uitkomst per
   platform. De interne testgroep krijgt de build automatisch.
3. **Notities.** `docs/RELEASES.md` heeft nog geen sectie voor build 471 (bron `7739bb64b`, inhoud #722, #723
   en #724). Schrijf die, en een sectie voor de nieuwe build, op de bewijsbranch uit stap 7, in het Engels en
   in de vorm van de bestaande secties. Draai vanuit die worktree `fastlane notes build:<nummer>`; de
   `.env`-regel uit stap 1.7 geldt ook daar.
4. **Apple TV.** Volg de skill `pleya-tvbuild` (`.claude/skills/pleya-tvbuild/SKILL.md`) vanaf dezelfde bron,
   met een eigen, hoger buildnummer. Zet `scripts/pleya-heavy run --label tvbuild --` voor de `xcodebuild`.
   Doe de controles achteraf uit de skill. Vraag mij dan: open de app, kijk of Home normaal laadt en je nog
   ingelogd bent. Dat is geen acceptatie; vink geen registerrijen af.

## 6. Productie

Alleen als stap 2, 3 en 4 volledig geslaagd zijn. Op productie draai je geen proeven: geen
`chain-smoke.sh`, geen hersteltest via een script, geen MCP-proef.

1. Meet hetzelfde als in stap 2.2, nu op `pleya-server-db`, met alleen leesopdrachten. Verwacht schema 38.
   Bewaar de draaiende image als `pleya-server-terugweg:prod-<datum>`. Controleer de ruimte op de NAS.
2. Vraag mij: open Pleya Web op de echte server, `/admin/diagnostics/maintenance`, klik op **Nu een back-up
   maken**, wacht tot hij klaar is en klik bij die back-up op **Hersteltest**. Vraag meteen of er iemand kijkt.
   Zo ja, wacht met uitrollen.
3. Controleer alleen-lezen in `backups` en `backup_restore_tests`: `trigger` `manual`, van vandaag, beide
   `status` `ok`, `titles_found` gelijk aan `titles_expected`, en de tar staat echt in de back-upmap. Is een
   van deze niet waar: stop.
4. Maak naast de gewone back-ups een map met modus 700 op de NAS, met een kopie van die tar, `.env`, de
   composebestanden en `data/config`, met behoud van rechten. Toon de inhoud niet.
5. Zeg in één zin dat je begint en dat de server even weg is. Rol uit vanuit dezelfde release-worktree en SHA, met de map die je in stap 2.1 voor productie vond:

   ```sh
   cd pleya_server && PLEYA_INSTANCE=prod PLEYA_DEPLOY_ROOT=<bovenliggende map uit stap 2.1> sh deploy-nas.sh
   ```

6. Controleer: `readyz` op 8832, schema 40, de vier aantallen niet lager dan vooraf, een nieuwe
   `upgrade`-back-up met `status` `ok`, container `healthy`, geen fouten in het log, en de regel dat
   `pleya-tunnel` aan `pleya-server_default` hangt. `https://web.pleya.app/pleya/v1/info` moet antwoorden.
   Vraag mij of Pleya Web en de app normaal werken. Laat MCP op productie staan zoals het stond; zet het niet
   aan.
7. Is iets hiervan niet goed: voer meteen de geoefende terugweg uit stap 3 uit met de productiecontainers, de
   nieuwste `upgrade`-back-up (schema 38; is die er niet, de back-up van punt 3) en `prod-<datum>`. Controleer
   dezelfde punten met schema 38. Wat na die back-up veranderde, zoals kijkstatus, is dan weg; zeg dat erbij.
   Hangt alleen de tunnel niet, dan is dat geen reden om terug te gaan: volg `pleya_server/README.md`.
8. Laat na een geslaagde uitrol de oude image, de map uit punt 4 en de back-ups staan. Na een terugweg blijft
   ook `pleya_na_upgrade` staan.

## 7. Bewijs en afsluiting

1. Maak een aparte worktree met een eigen branch vanaf `main` en schrijf `docs/qa/<datum>-bundel-1-g1.md`,
   hooguit twee pagina's: SHA, wat per stap gedaan en gezien is, buildnummers per platform, de drie
   MCP-rondes met tijdstip en uitkomst, schema en aantallen voor en na, de terugweg, en wat niet bewezen is
   (echte passkey, klasse C over HTTPS, toestelcontroles). Geen tokens, wachtwoorden, IP-adressen,
   filmtitels of gebruikersnamen. Schermbeelden alleen als er niets privé op staat.
2. Zet `pubspec.yaml` op die branch op het hoogste gebruikte buildnummer (`scripts/bump_build_number.sh --to
   <nummer>`). Werk de rijen S16.1 tot en met S16.6 in `docs/PLEYA-SERVER-MASTERLIST.md` alleen bij met wat je
   echt gezien hebt, en verwijs naar het rapport. Draai `scripts/masterlist_counts.sh --check`.
3. Open een **draft-PR** naar `main` op GitHub, met `Roadmap: C-05/S16, A-03, A-04, A-09`. Niet mergen.
4. Vertel me in gewone taal: wat er nu draait op test, op productie en op de toestellen, wat ik nog moet
   bekijken ([toestelcontroles](../../../unified-2026-closure.md#toestelcontroles-bundel-1)), en wat niet
   gelukt is.
