# Pleya Protocol v1

**Status:** specificatie, PS-1. Vastgesteld 18 augustus 2026.
**Hoort bij:** [docs/pleya-server-architecture.md](pleya-server-architecture.md), hoofdstuk 12.
**Contract:** [docs/pleya-protocol/v1/openapi.yaml](pleya-protocol/v1/openapi.yaml)
**Fixtures:** [docs/pleya-protocol/v1/examples/](pleya-protocol/v1/examples/)

Dit document beschrijft de grens tussen een Pleya-client en een Pleya Server. **Alles wat hier niet
in staat, mag een client niet aannemen.**

Een lezer moet hieruit een client kunnen bouwen zonder de servercode te zien. Dat is het
stopcriterium van deze fase en tegelijk de maatstaf waaraan elke zin hier is afgemeten.

> **`openapi.yaml` is contractueel leidend.** Dit document legt uit en motiveert; het OpenAPI-bestand
> is wat server en client testen. Waar de twee zouden botsen wint OpenAPI, en dan is dit document de
> fout. Reden voor die volgorde: losse JSON-schema's dekken alleen bodies, terwijl methode, pad,
> headers, authenticatieklasse, `Range`, `If-Range`, statuscodes en responseheaders net zo goed
> contract zijn. Juist die zijn het onderwerp van het streamen in hoofdstuk 11.

---

## 1. Wat deze versie wel en niet dekt

Deze specificatie beschrijft **het oppervlak dat nodig is tot en met PS-9**: ontdekken,
authenticeren, bladeren, zoeken, artwork, streamen, kijkstatus, en gebruikers, rollen,
bibliotheekrechten en sessiebeheer.

Wat er bewust niet in staat, met de fase die het introduceert:

| Oppervlak | Komt in |
| --- | --- |
| `POST /playback/plan` en de vorm van een afspeelplan | PS-6 |
| Transcode-sessies openen, pingen, verplaatsen, sluiten | PS-8 |
| Downloads | PS-10 |
| Verzamelingen en afspeellijsten | PS-9C |
| Kijkgeschiedenis, favorieten en waarderingen | PS-9P |
| Spoorvoorkeuren per gebruiker en per titel | PS-9T |

Die oppervlakken worden gespecificeerd in de fase die ze introduceert, binnen dezelfde v1-regels uit
hoofdstuk 3. Ruimte laten is iets anders dan invullen: `feature_level` bestaat vanaf dag één, de
foutdomeinen zijn uitbreidbaar, en een veld toevoegen mag altijd.

**Een client die vandaag tegen deze specificatie bouwt blijft werken tegen een server van morgen.**

---

## 2. Conventies

Deze gelden overal en worden niet per endpoint herhaald.

**Schrijfwijze.** Alle veldnamen op de lijn zijn `snake_case`. Zonder uitzondering, ook waar het
interne model van server of client een andere schrijfwijze draagt.

**Tijd.** Tijdstempels zijn RFC 3339 in UTC, met een `Z`-achtervoegsel: `2026-08-18T21:04:11Z`.

**Duur.** Altijd in milliseconden als geheel getal. Nooit seconden, nooit een kommagetal.

**Ids.** Voor een client zijn ids ondoorzichtige strings. Er mag niets uit worden afgeleid, ook niet
wanneer ze op iets herkenbaars lijken. Een pad is nooit een id.

**Lege lijsten.** Een lege lijst is `[]` en nooit `null`. Een veld dat niet van toepassing is
ontbreekt of is `null`; een lijst die leeg is bestaat wel.

**Sortering.** Expliciet in de aanvraag, met een gedocumenteerde default per resource.

**Onbekende velden.** Een client negeert velden die hij niet kent en mag daar niet op falen. Dit is
regel 1 uit hoofdstuk 3 en het is de reden dat die regel bestaat.

**Taal.** De specificatie is Engelstalig in zijn veldnamen en waarden. Enum-waarden zijn
kleine letters met liggende streepjes waar nodig, en zijn nooit vertaald.

**Geen backendwoorden.** Er staat geen Plex- of Jellyfin-term in enige veldnaam. Waar het interne
model van de client `viewOffsetMs`, `viewCount`, `leafCount` of `viewedLeafCount` draagt, heet het
hier `position_ms`, `play_count`, `episode_count` en `watched_episode_count`. Een mapper vertaalt;
het protocol volgt de client niet.

---

## 3. Versionering en compatibiliteit

Het pad draagt de majorversie: `/pleya/v1/...`.

Binnen v1 gelden zes regels. Ze staan hier zodat er niet over te discussiëren valt.

1. **Een nieuw optioneel veld in een antwoord is toegestaan.** Clients negeren velden die ze niet
   kennen en mogen daar niet op falen. Een antwoordveld dat erbij komt is nooit verplicht om te
   lezen: een client die het negeert blijft correct werken.
2. **Een veld hernoemen of verwijderen is niet toegestaan** binnen dezelfde major. Een vervangen veld
   blijft naast het nieuwe bestaan tot v2, met een `deprecated`-markering in deze specificatie.
3. **De betekenis van een bestaand veld wijzigen is niet toegestaan**, ook niet als het type gelijk
   blijft. Dat is de stilste vorm van breken.
4. **Een nieuw verplicht veld in een aanvraag is breken.** Dat geldt voor een querystringparameter
   net zo goed als voor een veld in een JSON-body, en ook wanneer de server een default zou kunnen
   invullen: een bestaande client stuurt het niet. Nieuwe aanvraagvelden zijn optioneel met een
   gedocumenteerde default die het oude gedrag reproduceert.
5. **Een aanvraagbody is gesloten.** Elk verzoekschema draagt `additionalProperties: false`, dus een
   server die een nieuw optioneel veld nog niet kent wijst het verzoek af in plaats van het veld
   stil te laten vallen. Dat is de bedoeling: een client die iets meestuurt hoort te weten of het
   aankomt. Zo'n veld gaat er daarom pas in nadat `capabilities` of `feature_level` zegt dat de
   server het kent.
6. **Een nieuwe enum-waarde is alleen toegestaan waar het veld unknown-safe is.** Welke velden dat
   zijn staat in 3.2. Bij elk ander enum-veld is een extra waarde breken, ook wanneer het schema
   formeel ruimer lijkt.

### 3.1 `feature_level` tegenover `capabilities`

De server draagt naast de majorversie een `feature_level` als geheel getal.

> **Feature level N betekent dat de implementatie alle protocolfeatures tot en met N begrijpt.** Het
> zegt niets over een serverversie, een buildnummer of een releasedatum, en het zegt niets over wat
> deze server daadwerkelijk aanbiedt.

Wat een server aanbiedt staat in `capabilities`, en **`capabilities` is altijd leidend**.

Een client mag nooit afleiden dat een functie bestaat omdat het feature level hoog genoeg is. De
enige geldige redenering is: staat de capability op `true`, dan is de functie er; anders niet.

`feature_level` is bruikbaar voor het omgekeerde geval: een client die vaststelt dat een server een
nieuwer veld niet zal begrijpen en daarom een oudere vorm stuurt.

Deze specificatie beschrijft **feature level 1**.

### 3.2 Welke enums unknown-safe zijn

Een gesloten enum in een antwoord is een belofte: de client kent elke waarde die hij kan krijgen en
mag er een keuze op bouwen zonder restgeval. Die belofte is bruikbaar, en daarom kost hij ook iets.
Een waarde toevoegen aan een gesloten enum breekt precies de clients die de belofte serieus namen.

Deze velden zijn **unknown-safe**. Daar mag binnen v1 een waarde bij komen, en een client die
de waarde niet kent doet wat in de derde kolom staat in plaats van te falen.

| Veld | Waar | Bij een onbekende waarde |
| --- | --- | --- |
| `auth.methods[]` | `GET /info` | de methode overslaan en er een kiezen die hij wel kent |
| `Library.kind` | bibliotheeklijst | de bibliotheek niet tonen |
| `Item.kind` | items, zoekresultaten, hubs | het item niet tonen |
| `SubtitleStream.format` | itemdetail | het spoor niet aanbieden |
| `MetadataMatchStatus.application_state` | matchstatus (9.4b) | behandelen als unknown zonder succesclaim |
| `Scan.state` | scanlijst en scandetail (venster 2, DEC-138) | de scan tonen als "onbekend" |
| `Job.state` | joblijst (venster 2, DEC-138) | de job tonen als "onbekend" |
| `Collection.visibility` | verzamelingen (venster 6 deel 1, S19) | de verzameling tonen als gedeeld, de waarde nooit terugsturen en de zichtbaarheid bij bewerken ongemoeid laten |

In `openapi.yaml` draagt elk enum-veld `x-unknown-safe`, met `true` of `false`, en
`scripts/check_protocol.sh` weigert een enum zonder die markering. Een nieuw enum-veld dwingt zo een
keuze af in plaats van er stilzwijgend een te erven.

Elk ander enum-veld is gesloten. Twee gevallen verdienen een aantekening:

- `profile` in `GET /info` blijft gesloten. Een client moet weten wat een profiel van hem verwacht
  voordat hij ertegen praat, dus een derde profiel is een feature level erbij, geen waarde erbij.
- De enums in een aanvraag (`sort`, `hub_id`, `explicit_action`, `cause`) zijn gesloten aan de kant
  van de client. Dat een server er later méér accepteert breekt niemand, minder accepteren wel. Een
  client stuurt alleen waarden die deze specificatie noemt. `explicit_action` kreeg bij het sluiten
  van poort 3 de waarde `playback_started` erbij, en dat is dus een **brekende** wijziging: hij zit
  achter `capabilities.watch_state_ownership`, en een client stuurt hem pas wanneer die vlag waar is.

---

## 4. Wie mag wat aanroepen

Elke endpoint draagt expliciet een van vier klassen. Er is geen impliciete regel en geen "wie het pad
kent mag het".

| Klasse | Betekenis |
| --- | --- |
| `public` | zonder authenticatie bereikbaar |
| `authenticated` | elke geauthenticeerde identiteit |
| `owner` | de eigenaar van de betrokken resource of sessie |
| `admin` | een beheerder |

Vóór PS-9 bestond er precies één identiteit, de server-owner, en vielen de vier klassen daarmee
samen. Vanaf PS-9 zijn ze echt uit elkaar: zie hoofdstuk 16 voor de vier rollen (`owner`, `admin`,
`member`, `restricted`) die achter `owner` en `admin` in deze tabel schuilgaan, en hoofdstuk 17 voor
sessies en intrekking.

---

## 5. Ontdekken

### `GET /pleya/v1/info`

Klasse: **`public`**.

Een client moet kunnen weten wat er aan de andere kant staat voordat hij een inlogpoging doet.
Precies daarom staat er zo weinig in.

```json
{
  "protocol": { "major": 1, "feature_level": 1, "profile": "full" },
  "server": {
    "id": "0198f2a1-7c3e-7b21-9f44-1c2d3e4f5a6b",
    "setup_accepts_name": true
  },
  "capabilities": {
    "browse": true,
    "search": true,
    "artwork": true,
    "watch_state": true,
    "watch_state_ownership": true,
    "watch_state_copy": true,
    "stream_sessions": true,
    "stream_session_end": true,
    "sessions": true,
    "api_tokens": true,
    "cookie_auth": true,
    "cookie_upgrade": true,
    "refresh_attempt": true,
    "administration": true,
    "mcp": false,
    "playback_plan": false,
    "transcode": false,
    "downloads": false,
    "live_tv": false,
    "realtime": false,
    "users": true,
    "item_activity": true
  },
  "auth": { "methods": ["password"], "setup_required": false }
}
```

`capabilities.item_activity` staat aan zodra `GET /items/{item_id}/activity` en de opt-out onder
`/users/me/activity-sharing` bestaan (14b). De twee komen samen onder één vlag: een server die
activiteit toont zonder dat iemand zijn eigen deel kan regelen is geen geldige toestand.

`capabilities.watch_state_copy` staat aan zodra de server `copy` op `WatchStateEvent` kent (14.1b).

`capabilities.users` staat aan zodra de server echte gebruikers kent (hoofdstuk 16);
`capabilities.sessions` staat aan zodra hij device-scoped sessies kent (hoofdstuk 17) en dus
`device_id`/`device_name` op `/auth/login` en `/auth/setup` verstaat.

`capabilities.administration` staat aan zodra het beheeroppervlak bestaat: `GET`/`PATCH /settings`
(17a), de vier routes onder `/server` (17b), `GET /stream-sessions` (17b.6) en `GET /audit` (17c.3).
Eén vlag voor die zes en niet zes vlaggen, want ze kwamen samen en het antwoord zou zes keer
hetzelfde zijn. De vlag is netheid en geen beveiliging: een client die hem niet ziet toont geen
beheer, en de server weigert los daarvan met `404` voor wie er niet bij mag (16.4, regel 16 tot en
met 26).

`capabilities.library_maintenance` staat aan zodra `POST /libraries/{id}/empty-trash` en
`POST /libraries/{id}/refresh-metadata` bestaan (17f, DEC-209). Een client zonder de vlag biedt op
deze server alleen de scan aan.

Drie vlaggen uit DEC-210 (C-05, 13 november 2026). `capabilities.watch_state_tree` zegt dat
`POST /items/{item_id}/watch-state` bestaat (14.1c); zonder de vlag markeert een client elke
aflevering apart. `capabilities.item_metadata_refresh` zegt dat `POST /items/{item_id}/refresh-metadata`
bestaat (17f). `capabilities.scan_schedule` zegt dat een bibliotheek voor klasse `admin`
`next_scan_at` draagt (17f).

`capabilities.media_delete` staat alleen aan als de beheerder het verwijderen van bestanden aanzette
en minstens één mediaroot bij het opstarten schrijfbaar bleek (17h, DEC-212). Afwezig is false, en
dan biedt een client verwijderen op deze server niet aan.

`capabilities.refresh_attempt` zegt dat `POST /auth/refresh` het optionele `attempt_id` kent (6.3,
17d.6, DEC-204). Afwezig is false, en dan stuurt een client het veld niet: de
body is gesloten, dus een server zonder de vlag weigert de hele aanvraag met `auth.token_invalid`, en
dat is geen oordeel over het token.

`capabilities.mcp` staat aan zodra het MCP-endpoint beschikbaar is. Het register bepaalt welke gecontroleerde operaties beschikbaar zijn. Transport, toolargumenten en audit staan in [het MCP-hoofdstuk](pleya-protocol-mcp.md).
Zolang hij uit staat draagt `Server.mcp` de vorm met `enabled: false`, en dat is een ander antwoord
dan een afwezig object: het eerste zegt dat de laag bestaat en uit staat, het tweede dat deze server
de vraag niet kent.

`server.setup_accepts_name` staat naast `server.id` en niet in `capabilities`, want het is geen
functie die aan of uit staat maar een eigenschap van één endpoint: `POST /auth/setup` neemt dan
`server_name` aan (6.1). Het staat op `Info` omdat het het enige veld is dat een client vóór het
inloggen moet weten, en het hangt aan de opslag: zonder `server_settings` is er niets om de naam in
te bewaren.

`server.id` is er om de server te herkennen tussen opgeslagen verbindingen. Verder staat er geen
gebruikersgegeven in, geen padnaam, en **geen servernaam, versie of buildnummer**. Die drie zijn
nuttig bij foutzoeken en staan daarom in `GET /pleya/v1/server`, achter authenticatie.

`profile` onderscheidt `minimal` van `full`. Een `minimal`-server draagt alleen `browse` en
`artwork`; het is de haak waaraan een deelserver later kan hangen zonder dat er een tweede protocol
ontstaat.

`auth.setup_required` is `true` zolang er nog geen eigenaar is aangemaakt. Een client toont dan het
setupscherm in plaats van het inlogscherm.

`capabilities` is de bron voor de capability-laag in de client. De vertaling is één mapper en geen
vertakking op backend. Een server die een functie uitzet is voor de client hetzelfde als een server
die hem nooit had.

---

## 6. Authenticatie

Authenticatie levert een kortlevend accesstoken en een langlevend refreshtoken. Het accesstoken gaat
mee in de `Authorization`-header als `Bearer`, **nooit in een querystring**, met één uitzondering die
in 6.4 staat.

### 6.1 `POST /pleya/v1/auth/setup`

Klasse: **`public`**, en uitsluitend zolang `auth.setup_required` waar is.

De eerste start van een server drukt een eenmalige setupcode af op de console. Er is geen
standaardwachtwoord en geen ingebouwd account.

```json
{ "setup_code": "K7M-2QX-91B", "username": "michel", "password": "...", "server_name": "Kelder" }
```

Antwoord: hetzelfde tokenpaar als 6.2. Een tweede aanroep geeft `auth.setup_already_completed`.

`server_name` is optioneel en alleen te sturen wanneer `info.server.setup_accepts_name` waar is; deze
body is gesloten, dus een oudere server wijst het veld af in plaats van het te negeren. Het is
dezelfde instelling als `Settings.server_name`, met dezelfde grenzen (17a.2): de server schrijft hem
weg, `GET /server` toont hem, en `GET /settings` noemt hem daarna met bron `db`. Zonder het veld
blijft de omgevingswaarde gelden, met bron `env`.

Het bestaat omdat setup het enige moment is waarop er nog geen beheerder is die `PATCH /settings` kan
doen, en een server die "Pleya" heet tot iemand hem hernoemt is precies het soort ding dat niemand
hernoemt. De naam wordt getoetst **vóór** de setupcode wordt ingewisseld: die code is eenmalig, dus
een naam die door de grens zakt mag hem niet opbranden. Een naam buiten zijn grens geeft
`settings.invalid_value` met het veld en de grens erbij.

### 6.2 `POST /pleya/v1/auth/login`

Klasse: **`public`**.

```json
{ "username": "michel", "password": "..." }
```

```json
{
  "access_token": "...",
  "refresh_token": "...",
  "token_type": "bearer",
  "expires_in_ms": 900000
}
```

Een onbekende gebruiker en een verkeerd wachtwoord geven hetzelfde antwoord, `auth.invalid_credentials`,
zodat het bestaan van een account niet lekt.

Inloggen kan `429 auth.rate_limited` geven. De grens per gebruikersnaam noemt de wachttijd in
`details.retry_after_ms`. Komt de aanvraag niet bij de wachtwoordcontrole omdat haar clientadres zijn grens
raakte, of omdat er binnen 3 seconden geen plek vrijkwam, dan staat ook `Retry-After` in het antwoord; bij de
wachttijdgrens is dat geen oordeel over het wachtwoord, en een client die later terugkomt wordt gewoon bediend.

**`device_id` en `device_name` zijn optioneel op zowel `/auth/login` als `/auth/setup`**, en alleen te
sturen wanneer `capabilities.sessions` waar is (hoofdstuk 17):

```json
{ "username": "michel", "password": "...",
  "device_id": "b3f1c9e0-...", "device_name": "iPhone van Michel" }
```

`device_id` is het `PreferenceDeviceId` van de client: stabiel, niet gesynchroniseerd, en geen
Plex-clientidentifier. Stuurt een client geen van beide, of kent hij de capability niet, dan krijgt de
sessie `device_id NULL` en een vaste plaatshouder als naam, hetzelfde gedrag als vóór PS-9.

`credential_mode` is een tweede optioneel veld, alleen te sturen wanneer `capabilities.cookie_auth`
waar is. Het bepaalt waar het refreshcredential heen gaat: in het antwoordlichaam, of in een
`HttpOnly`-cookie die JavaScript niet kan lezen. Hoofdstuk 17d beschrijft het volledig.

### 6.3 `POST /pleya/v1/auth/refresh`

Klasse: **`public`**, want het refreshtoken is zelf het bewijs.

```json
{ "refresh_token": "..." }
```

Het antwoord is een nieuw paar. **Het refreshtoken roteert bij elk gebruik** en het oude vervalt
onmiddellijk. Een tweede aanroep met hetzelfde refreshtoken geeft `auth.refresh_token_reused`, en de
server mag de hele keten dan ongeldig maken.

**Twee aanvragen tegelijk zijn geen hergebruik.** Komt een net geroteerd token binnen het respijtvenster
terug terwijl zijn opvolger nooit gebruikt is, dan was dat een verloren antwoord of een tweede tabblad: de
aanvrager krijgt een nieuw paar en de ongebruikte opvolger vervalt. Die vervallen opvolger kan zelf nog bij
de client aankomen, als zijn antwoord later binnenkomt dan dat van de herhaling. Hij is dan nooit
aangeboden, dus zolang de keten niet verder is, is zijn eerste aanbieding geen hergebruik, ook niet na het
venster: hij krijgt een nieuw paar en de kop die daarvoor wijkt vervalt definitief. Die aanbieding start één
keer een eigen venster. Een herhaling daarbinnen levert ook een nieuw paar, maar schuift het venster niet op,
en wat ervoor wijkt vervalt eveneens definitief. Daarna is een tweede aanbieding `auth.refresh_token_reused`.
De uitzondering geldt zo één generatie: een token dat voor een vervangen token wijkt, krijgt haar niet. Is de
keten wel verder, of biedt iemand een geweken kop aan, dan dragen twee partijen de sessie, en dan is het
`auth.refresh_token_reused`, ook binnen het venster. Twee tabbladen die een laat token samen aanbieden en de
antwoorden in omgekeerde volgorde ontvangen, houden zo een geweken kop over en loggen opnieuw in. Dit
verandert geen veld en geen code; het beperkt wanneer een bestaande uitkomst valt.

**Een verloren antwoord buiten het venster, met een bewijs in plaats van meer tijd.** Het venster
helpt alleen wie snel terugkomt. Een toestel dat in slaap valt terwijl het antwoord onderweg is, komt
uren later terug met het oude token, en dat is dan `auth.refresh_token_reused`. Onder
`capabilities.refresh_attempt` kan een client in tokenmodus daarom een eigen kenmerk meesturen:

```json
{ "refresh_token": "...", "attempt_id": "Zm9vYmFyYmF6cXV4MDEyMzQ1Njc4OQ" }
```

Roteert het token, dan bewaart de server de hash van dat kenmerk bij het oude token. Komt hetzelfde
token later terug met hetzelfde kenmerk, dan is het dezelfde poging: is de opvolger nooit aangeboden,
de sessie niet ingetrokken en het oude token zelf niet verlopen, dan krijgt de aanvrager een nieuw
paar, ook na uren of dagen. Zonder kenmerk, of met een ander kenmerk, verandert er niets aan de
alinea's hierboven. De regels, de grenzen en de toets aan hoofdstuk 3 staan in 17d.6.

Ook hier bestaat `credential_mode`. Draagt de aanvraag `{"credential_mode": "cookie"}`, dan komt het
oude refreshcredential uit de cookie en gaat het nieuwe er weer in, en blijft `refresh_token` uit
lichaam en antwoord. Met `cookie_upgrade` komt het oude uit het lichaam en gaat het nieuwe de cookie
in. Zie 17d.

**`429 auth.rate_limited` is geen sessieverlies.** De grens staat vóór de rotatie: er is niets
geroteerd of ingetrokken, het token en de cookie blijven geldig. Het antwoord draagt `Retry-After` in
hele seconden en `details.retry_after_ms`. Een client wacht die tijd en probeert het opnieuw met zijn
huidige token; hij logt niet uit en toont geen inlogscherm. De grens telt per sessie, zodat een lus in
één client geen ander toestel achter dezelfde NAT of tunnel raakt. Een al ingetrokken token telt per
token, want wie de kop van de keten houdt kan de emmer van de sessie leeg houden, en een dood token moet
`auth.refresh_token_reused` kunnen bereiken. Een token zonder sessie telt op het
clientadres, en dat komt alleen achter een vertrouwde proxy uit `X-Forwarded-For`
(`PLEYA_SERVER_TRUSTED_PROXIES`), rechts gelezen tot de eerste hop die geen proxy is. Bovenop die drie
telt de server per account de rijen die rotaties en herhalingen schrijven, elk in een eigen emmer: 120
achter elkaar en daarna twee per seconde, ongeacht het aantal sessies. Raakt een aanvraag die grens, dan
is het antwoord dezelfde 429 en is er niets geroteerd. Hergebruik van een token waarvan de opvolger al
gebruikt is schrijft geen rij en telt niet mee, dus `auth.refresh_token_reused` blijft daar bereikbaar.
Een herhaling telt wel mee. Zijn de herhalingen van het account op, dan krijgt ook een client die alleen
zijn antwoord kwijtraakte 429, en na het respijtvenster is zijn token hergebruik en sluit de sessie. Een
vervangen, nooit aangeboden token heeft geen respijtvenster en houdt 429 tot er weer ruimte is.

De wachttijd van één 429 blijft onder het respijtvenster van de rotatie: wie zijn antwoord kwijtraakte en
eerst een enkele 429 krijgt, valt na het wachten nog binnen dat venster. Bij herhaalde 429's geldt dat niet.

### 6.4 `POST /pleya/v1/auth/stream-token`

Klasse: **`authenticated`**.

Een externe speler kan geen header zetten. Voor dat geval bestaat een streamtoken dat in de URL mag.

```json
{ "version_id": "0198f2a1-..." }
```

```json
{ "stream_token": "...", "expires_at": "2026-08-18T21:09:11Z" }
```

Het token is **kortlevend en smal, niet eenmalig**. Een speler doet routinematig een `HEAD`, dan een
`GET` met `Range: bytes=0-`, dan losse ranges bij elke seek, plus retries na een netwerkhapering. Een
token dat na de eerste range vervalt breekt op de tweede.

Wat het wél draagt: geldig voor twee tot vijf minuten, gebonden aan één identiteit en één
mediaresource, en zonder enig recht op de rest van de API. Het is een capability-token voor bytes.

Verlopen tijdens een lange film is geen probleem voor een speler die zelf een nieuw token kan halen.
De bestaande verbinding loopt door, en voor een nieuwe range vraagt de client met zijn gewone
accesstoken een nieuw streamtoken op. Voor een `<video>`-element in een browser gaat dat niet op: dat
element bouwt zijn range-aanvragen uit de URL in `src`, en die kan de pagina niet per seek
herschrijven zonder hapering. Daarvoor bestaat 6.4a.

### 6.4a `POST /pleya/v1/auth/stream-session`

Klasse: **`authenticated`**. Aanwezig wanneer `capabilities.stream_sessions` waar is, en anders niet.

Een browser-streamsessie is een eigen, kortlevend object. De aanvraag noemt de versie:

```json
{ "version_id": "0198f2a1-..." }
```

Het antwoord draagt de niet-geheime helft, en de cookie draagt het geheim:

```json
{ "stream_session_id": "0198f2e1-b2c3-7000-8000-000000000009",
  "expires_at": "2026-08-21T22:41:00Z" }
```

```
Set-Cookie: pleya_ss_0198f2e1-b2c3-7000-8000-000000000009=<geheim>;
            HttpOnly; SameSite=Strict; Path=/pleya/v1/stream/
```

De media-URL wordt daarmee `GET /pleya/v1/stream/{version_id}?ss=<stream_session_id>`. **Het geheim
komt nooit in een URL**, en dus niet in browsergeschiedenis, logs of referrers, en JavaScript op de
pagina komt er niet bij.

**De cookienaam draagt de sessie-id, en dat is het hele punt.** Een cookie wordt geïdentificeerd door
naam, domein en pad, dus een tweede `Set-Cookie` met dezelfde drie waarden vervangt de eerste. Eén
vaste cookienaam zou betekenen dat twee tabbladen, picture-in-picture of het voorladen van de
volgende aflevering elkaars credential overschrijven, waarna de eerste stream op zijn volgende seek
breekt. `Path` lost dat niet op: dat beperkt alleen bij welke aanvragen de cookie meegaat en is geen
securitygrens.

De server valideert per aanvraag vijf dingen: er is een cookie met die naam, het geheim klopt in een
constant-time vergelijking, het geauthenticeerde subject klopt, de binding aan `version_id` klopt, en
de sessie is niet verlopen of ingetrokken. Verlengen zet uitsluitend die ene cookie opnieuw, dus
sessies roteren onafhankelijk van elkaar.

**De grens telt toestellen die kijken.** Een server zonder `capabilities.stream_session_end` staat
ten hoogste acht actieve sessies per subject toe en weigert de negende met
`session.stream_session_limit`. Een server met die vlag telt toestellen. Een toestel is een
login-sessie; een andere login-sessie van hetzelfde subject met hetzelfde `device_id` is hetzelfde
toestel. Een sessie is in gebruik als hij korter dan drie minuten geleden is aangemaakt of gebruikt;
gebruik is het begin of het einde van een aanvraag en elk verstuurd deel van een lopend antwoord.
Een toestel kijkt als het een sessie in gebruik heeft, en ten hoogste `max_stream_sessions`
toestellen van één subject kijken tegelijk. De grens telt alleen toestellen die een streamsessie
gebruiken; een aanvraag met een streamtoken of een accesstoken telt niet mee.

De server telt alleen bij `POST /auth/stream-session`. Kijkt het toestel van de aanvraag al, dan
krijgt het de sessie altijd: wie de volgende titel start hoeft niet te wachten tot een oude sessie
vervalt. Kijkt het nog niet en kijken er al zoveel andere toestellen als de grens toelaat, dan
weigert de server met `session.stream_session_limit` en beëindigt hij niets; `details.active` is het
aantal andere toestellen dat kijkt of waarvan de server de sessies op dat moment niet kon
beëindigen. Om plaats te maken beëindigt de server alleen sessies van een toestel van hetzelfde
subject dat niet kijkt, en niet meer dan nodig; lukt dat niet, dan weigert hij met dezelfde code en
beëindigt hij niets. Een sessie van een ander subject of van een ander toestel dat kijkt wordt nooit
beëindigd om plaats te maken: dat zou iemand midden in een film afbreken, en dat is erger dan een
geweigerde stream. Een toestel heeft ten hoogste acht sessies, omdat browsers het aantal cookies per
domein begrenzen; een volgende vervangt een sessie van datzelfde toestel, naar keuze van de server.
Een beëindigde sessie opent geen nieuwe aanvraag meer (`auth.token_invalid`); een client die de bron
nog nodig heeft, vraagt een nieuwe sessie aan. Een client die zijn plaats wil houden terwijl er geen
aanvraag loopt, gebruikt de sessie minstens één keer per minuut.

