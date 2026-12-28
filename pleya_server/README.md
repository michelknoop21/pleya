# Pleya Server

Een mediaserver in Go met Postgres, bedoeld om naast een bestaande Plex-container op een Synology NAS
te draaien. De roadmap staat in [docs/pleya-server-architecture.md](../docs/pleya-server-architecture.md);
dit bestand beschrijft wat er nu draait en hoe u het aan de praat krijgt.

**Stand: PS-4, catalogus plus afspelen en kijkstatus, met de meegeleverde webclient uit PS-3W.** De
server scant een bestandsboom, houdt de catalogus bij in Postgres, serveert
[Pleya Protocol v1](../docs/pleya-protocol-v1.md), levert mediabytes met volledige
HTTP-range-ondersteuning en is de bron van kijkstatus. Er is nog geen afspeelplan, geen
transcodering, geen metadata-provider en geen gebruikersmodel. Dat zijn PS-6, PS-8, PS-7 en PS-9, en
ze staan bewust niet half in.

Drie dingen aan PS-4 zijn een besluit en geen implementatiedetail, en ze staan alle drie in
[docs/DECISIONS.md](../docs/DECISIONS.md):

- **kijkstatus heeft een eigenaar** (DEC-049). Per gebruiker en item houdt de server een monotone
  `revision` bij, een eigenaarssessie en een lease. Eigendom wordt alleen verworven met
  `playback_started`; een achtergrondrapportage neemt de positie nooit stil over van het toestel
  waar iemand naar zit te kijken;
- **de `ETag` op `/stream` is zwak** (DEC-050). Pleya beheert de bestanden niet, dus er is geen
  byte-identiteitsgarantie. `If-Range` levert daarom altijd het hele bestand. Gewone `Range`
  verandert niet, en dat is het pad dat elke seek gebruikt;
- **de browser krijgt een streamsessie** (DEC-051), met een cookienaam per sessie zodat twee
  tabbladen elkaar niet breken, en met het geheim buiten de URL.

