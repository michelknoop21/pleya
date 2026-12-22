# Voorstel: protocolvenster voor ondertitels zoeken en ophalen (OpenSubtitles)

Roadmap: C-08 (S28.15). Golf 4 uit het [plan server-pariteit](plans/2026-12-22-server-pariteit/PLAN.md),
onder [DEC-XXX (server-pariteit)](DECISIONS.md#dec-xxx-server-pariteit), punt 5.

**Status: voorgesteld.** Er is geen venster open. Dit document wijzigt
`docs/pleya-protocol/v1/openapi.yaml` niet en bevat geen code. Het venster gaat open volgens punt 2
van het [mandaatbesluit](DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden) (alleen toevoegen, na
een akkoorde aanvalsgerichte review, eerst vastgelegd in de masterlijst) of door Michel. De bouw is
een security-branch met een eigen aanvalsgerichte review van de exacte diff.

Codeverwijzingen gelden voor `origin/main` op `00544fa92` en zijn relatief aan de repository-root.
De gegevens over OpenSubtitles zijn op 22 december 2026 opgehaald; hoofdstuk 3 zegt per punt wat
geverifieerd is en wat niet.

## 1. Vaste kaders

Deze punten zijn besloten en staan hier niet ter discussie.

1. Alleen een beheerder zoekt, haalt op en verwijdert. Ruimer is een latere keuze van Michel
   ([`VOOR-MICHEL.md`](plans/2026-12-21-pleya-afmaken/VOOR-MICHEL.md)).
2. De sleutel en het account bij OpenSubtitles zijn van Michel. Ze zijn een beheerinstelling op de
   server. Ze staan nooit in een log, een antwoord, een back-up in klare tekst of de repository.
3. De app en Pleya Web praten nooit zelf met OpenSubtitles. De server bemiddelt.
4. De server zoekt op een bewezen nummer, nooit op een titel die erop lijkt (regel 1 van het plan).
5. Het voorstel voegt alleen toe. Geen bestaand veld, route of foutcode verandert van betekenis.

## 2. Hoe de server nu ondertitels kent

### 2.1 Drie bronnen, één lijst

| Soort | Waar het vandaan komt | Bewijs |
| --- | --- | --- |
| Ingebed | ffprobe leest de sporen uit het mediabestand bij het scannen | `pleya_server/internal/ffprobe/convert.go:27-40`; rij in `media_streams` met `stream_index` |
| Sidecar | Een los bestand naast de media. De scanner hangt het aan een versie op naam en map | `pleya_server/internal/scanner/sidecars.go:180-229`, `pleya_server/internal/nameparse/sidecar.go:36` |
| Burn-in | Geen eigen bron: een bestaand spoor dat bij omzetten in het beeld wordt gebrand | `pleya_server/internal/api/handlers_playback.go:279-306`, `pleya_server/internal/transcode/args.go:161-172` |

Alle sporen staan in `media_streams`. Elk spoor wijst via `file_id` (verplicht) naar een rij in
`media_files`, en die hoort bij een `storage_location`, dus bij een mediaroot
(`pleya_server/internal/migrate/sql/0002_catalog.sql:119-123` en `:194-242`). Een extern spoor heeft
`is_external = true` en geen `stream_index`.

### 2.2 Levering aan clients

- De versie in het itemdetail draagt `subtitle_streams`. Een extern spoor krijgt een `url`, een
  ingebed spoor een `index` (`pleya_server/internal/api/wire.go:624-647`; schema `SubtitleStream`
  in `docs/pleya-protocol/v1/openapi.yaml:5662`).
- `GET /subtitles/{subtitle_id}` levert het bestand
  (`pleya_server/internal/api/routes.go:306`, `pleya_server/internal/api/handlers_media.go:167-221`).
  Een sidecar gaat rechtstreeks via `serveFile`; een ingebed spoor wordt eerst uitgepakt naar een
  cache van 512 MiB onder de transcodemap (`pleya_server/internal/transcode/subtitles.go:20-29`).
- Het bestand achter een extern spoor wordt op één plek opgezocht: `Store.SubtitleFile`
  (`pleya_server/internal/catalog/store_read.go:524-542`). De leverroute en de burn-in gebruiken
  allebei die functie.
- De rechten lopen via `canReadSubtitle`: bibliotheekrecht en de scope van een streamtoken
  (`pleya_server/internal/api/handlers_media.go:238`).
- Het inhoudstype komt uit het formaat in de database, niet uit het bestand
  (`pleya_server/internal/api/handlers_media.go:155-160`). De API zet `nosniff`
  (`pleya_server/internal/api/middleware.go:117`).

### 2.3 Schrijft de server in mediamappen?

Nee. De mediamounts staan in `pleya_server/compose.yaml:116` en `:122` op `:ro`, en het
dreigingsmodel steunt daarop (commentaar op `:114-115`). De enige uitzondering is het bewuste
verwijderpad, dat standaard uit staat en een schrijfbare mount vraagt (`pleya_server/README.md:435`;
de schrijftoets staat in `pleya_server/internal/catalog/store_delete.go:479`). Een ondertitel naast
de film schrijven kan dus niet zonder de mount schrijfbaar te maken. Dit voorstel doet dat niet.

### 2.4 Waar een gedownload bestand het minst ingrijpend past

**Opslag: `/config/subtitles/<uuid>.srt`.** De server kiest de naam zelf (een eigen UUID). `/config`
is de map voor duurzame state en is al schrijfbaar (`pleya_server/compose.yaml:107`).

- **Back-up:** de back-up neemt elk gewoon bestand onder `/config` mee, ook in submappen
  (`pleya_server/internal/backup/archive.go:73-101`), en restore zet ze terug
  (`pleya_server/internal/backup/restore.go:118-132`). Er is geen nieuwe back-upcode nodig. Een
  ondertitel is geen geheim en gaat leesbaar mee.
- **Waarom niet `/cache`:** een opgehaald bestand kost een download van het dagquotum. Na een
  gewiste cache zou elk bestand opnieuw tellen.
- **Waarom niet in de database:** de leverroute en de burn-in werken met een pad op schijf. Bytes
  in een kolom vragen een tweede leverpad.
- **Grens:** hoogstens 1 MiB per bestand en 128 MiB in totaal. `readConfig` leest elk bestand in
  het geheugen; de totaalgrens houdt de back-up klein. Vol is de bestaande code `storage.full`.

**Catalogus: een nieuwe tabel plus een gewoon spoor.** Eén nieuwe migratie, geen bestaande
gewijzigd:

- Tabel `subtitle_downloads`: `id`, `version_id` (FK, cascade), `provider` (`opensubtitles`),
  `provider_file_id`, `sha256`, `size_bytes`, `created_by`, `created_at`. Uniek op
  (`version_id`, `provider`, `provider_file_id`).
- `media_streams.file_id` wordt nullable, met een nieuwe kolom `download_id` (FK naar
  `subtitle_downloads`, cascade) en een check dat precies één van de twee gevuld is.
- Het gedownloade spoor is een rij in `media_streams` met `kind = 'subtitle'`,
  `is_external = true`, `subtitle_format = 'srt'` en de taal en vlaggen uit het zoekresultaat.

Gevolg: de spoorkeuze in `POST /playback/plan`, de taalvoorkeuren en de filters werken zonder
wijziging, want ze lezen `media_streams`. Twee leesplekken verbinden een spoor met zijn bestand en
krijgen een tweede tak:

- de sporenlijst per versie, die nu sporen van een verdwenen bestand weglaat
  (`pleya_server/internal/catalog/store_read.go:360-362`);
- `Store.SubtitleFile`, die het pad onder `/config/subtitles` teruggeeft.

De scanner raakt het spoor niet: hij wist sporen per `file_id`
(`pleya_server/internal/catalog/store_write.go:179`, `:223`, `:248`) en een gedownload spoor heeft
er geen.

**Opschonen:**

- Verdwijnt een versie of titel, dan verdwijnen spoor en rij via de cascade.
- Een veegronde bij het opstarten en na een verwijdering wist bestanden zonder rij, ouder dan een
  uur. Dat is het patroon van de artwork-pins (`pleya_server/internal/artwork/pins.go:495-512`).
- Een rij zonder bestand (na een restore zonder de map) levert `404` op de leverroute, zoals een
  verdwenen sidecar. De veegronde wist zo'n rij.

Te bewijzen in de bouw: dat het nullable maken van `file_id` geen bestaande query breekt. De
aanvalsgerichte review leest elke plek die `media_streams` met `media_files` verbindt
(`pleya_server/internal/catalog/store_read.go:360`, `:530`, `:552`) en de plekken die sporen lezen
zonder bestand (`pleya_server/internal/catalog/filters.go:149`,
`pleya_server/internal/catalog/store_facets.go:103`).

## 3. De OpenSubtitles REST API

Bronnen, alle officieel en opgehaald op 22 december 2026:

- [B1] OpenAPI-document, versie 1.0.1:
  <https://opensubtitles.stoplight.io/api/v1/projects/opensubtitles/opensubtitles-api/nodes/open_api.json>
- [B2] Best practices:
  <https://opensubtitles.stoplight.io/api/v1/projects/opensubtitles/opensubtitles-api/nodes/docs/02-Best-Practices.md>
- [B3] API Subscription prices:
  <https://opensubtitles.stoplight.io/api/v1/projects/opensubtitles/opensubtitles-api/nodes/docs/05-API-Subscription-prices_copy.md>
- [B4] Terms of use for integrators, "Last updated: 13 October 2026":
  <https://opensubtitles.stoplight.io/api/v1/projects/opensubtitles/opensubtitles-api/nodes/docs/08-Terms-of-use-for-integrators.md>
- [B5] Helpcentrum, Getting Started (volgens de pagina twee jaar oud):
  <https://opensubtitles.tawk.help/article/getting-started>

De leesbare documentatie staat op <https://opensubtitles.stoplight.io/docs/opensubtitles-api>. Die
pagina's worden in de browser opgebouwd; de adressen hierboven zijn de bronbestanden erachter.

### 3.1 Geverifieerd

| Onderwerp | Wat de bron zegt | Bron |
| --- | --- | --- |
| Basisadres | `https://api.opensubtitles.com/api/v1`; voor VIP `https://vip-api.opensubtitles.com/api/v1` | B1 |
| Verplichte headers | `Api-Key` op elke aanroep. `User-Agent` met appnaam en versie, bijvoorbeeld `MyApp v1.2.3`; anders `403` | B1, B2 |
| Inloggen | `POST /login` met `username` en `password`. Antwoord: `token` (JWT), `base_url`, en `user` met `allowed_downloads`, `level`, `vip` | B1 |
| Na inloggen | Verdere aanroepen gaan naar de host in `base_url`. Dat is `api.opensubtitles.com` of `vip-api.opensubtitles.com` | B1 |
| Mislukt inloggen | Bij `401` niet opnieuw proberen met dezelfde gegevens | B1 |
| Uitloggen | `DELETE /logout` met het token | B1, B2 |
| Zoeken | `GET /subtitles`, alleen `Api-Key` nodig. Parameters onder meer `tmdb_id`, `imdb_id`, `parent_tmdb_id`, `parent_imdb_id`, `season_number`, `episode_number`, `moviehash`, `languages`, `type` | B1 |
| Zoeken op nummer | Een nummer gaat voor een tekstzoekopdracht. Voor een aflevering: het nummer van de serie als `parent_*` plus seizoen en aflevering | B1 |
| Zoeken op hash | Met `moviehash` krijgt elk resultaat `moviehash_match`; treffers staan vooraan | B1 |
| Talen | `languages`: codes met komma's, alfabetisch gesorteerd (`en,fr`) | B1 |
| Redirects | De API stuurt door als parameters niet gesorteerd, niet in kleine letters of met voorloopnullen staan. De bron vraagt om redirects te volgen en ze te vermijden | B1, B2 |
| Zoekresultaat | Per resultaat onder meer `language`, `release`, `hearing_impaired`, `foreign_parts_only`, `ai_translated`, `machine_translated`, `download_count`, `upload_date`, en `files[]` met `file_id` en `file_name` | B1 |
| Downloaden | `POST /download` met `file_id` en optioneel `sub_format`. Antwoord: `link`, `file_name`, `requests`, `remaining`, `reset_time_utc` | B1 |
| Wat telt | De download telt bij `POST /download`, niet bij het ophalen van het bestand | B1 |
| De link | Tijdelijk, hoogstens 3 uur. Het bestand is altijd UTF-8. Bewaar het bestand, niet de link | B1, B4 |
| Formaten | `GET /infos/formats` gaf `srt`, `sub`, `mpl`, `webvtt`, `dfxp`, `txt` | eigen aanroep zonder sleutel |
| Limiet per seconde | 5 aanroepen per seconde per IP-adres; daarboven `429` | B2, B3 |
| Limiet op inloggen | 1 per seconde, 10 per minuut, 30 per uur | B1 |
| Zoeken kost geen quotum | Alleen downloads en de snelheid zijn begrensd | B3 |
| Gratis sleutel zonder inloggen | 5 downloads per IP-adres per 24 uur. Daarna telt het quotum van de ingelogde gebruiker | B1, B3, B4 |
| Betaalde sleutel | Vanaf Light (20 dollar per maand, 2000 downloads per 24 uur) zonder inloggen | B3 |
| Eigen sleutel | "A person who creates a key for their own scripts and tools is using the service as intended." | B4 |
| Bewaren | Een opgehaalde ondertitel bewaren op de eigen server van de gebruiker mag, zonder tijdslimiet | B4 |
| Automatisch ophalen | Mag voor de eigen bibliotheek van één ingelogde gebruiker, op diens quotum | B4 |
| Niet toegestaan | Bulk downloaden, een cache vullen met ondertitels waar niemand om vroeg, quotum omzeilen met meerdere accounts of sleutels | B4 |
| Naamsvermelding | Met een gratis sleutel verplicht waar ondertitels gezocht of gekozen worden: "Subtitles provided by OpenSubtitles.com", met link | B4 |

### 3.2 Niet geverifieerd

| Onderwerp | Stand |
| --- | --- |
| Downloads per dag voor een ingelogd gratis account | Geen officieel getal gevonden. B5 noemt 10 voor een gewone gebruiker tot 1000 voor VIP, maar die pagina is twee jaar oud. De server neemt daarom `allowed_downloads` en `remaining` uit het antwoord over en rekent niet met een vast getal |
| Geldigheid van het token | Niet gedocumenteerd in B1 tot en met B4 |
| Statuscode als het quotum op is | Niet gedocumenteerd. B1 beschrijft alleen `200` |
| Host van de downloadlink | Het voorbeeld in B1 wijst naar `www.opensubtitles.com`. Nergens staat dat dit altijd zo is |
| Het algoritme van `moviehash` | Staat niet in de opgehaalde bronnen |
| Taalcodes | De lijst van `GET /infos/languages` is niet opgehaald |
| De volledige Terms of Service | Alleen de integratorvoorwaarden (B4) zijn gelezen |

Elk van deze punten wordt in de bouw vastgesteld tegen de echte dienst, met de sleutel van Michel
op de testinstance, en in dit document bijgewerkt voordat de functie op productie aan gaat.

### 3.3 Wat dit voor het ontwerp betekent

- **Eén sleutel, optioneel een account.** Alleen een sleutel geeft 5 downloads per 24 uur per
  IP-adres. Met gebruikersnaam en wachtwoord erbij telt het quotum van het account.
- **Altijd `sub_format: srt` vragen.** De REST API levert een los tekstbestand, geen archief. De
  server pakt dus nooit iets uit.
- **Alleen resultaten met precies één bestand.** Een ondertitel in meerdere delen wordt niet
  aangeboden.
- **Redirects vermijden.** De server stuurt parameters gesorteerd, in kleine letters, zonder
  standaardwaarden en zonder voorloopnullen (B2).
- **Geen automatisch ophalen.** Alleen op een handeling van de beheerder. Dat past bij B4 en houdt
  het quotum voorspelbaar.
- **Voorwaarden om aan Michel voor te leggen** staan in hoofdstuk 9.

## 4. De beheerinstelling en het geheim

### 4.1 Hoe geheimen nu bewaard worden

| Geheim | Waar | Bewijs |
| --- | --- | --- |
| TMDB-sleutel | Omgevingsvariabele `PLEYA_SERVER_TMDB_KEY`, niet in de database | `pleya_server/internal/config/config.go:340` |
| Ondertekensleutel | Bestand `/config/token-signing.key`, rechten 0600 | `pleya_server/internal/auth/key.go:51` |
| APNs-sleutel | Aparte read-only mount buiten `/config` en `/backups` | `pleya_server/compose.yaml:123-128` |
| Gewone instellingen | Tabel `server_settings`, leesbaar | `pleya_server/internal/settings/store.go:23` |

De server heeft dus geen versleutelde kolom of kluis. Het bestaande patroon is: een geheim staat
als bestand met rechten 0600 buiten de database, zodat een databasedump het niet bevat. In een
back-up gaat zo'n bestand alleen versleuteld mee (Argon2id en AES-256-GCM, met de wachtzin
`PLEYA_SERVER_BACKUP_KEY`); zonder wachtzin blijft het weg
(`pleya_server/internal/backup/archive.go:67-69`, `pleya_server/internal/backup/secrets.go:38-55`,
`pleya_server/internal/backup/create.go:93-105`).

