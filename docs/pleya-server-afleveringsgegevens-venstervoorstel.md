# Venstervoorstel: afleveringsgegevens, bestandsgrootte en beeldkenmerken op Pleya Server

Roadmap: C-08 (S28.1, S28.2). Geraakt pakket: A-26 (afleveringskoppeling in de app, het vervolg).
Register: regels S28.1 en S28.2 in [de masterlijst](PLEYA-SERVER-MASTERLIST.md).

**Status: het venster voor precies dit voorstel is open** (22 december 2026, geopend door de regie
volgens punt 2 van het [mandaatbesluit](DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden), niet
door Michel persoonlijk; vastgelegd in de masterlijst, sectie "Scoped venster afleveringsgegevens").
Scope uitsluitend de zeven optionele antwoordvelden uit hoofdstuk 3, zuiver toevoegend. Het voorstel
is aanvalsgericht gereviewd in twee rondes: de eerste wees het af (vier belangrijke punten), de
tweede gaf venster open en code akkoord op de herziene versie. Al het overige protocol blijft
bevroren. De branch `claude/server-afleveringsgegevens` (#777) bevat de contractdiff en de
servercode en is op 23 december 2026 gemerged, na het besluit van Michel van die dag om niet op de
productie-uitrol van bundel 1 te wachten. **Niet uitgerold; uitrollen gebeurt in een Mac-ronde**
([pariteitsplan](plans/2026-12-22-server-pariteit/PLAN.md)). Geen NAS-uitrol of release door dit
document.

## 1. Aanleiding

De app koppelt afleveringen tussen servers op bewijs: het eigen nummer van de aflevering bij een
catalogus, de uitzenddatum, de speelduur en de bestandsgrootte. Plex en Jellyfin leveren dat. Pleya
Server levert per aflevering alleen `duration_ms`, dus daar valt de app altijd terug op het
afleveringsnummer ([KOPPELINGEN.md](plans/2026-12-21-pleya-afmaken/KOPPELINGEN.md), punt 1). Een
inventaris van 22 december liet daarnaast zien dat de app voor Pleya Server HDR, Dolby Vision en
bitrate per versie mist, terwijl de server die al in de database heeft.

## 2. Kan het nummer in het bestaande `external_ids`?

Nee, niet zonder de betekenis van een bestaand veld te wijzigen (compatibiliteitsregel 3):

- `openapi.yaml`, `Item.external_ids`: "Alleen films en series dragen ze; een seizoen of aflevering
  leidt zijn identiteit af van de serie plus seizoen- en afleveringsnummer."
- `openapi.yaml`, `Item.applied_external_ids`: "Optioneel publicatiebewijs, alleen voor film en
  serie."
- Specificatie 9.4a, regel 4: "Een `season` of `episode` draagt geen `external_ids`."
- `ExternalIds.tmdb`: "dezelfde waarde kan een film en een serie zijn, dus een client combineert het
  met `kind`." Een client die dat doet en op een aflevering ineens een nummer vindt, heeft er geen
  afgesproken betekenis voor.

Het nummer komt daarom in een nieuw veld met dezelfde vorm.

## 3. De wijziging

Uitsluitend nieuwe, optionele antwoordvelden (regel 1), plus één nieuw schema
(`EpisodeFactsBasis`) dat alleen bij een nieuw veld hoort. Niets hernoemd, verwijderd of van
betekenis veranderd; geen route, parameter, aanvraagveld, foutcode, waarde in een bestaande enum of
capabilityvlag. Een oude
client negeert de velden. `null` en afwezig betekenen allebei "onbekend", dus een nieuwe client
hoeft een oude server niet te herkennen en er is geen vlag nodig.

| Veld | Type | Betekenis |
| --- | --- | --- |
| `Item.episode_external_ids` | `ExternalIds` of `null` | Providernummer van de aflevering die de provider op de plek van dit item heeft (nu alleen `tmdb`). Alleen op `kind: episode`. |
| `Item.air_date` | `string` (`date`) of `null` | Eerste uitzenddatum van diezelfde aflevering, kalenderdatum. |
| `Item.episode_facts_basis` | `EpisodeFactsBasis` of `null` | Waarop nummer en datum berusten. Nieuw schema, `x-unknown-safe`, nu alleen `position`. |
| `Version.size_bytes` | `integer` of `null`, minimaal 1 | Som van de mediabestanden die `file_count` telt; `null` als die som nul is. |
| `Version.bitrate_bps` | `integer` of `null`, minimaal 0 | Bitrate van de container. |
| `VideoStream.color_transfer` | `string` of `null` | Overdrachtsfunctie zoals ffprobe hem las (`smpte2084`, `arib-std-b67`, `bt709`). Vrije tekst, geen enum. |
| `VideoStream.dovi_profile` | `integer` of `null`, minimaal 0 | Dolby Vision-profiel uit het configuratierecord. |

De exacte tekst staat in de diff van `docs/pleya-protocol/v1/openapi.yaml` op de branch, de regels in
hoofdstuk 9.4c van de specificatie, het voorbeeld in `examples/item_episode_with_facts.json`.

Bewust niet: `tvdb` en `imdb` per aflevering (TMDB geeft die alleen via één aanvraag per aflevering,
dat is niet goedkoop), en zoeken op afleveringsnummer via `external_id`.

## 4. Herkomst: afgeleid, niet waargenomen

Het nummer en de datum zijn **afgeleid van de plek**. De server zoekt bij TMDB het seizoen- en
afleveringsnummer op dat het bestand op schijf draagt en neemt het nummer en de datum van de
aflevering die TMDB daar heeft staan. Niets van het bestand zelf is vergeleken. De datum komt uit
hetzelfde, op nummer gekozen antwoord en is dus geen onafhankelijk bewijs naast het nummer; de
eerste versie van dit voorstel zei dat ten onrechte wel.

Waarom dat ertoe doet (het scenario van de review): een seizoen staat op schijf in dvd-volgorde,
met evenveel afleveringen als TMDB kent. Plex is op dvd-volgorde ingesteld en geeft bij het bestand
`S01E02` het nummer van de aflevering die het werkelijk is (C). Pleya Server kent die volgorde niet
en geeft bij hetzelfde bestand het nummer dat TMDB op plek 2 heeft (B). Een app die twee nummers als
hard bewijs weegt, besluit "anders" over hetzelfde bestand en koppelt de aflevering van Pleya Server
daarna aan `S01E03` van Plex, die toevallig B draagt. De kijkstatus komt dan op de verkeerde
aflevering.

Daarom gaat de herkomst mee in het contract: `episode_facts_basis: "position"` bij elk nummer en
elke datum. Het schema is `x-unknown-safe`; afwezig, `null` en een onbekende waarde tellen als
`position`, de zwakste soort. Een sterkere herkomst (bijvoorbeeld bevestigd aan de speelduur) kan
later een waarde erbij krijgen zonder dat een bestaande client iets fout doet.

**Eis voor de latere aansluiting in de app (A-26), vast onderdeel van dit voorstel:**

1. Een op positie afgeleid nummer of een op positie afgeleide datum beslist nooit "anders" tegen een
   afdruk van de inhoud (speelduur, bestandsgrootte) die gelijk is.
2. Het weegt lager dan die afdruk: het mag een koppeling steunen die de afdruk niet tegenspreekt,
   en geeft nooit de doorslag tegen de afdruk in.
3. Zonder afdruk (op twee servers staan verschillende bestanden van dezelfde aflevering) beslist een
   `position`-nummer nooit "anders" tegen een gelijk afleveringsnummer. Toegevoegd na de tweede
   reviewronde (M-7): anders is het dvd-scenario hierboven zonder vangnet.
4. De app leest `episode_facts_basis`; ontbreekt het of kent hij de waarde niet, dan gelden 1, 2
   en 3.

De aansluiting in de app is geen deel van deze branch en krijgt haar eigen review tegen deze eis.

## 5. Wanneer de server een nummer of datum geeft

Een aflevering krijgt `episode_external_ids` en `air_date` alleen als alles hieronder waar is;
anders `null`.

1. De serie heeft een toegepaste match en de beheerder heeft intussen geen andere serie gekozen.
2. Het seizoen is niet 0. De nummering van specials verschilt per catalogus.
3. Elk genummerd item van dat seizoen op schijf bestaat bij TMDB in dat seizoen. Eén onbekend nummer
   (doorlopende nummering, anders geknipte seizoenen, een seizoen dat TMDB niet kent) maakt het hele
   seizoen onbewezen.
4. TMDB geeft het nummer in dat seizoen precies één keer, en op schijf heeft precies één item dat
   nummer.
5. Elk mediabestand van de aflevering noemt seizoen en nummer zelf, zonder tegenspraak tussen naam
   en map, en noemt één aflevering. Herkend als dubbel, en dus zonder nummer: `S01E01E02`,
   `S01E01-E02`, `S01E01-02`, `S01E01.S01E02`, `S01E01 S01E02`, `S01E01-S01E02`, `S01E01 & E02`,
   `S01E01+E02`, `S01E01,E02`, `1x01-1x02`, `1x01x02`, `1x01-02`, `Episode 1-2`, `Episode 1 & 2`,
   `afl 1 en afl 2`. Dit is een lijst van gangbare vormen, geen sluitende herkenning: een dubbele
   aflevering in een vorm die er niet in staat (bijvoorbeeld `S01E01 to E02`, `S01E01~E02`,
   `S01E01_02` of een gedachtestreepje in plaats van een koppelteken) krijgt nog een nummer. De
   waarde draagt daarom `position`. Vervolg bij S28.1 (M-8 van de review, niet gebouwd): een
   vangregel die een naam als dubbel telt zodra er na het eerste nummer ergens nog een losse
   `E<getal>` met een ander nummer staat, of zodra het eerste wat na het nummer komt (over
   leestekens, spaties en elk soort streepje heen) een los getal van hooguit drie cijfers is. Dat
   kost soms een nummer bij een titel die met een getal begint, en dat is de veilige kant.
6. Het antwoord van TMDB gaat over het gevraagde seizoen, het nummer is positief en de datum is een
   geldige kalenderdatum.
7. De nummers en de mediabestanden van het item zijn nog die van het moment van bepalen. De server
   bewaart bij de waarde een afdruk van de aanwezige mediabestanden (root en pad) en vergelijkt die
   bij elke leesactie. Een vervangen, hernoemd of extra bestand en een ander nummer trekken de
   waarde meteen in, zonder ronde. De eerstvolgende ronde zet de serie zelf terug in de rij om de
   waarde opnieuw te bepalen, behalve als er al een herhaling gepland staat.

Een seizoen dat niet te lezen was (storing, 429 na de begrensde wachtpogingen) laat bestaande
waarden staan en verzint er geen bij; de serie komt binnen het uur terug.

Meerdere versies van één aflevering zijn één item met één nummer; `size_bytes` staat per versie.

## 6. Opslag, bestaande bibliotheken en belasting van TMDB

- Migratie `0041`: één nullable kolom `media_items.provider_episode` (jsonb) met waarde en herkomst
  (provider, serie, seizoen, nummer, afdruk van de bestanden). Geen tabel, geen backfill in SQL.
  Alleen een serie schrijft naar die kolom; een film publiceren of verwerpen raakt haar niet (de
  back-uprepetitie die een film op schema 32 publiceert blijft daardoor groen). `size_bytes`, `bitrate_bps`, `color_transfer` en `dovi_profile`
  staan al in de database.
- Geen nieuwe aanvraag bij TMDB: het nummer en de datum komen uit de seizoensaanvraag die de ronde
  al doet voor titels en stills (één per seizoen).
- Bestaande afleveringen: de ronde gaat naar 5 en loopt gematchte series één keer na. Films worden
  daarvoor niet opnieuw opgehaald. Kosten: per serie één detailaanvraag plus één per seizoen, in
  dezelfde seriële ronde met dezelfde 429-afhandeling en dezelfde stop na vijf fouten achter elkaar.

## 7. Risico's voor de review

- De afdruk van de bestanden is pad en root, niet de inhoud. Wie een bestand overschrijft met een
  andere aflevering onder exact dezelfde naam, houdt de waarde. Tegen een pad dat liegt helpt alleen
  een vergelijking met de inhoud; dat is de sterkere herkomst uit hoofdstuk 4.
- Een haperende mount kost twee volledige naloopronden (M-9): markeert een scan veel bestanden kort
  als ontbrekend, dan komen al die series terug, en na herstel nog een keer. Veilig en serieel, maar
  per serie een detailaanvraag plus één per seizoen, twee keer. Als grens aanvaard.
- Een ronde die een aflevering onbewezen laat (regel 3), komt elke week terug zolang dat zo blijft.
  Dat is één detailaanvraag plus één per seizoen per serie per week, zonder einde.
- De namen `air_date` en `episode_external_ids` blijven: een latere premièredatum van een film of
  serie is een ander gegeven (waargenomen in een `.nfo` of bij de titel opgehaald) en krijgt een
  eigen veld; één neutrale naam zou twee herkomsten onder één veld brengen.
- `bitrate_bps` (container) naast `Stream.bitrate_bps` (stroom): zelfde eenheid, ander niveau.
- Regel 3 is streng: een aflevering die TMDB nog niet kent, haalt de nummers van haar hele seizoen
  weg tot TMDB haar kent (herhaling na een week).
- Het eerste antwoord na de upgrade bevat de nieuwe velden nog als `null` tot de naloopronde klaar
  is.
- De nieuwe waarde verandert `updated_at` van de aflevering, niet haar identiteit of kijkstatus.

## 8. Buiten dit voorstel

- De Flutter-app (`lib/`): het vervolg onder A-26 staat op branch `claude/app-server-afleveringsgegevens`.
  De app leest alle zeven velden. Grootte, bitrate, `color_transfer` en `dovi_profile` gebruikt hij;
  nummer, datum en basis leest hij en weegt hij niet, zodat aan de eis uit hoofdstuk 4 is voldaan
  doordat een positiefeit nergens meebeslist.
- De volledige premièredatum uit een `.nfo` (`premiered`, nu alleen het jaar): vraagt een nieuwe
  kolom door de veldlagen van de metadata (bron, override, afwijzen) en een herlezing van alle
  sidecars. Dat is meer dan een leesveld en blijft een eigen vervolg.
- `tvdb` en `imdb` per aflevering.