Sinds PS-3W zit [Pleya Web](../pleya_web/README.md) in dezelfde binary: een statische bundel op `/`,
achter de protocolroutes. Dat voegt geen endpoint en geen capability toe.
[DEC-046](../docs/DECISIONS.md#dec-046-pleya-web-is-een-protocolclient-en-co-distributie-geeft-geen-extra-rechten)
legt vast dat samen uitgeleverd worden geen extra rechten geeft: wat de webclient toont, gaat over
`/pleya/v1`, en dus kan de Flutter-client het morgen ook.

PS-0 (de Docker-fundering), PS-1 (het wire-contract), PS-2, PS-3 en PS-3W zijn gesloten en bevroren;
de afwijking die PS-0 aan de roadmap toevoegde staat in
[docs/pleya-server-ps0-proposal.md](../docs/pleya-server-ps0-proposal.md).

De Flutter-app praat er sinds PS-3 zelf mee, en speelt er sinds PS-4 ook vanaf. De speler autoriseert
met een header en niet met een token in de URL; het streamtoken in de querystring blijft over voor
externe spelers, die alleen een URL krijgen.

## Wat de server doet

Bij het opstarten migreert hij het schema, richt hij de bootstrap-identiteit in, en zet hij per
bibliotheek een scanronde in de wachtrij. Een ronde loopt de geconfigureerde roots af, bepaalt per
bestand of er iets te doen is, en analyseert alleen wat werkelijk veranderd is. Daarna is de
catalogus te doorbladeren met `curl`, of straks met de app.

Verandersdetectie werkt in drie lagen, uit [hoofdstuk 7.3](../docs/pleya-server-architecture.md#73-wat-de-scanner-elke-ronde-doet).
Laag 1 is één `stat` per bestand: is `(inode, size, mtime)` onveranderd, dan is er niets te doen.
Laag 2 is een hash over de eerste en de laatste megabyte plus de grootte, en die draait wanneer laag
1 iets ziet of wanneer de inode op deze mount niets betekent. Laag 3 is ffprobe, en die draait alleen
op wat laag 2 als gewijzigd aanmerkt.

Die tweede laag is nadrukkelijk geen bewijs van gelijkheid. Een hash over kop en staart zegt niets
over het middenstuk, en een remux kan precies dat veranderen. Hij beslist alleen of er verder gekeken
wordt; [hoofdstuk 7.2](../docs/pleya-server-architecture.md#72-drie-begrippen-die-niet-door-elkaar-mogen-lopen)
legt uit waarom dat onderscheid ertoe doet.

Een hernoemd of verplaatst bestand houdt zijn identiteit. Op een mount met bruikbare inodes gaat dat
via de inode; daarbuiten via de scan-signature, die op zo'n mount toch al voor elk bestand berekend
wordt. Het item, de versie en straks de kijkstatus verhuizen mee, want alleen de bestandsrij
verandert.

## Wat het schema draagt

Achttien tabellen, in negen migraties.

| Groep | Tabellen | Waarvoor |
| --- | --- | --- |
| Identiteit en auth | `server_instance`, `auth_owner`, `auth_refresh_tokens` | de bootstrap-identiteit uit specificatie 6.5, en niets daarbuiten |
| Catalogus | `libraries`, `storage_locations`, `media_items`, `media_versions`, `media_files`, `media_streams` | het domeinmodel uit hoofdstuk 7.1 |
| Werk | `jobs`, `scan_runs` | duurzame jobs en meetbare scanvoortgang |
| Kijkstatus | `watch_states` | het conflictmodel uit DEC-049, met de eigenaar in de rij |
| Streamsessies | `stream_sessions` | de browserkant van autorisatie uit DEC-051 |
| Gebruikers en rechten | `users`, `sessions`, `library_permissions` | vier rollen en de sessieketen uit PS-9 (DEC-119, DEC-123) |
| Beheer | `server_settings`, `admin_audit` | instellingen met een grens (S1.2); `admin_audit` wordt gevuld sinds S1.5 en bewaart negentig dagen |

Drie keuzes die uitleg verdienen, en die als [DEC-040](../docs/DECISIONS.md#dec-040-grouping-key-en-identiteit-zijn-twee-dingen-in-het-catalogusschema)
tot en met [DEC-043](../docs/DECISIONS.md#dec-043-de-inodebetrouwbaarheid-staat-per-root-in-de-database-en-wordt-gemeten-en-niet-aangenomen)
vastliggen.

**`grouping_key` heet bewust niet `identity_key`.** Hij doet één ding: een nieuw gevonden bestand aan
een bestaand item hangen. Een bestand dat al bekend is komt er nooit langs.

**`media_files` draagt elk pad dat de scanner volgt**, met een `role` die media, ondertitel en artwork
onderscheidt. De testbibliotheek telt 2601 videobestanden naast 5578 losse `.srt`-bestanden en 2923
`.jpg`-bestanden, en die sidecars hebben dezelfde goedkope detectie nodig als de media zelf.

**Detectiemetadata staat per veld in een `jsonb`-kolom**, met de drie statussen en vijf bronnen uit
[hoofdstuk 7.4](../docs/pleya-server-architecture.md#74-wat-ffprobe-wel-en-niet-betrouwbaar-zegt).
De lijn draagt het nog niet; dat komt in PS-6 bij de planner. Wat er niet gebeurt is interpreteren:
`color_transfer` en het Dolby Vision-configuratierecord gaan er rauw in zoals ffprobe ze geeft, want
er een HDR-oordeel van maken is planner-beleid.

**`watch_states` draagt het conflictmodel in zijn vorm** (DEC-049). Naast positie, gekeken-vlag en
teller staan er vijf kolommen die zeggen wie mag schrijven: `revision`, `owner_session_id`,
`owner_lease_until`, `last_explicit_at` en `last_explicit_kind`. Wie de canonieke positie bezit staat
dus in de rij en niet in de code die hem leest; dat omdraaien geeft een regel die per aanroeper
anders uitpakt.

**`stream_sessions` is de browserkant van autorisatie** (DEC-051). Kortlevend, gebonden aan één
subject en één versie, en de server bewaart het geheim niet: er staat een SHA-256 van, net als bij
een refreshtoken, zodat een databasedump geen speelbare sessies oplevert.

Wat er níét in staat: geen `play_history`, geen `play_sessions`, geen `user_item_data`, geen
`external_ids`, geen `metadata_candidates`, geen `transcode_sessions`. De tabellenlijst in hoofdstuk 17.2 beschrijft het hele v1-product en niet deze
fase. `play_history` is de opvallendste van de lijst: het masterplan wilde er geweigerde
kijkstatusevents in schrijven, en die tabel hoort bij PS-9P. PS-4 mag daar niet van afhangen, dus
een geweigerd event wordt beantwoord met de actuele toestand en gelogd, en verder niet bewaard.

## Wat er op de lijn zit

Achtenveertig operaties op eenenveertig paden. De eerste achttien zijn PS-2 tot en met PS-4, de acht
daarna PS-9, de twee daarna de serverinstellingen van S1.2, de vier daarna de serverdiagnostiek
van S1.3, de twee daarna `GET /users/me` en het overzicht van lopende streams uit S1.4, de
drie daarna de API-tokens en het auditlog van S1.5, de drie daarna de bibliotheek-CRUD van
S2.2, de twee daarna de opslagroots van S2.3 en de laatste zes scans en jobs van S2.4. S1.8 komt er niet bij: de refreshcookie is een modus op login en refresh en geen endpoint
ernaast.

| Endpoint | Klasse |
| --- | --- |
| `GET /pleya/v1/info` | publiek |
| `POST /pleya/v1/auth/setup`, `/auth/login`, `/auth/refresh` | publiek |
| `POST /pleya/v1/auth/stream-token` | geauthenticeerd |
| `GET /pleya/v1/server` | geauthenticeerd; voor een admin acht velden erbij |
| `GET /pleya/v1/libraries`, `/libraries/{id}/items` | geauthenticeerd; voor een admin drie velden erbij (S2.2) |
| `POST /pleya/v1/libraries`, `PATCH`/`DELETE /libraries/{id}` | admin |
| `POST /pleya/v1/libraries/{id}/adopt` | admin; neemt een bibliotheek uit `PLEYA_SERVER_LIBRARIES` over in de database, zelfde id en slug (S2.5); haal de regel daarna uit `.env` (zie stap 3) |
| `GET /pleya/v1/items/{id}`, `/items/{id}/children` | geauthenticeerd |
| `GET /pleya/v1/search`, `/hubs/{hub_id}` | geauthenticeerd |
| `GET /pleya/v1/artwork/{id}` | geauthenticeerd |
| `GET /pleya/v1/subtitles/{id}` | geauthenticeerd of met een streamtoken |
| `POST /pleya/v1/auth/stream-session` | geauthenticeerd |
| `GET /pleya/v1/stream/{version_id}` | geauthenticeerd, met een streamtoken, of met een streamsessie |
| `POST /pleya/v1/watch-state`, `GET /pleya/v1/watch-state` | geauthenticeerd |
| `POST /pleya/v1/users`, `PATCH`/`DELETE /users/{id}`, `PUT /users/{id}/permissions` | admin |
| `GET /pleya/v1/users` | geauthenticeerd, gefilterd op rol |
| `GET /pleya/v1/users/me` | geauthenticeerd; elke rol krijgt zichzelf |
| `POST /pleya/v1/auth/logout`, `GET /pleya/v1/sessions`, `DELETE /pleya/v1/sessions/{id}` | geauthenticeerd op de eigen sessies, admin op elke |
| `GET /pleya/v1/settings`, `PATCH /pleya/v1/settings` | admin |
| `GET /pleya/v1/server/environment`, `/server/log` | admin |
| `POST /pleya/v1/server/connectivity-check`, `/server/rotate-signing-key` | admin |
| `GET /pleya/v1/stream-sessions` | admin |
| `POST`/`GET /pleya/v1/auth/api-tokens` | geauthenticeerd op zichzelf, admin met `user_id` |
| `GET /pleya/v1/audit` | admin |
| `GET /pleya/v1/storage/roots`, `POST /pleya/v1/storage/roots/recheck` | admin |
| `POST /pleya/v1/libraries/{id}/scan` | admin; geeft 202 met de scan |
| `GET /pleya/v1/scans`, `/scans/{id}`, `GET /pleya/v1/jobs` | admin |
| `POST /pleya/v1/jobs/{id}/cancel`, `/jobs/{id}/retry` | admin |

Buiten het protocol staat er nog één route: `GET /` en elk pad dat geen bestand en geen protocolroute is levert
`index.html` van de webbundel. `/pleya/v1/*`, `/healthz` en `/readyz` houden altijd voorrang, en een
onbekend pad onder `/pleya/v1` krijgt de foutvorm van het protocol en geen pagina HTML.
`internal/web` en `internal/api/web_routes_test.go` toetsen dat.

Een API-token is geen apart credentialtype maar een rij in `sessions` met `kind = 'api'` (RB-20). Het
gaat als bearer mee zoals een accesstoken, wordt op zijn hash opgezocht in plaats van op een
handtekening geverifieerd, en wordt ingetrokken met `DELETE /sessions/{id}` zoals elk ander toestel.
Zijn bereik (`read`, `maintenance`, `admin`) kan nooit boven de rol van de eigenaar, en begrenst de
adminklasse ook wanneer de rol hem wel haalt.

Wat er nog niet is: `POST /playback/plan` (PS-6), transcode-sessies (PS-8), verzamelingen en
afspeellijsten (PS-9C), geschiedenis (PS-9P) en de rest van beheer die nog niet gebouwd is. Die geven een 404, en
`capabilities` in `/info` zegt hetzelfde: `browse`, `search`, `artwork`, `watch_state`,
`watch_state_ownership`, `stream_sessions`, `users`, `sessions`, `api_tokens`, `cookie_auth`,
`cookie_upgrade`, `refresh_attempt` en `administration` staan op `true`, en capabilities is leidend. `administration` staat aan sinds S1.6,
voor het beheeroppervlak van S1.2 tot en met S1.5; `cookie_auth` sinds S1.8.

Drie dingen aan `/stream` verrassen als je ze niet verwacht. Eén bereik per aanvraag levert een
`206`; **meerdere bereiken leveren het hele bestand als `200`**, want `multipart/byteranges` wordt
niet gebouwd en een `416` zou een speler breken die het toch probeert. **`If-Range` levert altijd
`200`**, omdat de validator zwak is (DEC-050) en RFC 9110 §13.1.5 dan geen deelantwoord toestaat. En
een versie die uit meer dan één bestand bestaat levert `409` met `library.version_multifile`: dat is
een geldige versie in het domeinmodel, en v1 begrenst alleen de levering.

## Installeren op een Synology NAS

### 1. Mappen aanmaken

Drie schrijfbare mappen met drie verschillende levensduren. Ze horen los van elkaar te staan: op één
volume neemt een vollopende transcode-scratch de database mee, en dan is de cache ook niet meer uit
een back-up te houden.

```sh
ssh synology
mkdir -p /volume1/docker/pleya-server/data/{config,cache,transcode,backups}
```

`data/backups` hoort het liefst op een andere schijf dan `data/config` en heeft dezelfde eigenaar
nodig. Wat erin komt en hoe je terugzet staat in
[`docs/pleya-server-operator-backup.md`](../docs/pleya-server-operator-backup.md).

| Map | Levensduur | In de back-up |
| --- | --- | --- |
| `data/config` | duurzaam, dit is de back-up-eenheid | ja |
| `data/cache` | herbouwbaar | nee |
| `data/transcode` | vluchtig, hoge churn | nee |
| `data/backups` | de back-ups zelf (S25) | n.v.t. |

In `data/config` komt ook de ondertekensleutel te staan, in `token-signing.key` met rechten 0600. Die
staat bewust niet in Postgres: een databasedump mag geen sessies opleveren. Raakt het bestand kwijt,
dan zijn alle uitstaande tokens ongeldig en logt iedereen opnieuw in; de catalogus blijft ongemoeid.

### 2. Uw uid en gid opzoeken

```sh
id
# uid=1026(Michel) gid=100(users) ...
```

Op deze NAS is dat `1026:100`, precies de combinatie waarmee de Plex-container al leest. De
bibliotheek is daarmee bewezen leesbaar zonder één rechtenwijziging.

### 3. `.env` invullen

```sh
cd /volume1/docker/pleya-server
cp .env.example .env
chmod 600 .env
```

Genereer het wachtwoord met `openssl rand -hex 32`. Bewust hex en geen base64: een verbindingsreeks
is een URL, en `+`, `/` en `=` vragen daar om escaping die vroeg of laat ergens misgaat.

Vul verder in: `PLEYA_UID` en `PLEYA_GID` uit stap 2, de drie `_HOST`-paden uit stap 1, de
mediavolumes, en de bibliotheken.

```sh
PLEYA_SERVER_MEDIA_HOST=/volume1/Intern_PlexMedia
PLEYA_SERVER_MEDIA_HOST_2=/volumeUSB5/usbshare5-2/Plex
PLEYA_SERVER_LIBRARIES=films=movies:/media/library/Films,/media/library2/Films;series=shows:/media/library/Series,/media/library2/Series
```

De vorm is `slug=soort:/pad[,/pad]`, gescheiden door puntkomma's, met `movies` of `shows` als soort.
Een eigen titel kan ertussen: `films="Onze films"=movies:/media/library/Films`.

**De slug is de matchsleutel**, niet de titel en niet het pad. Daarom overleeft een bibliotheek een
hernoeming en een verplaatste root met zijn ids intact. Een nieuwe slug is een nieuwe bibliotheek,
met nieuwe ids voor alles eronder.

**Na een overname hoort de regel weg.** `POST /libraries/{id}/adopt` (S2.5) zet een bibliotheek uit
deze lijst in de database, met dezelfde id en slug. Daarna slaat de server de regel met die slug bij
elke herstart over, maar de rest van de lijst niet. Geeft u de regel een andere slug, of noemt een
andere regel een root van de overgenomen bibliotheek, dan blijft die root waar hij is: de sync laat
een root alleen van eigenaar wisselen als die eigenaar zelf uit `.env` komt (S2.7). Dat geldt ook
voor een root die binnen of boven een root van een database-bibliotheek ligt (S2.8): staat
`/media/films` in de database, dan claimt een regel met `/media/films/kids` dat pad niet, en
andersom ook niet. In de startlog staat dan per root een regel met de slug en het pad, zodat u ziet
welke `.env`-regel u nog kunt opruimen; de server start gewoon door. Tussen twee regels uit `.env`
zelf verandert er niets. Verwijdert u de
overgenomen bibliotheek terwijl de regel er nog staat, dan komt ze bij de volgende herstart leeg
terug, met een nieuwe id. Terug van database naar `.env` gaat alleen via `DELETE` plus een herstart
met de regel, en dan bent u items, kijkstatus en scanrondes van die bibliotheek kwijt.

**Wat `.env` wel en niet doet.** Het houdt de credential uit Git. Het verbergt hem niet voor een
Docker-beheerder: `docker inspect pleya-server` toont de environment van de container. Voor een
database zonder hostpoort op een NAS die u zelf beheert is dat een aanvaardbare grens, maar het is een
bewuste keuze en geen bescherming die er niet is.

### 4. Starten

```sh
cd /volume1/docker/pleya-server
docker compose up -d --build
```

Vanaf een werkkopie gaat het in één opdracht:

```sh
pleya_server/deploy-nas.sh
```

Dat bouwt eerst Pleya Web, verstuurt de bronnen inclusief die bundel, laat de NAS de binary zelf
bouwen en wacht tot `/readyz` groen is. De NAS bouwt de binary zelf omdat hij amd64 is en de
ontwikkelmachine dat meestal niet is; emuleren duurt langer dan bouwen. De webbundel is
architectuurloos en wordt daarom níét op de NAS gebouwd: een Bun-toolchain op een Celeron levert
hetzelfde bestand op voor meer tijd en meer geheugen.

**De containerbuild eist die bundel.** Hij compileert met `-tags release`, en dan is
`internal/web/dist/index.html` een `//go:embed`-patroon. Ontbreekt hij, dan faalt de build luid:

```
internal/web/release.go:18:12: pattern dist/index.html: no matching files found
```

Dat is opzet, en dezelfde redenering als achter de harde ffmpeg-pin: liever luid falen dan stil iets
anders meeleveren. Een ontwikkel- of testbuild draagt de tag niet en werkt dus zonder Bun.

### 5. De eigenaar aanmaken

De eerste start drukt een setupcode af op de console. Er is geen standaardwachtwoord en geen
ingebouwd account.

```sh
docker compose logs pleya-server | grep Setupcode
#   Setupcode: K7M-2QX-91B

curl -s -X POST http://127.0.0.1:8832/pleya/v1/auth/setup \
  -H 'Content-Type: application/json' \
  -d '{"setup_code":"K7M-2QX-91B","username":"michel","password":"..."}'
```

Het antwoord is een tokenpaar. De code vervalt bij die eerste geslaagde inwisseling en daarnaast na
een halfuur vanzelf; is hij verlopen, dan drukt een herstart een nieuwe af.

## Testinstance

Een tweede, volledig geïsoleerde instance naast productie, voor alles wat nog niet op `web.pleya.app`
hoort ([DEC-151](../docs/DECISIONS.md)). Ze deelt niets met productie behalve de mediabestanden, en die
zijn alleen-lezen gemount.

| | Productie | Test |
| --- | --- | --- |
| Map op de NAS | `/volume1/docker/pleya-server` | `/volume1/docker/pleya-server-test` |
| Compose-project | `pleya-server` | `pleya-server-test` |
| Containers | `pleya-server`, `pleya-server-db` | `pleya-server-test`, `pleya-server-test-db` |
| Netwerk | `pleya-server_default` | `pleya-server-test_default` (subnet `10.250.0.0/24`, `compose.test.yaml`) |
| Poort | `127.0.0.1:8832` | `127.0.0.1:8833` |
| Database en signing key | eigen volume en `data/config` | eigen volume en `data/config` |
| Tunnel | `pleya-tunnel` hangt eraan | geen |

De namen komen uit `.env` (`PLEYA_SERVER_CONTAINER`, `PLEYA_SERVER_DB_CONTAINER`, `PLEYA_SERVER_NETWORK`,
`PLEYA_SERVER_HOST_PORT`, `PLEYA_SERVER_BIND`); de standaardwaarden in `compose.yaml` zijn productie, dus
daar verandert niets. Uitrollen:

```bash
PLEYA_INSTANCE=test sh deploy-nas.sh
```

Het script weigert als de `.env` van de testmap een productienaam, productiepoort of het
productienetwerk bevat. Eenmalig vooraf: de map, drie `data/`-submappen en een `.env` met een eigen
`POSTGRES_PASSWORD`. Het eerste gebruik gaat via de setupcode in de log, net als bij productie; de
inloggegevens van de testeigenaar staan alleen op de NAS in `test-credentials.txt` (modus 600). De poort
is loopback; vanaf de Mac: `ssh -L 8833:127.0.0.1:8833 synology`.

## Bediening

De webclient staat daarna op `http://127.0.0.1:8832/` van de NAS zelf. Dat is dezelfde LAN-grens als
de API: openstellen hoort bij PS-11.

```sh
cd /volume1/docker/pleya-server

docker compose ps                        # status
curl -s http://127.0.0.1:8832/healthz    # leeft het proces
curl -s http://127.0.0.1:8832/readyz     # database bereikbaar en migraties gedraaid
docker compose logs -f pleya-server      # logs volgen
docker compose up -d --build             # bijwerken na een codewijziging
```

Door de catalogus bladeren met een accesstoken:

```sh
A=<access_token>
B=http://127.0.0.1:8832/pleya/v1

curl -s -H "Authorization: Bearer $A" $B/libraries
curl -s -H "Authorization: Bearer $A" "$B/libraries/<id>/items?sort=-added_at&limit=20"
curl -s -H "Authorization: Bearer $A" $B/items/<id>
curl -s -H "Authorization: Bearer $A" "$B/search?q=grease"
curl -s -H "Authorization: Bearer $A" $B/hubs/recently_added
```

### Huisgenoten toevoegen

Sinds PS-9 kent de server vier rollen (`owner`, `admin`, `member`, `restricted`) en één recht per
bibliotheek uit een geordende ladder (`view` < `download` < `manage`). `owner` en `admin` zien elke
bibliotheek via hun rol en krijgen daar geen rijen voor; `member` en `restricted` zien uitsluitend wat
ze toegewezen krijgen, en een bibliotheek zonder recht bestaat voor hen niet, ook niet als ze het id
raden.

Er is in deze fase geen beheerscherm. Dat is PS-11A; het ondersteunde pad is nu deze API.

```sh
A=<access_token van owner of admin>
B=http://127.0.0.1:8832/pleya/v1

# Aanmaken. role mag niet owner zijn; die rol ontstaat alleen via /auth/setup.
curl -s -X POST -H "Authorization: Bearer $A" -H 'Content-Type: application/json' \
  -d '{"username":"sanne","password":"...","role":"member"}' $B/users

# Wie er zijn. member en restricted zien in dit antwoord alleen zichzelf.
curl -s -H "Authorization: Bearer $A" $B/users

# Bibliotheekrechten zetten. PUT vervangt de volledige lijst: wat er niet in
# staat, wordt ingetrokken.
curl -s -X PUT -H "Authorization: Bearer $A" -H 'Content-Type: application/json' \
  -d '{"permissions":[{"library_id":"<id>","permission":"view"}]}' \
  $B/users/<user_id>/permissions

# Rol of wachtwoord wijzigen, en verwijderen. De owner weigert allebei.
curl -s -X PATCH -H "Authorization: Bearer $A" -H 'Content-Type: application/json' \
  -d '{"role":"restricted"}' $B/users/<user_id>
curl -s -X DELETE -H "Authorization: Bearer $A" $B/users/<user_id>
```

Daarna logt de nieuwe gebruiker gewoon in op `/auth/login` met haar eigen naam en wachtwoord, en
krijgt ze haar eigen tokenpaar, haar eigen sessie en haar eigen kijkstatus.

Een `restricted`-gebruiker is een `member` met drie verschillen: hij kan nooit `manage` krijgen, hij
zet zijn eigen wachtwoord niet (alleen owner en admin doen dat), en hij ziet in `GET /users` alleen
zichzelf. Dat is het Plex Home-kinderprofiel.

### Scans en jobs

Sinds S2.4 start je een scan over de API en volg je hem, en kun je een job annuleren of opnieuw
proberen. Alle zes zijn klasse `admin`.

```sh
A=<access_token van owner of admin>
B=http://127.0.0.1:8832/pleya/v1

# Scan starten: 202 met de scan op status queued. Loopt er al een, dan 409 library.scan_in_progress.
curl -s -X POST -H "Authorization: Bearer $A" $B/libraries/<id>/scan

# Volgen. Nieuwste eerst, met cursor en limit; library_id filtert.
curl -s -H "Authorization: Bearer $A" "$B/scans?library_id=<id>&limit=10"
curl -s -H "Authorization: Bearer $A" $B/scans/<scan_id>
curl -s -H "Authorization: Bearer $A" "$B/jobs?limit=10"

# Annuleren stopt een lopende scan binnen één walk-stap. Een job die al klaar is geeft 409
# job.not_cancellable met details.reason finished.
curl -s -X POST -H "Authorization: Bearer $A" $B/jobs/<job_id>/cancel

# Opnieuw in de wachtrij zetten na failed of cancelled. Staat dezelfde dedupe-sleutel al in de
# wachtrij, dan 409 job.not_cancellable met details.reason duplicate_in_flight.
curl -s -X POST -H "Authorization: Bearer $A" $B/jobs/<job_id>/retry
```

`job` is het achtste foutdomein. Na een mislukte probe van een bestand wacht de scanner volgens
`probe_attempts` steeds langer voor hij het opnieuw probeert (`probeBackoff`).

### Direct scannen bij een nieuw bestand

Naast de periodieke ronde (`PLEYA_SERVER_SCAN_INTERVAL`) bewaakt de server de bibliotheekmappen met
inotify. Komt er een videobestand bij, of een map met een videobestand erin, dan zet hij een scan van
die bibliotheek in de wachtrij zodra er een halve minuut lang niets meer geschreven is. Het is
dezelfde scanjob als de periodieke ronde, dus er loopt nooit een tweede scan van dezelfde bibliotheek
naast. De melding "Nieuw: titel" volgt op die scan. Een bibliotheek waarvan de periodieke ronde uit
staat wordt niet bewaakt.

Er is geen bovengrens op het wachten. Een map waarin onafgebroken geschreven wordt (een opname die de
hele avond groeit) krijgt geen scan van de wachter en wacht op de periodieke ronde. Dat is een keuze:
de scanner ziet niet of een bestand af is, en een half gekopieerde MKV komt als gewone titel in de
catalogus, met een melding erbij. Wat daarvan overblijft: een kopie die langer dan een halve minuut
stilvalt en daarna verdergaat kan nog steeds een scan van een onaf bestand geven, net als de
periodieke ronde dat altijd al kon als ze midden in een kopie viel. De volgende ronde ziet het
gewijzigde bestand en leest het opnieuw.

`PLEYA_SERVER_SCAN_WATCH` staat standaard aan; `false` zet het uit. Controleer vóór een uitrol:

- **Het aantal mappen tegen de limiet van de NAS.** inotify kost één watch per map. De kernel begrenst
  dat per gebruiker met `fs.inotify.max_user_watches`; die limiet is van de NAS en niet van de
  container. Tel de mappen in alle bibliotheken en laat weg wat de server ook overslaat
  (`find <mediamap> -type d \( -name '@eaDir' -o -name '#recycle' -o -name '#snapshot' -o -name '.*' \) -prune -o -type d -print | wc -l`),
  en vergelijk met `cat /proc/sys/fs/inotify/max_user_watches`. Verhogen kan met
  `sysctl fs.inotify.max_user_watches=...`; op Synology overleeft dat een herstart alleen met een
  opstarttaak.
- **Test en productie tellen op.** Draaien twee instances onder dezelfde gebruiker (`PLEYA_UID`) en
  lezen ze dezelfde mediamappen, dan gebruiken ze samen twee keer zoveel watches uit hetzelfde
  quotum, naast alles wat die gebruiker verder bewaakt.
- **Een netwerkshare geeft geen seintjes.** Staat een mediamap op NFS of SMB, dan bewaakt de server
  haar en hoort hij niets. Dat is niet te zien; daar blijft alleen de periodieke ronde.

De periodieke ronde blijft dus nodig en is het vangnet. Zo ziet de terugval eruit: lukt het bewaken
niet (limiet bereikt, geen inotify), dan geeft de server al zijn watches vrij, schrijft hij één
waarschuwing ("direct scannen bij nieuwe bestanden staat uit; de geplande scan blijft werken", met de
reden) en werkt hij verder op de periodieke ronde. Dat blijft zo tot een herstart, ook als de limiet
pas later bij een nieuwe map bereikt wordt. Lukt het wel, dan staat bij het opzetten in de log
hoeveel roots en watches er liggen ("bibliotheekmappen worden bewaakt op nieuwe bestanden"), en bij
elke ronde van de wachter "scan ingepland" met `reason` "nieuw bestand". Dit is niet op een NAS
gemeten.

### Titels met hun bestanden verwijderen

Standaard kan Pleya Server geen bestand wissen: de mediamounts in `compose.yaml` staan op `:ro` en
dat blijft zo. Wie vanuit de app of de API een film, serie, seizoen of aflevering wil verwijderen
mét de bestanden op de NAS, zet het zelf aan (DEC-212, media verwijderen; specificatie 17h).

1. Leg de schrijfbare mount en de schakelaar samen vast in een eigen bestand naast `compose.yaml`,
   niet in `compose.yaml` zelf (dat staat in git en geeft omgevingsvariabelen één voor één door).
   Bijvoorbeeld `compose.media-delete.yaml`:

   ```yaml
   services:
     pleya-server:
       environment:
         PLEYA_SERVER_ALLOW_MEDIA_DELETE: "true"
       volumes:
         - ${PLEYA_SERVER_MEDIA_HOST}:/media/library
   ```

   Compose vervangt daarmee de mount op `/media/library`; `/media/library2` blijft `:ro` zolang je
   hem hier niet noemt, en daar wist de server dan niets.
2. Start met beide bestanden:
   `docker compose -f compose.yaml -f compose.media-delete.yaml up -d`.
   `deploy-nas.sh` geeft zijn eigen `-f`-lijst mee en kent dit bestand niet: na een uitrol met dat
   script staat verwijderen weer uit (geen variabele, mount `:ro`) tot je dit commando opnieuw draait.
3. Controleer het log. Per mediaroot staat er een waarschuwing: "media verwijderen staat aan" voor
   een schrijfbare root, "deze mediaroot is niet schrijfbaar" voor een root die `:ro` bleef.
   `GET /pleya/v1/info` heeft dan `capabilities.media_delete: true`.

Wat er dan gebeurt: een beheerder (owner of admin) kan via `DELETE /pleya/v1/items/{id}` een titel
verwijderen. Een lid niet, ook niet met het recht `manage`. De server wist de videobestanden, de
losse ondertitels en de artwork die de scanner aan die titel hing, en mappen die daardoor leeg raken
tot aan de bibliotheekroot. Een `.nfo` of ander bestand dat de scanner niet kende blijft staan, en
de map eromheen dus ook. Een API-token kan niet wissen. Er is geen prullenbak op schijf: weg is weg,
dus een back-up van de media is het vangnet, en de back-up van Pleya bevat geen media.

De prijs: met een schrijfbare mount kan een overgenomen beheeraccount mediabestanden vernietigen,
en met `:ro` kan dat niet. Uitzetten: zonder het extra bestand herstarten
(`docker compose -f compose.yaml up -d`).

### Back-ups en restore

Sinds S25 maakt de server elke nacht een back-up (database, `/config`, versleutelde geheimen),
test hij wekelijks of die terug te zetten is, en maakt hij vóór elke migratie zelf een back-up.
`GET/POST /backups`, `GET /backups/{id}` en de hersteltest en restore eronder zijn klasse `admin`.
De volledige bediening staat in
[`docs/pleya-server-operator-backup.md`](../docs/pleya-server-operator-backup.md).

### Serverinstellingen wijzigen

Een deel van de `.env` is sinds S1.2 ook over de API te wijzigen, door `owner` en `admin`. De
omgeving blijft de onderste laag: een instelling die niemand heeft gewijzigd komt uit `.env` (of uit
de default) en draagt `source: env`. Wie iets opslaat krijgt `source: db`, en dat wint tot hij
teruggezet wordt.

```sh
A=<access_token van owner of admin>
B=http://127.0.0.1:8832/pleya/v1

# Wat er nu geldt, met per sleutel de laag die hem levert.
curl -s -H "Authorization: Bearer $A" $B/settings

# Wijzigen. De body is gesloten: een onbekende sleutel geeft 400.
curl -s -X PATCH -H "Authorization: Bearer $A" -H 'Content-Type: application/json' \
  -d '{"server_name":"Zolder","access_token_ttl":"30m"}' $B/settings
```

| Sleutel | Vorm | Grens |
| --- | --- | --- |
| `server_name` | tekst | 1 tot 64 tekens |
| `access_token_ttl` | duur | `1m` tot `60m` |
| `refresh_token_ttl` | duur | `24h` tot `2160h` |
| `stream_token_ttl` | duur | `1m` tot `15m` |
| `stream_session_ttl` | duur | `5m` tot `120m` |
| `max_stream_sessions` | geheel getal: toestellen die tegelijk kijken, per gebruiker | 1 tot 32 |
| `public_url` | tekst | absolute `http(s)`-URL, geen inloggegevens, querystring of fragment, geen letterlijk privé-adres (S1.3) |
| `web_origin` | tekst | een origin: `schema://host[:poort]`, geen pad; een privé-adres mag hier wél (S1.8) |
| `cors_origins` | lijst van tekst | ten hoogste 16 origins in dezelfde vorm, elk uniek, geen `*` (S1.8) |

Een wijziging geldt vanaf het eerstvolgende verzoek, zonder herstart: het eerstvolgende token draagt
de nieuwe TTL. Een waarde buiten de grens geeft `400` met `settings.invalid_value`, het veld en de
grens erbij, en wijzigt niets, ook niet aan de sleutels die in dezelfde aanvraag wel klopten.

Wat hier niet tussen staat is bewust: het bindadres, de vertrouwde proxy's, de schrijfbare paden en
de ondertekensleutel blijven `.env` en containerconfiguratie. Wie het bindadres over de API kan
zetten kan de server van het netwerk halen of hem juist openzetten.

### De refreshcookie voor een browser

Sinds S1.8 accepteren `POST /auth/login` en `POST /auth/refresh` het optionele veld
`credential_mode`. Zonder dat veld verandert er niets: het refreshtoken komt in het antwoord, zoals
altijd. Met `"credential_mode": "cookie"` zet de server het in plaats daarvan in een
`HttpOnly`-cookie op `Path=/pleya/v1/auth/refresh`, en blijft `refresh_token` uit het antwoord.
JavaScript op de pagina komt er dan niet bij, en de cookie bereikt geen enkele andere route.

```sh
B=http://127.0.0.1:8832/pleya/v1

# Inloggen in cookiemodus. De Origin-header is verplicht en moet toegestaan zijn.
curl -s -c jar.txt -H 'Content-Type: application/json' -H "Origin: http://127.0.0.1:8832" \
  -d '{"username":"michel","password":"...","credential_mode":"cookie"}' $B/auth/login

# Verversen met alleen de cookie: geen refresh_token in de body.
curl -s -b jar.txt -c jar.txt -H 'Content-Type: application/json' \
  -H "Origin: http://127.0.0.1:8832" -d '{"credential_mode":"cookie"}' $B/auth/refresh
```

De cookie is `SameSite=Strict`, dus cookiemodus werkt alleen wanneer web en server dezelfde site
zijn: de meegeleverde bundel, of een reverse proxy die beide onder één hostnaam hangt. Draait de
webclient op een andere origin, zet die dan in `web_origin` of `cors_origins` en gebruik daar de
gewone tokenmodus; het protocol kent geen third-party cookies. Een aanvraag in cookiemodus vanaf een
origin die niet is toegestaan, of zonder `Origin`, geeft `403 auth.origin_rejected`.

De voortgang van een lopende scan staat in `scan_runs` en in de logregels `scan gestart` en
`scan klaar`. Er is bewust geen endpoint voor: realtime is PS-11, en een trage NAS die lijkt te hangen
is met een teller die oploopt net zo goed te onderscheiden van een scanner die vastzit.

```sh
docker compose exec postgres psql -U pleya -d pleya -c \
  "SELECT state, files_seen, files_probed, current_path FROM scan_runs ORDER BY started_at DESC LIMIT 3"
```

Verwijderen zonder de mediabibliotheek te raken:

```sh
docker compose down            # containers weg, data blijft; het netwerk alleen als pleya-tunnel er niet aan hangt
docker compose down -v         # ook het Postgres-volume weg
```

De mediabibliotheek is read-only gemount en wordt door geen van beide geraakt.

Het netwerk heet vast `pleya-server_default` (`networks.default.name` in `compose.yaml`), want de
tunnel van de relay-stack in `server/` hangt het als extern netwerk aan: de ingress van
`web.pleya.app` wijst naar `http://pleya-server:8080`, en die naam bestaat alleen in dit netwerk.
Een `up -d --build` laat het netwerk staan, dus een gewone deploy raakt de tunnel niet, en
`deploy-nas.sh` meldt aan het eind of `pleya-tunnel` er nog aan hangt. Bij een `down` weigert Docker
het netwerk te verwijderen zolang `pleya-tunnel` eraan hangt. Is het toch weg geweest en opnieuw
aangemaakt, dan hangt de tunnel niet aan het nieuwe netwerk en geeft `web.pleya.app` 502 terwijl
`readyz` groen is. Herstel dat in de relay-stack, zodat de koppeling uit `server/docker-compose.yml`
komt en niet uit een losse `docker network connect` die de volgende relay-deploy weer wist:

```sh
ssh synology 'cd /volume1/docker/pleya-relay && /usr/local/bin/docker compose up -d --force-recreate cloudflared'
```

## De LAN-grens

De hostpoort is gebonden aan `127.0.0.1` van de NAS. De authenticatiegrens bestaat inmiddels, maar
openstellen is een aparte stap: dat hoort bij PS-11 en gebeurt volgens
[hoofdstuk 15](../docs/pleya-server-architecture.md#15-remote-toegang) achter een omgekeerde proxy of
een tunnel, zoals `ice.pleya.app` dat al doet. De rate limiter op de auth-endpoints is in het geheugen
en per proces; dat is genoeg voor een huisserver met één identiteit en niet voor een server aan het
open internet.

## Gekozen versies

Vastgezet op digest of op een exacte versie, want een tag verschuift en een mediaserver waarvan de
basis onder de build vandaan wisselt is niet reproduceerbaar.

| Onderdeel | Versie | Pin |
| --- | --- | --- |
| Go | 1.26.12 | `golang:1.26.12-trixie@sha256:b2c8c53b…` |
| Runtime | Debian trixie-slim | `debian:trixie-slim@sha256:faa19aad…` |
| PostgreSQL | 18.7 | `postgres:18.7-bookworm@sha256:d010eedf…` |
| `pg_dump` en `psql` in de image | 18.7 | `postgres:18.7-trixie@sha256:5bf055c7…` |
| ffmpeg en ffprobe | 7.1.6 | `ffmpeg=7:7.1.6-0+deb13u1` uit trixie |
| pgx | v5.10.0 | via `go.sum` |
| golang.org/x/crypto | v0.52.0 | via `go.sum`, voor Argon2id |

Debian en geen Alpine, omdat [hoofdstuk 22](../docs/pleya-server-architecture.md#22-deployment-en-distributie)
een gepinde ffmpeg in de image vraagt en de Intel-mediastack die de DS920+ nodig heeft op glibc een
pakket is. De runtime draait op trixie (Debian 13). DSM draait op kernel 4.4.302, dus een nieuwe basis
gaat eerst langs de testinstance, met en zonder `/dev/dri`: op de NAS is trixie nog niet gemeten. De
controles en de terugweg staan in [de testronde](../docs/qa/2026-12-25-server-pakketten-testserver.md).

De database blijft op bookworm. Een andere glibc kan de sorteervolgorde van bestaande tekstindexen
veranderen, en dan vraagt een overstap een `REINDEX`. De client in de runtime heeft dezelfde
PostgreSQL-versie, maar komt uit de trixie-variant, want hij gebruikt de bibliotheken van de runtime.
Verhoog die twee dus altijd samen.

**De ffmpeg-pin is hard.** Verdwijnt deze versie van de spiegel omdat er een beveiligingsupdate
overheen is gegaan, dan faalt de build luid in plaats van stil een andere ffmpeg mee te nemen. De build
controleert ook de bibliotheken, want daar zitten de decoders in en apt mag die nieuwer kiezen.
Bijwerken is dan bewust werk: versie omhoog in de `Dockerfile`, opnieuw bouwen, afspelen verifiëren.

**Dat kost fors aan omvang.** Gemeten met `du -sx /` in de amd64-image, de architectuur van de NAS: de
volledige image is 564 MB, waar `debian:bookworm-slim` met ffmpeg 5.1 op 572 MB uitkwam. Daarvan is
191 MB Mesa, LLVM en z3, en die gebruikt Pleya nergens voor. Ze komen mee via een keten die van begin tot
eind uit harde `Depends` bestaat, dus `--no-install-recommends` verandert er niets aan:

```
ffprobe → libavdevice61 → libgl1 → libglx0 → libglx-mesa0 → mesa-libgallium → libLLVM-19 → libz3
```

`libavdevice` is de component voor opname- en weergaveapparaten: webcams, schermopname, SDL-uitvoer.
Een mediaserver heeft hem niet nodig, op `lavfi` na: de proefcodering bij het opstarten maakt daar haar
testbeeld mee. Debian linkt hem mee in `ffprobe`. Een kale eigen bouw zou de image met meer dan de helft
verkleinen, maar dan volgen wij de beveiligingswaarschuwingen van
ffmpeg in plaats van Debian. Dat gebeurt bij PS-8, dat de ffmpeg-bouw hoe dan ook aanraakt voor
QuickSync; zie [DEC-044](../docs/DECISIONS.md#dec-044). Een statische build van derden meeleveren is
weer een andere afweging, want daar hoort een bronaanbod bij.

## Wat er gemeten is

Op een Synology DS920+ (Celeron J4125, 4 cores, 19,4 GiB), DSM 7.3.2, kernel 4.4.302, cgroups v1,
naast een draaiende Plex-container. De bibliotheek staat over twee bestandssystemen: btrfs op
`/volume1` en `fuseblk.ntfs` op de USB-schijf.

| Bibliotheek | Bestanden | Items | Analyses ronde 1 | Ronde 1 | Analyses daarna | Ronde in rust |
| --- | --- | --- | --- | --- | --- | --- |
| Films | 3.044 | 460 | 461 | 860 s | 0 | 204 s |
| Series | 25.809 | 6.835 | 6.357 | 5.477 s | 0 | 807 s |
| Kids | 133 | 5 | 133 | 40 s | 0 | 0 s |

Bij elkaar 28.986 bestanden, 6.951 analyses en 7.300 items, met nul fouten. Elke ronde daarna draaide
ffprobe geen enkele keer, en de item-ids waren na een herstart byte-identiek.

**PS-4 is op dezelfde NAS gemeten, op 21 augustus 2026**, tegen een film van 1,87 GB in een mkv. Twee
en dertig controles, nul gefaald:

| Wat | Uitkomst |
| --- | --- |
| Eerste megabyte | `206`, 1.048.576 bytes |
| Seek naar byte 1.469.339.787 (73%) | `206` in 164 ms voor 1 MB, zonder tweede verbinding |
| Staart van 4 kB, en een bereik voorbij het einde | `206` met 4.096 bytes, en `416` |
| Validator | `W/"cb7b14f87e6076b6184c0acfb20cc724"` |
| `If-Range` met diezelfde validator | `200`, `Content-Length` 2.012.794.229, geen `Content-Range` |
| Kijkstatus | `playback_started` verwerft, de eigenaar verzet de positie, een tweede sessie niet, een backlog niet, en een bewuste herstart met een verouderde `base_revision` wint |
| Streamsessies | acht actief, de negende geweigerd met `session.stream_session_limit`, en de oudste bleef daarna gewoon bytes leveren |

De catalogus telde bij die meting 7.364 items en overleefde de twee migraties zonder id-verlies. Wat
er níét gemeten is: de app die op drie vormfactoren een film start. Alles hierboven is gemeten op de
lijn, met HTTP-antwoorden, headers, bytes en databaserijen.

In rust merkt de scanner nog 108 bestanden als gewijzigd aan, en dat is precies het aantal dat
nergens aan hangt: mappen met alleen een poster waar de film niet meer staat, en Plex-restanten waar
de geoptimaliseerde versie verdween maar de ondertitel bleef. Die krijgen elke ronde opnieuw een
kans, want de media ernaast kan er de volgende keer wel zijn. Alle 28.878 andere bestanden worden met
rust gelaten.

Het verschil tussen de twee mounts staat in die laatste kolom. Kids staat volledig op btrfs, waar de
inode een bestand blijft aanwijzen: daar volstaat laag 1 en wordt er geen byte gelezen, dus nul
seconden. Films en Series staan grotendeels op de NTFS-schijf, waar de inode niet vertrouwd wordt en
laag 2 dus voor elk bestand draait: samen 10,7 GB aan kop-en-staart-reads, tegen ongeveer 6 MB/s
omdat het verspreide leesacties over USB zijn. Dat is verreweg de grootste post in die 354 en 1.100
seconden.

**Die kosten zijn af te zetten tegen een meting die nog niet gedaan is.** Blijkt de inode op
`fuseblk.ntfs` een aankoppeling te overleven, dan haalt `PLEYA_SERVER_INODE_TRUST=<root>=always` die
hele hashronde weg. Een herstart van de container bewijst dat niet, want de mount blijft daarbij
staan; het gaat om een reboot of een `umount` gevolgd door `mount`, en daarna kijken of
`mismatches_on_known_paths` in de logregel `inodemeting` nul blijft. Zolang die meting er niet is
blijft de root op wantrouwen staan, want de kosten van verkeerd vertrouwen zijn een bestand dat stil
aan het verkeerde item hangt.

De fundering uit PS-0 staat er nog steeds:

| Meting | Uitkomst |
| --- | --- |
| PostgreSQL 18.6 op kernel 4.4.302 | draait, healthcheck groen |
| Gebruiker in de container | `1026:100`, niet root |
| Media lezen | lukt; schrijven geeft `Read-only file system` |
| `read_only` rootfs, `cap_drop: ALL` | toegepast, `CapEff` is `0000000000000000` |
| Postgres hostpoort | geen |
| Graceful shutdown | exitcode 0 op SIGTERM |

`scripts/verify-local.sh` draait die hele keten lokaal en doet er de catalogus en het afspelen bij:
vijftien secties en 72 controles, van `go vet` tot een kijkstatusronde waarin een tweede sessie de
positie niet mag verzetten.

## Ontwikkelen

Op de ontwikkelmachine is Go niet nodig. `scripts/go-tool.sh` draait de toolchain in dezelfde gepinde
image die de container bouwt.

```sh
scripts/go-tool.sh vet ./...
scripts/verify-local.sh              # de hele keten, vijftien secties, 79 controles
```

De tests tegen een echte database en een echte ffprobe vragen twee dingen vooraf. Zonder die twee
slaan ze zichzelf over in plaats van te falen, zodat `go test ./...` ook werkt op een machine waar ze
niet klaarstaan.

```sh
scripts/test-image.sh                # Go-toolchain plus dezelfde gepinde ffmpeg
eval "$(scripts/test-db.sh up)"      # wegwerp-Postgres in dezelfde gepinde versie
GO_IMAGE=pleya-server-test:go-ffmpeg scripts/go-tool.sh test ./...
scripts/test-db.sh down
```

De scannertests maken hun eigen mediabestanden met ffmpeg. Een test die de analyse namaakt bewijst
niets over de analyse zelf, en juist daar zit het punt waar een mediaserver stil fout gaat.

Dat de server zich aan het bevroren wire-contract houdt wordt apart gemeten:

```sh
scripts/verify-protocol.sh
```

Dat legt de antwoorden van een draaiende server vast en houdt ze met
`scripts/check_server_responses.py` tegen hetzelfde `openapi.yaml` waar ook de fixtures tegen
valideren. De validator staat bewust in Python en niet in Go: een Go-validator zou de server tegen
zijn eigen lezing van het contract houden.

## Setup en verdere bediening

De Webclient heeft al eenmalige eigenaarsetup en afzonderlijk beheer voor bibliotheken,
opslagdiagnose en scans. Open het lokale serveradres in de browser; `/info` bepaalt of eerst
`/setup` of inloggen nodig is. `/setup` begeleidt de eigenaar/beheerder daarna door de bestaande
opslag-, bibliotheek- en scanhandelingen. Herladen leest de opgeslagen bibliotheken en scanstatus
opnieuw; het maakt geen tweede eigenaar of bibliotheek aan en start niet vanzelf een nieuwe scan.
Een opgeslagen `.env`-bibliotheek kan met behoud van ID/slug worden overgenomen. Verwijder daarna
de oude omgevingsregel zoals in stap 3 hierboven beschreven. Bestaande bibliotheken blijven ook
bereikbaar via `/admin/libraries`; opslagcontrole staat op `/admin/storage`.

Hostmappen koppelen en containerpoorten kiezen blijven operatortaken in Compose. De Webflow biedt
uitsluitend de door de server gedeclareerde containerroots aan; hij koppelt geen NAS-schijf en opent
geen routerpoort. Zonder juiste mount of leesrechten moet eerst de operatorconfiguratie worden
hersteld, waarna de opslagstatus opnieuw gelezen kan worden. Een voltooide scan met nul titels is
een geldige lege bibliotheek en geen automatische installatiefout.

Dit beschrijft de lokale S11-implementatie, geen afgeronde installatie-, hardware- of
vervangingsacceptatie. De actuele voortgang en open productgrenzen staan in
[de masterlijst](../docs/PLEYA-SERVER-MASTERLIST.md), niet in de historische fasebeschrijvingen
hierboven. De eerdere tekst dat toevoegen uitsluitend via `.env` ging is achterhaald door de
bestaande bibliotheekroutes en beheerschermen.

`compose.yaml` bevat een uitgecommentarieerd blok voor `/dev/dri` met `group_add: "937"`, de groep
`videodriver` zoals gemeten op deze NAS. Het is volledig inert zolang het uitstaat en staat er alleen
zodat later blijkt dat de weg vrij is. Aanzetten hoort bij PS-8.

### Opt-in push naar iOS

Pleya Server kan nieuwe films en afleveringen rechtstreeks aan Apple Push
Notification service aanbieden. De app vraagt pas iOS-toestemming nadat de
gebruiker bij **Notificaties** een pushcategorie voor deze server aanzet.

Verbind de iOS-app via een vertrouwd HTTPS-adres met de server. Gebruik een
APNs-sleutel van het Apple Developer-team dat de Pleya iOS-build ondertekent,
beperkt tot de gekozen omgeving en tot het topic `nl.michelknoop.pleya`. Plaats `AuthKey.p8`
en `apns.json` samen in een alleen-lezen secretmount buiten `/config` en de
back-upmap. Geef alleen de servergebruiker toegang. Voorbeeldinhoud van
`apns.json` met fictieve identifiers:

```json
{
  "team_id": "AAAAAAAAAA",
  "key_id": "BBBBBBBBBB",
  "environment": "production"
}
```

Zet `PLEYA_SERVER_APNS_CONFIG=/run/secrets/pleya-apns/apns.json`. `compose.yaml`
mount de map uit `PLEYA_SERVER_APNS_HOST` (standaard `./data/apns`) read-only op
`/run/secrets/pleya-apns`; zet die variabele in `.env` als de sleutel elders staat.
Kies geen map binnen `PLEYA_SERVER_CONFIG_HOST` of `PLEYA_SERVER_BACKUP_HOST`: de
server ziet alleen het containerpad en merkt dan niet dat de sleutel ook onder
`/config` of in de back-upmap staat. De server maakt uitgaand HTTPS via HTTP/2
over poort 443 naar `api.push.apple.com` of `api.sandbox.push.apple.com`. Gebruik
`sandbox` voor een ontwikkelbuild en `production` voor TestFlight en distributie.
Zonder geldige configuratie blijft push uit en de server schrijft een korte
opstartmelding bij een configuratiefout.

De server zet push ook uit als `AuthKey.p8` onder `PLEYA_SERVER_CONFIG_DIR`
(standaard `/config`) staat, of als groep of anderen het bestand mogen lezen.
Alles in `/config` gaat mee in elke back-up, en daar blijven alleen `.key`-bestanden
en bestanden met rechten 0600 geheim. Geef de sleutel dus rechten 0600 voor de
gebruiker uit `PLEYA_UID` (`chown 1026:100 AuthKey.p8 && chmod 600 AuthKey.p8`, met de
waarden van `PLEYA_UID` en `PLEYA_GID` uit `.env`; 1026:100 is die op de NAS).
Een sleutel die na een kopie met `sudo` nog van root is, kan de server ook met rechten
0600 niet lezen. De opstartmelding noemt welke van de twee regels de sleutel brak.

De eerste succesvolle scan per bibliotheek bepaalt de uitgangsstand. Uit
latere voltooide scans komen alleen nieuwe, afspeelbare films en afleveringen
van na de toestemming in de wachtrij. De server controleert sessie,
categorie en bibliotheekrechten vóór verzending. Apple ziet alleen de algemene
tekst "Er staat iets nieuws in je bibliotheek." Een app die
`capabilities.push_rich_content` ziet, stuurt bij de registratie een eigen sleutel
mee; de server versleutelt daarmee titel en posterverwijzing in de melding, en de
Notification Service Extension op de iPhone toont "Nieuw: <titel>" met de poster.
Zonder sleutel, of als ontsleutelen mislukt, blijft de algemene tekst staan. Of
de titel ook op het vergrendelde scherm verschijnt, regelt iOS met **Toon
voorvertoning** (Instellingen, Berichtgeving). De poster komt van deze server met
een artworktoken dat één afbeelding opent en na hooguit 15 minuten vervalt;
binnen die tijd weigert de server het zodra de sessie is ingetrokken (DEC-202). De server probeert tijdelijke bezorgfouten hoogstens 24 uur opnieuw; een door
Apple geweigerd of verlopen providertoken telt als tijdelijk en wordt opnieuw
ondertekend. De alert gaat
met hoge prioriteit naar Apple. Apple bewaart hem hooguit een uur voor een
onbereikbaar toestel (DEC-228 (bewaartijd push) in `docs/DECISIONS.md`); na een
opt-out of een ingetrokken sessie kan binnen dat uur nog één eerder verstuurde
melding nakomen, met titel als het toestel de sleutel nog heeft en zonder
poster. Een melding die later dan een kwartier aankomt toont de titel zonder
poster. Apple bewaart een alert nooit langer dan de 24 uur van de wachtrij. Titels die in dezelfde
scanronde binnenkomen, zoals een heel seizoen, worden één melding per toestel.
Een APNs-token hoort bij één account: meldt een ander account op een gedeelde
iPad zich met hetzelfde toestel aan, dan vervalt de oude registratie.
Registraties van ingetrokken sessies ruimt de dagelijkse sessieronde op, ook
als push uit staat. Een opt-out of rechtenwijziging tijdens het aanbieden aan
APNs houdt die ene alert niet meer tegen; dat venster duurt hoogstens 8 seconden.
De pushwachtrij gaat uit van één serverinstantie per database (DEC-120): zij
neemt geen rijvergrendeling, dus een tweede instantie op dezelfde database
verstuurt dubbel. Offline uitschakelen wordt
bij de eerstvolgende verbinding met de server verwerkt.
Toestelregistraties en afleveringen staan buiten de databaseback-up. Seerr-
en release-updates zijn in de app beschikbaar als in-appmeldingen.

## MCP-koppeling

De [MCP-operatorhandleiding](../docs/pleya-server-operator-mcp.md) beschrijft inschakelen, tokens en configuratie. De nieuwe implementatie is nog niet als NAS- of releaseacceptatie gesloten.
