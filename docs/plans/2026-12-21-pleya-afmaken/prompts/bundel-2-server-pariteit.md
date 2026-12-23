# Bundel 2: gegevens van Pleya Server in de app, en de ondertitelgrootte

**Voorwaarde: pas gebruiken als bundel 1 klaar is en #777, #780 en #782 gemerged zijn, plus de PR's van
de branches `claude/server-mediabestanden` en `claude/server-gekeken-telling`.** De sessie controleert
dat zelf en stopt anders.

Roadmap: C-08 (S28.1 tot en met S28.9), A-26 en A-12. Zet je Mac aan en ontgrendeld, de Apple TV aan,
houd je iPhone bij de hand, en plak alles onder de lijn in een nieuwe Claude Code-sessie in je Pleya-map.

Wat jij doet, als de sessie erom vraagt:

1. **Twee knoppen op je echte server:** een back-up maken en de hersteltest starten. Duurt de ronde
   langer dan een dag, dan vlak voor de uitrol nog een keer.
2. **Drie keer ja of nee:** mag een kopie van die back-up naar de testserver om de migraties te proeven,
   mag de sessie voor één serie in Plex kijken, en mag de echte server bijgewerkt worden.
3. **Kijken.** Op de Apple TV naar ondertitels in drie groottes (ongeveer een kwartier). Na de uitrol op
   iPhone, Apple TV en Mac naar de nieuwe labels bij een titel van Pleya Server, en één 4K-film op de
   Apple TV. Je zegt wat je ziet; de sessie schrijft het op.

Gaat het op productie mis en kost teruggaan gegevens van na de back-up, dan vraagt de sessie het jou
eerst. Alleen als de server helemaal niet werkt, zet hij hem zonder vragen terug.

---

Je bent de lokale sessie op mijn Mac voor bundel 2 van het plan Pleya afmaken. Je mandaat staat in
`docs/DECISIONS.md`, anker `dec-xxx-mandaat-zelfstandig-afronden`, punt 3. Lees dat eerst, met
`AGENTS.md`, `docs/agents/heavy-work.md`, `docs/agents/build-and-brand.md`, `docs/agents/server.md`,
`docs/pleya-server-operator-backup.md` (Hersteltest, Terugzetten en Upgraden), `pleya_server/README.md`
(Testinstance), `docs/pleya-server-afleveringsgegevens-venstervoorstel.md` en
`docs/pleya-server-metadata-golf2-venstervoorstel.md`. Lees ook de prompt van bundel 1,
`docs/plans/2026-12-21-pleya-afmaken/prompts/bundel-1-g1-en-app-fixes.md`: stap 2 (testserver), stap 3
(de terugweg) en stap 5 (builds) gelden hier ook, met andere nummers. Schrijf in het Nederlands, kort en
in gewone taal.

## Regels voor de hele ronde

- Volgorde: voorbereiding, testserver, TMDB, afleveringsgegevens, builds, ondertitels, productie,
  toestellen, rapport. Productie alleen als alles op de testserver geslaagd is.
- Mislukt een stap: stop, zet terug wat je veranderde, en meld wat er misging. Niet doorduwen, geen
  controle uitzetten, geen test overslaan, geen tweede uitrol op productie. Voor de servers bepaalt de
  beslisboom uit stap 3 van bundel 1 wat je terugzet; begin daar altijd met alleen lezen. Een mislukte
  app-build houdt productie niet tegen; een mislukte serverstap wel.
- Laat een server nooit uit staan. Elke stap die hem stopt, eindigt met een draaiende server, restartpolicy
  `unless-stopped` en een groene `readyz`.
- In chat, uitvoer, log, commit, rapport en PR komen nooit: tokens, wachtwoorden, de inhoud van `.env`,
  adressen (IP of hostnaam), bestandspaden van media, en titels van films, series of bibliotheken. Het
  serverlog noemt titels: neem er geen regels uit over, alleen aantallen en tijden. Een steekproef noem
  je "film 1" tot en met "film 10".
- De NAS-regels van bundel 1 gelden: geen volledige `docker inspect`, geen `docker compose config`, geen
  `env` in een container, nooit `set -x` in een script dat inloggegevens leest.