**De eigen sessie teruggeven.** `DELETE /auth/stream-session/{stream_session_id}` (klasse
`authenticated`, alleen onder `capabilities.stream_session_end`) beëindigt een sessie als alle drie
waar zijn: hij bestaat en is nog actief, hij hoort bij het subject van het accesstoken, en hij is
geopend vanuit dezelfde login-sessie als deze aanvraag; een andere login-sessie met hetzelfde
`device_id` telt hier niet. Het antwoord is altijd `204`, ook als de sessie niet bestond, al
verlopen was, van een ander was of de id ongeldig is, zodat de route niet verraadt of een sessie
bestaat. Bij een geldige id wist het antwoord de cookie `pleya_ss_<stream_session_id>` met dezelfde
kenmerken als bij het aanmaken. De cookie van de sessie is voor deze route niet nodig en reist niet
mee. Een antwoord dat al loopt wordt niet afgebroken; de route raakt geen login-sessie, geen
kijkstatus en geen omzetsessie.

**Wat dit op een LAN kost, hardop.** Op `http://nas:8832` is er geen secure context, dus `Secure` is
niet te zetten en het geheim reist in klare tekst over het lokale netwerk. Dat is niet slechter dan
het streamtoken in de querystring, en het is beter op het punt hierboven. `HttpOnly` is geen
versleuteling en wordt hier ook niet als zodanig gepresenteerd.

Het streamtoken uit 6.4 verdwijnt hiermee niet. Externe spelers delen geen cookiejar met de browser;
de twee mechanismen staan naast elkaar en bedienen twee verschillende clients.

### 6.4b `POST /pleya/v1/auth/logout`

Klasse: **`authenticated`**.

Geen aanvraagbody en geen antwoordbody: `204 No Content`. Trekt uitsluitend de sessie in waarvan het
accesstoken op deze aanvraag de `sid` draagt, dus **alleen het huidige toestel**.

Dit is nadrukkelijk geen vervanging van `DELETE /pleya/v1/sessions/{id}` uit hoofdstuk 17: een ander
toestel uitloggen kan met dit endpoint niet.

### 6.5 De bootstrap-identiteit

**Vóór PS-9** bestond er precies één identiteit: de server-owner, aangemaakt met de setupcode. Er
waren geen gebruikers, geen profielen, geen rollen en geen bibliotheekrechten.

Op de lijn is die identiteit zichtbaar als een `subject`: een ondoorzichtige string die in het
accesstoken zit en die de client nooit hoeft te lezen. Een client stuurt hem nergens mee. **Vanaf
PS-9** wijst `subject` naar een rij in de `users`-tabel (hoofdstuk 16) in plaats van naar de enige
identiteit, zonder dat er aan deze specificatie iets verandert: dezelfde tokens, dezelfde endpoints.
Dat is de reden dat de vier autorisatieklassen uit hoofdstuk 4 al vóór PS-9 uit elkaar stonden.

**Welke persistente auth-state een server tot PS-9 mocht hebben.** Deze specificatie schreef geen
tabellen voor, maar wel het minimum en het maximum, zodat een implementatie het contract kon
waarmaken zonder alsnog protocol te ontwerpen:

| Nodig | Waarom |
| --- | --- |
| één credential-record: gebruikersnaam plus een wachtwoordhash | om `POST /auth/login` te beantwoorden |
| een ondertekensleutel voor tokens | om accesstokens te kunnen uitgeven en verifiëren |
| per uitgegeven refreshtoken: een identificatie, een vervalmoment en een ingetrokken-vlag | om rotatie en hergebruikdetectie te kunnen doen |
| de setupcode, niet leesbaar bewaard, plus de vlag of setup al gedaan is | om `setup_required` te kunnen beantwoorden |

Meer niet, tot PS-9. **Geen `users`-tabel en geen `sessions`-tabel** vóór die fase: die dragen rollen,
rechten en apparaatbeheer, en die alvast aanleggen omdat er toch tokens nodig waren was precies de
drift die hoofdstuk 23.1 verbiedt. Vanaf PS-9 bestaan beide tabellen wel, en hoofdstuk 16 en 17
beschrijven wat ze op de lijn betekenen; de vier eigenschappen hieronder blijven onveranderd gelden,
ook met die twee tabellen erbij.

1. **De setupcode is kortlevend en eenmalig.** Hij vervalt bij de eerste geslaagde inwisseling, en
   daarnaast na een korte tijd vanzelf. Zolang hij persistent staat, staat hij er niet leesbaar in:
   de server hoeft hem alleen te vergelijken, dus een hash is genoeg.
2. **Een refreshtoken is een ondoorzichtig geheim en de server bewaart het niet.** Wat er in de
   database staat is een identificatie die niet naar het token terug te rekenen is, plus het
   vervalmoment en de ingetrokken-vlag. Rotatie met hergebruikdetectie is alleen iets waard als een
   databasedump geen bruikbaar token oplevert.
3. **Het wachtwoord wordt gehasht met Argon2id, en de gebruikte parameters staan in de hash zelf**,
   in PHC-vorm. Verifiëren leunt daarmee nergens op de configuratie: die noemt alleen wat er vandaag
   voor een nieuwe hash geldt. Parameters gaan omhoog naarmate hardware sneller wordt, en dat hoort
   geen schemawijziging te vragen. Ligt de opgeslagen hash onder de huidige instelling, dan hasht de
   server bij de eerstvolgende geslaagde login opnieuw.
4. **De ondertekensleutel leeft alleen in de eigen persistente `/data` van Pleya**, met restrictieve
   bestandsrechten, en dus niet in Postgres en niet in Git. Hij wordt bij de eerste start
   gegenereerd. Een sleutel die naast de data ligt die hij beschermt scheidt niets: een databasedump
   mag geen sessies opleveren, en dat is precies wat deze regel koopt.

### 6.6 `GET /pleya/v1/server`

Klasse: **`authenticated`**.

Het tweede antwoord waar 5 naar verwijst.

```json
{
  "id": "0198f2a1-7c3e-7b21-9f44-1c2d3e4f5a6b",
  "name": "Zolder",
  "version": "0.2.0",
  "started_at": "2026-08-18T19:25:33Z"
}
```

---

## 7. Fouten

Eén vorm voor elke fout.

```json
{
  "error": {
    "code": "library.version_multifile",
    "message": "This version consists of more than one file",
    "retryable": false,
    "details": { "version_id": "0198f2a1-..." }
  }
}
```

**De code is het contract; het bericht is voor logs en niet voor de UI.** Een client vertaalt codes
naar tekst en mag nooit op de tekst matchen. De HTTP-status draagt de grofmazige categorie, de code
de precieze reden.

`retryable` is een expliciet veld en geen afleiding uit de status, omdat een `503` soms wel en een
`409` soms niet te herhalen is.

Codes zijn gegroepeerd per domein. Uitbreiden mag; de betekenis van een bestaande code wijzigen niet.

De domeinlijst zelf is ook niet gesloten, maar groeit alleen wanneer een protocolvenster dat met
zoveel woorden zegt. `settings` en `server` kwamen erbij met venster 1 (DEC-135 en DEC-136). `job` kwam erbij met
venster 2 (DEC-138), toen S2.4 `job.not_cancellable` ging sturen. Een
client die een domein niet kent behandelt de code als onbekend en toont een generieke melding; hij
takt nooit op het domein. Codes die een client zelf verzint horen niet in dit register: de webclient
draagt `client.transport` en `client.malformed_response`, die komen nooit over de lijn, en het
contract keurt ze af.

### 7.1 Coderegister

| Code | HTTP | `retryable` | Betekenis |
| --- | --- | --- | --- |
| `auth.invalid_credentials` | 401 | nee | gebruiker onbekend of wachtwoord fout |
| `auth.token_expired` | 401 | nee | accesstoken verlopen, ververs het |
| `auth.token_invalid` | 401 | nee | token onleesbaar, ingetrokken of niet voor deze resource |
| `auth.refresh_token_reused` | 401 | nee | een al gebruikt refreshtoken kwam terug |
| `auth.setup_required` | 409 | nee | er is nog geen eigenaar aangemaakt |
| `auth.setup_already_completed` | 409 | nee | er is al een eigenaar |
| `auth.setup_code_invalid` | 401 | nee | de setupcode klopt niet |
| `auth.rate_limited` | 429 | ja | te veel pogingen, zie `retry_after_ms` in `details`; `POST /auth/refresh` zet daarnaast `Retry-After`, zie 6.3, en `POST /auth/login` alleen in de twee gevallen uit 6.2 |
| `library.not_found` | 404 | nee | bibliotheek, item of versie bestaat niet, of niet voor u |
| `library.scan_in_progress` | 409 | ja | de gevraagde bewerking botst met een lopende scan |
| `library.cursor_invalid` | 400 | nee | de cursor is onleesbaar of hoort bij een andere sortering |
| `library.search_query_empty` | 400 | nee | `q` ontbreekt of is leeg |
| `library.version_multifile` | 409 | nee | deze versie bestaat uit meer dan één bestand, zie 11.4 |
| `playback.version_unavailable` | 409 | ja | het bestand is er wel maar nu niet te lezen |
| `playback.range_not_satisfiable` | 416 | nee | de gevraagde range valt buiten het bestand |
| `playback.not_playable` | 415 | nee | deze versie is niet zonder bewerking te leveren |
| `playback.selection_invalid` | 400 | nee | de gevraagde kwaliteit, audio, ondertitel of startpositie past niet bij deze versie |
| `playback.transcode_busy` | 503 | ja | alle omzetsessies zijn bezet |
| `playback.transcode_failed` | 502 | nee | de omzetting leverde geen speelbare uitvoer |
| `memory.invalid` | 400 | nee | ongeldige geheugensnapshot, geen inhoud in foutbody |
| `memory.not_permitted` | 403 | nee | geen eigen volwassen sessiebearer |
| `memory.too_large` | 413 | nee | geheugenaanvraag groter dan 256 KiB |
| `memory.conflict` | 409 | nee | base_revision is niet de huidige revision |
| `memory.epoch_changed` | 409 | nee | wis- of herstelgrens veranderde, opnieuw lezen |
| `memory.deleted` | 409 | nee | eerder gewist feit-id opnieuw aangeboden |
| `memory.limit_reached` | 409 | nee | meer dan 200 feiten |
| `memory.duplicate` | 409 | nee | dubbele id of valueKey in de snapshot |
| `library.personal_invalid` | 400 | nee | een waardering, spoorvoorkeur of keuze voor activiteit die niet te bewaren is, zie `details.field` |
| `library.list_invalid` | 400 | nee | een verzameling, afspeellijst of itemlijst die niet te bewaren is, zie `details.field` |
| `library.list_not_owner` | 403 | nee | de lijst is zichtbaar, maar alleen de eigenaar mag hem wijzigen |
| `library.list_share_not_permitted` | 403 | nee | alleen `owner` en `admin` delen een verzameling |
| `library.list_conflict` | 409 | nee | `base_revision` op `PUT .../items` is niet meer de huidige revisie; die staat in `details.revision` |
| `library.download_not_permitted` | 403 | nee | de bibliotheek is zichtbaar maar het recht `download` ontbreekt |
| `library.download_not_ready` | 409 | ja | de download is nog `preparing`, probeer het zo opnieuw |
| `library.download_changed` | 409 | nee | het bestand veranderde na het uitrekenen van de SHA-256, vraag een nieuwe download |
| `library.delete_not_permitted` | 403 | nee | de bibliotheek is zichtbaar, maar de aanvrager is geen owner of admin met het recht `manage` (17h) |
| `library.media_delete_unavailable` | 409 | nee | verwijderen staat uit (`details.reason` `disabled`), de opslag van het item is niet schrijfbaar gemount (`read_only`) of overlapt met die van een andere bibliotheek (`root_overlap`); er is niets gewist (17h) |
| `library.media_delete_incomplete` | 409 | nee | een of meer bestanden bleven staan; `details` zegt wat wel en niet weg is (17h) |
| `playback.file_corrupt` | 422 | nee | een omzetting mislukte en een tweede analyse van de bron ook: het bestand zelf is stuk (faalpad "kapot bestand", S25.5) |
| `server.maintenance` | 503 | ja | de server zet een back-up terug en neemt niets aan tot hij herstart is (S25.3) |
| `server.database_unavailable` | 503 | ja | de database is niet bereikbaar (faalpad "database weg", S25.5); een query die fout is blijft `server.internal` |
| `server.backup_busy` | 409 | ja | er wacht of loopt al een back-up of hersteltest |
| `server.backup_not_restorable` | 409 | nee | de back-up is niet geslaagd of verdwenen, van een nieuwer schema dan deze server, of de sleutel past niet op zijn geheimen; `details.reason` is `status`, `schema_newer`, `key` of `unreadable` |
| `storage.unavailable` | 503 | ja | de opslag achter deze resource is niet bereikbaar |
| `storage.full` | 507 | nee | de server kan niet schrijven |
| `session.invalid` | 400 | nee | onbekende of afgesloten kijksessie |
| `session.stream_session_limit` | 429 | nee | er kijken al zoveel toestellen van dit subject als de grens toelaat |
| `auth.user_not_found` | 404 | nee | de gebruiker bestaat niet, of niet voor u; zie hoofdstuk 16 |
| `auth.username_taken` | 409 | nee | die gebruikersnaam is al in gebruik |
| `auth.owner_immutable` | 409 | nee | de owner kan niet verwijderd of gedegradeerd worden |
| `auth.session_not_found` | 404 | nee | de sessie bestaat niet, of niet voor u; zie hoofdstuk 17 |
| `auth.permission_not_allowed` | 409 | nee | de rol van het doel verbiedt deze trede: `restricted` krijgt nooit `manage`. `details` draagt `permission` en `role` |
| `auth.scope_exceeds_role` | 400 | nee | het gevraagde bereik van een API-token komt boven de rol van de eigenaar uit; `details` draagt `scope` en `role`. `400` en geen `409`: er is geen toestand die dit verzoek in de weg zit en later anders kan zijn, het verzoek zelf klopt niet |
| `auth.scope_insufficient` | 403 | nee | een API-token onder bereik `admin` op een route die eigen geschiedenis of lijsten wijzigt, zie 17c.2; `details.scope` noemt het bereik van het token |
| `auth.origin_rejected` | 403 | nee | een aanvraag in cookiemodus komt van een origin die deze server niet toestaat, of draagt helemaal geen `Origin`. Alleen op `POST /auth/login` en `POST /auth/refresh`, en alleen op het cookiepad; zie 17d.4 |
| `auth.device_key_invalid` | 400 | nee | `POST /companion/ticket` kreeg een `device_key` die geen publieke Ed25519-sleutel in base64url zonder opvulling is (DEC-207) |
| `settings.invalid_value` | 400 | nee | een waarde in `PATCH /settings` valt buiten zijn grens; `details` draagt veld en grens |
| `server.confirm_mismatch` | 409 | nee | een destructieve handeling zonder de juiste bevestiging; `details.expected` zegt welk woord er moet staan. Voor S1.3 is dat `POST /server/rotate-signing-key` met `confirm: "rotate"` |
| `server.internal` | 500 | nee | de handler liep op een fout die hij niet had voorzien; `details.request_id` verwijst naar de logregel. `nee` en niet `ja`: het contract dwingt een boolean af waar "onbekend" het eerlijke antwoord is, en een deterministische panic die als herhaalbaar binnenkomt levert een client op die precies het verzoek blijft sturen dat de server omver duwde |
| `library.slug_taken` | 409 | nee | `POST /libraries`: de titel vereenvoudigt tot een slug die al bestaat, van een andere aanvraag of van een bibliotheek uit `PLEYA_SERVER_LIBRARIES` (S2.2) |
| `library.not_empty` | 409 | nee | `PATCH /libraries/{id}`: `kind` mag alleen wisselen als de bibliotheek geen enkel item draagt (S2.2) |
| `library.config_managed` | 409 | nee | `PATCH` of `DELETE /libraries/{id}`: de bibliotheek komt uit `PLEYA_SERVER_LIBRARIES` en moet via die configuratie worden gewijzigd; de API mag haar catalogusdata niet losmaken of wissen |
| `library.not_config_managed` | 409 | nee | `POST /libraries/{id}/adopt` op een bibliotheek die al van de database is; er is niets over te nemen en niets te herstellen (S2.5) |
| `library.confirm_mismatch` | 409 | nee | `DELETE /libraries/{id}` zonder of met een foute `confirm`; `details.expected` draagt de titel die er had moeten staan. Een eigen code naast `server.confirm_mismatch` (die blijft voor `POST /server/rotate-signing-key`), zodat een client niet op het pad hoeft te kijken om te weten welk woord verwacht wordt (K rij 16, S2.2) |
| `storage.root_not_offered` | 400 | nee | `POST` en `PATCH /libraries`: een `root_path` overlapt met een bestaande root of met een andere root in dezelfde aanvraag, valt niet onder een van de mounts uit `PLEYA_SERVER_MEDIA_DIRS` (S2.3, hoofdstuk 17e.4), of de aanvraagbody zelf is onleesbaar |
| `job.not_cancellable` | 409 | nee | de job is al afgerond, of dezelfde dedupe-sleutel staat al in de wachtrij; `details.reason` zegt welke |
| `library.invalid_override` | 400 | nee | Ongeldige gesloten typed metadata-veldbewerking; geen gedeeltelijke write |
| `library.override_source_unavailable` | 409 | ja | Actuele onderliggende bron niet bewezen; lock en waarde behouden |
| `library.artwork_invalid` | 400 | nee | Ongeldige gesloten artworkkeuze |
| `library.artwork_stale` | 409 | nee | Item/rol/bron of pinkeuze gewijzigd; kandidaten opnieuw laden |
| `library.artwork_source_unavailable` | 503 | ja | Gekozen bron niet beschikbaar; pin behouden |
| `library.artwork_source_changed` | 409 | nee | Bronbytes wijken af van gekozen SHA; pin behouden |
| `library.artwork_image_invalid` | 502 | nee | Bron is geen ondersteunde begrensde afbeelding |
| `library.invalid_match` | 400 | nee | `PUT /items/{id}/metadata-match`: `external_id` is geen positief geheel getal tot tien cijfers, of de body is geen gesloten `{external_id}`; een geweigerde poging staat als `denied` in het audit (S22.5) |
| `library.filter_invalid` | 400 | nee | `GET /libraries/{id}/items`: een filterparameter heeft een onbekende of onmogelijke waarde (`watch`, `resolution`, een jaar buiten 1800 tot 2200 of niet vier cijfers, `year_from` na `year_to`, een `audio_language` die geen drie letters is, of meer dan vijftig waarden); `details.parameter` noemt de parameter en `details.value` de waarde (venster 3, D1) |

`auth.permission_not_allowed` is de ene code in het `auth.`-domein die geen `404` is, en dat is geen
gat in de regel hieronder. Die regel verbergt het bestaan van iets dat de aanvrager niet mag zien;
hier mag de aanvrager, een beheerder, de gebruiker en de bibliotheek allebei al zien, en is alleen de
combinatie verboden. Zie 16.3.

`auth.origin_rejected` is de tweede uitzondering, en op een andere grond. De regel hieronder
verbergt het bestaan van een **resource**; hier is de resource `POST /auth/refresh`, klasse `public`,
en het bestaan ervan staat in deze specificatie. Er valt niets te verbergen. Wat geweigerd wordt is
niet een identiteit maar een **herkomst**, en die weigering moet leesbaar zijn: een `404` zou een
legitieme webclient met een verkeerd ingestelde `web_origin` vertellen dat het endpoint niet bestaat,
en dan zoekt een beheerder in de verkeerde helft van zijn opstelling. Zie 17d.4.

**`404` en niet `403`, overal.** Een resource die u niet mag zien bestaat voor u niet, ook niet in
zoekresultaten en ook niet als u het id raadt. Dat gold vóór PS-9 al als regel, hoewel er toen nog
maar één identiteit was; vanaf PS-9 is de regel voor het eerst echt te toetsen, en `auth.user_not_found`
en `auth.session_not_found` volgen hem net zo goed als `library.not_found`. De volledige
autorisatiematrix staat in hoofdstuk 16.4.

Het domein `session.` is gereserveerd voor de **kijksessie** (hoofdstuk 14, `session_id` in
`WatchStateEvent`) en de **browser-streamsessie** (6.4a): `session.invalid` en
`session.stream_session_limit`. De sessies uit hoofdstuk 17 (login/device-sessies) zijn een ander
begrip en gebruiken daarom bewust het domein `auth.`, niet `session.`, om verwarring tussen de twee
te voorkomen.

---

## 8. Pagination

Cursor-gebaseerd, niet offset-gebaseerd. Een offset over een bibliotheek die tijdens het bladeren
verandert slaat items over of toont ze dubbel, en dat is precies wat er gebeurt tijdens een scan.

```
GET /pleya/v1/libraries/{id}/items?limit=100&cursor=<opaque>
```

```json
{
  "items": [],
  "next_cursor": null,
  "total_estimate": 4821
}
```

`limit` is optioneel met een default van 100 en een maximum van 500. Een hogere waarde wordt naar het
maximum teruggebracht en is geen fout.

De cursor is ondoorzichtig voor de client en codeert serverzijdig de sorteersleutel plus het id van
het laatste item. Een cursor die bij een andere sortering hoort geeft `library.cursor_invalid`; hem
opnieuw beginnen is dan de juiste reactie.

`next_cursor` is `null` op de laatste pagina.

`total_estimate` is expliciet een schatting, zodat een UI een scrollbar kan tekenen zonder dat de
server een dure telling per pagina doet. Een client toont het nooit als exact aantal.

---

## 9. Bibliotheken en items

### 9.1 Soorten

`kind` op een item is een van: `movie`, `show`, `season`, `episode`.

Een `show` heeft `season`-kinderen, een `season` heeft `episode`-kinderen, een `movie` heeft geen
kinderen. Andere soorten bestaan in deze versie niet.

`kind` op een bibliotheek is `movies` of `shows`.

### 9.2 `GET /pleya/v1/libraries`

Klasse: **`authenticated`**. Niet gepagineerd; een huishouden heeft er een handvol.

```json
{
  "items": [
    { "id": "0198f2a1-...", "title": "Films", "kind": "movies", "item_count": 14, "permission": "download" },
    { "id": "0198f2a2-...", "title": "Series", "kind": "shows", "item_count": 112, "permission": "view" }
  ]
}
```

`permission` is het eigen recht van de aanvrager, een waarde uit de gesloten ladder `view`, `download`,
`manage`; owner en admin krijgen `manage`. Een optioneel veld: een oudere server laat het weg, en dan
zegt de afwezigheid niets over het recht. Een client gebruikt het om een knop weg te laten, de server
toetst het recht bij elke aanvraag zelf.

### 9.3 `GET /pleya/v1/libraries/{library_id}/items`

Klasse: **`authenticated`**. Gepagineerd volgens hoofdstuk 8.

Parameters: `limit`, `cursor`, `sort` en de filters hieronder. `sort` is een van `title`,
`added_at`, `year`, `last_played_at`, `duration`, elk met een voorafgaand minteken voor de omgekeerde
volgorde. De default is `title` voor `movies` en `shows`. `last_played_at` en `duration` bestaan
alleen onder `capabilities.filters`. Een item zonder waarde (geen jaar, geen duur, nooit gekeken)
staat in beide richtingen achteraan. `last_played_at` is het laatste moment waarop de aanvrager
voortgang op het item boekte (bij een serie: op een van haar afleveringen).

Een bibliotheek van soort `shows` levert **uitsluitend items met `kind: "show"`**. Seizoenen en
afleveringen bereikt u via 9.5.

**Filters** (venster 3, pakket D1; alleen onder `capabilities.filters`, een oudere server negeert ze
stil en een client stuurt ze dan niet). Binnen één herhaalde parameter geldt OF, tussen parameters
EN.

| Parameter | Waarde | Betekenis |
| --- | --- | --- |
| `genre` | herhaalbaar, tekst | een van de genres, zonder hoofdletters; de dekkingspoort (S4.2) bepaalt alleen of de server genres toont en als facet aanbiedt, het filter werkt ook met de poort dicht |
| `year` | herhaalbaar, vier cijfers | productiejaar, 1800 tot en met 2200 |
| `year_from`, `year_to` | vier cijfers | bereik, inclusief; `year_from` niet na `year_to` |
| `watch` | `unwatched`, `in_progress`, `watched` | voor de aanvrager; `unwatched` bevat ook wat half bekeken is, `in_progress` is de deelverzameling met voortgang. Bij een serie telt de som van haar afleveringen: alle gezien is `watched`, een deel gezien of begonnen is `in_progress`, en `unwatched` is elke serie die niet helemaal gezien is, ook een serie zonder afleveringen |
| `content_rating` | herhaalbaar, tekst | kijkwijzer zoals op `Item`, zonder hoofdletters |
| `audio_language` | herhaalbaar, twee of drie letters | `nl`, `nld` en `dut` zijn dezelfde taal; de server zet om naar ISO 639-2/B zoals de facetten (`dut`, `eng`), `und` en onbekende codes zijn een fout; een film telt mee met een geluidsspoor van een van zijn versies, een serie met een spoor van een van haar afleveringen |
| `applied_external_id` | `tmdb:<getal>` | alleen onder `capabilities.applied_external_identity`; uitsluitend werkelijk gepubliceerde identiteit (9.4b), nooit tegelijk met `external_id` (400); cursor bindt filtersoort en waarde, lege uitkomst is geen bewezen afwezigheid |
| `external_id` | `tmdb:<getal>` | de titels met dit bewezen providernummer (9.4a); alleen onder `capabilities.external_id_lookup`, een oudere server negeert de parameter stil en levert de hele bibliotheek. Telt een film in een `movies`- en een serie in een `shows`-bibliotheek, dus de rechten van de bibliotheek gelden gewoon |
| `resolution` | herhaalbaar, `sd`, `hd`, `fhd`, `uhd` | de klasse van het videospoor, op breedte of hoogte: `uhd` vanaf 3200 of 2000, `fhd` vanaf 1800 of 1000, `hd` vanaf 1200 of 700, anders `sd`. Een letterboxfilm van 1920x804 is dus `fhd` |

Een waarde die de server niet kan uitvoeren is `400 library.filter_invalid` met `details.parameter`
en `details.value`, en geen stil genegeerd filter. Meer dan vijftig waarden in één parameter telt als
zo'n fout. De `cursor` hoort bij één sortering **en** één filterset: dezelfde cursor met andere
filters is `library.cursor_invalid`.

### 9.3a `GET /pleya/v1/libraries/{library_id}/facets`

Klasse: **`authenticated`**, met dezelfde bibliotheekautorisatie als 9.3. Alleen onder
`capabilities.filters`. Het antwoord telt alle films of series van de bibliotheek, past de filters van
9.3 niet toe, en geeft per facet de waarden met het aantal titels dat ze draagt:

```json
{
  "genres": [{ "value": "Drama", "count": 41 }],
  "years": [{ "value": "2023", "count": 9 }],
  "content_ratings": [{ "value": "16", "count": 22 }],
  "audio_languages": [{ "value": "dut", "count": 19 }],
  "resolutions": [{ "value": "uhd", "count": 11 }, { "value": "fhd", "count": 48 }],
  "watch": { "unwatched": 57, "in_progress": 4, "watched": 15 }
}
```

`value` is altijd tekst, ook bij een jaar. Een genre of kijkwijzer staat in de schrijfwijze die het
vaakst voorkomt; het filter vergelijkt zonder hoofdletters. `years` loopt van nieuw naar oud,
`resolutions` van hoog naar laag en kan groeien (een client toont een onbekende klasse zonder hem te
herkennen). `watch` geldt voor de aanvrager. Het genrefacet is een lege lijst zolang de dekkingspoort
van de bibliotheek dicht staat.

### 9.4 `GET /pleya/v1/items/{item_id}`

Klasse: **`authenticated`**.

```json
{
  "id": "0198f2b0-1111-7000-8000-000000000001",
  "kind": "movie",
  "title": "Grease",
  "sort_title": "Grease",
  "year": 1978,
  "added_at": "2026-06-18T21:34:02Z",
  "duration_ms": 6720000,
  "parent_id": null,
  "index": null,
  "artwork": { "poster_id": "0198f2c0-...", "backdrop_id": null },
  "versions": [
    {
      "id": "0198f2b1-2222-7000-8000-000000000001",
      "container": "mkv",
      "duration_ms": 6720000,
      "file_count": 1,
      "edition": null,
      "video_streams": [
        { "id": "...", "index": 0, "codec": "h264", "profile": "High",
          "width": 1920, "height": 1080, "bit_depth": 8, "frame_rate": 23.976 }
      ],
      "audio_streams": [
        { "id": "...", "index": 1, "codec": "eac3", "channels": 6,
          "language": "eng", "title": null, "is_default": true }
      ],
      "subtitle_streams": [
        { "id": "0198f2b2-...", "index": null, "format": "srt", "language": "nld",
          "title": null, "is_default": false, "is_forced": false,
          "is_hearing_impaired": false, "is_external": true,
          "url": "/pleya/v1/subtitles/0198f2b2-..." }
      ]
    }
  ],
  "user_state": {
    "position_ms": 1830000,
    "watched": false,
    "play_count": 0,
    "updated_at": "2026-08-18T20:12:44Z"
  }
}
```

Een `show` draagt daarnaast `child_count`, `episode_count` en `watched_episode_count`. Een `episode`
draagt `parent_id` en `index`.

**Beschrijvende velden.** `summary` (platte tekst), `genres` (weergavenamen) en `content_rating`
(vrije tekst zoals de bron hem geeft) zijn optioneel en `null` zolang geen bron ze leverde. Ze zijn
in de taal van de server (`PLEYA_SERVER_METADATA_LANGUAGE`, standaard `nl-NL`). Een client laat een
leeg blok weg en toont een onbekende kijkwijzer ongewijzigd. De server vult ze uit een metadata-provider;
welke dat is en waar een waarde vandaan komt is geen onderdeel van het contract.
`people` is een lijst van `{name, role}` met `role` een van `actor`, `director` en `writer`; de
rol is `x-unknown-safe`, dus een client laat een persoon met een andere rol weg.

**`user_state` is de leeskant van kijkstatus.** Het reist mee in elk itemantwoord, zodat een
detailscherm geen tweede aanvraag nodig heeft. Zie hoofdstuk 12 voor de schrijfkant. Een item dat de
identiteit nog nooit heeft aangeraakt draagt `user_state: null`.

