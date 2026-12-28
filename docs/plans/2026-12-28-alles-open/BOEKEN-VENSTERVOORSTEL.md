# Venstervoorstel boeken: model, formaten, contract en beveiliging

Roadmap: C-03 (S3, S6). Bundel B2 uit het [plan](PLAN.md#spoor-3-e-books). Datum: 28 december 2026.
Status: **voorstel, niet geaccepteerd.** Een aanvalsgerichte review op de eerste versie zei nee; dit
is de versie na herstel en na een hercontrole met een punt. De aanvalsgerichte review gaf op 28
december 2026 akkoord op de gemergede versie (`d70512841`). Het venster blijft dicht tot het besluit
van Michel na de meting. Dit document opent geen venster.

Gelezen op `origin/main` `4751dc6c7`.

**Grenzen.** `docs/pleya-protocol/v1/openapi.yaml` is niet gewijzigd. Er is geen code, geen migratie
en geen fixture gewijzigd. De masterlijst is niet gewijzigd. Er is niets gebouwd en niets gemeten.

**Wie het venster opent.** Alleen Michel, met een afzonderlijk besluit, na de meting op echte
toestellen ([DEC-183](../../DECISIONS.md#dec-183-p5-en-ps-15-vrijgegeven-voor-afronding-van-pleya-server-en-apps),
[DEC-240](../../DECISIONS.md#dec-xxx-open-vragen-beantwoord-door-de-regie) onder Grenzen,
[harde grens 2](PLAN.md#harde-grenzen)). De regel uit het
[mandaatbesluit](../../DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden) dat een akkoord additief
voorstel als geopend geldt, is voor het boekenvenster dus niet genoeg. Een akkoorde aanvalsgerichte
review van dit document is een voorwaarde voor zijn besluit, geen vervanging ervan.

**Voorwaarden die nog niet vervuld zijn.** Overal waar dit document ervan uitgaat, is het een
voorwaarde en geen feit:

| Voorwaarde | Bij wie | Stand |
| --- | --- | --- |
| Boek 1: boeken eerder bouwen dan de volgorde van DEC-150 | Michel | Niet bevestigd |
| Boek 4: drie formaten in golf 1, en daarmee het model werk, editie, bestand | Michel | Niet bevestigd |
| De meting op een echte iPhone, Apple TV en Mac (B1) | Michel | Niet gedaan |
| Het besluit om het boekenvenster te openen | Michel | Niet genomen |
| Het besluit over de sterke controlewaarde ([hoofdstuk 7](#7-het-besluit-over-de-sterke-controlewaarde)) | Michel | Niet genomen |
| De lezerproef (B2p), voor pakket E | cloudsessie en Mac-sessie | Niet gedaan |
| Een akkoorde aanvalsgerichte review van dit document | een stoel die het niet schreef | Eerste ronde: nee, acht punten. Hersteld. Hercontrole: nee op een punt (de `href`), ook hersteld. Akkoord op 28 december 2026, op de gemergede versie (`d70512841`) |

**Unified impact.** Boeken komen alleen van Pleya Server
([DEC-128](../../DECISIONS.md#dec-128-e-books-worden-een-contentdomein-van-pleya-server-als-ps-14-en-ps-15)).
Plex, Jellyfin, Emby, de lokale map en Pleya Share leveren geen boeken en veranderen niet. Er komt
geen tweede boekenbron in de Unified-laag en geen boek in de Unified-catalogus. Leespositie is per
server en wordt niet samengevoegd. Een app die boeken niet kent hoort de bibliotheek te verbergen;
dat moet de meting bewijzen ([hoofdstuk 5](#5-wat-de-meting-b1-moet-aantonen)).

## Hoe dit te lezen

- **[code]**: zelf nagekeken in code op de commit hierboven. Bestand en symbool staan erbij.
- **[doc]**: gelezen in een document. Niet in code getoetst.
- **[voorstel]**: mijn eigen ontwerp of afleiding. Geen besluit.

Wat niet is gedaan: geen tests, geen builds, geen proef met een boekbestand, geen meting. Geen enkele
bibliotheek voor EPUB, PDF of archieven is uitgeprobeerd. Getallen bij grenzen zijn een voorstel; de
bouw (B3) legt ze vast met tests.

Vaktermen staan onder [Woorden](PLAN.md#woorden) in het plan.

## Verhouding tot het eerdere voorstel

Het bestaande voorstel is [contractvenster 3](../../pleya-server-contract-window-3.md) van 10 oktober
2026 **[doc]**. De pakketten B, C en D1 daaruit zijn vrijgegeven en gebouwd (DEC-152 **[doc]**). De
pakketten A, D2, E, F en G staan er nog als voorstel en zijn dicht.

Dit document is een **nieuwe versie van alleen A, D2, E, F en G**. Het staat ernaast en niet erin,
om twee redenen. Het oude document is deels geaccepteerd; herschrijven zou vervagen wat Michel toen
goedkeurde. En de bijlagen van dit plan staan in deze map. B, C en D1 blijven gelden zoals ze daar
staan. Het oude document verwijst hierheen.

Wat hier anders is dan in het oude voorstel, in het
[PS-14-voorstel](../../pleya-server-ps14-proposal.md), het
[P5-voorstel](../../pleya-server-p5-locator-proposal.md) en
[H](../../pleya-server-rebaseline/H-ebooks-gap.md) **[doc]**:

| # | Was | Wordt hier | Raakt | Wie beslist |
| --- | --- | --- | --- | --- |
| W1 | Een plat `Publication`, alleen EPUB | Werk, editie, bestand; `format` per bestand | Boek 4, pakket A | Michel (Boek 4) |
| W2 | `file.sha256` verplicht | `sha256` optioneel tot de volledige hash er is | PS-14 beslissing 2, P5 punt 2 | Michel ([hoofdstuk 7](#7-het-besluit-over-de-sterke-controlewaarde)) |
| W3 | Verdwenen bestand volgt de gewone opruiming | Een prullenbak met bewaartijd voor boeken | H.2 | Werkaanname van de regie (plan, Identiteit); de review toetst |
| W4 | Boeken in verzamelingen, favorieten en geschiedenis (H.5a) | Buiten dit venster | H.5a | Blijft zoals het plan zegt |

**De leespositie wijkt niet af van DEC-183.** Het plan en het onderzoek noemen "de nieuwste
tijdstempel wint". Michel besloot eerder anders: DEC-183 nam het P5-voorstel over, met `base_revision`
en een antwoord `200` met `applied: false`. Dat besluit blijft staan (keuze van de regie, 28 december
2026). Het patroon uit de opensourceprojecten is afgewogen en niet gekozen: toestellen hebben niet
dezelfde klok. Een toestel waarvan de klok achterloopt zou blijvend verliezen, en een toestel dat lang
weg was zou een nieuwere plek van een ander toestel kunnen overschrijven zonder dat iemand een
weigering ziet. Geen enkele beslisregel in het contract vertrouwt nu op de klok van een toestel
([4.5](#45-pakket-f-leespositie-en-verder-lezen)). Over de beslisregel is er dus geen vraag aan Michel. Drie kleine
aanvullingen op P5 zijn voorstel en gaan mee in het vensterbesluit (V3).

"Per editie" is ook geen afwijking: wat P5 een publicatie noemt is in dit model de editie (de tabel
`publications`, [2.2](#22-de-drie-lagen-voor-boeken)).

Zegt Michel nee op Boek 4, dan blijven twee wegen open. Het contract hieronder werkt ook met alleen
EPUB ([3.1](#31-alleen-epub-kan-zonder-het-contract-te-breken)). Wil hij ook het model niet, dan
geldt pakket A zoals het in het oude voorstel staat en vervalt hoofdstuk 2 hier.

## 1. Wat er nu is

| Wat | Stand | Bron |
| --- | --- | --- |
| Boeken in het contract | Niets. `openapi.yaml` noemt geen boek, geen `ebooks`, geen `reading` | **[code]** zoeken in het bestand |
| `LibraryKind` | `movies`, `shows`, met `x-unknown-safe: true` en de tekst dat een client een onbekende soort niet toont | **[code]** `openapi.yaml`, schema `LibraryKind` |
| Foutdomeinen | Tien: `auth`, `library`, `playback`, `session`, `settings`, `storage`, `server`, `job`, `memory`, `operation` | **[code]** `scripts/check_protocol.py`, `check_error_domains` |
| Boekentabellen | Geen. De laatste migratie is `0042` | **[code]** `pleya_server/internal/migrate/sql/` |
| De app en een onbekende soort | `fetchLibraries` laat een bibliotheek met een onbekende soort weg. Een test legt dat vast met een verzonnen soort | **[code]** `lib/services/pleya_server_client/parts/browse.dart`; `test/pleya_server/pleya_server_browse_test.dart` |
| Andere plekken in de app die `/libraries` lezen | Vier aanroepen, zonder dat filter: `missingLibraries`, het opzoeken op nummer in `parts/search.dart` (kiest alleen `movies` of `shows`), en twee in het beheer in `parts/admin.dart` (`nextLibraryScan`, `_putGrants`) | **[code]** |
| De jobslijst in de app | Het beheer leest `/jobs` en toont de soort van een job als tekst; de assistent leest dezelfde lijst. Een job kan een bibliotheek-id dragen, en de soort is vrije tekst, geen enum | **[code]** `listJobs` en `_job` in `parts/admin.dart`; `lib/assistant/assistant_tools_admin.dart`; schema `Job` in `openapi.yaml` |
| Pleya Web | Zit ingebed in de serverbinary, dus er is geen oudere webclient naast een nieuwere server | **[code]** `pleya_server/internal/web/web.go` (`go:embed`); de gevolgtrekking is **[doc]** PS-14 11.1 |
| Het meetinstrument | `scripts/ps14_kind_proxy.py` bestaat. Het voegt een `books`-bibliotheek toe aan `/libraries` en geeft voor haar items een lege pagina | bestand **[code]**; gedrag **[doc]** `docs/qa/2026-11-05-ps14-kind-proxy.md` |

## 2. Het model: werk, editie, bestand

Onder de voorwaarde van Boek 4.

### 2.1 Hoe films en series het nu doen

Dit is waar boeken op aansluiten. Alles **[code]**, in `pleya_server/`.

| Onderwerp | Hoe het nu werkt | Bestand en symbool |
| --- | --- | --- |
| Lagen | Item, versie, bestand: `media_items`, `media_versions`, `media_files` | `internal/migrate/sql/0002_catalog.sql` |
| Identiteit | Een eigen id per rij (UUIDv7). `grouping_key` hangt een nieuw bestand aan een bestaand item en is uitdrukkelijk geen identiteit | `internal/id/`; commentaar bij `media_items.grouping_key` in `0002_catalog.sql` |
| Laag 1 | Een stat per bestand: grootte, wijzigingstijd, bestandsnummer op schijf. Gelijk betekent niets te doen | `media_files.size_bytes`, `mtime_unix`, `inode`; `Scanner.judge` in `internal/scanner/scanner.go` |
| Laag 2, de gedeeltelijke hash | SHA-256 over de grootte, de eerste megabyte en de laatste megabyte. De staart telt alleen mee boven twee megabyte. Het commentaar zegt: een optimalisatie, nooit bewijs van gelijkheid | `scanner.Signature` en `ChunkSize` in `internal/scanner/signature.go`; kolom `scan_signature` |
| Verplaatst bestand | Op een root met betrouwbare bestandsnummers: herkend aan het nummer. Anders: aan grootte plus gedeeltelijke hash. Het bestand houdt zijn id | `Scanner.judge`; `FileIndex.BySignature` in `internal/catalog/store.go` |
| Volledige vingerafdruk | De kolom bestaat, is leeg, en wordt nergens berekend | `media_files.content_fingerprint`; `scanner.FingerprintUnavailable` |
| Volledige hash als achtergrondtaak | Bestaat voor downloads: een taak in de wachtrij rekent SHA-256 uit, en een bestand dat tijdens het lezen verandert geeft een fout | `downloads.DigestHandler` in `internal/downloads/digest.go`; `downloads.Sum`, `Fingerprint`, `Download.Matches` in `store.go` |
| Sterke controlewaarde bij levering | Bestaat voor downloads: `ETag` uit de SHA-256, deelantwoord alleen bij een gelijke `If-Range`, en bij elke aanvraag opnieuw de rechten | `handleDownloadFile` in `internal/api/handlers_downloads.go`; besluit DEC-160 **[doc]** |
| Zwakke controlewaarde bij afspelen | `If-Range` geeft daar altijd het hele bestand | `resolveRange` in `internal/api/handlers_stream.go`; besluit DEC-050 **[doc]** |
| Verdwenen bestand | Krijgt `missing_since`. Na een volledige ronde ruimt de scanner versies zonder aanwezig bestand op, en daarmee het item en zijn kijkstatus | `Store.MarkMissing`, `ClearMissing`, `PruneEmpty` in `internal/catalog/store_write.go` |
| Prullenbak | Wat als verdwenen is gemarkeerd en nog niet is opgeruimd. Legen op verzoek weigert als een root niet te lezen of leeg is | `TrashedItemCount`, `EmptyTrash`, `FileGone`, `ErrTrashRootUnavailable` in `internal/catalog/store_maintenance.go` |
| Vergrendelen | Zes bewerkbare velden. Een waarde uit de hand is de vergrendeling. De herkomst per veld wordt bewaard, zodat ontgrendelen terugvalt op een aantoonbare bron en anders de vergrendeling houdt | `editableMetadataFields`, `MetadataField`, `SetMetadataOverrides`, `DeleteMetadataOverride`, `ErrOverrideFallback` in `internal/catalog/store_metadata_overrides.go`; kolom `metadata_field_layers` in `0032_metadata_field_layers.sql` |
| Rechten | Per bibliotheek en gebruiker, met `view`, `download` en `manage`. Geen recht geeft `404`, nooit `403` | `MayAccess`, `VisibleLibraries` in `internal/catalog/permissions.go`; `authorizeLibraryFor` in `internal/api/authorize.go`; `authorizeDownload` in `handlers_downloads.go` |
| Intrekken tijdens een overdracht | Per blok van 64 KiB wordt het register geraadpleegd | `copyRange` en `streamBlockBytes` in `internal/api/handlers_stream.go` |

### 2.2 De drie lagen voor boeken

**[voorstel]** De grens uit DEC-128 blijft: de `media_*`-tabellen blijven voor film en serie, en er
komt geen tweede scanner. Boeken krijgen eigen tabellen op dezelfde wandeling.

| Laag | Wat het is | Tabel | Op de lijn |
| --- | --- | --- | --- |
| Werk | Het boek als titel: wat je in een lijst als een kaart ziet | `book_works` (nieuw) | `Book` |
| Editie | Een uitgave van dat werk: een taal, een uitgever, een jaar. Hier hangt de leespositie aan | `publications` (naam uit de masterlijst) | `BookEdition` |
| Bestand | Een bestand op schijf in een formaat | `publication_files` (naam uit de masterlijst) | `BookFile` |

De masterlijst noemt twee tabellen (S3.1 **[doc]**). Er komt er een bij. De twee bestaande namen
blijven, zodat de regels niet hernoemd hoeven. De voorgestelde tekst voor de masterlijst staat in
[hoofdstuk 10](#10-voorgestelde-wijzigingen-elders); ze is hier niet doorgevoerd.

**Velden op de lijn**

| Schema | Verplicht | Optioneel |
| --- | --- | --- |
| `Book` (werk) | `id`, `library_id`, `title`, `contributors` (geordend, mag leeg), `subjects` (mag leeg), `added_at`, `editions` (minstens een) | `sort_title`, `series`, `description` (platte tekst, opmaak eruit), `cover` |
| `BookContributor` | `name`, `role` | geen |
| `BookSeries` | `name` | `index` (decimaal getal), `label` (weergave, bijvoorbeeld een deel met een letter) |
| `BookEdition` | `id`, `files` (minstens een) | `title` (alleen als hij afwijkt van het werk), `language` (BCP 47), `publisher`, `published` (`YYYY`, `YYYY-MM` of `YYYY-MM-DD`), `identifiers` (lijst van `scheme` en `value`), `page_count`, `cover`, `reading_state` (pakket F) |
| `BookFile` | `id`, `format`, `media_type`, `size_bytes`, `protection` | `sha256` (64 hex-tekens; afwezig tot de volledige hash er is), `fixed_layout` (boolean), `manifest` (boolean, pakket E) |
| `BookCover` | `edition_id`, `media_type` | `width`, `height` |

Drie nieuwe enums, alle drie met `x-unknown-safe: true` en een eigen rij in hoofdstuk 3.2 van de
specificatie:

| Enum | Waarden in golf 1 | Bij een onbekende waarde |
| --- | --- | --- |
| `BookContributor.role` | `author`, `translator`, `illustrator`, `editor` | die persoon niet tonen (dezelfde regel als `PersonRole` in het oude voorstel **[doc]**) |
| `BookFile.format` | `epub`, `pdf`, `cbz` | dat bestand niet aanbieden; een editie zonder bekend bestand is niet leesbaar |
| `BookFile.protection` | `none`, `drm` | behandelen als niet te openen |

Niet op de lijn: het pad, de wijzigingstijd, het bestandsnummer en de gedeeltelijke hash. Die zijn
van de scanner.

### 2.3 Identiteit

**[voorstel]** Nooit het pad.

1. **Elke laag heeft een eigen id** van de server. Een client bewaart alleen die id's.
2. **Een bestand houdt zijn id** bij hernoemen en verplaatsen binnen dezelfde bibliotheek. De
   herkenning is die van `Scanner.judge`: eerst het pad met laag 1, dan het bestandsnummer op een
   root die dat mag, anders grootte plus gedeeltelijke hash.
3. **De gedeeltelijke hash voor een boek telt kop en staart vanaf een megabyte.** `scanner.Signature`
   leest de staart nu pas boven twee megabyte **[code]**. Voor film maakt dat niets uit. Voor een boek
   wel: de inhoudsopgave van een zip staat achteraan. Dat is een parameter op de bestaande functie,
   geen tweede functie, en de waarden van film en serie veranderen niet.
4. **De volledige hash (SHA-256 over het hele bestand) is de vingerafdruk** die DEC-183 en het
   PS-14-voorstel eisen. Hij loopt als taak in de bestaande wachtrij, zoals `downloads.DigestHandler`
   dat doet. Zie [hoofdstuk 7](#7-het-besluit-over-de-sterke-controlewaarde) voor wanneer.
5. **Herkenning blijft binnen een bibliotheek.** Een bestand dat naar een andere bibliotheek gaat is
   daar een nieuw bestand. Zo reist er niets mee over een rechtengrens. Het gevolg: de leespositie
   verhuist niet mee, en verdwijnt met de oude editie als de prullenbak leegt.
6. **Groeperen is geen identiteit** (dezelfde regel als DEC-040 **[doc]**), en blijft ook binnen een
   bibliotheek. Een werk hoort bij precies een bibliotheek, een editie bij precies een werk.
   - Een nieuw bestand komt bij een bestaande editie als het in dezelfde map staat met dezelfde naam
     en een andere extensie, of als het hetzelfde kenmerk draagt (bijvoorbeeld een ISBN) en ook de
     genormaliseerde titel overeenkomt. Een kenmerk alleen voegt niet samen: een fout kenmerk zou twee
     boeken een leespositie laten delen.
   - Een nieuwe editie komt bij een bestaand werk op genormaliseerde titel plus eerste maker. Zonder
     maker wordt nooit op titel samengevoegd; een strip zonder gegevens blijft een eigen werk.
   - Bij twijfel kiest de scanner voor los.
7. **Herstellen in golf 1.** Er is in dit venster geen bewerkroute ([2.5](#25-vergrendelen)). Een
   bijbestand naast het boek kan een groepering afdwingen of verbreken; dat is de herstelweg. Zonder
   bijbestand kan de gebruiker alleen de bestanden zelf aanpassen: de gegevens in het boek, of de
   map en de naam. De vorm van het bijbestand legt B3 vast.

**De kans op een verkeerde herkenning.** Het plan kiest lichter dan het onderzoek, en de review moet
dit toetsen (Onderzoek 2 **[doc]**).

- Twee verschillende bestanden geven dezelfde uitkomst als ze precies even groot zijn en dezelfde
  eerste en laatste megabyte hebben.
- EPUB en CBZ zijn zip. De staart bevat per onderdeel de naam, de grootte en een controlegetal. Een
  wijziging ergens in het bestand verandert dus bijna altijd de staart. "Bijna": het controlegetal
  is kort en niet bestand tegen opzet, en een inhoudsopgave groter dan een megabyte valt deels buiten
  de staart.
- Een PDF is geen zip. Een wijziging in het midden met gelijke grootte blijft dan onopgemerkt.
- De herkenning speelt alleen als een bestand verdwijnt en er een ander verschijnt met dezelfde
  grootte. Het gevolg van een fout is dat gegevens en leespositie van het ene boek aan het andere
  hangen. Rechten hangen er niet aan; die zijn per bibliotheek.
- Daarom deze regel: **matcht een nieuw bestand op grootte plus gedeeltelijke hash met een verdwenen
  bestand, dan rekent de scanner de volledige hash van het nieuwe bestand meteen uit.** Dat gebeurt
  zelden en kost een leesronde. Had het verdwenen bestand al een volledige hash, dan beslist die. Had
  het er nog geen, dan geldt de herkenning als voorlopig en staat dat in het logboek.
- **Een voorlopige herkenning neemt nooit een leespositie mee.** Een leespositie bestaat alleen bij
  een bestand met een volledige hash ([4.5](#45-pakket-f-leespositie-en-verder-lezen)). Een verdwenen
  bestand met een leespositie heeft dus altijd een hash, en die beslist.
- Wat overblijft raakt alleen gegevens die uit het boek zelf komen: twee verschillende bestanden met
  gelijke grootte en gelijke kop en staart, waarvan het eerste verdween voordat zijn volledige hash
  er was. De review adviseert daarover; de regie aanvaardt het restrisico of legt het voor.

### 2.4 De prullenbak

**[voorstel]** Dit wijkt af van film en serie, en dat is opzet.

- Film en serie: na een volledige ronde ruimt `PruneEmpty` op wat geen aanwezig bestand meer heeft,
  met kijkstatus en al **[code]**.
- Boeken: een verdwenen bestand krijgt `missing_since` en blijft staan. Is elk bestand van een
  editie verdwenen, dan staat de editie in de prullenbak. Ze verschijnt niet in lijsten, niet in
  zoeken en niet in "verder lezen". Haar gegevens, vergrendelingen en leesposities blijven.
- Komt het bestand terug volgens [2.3](#23-identiteit), dan is het hetzelfde bestand en staat alles
  er weer.
- Voor wie geen beheerder is gedraagt een editie in de prullenbak zich op elke route als niet
  bestaand (`404`): detail, cover, manifest, inhoud en schrijven van een leespositie.
- De prullenbak leegt na een bewaartijd (voorstel: 30 dagen, een serverinstelling, geen contract) of
  op verzoek via de bestaande beheerroute. Pas dan verdwijnen editie en leespositie.
- De bestaande veiligheid blijft: is een root niet te lezen of leeg terwijl de catalogus er bestanden
  kent, dan wordt er niets verwijderd (`ErrTrashRootUnavailable` **[code]**).
- De bewaartijd telt alleen rondes waarin de map van het bestand zelf leesbaar was. Een deelmap die
  niet gekoppeld is terwijl de root wel leest, laat de teller dus stilstaan.
- Verdwijnt in een ronde meer dan een instelbaar deel van een bibliotheek, dan leegt de prullenbak
  niet vanzelf en krijgt de beheerder een melding.
- Legen controleert per bestand opnieuw of het werkelijk weg is, zoals de bestaande route
  (`FileGone` **[code]**).
- De server wijzigt of verwijdert nooit een boekbestand bij het inlezen.

### 2.5 Vergrendelen

**[voorstel]** Het ontwerp volgt film en serie: een waarde uit de hand is de vergrendeling, per
veld, met de herkomst per veld erbij. De rangorde bij vullen, van hoog naar laag: een waarde uit de
hand, een bijbestand naast het boek, gegevens in het boek, map en bestandsnaam **[doc]** onderzoek.

**Dit venster bevat geen bewerkroute voor boeken.** Het plan noemt er geen in B3 tot en met B8. Een
kolom voor vergrendelingen zonder iets dat haar schrijft is onderlaag vooruit bouwen, en dat mag niet
(DEC-128 punt 8 **[doc]**). De kolom en de route komen dus samen, in een eigen venster, naar het
voorbeeld van de bestaande vlag `metadata_overrides` **[code]** `openapi.yaml`. Wat golf 1 wel nodig
heeft is de rangorde tussen gegevens in het boek en de bestandsnaam; die zit in de scanner.

Of bewerken in golf 1 hoort, is een open vraag ([hoofdstuk 8](#8-open-vragen-en-wie-ze-beantwoordt)).

## 3. Formaten

| Golf | Formaten | Stand |
| --- | --- | --- |
| 1 | EPUB, PDF, CBZ | **Werkaanname** onder voorbehoud van Michels bevestiging op Boek 4 |
| 1, alleen herkennen | EPUB met vaste opmaak: `fixed_layout: true`. Goed tonen is golf 2 | werkaanname |
| 2 | CBR, vaste opmaak goed tonen, MOBI en AZW3 via omzetten | eigen besluit |
| Nooit | KFX, AAX, ontsleutelen | plan en DEC-149 **[doc]** |

De scanner herkent op inhoud en niet alleen op extensie **[doc]** onderzoek. Een zip met het kenmerk
van een EPUB is een boek. Een zip met alleen afbeeldingen is een strip. De bibliotheeksoort bepaalt
welke soorten de wandeling aanneemt; in een filmbibliotheek blijft een boek liggen **[doc]** PS-14
hoofdstuk 7.

### 3.1 Alleen EPUB kan zonder het contract te breken

**[voorstel]** Zegt Michel "Boek 4 alleen EPUB", dan verandert er op de lijn niets:

- `BookFile.format` blijft dezelfde enum; de server stuurt alleen `epub`.
- PDF en CBZ worden door de wandeling niet aangenomen. Ze blijven liggen, zoals een boek in een
  filmbibliotheek.
- Komen PDF en CBZ later, dan is dat een nieuwe waarde op een enum die unknown-safe is (regel 6), of
  een waarde die er al staat. Geen nieuw venster voor de vorm, wel voor de vrijgave.
- Geen route, geen schema en geen vlag hangt aan het aantal formaten. Er is bewust geen vlag per
  formaat: het formaat staat op het bestand.
- De positie voor PDF en CBZ past in dezelfde Locator ([4.5](#45-pakket-f-leespositie-en-verder-lezen)).

### 3.2 Een beveiligd boek

**[voorstel]** Herkennen, melden, niet openen. De server ontsleutelt nooit en haalt nooit een
beveiliging weg (DEC-149 **[doc]**).

Hoe de server het herkent, bij de analyse, zonder iets te ontsleutelen:

| Formaat | Kenmerk |
| --- | --- |
| EPUB | Een versleutelingsbestand in het boek dat meer versleutelt dan lettertypen, of een rechten- of licentiebestand van een bekend beveiligingsstelsel. Alleen verhulde lettertypen is geen beveiliging |
| PDF | Het document is versleuteld en opent niet met een leeg wachtwoord |
| CBZ | Een onderdeel van de zip draagt de versleutelvlag |

Wat de client krijgt:

- Het bestand staat in de lijst, met `protection: drm`. Zo begrijpt de gebruiker waarom het boek er
  is en niet opent. Gegevens die onversleuteld in het boek staan worden gewoon getoond.
- `manifest` is `false`. De manifestroute en de inhoudsroute geven `409` `library.file_protected`,
  niet te herhalen.
- De client toont geen leesactie, wel een melding. Voorstel voor de tekst: "Dit boek is beveiligd.
  Pleya kan het niet openen." De definitieve tekst en het ontwerp horen bij stap 10.9 van de
  [herijking](BOEKEN-HERIJKING.md#b10-de-lezer).
- De bestandsroute levert de bytes ongewijzigd aan wie het downloadrecht heeft. Het is het eigen
  bestand van de gebruiker en er wordt niets aan veranderd. **Niet juridisch getoetst**; de vraag
  gaat mee naar de jurist ([hoofdstuk 8](#8-open-vragen-en-wie-ze-beantwoordt)).
- Een oudere client die `protection` niet kent bestaat niet: het veld komt in hetzelfde pakket als
  het schema.

## 4. Eindpunten en schema's, per pakket

Alles hieronder is **[voorstel]** en **additief**. De toets is de zes regels uit
[hoofdstuk 3 van de specificatie](../../pleya-protocol-v1.md#3-versionering-en-compatibiliteit)
**[doc]**: (1) een nieuw optioneel antwoordveld mag, (2) niets hernoemen of weghalen, (3) geen
betekenis wijzigen, (4) geen nieuw verplicht aanvraagveld, (5) een aanvraagbody is gesloten en een
nieuw bodyveld komt pas na een vlag, (6) een enum groeit alleen waar hij unknown-safe is.

De letters zijn die van het oude voorstel. Elk pakket landt los, met eigen fixtures en eigen tests,
in dezelfde commit als de handler die het antwoord levert **[doc]** oude voorstel hoofdstuk 8.

| Pakket | Bundel | Vlag | Hangt af van |
| --- | --- | --- | --- |
| A, catalogus | B3 | `ebooks` | de meting, het venster, het besluit uit hoofdstuk 7 |
| D2, zoeken | B4 | `ebooks_search` | A |
| E, manifest per boek | B7 | `ebooks_manifest` | A, de lezerproef B2p |
| F, leespositie | B7 | `reading_state` | A; de vorm ligt vast in DEC-183 |
| G, toestelnaam | B7 | geen: een optioneel antwoordveld | het venster voor deze pakketten |

Het plan vraagt voor B7 "het venster voor deze pakketten, geopend door Michel". Of dat een besluit
is met A of een tweede, is aan hem. Dit document beschrijft ze samen en laat ze los landen.

### 4.1 De capability-vlag

- `capabilities.ebooks`: boolean, ontbreekt of `false` op elke server van voor dit venster. Waar
  zodra de software boeken kent, ook als er nog geen boekenbibliotheek is. Zo weet een client of hij
  `kind: books` mag sturen bij het maken van een bibliotheek **[doc]** oude voorstel hoofdstuk 1.
- Of er een bestemming Boeken verschijnt, beslist de client op: de vlag is waar, en er is minstens
  een zichtbare bibliotheek van de soort `books`.
- `capabilities` is leidend boven `feature_level` **[doc]** specificatie 3.1. `feature_level` blijft 1.

### 4.2 Pakket A: lijst, detail, cover en bestand

| # | Wijziging | Vorm |
| --- | --- | --- |
| A1 | `LibraryKind` krijgt `books` | De enum is unknown-safe **[code]**. Ook in de aanvraag om een bibliotheek te maken of te wijzigen; een client stuurt de waarde pas bij `ebooks` |
| A2 | `capabilities.ebooks` | Zie 4.1 |
| A3 | `GET /ebooks` | Werken. `library_id` (optioneel; zonder: alle zichtbare boekenbibliotheken), `sort` (gesloten aanvraagenum: titel, toegevoegd, eerste maker, elk in twee richtingen), `limit`, `cursor`. Antwoord `BookPage`, in de vorm van de bestaande pagina's |
| A4 | `GET /ebooks/{book_id}` | `Book` met al zijn edities en bestanden |
| A5 | `GET /ebooks/editions/{edition_id}/cover` | `width` optioneel. Wat de maat betreft dezelfde belofte als de bestaande artworkroute: de dichtstbijzijnde beschikbare maat, zonder `width` het origineel. De regels voor bewaren zijn eigen: zie [6.4](#64-afscherming-van-boekinhoud-in-de-weblezer). `404` zonder cover |
| A6 | `GET /ebooks/files/{file_id}` | De bytes, als bijlage. De naam van de bijlage maakt de server uit titel en formaat, ontdaan van tekens die een kopregel kunnen breken; de naam op schijf gaat niet over de lijn. Bereikverzoeken: zie hieronder |
| A7 | Beschrijving bij `Library.item_count` | Voor `books`: het aantal werken. De betekenis blijft "het aantal eenheden dat de bibliotheek toont" **[doc]** PS-14 beslissing 3 |
| A8 | `library.wrong_kind` (`400`) | Op de itemroute voor een boekenbibliotheek en op `/ebooks?library_id=` voor een andere soort. Zichtbaarheid gaat voor: buiten zicht is altijd eerst `404` |
| A9 | Schema's uit [2.2](#22-de-drie-lagen-voor-boeken) | |
| A10 | Regels in de autorisatiematrix | Klasse ingelogd; A3 tot A5 met `view` op de bibliotheek, A6 met `download` |
| A11 | Bestaande routes met een bibliotheek-id | Zie "Bestaande routes" hieronder |

**Bereikverzoeken op A6.** De route volgt `handleDownloadFile` **[code]**, niet de afspeelroute:

- Met een bekende `sha256`: een sterke `ETag` uit die waarde, `Accept-Ranges: bytes`, een
  deelantwoord (`206`) op een enkel bereik, en bij `If-Range` alleen als die exact gelijk is. Meer
  bereiken in een aanvraag geven het hele bestand, zoals `resolveRange` nu doet **[code]**.
- Zonder `sha256`: geen `ETag` en geen `Accept-Ranges`. Elke aanvraag krijgt het hele bestand vanaf
  byte 0. Dat is de terugval die PS-14 beslissing 2 al noemt **[doc]**, geen fout.
- Een bereik buiten het bestand geeft `416` met de bestaande code.
- Verandert het bestand tussen de hash en de levering (grootte of wijzigingstijd), dan levert de
  route geen sterke waarde meer en begint de overdracht opnieuw. De waarde wordt opnieuw berekend.
  Dit is bewust anders dan de bestaande downloadroute, die dan weigert
  (`library.download_changed` **[code]**): daar hoort de hash bij een aangevraagde download, hier
  bij een bestand dat gewoon leesbaar moet blijven.
- De rechten worden bij elke aanvraag opnieuw getoetst, en een ingetrokken sessie stopt een lopende
  overdracht per blok, zoals `copyRange` **[code]**.

**Bestaande routes (A11).** **[voorstel]** De soort `books` raakt meer dan de itemroute.

1. Voor elke bestaande route die een bibliotheek-id aanneemt, staat in het contract wat ze doet voor
   de soort `books`: ze werkt, of ze geeft `library.wrong_kind`. Dat geldt voor de itemroute, de
   facetten, de dekking van gegevens, gegevens verversen, overnemen, scannen, de prullenbak legen,
   een hub met een bibliotheek-id, de scanlijst met een bibliotheek-id, wijzigen en verwijderen.
   Voorstel: scannen, de prullenbak legen, de scanlijst, wijzigen en verwijderen werken; de rest
   geeft `library.wrong_kind`. B3 legt het per route vast met een test.
2. Een bibliotheek wisselt alleen van soort als ze voor beide domeinen leeg is: geen film of serie,
   en ook geen werk, editie of bestand, ook niet in de prullenbak. Dit is PS-14 beslissing 4
   **[doc]**: de leegtecontrole kijkt naar alle inhoud. Anders weigert de wissel in zijn geheel, met
   de bestaande code voor een niet-lege bibliotheek.
3. Verwijderen van een boekenbibliotheek verwijdert werken, edities, bestanden en leesposities in de
   database en raakt geen bestand op schijf.
4. De soort `books` in de serverconfiguratie wordt alleen aangenomen door software die de vlag
   `ebooks` zet. De toegestane soorten in de database en in de configuratie worden in dezelfde
   migratie en commit verruimd.
5. Terug naar een oudere serverversie met een boekenbibliotheek in de database is niet beschreven.
   B3 legt vast wat dan gebeurt; terugzetten gaat hier met een back-up **[doc]**
   `pleya_server/CLAUDE.md`.
6. Jobs voor boeken (analyse, volledige hash) verschijnen in de bestaande jobslijst. De soort van een
   job is vrije tekst **[code]**, dus dat mag. Meldingen over nieuwe inhoud gaan in dit venster niet
   over boeken.

**Waarom een oudere app er niet door breekt.** Een oudere app krijgt op twee plekken iets nieuws te
zien in een antwoord dat hij al leest: in de lijst van bibliotheken (A1), en in de jobslijst van het
beheer, waar jobs voor een boekenbibliotheek en nieuwe soorten jobs staan. De rest van pakket A zijn
nieuwe routes die hij nooit aanroept. `Item.kind` krijgt uitdrukkelijk **geen** `book`: zoeken, hubs,
kijklijst, geschiedenis en verzamelingen bevatten dus nooit een boek, en een oudere app komt er daar
ook geen tegen. Dat de app de bibliotheek werkelijk verbergt, en wat het beheer toont, moet de meting
bewijzen.

**Waarom een oudere server er niet door breekt.** Een nieuwere app leest `capabilities.ebooks`. Op
een oudere server ontbreekt de vlag. De app toont dan geen Boeken, roept `/ebooks` niet aan en stuurt
nooit `kind: books`. Roept iets het toch aan, dan is het antwoord `404`.

**Wat een client zonder de vlag ziet.** Niets van boeken.

### 4.3 Pakket D2: zoeken

| # | Wijziging | Vorm |
| --- | --- | --- |
| D2.1 | Parameters op `GET /ebooks` | `q` (titel, maker, reeks), `contributor`, `subject`, `series`, `format` (herhaalbaar). Alle optioneel; zonder: het gedrag van A |
| D2.2 | `GET /ebooks/contributors`, `GET /ebooks/series` | Naam en aantal, gepagineerd, met `q` |
| D2.3 | `capabilities.ebooks_search` | Belooft D2.1 en D2.2 |
| D2.4 | Cursor | Een cursor hoort bij een sortering en een filterset. Een cursor uit een andere combinatie geeft de bestaande code `library.cursor_invalid` **[doc]** oude voorstel D1.7 |

- **Oudere app:** roept de routes niet aan.
- **Oudere server, of een server met alleen A:** de vlag ontbreekt. Een server negeert een onbekende
  parameter stil **[doc]** oude voorstel 4.3. Daarom stuurt een client de parameters alleen bij de
  vlag. Zonder vlag toont hij geen zoekveld voor boeken; hij filtert niet zelf over een lijst die in
  pagina's komt.
- De bestaande route `/search` verandert niet en geeft geen boeken.
- De zoekterm komt niet in het logboek ([6.6](#66-wat-er-gelogd-wordt)).

### 4.4 Pakket E: manifest per boek

| # | Wijziging | Vorm |
| --- | --- | --- |
| E1 | `GET /ebooks/files/{file_id}/publication/manifest.json` | Een Readium Web Publication Manifest: gegevens, leesvolgorde, onderdelen, inhoudsopgave, en een paginalijst als het boek die heeft. Verwijzingen zijn relatief en wijzen naar de map van het manifest **[doc]** oude voorstel 5.1 |
| E2 | `GET /ebooks/files/{file_id}/publication/{path}` | Een onderdeel uit het boek, in de map van het manifest. Het pad is het pad in het boek, zonder voorvoegsel. Het mediatype komt uit een vaste lijst, niet uit wat het boek beweert. Een pad buiten het boek geeft `404`. Een bereik alleen onder de voorwaarde uit [6.5](#65-bereikverzoeken-en-limieten) |
| E3 | `BookFile.manifest` | Optionele boolean. De client vraagt het manifest alleen als het veld `true` is |
| E4 | `library.file_protected` (`409`) | Zie [3.2](#32-een-beveiligd-boek) |
| E5 | `capabilities.ebooks_manifest` | Belooft E1 tot E4 |
| E6 | Regels in de autorisatiematrix | `view` op de bibliotheek. Lezen loopt hierlangs. Wat `view` daarmee feitelijk geeft: zie [6.1](#61-rechten), punt 5 |

- De regel van P5 punt 1 blijft heel **[doc]**: het manifest staat in de map van de onderdelen, dus
  de verwijzing in het manifest, de `href` in een leespositie en het pad in het boek zijn dezelfde
  tekst. Er komt geen voorvoegsel in een `href`. Reden: een lezer die het bestand zelf opent en een
  lezer die via het manifest leest moeten dezelfde `href` schrijven, anders reist de plek niet
  tussen toestellen.
- Een onderdeel dat in de wortel van het boek dezelfde naam heeft als het manifest is niet
  adresseerbaar. Het manifest laat het weg en dat staat in het logboek. De afscherming van
  onderdelen hangt niet aan het adres maar aan het antwoord zelf
  ([6.4](#64-afscherming-van-boekinhoud-in-de-weblezer), punt 7).
- Voor een PDF is het manifest een enkel onderdeel: het document zelf. Voor een CBZ zijn de
  onderdelen de pagina's, op natuurlijke volgorde van de naam.

- Alleen EPUB: de server zet `manifest` op `true` voor EPUB en nergens anders. De vorm blijft gelijk.
- **Oudere app en oudere server:** nieuwe routes achter een eigen vlag. Niemand roept ze aan zonder.
- **Zonder de vlag:** de client biedt geen leesactie. Downloaden via A6 blijft.
- **Blokkade.** Hoe de weblezer inlogt en hoe boekinhoud afgeschermd wordt getoond, beantwoordt de
  lezerproef. De eisen staan in [6.4](#64-afscherming-van-boekinhoud-in-de-weblezer). De vorm van E2
  (kopregels, en of er iets in het pad bij komt) ligt pas vast na die proef. Vraagt de uitkomst iets
  dat niet alleen toevoegt, dan gaat het naar Michel **[doc]** plan, rij B2p.

### 4.5 Pakket F: leespositie en verder lezen

**De vorm ligt vast.** DEC-183 nam het [P5-voorstel](../../pleya-server-p5-locator-proposal.md) over
**[doc]**. Dit pakket volgt het: de vorm van de positie, de beslisregel, het antwoord en de
statuscode. Hieronder staat alleen wat het model van werk, editie en bestand eraan toevoegt.

**De positie.** Een Readium Locator als JSON, letterlijk, per gebruiker en editie. `href`, `type` en
`locations` verplicht, `title` optioneel, `locations.progression` en `locations.totalProgression`
verplicht tussen 0 en 1, `locations` als enige open object, het geheel hooguit 4 KiB. `text` hoort er
niet bij: het draagt tekst uit het boek en is voor bladwijzers (PS-16). De server valideert de vorm
en bewaart de rest ongewijzigd.

Per formaat, in dezelfde vorm:

| Formaat | `href` | Exacte plek |
| --- | --- | --- |
| EPUB | Het pad van het hoofdstuk in het boek | `progression` binnen het hoofdstuk, eventueel verfijnd |
| PDF | Het document | `locations.position` is het paginanummer |
| CBZ | Het pad van de pagina in het boek | `locations.position` is het volgnummer |

| # | Wijziging | Vorm |
| --- | --- | --- |
| F1 | Schema's | `ReadingLocator`, `ReadingLocations`, `ReadingStateWrite` (gesloten), `ReadingState`, `ReadingStateWriteResult`, `ReadingStatePage`, zoals in het oude voorstel 5.3 **[doc]** |
| F2 | `POST /reading-state` | Body: `edition_id` (wat P5 `publication_id` noemt), `locator`, `publication_digest` (de SHA-256 van het bestand dat de lezer open heeft), optioneel `finished`, `base_revision` en `recorded_at`. Antwoord `200` met `applied` en de actuele staat |
| F3 | `GET /reading-state` | `in_progress`, `limit`, `cursor`. Alleen eigen staten, alleen op edities die nu zichtbaar zijn, nieuwste eerst. Dit is "verder lezen". Elk item draagt `book_id` en `edition_id` |
| F4 | `BookEdition.reading_state` | Optioneel; afwezig zonder staat |
| F5 | `state` op `GET /ebooks` | Gesloten aanvraagenum: niet uitgelezen (dus ook begonnen), bezig, uitgelezen |
| F6 | Het elfde foutdomein `reading`, met een code: `reading.locator_invalid` (`400`) | Het domein gaat in in de commit die de code stuurt **[doc]** oude voorstel 6.2 |
| F7 | `capabilities.reading_state` | Belooft F1 tot F6 |

**De beslisregel is die van P5** **[doc]**, punt 6 en 7, met drie aanvullingen hieronder:

1. Rechten gaan voor alles. Een editie die niet bestaat, in de prullenbak staat of buiten zicht ligt
   geeft dezelfde `404`, zonder onderscheid.
2. Een ongeldige vorm geeft `400` `reading.locator_invalid`, met het veld en een korte reden.
3. De server beslist op `base_revision`. Gelijk aan de actuele `revision`: toegepast. Anders: niet
   toegepast, en het antwoord is `200` met `applied: false` en de actuele staat. Zonder
   `base_revision` wint de laatste schrijving. De eerste schrijving en de uitzondering voor `finished`
   staan in P5.
4. Een `publication_digest` die bij geen aanwezig bestand van de editie hoort: niet toegepast, `200`
   met `applied: false`, zonder foutcode. Het bestand is vervangen. P5 ging uit van een bestand per
   publicatie. Met meer bestanden per editie is het voorstel: de digest moet die van een van haar
   aanwezige bestanden zijn (aanvulling 3 hieronder).

**Drie aanvullingen. [voorstel]** Ze staan niet in P5 en zijn dus niet door DEC-183 gedekt. Ze gaan
mee in het vensterbesluit voor pakket F (V3). Zegt Michel nee, dan geldt P5 letterlijk.

- **Een herhaalde, gelijke schrijving is geen conflict.** Is de aanvraag gelijk aan de bewaarde staat
  (dezelfde digest, dezelfde locator, dezelfde `finished`), dan is het antwoord `applied: true` met
  die staat, zonder `revision` te verhogen. Zo geeft een aanvraag waarvan het antwoord verloren ging
  bij herhalen geen conflict over de eigen, al bewaarde plek.
- **`recorded_at` is een hulpgegeven voor weergave.** Optioneel: de tijd van het toestel waarop de
  plek is bereikt. De server bewaart het en geeft het terug, voor "laatst gelezen op" en voor de
  keuze die de client de lezer voorlegt bij een nieuwere plek van een ander toestel. **De server
  beslist er nooit op.**
- **De digest mag die van een van meer bestanden zijn.** Regel 4 hierboven: de digest hoort bij een
  aanwezig bestand van de editie, niet bij het ene bestand van een publicatie.

Geen aanvulling, wel een gevolg van P5: zonder vingerafdruk geen positie. Heeft het bestand nog geen
`sha256` ([hoofdstuk 7](#7-het-besluit-over-de-sterke-controlewaarde)), dan heeft de client geen
digest om te sturen en schrijft hij niet. De lezer mag openen en zegt dat de plek nog niet wordt
bewaard. Een aanvraag zonder digest is een ongeldige vorm (regel 2). Er komt geen nieuwe code bij.

`ReadingState` draagt wat P5 noemt, met `edition_id` en `book_id` in plaats van `publication_id`, en
optioneel `recorded_at` en `device_name`.

**Waarom niet de nieuwste tijdstempel.** Het onderzoek vond dat patroon bij andere projecten
**[doc]**. Het is afgewogen en niet gekozen:

- Michel besloot al anders (DEC-183), en dat besluit blijft staan.
- Toestellen hebben niet dezelfde klok. Een toestel dat achterloopt verliest blijvend. Een toestel
  dat lang zonder verbinding las kan bij terugkomst een nieuwere plek van een ander toestel
  overschrijven, en dat andere toestel springt dan terug zonder dat iemand een weigering zag.
- Het contract beslist nergens op de klok van een toestel. Kijkstatus doet het op `base_revision`
  **[code]** `Event.BaseRevision` en `Decide` in `pleya_server/internal/watch/watch.go`; lijsten en
  het geheugen van de assistent ook **[doc]** specificatie, fouttabel.

De beslissing staat als pure functie, zoals `Decide` bij kijkstatus, zodat ze te testen is zonder
aanvragen na te spelen.

**Herstellen bij openen**, uit P5 **[doc]**: is de bewaarde digest gelijk aan het bestand dat de
lezer opent, dan `href` plus `progression`. Is hij anders (een vervangen bestand, of een ander bestand
van dezelfde editie), dan alleen `totalProgression`, met een melding. Nooit stil naar het begin.
"Uitgelezen" blijft staan. Krijgt de client `applied: false`, dan springt hij niet stil; hij legt de
lezer beide plekken voor. Het onderzoek noemt ook herstel op de tekst eromheen; dat vraagt `text` en
valt buiten dit venster.

- **Oudere app:** roept de routes niet aan. F4 is een optioneel veld in een schema dat hij niet kent.
- **Oudere server:** de vlag ontbreekt. De client schrijft niet en toont geen voortgang.
- **Zonder de vlag:** geen rij verder lezen, geen voortgangsbalk, geen keuze gelezen of ongelezen.
  De lezer mag openen, maar zegt dat de plek niet wordt bewaard.

### 4.6 Pakket G: toestelnaam

| # | Wijziging | Vorm |
| --- | --- | --- |
| G1 | `ReadingState.device_name` | Optioneel. De naam van de sessie die de laatste positie schreef. Hoort bij F |
| G2 | `UserState.last_played` | Optioneel `{at, device_name?}` op een bestaand schema, voor film en serie **[doc]** oude voorstel G1, masterlijst S6.4 |

- De naam is `sessions.device_name` **[code]** `0007_users_sessions.sql`. Een ingetrokken sessie
  levert geen naam meer **[doc]** P5 punt 8.
- De naam gaat alleen naar de gebruiker zelf. Hij staat nooit in een antwoord over de staat van een
  ander, zoals gedeelde activiteit of een beheeroverzicht. Een servertest bewijst dat. Of bestaande
  antwoorden over anderen `UserState` hergebruiken is niet nagelopen
  ([hoofdstuk 8](#8-open-vragen-en-wie-ze-beantwoordt)).
- **Oudere app:** G2 is een nieuw optioneel veld in een antwoord dat hij al leest (regel 1). Hij
  negeert het. **Oudere server:** het veld ontbreekt; de client toont geen toestelnaam.

### 4.7 De zes regels per wijziging

| Wijziging | 1 | 2 | 3 | 4 | 5 | 6 | Oordeel |
| --- | --- | --- | --- | --- | --- | --- | --- |
| A1 `books` | n.v.t. | ja | ja | n.v.t. | de server neemt meer aan; de client stuurt het pas bij de vlag | unknown-safe | mag, na de meting |
| A2, D2.3, E5, F7 vlaggen | ja | ja | ja | n.v.t. | n.v.t. | geen enum | mag |
| A3 tot A6 | nieuwe routes | ja | ja | geen bestaande aanvraag | alleen `GET` | `sort` is een aanvraagenum | mag |
| A7 `item_count` | n.v.t. | ja | andere telling voor een soort die geen oudere client ziet; betekenis gelijk | n.v.t. | n.v.t. | n.v.t. | mag |
| A8, E4 foutcodes in `library` | n.v.t. | ja | vervangt stil gedrag op een nieuwe soort | n.v.t. | n.v.t. | bestaand domein | mag |
| A11 bestaande routes voor `books` | n.v.t. | ja | de betekenis voor `movies` en `shows` blijft; voor de nieuwe soort wordt ze voor het eerst vastgelegd | n.v.t. | n.v.t. | n.v.t. | mag; per route een test in B3 |
| A9 enums `role`, `format`, `protection` | nieuw | ja | ja | n.v.t. | n.v.t. | alle drie unknown-safe, met een rij in 3.2 | mag |
| D2.1 parameters | n.v.t. | ja | ja | optioneel | achter de vlag | `format` in de aanvraag gesloten | mag |
| D2.2, E1, E2 | nieuwe routes | ja | ja | n.v.t. | alleen `GET` | geen | mag; E na de lezerproef |
| E3, F4, G1, G2 velden | ja | ja | ja | n.v.t. | n.v.t. | geen | mag |
| F2 schrijven | nieuwe route | ja | ja | nieuwe body | gesloten; pas bij de vlag | geen | mag; vorm uit DEC-183 |
| F5 `state` | n.v.t. | ja | ja | optioneel | achter de vlag | gesloten aanvraagenum | mag |
| F6 domein `reading` | n.v.t. | ja | verruimt het patroon | n.v.t. | n.v.t. | patroon | mag; hetzelfde bewijs als bij eerdere domeinen **[doc]** |
| Afgewezen: `Item.kind` krijgt `book` | | | | | | zou mogen | afgewezen: dan komt een boek in zoeken en hubs van elke client |
| Afgewezen: een vlag per formaat | | | | | | | afgewezen: het formaat staat op het bestand |

## 5. Wat de meting (B1) moet aantonen

Dit is de poort uit DEC-128 punt 7 **[doc]**. Een lezing van de code telt daar uitdrukkelijk niet als
bewijs, in welke richting ze ook uitvalt.

**De ene bewering die de meting moet dragen.** Een uitgeleverde build die boeken niet kent, verbonden
met een server waarvan de bibliothekenlijst een bibliotheek van de soort `books` bevat, gedraagt zich
op elk scherm precies zoals tegen dezelfde server zonder die bibliotheek.

Een oudere client krijgt op twee plekken iets nieuws te zien in een antwoord dat hij al leest: de
lijst van bibliotheken, en de jobslijst van het beheer. Al het andere zijn nieuwe routes, nieuwe
velden die hij negeert, of vlaggen die hij niet kent.

**Op welke toestellen.** Een echte iPhone, een echte Apple TV en een echte Mac, met de build die op
dat moment is uitgeleverd. Het buildnummer staat in het verslag. De voormeting op nagebootste
toestellen bereidt voor en sluit de poort niet **[doc]** plan, rij B1.

**Tegen wat.** De testserver, nooit de echte server, via het meetinstrument dat de soort toevoegt
**[doc]** plan en het verslag van 5 november.

**Wat er per toestel te zien moet zijn.** De eerste vier punten komen uit PS-14 11.2 **[doc]**. De
volgende acht volgen uit de codepaden in [hoofdstuk 1](#1-wat-er-nu-is) **[code]** en uit de review.

| # | Meetpunt | Geslaagd als |
| --- | --- | --- |
| M1 | Het bibliothekenoverzicht en de navigatie | De boekenbibliotheek staat er niet: geen tegel, geen rij, geen lege plek |
| M2 | Openen | Er is niets om te openen. Geen lege lijst, geen foutmelding, geen crash |
| M3 | Zoeken, Home en de rijen | Geen resultaat, geen rij en geen melding die naar de bibliotheek wijst |
| M4 | Na afsluiten en opnieuw starten | Hetzelfde beeld. Er komt niets terug uit de bewaarde gegevens |
| M5 | Instellingen waar bibliotheken in een lijst staan, zoals verbergen per profiel | De bibliotheek staat er niet tussen |
| M6 | Het beheer in de app, als eigenaar: rechten van een gebruiker en geplande scans | Noteren wat het scherm toont, en wat "alle bibliotheken" doet. Dit pad leest de lijst zonder het filter. De uitkomst wordt beoordeeld, niet vooraf goedgekeurd |
| M7 | Geen melding dat een bibliotheek ontbreekt of veranderd is | Geen |
| M8 | Op de Apple TV: de rij op het beginscherm van het toestel | Niets van de bibliotheek |
| M9 | De jobslijst in het beheer en de assistent, als eigenaar | Noteren wat er staat. Het instrument voegt geen jobs toe; dit meetpunt geeft daarom alleen de nulstand en wordt hard in B3 (zie hieronder) |
| M10 | Zoeken over alle servers, en een titel openen vanuit Ontdekken | Geen resultaat en geen fout die naar de bibliotheek wijst |
| M11 | Het scherm met downloads en synchronisatieregels, en het filter voor trackers | De bibliotheek staat er niet tussen |
| M12 | Starten zonder verbinding | Hetzelfde beeld als M4 |

Per toestel en per meetpunt: goed of fout, met een schermbeeld.

**Wat de meting niet aantoont, en waar dat bewijs dan vandaan komt.**

- Dat de echte server geen boek in zoeken, hubs en lijsten zet. Dat zijn servertests in B3.
- Dat een oudere app goed omgaat met de nieuwe fout op de itemroute. Volgens de codelezing roept hij
  die route voor deze bibliotheek nooit aan. Het instrument geeft daar nu een lege pagina. Een tweede
  doorloop met de fout in plaats van de lege pagina maakt dat hard; dat vraagt een kleine aanpassing
  van het instrument en hoort bij de voorbereiding in de Mac-sessie.
- Wat de echte server in de jobslijst, in meldingen en in rechtenlijsten zet. Het instrument
  verandert alleen de lijst van bibliotheken. Dat bewijzen servertests in B3, en een proef op de
  testserver met een uitgeleverde build voor de uitrol: wat toont het beheer bij een boekjob, en wat
  doen annuleren en herhalen.
- Iets over de pakketten D2, E, F en G. Daar ziet een oudere client niets van.
- Iets over beveiliging.
- Iets over Pleya Web. Die reist mee met de server **[doc]**.

**Bij een fout.** De poort blijft dicht. Het gevonden gedrag wordt eerst in de app opgelost, en de
meting gaat opnieuw op de build met het herstel. Een reviewer of bouwer sluit deze poort niet
**[doc]** plan.

**Niet nagekeken:** welke oudere builds nog in omloop zijn en hoe lang. Er is geen publieke release
**[doc]** plan; hoe dat doorwerkt op de vraag welke builds gemeten moeten worden, is een vraag voor
de regie.

## 6. Beveiliging: eisen

Dit zijn eisen aan wat gebouwd wordt. Ze beschrijven geen gedrag van de huidige software; er bestaat
nog geen boekencode. Elke eis krijgt in B3 of B7 een test en een negatieve controle met een
zelfgemaakt kwaadaardig bestand. B3 en B7 krijgen een eigen aanvalsgerichte review van de exacte
diff **[doc]** plan, harde grens 3.

### 6.1 Rechten

1. Elke route toetst het recht op de bibliotheek van het werk, bij elke aanvraag opnieuw, met de
   bestaande functies. Geen eigen toegangslaag (DEC-149 **[doc]**).
2. Buiten zicht is `404`, nooit `403`, en nooit een antwoord dat verraadt dat iets bestaat of van
   welke soort het is.
3. Lijsten over meer bibliotheken (`/ebooks` zonder `library_id`, zoeken, makers, reeksen, "verder
   lezen") filteren op de zichtbare bibliotheken in de query zelf, niet achteraf. Anders lekken
   aantallen en kloppen cursors niet.
4. Aantallen bij makers en reeksen tellen alleen wat de aanvrager mag zien.
5. Lezen (manifest en inhoud) vraagt `view`. De bijlageroute vraagt `download`. **`view` geeft
   technisch toegang tot de volledige inhoud van een boek**, zoals afspelen dat doet voor een film:
   wie mag lezen kan elk onderdeel ophalen, en bij een PDF het hele document. `download` regelt
   alleen de bijlageroute, en later offline lezen. Het is geen kopieerbeveiliging. De beheertekst bij
   het recht zegt dat.
6. Een leespositie is van een gebruiker. Niemand anders leest of schrijft haar, ook een beheerder
   niet via deze routes.
7. Verliest een gebruiker het recht op een bibliotheek, dan komen zijn leesposities daar niet meer
   terug in antwoorden en weigert schrijven met `404`. Ze worden niet gewist.
8. Een ingetrokken sessie stopt een lopende overdracht binnen de grens die nu voor afspelen geldt.
9. **Profielen en verborgen bibliotheken.** De server kent gebruikers en rechten. Verbergen per
   profiel is gedrag van de app **[code]** `lib/providers/hidden_libraries_provider.dart`,
   `lib/mixins/follows_hidden_libraries.dart`. Eis voor B9: een boekenbibliotheek die het profiel
   verbergt geeft geen bestemming, geen rij, geen zoekresultaat en geen kaart verder lezen. De app
   vraagt "verder lezen" op en filtert daarna op de verborgen bibliotheken; een test bewijst dat.
   Verbergen is geen beveiliging en vervangt het recht op de server niet (DEC-128 punt 5 **[doc]**).
10. Een beheerder die in een oudere app "alle bibliotheken" geeft: zie meetpunt M6.
11. Leesposities zijn per gebruiker van de server. Hoe profielen in de app op gebruikers van de
    server afbeelden is niet nagekeken. Delen twee profielen een gebruiker, dan delen ze leesposities
    en "verder lezen". Dat is een open vraag ([hoofdstuk 8](#8-open-vragen-en-wie-ze-beantwoordt)).

### 6.2 Grenzen bij het lezen van archieven en documenten

De server leest bestanden die hij niet vertrouwt. Voorgestelde grenzen; B3 legt ze vast.

| Onderwerp | Eis |
| --- | --- |
| Grootte | Een harde teller op gelezen en uitgepakte bytes per onderdeel en per bestand. Nooit vertrouwen op de grootte die het archief zelf opgeeft. Voorstel: gegevensbestanden hooguit enkele megabytes, een cover hooguit tientallen megabytes |
| Verhouding | Een grens op uitgepakt tegenover ingepakt per onderdeel, zodat een klein bestand geen groot geheugen vraagt |
| Aantal bestanden | Een grens op het aantal onderdelen in een archief. Daarboven wordt het bestand niet geanalyseerd en als onleesbaar gemeld |
| Padnamen | Namen worden genormaliseerd. Een absoluut pad, `..` buiten de wortel, een backslash, een stationsletter, een NUL en een koppeling worden geweigerd. De server pakt nooit iets uit naar schijf onder een naam uit het archief; tussenbestanden krijgen een eigen id als naam |
| Dubbele namen | Een regel die altijd hetzelfde kiest, met een regel in het logboek |
| Geneste archieven | Een archief in een archief is een ondoorzichtig onderdeel. Het wordt nooit geopend |
| Tijd | Een grens per bestand en per ronde, met afbreken via de context. Een bestand dat de grens raakt wacht met oplopend uitstel, zoals een mislukte analyse nu **[code]** `probeBackoff` in `scanner.go` |
| Gelijktijdigheid | Een vast aantal analyses tegelijk, zodat boeken het afspelen niet verdringen |
| XML | Geen externe verwijzingen volgen, geen typedefinities verwerken, een grens op diepte en omvang. Alleen UTF-8 en UTF-16; iets anders wordt geweigerd. Grenzen op het aantal regels in het manifest van het boek, op de leesvolgorde en op de diepte van de inhoudsopgave |
| PDF | De server leest alleen gegevens en het aantal pagina's. De teller op uitgepakte bytes en de grens op de verhouding gelden ook voor stromen in het document. Kringen in de paginaboom en in de verwijzingstabel worden herkend en breken de analyse af. Hij tekent in golf 1 geen pagina's. Een cover voor een PDF komt uit een beeldbestand ernaast, of er is geen cover |
| Afbeeldingen | Het type wordt op inhoud vastgesteld, niet op naam. Eerst de afmetingen lezen en begrenzen, dan pas decoderen. Een grens op het aantal beelden in een bestand. Alleen bekende rastertypen. Een vectorbeeld wordt nooit als cover geleverd |
| Zip | De inhoudsopgave wordt begrensd gelezen voor ze in het geheugen staat. Alleen opslaan en deflate. Overlappende ingangen, en een inhoudsopgave die afwijkt van de koppen bij de onderdelen zelf, maken het bestand onleesbaar. Een grens op de lengte van een naam; namen moeten geldig UTF-8 zijn; namen die na normalisatie of zonder hoofdletters samenvallen tellen als dubbel |
| Meerduidig | Een bestand dat als meer dan een formaat leest wordt geweigerd. Zo lezen server en lezer nooit elk iets anders |
| Verkleiner | Krijgt alleen een beeld waarvan de server zelf het type op inhoud heeft vastgesteld, met dat type afgedwongen, en zonder toegang tot het netwerk of tot andere bestanden |
| Geheugen | Een budget per analyse en per ronde, naast de tijd |
| Mislukken | Een bestand dat een grens raakt blijft bestaan als onleesbaar, met een reden. Het houdt de ronde niet op en wordt niet elke ronde opnieuw geprobeerd |

Een scan van een filmbibliotheek draait geen enkele boekanalyse en omgekeerd, aantoonbaar met een
teller **[doc]** PS-14 criterium 5. De bestaande scannertests blijven ongewijzigd groen.

### 6.3 Geen uitvoering van inhoud uit een boek

1. De server voert nooit iets uit een boek uit: geen script, geen macro, geen ingesloten programma.
2. De server haalt nooit iets van internet omdat een boek ernaar verwijst. Verwijzingen naar buiten
   worden uit het manifest gelaten.
3. De server start geen extern programma op een boekbestand. De enige uitzondering is de bestaande
   verkleiner, en alleen onder de regel "Verkleiner" uit 6.2.
4. De apps voeren geen script uit een boek uit. De gekozen leesmotor moet dat kunnen afdwingen; kan
   hij dat niet, dan valt hij af in de lezerproef.

### 6.4 Afscherming van boekinhoud in de weblezer

Boekinhoud is niet te vertrouwen en wordt in de browser getoond naast een ingelogde web-app. Eisen:

1. Scripts uit een boek draaien niet.
2. Boekinhoud kan de sessie niet lezen of gebruiken: geen toegang tot opgeslagen gegevens van de
   web-app, en geen aanvragen aan de API met de rechten van de gebruiker.
3. Boekinhoud kan niet naar buiten bellen en niet buiten zijn eigen kader navigeren.
4. Elk onderdeel krijgt een mediatype uit een vaste lijst en kopregels die raden naar het type en
   insluiten elders verbieden.
5. Wat de browser niet hoort te tonen, komt als bijlage.
6. Een sleutel of token komt nooit in een adres dat in een logboek of in de geschiedenis belandt,
   tenzij hij kort leeft en alleen dat ene boek opent.
7. **De eis ligt op het antwoord zelf, niet alleen op de lezer.** Elk antwoord van de inhoudsroute
   draagt een beleid dat scripts, formulieren, navigatie en externe bronnen verbiedt. Zo is het ook
   veilig als iemand het adres los opent, buiten de lezer.
8. Opmaak uit een boek kan niets van buiten laden en niet over de bediening van de lezer tekenen.
9. Voor PDF: geen scripts, geen formulieren, geen ingesloten bestanden. Een externe link opent pas na
   een tik van de lezer.
10. **Een cover en elk onderdeel van een boek zijn privé voor de aanvrager.** Het antwoord mag niet
    in een gedeelde tussenopslag belanden en wordt opnieuw gevalideerd. Een bewaarde cover is
    gebonden aan de inhoud van het bestand waar hij uit komt, niet alleen aan de editie: na een
    vervangen bestand hoort er geen oude cover te staan.
11. Een onderdeel met de naam van het manifest in de wortel van het boek is niet adresseerbaar
    ([4.4](#44-pakket-e-manifest-per-boek)).

De vorm (een afgesloten kader, een eigen oorsprong voor boekinhoud, of inhoud die de lezer zelf
ophaalt en doorgeeft) kiest de lezerproef. Werkt de leesmotor alleen als eis 1 of 2 wijkt, dan wordt
de eis niet versoepeld en gaat de keuze naar Michel.

### 6.5 Bereikverzoeken en limieten

1. Een enkel bereik per aanvraag krijgt een deelantwoord. Meer bereiken geven het hele bestand.
2. Een deelantwoord alleen op een sterke waarde ([4.2](#42-pakket-a-lijst-detail-cover-en-bestand)).
3. Een onderdeel uit een archief wordt gevonden via een begrensde, bewaarde inhoudsopgave per
   bestand, niet door het archief bij elke aanvraag te doorzoeken.
4. Een cover uit een boek wordt een keer gemaakt en daarna bewaard. Tegelijke aanvragen voor dezelfde
   cover delen dat ene werk.
5. Een grens op gelijktijdige overdrachten en op kostbare aanvragen per gebruiker, met het bestaande
   antwoord voor "te veel" en een wachttijd.
6. Grenzen op de aanvraag zelf: `limit` met de bestaande bovengrens, een maximale lengte voor `q`,
   een maximum aantal waarden per herhaalbare parameter, en 4 KiB voor een leespositie.
7. Schrijven van een leespositie heeft een grens per sessie, zodat een lezer die bij elke pagina
   schrijft de server niet belast.
8. Een bereik op een gecomprimeerd onderdeel wordt alleen geboden als de server het kan leveren
   zonder het onderdeel opnieuw vanaf het begin uit te pakken. Anders krijgt de aanvraag het hele
   onderdeel.

### 6.6 Wat er gelogd wordt

Wat iemand leest is gevoelig. De bestaande redactie blijft gelden **[doc]**
`pleya_server/CLAUDE.md`.

| Wel | Niet |
| --- | --- |
| Route, status, duur, verzonden bytes | De zoekterm |
| Het id van werk, editie en bestand | Titel, maker, onderwerp |
| De code van een geraakte grens, met het id van het bestand | De leespositie en elke tekst uit een boek |
| Dat een herkenning voorlopig was ([2.3](#23-identiteit)) | Het volledige pad; hooguit de bestandsnaam, zoals nu bij afspelen **[code]** `copyRange` |
| Beheerhandelingen op een boekenbibliotheek, in het bestaande auditlogboek | Sleutels, tokens en cookies |

## 7. Het besluit over de sterke controlewaarde

PS-14 beslissing 2 vraagt een eigen besluit dat DEC-050 uitdrukkelijk noemt **[doc]**. Dat besluit is
niet genomen. Het is een voorwaarde voor A6 en F.

**De vraag.** De bestandsroute wil hervatten, en de leespositie wil weten bij welke bytes ze hoort.
Beide vragen een waarde die precies een stel bytes aanwijst. Het plan wil dat een boek meteen
zichtbaar is en dat de volledige hash op de achtergrond loopt.

| Optie | Wat | Voor | Tegen |
| --- | --- | --- | --- |
| 1 | De volledige hash bij de analyse; een bestand is pas zichtbaar als hij er is | Eenvoudig. De waarde is er altijd. Zo stond het in het oude voorstel | Een grote bibliotheek met strips of scans wordt een lange eerste ronde. Dat is de zorg uit het onderzoek |
| 2 | Zichtbaar na de gedeeltelijke hash. De volledige hash volgt als taak. Tot dan geen sterke waarde, geen hervatten, en nog geen leespositie | Een boek is er meteen. Zonder waarde wordt niets beloofd | `sha256` wordt optioneel op de lijn (W2). Een client moet met "nog niet" kunnen omgaan |
| 3 | Als 2, en bestanden onder een grens krijgen de hash al bij de analyse | De meeste boeken hebben de waarde meteen; alleen grote bestanden wachten | Een instelling meer. Op de lijn gelijk aan 2 |
| 4 | Een zwakke waarde, zoals bij afspelen | Geen hash nodig | Geen hervatten (criterium 3 van PS-14) en geen binding voor de leespositie. Afgewezen |
| 5 | De gedeeltelijke hash als sterke waarde | Goedkoop | Het is geen bewijs van gelijke bytes. Dat is precies wat DEC-050 verbiedt. Afgewezen |

**Advies: optie 3.** Op de lijn is dat optie 2: `sha256` is optioneel, en zonder waarde levert de
route het hele bestand zonder sterke waarde. De grens is een serverinstelling en geen contract. Het
precedent bestaat: downloads leveren sinds DEC-160 een sterke waarde uit een SHA-256 die een taak
uitrekent **[code]** `handleDownloadFile`, `downloads.DigestHandler`.

**Waarom DEC-050 niet omvalt.** Dat besluit gaat over afspelen: bestanden van tientallen gigabytes,
waar een volledige hash alleen om HTTP te bedienen niet te verantwoorden is **[doc]**. Een boek is
klein, de hash dient ook de leespositie, en hij wordt een keer berekend en bewaard. De afspeelroute
verandert niet.

**Wie beslist.** Michel, samen met het besluit over het venster. De regie schrijft de tekst van het
besluit met een `DEC-XXX` en legt hem aan de aanvalsgerichte review voor. Reden dat het niet onder
het mandaat valt: het hangt aan het boekenvenster, en dat is bij hem gebleven (DEC-240 **[doc]**).

**Gevolg voor de lezer.** Tot de hash er is heeft de client geen digest om te sturen, en schrijft hij
geen leespositie ([4.5](#45-pakket-f-leespositie-en-verder-lezen)). De lezer mag openen en zegt dat de
plek nog niet wordt bewaard. Met optie 3 is dat venster voor de meeste boeken nul.

## 8. Open vragen en wie ze beantwoordt

| # | Vraag | Wie | Nodig voor |
| --- | --- | --- | --- |
| V1 | Boeken eerder bouwen (Boek 1) | Michel | B3 |
| V2 | Drie formaten en het model werk, editie, bestand (Boek 4) | Michel | B3; hoofdstuk 2 en 3 |
| V3 | Het venster openen, of pakket E, F en G in hetzelfde besluit meegaan, en de drie aanvullingen op P5 uit 4.5 | Michel, na de meting | B3, B7 |
| V4 | De sterke controlewaarde: optie 3 | Michel | A6, F |
| V5 | Vervallen. De leespositie volgt DEC-183; er is geen afwijking meer om voor te leggen ([4.5](#45-pakket-f-leespositie-en-verder-lezen)) | n.v.t. | n.v.t. |
| V6 | Komt er een masterlijstregel voor de meting | Michel **[doc]** plan | administratie |
| V7 | Verbergt een uitgeleverde build de bibliotheek op M1 tot en met M12 | de meting B1 | het venster |
| V8 | Wat doet het beheer in een oudere app met "alle bibliotheken" (M6), en is dat aanvaardbaar | de meting B1, daarna de regie | het venster |
| V9 | Werkt de leesbibliotheek voor de browser in Pleya Web | de lezerproef B2p | E, B8 |
| V10 | Hoe logt de weblezer in en hoe wordt boekinhoud afgeschermd, binnen de eisen van 6.4 | de lezerproef B2p | de vorm van E2 |
| V11 | Is de koppeling voor de app volwassen genoeg, kan ze scripts uit een boek blokkeren, en wat doen we op de Mac | de lezerproef B2p | B10, B12 |
| V12 | Geeft de leesmotor voor PDF en CBZ de Locator in de vorm van 4.5 | de lezerproef B2p | F voor PDF en CBZ |
| V13 | Is het restrisico op een verkeerde herkenning uit 2.3 klein genoeg | de aanvalsgerichte review adviseert; de regie aanvaardt het of legt het voor | A |
| V14 | De getallen bij de grenzen uit 6.2 en 6.5, en de bewaartijd van de prullenbak | de bouw B3, met tests; de review toetst | B3 |
| V15 | Hoort een bewerkroute met vergrendeling in golf 1 | de regie stelt voor; nieuwe scope is van Michel | een eigen venster |
| V16 | Mag de server een beveiligd bestand ongewijzigd laten downloaden | de jurist, via de regie | de melding in 3.2 |
| V17 | Blijven de afronding naar beneden en de grens van 99,5 procent voor "uitgelezen" uit de oude branch | de regie, bij B10. Dit voorstel legt ze niet vast: `finished` is een eigen veld en de client beslist wanneer hij het zet | B10 |
| V18 | Welke oudere builds en welke platforms moeten gemeten worden. De eis noemt iPhone, Apple TV en Mac; iPad, Android en Android TV staan er niet in | de regie | B1 |
| V19 | Hoe beelden profielen in de app af op gebruikers van de server, en delen profielen dan een leespositie ([6.1](#61-rechten), punt 11) | de regie, na lezen van de code; een productkeuze is van Michel | F, B10 |
| V20 | Hergebruikt een bestaand antwoord over een ander `UserState`, zodat de toestelnaam mee zou gaan ([4.6](#46-pakket-g-toestelnaam)) | de bouw van G, met een servertest | G |
| V21 | Wat gebeurt er bij terug naar een oudere serverversie met een boekenbibliotheek in de database | de bouw B3 | A |
| V22 | Per bestaande route met een bibliotheek-id: werkt ze voor `books` of geeft ze `library.wrong_kind` (A11) | de bouw B3, met een test per route; de review toetst | A |

## 9. Buiten dit venster

Uitdrukkelijk niet in dit voorstel, elk met een eigen besluit als het ooit komt:

- **Audioboeken.** Eigen spoor met spec, ontwerp en venster (D-04 tot en met D-06).
- **OPDS en KOSync.** Na golf 2.
- **Gegevens van internet.** Geen bron buiten het bestand en zijn map. Later, als apart besluit.
- **Offline lezen** en bladwijzers of markeringen (PS-16). Daarom geen `text` in de positie en geen
  downloadstatus op een bestand.
- **Golf 2:** CBR, vaste opmaak goed tonen, MOBI en AZW3 via omzetten. **Nooit:** KFX, AAX,
  ontsleutelen.
- **Bewerken en vergrendelen** van boekgegevens ([2.5](#25-vergrendelen)).
- **Boeken in bestaande lijsten:** zoeken over alles, hubs, kijklijst, favorieten, waarderingen,
  verzamelingen en geschiedenis. `Item.kind` blijft ongemoeid.
- **Leesgeschiedenis** (DEC-128 punt 6 **[doc]**), realtime, en meldingen.
- **Een lezer op tv.**
- **Winkel, abonnement, of iets met beveiligde boeken** behalve herkennen en melden.
- **Een platform- of lezerveld** aan inloggen of sessies (DEC-128 punt 5 **[doc]**).
- **De installatie van de lezers** in Pleya Web en de app. Dat is B8 en B10.

## 10. Voorgestelde wijzigingen elders

Niet doorgevoerd. Voor wie die bestanden beheert, na acceptatie en na Michels besluiten.

| Bestand | Voorstel |
| --- | --- |
| `docs/PLEYA-SERVER-MASTERLIST.md`, S3.1 | "plus `book_works`"; het migratienummer is het eerste vrije nummer bij het committen, niet `0013` |
| S3.2 | Onder Boek 4: "analyser voor EPUB, PDF en CBZ, met de grenzen uit het venstervoorstel" |
| S3.5 | "sterke waarde zodra de volledige hash er is" (onder V4) |
| S6.2 | Het migratienummer is niet meer `0016`. De beslisregel blijft die van DEC-183 |
| S5.4 | "makers" in plaats van "auteurs" |
| Een regel voor de meting | Alleen als Michel dat wil (V6) |
| `docs/DECISIONS.md` | Het besluit over de sterke controlewaarde en het vensterbesluit, elk met `DEC-XXX` |
| `docs/pleya-protocol-v1.md`, 3.2 | Drie rijen voor de nieuwe enums; het elfde foutdomein |

## 11. Twee punten uit de review van de herijking

Verwerkt in [BOEKEN-HERIJKING.md](BOEKEN-HERIJKING.md), in dezelfde PR:

1. **Stap 10.1 zet "verder lezen" niet aan voor de lezer er is.** 10.1 levert alleen het type en het
   lezen en schrijven van de positie, zonder iets zichtbaars. De kaart en de rij verder lezen, de
   voortgangsbalk en de keuze gelezen of ongelezen gaan aan in 10.2, samen met de lezer.
2. **In 1.11 beslist geen reviewer over de samengestelde mockup met covers.** Dat is een vraag voor
   Michel. Ze staat nu ook bij V-a, en V-b wacht op zijn antwoord.

## Niet vastgesteld

- Of Michel Boek 1 en Boek 4 bevestigt, het venster opent, en V4 beslist.
- De uitkomst van de meting en van de lezerproef. Geen van beide is gedaan.
- Of een bibliotheek voor EPUB, PDF en zip in Go de grenzen uit 6.2 kan afdwingen. Er is niets
  uitgeprobeerd.
- Of de leesmotoren scripts uit een boek kunnen blokkeren en de Locator voor PDF en CBZ in deze vorm
  geven.
- Hoe duur een volledige hash is op een grote boekenbibliotheek op de echte server. Niet gemeten.
- Of de routes met een vast woord naast een route met een id (`/ebooks/editions/...` naast
  `/ebooks/{book_id}`) in de bestaande router zonder botsing passen. Niet uitgeprobeerd.
- De juridische kant van beveiligde boeken en van de licenties van de leesbibliotheken.
- Wat de schermen in de oudere app bij M5 tot en met M12 werkelijk doen. De codepaden zijn gelezen;
  het gedrag is niet gezien.
- Of er buiten de lijst van bibliotheken en de jobslijst nog een bestaand antwoord is waarin een
  oudere app iets van een boekenbibliotheek ziet. Die twee zijn in de code gevonden; de andere
  schermen staan als meetpunt, niet als bewijs.
- Hoe profielen in de app op gebruikers van de server afbeelden (V19).
- De andere enums in het contract zijn niet een voor een nagelopen. Alleen `LibraryKind` is gelezen.
