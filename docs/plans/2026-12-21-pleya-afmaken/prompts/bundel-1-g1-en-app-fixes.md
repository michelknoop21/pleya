# Bundel 1: G1 en de app-fixes van 21 en 22 december

**Voorwaarde: pas gebruiken als PR #745 (het akkoordscherm in Pleya Web) gemerged is.** De sessie
controleert dat zelf en stopt anders.

Roadmap: C-05/S16 (G1), A-03, A-04 en A-09. Zet je Mac aan en ontgrendeld, de Apple TV aan, en plak
alles onder de lijn in een nieuwe Claude Code-sessie in je Pleya-map.

Wat jij doet, als de sessie erom vraagt:

1. **Drie keer goedkeuren** op de testserver (ongeveer tien minuten, achter elkaar). De sessie geeft
   je het adres. Je logt daar eerst in; de inloggegevens lees je zelf in je eigen terminal, niet in de
   chat. Bij het verwijderen van de testlijst vraagt het scherm twee keer om akkoord. Daarna open je nog
   één pagina en zeg je wat er staat.
2. **Twee knoppen op je echte server:** een back-up maken en de hersteltest starten. Vlak voor de
   uitrol vraagt de sessie nog één keer je akkoord.
3. **Even kijken** naar de Apple TV, en of Pleya Web en de app na de uitrol normaal werken.

Gaat het op productie mis en kost teruggaan gegevens van na de back-up, dan vraagt de sessie het jou
eerst. Alleen als de server helemaal niet werkt, zet hij hem zonder vragen terug.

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
  controle uitzetten, geen tweede uitrol op productie. Voor de servers bepaalt de beslisboom in stap 3 wat
  je terugzet; begin daar altijd met lezen. Een mislukte app-build houdt productie niet tegen; een
  mislukte serverstap wel.
- Laat een server nooit uit staan. Elke stap die hem stopt, eindigt met een draaiende server, restartpolicy
  `unless-stopped` en een groene `readyz`.
- Wachtwoorden, tokens en de inhoud van `.env` komen nooit in chat, uitvoer, log, commit of rapport.
  De testinloggegevens blijven op de NAS. Zet nooit `set -x` aan in een script dat ze leest.
- Draai op de NAS nooit een volledige `docker inspect`, geen `docker compose config` en geen `env` in een
  container: die tonen wachtwoorden en sleutels. Gebruik `docker inspect --format` met alleen de velden die
  hier genoemd zijn.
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
   zitten. Neem de kop van `main` als vaste SHA voor de hele ronde. Kijk met
   `gh run list --repo michelknoop21/pleya --commit <sha>` naar `CI - Sanity Checks`,
   `CI - Server en Web` en `Pleya Verify`: alle drie moeten groen zijn. Loopt er nog een, wacht dan (een
   half uur is normaal). Rood is stoppen; afgebroken telt niet als groen.
3. Maak de lijst van deze bundel: `git log --first-parent --oneline 7739bb64b..<sha>`. `7739bb64b` is de
   bron van build 471. Bij het schrijven van deze prompt waren dit de wijzigingen in app en server:
   - Server en web: #728, #729, #731 (in de server alleen besluitnummers in commentaar en README), #738
     (G1), #745.
   - App: #736 snelkiezer iPhone, #737 en #741 verborgen bibliotheek, #739 profielpoort iPhone, #744
     iPhone XR en 11.
   Mogelijk staan ook #743 (inlog Apple TV), #747 (detailpagina's) en #748 (spelerpaneel iPhone) erop.
   Alleen wat in deze lijst staat telt mee. Een open PR neem je niet mee en noem je niet als geleverd.
   Per extra PR:
   - bepaal uit de gewijzigde bestanden welke platforms geraakt zijn;
   - noem de wijziging in de notities van de nieuwe build, als een gebruiker er iets van merkt;
   - zorg voor een rij bij de toestelcontroles van bundel 1 in `docs/unified-2026-closure.md`. Voor #743,
     #747 en #748 staan ze klaar: haal op de bewijsbranch "geldt pas als de PR gemerged is" weg. Voor een
     andere PR maak je zelf een rij uit wat daar nog niet bewezen is. Elke rij blijft HARDWARE OPEN;
   - zet het roadmap-ID van die PR bij de draft-PR uit stap 7.

   **Een extra PR die de server raakt, gaat niet zomaar mee.** Dat is elke PR buiten het rijtje "Server en
   web" die iets wijzigt in `pleya_server` of een migratie meebrengt. De terugweg in stap 3 is geschreven en
   geoefend voor schema 38 naar 40. Kies dan de laatste commit van `main` van vóór die PR als vaste SHA, als
   #745 en #744 daar wel in zitten, doe punt 2 en 3 daarvoor opnieuw en meld wat er niet meegaat.
   Kan dat niet: stop en meld het. Controleer in elk geval dat `0040` de hoogste migratie is in
   `pleya_server/internal/migrate/sql`; zo niet, dan geldt hetzelfde.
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
   (`{{.Image}}`), `{{.State.Health.Status}}` en `{{.HostConfig.RestartPolicy.Name}}`. Noem het gevonden pad
   van productie in je rapport: de documenten noemen zowel `/volume1/docker` als `/volume1/pleya-private`.
   De test moet in `/volume1/docker/pleya-server-test` staan, want daar kijken de testscripts. Zo niet: stop.
