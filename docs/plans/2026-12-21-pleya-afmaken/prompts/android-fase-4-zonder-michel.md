# Android fase 4 zonder jou: de nieuwe versie bouwen en klaarzetten

**Je kunt deze prompt nu plakken.** #817 tot en met #820 staan op `main`, en deze tekst zelf kwam erop met
#824. De sessie controleert dat en stopt als er een ontbreekt.

De sessie bouwt één Android-app voor tv, telefoon en tablet, probeert hem op een nagebootste telefoon en
tv, en zet hem klaar naast de versie die nu op je downloadpagina staat. Ze zet hem niet open: de knop op
`pleya.app/install` geeft daarna nog steeds de oude versie en niemand krijgt een melding.

Roadmap: A-27, fase 4 van het [Android-plan](../../2026-12-24-android/PLAN.md). Zet je Mac aan en
ontgrendeld en plak alles onder de lijn in een nieuwe Claude Code-sessie in je Pleya-map.

Wat je vooraf moet weten:

1. **Alles hangt aan de sleutel waarmee de vorige versie is ondertekend.** Je weet niet of je die nog
   hebt; dat hoeft ook niet. De sessie kijkt alleen op de vaste plek in de projectmap. Staat hij daar niet,
   of is het een andere, dan stopt ze en zegt ze dat. Ze maakt nooit een nieuwe. Met een andere sleutel moet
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
- **Maak nooit een nieuwe sleutel** en wijzig de bestaande niet. Ik weet niet of hij er
  nog is. Kijk alleen waar het project hem zelf aanwijst (stap 3). Doorzoek niet de rest van mijn Mac, ook
  mijn thuismap, sleutelhanger, wachtwoordkluis en back-ups niet.
- Wachtwoorden, de inhoud van `key.properties` en de plek van het sleutelbestand komen nooit in chat,
  uitvoer, log, commit of verslag. Zet nooit `set -x` aan.
- Gebruik nooit `git add -A`, `git add .` of `git commit -a`. Voeg alleen de bestanden van het verslag toe, bij
  naam, en pas als de symlinks uit stap 3 weg zijn.
- Geen netwerkadressen, geen mapnamen uit de downloadmap op de NAS en geen toestelnamen in het verslag.
- Op de NAS schrijf je alleen in de map `inbox` en via `scripts/android_apk_publish.sh`. Verwijder,
  hernoem of vervang daar niets met de hand. Gebruik steeds dezelfde ssh-gebruiker en laat nooit twee
  opdrachten van dit script tegelijk lopen.
- **Niet doen:** `openzetten`, `terugzetten`, `website/deploy-nas.sh`, `scripts/release.sh android` (dat gaat naar
  Google Play), iets mergen, een release of tag maken.
- Gebruik geen inlog van mij, ook niet op de emulator.
- **Alleen emulators die je zelf startte.** Aan deze Mac kan mijn telefoon of tv hangen, ook via wifi.
  In elke adb-opdracht staat het nummer van jouw eigen emulator uitgeschreven, zoals `-s emulator-5580`
  (zie stap 5). Nooit een variabele: is die leeg, dan kiest adb zelf het toestel dat er hangt. Elk ander toestel in
  `adb devices` raak je nooit aan: niets installeren, verwijderen, uitlezen of er een beeld van maken, en ook de
  verbinding laat je staan. Gebruik geen `flutter run` en geen `flutter install`. Weet je niet zeker welk
  toestel het is, stop dan.
- Klopt een pad, vlag of naam hieronder niet met de repo of de NAS, zoek het dan uit in de repo. Kom je
  er niet uit, stop dan en schrijf het op. Niet raden.

## 1. De versie vastleggen

1. `git remote -v`. Zoek de remote die naar `github.com/michelknoop21/pleya` wijst; `origin` kan op deze
   Mac een andere server zijn. Haal `main` van die remote op.
2. `gh pr view <nr> --repo michelknoop21/pleya --json state,mergeCommit` voor 817, 818, 819, 820
   en 824. Alle vijf moeten `MERGED` zijn, en elke mergecommit moet in `main` zitten (`git merge-base --is-ancestor`).
   Zo niet: stop en zeg welke ontbreekt.
