# Plan: Pleya Server gelijk met Plex en Jellyfin

Roadmap: C-08. Datum: 22 december 2026. Besluit:
[DEC-XXX (server-pariteit)](../../DECISIONS.md#dec-xxx-server-pariteit).

De volgorde staat in [`docs/ROADMAP.md`](../../ROADMAP.md), de stand per taak in
[`docs/PLEYA-SERVER-MASTERLIST.md`](../../PLEYA-SERVER-MASTERLIST.md) (slice S28). Dit plan houdt
zelf geen status bij.

Drie woorden die terugkomen: een **mapper** is het stukje app dat een antwoord van de server
inleest; een **capability** is de melding van de server dat hij iets kan, waarop de app de
bijbehorende knop of rij toont; **ffprobe** is het programma waarmee de server een videobestand
uitleest.

## Waarom

Een titel op Pleya Server toont in de app minder dan dezelfde titel op Plex of Jellyfin: geen
uitzenddatum, geen castfoto's, geen beoordeling, geen hoofdstukken. De app kan die dingen al tonen;
de server levert ze niet aan. Michel zei daarover op 22 december 2026: "Als we dit soort punten
hebben zorg dan dat we pleya server uitbreiden", en daarna: "Maak totaal plan en begin maar".
Later die dag over ondertitels: "Vergeet ook niet zoals in plex de opensubtitels integratie in
pleya server".

Wat al eerder besloten is en blijft gelden:

- De app-release gaat voor. Dit werk houdt die release niet op.
- Plex gaat niet uit (DEC-216).
- Het toestelbewijs gaat in één grote acceptatieronde aan het eind.
- De Mac krijgt één prompt per bundel.

Een volgorde van de regie, geen besluit van Michel: server- en webwerk uit dit plan wordt pas
gemerged na de lopende Mac-ronde van bundel 1, omdat wat daarin nog niet is uitgerold er eerst in
moet. Michel besloot op 23 december 2026 anders ("Nu mergen"): de server-PR's worden gemerged
zodra review en controles akkoord zijn, zonder op de productie-uitrol van bundel 1 te wachten.
Mergen rolt niets uit; uitrollen blijft in een Mac-ronde gebeuren. In de optie die hij koos stond
ook de controle vooraan in de prompt van bundel 2: staat productie nog op de oude versie, dan eerst
bundel 1 op productie afmaken. Die controle hoort bij zijn keuze; hoe de prompt haar uitvoert is
uitwerking van de regie ([besluit](../../DECISIONS.md#dec-xxx-proeven-vervallen), onder "Volgorde").

## Wat "af" betekent

De inventaris van 22 december telt 24 punten waar Plex of Jellyfin iets levert en Pleya Server
niet. Een punt is af als één van deze twee waar is:

1. De server levert het gegeven, de app toont het bij een titel van Pleya Server op dezelfde plek
   en in dezelfde vorm als bij Plex of Jellyfin, en het bewijs dat hieronder per golf staat is er.
2. Michel heeft met datum besloten dat het punt er niet komt, of later.

Het plan is af als alle 24 punten zo'n uitkomst hebben.

## Regels

1. **Niets raden.** De server stuurt alleen een gegeven waarvoor hij bewijs heeft: een bevestigde
   match bij TMDB, een waarde uit het bestand zelf, of een rij in de eigen database. Is er geen
   bewijs, dan blijft het veld leeg en toont de app niets. Een aflevering krijgt geen nummer of
   datum op basis van alleen een titel die erop lijkt.
2. **Uitbreiden, niet verbouwen.** Past iets in een bestaand onderdeel (de TMDB-koppeling, de
   scanner, de artworkcache, de bestaande schermen van de app), dan komt het daar. Wie denkt dat
   een punt een andere opzet vraagt, stopt en meldt dat.
3. **Eén protocolvenster per golf.** Het contract tussen app en server ligt vast. Per golf komt er
   één voorstel met alleen nieuwe, optionele velden en routes. Een aanvalsgerichte review beslist
   of het venster opengaat, volgens punt 2 van het
   [mandaatbesluit](../../DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden). Verandert een voorstel de
   betekenis van iets bestaands, dan gaat het naar Michel. Het venster staat in de masterlijst
   voordat het contract wijzigt.
4. **Oudere en nieuwere versies blijven samen werken.** Een app die het veld niet kent negeert het.
   Een server die het veld niet stuurt geeft in de app hetzelfde beeld als vandaag.
5. **Security-check per golf.** Voor de bouw begint staat vast of de golf inloggen, rechten, een
   sleutel of wachtwoord, of bestaande migraties raakt. Zo ja, dan is het een security-branch met
   een eigen aanvalsgerichte review van de exacte diff. Bestaande migraties worden nooit gewijzigd;
   er komen alleen nieuwe bij.
6. **De app hergebruikt wat er is.** Per punt: het veld inlezen (de mapper), de bijbehorende
   capability aanzetten als de server meldt dat hij het kan, en het scherm gebruiken dat voor Plex
   en Jellyfin al bestaat. Geen nieuw ontwerp. Elke wijziging wordt voor alle backends bekeken
   (Unified impact).
7. **Werkafspraken van 22 december.** Eerst de open PR's dicht, dan nieuw werk. Melden na de
   review, niet ervoor; tot dan heet werk "gebouwd, nog niet nagekeken".
8. **De productiekosten blijven bij Michel.** Werk dat op zijn NAS blijvend merkbare schijfruimte
   of rekentijd kost wordt eerst aan hem voorgelegd en krijgt een schakelaar die standaard uit
   staat. De afbakening staat onder Grenzen in het
   [besluit](../../DECISIONS.md#dec-xxx-server-pariteit).
9. **Sleutels en accounts zijn van Michel.** Een sleutel voor een dienst van buiten staat als
   beheerinstelling op de server. Nooit in de repository, in een log, in een foutmelding of in een
   antwoord aan de app.

## De 24 punten

Het nummer is dat van de inventaris. "Taak" is de regel in de masterlijst.

| # | Punt | Golf | Taak |
| --- | --- | --- | --- |
| 9 | Uitzenddatum per aflevering, premieredatum | 1 | S28.1 |
| 10 | Eigen TMDB-nummer per aflevering | 1 | S28.1 |
| 13 | HDR en Dolby Vision per versie | 1 | S28.2 |
| 17 | Bestandsgrootte en bitrate | 1 | S28.2 |
| 2 | Beoordeling | 2 | S28.3 |
| 6 | Titellogo | 2 | S28.4 |
| 7 | Castfoto's | 2 | S28.5 |
| 8 | Persoonspagina | 2 | S28.6 |
| 16 | Studio, tagline, originele titel, landen, producenten | 2 | S28.7 |
| 4 | Verwante titels | 2 | S28.8 |
| 21 | IMDb- en TVDB-nummers | 2 (deel mogelijk in 1) | S28.9 |
| 11 | Hoofdstukken | 3 | S28.10 |
| 5 | Plaatjes op de tijdbalk (trickplay) | 3 | S28.11 |
| 14 | Alfabetbalk | 3 | S28.12 |
| 19 | Bladeren per map | 3 | S28.13 |
| 12 | Ondertitels online zoeken (OpenSubtitles) | 4 | S28.15 |
| 18 | Metadata bewerken in de app | 5 | S22.5 en S28.14 |
| 20 | Live bijwerken | 5 | S21.1 tot S21.4 |
| 23 | Tweede serveradres | 5 | S27.1 |
| 1 | Intro en aftiteling overslaan | wacht op Michel | geen |
| 3 | Trailers en extra's | wacht op Michel | geen |
| 15 | Live tv en opnemen | wacht op Michel | geen |
| 22 | Slimme lijsten | wacht op Michel | geen |
| 24 | Discord-status | wacht op Michel | geen |

## Golf 1: gegevens per aflevering en per bestand

- **Wat:** punten 9, 10, 13 en 17. De branch `claude/server-afleveringsgegevens` bouwt het eigen
  TMDB-nummer en de uitzenddatum per aflevering en de bestandsgrootte per versie. Blijft het klein,
  dan ook HDR en Dolby Vision, de bitrate en de premieredatum uit het nfo-bestand. Aan de app-kant
  loopt `claude/aflevering-afdruk`: afleveringen koppelen op speelduur en grootte (roadmap A-26).
- **Bron:** TMDB voor nummer en datum, alleen onder een bevestigde serie. Het bestand zelf voor
  grootte, bitrate en HDR; de server leest die waarden bij het scannen al en stuurt ze nog niet mee.
- **Venster:** ja, één voorstel vanuit de branch. Let op: het contract zegt nu dat alleen films en
  series een providernummer dragen. De review beoordeelt of een nummer op een aflevering zuiver een
  toevoeging is; zo niet, dan gaat het voorstel naar Michel.
- **App:** de mapper leest datum, grootte, bitrate en HDR in. De afleveringskaart, het sorteren op
  datum, het bestandsinfoscherm en het HDR-label bestaan al. Het afleveringsnummer voedt de
  gedeelde koppeling tussen servers; dat is gedeelde logica en krijgt de volle review.
- **Security:** geen inlog of rechten. Alleen nieuwe kolommen in een nieuwe migratie.
- **Bewijs:** servertests op de testdatabase (`pleya_server/scripts/test-db.sh`),
  `scripts/check_protocol.sh`, mappertests met een negatieve controle per veld, en een test met een
  server die de velden niet stuurt.
- **Mac-prompt:** uitrollen naar de testinstance, één serie opnieuw laten ophalen, en controleren
  dat datum, grootte en HDR-label in de app staan. Productie volgt de gewone regel (testronde,
  verse back-up).

## Golf 2: metadata uit TMDB

- **Wat:** punt 2 beoordeling, 6 titellogo, 7 castfoto's, 8 persoonsnummer en persoonspagina,
  16 studio, tagline, originele titel, landen en producenten, 4 verwante titels, en de rest van 21.
- **Bron:** TMDB, via de bestaande koppeling en alleen voor een bevestigde match. Twee grenzen:
  - TMDB heeft één publiekscijfer en geen cijfer van critici. De server stuurt dat ene cijfer met
    TMDB als bron. Een criticicijfer komt er niet zolang er geen bron voor is.
  - Verwante titels zijn alleen titels uit de eigen bibliotheek waarvan het TMDB-nummer bewezen
    gelijk is aan een titel op de lijst van TMDB. De matrix noemt eigen genres en personen als
    alternatief; het venstervoorstel kiest één van de twee en legt uit waarom.
- **Venster:** ja, één voor de hele golf: optionele velden op een titel en een persoon, een
  afbeeldingssoort voor logo en portret, en een leesroute voor de titels van één persoon.
  Producenten vragen een nieuwe rol naast acteur, regisseur en schrijver; het contract staat een
  nieuwe rol toe, en het voorstel noemt hem uitdrukkelijk.
- **App:** mapper per veld; de capability voor verwante titels aan als de server haar meldt, en
  een persoonsnummer op elke naam zodat doorklikken werkt. Beoordelingschip, logo op het
  detailscherm, castrij met foto's, persoonspagina, de regels voor studio en land en de rij
  "meer zoals dit" bestaan al. Het lenen van castfoto's
  van een andere server blijft als terugval voor een oudere server.
- **Security:** de persoonspagina en verwante titels tonen alleen titels uit bibliotheken waar de
  gebruiker bij mag. Dat raakt rechten, dus deze golf is een security-branch met een eigen review.
  Afbeeldingen lopen via de bestaande artworkcache met de vaste TMDB-adressen.
- **Volgorde binnen de golf:** eerst de velden die alleen meelezen (2, 6, 16, 21), dan personen
  (7, 8), als laatste verwante titels.
- **Bewijs:** als golf 1, plus een rechtentest per nieuwe leesroute (een gebruiker zonder toegang
  ziet de titel niet) en Pleya Verify met schermbeelden van het detailscherm en de persoonspagina
  op een titel van Pleya Server.
- **Mac-prompt:** testinstance bijwerken, metadata van een film en een serie verversen, en de zes
  onderdelen op het detailscherm nalopen naast dezelfde titel op Plex.

Dit haalt het castfoto-venster naar voren. De besluitenlijst van 21 december (punt 8) zette dat
na de app-release, op aanbeveling van de regie. De regie herzag die aanbeveling onder punt 4 van
het mandaatbesluit, en Michel bevestigde dat op 22 december 2026 ("Akkoord"). De avatar uit
hetzelfde punt blijft waar hij stond.

## Golf 3: uit het bestand en de bibliotheek

- **Wat:** punt 11 hoofdstukken, 5 trickplay, 14 alfabetbalk, 19 bladeren per map.
- **Bron:**
  - Hoofdstukken: het bestand zelf, gelezen met ffprobe bij het scannen. Geen hoofdstukken in het
    bestand betekent geen lijst.
  - Trickplay: plaatjes die de server zelf uit het bestand maakt en bewaart.
  - Alfabetbalk: een telling per beginletter uit de database.
  - Mappen: de mappen die de scanner al kent, als pad binnen de bibliotheek.
- **Venster:** ja, één voor de hele golf.
- **App:** `chapters` vullen in de mapper; de capabilities voor de alfabetbalk, trickplay en
  mapweergave aan als de server ze meldt. De hoofdstukkenlijst, het plaatje boven de tijdbalk, de
  lettersprong op tv en tablet en de mapweergave bestaan al.
- **Security:** mappen tonen alleen wat binnen een bibliotheek valt waar de gebruiker bij mag, en
  nooit een pad van de server zelf. De telling per letter telt alleen wat de gebruiker mag zien.
  Trickplay-plaatjes volgen dezelfde toegangscontrole als de film; de review kijkt ook naar de
  schakelaar (alleen beheerder), naar een grens op schijfruimte en naar een kapot of kwaadaardig
  bestand. De hele golf raakt rechten en is een security-branch met een eigen aanvalsgerichte
  review; alleen hoofdstukken mogen als gewone branch vooruit.
- **Trickplay kost ruimte.** De matrix hield dit punt als productkeuze aan (B6) omdat het
  schijfruimte en scantijd op de NAS kost. Michel zei op 22 december 2026 "Akkoord" op het
  voorstel met het advies ja en een schakelaar die standaard uit staat. De regie leest dat als zijn
  ja (aan hem teruggemeld) en bouwt de schakelaar per bibliotheek.
  De Mac-prompt meet op de testinstance hoeveel ruimte en tijd het kost; aanzetten op de echte
  server doet hij zelf.
- **Bewijs:** als golf 1, plus een scan van een testbestand met en zonder hoofdstukken, een test
  dat een letter naar de juiste plek springt in een bibliotheek groter dan één pagina, en Pleya
  Verify met schermbeelden van speler, alfabetbalk en mapweergave.
- **Mac-prompt:** testinstance bijwerken, een bibliotheek opnieuw scannen, de vier onderdelen
  nalopen op Apple TV en iPad, en de gemeten ruimte en scantijd van trickplay noteren.

## Golf 4: ondertitels zoeken via OpenSubtitles

Michel besloot op 22 december dat dit erbij hoort, zoals bij Plex. Het is een eigen kleine golf,
omdat het een eigen venster, een beheerinstelling en een sleutel van buiten vraagt.

- **Wat:** punt 12. In de speler zoekt de gebruiker een ondertitel bij de titel die hij kijkt en
  kiest er één; de server haalt hem op en biedt hem aan als gewoon ondertitelspoor.
- **Bron:** OpenSubtitles. De server zoekt en haalt op; de app praat nooit zelf met die dienst.
  Zoeken gaat op het bewezen nummer van de titel (en seizoen en aflevering), niet op een titel die
  erop lijkt. Heeft een titel geen bevestigde match, dan zegt de app dat er niet gezocht kan worden.
- **Sleutel:** een OpenSubtitles-account of -sleutel van Michel, in te voeren in het beheer van de
  server (regel 9). Zonder sleutel meldt de server dat de functie uit staat en toont de app de
  knop niet. Dat Michel de sleutel invoert staat in
  [`VOOR-MICHEL.md`](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md).
- **Limiet:** OpenSubtitles staat per account een beperkt aantal downloads per dag toe. De server
  telt mee, bewaart een opgehaalde ondertitel zodat dezelfde niet twee keer telt, en zegt het
  eerlijk als de limiet op is.
- **Wie mag zoeken:** alleen de beheerder, zoals bij Plex en zoals de app het nu doet
  (`track_controls.dart`, vanaf regel 213: een opgehaalde ondertitel komt bij de titel voor
  iedereen). Michel bevestigde dat op 22 december 2026 ("Akkoord"). Een ruimere variant (elk
  profiel, binnen een daglimiet per profiel) is een keuze voor later; daar heeft hij niets over
  gezegd en ze staat met een advies in
  [`VOOR-MICHEL.md`](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md).
- **Venster:** ja, een eigen venster: een zoekroute, een ophaalroute, een capability en de
  beheerinstelling.
- **App:** de capability voor ondertitels zoeken aan als de server haar meldt
  (`lib/services/pleya_server_capabilities.dart`, regel 101 en 102). Het zoekscherm van Plex in de
  speler bestaat al (`lib/widgets/video_controls/parts/track_controls.dart`, vanaf regel 213).
- **Security:** dit raakt rechten en een credential, dus een security-branch met een eigen
  aanvalsgerichte review. De review kijkt in elk geval naar: wie mag zoeken en ophalen, of de
  limiet te omzeilen is, hoe de sleutel wordt opgeslagen, of hij in een log, een back-up of de
  diagnostiek-export meekomt, of de server alleen het vaste adres van
  OpenSubtitles aanroept, en hoe een opgehaald bestand van buiten wordt begrensd en gecontroleerd
  voordat het wordt bewaard.
- **Bewijs:** servertests tegen een nagebootste dienst (geen echte sleutel in tests of CI), een
  rechtentest per route, een test dat de limiet houdt en dat de sleutel in geen log of antwoord
  staat, mappertests met een negatieve controle, en Pleya Verify met schermbeelden van het
  zoekscherm op een titel van Pleya Server.
- **Mac-prompt:** testinstance bijwerken, Michel voert zijn sleutel in het beheer in, één
  ondertitel zoeken en ophalen op Apple TV en iPhone, en controleren dat het log de sleutel niet
  bevat.

## Golf 5: taken die al bestaan

Deze punten hebben al een regel en een eigen plan. Dit plan voegt alleen samen en verandert hun
volgorde niet.

- **Punt 20, live bijwerken:** S21.1 tot S21.4 (realtime), met het eigen venster dat in de
  masterlijst genoemd staat. Aanmelden op de verbinding raakt inloggen: security-branch.
- **Punt 23, tweede serveradres:** S27.1, LAN first (roadmap C-07), volgens
  [het LAN first-plan](../2026-11-12-lan-first/PLAN.md). Wacht op de besluiten en metingen die
  daar staan.
- **Punt 18, metadata bewerken in de app:** de serverkant is S22.5. Nieuw is S28.14: het bestaande
  bewerkscherm van de app laten werken op Pleya Server. Dat mag alleen een beheerder; de server
  controleert dat, de app verbergt de knop alleen. Dit raakt rechten: security-branch met een
  eigen review, met een test dat een niet-beheerder door de server wordt geweigerd.
- **Mac-prompt:** per taak volgens het eigen plan.

## Wacht op Michel

Vijf punten uit de inventaris zijn een productkeuze. Ze staan met een advies in
[`VOOR-MICHEL.md`](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md) en krijgen pas een taak na zijn
antwoord.

| # | Punt | Advies |
| --- | --- | --- |
| 1 | Intro en aftiteling overslaan | Ja, als eigen pakket na de hoofdstukken (golf 3). Eerst de hoofdstuknamen uit het bestand benutten. |
| 3 | Trailers en extra's | Ja, uit lokale extras-mappen. |
| 15 | Live tv en opnemen | Buiten de eerste versie. |
| 22 | Slimme lijsten | Later. |
| 24 | Discord-status | Nee. |

Daarnaast staat er voor later één keuze bij golf 4 (ondertitels zoeken ruimer dan alleen de
beheerder), en voert hij voor die golf zijn OpenSubtitles-sleutel in.

## Wat de controle van de inventaris opleverde

Elk bewijs is nagelezen op `origin/main` (`6dcbca25f`). De regelnummers klopten op vier plekken na:

- **Punt 2:** "critici en publiek" is te ruim. TMDB levert één publiekscijfer. Het punt is
  daartoe beperkt.
- **Punt 5:** de inventaris noemde geen productkeuze; de matrix heeft er wel een (B6). Zie golf 3.
- **Punt 17:** de regels in `lib/services/pleya_server_client/parts/playback.dart` zijn 296 en
  298, niet 295 tot 297.
- **Punt 22:** het bewijs voor "geneste collecties" gaat over Emby in de app, niet over Pleya
  Server. Dat deel is geschrapt; over blijven de slimme lijsten.

Twee punten zijn geen ontbrekend gegeven van de server en staan er toch in, omdat Michel ze dan
op één plek ziet: het tweede serveradres (punt 23) is in de matrix bewust anders opgelost, en de
Discord-status (punt 24) is werk in de app.

## Volgorde en stromen

- Dit is werk van de server/web-stroom. Golf 1 loopt naast het C-05-werk; dat is voor de duur
  van golf 1 een afwijking van één implementatie per stroom, zie
  [de roadmap](../../ROADMAP.md#c-08-pariteit-met-plex-en-jellyfin). Het is een uitvoeringskeuze van
  de regie bij Michels "begin maar". Raken beide hetzelfde bestand, dan gaat het C-05-werk voor.
- Vanaf golf 2 geldt de limiet weer volledig: een golf begint pas als die stroom geen
  implementatie heeft lopen en geen PR die op een review of fixronde wacht.
- Het app-deel van een golf is klein en zit in de bestanden van de Pleya Server-koppeling. Het
  volgt op de server-PR. Raakt het een bestand waar de app-stroom in werkt, dan wacht het.
- Geen golf is een voorwaarde voor de app-release. De app-wijzigingen rijden mee in een gewone
  TestFlight-bundel; de toestelcontrole gaat mee in de grote acceptatieronde.

## Verificatie van dit plan zelf

Alleen documentatie: `scripts/masterlist_counts.sh --check`, `scripts/check_authority_merge.sh`,
een linkcontrole van de gewijzigde bestanden en een onafhankelijke review.

## Wat dit plan niet weet

- Hoe groot elke golf is. De indeling is een inschatting uit de broncode.
- Wat de productieserver nu aan heeft staan; dat is niet gemeten.
- Of TMDB alle velden van golf 2 voor elke titel heeft. Wat ontbreekt blijft leeg.
- Hoeveel ruimte trickplay op de NAS kost. Dat meet golf 3.
