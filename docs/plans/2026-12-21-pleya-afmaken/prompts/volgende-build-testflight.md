# De volgende TestFlight-build, zonder jou

**Je kunt deze prompt nu plakken.** De sessie maakt één build voor iPhone, iPad, Apple TV en Mac, met alles
wat sinds build 473 is gemerged, en zet hem in TestFlight. Je hoeft er niet bij te blijven.

Roadmap: regie, P6 in [VOOR-MICHEL](../VOOR-MICHEL.md#1-plakken-op-de-mac). Zet je Mac aan en ontgrendeld,
laat hem aan de stroom, en plak alles onder de lijn in een nieuwe Claude Code-sessie in je Pleya-map. Reken op
een halve dag: eerst drie proeven op een nagebootste Apple TV, dan drie builds na elkaar.

Wat je vooraf moet weten:

1. **De build gaat alleen naar je interne testgroep.** Niets gaat naar de App Store, je server, de NAS, de
   site of de Android-download.
2. **Zet na deze build geen oudere terug.** De app werkt zijn eigen database bij; teruggaan is niet getest.
3. **Slaagt een proef niet door een fout in de app, dan komt er geen build.** Je krijgt dan een verslag met wat er
   misging.
4. **Daarna ben jij aan de beurt:** de [toestelronde](../TOESTELRONDE.md), met het buildnummer dat de sessie
   noemt. Doe eerst P1, als dat nog niet gebeurd is.

---

Je bent de lokale sessie op mijn Mac en werkt zonder mij. Je maakt de volgende TestFlight-build van Pleya voor
iOS, tvOS en macOS, zet er testtips bij en schrijft een verslag. Vraag me niets. Heb je mij ergens voor nodig,
sla die stap dan over en schrijf op dat hij open blijft en waarom.

Lees eerst `AGENTS.md`, `docs/agents/heavy-work.md`, `docs/agents/build-and-brand.md`, `docs/TESTFLIGHT.md`,
`docs/testing/pleya-verify-for-agents.md` (tot en met "Running an existing scenario") en in
`docs/DECISIONS.md` het anker `dec-xxx-altijd-testflight-en-ronde-zonder-michel`.

## Regels voor de hele ronde

- De stappen gaan op volgorde. Je stopt bij:
  - een rode of afgebroken controle op `main`;
  - een ontbrekende sleutel, aanmelding of certificaat, of te weinig schijfruimte;
  - een proef die faalt door de app, of waarvan je de oorzaak niet kunt aanwijzen (stap 3);
  - een upload die mislukt (stap 4).

  Stoppen betekent: geen omweg, geen tweede route, wel het verslag (stap 7) met wat er misging.
- Sla geen test of controle over en zet er geen uit. Verander geen code, scenario, lane of script om iets groen
  te krijgen.
- **Niet doen:** iets mergen, `--admin`, force-push, een build buiten TestFlight om op een toestel zetten,
  externe testers, App Review, `scripts/release.sh`, `/update-docs`, `website/deploy-nas.sh`,
  `pleya_server/deploy-nas.sh`, iets op de NAS of op `web.pleya.app`, iets met de Android-app.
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
3. Kijk met `gh run list --repo michelknoop21/pleya --commit <sha>` naar `CI - Sanity Checks`,
   `CI - Server en Web` en `Pleya Verify`. Alle drie moeten groen zijn op precies deze sha. Loopt er nog een, wacht
   dan. Rood is stoppen; afgebroken telt niet als groen. Een oudere, groene commit kiezen mag niet.
4. De site en de toestelronde rekenen op #814, #839, #845 en #851. Haal per nummer de mergecommit op met
   `gh pr view <nummer> --repo michelknoop21/pleya --json state,mergeCommit` en controleer met
   `git merge-base --is-ancestor <mergecommit> <sha>` dat hij erin zit. Zo niet: stop.
5. `git log --first-parent --oneline 45867a77a..<sha>` is de lijst van deze build; `45867a77a` is de bron van
   build 473. Bewaar hem voor stap 6. De teksten in `docs/RELEASES.md` lopen tot en met #851. Wat daarna gemerged
   is, vul je in stap 6 aan.

## 2. Klaarzetten

1. **Wachtrij.** `scripts/pleya-heavy status`. Loopt er al een release, wacht dan tot die klaar is. Op de eerste
   dag van de maand om 14:00 start er vanzelf een.
2. **Worktree.** Kijk met `git worktree list` of er al een release-worktree is die schoon en ongebruikt is en
   gebruik die. Maak alleen een nieuwe als die er niet is. Zet hem op een nieuwe branch
   `release/testflight-<datum>` vanaf de vaste sha. `git status --short` moet leeg zijn.
3. **Schijf.** Draai `scripts/prune_old_builds.sh --dry-run`, lees wat weggaat, en draai het dan zonder die vlag.
   Daarna moet er op elke schijf waar gebouwd wordt minstens 30 GB vrij zijn. Minder: stop. Wis niets met de hand.
4. **SDK.** `scripts/check_flutter_version.sh` moet slagen. Draai `flutter pub get` in de worktree en
   `dart pub get` in `pleya_verify/runner`.
5. **GitHub.** `gh auth status --hostname github.com`, nooit met `--show-token`.
6. **Apple-toegang.** `.env` moet in de release-worktree staan. Staat hij er niet, kopieer hem dan uit de
   hoofdcheckout zonder hem te tonen. Controleer dat de drie waarden uit `docs/TESTFLIGHT.md`, "Credentials", er
   gevuld in staan, en toon alleen ja of nee. Ontbreekt er een: stop.
7. **Certificaten voor de Mac.** De lane `macos_beta` ondertekent met een distributiecertificaat en een
   installercertificaat uit de sleutelhanger. Lees in `fastlane/Fastfile` hoe ze heten en tel met
   `security find-identity -v` hoeveel er van elk zijn. Toon alleen de twee aantallen. Is een van beide 0: stop, want
   de lane zou anders zelf een nieuw distributiecertificaat aanmaken.
8. **Trakt blijft uit.** Lees "Trakt login release conditions" in `docs/release-baseline.md`: die voorwaarden zijn
   niet allemaal vervuld. De waarde die de Trakt-login aanzet mag dus niet gevuld zijn in `.env` en niet in de
   omgeving staan. Toon alleen ja of nee. Staat hij er wel in: stop en schrijf het op. Pas `.env` niet zelf aan.
9. **Big P volgt de lane.** Zet zelf geen `PLEYA_ASSISTANT_ENABLED`. Staat hij in de omgeving op `false`, stop dan
   en schrijf het op.

## 3. Drie proeven op een nagebootste Apple TV

Deze drie draaien niet mee in de verplichte controles op GitHub. Ze horen bij werk dat in deze build zit.

| Scenario | Wat het bewijst |
| --- | --- |
| `tvos.profile.manage-gate` | Een profiel met pincode is pas na de pincode te beheren, en na het wissen van het actieve profiel komt de profielkiezer (#835) |
| `tvos.playback.silent-server` | Antwoordt de server niet, dan vraagt Pleya of je wilt wachten, en Menu brengt je terug (#834) |
| `tvos.settings.add-pleya-server` | Een Pleya Server toevoegen vanuit Instellingen werkt en brengt je daar weer terug (#847, #852) |

1. `scripts/tvos_sim.sh doctor --json`. De invoer moet via `idb` lopen. Zo niet, dan kunnen de proeven niet
   draaien: stop. Installeer niets.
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
2. Kijk naar de exitcode en in het log per platform naar het nummer en de geslaagde upload. Het nummer moet voor
   alle drie gelijk zijn en hoger dan 473. Meldt het log dat er nog geen notities zijn, dan is dat normaal; die komen
   in stap 6.
3. Na een geslaagde run legt het script het nummer vast in een commit op de releasebranch en probeert het die te
   pushen. Mislukt alleen dat pushen, dan is de build gewoon geslaagd.
4. **Mislukt een platform**, dan gaat de lane door met de andere en eindigt het script met een fout. Start niet
   opnieuw: een tweede run geeft weer een ander nummer. Doe stap 5 en 6 alleen voor de platforms die wel
   in TestFlight staan, en schrijf in het verslag bovenaan wat ontbreekt. Mislukken ze alle drie: ga naar stap 7.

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
3. Kwam er na #851 nog iets in deze build waar een tester iets van merkt (lijst van stap 1.5), voeg dat dan toe:
   Engels, wat iemand merkt, geen interne termen en geen beschrijving van een beveiligingsprobleem. Alleen
   Android, de server of de site: niet noemen.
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

## 7. Verslag en afsluiting

1. Schrijf op de branch van stap 6 `docs/qa/<datum>-testflight-<nummer>.md`, hooguit twee pagina's. Is er geen
   build gekomen, dan maak je de branch nu en heet het bestand `<datum>-testflight-gestopt.md`. Erin:
   - bovenaan: staat de build er, voor welke platforms, onder welk nummer, en waar het stopte als hij er niet is;
   - de vaste sha en de drie runs van stap 1.3;
   - per proef de uitkomst en wat jij op de beelden zag, ook van een run die mislukte;
   - per platform de upload, de verwerking en de teruggelezen tekst; de tag;
   - **de site:** staat deze build met #814, #839 en #845 voor iOS, tvOS en macOS in TestFlight, ja of nee. Bij ja
     mag de site live; dat doet een andere sessie. Bij nee wacht ook de nieuwe Android-versie;
   - **open voor Michel:** de toestelronde, met het nummer;
   - wat niet bewezen is: een simulator is geen Apple TV, en niemand zag de build op een toestel.
2. Zet `pubspec.yaml` op die branch op het nummer (`scripts/bump_build_number.sh --to <nummer>`), alleen als er een
   build is.
3. Lees de hele diff na op de verboden zaken uit de regels. Draai `scripts/check_authority_merge.sh`.
4. Push naar `<github>` en open een concept-PR volgens `.github/pull_request_template.md`, met `Roadmap: regie`
   en de regel over Unified impact. Niet mergen. De controles op die PR hoeven niet af te zijn voordat je
   eindigt, maar meld het als er een rood is.
5. Laat de release-worktree schoon achter voor de volgende keer. Verwijder geen branches en geen worktrees van
   anderen.
6. Vertel me in gewone taal: het buildnummer en de toestellen waarvoor hij klaarstaat, wat niet gelukt is, en dat
   ik nu met de toestelronde kan beginnen. Is een platform niet gelukt, zeg dan welk deel van de toestelronde wacht.

## Wat jij niet kunt, en dus overslaat

- De build op een echte iPhone, iPad, Apple TV of Mac bekijken, en iets echt afspelen. Dat is mijn toestelronde.
- Inloggen bij Plex, Jellyfin, Emby of mijn Pleya Server, en alles wat een echt account vraagt.
- De camera (een code scannen), de afstandsbediening in de hand, AirPods en geluid door luidsprekers.
- Zien of de build bij testers in de TestFlight-app verschijnt. Je bewijst alleen dat Apple hem heeft verwerkt.
- De site, Pleya Server en de Android-app bijwerken. Daar zijn andere prompts voor.