3. Neem de kop van `main` als vaste sha voor de hele ronde en schrijf hem op. Kijk met
   `gh run list --repo michelknoop21/pleya --commit <sha>` of de controles groen zijn, en in de run van
   `CI - Sanity Checks` of de taak `Android Release APK` echt gebouwd heeft. Loopt er nog een, wacht dan.
   Rood is stoppen.
4. Werk in de bestaande release-worktree, of maak er een, op precies die sha. Wijzig mijn andere
   worktrees niet. Controleer `flutter --version` tegen `.fvmrc`, Java 17, en dat `ANDROID_HOME` gezet is.
   `aapt2` en `apksigner` staan in de nieuwste map onder `$ANDROID_HOME/build-tools/`.

## 2. De versie die er nu staat, alleen lezen

1. Maak een werkmap buiten de repo, met een eigen naam. Niet met `mktemp` en niet in de map voor tijdelijke
   bestanden: `scripts/prune_old_builds.sh` ruimt daar op, en de twee APK's zijn in fase 5 nog nodig. Tel eerst hoeveel bestanden er zijn, zonder de naam van de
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

1. Kijk of `android/key.properties` bestaat in de worktrees van dit project (`git worktree list`), en
   nergens anders. Toon de inhoud nooit, ook niet met `cat`, `grep` of een leestool. Deze opdracht
   zoekt en vergelijkt, en toont alleen het aantal, `GELIJK` of `VERSCHILLEND`, en de projectmappen:

   ```bash
   bash <<'SH'
   first=""; n=0; verdict=GELIJK
   while IFS= read -r dir; do
     f="$dir/android/key.properties"
     [ -f "$f" ] || continue
     n=$((n + 1)); echo "map: $dir"
     if [ -z "$first" ]; then first="$f"; elif ! cmp -s "$first" "$f"; then verdict=VERSCHILLEND; fi
   done < <(git worktree list --porcelain | sed -n 's/^worktree //p')
   echo "aantal: $n $verdict"
   SH
   ```

   Aantal 0 of `VERSCHILLEND`: stop, zie punt 5. Kies dan nooit zelf. Gelijke kopieën tellen als één. Doe punt
   2 en 3 dan voor elke kopie tot er een past: een `storeFile` zonder volledig pad wijst per projectmap naar
   een ander bestand. Past er geen, dan stop je.
