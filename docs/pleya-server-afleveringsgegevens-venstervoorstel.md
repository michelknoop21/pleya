# Venstervoorstel: afleveringsgegevens, bestandsgrootte en beeldkenmerken op Pleya Server

Roadmap: A-26 (afleveringskoppeling; deelstatus in A-07), serverdeel onder C-05/S22. Register:
regel X8 in [de masterlijst](PLEYA-SERVER-MASTERLIST.md).

**Status: voorgesteld.** Het venster is niet open. Een onafhankelijke aanvalsgerichte review beslist
of het opengaat, volgens punt 2 van het
[mandaatbesluit](DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden); pas daarna legt de masterlijst
het venster vast. De branch `claude/server-afleveringsgegevens` bevat de contractdiff en de
servercode achter dit voorstel en geldt als gebouwd, nog niet nagekeken. Geen merge, NAS-uitrol of
release door dit document.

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

Uitsluitend nieuwe, optionele antwoordvelden (regel 1). Niets hernoemd, verwijderd of van betekenis
veranderd; geen route, parameter, aanvraagveld, foutcode, enumwaarde of capabilityvlag. Een oude
client negeert de velden. `null` en afwezig betekenen allebei "onbekend", dus een nieuwe client
hoeft een oude server niet te herkennen en er is geen vlag nodig.

| Veld | Type | Betekenis |
| --- | --- | --- |
| `Item.episode_external_ids` | `ExternalIds` of `null` | Eigen providernummer van de aflevering (nu alleen `tmdb`). Alleen op `kind: episode`. |
| `Item.air_date` | `string` (`date`) of `null` | Eerste uitzenddatum van de aflevering, kalenderdatum. |
| `Version.size_bytes` | `integer` of `null`, minimaal 0 | Som van de mediabestanden die `file_count` telt. |
| `Version.bitrate_bps` | `integer` of `null`, minimaal 0 | Bitrate van de container. |
| `VideoStream.color_transfer` | `string` of `null` | Overdrachtsfunctie zoals ffprobe hem las (`smpte2084`, `arib-std-b67`, `bt709`). Vrije tekst, geen enum. |
| `VideoStream.dovi_profile` | `integer` of `null`, minimaal 0 | Dolby Vision-profiel uit het configuratierecord. |

De exacte tekst staat in de diff van `docs/pleya-protocol/v1/openapi.yaml` op de branch, de regels in
hoofdstuk 9.4c van de specificatie, het voorbeeld in `examples/item_episode_with_facts.json`.

Bewust niet: `tvdb` en `imdb` per aflevering (TMDB geeft die alleen via één aanvraag per aflevering,
dat is niet goedkoop), en zoeken op afleveringsnummer via `external_id`.

## 4. Wanneer de server een nummer of datum geeft

Niets wordt geraden. Een aflevering krijgt `episode_external_ids` en `air_date` alleen als alles
hieronder waar is; anders `null`.

1. De serie heeft een toegepaste match. De leesquery houdt de bewaarde waarde tegen
   `applied_provider` en `applied_external_id` van de serie en tegen de huidige nummers van seizoen
   en aflevering. Een andere of afgewezen match en een hernummerd item maken de waarde ongeldig, ook
   als ze nog in de kolom zou staan.
2. Het seizoen is niet 0. De nummering van specials verschilt per catalogus.
3. Elk genummerd item van dat seizoen op schijf bestaat bij TMDB in dat seizoen. Eén onbekend nummer
   (doorlopende nummering, anders geknipte seizoenen, een seizoen dat TMDB niet kent) maakt het hele
   seizoen onbewezen.
4. TMDB geeft het nummer in dat seizoen precies één keer, en op schijf heeft precies één item dat
   nummer.
5. Elk mediabestand van de aflevering noemt seizoen en nummer zelf, zonder tegenspraak tussen naam
   en map, en bevat één aflevering. `S01E01E02`, `S01E01-E02` en `S01E01-02` krijgen niets.
6. Het antwoord van TMDB gaat over het gevraagde seizoen, het nummer is positief en de datum is een
   geldige kalenderdatum.

Een seizoen dat niet te lezen was (storing, 429 na de begrensde wachtpogingen) laat bestaande,
bewezen waarden staan en verzint er geen bij; de serie komt binnen het uur terug.

Meerdere versies van één aflevering zijn één item met één nummer; `size_bytes` staat per versie.

## 5. Wat de regel niet bewijst

Een andere volgorde binnen hetzelfde aantal afleveringen (dvd-volgorde tegenover uitzendvolgorde) is
aan nummers niet te zien. De server geeft dan het nummer van de TMDB-aflevering op die plek. Daarom
blijft de app datum, speelduur en grootte als onafhankelijk bewijs wegen; het nummer alleen is geen
vrijbrief. Een vergelijking met de speelduur van TMDB aan de serverkant is een mogelijk vervolg.

## 6. Opslag, bestaande bibliotheken en belasting van TMDB

- Migratie `0041`: één nullable kolom `media_items.provider_episode` (jsonb) met waarde en herkomst.
  Geen tabel, geen backfill in SQL. `size_bytes`, `bitrate_bps`, `color_transfer` en `dovi_profile`
  staan al in de database.
- Geen nieuwe aanvraag bij TMDB: het nummer en de datum komen uit de seizoensaanvraag die de ronde
  al doet voor titels en stills (één per seizoen).
- Bestaande afleveringen: de ronde gaat naar 5 en loopt gematchte series één keer na. Films worden
  daarvoor niet opnieuw opgehaald. Kosten: per serie één detailaanvraag plus één per seizoen, in
  dezelfde seriële ronde met dezelfde 429-afhandeling en dezelfde stop na vijf fouten achter elkaar.

## 7. Risico's voor de review

- Regel 3 is streng: een aflevering die TMDB nog niet kent, haalt de nummers van haar hele seizoen
  weg tot TMDB haar kent (herhaling na een week).
- Het eerste antwoord na de upgrade bevat de nieuwe velden nog als `null` tot de naloopronde klaar
  is.
- De nieuwe waarde verandert `updated_at` van de aflevering, niet haar identiteit of kijkstatus.

## 8. Buiten dit voorstel

- De Flutter-app (`lib/`) leest de velden nog niet; dat is het vervolg onder A-26.
- De volledige premièredatum uit een `.nfo` (`premiered`, nu alleen het jaar): vraagt een nieuwe
  kolom door de veldlagen van de metadata (bron, override, afwijzen) en een herlezing van alle
  sidecars. Dat is meer dan een leesveld en blijft een eigen vervolg.
- `tvdb` en `imdb` per aflevering.
