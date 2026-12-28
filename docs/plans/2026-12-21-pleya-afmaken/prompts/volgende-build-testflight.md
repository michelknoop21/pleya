# De volgende TestFlight-build, zonder jou

**Deze prompt kan nu** (stand 28 december 2026), zodra #901 gemerged is; de sessie controleert dat zelf en stopt
anders. Een eerste ronde stopte op 26 december bij de eerste proef op de nagebootste Apple TV; er kwam geen build.
De fouten zaten in de meting en zijn hersteld (#882, #885, #886, #887); daarna slaagden alle drie de proeven op een
nagebootste Apple TV bij GitHub. De sessie draait ze zelf opnieuw. Ze maakt één build voor iPhone, iPad, Apple TV
en Mac, met alles wat sinds build 473 is gemerged, en zet hem in TestFlight. Je hoeft er niet bij te blijven.

Wat er sinds 27 december bij zit: downloads bij een trage of weggevallen server, het filter Beschikbaar in de
kijklijst, de audiotaal en ondertitels per serie die ook op je andere server gelden als Pleya zeker weet dat het
dezelfde serie is (#900, #901) en de app-kant van
kijken op meer toestellen (#898). **Niet in deze build:** het herstel voor beeld-in-beeld op iPhone en iPad
(#899). Dat wacht op een korte controle op je Mac, en die doet deze sessie na het uploaden (stap 6a). Het
herstel komt dan in de build daarna.

Roadmap: regie, P6 in [VOOR-MICHEL](../VOOR-MICHEL.md#1-plakken-op-de-mac). Zet je Mac aan en ontgrendeld,
laat hem aan de stroom, en plak alles onder de lijn in een nieuwe Claude Code-sessie in je Pleya-map. Reken op
een halve dag: eerst drie proeven op een nagebootste Apple TV, dan drie builds na elkaar.

Wat je vooraf moet weten:

1. **De build gaat alleen naar je interne testgroep.** Niets gaat naar de App Store, je server, de NAS, de
   site of de Android-download.
2. **Zet na deze build geen oudere terug.** De app werkt zijn eigen database bij; teruggaan is niet getest.
3. **De nieuwe build komt klaar te staan bij de App Store-versie die je nog moet indienen**, in plaats van de build die
   daar nu staat. Dat gaat bij elke build zo. Er wordt niets ingediend; dat blijft jouw keuze.
4. **Slaagt een proef niet door een fout in de app, dan komt er geen build.** Je krijgt dan een verslag met wat er
   misging.
5. **Daarna ben jij aan de beurt:** de [toestelronde](../TOESTELRONDE.md), met het buildnummer dat de sessie
   noemt. Bundel 2 en 3 staan al op je echte server.
6. **Werk al je toestellen bij naar deze build.** De taalkeuze per serie gaat via iCloud mee. Een toestel dat op
   de oude build blijft, kan die keuzes weer weggooien.
7. **Daarna kun je de serverprompt plakken:** [kijken op meer toestellen op je server](server-afspeelsessie.md).

---

Je bent de lokale sessie op mijn Mac en werkt zonder mij. Je maakt de volgende TestFlight-build van Pleya voor
iOS, tvOS en macOS, zet er testtips bij en schrijft een verslag. Vraag me niets. Heb je mij ergens voor nodig,
sla die stap dan over en schrijf op dat hij open blijft en waarom.

Lees eerst `AGENTS.md`, `docs/agents/heavy-work.md`, `docs/agents/build-and-brand.md`, `docs/TESTFLIGHT.md`,
`docs/testing/pleya-verify-for-agents.md` (tot en met "Running an existing scenario") en in
`docs/DECISIONS.md` het anker `dec-xxx-altijd-testflight-en-ronde-zonder-michel`.

## Regels voor de hele ronde

- De stappen gaan op volgorde. Je stopt bij:
  - een controle op `main` die niet groen is, op één herkansing na voor een storing bij GitHub (stap 1.4);
  - een waarde die de Trakt-login aanzet (stap 2.8 en 4.2);
  - een ontbrekende sleutel, aanmelding of certificaat, of te weinig schijfruimte;
  - een proef die faalt door de app, of waarvan je de oorzaak niet kunt aanwijzen (stap 3);
  - een upload die mislukt (stap 4).

  Stap 6a (de voorcontrole voor #899) houdt de build nooit tegen: lukt daar iets niet, dan schrijf je het op en
  ga je verder. Je doet stap 6a alleen als de upload van minstens één platform gelukt is. Stopte de ronde eerder,
  dan sla je stap 6a over en schrijf je in het verslag dat de voorcontrole open blijft.

  Stoppen betekent: geen omweg, geen tweede route, wel het verslag (stap 7) met wat er misging.
- Sla geen test of controle over en zet er geen uit. Verander geen code, scenario, lane of script om iets groen
  te krijgen.
- **Niet doen:** iets mergen, `--admin`, force-push, een build buiten TestFlight om op een toestel zetten,
  externe testers, App Review, `scripts/release.sh`, `/update-docs`, `website/deploy-nas.sh`,
  `pleya_server/deploy-nas.sh`, iets op de NAS of op `web.pleya.app`, iets met de Android-app. Van fastlane gebruik je
  alleen `beta` (via het releasescript), `notes` en zo nodig `notes_show`. Dus geen `whats_new`, `external`,
  `add_testers`, `attach_builds` of losse platformlane, ook niet als het log zo'n opdracht voorstelt.
- Gebruik geen inlog van mij in de app. De proeven draaien op een nagebootste server met verzonnen titels.
- Maak geen nieuwe sleutel, certificaat of API-toegang aan en vraag geen extra rechten. Zoek er ook niet naar
  buiten de plek waar het project ze zelf verwacht.
- In chat, commit, verslag en PR komen nooit: sleutels, tokens, de inhoud van `.env`, namen van certificaten,
  accountnamen, toestelnamen, netwerkadressen of paden buiten de repo. Buildlogs bewaar je buiten de repo en
  deel je niet; neem alleen de regel over die iets bewijst.
- Zwaar werk loopt via de wachtrij. `scripts/testflight_release.sh` en de Verify-build gaan er zelf in; zet er geen
  extra `pleya-heavy run` omheen. Wacht op ander werk en breek niets af. Raak werk in andere worktrees niet aan.
- Start lange opdrachten op de achtergrond met de uitvoer naar een bestand (`> log 2>&1`), niet via een pipe,
  en bewaar de exitcode. Een pipe naar `tail` maakt van een mislukte build een geslaagde.
- Klopt een pad, lane of naam hieronder niet met de repo, zoek het dan uit in de repo. Kom je er niet uit, stop dan
  en schrijf het op. Niet raden.

## 1. De versie vastleggen

1. `git remote -v`. Zoek de remote die naar `github.com/michelknoop21/pleya` wijst; `origin` kan op deze
   Mac een andere server zijn. Hieronder heet hij `<github>`. Haal `main` op.
2. Neem de kop van `<github>/main` als vaste sha en schrijf hem op. Komt er tijdens de ronde iets bij op `main`,
   dan gaat dat niet mee.
3. Kijk met `gh run list --repo michelknoop21/pleya --commit <volledige sha>` (een korte sha geeft een lege lijst)
   naar `CI - Sanity Checks`, `CI - Server en Web` en `Pleya Verify`. Alle drie moeten groen zijn op precies deze sha.
   Loopt er nog een, wacht dan. Een oudere, groene commit kiezen mag niet. Is er een rood of afgebroken, ga dan naar
   stap 1.4.
4. **Rood of afgebroken: eerst bewijzen waardoor.** Zoek per job die niet slaagde de stap en de regel die het zegt:

   ```bash
   gh run view <run-id> --repo michelknoop21/pleya --json attempt,jobs
   gh api repos/michelknoop21/pleya/check-runs/<job-id>/annotations --jq '.[].message'
   gh api repos/michelknoop21/pleya/actions/jobs/<job-id>/logs > <bestand buiten de repo>
   ```

   In `jobs` staat per stap de uitkomst met begin- en eindtijd.

   | Wat je vindt | Wat het is |
   | --- | --- |
   | "exceeded the maximum execution time", en volgens de tijden ging bijna alles op aan een stap zonder eigen code, zoals `Checkout code` of een `Setup`-stap | Storing |
   | De stap stopte op ophalen of op de runner zelf: een download of image die niet binnenkwam, geen netwerk, contact met de runner verloren. De stap mag dan een testnaam hebben, zolang het log geen gefaalde test noemt | Storing |
   | Het log noemt een gefaalde test, een vergelijking, een analyse-, formatterings- of buildfout | Echte fout |
   | De tijd ging op aan een test- of buildstap zelf. Dat kan een test zijn die blijft hangen | Echte fout |
   | Je kunt geen stap en regel aanwijzen | Echte fout |

   Past een job op meer dan een rij, dan wint "Echte fout".

   Is elke job die niet slaagde een storing, start dan precies die run een keer opnieuw:
   `gh run rerun <run-id> --repo michelknoop21/pleya`. Dat is dezelfde sha. Wacht tot hij klaar is. Is hij groen, ga dan
   verder; zo niet, om welke reden ook: stop. Mag je hem niet starten: ook stoppen. Bij een echte fout stop je meteen,
   zonder herkansing.

   Bewaar voor het verslag het run-id, de uitkomst van poging 1 en van poging 2 (`gh run view <run-id> --repo
   michelknoop21/pleya --attempt 1`), en per job de stapnaam, hoe lang die duurde en de ene logregel die het bewijst.
5. De site en de toestelronde rekenen op #814, #839, #845, #851 en #855, de eerste proef van stap 3 op #882, en de tweede op #885, #886 en #887. Deze build rekent ook op #900 en #901. Haal per nummer de mergecommit op met
   `gh pr view <nummer> --repo michelknoop21/pleya --json state,mergeCommit` en controleer met
   `git merge-base --is-ancestor <mergecommit> <sha>` dat hij erin zit. Zo niet: stop.
   Twee nummers horen daar niet bij. #899 (beeld-in-beeld op iPhone en iPad) gaat niet mee: het wacht op stap 6a.
   Kijk of het toch in de vaste sha zit en noteer ja of nee; geen van beide is een stop. #902 (Pleya Server krijgt
   alleen de taalkeuze die de kijker net maakte) gaat mee als de merge in de vaste sha zit en anders niet. Ook dat
   is geen stop; noteer het voor stap 6 en het verslag. Merge zelf niets.
6. `git log --first-parent --oneline 45867a77a..<sha>` is de lijst van deze build; `45867a77a` is de bron van
   build 473. Bewaar hem voor stap 6. De teksten in `docs/RELEASES.md` lopen tot en met #889
   (main `64e9f0a4e`, 27 december). Wat er daarna gemerged is, vul je in stap 6 aan; op 27 en 28 december waren dat
   in elk geval #888, #890, #891, #895, #897, #898, #900 en #901, en #902 als het erin zit.

## 2. Klaarzetten

1. **Wachtrij.** `scripts/pleya-heavy status`. Loopt er al een release, wacht dan tot die klaar is. Op de eerste
   dag van de maand om 14:00 start er vanzelf een.
2. **Worktree.** Kijk met `git worktree list` of er al een release-worktree is die schoon en ongebruikt is en
   gebruik die. Maak alleen een nieuwe als die er niet is. Zet hem op een nieuwe branch
   `release/testflight-<datum>` vanaf de vaste sha. `git status --short` moet leeg zijn.
3. **Schijf.** Draai `scripts/prune_old_builds.sh --dry-run`, lees wat weggaat, en draai het dan zonder die vlag.
   Daarna moet er op elke schijf waar gebouwd wordt minstens 30 GB vrij zijn. Minder: stop. Wis niets met de hand.
4. **SDK.** Zet voor je eigen opdrachten de vastgezette Flutter vooraan in `PATH`, op dezelfde manier als het begin van
   `scripts/testflight_release.sh` (`PINNED_FLUTTER_BIN`). Dat script doet het alleen voor zichzelf, dus niet voor de
   proeven in stap 3. `scripts/check_flutter_version.sh` moet daarna slagen. Draai `flutter pub get` in de worktree
   en `dart pub get` in `pleya_verify/runner`.
5. **GitHub.** `gh auth status --hostname github.com`, nooit met `--show-token`.
6. **Apple-toegang.** `.env` moet in de release-worktree staan. Staat hij er niet, kopieer hem dan uit de
   hoofdcheckout zonder hem te tonen. Controleer dat de drie waarden uit `docs/TESTFLIGHT.md`, "Credentials", er
   gevuld in staan, en toon alleen ja of nee. Ontbreekt er een: stop.
7. **Certificaten voor de Mac.** De lane `macos_beta` ondertekent met een distributiecertificaat en een
   installercertificaat uit de sleutelhanger. Lees in `fastlane/Fastfile` hoe ze heten en welk team erbij hoort. Tel met
   `security find-identity -v` hoeveel geldige er van elk zijn, alleen van dat team, en toon alleen de twee aantallen. Is
   een van beide 0: stop, want de lane zou anders zelf een nieuw distributiecertificaat aanmaken.

   Dit sluit een nieuw certificaat niet helemaal uit: de lane vergelijkt met wat Apple kent, en Xcode mag bij het
   ondertekenen zelf iets aanmaken. Dat hoort bij de vaste werking. Je kijkt het in stap 4.4 na.
8. **Trakt blijft uit.** Lees "Trakt login release conditions" in `docs/release-baseline.md`: die voorwaarden zijn
   niet allemaal vervuld. `TRAKT_CLIENT_ID` mag dus nergens een waarde hebben waar fastlane kijkt: de omgeving, en
   `.env` en `.env.default` in de hoofdmap en in `fastlane/`. Staat er in `fastlane/` een `.env`-bestand, dan leest
   fastlane die uit de hoofdmap niet meer: stop dan ook. Een lege regel is goed. Toon alleen ja of nee. Pas niets
   zelf aan. Of het klopt in wat er echt gebouwd wordt, bewijs je in stap 4.
9. **Big P volgt de lane.** Zet zelf geen `PLEYA_ASSISTANT_ENABLED`. Heeft hij op een van de plekken uit stap 2.8 een
   andere waarde dan `true`, stop dan en schrijf het op.

## 3. Drie proeven op een nagebootste Apple TV

Deze drie draaien niet mee in de verplichte controles op GitHub. Ze horen bij werk dat in deze build zit.

| Scenario | Wat het bewijst |
| --- | --- |
| `tvos.profile.manage-gate` | Een profiel met pincode is pas na de pincode te beheren, en na het wissen van het actieve profiel komt de profielkiezer (#835) |
| `tvos.playback.silent-server` | Antwoordt de server niet, dan vraagt Pleya of je wilt wachten, en Menu brengt je terug (#834) |
| `tvos.settings.add-pleya-server` | Een Pleya Server toevoegen vanuit Instellingen werkt en brengt je daar weer terug (#847, #852) |

1. `scripts/tvos_sim.sh doctor --json`. De invoer moet via `idb` lopen. Staat er `applescript` of
   `none`, wacht dan een minuut en kijk nog één keer; `idb` hapert soms. Weer niet: stop, want dan kunnen de proeven niet
   draaien. Installeer niets.
2. Draai ze een voor een, in deze volgorde, vanuit `pleya_verify/runner` in de release-worktree:

   ```bash
   dart run bin/verify.dart validate ../scenarios/<scenario>.yaml --json
   dart run bin/verify.dart run ../scenarios/<scenario>.yaml --json
   ```

   De eerste bouwt de app. Voor de tweede en derde mag `PLEYA_VERIFY_REUSE_BUILD=1`, omdat er niets
   veranderd is. Draai nooit twee scenario's tegelijk op dezelfde simulator.
3. Open bij elke run het bewijs dat `bundle_dir` noemt: `report.md` en de schermbeelden. Een `PASS` zonder zelf
   gekeken te hebben telt niet.
4. Is het geen `PASS`, zoek dan eerst de oorzaak in het bewijs. Daarna mag je dat scenario één keer opnieuw
   draaien, zonder iets te veranderen. Schrijf beide uitkomsten op.

   | Wat je ziet | Wat je doet |
   | --- | --- |
   | De tweede keer `PASS`, en de eerste keer lag aantoonbaar aan de simulator of het gereedschap | Verder. Beide uitkomsten in het verslag |
   | De app doet iets verkeerd | Stop, geen build |
   | Je kunt niet aanwijzen waar het aan ligt, ook als het de tweede keer lukt | Stop, geen build |
   | De app doet aantoonbaar het goede en het scenario zelf klopt niet, bijvoorbeeld een verkeerde naam of te weinig stappen | Alleen bij de laatste twee scenario's: verder, met in het verslag "niet bewezen", het schermbeeld waaruit je dat opmaakt en wat er aan het scenario moet veranderen. Bij `tvos.profile.manage-gate` stop je ook dan |

5. Daarna moet `git status --short` leeg zijn en `git rev-parse HEAD` de vaste sha geven. Zo niet: stop.

## 4. Bouwen en uploaden

1. Vanuit de release-worktree, op de vaste sha:

   ```bash
   scripts/testflight_release.sh beta platforms:ios,tvos,macos
   ```

   Zo krijgen alle drie één nummer. Draai geen losse lanes na elkaar. `ensure_build_number` neemt het hoogste
   nummer in TestFlight plus één; verzin of verander het niet zelf. De lane koppelt de build ook aan de
   App Store-versie die klaarstaat. Dat is geen inzending.
   Start hem op de achtergrond met de uitvoer naar een logbestand buiten de repo, hieronder `<log>`.
2. **Trakt nakijken voordat er iets geüpload is.** Bouwen en uploaden zitten per platform in één stap; de lane biedt
   ertussen geen pauze. Wel zet hij als eerste de opdracht voor iOS in het log, ruim voor de eerste upload. Die waarde
   geldt voor alle drie, want ze draaien in hetzelfde proces. Volg het log daarom vanaf het begin en tel zodra die
   regel er staat:

   ```bash
   grep 'flutter build ios' <log> | grep -c 'GIT_COMMIT='        # minstens 1, anders lees je het verkeerde
   grep 'flutter build ios' <log> | grep -c 'TRAKT_CLIENT_ID'    # moet 0 zijn
   ```

   Toon alleen aantallen, nooit de regel zelf. Is het tweede getal niet 0, breek dan meteen je eigen run af, dus voor de
   upload: stuur één keer een gewone TERM naar het wachtrijproces dat jouw script startte (`pgrep -P <pid van jouw
   script>`), naar niets anders. Wacht tot `scripts/pleya-heavy status` jouw taak niet meer toont. Ruim op zoals in stap
   4.7, controleer dat `<log>` nul keer "Successfully uploaded" bevat, en ga naar stap 7.
3. **Per platform tellen, als de run klaar is:**

   | Platform | Waar | Moet er staan | Moet 0 zijn |
   | --- | --- | --- | --- |
   | iOS | `<log>`, regels met `flutter build ios` | `GIT_COMMIT=` | `TRAKT_CLIENT_ID` |
   | macOS | `<log>`, regels met `flutter build macos` | `GIT_COMMIT=` | `TRAKT_CLIENT_ID` |
   | tvOS | het xcodebuild-log van gym; het pad staat in `<log>` achter `tee` | `Compiling AOT kernel` | `TRAKT_CLIENT_ID` met een waarde, zie hieronder |

   iOS en tvOS kunnen hetzelfde gym-logbestand gebruiken; de laatste overschrijft dan de eerste. Klopt de kolom "Moet er
   staan" niet, dan bewijst een nul niets en is het "niet bewezen".

   Bij tvOS schrijft Xcode de omgeving in het log, ook als een waarde leeg is. Een regel met een lege `TRAKT_CLIENT_ID=`
   is dus goed, ook met een backslash of lege aanhalingstekens erbij. Tel daarom zo, en toon alleen de twee getallen:

   ```bash
   # gevuld: moet 0 zijn
   grep 'TRAKT_CLIENT_ID' <gym-log> | tr -d "\"'\\\\" | grep -cE 'TRAKT_CLIENT_ID=[^[:space:]$]'
   # niet gevuld en ook niet zeker leeg: moet 0 zijn
   grep 'TRAKT_CLIENT_ID' <gym-log> | tr -d "\"'\\\\" | grep -cvE 'TRAKT_CLIENT_ID=([^[:space:]$]|[[:space:]]*$)'
   ```

   Is alleen het tweede getal niet 0, of twijfel je over wat er staat, dan is het voor tvOS "niet bewezen". Zeg dan niet
   dat Trakt aan staat.

   Is het aantal bij iOS of macOS alsnog niet 0, of het eerste getal bij tvOS, dan staat die build al bij Apple en kun je
   dat niet terugdraaien. Zeg dat dan ook zo: bovenaan het verslag "deze build niet gebruiken, de Trakt-login staat aan", geen testtips, de site op nee, en de
   toestelronde wacht. Zet nog wel de tag (stap 5). Laten verlopen in App Store Connect is aan mij. Is een platform
   alleen "niet bewezen", ga dan verder en laat mij in de toestelronde kijken of Trakt niet in Instellingen staat.
4. Kijk naar de exitcode en in het log per platform naar het nummer en "Successfully uploaded". Het nummer moet voor
   alle drie gelijk zijn en hoger dan 473. Meldt het log dat er nog geen notities zijn, dan is dat normaal; die komen
   in stap 6. Neem per platform over welke build aan de App Store-versie gekoppeld is ("build ... gekoppeld"), of dat
   het is overgeslagen. Meldt het log een nieuw certificaat of profiel ("Successfully generated" of iets dergelijks van
   Xcode), schrijf dan op dat het gebeurde, zonder naam of nummer.
5. Na een geslaagde run legt het script het nummer vast in een commit op de releasebranch en pusht het die naar
   `origin`. Is dat op deze Mac een andere server dan GitHub, dan staat die branch dus niet op GitHub. Dat geeft niet:
   het nummer komt daar via stap 7. Mislukt alleen het pushen, dan is de build gewoon geslaagd.
6. **Een foutcode is nog geen mislukte upload.** Na de uploads wacht de lane op Apple om te koppelen, en daar kan hij op
   zijn tijdslimiet stuiten. Staat "Successfully uploaded" er voor alle drie, dan is het uploaden gelukt: ga door met
   stap 5 en 6 en schrijf op dat het koppelen open is. Herstel het koppelen niet zelf.

   **Mislukt een platform wel**, dan gaat de lane door met de andere. Start niet opnieuw: een tweede run geeft weer een
   ander nummer. Doe stap 5 en 6 alleen voor de platforms die wel in TestFlight staan, en schrijf in het verslag bovenaan
   wat ontbreekt. Mislukken ze alle drie: ga naar stap 7.
7. **Opruimen na een foutcode of afbreken.** Het script heeft het nummer dan niet vastgelegd.
   - Schrijf het nummer op en kijk met `git status --short` of alleen `pubspec.yaml` gewijzigd is. Zet dan dat ene
     bestand terug met `git restore pubspec.yaml`. Is er meer gewijzigd, laat dat staan en schrijf het op.
   - Is de run afgebroken, door jou of op de tijdslimiet, dan kan in `build/fastlane/` van deze worktree een map
     `asc-key-<getal>` achterblijven met de sleutel voor Apple erin. Draait hier geen fastlane meer, verwijder dan alleen
     die map, zonder de inhoud te openen.

## 5. De tag op de broncode

De knop Broncode in de app opent de commit waaruit de build is gemaakt. Dat is de vaste sha; het buildnummer is het
enige verschil met wat je bouwde. Een tag houdt die commit vindbaar.

1. Alleen als er minstens één upload gelukt is. Kijk met `git ls-remote --tags <github> build-<nummer>` of de tag
   al bestaat. Zo ja: niet verplaatsen of wissen, schrijf het op en ga door.
2. ```bash
   git tag -a build-<nummer> <sha> -m "TestFlight build <nummer>"
   git push <github> refs/tags/build-<nummer>
   ```

3. Controleer met `git ls-remote --tags <github> 'build-<nummer>*'` dat hij er staat. De regel met `^{}` moet de
   vaste sha geven. Maak er geen GitHub-release van.

## 6. Testtips in TestFlight

1. Maak een aparte worktree met een eigen branch vanaf de nieuwste `<github>/main`, bijvoorbeeld
   `docs/<datum>-testflight-<nummer>`. Zet `.env` erin zoals in stap 2.6.
2. In `docs/RELEASES.md` staan de teksten klaar onder `## Unreleased`, boven de opmerking die met "Everything
   below stays under Unreleased" begint. Verplaats alleen wat daarboven staat naar een nieuwe sectie, direct onder
   Unreleased en boven de vorige build:

   ```markdown
   ## 2.8.1 · build <nummer> · <dag> <maand, Engels> <jaar> · iPhone, iPad, Apple TV and Mac

   <!-- commit: <vaste sha, volledig> -->

   Available to internal TestFlight testers on iPhone, iPad, Apple TV and Mac.
   ```

   Neem de versie uit `pubspec.yaml`. Noem alleen de platforms die gelukt zijn. Wat onder die opmerking staat
   blijft onder Unreleased, met de opmerking erbij. Een sectie van build 473 kan er al staan of nog komen via PR
   #798; die blijft zoals hij is.
3. Kwam er na #889 (main `64e9f0a4e`) nog iets in deze build waar een tester iets van merkt (lijst van stap 1.6),
   voeg dat dan toe: Engels, wat iemand merkt, geen interne termen en geen beschrijving van een
   beveiligingsprobleem. Wat tot en met #889 kwam is al verwerkt of bewust weggelaten. Alleen Android, de server
   of de site: niet noemen. Lees per nummer de eigen tekst in `docs/CHANGELOG.md` en schrijf alleen wat daar staat.
   Wat een tester van de wijzigingen van 27 en 28 december merkt:
   - **Downloads** (#888, #891, #895): een trage download houdt de andere van die server niet meer op, en een
     server die wegvalt wacht alleen zelf (#888). Zegt een server dat de aanmelding niet klopt, dan mislukken
     downloads niet meer meteen: die server wacht en de andere gaan door (#891). Dat wachten telt per account, en
     drie echte fouten achter elkaar stoppen alleen de downloads van die server (#895).
   - **Plex** (#891): antwoordt Plex op een titel met een foutpagina dat hij er niet is of niet mag, dan speelt of
     downloadt Pleya niet langer een bestand uit de cache. Dit gaat niet over de kijklijst.
   - **Kijklijst** (#890): met het filter Beschikbaar aan blijft een titel staan als een andere server hem nog
     heeft, ook nadat een server is verwijderd of erbij kwam.
   - **Audiotaal en ondertitels per serie** (#900, en #901 en #902 voor zover ze meegaan): de keuze die je bij een
     serie maakt geldt ook op de kopie van een andere server, als Pleya zeker weet dat het dezelfde serie is
     (hetzelfde TMDB- of TVDB-nummer). Beloof niet "op al je servers": lokale mappen en Pleya Share delen niet.
     Schrijf erbij dat een tester al zijn toestellen naar deze build moet bijwerken: een toestel op een oudere
     build kan de keuzes via iCloud weer weggooien.
   - **Kijken op meer toestellen** (#898): de app geeft zijn plaats op Pleya Server terug als een titel stopt, en
     start niet maar zegt het als de grens bereikt is. Dat merkt een tester pas tegen een Pleya Server met de
     nieuwe versie; schrijf dat erbij.
   - #897 is alleen server en Pleya Web: niet noemen. #899 hoort niet in deze build: niet noemen. Zit het volgens
     stap 1.5 toch in de vaste sha, noem het dan zoals het in `docs/CHANGELOG.md` staat.
   - Lees voor je iets schrijft per nummer de PR zelf (`gh pr view <nummer>`) en zijn tekst in het CHANGELOG. Past
     een regel hierboven daar niet bij, dan gaat het CHANGELOG voor.
4. Draai `scripts/gen_release_notes.sh`. Door het nieuwe anker hoort in het blok bovenaan alleen te komen wat na
   deze build op `main` kwam.
5. Commit dit en draai vanuit deze worktree, per gelukt platform:

   ```bash
   fastlane notes build:<nummer> platform:<ios, appletvos of osx>
   ```

   De lane wacht tot Apple klaar is met verwerken en leest de tekst terug. Het bewijs is de regel "Teruggelezen"
   met "gelijk aan de bron". Is de build nog niet verwerkt, probeer het dan elk kwartier opnieuw, hooguit drie uur.
   Dit mag wel herhaald worden: het verandert alleen de tekst. Keurt Apple de build bij het verwerken af,
   dan telt dat als een mislukte upload.

## 6a. Voorcontrole voor #899, los van de build

Dit is een aparte controle voor het herstel van beeld-in-beeld op iPhone en iPad (PR #899). Dat herstel zit niet
in deze build. Doe deze stap na het uploaden, als minstens één platform gelukt is, ook als een ander platform
niet lukte. Stopte de ronde vóór een geslaagde upload, dan sla je deze stap over en schrijf je dat op. Hij houdt
niets tegen: wat niet lukt sla je over en schrijf je op. Is #899 al gemerged of bestaat de branch niet meer, dan
sla je punt 2 en 3 over en schrijf je op wat je vond. Je merget niets, commit niets en pusht niets in deze stap.

1. **Het log.** Zoek het toestellog met kenmerk `jrn82` (build 473) alleen op de plek waar het project
   opgehaalde logboeken verwacht of waar een eerdere sessie het in deze projectmap bewaarde. Zoek er niet buiten
   en haal het niet opnieuw op met een inlog van mij. Vind je het niet: sla punt 1 over en schrijf dat op. Vind je
   het wel, dan staan er drie reeksen fouten in, rond 13:39:02, 13:40:51 en 13:48:52. Tel per reeks hoe vaak
   -12903 voorkomt en hoe vaak -17694. Noteer per reeks ook of de speler op pauze stond bij het terugkomen en hoe
   beeld-in-beeld eindigde (kruisje, terugknop, andere app, vergrendeld). Staat iets er niet in, zeg dat dan. Neem
   geen titels, adressen of tokens uit het log over.
2. **De tests.** Maak een aparte worktree op de branch `claude/decoder-sessie-hervatten-2712` van `<github>` en
   noteer de head; verwacht is `69b8684dbc7b24949b5594c396f53880530ac478`. Is hij anders, test dan de head die er
   staat en zeg dat erbij. Draai de RunnerTests van iOS op een simulator, via de wachtrij
   (`scripts/pleya-heavy run --label tests -- <opdracht>`). De repo beschrijft die opdracht nergens. Lees daarom
   zelf uit `ios/Runner.xcworkspace` het schema en het testdoel `RunnerTests` af: eerst `flutter pub get` en de
   voorbereiding van de iOS-build zoals `docs/agents/build-and-brand.md` die noemt, dan `xcodebuild test` op die
   workspace en dat schema, alleen het doel RunnerTests. Gebruik een verse simulator zonder Pleya-gegevens die je
   zelf aanmaakt en daarna weer verwijdert: de test draait onder de echte app-id. Kom je er niet uit of twijfel
   je: sla punt 2 en 3 over en schrijf op waar het stokte. Noteer geslaagd of mislukt, met de namen van de tests.
3. **De tegenproef.** Haal in die worktree in `forceDraw()` alleen de aanroep van
   `renewDecoderKeptThroughBackground()` tijdelijk weg en draai dezelfde tests opnieuw. De eerste test hoort dan te
   falen. Noteer welke tests faalden. Zet de regel daarna terug met `git checkout -- <bestand>` en controleer met
   `git status` dat de worktree schoon is. Heeft de testrun zelf gevolgde bestanden gewijzigd, zoals
   `Podfile.lock`, zet die dan ook terug met `git checkout -- <bestand>`; commit ze niet. Verwijder daarna alleen
   deze worktree. De release-worktree van de build raak je hierbij niet aan. Dit is de enige plek in deze ronde
   waar je code tijdelijk wijzigt.
4. Zet de uitslag in het verslag onder een eigen kop "Voorcontrole #899": de tellingen per reeks, de geteste
   head, de uitslag van punt 2 en 3, en wat je niet kon vaststellen. Goed is: de tests slagen met het herstel en
   de eerste faalt zonder. De regie beslist daarna of #899 gemerged wordt voor de volgende build.

## 7. Verslag en afsluiting

1. Schrijf op de branch van stap 6 `docs/qa/<datum>-testflight-<nummer>.md`, hooguit twee pagina's. Is er geen
   build gekomen, dan maak je de branch nu en heet het bestand `<datum>-testflight-gestopt.md`. Erin:
   - bovenaan: staat de build er, voor welke platforms, onder welk nummer, en waar het stopte als hij er niet is;
   - de vaste sha en de drie runs van stap 1.3. Was er een herkansing: beide uitkomsten, met de stapnaam en de logregel
     waaruit bleek dat het een storing was;
   - Trakt uit: per platform de twee aantallen van stap 4.3, zonder waarden;
   - per proef de uitkomst en wat jij op de beelden zag, ook van een run die mislukte;
   - per platform de upload, de verwerking en de teruggelezen tekst, en de koppeling aan de App Store-versie; de tag;
   - **de site:** staat deze build met #814, #839 en #845 voor iOS, tvOS en macOS in TestFlight, ja of nee. Bij ja
     mag de site live; dat doet een andere sessie. Bij nee wacht ook de nieuwe Android-versie;
   - **Voorcontrole #899:** de uitslag van stap 6a onder een eigen kop, of waarom hij is overgeslagen;
   - of #899 en #902 in de vaste sha zaten (stap 1.5);
   - **open voor Michel:** de toestelronde, met het nummer, en de serverprompt die hij daarna kan plakken;
   - wat niet bewezen is: een simulator is geen Apple TV, en niemand zag de build op een toestel.
2. Zet `pubspec.yaml` op die branch op het nummer (`scripts/bump_build_number.sh --to <nummer>`), alleen als er een
   build is.
3. Lees de hele diff na op de verboden zaken uit de regels. Draai
   `scripts/check_authority_merge.sh "$(git merge-base HEAD <github>/main)"`. Zonder dat argument vergelijkt hij met
   `origin/main`, en dat kan op deze Mac een spiegel zijn die achterloopt.
4. Push naar `<github>` en open een concept-PR volgens `.github/pull_request_template.md`, met `Roadmap: regie`
   en de regel over Unified impact. Niet mergen. De controles op die PR hoeven niet af te zijn voordat je
   eindigt, maar meld het als er een rood is.
5. Laat de release-worktree schoon achter voor de volgende keer, na een foutcode volgens stap 4.7. Verwijder geen
   branches en geen worktrees van anderen.
6. Vertel me in gewone taal: het buildnummer en de toestellen waarvoor hij klaarstaat, wat niet gelukt is, en dat
   ik nu met de toestelronde kan beginnen. Is een platform niet gelukt, zeg dan welk deel van de toestelronde wacht.

## Wat jij niet kunt, en dus overslaat

- De build op een echte iPhone, iPad, Apple TV of Mac bekijken, en iets echt afspelen. Dat is mijn toestelronde.
- Inloggen bij Plex, Jellyfin, Emby of mijn Pleya Server, en alles wat een echt account vraagt.
- De camera (een code scannen), de afstandsbediening in de hand, AirPods en geluid door luidsprekers.
- Zien of de build bij testers in de TestFlight-app verschijnt. Je bewijst alleen dat Apple hem heeft verwerkt.
- De site, Pleya Server en de Android-app bijwerken. Daar zijn andere prompts voor.