2. Meet op de testdatabase (`docker exec pleya-server-test-db psql -U pleya -d pleya`) de hoogste
   `version` in `schema_migrations` en de aantallen in `users`, `libraries`, `media_items` en
   `watch_states`. Noteer ook het aantal titels zonder ouder (`parent_id IS NULL`). Verwacht schema 38.
   Staat er al 39 of 40, dan is de oude image niet meer bruikbaar voor de oefening in stap 3: stop en meld het.
3. Bewaar de draaiende image: `docker tag <image-id> pleya-server-terugweg:test-<datum>`. Vergelijk ook
   `git diff --stat 7739bb64b <sha> -- 'pleya_server/compose*.yaml' pleya_server/Dockerfile`.
   Is dat niet leeg, bewaar dan de composebestanden die nu op de NAS staan en gebruik die in tak B en C.
4. Controleer met `df -h` op de NAS dat er ruimte is voor minstens vier keer de databasegrootte
   (`pg_database_size`).
5. Oefen eerst **tak B** uit stap 3 op deze testserver: hij staat nog op schema 38, dus start hem opnieuw met
   het extra composebestand en de image van punt 3. Lukt dat niet, dan werkt de kleinste terugweg niet:
   breng de test terug met de gewone composebestanden en stop.
6. Kijk vlak voor de uitrol of de worktree nog klopt: `git status --short` is leeg en
   `git diff --quiet <sha> -- pleya_server pleya_web` geeft 0. Het script stuurt namelijk wat er in de map
   staat, zonder dit zelf te controleren. Rol dan uit vanuit de release-worktree:

   ```sh
   cd pleya_server && PLEYA_INSTANCE=test sh deploy-nas.sh
   ```

   Het einde moet `klaar (testinstance)` zeggen. Controleer daarna schema 40, dezelfde aantallen als
   vooraf, en in de tabel `backups` een rij met `trigger` `upgrade`, `status` `ok` en `schema_version` 38.
   Stopt het script met een fout, volg dan de beslisboom in stap 3: het wacht maar ongeveer een minuut op
   `readyz`, en de back-up of migratie kan dan nog lopen.
7. Draai `pleya_server/scripts/chain-smoke.sh`. De laatste regel moet `KETEN: alles groen` zijn.
8. Kopieer de upgrade-back-up uit de back-upmap van de test naar een eigen map met modus 700 op de NAS.
   De volgende test gooit de originelen even weg. Bestaat `/volume1/docker/pleya-server-test-offsite-sim`
   al van een vorige keer, hernoem die map dan (niet wissen). De test vergelijkt alle back-ups in beide
   mappen; oude kopieën die de server zelf al heeft opgeruimd maken hem anders onterecht rood. Draai dan
   `pleya_server/scripts/offsite-restore-test.sh`. De laatste regel moet `OFF-SITE: alles groen` zijn.

## 3. De terugweg: beslisboom en oefening

De migraties 0039 en 0040 maken de weg terug smal: een oude server start daarna niet meer op deze database.
Is er al gemigreerd, dan kan terug alleen met de back-up van vóór de upgrade plus de oude image, en dan is
alles van na die back-up weg. Is er niet gemigreerd, dan is de oude image genoeg. Kijk dus altijd eerst.

