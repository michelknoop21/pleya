# Plex-aflevering-ID’s op een echte server

**Roadmap: A-26.** Meting op 22 december 2026 voor [PR #757](https://github.com/michelknoop21/pleya/pull/757). Plex Media Server: `1.43.6.11212-fa660d0cd`. Alleen GET-verzoeken. Geen codewijziging en geen wijziging in werkpakketstatus.

## Uitkomst

- **Ja, op de Plex-lijst die #757 gebruikt.** In de vier gemeten series kregen 563/563 afleveringen een eigen `Guid`-lijst met ten minste één geldig gevormd provider-ID. Alle 563 hadden TVDB én TMDB, 511 hadden daarnaast IMDb. Op dezelfde lijst zonder `includeGuids` ontbraken de lijsten bij alle 143 afleveringen van serie A; de uitzenddata bleven aanwezig.
- **Nee, niet op de huidige afleveringenlijst van Pleya Server.** In de gecontroleerde broncode draagt die lijst geen bestandsnaam of bestandspad. Een live vergelijking op de testinstance is niet uitgevoerd; de catalogus eiste een bestaande aangemelde sessie. Een gelijke bestandsnaam zou bovendien niet uniek zijn voor een dubbele aflevering.

## Steekproef en methode

- Serie A (serie met Specials, 143 afleveringen).
- Serie B (twee afleveringen in één bestand, 262 afleveringen).
- Serie C (gewone serie, 6 afleveringen).
- Serie D (reality met dagelijkse cadans in een deel van de reeks, 152 afleveringen).

Bij A zaten 3 afleveringen in Specials. B bevatte één mediabestand dat Plex bij twee opeenvolgende afleveringen van hetzelfde seizoen toonde. D heeft minstens vijf verschillende uitzenddagen binnen zeven opeenvolgende kalenderdagen; een vast dagelijks uitzendschema is niet apart bevestigd. Geen anime betrouwbaar geïdentificeerd in de beschikbare Plex-catalogus. De vier series zijn een gerichte steekproef, geen uitspraak over alle Plex-servers of metadata-agents.

De drie routes met `includeGuids=1` waren `/library/metadata/{serie}/grandchildren`, `/library/metadata/{seizoen}/children` (alle gevonden seizoenen) en `/library/metadata/{aflevering}` (elke aflevering uit de serielijst afzonderlijk). Alle gevraagde detail- en seizoensaanroepen van deze vier series slaagden. Voor alle vier is `grandchildren` daarnaast met `includeStreams=1` én `includeGuids=1` gecontroleerd: dezelfde afleveringen en tellingen. De controle zonder `includeGuids` hield alle overige parameters van de eerste meting gelijk en leverde dezelfde afleveringen op.

De [Plex-client van #757](https://github.com/michelknoop21/pleya/blob/984418dd0644eeca3eb5229e4ba1f82666c7df77/lib/services/plex_client.dart#L1547-L1562) vraagt beide vlaggen op de lijst met afspeelbare afleveringen. De [mapper](https://github.com/michelknoop21/pleya/blob/984418dd0644eeca3eb5229e4ba1f82666c7df77/lib/services/plex_mappers.dart#L1000-L1009) bewaart de meegeleverde `Guid`-lijst. Dit is geen toesteltest van het koppelen zelf. De telling voor `children` met vlag betekent niet dat elk scherm dat `children` gebruikt die vlag al meestuurt.

## Tellingen per route

‘Met ID’ betekent minimaal één niet-lege, positief genummerde TVDB-, TMDB- of IMDb-ID in de eigen lijst van die aflevering, niet de ID van de bovenliggende serie. ‘Alle 3’ betekent minstens één van elk. De providerkolommen tellen afleveringen en kunnen dus overlappen. Datum is de aanwezigheid van `originallyAvailableAt`, geen controle of de datum inhoudelijk klopt.

| Serie | Route | Afleveringen | Eigen Guid-lijst | Met ID | Zonder ID | TVDB | TMDB | IMDb | Alle 3 | Datum |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A | `grandchildren` | 143 | 143 | 143 | 0 | 143 | 143 | 143 | 143 | 143 |
| A | `grandchildren` zonder vlag | 143 | 0 | 0 | 143 | 0 | 0 | 0 | 0 | 143 |
| A | `children` | 143 | 143 | 143 | 0 | 143 | 143 | 143 | 143 | 143 |
| A | afleveringsdetail | 143 | 143 | 143 | 0 | 143 | 143 | 143 | 143 | 143 |
| B | `grandchildren` | 262 | 262 | 262 | 0 | 262 | 262 | 261 | 261 | 262 |
| B | `children` | 262 | 262 | 262 | 0 | 262 | 262 | 261 | 261 | 262 |
| B | afleveringsdetail | 262 | 262 | 262 | 0 | 262 | 262 | 261 | 261 | 262 |
| C | `grandchildren` | 6 | 6 | 6 | 0 | 6 | 6 | 6 | 6 | 6 |
| C | `children` | 6 | 6 | 6 | 0 | 6 | 6 | 6 | 6 | 6 |
| C | afleveringsdetail | 6 | 6 | 6 | 0 | 6 | 6 | 6 | 6 | 6 |
| D | `grandchildren` | 152 | 152 | 152 | 0 | 152 | 152 | 101 | 101 | 152 |
| D | `children` | 152 | 152 | 152 | 0 | 152 | 152 | 101 | 101 | 152 |
| D | afleveringsdetail | 152 | 152 | 152 | 0 | 152 | 152 | 101 | 101 | 152 |

Op geen van de drie routes met vlag kwamen in de gemeten series een lege ID, nul-ID of anderszins ongeldige ID-vorm voor bij de drie providers. Per route en per provider deelden geen twee verschillende afleveringen uit dezelfde serie een ID. Herhaling van dezelfde aflevering tussen de drie routes telt niet mee. Een geldige vorm bewijst niet dat de externe catalogus elke inhoudelijke koppeling correct heeft.

## Pleya Server: meting en broncode gescheiden

**Gemeten:** uitsluitend de testinstance was bereikbaar. De catalogus gaf zonder bestaande sessie HTTP 401; er is geen sessie aangemaakt. Daardoor is niet vastgesteld of een van de gemeten Plex-series ook op de testinstance staat, en zijn geen bestandsnamen tussen de twee servers vergeleken. Productie is niet benaderd.

**Broncode:** de [afleveringenroute](../../pleya_server/internal/api/handlers_library.go) geeft de openbare `Item`- en `Version`-typen uit [wire.go](../../pleya_server/internal/api/wire.go) terug. Daar staat wel `file_count`, maar geen bestandsnaam of bestandspad. Ook de bronversie die voor de testuitrol is gebruikt heeft die velden niet. Dat is broncodebewijs, geen waargenomen testpayload. Bovendien rapporteerde Plex voor twee aparte afleveringen in serie B hetzelfde mediabestand. Een bestandsnaam kan hooguit aanvullend bewijs zijn als beide bronnen die aanbieden en de episode-identiteit onafhankelijk vaststaat; bij een gedeeld bestand kan de naam de twee afleveringen niet onderscheiden.
