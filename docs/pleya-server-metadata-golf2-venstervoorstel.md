# Venstervoorstel: metadata golf 2 op Pleya Server

Roadmap: C-08 (S28.3 tot en met S28.9). Geraakt pakket: de app-aansluiting van golf 2 (mappers en
schermen), het vervolg.
Register: regels S28.3 tot en met S28.9 in [de masterlijst](PLEYA-SERVER-MASTERLIST.md).

**Status: het venster voor precies dit voorstel is open** (23 december 2026, geopend door de regie
volgens punt 2 van het [mandaatbesluit](DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden), niet
door Michel persoonlijk; vastgelegd in de masterlijst, sectie "Scoped venster metadata golf 2").
Scope uitsluitend de velden en routes uit hoofdstuk 3, zuiver toevoegend. Deze golf raakt rechten en
is daarom aanvalsgericht gereviewd
([pariteitsplan](plans/2026-12-22-server-pariteit/PLAN.md), golf 2;
[besluit](DECISIONS.md#dec-xxx-server-pariteit)): het vensteroordeel was in elke ronde venster open;
de code is in aparte rondes beoordeeld en heeft een eigen oordeel. Al het overige protocol blijft bevroren. De branch
`claude/server-metadata-golf2` (#780) bevat de contractdiff en de servercode, gestapeld op
`claude/server-afleveringsgegevens`, en is op 23 december 2026 gemerged (besluit van Michel van die
dag: niet op de Mac-ronde wachten). **Niet uitgerold; uitrollen gebeurt in een Mac-ronde.** De app
(`lib/`) is niet aangeraakt. Geen NAS-uitrol of release door dit document.

## 1. Aanleiding

Plex en Jellyfin leveren bij een film of serie een publiekscijfer, een titellogo, cast met een
eigen identiteit, studio en tagline, verwante titels en nummers bij andere catalogi. Pleya Server
levert daarvan niets, dus de schermen die de app daarvoor al heeft blijven op een Pleya Server leeg.

## 2. Wat de server nu bij TMDB ophaalt

Stand vóór dit voorstel (`pleya_server/internal/metadata/`, regelnummers van deze branch):

| Aanvraag | Waar | Wat hij bewaarde |
| --- | --- | --- |
| `GET /search/movie` of `/search/tv` | `tmdb.go:215` `Search` | het nummer van de treffer; de alternatieven voor de beheerder |
| `GET /movie/{id}` of `/tv/{id}` met `append_to_response` | `tmdb.go:311` `Details` | samenvatting, genres, kijkwijzer, verwijzing naar poster en achtergrond |
| `GET /tv/{id}/season/{n}`, één per seizoen | `tmdb_episodes.go:38` `SeasonEpisodes` | titel, tekst, still, nummer en uitzenddatum per aflevering |
| `GET /movie/{id}/images` | `tmdb_images.go:27` `Images` | niets; alleen op verzoek van de beheerder in het artworkscherm |
| afbeelding van het beeldadres van TMDB | `tmdb.go:377` `Image` | poster, achtergrond en still in de artworkcache (`provider_artwork`) |

Personen kwamen tot nu toe alleen uit een `.nfo`; TMDB leverde er geen. Dat blijft de regel waar
een `.nfo` cast of makers noemt ([DEC-153](DECISIONS.md) punt 3 geldt ongewijzigd): TMDB vult
`people` alleen voor een titel zonder `.nfo`, of met een `.nfo` zonder cast en makers.

**Wat dit voorstel extra vraagt.** Alle gegevens van hoofdstuk 3 zitten in het antwoord op de ene
detailaanvraag die de ronde toch al deed, zodra `append_to_response` vier onderdelen meevraagt
(`credits`, `images`, `external_ids`, `recommendations`; `tmdb_facts.go:14`, `tmdb.go:320`). Het
antwoord wordt groter en blijft onder de bestaande grens van 2 MiB.

| Gegeven | Extra aanvraag |
| --- | --- |
| publiekscijfer, tagline, originele titel, studio's, landen | geen: velden van het detailantwoord |
| IMDb- en TVDB-nummer | geen: `external_ids` in hetzelfde antwoord |
| cast en crew met persoonsnummer | geen: `credits` in hetzelfde antwoord |
| verwante titels | geen: `recommendations` in hetzelfde antwoord |
| titellogo | geen JSON-aanvraag (`images` in hetzelfde antwoord); wel **één afbeelding per titel**, in de bestaande ronde (`runner.go:301`), naast poster en achtergrond |
| castfoto's | **één afbeelding per persoon.** Niet gebouwd, zie hoofdstuk 7 |
| biografie, geboortedatum van een persoon | **één aanvraag per persoon** (`/person/{id}`). Niet gebouwd, zie hoofdstuk 7 |

## 3. De wijziging

Uitsluitend toevoegend: nieuwe optionele velden, twee nieuwe routes onder een capability, en de
waarde `producer` in twee enums: de open antwoord-enum `PersonRole`, en de gesloten aanvraag-enum
`MetadataOverridePerson.role` (een server mag daar meer aannemen; een oudere webbundel kan een lijst
met een producent niet opnieuw opslaan). `null` en afwezig betekenen overal "onbekend".

| Veld of route | Vorm | Herkomst | `null` of afwezig betekent |
| --- | --- | --- | --- |
| `Item.audience_rating` | `{ value, votes, source }`; `value` tot en met 10 op één decimaal, `votes` minstens 1, `source` open enum met `tmdb` | `vote_average` en `vote_count` van TMDB | onbekend, of geen enkele stem; nooit "slecht beoordeeld" |
| `Item.tagline` | tekst, hooguit 500 tekens | `tagline`, in de taal van de server | de bron heeft er geen in die taal |
| `Item.original_title` | tekst | `original_title` (film) of `original_name` (serie) | onbekend |
| `Item.studios` | lijst namen, hooguit tien | `production_companies` | onbekend |
| `Item.countries` | lijst ISO 3166-1 alpha-2-codes, hooguit tien | `production_countries`, bij een serie zonder die lijst `origin_country` | onbekend |
| `Artwork.logo_id` | id voor `GET /artwork/{artwork_id}` | `images.logos`: taal van de server, anders Engels, anders taalloos; alleen rasterbeelden | de server heeft geen logo |
| `ExternalIds.imdb` | `tt` plus cijfers | `external_ids.imdb_id` van TMDB | onbekend; zie de eerlijkheidsregel hieronder |
| `ExternalIds.tvdb` | geheel getal | `external_ids.tvdb_id` van TMDB (alleen series) | onbekend |
| `Person.external_ids` | `{ tmdb }`, een persoonsnummer | `credits` van de toegepaste match, alleen als geen `.nfo` de cast levert; alleen op het detail, in lijsten is zo'n `people` `null` | de naam komt uit een `.nfo` of een handmatige lijst; geen persoonspagina |
| `PersonRole` waarde `producer` | open enum | crew met de functie "Producer" | n.v.t.; een client die de rol niet kent laat de persoon weg |
| `GET /items/{item_id}/related` | pagina items | zie hoofdstuk 5 | lege lijst: geen match, geen aanbevelingen of geen treffers |
| `GET /people/{person}/items` | pagina items, `person` is `tmdb:<getal>` | `people` van de eigen titels | lege lijst: geen zichtbare titel met dat nummer |
| `capabilities.related_items`, `capabilities.person_items` | boolean | de server | de route bestaat niet; niet aanvragen |

Naamgeving volgt het bestaande contract: `external_ids` met een sleutel per provider, `*_id` voor
artwork, capabilities per route. De volledige tekst staat in `openapi.yaml` en in hoofdstuk 9.4d
van de specificatie; de fixture is `item_movie_with_provider_facts.json`.

**Geen cijfer van critici.** TMDB heeft één cijfer en dat is van het publiek. Het veld heet
`audience_rating`, draagt zijn bron, en er is geen veld dat een criticicijfer suggereert.

**Wat afgeleid of overgenomen is, zegt het contract.**

- `imdb` en `tvdb` zijn overgenomen uit het record van TMDB en niet nagegaan bij IMDb of TheTVDB.
  Het contract zegt dat letterlijk. De filters `external_id` en `applied_external_id` zoeken er
  niet op, zodat een overgenomen nummer nooit de identiteit van een titel bepaalt.
- Het publiekscijfer is dat van de laatste geslaagde ronde en kan achterlopen.
- Verwante titels komen in de volgorde van de titel, niet in die van TMDB: de server bewaart de
  lijst als verzameling.
- Bij een serie is de cast die van het serierecord van TMDB (`credits`), niet de som over alle
  seizoenen (`aggregate_credits`). Regisseurs staan daar bij series zelden in.
- Rollen: "Director" wordt `director`; "Screenplay", "Writer" en "Story" worden `writer`;
  "Producer" wordt `producer`. Uitvoerend en coproducent vallen weg.

## 4. Afbeeldingen

Posters gaan nu als `artwork_id` over de lijn en de client haalt ze op via
`GET /artwork/{artwork_id}`; de server downloadt ze in de ronde van een vast TMDB-adres naar zijn
eigen cache. Het logo volgt precies dat pad: soort `logo` in `provider_artwork` (migratie 0042
verruimt alleen de toegestane soorten), dezelfde rechtencontrole op de bibliotheek van het item,
nooit een TMDB-adres naar de client. Eén verschil: een logo wordt niet op maat geleverd, want een
afgeleide maat is JPEG en zou de doorzichtige achtergrond vullen. De server haalt het op 500 pixels
breed, neemt hooguit 1 MiB aan en levert het ongewijzigd. Mislukt het ophalen, dan komt het logo
pas bij de volgende verversing van de titel opnieuw aan bod; het zet de titel niet zelf terug in de
rij. Een vectorlogo (SVG) neemt de server niet aan.

## 5. Verwante titels: de keuze

Het plan noemt twee wegen: de lijst van TMDB, of eigen genres en personen. Dit voorstel kiest de
lijst van TMDB, om drie redenen. Ze is bewijsbaar aan beide kanten: een titel staat erin als zijn
eigen toegepaste TMDB-nummer op de lijst bij de toegepaste match van de brontitel staat, zonder
vergelijking op titel. Ze kost niets extra: ze zit in het detailantwoord. En genres zijn te grof
(elke komedie lijkt op elke komedie) terwijl een score op gedeelde personen een eigen
weegformule vraagt die nergens aan te toetsen is. De prijs: een bibliotheek waarin weinig titels
elkaars aanbeveling zijn krijgt korte of lege lijsten. De server bewaart hooguit de eerste twintig
aanbevelingen.

## 6. Rechten en privacy

1. De nieuwe velden staan op het item en gaan dus alleen mee waar het item meegaat; elke itemroute
   controleert al de bibliotheek. Het logo heeft dezelfde controle als een poster.
2. Beide routes vragen de catalogus uitsluitend binnen de bibliotheken die de aanvrager mag zien.
   Een titel daarbuiten komt niet voor, ook niet als aantal of als cursor.
3. `GET /items/{item_id}/related` geeft `404` voor een brontitel buiten bereik, zoals elke itemroute.
4. `GET /people/{person}/items` geeft voor een nummer zonder zichtbare titels een lege lijst, nooit
   `404`: het antwoord verraadt niet dat de persoon in een andere bibliotheek voorkomt.
5. `Person.external_ids` is een nummer bij TMDB en verwijst niet naar een bibliotheek of een item.
6. Geen pad, geen bestandsnaam, geen adres bij een provider in enig veld.
7. De server stuurt naar TMDB niets nieuws: hetzelfde titelnummer als voorheen.

## 7. Bewust niet gebouwd

- **Castfoto's (S28.5).** Een portret is één afbeelding per persoon: bij twintig acteurs per titel
  twintig downloads per titel in de ronde. Dat is een aanvraag per persoon en de regie beslist
  daarover. De verwijzing naar het portret wordt wel al bewaard (intern, nooit op de lijn), zodat
  een latere keuze geen tweede naloopronde over alle titels kost. Opties voor de regie: (a) alleen
  de eerste zes acteurs per titel in de ronde, ontdubbeld per persoon; (b) pas ophalen bij de
  eerste aanvraag van een client, begrensd en met dezelfde cache; (c) niet, en de app blijft lenen
  van een andere server. Elk van de drie vraagt een eigen veld (`Person.artwork_id` of
  vergelijkbaar) en een rechtenregel voor een afbeelding die bij meer dan één bibliotheek hoort.
- **Biografie en geboortedatum.** Een aanvraag per persoon bij TMDB. De persoonsroute levert alleen
  titels.
- **Zoeken op `imdb` of `tvdb`.** Zie hoofdstuk 3.
- **De app.** Mappers en schermen zijn de volgende stap; `lib/` is niet aangeraakt. In de
  webinterface is alleen het bewerkscherm voor metadata aangepast zodat een lijst met een producent
  opgeslagen kan worden.

## 8. Opslag, naloop en belasting

- De gegevens staan in de bestaande kandidaatrij per titel (`metadata_candidates.details`), naast
  wat de ronde daar al bewaarde. De leeskant geeft ze alleen door als die rij de toegepaste match
  beschrijft (`store_metadata_facts.go:36`). Daardoor zijn ze na een andere keuze of een afwijzing
  meteen weg, zonder aparte opruimstap. Het logo volgt de poster: het blijft na een andere keuze tot
  de ronde de nieuwe match publiceert, en is na een afwijzing meteen weg.
- Personen lopen door de bestaande veldlaag van `people`, met één eigen voorrangsregel: voor cast
  en makers gaat de `.nfo` vóór TMDB (DEC-153 punt 3). Noemt de `.nfo` van een titel ook maar één
  persoon, dan is de hele lijst die van de `.nfo` en vult TMDB niets aan; er is geen mengvorm per
  persoon. Een handmatige lijst van de beheerder gaat vóór alles. Alleen een lijst van TMDB draagt
  persoonsnummers.
- Een lijst van TMDB gaat alleen op het detail mee. In lijsten van items blijft `people` voor die
  titels `null`, zoals vóór dit voorstel: anders groeit elke pagina met tot ruim 3 kB per titel.
  `people: null` in een lijst betekent dus "niet meegeleverd" en niet "geen cast": alleen het detail
  is daarover gezaghebbend, en een client overschrijft een detail nooit met een lijstitem.
- De nieuwe velden worden apart van de bestaande ingelezen: wijkt één type in het antwoord van TMDB
  af, dan kost dat alleen de nieuwe gegevens en blijft de match werken. Wat een eerdere ronde aan
  cast en logo plaatste blijft dan staan: onleesbaar is onbekend, geen bewijs van afwezigheid.
- Bestaande titels: de ronde krijgt een nieuw rondenummer (6), waardoor elke gematchte film en
  serie één keer opnieuw langs komt, in de bestaande hervatbare ronde (vijftig per keer, met de
  bestaande pauzes en de stop na vijf fouten op rij). Per titel is dat één detailaanvraag en hooguit
  één logo; voor een serie ook de bestaande aanvraag per seizoen.

## 9. Risico's

1. **Tijdelijk leeg na een storing.** Mislukt een verversing, dan zijn cijfer, tagline, studio's,
   landen en de nummers `imdb` en `tvdb` leeg tot de volgende geslaagde ronde; de match, het logo
   en de cast blijven. Het contract zegt dat. De oorzaak is de keuze om geen bewijs te tonen zonder
   rij die zegt onder welk nummer het is opgehaald.
2. **Eenmalige golf over de hele catalogus** na de update, zie hoofdstuk 8.
3. **Geen persoonsnummers bij een `.nfo`-cast.** De cast van een titel met een `.nfo`-cast verandert
   niet, en draagt dus geen nummers: zo'n titel staat op geen persoonspagina. Een titel zonder
   `.nfo`-cast krijgt na de naloop de cast van TMDB. Haalt iemand de cast later uit de `.nfo`, dan
   blijft de oude lijst staan zoals dat nu al gaat; TMDB vult dan niet vanzelf aan.
4. **Persoonsroute zonder index.** De opzoeking op persoonsnummer leest de `people` van alle films
   en series binnen bereik. Voor een huishoudcatalogus is dat verwaarloosbaar; een index kan later
   zonder contractwijziging.
5. **Een client die `producer` niet kent** laat die persoon weg. Dat is de bestaande regel voor een
   open enum; de huidige app en webinterface doen dat.

## 10. Buiten dit voorstel

Trailers en extra's, hoofdstukken, collecties van TMDB, beoordelingen van critici, en alles uit
golf 3 en verder van het pariteitsplan.
