# Venstervoorstel: de grens telt toestellen die kijken, en een plaats komt vanzelf vrij

Roadmap: C-05. Register: regel S14.8 in [de masterlijst](PLEYA-SERVER-MASTERLIST.md); S14.7 is de
voorganger en sluit los hiervan.
Besluit: [DEC-238 (streamsessie per toestel)](DECISIONS.md#dec-xxx-streamsessie-teruggeven-en-vervangen),
vult [DEC-051](DECISIONS.md) aan.

**Status: akkoord, vijfde versie. Het venster is open sinds 27 december 2026.** De eerste, de derde
en de vierde versie zijn aanvalsgericht gereviewd en niet akkoord bevonden; de vijfde is akkoord
zonder kritieke of belangrijke punten. Deze versie volgt het plan dat Michel op 27 december 2026
vroeg na een vergelijking met Jellyfin, Emby en Plex. Dit document wijzigt
`docs/pleya-protocol/v1/openapi.yaml` niet en bevat geen code; de bouw doet dat, binnen de scope
van het venster in de masterlijst, en krijgt een eigen aanvalsgerichte review. Die review is op 27 december
2026 gedaan en akkoord, voor server, contract en Pleya Web en voor de app; alles is gemerged (PR #894, #897 en
#898) en niet uitgerold.

**Grondslag en voorwaarde.** Het voorstel verandert de betekenis van een bestaande route en van een
bestaande instelling. Dat valt buiten punt 2 van het
[mandaatbesluit](DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden): zo'n venster blijft van Michel.
Het venster gaat pas open na twee dingen: een uitdrukkelijk ja van Michel op de vijf punten in
hoofdstuk 18, en een akkoorde aanvalsgerichte review. **Michel heeft op 27 december 2026 ja gezegd
op die vijf punten** (hoofdstuk 18), **en de review is akkoord. Het venster is dus open, op grond
van Michels ja.** De nieuwe route en de vlag voegen op
zichzelf alleen toe, maar de ene vlag zegt ook dat de nieuwe telling geldt, dus alles gaat als één
venster open; het staat in de masterlijst. Geen NAS-uitrol of release door dit
document.

**Verhouding tot een ouder voorstel.** Het
[voorstel voor beheerde streamsessies](pleya-server-managed-stream-session-proposal.md) beschrijft
ook een route om een streamsessie te beëindigen. Voor beëindigen en voor de grens geldt dit document;
zie hoofdstuk 13.

## 1. Aanleiding

Gemeld op 27 december 2026: op een server waar `max_stream_sessions` op 1 staat, start de volgende
aflevering wel, maar het beeld valt na ongeveer een kwartier weg.

Wat er gebeurt, gelezen in de code:

1. De app opent per versie een streamsessie en houdt die na het afspelen vast
   (`lib/services/pleya_server_client/parts/stream_session.dart`). Het protocol kent geen route
   waarmee een client zijn sessie beëindigt; een sessie vervalt alleen door de TTL (standaard 30
   minuten).
2. Bij de volgende aflevering vraagt de app een sessie voor de nieuwe versie terwijl die van de
   vorige nog telt. Op de grens antwoordt de server met `429 session.stream_session_limit`
   (DEC-051).
3. De app valt bij elke mislukte sessie terug op het accesstoken in de header. De speler krijgt zijn
   headers één keer, bij het openen. Het accesstoken leeft een kwartier, dus een herverbinding of
   een zoekactie daarna krijgt `401`.

Met de standaardgrens van acht gebeurt hetzelfde bij de negende titel binnen een half uur op één
toestel. Pleya Web heeft dezelfde oorzaak: het bewaart per versie een sessie-id in de opslag van het
tabblad, zonder weg om hem terug te geven (`pleya_web/src/lib/player/streamSessionCache.ts`). Een
gedupliceerd tabblad neemt die opslag mee en deelt dan dezelfde sessie.

## 2. Hoe anderen het doen

Samenvatting van het onderzoek van de regie van 27 december 2026; de bronnen zijn daar genoemd en
hier niet opnieuw nagelopen.

- **Jellyfin** weigert afspelen nooit op een grens. De speler gebruikt het token van het toestel en
  de volgende aflevering vraagt niets nieuws. `MaxActiveSessions` telt aanmeldingen en alleen bij het
  inloggen (`SessionManager.AuthenticateNewSessionInternal`). Afspelen dat niets meer van zich laat
  horen wordt na vijf minuten opgeruimd (`CheckForIdlePlayback`).
- **Plex** heeft geen grens per gebruiker, en het token is niet aan een bestand gebonden.
- **Emby** telt streams per gebruiker bij het starten en heeft bij grens 1 precies de fout uit
  hoofdstuk 1 (forumonderwerp 148643, niet opgelost). Soms faalt het stil (onderwerp 128457), en
  streams die blijven hangen tellen door.

Wat hieruit volgt: tel wie er kijkt en niet hoeveel sleutels er zijn, tel alleen bij het starten, en
laat een plaats vanzelf vrijkomen wanneer een speler stil valt.

Wat we niet overnemen: een token dat lang leeft en in het adres van de video staat, een
streamadres zonder controle (Jellyfin, issue 5415), en intrekken dat een lopende stream niet raakt.
In Pleya blijft de sleutel kort, smal en buiten het adres, en intrekken stopt een lopende stream
binnen twee seconden (DEC-120).

## 3. Waarom er een sleutel per bestand is

Voor Michel, in gewone taal.

- **Tijdens het afspelen is geen nieuwe sleutel nodig.** Eén sleutel dekt de hele film of aflevering,
  zolang de speler hem gebruikt. Een nieuwe is alleen nodig wanneer er een ander bestand begint.
- **Een sleutel opent één bestand.** Het adres van de video bevat een deel ervan, en op een
  thuisnetwerk zonder versleuteling reist de rest leesbaar mee. Lekt hij, dan opent hij alleen dat
  ene bestand en verloopt hij vanzelf. Bij Plex en Jellyfin opent zo'n gelekt token alles.
- **Wat er misging** is niet dat er een sleutel per bestand is, maar dat de server sleutels telde in
  plaats van toestellen. De sleutel van de vorige aflevering hield de plaats bezet.
- **Wat er verandert:** de sleutel per bestand blijft. De grens telt voortaan toestellen die kijken.
  Een toestel dat al met een sleutel kijkt, krijgt de sleutel voor de volgende aflevering altijd.

## 4. Kan het binnen het bestaande contract?

Nee. `openapi.yaml` legt bij `createStreamSession` vast dat de grens actieve sessies per subject
telt en dat een levende stream niet wordt beëindigd om plaats te maken. Teruggeven kan niet zonder
route. Alleen de app aanpassen (bij `429` een melding in plaats van het accesstoken) maakt het erger:
op een server met grens 1 is dan een half uur lang geen volgende aflevering te starten.

## 5. Het model

### 5.1 Begrippen

- **Sleutel:** een streamsessie, zoals nu: gebonden aan één subject en één versie, met een eigen
  cookie.
- **Toestel:** een login-sessie (hoofdstuk 17 van de specificatie, de `sid` van het accesstoken). Een
  andere login-sessie van hetzelfde subject met hetzelfde, niet-lege `device_id` is hetzelfde
  toestel. Zo telt een toestel dat opnieuw inlogt niet dubbel. Alle tabbladen van één browser delen
  één login-sessie en zijn dus één toestel.
- **Gebruik** van een sleutel is: het aanmaken ervan, het begin van een aanvraag, het einde van een
  aanvraag, en elk blok dat de server in een lopend antwoord verstuurt. Een verbinding die open
  staat maar waar niets over gaat (een speler op pauze met een volle buffer) is geen gebruik.
- **In gebruik:** de sleutel is korter dan drie minuten geleden gebruikt. Anders is hij **in rust**.
- **Een toestel kijkt** als het minstens één sleutel in gebruik heeft. Dan houdt het een **plaats**.
  Een toestel houdt nooit meer dan één plaats, met hoeveel sleutels ook.

**Wat de grens wel en niet telt.** De grens telt toestellen die een streamsessie gebruiken. Wie op
een andere manier bytes ophaalt telt niet mee, en dat is vandaag ook zo: een externe speler met een
streamtoken, een oudere app die na een weigering op het accesstoken speelt, en een oudere webversie
die een omgezette film met het accesstoken afspeelt. De nieuwe app en de nieuwe Pleya Web houden bij
elke manier van afspelen een sleutel vast (hoofdstuk 8 en 9.2), zodat ze altijd meetellen en bij
een wissel van kwaliteit al een plaats hebben. De grens is daarmee een huisregel voor de eigen
clients en geen slot op de bytes; wat iemand mag ophalen bepalen de rechten op de bibliotheek.

### 5.2 De grens

`max_stream_sessions` (1 tot 32, standaard 8) is voortaan het aantal toestellen van één gebruiker
dat tegelijk kijkt. De naam van de instelling blijft; hernoemen mag binnen v1 niet.

Daarnaast geldt een vaste grens van acht sleutels per toestel. Die bestaat om de reden die DEC-051
voor de oude grens gaf: een browser begrenst het aantal cookies per domein, en cookies horen bij één
browser.

### 5.3 Hartslag, rusttijd en pauze

- **Hartslag: een nieuwe client gebruikt een sleutel die hij vasthoudt elke 30 seconden** met een
  lichte aanvraag. De app doet dat nu elke twee minuten met een `HEAD`; dat wordt 30 seconden tegen
  een server met de vlag.
- **Rusttijd: drie minuten.** Een vaste waarde in het contract, geen instelling.
- **Pauzetijd: tien minuten** (gekozen door Michel op 27 december 2026, zie hoofdstuk 18). Zo lang
  mag een film op pauze zijn plaats bezet houden. De client stopt de hartslag daarom na zeven
  minuten onafgebroken pauze: de sleutel blijft bestaan, en drie minuten later, tien minuten na het
  begin van de pauze, is het toestel in rust. Hervat de gebruiker, dan begint de hartslag weer; is
  de sleutel intussen weg, dan herstelt de speler zichzelf (hoofdstuk 8). Een vergeten pauze houdt
  een plaats dus hooguit tien minuten bezet. De zeven minuten zijn gedrag van de client en staan
  niet in het contract.

Waarom drie minuten rust en niet de 90 seconden uit het plan:

- Een oudere app houdt zijn hartslag van twee minuten. Met 90 seconden zou zo'n app tussen elke twee
  beurten in rust lijken en zijn plaats kunnen verliezen. Dan klopt "een oudere app werkt op een
  nieuwe server" niet meer. Drie minuten is de kortste ronde waarde boven die twee minuten.
- Een browser vertraagt de klok van een tabblad op de achtergrond tot ongeveer één keer per minuut.
  Drie minuten laat dan nog twee gemiste beurten toe; 90 seconden geen enkele.
- Een nieuwe client mag vijf beurten achter elkaar missen, bijvoorbeeld bij een korte storing van
  het netwerk, zonder zijn plaats te verliezen.

Waarom niet de vijf minuten van Jellyfin: een toestel dat uitvalt zonder zijn sleutel terug te geven
houdt bij een volle grens een ander toestel dan vijf minuten tegen. Drie minuten is de kortste
wachttijd die oudere apps heel laat. De kleinste TTL die een beheerder kan instellen is vijf minuten,
dus de rusttijd is altijd korter dan de TTL.

Wat dit betekent voor wie even niet kijkt:

- **Op pauze, speler in beeld:** de plaats blijft tien minuten (zeven minuten hartslag en drie
  minuten rusttijd).
- **Telefoon naar de achtergrond, of een tv die in slaap valt:** het systeem zet de app stil en de
  hartslag stopt. Na drie minuten is het toestel in rust. Speelt de telefoon op de achtergrond door
  (geluid, beeld in beeld), dan gaan er bytes over de lijn of loopt de hartslag, en blijft de plaats.
- **Een tabblad van Pleya Web op de achtergrond:** de browser vertraagt de hartslag tot ongeveer één
  keer per minuut; zet hij het tabblad helemaal stil, dan is het na drie minuten in rust.
- **Een oudere app op pauze** houdt zijn hartslag van twee minuten zonder einde, zoals nu. Daar
  bestaat de pauzetijd niet tot de app is bijgewerkt.
- In al deze gevallen gebeurt er pas iets als een ander toestel op een volle grens wil starten. Wie
  daarna terugkomt, krijgt vanzelf een nieuwe sleutel als er plaats is.

### 5.4 Wat `POST /auth/stream-session` doet

In één transactie:

1. Vergrendel de rij van de gebruiker (`FOR NO KEY UPDATE`, zodat het invoegen van de nieuwe sleutel
   er niet op wacht). Twee gelijktijdige aanvragen van hetzelfde subject tellen daardoor na elkaar.
   **De transactie wacht daarna nooit op een rij van een streamsessie.** Dat betekent twee
   verschillende dingen:
   - **Tellen leest altijd alle rijen.** De telling in stap 3 tot en met 6 is een gewone leesvraag
     zonder vergrendeling. Ze slaat geen rij over en wacht nergens op, ook niet op een rij die een
     ander op dat moment vergrendeld houdt, bijvoorbeeld door een verlenging. Een toestel dat kijkt
     wordt dus altijd geteld.
   - **Alleen opruimen en beëindigen slaan een vergrendelde rij over.** Een overgeslagen rij is
     niet opgeruimd en niet beëindigd, en de server rekent hem ook niet als zodanig. Wat stap 5 en
     stap 6 dan doen, staat daar.

   Het intrekken van een login-sessie pakt zijn streamsessies zonder de gebruiker te vergrendelen;
   doordat deze transactie niet op die rijen wacht, kunnen de twee elkaar niet klemzetten en wordt
   het intrekken nooit afgebroken. Breekt de database deze transactie toch af, dan herhaalt de
   server haar.
2. Ruim op: verlopen sleutels, ingetrokken sleutels, sleutels waarvan de login-sessie is ingetrokken,
   en sleutels zonder login-sessie (rijen van vóór migratie 0007, die al lang verlopen zijn). De
   telling hangt niet van het opruimen af: ze telt zulke rijen zelf niet mee, ook als het opruimen
   er één heeft overgeslagen.
3. **Kijkt het toestel van de aanvraag al** (5.1), dan is er geen toets op de grens. De volgende
   aflevering en een wissel van kwaliteit of audio stuiten daardoor nooit op de grens, ook niet
   nadat een beheerder de grens heeft verlaagd.
4. **Kijkt het nog niet**, tel dan de andere toestellen van dit subject die kijken. Een sleutel die
   net is aangemaakt en nog niets heeft opgehaald telt mee: aanmaken is gebruik. Is het aantal gelijk
   aan of groter dan de grens: `429 session.stream_session_limit`. De transactie wordt
   teruggedraaid en er is niets beëindigd. `details.active` is dat aantal, uit deze telling en niet
   uit een tweede erbuiten; `details.limit` is de grens.
5. **Rustende toestellen maken plaats.** Een ander toestel dat niet kijkt maar nog sleutels heeft,
   zou zonder nieuwe toets kunnen hervatten. Zou het aantal toestellen met sleutels daardoor boven
   de grens uitkomen, dan beëindigt de server alle sleutels van zoveel rustende toestellen als nodig,
   het langst rustende eerst. Niet meer dan nodig. De schrijfactie toetst de rust opnieuw op het
   moment van schrijven, op `last_used_at` in de rij zelf. **Een toestel is pas vrijgemaakt als al
   zijn sleutels beëindigd zijn.** Lukt dat niet volledig, omdat een rij vergrendeld was en is
   overgeslagen of omdat het toestel intussen weer blijkt te kijken, dan draait de server de hele
   transactie terug, zodat er niets beëindigd is, en doet hij haar één keer opnieuw vanaf stap 1.
   Lukt het dan weer niet, dan antwoordt hij `429`; `details.active` telt dan ook het toestel mee
   dat hij niet kon vrijmaken, want dat houdt zijn plaats nog. Er zijn dus nooit meer toestellen
   met sleutels dan de grens omdat een rij is overgeslagen.
6. **Hooguit acht sleutels per toestel.** Heeft het toestel van de aanvraag er al acht, dan beëindigt
   de server er één van datzelfde toestel. Is de gekozen sleutel vergrendeld, dan neemt hij een
   andere van hetzelfde toestel; zijn ze dat alle acht, dan geldt dezelfde ene herhaling en daarna
   `429`.
7. Maak de nieuwe sleutel.

**Een aanvraag op de bron: eerst controleren, dan vastleggen.** Elke aanvraag met een sleutel, ook
de hartslag, loopt in deze volgorde:

1. **Controleren.** De server controleert de sleutel zoals nu: de cookie met het geheim, de versie,
   niet verlopen, niet ingetrokken. Klopt er iets niet, dan antwoordt hij `401` en heeft hij niets
   vastgelegd of veranderd, niet in de database en niet in het geheugen.
2. **Vastleggen.** Pas daarna legt hij het gebruik vast. In het geheugen staan alleen sleutels die
   zo gecontroleerd zijn, en een sleutel die weg is verdwijnt eruit.
3. **Verlengen beslist.** De verlenging schrijft `last_used_at` en de nieuwe vervaltijd met de
   voorwaarde dat de sleutel niet is ingetrokken (`WHERE revoked_at IS NULL`). Raakt ze geen rij,
   dan is de sleutel intussen beëindigd en antwoordt de server `401`; het vastgelegde gebruik gaat
   dan weer weg. De verlenging en het beëindigen in stap 5 schrijven dezelfde rij, dus de database
   zet ze achter elkaar: komt de verlenging eerst, dan ziet de hertoets op rust haar en blijft de
   sleutel; komt het beëindigen eerst, dan krijgt het toestel `401` en herstelt het zichzelf
   (hoofdstuk 8). Een toestel dat net weer begint wordt zo gezien zonder dat een aanvraag zonder
   geldige sleutel iets kan vastleggen.

Harde grenzen, die het contract belooft:

- geen sleutel van een ander subject wordt ooit beëindigd;
- geen sleutel van een ander toestel dat kijkt wordt beëindigd om plaats te maken;
- van een ander toestel in rust alleen wat nodig is om onder de grens te blijven;
- bij `429` is er niets beëindigd;
- een toestel dat met een sleutel kijkt wordt niet geweigerd voor een volgende sleutel.

Tellen gebeurt alleen bij het starten. Een film die loopt op een client die de hartslag volgt, stopt
niet door de grens. Drie randen blijven, en ze staan in hoofdstuk 16: een oudere client zonder of
met een trage hartslag, het ogenblik precies op drie minuten, en een speler die niet via een sleutel
kijkt (5.1).

### 5.5 Voorkeur, geen belofte

Welke sleutel van het eigen toestel in stap 6 weggaat, is aan de server. Hij probeert de sleutel te
sparen waar naar gekeken wordt: de langst ongebruikte gaat eerst, en aanmaken telt als gebruik,
zodat een verse sleutel van een ander tabblad niet vooraan staat. Het contract belooft die volgorde
niet. De tests van de bouw leggen haar wel vast.

Wat de server bijhoudt: per gecontroleerde sleutel in het geheugen het moment van het laatste
gebruik (begin, einde, verstuurd blok), naast `created_at` en `last_used_at` in de database. Een
sleutel die verlopen, beëindigd of opgeruimd is verdwijnt uit het geheugen, dus het geheugen groeit
niet verder dan het aantal levende sleutels. Het streampad
raadpleegt per blok al het intrekkingsregister; het moment vastleggen komt daarbij en kost geen
databaseronde. Dat past bij de keuze voor één instantie (DEC-120). Na een herstart is het geheugen
leeg en gelden `last_used_at` en `created_at`; een antwoord dat toen liep is door de herstart toch
al afgebroken.

### 5.6 Toets aan de zes regels

Nieuw: één route en één optioneel antwoordveld in `capabilities` (regel 1). Niets hernoemd of
verwijderd (regel 2), geen aanvraagveld (regels 4 en 5), geen enumwaarde en geen foutcode (regel 6).
Wat verandert is de betekenis van bestaande dingen, in de geest van regel 3: wat
`POST /auth/stream-session` op de grens doet, wat `max_stream_sessions` telt, en wat
`details.active` telt (andere toestellen die kijken in plaats van sleutels). Geen migratie:
`stream_sessions` heeft `revoked_at`, `session_id` en `last_used_at` al, en `sessions` heeft
`device_id`.

## 6. De eigen sleutel teruggeven

### 6.1 De route

`DELETE /pleya/v1/auth/stream-session/{stream_session_id}`, operationId `endStreamSession`.

- Klasse `authenticated`, met het accesstoken in de header, net als `createStreamSession`. Geen body.
  De cookie van de sleutel is niet nodig en reist ook niet mee (zijn pad is `/pleya/v1/stream/`).
  Een cookie alleen is dus nooit genoeg om deze route te gebruiken.
- Alleen aanwezig wanneer `capabilities.stream_session_end` waar is.
- De server beëindigt de sleutel alleen als alle drie waar zijn: hij bestaat en is nog actief, hij
  hoort bij het subject van het accesstoken, en hij is geopend vanuit dezelfde login-sessie als deze
  aanvraag. Hier telt alleen de login-sessie zelf, niet een andere met hetzelfde `device_id`.
- **Het antwoord is altijd `204`**, zonder body, voor elke geauthenticeerde aanvraag: beëindigd,
  bestond niet, al verlopen, van een ander subject, van een andere login-sessie, of een ongeldige
  id. Zonder geldig accesstoken `401`.
- Waarom dat niets verraadt: een vreemde sleutel en een die niet bestaat volgen exact hetzelfde pad,
  één schrijfactie die niets raakt. Alleen een eigen, actieve sleutel wordt echt geschreven, en dat
  die bestond wist de aanvrager al.
- **De bouw gebruikt hiervoor een nieuwe opslagfunctie met de drie voorwaarden in de schrijfactie
  zelf.** De bestaande `RevokeStreamSession` filtert alleen op id en mag niet ongewijzigd achter
  deze route komen.
- Het antwoord wist de cookie bij elke geldige id, ongeacht of er iets beëindigd is:
  `Set-Cookie: pleya_ss_<stream_session_id>=; Max-Age=0; Path=/pleya/v1/stream/; HttpOnly;
  SameSite=Strict`, met `Secure` onder dezelfde voorwaarde als bij het aanmaken. Bij een ongeldige
  id blijft de header weg.
- Herhalen is veilig: de tweede aanvraag doet niets en antwoordt weer `204`.
- Een beëindigde sleutel opent geen nieuwe aanvraag meer (`401 auth.token_invalid`, zoals een
  verlopen sleutel), en verlengen brengt hem niet terug. Een antwoord dat op dat moment al loopt
  wordt door deze route niet afgebroken; dat is hetzelfde als bij een sleutel die tijdens een lang
  antwoord verloopt.
- De route raakt geen login-sessie, geen kijkstatus en geen omzetsessie. Hij is geen MCP-gereedschap.
  Voor een API-token geldt wat voor `createStreamSession` geldt, met dezelfde binding aan de eigen
  sessie van het token; de bouw legt dat met een test vast.

### 6.2 De capabilityvlag

`capabilities.stream_session_end` (boolean, optioneel, afwezig is onwaar). Eén vlag, die zegt dat de
route uit 6.1 bestaat en dat de server telt volgens hoofdstuk 5. Een client heeft die twee samen
nodig om te weten wat een `429` betekent. Ze gaan samen open en worden samen uitgerold.

### 6.3 Autorisatiematrix

Nieuwe regel 116 in hoofdstuk 16.4 van de specificatie:

| # | Route | Wat er te halen zou zijn | Regel |
| --- | --- | --- | --- |
| 116 | `DELETE /auth/stream-session/{id}` | de stream van een ander afbreken, of zien of zijn sessie bestaat | klasse `authenticated` en elke rol; werkt alleen op een sessie van de aanvrager zelf uit dezelfde login-sessie; in elk ander geval `204` zonder gevolg |

## 7. Exacte contracttekst

Deze tekst komt bij de bouw in het contract. In deze stap wijzigt er niets.

### 7.1 `openapi.yaml`, `createStreamSession`, alinea "Grens" (nu regel 235 tot en met 238)

Nu:

> Grens. Ten hoogste acht ACTIEVE sessies per subject. De server ruimt eerst verlopen en ingetrokken
> sessies op; blijven er acht over, dan weigert hij de negende met `session.stream_session_limit`.
> Een nog levende stream wordt niet stilzwijgend beëindigd om plaats te maken.

Wordt:

> Grens. Een server zonder `capabilities.stream_session_end` staat ten hoogste acht actieve sessies
> per subject toe en weigert de volgende met `session.stream_session_limit`.
>
> Een server met die vlag telt toestellen. Een toestel is een login-sessie; een andere login-sessie
> van hetzelfde subject met hetzelfde `device_id` is hetzelfde toestel. Een sessie is in gebruik als
> hij korter dan drie minuten geleden is aangemaakt of gebruikt; gebruik is het begin of het einde
> van een aanvraag en elk verstuurd deel van een lopend antwoord. Een toestel kijkt als het een
> sessie in gebruik heeft. Ten hoogste `max_stream_sessions` toestellen van één subject kijken
> tegelijk. De grens telt alleen toestellen die een streamsessie gebruiken; een aanvraag met een
> streamtoken of een accesstoken telt niet mee. De server telt alleen bij deze aanvraag: kijkt het
> toestel van de aanvraag al, dan krijgt het de sessie altijd; kijkt het nog niet en kijken er al zoveel andere toestellen als
> de grens toelaat, dan weigert de server met `session.stream_session_limit` en beëindigt hij niets.
> Om plaats te maken beëindigt de server alleen sessies van een toestel van hetzelfde subject dat
> niet kijkt, en niet meer dan nodig; lukt dat niet, dan weigert hij met dezelfde code en beëindigt
> hij niets. Een toestel heeft ten hoogste acht sessies; een volgende
> vervangt een sessie van datzelfde toestel, naar keuze van de server. Een sessie van een ander
> subject of van een ander toestel dat kijkt wordt nooit beëindigd om plaats te maken. Een
> beëindigde sessie opent geen nieuwe aanvraag meer (`auth.token_invalid`); een client die de bron
> nog nodig heeft, vraagt een nieuwe sessie aan. Een client die zijn plaats wil houden terwijl er
> geen aanvraag loopt, gebruikt de sessie minstens één keer per minuut.

### 7.2 `openapi.yaml`, `createStreamSession`, antwoord `429` (nu regel 263 en 264)

Nu:

> session.stream_session_limit. Er staan al acht actieve streamsessies voor dit subject. Beëindig er
> een of wacht tot er een vervalt.

Wordt:

> session.stream_session_limit. Het subject staat op de grens. Er is niets beëindigd.
> `details.limit` is de grens. Op een server met `capabilities.stream_session_end` is
> `details.active` het aantal andere toestellen dat kijkt of waarvan de server de sessies op dat
> moment niet kon beëindigen, en komt er plaats zodra een van die
> toestellen zijn sessies beëindigt of drie minuten niet gebruikt. Hoe lang dat duurt is niet te
> zeggen: een toestel dat blijft kijken houdt zijn plaats; zonder die vlag is het het aantal
> actieve sessies, en komt er plaats wanneer er een vervalt.

### 7.3 `openapi.yaml`, nieuw en bijgewerkt

- Het pad `/auth/stream-session/{stream_session_id}` met `delete`, operationId `endStreamSession`,
  beschrijving volgens 6.1, antwoorden `204` (met de wissende `Set-Cookie`), `401` en `500`.
- `capabilities.stream_session_end`, boolean, beschrijving volgens 6.2.
- De instelling `max_stream_sessions` (nu "1 tot 32."): "1 tot 32. Met
  `capabilities.stream_session_end` het aantal toestellen van één gebruiker dat tegelijk kijkt;
  zonder die vlag het aantal actieve streamsessies per gebruiker."
- `GET /stream-sessions` (rond regel 955): het aantal is per gebruiker begrensd door
  `max_stream_sessions` toestellen met elk ten hoogste acht sessies, plus de sessies van toestellen
  in rust die nog niet verlopen zijn.

### 7.4 `docs/pleya-protocol-v1.md`

- 6.4a, de alinea "Ten hoogste acht actieve sessies per subject" (nu regel 488 tot en met 492),
  wordt vervangen door de regel uit 7.1 in de woorden van de specificatie, met de reden erbij: wie
  de volgende titel start hoeft niet te wachten tot een oude sessie vervalt, en een toestel dat
  kijkt wordt nooit afgebroken om plaats te maken, omdat dat erger is dan een geweigerde stream.
- 6.4a krijgt een alinea over `DELETE /auth/stream-session/{stream_session_id}` volgens 6.1.
- Het voorbeeld van `capabilities` (rond regel 201) krijgt `"stream_session_end": true`.
- De fouttabel, rij `session.stream_session_limit` (regel 656), wordt: "er kijken al zoveel
  toestellen van dit subject als de grens toelaat".
- Hoofdstuk 16.4 krijgt regel 116 uit 6.3.
- De beschrijving van de instelling `max_stream_sessions` volgt 7.3, ook in de instellingstabel
  (rond regel 2079).
- De alinea over `GET /stream-sessions` (rond regel 2249) volgt 7.3.

### 7.5 Andere teksten en tests die de oude regel noemen

De bouw werkt deze bij in dezelfde wijziging:

- `examples/error_stream_session_limit.json`: de vorm blijft, de zin in `message` wordt neutraal.
- `TestStreamSessionNinthIsRefused` (`pleya_server/internal/api/stream_session_test.go`): gebruikt
  voortaan meer toestellen, die allemaal kijken.
- `docs/pleya-server-architecture.md` (rond regel 2216 en 2243) en `docs/pleya-server-gates.md`
  (rond regel 249 tot en met 251): de zinnen over de geweigerde negende.
- Het commentaar bij `MaxActiveStreamSessions` in `pleya_server/internal/auth/stream_session.go`.
- Het commentaar in `stream_session.dart` en `streamSessionCache.ts` dat zegt dat er geen route is.
- De instellingstabel in `pleya_server/README.md` (rond regel 548).
- De teksten in Pleya Web uit 9.3.

## 8. De Flutter-app

- **Hartslag van 30 seconden** tegen een server met de vlag; anders de twee minuten van nu. Na
  zeven minuten onafgebroken pauze stopt de hartslag tot de gebruiker hervat, zodat de plaats tien
  minuten na het begin van de pauze vrij is (5.3).
- **Altijd een sleutel.** De app gebruikt de sleutel ook voor een omgezette stream (HLS), zoals nu
  al, en telt dus bij elke manier van afspelen mee.
- **Teruggeven bij loslaten.** Met de vlag roept de app `DELETE` aan zodra geen enkel
  afspeelresultaat de sleutel van die versie nog vasthoudt, en vergeet hij hem. Een wissel van
  kwaliteit of audio op dezelfde versie houdt de sleutel vast: het nieuwe resultaat neemt hem over
  voordat het oude loslaat, dus er wordt per sleutel geteld wie hem houdt. De aanroep is best effort
  en houdt het sluiten van de speler niet op; mislukt hij, dan komt de plaats na de rusttijd vrij.
- **Teruggeven gaat met het account dat de sleutel opende.** Na een profielwissel of het sluiten van
  de verbinding gebruikt de app daarvoor nog het token van die verbinding. Is dat er niet meer, dan
  slaat hij het teruggeven over.
- **Een sleutel die open is maar niet gebruikt wordt, gaat terug.** Mislukt na het openen van de
  sleutel een volgende stap (het token voor ondertitels, het openen van de bron), dan geeft de app
  de nieuwe sleutel terug voordat hij iets anders doet.
- **De volgende aflevering** krijgt haar sleutel altijd, omdat het toestel al kijkt. De sleutel van
  de vorige blijft geldig tot de app hem teruggeeft. Mislukt het openen van de volgende aflevering,
  dan speelt de vorige dus gewoon door.
- **Een app die hard stopt** geeft niets terug. Start hij opnieuw, dan is het hetzelfde toestel en
  krijgt hij zijn sleutel. Voor een ander toestel komt de plaats na drie minuten vrij.
- **Een speler die zijn sleutel kwijt is, herstelt zichzelf één keer.** Dat kan gebeuren als het
  toestel in rust was en een ander de plaats nam, of als de sleutel na een lange pauze is verlopen. De app merkt het aan een `401` op de hartslag of
  op de bron. Heeft de speler de bron dan nog nodig (hij speelt, of de gebruiker hervat of zoekt),
  dan vraagt de app één keer zelf een nieuwe sleutel voor dezelfde versie en opent hij de bron
  opnieuw op dezelfde plek, met dezelfde pauzestand en dezelfde sporen. Op pauze wacht hij daarmee
  tot de gebruiker hervat. Dit gebeurt één keer achter elkaar: heeft de speler daarna vijf minuten
  gewoon afgespeeld, dan mag het opnieuw. Zo krijgt een telefoon die tijdens een film twee keer lang
  weg is twee keer zijn sleutel terug, en vervangen twee spelers elkaar toch niet eindeloos. Lukt het
  niet, of gaat de sleutel binnen die vijf minuten nog eens verloren, dan stopt de speler met een
  melding en een knop om opnieuw te proberen.
- **`429` met de vlag:** de app start niet en valt niet terug op het accesstoken. Hij toont een
  melding die de grens uit `details.limit` noemt, bijvoorbeeld: "Op deze server kunnen {aantal}
  toestellen tegelijk kijken met dit account, en dat aantal is nu bereikt. Stop of sluit de speler
  op een ander toestel en probeer het opnieuw." De tekst vraagt geen keuze en belooft geen wachttijd:
  een toestel dat blijft kijken houdt zijn plaats. Hij is waar: een `429` betekent dat er zoveel
  andere toestellen in de laatste drie minuten een sleutel gebruikt hebben. Had de app voor deze
  start al een omzetsessie geopend (hij vraagt het afspeelplan vóór de sleutel), dan stopt hij die
  met de bestaande route `stopTranscodeSession`, zoals hij nu al doet wanneer een latere stap van
  het starten mislukt. De
  melding loopt via het bestaande pad voor een afspeelfout die vóór het openen bekend is (zoals
  `PlaybackFileUnavailableException`), in alle talen van het project via slang. Op tv is de melding
  met de afstandsbediening weg te halen en komt de focus terug op de titel.
- **`429` zonder de vlag** (een oudere server): het gedrag van nu, dus verder op het accesstoken.
  Zo'n server heeft geen van de uitwegen, en een melding zou daar een half uur lang elke volgende
  aflevering tegenhouden. De klacht uit hoofdstuk 1 blijft op zo'n server bestaan tot hij is
  bijgewerkt.
- **Elke andere mislukte sleutel:** de terugval op het accesstoken blijft, zoals nu.
- Plex, Jellyfin en lokale bestanden veranderen niet. Downloads van Pleya Server gebruiken het
  accesstoken en geen streamsessie.

## 9. Pleya Web

### 9.1 Tabbladen: één plaats per browser

Alle tabbladen van één browser delen één login-sessie en zijn dus één toestel met één plaats. Dat is
de keuze van dit voorstel, tegenover een plaats per tabblad.

- **Twee films tegelijk in één browser kan**, tot acht sleutels, en telt als één toestel. Ook bij
  grens 1. De grens gaat over toestellen in huis en niet over tabbladen.
- **Tabbladen onderbreken elkaar niet.** Elk tabblad heeft zijn eigen sleutel. Alleen een negende
  sleutel in dezelfde browser vervangt er een, bij voorkeur een die in rust is.
- Een plaats per tabblad zou betekenen dat het tweede tabblad bij grens 1 wordt geweigerd of het
  eerste afbreekt. De eerste versie van dit voorstel deed dat laatste; de review wees de gevolgen aan.
- De prijs: wie één token over meer spelers verdeelt (een extern programma), telt als één toestel
  met hooguit acht sleutels. Een beheerder die dat wil tegengaan, geeft elk toestel zijn eigen
  aanmelding.

### 9.2 De speler

- **Geen gedeelde sleutel meer.** Met de vlag bewaart een tabblad zijn sessie-id alleen in het
  geheugen van de pagina en niet meer in de opslag van het tabblad. Een gedupliceerd tabblad vraagt
  daardoor zijn eigen sleutel. Een herlaadbeurt kost één nieuwe sleutel op hetzelfde toestel.
- **Een tabblad geeft alleen terug wat het zelf in deze paginalevensduur opende**, wanneer de speler
  sluit of naar een andere versie gaat. Bij het sluiten van het tabblad gaat dezelfde aanvraag mee
  als de browser dat toelaat; anders komt de plaats na de rusttijd vrij.
- **Altijd een sleutel, ook bij een omgezette film.** Pleya Web speelt een omgezette film (HLS) met
  het accesstoken en gebruikt daar nu geen streamsessie; de cookie van een sleutel reist alleen mee
  naar `/pleya/v1/stream/`. Met de vlag opent de speler ook dan een sleutel voor de versie en houdt
  hij die met de hartslag in gebruik. De film zelf blijft over het accesstoken lopen. Zo telt het
  toestel mee, en heeft het bij een wissel naar de originele kwaliteit al een sleutel en een plaats.
  Dit vraagt niets van de server. De cookie op meer paden zetten, zodat HLS zelf op de sleutel
  loopt, staat in het oudere voorstel (hoofdstuk 13) en is groter dan nodig.
- **Hartslag van 30 seconden** zolang de speler open is, met een lichte aanvraag net als de app.
  Net als in de app stopt hij na zeven minuten onafgebroken pauze, zodat de plaats na tien minuten
  vrij is. De browser vertraagt de hartslag zelf op de achtergrond.
- **`429` bij het starten:** de speler start niet en toont de melding uit 9.3. Had hij voor deze
  start al een omzetsessie geopend, dan stopt hij die met `stopTranscodeSession`.
- **Een omgezette film die zijn sleutel kwijtraakt, loopt door.** De film loopt over het
  accesstoken, dus de bron weigert niet; de speler merkt het alleen aan een `401` op de hartslag.
  Hij vraagt dan één keer een nieuwe sleutel. Krijgt hij `429`, dan stopt hij de lopende film niet
  en toont hij geen melding: hij stopt de hartslag en vraagt pas weer een sleutel bij een volgende
  start of een wissel van kwaliteit. Tot dan telt dit toestel niet mee (hoofdstuk 16).
- **Een speler die zijn sleutel kwijt is, herstelt zichzelf één keer.** Weigert de bron, dan kijkt
  de speler eerst met een lichte aanvraag of de sleutel nog leeft. Is hij weg (`401`), dan vraagt de
  speler één keer zelf een nieuwe en gaat hij verder op dezelfde plek, zonder melding. Dat geldt ook
  bij het starten. Lukt het niet, dan toont de speler de fout van de server (bij `429` de melding
  uit 9.3) of een eigen melding met een knop om opnieuw te proberen. Een tabblad op pauze merkt het
  pas wanneer de gebruiker hervat.
- **Correctie op de eerste versie.** Een geweigerde bron geeft in de huidige code niet altijd de knop
  om opnieuw te proberen: alleen foutcode 2 van het videoelement doet dat, en een geweigerde bron bij
  het starten meldt zich als code 4, met de tekst over een bestand dat niet af te spelen is. Welke
  code een `401` halverwege geeft verschilt per browser en is niet gemeten. Daarom de controle met
  een lichte aanvraag.

### 9.3 Teksten

- De instelling, nu "Streamsessies per gebruiker" en "Stream sessions per user": "Toestellen die
  tegelijk kijken, per gebruiker" en "Devices watching at once, per user". Met uitleg eronder: alle
  tabbladen van één browser tellen als één toestel; een toestel dat drie minuten niets afspeelt
  maakt plaats als een ander wil kijken; externe spelers en oudere versies van de app tellen niet
  mee.
- `ops.field.max_stream_sessions`, nu "Hoogste aantal streams tegelijk": "Hoogste aantal toestellen
  dat tegelijk kijkt".
- `player.err.streamLimit`, nu "Je kijkt al op acht toestellen of tabbladen": dezelfde melding als de
  app, met de grens uit `details.limit`.
- Tegen een server zonder de vlag houden de beheerschermen de oude tekst.

## 10. Oude en nieuwe versies door elkaar

**Oudere app of webversie op een nieuwe server.** Werkt zonder aanpassing.

- Ze roepen `DELETE` niet aan. De volgende aflevering krijgt toch haar sleutel, omdat het toestel al
  kijkt. Sleutels die achterblijven horen bij hetzelfde toestel en houden niemand tegen.
- Een oudere app houdt zijn plaats met zijn hartslag van twee minuten, binnen de rusttijd van drie,
  ook op pauze en dan zonder einde. Mist hij één beurt terwijl er niets over de lijn gaat, en start juist dan een ander toestel op een
  volle grens, dan verliest hij zijn sleutel. Hij herstelt niet zelf: het beeld stopt bij de
  volgende zoekactie of herverbinding, en opnieuw starten werkt.
- Een oudere webversie heeft geen hartslag. Hij houdt zijn plaats zolang hij minstens elke drie
  minuten iets ophaalt. Niet gemeten hoe lang een browser met een volle buffer niets ophaalt. Bij
  een omgezette film gebruikt hij geen sleutel en telt hij niet mee; kiest de kijker dan de originele
  kwaliteit terwijl de grens vol is, dan krijgt hij `429` midden in de film. Verliest hij zijn sleutel, dan toont hij mogelijk de tekst over een
  bestand dat niet af te spelen is; de titel opnieuw openen werkt. Pleya Web wordt met de server
  meegeleverd, dus dit duurt tot de pagina herladen is.
- Krijgen ze `429`, dan doen ze wat ze nu doen. Voor de oudere app is dat verder spelen op het
  accesstoken; hij telt dan niet mee.

**Nieuwe client op een oudere server.** Geen vlag, dus geen `DELETE`, de hartslag van nu, de opslag
van nu in Pleya Web, en het gedrag van nu bij `429`.

## 11. Beveiliging

- **Een andere gebruiker.** Tellen, plaats maken en teruggeven filteren op het subject van het
  accesstoken. De id van een sleutel is niet geheim; kennis ervan geeft via deze routes niets.
- **Een ander toestel van dezelfde gebruiker.** Teruggeven raakt het nooit. Plaats maken raakt het
  alleen als het niet kijkt. Een gestolen of vergeten toestel kan een toestel dat kijkt dus niet
  afbreken.
- **`device_id` komt van de client.** De telling filtert eerst op de gebruiker, dus over accounts
  heen geeft het niets. Binnen het eigen account kan het twee dingen: wie het `device_id` van een
  ander eigen toestel opgeeft, telt als dat toestel en kan er sleutels van vervangen; en wie op al
  zijn toestellen hetzelfde id opgeeft, telt als één toestel en omzeilt zo zijn eigen grens, tot
  acht sleutels samen. Dat is aanvaard: de grens is een huisregel en geen beveiliging, en de houder
  van een account kan zijn eigen aanmeldingen al intrekken. Twee toestellen die na het terugzetten
  van een reservekopie hetzelfde id dragen, tellen om dezelfde reden als één. Een herinstallatie
  wist het id; dan geldt voor de oude aanmelding de rusttijd. Een API-token heeft geen `device_id`
  en is een eigen toestel.
- **Een ingetrokken login-sessie.** Zijn accesstoken komt niet langs de middleware. Zijn sleutels
  tellen niet mee: de telling en de opruiming kijken naar de login-sessie zelf (5.4 stap 2), ook
  voor een rij die tijdens het intrekken net werd aangemaakt. Intrekken stopt een lopende stream,
  zoals nu.
- **Twee gelijktijdige aanvragen.** De rijvergrendeling zet ze achter elkaar.
- **Intrekken naast een aanvraag.** Het intrekken van een login-sessie slaagt altijd, ook als er
  tegelijk een sleutel wordt aangevraagd (5.4 stap 1).
- **Verlengen en beëindigen tegelijk.** Een beëindigde sleutel komt door een gelijktijdige
  verlenging niet terug: een verlenging die geen rij raakt geeft `401` (5.4).
- **Eerst controleren, dan vastleggen.** Gebruik wordt alleen vastgelegd voor een sleutel die
  volledig gecontroleerd is. Een aanvraag met een foute of ontbrekende cookie, of met een id die
  niet bestaat, verandert niets aan rust, telling of geheugen (5.4).
- **Tellen ziet elke rij.** Een vergrendelde rij wordt bij het tellen niet overgeslagen, en een
  overgeslagen rij bij het beëindigen geldt niet als vrijgemaakt (5.4 stap 1 en 5).
- **Geen orakel.** `DELETE` antwoordt altijd `204`. `details.active` noemt alleen een aantal van het
  eigen account.
- **Cookies.** De wissende cookie draagt dezelfde kenmerken als de cookie bij het aanmaken, zodat
  hij via https een beveiligde cookie ook echt wist.
- **Stroomoverzicht en logs.** Een beëindigde sleutel staat niet meer in `GET /stream-sessions`. De
  server logt het aantal beëindigde sleutels per aanvraag, zonder geheim en zonder cookie.
- **Geen eigen limiet op het aantal aanvragen.** Deze routes hebben er geen; de limiet van de server
  staat alleen op inloggen, instellen en passkeys. Wie blijft aanvragen, raakt alleen sleutels van
  zijn eigen toestel en van eigen toestellen die niet kijken.
- **De hartslag** kost per kijkend toestel één lichte aanvraag per 30 seconden.

## 12. Bewust niet

- Geen plaats per tabblad (9.1).
- Geen bescherming van een sleutel van het eigen toestel tegen vervanging door de negende.
- Geen afbreken van een antwoord dat al loopt, bij teruggeven of bij plaats maken.
- Geen beëindigen over subjecten heen, ook niet voor een beheerder. Een beheerder die een stream wil
  stoppen trekt de login-sessie in, zoals nu.
- Geen instelling voor de rusttijd, de hartslag, de pauzetijd of de acht sleutels per toestel.
- Geen telling van wie zonder streamsessie kijkt (5.1). Omzetsessies meetellen op de server is een
  mogelijk vervolg en zit hier niet in.
- Geen cookie op meer paden; HLS in Pleya Web blijft op het accesstoken lopen (9.2).
- Geen keuzevenster in de app waarin de gebruiker een andere stream stopt.
- Geen route om alle eigen sleutels in één keer te beëindigen, en geen aparte hartslagroute.
- Geen wijziging aan de TTL, aan het bereik van de grens (1 tot 32), aan de naam of het pad van de
  cookie, of aan het streamtoken.
- Geen sleutel die meer dan één bestand dekt, en geen token in het adres van de video (hoofdstuk 2).
- Geen migratie.
- Niet meer dan één zelfherstel achter elkaar in de speler.
- De terugval van de app op het accesstoken bij andere fouten dan `429` blijft.

## 13. Het oudere voorstel voor beheerde streamsessies

[`pleya-server-managed-stream-session-proposal.md`](pleya-server-managed-stream-session-proposal.md)
is een voorstel zonder venster. Het overlapt op één punt en dit document gaat daar voor:

- **Vervallen in het oudere voorstel:** punt 3, `DELETE /auth/stream-sessions/{id}` met `404` voor
  een vreemde of onbekende id, en het beëindigen als onderdeel van de vlag
  `managed_stream_sessions`. Wat geldt is de route in het enkelvoud uit 6.1, met altijd `204`, onder
  `stream_session_end`. De zin dat de bestaande grens blijft gelden vervalt ook.
- **Blijft daar staan, als los en niet geopend voorstel:** de heartbeat-route (punt 2), de cookie op
  drie paden (punt 4), HLS en ondertitels op `ss` (punten 5 en 6). Dit document bouwt daar niets van.
  De hartslag hier is een gewone aanvraag op de bron en geen nieuwe route.
- Een latere uitwerking van het oudere voorstel gebruikt de route en de vlag van dit document en
  voegt geen tweede manier van beëindigen toe.

Het oudere document draagt bovenaan dezelfde aantekening.

## 14. Controles die de bouw moet leveren

Elke controle is een test die rood wordt wanneer de genoemde regel uit de code wordt gehaald.
Servertests draaien uitsluitend tegen `pleya_server/scripts/test-db.sh`.

Server, tellen:

1. Grens 1, tweede sleutel vanaf hetzelfde toestel terwijl de eerste in gebruik is: `200`, en de
   eerste opent nog. Met de oude telling: `429`.
2. Grens 1, een ander toestel kijkt: `429`, er is niets beëindigd, `details.active` is 1 en komt uit
   de transactie.
3. Grens 1, het andere toestel is drie minuten in rust: `200`, en de sleutels van dat toestel openen
   niets meer. Op twee minuten en negenenvijftig seconden: `429`.
4. Een sleutel van een ander toestel met een lang antwoord dat nog bytes verstuurt en een oude
   `last_used_at` telt als in gebruik; staat dat antwoord drie minuten stil, dan niet meer.
5. Het einde van een aanvraag telt als gebruik.
6. Twee gebruikers op hun grens: een aanvraag van de een raakt geen sleutel van de ander, ook niet
   een in rust.
7. Niet meer dan nodig: grens 2, twee andere toestellen in rust, één plaats nodig: alleen het langst
   rustende verliest zijn sleutels.
8. De beheerder verlaagt de grens van 8 naar 1 terwijl drie toestellen kijken: geen lopende film
   stopt, elk van de drie krijgt nog een sleutel voor een volgende aflevering, en een vierde toestel
   krijgt `429`.
9. Negende sleutel op één toestel: `200`, precies één sleutel van dat toestel is weg, bij voorkeur
   een in rust; geen sleutel van een ander toestel.
10. Twee login-sessies met hetzelfde `device_id` tellen als één toestel; met een leeg of ander
    `device_id` als twee; hetzelfde `device_id` bij een andere gebruiker telt niet mee.
11. Gelijktijdig: N toestellen tegelijk op grens 1 laten precies één toestel met sleutels achter.
    Zonder de vergrendeling faalt deze test.
12. Een ingetrokken login-sessie telt niet mee, ook niet met een sleutel die werd aangemaakt terwijl
    hij werd ingetrokken.
13. Een rij zonder login-sessie wordt opgeruimd en telt niet mee.
14. Verlengen en beëindigen tegelijk: de beëindigde sleutel komt niet terug.
15. Een antwoord dat loopt, loopt door na teruggeven en na plaats maken.
16. Een afgebroken verbinding, een `HEAD` en een fout laten geen gebruik achter dat doorloopt: drie
    minuten later is de sleutel in rust.
17. De logregel bevat geen geheim en geen cookie.
18. Verse sleutel: grens 1, toestel A maakt een sleutel en opent nog niets, toestel B krijgt `429`.
    Zonder "aanmaken is gebruik" krijgt B de plaats en verliest A zijn sleutel.
19. Negende sleutel op één toestel neemt niet de sleutel weg die een ander tabblad net heeft gemaakt.
20. Een rustend toestel begint weer terwijl een ander plaats maakt: het behoudt zijn sleutel, en de
    ander krijgt `429`.
21. Het intrekken van een login-sessie slaagt altijd naast een gelijktijdige aanvraag voor een
    sleutel, en geen van beide blijft hangen.
22. De app van nu (geen `DELETE`, hartslag van twee minuten) op de nieuwe server, grens 1: de
    volgende aflevering krijgt haar sleutel, en de speler krijgt geen accesstoken.

Server, teruggeven:

23. Eigen sleutel: `204`, daarna `401` op de bron. Was het de laatste van het toestel, dan kan een
    ander toestel meteen starten.
24. Sleutel van een andere gebruiker, van een andere login-sessie van dezelfde gebruiker (ook met
    hetzelfde `device_id`), een onbekende id, een verlopen sleutel en een ongeldige id: telkens
    `204`, bij een geldige id met dezelfde headers, en de vreemde sleutel opent nog. Deze test faalt
    als de route de bestaande functie gebruikt die alleen op id filtert.
25. Zonder accesstoken, met een ingetrokken login-sessie en met alleen de cookie van de sleutel:
    `401`, niets beëindigd.
26. Twee keer achter elkaar: twee keer `204`.
27. De wissende cookie heeft `HttpOnly` en `SameSite=Strict`, en `Secure` via https en niet via
    http, gelijk aan de cookie bij het aanmaken.
28. Een API-token beëindigt alleen sleutels van zijn eigen sessie; de route is geen MCP-gereedschap.
29. `TestScopeBoundaryAfterPS4` en `verify-local.sh` kennen de nieuwe route; het antwoord valideert
    tegen `openapi.yaml`; `scripts/check_protocol.sh` is groen.

App:

30. Met de vlag en `429`: geen afspeelresultaat, geen accesstoken in de headers van de speler, wel
    de melding met de grens. Zonder de wijziging start de speler met het accesstoken.
31. De melding beweert in geen enkele taal meer dan de server weet, en vraagt geen keuze.
32. Zonder de vlag en `429`: het gedrag van nu.
33. De hartslag is 30 seconden met de vlag en twee minuten zonder.
34. Loslaten roept `DELETE` één keer aan; een wissel op dezelfde versie roept hem niet aan zolang
    het nieuwe resultaat de sleutel houdt.
35. Teruggeven na een profielwissel gebruikt het account dat de sleutel opende.
36. Mislukt het token voor ondertitels na het openen van de sleutel, dan gaat de sleutel terug.
37. Sleutel kwijt tijdens het spelen: de hartslag krijgt `401`, de app vraagt één keer een nieuwe en
    speelt verder op dezelfde plek. Een tweede keer binnen vijf minuten geeft de melding en geen derde
    poging; na vijf minuten gewoon afspelen herstelt de speler zich wel opnieuw.
38. Sleutel kwijt op pauze: geen nieuwe sleutel tot de gebruiker hervat.
39. Grens 1, de volgende aflevering mislukt na het openen van haar sleutel: de vorige speelt door,
    ook na een zoekactie, en de nieuwe sleutel is teruggegeven.
40. Een andere mislukte sleutel valt nog terug op het accesstoken.
41. De melding in Pleya Verify op telefoon en tv, met beeld; alle talen aanwezig.
42. Plex, Jellyfin en lokaal: bestaande afspeeltests ongewijzigd groen.
43. Lange pauze: na zeven minuten pauze stopt de hartslag, tien minuten na het begin van de pauze
    krijgt een ander toestel de plaats en niet eerder, en bij hervatten herstelt de speler zich of
    toont hij de melding.
44. De melding bij `429` noemt geen wachttijd.

Pleya Web:

45. Sluiten van de speler roept `DELETE` aan voor een sleutel die deze pagina opende, en niet voor
    een andere.
46. Gedupliceerd tabblad: elk tabblad heeft een eigen sleutel, en het sluiten van het ene laat het
    andere spelen, ook na een zoekactie.
47. Twee tabbladen spelen tegelijk bij grens 1, en een ander toestel krijgt `429`.
48. Starten met een id die niet meer werkt, en een bron die halverwege weigert: één nieuwe sleutel
    vanzelf en verder op dezelfde plek; daarna de melding met de knop.
49. De hartslag loopt zolang de speler open is en stopt na zeven minuten pauze.
50. De tekst van de instelling en van de melding volgt de vlag.
51. Een omgezette film houdt een sleutel in gebruik: het toestel telt mee, en een ander toestel
    krijgt bij grens 1 `429`.
52. Van omgezet naar de originele kwaliteit terwijl een ander toestel wil kijken: de wissel slaagt,
    omdat het toestel al een plaats heeft. Zonder de sleutel bij omzetting geeft de wissel `429`.

Toegevoegd na de derde hercontrole. Server:

53. Een aanvraag op de bron met een bestaande id en een foute cookie, met een bestaande id zonder
    cookie, en met een verzonnen id: `401`, en rust, telling en geheugen zijn ongewijzigd. Het
    toestel van de echte houder komt er niet door in gebruik, en duizend verzonnen ids laten het
    geheugen niet groeien. Zonder de volgorde "eerst controleren" faalt deze test.
54. Een verlenging op een sleutel die net is beëindigd raakt geen rij: `401`, en het gebruik staat
    niet meer in het geheugen.
55. Grens 1, de sleutel van toestel A is vergrendeld door een lopende verlenging terwijl toestel B
    een sleutel vraagt: B krijgt `429`. Met een telling die vergrendelde rijen overslaat faalt deze
    test.
56. Een rustend toestel met een vergrendelde sleutel terwijl een ander toestel op de volle grens
    aanvraagt: na één herhaling een sleutel of `429`, en op geen moment meer toestellen met sleutels
    dan de grens. Bij `429` is er niets beëindigd, ook niet de sleutels die vóór de overgeslagen rij
    aan de beurt waren.
57. Acht sleutels op het eigen toestel waarvan de langst ongebruikte vergrendeld is: de server neemt
    een andere, en het toestel houdt er nooit meer dan acht.

App en Pleya Web:

58. `429` nadat het afspeelplan met omzetten al gestart is: de omzetsessie is gestopt, in de app en
    in Pleya Web.
59. Pleya Web, een omgezette film, alleen de hartslag krijgt `401`: de speler vraagt één keer een
    nieuwe sleutel; bij `429` loopt de film door, zonder melding en zonder nieuwe hartslag.

## 15. De terugweg

- Er is geen migratie en geen nieuwe opslag. Een server terugzetten naar de vorige image haalt de
  vlag weg en brengt de oude telling terug; clients vallen dan vanzelf terug op het gedrag van nu.
- Sleutels die een nieuwere server heeft uitgegeven blijven op de oudere geldig tot hun TTL. Een
  toestel met meer sleutels dan de oude grens toelaat krijgt daar `429` tot ze verlopen.
- De app en Pleya Web hebben geen eigen schakelaar nodig: zonder vlag doen ze niets nieuws.
- Het contract gaat niet terug: de route en de vlag blijven beschreven, en een server zonder de vlag
  is een geldige server.
- Een beheerder die na de wijziging minder wil toelaten dan voorheen, verlaagt `max_stream_sessions`;
  de waarde zelf verandert niet bij de overgang.

## 16. Risico's voor de review

- **De grens wordt ruimer voor wie niets doet.** Acht betekende acht sleutels en wordt acht
  toestellen met elk hooguit acht sleutels. Voor grens 1 is dat de bedoeling; een beheerder met een
  andere waarde moet het weten. Het staat in de tekst van de instelling en hoort in de releasenotes.
- Het moment van het laatste gebruik is nieuwe toestand in het geheugen. Een fout erin kan een
  toestel dat kijkt in rust laten lijken, en dat breekt een harde grens. Daarom controles 4, 5, 16
  en 18.
- **Precies op drie minuten.** Tussen de laatste toets op rust en het vastleggen van de transactie
  kan een rustend toestel net weer beginnen. Het krijgt dan `401` en herstelt zichzelf; het was drie
  minuten stil. Controle 20 dekt het venster daarvoor.
- **De grens telt niet iedereen** (5.1): externe spelers, oudere apps op het accesstoken en oudere
  webversies bij een omgezette film vallen erbuiten. Ook een omgezette film in Pleya Web die zijn
  sleutel kwijt is en bij het opnieuw vragen `429` kreeg, loopt door zonder mee te tellen (9.2). Een beheerder die op de grens rekent als slot
  heeft dat niet.
- **Een oudere app op pauze** houdt zijn plaats zonder einde, zoals nu, tot hij is bijgewerkt.
- Na een herstart van de server gelden alleen `last_used_at` en `created_at`. Een antwoord dat toen
  liep is door de herstart toch al afgebroken.
- Een oudere app die één hartslag mist en een oudere webversie zonder hartslag kunnen hun sleutel
  verliezen terwijl ze nog nodig zijn (hoofdstuk 10). Niet gemeten.
- `device_id` als kenmerk van een toestel leunt op een waarde van de client (hoofdstuk 11).
- De rijvergrendeling op de gebruiker wacht achter andere schrijvers op dezelfde rij. De transactie
  is kort; de bouw toont aan dat het streampad niet naar de gebruiker schrijft.
- De wissende cookie bij elke geldige id is ongebruikelijk; het alternatief is niets wissen.
- Eén vlag voor de route en de telling koppelt ze voorgoed.

## 17. Beantwoorde vragen uit de eerste versie

1. Eén vlag of twee: één, mits alles samen opengaat en samen wordt uitgerold (6.2).
2. De volgorde in het contract: nee. Het contract belooft alleen de harde grenzen (5.4); de rest is
   een voorkeur van de server (5.5).
3. `429` zonder de vlag: het gedrag van nu (hoofdstuk 8).
4. `DELETE` met een ongeldige id: `204`. Eén geval, één antwoord (6.1).
5. Een eigen regel in de masterlijst: ja, S14.8.

## 18. Wat Michel bevestigde

Het model is de uitleg van de regie van wat Michel vroeg. Omdat het de betekenis van de grens
verandert, is het hem op 27 december 2026 voorgelegd. De vijf punten:

1. **De instelling betekent voortaan "toestellen die tegelijk kijken".** Wie 8 laat staan, laat meer
   toe dan nu: acht toestellen met elk hooguit acht streams.
2. **Een browser is één toestel.** Meer films in tabbladen van dezelfde browser tellen als één.
3. **Wie drie minuten weg is, kan bij een volle grens zijn plaats kwijtraken**: een telefoon op de
   achtergrond, een tv in slaap. Hij krijgt hem terug zodra er weer plaats is.
4. **Kijken er echt genoeg andere toestellen, dan start de app niet en toont hij een melding.**
5. **Hoe lang een pauze een plaats mag bezetten.**

Zijn antwoorden, via twee vragen van de regie:

- Op de punten 1 tot en met 4, letterlijk zo voorgelegd: "Het plan: de grens telt toestellen die tegelijk kijken (niet meer sleutels), een browser met al zijn tabbladen is een toestel, een toestel dat drie minuten niets ophaalt kan bij een volle grens zijn plek verliezen en pakt die zelf weer op, en als er echt zoveel toestellen kijken als de grens toelaat start de app niet en toont hij een melding. Wie de grens op 8 laat, laat daarmee meer toe dan nu. Akkoord?" Antwoord: "Ja, zo bouwen".
- Op punt 5, hoe lang een film op pauze zijn plaats bezet mag houden: "Tien minuten".

Daarmee zijn de vijf punten bevestigd. Wat hij niet letterlijk voorgelegd kreeg, blijft uitleg van
de regie: de hartslag van 30 seconden, dat een open verbinding zonder verkeer niet als gebruik telt, dat Pleya Web ook bij een omgezette film een sleutel houdt, en wat de grens niet telt. Uitleg van de regie is ook wat uit punt 4 volgt: bij grens 1 kijkt een tweede toestel niet mee, en wie het wil zoals bij Plex en Jellyfin, waar afspelen nooit op een grens stuit, zet de grens hoger. En dat de hartslag na zeven minuten pauze stopt: dat is de manier waarop de plaats na de tien minuten die hij koos vrij is. Ook de rusttijd van drie minuten zag hij als getal in de vraag, maar niet de
afweging tegen 90 seconden en vijf minuten.

De aanvalsgerichte review van de vijfde versie is akkoord, en het venster is op 27 december 2026
geopend. De slotcontrole gaf vier punten mee voor de bouw, geen van alle blokkerend: een lopend
antwoord zet een beëindigde sleutel niet terug in het geheugen; een databasefout bij verlengen is
geen `401`; een paar korte herhalingen als alle acht sleutels van het eigen toestel vergrendeld
zijn; en Pleya Web laat de lopende film doorlopen bij `429` op een kwaliteitswissel.

## 19. Open

- De rusttijd van drie minuten en de hartslag van 30 seconden zijn een voorstel. De regie noemde
  Michel ongeveer 90 seconden; hoofdstuk 5.3 legt uit waarom dat oudere apps raakt.
- De woorden van de meldingen en van de instelling zijn voorbeelden; de bouw legt de definitieve
  tekst in alle talen vast.
- Wat een `401` halverwege in elke browser als fout van het videoelement geeft, is niet gemeten.
- Dat alle tabbladen van één browser één login-sessie delen is gelezen uit de cookiemodus van Pleya
  Web en niet getest; de bouw legt het met controle 47 vast.
