# Bundel 2 en 3 zonder jou: afmaken en uitrollen op je echte server

**Voor een ronde waar je niet bij blijft.** De sessie slaat alles over waar ze jou voor nodig heeft en
rolt bundel 2 en daarna bundel 3 uit op je echte server. Je ja daarvoor zit in deze prompt
([besluit van 24 december 2026](../../../DECISIONS.md#dec-xxx-altijd-testflight-en-ronde-zonder-michel)).
Ze werkt verder volgens de prompts van [bundel 2](bundel-2-server-pariteit.md) en
[bundel 3](bundel-3-snelle-meldingen.md); alle voorwaarden daaruit blijven gelden.

Roadmap: C-08, A-26, A-12 (bundel 2) en C-05 (S2.15), A-21 (bundel 3). Zet je Mac aan en ontgrendeld
en plak alles onder de lijn in een nieuwe Claude Code-sessie in je Pleya-map.

Wat je vooraf moet weten:

1. **Je echte server wordt bijgewerkt terwijl je er niet bij bent.** Gaat het mis voordat de database
   is bijgewerkt, dan zet de sessie zelf de vorige versie terug. Gaat het mis daarna, dan stopt ze en
   zet ze niet zelf terug uit de back-up; de server kan dan weg zijn tot jij kijkt.
2. **Een back-up maken en de hersteltest starten** vroeg tot nu toe twee knoppen van jou in Pleya Web.
   De sessie zoekt niet naar je inlog. Kan ze zonder jou geen verse back-up maken of geen hersteltest
   starten, dan rolt ze niet uit en schrijft ze dat op.
3. **Wat open blijft en op jou wacht:** kijken op de Mac tegen de testserver, ondertitels op de Apple
   TV, kijken en afspelen na de uitrol, en de twee proeven met je iPhone voor de meldingen.

---

Je bent de lokale sessie op mijn Mac en werkt zonder mij. Sla elke stap over waar je mij voor nodig
hebt: iets bekijken of afspelen, inloggen, iets op mijn iPhone of Apple TV. Vraag me niets en wacht
nergens op. Schrijf bij elke overgeslagen stap op dat hij open blijft en waarom.

Je rolt bundel 2 en daarna bundel 3 uit op mijn echte server. Mijn ja daarvoor heb je hierbij, voor
deze twee bundels. Waar de opdrachten om mijn ja vragen voor de back-up, de hersteltest, de kopie naar
de testserver of de uitrol, geldt dit als dat ja. Alle andere voorwaarden uit de opdrachten blijven
staan.

Lees eerst het verslag in `docs/qa/2026-12-24-bundel-2.md` op de branch `docs/2026-12-24-bundel-2`
(PR #798), en daarna de opdrachten vanaf `origin/main`:
`docs/plans/2026-12-21-pleya-afmaken/prompts/bundel-2-server-pariteit.md` en
`bundel-3-snelle-meldingen.md` in dezelfde map. Doe niets opnieuw dat in het verslag als getest staat.

## Vaste regels

- Geen private build. Alles gaat via TestFlight; gebruik de skill `pleya-tvbuild` niet en zet niets
  rechtstreeks op een toestel. Maak geen nieuwe TestFlight-build: 473 staat er al.
- Bundel 2 komt van de vaste bron `45867a77ac989d80937e1b1bdefb0dacbc2fee19`. Bundel 3 volgt de bron
  die zijn eigen opdracht voorschrijft.
- Uitrollen op de echte server alleen in deze volgorde, en elke stap moet geslaagd zijn voor de
  volgende begint: geslaagd op de testserver, een verse back-up die je zelf maakt, een geslaagde
  hersteltest van die back-up, de proef met een kopie van die back-up op de testserver, de controles
  vooraf, de uitrol, de controles achteraf. Mislukt een stap, dan rol je niet uit.
- Gaat er iets mis vóór de database van de echte server is bijgewerkt, volg dan de terugweg uit de
  opdracht (de vorige versie terug). Gaat er iets mis daarna, zet dan niet zelf terug uit de back-up.
  Stop, laat de server in de veiligste stand die de opdracht beschrijft, bewaar de back-up en schrijf
  precies op wat er gebeurde.
- Bundel 3 begint pas als bundel 2 op de echte server staat en gezond is. Lukt bundel 2 niet, dan sla
  je bundel 3 over.
- Klopt de instelling van de mediamappen niet, is er te weinig ruimte op de schijf van de omzetmap, of
  halen de controles op de NAS in bundel 3 de marge niet: rol dat onderdeel niet uit, verander en wis
  niets, en schrijf het op.
- De testserver staat in de bestaande private map; dat is goedgekeurd. Verplaats niets. Controleer bij
  elk commando dat iets wist of overschrijft dat het naar de juiste server wijst.
- Geen paden, bibliotheeknamen, titels, adressen of tokens in wat naar de repo gaat. Alleen aantallen
  en uitkomsten.

## Wat je doet, in deze volgorde

1. De stand controleren: testserver schema 42, echte server schema 40, beide gezond. Wijkt het af,
   schrijf op wat je zag en doe alleen wat daar niet van afhangt.
2. De notities van build 473 herstellen op de branch van PR #798. De testtips vragen testers om
   labels, bitrate en grootte te controleren, maar die gegevens komen pas met bundel 2 op de server.
   Laat die tips staan als bundel 2 aan het eind van deze ronde op de echte server draait, en haal ze
   anders weg. Haal de zin "Do not mark anything watched or play a duplicated title just to test
   linking" eruit. Zet erbij dat de Mac met 473 ook alles van 471 en 472 krijgt. Zet daarna de
   TestFlight-tekst van 473 opnieuw voor iOS, tvOS en macOS en lees hem terug. Doe dit als laatste,
   zodat je weet of bundel 2 erop staat.
3. Uitzoeken, alleen lezend op de testserver, waarom geen van de 338 gewone afleveringen een id of
   datum heeft en de volgende poging pas op 28 december staat. Forceer geen nieuwe ronde. Schrijf op
   wat je vond. Is het een fout in bundel 2 zelf die op de echte server gegevens kan beschadigen, rol
   dan niet uit.
4. Meten wat het verslag als niet gemeten noemt en zonder mij kan: wat een beperkte gebruiker te zien
   krijgt, en de producenten. Alleen op de testserver, met de testgebruikers die er al zijn.
5. Bundel 2: de proef met een kopie van de verse back-up op de testserver (stap 5), en daarna de
   uitrol op de echte server (stap 10) met de controles van stap 2a ervoor en erna. Stap 11 is alleen
   kijken op mijn toestellen: die sla je over en blijft open.
6. Bundel 3: de controles op de NAS (stap 2), de testserver (stap 3 tot en met 5), en daarna de echte
   server (stap 6) met een nieuwe verse back-up en hersteltest. De twee proeven met mijn iPhone (stap
   7) sla je over.
7. Het verslag aanvullen op de branch van PR #798 en voor bundel 3 een eigen verslag volgens zijn
   opdracht. Zet bovenaan een lijst "Open, wacht op Michel": kijken op de Mac tegen de testserver,
   ondertitels op de Apple TV, kijken en afspelen na de uitrol, en de twee meldingenproeven.

Maak per onderdeel duidelijk wat geautomatiseerd getest is en wat niet gecontroleerd kon worden. Merge
niets. Schrijf in het Nederlands, kort en in gewone taal.
