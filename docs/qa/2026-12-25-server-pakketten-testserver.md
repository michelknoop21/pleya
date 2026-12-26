# Serverpakketten bijwerken: proef op de testserver

**Status: nog niet uitgevoerd.** Dit is de opdracht voor een Claude Code-sessie op de Mac, voor PR #833
(Roadmap A-26). De proef moet geslaagd zijn vóór de merge: in de ontwikkelomgeving zijn geen Intel-GPU en
geen NAS-kernel. Plak alles onder de lijn in een nieuwe sessie in je Pleya-map. Je hoeft er niet bij te
blijven.

Wat je vooraf moet weten:

1. **Alleen de testserver verandert.** Je echte server blijft zoals hij is. De testserver is een paar keer
   kort weg en eindigt weer op de oude pakketten.
2. **Wat open blijft en op jou wacht:** zelf naar het beeld kijken bij een film, HDR, Dolby Vision en
   ingebrande ondertitels.
3. Het deel over je echte server staat onderaan. Dat hoort niet bij deze ronde.

---

Je bent de lokale sessie op mijn Mac en werkt zonder mij. Sla elke stap over waar je mij voor nodig hebt:
iets bekijken of beoordelen, een wachtwoord, iets op een toestel. Vraag me niets. Schrijf bij elke
overgeslagen stap op dat hij open blijft en waarom. Lees eerst `AGENTS.md`, `docs/agents/server.md` en
`pleya_server/README.md` (Testinstance). Je proeft PR #833 op de testserver.

## Vaste regels

- **Alleen de testserver.** Zonder `PLEYA_INSTANCE=test` rolt `deploy-nas.sh` de echte server uit. De
  variabele staat daarom altijd op dezelfde regel als de opdracht. Lees die regel na voor je hem uitvoert;
  staat hij er niet, voer hem dan niet uit.
- Van de echte server lees je alleen de velden die `kop.sh` hieronder leest. Je voert het deel "Niet in deze
  ronde" niet uit, ook niet gedeeltelijk.
- Geen `sudo`, geen wachtwoord vragen, geen systeemwaarde van de NAS wijzigen, niets in de mediamappen
  veranderen. Wijzig `.env` niet.
- Op de NAS geen volledige `docker inspect`, geen `docker compose config`, geen `env` in een container en
  geen `set -x`. Verwerk logregels en antwoorden daar, en haal alleen aantallen, tijden en id's op.
- In chat, uitvoer, verslag, commit en PR komen nooit: tokens, wachtwoorden, de inhoud van `.env`, titels,
  namen van bibliotheken, bestandsnamen, adressen of paden van de NAS.
- De testinlog staat op de NAS en blijft daar. Zoek geen andere inlog.
- Loopt er een ronde van bundel 2 of 3, of gebruikt een andere sessie de testserver: begin niet en meld het.
- Klopt een naam of veld niet met de repo of de NAS, zoek het dan uit in de repo. Kom je er niet uit: stop.
  Niet raden. Niets mergen.

## Stopregel

**Is er nog niets uitgerold, dan verander je niets aan de testserver.** Dat geldt bij elke stop in stap 1 of 2, en
in stap 3 zolang `deploy-nas.sh` niet gestart is. De server draait dan nog zoals hij draaide. Doe alleen stap 6
punt 4 (opruimen) en stap 7 (verslag).

**Is `deploy-nas.sh` één keer gestart, ook als het daarna mislukte,** dan doe je bij een stop heel stap 6 en
stap 7. Stop zodra een van deze dingen gebeurt:

- De server wordt niet gereed of herstart steeds.
- De server zet om in software terwijl het render-device mee is, of een omzetting valt terug op software.
- De beeldproef van controle 5 zakt, of er is een GPU-hang.
- De echte server is geraakt: de regel `echt` uit `kop.sh` is anders dan in stap 2. Meld dit als eerste en
  verander daar niets.

Dit geldt op het nieuwe en op het oude beeld. Gaat het al op het oude beeld mis, schrijf dan op dat het niet aan
deze PR ligt.