2. Vraag de vingerafdruk van de sleutel op. Dit toont geen wachtwoord en geen pad:

   ```bash
   python3 - <pad naar android/key.properties> <<'PY'
   import os, subprocess, sys
   path = os.path.abspath(sys.argv[1])
   pairs = (line.split("=", 1) for line in open(path) if "=" in line and not line.lstrip().startswith("#"))
   v = {key.strip(): value.strip() for key, value in pairs}
   if not all(v.get(name) for name in ("storeFile", "storePassword", "keyAlias", "keyPassword")):
       sys.exit("STOP: key.properties is niet volledig ingevuld")
   store = os.path.join(os.path.dirname(path), "app", v["storeFile"])
   if not os.path.isfile(store):
       sys.exit("STOP: het sleutelbestand waar key.properties naar wijst bestaat niet")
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
   gelijk, of komt er `STOP` uit: **stop**, zie punt 5.
4. Staat `key.properties` in een andere worktree dan die waarin je bouwt, zet er dan een symlink naar
   toe. Is `storeFile` geen absoluut pad, dan geldt het vanaf `android/app` en heeft ook het
   sleutelbestand daar een symlink nodig, met dezelfde naam. Maak nooit een kopie en geef niets een andere
   naam: git negeert alleen `key.properties`, `*.jks` en `*.keystore`. Controleer met `git status --short` dat
   ze er niet in staan; staat er toch een, haal hem weg en stop. Haal de symlinks na de build weg.
5. **Stoppen vanwege de sleutel.** Bouw niets, maak geen andere sleutel en zoek niet verder. Schrijf het
   korte verslag van stap 8, met bovenaan precies één van deze regels, en zeg hetzelfde in je eindbericht:
   - "De sleutel ontbreekt: er staat geen `key.properties` in de projectmap."
   - "Er staan verschillende `key.properties` in de projectmappen, en ik kies er geen." Noem alleen het aantal, niet
     de mappen; ik vind ze met `git worktree list`.
   - "De sleutel ontbreekt: `key.properties` is er, maar het sleutelbestand niet."
   - "De sleutel is er, maar gaat niet open met deze gegevens" (ook als `key.properties` niet volledig is).
   - "De sleutel past niet bij de versie op de downloadpagina."

   Zet erbij wat ik kan doen. Verschillen ze: de goede laten staan en de andere uit de projectmappen halen,
   niet hernoemen. Anders: het `.jks`- of `.keystore`-bestand en `key.properties` zelf zoeken op een oudere
   computer of in een back-up. `key.properties` komt met precies die naam in `android/`; het sleutelbestand
   blijft buiten de projectmappen en `storeFile` krijgt het volledige pad. Een kopie met een andere naam in een
   projectmap kan per ongeluk in de openbare repo komen. Daarna deze prompt opnieuw plakken. Lukt
   dat niet, dan is een nieuwe sleutel mijn keuze, want dan moet iedereen de app verwijderen en opnieuw inloggen.

## 4. Bouwen en controleren

1. Kies de versiecode: hoger dan die van de oude APK, en hoger dan het hoogste buildnummer in
   `docs/RELEASES.md` en `pubspec.yaml`. Een oude APK per processortype kan duizenden hoger genummerd
   zijn; dan is het dat nummer plus 1. Laat `pubspec.yaml` zelf ongewijzigd.
2. Bouw één universele APK. Zet `AMAZON` uit: die verhoogt het nummer en laat een processortype weg.

   ```bash
   scripts/prune_old_builds.sh
   unset AMAZON
   flutter pub get --enforce-lockfile
   scripts/pleya-heavy run --label build-android -- flutter build apk --release --build-number=<versiecode> --dart-define=ENABLE_ANDROID_UPDATE_CHECK=true > <werkmap>/build.log 2>&1; echo "klaar: $?"
   ```

   Geen `--split-per-abi` en geen andere vlaggen. Zonder `ENABLE_ANDROID_UPDATE_CHECK` meldt deze versie
   later nooit dat er een nieuwe is. Ontbreekt `key.properties`, dan stopt de build zelf.

   De uitvoer gaat naar `build.log`, omdat Gradle bij een fout de plek van het sleutelbestand kan noemen.
   Dat bestand blijft in de werkmap. Gaat het mis, vraag dan eerst alleen op welke taak faalde:

   ```bash
   grep -oE "Execution failed for task '[^']*'" <werkmap>/build.log
   ```

   Staat er `sign` of `package` in die naam (hoofdletters maken niet uit), of komt er geen naam uit: toon
   niets uit het log en meld alleen dat de ondertekening of het inpakken niet lukt. Bij een andere taak mag
   je het zo lezen:

   ```bash
   grep -viE 'keystore|storefile|from store|key\.properties|FileNotFound|\.jks|\.p12|\.pfx|passw|signing|alias' <werkmap>/build.log | tail -40
   ```

3. Controleer de APK zelf:

   ```bash
   scripts/check_release_apk.sh build/app/outputs/flutter-apk/app-release.apk <vingerafdruk uit stap 2>
   ```

   Goed is alleen als de laatste regel zegt dat alles klopt. Lees met `aapt2 dump badging` na dat de
   versiecode de gekozen is en hoger dan de oude. Zo niet: stop.
4. Kopieer de APK naar de werkmap als `nieuw.apk` en noteer de SHA-256. Vanaf hier gebruik je alleen dat
   bestand. Bouw niet opnieuw tussen de proef en het klaarzetten.

## 5. Proef op de emulator

Twee emulators, na elkaar: een telefoon, en Android TV op 1920x1080 met dichtheid 320 (dat is 960x540).
Kijk met `sdkmanager --list` welke systeemimages er voor deze Mac zijn. Lukt een van de twee niet, dan
blijft dat deel open; schrijf op welk deel en waarom.

**Eerst: welk toestel is van jou.**

1. `adb devices`, voordat je iets start. Alles wat daar staat is niet van jou en blijf je van af, ook een
   emulator.
2. Maak twee eigen avd's met een herkenbare naam, zoals `pleya-proef-telefoon` en `pleya-proef-tv`; gebruik
   geen avd die er al was. Start ze op een vaste poort: `emulator -avd pleya-proef-telefoon -port 5580` en
   `emulator -avd pleya-proef-tv -port 5582`. Ze heten dan `emulator-5580` en `emulator-5582`. Stond een van die
   twee al in de lijst van punt 1, kies dan een ander even getal tussen 5554 en 5682 en schrijf dat
   hieronder overal in de plaats.
3. Controleer het: `adb devices` toont het nummer, `adb -s emulator-5580 emu avd name` geeft
   `pleya-proef-telefoon` en `adb -s emulator-5582 emu avd name` geeft `pleya-proef-tv`. Klopt er een niet: stop de
   proef en zet niets klaar.
4. Schrijf dat nummer in elke opdracht voluit. Alleen `adb devices` draai je zonder nummer.

**Testbron.** Gebruik de nepserver van Pleya Verify, niet mijn servers, en alleen testbestanden die je hier
zelf maakt; gebruik nooit een film of ondertitel van mij. De nepserver onthoudt de inlog alleen zolang hij
draait, dus laat hem de hele proef aan.

Zet de twee bestanden uit de [bijlage](#bijlage-bestanden-voor-de-proef) in `<werkmap>/proef` en draai:

```bash
python3 <werkmap>/proef/ondertitels.py <werkmap>/proef
cd pleya_verify/fixture_server && dart pub get
dart run --packages=.dart_tool/package_config.json <werkmap>/proef/nepserver.dart <werkmap>/proef
```

Laat de laatste opdracht in de achtergrond lopen; goed is "klaar op poort 18099". De server heeft dan de
bibliotheken Movies en Shows, en Ondertitels met zes proeffilms van een minuut. Ontbreekt ffmpeg of lukt het
maken niet, installeer dan niets: de server start ook zonder die films en punt 7 hieronder blijft open.

**Inloggen, in deze volgorde.** Het eerste scherm biedt alleen Plex en Jellyfin; Pleya Server voeg je
daarna toe. Vanaf de emulator is de Mac `10.0.2.2`. De app kan in het Engels staan.

1. Kies op het eerste scherm Jellyfin (Connect to Jellyfin), adres `http://10.0.2.2:18099/jellyfin`. Elke naam
   en elk wachtwoord werkt. Je komt in een app zonder films; dat klopt.
