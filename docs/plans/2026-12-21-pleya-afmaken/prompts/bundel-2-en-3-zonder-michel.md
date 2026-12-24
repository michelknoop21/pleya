# Bundel 2 en 3 zonder jou: afmaken en uitrollen op je echte server

**Voor een ronde waar je niet bij blijft.** De sessie slaat alles over waar ze jou voor nodig heeft en
rolt bundel 2 uit op je echte server, op de back-up die je server vannacht zelf maakte. Bundel 3 volgt
in de regel een dag later, in een tweede ronde met dezelfde prompt. Je ja zit in deze prompt
([besluit van 24 december 2026](../../../DECISIONS.md#dec-xxx-altijd-testflight-en-ronde-zonder-michel)).
Ze werkt verder volgens de prompts van [bundel 2](bundel-2-server-pariteit.md) en
[bundel 3](bundel-3-snelle-meldingen.md).

Roadmap: C-08, A-26, A-12 (bundel 2) en C-05 (S2.15), A-21 (bundel 3). Zet je Mac aan en ontgrendeld
en plak alles onder de lijn in een nieuwe Claude Code-sessie in je Pleya-map.

Wat je vooraf moet weten:

1. **Je echte server wordt bijgewerkt terwijl je er niet bij bent.** Gaat het mis voordat de database
   is bijgewerkt, dan zet de sessie zelf de vorige versie terug. Gaat het mis daarna, dan stopt ze en
   zet ze niet zelf terug uit de back-up; de server kan dan weg zijn tot jij kijkt.
2. **De sessie kan zelf geen back-up maken op je echte server.** Dat kan alleen met jouw inlog, en die
   zoekt ze niet. Ze gebruikt de back-up die je server elke nacht zelf maakt. Die moet geslaagd zijn en
   hooguit 24 uur oud. Anders rolt ze niet uit.
3. **Er staat tijdelijk een kopie van je hele echte database op de testserver.** Daar doet de sessie de
   hersteltest en proeft ze de update op je echte gegevens. Daarna haalt ze de kopie weg. Blijft ze
   halverwege steken, dan staat de kopie er nog; dat staat dan in het verslag.
4. **Bundel 3 komt pas na de volgende nacht.** Daarvoor is een nachtelijke back-up nodig van na bundel
   2. Plak deze prompt de volgende dag nog een keer; de sessie gaat dan verder bij bundel 3.
5. **Wat open blijft en op jou wacht:** kijken op de Mac tegen de testserver, ondertitels op de Apple
   TV, kijken en afspelen na de uitrol, en de twee proeven met je iPhone voor de meldingen.

---

Je bent de lokale sessie op mijn Mac en werkt zonder mij. Sla elke stap over waar je mij voor nodig
hebt: iets bekijken of afspelen, inloggen, iets op mijn iPhone of Apple TV. Vraag me niets. Schrijf
bij elke overgeslagen stap op dat hij open blijft en waarom.

Je rolt bundel 2 en daarna bundel 3 uit op mijn echte server. Mijn ja daarvoor heb je hierbij, voor
deze twee bundels, onder de voorwaarden hieronder. Het besluit staat in `docs/DECISIONS.md`, anker
`dec-xxx-altijd-testflight-en-ronde-zonder-michel`; lees het eerst.

Lees daarna het verslag in `docs/qa/2026-12-24-bundel-2.md` op de branch `docs/2026-12-24-bundel-2`
(PR #798), en de opdrachten vanaf `origin/main`:
`docs/plans/2026-12-21-pleya-afmaken/prompts/bundel-2-server-pariteit.md` (hieronder B2) en
`bundel-3-snelle-meldingen.md` in dezelfde map (hieronder B3). Doe niets opnieuw dat in het verslag
als getest staat.

## Wat voorgaat

- Deze tekst gaat voor op B2 en B3 waar hij iets overslaat of een ja geeft. Op alle andere punten gaan
  B2 en B3 voor. Bij twijfel geldt de strengste lezing.
- Waar B2 of B3 mij iets vraagt en het antwoord hieronder niet met naam als vooraf gegeven staat, is
  het antwoord nee of stop voor dat onderdeel. Een vraag overslaan is nooit doorgaan.
- Een kijkstap die je overslaat houdt de uitrol niet tegen. Een stap die mislukt wel.

Vooraf gegeven, met naam:

| Vraag in de opdracht | Wat geldt |
| --- | --- |
| B2 stap 5.1 en 10.2, B3 stap 6.2: een back-up maken en de hersteltest starten | Vraag het niet. De nachtelijke back-up telt, volgens "De back-up" hieronder. |
| B2 stap 5.2: mag een kopie van de back-up naar de testserver | Ja. |
| B2 stap 10, de alinea over stap 8: het appbewijs ontbreekt | Ja, ga door. Stap 8 is een kijkstap; zet wat ontbreekt als open rij in het verslag. |
| B2 stap 10.4 en B3 stap 6.3: akkoord op de uitrol | Ja, als alles daarvoor geslaagd is. Zet wat je mij zou vertellen in het verslag. |
| B2 stap 10.2 en B3 stap 6.2: kijkt er iemand | Vraag het niet. Tel alleen lezend op de echte database de rijen in `transcode_sessions` met `state` `running` en de rijen in `watch_states` met `updated_at` in de laatste tien minuten. Beide 0: door. Anders elke tien minuten opnieuw, hooguit twee uur; daarna niet uitrollen. |
| B2 stap 10.5 en B3 stap 6.4: werken Pleya Web en de app normaal | Sla over; blijft open. De andere controles van die punten blijven. |

Niet vooraf gegeven, dus nee of stop:

| Vraag in de opdracht | Wat geldt |
| --- | --- |
| B3 stap 1.4: er gaat meer serverwerk mee dan #794 tot en met #797 | Bundel 3 niet uitrollen, ook niet op de testserver. Schrijf op wat erbij staat. |
| B2 stap 2a punt 1 tot en met 4, B3 stap 2.4: een stop bij de controles vooraf | Dat onderdeel niet uitrollen. Verander en wis niets. |
| B2 stap 3, rij "Wachten": na 30 minuten loopt het nog | Niets stoppen of herstarten. Schrijf als eerste op wat je ziet en eindig de ronde. |
| B2 tak D, B3 stap 4.3 en 5.2: de server werkt, maar er is iets anders | Niets terugzetten. Schrijf het op. Was dit bundel 2, begin dan niet aan bundel 3. |
| B2 tak C, B3 stap 4.1 en 4.5: volledig terugzetten, of niemand heeft een server | Zie "Als het misgaat". |
| Elke andere "vraag het mij" | Nee of stop voor dat onderdeel. |

Voor bundel 2 telt het zo:

| Stap van B2 | Wat geldt |
| --- | --- |
| 1, 1a, 2, 2a op de testserver, 3, 4, 7 | Staat als getest in het verslag: niet opnieuw. Controleer alleen de stand (punt 1 hieronder). |
| 5 | Doen, met de nachtelijke back-up. Voorwaarde voor de uitrol. |
| 6 (Plex), 8 (Mac tegen de testserver), 9 (ondertitels), 11 (toestellen) | Overslaan; blijft open. Houdt de uitrol niet tegen. |
| 2a voor de echte server, 10 | Doen. |
| 12 | Doen: het verslag aanvullen. |

## Vaste regels

- Geen private build. Alles gaat via TestFlight; gebruik de skill `pleya-tvbuild` niet en zet niets
  rechtstreeks op een toestel. Maak geen nieuwe TestFlight-build: 473 staat er al.
- Bundel 2 komt van de vaste bron `45867a77ac989d80937e1b1bdefb0dacbc2fee19`. Bundel 3 volgt de bron
  die B3 stap 1 voorschrijft.
- Uitrollen op de echte server alleen in deze volgorde, en elke stap moet geslaagd zijn voor de
  volgende begint: geslaagd op de testserver, een geldige nachtelijke back-up, een geslaagde
  hersteltest van een kopie van die back-up op de testserver, de controles vooraf, de uitrol, de
  controles achteraf. Mislukt een stap, dan rol je niet uit.
- Op de echte server lees je alleen, tot de uitrol zelf. Verboden, wat er ook gebeurt: zoeken naar een
  inlog of token van mij; een gebruiker, beheerder, sessie of token in de database van de echte server
  zetten of wijzigen; zelf een token ondertekenen; de back-uptijd of een andere instelling van de
  echte server wijzigen; de echte server herstarten om een back-up uit te lokken; een eigen dump als
  back-up tellen. Kom je niet aan een geldige back-up en een geslaagde hersteltest: geen uitrol, en
  schrijf het op.
- Bundel 3 begint pas als bundel 2 op de echte server staat en gezond is. Lukt bundel 2 niet, dan sla
  je bundel 3 over.
- Klopt de instelling van de mediamappen niet, is er te weinig ruimte op de schijf van de omzetmap, of
  halen de controles op de NAS in bundel 3 de marge niet: rol dat onderdeel niet uit, verander en wis
  niets, en schrijf het op.
- De testserver staat in de bestaande private map; dat is goedgekeurd. Verplaats niets. Controleer bij
  elk commando dat iets wist of overschrijft dat het naar de juiste server wijst.
- Maak op geen van beide servers een gebruiker aan.
- Geen paden, bibliotheeknamen, titels, adressen of tokens in wat naar de repo gaat. Alleen aantallen
  en uitkomsten.

## De back-up

Je kunt op de echte server zelf geen back-up maken en geen hersteltest starten: dat kan alleen met een
inlog van een beheerder. De server maakt elke nacht zelf een back-up. Die gebruik je.

1. **Geldig.** Lees alleen lezend in `backups` op de echte database de nieuwste rij met `trigger`
   `schedule` en `status` `ok`: `schema_version`, `finished_at` en de leeftijd (`now() - finished_at`).
   Geldig is ze alleen als ze hooguit 24 uur oud is en het bestand (`file_name`) in de back-upmap van
   de echte server staat; waar die map is lees je zoals B2 stap 5.1 zegt. Voor bundel 2 moet
   `schema_version` 40 zijn. Voor bundel 3 moet ze 42 zijn en moet de back-up begonnen zijn nadat
   bundel 2 op de echte server stond: de back-up van vóór bundel 2 telt voor bundel 3 niet. Een
   back-up met `trigger` `manual` of `upgrade` telt hier niet.
2. **Niet geldig:** geen uitrol van dat onderdeel. Wacht er niet op. Is het bundel 3, doe dan wat op
   de testserver kan (B3 stap 2, 3 en 5) en schrijf op dat de echte server wacht op de volgende nacht.
3. **De kopie.** Volg B2 stap 5.3 tot en met 5.6 met dit bestand: ruimte controleren, het bestand
   kopiëren naar de back-upmap van de testserver (lezen van de echte server, schrijven alleen op de
   testserver), de testserver herstarten, en met de inlog van de testserver de hersteltest starten.
   Het bestand van de echte server blijft waar het is; je verplaatst of wijzigt het niet. Zet meteen in
   het verslag dat de kopie er staat.
4. **Goed is:** `status` `ok`, `titles_found` gelijk aan `titles_expected`, en voor bundel 2
   `schema_from` 40 en `schema_to` 42, voor bundel 3 allebei 42. Mislukt het: geen uitrol.
5. **De kopie gaat weg, altijd.** Doe B2 stap 5.7 direct na de test, ook als de test mislukte of je om
   een andere reden stopt: het bestand weg uit de back-upmap van de testserver, de testserver
   herstarten, en controleren dat er geen database `pleya_restoretest_` meer is. De testserver laadt
   de kopie alleen in die tijdelijke database en werkt er zelf niet mee; laad haar nergens anders in.
   Staat er nog een tijdelijke database: laat haar staan en schrijf het als eerste in het verslag.
6. **Vlak voor de uitrol** lees je de leeftijd opnieuw. Is de back-up intussen ouder dan 24 uur: geen
   uitrol. De map van B2 stap 10.3 maak je met dit bestand.
7. Bij bundel 2 maakt de server vlak voor de migratie zelf nog een back-up; controleer haar zoals B2
   stap 10.5 zegt. Bij bundel 3 komt die er niet.

## Als het misgaat

- Vóór de database van de echte server is bijgewerkt: volg de terugweg uit de opdracht (B2 tak B, B3
  stap 4.4: de vorige versie terug).
- Daarna: zet niet zelf terug uit de back-up. Doe wat B2 voor tak C op de echte server zegt: stop,
  verander niets, laat een server die nog werkt draaien, bewaar de back-ups. Schrijf als eerste in het
  verslag of de server weg is, en precies wat er gebeurde.
- Daarna doe je alleen nog het verslag.

## Wat je doet, in deze volgorde

1. De stand controleren: testserver schema 42 en gezond; echte server schema 40 en gezond, of, in een
   tweede ronde, schema 42 met bundel 2 erop. Staat bundel 2 al op de echte server, ga dan naar punt
   5. Wijkt het anders af, schrijf op wat je zag en doe alleen wat daar niet van afhangt.
2. Uitzoeken, alleen lezend op de testserver, waarom geen van de 338 gewone afleveringen een id of
   datum heeft en de volgende poging pas op 28 december staat. Forceer geen nieuwe ronde. Schrijf op
   wat je vond. Is het een fout in bundel 2 zelf die op de echte server gegevens kan beschadigen, rol
   dan niet uit.
3. Meten wat het verslag als niet gemeten noemt en zonder mij kan: wat een beperkte gebruiker te zien
   krijgt, en de producenten. Alleen op de testserver, met de testgebruikers die er al zijn. Volgens
   het verslag is er daar maar één; is er geen beperkte gebruiker, noteer dat deel dan als niet kunnen
   meten.
4. Bundel 2: de proef met een kopie van de nachtelijke back-up op de testserver (B2 stap 5, volgens
   "De back-up"), en daarna de uitrol op de echte server (B2 stap 10) met de controles van stap 2a
   ervoor en erna. Stap 11 is alleen kijken op mijn toestellen: die sla je over en blijft open.
5. Bundel 3: de voorbereiding (B3 stap 1), de controles op de NAS (stap 2), de testserver (stap 3 tot
   en met 5), en daarna de echte server (stap 6) als er een geldige back-up van na bundel 2 is. De
   twee proeven met mijn iPhone (stap 7) sla je over.
6. De notities van build 473 herstellen op de branch van PR #798. De testtips vragen testers om
   labels, bitrate en grootte te controleren, maar die gegevens komen pas met bundel 2 op de server.
   Laat die tips staan als bundel 2 nu op de echte server draait, en haal ze anders weg. Haal de zin
   "Do not mark anything watched or play a duplicated title just to test linking" eruit. Zet erbij dat
   de Mac met 473 ook alles van 471 en 472 krijgt; controleer dat eerst (`git merge-base
   --is-ancestor` van de bronnen van 471 en 472 tegen de bron van 473) en laat de zin weg als het niet
   klopt. Verander verder niets aan `docs/RELEASES.md`. Zet de oude en de nieuwe tekst in het verslag.
   Zet daarna de TestFlight-tekst van 473 opnieuw voor iOS, tvOS en macOS en lees hem terug.
7. Het verslag aanvullen op de branch van PR #798 en voor bundel 3 een eigen verslag volgens B3 stap
   8. Zet bovenaan een lijst "Open, wacht op Michel": kijken op de Mac tegen de testserver, ondertitels
   op de Apple TV, kijken en afspelen na de uitrol, de twee meldingenproeven, en wat er verder open
   bleef. Staat er nog iets tijdelijks op de NAS, dan staat dat daar als eerste.

Maak per onderdeel duidelijk wat geautomatiseerd getest is en wat niet gecontroleerd kon worden. Merge
niets. Schrijf in het Nederlands, kort en in gewone taal.