**Eerst alleen lezen.** Welke image draait de servercontainer (`{{.Image}}`), draait hij
(`{{.State.Status}}`, `{{.RestartCount}}`), wat zegt `readyz`, wat zegt het log, en welk schema heeft de
database. Is de databasecontainer zelf gestopt: alleen `docker start` en opnieuw lezen. Bestaat de
servercontainer niet meer maar de database wel, dan is dat geen leesfout: schema 38 is tak B, schema 39 of
40 is tak C, en `docker stop` en `docker start` van die container sla je over. Moet er dan toch een nieuwe
server terug, start hem zoals in tak C, punt 8. Lukt lezen echt niet: niets aanraken, melden en vragen.

| Wat je ziet | Wat je doet |
|---|---|
| **A.** De oude container draait nog, schema 38 | De uitrol is niet begonnen. Niets terugzetten. |
| **Wachten.** Nieuwe container, het log laat zien dat de back-up of migratie loopt en er is geen fout | Elke 30 seconden opnieuw kijken, hooguit 30 minuten. Niet stoppen of herstarten. Loopt het dan nog: mij vragen. |
| **Nog even wachten.** Schema 40, de container draait, geen fout en geen herstarts, maar nog niet gereed | Nog vijf minuten blijven kijken. Pas daarna is het tak C. |
| **B.** Schema 38, en de server is niet gereed of herstart steeds | Alleen de oude image terug. De database blijft zoals hij is. |
| **C.** Schema 39 of 40, en de server wordt niet gereed of mist gegevens | Volledige terugweg. |
| **D.** De server is gereed en de gegevens kloppen, maar er is iets anders: één fout in het log, `web.pleya.app` onbereikbaar, de tunnel hangt niet | Niets terugzetten. Melden wat je ziet en mij laten kiezen. Voor de tunnel: `pleya_server/README.md`. |

"Mist gegevens" betekent: minder gebruikers, bibliotheken of kijkstatussen dan vooraf. Een paar titels
verschil na de scan bij het opstarten is tak D.

**Eerst vragen.** Tak C gooit weg wat er na de back-up veranderde: kijkstatus, instellingen, nieuwe
gebruikers. Werkt de server nog en mist hij alleen gegevens, laat hem dan draaien, vertel me wat er weg is en
wat er door teruggaan bij komt, en wacht op mijn antwoord. Alleen als hij helemaal niet werkt, ga je meteen
terug.

**Elke tak eindigt zo:** de server draait, `readyz` is groen, het schema past bij de image, de policy is
`unless-stopped`, en je meldt welke tak het was. Buiten de oefening stop je daarna met de ronde. Lukt
groen niet, dan heeft niemand een server: meld dat meteen en als eerste, met de laatste logregels.

**Meld na tak B of C ook dit:** de nieuwe code staat nog klaar op de NAS. Een gewone `docker compose up` start
de nieuwe versie en migreert opnieuw. Niemand mag dat dus draaien zonder het extra composebestand uit tak B.
Bewaar dat bestand en zet het pad in het rapport.

`SRV` is de servercontainer, `DB` de databasecontainer, `TAR` de upgrade-back-up (schema 38). `W` is een lege
map met modus 700 op `/volume1`, naast de map van de instance. Nooit onder `/tmp`: die is op de NAS te klein.

**Tak B, alleen de oude image.**

1. `docker stop $SRV`. Lees het schema nog een keer. Is het nu 39 of 40, dan heeft hij net nog gemigreerd:
   `docker start $SRV` en begin opnieuw bij het lezen.
2. Zet in `W` een klein extra composebestand:

   ```yaml
   services:
     pleya-server:
       image: pleya-server-terugweg:<test of prod>-<datum>
   ```

   Voer dit uit in de map van de instance, met dezelfde composebestanden als de uitrol (het label uit
   stap 2.1) en dit bestand erachter:
   `docker compose -f ... -f "$W/<bestand>" up -d --no-build --no-deps --pull never pleya-server`.
3. Controleer het einde hierboven, met schema 38 en de oude image.

**Tak C, volledig terug.** Laad de back-up eerst naast de draaiende database. Gaat dat mis, dan is er nog
niets veranderd.