### 4.2 Voorstel

Eén bestand `/config/opensubtitles.key`, rechten 0600, met sleutel, gebruikersnaam en wachtwoord.
Atomair geschreven (tijdelijk bestand, dan hernoemen), zoals de ondertekensleutel.

- Het valt door naam en rechten onder `isSecret`. In een back-up gaat het versleuteld mee of
  blijft het weg. Er is geen nieuwe back-upcode nodig.
- Het staat niet in de database, niet in `server_settings` en niet in een omgevingsvariabele. Het
  verschijnt dus niet in `GET /server/environment`
  (`pleya_server/internal/api/handlers_server_admin.go:161`).
- Het token van OpenSubtitles staat alleen in het geheugen. Na een herstart logt de server opnieuw
  in, hoogstens één keer.
- De daglimiet en de tellers zijn geen geheim en staan in de database.

**Afwijking van het kader, ter beoordeling.** Het kader zegt "versleuteld opgeslagen zoals andere
geheimen". Andere geheimen zijn op de draaiende server niet versleuteld; ze zijn alleen in de
back-up versleuteld. Dit voorstel volgt dat bestaande patroon. Echte versleuteling op schijf vraagt
een sleutel voor de sleutel, en die staat dan op hetzelfde volume. Dat beschermt alleen tegen een
losse databasedump, en daar staat dit geheim al niet in. Wil Michel of de review toch versleuteling
op schijf, dan is dat een aparte kleine uitbreiding die ook de ondertekensleutel zou moeten dekken.