2. Voeg Pleya Server toe. Telefoon: Mijn Pleya, Servers, Verbinding toevoegen, Pleya Server toevoegen (Add
   Pleya Server). Tv: Mijn Pleya, Servers, Verbinding toevoegen, Verbinden met Pleya Server (Connect to Pleya
   Server). Servers staat ook onder Instellingen. Adres `http://10.0.2.2:18099`, installatiecode `VERIFY-SETUP-CODE`, een zelfbedachte naam en
   wachtwoord. Hier komen de films vandaan.
3. De installatiecode werkt één keer. Daarna, ook na een schone installatie en op de tweede emulator,
   vraagt de app alleen dezelfde naam en hetzelfde wachtwoord.

Dit geldt voor de oude en de nieuwe app; in de oude kan een scherm anders heten. Kan de oude app geen Pleya
Server toevoegen, doe het bijwerken dan met alleen de Jellyfin-inlog en voeg Pleya Server toe na het
bijwerken. Lukt het toevoegen in de nieuwe app niet, dan is dat een fout: stop.

**Op elke emulator:**

1. **Bijwerken.** Opdracht A, inloggen zoals hierboven, een instelling wijzigen die je straks herkent, en de
   app sluiten. Dan opdracht B. Goed: hij installeert zonder fout, je bent nog ingelogd op beide servers, de
   instelling staat er nog en opdracht C geeft het nieuwe nummer. Verwijder de app nooit om een fout heen
   te werken: weigert Android het bijwerken, dan is dat de uitkomst en **stop je de hele ronde**. Ook als
   de inlog of de instelling weg is: stop. Past de oude APK niet op het processortype van de emulator, dan
   blijft het bijwerken open voor mijn proef.