1. Controleer of er al een database `pleya_terug` of `pleya_na_upgrade` bestaat. Zo ja: niet wissen, maar
   gebruik hieronder overal een naam met de datum erachter, en meld het.
2. Haal `manifest.json` en `database.sql.gz` uit `TAR` naar `W`. Controleer `schema_version` 38 en
   `gzip -t`, en pak dan uit naar `$W/database.sql`. Doe dat in een losse stap: breekt uitpakken in een pijp
   af, dan bewaart `psql` toch een halve database.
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
   omdat de verbinding wegviel, verwijder dan `pleya_terug` en begin opnieuw bij dit punt. De aantallen
   kunnen dan kloppen terwijl sleutels en controles ontbreken.
4. Controleer in `pleya_terug` schema 38 en vergelijk `users`, `libraries` en `watch_states` met `counts` in
   het manifest. Vergelijk `counts.titles` alleen met titels zonder ouder, niet met heel `media_items`: het
   manifest telt afleveringen en seizoenen niet mee.
5. **Mislukt punt 2, 3 of 4:** verwijder `pleya_terug` en laat de container en `pleya` met rust. Is er nog een
   tweede goede back-up van schema 38 (op productie die uit stap 6.4), probeer het daar één keer mee. Mislukt
   ook die: `docker start $SRV`, controleer policy en `readyz`, en meld het. Er is dan niets verloren.
6. Is het laden goed: `docker stop $SRV` en wissel de namen in één transactie, zodat het helemaal lukt of
   helemaal niet:

   ```sh
   docker exec $DB psql -U pleya -d postgres --single-transaction -v ON_ERROR_STOP=1 \
     -c 'ALTER DATABASE pleya RENAME TO pleya_na_upgrade' \
     -c 'ALTER DATABASE pleya_terug RENAME TO pleya'
   ```

   Mislukt dit: er is niets gewisseld. `docker start $SRV`, controleer policy en `readyz`, en meld het.
7. Start de oude image zoals in tak B, punt 2, en controleer het einde met schema 38.
8. Wordt de oude image niet gereed, lees dan het log. Werkte de nieuwe server hiervoor nog wel, stop dan de
   container, wissel de namen terug (`pleya` naar `pleya_terug`, `pleya_na_upgrade` naar `pleya`) en start de
   nieuwe image met de gewone composebestanden, zonder het extra bestand en met dezelfde vlaggen. Werkte de
   nieuwe ook niet, laat de oude image dan aan staan en meld het meteen.

Na tak C moeten toestellen die na de upgrade hun inlog vernieuwden waarschijnlijk opnieuw inloggen.
Meldingen op de telefoon kunnen stil blijven tot de app zich opnieuw aanmeldt, want die registraties zitten
niet in de back-up. Zeg dat erbij. Wis `$W/database.sql` als je klaar bent. Laat `pleya_na_upgrade` op
productie staan: daar staan de wijzigingen van na de back-up nog in.

**Oefenen op de testserver.** Zonder geslaagde oefening gaat productie niet door. Tak B deed je in stap 2.5.
Doe nu tak C op de testserver, die op schema 40 staat, met de kopie uit stap 2.8:

1. Laat het laden één keer mislukken: zet `SELECT 1/0;` als extra laatste regel in de invoer van punt 3. `psql`
   moet een fout geven, `pleya_terug` moet leeg blijven, en `readyz` op `127.0.0.1:8833` moet de hele tijd
   groen zijn. Verwijder `pleya_terug` weer.
2. Doe dan tak C helemaal, punt 1 tot en met 7. Noteer hoe lang de server weg was.
3. Rol de testserver opnieuw uit met `PLEYA_INSTANCE=test` en draai `chain-smoke.sh` nog eens. Is alles groen,
   verwijder dan op de testserver `pleya_na_upgrade`.

Tak A, wachten en D oefen je niet; daar verander je niets.

## 4. Proef met een echte MCP-client (S16.6)

De client is een aparte `claude -p`, niet jijzelf. Hij krijgt alleen een API-token van de testserver.