## 5. Voorstel voor het contract

Alle routes vallen onder `/pleya/v1`. Alles hieronder is nieuw. Elk verzoekschema is gesloten
(`additionalProperties: false`), volgens regel 5 uit hoofdstuk 3 van de specificatie.

### 5.1 Capabilities

Twee nieuwe optionele vlaggen in `capabilities`, standaard `false`:

| Vlag | Betekenis |
| --- | --- |
| `subtitle_provider` | Deze server kent de routes uit 5.2 en 5.3. Een beheerscherm mag de instelling tonen |
| `subtitle_search` | Er is een geldige sleutel ingevoerd. Zoeken en ophalen werken |

Twee vlaggen omdat een beheerder de sleutel moet kunnen invoeren terwijl de functie nog uit staat.
De spoorkeuze uit bestaande sporen verandert niet en blijft voor iedereen.

### 5.2 Beheer van de dienst

| Methode en pad | operationId | Wie | Wat |
| --- | --- | --- | --- |
| `GET /subtitle-provider` | `getSubtitleProvider` | beheerder | Status, zonder geheimen |
| `PUT /subtitle-provider` | `configureSubtitleProvider` | beheerder, alleen een menselijke sessie | Sleutel en account invoeren of vervangen |
| `DELETE /subtitle-provider` | `clearSubtitleProvider` | beheerder, alleen een menselijke sessie | Geheim wissen en uitloggen bij de dienst |

