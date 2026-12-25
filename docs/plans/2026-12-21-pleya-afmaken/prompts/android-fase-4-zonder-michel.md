# Android fase 4 zonder jou: de nieuwe versie bouwen en klaarzetten

**Gebruik deze prompt pas als #817, #818, #819 en #820 op `main` staan.** De sessie controleert dat zelf
en stopt anders.

De sessie bouwt één Android-app voor tv, telefoon en tablet, probeert hem op een nagebootste telefoon en
tv, en zet hem klaar naast de versie die nu op je downloadpagina staat. Ze zet hem niet open: de knop op
`pleya.app/install` geeft daarna nog steeds de oude versie en niemand krijgt een melding.

Roadmap: A-27, fase 4 van het [Android-plan](../../2026-12-24-android/PLAN.md). Zet je Mac aan en
ontgrendeld en plak alles onder de lijn in een nieuwe Claude Code-sessie in je Pleya-map.

Wat je vooraf moet weten:

1. **Alles hangt aan de sleutel waarmee de vorige versie is ondertekend.** Staat die niet op je Mac, of
   is het een andere, dan stopt de sessie. Ze maakt nooit een nieuwe. Met een andere sleutel moet
   iedereen de app verwijderen en opnieuw inloggen.
2. **De nieuwe versie is te vinden voor wie de naam raadt.** Ze staat dan al op de server, maar nergens
   op de pagina en zonder melding.
3. **Daarna ben jij aan de beurt:** de nieuwe versie over de oude heen zetten op één Android TV en één
   telefoon. Pas als dat goed gaat, zet een volgende sessie hem open.

---

Je bent de lokale sessie op mijn Mac en werkt zonder mij. Je bouwt de Android-versie van Pleya en zet
hem klaar naast de versie die nu op de NAS staat. Vraag me niets. Heb je mij ergens voor nodig, sla die
stap dan over en schrijf op dat hij open blijft en waarom.