1. De server luistert alleen op de NAS zelf en `ssh -L` wordt daar geweigerd.
   `pleya_web/scripts/nas-tunnel.ts` lost dat op, maar **wijst vast naar poort 8832, dus naar productie.**
   Maak een kopie buiten de repo, vervang daarin elke `8832` door `8833` (controleer met `grep`; de
   standaardpoort wordt dan 18833) en start de kopie met `bun run`. Bewijs dat je op de test zit: het
   server-ID (`server.id`) in `/pleya/v1/info` via `http://127.0.0.1:18833` is gelijk aan dat van poort 8833 op de NAS
   en anders dan dat van 8832.
2. Maak een script dat op de NAS draait (`ssh synology 'sh -s'`), daar inlogt met `test-credentials.txt`, en
   dan:
   - `PATCH /settings` met `{"mcp_enabled":true}`; onthoud hoe het stond;
   - `POST /auth/api-tokens` met naam `mcp-proef-bundel-1`, `scope` `admin`, `expires_in_days` 1;
   - hetzelfde met naam `mcp-leesproef-bundel-1` en `scope` `read`.
   Neem de manier van inloggen niet over uit `chain-smoke.sh`: die zet wachtwoord en token in de proceslijst.
   Laat `jq` het bestand zelf lezen en schrijf de aanvraag en de header naar tijdelijke bestanden
   (`umask 077`, wissen bij het einde); geef die aan `curl` met `-d @bestand` en `-H @bestand`:

   ```sh
   jq -Rn '[inputs | capture("^(?<key>user|pass)[:=] *(?<value>.*)$")] | from_entries
     | {username: .user, password: .pass}' test-credentials.txt > "$TMP/login.json"
   ```

   Stuur het antwoord met de tokens rechtstreeks naar een bestand buiten de repo (`umask 077`). Het token zelf
   staat in het veld `secret`; `token.id` heb je nodig om het in te trekken. Maak per token een
   MCP-configuratie met één server die `pleya` heet (anders past `mcp__pleya` hieronder niet), `type` `http`, `url`
   `http://127.0.0.1:18833/mcp` en de header `Authorization: Bearer ...`. Toon die bestanden niet.
3. Draai de client vanuit een lege map: `claude -p "<opdracht>" --mcp-config <bestand>
   --strict-mcp-config --allowedTools "mcp__pleya" --output-format stream-json --verbose`, met de uitvoer
   naar een bestand buiten de repo. Controleer de vlaggen met `claude --help`.
4. Lezen: laat de client met beide tokens de tools opvragen en `listLibraries` aanroepen. De bibliotheken
   moeten gelijk zijn aan die van het testaccount. Laat hem met het leestoken `createPlaylist`
   voorbereiden: dat moet geweigerd worden.
5. **Een verzonnen veld wordt geweigerd.** Dit moet de server doen, niet de client, dus doe het met een gewone
   aanvraag op de NAS. Tel eerst de voorstellen (`GET /management/operations`) en de regels in `GET /history`
   van het testaccount. Stuur dan met het beheertoken `POST /management/operations` met `capability`
   `clearHistory`, een `idempotency_key` van minstens 16 tekens en `params`
   `{"body":{"verzonnen_veld":true}}`. Dat moet `400` geven, met een melding over de params. Tel
   opnieuw: er is geen voorstel bij en de geschiedenis is gelijk. De geschiedenis van het testaccount wordt hierbij
   niet gewist, want er wordt niets goedgekeurd of uitgevoerd. Ontstaat er toch een voorstel, annuleer het
   (`POST /management/operations/<id>/cancel`), laat mij het niet goedkeuren en stop: de stap is mislukt.
6. Vraag mij of ik tien minuten heb voordat je iets voorbereidt; een voorstel verloopt na ongeveer
   15 minuten. Verloopt er een terwijl ik kijk, dan is dat geen fout: bereid het opnieuw voor. Kijk eerst in
   `pleya_web` hoe het scherm op deze SHA werkt en gebruik in je uitleg de knopnamen die daar staan. Geef me:
   - open `http://127.0.0.1:18833/server/approvals`;
   - lees de inloggegevens zelf met
     `ssh synology cat /volume1/docker/pleya-server-test/test-credentials.txt` in een eigen terminal;
   - vergelijk wat er staat met wat jij zegt dat het moet zijn, en geef alleen je goedkeuring. Uitvoeren doet
     de client, dus laat de knop daarvoor met rust. Is een knop even niet te gebruiken, wacht dan een paar
     tellen; dat is opzet.
   Heb ik toch zelf uitgevoerd, dan is de uitvoering door de client niet bewezen: doe die ronde opnieuw.
