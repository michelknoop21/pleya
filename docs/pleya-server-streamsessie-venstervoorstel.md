# Venstervoorstel: de grens telt toestellen die kijken, en een plaats komt vanzelf vrij

Roadmap: C-05. Register: regel S14.8 in [de masterlijst](PLEYA-SERVER-MASTERLIST.md); S14.7 is de
voorganger en sluit los hiervan.
Besluit: [DEC-XXX (streamsessie per toestel)](DECISIONS.md#dec-xxx-streamsessie-teruggeven-en-vervangen),
vult [DEC-051](DECISIONS.md) aan.

**Status: voorgesteld, derde versie. Er is geen venster open.** De eerste versie is aanvalsgericht
gereviewd en niet akkoord bevonden. Deze versie volgt het plan dat Michel op 27 december 2026 vroeg
na een vergelijking met Jellyfin, Emby en Plex, en verwerkt die review. Dit document wijzigt
`docs/pleya-protocol/v1/openapi.yaml` niet en bevat geen code.

**Grondslag.** Het voorstel verandert de betekenis van een bestaande route en van een bestaande
instelling. Dat valt buiten punt 2 van het
[mandaatbesluit](DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden) en berust op uitspraken van
Michel, die met hun datum in het besluit staan, samen met wat daarvan uitleg van de regie is. De
nieuwe route en de vlag voegen op zichzelf alleen toe, maar de ene vlag zegt ook dat de nieuwe
telling geldt. Alles gaat daarom als één venster open, na een akkoorde aanvalsgerichte review en
eerst vastgelegd in de masterlijst. Geen NAS-uitrol of release door dit document.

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
  Een toestel dat al kijkt, krijgt de sleutel voor de volgende aflevering altijd.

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
- **Gebruik:** het begin van een aanvraag op een sleutel en het einde ervan.
- **In gebruik:** op de sleutel loopt nu een aanvraag, of hij is korter dan drie minuten geleden
  gebruikt. Anders is hij **in rust**.
- **Een toestel kijkt** als het minstens één sleutel in gebruik heeft. Dan houdt het een **plaats**.
  Een toestel houdt nooit meer dan één plaats, met hoeveel sleutels ook.

### 5.2 De grens

`max_stream_sessions` (1 tot 32, standaard 8) is voortaan het aantal toestellen van één gebruiker
dat tegelijk kijkt. De naam van de instelling blijft; hernoemen mag binnen v1 niet.

Daarnaast geldt een vaste grens van acht sleutels per toestel. Die bestaat om de reden die DEC-051
voor de oude grens gaf: een browser begrenst het aantal cookies per domein, en cookies horen bij één
browser.

### 5.3 Hartslag en rusttijd

- **Hartslag: een nieuwe client gebruikt een sleutel die hij vasthoudt elke 30 seconden**, ook op
  pauze. De app doet dat nu elke twee minuten met een `HEAD`; dat wordt 30 seconden tegen een server
  met de vlag. Het is één lichte aanvraag per kijkend toestel per halve minuut.
- **Rusttijd: drie minuten.** Een vaste waarde in het contract, geen instelling.

Waarom drie minuten en niet de 90 seconden uit het plan:

- Een oudere app houdt zijn hartslag van twee minuten. Met 90 seconden zou zo'n app op pauze tussen
  elke twee beurten in rust lijken en zijn plaats kunnen verliezen. Dan klopt "een oudere app werkt
  op een nieuwe server" niet meer. Drie minuten is de kortste ronde waarde boven die twee minuten.
- Een browser vertraagt de klok van een tabblad op de achtergrond tot ongeveer één keer per minuut.
  Drie minuten laat dan nog twee gemiste beurten toe; 90 seconden geen enkele.
- Een nieuwe client mag vijf beurten achter elkaar missen, bijvoorbeeld bij een korte storing van
  het netwerk, zonder zijn plaats te verliezen.

Waarom niet de vijf minuten van Jellyfin: een toestel dat uitvalt zonder zijn sleutel terug te geven
houdt bij een volle grens een ander toestel dan vijf minuten tegen. Drie minuten is de kortste
wachttijd die oudere apps heel laat. De kleinste TTL die een beheerder kan instellen is vijf minuten,
dus de rusttijd is altijd korter dan de TTL.

Wat de rusttijd betekent voor wie even niet kijkt:

- **App of tv op pauze, op de voorgrond:** de hartslag loopt door, de plaats blijft.
- **Telefoon naar de achtergrond, of een tv die in slaap valt:** het systeem zet de app stil en de
  hartslag stopt. Na drie minuten is het toestel in rust en kan een ander toestel de plaats nemen.
  Speelt de telefoon op de achtergrond door (geluid, beeld in beeld), dan loopt er een aanvraag of
  een hartslag en blijft de plaats.
- **Een tabblad van Pleya Web op pauze** houdt zijn plaats zolang zijn hartslag loopt. Op de
  achtergrond is dat ongeveer één keer per minuut; zet de browser het tabblad helemaal stil, dan is
  het na drie minuten in rust.
- In alle drie de gevallen gebeurt er pas iets als een ander toestel op een volle grens wil starten.
  Wie daarna terugkomt, krijgt vanzelf een nieuwe sleutel als er plaats is (hoofdstuk 8).

### 5.4 Wat `POST /auth/stream-session` doet

In één transactie:

1. Vergrendel de rij van de gebruiker (`FOR NO KEY UPDATE`, zodat het invoegen van de nieuwe sleutel
   er niet op wacht). Twee gelijktijdige aanvragen van hetzelfde subject tellen daardoor na elkaar.
   Waar de transactie daarna sleutels vergrendelt of schrijft, doet ze dat in een vaste volgorde op
   id, zodat ze niet kruist met het intrekken van een login-sessie.
2. Ruim op: verlopen sleutels, ingetrokken sleutels, sleutels waarvan de login-sessie is ingetrokken,
   en sleutels zonder login-sessie (rijen van vóór migratie 0007, die al lang verlopen zijn).
3. **Kijkt het toestel van de aanvraag al** (5.1), dan is er geen toets op de grens. De volgende
   aflevering en een wissel van kwaliteit of audio stuiten daardoor nooit op de grens, ook niet
   nadat een beheerder de grens heeft verlaagd.
4. **Kijkt het nog niet**, tel dan de andere toestellen van dit subject die kijken. Is dat aantal
   gelijk aan of groter dan de grens: `429 session.stream_session_limit`. De transactie wordt
   teruggedraaid en er is niets beëindigd. `details.active` is dat aantal, uit deze telling en niet
   uit een tweede erbuiten; `details.limit` is de grens.
5. **Rustende toestellen maken plaats.** Een ander toestel dat niet kijkt maar nog sleutels heeft,
   zou zonder nieuwe toets kunnen hervatten. Zou het aantal toestellen met sleutels daardoor boven
   de grens uitkomen, dan beëindigt de server alle sleutels van zoveel rustende toestellen als nodig,
   het langst rustende eerst. Niet meer dan nodig.
6. **Hooguit acht sleutels per toestel.** Heeft het toestel van de aanvraag er al acht, dan beëindigt
   de server er één van datzelfde toestel.
7. Maak de nieuwe sleutel.

Harde grenzen, die het contract belooft:

- geen sleutel van een ander subject wordt ooit beëindigd;
- geen sleutel van een ander toestel dat kijkt wordt beëindigd om plaats te maken;
- van een ander toestel in rust alleen wat nodig is om onder de grens te blijven;
- bij `429` is er niets beëindigd;
- een toestel dat kijkt wordt niet geweigerd.

Tellen gebeurt alleen bij het starten. Een film die loopt stopt nooit door de grens.

### 5.5 Voorkeur, geen belofte

Welke sleutel van het eigen toestel in stap 6 weggaat, is aan de server. Hij probeert de sleutel te
sparen waar naar gekeken wordt: eerst een sleutel in rust, dan een zonder lopende aanvraag, de minst
recent gebruikte eerst. Het contract belooft dat niet. De server kan niet zien of iemand kijkt: een
speler met een volle buffer heeft soms even geen aanvraag open, en een speler op pauze soms wel. De
tests van de bouw leggen de voorkeur wel vast.

Wat de server bijhoudt: per sleutel in het geheugen een teller van lopende aanvragen en het moment
van het laatste einde van een aanvraag, naast `last_used_at` in de database (het begin van een
aanvraag). Dat past bij de keuze voor één instantie (DEC-120). Na een herstart loopt er niets, zijn
de tellers terecht nul en geldt `last_used_at`. De teller daalt bij elk einde van een aanvraag, ook
na een afgebroken verbinding, een `HEAD` en een fout.

### 5.6 Toets aan de zes regels

Nieuw: één route en één optioneel antwoordveld in `capabilities` (regel 1). Niets hernoemd of
verwijderd (regel 2), geen aanvraagveld (regels 4 en 5), geen enumwaarde en geen foutcode (regel 6).
Wat verandert is de betekenis van bestaande dingen, in de geest van regel 3: wat
`POST /auth/stream-session` op de grens doet, wat `max_stream_sessions` telt, en wat
`details.active` telt (toestellen die kijken in plaats van sleutels). Geen migratie:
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
> er een aanvraag op loopt of als hij korter dan drie minuten geleden gebruikt is. Een toestel kijkt
> als het een sessie in gebruik heeft. Ten hoogste `max_stream_sessions` toestellen van één subject
> kijken tegelijk. De server telt alleen bij deze aanvraag: kijkt het toestel van de aanvraag al,
> dan krijgt het de sessie altijd; kijkt het nog niet en kijken er al zoveel andere toestellen als
> de grens toelaat, dan weigert de server met `session.stream_session_limit` en beëindigt hij niets.
> Om plaats te maken beëindigt de server alleen sessies van een toestel van hetzelfde subject dat
> niet kijkt, en niet meer dan nodig. Een toestel heeft ten hoogste acht sessies; een volgende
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
> `details.active` het aantal andere toestellen dat kijkt, en komt er plaats zodra een van die
> toestellen zijn sessies beëindigt of drie minuten niet gebruikt; zonder die vlag is het het aantal
> actieve sessies, en komt er plaats wanneer er een vervalt.

### 7.3 `openapi.yaml`, nieuw en bijgewerkt

- Het pad `/auth/stream-session/{stream_session_id}` met `delete`, operationId `endStreamSession`,
  beschrijving volgens 6.1, antwoorden `204` (met de wissende `Set-Cookie`), `401` en `500`.
- `capabilities.stream_session_end`, boolean, beschrijving volgens 6.2.
- De instelling `max_stream_sessions` (nu "1 tot 32."): "1 tot 32. Met
  `capabilities.stream_session_end` het aantal toestellen van één gebruiker dat tegelijk kijkt;
  zonder die vlag het aantal actieve streamsessies per gebruiker."
- `GET /stream-sessions` (rond regel 955): het aantal is per gebruiker begrensd door
  `max_stream_sessions` toestellen met elk ten hoogste acht sessies.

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
- De beschrijving van de instelling `max_stream_sessions` volgt 7.3.

### 7.5 Andere teksten en tests die de oude regel noemen

De bouw werkt deze bij in dezelfde wijziging:

- `examples/error_stream_session_limit.json`: de vorm blijft, de zin in `message` wordt neutraal.
- `TestStreamSessionNinthIsRefused` (`pleya_server/internal/api/stream_session_test.go`): gebruikt
  voortaan meer toestellen, die allemaal kijken.
- `docs/pleya-server-architecture.md` (rond regel 2216 en 2243) en `docs/pleya-server-gates.md`
  (rond regel 249 tot en met 251): de zinnen over de geweigerde negende.
- Het commentaar bij `MaxActiveStreamSessions` in `pleya_server/internal/auth/stream_session.go`.
- Het commentaar in `stream_session.dart` en `streamSessionCache.ts` dat zegt dat er geen route is.
- De teksten in Pleya Web uit 9.3.

## 8. De Flutter-app

- **Hartslag van 30 seconden** tegen een server met de vlag; anders de twee minuten van nu.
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
  toestel in rust was en een ander de plaats nam. De app merkt het aan een `401` op de hartslag of
  op de bron. Heeft de speler de bron dan nog nodig (hij speelt, of de gebruiker hervat of zoekt),
  dan vraagt de app één keer zelf een nieuwe sleutel voor dezelfde versie en opent hij de bron
  opnieuw op dezelfde plek, met dezelfde pauzestand en dezelfde sporen. Op pauze wacht hij daarmee
  tot de gebruiker hervat. Dit gebeurt één keer per titel in de speler. Lukt het niet, of gaat de
  sleutel daarna nog eens verloren, dan stopt de speler met een melding en een knop om opnieuw te
  proberen.
- **`429` met de vlag:** de app start niet en valt niet terug op het accesstoken. Hij toont een
  melding die de grens uit `details.limit` noemt, bijvoorbeeld: "Op deze server kunnen {aantal}
  toestellen tegelijk kijken met dit account, en dat aantal is nu bereikt. Probeer het over een
  paar minuten opnieuw." De tekst vraagt geen keuze. Met de nieuwe telling is hij ook waar: een
  `429` betekent dat er zoveel andere toestellen in de laatste drie minuten gekeken hebben. De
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
- **Hartslag van 30 seconden** zolang de speler open is, ook op pauze, met een lichte aanvraag net
  als de app. De browser vertraagt dat zelf op de achtergrond.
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
  tegelijk kijken, per gebruiker" en "Devices watching at once, per user". Met een regel uitleg:
  alle tabbladen van één browser tellen als één toestel, en een toestel dat drie minuten niets
  afspeelt maakt plaats.
- `ops.field.max_stream_sessions`, nu "Hoogste aantal streams tegelijk": "Hoogste aantal toestellen
  dat tegelijk kijkt".
- `player.err.streamLimit`, nu "Je kijkt al op acht toestellen of tabbladen": dezelfde melding als de
  app, met de grens uit `details.limit`.
- Tegen een server zonder de vlag houden de beheerschermen de oude tekst.

## 10. Oude en nieuwe versies door elkaar

**Oudere app of webversie op een nieuwe server.** Werkt zonder aanpassing.

- Ze roepen `DELETE` niet aan. De volgende aflevering krijgt toch haar sleutel, omdat het toestel al
  kijkt. Sleutels die achterblijven horen bij hetzelfde toestel en houden niemand tegen.
- Een oudere app houdt zijn plaats met zijn hartslag van twee minuten, binnen de rusttijd van drie.
  Mist hij één beurt terwijl er geen aanvraag loopt, en start juist dan een ander toestel op een
  volle grens, dan verliest hij zijn sleutel. Hij herstelt niet zelf: het beeld stopt bij de
  volgende zoekactie of herverbinding, en opnieuw starten werkt.
- Een oudere webversie heeft geen hartslag. Hij houdt zijn plaats zolang er een aanvraag loopt of
  hij minstens elke drie minuten een stuk ophaalt. Niet gemeten hoe lang een browser met een volle
  buffer zonder aanvraag blijft. Verliest hij zijn sleutel, dan toont hij mogelijk de tekst over een
  bestand dat niet af te spelen is; de titel opnieuw openen werkt. Pleya Web wordt met de server
  meegeleverd, dus dit duurt tot de pagina herladen is.
- Krijgen ze `429`, dan doen ze wat ze nu doen.

**Nieuwe client op een oudere server.** Geen vlag, dus geen `DELETE`, de hartslag van nu, de opslag
van nu in Pleya Web, en het gedrag van nu bij `429`.

## 11. Beveiliging

- **Een andere gebruiker.** Tellen, plaats maken en teruggeven filteren op het subject van het
  accesstoken. De id van een sleutel is niet geheim; kennis ervan geeft via deze routes niets.
- **Een ander toestel van dezelfde gebruiker.** Teruggeven raakt het nooit. Plaats maken raakt het
  alleen als het niet kijkt. Een gestolen of vergeten toestel kan een toestel dat kijkt dus niet
  afbreken.
- **`device_id` komt van de client.** Wie het `device_id` van een ander eigen toestel opgeeft, telt
  als dat toestel en kan er dan sleutels van vervangen. Dat blijft binnen één account, en de houder
  van een account kan zijn eigen aanmeldingen al intrekken. Over accounts heen geeft het niets.
- **Een ingetrokken login-sessie.** Zijn accesstoken komt niet langs de middleware. Zijn sleutels
  tellen niet mee: de telling en de opruiming kijken naar de login-sessie zelf (5.4 stap 2), ook
  voor een rij die tijdens het intrekken net werd aangemaakt. Intrekken stopt een lopende stream,
  zoals nu.
- **Twee gelijktijdige aanvragen.** De rijvergrendeling zet ze achter elkaar.
- **Verlengen en beëindigen tegelijk.** Een beëindigde sleutel komt door een gelijktijdige
  verlenging niet terug.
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
- Geen instelling voor de rusttijd, de hartslag of de acht sleutels per toestel.
- Geen keuzevenster in de app waarin de gebruiker een andere stream stopt.
- Geen route om alle eigen sleutels in één keer te beëindigen, en geen aparte hartslagroute.
- Geen wijziging aan de TTL, aan het bereik van de grens (1 tot 32), aan de naam of het pad van de
  cookie, of aan het streamtoken.
- Geen sleutel die meer dan één bestand dekt, en geen token in het adres van de video (hoofdstuk 2).
- Geen migratie.
- Niet meer dan één zelfherstel per titel in de speler.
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
4. Een sleutel van een ander toestel met een lopende aanvraag en een oude `last_used_at` telt als in
   gebruik.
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
16. De teller van lopende aanvragen daalt na een afgebroken verbinding, na een `HEAD` en na een
    fout.
17. De logregel bevat geen geheim en geen cookie.

Server, teruggeven:

18. Eigen sleutel: `204`, daarna `401` op de bron. Was het de laatste van het toestel, dan kan een
    ander toestel meteen starten.
19. Sleutel van een andere gebruiker, van een andere login-sessie van dezelfde gebruiker (ook met
    hetzelfde `device_id`), een onbekende id, een verlopen sleutel en een ongeldige id: telkens
    `204`, bij een geldige id met dezelfde headers, en de vreemde sleutel opent nog. Deze test faalt
    als de route de bestaande functie gebruikt die alleen op id filtert.
20. Zonder accesstoken, met een ingetrokken login-sessie en met alleen de cookie van de sleutel:
    `401`, niets beëindigd.
21. Twee keer achter elkaar: twee keer `204`.
22. De wissende cookie heeft `HttpOnly` en `SameSite=Strict`, en `Secure` via https en niet via
    http, gelijk aan de cookie bij het aanmaken.
23. Een API-token beëindigt alleen sleutels van zijn eigen sessie; de route is geen MCP-gereedschap.
24. `TestScopeBoundaryAfterPS4` en `verify-local.sh` kennen de nieuwe route; het antwoord valideert
    tegen `openapi.yaml`; `scripts/check_protocol.sh` is groen.

App:

25. Met de vlag en `429`: geen afspeelresultaat, geen accesstoken in de headers van de speler, wel
    de melding met de grens. Zonder de wijziging start de speler met het accesstoken.
26. De melding beweert in geen enkele taal meer dan de server weet, en vraagt geen keuze.
27. Zonder de vlag en `429`: het gedrag van nu.
28. De hartslag is 30 seconden met de vlag en twee minuten zonder.
29. Loslaten roept `DELETE` één keer aan; een wissel op dezelfde versie roept hem niet aan zolang
    het nieuwe resultaat de sleutel houdt.
30. Teruggeven na een profielwissel gebruikt het account dat de sleutel opende.
31. Mislukt het token voor ondertitels na het openen van de sleutel, dan gaat de sleutel terug.
32. Sleutel kwijt tijdens het spelen: de hartslag krijgt `401`, de app vraagt één keer een nieuwe en
    speelt verder op dezelfde plek. Een tweede keer geeft de melding en geen derde poging.
33. Sleutel kwijt op pauze: geen nieuwe sleutel tot de gebruiker hervat.
34. Grens 1, de volgende aflevering mislukt na het openen van haar sleutel: de vorige speelt door,
    ook na een zoekactie, en de nieuwe sleutel is teruggegeven.
35. Een andere mislukte sleutel valt nog terug op het accesstoken.
36. De melding in Pleya Verify op telefoon en tv, met beeld; alle talen aanwezig.
37. Plex, Jellyfin en lokaal: bestaande afspeeltests ongewijzigd groen.

Pleya Web:

38. Sluiten van de speler roept `DELETE` aan voor een sleutel die deze pagina opende, en niet voor
    een andere.
39. Gedupliceerd tabblad: elk tabblad heeft een eigen sleutel, en het sluiten van het ene laat het
    andere spelen, ook na een zoekactie.
40. Twee tabbladen spelen tegelijk bij grens 1, en een ander toestel krijgt `429`.
41. Starten met een id die niet meer werkt, en een bron die halverwege weigert: één nieuwe sleutel
    vanzelf en verder op dezelfde plek; daarna de melding met de knop.
42. De hartslag loopt zolang de speler open is.
43. De tekst van de instelling en van de melding volgt de vlag.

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
- De teller en het laatste einde van een aanvraag zijn nieuwe toestand in het geheugen. Een fout
  erin kan een toestel dat kijkt in rust laten lijken, en dat breekt een harde grens. Daarom
  controles 4, 5 en 16.
- Na een herstart van de server geldt alleen `last_used_at`. Een speler met een lange lopende
  aanvraag van vóór de herstart is die aanvraag toch al kwijt.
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

## 18. Open

- De rusttijd van drie minuten en de hartslag van 30 seconden zijn een voorstel. De regie noemde
  Michel ongeveer 90 seconden; hoofdstuk 5.3 legt uit waarom dat oudere apps raakt.
- Eén plaats per browser (9.1) en `device_id` als kenmerk van een toestel (5.1) zijn keuzes van de
  uitwerking.
- De woorden van de meldingen en van de instelling zijn voorbeelden; de bouw legt de definitieve
  tekst in alle talen vast.
- Wat een `401` halverwege in elke browser als fout van het videoelement geeft, is niet gemeten.