Verzoek van `PUT`:

```yaml
SubtitleProviderConfigRequest:
  type: object
  additionalProperties: false
  required: [api_key]
  properties:
    api_key: { type: string, minLength: 8, maxLength: 128, writeOnly: true }
    username: { type: string, minLength: 1, maxLength: 128, writeOnly: true }
    password: { type: string, minLength: 1, maxLength: 256, writeOnly: true }
    daily_limit: { type: integer, minimum: 1, maximum: 1000, default: 20 }
```

`username` en `password` komen samen of geen van beide. De server toetst de invoer met één
aanroep (inloggen, of zonder account `GET /infos/formats` met de sleutel) en bewaart pas daarna.
Een afgewezen sleutel wordt niet bewaard.

Antwoord van `GET` en `PUT`:

```yaml
SubtitleProviderStatus:
  type: object
  required: [provider, configured, account_configured, daily_limit, downloads_used]
  properties:
    provider: { type: string, enum: [opensubtitles], x-unknown-safe: true }
    configured: { type: boolean }
    account_configured: { type: boolean }
    daily_limit: { type: integer }
    downloads_used: { type: integer, description: Door deze server in het lopende venster van 24 uur. }
    provider_remaining: { type: [integer, "null"], description: Laatste waarde die de dienst meldde. }
    reset_at: { type: [string, "null"], format: date-time }
    last_error: { type: [string, "null"], description: Een foutcode uit 5.5, nooit tekst van de dienst. }
```

Het antwoord bevat nooit de sleutel, de gebruikersnaam, het wachtwoord of het token, ook niet
afgekapt of gemaskeerd.

### 5.3 Zoeken, ophalen, verwijderen

| Methode en pad | operationId | Wie | Wat |
| --- | --- | --- | --- |
| `GET /items/{item_id}/subtitle-search` | `searchSubtitles` | beheerder | Zoekt voor één film of aflevering en één taal |
| `POST /items/{item_id}/subtitle-downloads` | `downloadSubtitle` | beheerder | Haalt één resultaat op en koppelt het aan een versie |
| `DELETE /subtitles/{subtitle_id}` | `deleteSubtitle` | beheerder | Verwijdert een gedownload spoor |