7. Doe met het beheertoken drie rondes, één tegelijk:
   - klasse A: `createPlaylist`, titel `MCP-proef bundel 1`;
   - klasse A2: `deletePlaylist` van die ene afspeellijst. Het scherm hoort hier een extra bevestiging te
     vragen; vraag mij of dat zo was;
   - klasse B: `recheckStorageRoots`.
   Per ronde: de client bereidt voor. Er is dan nog niets veranderd, en `executeOperation` geeft
   `operation.not_approved`. Probeer in de eerste ronde zelf goed te keuren met het API-token:
   `POST /management/operations/<id>/approve` met `{"preview_revision":"<uit de operation>"}`. Dat geeft
   `operation.approval_channel_forbidden`; zonder die body krijg je een gewone `400` en bewijs je niets. Dan
   keur ik goed. Daarna voert de client uit en controleer je het resultaat. Een tweede `executeOperation`
   geeft dezelfde uitkomst terug en doet niets extra.
8. Omweg via REST: `POST /pleya/v1/storage/roots/recheck` met het beheertoken moet
   `403 operation.approval_required` geven. Lees de header uit een bestand (`curl -H @bestand`), niet van de
   opdrachtregel.
9. Klasse C blijft dicht zonder HTTPS-adres. Controleer dat de testserver geen `web_origin` met `https`
   heeft. Laat de client `patchSettings` voorbereiden met de huidige `server_name`: dat geeft
   `operation.secure_context_required` en er ontstaat geen voorstel. Laat mij
   `http://127.0.0.1:18833/server/passkeys` openen. Het scherm moet duidelijk zeggen dat dit via deze
   verbinding niet kan, en geen passkey laten toevoegen. Vraag wat ik zie; de precieze woorden doen er niet
   toe. Zet hiervoor geen HTTPS aan en wijk niet uit naar productie.
10. Audit: lees `GET /audit` met de testinlog op de NAS. Verwacht:
    - per ronde een regel met de naam van de tool (`createPlaylist`, `deletePlaylist`, `recheckStorageRoots`)
      met bron `mcp`: dat is het voorbereiden. Daarna `approveOperation` met bron `http` en `executeOperation`
      met bron `mcp`. Alle drie met uitkomst `ok`. De naam `prepareOperation` zie je alleen bij voorbereiden
      via REST;
    - bij `recheckStorageRoots` ook één regel met bron `http` en uitkomst `ok`, vlak voor `executeOperation`.
      Dat is de goedgekeurde uitvoering zelf. De omweg uit punt 8 staat er apart als `denied`;
    - `denied` voor de goedkeurpoging met het token, de omweg via REST en het voorbereiden met het leestoken;
    - `failed` voor `executeOperation` vóór het akkoord en voor `patchSettings`: die gaven `409`;
    - een extra regel `ok` voor de tweede `executeOperation`. Dat is geen tweede uitvoering: de operation
      heeft maar één uitvoertijd en het resultaat is gelijk.
    Wijkt iets af, zoek het dan op in `audit.go`, `mcp.go` en `management_operations.go` in
    `pleya_server/internal/api/` voordat je het een fout noemt.
11. Intrekken: `DELETE /sessions/<token-id>` voor beide tokens, met de testinlog op de NAS. De client moet
    daarna een 401 krijgen. Zet `mcp_enabled` terug zoals het stond, stop de tunnel en verwijder de bestanden
    met tokens. Zoek in je uitvoer en rapport met `grep -rlE 'plyat1_[A-Za-z0-9_-]{20,}'`: dat mag niets
    vinden.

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
   in de vorm van de bestaande secties. Zet ze per platform op de build, vanuit die worktree (de `.env`-regel
   uit stap 1.7 geldt ook daar): `fastlane notes build:471 platform:ios` en
   `fastlane notes build:471 platform:appletvos`. Build 471 bestaat niet voor de Mac; zonder `platform:` wacht
   de lane daar een half uur op en eindigt hij rood. Voor de nieuwe build hetzelfde, alleen voor de platforms
   die gelukt zijn (`ios`, `appletvos`, `osx`).