**Technische velden dragen in deze versie geen detectiemetadata.** De server houdt per veld bij hoe
zeker hij is en waar het vandaan komt, maar de client heeft dat pas nodig wanneer de afspeelplanner
bestaat. Die velden komen in PS-6 bij, wat regel 1 uit hoofdstuk 3 toestaat.

### 9.4a Providernummers: `external_ids`

Een `movie` of `show` draagt `external_ids` zodra de matcher van de server voor die titel een geslaagde providermatch heeft vastgelegd (nummer uit een `.nfo`, handmatige keuze of een eenduidige zoektreffer met titel en jaar), in elk antwoord dat een `Item` bevat (detail, bibliotheeklijst, kinderen, zoeken, hubs):

```json
{ "external_ids": { "tmdb": 438631 } }
```

Regels:

1. Het veld is een nieuw optioneel antwoordveld (regel 1, hoofdstuk 3). `null` of afwezig betekent
   "de server heeft hier geen bewijs van", niet "deze titel heeft geen nummer" en zeker niet "deze
   titel is anders dan een titel op een andere server".
2. Een nummer verschijnt alleen bij een geslaagde match. Een titel die ambigu, niet gevonden,
   mislukt of afgewezen is draagt geen nummer, ook niet als de server er intern nog een bewaart.
3. `tmdb` is per soort. Dezelfde waarde kan een film en een serie aanwijzen; een client combineert
   het met `kind`.
4. Een `season` of `episode` draagt geen `external_ids`. Hun identiteit is de serie plus
   seizoennummer plus afleveringsnummer (`index` en het `index` van het seizoen). Een client die een
   aflevering wil herkennen vraagt de serie.
5. Opzoeken op nummer kan met de filterparameter `external_id=tmdb:<getal>` van 9.3, onder `capabilities.external_id_lookup`. Een client die de vlag niet ziet, vraagt het niet en weet dan alleen dat hij het niet kan controleren.
6. Een nieuwe provider komt als nieuwe optionele sleutel in hetzelfde object. `imdb` en `tvdb`
   bestaan sinds het voorstel van 9.4d; ze zijn overgenomen van TMDB en niet zelf nagegaan, en
   `external_id` van 9.3 zoekt er niet op. De regels staan in 9.4d.

### 9.4b Toegepaste providermetadata en matchstatus

Binnen het op 1 november 2026 expliciet geopende metadata-venster zijn
`capabilities.applied_external_identity` en `metadata_match_status` optioneel,
met default false. Legacy `external_ids` en `external_id` behouden 9.4a ongewijzigd.
De eerste nieuwe vlag belooft zowel `Item.applied_external_ids` (zelfde ExternalIds-vorm)
als query `applied_external_id=tmdb:<positief canoniek getal>` op de bibliotheeklijst.
Geen nieuwe verplichte aanvraagvelden of bestaande enumwijzigingen.

Applied wordt uitsluitend bij echte guarded Details-publicatie atomair vastgelegd
met beschrijving, bronbindingen en artwork. Een Item leest beschrijvende velden,
artwork en applied-ID onder één SQL-snapshot, op alle Item-oppervlakken. Een oude
matched/manual/details-rij wordt niet als bewijs teruggevuld. Nieuwe keuze B of
dezelfde-ID-refresh is pending; bij failure blijft eerder applied A bruikbaar.
Reject verwijdert applied. Alleen film en serie dragen providernummers.

Bij de nieuwe vlag gebruikt een nieuwe client uitsluitend applied, ook voor
lookup, Unified en opgeslagen/cacheclaims. Null, afwezig of ongeldig is onbekend;
nooit terugvallen op intentie/legacycache. Zonder vlag blijft het bestaande pad.
Een lege applied-lookup bewijst alleen geen bewezen kopie, geen titelafwezigheid:
de vlag belooft geen volledige dekking. Beide IDfilters tegelijk (ook leeg) en
ongeldige/herhaalde applied-filter geven 400 `library.filter_invalid`. Bestaande
cursorfingerprints blijven geldig; een appliedcursor bindt eigen soort en waarde.

`GET /items/{id}/metadata-match` is klasse **admin**, alleen onder
`capabilities.metadata_match_status`, met verse rol-/tokenscopecontrole zoals de
bestaande PUT. Andere rollen/bereiken krijgen de canonieke 404. Alleen bestaande
film/serie; ander soort of ontbrekend item 404 `library.not_found`.
Het antwoord bevat `item_id`, nullable `requested_external_ids` en
`applied_external_ids`, `application_state` (unknown/pending/applied/failed),
nullable `error_code` en nullable `updated_at`. Zonder kandidaat: unknown met
nullparen/tijd/fout. De tijd is de bestaande strikt monotone kandidaatgeneratie,
waarmee een client late antwoorden kan negeren. `application_state` is een nieuwe
unknown-safe enum; onbekende waarde behandelen als unknown. Alleen vaste veilige
foutcategorie `application_failed` bij failure, nooit logtekst, sleutel of pad.
Een bestaande PUT-202 betekent uitsluitend ontvangst, geen applied-succes.

### 9.4c Afleveringsgegevens, bestandsgrootte en beeldkenmerken

Roadmap: C-08 (S28.1, S28.2). Beschreven in
[het venstervoorstel afleveringsgegevens](pleya-server-afleveringsgegevens-venstervoorstel.md);
het venster staat sinds 22 december 2026 in de masterlijst als geopend. Alle velden zijn nieuwe optionele
antwoordvelden (regel 1, hoofdstuk 3) zonder capabilityvlag: `null` en afwezig betekenen allebei
"onbekend", dus een client hoeft een oudere server niet te onderscheiden.

```json
{ "kind": "episode", "index": 9,
  "episode_external_ids": { "tmdb": 62632 }, "air_date": "2006-11-20",
  "episode_facts_basis": "position",
  "versions": [{ "file_count": 1, "size_bytes": 1482915840, "bitrate_bps": 8987000,
                 "video_streams": [{ "color_transfer": "smpte2084", "dovi_profile": 8 }] }] }
```

Regels:

1. `episode_external_ids` staat alleen op `kind: episode`. Regel 4 van 9.4a blijft gelden:
   `external_ids` en `applied_external_ids` van een aflevering blijven leeg, en `external_id` (9.3)
   zoekt niet in afleveringen.
2. Het nummer en `air_date` zijn **afgeleid van de plek en niet waargenomen**. De server zoekt bij
   de provider, onder de toegepaste match van de serie, het seizoen met het nummer van het
   seizoensitem op en neemt van de aflevering met het `index` van dit item het nummer en de datum.
   Beide komen uit datzelfde, op nummer gekozen antwoord; de datum is dus geen onafhankelijk bewijs
   naast het nummer. `episode_facts_basis` zegt dat met de waarde `position`, en staat erbij zodra
   een van de twee er staat.
3. Een client weegt een nummer en een datum met `episode_facts_basis: position`, of zonder dat veld,
   of met een waarde die hij niet kent, als de zwakste soort bewijs: lager dan een afdruk van de
   inhoud (speelduur, `size_bytes`), en nooit als "anders" tegen een afdruk die gelijk is. Zonder
   afdruk beslist zo'n nummer nooit "anders" tegen een gelijk afleveringsnummer. De reden:
   staan dezelfde bestanden in een andere volgorde dan de provider aanneemt (dvd-volgorde), dan
   geeft de server het nummer van een andere aflevering, terwijl een server die de volgorde wel
   kent het juiste geeft. De twee nummers spreken elkaar dan tegen over hetzelfde bestand.
4. De server geeft niets, en dus `null`, in deze gevallen: geen toegepaste match van de serie, of
   de beheerder koos intussen een andere serie; seizoen 0; een seizoen waarin op schijf een nummer
   voorkomt dat de provider in dat seizoen niet kent (de indeling wijkt af; dat geldt dan voor het
   hele seizoen); een bestand waarvan de server herkent dat de naam meer dan één aflevering noemt
   (een lijst van gangbare schrijfwijzen, geen sluitende herkenning); een bestand waarvan het
   pad seizoen en nummer niet allebei zelf noemt of zichzelf tegenspreekt; twee items met hetzelfde
   nummer in een seizoen; een nummer dat de provider in dat seizoen twee keer geeft.
5. De waarden gelden voor de nummers en de mediabestanden van het moment waarop de server ze
   bepaalde. Krijgt het item een ander nummer, of worden zijn bestanden vervangen, hernoemd of
   aangevuld, dan zijn ze meteen `null` tot de server ze opnieuw heeft bepaald.
6. `air_date` is een kalenderdatum zonder tijd en tijdzone.
7. `Version.size_bytes` is de som van de mediabestanden die `file_count` telt, en `null` als die som
   nul is. `Version.bitrate_bps` is de bitrate van de container. `VideoStream.color_transfer` en
   `VideoStream.dovi_profile` zijn wat de server bij het scannen las, ongewijzigd; `color_transfer`
   is vrije tekst.

### 9.4d Publiekscijfer, titellogo, personen, studio's en verwante titels

Roadmap: C-08 (S28.3 tot en met S28.9). Beschreven in
[het venstervoorstel metadata golf 2](pleya-server-metadata-golf2-venstervoorstel.md); de status van
het venster staat sinds 23 december 2026 in de masterlijst als geopend. Alle velden zijn nieuwe
optionele antwoordvelden (regel 1, hoofdstuk 3): `null` en afwezig betekenen allebei "onbekend". De twee nieuwe routes hebben elk een
capabilityvlag.

```json
{ "kind": "movie",
  "external_ids": { "tmdb": 603, "imdb": "tt0133093" },
  "applied_external_ids": { "tmdb": 603, "imdb": "tt0133093" },
  "audience_rating": { "value": 8.2, "votes": 26100, "source": "tmdb" },
  "tagline": "Welkom in de echte wereld.", "original_title": "The Matrix",
  "studios": ["Warner Bros. Pictures"], "countries": ["US"],
  "people": [{ "name": "Keanu Reeves", "role": "actor", "character": "Neo",
               "external_ids": { "tmdb": 6384 } }],
  "artwork": { "poster_id": "…", "backdrop_id": "…", "logo_id": "…" } }
```

Regels:

1. **Alles hoort bij de toegepaste match.** `audience_rating`, `tagline`, `original_title`,
   `studios`, `countries`, `artwork.logo_id` en de sleutels `imdb` en `tvdb` staan alleen op
   `kind: movie` en `kind: show`, en alleen zolang de match waaronder de server ze ophaalde de
   toegepaste is (`applied_external_ids`, 9.4b). Kiest de beheerder een andere titel, dan zijn ze
   meteen weg, niet pas na de volgende ronde; alleen het logo blijft, net als de poster en
   `applied_external_ids`, tot de ronde de nieuwe match publiceert. Wijst hij de match af, dan is
   alles meteen weg, ook het logo.
2. **De waarden zijn die van de laatste geslaagde metadataronde.** De server ververst ze niet op een
   vast ritme; een cijfer kan dus achterlopen op de catalogus. Mislukt een verversing, dan zijn de
   velden van regel 1 behalve het logo `null` tot de volgende geslaagde ronde, terwijl
   `applied_external_ids.tmdb` blijft staan. Een client leest `null` hier nooit als "is ingetrokken".
3. **`audience_rating` is een publiekscijfer en geen oordeel van critici.** De server heeft geen
   bron voor recensies en stuurt daar geen veld voor. `value` loopt tot en met 10 op één decimaal,
   `votes` is minstens 1 (zonder stemmen geen cijfer) en `source` zegt waar het vandaan komt; nu
   alleen `tmdb`. Het staat los van `rating`, de waardering van de aanvrager zelf (14a).
4. **`imdb` en `tvdb` zijn overgenomen, niet nagegaan.** De server leest ze uit het record van TMDB
   voor de toegepaste match en controleert ze niet bij IMDb of TheTVDB. Ze staan alleen naast
   `tmdb`, in `external_ids` en in `applied_external_ids`, en ontbreken als de bron ze niet geeft.
   Een client mag ze gebruiken om een titel bij een andere bron te herkennen, met het gewicht van
   een koppeling die een derde legde. De filters `external_id` en `applied_external_id` zoeken er
   niet op.
5. **Het titellogo** (`artwork.logo_id`) is een afbeelding met een doorzichtige achtergrond. Het
   komt via `GET /artwork/{artwork_id}` met dezelfde rechten als een poster, en nooit op maat
   (hoofdstuk 11). De server kiest het logo in zijn eigen taal, anders het Engelse, anders een
   zonder taal. Zonder logo toont een client de titel als tekst.
6. **Personen.** Cast en makers komen uit de `.nfo` waar een `.nfo` ze levert; TMDB vult `people`
   alleen voor een titel zonder `.nfo` of met een `.nfo` zonder cast en makers
   ([DEC-153](DECISIONS.md) punt 3 geldt ongewijzigd). De cast van een titel met een `.nfo`-cast
   verandert door dit voorstel dus niet. Een lijst van TMDB gaat alleen mee op het detail
   (`GET /items/{item_id}`); in een lijst van items is `people` dan `null`, zoals het vóór dit
   voorstel was. `people: null` in een lijst betekent "niet meegeleverd" en niet "geen cast": alleen
   het detail is daarover gezaghebbend, en een client overschrijft een detail nooit met een
   lijstitem. Komt `people` van TMDB, dan draagt een persoon `external_ids.tmdb`: een
   persoonsnummer, een andere reeks dan die van titels. Een naam uit een `.nfo` of uit een
   handmatig bewerkte lijst heeft geen nummer, en de server zoekt er geen bij op naam. De lijst
   bevat hooguit twintig acteurs en per andere rol hooguit vijf namen. De rol `producer` is nieuw;
   een client die hem niet kent laat de persoon weg, zoals elke onbekende rol. Bij een serie is de
   lijst die van het serierecord van TMDB, niet de som over alle seizoenen. Er is geen portret, geen
   biografie en geen geboortedatum: zie het voorstel voor de reden.
7. **`GET /pleya/v1/people/{person}/items`** (klasse `authenticated`, gepagineerd, onder
   `capabilities.person_items`). `person` is `tmdb:<getal>` uit `Person.external_ids`; elke andere
   vorm is `404`. Het antwoord is een pagina gewone items: de films en series waarin die persoon
   met dat nummer in `people` staat, gesorteerd op titel, en alleen uit bibliotheken die de
   aanvrager mag zien. Een nummer zonder zichtbare titels is een lege lijst en geen `404`: het
   antwoord zegt niet of de persoon voorkomt in een bibliotheek die de aanvrager niet ziet.
8. **`GET /pleya/v1/items/{item_id}/related`** (klasse `authenticated`, gepagineerd, onder
   `capabilities.related_items`). Een item buiten de bibliotheken van de aanvrager is `404` zoals
   overal. Het antwoord is een pagina gewone items uit de eigen catalogus: titels van dezelfde soort
   waarvan het toegepaste TMDB-nummer voorkomt in de aanbevelingen die TMDB bij de toegepaste match
   van dit item geeft (hooguit de eerste twintig). Er wordt niet op titel, genre of persoon
   vergeleken, en de server stuurt geen titels die hij niet heeft. De lijst is gesorteerd op titel;
   de volgorde van TMDB gaat niet mee. Alleen titels uit bibliotheken die de aanvrager mag zien;
   wat daarbuiten valt komt niet voor, ook niet als aantal. Geen match, geen aanbevelingen of geen
   treffers: een lege lijst.
9. Geen van deze velden draagt een pad, een bestandsnaam of een adres bij een provider. Een
   afbeelding gaat altijd via `artwork_id`.

### 9.5 `GET /pleya/v1/items/{item_id}/children`

Klasse: **`authenticated`**. Gepagineerd. Seizoenen van een serie, afleveringen van een seizoen.

Default sortering is `index`. Voor een `movie` is het antwoord een lege lijst en geen fout.

---

## 10. Zoeken

### `GET /pleya/v1/search`

Klasse: **`authenticated`**. Gepagineerd.

Parameters: `q` (verplicht, minimaal één teken), `limit`, `cursor`, `kind` (optioneel, filtert op
soort).

De resultaten zijn itemobjecten in dezelfde vorm als 9.4, over alle bibliotheken heen. Er is geen
apart resultaattype en geen groepering per soort: de client kan zelf groeperen en hoeft daarvoor geen
tweede vorm te kennen.

Zonder `kind` levert een zoekopdracht items van soort `movie`, `show` en `episode`. Seizoenen blijven
eruit: hun titel is `Season 3` en draagt niets van wat een gebruiker intypt, dus ze voegen alleen ruis
toe aan korte zoektermen. Een seizoen is met `kind=season` wel op te vragen en staat verder in de
kinderen van zijn serie.

Een ontbrekende of lege `q` is een aanvraagfout en geeft `400` met `library.search_query_empty`. Een
zoekopdracht zonder treffers is dat niet: die geeft `200` met een lege lijst.

---

## 11. Artwork

### `GET /pleya/v1/artwork/{artwork_id}`

Klasse: **`authenticated`**.

Parameters: `width` (optioneel, geheel getal). De server levert de dichtstbijzijnde beschikbare maat
of rendert er een; zonder `width` krijgt u het origineel.

Het antwoord is de afbeelding zelf, met `Content-Type`, een sterke `ETag` en een lange
`Cache-Control`. Artwork is onveranderlijk: een andere afbeelding krijgt een ander `artwork_id`.

**Een `artwork_id` dat de server niet heeft geeft `404` met `library.not_found`.** Dat is een normale
toestand en geen storing: in deze versie levert de server uitsluitend afbeeldingen die naast de
mediabestanden op schijf staan. Providers komen in PS-7, en een client hoort tot die tijd een nette
plaatshouder te tonen.

Een titellogo (`artwork.logo_id`, 9.4d) wordt nooit op maat geleverd: een afgeleide maat is JPEG en
zou de doorzichtige achtergrond vullen. Met of zonder `width` is het antwoord het origineel, bij de
bron opgevraagd op 500 pixels breed en hooguit 1 MiB groot, met het type van de bron.

---

## 12. Ondertitels

### `GET /pleya/v1/subtitles/{subtitle_id}`

Klasse: **`authenticated`**, of met een streamtoken in de querystring, net als een videostream.

Het antwoord is het ondertitelbestand met het bijbehorende `Content-Type`
(`application/x-subrip` voor `srt`, `text/x-ssa` voor `ass`).

Ondertitelsporen staan op de versie, in `subtitle_streams` (zie 9.4). Twee soorten, met hetzelfde
veldenpakket:

- **`is_external: true`** is een los bestand naast de media. Het heeft een `url` en geen `index`.
- **`is_external: false`** zit in de container. Het heeft een `index` en geen `url`.

`language` is ISO 639-2/B in drie letters, of `null` wanneer er niets over te zeggen valt.
`is_forced` en `is_hearing_impaired` zijn expliciete booleans en geen afleiding uit de titel.

---

## 13. Streamen

### `GET /pleya/v1/stream/{version_id}`

Klasse: **`authenticated`**, of met `?stream_token=...` in de querystring voor een externe speler, of
met `?ss=...` plus de bijbehorende cookie voor een browser-streamsessie uit 6.4a.

Dit is het hoofdpad en verreweg het meeste verkeer. Geen sessie, geen state, geen opruimwerk; de
streamsessie uit 6.4a is een autorisatievorm en geen playbacksessie.

**Antwoorden**

| Situatie | Status |
| --- | --- |
| geen `Range` | `200` met het hele bestand |
| geldige `Range` met één bereik | `206` met `Content-Range` |
| `Range` buiten het bestand | `416` met `playback.range_not_satisfiable` |
| `Range` met meer dan één bereik | `200` met het hele bestand |
| `If-Range` aanwezig, met of zonder `Range` | `200` met het hele bestand, zie 13.2 |
| versie met `file_count > 1` | `409` met `library.version_multifile` |

De server zet `Accept-Ranges: bytes` op elk antwoord.

### 13.1 Eén bereik per aanvraag

HTTP staat meerdere bereiken in één aanvraag toe, met een `multipart/byteranges`-antwoord. **Pleya
bouwt dat niet.** Geen enkele speler in het product vraagt erom, en de vorm is een bron van subtiele
fouten die alleen bij zeldzame clients aan het licht komen.

Een aanvraag met meerdere bereiken wordt beantwoord met het volledige bestand als `200`. Dat is de
door HTTP toegestane terugval en het houdt een speler die het toch probeert aan de praat. Een `416`
zou hem breken.

### 13.2 De validator

De server zet een `ETag`. Die is **zwak**, in de vorm `W/"..."`, en dat is een besluit en geen
tekortkoming: [DEC-050](DECISIONS.md).

> **Pleya belooft geen byte-identiteit op `/stream`.**

Waarom niet. RFC 9110 §8.8.1 vraagt van een sterke validator twee dingen tegelijk: hij wijzigt bij
elke wijziging van de representatie, en hij blijft uniek over alle versies ervan. Als onderbouwing
noemt de RFC strict revision control over de representatie of een collision-resistant hash over de
bytes. Pleya beheert de mediabestanden niet. Ze staan op mounts die er buiten Pleya om vervangen
worden, en de scanner ziet zo'n vervanging pas in de volgende ronde. Een validator die aantoonbaar
iets kan missen en tegelijk "sterk" heet is gevaarlijker dan geen belofte, want een client leunt erop.

Wat de zwakke validator wel doet:

- **verschillend** betekent: er is iets veranderd, gooi de buffer weg. Dat is de bruikbare richting,
  en het is genoeg voor cache-revalidatie;
- **gelijk** betekent niets over de bytes. Een server leidt hem af uit bestandsmetadata plus de
  generatie van de versie, en een in-place overschrijving van gelijke lengte met teruggezette mtime
  blijft daaronder de radar, net als een bestandssysteem met een grovere tijdstempelresolutie dan de
  vergelijking aanneemt.

**`If-Range` levert daarom nooit een `206`.** Zonder sterke validator negeert de server de
`Range`-header en antwoordt hij `200` met de volledige representatie. Dat is de terugval die RFC 9110
§13.1.5 voorschrijft, en een conformante client stuurt `If-Range` sowieso niet met een zwakke
validator.

Hervatten na een onderbreking gaat met een **gewone `Range`-aanvraag**. De speler vraagt het bereik
dat hij nog nodig heeft en speelt daar verder, zonder ooit te beweren dat twee los opgehaalde stukken
uit hetzelfde bestand komen. Nergens in Pleya is een gelijke `ETag` grond om ontvangen bytes aan later
ontvangen bytes te plakken.

Een client mag een `ETag` niet ontleden en er niets uit afleiden.

**Waar byte-identiteit wél telt** is een onderbroken download die later wordt afgemaakt. Daar is een
HTTP-header niet het juiste bewijs: dat pad hoort zijn eigen digest over het samengestelde bestand te
verifiëren bij voltooiing.

### 13.3 Versies met meerdere bestanden

Een versie mag uit meerdere bestanden bestaan; dat is een geldige toestand in het domeinmodel en het
protocol doet niet alsof het dat niet is. `file_count` staat daarom op elke versie.

Wat v1 begrenst is de **levering**: direct play accepteert uitsluitend `file_count == 1`. Een versie
met meer bestanden geeft `library.version_multifile`, en een client toont dat als "deze versie is nog
niet af te spelen" en niet als "dit bestand is stuk".

De begrenzing zit dus in de levering en niet in het model. Wanneer een latere fase aaneenschakeling
toevoegt verdwijnt de foutcode zonder dat er iets aan de catalogus verandert.

---

### 13.4 `POST /pleya/v1/playback/plan`

Klasse: **`authenticated`**, met de bibliotheekautorisatie van het item (matrixregel 46). Alleen onder
`capabilities.playback_plan`. De body is gesloten: `item_id`, optioneel `version_id`, optioneel
`capabilities` in de vorm van `DeviceCapabilities` (de vier lagen uit het PS-5-model, met per veld
`{value, confidence, overridden}`).

Het op 29 oktober vrijgegeven selectievenster voegt optionele `quality`
(`max_video_bitrate_kbps`, `max_height`) achter `playback_quality` en
`audio_stream_id` achter `playback_audio_selection` toe. Audio vereist een
expliciete `version_id` en een spoor binnen die versie. Afwezig behoudt bestaand
beleid; onbekende vlag betekent geen nieuwe velden. Limieten zijn respectievelijk
1–100000 en 1–4320; ongeldige selectie is `400 playback.selection_invalid`.
De planner/ffmpeg voeren de keuze uit; het antwoord bevestigt optioneel
`effective_quality` en `selected_audio_stream_id`. Een onuitvoerbare expliciete
keuze geeft een fout, geen stille direct-play/defaultaudio-terugval.

Het op 13 november 2026 vrijgegeven startpositievenster voegt het optionele
`start_position_ms` toe achter `playback_start_position`: de positie in de titel
waar de client wil beginnen. Een omzetting begint daar. Wordt beeld of geluid
gekopieerd, dan begint de stream op het keyframe vóór de positie; een volledige
omzetting begint hooguit één frame later dan gevraagd. De segmenten dragen filmtijd: hun tijdstempels zijn
posities in de titel. Het antwoord draagt dan `start_position_ms`, het gemeten
eerste tijdstempel van de stream. Een speler die de stream naar nul verschuift
(hls.js, mpv standaard) meldt aan `/watch-state` `start_position_ms` plus zijn
eigen tijd; een speler die de tijdstempels houdt (mpv met
`rebase-start-time=no`) meldt zijn eigen tijd. In beide gevallen blijft
`position_ms` de positie in de film (hoofdstuk 14). Bij `direct_play`
is het antwoord `0` en zoekt de client zelf. Negatief, of op of voorbij de duur
van de gekozen versie, is `400 playback.selection_invalid` met `version_id` en
`duration_ms` in `details`; de laatste tien seconden schuiven naar tien seconden
voor het einde. Een andere positie is een nieuw plan en een nieuwe sessie: de
client stopt de vorige eerst, anders telt die mee voor `playback.transcode_busy`.

```json
{
  "item_id": "01a15486-...",
  "capabilities": {
    "decoder": { "video_codecs": { "value": ["h264", "hevc"], "confidence": "detected" } },
    "display": { "hdr_transfers": { "value": ["sdr", "hdr10"], "confidence": "detected" } }
  }
}
```

De planner is een pure functie van de versies van het item en deze capabilities. Hij vertakt nooit op
het clienttype. Een veld dat ontbreekt of `unknown` is keurt niets af, zodat een client die niets
meldt `direct_play` krijgt, zoals vóór dit endpoint. De drempel verschilt per eigenschap: een
`inferred` lijst van codecs of containers telt mee, een `inferred` HDR-lijst niet, want of het scherm
HDR toont weet alleen het scherm. De bitrategrens geldt niet op het lokale netwerk.

Het antwoord kiest de goedkoopste versie die past: eerst de lichtste leveringswijze (`direct_play`,
dan `remux`, dan `direct_stream` waarbij alleen het geluid wordt omgezet, dan `transcode`), daarna de
laagste bitrate. De hoogste kwaliteit is geen criterium; wie meer wil, vraagt een `version_id`.

```json
{
  "item_id": "01a15486-...", "version_id": "01a15487-...",
  "delivery_mode": "direct_play", "stream_url": "/pleya/v1/stream/01a15487-...",
  "container": "original", "video": { "action": "copy" }, "audio": { "action": "copy" },
  "seekable": true, "session_id": null,
  "reason": { "code": "direct.supported", "params": { "container": "mkv" } },
  "reasons": [{ "code": "direct.supported", "params": { "container": "mkv" } }]
}
```

`reason` is de hoofdreden en het eerste element van `reasons`. Een reden is een domeincode met
parameters en geen vertaalsleutel: `container.unsupported`, `video.codec_unsupported`,
`video.profile_unsupported`, `video.bit_depth_unsupported`, `video.hdr_unsupported`,
`video.dovi_unsupported`, `audio.codec_unsupported`, `connection.bitrate_exceeded`, en bij een
leverbaar plan `direct.supported`. Een client mapt de code naar eigen tekst en toont bij een onbekende
code een generieke melding; de code gaat naar het log.

**Zolang `capabilities.transcode` uit staat** levert de server alleen `direct_play`. Past geen versie,
dan is het antwoord `415` met `playback.not_playable`, en `details.reasons` noemt waarom de goedkoopste
versie niet paste, met als laatste `server.transcode_unavailable`. `404` voor een onbekend item of een
versie die niet bij het item hoort, `409` met `playback.version_unavailable` voor een item zonder
leverbare versie.


**Met `capabilities.transcode`** start een plan dat meer is dan `direct_play` meteen een sessie
(regel 47 tot en met 49). `session_id` is gezet, `stream_url` wijst naar de HLS-afspeellijst van die
sessie en `container` is `hls`. De segmenten zijn fMP4. `seekable` is `false`: de lijst groeit mee
met de omzetting, dus een speler zoekt alleen in wat er al ligt. De client houdt de sessie levend met
`POST .../heartbeat` (elke vijftien seconden is ruim genoeg; na een minuut zonder hartslag of
aanvraag ruimt de server hem zelf op) en stopt hem met `DELETE`. Alle sessies bezet is `503` met
`playback.transcode_busy`, en ffmpeg die niets levert `502` met `playback.transcode_failed`.

## 14. Kijkstatus

De server is gezaghebbend. De client houdt een lokale kopie voor offline gebruik.

### 14.1 Een update is een gebeurtenis, geen waarde

Dit is het belangrijkste ontwerpbesluit in dit hoofdstuk. Een client stuurt niet "de positie is nu X"
maar "dit is er gebeurd", en de server beslist wat dat voor de toestand betekent.

```
POST /pleya/v1/watch-state
```

Klasse: **`authenticated`**.

```json
{
  "item_id": "0198f2b0-...",
  "session_id": "0198f2d0-4444-7000-8000-000000000001",
  "position_ms": 1830000,
  "duration_ms": 6720000,
  "occurred_at": "2026-08-18T20:12:44Z",
  "completed": false,
  "explicit_action": "none"
}
```

`explicit_action` is een van `none`, `mark_watched`, `mark_unwatched`, `restart`, en op een server met
`capabilities.watch_state_ownership` daarnaast `playback_started`.

Het antwoord is **altijd** de actuele `user_state` van het item, ook wanneer de server het event niet
heeft toegepast. Een client ziet daarmee direct wat de server ervan gemaakt heeft, en een client die
achterliep trekt bij in plaats van door te schrijven.