**Zoeken.** Queryparameters: `language` (verplicht, twee of drie letters) en `version_id`
(optioneel; standaard de eerste versie). Alleen `movie` en `episode`.

- Een film zoekt op zijn bevestigde `tmdb`-nummer. Een aflevering zoekt op het nummer van de serie
  plus seizoen- en afleveringsnummer. Dat is de identiteit die het protocol nu al kent (9.4a van de
  specificatie) en de vorm die OpenSubtitles aanraadt.
- Geen bevestigde match of geen afleveringsnummer: `409 subtitles.no_match`. Er is geen
  terugval op titel of bestandsnaam.
- De server onthoudt het resultaat 30 minuten per titel en taal. Een herhaalde zoekopdracht gaat
  niet opnieuw naar buiten.

```yaml
SubtitleSearchResponse:
  type: object
  required: [results]
  properties:
    results:
      type: array
      maxItems: 50
      items: { $ref: "#/components/schemas/SubtitleSearchResult" }

SubtitleSearchResult:
  type: object
  required: [file_id, language, hearing_impaired, forced]
  properties:
    file_id: { type: integer, description: Alleen geldig in POST op dezelfde titel. }
    language: { type: string }
    release: { type: [string, "null"], maxLength: 200, description: Tekst van buiten. Tonen als platte tekst. }
    hearing_impaired: { type: boolean }
    forced: { type: boolean, description: Alleen anderstalige delen. }
    ai_translated: { type: boolean, default: false }
    hash_match: { type: [boolean, "null"], description: Null zolang de server geen bestandshash meestuurt. }
    download_count: { type: [integer, "null"] }
    uploaded_at: { type: [string, "null"], format: date-time }
    subtitle_id:
      oneOf: [{ $ref: "#/components/schemas/Id" }, { type: "null" }]
      description: Gevuld als dit resultaat al bij deze versie is opgehaald.
```

Het antwoord bevat geen link, geen bestandsnaam van de dienst en geen naam van een uploader.

**Ophalen.** Verzoek: `{ "file_id": 123, "version_id": "..." }`, `version_id` optioneel.

- `file_id` moet in een zoekresultaat staan dat de server voor deze titel nog onthoudt. Anders
  `409 subtitles.result_expired`. Taal en vlaggen komen uit dat onthouden resultaat, niet uit het
  verzoek.
- Is dit resultaat al bij deze versie opgehaald, dan antwoordt de server `200` met het bestaande
  spoor en gaat er niets naar buiten. Dezelfde ondertitel telt dus nooit twee keer.
- Anders: `201` met het nieuwe spoor.

```yaml
SubtitleDownloadResponse:
  type: object
  required: [subtitle]
  properties:
    subtitle: { $ref: "#/components/schemas/SubtitleStream" }
    downloads_used: { type: integer }
    provider_remaining: { type: [integer, "null"] }
    reset_at: { type: [string, "null"], format: date-time }
```

**Het spoor.** `SubtitleStream` krijgt één nieuw optioneel antwoordveld (regel 1):

```yaml
is_downloaded: { type: boolean, default: false, description: Door de server opgehaald bij een dienst. }
```

Verder is het een gewoon extern spoor: `is_external: true`, `format: srt`, een `url` naar de
bestaande `GET /subtitles/{subtitle_id}`. Elke gebruiker met toegang tot de titel ziet en kiest het,
zoals een sidecar. Een client die het veld niet kent toont het als gewone sidecar.

**Verwijderen.** `204`. Alleen voor een spoor met `is_downloaded: true`. Voor een sidecar of een
ingebed spoor: `409 subtitles.not_downloaded`; de server wist nooit een bestand in een mediamap.
Een nieuwe methode op een bestaand pad is een toevoeging.

### 5.4 Operations (G1)

Schrijvende routes staan in de capabilitylijst van het operationsmodel
(`pleya_server/internal/api/management_capabilities.go`, `gate` in
`pleya_server/internal/api/management_gate.go:47`).

| Capability | Klasse | Reden |
| --- | --- | --- |
| `downloadSubtitle` | B | Kost quotum en schrijft een bestand |
| `deleteSubtitle` | B | Wist iets wat quotum kostte |
| `configureSubtitleProvider`, `clearSubtitleProvider` | D voor API-tokens | Een operation bewaart zijn parameters en toont een preview. Een sleutel hoort daar niet in |

Een API-token krijgt op de twee D-routes `auth.scope_insufficient`, zoals bij `createApiToken`.
Er komt in dit venster geen MCP-tool voor zoeken of ophalen.

### 5.5 Foutcodes

Nieuw is de naamruimte `subtitles`. Bestaande codes houden hun betekenis.

| Status | Code | Wanneer |
| --- | --- | --- |
| 404 | `auth.user_not_found` (bestaand) | De aanvrager is geen beheerder. Zelfde vorm als elke beheerroute (`pleya_server/internal/api/handlers_users.go:123-133`) |
| 404 | `library.not_found` (bestaand) | Titel, versie of spoor bestaat niet |
| 400 | `subtitles.request_invalid` | Ongeldige taal, verkeerde soort titel, sleutel zonder of met half account |
| 409 | `subtitles.provider_not_configured` | Er is geen sleutel ingevoerd |
| 409 | `subtitles.no_match` | Geen bevestigde match of geen afleveringsnummer |
| 409 | `subtitles.result_expired` | `file_id` hoort niet bij een onthouden zoekresultaat voor deze titel |
| 409 | `subtitles.not_downloaded` | Verwijderen van een spoor dat niet is opgehaald |
| 429 | `subtitles.quota_exhausted` | Daglimiet van de server of van de dienst bereikt. Met `Retry-After` en `details.reset_at`, en `details.scope` (`server` of `provider`) |
| 429 | `subtitles.provider_rate_limited` | De dienst of de eigen rem vraagt om wachten. Met `Retry-After` |
| 502 | `subtitles.provider_auth_failed` | De dienst wijst sleutel of account af |
| 502 | `subtitles.provider_unavailable` | Tijdslimiet, storing, of een antwoord dat naar een ander adres wijst |
| 502 | `subtitles.file_rejected` | Het opgehaalde bestand haalt de controle uit hoofdstuk 6 niet |
| 507 | `storage.full` (bestaand) | De totaalgrens van 128 MiB of de schijf is vol |