4. **Apple TV.** *Noot van 24 december 2026: dit punt is geschiedenis en geldt niet meer. Toestelbuilds
   gaan alleen nog via TestFlight (`docs/DECISIONS.md`, anker
   `dec-xxx-altijd-testflight-en-ronde-zonder-michel`); doe het niet.* Volg de skill `pleya-tvbuild` (`.claude/skills/pleya-tvbuild/SKILL.md`) vanaf dezelfde bron,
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
5. Doe de controle uit stap 2.6 opnieuw. Na TestFlight staat er een commit met het buildnummer bovenop de
   vaste SHA; dat mag, zolang `pleya_server` en `pleya_web` gelijk zijn. Vraag mij
   nu uitdrukkelijk om akkoord, zeg erbij dat de server even weg is, en wacht op mijn antwoord. Zonder ja
   rol je niet uit. Duurde het antwoord langer dan een uur, kijk dan opnieuw of er iemand kijkt en of de
   back-up van vandaag is. Rol daarna uit met de map die je in stap 2.1 voor productie vond:

   ```sh
   cd pleya_server && PLEYA_INSTANCE=prod PLEYA_DEPLOY_ROOT=<bovenliggende map uit stap 2.1> sh deploy-nas.sh
   ```

6. Controleer: `readyz` op 8832, schema 40, `users`, `libraries` en `watch_states` niet lager dan vooraf,
   `media_items` ongeveer gelijk, een nieuwe `upgrade`-back-up met `status` `ok`, container `healthy`, policy
   `unless-stopped`, het log, en de regel dat `pleya-tunnel` aan `pleya-server_default` hangt.
   `https://web.pleya.app/pleya/v1/info` moet antwoorden. Vraag mij of Pleya Web en de app normaal werken.
   Laat MCP op productie staan zoals het stond; zet het niet aan.
7. Stopt het script met een fout, of klopt iets uit punt 6 niet: zet niet meteen iets terug. Ga naar de
   beslisboom in stap 3, begin met alleen lezen en volg de tak die past. Gebruik `pleya-server`,
   `pleya-server-db`, poort 8832, `prod-<datum>` en voor tak C de nieuwste `upgrade`-back-up met schema 38; is
   die er niet, dan die van punt 4. Bij verlies van gegevens vraag je het mij eerst, tenzij de server helemaal
   niet werkt. Rol daarna niet opnieuw uit.
8. Laat na een geslaagde uitrol de oude image, de map uit punt 4 en de back-ups staan. Na een terugweg blijft
   ook `pleya_na_upgrade` staan.

## 7. Bewijs en afsluiting

1. Maak een aparte worktree met een eigen branch vanaf `main` en schrijf `docs/qa/<datum>-bundel-1-g1.md`,
   hooguit twee pagina's: SHA, wat per stap gedaan en gezien is, buildnummers per platform, de drie
   MCP-rondes met tijdstip en uitkomst, schema en aantallen voor en na, de geoefende takken van de
   terugweg, en wat niet bewezen is (echte passkey, klasse C over HTTPS, toestelcontroles). Geen tokens,
   wachtwoorden, IP-adressen, filmtitels of gebruikersnamen. Schermbeelden alleen als er niets privé op staat.
2. Zet `pubspec.yaml` op die branch op het hoogste gebruikte buildnummer (`scripts/bump_build_number.sh --to
   <nummer>`). Werk de rijen S16.1 tot en met S16.6 in `docs/PLEYA-SERVER-MASTERLIST.md` alleen bij met wat je
   echt gezien hebt, en verwijs naar het rapport. Draai `scripts/masterlist_counts.sh --check`.
3. Open een **draft-PR** naar `main` op GitHub, met `Roadmap: C-05/S16, A-03, A-04, A-09` en de ID's
   van extra PR's uit stap 1.3. Niet mergen.
4. Vertel me in gewone taal: wat er nu draait op test, op productie en op de toestellen, wat ik nog moet
   bekijken ([toestelcontroles](../../../unified-2026-closure.md#toestelcontroles-bundel-1), met de rijen
   die je zelf toevoegde en zonder rijen van PR's die niet in deze build zitten), en wat niet gelukt is.
