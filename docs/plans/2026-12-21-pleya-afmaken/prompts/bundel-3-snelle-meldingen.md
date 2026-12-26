# Bundel 3: snellere meldingen van Pleya Server

**Voorwaarde: pas gebruiken als bundel 2 op je echte server staat.** De sessie controleert dat zelf
(je echte server staat op schema 42) en stopt anders. Stand op 26 december 2026: deze prompt
is gebruikt. Bundel 3 staat op de testserver en op je echte server
([verslag](../../../qa/2026-12-26-bundel-3.md)); opnieuw plakken is niet nodig.

Wat erin zit: de server ziet een nieuw videobestand zelf en scant die bibliotheek ongeveer een halve
minuut nadat het kopiëren klaar is (#797), en Apple levert de melding direct af en bewaart haar een
uur voor een iPhone die even onbereikbaar is (#796, jouw besluit van 24 december). Er komt geen
nieuwe app-build en de database verandert niet.

Roadmap: C-05 (S2.15) en A-21. Zet je Mac aan en ontgrendeld, houd je iPhone bij de hand met
meldingen van Pleya aan, en plak alles onder de lijn in een nieuwe Claude Code-sessie in je Pleya-map.

Wat jij doet, als de sessie erom vraagt:

1. **Twee knoppen op je echte server:** een back-up maken en de hersteltest starten, vlak voor de
   uitrol.
2. **Ja of nee.** Mag de echte server bijgewerkt worden. Mogelijk ook: de NAS mag maar een beperkt
   aantal mappen tegelijk bewaken. Is die grens te laag voor je bibliotheken, dan vraagt de sessie wat
   je wilt; ze verandert zelf niets aan de NAS.
3. **Eén nieuw videobestand in een bibliotheek zetten**, zoals je dat altijd doet, en zeggen wanneer
   het kopiëren klaar was, wanneer de melding op je iPhone kwam en of er een titel en een poster bij
   stonden. Neem iets wat je toch wilde toevoegen: het komt gewoon in je bibliotheek.
4. **Nog een keer, met je iPhone een paar minuten in vliegtuigstand.** Je zet een tweede bestand neer,
   wacht tot de sessie zegt dat de melding verstuurd is, zet de vliegtuigstand dan pas uit en zegt of de melding
   alsnog komt.

Gaat het op je echte server mis, dan zet de sessie zelf de vorige versie terug. Dat kan hier zonder
verlies, omdat de database niet verandert. Lukt ook dat niet, dan stopt ze en vraagt ze het jou.

---

Je bent de lokale sessie op mijn Mac voor bundel 3 van het plan Pleya afmaken. Je mandaat staat in
`docs/DECISIONS.md`, anker `dec-xxx-mandaat-zelfstandig-afronden`, punt 3. Lees dat eerst, met
`AGENTS.md`, `docs/agents/server.md`, `docs/pleya-server-operator-backup.md` (Hersteltest),
`pleya_server/README.md` (Testinstance en "Direct scannen bij een nieuw bestand") en het besluit in
`docs/DECISIONS.md`, anker `dec-xxx-push-bewaartijd`. De prompt van bundel 2,
`docs/plans/2026-12-21-pleya-afmaken/prompts/bundel-2-server-pariteit.md`, noem ik hieronder B2. Ik
verwijs ernaar voor handelingen die hier precies gelijk zijn. Wat anders is staat hier, en dat gaat
voor. Schrijf in het Nederlands, kort en in gewone taal.

## Regels voor de hele ronde

- Volgorde: voorbereiding, controles op de NAS, testserver, productie, de twee proeven, rapport.
  Productie alleen als alles daarvoor geslaagd is.
- De regels van B2 onder "Regels voor de hele ronde" gelden hier ook, op wat over builds, MCP, Plex en
  tak C gaat na. In het bijzonder: productie raak je niet aan zonder een verse back-up met een
  geslaagde hersteltest en mijn uitdrukkelijke ja in deze sessie; een server blijft nooit uit staan;
  op de NAS geen volledige `docker inspect`, geen `docker compose config`, geen `env` in een
  container en geen `set -x`.
- In chat, uitvoer, log, commit, rapport en PR komen nooit: tokens, wachtwoorden, de inhoud van `.env`,
  titels van films of series, namen van bibliotheken, bestandsnamen, paden van media of van productie,
  en echte adressen. De logregels van deze ronde dragen de naam van een bibliotheek (het veld
  `library`), en een foutmelding van `find` draagt een pad. Toon zulke regels nooit: tel ze, of haal
  er op de NAS alleen de velden uit die hieronder genoemd staan. Het log is JSON, `jq` staat op de NAS.
  Vergelijk en tel op de NAS zelf.
- Aan de mediamappen verander je niets: niets neerzetten, verplaatsen, hernoemen of wissen. Het
  bestand voor de proef zet ik er zelf neer.
- Je verandert geen systeemwaarde van de NAS, ook niet tijdelijk. Geen `sysctl`, geen opstarttaak.
- Mislukt een stap op productie: stop, volg de terugweg van stap 4, en vraag het mij. Geen tweede
  uitrol.
- Op productie draai je geen `chain-smoke.sh` en geen proef die iets schrijft.
- Klopt een pad, veld of naam hieronder niet met de repo of de NAS, zoek het dan uit in de repo. Kom je
  er niet uit, stop dan en vraag het. Niet raden.
- Niets mergen, geen `--admin`, geen builds, geen TestFlight, `/update-docs` niet draaien.
- Houd tijdens de ronde het rapport bij (stap 8), met wat er tijdelijk op de NAS staat.

## 1. Voorbereiding

1. `git remote -v`. Zoek de remote die naar `github.com/michelknoop21/pleya` wijst en haal `main` op.
2. Neem de kop van `main` als vaste SHA voor de hele ronde en noteer hem. De merges van #796 en #797
   moeten erin zitten (`gh pr view <nummer> --repo michelknoop21/pleya --json state,mergeCommit` en
   `git merge-base --is-ancestor`). Zo niet: stop. De drie controles uit B2 stap 1.3 zijn groen op
   die SHA.
3. Controleer dat `0042` de hoogste migratie is in `pleya_server/internal/migrate/sql`. Staat er een
   hogere: stop en meld het. Deze ronde gaat uit van geen schemawijziging.
4. Maak de lijst van wat meegaat: `git log --first-parent --oneline 45867a77..<sha> -- pleya_server
   pleya_web`. `45867a77` is de bron van bundel 2. Verwacht #794, #795, #796 en #797. Staat er meer
   in, vertel me dan vóór de testserver wat het is en vraag of het mee mag.
5. Stel vast waar de servers draaien, zoals B2 stap 2.1. De testserver staat waar hij bij bundel 2
   stond; dat is met mijn akkoord van 24 december een andere map dan B2 voorschrijft, en hier geen
   stop. Lees op beide databases het schema en de aantallen van B2 stap 2.2.
   - Productie staat niet op 42: bundel 2 is daar niet uitgerold. Stop en zeg dat.
   - De testserver staat niet op 42: stop en meld het.
6. Een schone release-worktree op een eigen branch vanaf de vaste SHA, en de controles van B2 stap 1.9
   voor zover ze over de server gaan (`ssh`, `.env`, `gh auth status`).

## 2. Controles op de NAS, vóór elke uitrol, alleen lezen

De server legt per map in een bibliotheek één bewaking (een "watch") aan. De NAS begrenst dat aantal
per gebruiker. Je haalt alleen getallen en ja of nee naar de Mac.

1. **De limiet.** `cat /proc/sys/fs/inotify/max_user_watches` op de NAS.
2. **Het aantal mappen.** Tel per mediamap van de servercontainer, op het pad op de NAS (lees bron en
   doel van de mounts met `docker inspect --format` en alleen het veld `Mounts`, en houd de uitvoer op
   de NAS), de mappen zonder `@eaDir`, `#recycle`, `#snapshot` en mappen die met een punt beginnen:

   ```sh
   find <mediamap> -type d \( -name '@eaDir' -o -name '#recycle' -o -name '#snapshot' -o -name '.*' \) \
     -prune -o -type d -print 2>/dev/null | wc -l
   find <mediamap> -type d \( -name '@eaDir' -o -name '#recycle' -o -name '#snapshot' -o -name '.*' \) \
     -prune -o -type d -print 2>&1 >/dev/null | wc -l
   ```

   De eerste telt de mappen, de tweede de leesfouten. Beide geven alleen een getal: een foutmelding
   van `find` draagt een pad en mag niet naar de Mac. Tel de mediamappen op en meld het aantal
   leesfouten als dat niet 0 is. Dit loopt de hele bibliotheek door en kan lang duren; breek het niet
   af. De telling is een bovengrens: de server bewaakt alleen de mappen van bibliotheken, slaat nog
   een paar soorten mappen over, en bewaakt een bibliotheek niet als haar geplande scan uit staat.
3. **Test en productie tellen op.** Ze lezen dezelfde mediamappen. Lees van beide servercontainers de
   gebruiker (`{{.Config.User}}`). Is die gelijk, dan is het nodige aantal twee keer de telling van
   punt 2. Anders is het één keer per gebruiker.
4. **Oordeel.** Blijft het nodige aantal onder ongeveer 80% van de limiet: door. Die 80% is een marge
   die deze prompt kiest, omdat je niet meet wat die gebruiker verder bewaakt. De server zelf kent
   geen drempel: bij een volle limiet valt hij terug op de geplande scan. Komt het daarboven of
   erover: stop en vraag het mij, met de twee getallen, en zeg erbij dat het een marge is. Je verhoogt de limiet niet zelf. De uitweg
   die niets aan de NAS verandert is `PLEYA_SERVER_SCAN_WATCH=false` in de `.env` van een instance:
   dan bewaakt die server niets en blijft alleen de geplande scan. Leg me voor: de limiet laten
   verhogen (dat doe ik zelf, en op Synology overleeft het een herstart alleen met een opstarttaak),
   het bewaken op de testserver uitzetten zodat productie de ruimte heeft, of het overal uit laten.
   Op de testserver mag je `PLEYA_SERVER_SCAN_WATCH=false` zelf zetten als ik dat kies, en leg je het
   vast. Op productie alleen na mijn ja.
5. **Lokaal of netwerk.** Lees van elke mediamap op de NAS het bestandssysteem (`df -T <mediamap>`).
   Een lokaal volume is goed. Staat er een netwerkshare tussen (NFS, SMB of CIFS), noteer dan hoeveel
   en meld het mij: daar hoort de server niets van nieuwe bestanden en blijft alleen de geplande
   scan. Dat is geen stop.
6. **Geheugen vooraf.** `free -m` op de NAS, en van beide servercontainers
   `docker stats --no-stream --format '{{.MemUsage}}'`. Noteer de getallen.

## 3. Testserver bijwerken

**Let op: zonder `PLEYA_INSTANCE=test` is productie het doel van `deploy-nas.sh`.**

1. Bewaar de draaiende image als `pleya-server-terugweg:test-<datum>`, zoals B2 stap 2.3. Bewaar ook
   een kopie van de composebestanden die nu op de NAS staan, als reserve. De terugweg heeft ze niet
   nodig: `compose.yaml` geeft sinds bundel 2 alleen een variabele meer door
   (`PLEYA_SERVER_SCAN_WATCH`), en de vorige image leest die niet.
2. Kijk of de worktree nog klopt (B2 stap 2.6). Kijk dan in welke map de testserver staat (stap 1.5).
   `deploy-nas.sh` kent twee bovenliggende mappen en neemt zonder `PLEYA_DEPLOY_ROOT` de eerste
   (lees ze in het script). Staat de testserver in de andere, zet dan
   `PLEYA_DEPLOY_ROOT=<bovenliggende map>` op dezelfde regel, zoals bij productie in stap 6.3. Staat
   hij in geen van de twee: stop en vraag het mij. Rol uit vanuit de release-worktree:

   ```sh
   cd pleya_server && PLEYA_INSTANCE=test sh deploy-nas.sh
   ```

   Het einde moet `klaar (testinstance)` zeggen. Noteer het tijdstip.
3. Controleer: `readyz` groen, schema nog steeds 42, dezelfde aantallen gebruikers, bibliotheken en
   kijkstatussen, container `healthy`, policy `unless-stopped`, geen herstarts. Er komt geen nieuwe
   `upgrade`-back-up: die maakt de server alleen vóór een migratie.
4. Doe de controles van stap 5 voor de testserver.
5. Draai `pleya_server/scripts/chain-smoke.sh`, met de uitvoer naar een bestand zoals B2 stap 2.7
   zegt. De laatste regel moet `KETEN: alles groen` zijn.
6. Oefen de terugweg van stap 4 één keer op de testserver en rol daarna opnieuw uit (punt 2 tot en met
   4). Lukt de terugweg niet: stop. Zonder geslaagde oefening gaat productie niet door.

## 4. De terugweg

Er is geen migratie. De vorige image start dus gewoon op dezelfde database, en er gaat niets verloren.
De terugweg is alleen: de vorige image terug (punt 4 hieronder).

1. Begin met alleen lezen, zoals B2 stap 3 ("Eerst alleen lezen"): image, status, herstarts, `readyz`,
   het aantal foutregels en het schema. Het schema moet 42 zijn. Is het hoger, dan is er toch
   gemigreerd: verander niets, stop en vraag het mij.
2. De oude container draait nog: er is niets begonnen, niets terugzetten.
3. De nieuwe server is gereed en de gegevens kloppen, maar er is iets anders (een fout in het log, de
   waarschuwing van stap 5.2): niets terugzetten. Melden en mij laten kiezen.
4. De nieuwe server wordt niet gereed of herstart steeds: volg B2 tak B, punt 2 en 3, precies zoals
   daar staat: in de map van de instance, met de composebestanden van de instance (het label
   `com.docker.compose.project.config_files`) en het extra bestand met de bewaarde image uit stap 3.1
   of 6.1 erachter. Lees overal 42 waar daar 40 staat. De schemacontrole van tak B punt 1 vervalt, op
   punt 1 hierboven na. De bewaarde kopie van de composebestanden gebruik je hierbij niet. Geef haar
   nooit met `-f` mee vanuit een andere map: Compose zoekt de `.env` dan daar, vindt hem niet en valt
   terug op standaardnamen. Denk je dat de oude composebestanden toch nodig zijn, vraag het mij; na
   mijn ja kopieer je ze terug naar de map van de instance.
5. Het einde is dat van B2 ("Elke tak eindigt zo"), met schema 42. Lukt dat niet, dan heeft niemand
   een server: meld dat meteen en als eerste, en vraag het mij. B2 tak C gebruik je hier niet.
6. Meld na een terugweg dat de nieuwe code nog klaarstaat op de NAS en dat een gewone
   `docker compose up` haar weer start. Bewaar het extra composebestand.

## 5. Controles na elke uitrol

Tel in het log van de servercontainer, vanaf het tijdstip van de uitrol
(`docker logs --since <tijdstip> <container> 2>&1 | grep -c '<tekst>'`).

1. `bibliotheekmappen worden bewaakt op nieuwe bestanden`: verwacht minstens 1. De regel draagt
   `roots` en `watches`; neem die twee getallen over en vergelijk `watches` met de telling van stap
   2.2. Lager dan de telling is gewoon, want de telling is een bovengrens. Alleen hoger is een
   melding waard. De regel komt pas als de eerste wandeling door de mappen klaar is. Noteer hoe lang dat na de
   start duurde. Kijk tot tien minuten; is hij er dan nog niet en is er geen waarschuwing, meld het.
2. `direct scannen bij nieuwe bestanden staat uit; de geplande scan blijft werken`: verwacht 0. Staat
   hij er, dan is de server teruggevallen op de geplande scan en blijft dat zo tot een herstart. Neem
   alleen het veld `reason` over. Dat is geen reden voor de terugweg: de server werkt zoals vóór deze
   bundel. Meld het, met de getallen van stap 2, en laat mij kiezen.
3. Het aantal foutregels sinds de uitrol, zoals B2 stap 10.5.
4. Geheugen na: dezelfde twee metingen als stap 2.6, een kwartier na de uitrol. Noteer het verschil.
   Is het vrije geheugen van de NAS sterk gedaald of groeit de container nog, meld het mij.

## 6. Productie

Alleen als stap 2 tot en met 5 voor de testserver geslaagd zijn, de terugweg daar geoefend is, en ik
in deze sessie uitdrukkelijk ja zeg.

1. Meet de beginstand op `pleya-server-db`, alleen lezend. Verwacht schema 42. Bewaar de draaiende
   image als `pleya-server-terugweg:prod-<datum>` en de composebestanden die nu op de NAS staan. Doe
   stap 2 opnieuw: de testserver bewaakt nu al, dus het oordeel van stap 2.4 gaat over wat er voor
   productie bij komt.
2. Vraag mij: open Pleya Web op de echte server, `/admin/diagnostics/maintenance`, maak een back-up
   en start de hersteltest. Controleer hem zoals B2 stap 5.1, en lees daarbij ook `schema_from` en
   `schema_to` in `backup_restore_tests`: allebei 42. Vraag of er iemand kijkt. Zo ja, wacht.
3. Vertel mij: wat de testserver liet zien (de getallen van stap 2 en 5), wat er naast #796 en #797
   meegaat, dat er geen migratie is en teruggaan dus niets kost, hoe lang de server weg is, en wat
   niet te verifiëren was. Vraag om akkoord en wacht. Zonder ja rol je niet uit. Duurde het antwoord
   langer dan een uur, kijk dan opnieuw of er iemand kijkt en of de back-up van vandaag is (de
   uurregel van B2 stap 10.4). Controleer vlak voor de uitrol de worktree opnieuw, zoals B2 stap 2.6.
   Daarna, met de map die je in stap 1.5 voor productie vond:

   ```sh
   cd pleya_server && PLEYA_INSTANCE=prod PLEYA_DEPLOY_ROOT=<bovenliggende map> sh deploy-nas.sh
   ```

4. Controleer zoals B2 stap 10.5, met schema 42 en zonder nieuwe `upgrade`-back-up: `readyz`, de
   aantallen, `healthy`, `unless-stopped`, de tunnel en `https://web.pleya.app/pleya/v1/info`. Doe
   daarna stap 5 voor productie. Vraag mij of Pleya Web en de app normaal werken.
5. Stopt het script met een fout of klopt punt 4 niet: stap 4 van deze prompt, en daarna vragen.

## 7. De twee proeven, op productie

Jij zet niets in een bibliotheek en start niets. Ik doe het; jij meet en schrijft op. De testserver
leest dezelfde mappen en ziet het bestand dus ook. Tel bij beide servers mee, apart.

Tel vooraf, alleen lezend, de rijen in `push_installations` op de testdatabase; alleen het aantal. Is
dat meer dan 0, zet dan in het rapport dat een melding ook van de testserver kan zijn.

De server verstuurt meldingen in een ronde van een halve minuut, na een geslaagde scan, en logt een
geslaagde verzending niet. Of er nog iets te versturen ligt lees je zo, alleen lezend, op
`pleya-server-db` (en op de testdatabase als daar aanmeldingen zijn):
`SELECT count(*) FROM push_deliveries WHERE NOT finished AND expires_at > now()`. Lees dat getal vóór
elke proef als beginstand; er kunnen rijen staan die de server niet verstuurt.

**Proef 1: hoe snel komt de melding.**

1. Vraag mij één nieuw videobestand in een bibliotheek te zetten, zoals ik dat altijd doe, en te
   zeggen op welk tijdstip het kopiëren klaar was.
2. Lees in het log het tijdstip van de eerste regel `scan ingepland` met `reason` `nieuw bestand` na
   dat moment, en van de regel `scan klaar` die erop volgt, met `files_new`. Haal op de NAS alleen
   `time`, `reason` en `files_new` uit die regels (bijvoorbeeld met `jq -r`) en toon de regels zelf
   niet: ze dragen `library`. Verwacht: ingepland ongeveer een halve minuut na het einde van het
   kopiëren, en de melding tot een halve minuut na `scan klaar`, plus de tijd van Apple.
3. Vraag mij wanneer de melding op mijn iPhone kwam, en of er een titel en een poster bij stonden.
4. Noteer drie tijden vanaf het einde van het kopiëren: tot ingepland, tot scan klaar, tot de melding.
   Tel ook de regels `APNs delivery unsuccessful` sinds de uitrol; verwacht 0.
5. Komt er binnen vijf minuten geen `scan ingepland`: kijk naar stap 5.1 en 5.2, naar stap 2.5, en of
   de geplande scan van die bibliotheek uit staat (dan bewaakt de server haar niet), en meld wat je
   ziet. Wacht dan niet op de geplande scan, tenzij ik dat wil. Komt de scan wel en de
   melding niet: meld het, met de telling van punt 4. Dat is geen reden voor de terugweg.
6. Duurde het kopiëren lang of viel het stil, noteer dan of de melding kwam voordat het kopiëren
   klaar was. Dat kan en staat in de README; meld het alleen.

**Proef 2: komt de melding alsnog na vliegtuigstand.**

1. Tel eerst de regels `APNs delivery unsuccessful` sinds de uitrol en noteer het getal: dat is de
   stand van vóór deze proef. Vraag mij dan de iPhone in vliegtuigstand te zetten (wifi ook uit) en
   een tweede videobestand neer te zetten.
2. Wacht op `scan klaar` zoals in proef 1. De melding is dan nog niet weg. Wacht daarna minstens twee
   minuten, en lees het getal van hierboven: pas als het terug is op de beginstand van vóór deze proef
   ligt de melding bij Apple. Tussendoor mag het hoger zijn. Is het na vijf minuten nog niet terug,
   meld het dan en noteer deze proef als niet zeker verzonden. Tel in beide gevallen de regels
   `APNs delivery unsuccessful` opnieuw: het getal staat ook terug op de beginstand als Apple de
   melding definitief weigert. Is dat aantal hoger dan vóór deze proef, noteer deze proef dan als niet
   verzonden en meld het. Vraag mij pas daarna de vliegtuigstand uit te zetten en noteer het tijdstip. Zet ik haar eerder uit, dan bewijst de proef de bewaartijd
   niet: noteer dat zo.
3. Vraag of de melding alsnog kwam, hoeveel later, en of er een titel en een poster bij stonden.
   Verwacht: ze komt, zolang er minder dan een uur zat tussen verzenden en weer bereikbaar zijn. Duurde
   het langer dan een kwartier, dan hoort de poster te ontbreken; dat is zo gekozen.
4. Komt ze niet: meld het met de tijden. Niets terugzetten.

Wil ik een proef niet doen, noteer dat deel dan als niet kunnen verifiëren.

## 8. Bewijs en afsluiting

1. Maak een aparte worktree met een eigen branch vanaf `main` en schrijf `docs/qa/<datum>-bundel-3.md`,
   hooguit één pagina. Per onderdeel één van drie:
   - **geautomatiseerd getest**: een script of opdracht gaf de uitkomst;
   - **echt gezien**: ik zag het op mijn iPhone of scherm;
   - **niet kunnen verifiëren**: met de reden.
   Verder: de vaste SHA en wat er meeging, schema en aantallen voor en na op test en productie, de
   limiet, het aantal mappen en het nodige aantal, `roots` en `watches` per server, de duur van de
   eerste wandeling, lokaal of netwerk als aantal, geheugen voor en na, de tijden van de twee proeven,
   of de terugweg geoefend is, en wat ik zelf deed. Controleer het rapport voor de commit op tokens,
   adressen, paden, namen en titels, en controleer dat er op de NAS niets tijdelijks meer staat.
2. Werk in `docs/PLEYA-SERVER-MASTERLIST.md` de rijen S2.15 en A-21-PUSH alleen bij met wat je echt
   gezien hebt, en verwijs naar het rapport. Draai `scripts/masterlist_counts.sh --check`.
3. Open een **draft-PR** naar `main`, met `Roadmap: C-05 (S2.15), A-21`. Niet mergen.
4. Vertel me in gewone taal: wat er nu draait op test en op productie, hoe snel de melding kwam, en wat
   niet gelukt is.