2. **Schoon.** Nu wis je de app. Eerst opdracht D: die moet de naam van jouw avd geven. Dan opdracht E en F,
   en opnieuw inloggen.
3. **Rondkijken.** Home, Films, een titel, Zoeken, Instellingen. Op tv alleen met de pijltjes, OK en
   Terug (opdracht G, met steeds een andere toets): er moet steeds iets geselecteerd zijn. Let op de eerste
   inlog, Persoon en Collectie voor zover de testbron ze heeft. Kies je op tv bij de eerste inlog Plex, dan staan er een
   echte code en QR van Plex in beeld: kies daarna Jellyfin, log er niet mee in en zet er geen beeld van in het verslag.
4. **Een film starten.** De testfilm is een blauw vlak van 15 seconden zonder geluid. Goed: hij speelt,
   pauzeert, en Terug brengt je op de titel.
5. **Geen melding.** Er staat nog geen versiebestand op de site, dus er mag geen melding van een nieuwe
   versie komen.
6. **Beelden.** Opdracht H; bekijk ze zelf.
7. **Ondertitels (#820)**, met de films uit de bibliotheek Ondertitels. Op tv alle punten, op de telefoon
   a tot en met d. Laat ExoPlayer als speler en het beeld op 100% staan. De grootte en ASS-overschrijving
   staan onder Instellingen, Ondertitelstijl; op tv onder Taal en ondertitels. Klein is 30, normaal 38 en
   groot 48. Kies het spoor in de speler en begin elke film vooraan. Maak een beeld zodra de knoppen weg zijn
   en meet de hoogte van de hoofdletter H in pixels.
   - a. **Omgezette tekst.** Zet de grootte op 48 vóór het starten. `Proef ass`, spoor Omgezet: meteen groot,
     zonder iets aan te passen. Daarna `Proef ass-volgende`: ook meteen groot. Herhaal met 30.
   - b. **Eigen stijl bij No.** ASS-overschrijving op No. `Proef ass`, spoor Eigen stijl: "Hamburg Eigen" en
     "Bord" blijven even groot bij 30, 38 en 48, bij de start en na een wijziging tijdens het kijken.
   - c. **Eigen stijl bij Force.** ASS-overschrijving op Force en de film opnieuw starten: "Hamburg Eigen"
     volgt de grootte, "Bord" heeft een vaste plek en blijft gelijk. Zet hem daarna terug op No.
   - d. **Wisselen.** Bij No en 48 in `Proef ass` van Omgezet naar Eigen stijl en terug.
     Goed: Omgezet is steeds even groot als bij a op 48, Eigen stijl steeds even groot als bij b. Op 48 zijn de
     twee bijna even groot; dat hoort zo.
   - e. **Gewone tekst.** `Proef srt-169` en `Proef srt-239` bij dezelfde grootte, elk met een beeld. Op tv is
     de tekst bij 239 naar verwachting ongeveer een kwart kleiner. Dat is geen fout: ik kies later of het
     anders moet. Noteer de twee maten.
   - f. **Plaatjes (PGS).** `Proef pgs-169` en `Proef pgs-239` tonen een wit vierkant. Meet breedte en hoogte.
     Bij 169 zijn die gelijk. Is het bij 239 minder hoog dan breed, dan drukt de speler het plat; dat
     vermoeden we en is nog niet gemeten. Noteer de verhouding.

   Klopt a, b, c of d niet, of is het vierkant plat, zet dat dan bovenaan in het verslag. Het klaarzetten
   mag dan doorgaan. Komen er helemaal geen ondertitels in beeld of loopt de speler vast, dan stop je.

De opdrachten voor de **telefoon**:

```bash
# A
adb -s emulator-5580 install <werkmap>/oud.apk
# B
adb -s emulator-5580 install -r <werkmap>/nieuw.apk
# C
adb -s emulator-5580 shell dumpsys package nl.michelknoop.pleya | grep versionCode
# D
adb -s emulator-5580 emu avd name
# E
adb -s emulator-5580 uninstall nl.michelknoop.pleya
# F
adb -s emulator-5580 install <werkmap>/nieuw.apk
# H
adb -s emulator-5580 exec-out screencap -p > <bestand>.png
# I, als je klaar bent
adb -s emulator-5580 emu kill
```

De opdrachten voor de **tv**:

```bash
# A
adb -s emulator-5582 install <werkmap>/oud.apk
# B
adb -s emulator-5582 install -r <werkmap>/nieuw.apk
# C
adb -s emulator-5582 shell dumpsys package nl.michelknoop.pleya | grep versionCode
# D
adb -s emulator-5582 emu avd name
# E
adb -s emulator-5582 uninstall nl.michelknoop.pleya
# F
adb -s emulator-5582 install <werkmap>/nieuw.apk
# G
adb -s emulator-5582 shell input keyevent KEYCODE_DPAD_DOWN
# H
adb -s emulator-5582 exec-out screencap -p > <bestand>.png
# I, als je klaar bent
adb -s emulator-5582 emu kill
```

Loopt de app vast, start hij niet, of kom je met de pijltjes ergens niet meer weg: stop en zet niets
klaar. Een schoonheidsfout schrijf je op.

Zet daarna de nepserver uit, en je eigen emulators met opdracht I. Geen `adb kill-server` en geen
`adb disconnect`.

## 6. Wat een echt toestel vraagt

Dit doe je niet. Zet het in het verslag onder "Open, wacht op Michel", met per regel wat ik moet doen en
wat goed is:

1. **Nodig vóór het openzetten:** de nieuwe versie over de oude heen op één Android TV en één telefoon.
   Goed: ik ben nog ingelogd en een film speelt.
2. De afstandsbediening (#819). Een emulator hoort andere toestellen op het netwerk niet, dus dit kan
   alleen met een echte telefoon. Android-telefoon en Apple TV op dezelfde wifi, Pleya open op allebei, met
   hetzelfde account. Op de telefoon: Mijn Pleya, Afstandsbediening. Goed: de Apple TV staat binnen tien
   seconden in de lijst, verbinden lukt en een paar knoppen doen wat ze zeggen. Blijft de lijst leeg:
   Handmatige verbinding met `<ip-adres van de Apple TV>:48632`; zonder de poort werkt het niet. Werkt dat wel, dan ligt het aan het zoeken.
3. De grootte van ondertitels (#820), op de tv en de telefoon. De emulator beantwoordt al veel (stap 5, punt
   7); dit is de controle met een echte film. Film met ondertitels starten, de grootte op
   Groot zetten, stoppen, en een andere film met ondertitels starten. Goed: die staan meteen groot. Doe het
   ook met een film met opgemaakte ondertitels (ASS); die met een eigen
   stijl blijft even groot, tenzij ASS-overschrijving op Force staat. Niet op de emulator geproefd en dus ook
   open: overschakelen naar mpv als ExoPlayer een film niet aankan, een los `.ass`-bestand, VobSub, en een
   film die een server omzet naar lagere kwaliteit.
4. Een persoon met meer dan 200 titels op een trage Android TV: blijft het scherm vlot?
5. Zoeken op Android TV: komt Omlaag vanuit het zoekveld bij de resultaten?
6. Spelerpaneel op een zwak tv-kastje: hapert het openen?
7. Live tv op Android TV: doet Play/Pause van de afstandsbediening het?

Schrijf bij punt 1 hoe ik aan de kandidaat kom zonder dat het adres in de repo of het verslag belandt:
de naam van het bestand, en dat ik in een sessie op deze Mac om de link kan vragen.

## 7. Klaarzetten

Alleen als stap 1 tot en met 5 goed zijn. Stond het bijwerken in stap 5 open vanwege het processortype,
dan mag het klaarzetten wel. Dat geldt ook als de ondertitelproef (punt 7) open bleef of afweek, behalve als er
helemaal geen ondertitels in beeld kwamen of de speler vastliep. Is de proef op een van de twee emulators helemaal niet gelukt, dan zet je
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
3. Controleer dat er niets veranderd is voor anderen. De SHA-256 van `pleya-latest.apk` op de NAS moet nog
   die van stap 2 zijn; vraag hem zo op, dan komt de map niet in beeld:

   ```bash
   ssh synology 'cat /volume1/docker/pleya/downloads/*/pleya-latest.apk | sha256sum'
   ```

   `controleer` moet hetzelfde zeggen als in stap 2.

## 8. Het verslag

1. Schrijf `docs/qa/<datum>-android-fase-4.md` op een eigen branch vanaf `main`: de sha, de versiecodes
   en versienamen van oud en nieuw, of de sleutel past (ja of nee), de uitkomst van
   `check_release_apk.sh`, de SHA-256 van de kandidaat, per emulator wat werkte en wat niet, en een paar
   beelden. Bovenaan staat "Open, wacht op Michel".
2. Zet daaronder wat er na mijn proef nog moet gebeuren (fase 5 van het plan), zonder het te doen:
   - de site eenmalig opnieuw uitrollen met `website/deploy-nas.sh`, vóór het eerste openzetten. Daarmee gaan
     ook de bijgewerkte privacypagina en de grens op het logboek van de webserver live. Een 404
     op `pleya.app/android-version.json` bewijst niets, want die komt voor en na de uitrol. Kijk of de
     regel er staat: `ssh synology 'export PATH=$PATH:/usr/local/bin; docker exec pleya grep -c android-version.json /etc/nginx/conf.d/default.conf'`.
     **Eerst** de voorwaarde voor uitrol in rij E-04 van `docs/ROADMAP.md` nakijken. Is die build er nog niet, dan
     wachten de site en daarmee ook het openzetten. Schrijf dat in het verslag en in je eindbericht, met wat er nog
     ontbreekt. Een oudere commit uitrollen helpt niet: geen enkele heeft de juiste privacypagina zonder de teksten
     die op die build wachten. Fase 4 zelf loopt hierop niet vast: de rest van dit verslag maak je gewoon af;
   - `openzetten <versiecode> --huidig <versiecode van de oude APK>`, met beide nummers ingevuld, dan
     `controleer`, en downloaden via de knop om de SHA-256 te vergelijken;
   - de melding echt zien: op een eigen emulator dezelfde commit met een buildnummer één lager dan de
     uitgegeven versie. Goed: de melding komt, Later en Terug werken en de knop gaat naar de pagina. Ook op
     Android TV zonder browser, en met een lopende film;
   - de weg terug als het misgaat: `terugzetten <versiecode>`, zonder nummer krijg je de lijst. Dat helpt
     alleen wie nog niet bijwerkte;
   - `docs/RELEASES.md` bijwerken.
3. Werk in dezelfde PR de stand in `docs/plans/2026-12-24-android/PLAN.md` en rij A-27 in `docs/ROADMAP.md` bij.
4. Lees de hele diff na op wachtwoorden, paden naar de sleutel, adressen en de map van de download.
   Open daarna een concept-PR volgens `.github/pull_request_template.md`, met `Roadmap: A-27`.
5. Laat `oud.apk` en `nieuw.apk` in de werkmap staan en noem in je eindbericht aan mij waar die is, niet
   in de repo. Controleer dat de symlinks uit stap 3 weg zijn.

Maak duidelijk wat je zelf gezien hebt, wat alleen een script controleerde en wat niet gecontroleerd kon
worden. Merge niets. Schrijf in het Nederlands, kort en in gewone taal.

## Bijlage: bestanden voor de proef

`<werkmap>/proef/ondertitels.py` maakt de testfilms, met alleen Python en ffmpeg:

```python
import os, struct, subprocess, sys

out = sys.argv[1]
os.makedirs(out, exist_ok=True)
path = lambda name: os.path.join(out, name)

def write(name, data):
    with open(path(name), "wb") as f:
        f.write(data if isinstance(data, bytes) else data.encode())

write("tekst.srt", "1\n00:00:00,500 --> 00:00:59,000\nHamburg Omgezet\n")
write("eigen.ass", """[Script Info]
ScriptType: v4.00+
PlayResX: 1920
PlayResY: 1080

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Eigen,Arial,70,&H0000FFFF,&H0000FFFF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,3,0,2,40,40,60,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:00.50,0:00:59.00,Eigen,,0,0,0,,Hamburg Eigen
Dialogue: 0,0:00:00.50,0:00:59.00,Eigen,,0,0,0,,{\\pos(960,300)}Bord
""")

# PGS: een wit open vierkant van 200 bij 200 op een vlak van 1920x1080.
def run(n, colour):
    if colour:
        return bytes([0, 0x80 | n, colour]) if n < 64 else bytes([0, 0xC0 | n >> 8, n & 255, colour])
    return bytes([0, n]) if n < 64 else bytes([0, 0x40 | n >> 8, n & 255])

rows = [run(200, 1) if y < 20 or y >= 180 else run(20, 1) + run(160, 0) + run(20, 1) for y in range(200)]
rle = b"".join(row + b"\0\0" for row in rows)

def segment(ms, kind, body):
    return b"PG" + struct.pack(">IIBH", ms * 90, 0, kind, len(body)) + body

def screen(ms, number, shown):
    head = struct.pack(">HHBHBBBB", 1920, 1080, 0x10, number, 0x80 if shown else 0, 0, 0, 1 if shown else 0)
    place = struct.pack(">HBBHH", 0, 0, 0, 860, 500)
    data = segment(ms, 0x16, head + (place if shown else b""))
    data += segment(ms, 0x17, struct.pack(">BBHHHH", 1, 0, 860, 500, 200, 200))
    if shown:
        data += segment(ms, 0x14, bytes([0, 0, 1, 235, 128, 128, 255]))
        data += segment(ms, 0x15, struct.pack(">HBB", 0, 0, 0xC0) + (len(rle) + 4).to_bytes(3, "big")
                        + struct.pack(">HH", 200, 200) + rle)
    return data + segment(ms, 0x80, b"")

write("vierkant.sup", screen(500, 0, True) + screen(59000, 1, False))

def film(name, height, subs):
    cmd = ["ffmpeg", "-y", "-v", "error", "-f", "lavfi", "-i", f"color=c=0x404040:s=1920x{height}:r=24:d=60"]
    for source, _, _ in subs:
        cmd += ["-i", path(source)]
    cmd += ["-map", "0:v"]
    for i, (_, codec, title) in enumerate(subs):
        cmd += ["-map", f"{i + 1}:s", f"-c:s:{i}", codec, f"-metadata:s:s:{i}", f"title={title}"]
    cmd += ["-c:v", "libx264", "-preset", "ultrafast", "-pix_fmt", "yuv420p", path(name + ".mkv")]
    subprocess.run(cmd, check=True)

film("ass", 1080, [("tekst.srt", "ass", "Omgezet"), ("eigen.ass", "copy", "Eigen stijl")])
film("ass-volgende", 1080, [("tekst.srt", "ass", "Omgezet")])
film("srt-169", 1080, [("tekst.srt", "srt", "Tekst")])
film("srt-239", 804, [("tekst.srt", "srt", "Tekst")])
film("pgs-169", 1080, [("vierkant.sup", "copy", "Vierkant")])
film("pgs-239", 804, [("vierkant.sup", "copy", "Vierkant")])
```

`<werkmap>/proef/nepserver.dart` start de nepserver met die films erbij:

```dart
import 'dart:io';

import 'package:pleya_verify_fixture_server/http_adapter.dart';
import 'package:pleya_verify_fixture_server/named_fixtures.dart';
import 'package:pleya_verify_fixture_server/pleya_fake_server.dart';

Future<void> main(List<String> args) async {
  final server = PleyaFakeServer(setupRequired: true);
  applyNamedFixture(server, 'catalog.mixed.v1');
  final films = [
    for (final naam in ['ass', 'ass-volgende', 'srt-169', 'srt-239', 'pgs-169', 'pgs-239'])
      if (File('${args.first}/$naam.mkv').existsSync()) naam,
  ];
  server.addLibrary(id: 'ondertitels', title: 'Ondertitels', kind: 'movies', itemCount: films.length);
  for (final film in films) {
    server.addItem(id: film, kind: 'movie', title: 'Proef $film', libraryId: 'ondertitels', year: 2026, durationMs: 60000);
    server.versionBytes['$film-v1'] = File('${args.first}/$film.mkv').readAsBytesSync();
  }
  final adapter = FixtureHttpServer(server: server, controlToken: FixtureHttpServer.generateControlToken());
  await adapter.start(port: 18099);
  stdout.writeln('klaar op poort ${adapter.port}');
}
```