**`session_id` is client-generated.** De client maakt bij het starten van afspelen een UUID aan en
houdt die aan tot hij stopt. Er zijn in v1 bewust geen serverzijdige playbacksessies, dus er is ook
geen endpoint dat een sessie-id uitdeelt; zonder deze regel zou het veld een herkomst missen. Een
onbekend of leeg `session_id` geeft `session.invalid`.

`occurred_at` is het moment volgens de client. De server bewaart daarnaast zijn eigen
ontvangstmoment, want een toestel met een scheve klok mag de volgorde niet bepalen.

### 14.1a Wie de kijkstatus bezit

Vastgelegd in [DEC-049](DECISIONS.md); aanwezig wanneer
`capabilities.watch_state_ownership` waar is. Zonder die vlag geldt alleen de oude regel: een
expliciete handeling wint van elke passieve update die ervoor ligt.

**De server is eigenaar en wijst het schrijfrecht toe.** Per `(subject, item)` houdt hij een monotone
`revision` bij, een eigenaarssessie, en een lease tot wanneer dat eigendom geldt. Zes regels:

1. **Eigendom wordt alleen expliciet verworven**, met `explicit_action: "playback_started"` en een
   `cause`. Bij `user_started` heeft iemand op afspelen gedrukt en neemt die sessie over, ongeacht de
   lease van een ander. Bij `reclaim` heropent een sessie die zelf nog speelt haar eigendom, en dat
   lukt alleen wanneer de lease van de huidige eigenaar verlopen is.
2. **Een passief voortgangsevent verwerft nooit eigendom.** Niet wanneer er geen eigenaar is, en ook
   niet wanneer de lease verlopen is. Een verlopen lease maakt het item beschikbaar voor de volgende
   `playback_started`, en meer niet.
3. **Causaliteit loopt via `base_revision`.** De server accepteert een schrijving alleen wanneer die
   gelijk is aan de actuele `revision`. Wijkt hij af, dan antwoordt de server met de actuele toestand
   en verandert er niets. Weglaten mag: dan doet het event geen causale claim en wordt het alleen van
   de huidige eigenaar met een geldige lease geaccepteerd, zodat een oudere client blijft werken.
4. **De lease is een schrijfrecht met een houdbaarheidsdatum.** Tweemaal het rapportage-interval met
   een ondergrens van 90 seconden, gemeten op de **serverklok**, zodat een scheve clientklok er niets
   aan verandert. Elk geaccepteerd event verzet hem.
5. **Een expliciete handeling negeert de lease.** `mark_watched`, `mark_unwatched` en `restart` nemen
   het eigendom over en verhogen `revision`. Ze ordenen op serverontvangst en niet op `occurred_at`,
   en ze worden ook toegepast met een verouderde `base_revision` zolang ze live binnenkomen: iemand
   handelde op het scherm dat hij zag, en een achtergrondping van een ander toestel hoort dat niet te
   blokkeren.
6. **Een offline backlog is geschiedenis, tenzij er nog niets is.** Een event met `backlog: true`
   verwerft nooit eigendom en verplaatst de canonieke toestand niet zolang `revision > 0`, ook niet
   bij een verlopen lease. Bij `revision = 0` is er niets te beschermen en vestigt het laatste event
   uit de batch de toestand alsnog.

Wat dat op de bekende scenario's doet:

| Scenario | Uitkomst |
| --- | --- |
| 85 min op de tv, daarna bewust opnieuw op de telefoon tot 30 min | de telefoon stuurt `playback_started` met `user_started` plus `restart`, neemt over, en 30 min wint |
| tv 20:00 tot 21:30, telefoon 20:15 tot 20:20 | de telefoon bezit het item tot 90 s na haar laatste event; de tv ziet zijn schrijving geweigerd en herovert om 20:21:30 met `reclaim` |
| toestel met een scheve klok | `occurred_at` ordent niets; `revision`, de lease en de serverontvangst doen dat |
| late offline-sync terwijl niemand kijkt | de lease is verlopen, maar de batch is geschiedenis en de canonieke toestand blijft staan |
| twee toestellen tegelijk | het toestel waar iemand op afspelen drukte bezit hem; het andere mag pas heroveren als de lease vervalt |
| achtergrondclient die na een crash blijft rapporteren | verwerft niets, want hij stuurt alleen voortgang |

**Een geweigerd event wordt in deze versie niet bewaard.** De server antwoordt met de actuele toestand
en logt de weigering. Duurzame, gebruikerszichtbare geschiedenis is een latere fase en geen bijproduct
van dit endpoint.

### 14.1b Een kopie is geen kijkactie

Volgens DEC-206 (kopie zonder kijkactie), besloten door Michel op 25 december 2026. Aanwezig wanneer `capabilities.watch_state_copy` waar is. `WatchStateEvent` accepteert geen
onbekende velden, dus zonder die vlag stuurt een client het veld niet.

Een app met dezelfde titel op twee bronnen zet de stand van de bron die speelde ook op de andere.
Daar keek niemand, en een overgenomen positie, de bekekenstatus van de bron en de kijkgeschiedenis
zijn drie dingen. `copy: true` op een gewone melding zegt dat het om de eerste twee gaat.

```json
{
  "item_id": "0198f2b0-...",
  "session_id": "0198f2d0-4444-7000-8000-000000000002",
  "position_ms": 1800000,
  "duration_ms": 6720000,
  "occurred_at": "2026-10-31T20:21:30Z",
  "completed": false,
  "explicit_action": "none",
  "copy": true
}
```

`copy` hoort bij `explicit_action: "none"` en niet bij `backlog: true`; elke andere combinatie geeft
`400 session.invalid`. Na de backlogregel en de causaliteit uit 14.1a beslist de server zo:

| Toestand | Uitkomst |
| --- | --- |
| een sessie houdt een geldige lease, welke dan ook | afgewezen: een kopie neemt een kijkende sessie nooit over |
| geen `completed`, item staat op gezien | afgewezen: een positie op een gezien item is een halve toestand (DEC-049) |
| geen `completed` | alleen `position_ms` en, als die is meegestuurd, `duration_ms`. De drempel van 0,9 geldt niet |
| `completed` | `watched` waar en `position_ms` 0. De kopie telt geen kijkbeurt: de opgeslagen telling blijft staan. `watched` waar impliceert op de lijn `play_count` minstens 1, niet omgekeerd: na `mark_unwatched` blijft de telling staan |

In elk geaccepteerd geval stijgt `revision` en beweegt `updated_at`, zodat een ander toestel de kopie
ziet. De eigenaar, de lease en de laatste expliciete handeling blijven staan. `play_history` krijgt geen
rij, ook niet bij een afwijzing. Een echte kijkbeurt op zo'n titel telt wel als eerste, ook een afgeronde
backlog: die uitzondering op regel 6 verzet alleen `updated_at` op de lijn en `last_played_at`, en laat
positie, `watched`, `revision`, eigenaar en lease staan. `last_played_at` blijft staan: een nieuwe rij krijgt hier geen waarde,
een bestaande houdt de zijne.

Het antwoord is ook hier de actuele toestand. `owned_by_this_session` zegt niet of de kopie landde, want
die verwerft niets. Dat lees je aan het antwoord: bij `completed` aan `watched`, anders aan
`position_ms`.

### 14.1c Een seizoen of serie in één keer

Onder `capabilities.watch_state_tree` (DEC-210), klasse `authenticated`.

```
POST /pleya/v1/items/{item_id}/watch-state
{ "session_id": "0198f2d0-4444-7000-8000-000000000003", "explicit_action": "mark_watched" }
```

`explicit_action` is `mark_watched` of `mark_unwatched`; elke andere waarde, een ontbrekende
`session_id` of een onbekend veld geeft `400 session.invalid`. De server zet het item zelf en elk
seizoen en elke aflevering eronder in één transactie. Elk item gaat door dezelfde zes regels uit
14.1a als een losse `POST /watch-state` met die handeling: de lease van een ander toestel telt niet,
het eigendom gaat naar `session_id`, `revision` stijgt per item met één en er komt geen
kijkgeschiedenis bij. Faalt één item, dan verandert er niets, ook niet aan de items die al aan de
beurt waren geweest.

Onder het item telt wat `GET /items/{item_id}/children` laat zien: een seizoen of aflevering met
alleen bonusmateriaal blijft buiten. Een film, een aflevering en een serie zonder seizoenen zijn een
boom van één. Een item buiten de bibliotheken van de aanvrager is `404`, hetzelfde antwoord als een
item dat niet bestaat. Een seizoen of aflevering hoort altijd bij de bibliotheek van zijn serie, dus
een boom is nooit half zichtbaar.

Het antwoord is `{ "items": [ { "item_id", "state" } ] }`, het gevraagde item eerst, met de nieuwe
`user_state` van elk item.

### 14.2 Lezen

Twee wegen, en geen derde.

**In het item.** Elk itemantwoord draagt `user_state` (zie 9.4). Dat dekt het detailscherm en de
lijstweergave zonder extra aanvraag.

```json
{ "position_ms": 1830000, "watched": false, "play_count": 0,
  "updated_at": "2026-08-18T20:12:44Z" }
```

Op een server met `capabilities.watch_state_ownership` draagt `user_state` daarnaast `revision`, en
het antwoord op `POST /pleya/v1/watch-state` bovendien `owned_by_this_session`. Een client bewaart de
laatst geziene `revision` en stuurt hem terug als `base_revision`.

**Als lijst.** `GET /pleya/v1/watch-state` levert de items die de identiteit heeft aangeraakt,
gepagineerd, gesorteerd op `updated_at` aflopend. Parameters `limit`, `cursor` en `updated_since`.
Dat laatste is wat de offline-laag gebruikt om na een periode zonder netwerk bij te trekken zonder de
hele catalogus op te halen.

---

## 14a. Geschiedenis, favorieten, waarderingen en spoorvoorkeuren

Alles in dit hoofdstuk is van de aanvrager zelf en reist met zijn account naar elk toestel (venster 6
deel 2, S20). Elke operatie is klasse **`authenticated`**, en een item buiten de bibliotheken van de
aanvrager is `404`, hetzelfde antwoord als een item dat niet bestaat (matrixregel 52 tot en met 60).
Elk onderdeel heeft zijn eigen vlag: `capabilities.history`, `favorites`, `ratings` en
`track_preferences`.

**`GET /pleya/v1/history`** levert één regel per afspeelsessie, de laatste eerst. De sessie is de
`session_id` die de client al in `POST /watch-state` meestuurt: de regel wordt bij de eerste melding
aangemaakt en groeit met de volgende mee (`ended_at`, `end_position_ms`, `completed`). Een film van twee
uur met een melding per tien seconden is dus één regel. Alleen als gezien of ongezien markeren is geen
afspelen en maakt geen regel. Een melding van een toestel zonder schrijfrecht verplaatst de kijkstatus
niet en komt er ook niet in; een offline backlog doet dat wel, want dat is precies wat een geschiedenis
moet bewaren. Elke regel draagt het volledige `Item`, de naam van het toestel (`null` als de inlogsessie
al weg is) en is beperkt tot de bibliotheken die de aanvrager mag zien.

Onder `capabilities.personal_data` is de geschiedenis ook te beperken en te wissen. `kind` op
`GET /history` levert alleen regels van die soort; een oudere server negeert de parameter stil, dus een
client stuurt hem pas als de vlag waar is. `DELETE /history` wist alle eigen regels, ook die uit een
bibliotheek die de aanvrager niet meer mag zien, en `DELETE /history/{history_id}` wist er één; een regel
van een ander is `404`, net als een regel die niet bestaat. Wissen raakt alleen de geschiedenis: positie,
gezien en Verder kijken staan in de kijkstatus en blijven. Speelt een sessie na het wissen door, dan maakt
haar volgende melding een nieuwe regel.

**Favorieten** zijn `GET /favorites` (een `ItemPage`, de laatst toegevoegde eerst), `PUT` en `DELETE
/favorites/{item_id}`. Herhalen is onschadelijk. **Waarderingen** zijn `PUT /ratings/{item_id}` met een
geheel cijfer van 1 tot en met 10 en `DELETE`; een cijfer erbuiten is `400` met `library.personal_invalid`
en `details.field`. `GET /ratings` (onder `capabilities.personal_data`) is een `ItemPage`, de laatst
gewaardeerde eerst, met dezelfde begrenzing tot zichtbare bibliotheken. Beide staan ook op het `Item` zelf (`favorite`, `rating`), naast en niet in
`user_state`, want een favoriet die nooit is gekeken heeft geen kijkstatus en `user_state: null` blijft
"nooit geopend" betekenen.

**Spoorvoorkeuren** zijn `GET`, `PUT` en `DELETE /track-preferences/{item_id}`. Een voorkeur hangt aan een
film, een serie of een aflevering en bestaat uit een audiotaal, een ondertiteltaal (twee of drie letters)
en een ondertitelmodus (`off`, `on` of `forced`). `GET` geeft de voorkeur die voor het item geldt: die van
het item zelf, anders die van het seizoen of de serie erboven, met in `source_item_id` waar hij aan hangt.
Een veld dat ontbreekt zegt niets over die keuze. `DELETE` haalt alleen de voorkeur bij precies dit item
weg.

### Downloads (S23)

Onder `capabilities.downloads`. **`POST /pleya/v1/downloads`** met een `item_id` (en eventueel een
`version_id`) zet het bestand van die versie klaar. De server rekent op de achtergrond de SHA-256 uit
(taak `download_digest`), dus een nieuwe download is eerst `preparing` en wordt `ready` of `failed`;
`GET /downloads/{id}` geeft die stand. Het recht `download` op de bibliotheek staat boven `view` en onder
`manage`; het wordt bij het aanmaken en bij elke byte-aanvraag getoetst. Een bibliotheek die de aanvrager
niet mag zien is `404`, een die hij wel mag zien maar niet mag downloaden `403` met
`library.download_not_permitted`, zodat een app de knop weglaat. De download van een ander bestaat niet (`404`).

**`GET /downloads/{id}/file`** levert de bytes met een sterke `ETag` (`"sha256-<hex>"`) en dezelfde
SHA-256 in `Digest` en `Repr-Digest`. Hervatten werkt met `Range` en `If-Range` gelijk aan die `ETag`;
een `If-Range` die niet klopt geeft het hele bestand, nooit een stuk van een ander bestand. Veranderde het
bestand na het uitrekenen (grootte of wijzigingstijd), dan is het `409` met `library.download_changed` en vraagt
de client een nieuwe download. `DELETE /downloads/{id}` haalt de download weg en laat het mediabestand staan.
`device_name` op een `Download` is de naam van de inlogsessie die hem aanvroeg, dezelfde bron als bij een
geschiedenisregel. Het is `null` als die onbekend is: een download van vóór dit veld, een sessie die weg is of
een sessie zonder naam.
Een versie van meer dan één bestand is `409` met `library.version_multifile`. De ladder (omgezette
versies als downloadbron) en sidecar-ondertitels horen er niet bij.

## 14b. Activiteit van het huishouden

Hoofdstuk 14a gaat over de aanvrager zelf. Dit hoofdstuk is de uitzondering: het laat een gebruiker
lezen wat een ander keek. Alles staat onder `capabilities.item_activity` (DEC-169, activiteit van het
huishouden). De regel "Bekeken door" op een detailpagina is er de lezer van.

**`GET /pleya/v1/items/{item_id}/activity`** is klasse `authenticated`. Een item buiten de bibliotheken
van de aanvrager is `404`, hetzelfde antwoord als een item dat niet bestaat.

```json
{ "items": [
  { "user_id": "01a15486-...", "username": "sanne", "initials": "S", "is_self": false,
    "last_watched_at": "2026-10-29T20:42:00Z", "play_count": 6, "completed_items": 5 }
] }
```

De bron is `play_history` uit 14a, de laatste kijker eerst, één regel per gebruiker. Een film of
aflevering telt zichzelf. Een seizoen telt zijn afleveringen en een serie alles eronder, opgeteld per
gebruiker: `play_count` zijn de sessies, `completed_items` de verschillende afleveringen die hij
uitkeek, en `last_watched_at` de laatste melding in dat hele bereik. Een regel met `completed_items`
op nul is begonnen en niet uitgekeken. Op een film mag een client dus niet "bekeken door" boven zo'n
regel zetten; op een serie is "kijkt deze serie" wel waar. Alleen als gezien markeren is geen afspelen
(DEC-159) en maakt geen regel, en de sessies die migratie `0020` uit `watch_states` overnam tellen mee.

Wie er in het antwoord staat volgt uit vier regels, in deze volgorde:

1. De aanvrager ziet altijd zijn eigen regel, ook met delen uit.
2. Een aanvrager met de rol `restricted` ziet verder niemand (16.1).
3. Een andere gebruiker die niet deelt staat er niet in, ook niet voor een beheerder. Delen staat
   standaard aan en gaat uit met de opt-out. Een `restricted` gebruiker is het omgekeerde: hij deelt
   pas als hij het zelf aanzet, ook op een bestaand account.
4. Een andere gebruiker die de bibliotheek nu niet mag zien staat er niet in. Dat is regel 13 van de
   matrix aan de andere kant: zijn rijen blijven bestaan, en komen terug zodra het recht terugkomt.

Regel 2 gaat over wat een `restricted` gebruiker ziet en regel 3 over wie hem ziet; zijn eigen keuze om
te delen verandert niets aan regel 2.

Geen toestel, geen positie en geen sessie-id, en ook geen titel van iets anders: het antwoord zegt wie
dit item keek en wanneer. Naast `owner` op een verzameling die hij ziet (14c) is dit ook de enige
route waarop een `member` de naam van een andere gebruiker leest; `GET /users` blijft voor hem alleen
zichzelf.

**`GET` en `PUT /pleya/v1/users/me/activity-sharing`** lezen en zetten die keuze, voor elke rol en
altijd voor de aanvrager zelf. Het zijn eigen routes en geen veld op `User`, want dat schema staat ook
in `GET /users` en in elke beheerhandeling. `PUT` neemt `{ "share_activity": false }` en antwoordt met
dezelfde vorm; een ontbrekend of ander veld is `400` met `library.personal_invalid`, en een API-token onder
bereik `admin` krijgt `403` (17c.2). `GET` geeft wat nu
geldt: de eigen keuze, of zonder keuze waar, en onwaar voor een `restricted` gebruiker. De keuze geldt
meteen en werkt terug op wat er al in de geschiedenis staat. Wie restricted wordt verliest een eerdere
opt-in (`true`) en zet delen opnieuw zelf aan; een eerdere opt-out (`false`) blijft staan, ook na
herstel naar een andere rol. Een rol die de andere kant op gaat houdt de keuze, en zonder keuze
volgt de nieuwe rol. De keuze raakt `GET /watch-history` niet: die route is klasse `admin` (17b.7) en
beantwoordt een andere vraag.

## 14c. Verzamelingen en afspeellijsten

Een verzameling heeft een eigenaar en een zichtbaarheid; een afspeellijst is van één gebruiker en speelt
op volgorde (venster 6 deel 1, S19, matrixregel 80 tot en met 97). Elke operatie is klasse
**`authenticated`**. De twee resources hebben elk hun vlag, `capabilities.collections` en
`capabilities.playlists`, en dezelfde negen operaties. Beide reizen met het account mee; een rol opent
niets, dus ook `owner` en `admin` zien een privélijst van een ander niet.

**Zichtbaarheid.** `private` is alleen de eigenaar, `everyone` is elke gebruiker van de server, `users` is
de eigenaar plus `shared_with`. Dat laatste veld staat alleen in het antwoord aan de eigenaar. Een lijst
buiten zicht is `404`, byte-gelijk aan een id dat niet bestaat, ook op elke schrijfroute. Een lijst die
zichtbaar is maar van een ander geeft bij schrijven `403` met `library.list_not_owner`. De waarde is
unknown-safe (3.2). `owner` noemt wie de lijst deelt: wie een lijst ziet, ziet id en gebruikersnaam van
de eigenaar, ook als lid of `restricted` (beeld 17, "door Sanne"). Verder noemt geen route in dit hoofdstuk
andere gebruikers aan een lid: `GET /users` blijft regel 14, dus alleen `owner` en `admin` hebben een bron
om `shared_with` uit te vullen, en `shared_with` zelf gaat alleen naar de eigenaar.

**Delen is voor `owner` en `admin`.** Een andere `visibility` dan `private` en `shared_with` mogen alleen zij
zetten, bij aanmaken en bij wijzigen. Een `member` of `restricted` die een van beide meestuurt krijgt `403`
met `library.list_share_not_permitted`, ook op zijn eigen verzameling, en houdt zijn verzamelingen dus privé.
Die uitkomst hangt niet af van de lijst, dus een id buiten zicht verraadt niets. Terug naar `private` mag
iedereen die de lijst bezit, ook met een lege `shared_with` erbij, en een aanvraag die de zichtbaarheid niet noemt valt buiten de regel: wie zijn rol
verliest houdt wat hij deelde, kan het hernoemen en op `private` zetten, maar niet opnieuw delen. Een
afspeellijst deelt nooit. Elke wijziging van wie een verzameling ziet staat in het auditlog (17c.3).

**API-tokens.** Lezen mag met elk bereik. Elke schrijfroute van dit hoofdstuk vraagt bereik `admin` en
geeft anders `403` met `auth.scope_insufficient` (17c.2). Delen vraagt daarbovenop rol `owner` of `admin`
bij de eigenaar van het token.

**Per kijker.** Een lijst kan titels bevatten uit een bibliotheek die de kijker niet mag zien. Die titels
bestaan voor hem niet: `item_count`, `duration_ms`, `artwork`, `total_estimate` en de inhoud zijn alleen
over items die hij mag zien berekend. `artwork` is het vierluik: de posters van de eerste items met een
poster. `duration_ms` is de som van de rijen die hij ziet, dus een client hoeft na herordenen niets bij
te werken.

**Inhoud.** `PUT .../items` zet de volledige lijst in één transactie: de aanvraag lukt of er verandert
niets. De volgorde in de aanvraag is de volgorde in de lijst, en één verplaatsing schrijft één rij. Een
dubbel id is `400` met `library.list_invalid`, een item dat niet bestaat of buiten zicht valt is `404`.
De lijst is de lijst zoals de eigenaar hem ziet. Rijen uit een bibliotheek die hij niet meer mag zien
ontbreken daarin en blijven op hun plek staan, want een ingetrokken recht wist niets: komt het recht
terug, dan staan ze er weer. `PUT` is onvoorwaardelijk, tenzij de aanvraag `base_revision` draagt: dan
geldt ze alleen als `revision` op de lijst nog die waarde heeft, en anders is het `409` met
`library.list_conflict` en de huidige revisie in `details.revision`, en verandert er niets. `revision` loopt
op bij elke schrijfactie van een client op de rijen, niet bij een nieuwe titel, en `updated_at` kan dit werk
niet doen: die staat in hele seconden op de lijn. Een client leest `revision` vóór hij de rijen leest, zodat een wijziging
daartussen op de veilige kant valt. `POST .../items` zet items achteraan, en wat er al in staat blijft staan;
`DELETE .../items/{item_id}` haalt er één uit. Die twee bestaan naast `PUT` omdat "Toevoegen aan" op een
kaart anders de hele lijst moet lezen en een gelijktijdige toevoeging kan overschrijven. Een lijst telt
hoogstens 5000 rijen. Een afspeellijst neemt alleen `movie` en `episode` aan: een client die een serie
toevoegt zet de afleveringen erin. Een verzameling neemt elke soort aan.

**Catalogus.** Een item dat uit de catalogus verdwijnt verdwijnt uit elke lijst, zonder gat dat een client
merkt. `revision` blijft daarbij staan: er is geen client die een ander overschrijft, en een `PUT` met dat id
geeft `404`. Een hernoemd of verplaatst bestand houdt zijn item-id en dus zijn plek. Een gebruiker die wordt
verwijderd neemt zijn lijsten mee, ook wat hij met anderen deelde.

## 15. Home-bouwstenen

### `GET /pleya/v1/hubs/{hub_id}`

Klasse: **`authenticated`**. Gepagineerd. Het antwoord is een lijst items in de vorm van 9.4.

| `hub_id` | Inhoud | Bron |
| --- | --- | --- |
| `recently_added` | recent aan de bibliotheek toegevoegd | catalogus |
| `continue_watching` | begonnen en niet uitgekeken | kijkstatus |
| `next_up` | de volgende aflevering per begonnen serie | kijkstatus plus afleveringsvolgorde |

Optionele parameter `library_id` beperkt tot één bibliotheek.

De client bouwt zijn eigen rijen; de server levert bouwstenen en geen schermindeling. Dat is opzet:
de aanbevelingslogica zit al in de client en werkt voor elke backend, en een server die rijen
voorschrijft zou die logica doubleren.

**Een server zonder kijkstatus levert lege lijsten voor `continue_watching` en `next_up`**, geen
fout. Dat is de toestand van een catalogusserver die nog niet kan afspelen. Zodra
`capabilities.watch_state` waar is, is het omgekeerde de norm: dan zijn de twee hubs gevuld met wat
hieronder staat, en is een lege lijst alleen nog het antwoord op "u bent nergens aan begonnen".

#### De inhoud van `continue_watching`

Films en afleveringen waar deze identiteit aan begonnen is en die zij niet heeft uitgekeken:
`watched` is onwaar en `position_ms` is groter dan nul. Series en seizoenen staan er niet in, want
die dragen geen positie. Aflopend gesorteerd op wanneer de kijkstatus voor het laatst wijzigde.

Een item dat op `mark_unwatched` is gezet staat op positie nul en valt hier dus uit. Dat is opzet:
dat is niet verder kijken maar opnieuw beginnen, en voor een aflevering is het precies het geval dat
in `next_up` thuishoort.

#### De inhoud van `next_up`, normatief

Per serie precies één aflevering, en nooit meer dan één. Welke, in drie stappen:

1. **Wat meetelt.** Alleen afleveringen met een `item_index` in een seizoen met `item_index >= 1`.
   Specials (seizoen `item_index = 0`) en ongenummerde afleveringen tellen niet mee, niet als
   kandidaat en niet in stap 2. Wie een special kijkt schuift zijn serie dus niet op.
2. **Het ankerpunt.** De hoogst genummerde aflevering van die serie die deze identiteit gezien heeft
   (`watched`) of waar zij aan begonnen is (`position_ms` groter dan nul), geordend op
   `(seizoen, aflevering)`. Een aflevering die op ongezien staat telt niet mee, ook niet als zij
   kijkstatus heeft: na `POST /items/{id}/watch-state` met `mark_unwatched` op een heel seizoen zou
   de laatste aflevering anders het ankerpunt en de volgende zijn (DEC-210, drie servergaten).
   Heeft een serie geen gezien of begonnen aflevering, dan heeft zij geen ankerpunt en staat zij
   niet in de hub. Een serie verschijnt hier dus nooit voordat er iets mee gekeken is.
3. **De keuze.** De laagst genummerde aflevering vanaf het ankerpunt die ongekeken is en waar niemand
   aan begonnen is: `watched` onwaar én `position_ms` nul. Is die er niet, dan is de serie uit en
   staat zij niet in de hub.

Een aflevering die op `mark_unwatched` is gezet en een gezien of begonnen voorganger heeft, is de
volgende: het ankerpunt is dan die voorganger, en de op ongezien gezette aflevering is de eerste
kandidaat erna. Heeft zij geen gezien of begonnen voorganger, dan heeft de serie geen ankerpunt en
staat zij niet in de hub. De eis dat er nog niet aan begonnen is houdt de twee hubs uit elkaar: **`continue_watching` en `next_up` leveren nooit hetzelfde item.** Een
halfgekeken aflevering staat in de eerste, haar opvolger in de tweede.

Series onderling zijn aflopend geordend op de laatste kijkactiviteit binnen die serie, en niet op de
kijkstatus van het ankerpunt. Wie vandaag de eerste aflevering als bekeken markeert nadat hij vorig
jaar tot halverwege seizoen twee keek, ziet die serie bovenaan.

Beide hubs zijn gepagineerd met dezelfde cursorvorm als de rest van hoofdstuk 9.4. Een cursor hoort
bij de hub die hem uitgaf; hem op de andere hub aanbieden levert `library.cursor_invalid`.

---

## 16. Gebruikers en rechten

Beschikbaar wanneer `capabilities.users` waar is. Introduceert vier rollen en een geordende
rechtenladder per bibliotheek.

### 16.1 Vier rollen

| Rol | Aantal | Bevoegdheden |
| --- | --- | --- |
| `owner` | precies één | alles van `admin`, plus: niet te verwijderen of te degraderen |
| `admin` | nul of meer | gebruikers aanmaken, rollen toekennen, bibliotheekrechten toekennen, wachtwoorden van anderen zetten, sessies van anderen intrekken |
| `member` | nul of meer | eigen wachtwoord, eigen sessies, krijgt bibliotheekrechten toegewezen |
| `restricted` | nul of meer | als `member`, met drie verschillen: kan nooit `manage` krijgen, beheert zijn eigen wachtwoord niet, en ziet in `GET /users` alleen zichzelf |

`owner` en `admin` omzeilen bibliotheekrechten via de rol: ze hebben geen rijen in de rechtentabel en
zien elke bibliotheek die de server kent.

### 16.2 De rechtenladder

```
view  <  download  <  manage
```

Eén waarde per `(gebruiker, bibliotheek)`, nooit drie losse vlaggen: `download` impliceert `view`,
`manage` impliceert beide. `view` en `download` worden in deze fase gehandhaafd; `manage` wordt
opgeslagen en teruggegeven, maar handhaaft pas iets zodra metadata-bewerken en bibliotheekbeheer
bestaan (latere fasen). Eén uitzondering: `DELETE /items/{id}` (17h) eist `manage` op de bibliotheek,
en daarnaast de klasse `admin` (owner of admin). Een lid met `manage` mag dus nog steeds niets wissen.

### 16.3 De endpoints

| Methode en pad | Klasse |
| --- | --- |
| `POST /pleya/v1/users` | `admin` |
| `GET /pleya/v1/users` | `authenticated`, gefilterd |
| `GET /pleya/v1/users/me` | `authenticated`, altijd zichzelf |
| `GET`, `PUT /pleya/v1/users/me/activity-sharing` | `authenticated`, altijd zichzelf (14b) |
| `POST /pleya/v1/companion/ticket` | `authenticated`, altijd zichzelf; geen API-token (DEC-207) |
| `PATCH /pleya/v1/users/{id}` | `admin`, of `owner` op zichzelf |
| `DELETE /pleya/v1/users/{id}` | `admin` |
| `PUT /pleya/v1/users/{id}/permissions` | `admin` |

