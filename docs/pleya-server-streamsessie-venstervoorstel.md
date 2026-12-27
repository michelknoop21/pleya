# Venstervoorstel: een streamsessie teruggeven, en plaats maken binnen de eigen login-sessie

Roadmap: C-05. Register: regel S14.7 in [de masterlijst](PLEYA-SERVER-MASTERLIST.md).
Besluit: [DEC-XXX (streamsessie teruggeven en vervangen)](DECISIONS.md#dec-xxx-streamsessie-teruggeven-en-vervangen),
vult [DEC-051](DECISIONS.md) aan.

**Status: voorgesteld. Er is geen venster open.** Dit document wijzigt
`docs/pleya-protocol/v1/openapi.yaml` niet en bevat geen code. Het voorstel heeft twee delen met een
verschillende grondslag:

- **Deel A voegt alleen toe** (een route en een capabilityvlag). Daarvoor geldt punt 2 van het
  [mandaatbesluit](DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden): na een akkoorde
  aanvalsgerichte review kan de regie het venster openen.
- **Deel B verandert de betekenis van een bestaande route** (wat `POST /auth/stream-session` op de
  grens doet). Dat valt buiten punt 2 van het mandaat. Michel koos dit zelf op 27 december 2026, met
  de gevolgen erbij; zie het besluit. De tekst van deel B krijgt dezelfde aanvalsgerichte review
  voordat het venster in de masterlijst komt.

Het venster wordt pas na die review in de masterlijst vastgelegd, in een eigen sectie. Geen
NAS-uitrol of release door dit document.

## 1. Aanleiding

Gemeld op 27 december 2026: op een server waar `max_stream_sessions` op 1 staat, start de volgende
aflevering wel, maar het beeld valt na ongeveer een kwartier weg.

Wat er gebeurt, gelezen in de code:

1. De app opent per versie een streamsessie en houdt die na het afspelen vast om hem bij een
   heropening opnieuw te gebruiken (`lib/services/pleya_server_client/parts/stream_session.dart`).
   Het protocol kent geen route waarmee een client zijn sessie beëindigt; een sessie vervalt alleen
   door de TTL (standaard 30 minuten).
2. Bij de volgende aflevering vraagt de app een sessie voor de nieuwe versie terwijl die van de
   vorige nog telt. Op de grens antwoordt de server met `429 session.stream_session_limit`
   (DEC-051).
3. De app valt bij elke mislukte sessie terug op het accesstoken in de header. De speler krijgt zijn
   headers één keer, bij het openen. Het accesstoken leeft een kwartier, dus een herverbinding of
   een zoekactie daarna krijgt `401`.

Met de standaardgrens van acht gebeurt hetzelfde bij de negende titel binnen een half uur op één
toestel. Pleya Web heeft dezelfde oorzaak: een sessie per versie per tabblad, zonder weg om hem terug
te geven (`pleya_web/src/lib/player/streamSessionCache.ts`).

## 2. Kan het binnen het bestaande contract?

Nee.

- Teruggeven kan niet zonder route. De serverfunctie bestaat (`RevokeStreamSession` in
  `pleya_server/internal/auth/stream_session.go`), maar geen route roept hem aan.
- Plaats maken op de server kan niet zonder de tekst te wijzigen. `openapi.yaml` zegt bij
  `createStreamSession`: "Een nog levende stream wordt niet stilzwijgend beëindigd om plaats te
  maken." De specificatie (6.4a) en DEC-051 zeggen hetzelfde.
- Alleen de app aanpassen (bij `429` een melding in plaats van het accesstoken) maakt het erger: op
  een server met grens 1 is dan een half uur lang geen volgende aflevering te starten.

## 3. Deel A: de eigen streamsessie beëindigen (toevoegend)

### 3.1 De route

`DELETE /pleya/v1/auth/stream-session/{stream_session_id}`, operationId `endStreamSession`.

- Klasse `authenticated`, met het accesstoken in de header, net als `createStreamSession`. Geen body.
  De cookie van de sessie is niet nodig en reist ook niet mee (zijn pad is `/pleya/v1/stream/`).
- Alleen aanwezig wanneer `capabilities.stream_session_end` waar is; een client roept hem niet aan
  zonder die vlag.
- De server beëindigt de sessie alleen als alle drie waar zijn: de sessie bestaat en is nog actief,
  hij hoort bij het subject van het accesstoken, en hij is geopend vanuit dezelfde login-sessie
  (hoofdstuk 17, de `sid` van het accesstoken) als deze aanvraag.
- **Het antwoord is altijd `204`**, zonder body, voor elke geauthenticeerde aanvraag: de sessie is
  beëindigd, hij bestond niet, hij was al verlopen, hij is van een ander subject, hij is van een
  andere login-sessie van hetzelfde subject, of de id is geen geldige id. Een aanvrager kan uit het
  antwoord dus niet afleiden of een sessie die niet van hem is bestaat. Zonder geldig accesstoken
  `401`, zoals elke route van deze klasse.
- De controle is één schrijfactie met de drie voorwaarden in de voorwaarde zelf, dus de server doet
  voor een eigen en een vreemde id hetzelfde werk.
- Het antwoord wist de cookie met `Set-Cookie: pleya_ss_<stream_session_id>=; Max-Age=0;
  Path=/pleya/v1/stream/`, bij elke geldige id en ongeacht of er iets beëindigd is. Het wissen zegt
  daardoor niets over het bestaan van de sessie, en raakt alleen de cookiepot van de aanvrager zelf.
  Bij een ongeldige id blijft de header weg: daar is geen cookienaam van te maken.
- Herhalen is veilig: de tweede aanvraag doet niets en antwoordt weer `204`.
- Een beëindigde sessie opent geen nieuwe aanvraag meer; `GET /stream/{version_id}?ss=…` geeft dan
  `401 auth.token_invalid`, hetzelfde antwoord als bij een verlopen sessie. Een antwoord dat op dat
  moment al loopt wordt door deze route niet afgebroken; dat is hetzelfde als bij een sessie die
  tijdens een lang antwoord verloopt.
- De route raakt geen login-sessie, geen kijkstatus en geen omzetsessie.

### 3.2 De capabilityvlag

`capabilities.stream_session_end` (boolean, optioneel, afwezig is onwaar). De vlag zegt twee dingen
tegelijk: de route uit 3.1 bestaat, en de server past op de grens de regel uit hoofdstuk 4 toe. Eén
vlag, omdat de twee samen worden uitgerold en een client ze samen nodig heeft om te weten wat een
`429` betekent (hoofdstuk 5.1).

### 3.3 Autorisatiematrix

Nieuwe regel 116 in hoofdstuk 16.4 van de specificatie:

| # | Route | Wat er te halen zou zijn | Regel |
| --- | --- | --- | --- |
| 116 | `DELETE /auth/stream-session/{id}` | de stream van een ander afbreken, of zien of zijn sessie bestaat | klasse `authenticated` en elke rol; werkt alleen op een sessie van de aanvrager zelf uit dezelfde login-sessie; in elk ander geval `204` zonder gevolg |

### 3.4 Toets aan de zes regels

Een nieuwe route en een nieuw optioneel antwoordveld in `capabilities` (regel 1). Niets hernoemd of
verwijderd (regel 2), geen bestaand veld van betekenis veranderd (regel 3), geen aanvraagveld
(regels 4 en 5), geen enumwaarde en geen foutcode (regel 6). Geen migratie: `stream_sessions` heeft
`revoked_at` en `session_id` al.

## 4. Deel B: plaats maken binnen de eigen login-sessie (betekeniswijziging)

### 4.1 De regel

`POST /auth/stream-session` doet het volgende, in één transactie:

1. Vergrendel de rij van de gebruiker. Twee gelijktijdige aanvragen van hetzelfde subject tellen
   daardoor na elkaar en nooit naast elkaar; de vergrendeling is van het soort dat het invoegen van
   de nieuwe sessie niet tegenhoudt.
2. Ruim verlopen en ingetrokken sessies van dit subject op, zoals nu.
3. Tel de actieve sessies van dit subject. Onder de grens: maak de nieuwe sessie, klaar.
4. Op of boven de grens: bepaal hoeveel er weg moeten om precies één plaats te krijgen
   (`actief - grens + 1`). Kandidaten zijn uitsluitend actieve sessies van **hetzelfde subject** die
   zijn geopend vanuit **dezelfde login-sessie** als deze aanvraag. Een sessie zonder login-sessie
   (een rij van vóór migratie 0007) is nooit kandidaat.
5. Zijn er minder kandidaten dan nodig: `429 session.stream_session_limit`, en de transactie wordt
   teruggedraaid. Er is dan niets beëindigd.
6. Anders beëindigt de server precies het benodigde aantal kandidaten, in deze volgorde: eerst
   sessies waarop op dat moment geen aanvraag loopt, daarbinnen de minst recent gebruikte eerst
   (`last_used_at`, of het moment van aanmaken als hij nooit gebruikt is). Pas als dat niet genoeg
   oplevert komen sessies met een lopende aanvraag aan de beurt, ook de minst recent gebruikte
   eerst. Daarna maakt hij de nieuwe sessie.

Wat nooit gebeurt: een sessie van een ander subject beëindigen, een sessie van een andere
login-sessie van hetzelfde subject beëindigen (een ander toestel, een andere browser), of meer
beëindigen dan nodig.

Het `429`-antwoord houdt zijn vorm en zijn `details` (`active` en `limit`).

### 4.2 Lopende aanvragen

De server weet vandaag niet of er op een streamsessie een aanvraag loopt; hij kent alleen
`last_used_at`, gezet aan het begin van elke aanvraag. Voor de volgorde uit stap 6 houdt de server
in het geheugen per streamsessie een teller van lopende aanvragen bij. Dat past bij de bestaande
keuze voor één instantie (DEC-120): na een herstart loopt er niets en zijn alle tellers terecht nul.
De teller bepaalt alleen een volgorde. Hij beschermt geen sessie tegen vervanging en kan dus geen
nieuwe weigering veroorzaken.

Waarom geen harde bescherming: bij een wissel naar de volgende aflevering vraagt de app de nieuwe
sessie terwijl de speler de oude verbinding nog open heeft. Met grens 1 is die oude sessie de enige
kandidaat. Een regel die hem dan spaart, laat de melding uit hoofdstuk 1 bestaan.

Een vervangen sessie opent geen nieuwe aanvraag meer. Een antwoord dat al loopt wordt niet
afgebroken (zie 3.1).

### 4.3 Wat Michel hierbij aanvaardde

- Twee tabbladen van Pleya Web in één login-sessie kunnen elkaar bij een lage grens onderbreken: het
  tabblad dat een nieuwe titel start, vervangt de sessie van het andere. Bij grens 1 is dat altijd
  zo.
- Hetzelfde geldt voor elk ander paar spelers binnen één login-sessie.
- De belofte uit DEC-051 dat een levende stream nooit wordt beëindigd om plaats te maken, geldt
  voortaan alleen nog tussen login-sessies en tussen subjecten.

### 4.4 Toets aan de zes regels

Geen veld, route, parameter, foutcode of enumwaarde verandert. Wat verandert is het vastgelegde
gedrag van een bestaande route, en dat is een betekeniswijziging in de geest van regel 3. Daarom is
dit Michels besluit en geen venster onder punt 2 van het mandaat. Geen migratie.

## 5. Exacte contracttekst

Deze tekst komt bij de bouw in het contract. In deze stap wijzigt er niets.

### 5.1 `openapi.yaml`, `createStreamSession`, alinea "Grens" (nu regel 235 tot en met 238)

Nu:

> Grens. Ten hoogste acht ACTIEVE sessies per subject. De server ruimt eerst verlopen en ingetrokken
> sessies op; blijven er acht over, dan weigert hij de negende met `session.stream_session_limit`.
> Een nog levende stream wordt niet stilzwijgend beëindigd om plaats te maken.

Wordt:

> Grens. Ten hoogste acht ACTIEVE sessies per subject. De server ruimt eerst verlopen en ingetrokken
> sessies op. Staat het subject dan nog op de grens, dan maakt een server met
> `capabilities.stream_session_end` plaats, uitsluitend met sessies die zijn geopend vanuit dezelfde
> login-sessie als deze aanvraag: niet meer dan nodig, de minst recent gebruikte eerst, en een
> sessie waarop op dat moment een aanvraag loopt pas als laatste. Een sessie van een andere
> login-sessie of van een ander subject wordt nooit beëindigd om plaats te maken. Is er zo geen
> plaats te maken, dan weigert de server met `session.stream_session_limit` en beëindigt hij niets.
> Een vervangen sessie opent geen nieuwe aanvraag meer (`auth.token_invalid`); een client die dat op
> zijn bron ziet, vraagt een nieuwe sessie aan. Een server zonder die vlag weigert op de grens
> altijd.

### 5.2 `openapi.yaml`, `createStreamSession`, antwoord `429` (nu regel 263 en 264)

Nu:

> session.stream_session_limit. Er staan al acht actieve streamsessies voor dit subject. Beëindig er
> een of wacht tot er een vervalt.

Wordt:

> session.stream_session_limit. Het subject staat op de grens en binnen de login-sessie van deze
> aanvraag is geen plaats te maken. Er is niets beëindigd. `details.active` en `details.limit` geven
> de stand. Beëindig een sessie met `DELETE /auth/stream-session/{stream_session_id}` vanaf het
> toestel dat hem opende, of wacht tot er een vervalt.

### 5.3 `openapi.yaml`, nieuw

- Het pad `/auth/stream-session/{stream_session_id}` met `delete`, operationId `endStreamSession`,
  beschrijving volgens 3.1, antwoorden `204` (met de wissende `Set-Cookie`), `401` en `500`.
- `capabilities.stream_session_end`, boolean, beschrijving volgens 3.2.

### 5.4 `docs/pleya-protocol-v1.md`

- 6.4a, de alinea "Ten hoogste acht actieve sessies per subject" (nu regel 488 tot en met 492) wordt:

> **Ten hoogste acht actieve sessies per subject.** De server ruimt eerst verlopen en ingetrokken
> sessies op. Staat het subject dan nog op de grens, dan maakt de server plaats met sessies uit
> dezelfde login-sessie (hoofdstuk 17) als de aanvraag: niet meer dan nodig, de minst recent
> gebruikte eerst, en een sessie met een lopende aanvraag pas als laatste. Wie op één toestel de
> volgende titel start, hoeft daardoor niet te wachten tot de vorige sessie vervalt. Een sessie van
> een andere login-sessie of van een ander subject wordt nooit beëindigd om plaats te maken: dat zou
> iemand op een ander toestel midden in een film afbreken, en dat is erger dan een geweigerde
> stream. Is er binnen de eigen login-sessie geen plaats te maken, dan weigert de server met
> `session.stream_session_limit` en beëindigt hij niets. De grens bestaat omdat browsers het aantal
> cookies per domein begrenzen. Een server zonder `capabilities.stream_session_end` weigert op de
> grens altijd.

- 6.4a krijgt een alinea over `DELETE /auth/stream-session/{stream_session_id}` volgens 3.1.
- Het voorbeeld van `capabilities` (rond regel 201) krijgt `"stream_session_end": true`.
- De fouttabel, rij `session.stream_session_limit` (regel 656), wordt: "het subject staat op de grens
  voor actieve streamsessies en binnen de eigen login-sessie is geen plaats te maken".
- Hoofdstuk 16.4 krijgt regel 116 uit 3.3.

`examples/error_stream_session_limit.json` houdt zijn vorm; alleen de zin in `message` wordt
neutraal over het getal.

## 6. Gedrag van de clients

### 6.1 De Flutter-app

- **Teruggeven bij loslaten.** Met de vlag roept de app `DELETE` aan zodra geen enkel
  afspeelresultaat de sessie van die versie nog vasthoudt, en vergeet hij de sessie. Een wissel van
  kwaliteit of audio op dezelfde versie houdt de sessie vast: het nieuwe resultaat neemt hem over
  voordat het oude loslaat, dus er wordt per sessie geteld wie hem houdt. De aanroep is best effort
  en houdt het sluiten van de speler niet op; mislukt hij, dan ruimt de TTL of de regel uit
  hoofdstuk 4 op.
- **Een app die hard stopt** geeft niets terug. Na de herstart is de login-sessie dezelfde, dus de
  regel uit hoofdstuk 4 maakt plaats.
- **`429` met de vlag:** de app start niet en valt niet terug op het accesstoken. Hij toont een
  melding die de grens uit `details.limit` noemt en zegt dat er op een ander toestel al gekeken
  wordt. De melding loopt via het bestaande pad voor een afspeelfout die vóór het openen bekend is
  (zoals `PlaybackFileUnavailableException`), in alle talen van het project via slang. Op tv is de
  melding met de afstandsbediening weg te halen en komt de focus terug op de titel.
- **`429` zonder de vlag** (een oudere server): het gedrag van nu. Zo'n server heeft geen van beide
  uitwegen, en een melding zou daar een half uur lang elke volgende aflevering tegenhouden.
- **Elke andere mislukte sessie:** de terugval op het accesstoken blijft, zoals nu.
- Plex, Jellyfin en lokale bestanden veranderen niet. Downloads van Pleya Server gebruiken het
  accesstoken en geen streamsessie.

### 6.2 Pleya Web

- **Teruggeven bij sluiten.** Met de vlag roept de speler `DELETE` aan wanneer hij sluit of naar een
  andere versie gaat, en haalt hij de id uit de cache van het tabblad. Bij het sluiten van het
  tabblad gaat dezelfde aanvraag mee als de browser dat toelaat; lukt dat niet, dan ruimt de TTL of
  de regel uit hoofdstuk 4 op.
- **Een tabblad waarvan de sessie vervangen is** krijgt bij zijn volgende aanvraag
  `401 auth.token_invalid` op de bron. De speler doet dan wat hij nu al doet bij een geweigerde
  bron: de id vergeten en de fout tonen met de knop om opnieuw te proberen. Die knop vraagt een
  nieuwe sessie, wat op zijn beurt een ander tabblad kan vervangen. De speler probeert het niet
  vanzelf opnieuw, zodat twee tabbladen elkaar niet zonder toedoen van de gebruiker blijven
  vervangen.
- De tekst van `player.err.streamLimit` noemt de grens uit `details.limit` in plaats van het vaste
  getal acht.

### 6.3 Oudere clients op een nieuwe server

- Een oudere app of webversie roept `DELETE` niet aan. De regel uit hoofdstuk 4 werkt zonder hun
  medewerking: binnen één login-sessie krijgen ze een sessie waar ze eerder `429` kregen.
- Krijgen ze toch `429` (een ander toestel houdt de plaatsen), dan doen ze wat ze nu doen.
- Een oudere webversie waarvan een sessie vervangen is, toont zijn bestaande fout met de knop om
  opnieuw te proberen.

### 6.4 Nieuwe clients op een oudere server

Geen vlag, dus geen `DELETE` en het gedrag van nu bij `429`.

## 7. Beveiliging

- **Een andere gebruiker.** Teruggeven en vervangen filteren allebei op het subject van het
  accesstoken. De id van een streamsessie is niet geheim (hij staat in URL's); kennis van de id
  geeft via deze route niets.
- **Een andere login-sessie van dezelfde gebruiker.** Wordt nooit geraakt, niet door teruggeven en
  niet door vervangen. Een gestolen of vergeten toestel kan de stream op een ander toestel dus niet
  afbreken, en omgekeerd.
- **Een ingetrokken login-sessie.** Zijn accesstoken komt niet langs de middleware, dus hij kan
  niets teruggeven en niets vervangen. Zijn streamsessies zijn bij het intrekken al ingetrokken en
  worden in stap 2 opgeruimd voordat er geteld wordt.
- **Twee gelijktijdige aanvragen.** De rijvergrendeling uit stap 1 zet ze achter elkaar. De tweede
  ziet de sessie van de eerste en telt hem mee.
- **Geen orakel.** `DELETE` antwoordt altijd `204` (3.1). `POST` onthult niets nieuws: `details`
  noemde het aantal eigen actieve sessies al.
- **API-tokens.** De route volgt `createStreamSession`: wat daar mag, mag hier, met dezelfde binding
  aan de eigen sessie van het token.
- **Stroomoverzicht.** Een teruggegeven of vervangen sessie staat niet meer in `GET
  /stream-sessions`. De server logt het aantal vervangen sessies per aanvraag, zonder geheim.

## 8. Bewust niet

- Geen bescherming van een sessie met een lopende aanvraag tegen vervanging (4.2).
- Geen afbreken van een antwoord dat al loopt, niet bij teruggeven en niet bij vervangen.
- Geen vervanging over login-sessies of subjecten heen, ook niet voor een beheerder. Een beheerder
  die een stream wil beëindigen trekt de login-sessie in, zoals nu.
- Geen route om alle eigen streamsessies in één keer te beëindigen.
- Geen wijziging aan de TTL, aan de grens of zijn bereik (1 tot 32), aan de cookie of aan het
  streamtoken.
- Geen migratie.
- Geen automatische herhaling in Pleya Web na een vervangen sessie.
- De terugval van de app op het accesstoken bij andere fouten dan `429` blijft.

## 9. Negatieve controles die de bouw moet leveren

Elke controle is een test die rood wordt wanneer de genoemde regel uit de code wordt gehaald.
Servertests draaien uitsluitend tegen `pleya_server/scripts/test-db.sh`.

Server, vervangen:

1. Grens 1, tweede aanvraag vanuit dezelfde login-sessie: `200`, de eerste sessie opent niets meer.
   Zonder de regel: `429`.
2. Op de grens met alle sessies van een andere login-sessie van hetzelfde subject: `429`, en elke
   bestaande sessie opent nog. Zonder het filter op login-sessie wordt er een vervangen.
3. Twee gebruikers, elk op hun grens: een aanvraag van de een raakt geen sessie van de ander.
4. Precies genoeg: grens 3 en drie eigen sessies geeft na één aanvraag twee oude en één nieuwe.
5. Volgorde: de minst recent gebruikte gaat eerst; een sessie met een lopende aanvraag blijft staan
   zolang er een zonder is.
6. Bij `429` is er niets beëindigd, ook geen deel van de kandidaten.
7. Gelijktijdig: N aanvragen tegelijk voor één subject laten nooit meer dan de grens aan actieve
   sessies achter. Zonder de vergrendeling faalt deze test.
8. Een ingetrokken login-sessie: zijn streamsessies tellen niet mee en houden geen plaats bezet.
9. Een sessie zonder login-sessie wordt nooit vervangen.

Server, teruggeven:

10. Eigen sessie: `204`, daarna `401` op de bron, en de plaats is vrij.
11. Sessie van een andere gebruiker, van een andere login-sessie van dezelfde gebruiker, een
    onbekende id, een verlopen sessie en een ongeldige id: telkens `204` met dezelfde headers, en de
    vreemde sessie opent nog.
12. Zonder accesstoken en met een ingetrokken login-sessie: `401`, niets beëindigd.
13. Twee keer achter elkaar: twee keer `204`.
14. `TestScopeBoundaryAfterPS4` en `verify-local.sh` kennen de nieuwe route; het antwoord valideert tegen
    `openapi.yaml`; `scripts/check_protocol.sh` is groen.

App:

15. Met de vlag en `429`: geen afspeelresultaat, geen accesstoken in de headers van de speler, wel
    de melding met de grens. Zonder de wijziging start de speler met het accesstoken.
16. Zonder de vlag en `429`: het gedrag van nu.
17. Loslaten roept `DELETE` één keer aan; een wissel op dezelfde versie roept hem niet aan zolang
    het nieuwe resultaat de sessie houdt.
18. Een andere mislukte sessie valt nog terug op het accesstoken.
19. De melding in Pleya Verify op telefoon en tv, met beeld; alle talen aanwezig.
20. Plex, Jellyfin en lokaal: bestaande afspeeltests ongewijzigd groen.

Pleya Web:

21. Sluiten van de speler roept `DELETE` aan en leegt de cache voor die versie.
22. Een vervangen sessie geeft de bestaande fout met de knop, en geen herhaling vanzelf.

## 10. De terugweg

- Er is geen migratie en geen nieuwe opslag. Een server terugzetten naar de vorige image haalt de
  vlag weg; clients vallen dan vanzelf terug op het gedrag van nu (6.4).
- Sessies die een nieuwere server heeft uitgegeven blijven op de oudere geldig tot hun TTL.
- De app en Pleya Web hebben geen eigen schakelaar nodig: zonder vlag doen ze niets nieuws.
- Het contract gaat niet terug: de route en de vlag blijven beschreven, en een server zonder de vlag
  is een geldige server.

## 11. Risico's voor de review

- De teller van lopende aanvragen is nieuwe toestand in het geheugen. Een fout erin verandert alleen
  een volgorde, maar hij moet bij elk einde van een aanvraag dalen, ook bij een afgebroken
  verbinding.
- De rijvergrendeling op de gebruiker wacht achter andere schrijvers op dezelfde rij. De transactie
  is kort; de bouw meet dat een lopende stream er niet op wacht (het streampad schrijft niet naar
  de gebruiker).
- Een client die bij elke fout meteen een nieuwe sessie vraagt, kan binnen zijn eigen login-sessie
  sessies blijven vervangen. De schade blijft binnen die ene login-sessie; de bestaande rate limits
  gelden.
- Eén vlag voor twee dingen (3.2) is zuinig, maar koppelt ze voorgoed.
- De wissende cookie bij elke geldige id (3.1) is ongebruikelijk; het alternatief is niets wissen en
  de cookie laten verlopen.

## 12. Open vragen

1. Eén vlag of twee (3.2)?
2. Hoort de voorkeur voor sessies zonder lopende aanvraag in de contracttekst (5.1), of belooft het
   contract alleen "minst recent gebruikt" en is de rest een keuze van de server?
3. `429` zonder de vlag: het gedrag van nu houden (6.1), of ook daar een melding?
4. `DELETE` met een ongeldige id: `204` zoals voorgesteld, of `404` zoals andere routes met een
   ongeldige id?
5. Krijgt het werk een eigen regel in de masterlijst naast S14.7, met de tellingen die daarbij
   horen, zodra het venster opengaat?
