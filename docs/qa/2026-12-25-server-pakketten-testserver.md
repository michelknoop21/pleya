# Serverpakketten bijwerken: controle op de testserver

Roadmap A-26, PR #833. Status: **nog niet uitgevoerd**. De ronde is nodig vóór de merge, omdat de
ontwikkelomgeving geen Intel-GPU en geen NAS-kernel heeft. Alles hieronder gaat over de testinstance
(`pleya-server-test`); productie blijft ongemoeid tot de PR gemerged is en Michel akkoord geeft.

Vul per regel de uitkomst in: goed, fout of niet gedaan, met de gemeten waarde.

## Vooraf

1. Zet eerst `main` op de testinstance, zodat het oude en het nieuwe beeld hetzelfde databaseschema
   hebben. Terugzetten met alleen het beeld kan anders niet.

   ```sh
   cd pleya_server && PLEYA_INSTANCE=test sh deploy-nas.sh
   ```

2. Maak een back-up in Beheer en draai er een hersteltest op.
3. Meet op dit oude beeld alvast punt 1, 3 en 4, met dezelfde bestanden als straks.
4. Bewaar op de NAS het oude beeld en de oude compose-bestanden:

   ```sh
   cd /volume1/docker/pleya-server-test
   docker tag "$(docker inspect -f '{{.Image}}' pleya-server-test)" pleya-server-test-terug:voor-833
   cp compose.yaml compose.yaml.voor-833
   ```

5. Rol daarna de branch `claude/server-pakketten-2612` uit met dezelfde opdracht als in stap 1. Noteer
   de volledige commit.

## De acht controles

| # | Controle | Goed als | Oud | Nieuw |
| --- | --- | --- | --- | --- |
| 1 | `docker exec pleya-server-test vainfo --display drm --device /dev/dri/renderD128` | Een Intel-driver laadt, en H264 heeft `VAEntrypointEncSlice` of `VAEntrypointEncSliceLP` | | |
| 2 | De melding van het deployscript en het startlog (opdracht hieronder) | Het log zegt "omzetten met hardwareversnelling" met `accel` `vaapi`, en het deployscript zegt hetzelfde | | |
| 3 | HEVC in SDR omzetten naar H.264, één keer zonder en één keer met een kwaliteitslimiet | Beide keren geeft `GET /transcode-sessions` `hw_accel: vaapi`, en het log zegt nergens "omzetten met hardware mislukte" | | |
| 4 | Tijd tot het eerste segment en snelheid, tien minuten lang, ook met twee sessies tegelijk | Vergelijkbaar met het oude beeld en met de meting van oktober: 2,1 s en ongeveer 4,7 keer realtime | | |
| 5 | Het beeld zelf bekijken en `dmesg` op de NAS lezen | Geen groen beeld, blokken of verkeerde kleuren, geen GPU-hang | | |
| 6 | Starten zonder `compose.hwaccel.yaml` (opdracht hieronder) | De server start, meldt "omzetten in software" met een reden, en een film die omgezet moet worden speelt | | |
| 7 | HDR10, Dolby Vision profiel 5 en 8, ingebrande PGS en ass, een beschadigd bestand, en een volledige scan | Zelfde beeld als eerst, ondertitels op tijd, en de scan geeft niet meer regels "analyse mislukt" dan op het oude beeld | | |
| 8 | Terug naar het oude beeld en weer vooruit | `readyz` groen, titels en kijkstatus gelijk, en punt 2 klopt na beide stappen | | |

Bij 2:

```sh
cd /volume1/docker/pleya-server-test
docker compose -f compose.yaml -f compose.test.yaml -f compose.hwaccel.yaml logs --no-color pleya-server \
  | grep '"msg":"omzetten' | tail -n 5
```

Bij 6, en daarna dezelfde regel mét `-f compose.hwaccel.yaml` om het device terug te geven:

```sh
docker compose -f compose.yaml -f compose.test.yaml up -d --no-build
```

Laadt bij 1 geen bruikbare driver, probeer dan de andere en noteer de uitkomst:

```sh
docker exec -e LIBVA_DRIVER_NAME=i965 pleya-server-test vainfo --display drm --device /dev/dri/renderD128
```

## Terugweg

Terug kan met alleen het beeld zolang het databaseschema niet veranderd is. Deze PR verandert het niet.
Kwam er in dezelfde uitrol wel een migratie mee, volg dan "Upgraden" in
[back-ups, terugzetten en upgraden](../pleya-server-operator-backup.md).

`--no-build` is nodig, want de map bevat na de uitrol de nieuwe bronnen. `compose.hwaccel.yaml` hoort
erbij, anders raakt de container het render-device kwijt; laat hem alleen weg als de NAS geen
`/dev/dri/renderD128` heeft.

**Testinstance**, na stap 4 hierboven:

```sh
cd /volume1/docker/pleya-server-test
docker tag pleya-server-test-terug:voor-833 "$(docker inspect -f '{{.Config.Image}}' pleya-server-test)"
docker compose -f compose.yaml -f compose.test.yaml -f compose.hwaccel.yaml up -d --no-build
```

**Productie**, vóór de uitrol:

```sh
cd /volume1/docker/pleya-server
docker tag "$(docker inspect -f '{{.Image}}' pleya-server)" pleya-server-terug:voor-833
cp compose.yaml compose.yaml.voor-833
```

en terug:

```sh
cd /volume1/docker/pleya-server
docker tag pleya-server-terug:voor-833 "$(docker inspect -f '{{.Config.Image}}' pleya-server)"
docker compose -f compose.yaml -f compose.hwaccel.yaml up -d --no-build
```

De database blijft hiermee op PostgreSQL 18.7, en dat mag: het oude beeld werkt ermee. Moet ook de
database terug naar 18.6, zet dan vóór de laatste opdracht het oude compose-bestand terug. De
databasemap blijft dezelfde.

```sh
cp compose.yaml.voor-833 compose.yaml
```

Beide wegen zijn op 25 december 2026 lokaal nagespeeld met deze compose-bestanden, zonder render-device.
Controleer daarna `readyz` en punt 2. Een volgende uitrol met `deploy-nas.sh` bouwt weer uit de
werkkopie waar hij vandaan komt.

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