Een foutbericht bevat nooit tekst van de dienst, een adres, de sleutel of het token.

### 5.6 Wat een client ziet

| Toestand | `capabilities` | Gedrag |
| --- | --- | --- |
| Oudere server | geen van beide vlaggen | Geen zoekknop, geen instelling. Zoals vandaag |
| Functie uit (geen sleutel) | `subtitle_provider: true`, `subtitle_search: false` | Geen zoekknop. Het beheerscherm toont de instelling. Een directe aanroep geeft `409 subtitles.provider_not_configured` |
| Functie aan | beide `true` | Zoekknop voor de beheerder. Een niet-beheerder ziet de knop niet en krijgt van de server `404` |
| Quotum op | beide `true` | Zoeken werkt nog; zoeken kost geen quotum. Ophalen geeft `429 subtitles.quota_exhausted` met het tijdstip waarop het weer kan. Wat al is opgehaald blijft speelbaar en wordt bij opnieuw kiezen zonder download teruggegeven |
| Sleutel afgewezen | beide `true` tot de eerste fout, daarna `subtitle_search: false` | `502 subtitles.provider_auth_failed`. De server probeert niet opnieuw tot de beheerder de gegevens opnieuw invoert (B1: stop bij `401`) |

### 5.7 Toets aan de zes compatibiliteitsregels

1. Nieuwe optionele antwoordvelden: `is_downloaded` en twee capabilities. Toegestaan.
2. Niets hernoemd of verwijderd.
3. Geen bestaand veld verandert van betekenis. Een gedownload spoor is een extern spoor in de
   bestaande zin: een `url` en geen `index`.
4. Geen nieuw verplicht veld in een bestaande aanvraag.
5. Nieuwe aanvraagvelden bestaan alleen op nieuwe routes, achter `subtitle_provider` en
   `subtitle_search`.
6. Geen nieuwe waarde in een gesloten enum. `format` blijft `srt`. `provider` is een nieuw veld
   en unknown-safe.

Punt voor de review: of nieuwe foutcodes in een nieuwe naamruimte op nieuwe routes zuiver een
toevoeging zijn onder het coderegister (7.1 van de specificatie). Bestaande routes krijgen geen
nieuwe code.

## 6. Dreigingsmodel

Nieuw aan deze golf: de server belt op verzoek van een gebruiker naar buiten, bewaart een bestand
van een onbekende afzender, levert het aan elke kijker en geeft het bij burn-in aan ffmpeg. En hij
bewaart een wachtwoord van een dienst van buiten.

### 6.1 Uitgaande aanroepen

- **Vaste hosts in de code.** API: `api.opensubtitles.com` en `vip-api.opensubtitles.com`.
  Bestand: `www.opensubtitles.com` (te bevestigen, zie 3.2). Geen instelling, geen
  omgevingsvariabele en geen veld in een aanvraag kan een host toevoegen.
- **Alleen https, poort 443.**
- **`base_url` uit het inlogantwoord** wordt alleen overgenomen als het exact één van de twee
  API-hosts is. Anders blijft de standaardhost.
- **De downloadlink** wordt ontleed en alleen gevolgd als schema en host kloppen. De link wordt
  nooit bewaard, gelogd of aan een client gegeven.
- **Redirects.** Hoogstens drie, en alleen naar een host op dezelfde lijst over https. Elke andere
  redirect is `subtitles.provider_unavailable`. Dit wijkt af van de TMDB-client, die geen enkele
  redirect volgt (`pleya_server/internal/metadata/tmdb.go:85`); de bron vraagt hier om redirects.
- **De sleutel reist alleen naar de API-hosts.** `Api-Key` en `Authorization` gaan nooit mee naar
  de bestandshost en nooit mee over een redirect naar een andere host. Go haalt bij een redirect
  naar een andere host alleen `Authorization` en cookies weg, niet een eigen header als `Api-Key`.
  De client zet de headers daarom per aanroep en niet als standaard.
- **Adresgrens.** De bestaande `dialGuard` controleert het adres na de DNS-opzoeking en weigert
  privé-, link-local- en gedeelde adressen
  (`pleya_server/internal/metadata/tmdb_guard.go:52-121`). De nieuwe client gebruikt dezelfde
  bewaking. Achter een proxy uit de omgeving geldt dezelfde uitzondering als bij TMDB.
- **Tijdslimieten.** 10 seconden per aanroep, 20 seconden voor het bestand, 30 seconden voor een
  hele zoek- of ophaalactie. De aanvraag van de client wacht niet langer.
- **Eigen rem.** Hoogstens één aanroep per seconde naar buiten en één ophaalactie tegelijk. Bij
  `429` van de dienst wacht de server en probeert niet zelf opnieuw.

### 6.2 Het opgehaalde bestand

- **Grootte.** Hoogstens 1 MiB, geteld na het uitpakken van de transportcodering. De server leest
  met een harde leesgrens en stopt bij de eerste byte te veel. Een `Content-Length` wordt niet
  vertrouwd.