`POST /pleya/v1/users`:

```json
{ "username": "sanne", "password": "...", "role": "member" }
```

```json
{ "id": "0198f2c0-...", "username": "sanne", "role": "member" }
```

`role` mag bij aanmaken nooit `owner` zijn; die rol ontstaat uitsluitend via `/auth/setup`.

`GET /pleya/v1/users`: `owner` en `admin` zien iedereen; `member` en `restricted` zien in dit antwoord
uitsluitend zichzelf.

`GET /pleya/v1/users/me` geeft één `User`: die van de aanvrager. Elke rol krijgt `200`, want het doel
is de aanvrager zelf en er staat geen id in het pad. Beschikbaar wanneer `capabilities.users` waar is;
`administration` is er niet voor nodig, en een lid dat zijn eigen rol wil weten hoeft geen beheerder
te zijn. Een oudere server kent de route niet en antwoordt `404`; een client valt dan terug op de naam
waarmee hij inlogde, en dat is precies wat er misgaat zodra iemand hernoemd wordt. `me` botst niet met
een id: er is geen `GET /pleya/v1/users/{id}`.

`PATCH /pleya/v1/users/{id}` accepteert `role`, `password`, of beide; minimaal één veld is verplicht.
Een poging om de owner te degraderen geeft `auth.owner_immutable`.

`DELETE /pleya/v1/users/{id}`: de owner verwijderen geeft `auth.owner_immutable`.

`PUT /pleya/v1/users/{id}/permissions` vervangt de volledige rechtenlijst van die gebruiker:

```json
{ "permissions": [
  { "library_id": "0198f2a1-...", "permission": "view" },
  { "library_id": "0198f2a2-...", "permission": "download" }
] }
```

```json
{ "items": [
  { "library_id": "0198f2a1-...", "permission": "view" },
  { "library_id": "0198f2a2-...", "permission": "download" }
] }
```

`manage` voor een `restricted` wordt geweigerd met `auth.permission_not_allowed` (`409`), en de hele
lijst gaat er dan af, ook de treden die op zichzelf wel mochten. Dit is de ene weigering op dit
endpoint die geen `404` is, en dat volgt uit de regel in plaats van er een uitzondering op te maken:
`404` verbergt het bestaan van iets dat de aanvrager niet mag zien, en de aanvrager is hier per
definitie een beheerder die de gebruiker en de bibliotheek allebei al mag zien. Er is niets te
verbergen, alleen iets uit te leggen, en een `404` liet een beheerder zoeken naar een gebruiker die er
gewoon was.

### 16.4 De autorisatiematrix

Dertig regels, elk met minstens één test tegen een gebruiker zonder recht. De eerste vijftien
zijn de bindende matrix van DEC-126; elke slice die daarna een endpoint toevoegt zet zijn eigen
regel erbij en sluit niet zonder (K.3 van het securityplan).

| # | Endpoint | Lekvector | Vereiste controle |
| --- | --- | --- | --- |
| 1 | `GET /libraries` | lijst | filter op zichtbare bibliotheken |
| 2 | `GET /libraries/{library_id}/items` | direct id | recht op de bibliotheek, anders `404` |
| 3 | `GET /items/{item_id}` | direct id | bibliotheek van het item, anders `404` |
| 4 | `GET /items/{item_id}/children` | direct id | idem |
| 5 | `GET /search` | resultaten | filter; een verborgen titel komt niet terug |
| 6 | `GET /hubs/{hub_id}` | resultaten **en** `?library_id=` | filter, plus `404` op een verboden `library_id` |
| 7 | `GET /artwork/{artwork_id}` | direct id | via het item, anders `404` |
| 8 | `GET /subtitles/{subtitle_id}` | direct id, **plus streamtokenpad** | anders `404`, ook met een geldig streamtoken |
| 9 | `GET /stream/{version_id}` | direct id, **plus streamtoken en streamsessie** | anders `404`, op alle drie de paden |
| 10 | `POST /auth/stream-token` | `version_id` in de body | `404` bij geen recht, zodat het bestaan niet lekt |
| 11 | `POST /auth/stream-session` | `version_id` in de body | idem |
| 12 | `POST /watch-state` | `item_id` in de body | `404` bij geen recht |
| 13 | `GET /watch-state` | lijst met item-ids | filter op nu zichtbare items, niet alleen op de gebruiker |
| 14 | `GET /users` | lijst | `member`/`restricted` zien alleen zichzelf |
| 15 | `GET /sessions`, `DELETE /sessions/{id}` | sessie-id | eigen sessies, of `admin`; anders `404` |
| 16 | `GET /settings`, `PATCH /settings` | het bestaan van het beheeroppervlak | klasse `admin`; `member` en `restricted` krijgen `404` met dezelfde body als een beheerhandeling op een ander (S1.2) |
| 17 | `GET /server` | hoe de server draait | de beheervelden (17b.1) alleen voor klasse `admin`; een lid krijgt `200` met precies het antwoord dat het altijd kreeg. De regel telt ze niet op: het waren er acht bij S1.3, negen na `web_origin` (S1.8) en tien na `mcp` (S1.6), en een aantal in deze kolom veroudert stil bij elke slice die er een bij zet |
| 18 | `GET /server/environment` | omgeving en credentials | klasse `admin`, `404` voor de rest; alleen `PLEYA_SERVER_*` plus een gemaskeerde `DATABASE_URL`, en een naam die een geheim aankondigt gaat er in zijn geheel af |
| 19 | `GET /server/log` | logregels met paden, adressen en tokens | klasse `admin`, `404` voor de rest; uit een ringbuffer in het geheugen en nooit uit een bestand, geredigeerd op de weg erin |
| 20 | `POST /server/connectivity-check` | de server als prober van het interne netwerk | klasse `admin`, `404` voor de rest; geen aanvraagbody, doel is altijd het eigen `public_url`, vaste time-out, geen omleidingen, en een letterlijk privé-adres komt niet door `PATCH /settings` |
| 21 | `POST /server/rotate-signing-key` | elke sessie van het huishouden | klasse `admin`, `404` voor de rest; `confirm: "rotate"` verplicht, en het antwoord draagt de nieuwe sleutel niet |
| 22 | `GET /users/me` | niets | klasse `authenticated`, en de enige regel waar élke rol `200` krijgt: het doel is de aanvrager zelf, er staat geen id in het pad en er is geen parameter, dus er valt niets te raden. Het antwoord bevat nooit een andere gebruiker (S1.4) |
| 23 | `GET /stream-sessions` | wie er kijkt, op welk toestel, en waarnaar | klasse `admin`, `404` voor de rest; geen geheim van de streamsessie en geen token in het antwoord, en de lijst bevat uitsluitend sessies die op dit moment nog bytes kunnen ophalen (S1.4) |
| 24 | `POST /auth/api-tokens` | een credential met te veel bereik of te lange geldigheid | klasse `authenticated` op zichzelf, `admin` met `user_id` van een ander. Het bereik wordt getoetst tegen de rol van de **eigenaar** en niet die van de aanvrager, anders is `user_id` een manier om een lid beheerrechten te geven zonder zijn rol te wijzigen. Een aanvraag die zelf met een API-token binnenkomt mag alleen minten met bereik `admin`; anders `404`, byte-gelijk aan een beheerroute (S1.5) |
| 25 | `GET /auth/api-tokens` | het bestaan van andermans agents | klasse `authenticated` op zichzelf, `admin` met `?user_id=`; anders `404`. Nooit een geheim, en nooit de hash ervan (S1.5) |
| 26 | `GET /audit` | wie wat wanneer deed, inclusief mislukte logins | klasse `admin`, `404` voor de rest. Niet "de eigen regels voor iedereen": de lijst is niet per gebruiker te filteren zonder de regels zonder gebruiker, juist de mislukte logins, ergens te laten vallen, en een auditlog met stille gaten is erger dan geen (S1.5) |
| 27 | `POST /auth/login`, `POST /auth/refresh` in cookiemodus | een vreemde pagina die de refreshcookie van de browser laat meeliften | klasse `public`, dus de drie rollen zeggen hier niets; wat er wél op past is de **herkomst**. Alleen same-origin, `web_origin` of een waarde uit `cors_origins`; iets anders of geen `Origin` geeft `403` `auth.origin_rejected`. De cookie draagt `Path=/pleya/v1/auth/refresh` en `SameSite=Strict`, dus hij bereikt geen andere route en reist niet cross-site (S1.8, hoofdstuk 17d) |
| 28 | `POST /libraries` | het bestaan van het beheeroppervlak | klasse `admin`, `404` voor de rest; gesloten body (S2.2) |
| 29 | `PATCH /libraries/{id}` | direct id | klasse `admin`, `404` voor de rest, ook op een bestaande bibliotheek waar de aanvrager alleen `view` op heeft: een bibliotheekrecht is geen beheerrol (S2.2) |
| 30 | `DELETE /libraries/{id}` | direct id, plus de bevestiging | klasse `admin`, `404` voor de rest; de bevestiging (`confirm: "<title>"`) wordt pas getoetst ná de rolcontrole, dus een lid krijgt nooit `409` (K rij 16, S2.2) |
| 31 | `GET /storage/roots` | welke mediamounts en bibliotheken deze installatie kent | klasse `admin`, `404` voor de rest (S2.3) |
| 32 | `POST /storage/roots/recheck` | een meetronde forceren op elke geclaimde root | klasse `admin`, `404` voor de rest; geen aanvraagbody, en het antwoord draagt geen gevoelige data terug (S2.3) |
| 33 | `POST /libraries/{id}/scan` | het bestaan van het beheeroppervlak en een scan die een schijf bezighoudt | klasse `admin`, `404` voor de rest (S2.4) |
| 34 | `GET /scans` | welke bibliotheken en paden deze installatie scant | klasse `admin`, `404` voor de rest (S2.4) |
| 35 | `GET /scans/{id}` | direct id, plus de laatste foutmelding en het pad in behandeling | klasse `admin`, `404` voor de rest (S2.4) |
| 36 | `GET /jobs` | wat de server op de achtergrond doet | klasse `admin`, `404` voor de rest (S2.4) |
| 37 | `POST /jobs/{id}/cancel` | direct id | klasse `admin`, `404` voor de rest (S2.4) |
| 38 | `POST /jobs/{id}/retry` | direct id | klasse `admin`, `404` voor de rest (S2.4) |
| 39 | `GET /watch-history` | wat huisgenoten de laatste dagen hebben afgekeken | klasse `admin`, `404` voor de rest; `GET /watch-state` blijft de eigen lijst van iedere gebruiker (DEC-143) |
| 40 | `POST /libraries/{id}/adopt` | direct id, en het stilleggen van de `.env`-regel voor een bibliotheek | klasse `admin`, `404` voor de rest; geen body, en de overname verandert uitsluitend `managed` (S2.5) |
| 41 | `GET /libraries/{id}/metadata-coverage` | de dekking van beschrijvende velden en de genrepoort van één bibliotheek | klasse `admin`, `404` voor de rest, en `404` voor een bibliotheek die niet bestaat (venster 3, B5) |
| 42 | `GET /metadata/attention` | de titels die niet vanzelf een providermatch kregen, of die een beheerder afwees | klasse `admin`, `404` voor de rest; afgekapt op `limit` (standaard 100, hoogstens 500), `total` is het werkelijke aantal (S22.5) |
| 43 | `PUT /items/{id}/metadata-match` | de keuze van een beheerder voor een providernummer, en het meteen ophalen van die titel | klasse `admin`, `404` voor de rest en voor een item dat geen film of serie is; alleen een positief geheel getal komt door, anders `library.invalid_match` (S22.5) |
| 44 | `DELETE /items/{id}/metadata-match` | het wegnemen van wat de provider bij dit item zette, en het nooit meer terugkomen | klasse `admin`, `404` voor de rest en voor een item dat geen film of serie is; idempotent; velden uit een sidecar blijven staan (S22.5) |
| 45 | `GET /libraries/{id}/facets` | de waarden en tellingen van één bibliotheek, en de kijktelling van de aanvrager | klasse `authenticated` met dezelfde bibliotheekautorisatie als de lijst: `404` voor een bibliotheek buiten bereik of die niet bestaat; de kijktelling geldt alleen voor de aanvrager (venster 3, D1) |
| 46 | `POST /playback/plan` | de keuze van een versie en leveringswijze voor een toestel, en de reden | klasse `authenticated` met de bibliotheekautorisatie van het item: `404` voor een item buiten bereik of dat niet bestaat, op de identiteitsas hetzelfde antwoord als een onbekend id (venster 5, S17) |
| 47 | `POST /playback/sessions/{id}/heartbeat` | het levend houden van een omzetsessie | klasse `authenticated`, alleen de gebruiker die de sessie startte; voor ieder ander, ook een beheerder, `404` zoals voor een sessie die niet bestaat (venster 5, S18) |
| 48 | `DELETE /playback/sessions/{id}` | het stoppen en opruimen van een omzetsessie | als regel 47 |
| 49 | `GET /playback/sessions/{id}/{file}` | de afspeellijst, het initsegment en de segmenten van een omzetsessie | klasse `authenticated` of met `stream_token` of browser-streamsessie zoals de stream; een bearer alleen voor de eigenaar van de sessie, een token alleen voor de versie die wordt omgezet |
| 50 | `GET /transcode-sessions` | de lopende omzetsessies van iedereen, het maximum en of er hardwareversnelling is | klasse `admin`, `404` voor de rest (venster 5, S18.5) |
| 51 | `DELETE /transcode-sessions/{id}` | het stoppen van de omzetsessie van wie dan ook | klasse `admin`, `404` voor de rest, ook voor een id dat niet bestaat; komt in het auditlog als `stopTranscodeSession` |
| 52 | `GET /history` | de afspeelgeschiedenis van de aanvrager | klasse `authenticated`, alleen de eigen regels en alleen uit bibliotheken die de aanvrager mag zien (venster 6, S20) |
| 53 | `GET /favorites` | de favorieten van de aanvrager | als regel 52 |
| 54 | `PUT /favorites/{id}` | een item als favoriet zetten | klasse `authenticated` met de bibliotheekautorisatie van het item: `404` voor een item buiten bereik of dat niet bestaat |
| 55 | `DELETE /favorites/{id}` | een item uit de favorieten halen | als regel 54 |
| 56 | `PUT /ratings/{id}` | een waardering bewaren | als regel 54 |
| 57 | `DELETE /ratings/{id}` | een waardering wegnemen | als regel 54 |
| 58 | `GET /track-preferences/{id}` | de voorkeur voor audio en ondertitels bij een item | als regel 54 |
| 59 | `PUT /track-preferences/{id}` | die voorkeur vastleggen | als regel 54 |
| 60 | `DELETE /track-preferences/{id}` | die voorkeur weghalen | als regel 54 |
| 61 | `POST /downloads` | een bestand klaarzetten om te downloaden | klasse `authenticated` met bibliotheekautorisatie en het recht `download`: `404` voor een bibliotheek buiten bereik, `403` `library.download_not_permitted` voor wie alleen mag kijken (venster 6, S23) |
| 62 | `GET /downloads` | de eigen downloads | klasse `authenticated`, alleen de eigen rijen |
| 63 | `GET /downloads/{id}` | de stand van een download | alleen de eigenaar; elke ander krijgt de canonieke `404`, ook de admin |
| 64 | `GET /downloads/{id}/file` | de bytes, met `ETag`, `Digest` en hervatten | als regel 63, en het recht `download` wordt opnieuw getoetst |
| 65 | `DELETE /downloads/{id}` | een download weghalen | als regel 63 |
| 66 | `GET /backups` | de back-ups, met doel, tijdstip en bewaartermijn | klasse `admin`, `404` voor de rest (venster 7, S25) |
| 67 | `POST /backups` | nu een back-up maken | klasse `admin` |
| 68 | `GET /backups/{id}` | één back-up met zijn laatste hersteltest | klasse `admin` |
| 69 | `POST /backups/{id}/verify` | een hersteltest starten | klasse `admin` |
| 70 | `POST /backups/{id}/restore` | een back-up terugzetten | klasse `admin`, met de bevestigingszin uit `restore_confirmation` |
| 71 | `GET /users/me/memory` | eigen Big P-geheugen | eigen sessiebearer, owner/admin/member; restricted en elk API-token 403 `memory.not_permitted` |
| 72 | `PUT /users/me/memory` | volledige eigen geheugensnapshot met CAS | als regel 71, geen user-id in de body |
| 73 | `POST /users/me/memory/clear` | eigen geheugen wissen en epoch roteren | als regel 71, geldige epoch en base_revision |
| 74 | `GET /items/{item_id}/activity` | wie in het huishouden een item keek, met gebruikersnamen | elke rol antwoordt; item buiten bereik `404` zoals regel 3; `restricted` ziet alleen zichzelf; anderen alleen als ze delen (`restricted` is opt-in, de rest opt-out) en recht op de bibliotheek hebben (14b) |
| 75 | `GET /users/me/activity-sharing` | de eigen keuze om te delen | klasse `authenticated`, geen id in het pad, dus er valt niets te raden |
| 76 | `PUT /users/me/activity-sharing` | de eigen keuze zetten | als regel 75; een API-token onder bereik `admin` krijgt `403` (17c.2) |
| 77 | `DELETE /history` | de eigen geschiedenis wissen | klasse `authenticated`, alleen de eigen regels; de kijkstatus blijft; een API-token onder bereik `admin` krijgt `403` (S20.4, 17c.2) |
| 78 | `DELETE /history/{id}` | één eigen geschiedenisregel wissen | als regel 77, `404` voor een regel van een ander of die niet bestaat |
| 79 | `GET /ratings` | de gewaardeerde titels van de aanvrager | als regel 52 |
| 80 | `GET /collections` | lijst van lijsten | alleen wat de aanvrager mag zien; aantallen en artwork per kijker |
| 81 | `POST /collections` | geen | klasse `authenticated`, de aanvrager wordt eigenaar; delen alleen `owner` en `admin` |
| 82 | `GET /collections/{id}` | direct id | buiten zicht `404`, ook voor `owner` en `admin` |
| 83 | `PATCH /collections/{id}` | direct id | als regel 82; zichtbaar en van een ander `403`; delen alleen `owner` en `admin` |
| 84 | `DELETE /collections/{id}` | direct id | als regel 83 |
| 85 | `GET /collections/{id}/items` | inhoud | als regel 82; een item buiten de bibliotheken van de kijker ontbreekt |
| 86 | `PUT /collections/{id}/items` | item-ids in de body | als regel 83; een item buiten zicht is `404` |
| 87 | `POST /collections/{id}/items` | item-ids in de body | als regel 86 |
| 88 | `DELETE /collections/{id}/items/{item_id}` | direct id | als regel 86 |
| 89 | `GET /playlists` | lijst van lijsten | alleen wat de aanvrager mag zien; aantallen en artwork per kijker |
| 90 | `POST /playlists` | geen | klasse `authenticated`, de aanvrager wordt eigenaar |
| 91 | `GET /playlists/{id}` | direct id | buiten zicht `404`, ook voor `owner` en `admin` |
| 92 | `PATCH /playlists/{id}` | direct id | als regel 91; zichtbaar en van een ander `403` |
| 93 | `DELETE /playlists/{id}` | direct id | als regel 92 |
| 94 | `GET /playlists/{id}/items` | inhoud | als regel 91; een item buiten de bibliotheken van de kijker ontbreekt |
| 95 | `PUT /playlists/{id}/items` | item-ids in de body | als regel 92; een item buiten zicht is `404` |
| 96 | `POST /playlists/{id}/items` | item-ids in de body | als regel 95 |
| 97 | `DELETE /playlists/{id}/items/{item_id}` | direct id | als regel 95 |
| 98 | `GET /items/{id}/metadata-match` | gekozen en toegepaste metadata-identiteit/status | klasse `admin`, verse scope/rol; canonieke `404` voor de rest; film/serie, anders `library.not_found`; metadata_match_status (9.4b) |
| 99 | `GET /items/{id}/metadata-search` | begrensde read-only titel/jaarzoeking | klasse `admin`, actuele item/libraryscope, metadata_search; provider uit 503 |
| 100 | `GET /items/{id}/metadata-candidates/{external_id}` | alleen gekozen-kandidaatdetails | klasse `admin`, actuele item/libraryscope, metadata_search; provider uit 503 |
| 101 | `GET /items/{id}/metadata-candidate-artwork` | vaste-host read-only beeldpreview | klasse `admin`, actuele item/libraryscope, metadata_search; provider uit 503 |
| 102 | `GET /items/{id}/metadata` | effectieve velden, bron en lock | klasse `admin`, actuele item/libraryscope; metadata_overrides; film/serie |
| 103 | `PUT /items/{id}/overrides` | gesloten typed partiële handmatige veldlocks | klasse `admin`, actuele item/libraryscope; metadata_overrides; geen identiteitswrite |
| 104 | `DELETE /items/{id}/overrides/{field}` | veilige ontgrendeling naar actuele bron | klasse `admin`, actuele item/libraryscope; metadata_overrides; 409 behoudt lock bij onvoldoende bronbewijs |
| 105 | `GET /items/{id}/artwork-candidates` | begrensde itemgebonden lokale/TMDB-keuzes en duurzame pins | klasse `admin`, actuele item/libraryscope; artwork_choices; film/serie |
| 106 | `PUT /items/{id}/artwork` | poster/achtergrond pinnen of null-ontpinnen | klasse `admin`, actuele item/libraryscope; artwork_choices; gesloten body/EOF en actuele base_token |
| 107 | `POST /companion/ticket` | een ticket over een ander | klasse `authenticated` en elke rol, maar het ticket gaat altijd over de aanvrager zelf (`sub` uit het accesstoken, geen doel in de aanvraag); een API-token krijgt `403` met `auth.scope_insufficient`; DEC-207 |
| 108 | `POST /libraries/{id}/empty-trash` | titels verwijderen waarvan de bestanden weg zijn, met hun kijkstatus | klasse `admin`, `404` voor de rest; botst met een wachtende of lopende scan van die bibliotheek (`409` `library.scan_in_progress`) (17f) |
| 109 | `POST /libraries/{id}/refresh-metadata` | een providerronde over een hele bibliotheek | klasse `admin`, `404` voor de rest; afgewezen en onbesliste titels blijven buiten (17f) |
| 110 | `POST /items/{id}/watch-state` | kijkstatus van een hele serie in één aanvraag | klasse `authenticated` en elke rol, over de eigen kijkstatus; item buiten de bibliotheken van de aanvrager `404` zoals regel 12 (14.1c, DEC-210) |
| 111 | `POST /items/{id}/refresh-metadata` | een providerronde over één titel | klasse `admin`, `404` voor de rest; afgewezen en onbesliste titels blijven buiten (17f, DEC-210) |
| 112 | `DELETE /items/{id}` | bestanden van de opslag wissen | klasse `admin` én recht `manage` op de bibliotheek: buiten zicht `404`, zichtbaar maar geen owner of admin met `manage` `403` `library.delete_not_permitted`; een API-token `403` `auth.scope_insufficient`; standaard uit (17h, DEC-212) |
| 113 | `POST /auth/refresh` met `attempt_id` | een ingetrokken of doorgegane sessie terughalen met een oud refreshtoken | klasse `public`, dus geen rol; de beslissing is het bewijs. Buiten het respijtvenster alleen een nieuw paar als het kenmerk gelijk is aan dat van de rotatie, de opvolger nooit is aangeboden, de sessie niet is ingetrokken en het oude token niet verlopen is; anders `auth.refresh_token_reused` zoals zonder het veld. In cookiemodus `auth.token_invalid` zonder rotatie (17d.6, DEC-204) |
| 114 | `GET /items/{id}/related` | titels uit een bibliotheek buiten bereik, via de aanbevelingen bij een titel | klasse `authenticated` en elke rol; item buiten bereik `404` zoals regel 3; de lijst bevat alleen titels uit bibliotheken van de aanvrager (9.4d) |
| 115 | `GET /people/{person}/items` | of een persoon voorkomt in een bibliotheek buiten bereik | klasse `authenticated` en elke rol; alleen titels uit bibliotheken van de aanvrager; geen treffers is een lege lijst, nooit `404` (9.4d) |
| 116 | `DELETE /auth/stream-session/{id}` | de stream van een ander afbreken, of zien of zijn sessie bestaat | klasse `authenticated` en elke rol; werkt alleen op een sessie van de aanvrager zelf uit dezelfde login-sessie; in elk ander geval `204` zonder gevolg |


**Regel 27 is de eerste regel op een `public`-endpoint, en daarom heeft hij een andere vorm dan de
zesentwintig ervoor.** Die gaan over een identiteit die te weinig recht heeft en om die reden een
`404` krijgt. Op login en refresh is er per definitie nog geen identiteit: het endpoint bestaat juist
om er een te maken. De lekvector zit dan niet in wie het vraagt maar in wat de browser er
automatisch bij doet, en de enige controle die daarop past is die op de origin. Hij staat in deze
matrix en niet ernaast omdat K.3 van het securityplan geen uitzondering kent: elke slice die een
autorisatiebeslissing toevoegt zet zijn regel erbij, ook wanneer die beslissing niet over een rol
gaat.

Regel 22 is de enige waar geen enkele rol wordt geweigerd, en hij staat er juist daarom: een
implementatie die hem per ongeluk achter `requireAdmin` zet blijft voor `owner` en `admin` groen op
elke andere controle, en breekt alleen voor de twee rollen die niemand handmatig probeert.

Regel 24 en 25 lijken daarop maar zijn het niet: zonder `user_id` antwoorden ze elke rol, mét
`user_id` van een ander zijn ze een beheerhandeling. Dat is dezelfde vorm als regel 15, en met opzet
geen admin-only oppervlak. Een lid dat een leestoken voor zijn eigen bibliotheek wil, zou anders een
beheerder moeten vragen die alleen een token met de rechten van dat lid kán maken: hetzelfde token,
met een mens ertussen. En was elk API-token een beheerding, dan zou `auth.scope_exceeds_role` een
dode code zijn, want een beheerder overschrijdt zijn eigen rol nooit.

**Het bereik van een API-token begrenst de adminklasse, ook wanneer de rol hem haalt.** Een token met
bereik `read` of `maintenance` zakt door dezelfde poort als een lid, met dezelfde 404: het
beheeroppervlak hoort net zomin te bestaan voor een credential dat er niet bij mag als voor een
gebruiker die er niet bij mag. Onder die klasse verandert het bereik niets, want daar zijn het de
eigen rechten van de eigenaar, en die worden per aanvraag opnieuw gelezen.

Regel 17 tot en met 21 en regel 23 hebben één ding gemeen dat de eerste zestien niet hebben: ze lekken
niets uit de bibliotheek maar uit de installatie. Een lijst omgevingsvariabelen, een logregel met een pad of
een adres, en de vraag of de server via een proxy draait zijn samen genoeg om te weten waar hij
staat en waar hij aan hangt. Vandaar dat regel 17 de enige is waar het endpoint zelf gewoon
antwoordt en alleen de velden meebewegen met de klasse.

Regel 8 tot en met 11 zijn de subtiele: een streamtoken of streamsessie leeft twee tot vijf minuten
zelfstandig nadat hij is uitgegeven. De rechtencontrole staat daarom op het **aanvraagpad**, niet
alleen op het mint-moment; anders overleeft een ingetrokken recht precies zo lang als het token.
Regel 13 is de gemakkelijkst vergetene: kijkstatus is per gebruiker gescheiden, maar een rij blijft
bestaan nadat het recht op de bijbehorende bibliotheek is ingetrokken.

---

## 17. Sessies en intrekking

Beschikbaar wanneer `capabilities.sessions` waar is. Een sessie is één toestel, niet één gebruiker:
intrekking van sessie A logt niet de andere toestellen van dezelfde gebruiker uit.

### 17.1 Inzage en intrekking

| Methode en pad | Klasse |
| --- | --- |
| `GET /pleya/v1/sessions` | `owner` op eigen sessies, `?user_id=` voor `owner`/`admin` |
| `DELETE /pleya/v1/sessions/{id}` | `owner` op eigen sessies, `admin` op elke sessie |

```json
{ "items": [
  { "id": "0198f2d0-...", "device_name": "iPhone van Sanne",
    "created_at": "2026-08-24T09:12:00Z", "last_seen_at": "2026-08-24T10:41:22Z",
    "current": true },
  { "id": "0198f2d0-...", "device_name": "Legacy device",
    "created_at": "2026-08-10T18:03:00Z", "last_seen_at": "2026-08-23T21:00:05Z",
    "current": false }
] }
```

`current: true` markeert de sessie die de aanvraag zelf doet. Een sessie-id dat niet van de
aanvrager is en waar de aanvrager geen recht op heeft geeft `404` (`auth.session_not_found`), dezelfde
regel als overal.

`DELETE /pleya/v1/sessions/{id}` geeft `204`, zet `revoked_at`, en trekt daarmee ook de refreshtokens
en browserstreamsessies van die sessie in.

`POST /pleya/v1/auth/logout` (6.4b) doet uitsluitend de eigen, huidige sessie en vervangt dit endpoint
niet: een ander toestel intrekken kan alleen met `DELETE /sessions/{id}`.

### 17.2 De maximale revocatielatentie is twee seconden

Een ingetrokken sessie is binnen **ten hoogste twee seconden** ongeldig, ook voor een lopende
`GET /stream`-aanvraag met een streamtoken die op het intrekkingsmoment al onderweg was. Dit geldt
symmetrisch voor het accesstoken, het streamtoken en de browser-streamsessie: alle drie falen zodra
hun sessie ingetrokken is.

---

## 17a. Serverinstellingen

`GET /pleya/v1/settings` en `PATCH /pleya/v1/settings` zijn klasse `admin`. Ze kwamen met S1.2,
binnen protocolvenster 1 (DEC-135 en DEC-136).

### 17a.1 Twee lagen, en de bron staat erbij

Een instelling komt uit de omgeving waarmee de server startte, of uit de tabel `server_settings`.
Een ontbrekende rij betekent "neem de omgeving", dus de tabel bevat alleen wat een beheerder
werkelijk gewijzigd heeft. Elke sleutel in het antwoord draagt daarom `source`: `env` of `db`.
Zonder dat veld zou een beheerder niet kunnen zien of hij naar een default kijkt of naar zijn eigen
keuze, en dat verschil bepaalt of terugzetten iets doet.