Lees eerst `AGENTS.md`, `docs/agents/heavy-work.md`, `docs/plans/2026-12-24-android/PLAN.md` (fase 4 en 5),
`docs/release-baseline.md` ("Android: APK for the install page") en `website/README.md` ("TV download and
counter" en "Android version file").

## Regels voor de hele ronde

- De stappen gaan op volgorde. Mislukt er een, dan stop je, zet je niets klaar en schrijf je op wat er
  misging. Alleen bij stap 5 en 6 staat erbij wat open mag blijven.
- **Maak nooit een nieuwe sleutel** en wijzig de bestaande niet. Zoek niet in mijn thuismap, sleutelhanger
  of wachtwoordkluis.
- Wachtwoorden, de inhoud van `key.properties` en de plek van het sleutelbestand komen nooit in chat,
  uitvoer, log, commit of verslag. Zet nooit `set -x` aan.
- Geen netwerkadressen, geen mapnamen uit de downloadmap op de NAS en geen toestelnamen in het verslag.
- Op de NAS schrijf je alleen in de map `inbox` en via `scripts/android_apk_publish.sh`. Verwijder,
  hernoem of vervang daar niets met de hand. Gebruik steeds dezelfde ssh-gebruiker en laat nooit twee
  opdrachten van dit script tegelijk lopen.
- **Niet doen:** `openzetten`, `terugzetten`, `website/deploy-nas.sh`, `scripts/release.sh android` (dat gaat naar
  Google Play), iets mergen, een release of tag maken.
- Gebruik geen inlog van mij, ook niet op de emulator.
- Klopt een pad, vlag of naam hieronder niet met de repo of de NAS, zoek het dan uit in de repo. Kom je
  er niet uit, stop dan en schrijf het op. Niet raden.

## 1. De versie vastleggen

1. `git remote -v`. Zoek de remote die naar `github.com/michelknoop21/pleya` wijst; `origin` kan op deze
   Mac een andere server zijn. Haal `main` van die remote op.
2. `gh pr view <nr> --repo michelknoop21/pleya --json state,mergeCommit` voor 817, 818, 819 en 820. Alle
   vier moeten `MERGED` zijn, en elke mergecommit moet in `main` zitten (`git merge-base --is-ancestor`).
   Zo niet: stop en zeg welke ontbreekt.
3. Neem de kop van `main` als vaste sha voor de hele ronde en schrijf hem op. Kijk met
   `gh run list --repo michelknoop21/pleya --commit <sha>` of de controles groen zijn, en in de run van
   `CI - Sanity Checks` of de taak `Android Release APK` echt gebouwd heeft. Loopt er nog een, wacht dan.
   Rood is stoppen.
4. Werk in de bestaande release-worktree, of maak er een, op precies die sha. Wijzig mijn andere
   worktrees niet. Controleer `flutter --version` tegen `.fvmrc`, Java 17, en dat `ANDROID_HOME` gezet is.
   `aapt2` en `apksigner` staan in de nieuwste map onder `$ANDROID_HOME/build-tools/`.

## 2. De versie die er nu staat, alleen lezen

1. Maak een tijdelijke werkmap buiten de repo. Tel eerst hoeveel bestanden er zijn, zonder de naam van de
   map te tonen; het antwoord moet 1 zijn:

   ```bash
   ssh synology 'ls /volume1/docker/pleya/downloads/*/pleya-latest.apk 2>/dev/null | wc -l'
   ssh synology 'cat /volume1/docker/pleya/downloads/*/pleya-latest.apk' > <werkmap>/oud.apk
   ```

   Haal hem niet via de knop op de site op: die telt elke download mee.
2. `aapt2 dump badging <werkmap>/oud.apk`: noteer pakket-id, versiecode, versienaam en processortypen
   (`native-code`).
3. `apksigner verify --print-certs <werkmap>/oud.apk`: noteer de SHA-256 van het certificaat. Noteer ook
   de SHA-256 van het bestand zelf (`shasum -a 256`).
4. Is er geen APK, is het pakket-id niet `nl.michelknoop.pleya`, of staat er `CN=Android Debug`: stop.
5. `ssh synology 'sh -s -- controleer' < scripts/android_apk_publish.sh`. Verwacht: "geen versiebestand".
   Staat er al een, schrijf dan op wat hij meldt; de nieuwe versiecode moet daar ook boven liggen.

## 3. De sleutel

1. Zoek `android/key.properties` alleen in de worktrees van dit project (`git worktree list`). Staat het
   in geen enkele: stop, en zet als eerste in het verslag dat de sleutel ontbreekt.
2. Vraag de vingerafdruk van de sleutel op. Dit toont geen wachtwoord en geen pad:

   ```bash
   python3 - <pad naar android/key.properties> <<'PY'
   import os, subprocess, sys
   path = os.path.abspath(sys.argv[1])
   pairs = (line.split("=", 1) for line in open(path) if "=" in line and not line.lstrip().startswith("#"))
   v = {key.strip(): value.strip() for key, value in pairs}
   store = os.path.join(os.path.dirname(path), "app", v["storeFile"])
   key = subprocess.run(
       ["keytool", "-exportcert", "-rfc", "-keystore", store, "-alias", v["keyAlias"], "-storepass:env", "PW"],
       env={**os.environ, "PW": v["storePassword"]}, capture_output=True, text=True)
   if key.returncode:
       sys.exit("STOP: het sleutelbestand gaat niet open met deze key.properties")
   print(subprocess.run(["openssl", "x509", "-noout", "-fingerprint", "-sha256"],
                        input=key.stdout, capture_output=True, text=True).stdout.strip())
   PY
   ```

3. Vergelijk met de vingerafdruk uit stap 2; dubbele punten en hoofdletters maken niet uit. Niet
   gelijk, of gaat het bestand niet open: **stop**. Bouw niets en maak geen andere sleutel.
4. Staat `key.properties` in een andere worktree dan die waarin je bouwt, zet er dan een symlink naar
   toe. Is `storeFile` geen absoluut pad, dan geldt het vanaf `android/app` en heeft ook het
   sleutelbestand daar een symlink nodig. Haal ze na de build weg. Controleer met `git status` dat git
   ze niet meeneemt.

## 4. Bouwen en controleren

1. Kies de versiecode: hoger dan die van de oude APK, en hoger dan het hoogste buildnummer in
   `docs/RELEASES.md` en `pubspec.yaml`. Een oude APK per processortype kan duizenden hoger genummerd
   zijn; dan is het dat nummer plus 1. Laat `pubspec.yaml` zelf ongewijzigd.
2. Bouw één universele APK. Zet `AMAZON` uit: die verhoogt het nummer en laat een processortype weg.

   ```bash
   scripts/prune_old_builds.sh
   unset AMAZON
   flutter pub get --enforce-lockfile
   scripts/pleya-heavy run --label build-android -- flutter build apk --release --build-number=<versiecode> --dart-define=ENABLE_ANDROID_UPDATE_CHECK=true
   ```

   Geen `--split-per-abi` en geen andere vlaggen. Zonder `ENABLE_ANDROID_UPDATE_CHECK` meldt deze versie
   later nooit dat er een nieuwe is. Ontbreekt `key.properties`, dan stopt de build zelf.
3. Controleer de APK zelf:

   ```bash
   scripts/check_release_apk.sh build/app/outputs/flutter-apk/app-release.apk <vingerafdruk uit stap 2>
   ```

   Goed is alleen als de laatste regel zegt dat alles klopt. Lees met `aapt2 dump badging` na dat de
   versiecode de gekozen is en hoger dan de oude. Zo niet: stop.
4. Kopieer de APK naar de werkmap als `nieuw.apk` en noteer de SHA-256. Vanaf hier gebruik je alleen dat
   bestand. Bouw niet opnieuw tussen de proef en het klaarzetten.

## 5. Proef op de emulator

Twee emulators: een telefoon, en Android TV op 1920x1080 met dichtheid 320 (dat is 960x540). Kijk met
`sdkmanager --list` welke systeemimages er voor deze Mac zijn. Lukt een van de twee niet, dan blijft dat
deel open; schrijf op welk deel en waarom.

**Testbron.** Gebruik de nepserver van Pleya Verify, niet mijn servers. Hij onthoudt de inlog alleen
zolang hij draait, dus laat hem de hele proef aan:

```bash
cd pleya_verify/fixture_server && dart pub get
tail -f /dev/null | dart run bin/serve.dart --port 18099 > <werkmap>/nepserver.json
```

Laat hem in de achtergrond lopen. In `nepserver.json` staat het `controlToken`. Vul de server één keer:

```bash
curl -X POST -H "Authorization: Bearer <controlToken>" -d '{"fixture":"catalog.mixed.v1"}' http://127.0.0.1:18099/__verify/seed
```

Op de emulator is dit `http://10.0.2.2:18099`. Kies in de app Pleya Server, installatiecode
`VERIFY-SETUP-CODE`, met een zelfbedachte naam en wachtwoord. Die code werkt één keer; op de tweede
emulator log je in met dezelfde naam en hetzelfde wachtwoord. Kent de oude app Pleya Server niet, gebruik dan Jellyfin op
`http://10.0.2.2:18099/jellyfin`; elke naam en elk wachtwoord werkt daar, maar er staan geen films in.

**Op elke emulator:**

1. **Bijwerken.** `adb install <werkmap>/oud.apk`, inloggen, een instelling wijzigen die je straks
   herkent, de app sluiten. Dan `adb install -r <werkmap>/nieuw.apk`. Goed: hij installeert zonder fout,
   je bent nog ingelogd, de instelling staat er nog en
   `adb shell dumpsys package nl.michelknoop.pleya | grep versionCode` geeft het nieuwe nummer. Verwijder de app
   nooit om een fout heen te werken: weigert Android het bijwerken, dan is dat de uitkomst en **stop je
   de hele ronde**. Ook als de inlog of de instelling weg is: stop. Past de oude APK niet op het
   processortype van de emulator, dan blijft het bijwerken open voor mijn proef.
2. **Schoon.** App verwijderen, `adb install <werkmap>/nieuw.apk`, eerste inlog doorlopen.
3. **Rondkijken.** Home, Films, een titel, Zoeken, Instellingen. Op tv alleen met de pijltjes, OK en
   Terug (`adb shell input keyevent KEYCODE_DPAD_DOWN` en zo verder): er moet steeds iets geselecteerd
   zijn. Let op de eerste inlog, Persoon en Collectie voor zover de testbron ze heeft.
4. **Een film starten.** De testfilm is een blauw vlak van 15 seconden zonder geluid. Goed: hij speelt,
   pauzeert, en Terug brengt je op de titel.
5. **Geen melding.** Er staat nog geen versiebestand op de site, dus er mag geen melding van een nieuwe
   versie komen.
6. Maak beelden met `adb exec-out screencap -p > <bestand>.png` en bekijk ze zelf.

Loopt de app vast, start hij niet, of kom je met de pijltjes ergens niet meer weg: stop en zet niets
klaar. Een schoonheidsfout schrijf je op.

Zet daarna de nepserver en de emulators uit die je zelf startte.

## 6. Wat een echt toestel vraagt

Dit doe je niet. Zet het in het verslag onder "Open, wacht op Michel", met per regel wat ik moet doen en
wat goed is:

1. **Nodig vóór het openzetten:** de nieuwe versie over de oude heen op één Android TV en één telefoon.
   Goed: ik ben nog ingelogd en een film speelt.
2. Telefoon als afstandsbediening: vindt Companion Remote in Mijn Pleya een Apple TV of computer op
   hetzelfde netwerk, en werkt verbinden met een zelf ingevuld adres?
3. Een persoon met meer dan 200 titels op een trage Android TV: blijft het scherm vlot?
4. Zoeken op Android TV: komt Omlaag vanuit het zoekveld bij de resultaten?
5. Spelerpaneel op een zwak tv-kastje: hapert het openen?
6. Live tv op Android TV: doet Play/Pause van de afstandsbediening het?

Schrijf bij punt 1 hoe ik aan de kandidaat kom zonder dat het adres in de repo of het verslag belandt:
de naam van het bestand, en dat ik in een sessie op deze Mac om de link kan vragen.

## 7. Klaarzetten

Alleen als stap 1 tot en met 5 goed zijn. Stond het bijwerken in stap 5 open vanwege het processortype,
dan mag het klaarzetten wel. Is de proef op een van de twee emulators helemaal niet gelukt, dan zet je
niets klaar.

1. Lees de drie gegevens nog een keer uit `<werkmap>/nieuw.apk`: pakket-id, vingerafdruk en versiecode.
   De SHA-256 moet die van stap 4 zijn.
2. Maak de twee bestanden, zet ze op de NAS en zet ze klaar:

   ```bash
   mkdir -p <werkmap>/uit
   scripts/android_apk_publish.sh voorbereiden <werkmap>/nieuw.apk <werkmap>/uit
   ssh synology 'mkdir -p /volume1/docker/pleya/inbox'
   for f in pleya-kandidaat-<versiecode>.apk pleya-kandidaat-<versiecode>.json; do
     ssh synology "cat > /volume1/docker/pleya/inbox/$f" < "<werkmap>/uit/$f"
   done
   ssh synology 'sh -s -- klaarzetten <versiecode>' < scripts/android_apk_publish.sh
   ```

   Goed: het script zegt dat de kandidaat klaarstaat en dat `pleya-latest.apk` en het versiebestand niet
   zijn aangeraakt. Weigert het, schrijf dan de melding op en stop; los het niet met de hand op.
3. Controleer dat er niets veranderd is voor anderen: de SHA-256 van `pleya-latest.apk` op de NAS is nog
   die van stap 2, en `controleer` zegt hetzelfde als in stap 2.

## 8. Het verslag

1. Schrijf `docs/qa/<datum>-android-fase-4.md` op een eigen branch vanaf `main`: de sha, de versiecodes
   en versienamen van oud en nieuw, of de sleutel past (ja of nee), de uitkomst van
   `check_release_apk.sh`, de SHA-256 van de kandidaat, per emulator wat werkte en wat niet, en een paar
   beelden. Bovenaan staat "Open, wacht op Michel".
2. Zet daaronder wat er na mijn proef nog moet gebeuren (fase 5 van het plan), zonder het te doen:
   - mijn keuze over de zin op de privacypagina, en die zin op de site als ik ja zeg;
   - de site eenmalig opnieuw uitrollen met `website/deploy-nas.sh`, vóór het eerste openzetten. Een 404
     op `pleya.app/android-version.json` bewijst niets, want die komt voor en na de uitrol. Kijk of de
     regel er staat: `ssh synology 'export PATH=$PATH:/usr/local/bin; docker exec pleya grep -c android-version.json /etc/nginx/conf.d/default.conf'`;
   - `openzetten <versiecode> --huidig <versiecode van de oude APK>`, met beide nummers ingevuld;
   - `docs/RELEASES.md` bijwerken.
3. Werk in dezelfde PR de stand in `docs/plans/2026-12-24-android/PLAN.md` en rij A-27 in `docs/ROADMAP.md` bij.
4. Lees de hele diff na op wachtwoorden, paden naar de sleutel, adressen en de map van de download.
   Open daarna een concept-PR volgens `.github/pull_request_template.md`, met `Roadmap: A-27`.
5. Laat `oud.apk` en `nieuw.apk` in de werkmap staan en noem in je eindbericht aan mij waar die is, niet
   in de repo. Controleer dat de symlinks uit stap 3 weg zijn.

Maak duidelijk wat je zelf gezien hebt, wat alleen een script controleerde en wat niet gecontroleerd kon
worden. Merge niets. Schrijf in het Nederlands, kort en in gewone taal.
