# Voorstel: protocolvenster voor ondertitels zoeken en ophalen (OpenSubtitles)

Roadmap: C-08 (S28.15). Golf 4 uit het [plan server-pariteit](plans/2026-12-22-server-pariteit/PLAN.md),
onder [DEC-226 (server-pariteit)](DECISIONS.md#dec-xxx-server-pariteit), punt 5.

**Status: voorgesteld.** Er is geen venster open. Dit document wijzigt
`docs/pleya-protocol/v1/openapi.yaml` niet en bevat geen code. Het venster gaat open volgens punt 2
van het [mandaatbesluit](DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden) (alleen toevoegen, na
een akkoorde aanvalsgerichte review, eerst vastgelegd in de masterlijst) of door Michel. De bouw is
een security-branch met een eigen aanvalsgerichte review van de exacte diff.

Verwerkt: de review van 22 december 2026 op `a6ef8b2f5` (drie Importants, zeventien Minors).

Codeverwijzingen gelden voor `origin/main` op `00544fa92` en zijn relatief aan de repository-root.
De gegevens over OpenSubtitles zijn op 22 december 2026 opgehaald; hoofdstuk 3 zegt per punt wat
geverifieerd is en wat niet.

## 1. Vaste kaders

Deze punten zijn besloten en staan hier niet ter discussie.

1. Alleen een beheerder zoekt, haalt op en verwijdert. Ruimer is een latere keuze van Michel
   ([`VOOR-MICHEL.md`](plans/2026-12-21-pleya-afmaken/VOOR-MICHEL.md)).
2. De sleutel bij OpenSubtitles is van Michel. Hij is een beheerinstelling op de server en staat
   nooit in een log, een antwoord, een back-up in klare tekst of de repository. Dit venster kent
   alleen de sleutel; zijn account is een open vraag aan hem (hoofdstuk 9).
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
- **Grens:** hoogstens 1 MiB per bestand en 32 MiB in totaal. `readConfig` leest elk bestand in
  het geheugen; de totaalgrens houdt de back-up klein. Vol is de bestaande code `storage.full`.

**Catalogus: een nieuwe tabel plus een gewoon spoor.** Eén nieuwe migratie, geen bestaande
gewijzigd:

- Tabel `provider_subtitles`: `id`, `version_id` (FK, cascade), `provider` (`opensubtitles`),
  `provider_file_id`, `sha256`, `size_bytes`, `created_by`, `created_at`. Uniek op
  (`version_id`, `provider`, `provider_file_id`).
- `media_streams.file_id` wordt nullable, met een nieuwe kolom `provider_subtitle_id` (FK naar
  `provider_subtitles`, cascade) en een check dat precies één van de twee gevuld is.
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
- De veegronde wist nooit een rij. Is `/config/subtitles` kort onleesbaar, dan zou dat elk spoor
  kosten en elk opnieuw quotum.
- Een rij zonder bestand blijft staan. De leverroute antwoordt dan `playback.version_unavailable`,
  zoals bij een sidecar die de catalogus kent en de schijf niet
  (`pleya_server/internal/api/handlers_media.go:252-256`). De beheerder kan het spoor verwijderen.

Gevolgen die de bouw moet kennen:

- De sporenlijst leest `file_id` nu in een niet-nullable type
  (`pleya_server/internal/catalog/store_read.go:371`).
- De ondertitelfilters en facetten tellen een opgehaald spoor meteen mee
  (`pleya_server/internal/catalog/filters.go:149`,
  `pleya_server/internal/catalog/store_facets.go:103`). Dat is gewenst.
- Verdwijnt een versie omdat het bestand vervangen is of de analyse mislukt
  (`pleya_server/internal/catalog/store_write.go:173-190`), dan gaat het spoor mee. Opnieuw ophalen
  kost dan opnieuw quotum.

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

De host van de downloadlink, de statuscode bij een leeg quotum en de taalcodes worden in de bouw
vastgesteld tegen de echte dienst, met de sleutel van Michel op de testinstance, en hier bijgewerkt
voordat de functie op productie aan gaat. De geldigheid van het token raakt alleen variant B en
moet vaststaan voordat dat contract bevriest (hoofdstuk 9). Het hash-algoritme is voor dit venster
niet nodig.

### 3.3 Wat dit voor het ontwerp betekent

- **Alleen de sleutel in dit venster.** Dat geeft 5 downloads per 24 uur per IP-adres. Inloggen
  met een account is een latere uitbreiding (hoofdstuk 9).
- **Altijd `sub_format: srt` vragen.** De REST API levert een los tekstbestand, geen archief. De
  server pakt dus nooit iets uit.
- **Alleen resultaten met precies één bestand.** Een ondertitel in meerdere delen wordt niet
  aangeboden.
- **Redirects vermijden.** De server stuurt parameters gesorteerd, in kleine letters, zonder
  standaardwaarden en zonder voorloopnullen (B2).
- **Geen automatisch ophalen.** Alleen op een handeling van de beheerder. Dat past bij B4 en houdt
  het quotum voorspelbaar.
- **Voorwaarden om aan Michel voor te leggen** staan in hoofdstuk 10.

## 4. De beheerinstelling en het geheim

### 4.1 Hoe geheimen nu bewaard worden

| Geheim | Waar | Bewijs |
| --- | --- | --- |
| TMDB-sleutel | Omgevingsvariabele `PLEYA_SERVER_TMDB_KEY`, niet in de database | `pleya_server/internal/config/config.go:340` |
| Ondertekensleutel | Bestand `/config/token-signing.key`, rechten 0600 | `pleya_server/internal/auth/key.go:51` |
| APNs-sleutel | Aparte read-only mount buiten `/config` en `/backups` | `pleya_server/compose.yaml:123-128` |
| Sleutel voor pushinhoud per toestel | Kolom `push_installations.content_key`, leesbaar in de database | `pleya_server/internal/migrate/sql/0037_push_content_key.sql` |
| Gewone instellingen | Tabel `server_settings`, leesbaar | `pleya_server/internal/settings/store.go:23` |

De server heeft geen versleutelde kolom en geen kluis. Voor een geheim van de server zelf is het
patroon: een bestand met rechten 0600 buiten de database. In een back-up gaat zo'n bestand alleen
versleuteld mee (Argon2id en AES-256-GCM, met de wachtzin `PLEYA_SERVER_BACKUP_KEY`); zonder
wachtzin blijft het weg (`pleya_server/internal/backup/archive.go:67-69`,
`pleya_server/internal/backup/secrets.go:38-55`, `pleya_server/internal/backup/create.go:93-105`).

### 4.2 Voorstel

Eén bestand `/config/opensubtitles.key`, rechten 0600, met alleen de API-sleutel. Atomair
geschreven (tijdelijk bestand, dan hernoemen), zoals de ondertekensleutel.

De indeling is een JSON-object met een versie en benoemde velden: `{"version": 1, "api_key": "..."}`.
De lezer negeert velden die hij niet kent. Variant B (hoofdstuk 9) kan er zo later een veld voor het
token naast zetten zonder het bestand om te zetten, en een oudere binary leest zo'n bestand nog.

- Het valt door naam en rechten onder `isSecret`. In een back-up gaat het versleuteld mee of
  blijft het weg. Er is geen nieuwe back-upcode nodig.
- Het staat niet in de database, niet in `server_settings` en niet in een omgevingsvariabele. Het
  verschijnt dus niet in `GET /server/environment`
  (`pleya_server/internal/api/handlers_server_admin.go:161`).
- De daglimiet en de teller zijn geen geheim en staan in de database.
- Een oude back-up zet een later gewist of vervangen geheim terug. Wie een sleutel intrekt, doet
  dat in zijn profiel bij OpenSubtitles, niet alleen op de server.

**Afwijking van het kader, ter beoordeling.** Het kader zegt "versleuteld opgeslagen zoals andere
geheimen". Andere geheimen zijn op de draaiende server niet versleuteld; ze zijn alleen in de
back-up versleuteld. Dit voorstel volgt dat patroon. Versleuteling op schijf vraagt een sleutel voor
de sleutel, en die staat dan op hetzelfde volume. De review vond dit voor een API-sleutel
verdedigbaar. Voor een wachtwoord niet; zie hoofdstuk 9.

### 4.3 Geen account in dit venster

Dit venster kent geen gebruikersnaam, wachtwoord of token. De server stuurt alleen de sleutel.
Daarmee geldt de grens van een gratis sleutel zonder inloggen: 5 downloads per 24 uur per
IP-adres (B1, B3, B4). Alles met het account van de eigenaar is zijn keuze en staat als open vraag
in hoofdstuk 9.

## 5. Voorstel voor het contract (variant A: alleen de sleutel)

Alle routes vallen onder `/pleya/v1`. Alles hieronder is nieuw. Elk verzoekschema is gesloten
(`additionalProperties: false`), volgens regel 5 uit hoofdstuk 3 van de specificatie.

Woordkeus: "download" betekent in het protocol en de app al "offline op het toestel"
(capability `downloads`). Dit venster gebruikt daarom "ophalen" en `fetch`.

### 5.1 Capabilities

Twee nieuwe optionele vlaggen in `capabilities`, standaard `false`:

| Vlag | Betekenis |
| --- | --- |
| `subtitle_provider` | Deze server kent de routes uit 5.2 en 5.3. Een beheerscherm mag de instelling tonen |
| `subtitle_search` | Er is een sleutel ingevoerd die de dienst niet heeft afgewezen. Zoeken en ophalen werken |

Twee vlaggen omdat een beheerder de sleutel moet kunnen invoeren terwijl de functie nog uit staat,
en omdat de app de zoekknop rechtstreeks uit `capabilities` afleidt.

Bewuste keuze: `capabilities` is leesbaar voor elke ingelogde gebruiker. Iedereen ziet dus of er een
werkende sleutel is, en dat de dienst hem afwees als de vlag omslaat. Dat is hetzelfde als bij
`metadata_search`. Meer lekt niet.

### 5.2 Beheer van de dienst

| Methode en pad | operationId | Wie | Wat |
| --- | --- | --- | --- |
| `GET /subtitle-provider` | `getSubtitleProvider` | beheerder | Status, zonder geheim |
| `PUT /subtitle-provider` | `configureSubtitleProvider` | beheerder, alleen een menselijke sessie | Sleutel invoeren of vervangen |
| `DELETE /subtitle-provider` | `clearSubtitleProvider` | beheerder, alleen een menselijke sessie | Sleutel wissen |

```yaml
SubtitleProviderConfigRequest:
  type: object
  additionalProperties: false
  required: [api_key]
  properties:
    api_key: { type: string, minLength: 8, maxLength: 128, writeOnly: true }
    daily_limit: { type: integer, minimum: 1, maximum: 1000, default: 5 }

SubtitleProviderStatus:
  type: object
  required: [provider, configured, daily_limit, fetches_used]
  properties:
    provider: { type: string, enum: [opensubtitles], x-unknown-safe: true }
    configured: { type: boolean }
    daily_limit: { type: integer }
    fetches_used: { type: integer, description: Door deze server in het lopende venster van 24 uur. }
    provider_remaining: { type: [integer, "null"], description: Laatste waarde die de dienst meldde. }
    reset_at: { type: [string, "null"], format: date-time }
    last_error: { type: [string, "null"], description: Een foutcode uit 5.5, nooit tekst van de dienst. }
```

**De sleuteltoets.** De server toetst de sleutel met één aanroep die de sleutel echt vraagt en
bewaart pas daarna. `GET /infos/formats` is daarvoor ongeschikt: die slaagde zonder sleutel (3.1).
Het voorstel gebruikt `GET /subtitles` met een vast nummer. Dat een foute sleutel daar wordt
afgewezen staat in B1 als vereiste (`Api-Key`), maar is niet beproefd. De bouw stelt het vast tegen
de echte dienst met een opzettelijk foute sleutel, voordat de functie op productie aan gaat. Blijkt
geen enkele aanroep zonder quotum een foute sleutel af te wijzen, dan gaat dat terug naar dit
voorstel.

Een afgewezen sleutel wordt niet bewaard en zet `subtitle_search` niet aan. Het antwoord bevat
nooit de sleutel, ook niet afgekapt of gemaskeerd. De nieuwe enum `provider` komt in de tabel van
3.2 van de specificatie.

### 5.3 Zoeken, ophalen, verwijderen

| Methode en pad | operationId | Wie | Wat |
| --- | --- | --- | --- |
| `GET /items/{item_id}/subtitle-search` | `searchSubtitles` | beheerder | Zoekt voor één film of aflevering en één taal |
| `POST /items/{item_id}/provider-subtitles` | `fetchProviderSubtitle` | beheerder | Haalt één resultaat op en koppelt het aan een versie |
| `DELETE /items/{item_id}/provider-subtitles/{subtitle_id}` | `deleteProviderSubtitle` | beheerder | Verwijdert een opgehaald spoor |

Alle drie eisen een bearer-accesstoken van een beheerder. Een streamtoken of een
browser-streamsessie geeft geen toegang, ook niet van een beheerder. Verwijderen staat daarom niet
op `/subtitles/{subtitle_id}`, waar `GET` die lossere klasse wel accepteert
(`pleya_server/internal/api/routes.go:306`).

**Zoeken.** Queryparameters: `language` (verplicht, twee of drie letters) en `version_id`
(optioneel; standaard de eerste versie). Alleen `movie` en `episode`.

- Een film zoekt op zijn bevestigde `tmdb`-nummer. Een aflevering zoekt op het nummer van de serie
  plus seizoen- en afleveringsnummer. Dat is de identiteit die het protocol nu al kent (9.4a van de
  specificatie) en de vorm die OpenSubtitles aanraadt.
- Geen bevestigde match of geen afleveringsnummer: `409 subtitles.no_match`. Er is geen terugval
  op titel of bestandsnaam.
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
    language: { type: string, description: Drie letters, zoals SubtitleStream.language. }
    release: { type: [string, "null"], maxLength: 200, description: Tekst van buiten. Tonen als platte tekst. }
    hearing_impaired: { type: boolean }
    forced: { type: boolean, description: Alleen anderstalige delen. }
    ai_translated: { type: boolean, default: false }
    download_count: { type: [integer, "null"] }
    uploaded_at: { type: [string, "null"], format: date-time }
    subtitle_id:
      oneOf: [{ $ref: "#/components/schemas/Id" }, { type: "null" }]
      description: Gevuld als dit resultaat al bij deze versie is opgehaald.
```

Het antwoord bevat geen link, geen bestandsnaam van de dienst en geen naam van een uploader. De
server zet de taalcode van de dienst om naar de drieletterige code van de catalogus
(`SubtitleStream.language`, migratie 0018). Een taal die hij niet kan omzetten valt uit het
resultaat. Zo houdt het bestaande veld zijn betekenis en blijven taalvoorkeuren werken.

**Ophalen.** Verzoek: `{ "file_id": 123, "version_id": "..." }`, `version_id` optioneel.

- `file_id` moet in een zoekresultaat staan dat de server voor deze titel nog onthoudt. Anders
  `409 subtitles.result_expired`. Taal en vlaggen komen uit dat onthouden resultaat, niet uit het
  verzoek.
- Is dit resultaat al bij deze versie opgehaald, dan antwoordt de server `200` met het bestaande
  spoor en gaat er niets naar buiten. Dezelfde ondertitel telt dus nooit twee keer.
- Anders: `201` met het nieuwe spoor.

```yaml
ProviderSubtitleResponse:
  type: object
  required: [subtitle]
  properties:
    subtitle: { $ref: "#/components/schemas/SubtitleStream" }
    fetches_used: { type: integer }
    provider_remaining: { type: [integer, "null"] }
    reset_at: { type: [string, "null"], format: date-time }
```

**Het spoor.** `SubtitleStream` krijgt één nieuw optioneel antwoordveld (regel 1):

```yaml
is_provider_fetched: { type: boolean, default: false, description: Door de server opgehaald bij een dienst. }
```

Verder is het een gewoon extern spoor: `is_external: true`, `format: srt`, een `url` naar de
bestaande `GET /subtitles/{subtitle_id}`. Elke gebruiker met toegang tot de titel ziet en kiest het,
zoals een sidecar. Een client die het veld niet kent toont het als gewone sidecar.

**Verwijderen.** `204`. Alleen voor een spoor met `is_provider_fetched: true` dat bij deze titel
hoort. Elk ander spoor-id, ook dat van een sidecar of een ingebed spoor, geeft
`404 library.not_found`. De server wist nooit een bestand in een mediamap.

### 5.4 Operations (G1)

Schrijvende routes staan in de capabilitylijst van het operationsmodel
(`pleya_server/internal/api/management_capabilities.go`, `gate` in
`pleya_server/internal/api/management_gate.go:47`).

| Capability | Klasse | Reden |
| --- | --- | --- |
| `fetchProviderSubtitle` | B | Kost quotum en schrijft een bestand |
| `deleteProviderSubtitle` | B | Wist iets wat quotum kostte |
| `configureSubtitleProvider`, `clearSubtitleProvider` | D voor API-tokens | Een operation bewaart zijn parameters en toont een preview. Een sleutel hoort daar niet in |

Een API-token krijgt op de twee D-routes `auth.scope_insufficient`, zoals bij `createApiToken`.
Er komt in dit venster geen MCP-tool voor zoeken of ophalen.

### 5.5 Foutcodes

Dit venster voegt met zoveel woorden het domein `subtitles` toe aan het coderegister (hoofdstuk 7
van de specificatie: de domeinlijst groeit alleen als een venster dat uitdrukkelijk zegt). Zeven
nieuwe codes. Bestaande codes houden hun betekenis en bestaande routes krijgen geen nieuwe code.

| Status | Code | `retryable` | Wanneer |
| --- | --- | --- | --- |
| 404 | `auth.user_not_found` (bestaand) | nee | De aanvrager is geen beheerder, in elke toestand van de functie (`pleya_server/internal/api/handlers_users.go:123-133`) |
| 404 | `library.not_found` (bestaand) | nee | Titel, versie of spoor bestaat niet, of het spoor is niet opgehaald |
| 400 | `subtitles.request_invalid` | nee | Ongeldige taal of verkeerde soort titel |
| 409 | `subtitles.provider_not_configured` | nee | Er is geen sleutel, of de dienst wees hem af |
| 409 | `subtitles.no_match` | nee | Geen bevestigde match of geen afleveringsnummer |
| 409 | `subtitles.result_expired` | nee | `file_id` hoort niet bij een onthouden zoekresultaat voor deze titel. Opnieuw zoeken helpt |
| 429 | `subtitles.limit_reached` | ja | Met `Retry-After` en `details.scope`: `server` (eigen daglimiet), `provider` (quotum van de dienst) of `rate` (snelheidsgrens). Bij de eerste twee ook `details.reset_at` |
| 503 | `subtitles.provider_unavailable` | ja | Tijdslimiet of storing bij de dienst |
| 502 | `subtitles.file_rejected` | nee | Een link, adres of redirect is geweigerd (6.1), of het opgehaalde bestand haalt de controle uit 6.2 niet. Gaat het om de link of het bestand zelf, dan is de ophaalactie al geteld; herhalen kost quotum en helpt niet. Bij een weigering tijdens zoeken of de sleuteltoets is er niets geteld. De code komt in `last_error` |
| 507 | `storage.full` (bestaand) | nee | De totaalgrens of de schijf is vol |

`503` en herhaalbaar volgt de bestaande `library.artwork_source_unavailable`
(`pleya_server/internal/api/errors.go:333`). Een foutbericht bevat nooit tekst van de dienst, een
adres of de sleutel.

**Volgorde van controles, vast:** eerst authenticatie, dan de rol, dan pas de toestand van de
functie, het quotum en de invoer. Een niet-beheerder krijgt dus altijd `404` en leert uit een
foutcode niets over sleutel of quotum.

### 5.6 Wat een client ziet

| Toestand | `capabilities` | Gedrag |
| --- | --- | --- |
| Oudere server | geen van beide vlaggen | Geen zoekknop, geen instelling. Zoals vandaag |
| Functie uit (geen sleutel) | `subtitle_provider: true`, `subtitle_search: false` | Geen zoekknop. Het beheerscherm toont de instelling. Een beheerder die toch aanroept krijgt `409 subtitles.provider_not_configured`; een ander `404` |
| Functie aan | beide `true` | Zoekknop voor de beheerder. Een niet-beheerder ziet de knop niet en krijgt van de server `404` |
| Limiet bereikt | beide `true` | Zoeken werkt nog; zoeken kost geen quotum. Ophalen geeft `429 subtitles.limit_reached` met het tijdstip waarop het weer kan. Wat al is opgehaald blijft speelbaar en wordt bij opnieuw kiezen zonder aanroep teruggegeven |
| Sleutel afgewezen (`401`) | `subtitle_search` wordt `false` | `409 subtitles.provider_not_configured`, `last_error` gevuld. De server probeert niet opnieuw tot de beheerder de sleutel opnieuw invoert |
| Dienst weigert om een andere reden (`403`, storing) | ongewijzigd | `503 subtitles.provider_unavailable`. De functie blijft aan |

### 5.7 Toets aan de zes compatibiliteitsregels

1. Nieuwe optionele antwoordvelden: `is_provider_fetched` en twee capabilities. Toegestaan.
2. Niets hernoemd of verwijderd.
3. Geen bestaand veld verandert van betekenis. Een opgehaald spoor is een extern spoor in de
   bestaande zin (een `url`, geen `index`) en `language` houdt zijn drieletterige vorm.
4. Geen nieuw verplicht veld in een bestaande aanvraag.
5. Nieuwe aanvraagvelden bestaan alleen op nieuwe routes, achter `subtitle_provider` en
   `subtitle_search`.
6. Geen nieuwe waarde in een gesloten enum. `format` blijft `srt`. `provider` is een nieuw veld
   en unknown-safe.

## 6. Dreigingsmodel

Nieuw aan deze golf: de server belt op verzoek van een beheerder naar buiten, bewaart een bestand
van een onbekende afzender, levert het aan elke kijker en geeft het bij burn-in aan ffmpeg.

### 6.1 Uitgaande aanroepen: twee clients

Er zijn twee gescheiden HTTP-clients. Ze delen geen transport, geen cookies en geen hostlijst.

| | API-client | Bestandsclient |
| --- | --- | --- |
| Hosts | precies `api.opensubtitles.com` | precies `www.opensubtitles.com` (te bevestigen, zie 3.2) |
| Draagt de sleutel | ja, header `Api-Key` | nooit. De client kent de sleutel niet |
| Redirects | hoogstens drie, alleen naar dezelfde API-host over https | hoogstens drie, alleen naar een host op de eigen lijst over https |
| Leesgrens | 1 MiB per JSON-antwoord | 1 MiB voor het bestand |

- **De maatregel is de redirectcontrole, niet de plek waar de header staat.** Go kopieert bij een
  redirect alle headers van de eerste aanvraag en haalt bij een ander domein alleen
  `Authorization`, `WWW-Authenticate` en cookies weg. `Api-Key` reist dus mee, hoe hij ook gezet
  is. Daarom weigert de API-client elke redirect naar een andere host.
- **Geen redirect van de ene lijst naar de andere.** Een API-antwoord dat doorverwijst naar de
  bestandshost of waar dan ook is `subtitles.file_rejected`: niet herhaalbaar, en zichtbaar in
  `last_error`. Hetzelfde geldt voor een geweigerde `link` en een geweigerd adres.
- **De enige overgang tussen de twee is uitdrukkelijk.** De server leest `link` uit de JSON van
  `POST /download`, ontleedt hem en geeft hem als nieuwe aanvraag aan de bestandsclient. Dat is
  geen HTTP-redirect. De link wordt nooit bewaard, gelogd of aan een client gegeven.
- **Linkcontrole.** Schema `https`, geen gebruikersdeel, geen expliciete poort anders dan 443, host
  na kleine letters en zonder afsluitende punt exact gelijk aan een naam op de lijst. Geen
  achtervoegsel, geen jokerteken, geen IP-adres.
- **Vaste hosts in de code.** Geen instelling, omgevingsvariabele of aanvraagveld voegt een host
  toe. Een nieuwe host komt alleen als exacte naam in de code. Blijkt de dienst een gedeeld
  CDN-domein te gebruiken, dan beperkt de lijst weinig en dragen de adresgrens en de
  bestandscontrole het; dat gaat dan terug naar de review.
- **Adresgrens na DNS.** Beide clients gebruiken de bestaande `dialGuard`, die het adres
  controleert waarmee de verbinding echt wordt opgezet en privé-, loopback-, link-local- en
  gedeelde adressen weigert (`pleya_server/internal/metadata/tmdb_guard.go:52-121`). De bouw deelt
  die code (hij is nu niet geëxporteerd) en kopieert hem niet.
- **Grens van de adresgrens.** Met een proxy uit de omgeving (`HTTPS_PROXY`) ziet de server het
  eindadres niet en geldt de adresgrens niet, net als bij TMDB
  (`pleya_server/internal/metadata/tmdb_guard.go:105-110`). De hostlijst en de redirectcontrole
  blijven dan de grens.
- **TLS.** Standaard certificaatcontrole, nooit uitgeschakeld, ook niet in een testmodus van de
  productiecode.
- **Tijdslimieten.** 10 seconden per aanroep, 20 seconden voor het bestand, 30 seconden voor een
  hele zoek- of ophaalactie.
- **Eigen rem.** Hoogstens één aanroep per seconde naar buiten en één ophaalactie tegelijk. Bij
  `429` van de dienst wacht de server en probeert niet zelf opnieuw.

### 6.2 Het opgehaalde bestand

De server bewaart nooit de ontvangen bytes. Hij ontleedt het bestand en schrijft zelf een kale SRT.

**Voor het ontleden:**

- Hoogstens 1 MiB, geteld na het uitpakken van de transportcodering. Harde leesgrens; een
  `Content-Length` wordt niet vertrouwd.
- Geen archieven. De server vraagt `srt` en pakt nooit iets uit. Een bestand dat begint als zip,
  gzip, rar of 7z wordt geweigerd. Er bestaat dus geen pad in een archief.
- Geldige UTF-8, geen NUL-bytes. Een BOM wordt gelezen en weggelaten.

**Ontleden en opnieuw schrijven:**

- Alleen blokken met een geldige tijdregel (`uu:mm:ss,mmm --> uu:mm:ss,mmm`) tellen. Een blok met
  een eindtijd voor of gelijk aan de begintijd, of met een tijdcode boven 24 uur, wordt weggelaten.
  Alles na de eindtijd op de tijdregel (positiecoördinaten) valt weg.
- Een los blok dat een grens overschrijdt weigert niet het hele bestand; de ophaalactie is dan al
  geteld. Een blok langer dan 60 seconden wordt ingekort tot 60 seconden. Een regel langer dan 200
  tekens wordt afgekapt op 200. Regels na de vierde in een blok vallen weg.
- Geweigerd wordt alleen op het totaal: meer dan 10.000 blokken, of geen blok over.
- **Alle opmaak eruit.** Elke tag tussen `<` en `>` valt weg, ook `<i>`, `<b>` en `<font ...>`.
  Elk blok tussen `{` en `}` valt weg, ook `{\an8}` en andere ASS-codes. Een losse backslash-code
  (`\N`, `\h`) wordt een spatie. Daarna valt elk overgebleven teken `<`, `>`, `{`, `}` en elke
  backslash weg, ook ongepaard (`<font` zonder sluiting, `{\an8` zonder accolade). De eis is het
  resultaat: deze tekens komen in het bewaarde bestand niet voor. Stuurtekens (C0 en C1 behalve
  het regeleinde) en richtingstekens (bidi-overrides) vallen weg. Een blok zonder overgebleven
  tekst vervalt.
- De uitvoer is vast: UTF-8 zonder BOM, regeleinde LF, eigen doorlopende volgnummers, tijdcodes in
  de eigen notatie, tekstregels.

Kaal is een keuze. Cursief gaat verloren. Daar staat tegenover dat er geen witte lijst is om te
omzeilen: ffmpeg en mpv vertalen `<font face/size/color>` en `{\...}` uit een SRT naar
ASS-opdrachten voor libass, en zonder `<`, `{` en backslash is er niets te vertalen.

**Bewaren en leveren:**

- De bestandsnaam komt nooit van buiten. Niet `file_name` uit het antwoord, niet de naam in de
  link, niet een `Content-Disposition`. De naam is `<eigen uuid>.srt` onder een vaste map. Het veld
  `file_name` in `POST /download` wordt niet meegestuurd.
- Eerst naar een tijdelijk bestand in dezelfde map met rechten 0644, dan hernoemen. Niet 0600: dan
  telt het in een back-up als geheim (`pleya_server/internal/backup/archive.go:67-69`).
- De rij krijgt de `sha256` van het geschreven bestand. Voor levering en voor burn-in vergelijkt de
  server die. Wijkt hij af (bijvoorbeeld na een restore of een wijziging op schijf), dan is het
  spoor niet beschikbaar en gaat het niet naar ffmpeg.
- Levering met het vaste type `application/x-subrip` en `nosniff`.
- Mislukt iets, dan blijft er geen bestand en geen rij achter. De ophaalactie bij de dienst is dan
  wel geteld, en de eigen teller ook.

### 6.3 Rechten en quotum

- Alle zes nieuwe routes eisen de klasse admin op de server, met een bearer-accesstoken. De app
  verbergt de knop alleen.
- De rolcontrole staat voor elke andere controle en voor elke uitgaande aanroep (5.5).
- Het spoor zelf volgt de bestaande bibliotheekrechten.
- De eigen teller hoogt op vóór de `POST /download` naar buiten, in één transactie die de grens
  toetst. Twee gelijktijdige acties op de laatste plek leveren één aanroep. De teller telt elke
  poging, geslaagd of niet, en overleeft een herstart. De grens is het laagste van `daily_limit`
  en wat de dienst als `remaining` meldde.
- `version_id` en `subtitle_id` moeten bij `item_id` horen.

### 6.4 Het geheim

- Geen leesroute geeft de sleutel terug.
- Niet in `GET /server`, `GET /server/environment`, `GET /server/log`, de diagnostiek, de audit,
  een operation of een foutbericht.
- De logger krijgt de sleutel nooit als veld. Headers en antwoordbodies van de dienst worden niet
  gelogd; de downloadlink ook niet. De redactie (`pleya_server/internal/logging/redact.go:35`) is
  een vangnet, niet de maatregel.
- Het invoeren en wissen komt in de audit met wie en wanneer, zonder waarde.
- Tests en CI gebruiken een nagebootste dienst en een verzonnen sleutel.

### 6.5 Negatieve controles die de bouw moet bewijzen

Elke controle is een test die rood staat zonder de maatregel.

| # | Controle |
| --- | --- |
| 1 | Een gewone gebruiker krijgt op alle zes routes `404`, ook als de functie uit staat en als de limiet bereikt is; de nagebootste dienst ziet nul aanroepen |
| 2 | Een streamtoken en een browser-streamsessie van een beheerder krijgen op zoeken, ophalen en verwijderen geen toegang |
| 3 | Een API-token met adminscope krijgt op `PUT` en `DELETE /subtitle-provider` `auth.scope_insufficient`; ophalen en verwijderen vragen een goedgekeurde operation |
| 4 | Een foute sleutel wordt door de toets afgewezen, laat geen bestand achter en zet `subtitle_search` niet aan. De test faalt als de toets een aanroep gebruikt die zonder sleutel slaagt |
| 5 | Een redirect van de API-host naar de bestandshost, naar een derde host, naar `http` of naar een privé-adres wordt geweigerd met `subtitles.file_rejected`; de test faalt als de tweede host een aanvraag ontvangt |
| 6 | De bestandshost en elke derde host ontvangen in geen enkel scenario de header `Api-Key`; de nagebootste hosts leggen elke ontvangen header vast |
| 7 | Een redirect van de bestandshost naar een host buiten zijn lijst wordt geweigerd met `subtitles.file_rejected` |
| 8 | Een `link` in het antwoord wordt geweigerd met `subtitles.file_rejected` bij: een andere host, een IP-adres, `http`, een andere poort, een gebruikersdeel (`https://www.opensubtitles.com@andere.host/`), een host die alleen als achtervoegsel klopt. Een afsluitende punt en hoofdletters leiden tot dezelfde exacte vergelijking |
| 9 | Een API-host en een bestandshost die in DNS naar een privé-, loopback- of link-local-adres wijzen worden geweigerd met `subtitles.file_rejected` (zonder proxy in de omgeving) |
| 10 | Een JSON-antwoord van meer dan 1 MiB wordt afgebroken |
| 11 | Een bestand van 1 MiB plus één byte wordt geweigerd; een gzip-gecodeerd antwoord dat tot 1 GiB uitpakt stopt bij de grens en bewaart niets |
| 12 | Een zip, een gzip-bestand, een binair bestand, ongeldige UTF-8 en een tekst zonder tijdcodes worden elk geweigerd |
| 13 | Een vijandig SRT met `<font size="9999" face="x\fs500">`, `{\an8}`, `{\p1}`, `\N`, een ongepaarde `<font` en een ongepaarde `{\an8`, stuurtekens en bidi-tekens levert een bewaard bestand waarin `<`, `>`, `{`, `}` en backslash niet voorkomen |
| 14 | Geweigerd met `subtitles.file_rejected`: 10.001 blokken, en een bestand waarvan geen blok overblijft. Niet geweigerd maar gecorrigeerd in het bewaarde bestand: een blok van 61 seconden eindigt na 60 seconden, een regel van 201 tekens telt er 200, een vijfde regel ontbreekt, een blok met eindtijd voor begintijd of een tijdcode boven 24 uur ontbreekt. De test faalt als zo'n bestand wordt geweigerd of ongewijzigd wordt bewaard |
| 15 | Burn-in: een omzetting met het bewaarde resultaat van het bestand uit 13, en met een bestand precies op elke grens uit 6.2 (10.000 blokken, 4 regels, 200 tekens, 60 seconden), rondt af binnen de bestaande tijdslimiet. Draait in de testimage met de gepinde ffmpeg |
| 16 | Burn-in en levering weigeren een bestand waarvan de `sha256` niet meer klopt |
| 17 | Een antwoord met `file_name` `../../config/token-signing.key`, met een absoluut pad en met een `Content-Disposition` levert een bestand met een eigen UUID-naam in `/config/subtitles`, en niets daarbuiten |
| 18 | Een dienst die nooit antwoordt, en een die het bestand druppelt, breken af binnen de tijdslimiet |
| 19 | Na `daily_limit` ophaalacties volgt `429 subtitles.limit_reached` en ziet de dienst geen aanroep meer; ook na een herstart |
| 20 | Twee gelijktijdige ophaalacties op de laatste plek van de limiet leveren één aanroep naar de dienst |
| 21 | Hetzelfde resultaat twee keer ophalen geeft één aanroep naar de dienst en één bestand |
| 22 | Een `file_id` die niet uit een zoekresultaat voor deze titel komt geeft `409` en nul aanroepen |
| 23 | Geen antwoord van welke route ook bevat de ingevoerde sleutel; de test zoekt de waarde in elk antwoord, in `GET /server/log`, in de ringbuffer, in de audit en in de tabel met operations |
| 24 | Een back-up zonder wachtzin bevat het sleutelbestand niet; met wachtzin staat de sleutel nergens leesbaar in de tar. Een ondertitelbestand en een tijdelijk ondertitelbestand staan in het gewone deel |
| 25 | Een databasedump bevat de sleutel niet |
| 26 | Na `401` van de dienst gaat `subtitle_search` uit en volgt geen aanroep meer tot de sleutel opnieuw is ingevoerd; na `403` of een storing blijft de functie aan |
| 27 | Verwijderen met het id van een sidecar of een ingebed spoor geeft `404` en het bestand in de mediamap bestaat nog |
| 28 | Een titel verwijderen wist spoor, rij en bestand. De veegronde wist een bestand zonder rij, laat een bestand jonger dan een uur staan en wist nooit een rij |
| 29 | Een gebruiker zonder bibliotheekrecht krijgt het opgehaalde spoor niet via `GET /subtitles/{id}` |
| 30 | Een titel zonder bevestigde match geeft `409 subtitles.no_match` en nul aanroepen naar de dienst |
| 31 | Het itemdetail van een versie met een opgehaald spoor laadt, ook als het mediabestand ontbreekt en als het ondertitelbestand ontbreekt |
| 32 | Een resultaat in een taal die niet naar drie letters om te zetten is komt niet in het antwoord |

## 7. Vervolgstappen voor de apps en Pleya Web

Geen onderdeel van dit venster. Elk punt volgt op de server-PR.

- **App, capability:** `subtitleSearch` en `externalSubtitleSearch` aanzetten als de server
  `subtitle_search` meldt (`lib/services/pleya_server_capabilities.dart:99-102`).
- **App, client:** zoeken, ophalen en verwijderen in de Pleya Server-koppeling, met een mapper en
  een negatieve controle per veld.
- **App, scherm:** het bestaande zoekscherm van Plex in de speler hergebruiken. De controle op de
  beheerder bestaat al (`lib/widgets/video_controls/parts/track_controls.dart:213-225`). Nieuw: de
  melding bij een bereikte limiet en bij een titel zonder match.
- **Naamsvermelding, app en web:** "Subtitles provided by OpenSubtitles.com" met link, in het
  zoekscherm en ook in de gewone spoorkeuze bij een spoor met `is_provider_fetched`. B4 zegt
  "searched or picked", en elk lid van het huishouden kiest zo'n spoor.
- **App, Unified impact:** Plex houdt zijn eigen pad. Jellyfin, lokaal en Pleya Share veranderen
  niet.
- **Pleya Web, beheer:** een instelling voor sleutel en daglimiet onder `subtitle_provider`, met
  status en resterend quotum. Het invoerveld toont een bewaarde waarde nooit terug.
- **Pleya Web, speler:** zoeken en ophalen voor de beheerder, en ondertiteltekst als platte tekst
  tonen, nooit als HTML.
- **Privacytekst:** elke zoekopdracht stuurt het TMDB-nummer van een titel uit de bibliotheek en
  het IP-adres van de server naar OpenSubtitles.
- **Bewijs:** Pleya Verify met schermbeelden van het zoekscherm op een titel van Pleya Server, en
  de Mac-prompt uit het plan.
- **Later, alleen na een keuze van Michel:** het account (hoofdstuk 9), zoeken voor elk profiel,
  automatisch ophalen bij het scannen, een MCP-tool, zoeken op bestandshash.

## 8. Migratie en bouwvolgorde

Eén nieuwe migratie (het eerstvolgende vrije nummer): de tabel `provider_subtitles`, de teller, en
de wijziging aan `media_streams` uit 2.4. Geen bestaande migratie verandert. De migratie gaat
alleen vooruit; terugrollen gebeurt met een back-up.

Volgorde: de twee uitgaande clients met adresgrens en nagebootste dienst, dan ontleden en opnieuw
schrijven, dan opslag en migratie, dan de routes, dan de capabilities. De capabilities gaan als
laatste aan.

## 9. Het account van de eigenaar: open vraag, buiten dit venster

Alles met het account en het wachtwoord van Michel is zijn keuze en valt buiten het mandaat. Het
contract in hoofdstuk 5 is variant A en kan zonder die keuze gebouwd worden.

| | A. Alleen de sleutel (dit venster) | B. Inloggen, alleen het token bewaren | C. Wachtwoord bewaren |
| --- | --- | --- | --- |
| Wat op de server staat | De API-sleutel | De API-sleutel en een tijdelijk token | Sleutel, gebruikersnaam en wachtwoord, leesbaar in een bestand met 0600 |
| Ophalen per dag | 5 per 24 uur per IP-adres | Het quotum van het account zolang het token geldt, daarna 5 | Het quotum van het account |
| Wat Michel doet | Niets na het invoeren | Opnieuw inloggen in het beheer als het token verlopen is. Hoe vaak is onbekend (3.2) | Niets na het invoeren |
| Als volume of back-up uitlekt | De sleutel; in te trekken in het profiel | Sleutel en token; het token verloopt en is in te trekken | Het wachtwoord, en elk ander account met hetzelfde wachtwoord |
| In oude back-ups | De sleutel, versleuteld | Sleutel en token, versleuteld | Het wachtwoord, versleuteld, tot die back-ups verlopen, ook na wissen in het beheer |

- **Aanbeveling van de review: B**, met A als gedrag zolang er niet is ingelogd.
- **C is afgeraden.** Het wachtwoord van een dienst van buiten is het enige geheim in dit ontwerp
  dat buiten Pleya waarde heeft. Het zou leesbaar in een bestand staan en in elke back-up met
  wachtzin, ook in oude, ook nadat het in het beheer is gewist. C komt alleen in beeld als uit een
  proef blijkt dat het token zo kort geldt dat B onwerkbaar is, en dan met een apart account met
  een eigen wachtwoord.

### 9.1 Variant B als latere uitbreiding

B is een eigen venster met een eigen voorstel en review. Het voegt alleen toe:

| Toevoeging | Vorm |
| --- | --- |
| Capability | `subtitle_provider_account`, standaard `false` |
| Inloggen | `POST /subtitle-provider/session` met `username` en `password`. De server logt één keer in, bewaart alleen het token en gooit het wachtwoord weg. Alleen een menselijke sessie; klasse D voor API-tokens |
| Uitloggen | `DELETE /subtitle-provider/session`: token wissen en uitloggen bij de dienst |
| Status | Nieuw optioneel veld `account_state` op `SubtitleProviderStatus`: `none`, `active`, `expired`, unknown-safe |
| Hosts | `vip-api.opensubtitles.com` op de lijst van de API-client. `base_url` uit het inlogantwoord telt alleen als het exact een naam op die lijst is |
| Opslag | Het token als extra veld in hetzelfde sleutelbestand; de indeling uit 4.2 verdraagt dat zonder omzetting |

Gedrag in B:

- Wijst de dienst het token af, dan wordt `account_state` `expired`, wist de server het token en
  werkt hij verder als A, met alleen de sleutel. Zoeken en ophalen vallen dus nooit uit door een
  verlopen sessie; alleen de limiet zakt naar 5.
- Na een mislukte inlog (`401`) probeert de server niet opnieuw (B1).

Waarom B niets uit A breekt:

1. `SubtitleProviderConfigRequest` verandert niet. De nieuwe velden staan op een nieuwe route
   achter een nieuwe vlag (regel 5).
2. `account_state` is een nieuw optioneel antwoordveld (regel 1). Een client van A negeert het.
3. `configured`, `daily_limit`, `fetches_used`, `provider_remaining` en `reset_at` houden hun
   betekenis. `daily_limit` loopt nu al tot 1000; de standaard blijft 5.
4. `subtitles.limit_reached` met `details.scope` dekt beide grenzen al.
5. Een server met alleen A meldt de vlag niet; een client toont de inlog dan niet.

Voor B's contract bevriest moet de geldigheid van het token vaststaan, uit de documentatie of uit
een proef met Michels account. Dat is geen werk voor de bouw van A.

## 10. Wat van Michel nodig is

De drie rijen staan in [`VOOR-MICHEL.md`](plans/2026-12-21-pleya-afmaken/VOOR-MICHEL.md).

1. **Een API-sleutel van OpenSubtitles.** Hij maakt een account op opensubtitles.com, maakt in
   zijn profiel een sleutel aan (een "consumer") en voert die zelf in het beheer van de server in,
   zodra de functie er is. Niet in een chat, een bestand of de repository.
2. **De keuze A, B of C uit hoofdstuk 9.** Zonder keuze wordt A gebouwd. Of 5 per 24 uur genoeg is
   weet hij na een tijd gebruik; het quotum van zijn account staat in zijn profiel.

Punten uit de voorwaarden (B4) die hij moet kennen:

- **Naamsvermelding** is met een gratis sleutel verplicht waar gezocht en gekozen wordt, en in de
  winkelvermelding als de app er een heeft.
- **Een publieke release vraagt een eigen sleutel van Pleya.** B4: "Do not make your users create
  an API key to run your application." Voor zijn eigen server met zijn eigen sleutel is dat
  volgens B4 bedoeld gebruik. Krijgen anderen Pleya Server, dan is één sleutel voor Pleya als
  toepassing nodig, en per gebruiker een inlog of een betaald plan. Tot dat geregeld is blijft de
  functie uit in elke build die anderen krijgen. Dit staat als blokkade bij S28.15 in de
  masterlijst en in `VOOR-MICHEL.md`.
- **Wie het spoor ziet.** Een opgehaald spoor is zichtbaar voor elke gebruiker met toegang tot de
  titel. B4 staat bewaren op de eigen server toe en verbiedt doorleveren aan andere gebruikers van
  een dienst. Dit voorstel leest een huishouden op één eigen server als het eerste. Voor
  gebruikers van buiten het huishouden (een gedeelde bibliotheek, een account voor een kennis)
  geldt die lezing niet zonder meer; het voorstel maakt daar geen onderscheid in en legt dat aan
  Michel voor. Dit is een lezing en geen juridisch advies. De volledige Terms of Service zijn niet
  gelezen (3.2).

## 11. Wat dit voorstel niet doet

- Het opent geen venster en wijzigt `openapi.yaml`, de specificatie en de servercode niet.
- Geen account, wachtwoord of token van de eigenaar (hoofdstuk 9).
- Geen automatisch ophalen, geen zoeken op titel, bestandsnaam of hash, geen uploaden naar
  OpenSubtitles, geen vertalen of transcriberen via hun AI-routes.
- Geen schrijven in een mediamap en geen wijziging aan de `:ro`-mounts.
- Geen andere ondertiteldienst. Het veld `provider` laat die ruimte, meer niet.
- Geen wijziging aan wie een bestaand spoor mag kiezen.