- **Geen archieven.** De server vraagt `srt` en pakt nooit iets uit. Een bestand dat begint als
  zip, gzip, rar of 7z wordt geweigerd. Er bestaat dus geen pad in een archief om te misbruiken.
- **Alleen tekst.** Geldige UTF-8, geen NUL-bytes. Een BOM mag.
- **Alleen SRT.** De server ontleedt het bestand als SRT en eist ten minste één geldig blok met
  tijdcodes. Hij bewaart wat zijn eigen schrijver daaruit teruggeeft (volgnummer, tijdcodes,
  tekstregels), niet de ontvangen bytes. Wat geen blok is, valt weg.
- **Geen uitvoerbare inhoud.** Het bestand krijgt rechten 0644 in een map die de server nooit
  uitvoert. Het wordt geleverd met het vaste type `application/x-subrip` en `nosniff`. Opmaak in de
  tekst (`<i>`, `<font>`) blijft tekst; een client die ondertitels als HTML zou tonen heeft een
  eigen probleem dat ook voor sidecars geldt, maar de herkomst is hier het internet. Zie 7.
- **De bestandsnaam komt nooit van buiten.** Niet `file_name` uit het antwoord, niet de naam in de
  link, niet een `Content-Disposition`. De naam is `<eigen uuid>.srt` onder een vaste map. Het
  veld `file_name` in `POST /download` wordt niet meegestuurd.
- **Schrijven.** Eerst naar een tijdelijk bestand in dezelfde map, dan hernoemen. De databaserij
  komt pas na een geslaagde controle. Mislukt iets, dan blijft er geen bestand en geen rij achter;
  de download bij de dienst is dan wel geteld en de eigen teller ook.
- **Burn-in.** ffmpeg krijgt alleen het door de server herschreven bestand, via het bestaande pad
  voor tekstsporen.

### 6.3 Rechten en quotum

- Alle zes nieuwe routes eisen de klasse admin op de server. De app verbergt de knop alleen.
- Een niet-beheerder kan geen aanroep naar buiten veroorzaken: de rolcontrole staat voor elke
  uitgaande aanroep, ook voor zoeken.
- Het spoor zelf volgt de bestaande bibliotheekrechten. Een gebruiker zonder toegang tot de titel
  krijgt het bestand niet.
- De eigen teller telt elke `POST /download` naar buiten, geslaagd of niet, en overleeft een
  herstart. De grens is het laagste van `daily_limit` en wat de dienst als `remaining` meldde.
- `version_id` moet bij `item_id` horen. De beheerder kan geen spoor hangen aan een versie van een
  andere titel.

### 6.4 Het geheim

- Geen leesroute geeft sleutel, gebruikersnaam, wachtwoord of token terug.
- Niet in `GET /server`, `GET /server/environment`, `GET /server/log`, de diagnostiek, de audit,
  een operation of een foutbericht.
- De logger krijgt het geheim nooit als veld. Uitgaande adressen worden gelogd zonder querystring
  van de downloadlink; headers worden niet gelogd. De redactie
  (`pleya_server/internal/logging/redact.go:35`) is een vangnet, niet de maatregel.
- Het invoeren en wissen komt in de audit met wie en wanneer, zonder waarden.
- Tests en CI gebruiken een nagebootste dienst en een verzonnen sleutel.

### 6.5 Negatieve controles die de bouw moet bewijzen

Elke controle is een test die rood staat zonder de maatregel.

| # | Controle |
| --- | --- |
| 1 | Een gewone gebruiker krijgt op alle zes routes `404` en de nagebootste dienst ziet nul aanroepen |
| 2 | Een API-token met adminscope krijgt op `PUT` en `DELETE /subtitle-provider` `auth.scope_insufficient`; ophalen en verwijderen vragen een goedgekeurde operation |
| 3 | Een redirect naar een andere host, naar `http` of naar een privé-adres wordt niet gevolgd; de test faalt als de tweede aanroep aankomt |
| 4 | Een `base_url` met een vreemde host in het inlogantwoord wordt genegeerd |
| 5 | Een downloadlink naar een andere host, een IP-adres, `http` of een andere poort wordt geweigerd met `subtitles.provider_unavailable` |
| 6 | De bestandshost ontvangt geen `Api-Key` en geen `Authorization`, ook niet na een redirect vanaf een API-host |
| 7 | Een API-host die in DNS naar een privé-adres wijst wordt geweigerd |
| 8 | Een bestand van 1 MiB plus één byte wordt geweigerd; een gzip-gecodeerd antwoord dat tot 1 GiB uitpakt stopt bij de grens en bewaart niets |
| 9 | Een zip, een gzip-bestand, een binair bestand, ongeldige UTF-8 en een tekst zonder tijdcodes worden elk geweigerd met `subtitles.file_rejected` |
| 10 | Een antwoord met `file_name` `../../config/token-signing.key`, met een absoluut pad en met een `Content-Disposition` levert een bestand met een eigen UUID-naam in `/config/subtitles`, en niets daarbuiten |
| 11 | Een dienst die nooit antwoordt, en een die het bestand druppelt, breken af binnen de tijdslimiet |
| 12 | Na `daily_limit` ophaalacties volgt `429 subtitles.quota_exhausted` en ziet de dienst geen aanroep meer; ook na een herstart |
| 13 | Hetzelfde resultaat twee keer ophalen geeft één aanroep naar de dienst en één bestand |
| 14 | Een `file_id` die niet uit een zoekresultaat voor deze titel komt geeft `409` en nul aanroepen |
| 15 | Geen antwoord van welke route ook bevat de ingevoerde sleutel, het wachtwoord of het token; de test zoekt de waarden in elk antwoord, in `GET /server/log`, in de ringbuffer en in de audit |
| 16 | Een back-up zonder wachtzin bevat het geheimbestand niet; met wachtzin staat de sleutel nergens leesbaar in de tar |
| 17 | Een databasedump bevat de sleutel, het wachtwoord en het token niet |
| 18 | Na `401` van de dienst volgt geen tweede inlogpoging tot de gegevens opnieuw zijn ingevoerd |
| 19 | `DELETE /subtitles/{id}` op een sidecar geeft `409` en het bestand in de mediamap bestaat nog |
| 20 | Een titel verwijderen wist spoor, rij en bestand; de veegronde wist een bestand zonder rij en laat een bestand jonger dan een uur staan |
| 21 | Een gebruiker zonder bibliotheekrecht krijgt het gedownloade spoor niet via `GET /subtitles/{id}` |
| 22 | Een titel zonder bevestigde match geeft `409 subtitles.no_match` en nul aanroepen naar de dienst |