De set is altijd volledig. Een sleutel die niemand ooit heeft gewijzigd staat er met zijn
omgevingswaarde en `source: env`, en niet als ontbrekend veld.

### 17a.2 Elke sleutel heeft een grens

| Sleutel | Vorm | Grens |
| --- | --- | --- |
| `server_name` | tekst | 1 tot 64 tekens |
| `access_token_ttl` | duur | `1m` tot `60m` |
| `refresh_token_ttl` | duur | `24h` tot `2160h` |
| `stream_token_ttl` | duur | `1m` tot `15m` |
| `stream_session_ttl` | duur | `5m` tot `120m` |
| `max_stream_sessions` | geheel getal | 1 tot 32; met `capabilities.stream_session_end` het aantal toestellen van één gebruiker dat tegelijk kijkt, zonder die vlag het aantal actieve streamsessies per gebruiker |
| `public_url` | tekst | absolute `http`- of `https`-URL, geen inloggegevens, geen querystring, geen fragment, geen letterlijk privé-adres; leeg is toegestaan |
| `web_origin` | tekst | een origin: `schema://host[:poort]`, `http` of `https`, geen pad, geen inloggegevens, geen querystring, geen fragment; een privé-adres is hier wél toegestaan; leeg is toegestaan |
| `cors_origins` | lijst van tekst | ten hoogste 16 origins in dezelfde vorm als `web_origin`, elk uniek, geen `*`; de lege lijst is de default |

Een duur heeft dezelfde vorm als de omgevingsvariabele ernaast (`15m`, `720h`), zodat een beheerder
niet twee notaties hoeft te kennen voor dezelfde instelling. Wat eruit komt kun je zo weer
insturen.

Een waarde buiten de grens geeft `400` met `settings.invalid_value`, en `details` draagt `field`,
`minimum` en `maximum`. De body is gesloten: een onbekende sleutel is een fout en geen veld dat stil
wegvalt (regel 5 van hoofdstuk 3). Een patch met een geldige en een ongeldige sleutel wijzigt er
nul; half doorgevoerd beheer laat een antwoord achter dat niet klopt met wat er staat.

`public_url` kwam met S1.3 en heeft geen lengtegrens maar een vormgrens. De reden is dat hij het
enige doel is dat `POST /server/connectivity-check` aanroept: een waarde die naar `169.254.169.254`
of naar de buren wijst maakt van een beheerknop een scanner van het interne netwerk. Een **naam**
wordt niet opgezocht, want wie de zone beheert kan hem na de controle toch verzetten; wat de
controle koopt is dat een beheerder de server niet met één `PATCH` op een metadata-endpoint kan
richten.

De omgevingslaag valt daar bewust buiten. `PLEYA_SERVER_PUBLIC_URL` komt van wie de container
draait, en op een thuisnetwerk ís `192.168.x.y` het juiste publieke adres. De grens ligt bij wat er
over de API binnenkomt, niet bij wat de operator zelf instelt.

`web_origin` en `cors_origins` kwamen met S1.8 en dragen die privé-grens níét. Ze zijn geen doel dat
de server aanroept maar een verwachting over wie hém aanroept, dus de aanval uit K rij 13 bestaat er
niet. Het omgekeerde geldt wel: `http://nas:8832` en `http://192.168.1.10:8832` zijn precies de
waarden die een thuisopstelling nodig heeft, en die weigeren zou de instelling onbruikbaar maken op
het netwerk waar Pleya Server thuishoort. Wat er wél af gaat is alles wat een origin niet is: een
pad, een querystring, een fragment, inloggegevens, en `*`.

### 17a.3 Wat geen instelling is

Bindadres, vertrouwde proxy's, de schrijfbare paden en de ondertekensleutel staan hier bewust niet
tussen. Wie het bindadres over de API kan zetten kan de server van het netwerk halen of hem juist
openzetten, en dat hoort bij het draaien van de container en niet bij beheer in de app.

### 17a.4 Een wijziging geldt meteen

Een geslaagde `PATCH` geldt vanaf het eerstvolgende verzoek: het eerstvolgende accesstoken draagt de
nieuwe TTL, `GET /server` toont de nieuwe naam, en de grens voor streams volgt de nieuwe waarde.
Zonder die eigenschap zou een beheerscherm een instelling tonen die niet draait tot iemand de
container herstart.

---

## 17b. Serverdiagnostiek

Vijf endpoints van klasse `admin`, plus tien velden die `GET /pleya/v1/server` er voor een
beheerder bij krijgt. De eerste vier endpoints plus acht van de velden kwamen met S1.3, het overzicht
van lopende streams (17b.6) met S1.4, `web_origin` met S1.8 en `mcp` met S1.6, allemaal binnen
hetzelfde protocolvenster 1.

### 17b.1 `GET /server` groeit met de klasse en niet met een parameter

Een lid krijgt `id`, `name`, `version` en `started_at`, precies zoals sinds PS-2. Een beheerder
krijgt daarnaast `public_url`, `web_origin`, `listen`, `behind_proxy`, `trusted_proxies[]`, `build`,
`database{version, schema}`, `ffprobe{found, version}`, `health{ready, jobs_running, jobs_failed}` en
`mcp{enabled, url, tool_count}`.

`mcp` is de enige van de tien die nu nog niets meet: `enabled` is `false` en `tool_count` is `0`
zolang `capabilities.mcp` uit staat. Het object staat er toch, omdat de vorm bij dit protocolvenster
hoort en de laag zelf bij een latere slice; een afwezig object zou straks iets anders betekenen dan
nu, terwijl het antwoord hetzelfde blijft.

Geen `?fields=` en geen tweede endpoint. Wie de velden krijgt is een beheerder, en wie ze niet
krijgt heeft geen manier om te zien dat ze bestaan. Een client leest daar meteen uit of hij het
beheeroppervlak moet tonen.

`behind_proxy` gaat over **deze aanvraag** en niet over de configuratie: hij is waar wanneer de
tegenpartij in `trusted_proxies` staat én er werkelijk een forwarding-header op stond. Zonder de
eerste voorwaarde zou elke client zelf bepalen wat de server hier antwoordt.

`ffprobe` is gemeten bij het opstarten. Een subprocess starten om een beheerscherm te vullen is een
prijs per verzoek voor een antwoord dat in een container niet verandert.

### 17b.2 Het log komt uit het geheugen

`GET /pleya/v1/server/log?level=&limit=` geeft de laatste vijfhonderd regels uit een ringbuffer,
nieuwste eerst. Nooit uit een bestand: een endpoint dat een pad opent is een bestandsbrowser met een
filter ervoor, en er is geen versie van dat idee die veilig blijft zodra iemand het pad mag
beïnvloeden.

De regels zijn geredigeerd op de weg de buffer **in**. Daardoor bestaat er geen leespad dat de
redactie kan overslaan, en staat een token dat per ongeluk in een logregel belandde ook niet in het
geheugen van het proces te wachten op een lezer. De denylist is dezelfde als die van de app; de
gedeelde testvectoren staan in `pleya_verify/redact/cases.json`.

`level` is unknown-safe: een waarde die deze server niet kent is geen fout maar geen filter. `limit`
loopt van 1 tot 500, en een hogere waarde wordt daarheen teruggebracht in plaats van geweigerd; de
bovengrens is de capaciteit van de buffer, dus een grotere zou een belofte zijn die niet waar te
maken is.

`message` draagt het bericht met zijn attributen erachter. Zonder die attributen zou de helft van
elke regel wegvallen: een fout staat niet in het bericht maar in het veld ernaast, en "interne fout"
zonder `error=` is een aankondiging en geen logregel.

### 17b.3 De omgeving, gemaskeerd

`GET /pleya/v1/server/environment` toont `PLEYA_SERVER_*` plus een gemaskeerde `DATABASE_URL`, en
verder niets. De rest van de procesomgeving hoort bij de container en kan credentials van heel
andere diensten dragen.

Een variabele waarvan de naam een geheim aankondigt (`PASSWORD`, `SECRET`, `KEY`, `TOKEN`, en
verwanten, per woord en niet per deelstring) gaat er in zijn geheel af, ook wanneer de waarde er
geen is. `PLEYA_SERVER_ACCESS_TOKEN_TTL` komt dus als `[REDACTED]` terug. Dat kost niets, want de
TTL staat met zijn bron en zijn grens in `GET /settings`, en het houdt de regel op één vraag die
niet per variabele opnieuw beoordeeld hoeft te worden.

`redacted` zegt per regel of de getoonde waarde de echte is. Zonder dat veld zou een beheerder een
gemaskeerde DSN voor de werkelijke instelling aanzien.

### 17b.4 De bereikbaarheidscontrole kent één doel

`POST /pleya/v1/server/connectivity-check` heeft geen aanvraagbody, en dat is de beveiliging: het
doel is altijd het eigen `public_url`, dus er is niets aan de aanvrager om het ergens anders heen te
richten. Vaste time-out, geen omleidingen volgen.

Twee metingen. `public_url_reachable` vraagt `/pleya/v1/info` op en zegt of het adres van buitenaf
terugkomt bij deze server. `range_intact` vraagt zestien bytes van de meegeleverde bundel met een
`Range`-header en eist `206` met een `Content-Range`. Een tussenliggende proxy die ranges wegbuffert
antwoordt `200` met het hele bestand; dat is in HTTP-termen geen fout, maar het breekt direct play
en is aan de clientkant een speler die bij elke seek hapert.

Zonder ingesteld `public_url` zijn beide `false`. Dat is het eerlijke antwoord op een vraag die
nergens heen kan, en geen fout.

### 17b.5 Sleutelrotatie trekt alles in

`POST /pleya/v1/server/rotate-signing-key` vraagt `confirm: "rotate"` en antwoordt `204`. Een fout
of ontbrekend woord geeft `409 server.confirm_mismatch`.

De volgorde ligt vast: **eerst elke sessie intrekken, dan pas de sleutel vervangen**. Een nieuwe
sleutel maakt op zichzelf alleen de ondertekende tokens ongeldig; het refreshtoken is een
ondoorzichtige string die gehasht in de database staat en van geen sleutel afhangt. Zou de sleutel
eerst gaan en de schrijfactie mislukken, dan blijft er een server over waarvan de accesstokens dood
zijn en de refreshtokens leven, en dan logt elke client zichzelf meteen weer in met precies de keten
die de beheerder wilde verbreken. Deze volgorde faalt de veilige kant op: iedereen uitgelogd, de
sleutel ongewijzigd.

Ook het token van de aanvrager is hierna dood. Opnieuw inloggen hoort erbij, en is het bewijs dat de
rotatie gewerkt heeft. Het antwoord draagt de nieuwe sleutel niet.

### 17b.6 Lopende streams

`GET /pleya/v1/stream-sessions` geeft de browser-streamsessies (6.4a) die op dit moment nog bytes
kunnen ophalen, met de gebruiker, het toestel, het item en de positie erbij.

```json
{ "items": [
  { "id": "0198f2d0-...", "user_id": "0198f2d0-...", "username": "michel",
    "device_name": "Apple TV woonkamer",
    "item_id": "0198f2d0-...", "item_title": "A3", "item_kind": "episode",
    "position_ms": 1830000, "duration_ms": 4380000,
    "started_at": "2026-09-05T20:04:11Z", "last_used_at": "2026-09-05T20:31:48Z",
    "expires_at": "2026-09-05T21:01:48Z" }
] }
```

**Actief betekent hier precies wat het streampad accepteert**, en geen haar breder: niet ingetrokken,
niet verlopen, en de auth-sessie waaruit de streamsessie is uitgegeven evenmin ingetrokken. Die derde
voorwaarde is de gemakkelijkst te vergeten, want de rij van de streamsessie ziet er dan ongeschonden
uit. Een overzicht dat ruimer telt toont iemand die op zijn eerstvolgende aanvraag een `401` krijgt,
en daar gaat een beheerder naar handelen.

`position_ms` komt uit de kijkstatus van diezelfde gebruiker op datzelfde item, niet uit de sessie:
die weet alleen welke versie er open staat. Zolang er niets is gerapporteerd ontbreken `position_ms`
en `duration_ms` allebei, en dat is iets anders dan positie nul.

Ongepagineerd, want het aantal is per gebruiker begrensd door `max_stream_sessions` (17a.2) toestellen
met elk ten hoogste acht sessies, plus de sessies van toestellen in rust die nog niet verlopen zijn,
en groeit dus met het huishouden en niet met de bibliotheek. Er staat geen geheim in: het geheim van een
streamsessie leeft uitsluitend in de cookie `pleya_ss_<id>`, en de id zelf is niet geheim.

Wat er niet in staat is de stamboom van een aflevering. Wie "serie S2 · A3" wil tonen haalt dat met
`item_id` uit `GET /pleya/v1/items/{item_id}`; een tweede, denormaliseerde kopie hier zou een tweede
bron maken voor dezelfde vraag.

### 17b.7 Kijkgeschiedenis van het huishouden

`GET /pleya/v1/watch-history?days=7` geeft per gebruiker de films en afleveringen die hij heeft
afgekeken (een opgeslagen telling boven nul) en die hij in de laatste `days` dagen echt heeft bekeken
(`last_played_at`). Klasse `admin`, toegevoegd door DEC-143 buiten venster 2. Een event met `copy: true`
(14.1b) is geen kijkbeurt: het staat hier niet in en verzet geen regel. Een gewone `mark_watched` staat
er wel in, ook als een handmatige markering naar een andere bron waaiert of een client zonder
`capabilities.watch_state_copy` hem als terugval stuurt.

```json
{ "days": 7, "truncated": false, "items": [
  { "user_id": "0198f2d0-...", "username": "sanne",
    "item_id": "0198f2d0-...", "item_title": "A3", "item_kind": "episode",
    "series_id": "0198f2d0-...", "series_title": "Severance",
    "watched": true, "play_count": 2, "updated_at": "2026-10-02T21:14:09Z" }
] }
```

Er is geen afspeellog. Een regel is het laatste echte moment van één gebruiker op één item, en dat
moment staat in `updated_at`; dezelfde lezing als Jellyfin en Emby met hun "laatst afgespeeld", dus wie
een film drie keer keek staat er één keer in. `days` loopt van 1 tot en met 31 en wordt geklemd, niet geweigerd; zonder parameter is het 7.
Nieuwste eerst en ten hoogste 1000 regels; `truncated` is waar als er meer waren.

Anders dan bij 17b.6 staat de serie van een aflevering er wel bij. De vraag die dit endpoint
beantwoordt is "wat is er het meest gekeken", en die telt per serie; een client die daarvoor elke
aflevering apart moet opzoeken doet honderden aanvragen voor één antwoord.

---

## 17c. API-tokens en het auditlog

Beschikbaar wanneer `capabilities.api_tokens` waar is. Het auditlog hoort bij het beheeroppervlak en
onderhandelt over `administration`.

### 17c.1 Een API-token is een sessie

Een agent kan de refreshflow niet lopen. Die vraagt een client die een antwoord bewaart, opnieuw
aanbiedt en op een rotatie reageert; wat een agent wel kan is één bearer meesturen. Dat token is een
gewone rij in `sessions` met `kind: api` en de tokennaam als `device_name`.

Dat is de hele architectuurkeuze, en hij is er een van weglaten. Er is één intrekkingspad
(`DELETE /sessions/{id}`), één register, één overzicht. Een apart tokenmodel ernaast zou twee
intrekkingspaden opleveren, en dan is de vraag "is dit credential nog geldig" op twee plekken te
beantwoorden en op één plek te vergeten.

| Methode en pad | Klasse |
| --- | --- |
| `POST /pleya/v1/auth/api-tokens` | `authenticated` op zichzelf, `admin` met `user_id` van een ander |
| `GET /pleya/v1/auth/api-tokens` | `authenticated` op zichzelf, `admin` met `?user_id=` |

```json
{ "token": { "id": "0198f2d0-...", "user_id": "0198f2d0-...",
             "name": "Home Assistant", "scope": "read",
             "created_at": "2026-09-05T09:00:00Z",
             "last_seen_at": "2026-09-05T09:00:00Z",
             "expires_at": "2026-12-04T09:00:00Z" },
  "secret": "plyat1_..." }
```

**Het geheim staat precies één keer in een antwoord.** De server bewaart alleen de SHA-256 ervan, net
als bij een refreshtoken, dus een tweede kans bestaat niet en een databasedump levert geen bruikbaar
token op. Het voorvoegsel `plyat1_` is geen versiering: het laat de server zonder gokken kiezen welk
verificatiepad hij loopt, en het maakt een gelekt geheim vindbaar in een logbestand of een
repository, precies de plek waar een langlevend token belandt.

**Standaard negentig dagen, en "nooit" bestaat niet.** `expires_in_days` mag tussen 1 en 3650. Een
token zonder vervaldatum is de vorm die jaren later nog in een oude configuratie meeloopt en die
niemand mist tot iemand hem vindt.

### 17c.2 Het bereik ligt nooit boven de rol

`scope` is een ladder: `read`, `maintenance`, `admin`. `admin` haalt de adminklasse en vraagt dus rol
`owner` of `admin` bij de **eigenaar** van het token; de andere twee vragen niets wat een gewone
gebruiker niet al heeft. Een aanvraag die de rol overschrijdt krijgt `auth.scope_exceeds_role` met
het bereik en de rol in `details`.

`maintenance` is gereserveerd voor de operationele handelingen die later komen (back-up,
onderhoudsmodus, herstel) en onderscheidt zich vandaag in geen enkele operatie van `read`. Dat staat
hier expliciet, want een bereik dat een naam heeft maar geen gedrag is anders alleen aan de code te
zien.

Wat het bereik wél doet zodra het token bestaat, staat in 16.4: het begrenst de adminklasse, ook
wanneer de rol hem haalt. En één regel die uit de bouw kwam en in geen enkel plan stond: **een token
mint alleen tokens wanneer het zelf bereik `admin` heeft.** Zonder die regel toetst
`auth.scope_exceeds_role` het bereik tegen de rol, is de rol van een leestoken van een beheerder
`admin`, en mint een leestoken een beheertoken. Dat is rechtenverhoging via het endpoint dat er juist
een grens op moest zetten.

**Eigen gegevens wissen en lijsten schrijven vraagt bereik `admin`.** `DELETE /history`,
`DELETE /history/{history_id}`, `PUT /users/me/activity-sharing` en elke schrijfroute op `/collections` en
`/playlists` (aanmaken, wijzigen, verwijderen, en de drie routes op `.../items`) geven een token onder
`admin` `403` met `auth.scope_insufficient`, met het bereik in `details.scope`. De reden is wat een gelekt
token kan aanrichten: een leestoken in de configuratie van Home Assistant hoort geen geschiedenis te kunnen
wissen, want dat is niet terug te draaien, en geen lijst te kunnen leegmaken. De keuze om te delen is wel
terug te draaien, maar hij bepaalt wie een `restricted` gebruiker in het huishouden ziet, en dat besluit
hoort niet bij een credential dat alleen mag lezen. Geen `404` zoals bij de adminklasse:
de route bestaat voor deze gebruiker, alleen dit credential mag er niet door. De weigering hangt niet af
van het doel, dus een lijst buiten zicht verraadt niets. Een `member` kan geen token met bereik `admin`
aanvragen, want dat vraagt rol `owner` of `admin`; zijn gewone sessie haalt deze routes wel. Een token dat
vóór een degradatie gemaakt is blijft bestaan en behoudt zijn bereik, dus het schrijft na de degradatie nog
de eigen gegevens van zijn eigenaar. Delen en de adminklasse lezen ook de rol en gaan dan dicht. Andere
omkeerbare eigen staat (favorieten, waarderingen, spoorvoorkeuren) valt buiten deze regel, en `/users/me/memory`
weigert elk API-token op eigen gronden.

### 17c.3 Het auditlog

`GET /pleya/v1/audit?source=&limit=&cursor=`, klasse `admin`, nieuwste eerst.

```json
{ "items": [
  { "id": "0198f2d0-...", "at": "2026-09-05T12:00:00Z",
    "user_id": "0198f2d0-...", "session_id": "0198f2d0-...",
    "source": "http", "operation": "createApiToken",
    "target": "0198f2d0-...", "outcome": "ok" },
  { "id": "0198f2d0-...", "at": "2026-09-05T11:58:12Z",
    "source": "http", "operation": "login", "outcome": "denied" }
], "next_cursor": null }
```

**Het bereik is ruimer dan mutaties op beheerendpoints.** Erin: beheer- en datamutaties, geslaagde en
mislukte logins, het aanmaken en intrekken van tokens en sessies, rol- en rechtenwijzigingen,
sleutelrotatie, en de configuratie die de beveiliging raakt. Eruit: catalogusreads, playbackticks en
leesvoortgang. Een log dat alleen wijzigingen ziet, mist de vraag die na een incident als eerste
gesteld wordt: wie is er wanneer binnengekomen, en met welk credential. Een log dat álles ziet wordt
niet gelezen.

Twee handelingen op eigen gegevens staan er ook in, omdat ze een lek zichtbaar moeten maken: een
wijziging van wie een verzameling ziet (14c), en het wissen van geschiedenis. `DELETE /history` schrijft
`clearHistory` zonder `target`, `DELETE /history/{history_id}` schrijft `deleteHistoryEntry` met de regel als
`target`, allebei met de sessie van het credential en alleen wanneer er iets gewist is. Een geweigerde
aanvraag en een `404` geven geen regel. De rest van de lijstroutes blijft buiten het log: een lijst is terug
te bouwen, een gewiste geschiedenis niet.

`operation` is de `operationId` uit dit contract en niet het pad. Een pad verandert mee met een
route-refactor en breekt dan de leesbaarheid van een log dat jaren teruggaat.

`user_id` en `session_id` mogen ontbreken, en bij een mislukte login ontbreken ze allebei: er is dan
geen vastgestelde identiteit. De naam die geprobeerd is staat in de tabel maar niet in het antwoord;
hem als identiteit koppelen zou een gebruiker impliceren die er niet is, of het account van een ander
een mislukte login in de schoenen schuiven.

`detail` uit de tabel staat niet in het antwoord. Het bestaat voor de context die een beheerder na een
incident nodig heeft, maar het is vrije vorm, en vrije vorm in een antwoord is de weg waarlangs er
ooit iets in belandt dat er niet in hoort.

**Negentig dagen, en dat is geen instelling.** Een bewaartermijn die een beheerder kan verlagen, kan
een aanvaller met beheerrechten verlagen, en dan is de eerste handeling na het binnenkomen het wissen
van het spoor ernaartoe.

---

## 17d. De refreshcookie en het origin-model

Beschikbaar wanneer `capabilities.cookie_auth` waar is. Kwam met S1.8, binnen protocolvenster 1.

Een browser heeft geen veilige bewaarplaats voor een langlevend credential. `localStorage` is
leesbaar voor elk stukje JavaScript dat op de pagina draait, dus één XSS levert een refreshtoken op
dat maanden geldig is en op elk ander toestel opnieuw in te wisselen. Een `HttpOnly`-cookie is dat
niet: hij reist mee zonder dat de pagina hem kan lezen. Dat is de hele winst, en het is er één van
schade beperken en niet van XSS voorkomen.

### 17d.1 `credential_mode`, en wat het niet verandert

`POST /auth/login` en `POST /auth/refresh` accepteren één nieuw optioneel veld:

```json
{ "username": "michel", "password": "...", "credential_mode": "cookie" }
```

Twee waarden, `token` en `cookie`. Afwezig betekent `token`, en `token` is exact het gedrag van
vandaag: het refreshcredential staat in het antwoordlichaam als `refresh_token`, er wordt geen cookie
gezet, en er is geen origin-controle.

Bij `cookie` verandert er precies drie dingen. Het antwoord draagt **geen** `refresh_token` meer. De
server zet in plaats daarvan `Set-Cookie: pleya_refresh=<geheim>; HttpOnly; SameSite=Strict;
Path=/pleya/v1/auth/refresh`, met `Secure` erbij wanneer de aanvraag over TLS binnenkwam. En de
aanvraag moet een toegestane `Origin` dragen (17d.4). Het accesstoken blijft in het lichaam, want dat
is kortlevend en hoort in het geheugen van de pagina.

Het credential zelf is hetzelfde ondoorzichtige refreshtoken als altijd, met dezelfde rotatie,
hetzelfde respijtvenster en dezelfde hergebruikdetectie uit 6.3. Er is geen tweede soort credential
en geen tweede tabel; alleen het vervoermiddel verschilt.

**De toets aan de zes regels uit hoofdstuk 3**, want dit raakt twee gesloten aanvraagbodies en één
antwoordschema.

| Regel | Uitkomst |
| --- | --- |
| 1, nieuw optioneel antwoordveld | niet van toepassing; er komt geen veld bij |
| 2, niets hernoemen of verwijderen | `refresh_token` blijft bestaan op `TokenPair` en op `RefreshRequest`, met dezelfde naam en dezelfde betekenis. Wat verandert is dat hij niet meer `required` is. Voor elke client die vandaag bestaat verandert er niets: die stuurt `credential_mode` niet, en krijgt het veld dus altijd. Het veld is niet weg, het is voorwaardelijk, en de voorwaarde staat volledig bij de client |
| 3, geen betekeniswijziging | `refresh_token` betekent nog steeds hetzelfde. `token_type` en `expires_in_ms` ook |
| 4, geen nieuw verplicht aanvraagveld | `credential_mode` is optioneel met een gedocumenteerde default (`token`) die het oude gedrag reproduceert. `RefreshRequest.refresh_token` gaat van verplicht naar optioneel, en dat is verruimen: een oude client blijft hem sturen en wordt bediend |
| 5, gesloten aanvraagbody | precies daarom staat `credential_mode` achter `capabilities.cookie_auth`. Een oudere server wijst het veld af in plaats van het stil te laten vallen, en dat is de bedoeling: een client die om een cookie vraagt en er geen krijgt, hoort dat te weten |
| 6, enumwaarde | `credential_mode` is een nieuw enum-veld in een **aanvraag**, dus gesloten aan de kant van de client (`x-unknown-safe: false`). Een derde waarde erbij zou geen enkele client breken, minder accepteren wel |

**`cookie_upgrade`, voor een browser van vóór de cookie.** Een sessie uit de tijd van `localStorage`
heeft een refreshtoken in JavaScript, en met alleen `token` en `cookie` kwam daar geen cookie voor in de
plaats zonder opnieuw in te loggen. Onder `capabilities.cookie_upgrade` accepteert `POST /auth/refresh`
daarom een derde waarde, naast hetzelfde `refresh_token`:

```json
{ "refresh_token": "...", "credential_mode": "cookie_upgrade" }
```

Het credential is het token in het lichaam, met dezelfde rotatie en hergebruikdetectie; het antwoord is
dat van `cookie`, dus zonder `refresh_token` en met `Set-Cookie`, en dezelfde `Origin`-eis. Een oude cookie
die meekomt telt niet: de aanvraag zegt zelf welk credential geldt, en daarom is dit een eigen waarde en
geen versoepeling van de regel dat twee bronnen samen `auth.token_invalid` geven. Een geweigerde `Origin`
raakt niets, dus het token blijft bruikbaar in `token`-modus en de client gaat daarmee door. Op login
bestaat de waarde niet. Getoetst aan hoofdstuk 3: de vlag is een nieuw optioneel antwoordveld (regel 1), de
waarde gaat alleen mee als de vlag aanstaat (regel 5), en `credential_mode` is een aanvraag-enum waar een
waarde bij mag (regel 6). `cookie` en `token` betekenen hetzelfde als eerst (regel 3).

De vorm die regel 2 het dichtst nadert is `TokenPair.refresh_token`. Een alternatief was een tweede
antwoordschema achter een `oneOf`, en dat is afgewogen: het houdt `TokenPair` letterlijk ongemoeid,
maar het maakt van het antwoord van `/auth/login` een unie in elke gegenereerde client, inclusief de
clients die cookiemodus nooit zullen gebruiken. Eén voorwaardelijk veld met de voorwaarde erbij is
kleiner en eerlijker dan een unie die iedereen moet uitpakken.

### 17d.2 De cookie autoriseert één endpoint, en niets anders

De openingsregel van hoofdstuk 6 en K rij 7 van het securityplan zijn er duidelijk over: **de API
accepteert alleen `Authorization: Bearer`.** Er is geen enkele route onder `/pleya/v1` die een
identiteit uit een cookie afleidt. Die regel blijft precies zoals hij was, en de refreshcookie is er geen uitzondering
op, want hij autoriseert geen identiteit maar één handeling.

Dat is geen belofte maar een `Path`. `pleya_refresh` draagt `Path=/pleya/v1/auth/refresh`, dus de
browser stuurt hem uitsluitend naar dat ene endpoint mee. Op `GET /libraries`, op `POST /users`, op
`GET /stream` en op elke andere route bestaat hij eenvoudigweg niet: hij komt niet aan. Wat hij op
`/auth/refresh` oplevert is geen sessie maar een nieuw tokenpaar, en pas dat accesstoken opent de
rest van de API.

Er zijn daarmee twee cookies in dit protocol, en ze zijn allebei van dezelfde soort. `pleya_ss_<id>`
uit 6.4a autoriseert `GET /stream` en `GET /subtitles` en niets anders; `pleya_refresh` autoriseert
`POST /auth/refresh` en niets anders. Geen van beide is een sessiecookie in de gebruikelijke zin, en
geen van beide vervangt de bearer-header ergens.

Anders dan bij `pleya_ss_<id>` doet `Path` hier wél securitywerk, en dat verschil is de moeite van
het benoemen waard. Daar is `Path` een leesbaarheidskeuze, want de cookienaam draagt de sessie-id en
dát is het mechanisme. Hier is het pad de enige reden dat een cookie die maanden geldig is niet bij
elke aanvraag op de lijn staat.

`SameSite=Strict`, en dat is een keuze met gevolgen. Een browser stuurt zo'n cookie niet mee op een
cross-site aanvraag, ook niet vanaf een origin die in `cors_origins` staat. Cookiemodus werkt
daarmee alleen wanneer web en server dezelfde site zijn: de meegeleverde bundel op de server zelf,
of een reverse proxy die beide onder één hostnaam hangt. Dat is precies de opstelling die RB-29 als
voorkeur noemt, en het sluit de opstelling die RB-29 uitsluit ook werkelijk uit: een ontwerp dat
leunt op third-party cookies tussen `web.pleya.app` en een willekeurige Pleya Server is met deze
cookie niet te bouwen. Een webclient op een andere site gebruikt `credential_mode: token` met een
bearer, of krijgt een expliciet ontworpen BFF-flow, en die staat niet in deze versie.