## 1. Voorbereiding op de Mac

1. Zoek met `git remote -v` de remote die naar `github.com/michelknoop21/pleya` wijst en haal hem op.
   Hieronder heet hij `origin`.
2. Gebruik deze twee vaste commits. De server erin is gelijk, op de pakketten en het uitrolscript na:

   | Naam | Commit |
   | --- | --- |
   | oud | `ca18201cc346d6069f16dae178a4003c018db357` (`main`) |
   | nieuw | `3779823dae0ee21e0fbd39ba79950de734fd8ff1` (PR #833) |

   Controleer dat de PR sindsdien niets aan de server veranderde. Dit moet niets afdrukken; anders stop je:

   ```sh
   git diff --stat 3779823dae0ee21e0fbd39ba79950de734fd8ff1 origin/claude/server-pakketten-2612 -- pleya_server pleya_web
   ```

3. Maak twee schone worktrees op precies die commits, buiten je gewone map:

   ```sh
   git worktree add --detach ../pakket-oud ca18201cc346d6069f16dae178a4003c018db357
   git worktree add --detach ../pakket-nieuw 3779823dae0ee21e0fbd39ba79950de734fd8ff1
   ```

4. `scripts/pleya-heavy status`: wacht op ander werk, breek niets af. `ssh -o BatchMode=yes synology true`
   moet slagen.
5. Bewaar dit als `kop.sh` in een tijdelijke map buiten de repo. Elke opdracht voor de NAS begint ermee. Het
   zet het pad naar `docker`, leest de map van de testserver uit de draaiende container en stopt als er iets
   niet klopt.

   ```sh
   set -eu
   PATH=$PATH:/usr/local/bin; export PATH
   SRV=pleya-server-test; DB=pleya-server-test-db
   stop() { echo "STOP: $1"; exit 1; }
   label() { docker inspect -f "{{index .Config.Labels \"com.docker.compose.$2\"}}" "$1"; }
   if DIR=$(label $SRV project.working_dir 2>/dev/null); then
     [ "$(label $SRV project)" = pleya-server-test ] || stop "ander Compose-project dan verwacht"
   else
     DIR=${BEWAARD_DIR:-}; [ -n "$DIR" ] || stop "de testserver bestaat niet"
     echo "let op: de container ontbreekt, de bewaarde map wordt gebruikt"
   fi
   ECHT=$(label pleya-server project.working_dir) || stop "map van de echte server niet te lezen"
   case "$DIR" in */pleya-server-test) ;; *) stop "de testserver staat in een onverwachte map" ;; esac
   [ -n "$ECHT" ] && [ "$DIR" != "$ECHT" ] || stop "test en echt wijzen naar dezelfde map"
   grep -q '^PLEYA_SERVER_CONTAINER=pleya-server-test$' "$DIR/.env" || stop "dit is niet de .env van de test"
   cd "$DIR"
   ZONDER="-f compose.yaml -f compose.test.yaml"
   MET="$ZONDER -f compose.hwaccel.yaml"
   gereed() {
     n=0
     until curl -fsS -m 3 -o /dev/null http://127.0.0.1:8833/readyz 2>/dev/null; do
       n=$((n + 1)); [ $n -lt 40 ] || stop "de server wordt niet gereed"; sleep 3
     done
     echo "gereed, herstarts: $(docker inspect -f '{{.RestartCount}}' $SRV)"
   }
   omzetten() {
     regel=$(docker compose $MET logs --no-color pleya-server 2>/dev/null \
       | grep -E '"msg":"omzetten (met hardwareversnelling|in software|staat uit)' | tail -n 1 | sed 's/^[^{]*//')
     printf '%s\n' "${regel:-omzetten: onbekend, het log zegt niets}"
   }
   echo "echt: $(docker inspect -f '{{.Id}} {{.State.StartedAt}}' pleya-server | cut -c1-12,65-)"
   ```

   `omzetten` drukt de laatste uitslag van de proefcodering bij het opstarten af. Maak ernaast een leeg bestand
   `kop.sh.stand`; stap 2 vult het. Zo gebruik je de kop, met `$KOP` als volledig pad naar `kop.sh`. Variabelen
   blijven niet staan tussen twee opdrachten, dus zet `KOP=...` in elke opdracht opnieuw:

   ```sh
   { cat "$KOP.stand" "$KOP"; cat <<'EOF'
   gereed
   EOF
   } | ssh -o BatchMode=yes synology 'sh -s'
   ```

   Hieronder staat alleen wat tussen `<<'EOF'` en `EOF` komt.

## 2. Beginstand

```sh
gereed
test -e /dev/dri/renderD128 || stop "geen render-device op de NAS"
SCHEMA=$(docker exec $DB psql -U pleya -d pleya -Atc "SELECT max(version) FROM schema_migrations")
[ "$SCHEMA" = 42 ] || stop "schema $SCHEMA in plaats van 42; niets uitrollen"
BEELD=$(docker inspect -f '{{.Config.Image}}' $SRV)
[ "$BEELD" = pleya-server-test-pleya-server ] || stop "de testserver draait met een ander composebestand"
for t in users libraries media_items watch_states; do
  docker exec $DB psql -U pleya -d pleya -Atc "SELECT '$t ' || count(*) FROM $t"
done
docker tag "$(docker inspect -f '{{.Image}}' $SRV)" pleya-server-test-pakket:start
mkdir -p -m 700 pakket-start && cp compose.yaml compose.test.yaml compose.hwaccel.yaml pakket-start/
```

Bewaar daarna de map, de bovenliggende map en de beeldnaam op de Mac, voor als de container straks weg is. Dit
bestand blijft buiten de repo en je toont het niet:

```sh
KOP=<volledig pad naar kop.sh>; umask 077
{ cat "$KOP"; cat <<'EOF'
echo "BEWAARD_DIR='$DIR'"
echo "BEWAARD_ROOT='$(dirname "$DIR")'"
echo "BEWAARD_BEELD='$(docker inspect -f '{{.Config.Image}}' $SRV)'"
EOF
} | ssh -o BatchMode=yes synology 'sh -s' | grep '^BEWAARD_' > "$KOP.stand"
[ "$(grep -c "='..*'$" "$KOP.stand")" = 3 ] && echo "stand bewaard" || echo "STOP: stand niet bewaard"
```

- **Schema.** De hoogste migratie in `pleya_server/internal/migrate/sql` van beide worktrees is `0042`. De
  database moet dus op 42 staan. Is het lager of hoger: stop, niets uitrollen, ook niet in stap 6. Lager
  zou de oude versie de database bijwerken, hoger zou zij niet starten.
- Noteer de aantallen en de regel `echt`. Na elke uitrol moeten ze gelijk zijn; media-items mogen een
  paar verschillen door een scan.
- Een back-up maken kan met de testinlog: `POST /backups`, en daarna `POST /backups/{id}/verify`. Mislukt
  de hersteltest: stop. Er is dan nog niets uitgerold.

## 3. Het oude beeld

Rol uit vanaf de Mac, met dit hele blok in één opdracht. Het stopt vanzelf vóór de uitrol als de worktree of de
map niet klopt. Voor het nieuwe beeld is het hetzelfde blok met de andere map en commit.

```sh
( set -eu
  KOP=<volledig pad naar kop.sh>
  cd <volledig pad naar pakket-oud>
  [ "$(git rev-parse HEAD)" = ca18201cc346d6069f16dae178a4003c018db357 ] || { echo "STOP: andere commit"; exit 1; }
  [ -z "$(git status --porcelain)" ] || { echo "STOP: worktree niet schoon"; exit 1; }
  . "$KOP.stand"
  ROOT=$({ cat "$KOP.stand" "$KOP"; echo 'echo "root: $(dirname "$DIR")"'; } \
    | ssh -o BatchMode=yes synology 'sh -s' | sed -n 's/^root: //p')
  [ -n "$ROOT" ] && [ "$ROOT" = "${BEWAARD_ROOT:-}" ] || { echo "STOP: map onbekend of anders dan in stap 2"; exit 1; }
  echo "uitrol gestart"
  cd pleya_server && PLEYA_INSTANCE=test PLEYA_DEPLOY_ROOT="$ROOT" sh deploy-nas.sh )
```

Staat er "uitrol gestart", dan telt de testserver vanaf nu als uitgerold.

Het einde moet `klaar (testinstance)` zeggen. Weigert het script de map, stop dan; omzeil dat niet. Het
script van de oude commit zegt "hardwareversnelling aan" zodra het device bestaat. Ga daar niet op af.

Geef het beeld een eigen tag en lees de uitslag:

```sh
gereed
docker tag "$(docker inspect -f '{{.Image}}' $SRV)" pleya-server-test-pakket:oud
omzetten
```

Doe nu controle 1 tot en met 5 en 7 op het oude beeld. Kies de films op id en gebruik later dezelfde.

## 4. Het nieuwe beeld

Herhaal stap 3 met `../pakket-nieuw`, commit `3779823dae0ee21e0fbd39ba79950de734fd8ff1` en de tag
`pleya-server-test-pakket:nieuw`. Pas de tag ook echt aan: met `oud` overschrijf je de terugweg. Doe daarna alle acht
controles.

## 5. De acht controles

| # | Controle | Geslaagd als |
| --- | --- | --- |
| 1 | De Intel-driver laadt | `H264` heeft `VAEntrypointEncSlice` of `VAEntrypointEncSliceLP` |
| 2 | De server bevestigt de hardware | `omzetten` geeft "omzetten met hardwareversnelling" met `accel` `vaapi`; het nieuwe uitrolscript zegt hetzelfde |
| 3 | HEVC in SDR naar H.264, zonder en met kwaliteitslimiet | Beide keren `hw_accel` `vaapi`, en 0 keer "omzetten met hardware mislukte" in het log |
| 4 | Snelheid, tien minuten lang, met één en met twee sessies | Niet duidelijk trager dan het oude beeld. De meting van oktober was 2,1 s tot het eerste segment en 4,7 keer realtime |
| 5 | Beeld en GPU | De beeldproef geeft twee keer minstens 0,90 en hooguit 0,02 minder dan het oude beeld, en er is geen GPU-hang |
| 6 | Zonder render-device | De server start, meldt "omzetten in software" met een reden, en levert een eerste segment |
| 7 | Moeilijke bestanden | Elke soort levert een eerste segment, en ffprobe geeft op het nieuwe beeld niet meer fouten dan op het oude |
| 8 | Terug en weer vooruit | Na beide stappen gereed, zelfde aantallen, en controle 2 klopt |

**Bij 1.** Noteer ook de driver (`Driver version`). De tweede opdracht probeert de andere driver en
verandert niets aan de server. Zij telt alleen als aanwijzing als de eerste niet werkt.

```sh
docker exec $SRV vainfo --display drm --device /dev/dri/renderD128 2>&1 \
  | grep -E 'Driver version|H264.*EncSlice' || echo "geen driver of geen H264-codering"
docker exec -e LIBVA_DRIVER_NAME=i965 $SRV vainfo --display drm --device /dev/dri/renderD128 2>&1 \
  | grep -E 'Driver version|H264.*EncSlice' || echo "i965: geen driver of geen H264-codering"
```

**Bij 3, 4, 6 en 7.** Schrijf een klein script dat op de NAS draait en omzettingen start zoals deel 7 van
`pleya_server/scripts/chain-smoke.sh` dat doet: inloggen met de testinlog, `POST /playback/plan` met een
toestel dat alleen H.264 kan, de afspeellijst en een segment ophalen, en de sessie daarna opruimen. Zet er
`quality` bij voor de limiet (`max_video_bitrate_kbps` en `max_height`) en `subtitle` met `mode` `burn` voor
inbranden. Het bestand met de testinlog staat in de map van de testserver, dus gebruik `$DIR` en niet het
vaste pad uit dat script. Lees `hw_accel` van de sessie in `GET /transcode-sessions`. Snelheid is de lengte
van de klaargezette segmenten gedeeld door de verstreken tijd. Voor dit script geldt:

- **Alleen deze endpoints:** `POST /auth/login`, `POST /playback/plan`, de afspeellijst en segmenten uit dat plan,
  `GET /transcode-sessions` en `DELETE /playback/sessions/{id}`. Voor de back-up in stap 2 daarnaast
  `POST /backups`, `GET /backups/{id}` en `POST /backups/{id}/verify`. Niets anders. Kies films via de database.
- **Geen wachtwoord of token als procesargument.** Neem het inloggen dus niet over uit `chain-smoke.sh`. Laat `jq`
  het bestand met de testinlog zelf lezen, schrijf aanvraag en header met `umask 077` naar een tijdelijke map, en
  geef ze aan `curl` met `-d @bestand` en `-H @bestand`:

  ```sh
  jq -Rn '[inputs | capture("^(?<key>user|pass)[:=] *(?<value>.*)$")] | from_entries
    | {username: .user, password: .pass}' "$DIR/test-credentials.txt" > "$TMP/login.json"
  ```

- **Niets achterlaten.** Stuur het script via `ssh ... 'sh -s'`, zodat het niet op de NAS komt te staan. De
  tijdelijke map maak je met `mktemp -d` en ruim je op met `trap 'rm -rf "$TMP"' EXIT`, ook als het misgaat. Heb je
  toch een bestand neergezet, haal het dan direct na de laatste controle weg en controleer dat het weg is.

Tel in het log, en druk geen regels af:


```sh
docker logs --since <tijdstip van de uitrol> $SRV 2>&1 | grep -c 'omzetten met hardware mislukte' || true
```

**Bij 5.** Deze proef maakt een eigen testbeeld, codeert het met de GPU zoals de server dat doet, en
vergelijkt het met het origineel. Groen beeld, blokken en verkeerde kleuren zakken. Een film bekijken blijft
open voor mij.

```sh
for r in "-qp 23" "-b:v 8000k -maxrate 8000k -bufsize 16000k"; do
  docker exec $SRV sh -c 'B=testsrc2=size=1920x1080:rate=24:duration=10
    ffmpeg -v error -init_hw_device vaapi=va:/dev/dri/renderD128 -filter_hw_device va -f lavfi -i $B \
      -vf format=nv12,hwupload -c:v h264_vaapi '"$r"' -f matroska pipe:1 \
    | ffmpeg -v info -i pipe:0 -f lavfi -i $B -lavfi "[0:v]format=yuv420p[a];[1:v]format=yuv420p[b];[a][b]ssim" -f null - 2>&1 \
    | grep -o "All:[0-9.]*" || echo "geen beeld"'
done
if dmesg >/dev/null 2>&1; then dmesg | grep -ciE 'gpu hang|i915.*(reset|error)' || true; else echo "dmesg: geen rechten"; fi
```

Vergelijk het getal van `dmesg` met dat op het oude beeld. Vraagt `dmesg` rechten: overslaan, "niet gedaan"
opschrijven, geen `sudo`.

**Bij 6.** Aan het eind gaat het device terug. Doe dat ook als deze controle mislukt.

```sh
docker compose $ZONDER up -d --no-build
gereed
omzetten
```

```sh
docker compose $MET up -d --no-build
gereed
omzetten
```

**Bij 7.** Soorten: HDR10, Dolby Vision profiel 5 en 8, ingebrande PGS en ingebrande ass. Kies per soort één
bestand op id uit `media_streams`. Staat een soort niet op de testserver, schrijf dan "niet gedaan". Of de
kleuren en de timing goed zijn blijft open voor mij.

Een gewone scan bekijkt alleen nieuwe of gewijzigde bestanden met ffprobe en bewijst hier dus weinig. Lees
daarom op beide beelden dezelfde 200 bestanden, eerst de bestanden die eerder niet te lezen waren:

```sh
docker exec $DB psql -U pleya -d pleya -Atc "SELECT rtrim(s.root_path, '/') || '/' || f.relative_path
  FROM media_files f JOIN storage_locations s ON s.id = f.storage_location_id
  WHERE f.role = 'media' AND f.missing_since IS NULL ORDER BY f.version_id IS NOT NULL, f.id LIMIT 200" \
| tr '\n' '\0' | docker exec -i $SRV xargs -0 -n 1 sh -c 'ffprobe -v error -show_format -show_streams "$1" >/dev/null 2>&1
    c=$?; if [ $c -eq 0 ]; then echo goed; elif [ $c -ge 128 ] && [ $c -lt 160 ]; then echo crash; else echo fout; fi' _ \
| sort | uniq -c
```

Eén `crash` is een gezakte controle.

**Bij 8.** Eerst terug, dan weer vooruit. `--no-build` is nodig omdat de nieuwe bronnen in de map staan, en
`$MET` omdat de container anders het render-device kwijt is. De database blijft op PostgreSQL 18.7; het oude
beeld werkt daarmee.

Terug:

```sh
docker tag pleya-server-test-pakket:oud "$(docker inspect -f '{{.Config.Image}}' $SRV)"
docker compose $MET up -d --no-build
gereed
omzetten
[ "$(docker inspect -f '{{.Image}}' $SRV)" = "$(docker image inspect -f '{{.Id}}' pleya-server-test-pakket:oud)" ] && echo "oud beeld draait"
```

Weer vooruit:

```sh
docker tag pleya-server-test-pakket:nieuw "$(docker inspect -f '{{.Config.Image}}' $SRV)"
docker compose $MET up -d --no-build
gereed
omzetten
[ "$(docker inspect -f '{{.Image}}' $SRV)" = "$(docker image inspect -f '{{.Id}}' pleya-server-test-pakket:nieuw)" ] && echo "nieuw beeld draait"
```

## 6. Afsluiten

De PR is nog niet gemerged, dus de testserver eindigt op het oude beeld. **Is er niets uitgerold, sla punt 1 tot en
met 3 dan over** en doe alleen punt 4. Is er wel iets uitgerold, dan doe je alles, ook na de stopregel.

1. **Het oude beeld terug.** Doe "Terug" uit controle 8 als de tag `oud` bestaat. Lukt dat, ga dan naar punt 2.
   Bestaat de tag niet, of mislukt "Terug" (een `STOP`, een foutmelding of een andere uitkomst dan "oud beeld
   draait"), gebruik dan de noodweg. Die zet eerst de composebestanden van stap 2 terug, en daarmee ook de oude
   database-image. Hij werkt ook als de container weg is:

   ```sh
   cp pakket-start/compose.yaml pakket-start/compose.test.yaml pakket-start/compose.hwaccel.yaml .
   TAG=oud; docker image inspect pleya-server-test-pakket:oud >/dev/null 2>&1 || TAG=start
   docker tag "pleya-server-test-pakket:$TAG" "${BEWAARD_BEELD:?geen bewaarde stand}"
   docker compose $MET up -d --no-build --force-recreate
   gereed
   omzetten
   [ "$(docker inspect -f '{{.Image}}' $SRV)" = "$(docker image inspect -f '{{.Id}}' "pleya-server-test-pakket:$TAG")" ] && echo "beeld $TAG draait"
   ```

2. **Rol de oude commit nog één keer uit,** met het blok van stap 3, ook als de noodweg mislukte. Daarna passen
   de bronnen, de composebestanden en de database weer bij `main`. Mislukt deze uitrol, probeer het dan niet nog
   eens. Kijk met `gereed` of de server draait. Zo niet, doe dan één keer de noodweg en stop daarna, wat de
   uitkomst ook is. Meld een gebruikte noodweg of mislukte uitrol bovenaan het verslag, met de laatste stand, en
   dat er andere bronnen op de NAS kunnen staan.
3. Goed is: gereed, "omzetten met hardwareversnelling", dezelfde aantallen als in stap 2, restartpolicy
   `unless-stopped` en een ongewijzigde regel `echt`. Lukt dit niet, zet dat dan bovenaan het verslag.
4. **Opruimen, altijd.** Haal de twee worktrees en je tijdelijke bestanden op de Mac weg, ook `kop.sh.stand`. De
   beeldtags en de map `pakket-start` op de testserver blijven staan als ze er zijn; noem ze in het verslag.

## 7. Verslag

Schrijf `docs/qa/<datum>-server-pakketten-testserver-uitslag.md` op een eigen branch en open een PR. Begin met
"Open, wacht op Michel", en zet erbij of er iets uitgerold is. Geef daarna per controle: geslaagd, gezakt of niet gedaan, met de waarde op het oude
en het nieuwe beeld en de reden als iets niet gedaan is. Sluit af met "geslaagd", "gezakt" of "niet volledig":
niet volledig is het als controle 1, 2, 3, 5, 6 of 8 niet gedaan is. `dmesg` zonder rechten telt daarbij niet
mee, maar staat wel in het verslag.

---

## Niet in deze ronde: de echte server

> **Niet uitvoeren tijdens de proef hierboven.** Dit geldt pas als bundel 2 op de echte server staat, de proef
> geslaagd is, PR #833 gemerged is en Michel ja heeft gezegd op V10
> ([Voor Michel](../plans/2026-12-21-pleya-afmaken/VOOR-MICHEL.md)). De uitrol zelf krijgt een eigen opdracht,
> met een verse back-up en een geslaagde hersteltest vooraf.

Voor de terugweg geldt hier hetzelfde als bij de testserver. De map komt ook hier uit de draaiende container;
wijkt zij af van de map waar de uitrol naartoe gaat, dan stop je. Beide blokken draaien op de NAS en beginnen zo:

```sh
set -eu
PATH=$PATH:/usr/local/bin; export PATH
SRV=pleya-server
DIR=$(docker inspect -f '{{index .Config.Labels "com.docker.compose.project.working_dir"}}' $SRV)
[ "$(docker inspect -f '{{index .Config.Labels "com.docker.compose.project"}}' $SRV)" = pleya-server ] || exit 1
case "$DIR" in */pleya-server) ;; *) echo "STOP: onverwachte map"; exit 1 ;; esac
cd "$DIR"
```

Vóór de uitrol:

```sh
docker tag "$(docker inspect -f '{{.Image}}' $SRV)" pleya-server-terug:voor-833
cp compose.yaml compose.yaml.voor-833
```

Terug:

```sh
docker tag pleya-server-terug:voor-833 "$(docker inspect -f '{{.Config.Image}}' $SRV)"
docker compose -f compose.yaml -f compose.hwaccel.yaml up -d --no-build
```

Dit kan zolang het databaseschema niet veranderd is; deze PR verandert het niet. Kwam er in dezelfde uitrol
wel een migratie mee, volg dan "Upgraden" in
[back-ups, terugzetten en upgraden](../pleya-server-operator-backup.md). De database mag op PostgreSQL 18.7
blijven. Moet die ook terug naar 18.6, dan gaat `cp compose.yaml.voor-833 compose.yaml` vóór de laatste regel.

## Bekende verschillen met ffmpeg 5.1

- Ingebrande beeldondertitels (PGS, dvd) komen iets later in beeld en gaan net zoveel later weg. In de
  review was dat 0,125 seconde bij 24 beelden per seconde; in eigen proeven 1 tot 5 beelden, dus hooguit
  ongeveer 0,2 seconde. De vertraging loopt niet op.
- Een uitgepakt ass-spoor heeft regeleinden met LF in plaats van CRLF. De inhoud is gelijk.
- De duur van een bestand kan in het zesde cijfer achter de komma verschillen.

## Vervolg, niet in deze PR

- Pakketten installeren uit `snapshot.debian.org` op een vaste datum. Dan liggen ook de Intel-drivers
  en `libva` vast, en blijft een oude build bouwbaar. De datum moet dan wel met de hand omhoog, en de NAS
  moet dat adres kunnen bereiken.