- Op productie draai je geen proeven: geen `chain-smoke.sh`, geen match afwijzen of wijzigen, geen
  steekproef die iets schrijft.
- Zwaar werk op de Mac loopt via de wachtrij: `scripts/pleya-heavy status`, en
  `scripts/pleya-heavy run --label <naam> -- ...`. Wacht op ander werk; breek niets af.
- Klopt een pad, veld of naam hieronder niet met de repo of de NAS, zoek het dan uit in de repo. Kom je
  er niet uit, stop dan en vraag het. Niet raden.
- Niets mergen, geen `--admin`, geen App Review, `/update-docs` niet draaien.
- Houd tijdens de ronde het rapport bij (stap 9), zodat een afgebroken sessie verder kan.

## 1. Voorbereiding

1. `git remote -v`. Zoek de remote die naar `github.com/michelknoop21/pleya` wijst; `origin` kan op deze
   Mac een andere server zijn. Haal `main` van die remote op.
2. Controleer wat er op `main` moet staan. Voor #777, #780 en #782:
   `gh pr view <nummer> --repo michelknoop21/pleya --json state,mergeCommit`. Voor de twee branches:
   `gh pr list --repo michelknoop21/pleya --head <branch> --state all --json number,state,mergeCommit`
   met `claude/server-mediabestanden` en `claude/server-gekeken-telling`. Alle vijf moeten `MERGED` zijn
   en hun mergecommit moet in `main` zitten (`git merge-base --is-ancestor`). Controleer hetzelfde voor
   `00544fa92` (#774, de ondertitelfix). Ontbreekt er één: stop en zeg welke.
3. Neem de kop van `main` als vaste SHA voor de hele ronde en noteer hem. Kijk met
   `gh run list --repo michelknoop21/pleya --commit <sha>` naar `CI - Sanity Checks`,
   `CI - Server en Web` en `Pleya Verify`: alle drie groen. Loopt er nog een, wacht dan. Rood is stoppen;
   afgebroken telt niet als groen.
4. Bundel 1 moet klaar zijn: het rapport `docs/qa/<datum>-bundel-1-g1.md` bestaat (op `main` of in zijn
   draft-PR) en productie staat op schema 40 (dat meet je in stap 2). Zo niet: stop.
5. Zoek in dat rapport de bron-SHA en het nummer van de build van bundel 1. Maak de lijst van deze
   bundel: `git log --first-parent --oneline <bron bundel 1>..<sha>`. Bepaal per PR uit de gewijzigde
   bestanden welke platforms geraakt zijn. Alleen wat in deze lijst staat telt mee.
6. Controleer dat `0042` de hoogste migratie is in `pleya_server/internal/migrate/sql`. Staat er een
   hogere, lees dan wat ze doet, meld het mij en ga pas verder na mijn ja. Overal waar hieronder 42 staat
   geldt dan dat nummer.
7. Gebruik een schone, aparte release-worktree op een eigen branch vanaf de vaste SHA (kijk eerst met
   `git worktree list` of er al een schone is). Verder zoals stap 1.5 tot en met 1.7 van bundel 1:
   wachtrij, schijfruimte met `scripts/prune_old_builds.sh --dry-run`, `gh auth status --hostname
   github.com`, `scripts/check_flutter_version.sh`, `ssh -o BatchMode=yes synology true` en `.env`.

## 2. Testserver: back-up, uitrol en migraties

**Let op: zonder `PLEYA_INSTANCE=test` is productie het doel van `deploy-nas.sh`.** Schrijf de variabele
op dezelfde regel als de opdracht.

1. Stel vast waar de servers draaien en meet de beginstand, zoals stap 2.1 en 2.2 van bundel 1. Verwacht
   op test en op productie schema 40. Staat de test al op 41 of 42, dan is de oude image niet meer
   bruikbaar voor de terugweg: stop en meld het.
2. Bewaar de draaiende image als `pleya-server-terugweg:test-<datum>` en controleer de ruimte op de NAS
   (stap 2.3 en 2.4 van bundel 1).
3. **De terugweg.** De beslisboom en de takken A tot en met D uit stap 3 van bundel 1 gelden hier, met
   schema 40 waar daar 38 staat en 41 of 42 waar daar 39 of 40 staat. De back-up voor tak C is de
   `upgrade`-back-up met `schema_version` 40. Oefen tak B nu, vóór de uitrol, en tak C na punt 5, zoals
   bundel 1 dat deed (stap 2.5 en "Oefenen op de testserver"). Zonder geslaagde oefening gaat productie
   niet door.
4. Doe eerst de voormeting van de cast uit stap 3. Rol dan uit vanuit de release-worktree, na de controle
   uit stap 2.6 van bundel 1 (`git status --short` leeg, `git diff --quiet <sha> -- pleya_server pleya_web`
   geeft 0):

   ```sh
   cd pleya_server && PLEYA_INSTANCE=test sh deploy-nas.sh
   ```

   Het einde moet `klaar (testinstance)` zeggen. Controleer schema 42, dezelfde aantallen gebruikers,
   bibliotheken en kijkstatussen als vooraf, en in `backups` een rij met `trigger` `upgrade`, `status`
   `ok` en `schema_version` 40. Noteer hoe lang de server weg was. Stopt het script met een fout, volg dan
   de beslisboom.
5. Draai `pleya_server/scripts/chain-smoke.sh`. De laatste regel moet `KETEN: alles groen` zijn.
6. **De migraties op een kopie van de echte database.** De testdatabase is klein. De hersteltest van de
   server zet een back-up in een tijdelijke database, draait daar de migraties van de draaiende versie
   overheen en telt na (`pleya_server/internal/backup/verify.go`). Zo gaat het:
   - Vraag mij: open Pleya Web op de echte server, `/admin/diagnostics/maintenance`, klik op **Nu een
     back-up maken**, wacht tot hij klaar is en klik bij die back-up op **Hersteltest**. Controleer
     daarna alleen-lezen in `backups` en `backup_restore_tests` van productie: `trigger` `manual`, van
     vandaag, beide `status` `ok`, `titles_found` gelijk aan `titles_expected`. Dit is ook de verse
     back-up voor stap 7, als die dezelfde dag volgt.
   - Vraag mij of een kopie van die back-up naar de testserver mag. Zonder ja sla je dit punt over en
     noteer je het als niet kunnen verifiëren.
   - Kopieer de tar naar de back-upmap van de test, met modus 600 en dezelfde eigenaar als de bestanden
     die er al staan. Herstart `pleya-server-test` en wacht op `readyz`. De server neemt bij het opstarten
     elke tar met een leesbaar manifest op in zijn lijst (`Sync` in
     `pleya_server/internal/backup/create.go`).
   - Start op de NAS, met de testinlog, `POST /backups/<id>/verify` en wacht op `last_restore_test`. Hoe
     je dat veilig doet staat in `pleya_server/scripts/offsite-restore-test.sh`; neem de manier van
     inloggen over uit stap 4.2 van bundel 1, niet uit dat script.
   - Goed is: `status` `ok`, `schema_from` 40, `schema_to` 42, `titles_found` gelijk aan
     `titles_expected`. Noteer de duur (`finished_at` min `started_at`; dat is laden plus migreren) en de
     uitkomst. Mislukt het: productie gaat niet door.
   - Haal de kopie daarna weg uit de back-upmap van de test en herstart de testserver; de rij staat dan op
     `missing` en dat klopt. Draai `offsite-restore-test.sh` niet zolang de kopie er staat: dat script
     wist alle tars in die map.

## 3. Echte TMDB op de testserver

De ronde begint vanzelf als de nieuwe server opstart en loopt elke gematchte film en serie één keer na.
Leg daarom vóór de uitrol in stap 2.4 al vast, met de testinlog op de NAS:

- van twee titels mét cast (die komt tot nu toe alleen uit een `.nfo`) een hash van `people` op het
  detail (`GET /items/<id>`);
- twee titels zonder cast.

Na de uitrol:

1. Volg het log van `pleya-server-test`. `metadata-ronde klaar` is het einde van een ronde,
   `metadata-ronde onvolledig` betekent dat hij stopte na fouten, `provider vraagt te wachten` is een
   begrenzing door TMDB. Zoek in `pleya_server/internal/metadata/runner.go` op hoe je ziet dat geen titel
   meer aan de beurt is (het rondenummer in `metadata_candidates.pass`).
2. Noteer: de duur van uitrol tot klaar, het aantal keren `provider vraagt te wachten`, het aantal
   mislukte titels, en het aantal aanvragen. De server telt aanvragen niet zelf. Reken het uit: per film
   één detailaanvraag en hooguit één logo, per serie één detailaanvraag, één per seizoen en hooguit één
   logo. Zet erbij dat het een berekening is. Stopt de ronde door begrenzing en komt hij binnen een uur
   niet vanzelf verder: meld het en ga niet naar productie.
3. Steekproef op 10 films en 10 series met een toegepaste match, uit verschillende bibliotheken. Lees per
   titel het detail en tel per onderdeel hoeveel van de tien het hebben: publiekscijfer
   (`audience_rating`), titellogo (`artwork.logo_id`, en de afbeelding komt echt terug via `GET
   /artwork/<id>`), studio (`studios`), tagline, verwante titels (`GET /items/<id>/related`), IMDb-nummer
   en bij series het TVDB-nummer (`external_ids`). Leeg is niet meteen fout: TMDB heeft niet alles, en
   verwante titels zijn alleen titels uit de eigen bibliotheek. Fout is een onderdeel dat bij alle tien
   ontbreekt, of een logo-id zonder afbeelding. In het rapport alleen de aantallen.
4. Cast (DEC-153 punt 3). De twee titels met `.nfo`-cast: de hash van `people` is gelijk aan die van
   vooraf en geen persoon heeft `external_ids`. De twee titels zonder cast: het detail heeft nu `people`
   met een `external_ids.tmdb` per persoon. Verandert een `.nfo`-cast: stop, productie gaat niet door.
5. Match afwijzen en wijzigen, alleen op de testserver. Kies twee titels zonder `.nfo`-cast die nu cast
   en een logo van TMDB hebben, en noteer buiten het rapport hun huidige match. Het scherm staat in
   Pleya Web onder `/admin/metadata/match`; via de API is het `DELETE` en `PUT
   /items/<id>/metadata-match`, en `GET` op hetzelfde pad geeft de stand.
   - Wijs bij de eerste de match af. Meteen daarna heeft het detail geen cast, geen `logo_id`, geen
     cijfer, geen tagline en geen studio meer.
   - Kies bij de tweede een andere titel. Zodra de stand `applied` is, zijn cast en logo die van de
     nieuwe titel en is er niets van de oude over. Tot de ronde de nieuwe match heeft toegepast mag het
     oude logo er nog staan; noteer hoe lang dat duurde.
   - Zet beide titels terug op hun oude match en controleer dat cast en logo terugkomen.

## 4. Afleveringsgegevens: Plex naast Pleya Server

1. Kies één serie die op Plex en op de testserver staat, met minstens één Special. Lees van de testserver
   per aflevering de grootte (`size_bytes` van de versie) en de duur (`duration_ms`), en noteer hoeveel
   afleveringen een `air_date` en een `episode_external_ids` hebben. Specials horen die twee niet te
   hebben.
2. Voor dezelfde gegevens uit Plex is mijn Plex-inlog nodig. Vraag het mij eerst. Het token komt nooit in
   chat, uitvoer of een bestand in de repo. Zeg ik nee, vergelijk de grootte dan met het bestand op de
   NAS en noteer de vergelijking met Plex als niet kunnen verifiëren.
3. Vergelijk per aflevering. In het rapport alleen: aantal afleveringen, aantal met gelijke grootte,
   aantal met gelijke duur (binnen een seconde), aantal ongelijk, en hetzelfde apart voor de Specials.
   Geen titels, geen paden.
4. Of de app de afleveringen koppelt zie je pas op een toestel: stap 8.

## 5. Builds

Zoals stap 5.2 tot en met 5.4 van bundel 1, vanaf de vaste SHA en alleen voor de platforms uit stap 1.5.

1. **TestFlight.** `scripts/testflight_release.sh beta platforms:<lijst>` vanuit de schone
   release-worktree, zodat alle platforms één buildnummer krijgen. Noteer nummer, SHA en uitkomst per
   platform.
2. **Notities.** Schrijf op de bewijsbranch uit stap 9 een sectie voor de nieuwe build in
   `docs/RELEASES.md`, in het Engels en in de vorm van de bestaande secties, en zet ze per gelukt
   platform op de build met `fastlane notes build:<nummer> platform:<ios, appletvos of osx>`.
3. **Apple TV.** Volg de skill `pleya-tvbuild` (`.claude/skills/pleya-tvbuild/SKILL.md`) vanaf dezelfde
   bron, met een eigen, hoger buildnummer en `scripts/pleya-heavy run --label tvbuild --` voor de
   `xcodebuild`. Doe de controles achteraf uit de skill. Vraag mij of Home normaal laadt en ik nog
   ingelogd ben.

## 6. Ondertitels op de Apple TV

Dit hoort bij de ondertitelfix (#774) en heeft de nieuwe server niet nodig. De rij is
`PLR-SUBKIND-1222` in `docs/tvos-fysieke-correctieronde.md`; lees daar wat goed en fout is.

Ik kijk, jij vraagt en schrijft op. Drie titels: één met een los SRT-spoor, één met een ASS-spoor, en één
met een ingebed tekstspoor. Welk soort spoor het is staat in het paneel Audio en ondertitels. Per titel
de standen Klein, Middel en Groot (de app noemt de middelste Middel), eerst op gewoon beeld, dan
beeldvullend, dan na zoomen. Vraag per combinatie:

- volgt de tekst de gekozen stand;
- blijft de grootte gelijk tijdens het afspelen, ook na spoelen en na een andere stand van het beeld;
- is de tekst bij dezelfde stand even groot als bij de vorige titel.

Noteer per titel het soort spoor en mijn antwoord, zonder titel. Wijkt iets af, bewaar dan het
spelerlog buiten de repo. Vink de registerrij niet af; zet alleen de uitkomst met datum en buildnummer in
het rapport.

## 7. Productie

Alleen als stap 2, 3 en 4 volledig geslaagd zijn, beide takken van de terugweg geoefend zijn, en ik in
deze sessie uitdrukkelijk ja zeg.

1. Meet de beginstand op `pleya-server-db` met alleen leesopdrachten. Verwacht schema 40. Bewaar de
   draaiende image als `pleya-server-terugweg:prod-<datum>`. Controleer de ruimte op de NAS.
2. De back-up uit stap 2.6 telt als hij van vandaag is en de hersteltest `ok` is. Anders vraag je mij om
   een nieuwe, met dezelfde twee knoppen, en controleer je hem opnieuw. Vraag meteen of er iemand kijkt.
   Zo ja, wacht met uitrollen.
3. Maak de map met kopieën uit stap 6.4 van bundel 1 (tar, `.env`, composebestanden, `data/config`,
   modus 700). Toon de inhoud niet.
4. Doe de controle uit stap 2.4 opnieuw. Vertel mij dan in drie regels: wat de testronde opleverde, hoe
   lang de server weg is, en dat teruggaan na de migratie alles van na de back-up kost. Vraag om
   akkoord en wacht. Zonder ja rol je niet uit. Daarna:

   ```sh
   cd pleya_server && PLEYA_INSTANCE=prod PLEYA_DEPLOY_ROOT=<bovenliggende map uit stap 2.1> sh deploy-nas.sh
   ```

5. Controleer zoals stap 6.6 van bundel 1, met schema 42: `readyz`, aantallen niet lager dan vooraf, een
   nieuwe `upgrade`-back-up met `status` `ok`, container `healthy`, policy `unless-stopped`, het log, de
   tunnelregel, en het antwoord van `web.pleya.app/pleya/v1/info`. Vraag mij of Pleya Web en de app
   normaal werken.
6. De metadataronde loopt nu over de echte catalogus. Volg het log zoals in stap 3.1 en noteer duur,
   aantal keren wachten en aantal mislukte titels. Tot de ronde klaar is zijn de nieuwe velden leeg; dat
   is geen fout.
7. Stopt het script met een fout, of klopt iets uit punt 5 niet: zet niet meteen iets terug. Ga naar de
   beslisboom, begin met alleen lezen en volg de tak die past, met `pleya-server`, `pleya-server-db`,
   poort 8832 en `prod-<datum>`. Bij verlies van gegevens vraag je het mij eerst, tenzij de server
   helemaal niet werkt. Rol daarna niet opnieuw uit.
8. Laat de oude image, de map uit punt 3 en de back-ups staan.

## 8. Toestellen: wat in de cloud niet kon

De testserver luistert alleen op de NAS zelf, dus iPhone en Apple TV zien de nieuwe velden pas na stap 7.
Wacht tot de ronde uit stap 7.6 klaar is. Ging productie niet door, noteer dit hele blok dan als niet
kunnen verifiëren. Ik kijk op iPhone, Apple TV en Mac met de builds uit stap 5; jij vraagt en schrijft op.

1. **Labels.** Bij een titel van Pleya Server met HDR en een met Dolby Vision: het HDR- of DV-label, de
   bitrate en de grootte op de titelpagina, in de bronkeuze, in de versiekeuze en op de afleveringskaart.
   Op alle drie de toestellen. Op de Apple TV ook: is er tekst afgekapt of over elkaar heen.
2. **4K boven 40 Mbps.** Eén 4K-bestand van Pleya Server boven 40 Mbps op de Apple TV, eerst direct en
   dan als remux. Zoek in de speler uit hoe je dat kiest; kom je er niet uit, vraag het. Noteer of het
   start, of het blijft spelen na tien minuten en na spoelen, en het geheugengebruik. Hoe dat gemeten
   wordt staat bij `PLR12-FOOTPRINT` in `docs/tvos-fysieke-correctieronde.md`. Stopt de app vanzelf,
   bewaar het log.
3. **Welke server.** Een film die op Plex en op Pleya Server staat: start hij van de server die de
   bronkeuze aangeeft, en na wisselen van de andere.
4. **Afleveringen koppelen.** De serie uit stap 4: markeer een aflevering op de ene server als gezien en
   kijk of de andere meegaat. Start een aflevering, kies de andere server en speel hem nog eens: het moet
   dezelfde zijn. Doe hetzelfde met een Special.
5. Zet per punt een rij in een nieuwe lijst "Toestelcontroles van bundel 2" in
   `docs/unified-2026-closure.md`, op de bewijsbranch, met toestel, wat ik zag, datum en buildnummer. Wat
   ik niet bekeken heb blijft HARDWARE OPEN. Vink geen registerrijen af.

## 9. Bewijs en afsluiting

1. Maak een aparte worktree met een eigen branch vanaf `main` en schrijf `docs/qa/<datum>-bundel-2.md`,
   hooguit twee pagina's. Per stap één van drie woorden, met wat erbij hoort:
   - **geautomatiseerd getest**: een script of opdracht gaf de uitkomst;
   - **echt afgespeeld of bekeken**: ik of jij zag het op een toestel of scherm;
   - **niet kunnen verifiëren**: met de reden.
   Verder: de vaste SHA, buildnummers per platform, schema en aantallen voor en na op test en productie,
   de duur en uitkomst van de migraties op de kopie, de cijfers van de metadataronde, de aantallen van de
   steekproef en van de afleveringsvergelijking, en de geoefende takken van de terugweg. Controleer het
   rapport voor de commit op tokens, adressen, paden en titels.
2. Zet `pubspec.yaml` op die branch op het hoogste gebruikte buildnummer
   (`scripts/bump_build_number.sh --to <nummer>`). Werk de rijen S28.1 tot en met S28.9 in
   `docs/PLEYA-SERVER-MASTERLIST.md` alleen bij met wat je echt gezien hebt, en verwijs naar het rapport.
   Draai `scripts/masterlist_counts.sh --check`.
3. Open een **draft-PR** naar `main` op GitHub, met `Roadmap: C-08, A-26, A-12`. Niet mergen.
4. Vertel me in gewone taal: wat er nu draait op test, op productie en op de toestellen, wat ik nog moet
   bekijken, en wat niet gelukt is.