### 17d.3 Drie adressen, en waarom het er geen vier zijn

| Sleutel | Beantwoordt | Wie leest hem |
| --- | --- | --- |
| `public_url` | waar is déze server van buiten bereikbaar | `POST /server/connectivity-check`, en de beheerder |
| `web_origin` | welke webclient hoort canoniek bij deze server | de origin-controle in 17d.4 |
| `cors_origins[]` | welke andere origins mogen deze API aanroepen | de CORS-laag in 17d.5, en de origin-controle |

Alle drie zijn **instellingen** in `server_settings`, met hun grens in 17a.2, en alle drie zijn
klasse `admin` op `GET`/`PATCH /settings`.

**Er komt geen aparte `external_url`.** De plannen noemen die naam, en het is dezelfde vraag als
`public_url`: het externe basisadres van deze server. Die sleutel bestaat sinds S1.3 en heeft al een
lezer. Een tweede sleutel met dezelfde betekenis zou de vraag "waar sta ik" op twee plekken
beantwoordbaar maken en op één plek te vergeten, en dan wijst de bereikbaarheidscontrole naar het ene
adres terwijl het beheerscherm het andere toont.

`web_origin` staat daarnaast als optioneel veld op `ServerDetail`, voor klasse `admin`, naast
`public_url`. Die twee samen beantwoorden de vraag van het netwerkscherm: waar sta ik, en welke
webclient hoort bij mij. `cors_origins` staat er níét bij, en dat is geen slordigheid: het is beleid
en geen adres, en een lijst vertrouwde origins op een endpoint dat elke geauthenticeerde identiteit
mag opvragen vertelt precies welke herkomst het proberen waard is.

`cors_origins` is de eerste instelling met een lijst als waarde. Hij staat als JSON-array in de
`jsonb`-kolom, en niet als tekst met scheidingstekens: een gescheiden tekstwaarde zou een origin met
een komma erin stil in tweeën knippen, en de vorm die eruit komt zou niet meer die zijn die je erin
kunt sturen. De grens is per element dezelfde vorm als `web_origin`, plus een maximum van zestien en
geen dubbele.

### 17d.4 De origin-controle

Op het cookiepad, en alleen daar, eist de server een `Origin`-header die hij toestaat. Toegestaan is:

1. de origin van de aanvraag zelf, afgeleid uit `Host` en het schema (same-origin);
2. `web_origin`, wanneer die is ingesteld;
3. elke waarde in `cors_origins`.

Alles anders, en ook een aanvraag zonder `Origin`, geeft `403` met `auth.origin_rejected`.

**Waarom een ontbrekende `Origin` ook wordt geweigerd.** Cookiemodus bestaat voor browsers, en een
browser zet `Origin` op elke `POST`, ook op een same-origin `POST`. Een aanvraag zonder die header
komt dus niet van een browser, en een client die geen browser is heeft geen cookiejar en geen baat
bij deze modus. Hem toelaten zou de controle in één regel curl te omzeilen maken, en dan beschermt hij
niets.

**Waarom de controle niet op de hele API staat.** Een aanvraag met een bearer-header draagt geen
ambient authority: een pagina op een vreemde origin kan die header niet zetten zonder dat de browser
er eerst CORS voor vraagt. Er valt daar dus niets te vervalsen. De cookie is het enige credential dat
een browser uit zichzelf meestuurt, dus de cookiemodus is ook het enige pad waar CSRF bestaat.

Een geweigerde **login** gaat het auditlog in als `login` met uitkomst `denied` en de geweigerde
origin in `detail`; die haak bestaat al voor een mislukte inlogpoging en dit is er één. Een geweigerde
**refresh** gaat naar het log en niet naar het auditlog: het auditbereik is met S1.5 uitputtend
vastgelegd en `refresh` staat er niet in, en dat bereik oprekken hoort bij een besluit en niet bij
deze wijziging. De regel komt daarmee wel in de ringbuffer achter `GET /server/log` terecht, dus een
beheerder ziet het patroon.

Een `credential_mode` met een waarde die deze server niet kent wordt afgewezen zoals elke andere body
die hij niet kan bedienen: `auth.invalid_credentials` op login, `auth.token_invalid` op refresh. Geen
nieuwe status en geen stille terugval op `token`, want een client die om een cookie vraagt en er geen
krijgt hoort dat te merken (regel 5 van hoofdstuk 3).

### 17d.5 CORS

Draagt een aanvraag een `Origin` die in `cors_origins` staat of gelijk is aan `web_origin`, dan
antwoordt de server met `Access-Control-Allow-Origin: <die origin>` en `Vary: Origin`. Een
`OPTIONS`-preflight op een pad onder `/pleya/v1` wordt met `204` beantwoord, met de toegestane
methoden en `Authorization` plus `Content-Type` als toegestane headers.

**`Access-Control-Allow-Credentials` staat er niet bij, en dat is opzet.** Zonder die header is
cross-origin toegang bearer-only, en dat is precies wat hoofdstuk 4 en K rij 7 zeggen. Samen met
`SameSite=Strict` op de refreshcookie betekent het dat cookiemodus per constructie same-site is en
dat er geen weg is waarlangs iemand er per ongeluk een third-party-cookie-ontwerp op bouwt.

Een origin die de server niet kent krijgt geen `Access-Control-Allow-Origin`. Er komt geen fout uit:
de browser blokkeert het antwoord zelf, en een server die daar een eigen status van maakt zou een
origin-lijst prijsgeven aan wie hem afloopt.

### 17d.6 `attempt_id`, het pogingskenmerk van een verversing

Beschikbaar wanneer `capabilities.refresh_attempt` waar is (DEC-204). Alleen
in tokenmodus; de cookiemodus van Pleya Web verandert niet.

Het respijtvenster uit 6.3 is een tijdvenster, en een tijdvenster helpt een dief evenveel als de
eigenaar: wie het oude token heeft, is binnen het venster niet van de eigenaar te onderscheiden. Het
venster langer maken om een slapende Apple TV te redden, maakt dus ook de dief langer welkom. Een
bewijs doet dat niet. De client maakt per verversing van één refreshtoken een willekeurige waarde van
minstens 128 bits en stuurt die mee als `attempt_id`: 22 tot en met 128 tekens uit het
base64url-alfabet (`^[A-Za-z0-9_-]+$`).

**Wat de server doet.**

1. Roteert het aangeboden token gewoon (het was de kop van de keten), dan bewaart de server in
   dezelfde transactie de hash van het kenmerk bij het token dat week. Nooit het kenmerk zelf. Een
   rotatie zonder `attempt_id` bewaart niets en is later niet te herhalen.
2. Wordt een al geroteerd token aangeboden binnen het respijtvenster, dan geldt 6.3 zoals het er
   staat, met of zonder kenmerk. Het venster gaat voor.
3. Wordt het daarbuiten aangeboden, mét een `attempt_id` waarvan de hash gelijk is aan de bewaarde
   (vergeleken in constante tijd), dan krijgt de aanvrager een nieuw paar, onder drie voorwaarden:
   de opvolger is nooit aangeboden, ingetrokken of doorgeroteerd; de sessie is niet ingetrokken; en
   het aangeboden token is zelf nog niet voorbij zijn eigen verloopdatum. Het kenmerk koopt dus geen
   looptijd: de herhaling kan zolang het oude token geleefd zou hebben, en niet langer.
4. In elk ander geval (geen kenmerk, een ander kenmerk, of een van de drie voorwaarden faalt) is de
   uitkomst die van 6.3: `auth.refresh_token_reused`, en de sessie is ingetrokken.

**Wat er anders is dan binnen het venster.** De opvolger die voor een herhaling op het kenmerk wijkt,
krijgt de uitzondering van het late antwoord uit 6.3 niet. Die uitzondering bestaat voor twee
tabbladen die tegelijk verversen en hun antwoorden in omgekeerde volgorde ontvangen; buiten het venster
bestaat dat geval niet, en zonder deze grens zou elke aanbieding van oud token plus kenmerk een
reserve opleveren met een eigen gratis herhaling. Een token dat zo wijkt is definitief vervallen, en
wie het daarna aanbiedt krijgt `auth.refresh_token_reused`.

De hash blijft bij het oude token staan. Raakt ook het antwoord op de herhaling kwijt, dan kan
dezelfde poging nog eens, met hetzelfde token en hetzelfde kenmerk. Zodra de client een uitgegeven
opvolger aanbiedt, is de poging voorbij: het oude token met het kenmerk is daarna hergebruik.

**Wat een client moet doen, en dit is normatief.**

- Stuur `attempt_id` alleen als `capabilities.refresh_attempt` waar is, en alleen in tokenmodus. Met
  `credential_mode: cookie` of `cookie_upgrade` weigert de server de aanvraag met `auth.token_invalid`
  en verandert hij niets: geen rotatie, geen gewiste cookie.
- Maak het kenmerk met een cryptografische bron en bewaar het in dezelfde beveiligde opslag als het
  refreshtoken, vóórdat de aanvraag de deur uit gaat. Een kenmerk dat alleen in het geheugen stond is
  na een herstart weg, en dan is er niets om te herhalen.
- Eén kenmerk per token. Herhaal een poging met hetzelfde kenmerk; begin voor een nieuw token een
  nieuw kenmerk. Het kenmerk is een geheim van dezelfde orde als het token en hoort nooit in een log.
- Eén verversing tegelijk. Neem na een herhaling het antwoord van een eerder opgegeven aanvraag niet
  meer over: dat token is door de herhaling definitief vervallen, en wie het aanbiedt sluit de sessie.
- Krijgt een aanvraag mét `attempt_id` het antwoord `auth.token_invalid`, dan is niet te zien of het
  token dood is of de aanvraag geweigerd (een kapot kenmerk, of een server die na een terugzetting het
  veld niet meer kent en de gesloten body weigert). Er is in beide laatste gevallen niets geroteerd.
  Stuur dezelfde aanvraag dan één keer zonder het veld, en ga pas op het antwoord daarvan af. Een
  `attempt_id` met de waarde `null` is een kapot kenmerk, geen afwezig veld.
- Een kapot kenmerk (te kort, te lang, andere tekens) geeft `auth.token_invalid` vóór de rotatie. Dat
  is een fout in de aanvraag en geen oordeel over het token.

**De toets aan de zes regels uit hoofdstuk 3.**

| Regel | Uitkomst |
| --- | --- |
| 1, nieuw optioneel antwoordveld | `capabilities.refresh_attempt` op `Info`, optioneel met default `false`. Een client die het negeert, werkt zoals eerst. `TokenPair` verandert niet |
| 2, niets hernoemen of verwijderen | er wordt niets hernoemd of verwijderd |
| 3, geen betekeniswijziging | `refresh_token`, `credential_mode` en `auth.refresh_token_reused` betekenen hetzelfde. Een aanvraag zonder `attempt_id` krijgt in elk geval de uitkomst van vóór dit veld; een aanvraag zonder kenmerk kan de nieuwe tak niet in, en de bestaande rotatietests draaien ongewijzigd |
| 4, geen nieuw verplicht aanvraagveld | `attempt_id` is optioneel, en afwezig reproduceert het oude gedrag |
| 5, gesloten aanvraagbody | daarom de eigen vlag. Een server zonder het veld weigert de aanvraag, dus het veld gaat alleen mee achter `capabilities.refresh_attempt` |
| 6, enumwaarde | er komt geen enumwaarde bij, en ook geen foutcode, route of antwoordveld buiten de vlag |

De dreigingsanalyse (een dief met alleen het oude token, een dief met token en kenmerk, twee houders
die om en om aanbieden) staat in DEC-204 (refresh-pogingskenmerk) en is matrixregel 113.

---

### 17e.1 `managed` zegt wie een bibliotheek onderhoudt

Een bibliotheek uit `PLEYA_SERVER_LIBRARIES` draagt `managed: config`; een bibliotheek die
`POST /libraries` aanmaakt draagt `managed: db`. Het onderscheid bestaat omdat de config-sync bij
elke herstart de bibliotheken uit de omgeving opnieuw wegschrijft: zonder dit veld zou die sync een
via de API bewerkte bibliotheek bij de volgende herstart overschrijven met wat er op dat moment in
de omgeving staat. Vandaag raakt de sync uitsluitend `config`-rijen aan; hoe een `db`-rij bewust naar
`config` terug kan (of andersom, via `POST /libraries/{id}/adopt`) is S2.5.

`managed`, `scan_interval_seconds` en `scan_on_start` gaan alleen mee voor klasse `admin` (matrixregel
1 blijft ongewijzigd: elke rol met recht op de bibliotheek ziet hem in de lijst, alleen deze drie
velden bewegen mee met de klasse van de aanvrager, net als de acht beheervelden op `GET /server`
sinds S1.3).

### 17e.2 Een slug wordt afgeleid, nooit gestuurd

`POST /libraries` accepteert geen `slug`-veld. De server leidt hem af van `title` (kleine letters,
cijfers en koppeltekens; een titel zonder een enkel bruikbaar teken valt terug op `library`) en
weigert met `library.slug_taken` zodra die afleiding samenvalt met een bestaande bibliotheek, ook een
`config`-beheerde. Twee titels die tot dezelfde slug vereenvoudigen ("Films!" en "Films?") botsen
dus op elkaar, net zo goed als op een bibliotheek uit de omgeving.

`root_paths` worden structureel gevalideerd (geen overlap met een bestaande root en geen overlap
binnen dezelfde aanvraag, in `internal/catalog`) en, sinds S2.3, tegen de opsomming uit
`PLEYA_SERVER_MEDIA_DIRS` (hoofdstuk 17e.4). Geen van beide endpoints raakt hiervoor het
bestandssysteem aan. `storage.root_not_offered` is de enige 400 die `POST`/`PATCH /libraries` kennen.

`kind` mag op `PATCH /libraries/{id}` alleen wisselen zolang de bibliotheek geen enkel item draagt
(`library.not_empty` anders), op elk niveau: een serie zonder afleveringen is net zo leeg als een
bibliotheek zonder series.

### 17e.3 Verwijderen is database-only, met een verplichte bevestiging

`DELETE /libraries/{id}` verwijdert de bibliotheek en alles wat eronder hangt uitsluitend in de
database (cascade via de foreign keys uit hoofdstuk 17.2); geen bestand op de mediamount wordt
aangeraakt. De bevestiging volgt K rij 16: `confirm` moet letterlijk de titel van de bibliotheek
zijn, en een ontbrekende of foute waarde geeft `library.confirm_mismatch` met de verwachte titel in
`details.expected`. Dat is een eigen code naast `server.confirm_mismatch` (die blijft voor
`POST /server/rotate-signing-key`): twee verschillende handelingen die hetzelfde codepad delen zouden
een client dwingen op het pad te kijken om te weten welk woord er verwacht wordt.

### 17e.4 Een root is aangeboden of hij bestaat niet voor de aanvrager

`GET /storage/roots` somt de mounts op die `PLEYA_SERVER_MEDIA_DIRS` declareert, aangevuld met elke
root die al aan een bibliotheek hangt (zodat een root die uit de instelling is verdwenen zichtbaar
blijft met `mounted: false` in plaats van stilzwijgend te verdwijnen). Voor een geclaimde root komt
`fs_type`, `inode_trusted` en `inode_trust_source` uit de laatste meting in `storage_locations`; voor
een nog niet geclaimde kandidaat is dat de live soort-standaard, dezelfde regel als bij het opstarten.
`mounted`, `free_bytes` en `total_bytes` zijn altijd live.

`root_paths` op `POST`/`PATCH /libraries` worden tegen dezelfde lijst getoetst, en dat is een pad- en
prefixcontrole tegen `PLEYA_SERVER_MEDIA_DIRS` en niets anders: geen normalisatie van invoer (een pad
dat na `filepath.Clean` verandert, zoals een `../` of een dubbele slash, is per definitie geen
letterlijke match), geen bestandsbrowser, en geen enkele aanroep naar het bestandssysteem op wat de
client instuurt (K rij 10). Een offered root dekt zichzelf en elke submap eronder: de NAS-installatie
hangt drie bibliotheken onder één mount (`/media/library/Films`, `/media/library/Kids`,
`/media/library/Series`), en dat blijft zo. `CreateLibrary` en `UpdateLibrary` in `internal/catalog`
veranderen hierdoor niet: zij bleven sinds S2.2 al structureel (geen overlap), en deze controle staat
ervóór in de handler.

`POST /storage/roots/recheck` beantwoordt met `202` en meet daarna, buiten de aanvraag om, elke
geclaimde root opnieuw (bestandssysteemtype, en of de scanner de inodes ervan mag vertrouwen) en
schrijft de uitkomst in `storage_locations`. Dat gebeurt via de bestaande jobwachtrij (hoofdstuk
17.1) en niet synchroon in de aanvraag: een write-probe op een trage of tijdelijk niet reagerende NAS-
of USB-mount hoort de aanvrager niet te laten wachten. Een tweede rechecktik terwijl de eerste nog
loopt wordt gededupliceerd, dezelfde regel als bij een scanronde.

### 17e.5 Een `.env`-bibliotheek overnemen

`POST /libraries/{id}/adopt` zet `managed` van `config` naar `db` en verandert niets anders: id, slug,
titel, roots, items en kijkstatus blijven staan, zodat een bestaande installatie naar beheer in de
browser kan zonder eerst de `.env` te bewerken. Een regel in `PLEYA_SERVER_LIBRARIES` met dezelfde slug
slaat de server daarna over bij het synchroniseren, en bij het opstarten meldt hij welke bibliotheek
dat betreft. Een bibliotheek die al `db` is geeft `library.not_config_managed`.

Dat overslaan geldt voor die ene regel en niet voor de omgeving als geheel, en daarom hoort de regel
na de overname uit `PLEYA_SERVER_LIBRARIES` weg. Krijgt hij een andere slug, of noemt een andere
regel een root van de overgenomen bibliotheek, dan blijft die root van de overgenomen bibliotheek. De
root-upsert (`ON CONFLICT (root_path) DO UPDATE`) heeft een `WHERE` die de `managed` van de huidige
eigenaar leest: alleen een root van een `config`-bibliotheek wisselt van eigenaar, en een root van een
`db`-bibliotheek houdt eigenaar en laatste meting. Bij het opstarten meldt de server per overgeslagen
root de slug van de regel en het pad. Een root zonder eigenaar wordt gewoon toegevoegd. Tot S2.7 keek
de upsert niet naar `managed` en verhuisde zo'n root bij de volgende herstart naar de
config-bibliotheek van de regel; dat gat bestond sinds S2.2.

Dezelfde grens geldt sinds S2.8 voor een geneste root. Ligt een root uit de regel binnen of boven een
root van een `db`-bibliotheek, bijvoorbeeld `/media/films/kids` terwijl een `db`-bibliotheek
`/media/films` bezit, of andersom, dan voegt de sync hem niet toe en verhuist hem ook niet; de
startlog noemt hem op dezelfde manier als een exact gelijke root, en het opstarten gaat door. De
vergelijking is dezelfde tekstuele padvergelijking als die van `POST /libraries` en
`PATCH /libraries/{id}`, zonder het bestandssysteem te raadplegen. Een root die al van de
bibliotheek van de regel is, blijft van haar en wordt opnieuw gemeten. Tussen twee
`config`-bibliotheken controleert de sync geen overlap: binnen één `PLEYA_SERVER_LIBRARIES` weigert de
server geneste roots al, en wat over herstarts heen ontstaat, blijft zoals het was. Tot S2.8 voegde de
sync een geneste root wel toe, terwijl `POST` en `PATCH` dezelfde overlap weigerden.

Wordt een overgenomen
bibliotheek verwijderd terwijl haar regel er nog staat, dan maakt de volgende herstart haar opnieuw
aan, leeg en met een nieuwe id. Een weg terug van `db` naar `config` bestaat niet als endpoint; de
enige route is `DELETE` gevolgd door een herstart met de regel, en dan zijn items, kijkstatus en
scanrondes van de oude bibliotheek weg.

### 17f. Scans en jobs

Een scan is een rij in `scan_runs` die op `queued` begint zodra `POST /libraries/{id}/scan` hem aanmaakt, `running` wordt wanneer de job hem claimt en eindigt op `done`, `failed` of `cancelled`. Annuleren gaat via de job (`Job.scan_id` wijst terug): de scanner stopt binnen één walk-stap en laat de tellers staan. Een retry zet `attempts` op nul en, voor een scanjob, ook `probe_attempts` van die bibliotheek. Een bestand waarvan de probe faalde wacht `min(2^(pogingen-1), 24)` uur voordat een volgende ronde het opnieuw analyseert, tenzij het bestand zelf veranderde. `current_path` is afgekort tot de bestandsnaam met een ellipsis ervoor en is nooit het volledige pad.

**Bibliotheekonderhoud (DEC-209).** Onder `capabilities.library_maintenance`, klasse `admin`.
`POST /libraries/{id}/empty-trash` is de prullenbak legen: een scan markeert een verdwenen bestand
met `missing_since` en ruimt na een volledige ronde zelf op, maar slaat dat opruimen over zodra één
root onvolledig was. Het endpoint zet een job van soort `empty_library_trash` in de wachtrij met
dezelfde dedupe key als de scan, dus het botst met een wachtende of lopende scan van die bibliotheek
(`409` `library.scan_in_progress`). Andersom slaat een geplande scan van die bibliotheek zijn beurt
over zolang de job wacht of loopt, en komt hij pas na het volgende interval terug. De job toetst eerst
elke root waaronder de catalogus bestanden kent: is er één niet te lezen of een lege map, dan
verwijdert hij niets en mislukt hij met die reden, want zo ziet een share eruit die niet gemount is.
Daarna verwijdert hij alleen versies waarvan elk mediabestand gemarkeerd is én op schijf ontbreekt.
Een bestand telt alleen als weg wanneer de dichtstbijzijnde map erboven die nog bestaat de root is of
een map met inhoud; is die map leeg, dan kan het een genest koppelpunt zijn en telt het bestand als
aanwezig. Een film waarvan alleen het bestand weg is en de lege map nog staat, blijft daardoor tot de
volgende volledige scan hem opruimt. Een film of aflevering zonder versie verdwijnt daarna, met
kijkstatus, geschiedenis, favorieten, waarderingen, downloads en lijstregels, net als na het opruimen
van een scan, en een seizoen of serie die zo leeg raakt ook. `items` in het antwoord is het aantal
kandidaten: titels waarvan bij de aanvraag elk bestand als verdwenen gemarkeerd stond. De job kan er
minder verwijderen. `job_id` is de job.
`POST /libraries/{id}/refresh-metadata` zet elke film en serie van de bibliotheek meteen aan de beurt
voor de metadataronde en wekt die; afgewezen en onbesliste titels blijven buiten, handmatige velden,
locks en pins blijven staan. `items` is het aantal titels dat aan de beurt staat. Er is geen
"analyseren": de scan analyseert elk nieuw of gewijzigd bestand al, en ffprobe op ongewijzigde bytes
met dezelfde gepinde ffmpeg geeft hetzelfde antwoord.

**Per titel en de volgende scan (DEC-210).** `POST /items/{id}/refresh-metadata`, onder
`capabilities.item_metadata_refresh` en klasse `admin`, doet hetzelfde voor de film of serie waar het
item onder valt. Een seizoen of aflevering haalt zijn gegevens uit de ronde van zijn serie, dus
verversen loopt dan over de hele serie. Bij een serie gaan haar seizoenen en afleveringen mee voor
de controle van hun `.nfo`. `items` telt alles wat aan de beurt staat: voor een serie met twee
seizoenen en drie afleveringen is dat 6. Een afgewezen of onbesliste titel geeft `items: 0`.

Onder `capabilities.scan_schedule` draagt elke bibliotheek voor klasse `admin` `next_scan_at`: het
moment waarop de server de volgende periodieke scan in de wachtrij zet. `null` betekent dat er nu geen
geplande scan bekend is: het effectieve interval is 0, of de planner heeft de bibliotheek nog niet
gezien (de eerste 30 seconden na het opstarten of na het aanmaken). Een client toont dan geen tijd;
het veld weglaten zou dat geval niet onderscheiden van een server zonder planner. Een root die niet gemount is verandert het
moment niet: de scan wordt dan ingepland zoals altijd, en of hij slaagt staat daarna in `GET /scans`.
Een opstartscan telt niet mee. De planning staat alleen in het geheugen van de server; na een
herstart begint elke bibliotheek op nu plus haar interval, en na een gewijzigd interval volgt het
veld binnen 30 seconden.

### 17g. Back-up, restore en faalpaden

Onder `capabilities.backups`, alles klasse `admin` (venster 7, S25, RB-26). Een back-up is één tar in
de back-upmap met een manifest, een `pg_dump` van de database (gzip), de gewone bestanden uit
`/config` en, versleuteld, de geheime. Een tar en geen eigen formaat: een beheerder zonder Pleya kan
hem uitpakken en de dump met `psql` terugzetten.

**Doel, tijdstip en bewaartermijn komen uit de omgeving** (`PLEYA_SERVER_BACKUP_DIR`, standaard
`/backups`; `PLEYA_SERVER_BACKUP_TIME`, standaard `03:30`; `PLEYA_SERVER_BACKUP_RETENTION_DAYS`,
standaard 14) en staan in `GET /backups`, niet in `PATCH /settings`. Een pad is geen instelling
(17a.3), en een bewaartermijn die over de API omlaag kan, kan ook door wie de API heeft overgenomen
omlaag. De nieuwste geslaagde back-up blijft altijd staan, hoe oud ook. `same_failure_domain`
waarschuwt dat de back-upmap op hetzelfde bestandssysteem staat als `/config`: dan neemt één kapotte
schijf beide mee.

**Geheimen staan nooit leesbaar in een back-up.** De ondertekensleutel staat bewust niet in de
database (een dump mag geen sessies opleveren), en een tar met dump en sleutel naast elkaar zou dat
alsnog doen. Met `PLEYA_SERVER_BACKUP_KEY` (minstens zestien tekens) gaan de geheime bestanden
versleuteld mee, met Argon2id en AES-256-GCM; zonder die sleutel blijven ze weg en zegt
`secrets_included: false` dat. Er is geen route om een back-up te downloaden: hij bevat de hele
database, en zonder route lekt hij aan niemand. Het bestand heeft rechten `0600`.

**De hersteltest raakt de echte database nooit.** `POST /backups/{id}/verify` (en wekelijks de server
zelf, na de geplande back-up) maakt een tijdelijke database met een eigen naam, zet de dump daarin
terug, draait de migraties van deze server en telt titels, gebruikers, bibliotheken en kijkstatus na
tegen het manifest. Daarna verdwijnt de tijdelijke database weer. `schema_from` en `schema_to` laten
zien dat een back-up van een ouder schema met de huidige migraties meekomt.

**Een restore vraagt een zin die zegt wat er verloren gaat.** `restore_confirmation` is bijvoorbeeld
`herstel 2026-10-23T01:30:00Z: kijkstatus, gebruikers, sessies, instellingen en scans van daarna gaan
verloren`, en `confirm` moet daar letterlijk aan gelijk zijn. Daarna gaat de server in onderhoud
(`server.maintenance` op elke aanvraag), zet de dump in één transactie terug, schrijft `/config` terug
en herstart. Faalt het terugzetten van de database, dan is er niets gebeurd en herstart hij op de oude. De
lijst van back-ups en hersteltests hoort bij de map en niet bij het moment van de dump: na een
restore registreert de server opnieuw wat er in de back-upmap staat, en de geschiedenis van
hersteltests van vóór de restore is dan weg.

**Upgrade.** Een nieuwe image die migraties meebrengt, maakt vóór de eerste migratie zelf een
back-up (`trigger: upgrade`) en start niet als dat mislukt. Een database die nieuwer is dan de
binary wordt geweigerd met een melding die zegt wat te doen; terugmigreren bestaat niet, terugrollen
is een back-up terugzetten.

**Vier faalpaden, vier codes.** Een volle schijf is `storage.full` (op een mislukte back-up in
`failure_code`, en op elk endpoint dat niet kan schrijven), een weggevallen database
`server.database_unavailable`, een crashende omzetter `playback.transcode_failed`, en een bronbestand
dat stuk is `playback.file_corrupt`. De laatste twee hebben dezelfde buitenkant; een tweede analyse
van de bron beslist welke het is.

### 17h. Een titel met zijn bestanden verwijderen

`DELETE /items/{id}` haalt een film, serie, seizoen of aflevering uit de catalogus en wist de
bestanden ervan van de opslag (DEC-212). Dat is anders dan `DELETE /libraries/{id}` (17e.3), dat
alleen de database raakt. Het gedrag staat standaard uit, en een installatie die niets verandert
houdt dus een server die nooit schrijft op de mediamount.

**Aanzetten.** Twee dingen van de beheerder, en een meting van de server. De variabele
`PLEYA_SERVER_ALLOW_MEDIA_DELETE=true`, en een mediamount zonder `:ro`. Bij het opstarten maakt de
server in elke root uit `PLEYA_SERVER_MEDIA_DIRS` een leeg tijdelijk bestand aan en wist het meteen;
alleen roots waar dat lukt komen in de lijst. Zonder variabele staat de functie uit
(`library.media_delete_unavailable`, `details.reason` `disabled`). Met variabele maar zonder
schrijfbare root, of voor een item waarvan de bibliotheekroot niet onder een gemeten root valt, is
het `read_only`. In beide gevallen is er niets gewist. `capabilities.media_delete` is alleen waar
als er minstens één schrijfbare root gemeten is.

**Wie.** Een beheerder: de klasse `admin` (owner of admin) én het recht `manage` op de bibliotheek
van het item. Owner en admin hebben `manage` altijd (16.2), dus in de praktijk beslist de rol. Buiten
zicht is `404`; zichtbaar voor iemand die geen owner of admin is, ook een lid met `manage`, is `403`
`library.delete_not_permitted`. Een API-token krijgt `403` `auth.scope_insufficient`, ook onder
bereik `admin`: een agent of script wist geen bestanden.