## 7. Vervolgstappen voor de apps en Pleya Web

Geen onderdeel van dit venster. Elk punt volgt op de server-PR.

- **App, capability:** `subtitleSearch` en `externalSubtitleSearch` aanzetten als de server
  `subtitle_search` meldt (`lib/services/pleya_server_capabilities.dart:99-102`).
- **App, client:** zoeken, ophalen en verwijderen in de Pleya Server-koppeling, met een mapper en
  een negatieve controle per veld.
- **App, scherm:** het bestaande zoekscherm van Plex in de speler hergebruiken. De controle op de
  beheerder bestaat al (`lib/widgets/video_controls/parts/track_controls.dart:213-225`). Nieuw: de
  melding bij een bereikt quotum, bij een titel zonder match, en de naamsvermelding
  "Subtitles provided by OpenSubtitles.com" waar gezocht en gekozen wordt.
- **App, Unified impact:** Plex houdt zijn eigen pad. Jellyfin, lokaal en Pleya Share veranderen
  niet.
- **Pleya Web, beheer:** een instelling voor sleutel, account en daglimiet onder
  `subtitle_provider`, met de status en het resterende quotum. De invoervelden tonen een bewaarde
  waarde nooit terug.
- **Pleya Web, speler:** zoeken en ophalen voor de beheerder, en ondertiteltekst als platte tekst
  tonen, nooit als HTML.
- **Bewijs:** Pleya Verify met schermbeelden van het zoekscherm op een titel van Pleya Server, en
  de Mac-prompt uit het plan.
- **Later, alleen na een keuze van Michel:** zoeken voor elk profiel, automatisch ophalen bij het
  scannen, een MCP-tool, zoeken op bestandshash.

## 8. Migratie en bouwvolgorde

Eén nieuwe migratie (het eerstvolgende vrije nummer): de tabel `subtitle_downloads`, de teller, en
de wijziging aan `media_streams` uit 2.4. Geen bestaande migratie verandert. De migratie gaat
alleen vooruit; terugrollen gebeurt met een back-up.

Volgorde: uitgaande client met adresgrens en nagebootste dienst, dan de bestandscontrole, dan
opslag en migratie, dan de routes, dan de capabilities. De capabilities gaan als laatste aan.

## 9. Wat van Michel nodig is

1. **Een account op opensubtitles.com en een API-sleutel** (een "consumer" in zijn profiel). Hij
   voert die zelf in het beheer van de server in, zodra de functie er is. Niet in een chat, een
   bestand of de repository.
2. **Of zijn accounttype genoeg downloads per dag geeft.** Alleen een sleutel is 5 per 24 uur per
   IP-adres. Met inloggen telt het quotum van zijn account; het actuele getal staat in zijn profiel
   en de server leest het na het inloggen uit (`allowed_downloads`). Is het te weinig, dan is de
   keuze: VIP voor het account, of een betaalde sleutel vanaf 20 dollar per maand.
3. **Akkoord op het bewaren van zijn wachtwoord van OpenSubtitles op de server**, op de manier van
   hoofdstuk 4. Zonder account werkt de functie ook, met 5 downloads per 24 uur.
4. **Twee punten uit de voorwaarden (B4):**
   - Met een gratis sleutel is de naamsvermelding verplicht in het zoekscherm, en ook in de
     winkelvermelding als de app er een heeft.
   - "Do not make your users create an API key to run your application." Voor zijn eigen server
     met zijn eigen sleutel is dat volgens B4 bedoeld gebruik. Wordt Pleya Server later aan
     anderen aangeboden, dan vraagt dat één sleutel voor Pleya als toepassing en een inlog per
     gebruiker. Dat is een aparte keuze en hoort bij het commerciële spoor, niet bij dit venster.
5. **Een opgehaalde ondertitel is zichtbaar voor iedereen in het huishouden**, zoals bij Plex. B4
   staat bewaren op de eigen server toe en verbiedt het doorleveren aan andere gebruikers van een
   dienst. Dit voorstel leest een huishouden op één eigen server als het eerste. Dat is een lezing
   en geen juridisch advies.

## 10. Wat dit voorstel niet doet

- Het opent geen venster en wijzigt `openapi.yaml`, de specificatie en de servercode niet.
- Geen automatisch ophalen, geen zoeken op titel of bestandsnaam, geen uploaden naar
  OpenSubtitles, geen vertalen of transcriberen via hun AI-routes.
- Geen schrijven in een mediamap en geen wijziging aan de `:ro`-mounts.
- Geen andere ondertiteldienst. Het veld `provider` laat die ruimte, meer niet.
- Geen wijziging aan wie een bestaand spoor mag kiezen.