**Een scan in de rij.** Wacht of loopt er een scan van dezelfde bibliotheek, dan is het antwoord
`409` `library.scan_in_progress` en is er niets gewist, net als bij het legen van de prullenbak (17f).
Een scan die net na die controle begint wordt niet tegengehouden. Ziet hij een bestand nog vlak voor
het wissen, dan kan er een item zonder bestand in de catalogus staan tot de volgende scan het als
verdwenen markeert. Er gaat daarbij geen bestand of kijkstatus verloren die niet al weg moest.

**Overlappende roots.** Valt de root van het item, met opgeloste symlinks, samen met of binnen de
root van een andere opslaglocatie (of andersom), dan is het `409` `library.media_delete_unavailable`
met `details.reason` `root_overlap`. Een bestand zou dan ook bij een andere bibliotheek kunnen horen.
Naast de paden vergelijkt de server per bestand de mappen zelf (apparaat en inode): een andere root
die een tweede bind-mount is van een map binnen deze root valt zo ook op. Niet gezien wordt een root
die zelf binnen een andere ligt terwijl de paden dat niet tonen, en dezelfde share die twee keer los
over het netwerk gekoppeld is.

**Wat er gewist wordt.** Alleen wat de catalogus aan het item en alles eronder hing: de
mediabestanden van elke versie, de losse ondertitels van die versies en de artwork van de items.
Een bestand dat de scanner niet kende (een `.nfo`, een eigen notitie) blijft staan. Een map die door
het wissen leeg raakt gaat mee tot aan de bibliotheekroot; een map waar nog iets in staat blijft, en
een symlink naar een map ook.
Mediabestanden gaan eerst. Blijft er één staan, dan blijven ook alle bijbestanden van het item
staan (`media_kept`), zodat er geen titel zonder ondertitel of poster achterblijft.

**De grens.** Het pad komt uit de database en wordt geopend binnen de bij het opstarten gemeten
schrijfbare root, en daarbinnen vanaf de bibliotheekroot (`os.Root` in Go): een tussenliggende map
die via een symlink naar buiten wijst, of een relatief pad met `..`, komt niet verder dan
`outside_root`. Een bestand dat er niet is telt als gewist als de map van het bestand er is en gevuld
is (iets anders wiste het net), of als de scanner het al als
verdwenen had gemarkeerd; anders is het `remove_failed` en blijft de titel staan. Een bestand dat zelf een symlink is wordt niet gewist
en zijn doel ook niet (`symlink`). Iets anders dan een gewoon bestand evenmin (`not_a_file`).

**De database.** Na het wissen krijgen de gewiste bestanden de markering `missing_since`, en ruimt
de server op langs hetzelfde pad als de prullenbak (17f): versies zonder aanwezig mediabestand, dan
titels zonder versie met hun kijkstatus, geschiedenis, favorieten, waarderingen, downloads en
lijstregels, en daarna de seizoenen en series die leeg raakten.

**Halverwege fout.** Bleef er een bestand staan, dan is het antwoord `409`
`library.media_delete_incomplete` met `details.removed_files`, `details.removed_items` en
`details.failed` (pad relatief aan de bibliotheekroot en een reden). De database volgt precies wat
er op schijf gebeurde: een versie waarvan een mediabestand bleef, blijft bestaan.

**Lopende streams.** Omzettingen van de versies van het item stopt de server vóór het wissen. Een
directe stream heeft geen sessie in het geheugen. Een range die al loopt, leest via de open
bestandshandle uit tot het eind van dat bereik; pas de volgende range-aanvraag krijgt `404`, omdat
de versie weg is.

**Na het wissen.** De databasestap loopt los van de aanvraag: een client die ophangt nadat de
bestanden weg zijn, laat de catalogus niet half staan.

**Audit.** Elke poging die tot het wissen of tot de `read_only`-weigering komt schrijft een regel
`deleteItem` met de aanvrager, het item en de aantallen.

---

## 18. Endpointoverzicht

| Methode en pad | Klasse | Gepagineerd |
| --- | --- | --- |
| `GET /pleya/v1/info` | `public` | nee |
| `POST /pleya/v1/auth/setup` | `public` | nee |
| `POST /pleya/v1/auth/login` | `public` | nee |
| `POST /pleya/v1/auth/refresh` | `public` | nee |
| `POST /pleya/v1/auth/stream-token` | `authenticated` | nee |
| `POST /pleya/v1/auth/stream-session` | `authenticated` | nee |
| `POST /pleya/v1/auth/logout` | `authenticated` | nee |
| `GET /pleya/v1/server` | `authenticated` | nee |
| `GET /pleya/v1/libraries` | `authenticated`; vier velden erbij voor `admin` | nee |
| `POST /pleya/v1/libraries` | `admin` | nee |
| `PATCH /pleya/v1/libraries/{id}` | `admin` | nee |
| `DELETE /pleya/v1/libraries/{id}` | `admin` | nee |
| `POST /pleya/v1/libraries/{id}/adopt` | `admin` | nee |
| `GET /pleya/v1/storage/roots` | `admin` | nee |
| `POST /pleya/v1/storage/roots/recheck` | `admin` | nee |
| `POST /pleya/v1/libraries/{id}/scan` | `admin` | nee |
| `POST /pleya/v1/libraries/{id}/empty-trash` | `admin` | nee |
| `POST /pleya/v1/libraries/{id}/refresh-metadata` | `admin` | nee |
| `POST /pleya/v1/items/{id}/refresh-metadata` | `admin` | nee |
| `GET /pleya/v1/scans` | `admin` | ja |
| `GET /pleya/v1/scans/{id}` | `admin` | nee |
| `GET /pleya/v1/jobs` | `admin` | ja |
| `POST /pleya/v1/jobs/{id}/cancel` | `admin` | nee |
| `POST /pleya/v1/jobs/{id}/retry` | `admin` | nee |
| `GET /pleya/v1/libraries/{id}/items` | `authenticated` | ja |
| `GET /pleya/v1/items/{id}` | `authenticated` | nee |
| `DELETE /pleya/v1/items/{id}` | `admin` met recht `manage` (17h) | nee |
| `GET /pleya/v1/items/{id}/children` | `authenticated` | ja |
| `GET /pleya/v1/search` | `authenticated` | ja |
| `GET /pleya/v1/hubs/{hub_id}` | `authenticated` | ja |
| `GET /pleya/v1/artwork/{id}` | `authenticated` | nee |
| `GET /pleya/v1/subtitles/{id}` | `authenticated` of streamtoken | nee |
| `GET /pleya/v1/stream/{version_id}` | `authenticated`, streamtoken of streamsessie | nee |
| `POST /pleya/v1/watch-state` | `authenticated` | nee |
| `GET /pleya/v1/watch-state` | `authenticated` | ja |
| `POST /pleya/v1/items/{id}/watch-state` | `authenticated` | nee |
| `POST /pleya/v1/users` | `admin` | nee |
| `GET /pleya/v1/users` | `authenticated`, gefilterd | nee |
| `GET /pleya/v1/users/me` | `authenticated`, altijd zichzelf | nee |
| `PATCH /pleya/v1/users/{id}` | `admin`, of `owner` op zichzelf | nee |
| `DELETE /pleya/v1/users/{id}` | `admin` | nee |
| `PUT /pleya/v1/users/{id}/permissions` | `admin` | nee |
| `GET /pleya/v1/sessions` | `owner`, of `admin` via `?user_id=` | nee |
| `DELETE /pleya/v1/sessions/{id}` | `owner`, of `admin` op elke sessie | nee |
| `GET /pleya/v1/settings` | `admin` | nee |
| `PATCH /pleya/v1/settings` | `admin` | nee |
| `GET /pleya/v1/server/environment` | `admin` | nee |
| `GET /pleya/v1/server/log` | `admin` | nee |
| `POST /pleya/v1/server/connectivity-check` | `admin` | nee |
| `POST /pleya/v1/server/rotate-signing-key` | `admin` | nee |
| `GET /pleya/v1/stream-sessions` | `admin` | nee |
| `POST /pleya/v1/auth/api-tokens` | `authenticated` op zichzelf, `admin` via `user_id` | nee |
| `GET /pleya/v1/auth/api-tokens` | `authenticated` op zichzelf, `admin` via `?user_id=` | nee |
| `GET /pleya/v1/audit` | `admin` | ja |
| `GET /pleya/v1/watch-history` | `admin` | nee |
| `GET /pleya/v1/libraries/{id}/metadata-coverage` | `admin` | nee |
| `GET /pleya/v1/metadata/attention` | `admin` | nee |
| `GET /pleya/v1/items/{id}/metadata-match` | `admin` | ja |
| `GET /pleya/v1/items/{id}/metadata-search` | `admin` | ja |
| `GET /pleya/v1/items/{id}/metadata-candidates/{external_id}` | `admin` | ja |
| `GET /pleya/v1/items/{id}/metadata-candidate-artwork` | `admin` | ja |
| `PUT /pleya/v1/items/{id}/metadata-match` | `admin` | ja |
| `DELETE /pleya/v1/items/{id}/metadata-match` | `admin` | ja |
| `GET /pleya/v1/libraries/{id}/facets` | `authenticated` | nee |
| `POST /pleya/v1/playback/plan` | `authenticated` | nee |
| `POST /pleya/v1/playback/sessions/{id}/heartbeat` | `authenticated` | nee |
| `DELETE /pleya/v1/playback/sessions/{id}` | `authenticated` | ja |
| `GET /pleya/v1/playback/sessions/{id}/{file}` | `authenticated` of streamtoken | nee |
| `GET /pleya/v1/transcode-sessions` | `admin` | nee |
| `DELETE /pleya/v1/transcode-sessions/{id}` | `admin` | ja |
| `GET /pleya/v1/history` | `authenticated` | nee |
| `DELETE /pleya/v1/history` | `authenticated` | nee |
| `DELETE /pleya/v1/history/{id}` | `authenticated` | nee |
| `GET /pleya/v1/ratings` | `authenticated` | nee |
| `GET /pleya/v1/favorites` | `authenticated` | nee |
| `PUT /pleya/v1/favorites/{id}` | `authenticated` | nee |
| `DELETE /pleya/v1/favorites/{id}` | `authenticated` | nee |
| `PUT /pleya/v1/ratings/{id}` | `authenticated` | nee |
| `DELETE /pleya/v1/ratings/{id}` | `authenticated` | nee |
| `GET /pleya/v1/track-preferences/{id}` | `authenticated` | nee |
| `PUT /pleya/v1/track-preferences/{id}` | `authenticated` | nee |
| `DELETE /pleya/v1/track-preferences/{id}` | `authenticated` | nee |
| `POST /pleya/v1/downloads` | `authenticated` | nee |
| `GET /pleya/v1/downloads` | `authenticated` | nee |
| `GET /pleya/v1/downloads/{id}` | `authenticated` | nee |
| `GET /pleya/v1/downloads/{id}/file` | `authenticated` | nee |
| `DELETE /pleya/v1/downloads/{id}` | `authenticated` | nee |
| `GET /pleya/v1/backups` | `admin` | nee |
| `POST /pleya/v1/backups` | `admin` | nee |
| `GET /pleya/v1/backups/{id}` | `admin` | nee |
| `POST /pleya/v1/backups/{id}/verify` | `admin` | nee |
| `POST /pleya/v1/backups/{id}/restore` | `admin` | nee |
| `GET /pleya/v1/collections` | `authenticated` | ja |
| `POST /pleya/v1/collections` | `authenticated` | nee |
| `GET /pleya/v1/collections/{id}` | `authenticated` | nee |
| `PATCH /pleya/v1/collections/{id}` | `authenticated` | nee |
| `DELETE /pleya/v1/collections/{id}` | `authenticated` | nee |
| `GET /pleya/v1/collections/{id}/items` | `authenticated` | ja |
| `PUT /pleya/v1/collections/{id}/items` | `authenticated` | nee |
| `POST /pleya/v1/collections/{id}/items` | `authenticated` | nee |
| `DELETE /pleya/v1/collections/{id}/items/{item_id}` | `authenticated` | nee |
| `GET /pleya/v1/playlists` | `authenticated` | ja |
| `POST /pleya/v1/playlists` | `authenticated` | nee |
| `GET /pleya/v1/playlists/{id}` | `authenticated` | nee |
| `PATCH /pleya/v1/playlists/{id}` | `authenticated` | nee |
| `DELETE /pleya/v1/playlists/{id}` | `authenticated` | nee |
| `GET /pleya/v1/playlists/{id}/items` | `authenticated` | ja |
| `PUT /pleya/v1/playlists/{id}/items` | `authenticated` | nee |
| `POST /pleya/v1/playlists/{id}/items` | `authenticated` | nee |
| `DELETE /pleya/v1/playlists/{id}/items/{item_id}` | `authenticated` | nee |
| `GET /pleya/v1/items/{id}/activity` | `authenticated` | nee |
| `GET /pleya/v1/items/{id}/related` | `authenticated` | ja |
| `GET /pleya/v1/people/{person}/items` | `authenticated` | ja |
| `GET /pleya/v1/users/me/activity-sharing` | `authenticated` | nee |
| `PUT /pleya/v1/users/me/activity-sharing` | `authenticated` | nee |
| `POST /pleya/v1/companion/ticket` | `authenticated`, altijd zichzelf | nee |

Honderdvijf operaties. De laatste is het companion-ticket voor Pleya Fly (DEC-207). De drie daarvoor zijn de activiteit van het huishouden uit hoofdstuk 14b
(DEC-169), de achttien daarvoor verzamelingen en afspeellijsten uit hoofdstuk 14c (venster 6 deel 1, S19), de vijf daarvoor back-up en restore uit hoofdstuk 17g (venster 7, S25). De eerste achttien komen van PS-2 tot en met PS-4, de acht daarna zijn het
PS-9-oppervlak uit hoofdstuk 16 en 17 (`POST /auth/logout` telt mee, en die stond er niet bij), de
twee daarna zijn de serverinstellingen uit hoofdstuk 17a (S1.2), de vier daarna de serverdiagnostiek
uit hoofdstuk 17b (S1.3), de twee daarna `GET /users/me` uit 16.3 en het stroomoverzicht uit
17b.6 (S1.4), de drie daarna de API-tokens en het auditlog uit hoofdstuk 17c (S1.5), de drie daarna de
bibliotheek-CRUD van S2.2, en de laatste twee `GET /storage/roots` en `POST /storage/roots/recheck`
van S2.3 (samen J.3, venster 2, rijen 7 en 8), en de zes van S2.4: starten van een scan, de
scanlijst en het scandetail, de joblijst, annuleren en opnieuw proberen (hoofdstuk 17f). De overname
`POST /libraries/{id}/adopt` van S2.5 (hoofdstuk 17e.5) is de tiende en laatste wijziging van venster 2.
`GET /watch-history` (17b.7) kwam buiten venster 2 door DEC-143. De vier daarna zijn de metadatacorrecties
van venster 3: de dekking (B5) en de aandachtslijst, de keuze van een beheerder en het afwijzen (S22.5, DEC-155). De laatste is de facetlijst van hetzelfde venster (D1, S5.1).
`GET /pleya/v1/server` en `GET /pleya/v1/libraries` staan er elk maar één keer in en groeien met de
klasse van de aanvrager, niet met een tweede regel. De rest van venster 2 landt bij de commitgrens
die hem bedient.

**S1.8 voegt er geen operatie aan toe.** De refreshcookie uit hoofdstuk 17d is een modus op twee
bestaande endpoints en geen derde endpoint ernaast; die telling bleef dus op zevenendertig staan tot
S2.2. De `OPTIONS`-preflight uit 17d.5 staat er ook niet tussen: die is HTTP-infrastructuur die elke
CORS-sprekende server voert, geen operatie van dit protocol, en hij draagt geen lichaam waar een
client iets uit leest.

---

## 19. Wat er bewust niet in zit

Geen transcode-sessies. Geen downloads. Geen verzamelingen of afspeellijsten. Geen
metadata-providers, geen match-correctie, geen artwork-upload. Geen websockets en geen
server-sent events. Geen Live TV. Geen beheerscherm voor gebruikers of bibliotheekrechten: hoofdstuk
16 levert de API, niet het scherm.

Voor elk daarvan geldt hetzelfde: het wordt gespecificeerd door de fase die het introduceert, binnen
de regels uit hoofdstuk 3. Een client die vandaag tegen deze specificatie bouwt hoeft daarvoor
niets te herschrijven.


## BP-08b Persoonlijk Big P-geheugen

Onder `capabilities.assistant_memory` bestaan `GET` en `PUT /users/me/memory` en
`POST /users/me/memory/clear`. Alleen een eigen sessiebearer geeft toegang; restricted en elk
API-token krijgen 403 `memory.not_permitted`. Geen user-id in pad/body; rol en sessie worden
per aanvraag opnieuw gecontroleerd. Alle antwoorden dragen `Cache-Control: no-store`.

GET geeft `{epoch, revision, facts}`. PUT draagt `{epoch, base_revision, facts}`; clear alleen
`{epoch, base_revision}`. De gesloten facts-input heeft id, category, value en source; de snapshot
voegt servertijden created_at/updated_at toe. Maximaal 200 feiten van maximaal 200 Unicode-codepunten,
256 KiB body. Geen household-feiten, kindleeftijden of taalinstellingen. Zelfde valueKey betekent
één feit; dubbelen worden geweigerd, niet stil samengevoegd.

CAS vergelijkt epoch en revision onder dezelfde accountlock als de wijziging. Elke geaccepteerde
mutatie verhoogt revision; ontbrekende ids worden tombstones zonder tekst. Clear roteert epoch en
wist de feiten/tombstones. Een ondersteunde backuprestore roteert alle geheugenepochs binnen de
restoretransactie vóór requestacceptatie. De client houdt een niet-lege snapshot met gewijzigde
epoch in quarantaine tot expliciete bevestiging. Backupretentie kan gewiste tekst fysiek bewaren;
een raw database-restore buiten de ondersteunde procedure biedt deze wisgrens niet.

Codes: `memory.invalid` (400), `memory.not_permitted` (403), `memory.too_large` (413), en
`memory.conflict`, `memory.epoch_changed`, `memory.deleted`, `memory.limit_reached`,
`memory.duplicate` (409). Geen code bevat feittekst of een snapshot. Een conflict vraagt opnieuw
lezen en driepartijenvergelijking; nooit blind opnieuw verzenden. Voor de clientbinding, offline-
en herstelregels geldt het [BP-08b-plan](plans/2026-10-26-big-p-geheugensync.md).

### Metadatazoekpreview (additief venster 1 november 2026, Task5)

`capabilities.metadata_search` is standaard false en staat uitsluitend aan met
bestaande ingestelde metadata-provider. Onder deze vlag mag admin vanuit een
bestaand movie/show-item `GET /items/{id}/metadata-search?title=...&year=...`
aanroepen (titel 1–200 tekens, jaar optioneel 1–9999, maximaal twintig resultaten).
Er is geen automatische keuze of Details-fanout. Een expliciet geselecteerd
positief provider-ID krijgt details via `GET /items/{id}/metadata-candidates/{external_id}`;
een veilige `/filename.jpg|png|webp`-ref mag met rol poster/backdrop naar
`GET /items/{id}/metadata-candidate-artwork`. Geen URL-input, nieuwe sleutel,
provider of upload. Bestaande TMDB-host-, no-redirect-, bytes- en timeoutgrenzen
blijven gelden; de route begrenst de hele providerread op 35 seconden en levert
alleen overeenkomende jpeg/png/webp-bytes, private/no-store. Afbreken stopt de
read, geen reeds ontvangen schrijfkeuze. Zowel vóór als na providerwerk gelden
bestaande authenticatie, actuele adminrol/tokenscope en item/libraryscope.

Gesloten queries weigeren onbekende/herhaalde velden met
`library.invalid_metadata_query` (400). Provider uit geeft `library.metadata_unavailable` (503),
provider-/payloadfout `library.metadata_failed` (502), steeds zonder interne fouttekst,
paden of credentials. De bestaande 429-vorm draagt `retry_after_ms`; deze
itemreads delen per account vijf directe aanvragen en daarna één per twaalf
seconden. Statusreads gebruiken die providerlimiet niet.

Zoeken, details en beeldpreview zijn alleen lezen en bewijzen geen publicatie of
bibliotheekidentiteit. De bestaande expliciet bevestigde PUT/DELETE blijven het
mutatiepad. PUT202 betekent uitsluitend ontvangst. Onder de afzonderlijke
`metadata_match_status`-vlag toont GET-status requested en applied onafhankelijk;
pending/failure behoudt eerder applied A terwijl B aangevraagd is. Web ververst
status één keer na ontvangst en daarna uitsluitend op expliciete actie, zonder
polling. De kandidaatgeneratie `updated_at` blijft exact op de wire; JavaScript
Date-milliseconden zijn geen generatiebewijs. Requestsequentie, item en
accountcontext begrenzen late antwoorden. Zonder zoek- of statuscapability blijft
het bestaande handmatige pad bruikbaar en worden de bijbehorende nieuwe routes
niet aangeroepen. Geen schema-/opslagepoch of wijziging van legacy external_ids.

### Metadata veldlocks (S22.5, additief venster 1 november 2026)

`capabilities.metadata_overrides` is standaard false. Alleen bij true roepen nieuwe
clients GET `/items/{id}/metadata`, PUT `/items/{id}/overrides` en DELETE
`/items/{id}/overrides/{field}` aan. Alle drie zijn adminroutes met actuele
bibliotheekscope; andere rollen, buiten scope en andere itemsoorten krijgen 404.
De volledige gesloten veldset is `title`, `year`, `summary`, `genres`,
`content_rating`, `people`. PUT is gedeeltelijk en atomair: ontbrekend laat staan,
lege string/array lockt expliciet leeg; alleen year mag null zijn. Title mag niet
leeg of alleen whitespace zijn. Personen hebben name/role en optioneel character;
extra velden worden geweigerd. Bodylimiet blijft 8 KiB.

GET en succesvolle writes geven alle effectieve waarden met source en locked.
`manual` betekent gelockt; `unknown` geeft geen bewezen historische herkomst.
Provider/NFO/scanner vernieuwen hun huidige bronwaarden onder de bestaande
itemlock en publicatieguard, zonder manual te vervangen. DELETE herstelt de
actuele bewezen bron met bestaande bronvoorrang; onzekere NFO of ontbrekend bewijs
geeft 409 `library.override_source_unavailable` en behoudt waarde/lock. Een
bewezen lege volledige bronronde kan lege nullable metadata herstellen. Er is geen
undo of historie. Geen van deze writes verandert requested/applied-identiteit,
item-id, bestanden, versies, kijkstatus of lijsten. Audit bevat alleen veldnamen,
geen handmatige tekst of bronpaden. Foutcode `library.invalid_override` is 400,
retryable false; `library.override_source_unavailable` is 409, retryable true.

### Artworkkeuze/pins — additief metadata-venster 1 november 2026

`capabilities.artwork_choices` ontbrekend betekent false. Alleen bij true gebruikt
nieuwe Web deze adminroutes; oude clients blijven gewone Item-artwork-IDs lezen.
Bewezen applied movie/show bepaalt één begrensde TMDB Images-lijst op aanvraag;
requested match-ID is nooit artworkbewijs. Keyless blijven lokale kandidaten en
ontpinnen beschikbaar. Kandidaten bevatten geen bestandspaden of vrije URLs.

`base_token` is een berekende guard over bestaande bron-/match-/pintoestand. Een
write bevat die token en minimaal één van `poster`/`backdrop`: kandidaat-ID kiest,
null ontpint, ontbreken behoudt. Beide rollen publiceren atomair. Een ongeldige,
andere-item/rol- of verouderde kandidaat wijzigt niets. Autorisatie wordt na
bron-I/O opnieuw getoetst. Geen wijziging van requested/applied-identiteit.

Een pin bewaart eigen UUID, oorspronkelijke bronlocator en SHA-256. Deze keuze
wint van lokale sidecars en mutable providerartwork, ook na rematch/reject.
Cachebytes en afgeleide maten zijn geen originele-mediabackup: de databasebackup
bewaart intentie; herstel bouwt dezelfde bytes uit de beschikbare bron op.
Verdwenen of gewijzigde bron behoudt de pin en geeft respectievelijk 503 of 409;
geen stille andere afbeelding. Nieuw bewust kiezen geeft een nieuwe UUID/ETag.
Ontpinnen herstelt de gewone bronladder. `pins.*.state=ready` betekent aanwezige
gevalideerde cachebytes, `unavailable` houdt intentie en herstelbare fout zichtbaar.
GET mag cache herstellen; PUT lokt na publicatie geen nieuwe netwerkcall uit.

## A-21 Push naar een iOS-installatie

De optionele vlag `capabilities.push_notifications` staat alleen aan bij een
geconfigureerde APNs-provider. De app gebruikt een HTTPS-verbinding en vraagt
expliciete iOS-toestemming voordat zij een token verstuurt. Beide categorieën
beginnen uit. Een client bewaart per profiel en serveraccount een willekeurige
installatie-UUID en stuurt die naar
`PUT /users/me/push-installations/{installation_id}`. De gesloten body bevat
`device_token` in hex, `environment` (sandbox of production), optioneel
`locale` (en of nl) en `movies` en `episodes`. De server accepteert alleen
zijn eigen APNs-omgeving en ten minste één gekozen categorie.

PUT en DELETE vereisen een eigen sessiebearer. PUT is vervangend en behoudt
de oorspronkelijke toestemmingstijd van categorieën die aan blijven.
Een nieuwere sessie van hetzelfde account kan de registratie overnemen als
zij hetzelfde toestel of APNs-token draagt. Een APNs-token hoort bij één
registratie: een geslaagde PUT met hetzelfde token laat elke andere registratie
met dat token vervallen, ook van een ander account op een gedeeld toestel.
Maximaal acht registraties per sessie. DELETE met een id raakt alleen een
registratie van de aanroepende sessie, is idempotent en geeft bij een onbekende
of andere registratie ook 204. `DELETE /users/me/push-installations` zonder id trekt elke registratie
van de aanroepende sessie in, en geen van een andere sessie of een ander account;
ook zonder registraties 204. De app trekt push daarmee in, zodat zij niet hoeft
bij te houden welke ids een sessie ooit registreerde. Een oudere server zonder
die route antwoordt 404 of 405; de app trekt dan alleen de ids in die zij voor
die verbinding bewaart. Die terugval is niet convergent: een ander id dat de
sessie ooit registreerde blijft staan tot de sessie eindigt.

De app houdt de stand convergent. Bewaard worden alleen de keuze per profiel en
verbinding en het installatie-id voor de PUT. Voor elke Pleya-sessie op het
toestel hoort op de server precies één registratie te staan als die sessie bij
het actieve profiel hoort en dat profiel er push aanzette, en anders niets. De
app schrijft die stand weg bij het starten, bij hervatten, als een server
online komt, bij een profielwissel, na een gewijzigde keuze, en met een
oplopende pauze zolang een poging mislukt; per sessie loopt één poging
tegelijk. Een sessie krijgt alleen een intrekking als zij mogelijk iets houdt:
de app markeert haar vóór elke PUT en wist die markering pas na een bevestigde
intrekking. Een lege sessie van een ander profiel krijgt zo geen client en
verbruikt geen refreshtoken, en kan dus idle worden. Had de laatste PUT op een
sessie geen bekende uitkomst (een time-out of een antwoord zonder foutenvelop),
dan kan hij nog na een intrekking landen; de markering blijft dan staan en de
app trekt na twee minuten nog één keer in. Bij de eerste run na deze versie
geldt elke bekende Pleya-sessie als gemarkeerd. Zonder actief profiel (de
profielkiezer) maakt de app de gemarkeerde sessies één keer leeg, zonder nieuwe
pogingen; wat dan nog gemarkeerd is, maakt de volgende profielkeuze leeg. Gebruikt een kinderprofiel dezelfde sessie als een ander profiel, dan
gelden de bibliotheekrechten van dat account: de server kent geen profielen,
alleen accounts, en de alerttekst is algemeen. Intrekken blijft mogelijk als de provider uit staat. Onbruikbare
registraties geven 400 `session.invalid`. API-tokens geven 403
`auth.scope_insufficient`. Alle antwoorden dragen `Cache-Control: no-store`.

De server verstuurt alleen na controle van toestemming, sessie en bibliotheek.
De alerttekst en de willekeurige aflever-ID bevatten geen titel of
bibliotheeknaam. Een intrekking verwijdert wachtende afleveringen bij Pleya.
De server laat APNs een niet-bezorgde alert hooguit een uur bewaren, en nooit
langer dan de 24 uur waarin de server zelf een levering nog aanbiedt
(DEC-228 (bewaartijd push) in `docs/DECISIONS.md`).
Nieuwe titels die tegelijk klaarstaan gaan per registratie als één alert, en
een latere alert vervangt de vorige op het toestel.
Een opt-out of rechtenwijziging die binnenkomt terwijl de server een alert aan
APNs aanbiedt, houdt die ene alert niet meer tegen; dat venster duurt hoogstens
8 seconden, de time-out van de APNs-aanvraag. Daarna verstuurt de server niets
meer op basis van de oude stand. Een alert die APNs al heeft aangenomen is niet
terug te halen: was het toestel onbereikbaar, dan kan die ene alert tot een uur
na het aanbieden nog aankomen, ook na een opt-out of een intrekking. Bij een
melding met versleutelde titel (DEC-202) toont het toestel die titel dan nog
als het de sleutel heeft; de poster niet, want de server weigert die aanvraag.

Verwijdert de app de laatste verwijzing naar een verbinding, dan trekt zij de
registratie in en sluit zij de sessie af met `POST /auth/logout`. Dat geldt ook
voor een profiel dat niet actief is, zoals bij het verwijderen van een heel
profiel: de app gebruikt dan kort de opgeslagen verbinding van dat profiel. Kan het toestel
de server op dat moment niet bereiken, dan blijven sessie en registratie op de
server staan tot de gebruiker of een beheerder de sessie intrekt, of tot de
sessieronde haar opruimt nadat de refreshlevensduur verstreken is. Tot dan kan
het toestel nog alerts van die server krijgen. Gebruikt een ander profiel de
verbinding nog, dan blijft de sessie bekend en maakt de volgende ronde haar leeg.
Uitloggen in de app trekt push op elke Pleya-sessie in en sluit die sessies af,
elk met dezelfde tijdsgrens.
