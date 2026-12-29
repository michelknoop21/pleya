# Changelog

Sessie-voor-sessie logboek. Nieuwste bovenaan. Ouder werk staat in
[docs/archive/CHANGELOG-2026-08-07-tot-19.md](archive/CHANGELOG-2026-08-07-tot-19.md) en
[docs/archive/CHANGELOG-tot-2026-08-06.md](archive/CHANGELOG-tot-2026-08-06.md).

## [2026-12-29] Bibliotheken op de telefoon: de rij Recent toegevoegd hoort bij de gekozen bibliotheek

Melding van Michel: op Bibliotheken stonden onder Films andere titels dan op de tab Aanbevolen van diezelfde
bibliotheek. Roadmap A-06.

- **De rij volgt de serverknop.** De kop wisselde mee, de titels niet: de rij las een keer en hield de titels van de
  eerste bibliotheek vast. Nu begint hij opnieuw bij een andere bibliotheek.
- **Geen collecties in de rij.** Plex stuurt die tussen de films mee. De rij leest door tot er 12 titels zijn,
  over hoogstens 5 pagina's van 24.
- **De rij ververst** als de tab of het scherm weer in beeld komt. Tot het antwoord er is, en als het mislukt, blijft
  de oude rij staan. Een leeg antwoord telt ook als mislukt, omdat Pleya Server een storing zo meldt.
- **Niet gewijzigd:** bij series toont Bibliotheken nieuwe series en Aanbevolen op Pleya Server nieuwe afleveringen,
  en het label NEW ontbreekt op deze kaarten. Op Jellyfin en Emby vraagt Aanbevolen een andere lijst op, waar
  bekeken titels uit kunnen vallen; daar kunnen de rijen ook bij films verschillen (niet op een server gemeten). Beide staan als vraag in
  [VOOR-MICHEL](plans/2026-12-21-pleya-afmaken/VOOR-MICHEL.md) (V46 en V47).
- Unified impact: gedeeld telefoonscherm voor elke soort server; server, protocol en clients zijn ongemoeid.

## [2026-12-28] Kleine verbeteringen met een ja, tweede reeks: downloads over mobiel, externe spelers en Emby op de privacypagina

REL-7 in het [plan voor alles wat open staat](plans/2026-12-28-alles-open/PLAN.md), tweede reeks. Roadmap A-08, A-24
en E-04; A-06 en A-17 voor de twee punten die niet gebouwd zijn. De antwoorden staan in [ANTWOORDEN](plans/2026-12-28-alles-open/ANTWOORDEN.md#app-36): App 16,
17, 20, 21 en 35.

- **Downloads over mobiel: ondertitels wel, plaatjes wachten op wifi (App 20, V38).** Staat "Alleen via wifi
  downloaden" aan en is de verbinding mobiel, dan haalt Pleya van een titel die al gedownload is alleen de
  ondertitels nog op. Poster, achtergrond, logo en hoofdstukbeelden wachten op wifi of een kabel en komen dan vanzelf.
  Dat geldt in de drie paden die aanvullen: na het einde van de video, na herstel bij de start en bij het herstellen
  van ontbrekende plaatjes. Welke titels wachten staat in de voorkeuren en overleeft een herstart. Een titel gaat
  pas van die lijst als elk plaatje er is of de server zegt dat het niet bestaat (404 of 410). Mislukt een ronde, of
  antwoordt de server met 401, 403, 429 of 5xx, dan komt hij bij de volgende terug. De lijst gaat niet mee in iCloud
  of een export. Komt wifi terug terwijl een ronde op mobiel loopt, dan draait de ronde daarna nog eens. Een verbinding die
  niet als mobiel gemeld wordt (vpn, onbekend) wacht niet, gelijk aan de bestaande regel voor video.
- **Externe spelers: de tussenkoppen staan boven de kaart (App 21, V45).** Speler selecteren en Aangepaste spelers waren rijen
  in de kaart van de schakelaar. Ze staan nu boven een eigen kaart, zoals op de andere instelschermen. De rijen en
  hun volgorde zijn gelijk; de schakelaar houdt de focus als hij de lijsten opent.
- **Emby op de privacypagina (App 35, V35).** De pagina noemt Emby naast Plex en Jellyfin, op dezelfde plekken en met
  een eigen blok. Er staat wat de app doet (DEC-141): inloggen op de eigen Emby-server met naam en wachtwoord,
  dezelfde gegevens als bij Jellyfin, afspelen tussen toestel en server. Emby heeft geen Quick Connect en de app
  gebruikt Emby Connect niet; dat staat er zo. De pagina bestaat alleen in het Engels en draagt de datum van 28 december 2026. De site is niet uitgerold en
  de tekst valt onder de juridische toets (bijlage 10 van het dossier).
- **Niet gebouwd: de donkere waas hoger laten beginnen (App 16, V30).** Een eerste versie schoof op Home het begin
  van de waas naar de bovenkant van de titel en is teruggedraaid. Alleen hoger beginnen maakt de titel op een licht
  filmbeeld niet leesbaar (gemeten op de kaart van 361 bij 329: 1,0 tot 1,8 op 1, nodig is 4,5), terwijl elk
  filmbeeld op de telefoon wel donkerder wordt. Leesbaar vraagt een dichtere waas achter de titel (ongeveer 0,55,
  zoals de lichte waas). Dat verandert het uiterlijk en staat in geen ontwerp: de keuze staat bij V30 in
  [VOOR-MICHEL](plans/2026-12-21-pleya-afmaken/VOOR-MICHEL.md), met beelden voor en na uit een Mac-ronde. Op de
  titelpagina begint de waas al boven de titel.
- **Niet gebouwd: gewone letters bij een wit filmlogo in het lichte thema (App 17, V31).** De app weet niet of een
  logo wit is. Een logo is een adres van een plaatje op de server; geen enkele backend zegt welke kleur het heeft en
  de app bekijkt nergens de pixels van een plaatje. Het antwoord vraagt dus een van drie dingen, en dat is een keuze:
  in het lichte thema altijd de titel in letters tonen (klein, maar dan verdwijnt ook elk donker of gekleurd logo),
  de kleur van het logo zelf meten (nieuwe beeldanalyse, op elke plek die een logo toont: de kaart van Home, het
  billboard op tv en iPad gekanteld en de titelpagina's), of de server de kleur laten meesturen (alleen Pleya Server,
  en het contract is bevroren). De keuze staat bij V31 in
  [VOOR-MICHEL](plans/2026-12-21-pleya-afmaken/VOOR-MICHEL.md).
- Bewijs: gerichte tests, per gebouwd punt een controle die zonder de wijziging faalt. Geen referentiebeeld gewijzigd
  of toegevoegd. Niet gedraaid: Pleya Verify en beeld, op geen enkel platform; de rijen staan in de
  [toestelcontroles](unified-2026-closure.md#toestelcontroles-van-bundel-1-21-tot-en-met-23-december-2026).
- Unified: App 20 zit boven de backends en geldt voor Plex, Jellyfin en Emby, lokaal en Pleya Server gelijk; de test
  loopt alle vier de backends langs. App 21 is een gedeeld scherm zonder backendverschil. App 35 raakt de app
  niet.

## [2026-12-28] Volgende aflevering op Pleya Server: aanvulling op #921

Roadmap A-12. Het herstel zelf staat in de regel hieronder en in het
[verslag van #921](reports/2026-12-28-pleya-server-next-episode.md); dit is wat PR #922 daar bovenop legt. Unified
impact: het gedeelde pad van de speler verandert niet.

- **Een mislukte leesronde.** Kwam een pagina met afleveringen niet aan, dan gaf de lezing stil een korte lijst en
  bewaarde de speler die voor de hele speelsessie: een seizoen overgeslagen (na seizoen 1 direct seizoen 3), of geen
  volgende aflevering meer, ook niet nadat de server weer antwoordde. Nagebootst op main na #921. De lezing voor de
  wachtrij gooit nu een fout, zoals Jellyfin dat doet. De speler bewaart dan niets en leest bij de volgende aflevering
  opnieuw. Binnen dezelfde aflevering wordt niet opnieuw geprobeerd; die aflevering heeft dan geen knop en geen
  kaart. De start van het afspelen wacht nergens op.
- **Het gemelde pad getest.** De eigenaar bevestigde zijn geval: Apple TV, via Pleya Server, gestart vanuit Verder
  kijken. `test/screens/tv/tv_continue_watching_next_episode_test.dart` drukt kort Select op de kaart in het echte
  tv-overzicht, met één en met twee bronnen; de speler zelf wordt niet opgebouwd. Waarom hij het pas in build 474
  zag staat niet vast.
- **Meer tests.** `test/pleya_server/pleya_server_next_episode_test.dart`: Verder kijken, de seizoensgrens, een
  bekeken aflevering, een ontbrekend afleveringsnummer, een aflevering die de server het profiel niet toont, 360
  afleveringen in één leesronde, en twee bronnen met Pleya Server als gekozen bron.
  `test/services/episode_navigation_backends_test.dart`: Plex en een lokale map op hetzelfde pad; die werkten al.
- **Bekend.** Pleya Server geeft de app geen uitzenddatum per aflevering, dus Specials komen na de gewone seizoenen.
  Sinds #921 geldt dat ook als Pleya Server de gekozen bron van een titel met twee bronnen is: na de laatste gewone
  aflevering volgt de eerste Special, waar eerst niets volgde. Nu vastgelegd in een test; of doorspelen in de
  Specials gewenst is, is een vraag voor de eigenaar.
- **Pleya Verify.** Nieuw scenario `tvos.player.next-episode-continue-watching`, met een nieuw id `player.next_item`
  op de knop voor het volgende item. Geschreven en door `verify validate`, **niet gedraaid**: geen simulator in deze
  omgeving. Niet op een toestel bekeken. Het scenario en de toestelproef staan in de
  [toestelcontroles](unified-2026-closure.md#toestelcontroles-bundel-1).

## [2026-12-28] Volgende aflevering op Pleya Server

- Bij rechtstreeks afspelen van een aflevering op Pleya Server kon de speler geen vorige of volgende aflevering bepalen, hoewel die in de serie aanwezig waren.
- Pleya Server vult nu de lokale afleveringswachtrij met alle afleveringen in de gedeelde kijkvolgorde. Dit herstelt ook de beschikbaarheid van de afleveringsbediening op de Apple TV; de fysieke toestelproef blijft open.
- Een expliciete shufflewachtrij behoudt haar volgorde, ook in de gedeelde speler. Zelfde bronkeuze, geen serverprotocolwijziging.

## [2026-12-28] Vier kleine verbeteringen met een ja: wachtende start, Zoeken, taallijst en afmeldvraag

REL-7 in het [plan voor alles wat open staat](plans/2026-12-28-alles-open/PLAN.md), eerste reeks. Roadmap A-12 en
A-13. De antwoorden staan in [ANTWOORDEN](plans/2026-12-28-alles-open/ANTWOORDEN.md#app-36): App 14, 15, 18 en 19.

- **Een wachtende start vervalt op een andere pagina (App 15, V29).** Druk je op Afspelen en antwoordt de server nog
  niet, dan start er niets meer als je intussen een andere pagina opent of van tab wisselt. Dat maakt de regel van
  DEC-233 rond, naast de achtergrond, Menu en een andere keuze. Een menu, een sheet, een dialoog en de vraag zelf
  tellen niet als andere pagina. Een tab, een pagina van de tv-schil of een pagina die de startpagina helemaal
  bedekt beëindigt de start meteen, zodra de startpagina uit beeld is. Een pagina die haar niet bedekt wordt gezien
  zodra de server antwoordt en anders binnen 5 seconden. Bekend gat: ligt er op zo'n niet-dekkende pagina nog een
  dialoog of sheet, dan start de speler toch. Vandaag is dat vrijwel niet te bereiken.
- **Zoeken zegt dat er iets kan ontbreken (App 18, V33).** Is na de tweede poging nog niet zeker of de uitslag
  compleet is, of mislukt die poging, dan staat er een regel bij de resultaten. Op tv is het dezelfde regel als in de
  kijklijst (`TvCoverageNotice`, nu gedeeld), zonder focusstop. De tekst is eigen: de zin van de kijklijst noemt een
  server die niet bereikbaar was, en dat is hier niet de oorzaak. Is er niets gevonden, dan staat de regel in plaats
  van de zin dat je servers de titel niet hebben.
- **De lijst met serievoorkeuren is vol (App 14, V44).** Taal en ondertitels zegt onder de lijst dat een nieuwe
  keuze de oudste verdringt, zodra de opslag geen ruimte meer heeft. De grens geldt voor alle profielen samen; de
  regel zegt dat en staat er alleen als het profiel zelf serievoorkeuren heeft. Bij de grens in bytes kan er net
  iets wegvallen voordat de regel verschijnt.
- **De afmeldvraag bij Plex noemt downloads (App 19, V34).** Een zin erbij, in het Nederlands en het Engels; het
  afmelden zelf verandert niet. De 14 andere talen houden hun eigen, oudere zin zonder downloads. Die zin is niet
  onjuist, alleen korter.
- **Niet gebouwd: een audiospoor zonder taalcode op naam onthouden (App 12, V41).** Het is geen kleine bouw: een
  keuze zonder taal telt in de opslag als leeg, en leeg is ook hoe een gewiste keuze wordt bewaard. De regels die
  een keuze over servers delen, samenvoegen en begrenzen vergelijken op taal. Er zijn twee schrijfpaden en twee
  leespaden (speler en bronwissel), Pleya Server bewaart alleen een taal, en de rij in Taal en ondertitels en de
  melding na een keuze tonen een taal. Wat die tonen bij een naam is een keuze voor Michel. Dit vraagt een eigen
  branch met een plan.
- Bewijs: gerichte tests, per punt een controle die zonder de wijziging faalt. Niet gedraaid: Pleya Verify en beeld,
  op geen enkel platform; de vier rijen staan in de [toestelcontroles](unified-2026-closure.md#toestelcontroles-van-bundel-1-21-tot-en-met-23-december-2026).
- Unified: de vier punten zitten in gedeelde code boven de backends en gelden voor Plex, Jellyfin, lokaal en Pleya
  Server gelijk; de afmeldvraag is er alleen voor Plex-accounts.

## [2026-12-28] Een geleende verbinding is alleen kijken; twee schakelaars vragen een pincode

Roadmap A-02 (REL-4 in het [plan voor alles wat open staat](plans/2026-12-28-alles-open/PLAN.md)). Besluit:
[DEC-240](DECISIONS.md#dec-xxx-open-vragen-beantwoord-door-de-regie), App 7 en App 8 (K3, K4 en K5 uit het
[A-02-plan](plans/2026-12-22-a-02-rechten/PLAN.md#keuzes-voor-michel)); gedelegeerd door Michel op 28 december 2026,
terug te draaien.

- **Opnames (K5).** Met een geleende verbinding zie je de geplande opnames en de regels, maar maak, wijzig, wis of
  annuleer je er geen, en laat je de regels niet opnieuw beoordelen. De knoppen staan er dan niet; een tik op een
  opname of regel zegt dat het een geleende verbinding is. De app stuurt zo'n verzoek ook niet naar de server. Wie een
  eigen verbinding heeft, ook als gedeelde kijker of als lid van een Plex Home, beheert zijn opnames als voorheen. Dat
  geldt per verbinding: een Plex Home-profiel met daarnaast een geleend account houdt het beheer op de server van zijn
  eigen account. Een server die het eigen en het geleende account allebei bereiken is op dat profiel alleen kijken.
- Geleend is wat de app al zo noemt: elk Plex-account dat een profiel anders dan als Plex Home-profiel heeft. Een
  lokaal profiel dat zelf bij Plex inlogt valt daar ook onder en beheert op dat profiel dus geen opnames; het Plex
  Home-profiel van dat account wel. Dat volgt uit de bestaande definitie en staat op de toestelronde.
- **Kinderprofiel (K3), een drempel.** Uitzetten in Instellingen > Big P vraagt de pincode van een profiel met
  pincode op dit toestel; zijn er meer, dan kies je eerst van wie. Heeft geen profiel een pincode, dan blijft de
  schakelaar vrij en staat dat erbij. Aanzetten vraagt niets. Dit is wat het besluit letterlijk vraagt; K3 geldt
  daarmee als drempel en nog niet als af. Het vervolg is een vraag voor Michel.
- **Profielkeuze bij opstart (K4).** Uitzetten vraagt de pincode van het actieve profiel, als dat er een heeft.
  Aanzetten vraagt niets. Instellingen herstellen en importeren vragen dezelfde pincode zolang de schakelaar aanstaat.
- Bewijs: gerichte tests met per regel een controle die zonder de wijziging faalt. Voor K4 staan er Pleya
  Verify-scenario's voor iOS en tvOS (`ios.settings.profile-choice-pin`, `tvos.settings.profile-choice-pin`):
  geschreven en door de validator, nog niet gedraaid (de cloudomgeving heeft geen simulator), dus zonder beeld. K3 en
  K5 dekt Verify niet (de fixture heeft geen taalmodel, geen DVR en geen geleende Plex-rij). Niet op een toestel
  bekeken; de punten staan in de acceptatielijst.
- Unified impact: K5 geldt voor elke backend, maar alleen Plex heeft een DVR; Jellyfin, Emby, Pleya Server, de lokale
  map en Pleya Share bieden geen opnames aan. K3 en K4 staan boven de backends. De pincode van een Plex Home-profiel
  controleert plex.tv, dus die vraagt internet; een lokale pincode niet. Pleya Server-profielen hebben geen pincode.

## [2026-12-28] Bronnen beheren: een kaart om de lijst, niet twee

Roadmap A-24. Melding van Michel met een schermbeeld van de iPhone ("Plex-servers beheren").

- De lijst met bronnen stond in een kaart met een tweede kaart eromheen: twee randen, de binnenste ingesprongen. De
  pagina stopte de lijst, die zelf al een kaart was, nog eens in een kaart. Zonder bronnen stond de uitleg ook in een
  kaart.
- De rijen zijn nu rechtstreeks rijen van de pagina, in een kaart; de uitleg bij een lege lijst staat los op de pagina.
- Geldt voor alle soorten van dit scherm: Plex, Jellyfin, Emby, Pleya Server en de bronnen op dit toestel.
- Apple TV: dezelfde rijen in dezelfde volgorde; de pagina is daar een eigen pagina, niet inline.
- Niet op een toestel bekeken; geen Pleya Verify-scenario raakt dit scherm.
- Unified impact: alleen presentatie, geen backend- of bronpad geraakt.

## [2026-12-28] Een serie staat een keer in Taal en ondertitels, en wissen wist alles

Roadmap A-12. Vervolg op [DEC-239 (seriekeuze gedeeld)](DECISIONS.md#dec-xxx-seriekeuze-gedeeld), lid 6.

- Had de ene server een audiotaal en koos je op Pleya Server alleen een ondertitel, dan stond de serie drie keer in de
  lijst, een keer zonder titel. Wissen liet een regel staan en de gewiste regel kwam bij afspelen terug.
- De regels van een serie zijn nu een rij met titel, die de hele keuze toont. Wissen haalt ze allemaal weg en vraagt
  elke Pleya Server van de rij zijn deel te wissen.
- Een Pleya Server die het toestel niet meer kent of die nu een ander account heeft, wordt bij wissen overgeslagen:
  de rij is dan toch te wissen. Een bekende server die weigert of nog niet antwoordde houdt de rij tegen, met de
  bestaande melding.
- Een keuze op Pleya Server neemt de regel van de andere kopie mee met wat nog klopt, ook bij een tweede en derde
  keuze. De andere kopie leest de taal die niet veranderde dus ook zonder de nummers van de serie.
- De detailpagina bewaart voor een Pleya Server die de keuze zelf bijhoudt alleen het gekozen veld, net als de speler.
- Blijft: kiest de andere kopie iets anders nadat op Pleya Server gekozen is, dan staat de keuze van de Pleya Server
  apart tot die server de serie weer afspeelt. Wie dan alleen de andere rij wist, krijgt die keuze bij afspelen terug.
  Wat een Pleya Server zelf bewaart zonder keuze op dit toestel, blijft een eigen rij.
- Niet op een toestel geprobeerd; geen Pleya Verify-run (het scenario kan geen seriekeuze klaarzetten).
- Unified impact: geldt voor elke serie die op meer dan een server staat; alleen Pleya Server bewaart een deel.

## [2026-12-27] Pleya Server krijgt alleen de taalkeuze die je net maakte

Roadmap A-12. Vervolg op [DEC-239 (seriekeuze gedeeld)](DECISIONS.md#dec-xxx-seriekeuze-gedeeld), lid 8.

- Koos je op Pleya Server alleen een ondertitel, dan ging de audiotaal van de andere kopie van de serie mee naar de
  server en kwam ze ook op het toestel voor de keuze van de server te staan. Nu gaat alleen het gekozen veld naar de
  server; wat de server voor het andere veld heeft blijft gelden. De andere kopie houdt haar eigen keuze.
- Een keuze die niet verstuurd kon worden, gaat met de volgende keuze in dezelfde aflevering mee.
- Onder de nummers van de serie blijft staan wat de andere kopie koos: een ondertitel kiezen op Pleya Server wist de
  audiotaal van de andere kopie niet.
- Niet gebouwd, beschreven in de PR: bescherming tegen een toestel op een oudere build dat via iCloud keuzes laat
  vervallen, en een melding in Taal en ondertitels als de oudste keuzes wegvallen.
- Niet op een toestel geprobeerd.
- Unified impact: alleen Pleya Server bewaart de keuze zelf; Plex, Jellyfin en lokaal veranderen niet.

## [2026-12-27] Jellyfin onthoudt een taalwissel via de bronlijst

Roadmap A-12. Bijvangst van de melding over de audiotaal per serie.

- Levert de server de sporen (bij transcoderen, of als de speler er maar een toont), dan loopt een wissel via de
  bronlijst. Plex en Pleya Server onthielden die keuze, Jellyfin niet: de volgende aflevering begon weer in de oude taal.
- Elke bron behalve Plex geeft de wissel nu door langs hetzelfde pad als een wissel in het geluidsmenu van de speler.
- Niet gebouwd, met reden in de PR: een spoor zonder taalcode onthouden, en een extra spoorkeuze via Pleya Server bij
  direct afspelen.
- Niet op een toestel of tegen een echte Jellyfin-server geprobeerd.
- Unified impact: Plex en Pleya Server ongewijzigd; Jellyfin en Emby krijgen het gedrag dat die twee al hadden.

## [2026-12-27] Een taalkeuze op Pleya Server blijft bewaard als de server even niet bereikbaar is

Roadmap A-12. Reparatie, gevonden bij de melding over de audiotaal per serie.

- Koos je een audiotaal of ondertitel terwijl de app de server op dat moment niet als bereikbaar zag, dan werd de keuze
  niet bewaard en gold ze ook niet voor de volgende aflevering.
- Nu wordt de keuze altijd op het toestel bewaard en geldt ze voor de rest van de kijksessie. Naar de server gaat ze bij
  de volgende keuze, zodra de server weer bereikbaar is.
- Niet op een toestel geprobeerd.
- Unified impact: alleen Pleya Server heeft deze controle; Plex, Jellyfin en lokaal veranderen niet.

## [2026-12-27] De taal die je voor een serie kiest geldt ook op de andere server

Roadmap A-12. Besluit: [DEC-239 (seriekeuze gedeeld)](DECISIONS.md#dec-xxx-seriekeuze-gedeeld).

- **Melding:** bij een Nederlandse serie het geluid op Nederlands gezet, en de volgende aflevering stond weer op Engels.
  Nagebootst: staat dezelfde serie op twee servers en speelt de volgende aflevering via de andere, dan vond Pleya de
  keuze niet terug en koos de profieltaal.
- **Nu:** de keuze voor audio en ondertitels wordt ook bewaard onder het TMDB- of TVDB-nummer van de serie. De andere
  kopie leest hem daar. Zonder nummer, of met alleen dezelfde titel en hetzelfde jaar, wordt niets gedeeld.
- De keuze blijft binnen je Pleya-profiel. Een keuze die op een Pleya Server is gemaakt, hoort daar bij het account dat
  haar maakte. In Taal en ondertitels staat de serie een keer; wissen haalt de keuze overal weg.
- Audio en ondertitels worden per veld samengevoegd: een latere keuze voor alleen ondertitels wist de audiotaal niet.
- Heeft Pleya Server zelf al een keuze voor de serie, dan blijft die gelden; alleen wat de server niet heeft wordt
  aangevuld. Naar de server gaat pas iets als je daar zelf kiest.
- Spreken de nummers elkaar tegen (zelfde TVDB-nummer, ander TMDB-nummer), dan wordt er niet gedeeld.
- De grens van honderd onthouden keuzes telt keuzes, niet regels, en de ruimte heeft een eigen grens. De keuze die je
  net maakte blijft altijd staan. Bij heel veel series vallen de oudste keuzes weg, zonder melding: staan al je series
  op twee servers, dan blijven er ongeveer vijftig over.
- Afspelen en kiezen wachten niet op het nummer. Komt het antwoord later, dan wordt de keuze alsnog gedeeld, of van de
  andere kopie overgenomen en toegepast. De detailpagina leest en schrijft met dezelfde nummers.
- Een overgenomen keuze gaat ook naar de serie-instelling op Plex, zodat een getranscodeerde stream haar volgt. Een
  spoor dat je in die aflevering zelf koos, wordt nooit teruggezet.
- Grens: kiest de server het spoor voor het openen en zijn de nummers er nog niet, dan geldt de keuze van de andere
  kopie pas bij de volgende start.
- Niet op een toestel geprobeerd.
- Unified impact: de seriekeuze volgt de serie over Plex, Jellyfin, Emby en Pleya Server heen.

## [2026-12-27] De app geeft zijn plaats op Pleya Server terug en zegt het als de grens bereikt is

Roadmap C-05 (S14.8). App-kant van het [venstervoorstel](pleya-server-streamsessie-venstervoorstel.md), hoofdstuk 8.
Alles hieronder geldt tegen een server met `capabilities.stream_session_end`; zonder die vlag blijft alles zoals het was.

- Stopt een titel, dan geeft de app zijn streamsessie meteen terug. Een andere kwaliteit of ander geluid van dezelfde
  versie houdt haar vast, en een antwoord dat de speler niet gebruikt gaat ook terug. Na een profielwissel gebeurt dat
  met het account dat de sessie opende.
- De app laat elke dertig seconden weten dat hij kijkt. Na zeven minuten onafgebroken pauze stopt hij daarmee, tot de
  kijker hervat.
- Neemt de server de sessie weg tijdens het kijken, dan opent de speler de titel een keer zelf opnieuw op dezelfde plek,
  met dezelfde sporen. Op pauze wacht hij daarmee tot de kijker hervat of zoekt. Na vijf minuten gewoon afspelen mag het
  opnieuw; anders stopt de speler met een melding en een knop om het nog eens te proberen.
- Een antwoord van de server dat pas komt als de kijker al een andere titel of kwaliteit koos, telt niet meer: die titel
  wordt niet als bekeken gemeld en de speler sluit niet.
- Kijken er al zoveel toestellen als de server toelaat, dan start de titel niet. De melding noemt het aantal, in alle
  talen, en is met de afstandsbediening te sluiten. Een omzetting die al gestart was wordt gestopt.
- Downloads blijven op het accesstoken.
- Unified impact: alleen de bron Pleya Server; Plex, Jellyfin en lokale bestanden veranderen niet.

## [2026-12-27] Pleya Server en Pleya Web: de grens voor streams telt toestellen die kijken

Roadmap C-05 (S14.8). [DEC-238 (streamsessie per toestel)](DECISIONS.md#dec-xxx-streamsessie-teruggeven-en-vervangen), binnen het
scoped venster van 27 december 2026.

- Contract: `DELETE /auth/stream-session/{stream_session_id}` (`endStreamSession`), de vlag
  `capabilities.stream_session_end`, de nieuwe alinea over de grens en het antwoord `429` bij `createStreamSession`, en de
  beschrijving van `max_stream_sessions`. Geen migratie.
- Server: de grens telt toestellen die kijken. Een toestel dat al kijkt krijgt zijn volgende sessie altijd, tot acht per
  toestel. Een toestel dat drie minuten geen sessie gebruikte maakt plaats als een ander wil kijken; een toestel dat
  kijkt nooit. De server controleert een sessie eerst en legt dan pas gebruik vast, en de telling leest alle sessies.
  Beëindigt hij sessies voor een nieuwe, dan logt hij alleen het aantal.
- Pleya Web: elke speler houdt een eigen sessie in het geheugen van de pagina, ook bij een omgezette film, gebruikt hem
  elke 30 seconden en geeft hem terug bij sluiten. Na zeven minuten pauze stopt die hartslag. Beëindigde de server de
  sessie van een rustende speler, dan gaat de speler één keer vanzelf verder op dezelfde plek; staat de film op pauze,
  dan pas als de kijker hervat. Is de grens bereikt, dan
  start de speler niet en noemt de melding de grens. De beheerschermen noemen de instelling "Toestellen die tegelijk
  kijken, per gebruiker" tegen een server met de vlag, en houden de oude tekst tegen een oudere server.
- Niet gemerged en niet uitgerold. De app volgt op een eigen branch. Niet gemeten: een echte browser tegen een echte
  server (welke fout het videoelement geeft bij een geweigerde bron, en het vertragen van een tabblad op de
  achtergrond).
- Unified impact: geen; alleen de bron Pleya Server.

## [2026-12-27] Voorstel: de grens voor streams telt toestellen die kijken

Roadmap C-05 (S14.8). [DEC-238 (streamsessie per toestel)](DECISIONS.md#dec-xxx-streamsessie-teruggeven-en-vervangen), vult DEC-051 aan.

- Gemeld: op een server met een lage grens voor streamsessies start de volgende aflevering, maar valt het beeld na
  ongeveer een kwartier weg.
- Michel vroeg op 27 december 2026 om een plan op basis van hoe Jellyfin en Emby het doen. Het voorstel: de sessie per
  bestand blijft, de grens telt toestellen die kijken, een toestel dat al kijkt krijgt de volgende aflevering altijd, en
  een plaats komt vrij door teruggeven of door drie minuten stilte.
- Alleen documenten: het [venstervoorstel](pleya-server-streamsessie-venstervoorstel.md) (vijfde versie), het voorgestelde besluit,
  een nieuwe open regel S14.8 in de masterlijst en een aantekening boven het oudere voorstel voor beheerde
  streamsessies. Geen code en geen wijziging aan `openapi.yaml` in deze stap.
- Een vergeten pauze houdt een plaats hooguit tien minuten bezet: de hartslag stopt na zeven minuten pauze. De grens telt alleen toestellen die een
  streamsessie gebruiken; de nieuwe app en Pleya Web doen dat bij elke manier van afspelen.
- Drie versies zijn aanvalsgericht gereviewd en niet akkoord bevonden; de vijfde is akkoord. Die legt vast dat de
  server eerst de sessie controleert en dan pas gebruik vastlegt, en dat tellen altijd alle sessies leest. Michel zei op
  27 december 2026 ja op de vijf punten die de betekenis van de grens veranderen en koos tien minuten voor de
  pauzetijd. Het venster is daarmee open, op grond van zijn ja, en staat in de masterlijst.
- Unified impact: geen; alleen de bron Pleya Server.

## [2026-12-27] Downloads: een server die de aanmelding weigert of fouten geeft, houdt alleen zichzelf op

Roadmap A-02, vervolg op PR #891.

- **Geweigerde aanmelding:** het wachten telt per account op een server in plaats van per download. Na vijf keer wachten,
  samen 17,5 minuut, krijgt één download de fout "Authenticatie mislukt". De rest van dat account blijft in de wachtrij.
  Pleya vraagt dan elke vijf minuten alleen nog of de aanmelding weer klopt, en gaat vanzelf verder zodra dat zo is. Een
  ander account op dezelfde server gaat gewoon door.
- **Drie echte fouten achter elkaar**, zoals een 403 of 404 op losse titels, stoppen alleen de downloads van die server.
  Andere servers gaan door. Hervatten, Opnieuw proberen en een nieuwe start van de wachtrij werken als voorheen.
- Wisselt het profiel of de aanmelding tijdens het wachten, dan gaat er geen nieuw verzoek uit met de oude aanmelding.
- Unified impact: geldt voor alle servers. Een lokale map kent geen aanmelding. Geen protocol-, server- of
  databasewijziging, geen nieuwe teksten. Geen toestelbewijs.

## [2026-12-27] Plex: een foutpagina telt als hetzelfde antwoord als JSON

Roadmap A-02, vervolg op PR #888.

- Antwoordt Plex op een titel met 401, 403 of 404, dan is er geen bestand, voor een download en voor afspelen. Dat gold al
  bij een leeg antwoord of JSON; bij een HTML-pagina gebruikte Pleya nog het bestand uit de cache.
- Serverfouten, time-outs, een verbroken verbinding en offline werken als voorheen. Wat in de cache staat, blijft daar.
- **Downloads bij een geweigerde aanmelding:** zegt de server dat de aanmelding niet klopt, dan mislukken downloads niet
  meer meteen. Die server wacht, andere gaan door, en na vijf keer wachten is het een fout: "Authenticatie mislukt". Dat
  telt niet als een van de drie echte fouten waarna de wachtrij stopt. Een 404, of een 403 op alleen die titel, blijft
  een echte fout.
- Unified impact: het wachten geldt voor alle servers, de rest alleen voor Plex. Geen protocol-, server- of databasewijziging, geen nieuwe teksten. Geen toestelbewijs.

## [2026-12-27] Pleya Server: een test voor ondertitels las een waarde mee die hij zelf veranderde

Roadmap C-05. Alleen een test; de server verandert niet.

- `internal/transcode/subtitles_test.go`: de achtergrondvraag in de test krijgt haar eigen kopie van de parameters. Met
  `go test -race` faalde die test 60 van de 60 keer, daarna 0 van de 60.
- Unified impact: geen.

## [2026-12-27] Kijklijst: het filter Beschikbaar volgt een wissel van servers

Roadmap A-12. Vervolg op "de kijklijst telt een server die erbij komt, wegvalt of terugkomt meteen mee".

- Met het filter Beschikbaar aan verdween een titel als zijn server werd verwijderd, ook als een andere server hem nog
  had. Zo'n titel moet opnieuw worden opgezocht, maar dat vroeg alleen zijn kaart, en die stond niet meer in beeld.
  Hetzelfde gold voor een server die erbij kwam en voor een lijst die opnieuw werd geladen: die bleef dan leeg.
- Het scherm zoekt nu alles op wat nog niet bekend is, zolang het filter aan staat. Een opzoeking die mislukt, wordt
  niet eindeloos herhaald.
- Een titel die beschikbaar was, blijft tijdens het opnieuw opzoeken op zijn plek staan en verdwijnt pas als niemand hem
  meer heeft. Op Apple TV en Android TV blijft de afstandsbediening daardoor op dezelfde titel. Na een wijziging in de
  zichtbare bibliotheken wordt niets vastgehouden dat nog niet opnieuw is nagekeken.
- Stond de afstandsbediening op de knop van een lege gefilterde pagina, dan gaat ze naar de eerste titel die verschijnt.
- Verdwijnt een titel terwijl op tv zijn menu open staat, dan staat de afstandsbediening na het sluiten op een andere
  titel, of op de knop van de lege pagina.
- Het zoeken stopt als de pagina niet meer in beeld is, het filter uit gaat of een ander profiel wordt gekozen.
- Een opzoeking die mislukte, wordt opnieuw gedaan als er een server bij komt.
- Geldt voor telefoon, tablet en tv; ze delen het scherm.
- Twee bestaande regels kregen een test: een lokale map zonder verbinding telt op een tv-rij en in Alle films niet als
  een server die nog gevraagd moet worden, en een antwoord op een vraag van voor een wijziging in de zichtbare
  bibliotheken telt niet.
- Unified impact: Plex, Jellyfin, Emby en Pleya Server. Een lokale map wordt voor de kijklijst nooit gevraagd.
- Niet bewezen: op een echt toestel of een simulator.

## [2026-12-27] Pleya Web: de service worker keurt het inhoudstype per soort bestand

Roadmap C-05 (S7.7). Opvolging van [DEC-237 (web-app)](DECISIONS.md#dec-xxx-web-pwa).

- De service worker bewaart een schilbestand alleen als het inhoudstype bij het soort bestand past. Tot nu toe weigerde
  hij alleen HTML; een laag voor de server die JSON teruggeeft voor een codebestand kwam nog in de schil.
- Een beeld mag elk beeldtype hebben, omdat een laag voor de server het mag omzetten. Code, stijl en letters hebben een
  vast type.
- Een soort bestand dat niet op de lijst staat komt niet in de schil, en dan wordt er ook niets opgehaald. Een test
  houdt de map `static` in de gaten en CI loopt na de build de hele bundel na (`bun run shell:check`).
- `pleya_web/README.md` zegt nu dat `tests/e2e/pwa.spec.ts` met de hand gedraaid wordt bij een wijziging aan
  `src/service-worker/index.ts`; die tests draaien niet in CI.
- Vier testbestanden van Pleya Server en Pleya Web gebruiken neutrale testtitels. Geen gedrag veranderd.
- Unified impact: geen; alleen de webclient en tests.

## [2026-12-26] Een trage download houdt de andere van die server niet meer op

Roadmap A-02, vervolg op PR #881.

- **Eén trage download:** komt er bij het voorbereiden geen antwoord, dan vraagt Pleya eerst of de server er nog is. Zo ja,
  dan wacht alleen die download en gaan de andere van dezelfde server door. Zo nee, of blijft het antwoord vijf seconden
  uit, dan wacht alles van die server, zoals eerst.
- **Eigen wachttijd:** elke download en elke server wacht de eigen tijd. Een server die later wegviel, wacht niet meer mee
  met een andere.
- **Meer trage downloads:** na twee verschillende trage downloads achter elkaar wacht de hele server een halve minuut,
  zodat andere servers aan de beurt komen. Een trage download gaat daarna achter wat nog niet traag bleek.
- De grens blijft vijf keer wachten achter elkaar, en zonder netwerk telt het niet mee. Wachten, en opgeven na die vijf keer,
  telt niet als een van de drie echte fouten waarna de wachtrij stopt, en zet die telling niet terug.
- **Tijdens het voorbereiden** annuleren, verwijderen, pauzeren of van profiel wisselen blijft staan, ook als de server
  daarna geen antwoord geeft. Opnieuw toevoegen begint op nul.
- **Plex:** geen antwoord, of een fout van de server, gold bij een download als "geen bestand" en is nu wat het is.
  Kent de cache het bestand al, dan gebruikt een download dat.
- Blijft: een Pleya Server die een download niet op tijd klaarzet, geldt als gewone fout.
- Unified impact: alle servers. Geen protocol-, server- of databasewijziging, geen nieuwe teksten. Geen toestelbewijs.

## [2026-12-26] Downloads wachten op een server die wegvalt

Roadmap A-02, vervolg op PR #874.

- **Server valt weg:** een download die op dat moment wordt voorbereid of loopt, mislukt niet meer maar wacht en gaat
  verder als de server terug is. Dat geldt ook voor hervatten en opnieuw proberen. Lukt voorbereiden vijf keer achter
  elkaar niet doordat de server wegvalt, dan is de zesde keer wel een fout.
- **Server die aan en uit gaat:** de wachtrij start pas als een server drie seconden online blijft. Andere servers gaan
  ondertussen door.
- **Na drie fouten** stond de wachtrij stil tot een download slaagde of de app herstartte. Een server die terugkomt of een
  druk op Hervatten of Opnieuw proberen zet haar nu weer aan.
- **Toestel zonder netwerk:** het wachten duurt zolang het netwerk weg is en telt niet als mislukte poging. Daarna gaat de
  wachtrij vanzelf verder.
- **Tekst:** een wachtende download van een server die dit profiel niet meer heeft, toont "Niet beschikbaar voor huidig
  profiel" in plaats van "Wachten op netwerk". De tekst bestond al, en staat er niet zolang Pleya de servers van het
  profiel nog verbindt.
- De nagebootste server van Pleya Verify en enkele tests gebruiken dezelfde foutcodes als de echte server.
- Unified impact: alle servers. Geen protocol-, server- of databasewijziging, geen nieuwe teksten. Geen toestelbewijs.

## [2026-12-26] Verify ziet welke knop van een vraag de focus heeft

Roadmap A-12. Alleen testgereedschap; de vraag zelf ziet er hetzelfde uit en werkt hetzelfde.

- `tvos.playback.silent-server` las bij de vraag "wachten of nu afspelen" dat Blijf wachten de focus niet had, terwijl
  dat wel zo was. De naam van de knop kende het focuspunt niet. Dat geldt nu voor beide knoppen van elke
  bevestigingsvraag.
- De tijden in dat scenario klopten niet met een trage simulator. De app geeft een verzoek tien seconden, dus de vraag
  kon al weg zijn voor het beeld was gemaakt en Menu was ingedrukt. Nu blijft ze daar drie verzoeken lang staan. Bij de
  tweede start valt Select ruim tussen twee verzoeken in, en ziet het scenario dat er dan nog geen speler is.
- Unified impact: geen, voor geen enkele bron.
- Bewezen op een Apple TV-simulator tot en met de speler: proefrun 52013800600, met de krappere tijden van daarvoor.
- Niet bewezen: op een echt toestel.

## [2026-12-26] De proefserver van Verify kent de kijkstand

Roadmap A-12. Alleen testgereedschap; de app en Pleya Server veranderen niet.

- `tvos.playback.silent-server` kon nooit slagen. De proefserver zei dat hij geen kijkstand bijhield, dus vroeg de app
  voor het afspelen terecht niets op en kwam de vraag "wachten of nu afspelen" niet. De proefserver meldt nu
  `watch_state` en `watch_state_ownership`, zoals elke gewone Pleya Server, en laat een doorgegeven stand ook zien als
  de titel opnieuw wordt opgevraagd.
- De vertraging in een scenario kan nu voor één soort verzoek gelden (`path_prefix`). Een ander verzoek dat er net
  tussendoor komt, gebruikt haar dan niet op. `tvos.playback.silent-server` en `tvos.playback.start-feedback` doen dat.
- Geldt voor elk scenario met de proefserver. Afspelen vraagt eerst de stand op, opent een streamsessie en meldt
  voortgang, en de rij in het menu bij Verder kijken heet daar verwijderen in plaats van verbergen.
- Unified impact: geen, voor geen enkele bron.
- Niet bewezen: `tvos.playback.start-feedback` en de overige afspeelscenario's op een simulator na deze wijziging.

## [2026-12-26] Pleya Web is als app te installeren

Roadmap C-05 (S7.7), roadmap deviation: opdracht Michel 26 december 2026. [DEC-237 (web-app)](DECISIONS.md#dec-xxx-web-pwa).

- **Nieuw:** Pleya Web heeft een manifest en een service worker. Een browser kan hem als app installeren, en op iPhone
  en iPad kan hij op het beginscherm, zonder adresbalk.
- De service worker bewaart alleen de statische schil van de build (code, letters, merkbeelden). Niets van de API, geen
  artwork, geen stream en geen ondertitel. Afmelden en van profiel wisselen hoeven daarom niets te wissen.
- Zonder netwerk komt er een korte pagina "Geen verbinding met de server", in het Nederlands of Engels.
- Na een update van de server levert de eerste herlaadbeurt de nieuwe app en verdwijnt de schil van de vorige build.
  Komt er tijdens het installeren iets anders terug dan het bestand zelf, dan mislukt de installatie en blijft de
  vorige versie werken.
- De service worker werkt alleen via https. Via http en een IP-adres thuis werkt de web-app zoals voorheen, zonder
  offlinepagina en zonder installeren in Chromium.
- Server: `service-worker.js` en `manifest.webmanifest` krijgen `no-cache`, het manifest het juiste type. Geen
  protocolwijziging.
- Unified impact: geen; alleen de webclient en twee headers in de webhandler. Niet in deze versie: web push, offline
  kijken, een eigen installatieknop en achtergrondsynchronisatie. Niet bewezen op een echte iPhone of iPad.

## [2026-12-26] Verify wijst het profiel aan dat in beeld staat

Roadmap A-02. Alleen testgereedschap; de app van gebruikers verandert niet.

- `tvos.profile.manage-gate` liep vast bij het openen van profielbeheer. De profielkiezer blijft onder de beheerlijst
  bestaan en draagt dezelfde ID's. Verify gaf de kale naam aan de oudste, dus aan de kiezer die niet meer in beeld was.
- Staat een pagina onder een pagina die haar helemaal bedekt, dan komt zij nu achteraan. Onder een dialoog of een pagina
  die nog binnenschuift blijft de volgorde zoals zij was. Dubbele ID's worden nog steeds gemeld.
- Twee widgettests lopen het pad van `tvos.profile.manage-gate` en `tvos.settings.add-pleya-server` na met de
  afstandsbediening. De app zelf deed het goed: één focus, in de lijst.
- Unified impact: geen, voor geen enkele bron.
- Niet bewezen: de drie tvOS-proeven op een simulator na dit herstel.

## [2026-12-26] Nieuwste aflevering samengevoegd met main en gemeten op Jellyfin en Emby

Roadmap A-06, PR #715, vervolg op het stuk van 8 december hieronder.

- **Verborgen bibliotheken:** de rij "Recent toegevoegde series" vraagt dan per zichtbare bibliotheek, met dezelfde
  vraag als voor de hele server. Ook op Pleya Server, waar een bibliotheek per serie anders niet bekend is. Een rij die
  pas binnenkomt nadat een bibliotheek verborgen is, laat die bibliotheek weg.
- **Begonnen series op Jellyfin 10.11:** blijven in de rij staan. Gemeten op 10.11.11: `Items/Latest` laat zo'n serie
  weg, de vraag van deze rij niet.
- **Emby:** sorteert zelf goed maar stuurt geen datum bij een serie. Zonder datum bleef een serie met een nieuwe
  aflevering in de samengevoegde rij op haar oude plek. De datum komt nu uit de afleveringen. Gemeten op 4.10.3.0.
- Een server die niet of vreemd antwoordt (een inlogpagina van een netwerk), levert geen lege rij meer op: bij een
  stille verversing blijft de rij staan die er was. Dit geldt voor Plex, Jellyfin, Emby en Pleya Server.
- **Plex:** de rij is nooit korter dan voorheen. De lijst waaruit de volgorde komt, bevat ook films en kan vol staan met
  één lange serie; de nieuwste series worden er daarom altijd naast gevraagd. Laat Plex series weg uit een antwoord, dan
  worden die los gevraagd.
- Emby toont de rij ook als de datums niet of te laat komen, dan op de dag dat de series binnenkwamen.
- Jellyfin 10.10.7 werkt de datum van een bestaande serie niet bij na een nieuwe aflevering, en de volgorde ook niet.
  Daar verandert dus niets.
- De wekelijkse proef tegen Jellyfin en Emby zet er nu een aflevering bij en controleert de rij en de sortering.
- Unified impact: Plex, Jellyfin, Emby en Pleya Server voeden dezelfde rij. "Nieuwste aflevering" blijft verborgen zodra
  Pleya Server of een lokale map meedoet: het protocol heeft geen sortering of datum daarvoor. Geen protocol- of
  serverwijziging. Geen toestelbewijs en niet op een echte Plex getest.

## [2026-12-26] De Windows-app bouwt op x64 en ARM64

Roadmap A-26. Alleen de bouw; de app zelf verandert niet.

- Oorzaak: Flutter compileert op Windows elke shader ook voor Skia. Drie shaders van `liquid_glass_renderer`, die alleen
  de iPhone gebruikt, kunnen dat niet. Flutter gaat dan door zonder Skia, maar MSBuild las de melding als een fout en
  brak de bouw af, op x64 en ARM64.
- De Flutter-stap schrijft zijn uitvoer nu naar een bestand en alleen de afsluitcode telt. Gaat het mis, dan staat de
  uitvoer in het log. Een fout in Dart, in een shader of in de Windows-code breekt de bouw nog steeds af.
- Bij de bron kon het niet zonder een eigen kopie van het pakket te onderhouden.
- Unified impact: geen, voor geen enkele bron.

## [2026-12-26] Een server erbij, eraf of weer terug telt meteen mee

Roadmap A-12, vervolg op PR #872.

- **Opgelost:** voegde je een server toe, of was hij bij het openen nog niet verbonden, dan bleef een titel uit je
  kijklijst die daarop staat tot zes uur "niet op je servers". Hij wordt nu gevonden zodra de server er is, ook als die
  verbindt terwijl Pleya de titel nog op een andere server zoekt. Verwijder je een server, dan zoekt Pleya de titel op je
  andere servers.
- **Opgelost:** in de bronkeuze op tv ontbrak een server die je toevoegde of die even weg was tot een week lang bij titels
  die je al eens had geopend. Hij staat er nu de volgende keer bij.
- Een server die steeds wegvalt en terugkomt, wordt per titel één keer gevraagd; daarna geldt het antwoord. Geeft hij
  telkens een fout, dan is het één ronde per keer dat hij terug is, voor de titels in beeld.
- Een lokale map of gedeelde bron die niet bereikbaar is, telt niet mee als server waar nog gezocht moet worden. Daardoor
  worden je andere servers niet telkens opnieuw gevraagd.
- **Opgelost:** antwoordt een proxy of hotelnetwerk in plaats van de server op de vraag om afleveringen of om een map van
  Plex, dan staat er dat laden mislukte, met opnieuw proberen, in plaats van een lege lijst. Afleveringen die al geladen
  zijn, blijven staan. Hetzelfde geldt voor afspeellijsten, collecties en titels van een acteur, die dezelfde vraag stellen.
- **Opgelost:** een film met dezelfde naam maar een ander nummer (TMDB, TVDB of IMDb) telt niet meer als de gezochte titel,
  dus de goede film op een volgende server wint. Een film zonder nummer wordt nog steeds op naam gevonden.
- Unified impact: het eerste geldt voor elke server waarop Pleya titels opzoekt, dus Plex, Jellyfin, Emby en Pleya Server.
  De afleveringen gelden voor Plex, Jellyfin en Emby, de mappen voor Plex. Pleya Server en lokale bronnen veranderen daar
  niet. Geen protocol- of serverwijziging. Geen toestelbewijs.

## [2026-12-26] Pleya Server: een net uitgepakt ondertitelspoor wordt niet nog eens uitgepakt

Roadmap C-05.

- Was het uitpakken van een ondertitelspoor klaar, of net mislukt, op het moment dat een tweede aanvraag voor hetzelfde
  spoor binnenkwam, dan kon de server de hele film nog een keer lezen. De wachtrij kijkt nu eerst opnieuw of het spoor
  er al ligt. De ondertitel zelf was en blijft goed.
- Unified impact: alleen Pleya Server. Geen wijziging in de apps, het protocol of het schema.

## [2026-12-26] Pleya Server toevoegen: meldingen in je eigen taal

Roadmap A-02.

- **Meldingen:** wat er misgaat bij het toevoegen van een Pleya Server staat nu in het Nederlands of Engels. Een verkeerd
  wachtwoord, een verlopen installatiecode, te veel pogingen, een adres zonder Pleya Server en een onbereikbare server
  hebben elk hun eigen zin. De app kijkt daarvoor naar de foutcode van de server en niet naar de tekst. De code voor "er
  is al een eigenaar" heette in de app anders dan op de server; die is gelijkgetrokken.
- **Server heeft al een eigenaar:** het scherm zegt dat nu, en ook dat je inlogt met de gegevens die je net invulde.
- **Adres met `HTTP://` of `HTTPS://` in hoofdletters** werkt als gewoon adres.
- **Downloads bij meer servers:** komt een server later online of komt hij terug, dan gaan de downloads verder die op die
  server wachtten. Wie tijdens het voorbereiden van een download heen en terug wisselt van profiel, ziet hem opnieuw
  beginnen in plaats van mislukken.
- Unified impact: de meldingen alleen voor Pleya Server, de downloads voor alle servers. Geen protocol- of serverwijziging.

## [2026-12-26] Verify wacht tot een koude iOS-simulator een app kan starten

Roadmap A-01. Alleen testgereedschap en CI; de app van gebruikers verandert niet.

- Oorzaak van de trage en afgebroken start in het eerste scenario: een koude simulator start vooraf zelf Spotlight. Op een
  drukke runner komt die start soms minuten niet aan de beurt, en elke volgende app wacht erachter. Dat is gemeten met
  spindumps en in drie van negen koude starts gezien.
- Verify kijkt nu voor elke start of er nog zo'n start loopt en wacht daarop, hooguit 5 minuten. Daarna start het de app
  hoe dan ook, met de bestaande grens. Het wachten staat in het rapport.
- `ios-sim` in CI bouwt de app nog maar een keer per job in plaats van bij elk scenario. Een herbouw kostte mediaan 85
  seconden en de runner was daarna trager, net als de app startte. Alleen een afgemaakte app van dezelfde commit wordt
  hergebruikt.
- Een profiel zaaien krijgt 30 seconden in plaats van 10, omdat het direct na het inloggen komt en de app daar tot 18
  seconden stil heeft gestaan. De opdracht gaat een keer de deur uit, dus er kan geen tweede profiel ontstaan.
- Start de app tijdens het opstarten opnieuw, dan staat dat nu in het rapport.
- Unified impact: geen, voor geen enkele bron.
- Niet bewezen: waarom de app na het inloggen soms zo lang stilstaat. In beide runs van 26 december met zo'n stilstand en
  het opwarmen was de runner al traag voordat de app startte. De tvOS-simulator is niet gemeten en niet aangepast.

## [2026-12-26] Verify wacht begrensd op een simulator die niet tekent

Roadmap A-01. Alleen testgereedschap; de app van gebruikers verandert niet.

- De tekenthread van de iOS-simulator kon stilstaan op de Metal-compilerdienst, terwijl de app gewoon antwoordde. Een
  scenario viel dan zonder fout in de app.
- Verify laat de app na elke start op de iOS- en tvOS-simulator eerst iets vervaagds buiten beeld tekenen. Een wachtstap
  krijgt alleen bij zo'n stilstand extra tijd, samen hooguit 60 seconden per scenario. Dat staat altijd in het rapport en
  in de samenvatting van de job. Een vastgelopen app en een verkeerd scherm blijven rood op de oude
  tijd. Verify ziet niet waarom er niet getekend wordt; toont geen monster de compilerdienst, dan staat dat in het rapport.
- Hersteld: na een afgebroken en herhaalde start op de iOS-simulator kon Verify het token van de eerste start blijven
  gebruiken. De app antwoordde dan een minuut lang met 401.
- De stilstanddiagnose bekijkt ook de compilerdienst en noemt deze oorzaak in een regel als het monster hem laat zien.
- Unified impact: geen, voor geen enkele bron.
- Niet bewezen: dat het opwarmen een volgende stilstand voorkomt. Dat kan alleen op een Mac met simulator.

## [2026-12-26] Een film uit je kijklijst die op Plex staat, blijft gevonden

Roadmap A-12, vervolg op PR #870.

- **Opgelost:** vond Pleya een titel uit je kijklijst op Plex op naam of nummer, dan was hij niet meteen te openen en
  heette hij daarna tot zes uur "niet op je servers", met Aanvragen vooraan. De treffer onthoudt nu op welke server hij
  staat. Wat al fout onthouden is, vervalt vanzelf binnen zes uur.
- **Opgelost:** antwoordt een proxy of hotelnetwerk in plaats van de server op de vraag om de seizoenen van een serie of,
  bij Jellyfin en Emby, om een map, dan toont Pleya de opgeslagen lijst. Is die er niet, dan staat er dat laden mislukte,
  in plaats van een lege lijst. Een lege lijst van de server zelf blijft leeg.
- Opgeruimd: `findByIdentity` en `pickMatch`, die niets meer gebruikte.
- Unified impact: het eerste punt gold alleen voor Plex; Jellyfin, Emby en Pleya Server hebben nu dezelfde test. Het
  tweede geldt voor Plex (seizoenen), Jellyfin en Emby. Lokale bronnen veranderen niet. Geen protocol- of
  serverwijziging. Geen toestelbewijs.

## [2026-12-26] Een inlogpagina van een netwerk zegt niets over wat er op je servers staat

Roadmap A-12, vervolg op PR #866.

- **Opgelost:** antwoordde een proxy of hotelnetwerk in plaats van de server op de vraag of een titel er staat, dan
  onthield Pleya tot zes uur dat hij niet op je servers staat. Zo'n antwoord telt nu als niet nagekeken, net als een
  server die niet bereikbaar is, en wordt niet onthouden. Dit geldt voor de kijklijst en voor de keuze van een bron.
- Antwoordt Plex zonder titel op de vraag om een titel, dan blijven de opgeslagen gegevens staan. Een lege lijst van de
  server wordt nog steeds opgeslagen.
- Unified impact: Plex, Jellyfin en Emby. Pleya Server gaf bij het zoeken al een fout in plaats van een leeg antwoord.
  Lokale bronnen kennen deze vraag niet. Geen protocol- of serverwijziging. Geen toestelbewijs.

## [2026-12-26] Wisselen van profiel en een Pleya Server toevoegen: vier restpunten

Roadmap A-02, het restje na stap 5.

- **Home na een trage wissel:** duurde het verbinden langer dan vijftien seconden, dan bleven Home en Bibliotheken leeg
  tot een server zich weer meldde. Nu laden ze zodra het verbinden klaar is.
- **Downloads na een wissel:** de wachtrij begon te vroeg, sloeg alles over en bleef dan stil. Nu begint ze als de
  servers van het nieuwe profiel er zijn. Tijdens de wissel loopt er nog steeds niets op een server van het vorige.
- **Wachtende downloads per profiel:** na een wissel of herstart beginnen alleen downloads van het actieve profiel. De
  rest blijft wachten en gaat verder als dat profiel weer actief is; een download van twee profielen loopt bij beide.
- **Adres met een typefout:** een adres dat niet kan (letters in de poort, geen servernaam, poort te hoog) vraagt weer om
  het adres, in plaats van "Er ging iets mis" of een inlogformulier.
- **Eigenaar gemaakt, opslaan mislukt:** nog eens op de knop drukken logt in met dezelfde gegevens, in plaats van
  "Conflict".
- Twee regels die niemand bewaakte hebben nu een test. Geen nieuwe teksten.
- Unified impact: geen op de catalogus. De wachtrij en Home gelden voor alle servers, de laatste twee alleen voor Pleya
  Server.

## [2026-12-26] Kopieën, Big P en kijkposities volgen de bibliotheken van het profiel

Roadmap A-02 stap 3, PR #855, vervolg op #844.

- **Gewijzigd gedrag:** verbergt een profiel een bibliotheek, dan telt dat nu ook bij de keuze tussen kopieën van een
  titel, bij wat Big P opzoekt en bij de kijkposities die Big P van Jellyfin leest.
- Wat al speelt loopt door en springt niet naar een andere server.
- Kan een server het niet zeggen, dan noemt Big P het antwoord onvolledig en niet "niet gevonden".
- Een profiel dat niets verbergt merkt hier niets van.
- Unified impact: alle bronnen. Geen protocol- of serverwijziging. Geen simulator- of toestelbewijs.

## [2026-12-26] Verder kijken op Jellyfin 10.10 zonder niet-begonnen series

Roadmap A-26, PR #861.

- Hersteld: wie op Jellyfin 10.10 nog geen aflevering bekeken had, kreeg van elke serie de eerste aflevering in Verder
  kijken.
- De wekelijkse proef controleert dit nu; eerst was het alleen een melding.
- Unified impact: alleen Jellyfin 10.10. Op 10.11.11 en Emby 4.10.3.0 is de rij gelijk gebleven. Plex en Pleya Server
  vragen dit anders. Geen protocol- of serverwijziging. Geen toestelbewijs.

## [2026-12-26] De website levert haar lettertypen zelf

Roadmap: E-04.

- De website haalde Bricolage Grotesque, Hanken Grotesk en de iconen van de handleiding bij Google Fonts op. Ze staan nu
  als woff2 in de site zelf, met de licentieteksten in `/fonts/OFL.txt` en `/fonts/Apache-2.0.txt`. Geen pagina vraagt
  bij het laden nog iets aan een ander domein.
- Hersteld: het hoofdstuk Tautulli in de handleiding toonde het woord "insights" in plaats van een icoon.
- `bun run check` en `bun run build` falen nu als de handleiding een icoon gebruikt dat niet in het lettertype zit, of als
  een lettertype niet past bij de vastgelegde versie en hash (`website/src/lib/assets/fonts/SOURCES.json`).
- `NOTICE` en de veelgestelde vragen noemen de lettertypen en hun licenties.
- Verder zien de pagina's er hetzelfde uit. Nog niet uitgerold. Unified impact: geen, alleen de website.

## [2026-12-26] CI probeert images vaker op te halen

Roadmap A-01.

- `scripts/docker_pull.sh` haalt een image op met vijf pogingen en pauzes van 5, 15, 30 en 60 seconden. Lukt het niet,
  dan zegt de fout dat de image ontbreekt en dat de controle niet gedraaid heeft. De controle zelf draait één keer.
- In gebruik bij het protocolcontract (Protocol Contract en Pleya Server), de Go-databasejob en de wekelijkse proef
  tegen Jellyfin en Emby. Aanleiding: Docker Hub leverde de Python-image op 26 december twee keer niet.
- `scripts/tests/test_docker_pull.sh` toetst dit met een nagebootste Docker en draait in Protocol Contract.
- Unified impact: geen, de app verandert niet.

## [2026-12-26] Wekelijkse proef tegen echte Jellyfin en Emby

Roadmap A-26, PR #854.

- Nieuw: `media-server-proof.yml` draait elke week de echte client tegen Jellyfin 10.10.7 en 10.11.11 en Emby 4.10.3.0,
  met verzonnen media. Hij houdt geen PR tegen; rood opent een issue.
- Lokaal zijn alle drie groen. De eerste run op GitHub moet nog komen.
- Unified impact: geen, de app verandert niet.

## [2026-12-26] Een open titelpagina volgt de keuze van bibliotheken

Roadmap A-02 (vervolg op stap 3).

- Hersteld: verberg of toon je een bibliotheek terwijl een titelpagina open staat, dan verversen de rijen met verwante
  titels en, op tv, die per acteur meteen. Eerst bleven de oude titels staan tot je de pagina opnieuw opende.
- De rijen wisselen in één keer, dus de selectie op tv blijft op dezelfde kaart. Is die kaart weg, dan gaat ze naar de
  kaart ernaast; is de hele rij weg, dan naar de knoppen bovenaan. Een scherm dat over de pagina heen staat houdt de
  selectie.
- Verandert er op de server van de titel niets, dan wordt er niets opnieuw gevraagd. Komt er geen antwoord, dan blijft
  alleen staan wat zeker mag.
- Unified impact: geldt voor elke bron met deze rijen. Geen protocol- of serverwijziging. Geen toestelbewijs.

## [2026-12-26] Personen en verwante titels van Pleya Server

Roadmap C-08 (S28.6 en S28.8, app-deel).

- Nieuw: op een titel van Pleya Server opent een acteur de pagina met zijn of haar andere titels, en staat de rij Meer
  zoals dit op de titelpagina. Op tv staat er ook een rij per hoofdrolspeler. Het zijn dezelfde schermen en rijen als
  bij Plex en Jellyfin.
- Titels uit een bibliotheek die het profiel verbergt staan er niet tussen. Is niet te vinden in welke bibliotheek een
  titel staat, dan blijft die weg.
- Een server die dit nog niet aanbiedt wordt er niet om gevraagd; de pagina blijft daar zoals ze was.
- Unified impact: alleen Pleya Server krijgt iets nieuws. Plex, Jellyfin, Emby en lokale bronnen houden hun gedrag. Een
  persoonsnummer telt nooit mee bij het koppelen van titels. Geen protocol- of serverwijziging. Geen simulator- of
  toestelbewijs.

## [2026-12-26] Afspelen achter een inlogpagina van een netwerk

Roadmap A-12, vervolg op PR #834 (DEC-233, melding als de server niet antwoordt).

- **Opgelost:** antwoordt een proxy of hotelnetwerk met een inlogpagina in plaats van de server, dan start een film of
  aflevering niet meer vanzelf op de plek die het toestel kent. Pleya vraagt het opnieuw en toont na 5 seconden de
  bestaande melding.
- Een titel zonder kijkplek start nog steeds meteen vanaf het begin.
- Unified impact: Plex, Jellyfin, Emby en Pleya Server, elk met een eigen test. Lokale bronnen vragen geen server. Geen
  protocol- of serverwijziging. Geen toestelbewijs.

## [2026-12-26] Een inlogpagina van een netwerk wist geen opgeslagen titel

Roadmap A-12, vervolg op PR #860.

- **Opgelost:** antwoordde een proxy of hotelnetwerk met eigen JSON in plaats van de server, dan kwam dat over de
  opgeslagen gegevens van een titel heen. Een gedownloade film verdween daardoor na een herstart zonder net uit
  Downloads; het bestand zelf bleef staan. Alleen een antwoord van de server zelf wordt nog opgeslagen.
- Het gold ook voor extra's, hoofdstukken, seizoenen, afleveringen en mappen. Een lange lijst die halverwege zo'n
  antwoord krijgt, vervangt de hele lijst niet meer.
- Een lege lijst van de server zelf wordt nog steeds opgeslagen.
- Unified impact: Plex, Jellyfin en Emby. Pleya Server deed het al goed en heeft nu een test. Lokale bronnen vragen geen
  server. Geen protocol- of serverwijziging. Geen toestelbewijs.

## [2026-12-26] Handleiding en site kloppen weer met de uitgeleverde app

Roadmap E-04, nagelopen tegen build 472 en 473.

- **Navigatie:** Apple TV heeft een balk bovenaan, geen zijbalk; de computer heeft een zijbalk; telefoon en tablet hebben
  elk hun eigen onderbalk. Dat stond in zeven hoofdstukken en op de homepage verkeerd.
- **Opnames:** een beheerdersaccount is niet nodig; de Plex-server bepaalt wie mag opnemen.
- **Speler en instellingen:** de vertraging van geluid en ondertitels blijft staan tot je hem terugzet, Pleya vraagt
  standaard niet om een profiel bij het openen, OLED is het standaardthema en paden en namen volgen de app.
- **Weggehaald:** Trakt, MyAnimeList en Simkl als aanmelding, en de updatecontrole: die staan niet aan in deze builds.
- **Uitrol wacht:** drie teksten die al op main stonden (licenties, gids verversen, Companion Remote in Mijn Pleya)
  kloppen pas met de volgende build. De voorwaarde staat in rij E-04 van [de roadmap](ROADMAP.md); de Android-prompt,
  het Android-plan en de skill update-docs verwijzen ernaar.
- Alleen teksten, niets uitgerold. E-04 blijft open: de beelden ontbreken nog.
- Unified impact: geen; documentatie en site.

## [2026-12-26] Prompt en testtips voor de volgende TestFlight-build

Roadmap: regie.

- Nieuw: [een prompt](plans/2026-12-21-pleya-afmaken/prompts/volgende-build-testflight.md) voor één build voor iPhone,
  iPad, Apple TV en Mac, zonder Michel. Drie proeven op de tvOS-simulator gaan voor; elke build krijgt een tag op de
  broncode.
- `docs/RELEASES.md`: onder Unreleased staat wat een tester merkt van alles tussen build 473 en PR #851, plus #855.
  Punten over Pleya Server en Trakt die niet bij een app-build horen staan er apart onder.
- Alleen documenten. Er is nog geen build gemaakt. Unified impact: geen.

## [2026-12-26] Wisselen van profiel en uitloggen ruimen netter op

Roadmap A-02 (stap 5 en O1 tot en met O3), PR #851.

- Hersteld: tijdens een wissel van profiel en na een mislukte wissel staan er op Home geen titels van het vorige
  profiel. Terug naar het vorige profiel laadt de servers daarvan weer; eerst bleven die weg.
- Hersteld: de rij op het beginscherm van Apple TV en Android TV wordt bij een wissel en bij uitloggen geleegd, en vult
  zich pas met wat het nieuwe profiel zelf laadt.
- Hersteld: de tijdelijk bewaarde Plex-antwoorden worden bij een wissel geleegd. Gegevens bij downloads blijven.
- Hersteld: een mislukte uitlogpoging laat het scherm staan zoals het was, zonder laadteken.
- Hersteld: het pincodevenster past op een telefoon van 320 punten breed.
- Tests: weigeringen bij beheer op Pleya Server en Jellyfin, en de pincode van wie een bron uitleent.
- Unified impact: de wissel geldt voor Plex, Jellyfin, Emby, Pleya Server en lokale bronnen; de bewaarde gegevens per
  gebruiker waren alleen bij Plex een punt. Geen protocol- of serverwijziging. Geen simulator- of toestelbewijs.

## [2026-12-26] Verborgen bibliotheken gelden ook in Verder kijken en zoeken

Roadmap A-02 stap 3, PR #844.

- **Gewijzigd gedrag:** de keuze van een profiel om een bibliotheek te verbergen geldt nu ook voor Verder kijken,
  Volgende, zoeken, favorieten, de kijklijst, "Meer met ..." op tv en de rij op het beginscherm van Apple TV en
  Android TV.
- Is van een titel niet bekend in welke bibliotheek hij staat, dan blijft hij weg. De kijklijst zegt dan dat hij
  mogelijk niet compleet is; zoeken vraagt het na 5 seconden nog één keer.
- Een profiel dat niets verbergt merkt hier niets van.
- Unified impact: alle bronnen; Jellyfin, Emby en Pleya Server worden per zichtbare bibliotheek gevraagd. Geen protocol-
  of serverwijziging. Geen simulator- of toestelbewijs.

## [2026-12-26] Recent toegevoegde series op Jellyfin 10.11 en Emby

Roadmap A-26, PR #850.

- Hersteld: op Jellyfin 10.11 stond er maar een serie in de rij Recent toegevoegde series als een tv-bibliotheek op alfabet
  vooraan staat.
- Hersteld: op Emby bleef de rij leeg als het profiel een bibliotheek verbergt.
- Een serie waar je al een aflevering van zag, laat Jellyfin 10.11 nog weg uit deze rij.
- De volgorde van de rij verandert niet.
- Unified impact: alleen Jellyfin en Emby. Plex en Pleya Server krijgen dezelfde vraag als voorheen. Geen protocol- of
  serverwijziging. Geen simulator- of toestelbewijs.

## [2026-12-26] Inloggen op Pleya Server blijft bezig tot het scherm sluit

Roadmap A-09, PR #852.

- Hersteld: na een geslaagde login was Inloggen weer actief terwijl de servernaam nog werd opgehaald. Een tweede druk
  gaf een tweede sessie op de server. Het scherm blijft nu bezig tot het sluit.
- Gaat het bewaren daarna mis, dan staat er een algemene melding en is Inloggen weer actief.
- Het laadteken staat nu in de knop zelf, en de knoppen hebben een icoon, zoals op het scherm voor Jellyfin.
- Unified impact: alleen Pleya Server; bij Jellyfin was dit al zo. Geen protocol- of serverwijziging. Geen
  simulator- of toestelbewijs.

## [2026-12-26] Pleya Server toevoegen: de knoppen werken ook met een vinger of muis

Roadmap A-09.

- **Hersteld:** Doorgaan, Server wijzigen, Inloggen en Eigenaar aanmaken reageren nu op een tik en op een muisklik.
  Voorheen werkten alleen Enter en de afstandsbediening. Het scherm is ook dat van opnieuw inloggen.
- De knoppen zien er nu uit als op het scherm voor Jellyfin.
- Unified impact: alleen het scherm voor Pleya Server; de andere toevoegschermen hadden dit niet.

## [2026-12-26] Titelpagina op tablet en desktop: labels heel in beeld

Roadmap A-17 en A-27 (Android-tablet), DETAIL-LABELS1, PR #849.

- Hersteld: de onderrand van de genrelabels was afgesneden, en bij grotere tekst ook de letters. De rijen met genres en
  met jaar, leeftijd en duur zijn nu zo hoog als hun labels.
- Hersteld: in een laag venster wordt de schaduw boven de titel niet meer afgeknipt.
- Unified impact: geen verschil per bron, geen protocol- of serverwijziging. iPad, Android-tablet en desktop. Telefoon
  en tv veranderen niet. Geen simulator- of toestelbewijs.

## [2026-12-26] Titelpagina op tablet en desktop: leesbare titel in het lichte thema

Roadmap A-17 en A-27 (Android-tablet), DETAIL-LIGHT1, PR #846.

- Hersteld: een titel zonder logo stond in het lichte thema in wit op een bijna witte waas. Hij is nu donker, en de
  waas ligt achter alle tekst. Het filmbeeld wordt daar duidelijk lichter, vooral bij een donkere film.
- Het donkere thema, de telefoon en tv veranderen niet.
- Unified impact: geen verschil per bron, geen protocol- of serverwijziging. iPad, Android-tablet en desktop. Geen
  simulator- of toestelbewijs.

## [2026-12-26] Hero op telefoon en iPad: leesbare tekst in het lichte thema

Roadmap A-06 (IOS-HOME-LIGHT1) en A-17 (iPad rechtop), PR #842.

- Hersteld: in het lichte thema stonden de titel, de regel eronder, de beschrijving en Details in wit op een lichte
  waas. Ze zijn nu donker, en de waas ligt achter de hele tekst. Het filmbeeld wordt daar duidelijk lichter, vooral
  bij een donkere film.
- Het donkere en het OLED-thema veranderen niet zichtbaar.
- Unified impact: geen verschil per bron, geen protocol- of serverwijziging. iPhone, Android-telefoon en iPad
  rechtop. Geen simulator- of toestelbewijs.

## [2026-12-26] Licenties van de speler in de app

Roadmap E-02, het deel dat zonder jurist kan.

- **Gewijzigd gedrag:** het scherm Open Source licenties toont nu ook de teksten van mpv, FFmpeg, libass en andere
  meegebouwde bibliotheken, alleen op het platform waar ze in zitten. Ook het icoon van Celluloid staat erin met maker
  en licentie.
- **Gewijzigd gedrag:** Broncode in Over opent de commit waaruit de build is gemaakt.
- **Opgelost:** op tv en met een toetsenbord schuift een licentietekst nu met omhoog en omlaag; eerder bleef alleen het
  begin in beeld.
- **Opgelost:** Broncode, Plezy en Privacy in Over deden niets op Apple TV. Ze tonen nu het adres met een QR-code, ook op
  een Android TV zonder browser.
- `NOTICE` en de veelgestelde vragen op de website beschrijven wat er in het scherm staat. Pleya Web heeft de OFL-tekst
  bij de lettertypen.
- Nog open: een deel van de bibliotheken in de Windows-DLL en enkele andere, zie
  [Licentiefeiten](reports/2026-12-26-licentiefeiten.md).
- Unified impact: geen backendverschil. Geen toestelbewijs.

## [2026-12-26] Licenties van lettertypen en shaders in de app

Roadmap E-02, feitelijk deel.

- **Gewijzigd gedrag:** het scherm Open Source licenties toont nu ook de licentie van Inter, Archivo Black, Noto,
  ArtCNN en twee shaders van Anime4K. Een test vergelijkt de lijst met de meegeleverde bestanden.
- Vastgelegd: de licenties van alle pakketten, meegebouwde bibliotheken en beelden, met een checklist voor de
  publieke release, in [Licentiefeiten](reports/2026-12-26-licentiefeiten.md).
- Unified impact: geen.

## [2026-12-26] Profielen met pincode: beheren na de pincode, en ook offline te openen

Roadmap A-02 stap 1, PR #835, DEC-234 (profielpoort).

- **Gewijzigd gedrag:** een profiel met pincode wijzigen of wissen, en zijn verbindingen aanpassen, vraagt eerst de
  pincode. Een Plex-account afmelden vraagt de pincode van de beheerder, als die er een heeft.
- **Nieuw:** na één goede invoer online is een Plex-profiel met pincode ook zonder internet met die pincode te openen.
- **Nieuw:** vraagt Plex om opnieuw in te loggen, dan kan dat op hetzelfde account ook vanuit de profielkiezer. Daar is
  geen pincode voor nodig; het profiel openen vraagt hem wel.
- **Gewijzigd gedrag:** na het wissen van het actieve profiel of het afmelden van zijn account opent de profielkiezer.
  Staat "Profielkeuze bij opstart" aan, dan komt de kiezer ook bij starten en hervatten zonder internet.
- De database gaat naar versie 24.
- Unified impact: de Plex-pincode is het enige verschil per bron. Geen serverwijziging. Geen toestelbewijs.

## [2026-12-26] Verborgen bibliotheken tellen op meer plekken mee

Roadmap A-02 stap 3, PR #829 en #838.

- **Gewijzigd gedrag:** de keuze van een profiel om een bibliotheek te verbergen geldt nu ook voor de persoonlijke
  aanbevelingen, de tips van Big P, de recente rijen op Home, "Alles bekijken", de personenpagina en de verwante rijen
  op de titelpagina. Verberg je een bibliotheek, dan verdwijnen haar titels meteen van Home.
- De bewaarde Home hoort bij één profiel.
- Verbergt een profiel op Jellyfin of Emby een bibliotheek met films of series, dan vervallen de rijen "Omdat je X
  gekeken hebt" van die server.
- Unified impact: alle bronnen. Geen protocol- of serverwijziging. Geen toestelbewijs.

## [2026-12-25] Live TV: Gids herladen alleen voor de eigenaar van de server

Roadmap A-02 stap 4, PR #839.

- **Gewijzigd gedrag:** wie de Plex-server niet beheert ziet Vernieuwen in plaats van Gids herladen. Dat haalt de
  zenders opnieuw op.
- **Opgelost:** mislukt het annuleren van een opname of het wissen van een opnameregel, dan zegt de melding niet meer
  dat het plannen mislukte.
- Opnames beheren verandert niet.
- Unified impact: alleen Live TV. Geen protocol- of serverwijziging. Geen toestelbewijs.

## [2026-12-25] Afspelen: Pleya vraagt het als de server niet antwoordt

Roadmap A-12, RESUME-PLAY1, DEC-233 (melding als de server niet antwoordt).

- **Nieuw gedrag:** weet Pleya na 5 seconden nog niet waar je gebleven was, dan verschijnt een melding met "Blijf
  wachten" en "Nu afspelen". Komt het antwoord alsnog, dan verdwijnt de melding en start de film op de juiste plek.
  Terug of Menu stopt de start.
- Mislukt de vraag of komt er na Blijf wachten geen antwoord, dan vraagt Pleya het opnieuw in plaats van vanzelf te
  starten, ook na een herverbinding. Telefoon, iPad en Mac laten zien dat Pleya wacht, met een knop om te annuleren.
  Offline kijken en een download op het toestel starten direct.
- Gaat de app naar de achtergrond, dan vervalt een start die nog wacht. Op tv stopt Menu het wachten altijd.
- Bij een serie op een zwijgende gekozen server geldt hetzelfde voor van begin af afspelen.
- Bij Nu afspelen begint de film op de plek die het toestel kent; een nieuwere plek van een ander toestel kan dan
  verloren gaan. De melding zegt dat zelf.
- **Opgelost:** wie bij een trage server vlak na elkaar twee titels koos, kreeg twee spelers op elkaar. Nu speelt
  alleen de laatst gekozen titel. Bij dezelfde titel gaat een versie of kwaliteit uit het menu niet verloren aan een
  gewone start erna. Een download, van begin af, een zender, een geopend bestand en een film vanaf de telefoon gaan
  altijd voor een start die nog wacht.
- Een server die binnen 5 seconden antwoordt start precies zoals eerst.
- Unified impact: Plex, Jellyfin, Emby en Pleya Server, op elk toestel. Geen protocol- of serverwijziging. Geen
  toestelbewijs.

## [2026-12-25] Hero op telefoon en iPad: streepjes in plaats van vaste stippen

Roadmap A-06 (IOS-HOME-AB), PR #840, DEC-110 (tijdelijke segmentindicator).

- **Gewijzigd gedrag:** de uitgelichte titels op Home tonen geen vaste stippen meer. Wissel je met de hand, dan
  verschijnen korte streepjes zoals op Apple TV; twee seconden na de wissel zijn ze weg. Bij de automatische wissel
  blijven ze weg.
- Een veeg werkt nu ook als je begint op de plek van de indicator.
- Geldt voor iPhone, Android-telefoon en iPad rechtop. De gekantelde iPad en Apple TV deden dit al; Android-tablet
  en desktop veranderen niet.
- Unified impact: geen verschil per bron, geen protocol- of serverwijziging. Geen simulator- of toestelbewijs.

## [2026-12-25] Verder kijken op tv: kort OK op een film speelt direct af

Roadmap A-11, CW-SELECT1, DEC-232 (kort OK op een film in Verder kijken).

- **Gewijzigd gedrag:** kort op OK drukken bij een film in Verder kijken start de film op de bewaarde plek, in de
  rij op Home en in "Alle N". Eerst opende dat de filmpagina.
- De filmpagina staat onder OK ingedrukt houden, Meer info. Afleveringen veranderen niet.
- Hersteld (CW-FOCUS2): kijk je een titel uit of verberg je hem, dan staat de selectie daarna op de volgende kaart,
  of op wat er het dichtstbij staat. Eerst was er soms niets geselecteerd. Gaat een titel in "Alle N" door het kijken naar een
  andere groep, dan gaat de selectie mee. Ook voor afleveringen en op Android TV.
- Unified impact: alle backends, Apple TV en Android TV. Telefoon, tablet en desktop veranderen niet. Geen
  protocol- of serverwijziging. Geen toestelbewijs.

## [2026-12-25] Plex-inlog op tv: korte code naast de QR, en eerst een bevestiging

Roadmap A-27, PR #826, DEC-231 (korte Plex-code op tv).

- Apple TV en Android TV tonen bij Plex een QR-code met daarnaast een code van vier tekens voor `plex.tv/link`.
  Ook bij Plex-account toevoegen. Telefoon, tablet en desktop veranderen niet.
- **Gewijzigd gedrag:** na elke Plex-inlog vraagt de tv "Inloggen als <naam>?", met een afgeschermd mailadres.
  Pas na Doorgaan wordt iets opgeslagen; dat kost één druk op OK. Ander account geeft een nieuwe code; Terug,
  Jellyfin en de app verlaten breken af. In die gevallen meldt Pleya het account af bij Plex, tenzij het al op deze tv staat.
- Een verlopen code heeft nu een knop Opnieuw, net als een time-out. De wachttekst op tv noemt de browser niet meer.
- Het nummer van een Plex-pin komt niet meer in het logboek.
- Unified impact: alleen de Plex-inlog op tv; geen protocol- of serverwijziging. Geen echte inlog en geen
  toestelbewijs.

## [2026-12-25] Collectie op Apple TV en Android TV: titelmenu en een kop die inklapt

Roadmap A-27 (AN-6d), PR #818, DEC-230 (Android, vier keuzes) punt 4 met de aanvulling van 25 december.

- Android TV toont een collectie met het scherm van Apple TV. Downloaden, de synchronisatieregel, Volledige
  tv-kaarten, de Nieuw-markering en het aantal ongezien blijven. Lijstweergave en dichtheid vervallen daar.
- OK ingedrukt houden op een titel opent op beide tv's het volledige titelmenu; op Apple TV zonder downloaden.
- **Gewijzigd gedrag:** de kop klapt op beide tv's in zodra de focus in de titels staat, zodat naam en jaar in
  elke rij in beeld staan. Op Android TV begint de focus op Afspelen en sluit Terug het scherm.
- Hersteld: een foutscherm als een titel verdween terwijl de volgende pagina laadde, een geneste collectie die
  na verwijderen bleef staan, en Opnieuw proberen dat bij grote tekst buiten beeld viel.
- Unified impact: een collectie blijft per server; geen protocol- of serverwijziging. Telefoon, tablet en
  desktop houden hun scherm. Geen toestelbewijs.

## [2026-12-25] Android: ondertitelgrootte bij ASS gelijk aan Apple

Roadmap A-27 (AN-5), branch `claude/android-ondertitelgrootte`. Trekt de lijn van PLR-SUBKIND-1222 door
naar ExoPlayer, de standaardspeler op Android.

- Tekst die met FFmpeg naar ASS is omgezet, door een server of al in het bestand, volgt in ExoPlayer vanaf de start de gekozen grootte, ook
  bij de volgende titel. Eerst ging die waarde bij elke start verloren en sprong de tekst pas mee zodra
  je de grootte tijdens het kijken aanpaste.
- **Gewijzigd gedrag:** ASS met eigen opmaak houdt in ExoPlayer altijd de grootte van de maker. Tot nu toe
  schaalde die mee na een wijziging tijdens het kijken. Wie dat wel wil, zet ASS-overschrijving op Force;
  die instelling had in ExoPlayer nog geen effect. Strip laat de grootte ook volgen, net als bij mpv, maar
  haalt in ExoPlayer de opmaak niet weg.
- Na een terugval van ExoPlayer naar mpv gebeurt hetzelfde. Daar kreeg de app de kop van het spoor niet
  te lezen, dus bleef omgezette tekst op een vaste grootte.
- Eén herkenning: ExoPlayer geeft de kop van het gekozen spoor door en `SubtitleOverrideCoordinator`
  beslist, net als bij mpv. Een eigen regel `sub-ass-override` in de mpv-configuratie wint ook hier.
- Gemeten met libass 0.17.1 op Linux (de app levert de fork 0.18.1), omgezette tekst, hoofdletterhoogte
  bij grootte 24, 38 en 60 op 1920x1080: was altijd 37 px, nu 23, 37 en 59 px.
- Niet veranderd: ExoPlayer rekent gewone tekst en ASS uit de hoogte van het beeld, mpv gewone tekst uit
  de hoogte van het scherm. Bij een film van 2,39:1 is tekst daardoor op een 16:9-tv ongeveer een kwart
  kleiner dan bij 16:9, en op een gedraaide telefoon van 2400x1080 ongeveer 7%. De code doet dat bewust;
  of het anders moet is een keuze voor Michel.
- Unified impact: gedeelde speler op Android, geen backend- of bronpad. Geen toestelbewijs.

## [2026-12-23] Unified: Pleya Server doet mee aan de koppeling van afleveringen

- Roadmap A-26, branch `claude/app-server-afleveringsgegevens` (gestapeld op `claude/server-afleveringsgegevens`): de app leest de zeven velden uit [specificatie 9.4c](pleya-protocol-v1.md); grootte en duur van Pleya Server voeden de regel "hetzelfde bestand", bitrate, HDR en Dolby Vision vullen de bestaande velden, en het nummer en de datum die de server van de plek afleidt worden gelezen maar niet gewogen, zodat ze nooit "anders" beslissen tegen een gelijk afleveringsnummer. Een server zonder de velden gedraagt zich als voorheen. Niet op een echte server gemeten.
- Merkbaar: dezelfde Special kan nu ook tussen Pleya Server en een andere server wisselen als beide hetzelfde bestand hebben; HDR staat er alleen bij `smpte2084` en `arib-std-b67`, niet bij `bt2020-10` of `bt2020-12`; Pleya Server telt met de bitrate even volledig als Plex, dus bij verder gelijke bronnen zonder onthouden keuze of voortgang kan de standaardbron verschuiven (bedoeld, hoofdstuk 4.7); bij direct afspelen volgt de ringbuffer de bitrate zoals bij Plex. Open: bij een HLS-levering als remux of direct stream geldt die grotere buffer ook, zonder nut.

## [2026-12-22] Unified: hetzelfde bestand op twee servers is dezelfde aflevering

DEC-221 (Hetzelfde bestand is dezelfde aflevering; op speelduur alleen wordt niets beslist), Roadmap
A-07 onder A-26, branch `claude/aflevering-afdruk`. Twee reviewrondes; niet op een echte server gemeten.

- Zeggen nummers en datums niets over twee afleveringen op hetzelfde nummer, en hebben beide servers
  hetzelfde bestand (grootte op de byte, duur binnen een seconde, op één rij per lijst), dan geldt dat
  als bewijs. Merkbaar bij Specials tussen Plex, Jellyfin en Emby: dezelfde Special kan nu van server
  wisselen en meedoen bij een markering. Een eigen nummer of datum gaat altijd voor.
- Voor Pleya Server en de lokale map verandert er niets: die sturen geen grootte of geen duur.
- Geprobeerd en geschrapt: afleveringen herkennen aan de speelduren van een seizoen. Bij het markeren
  van een seizoen gingen goede markeringen verloren en kwamen er in zeldzame gevallen foute bij; dat
  was met speelduur alleen niet dicht te krijgen. De reden en de cijfers staan in het besluit.
- Acceptatietest in de repo: 1.500 verzonnen seizoenen op drie servers, 0 goede markeringen verloren en
  0 foute erbij tegenover het gedrag zonder deze regel.

## [2026-12-22] Ondertitelgrootte: tekst die als ASS binnenkomt volgt de gekozen grootte

Roadmap A-12, branch `claude/ondertitel-grootte`, registerregel PLR-SUBKIND-1222 in
[tvos-fysieke-correctieronde](tvos-fysieke-correctieronde.md). Melding Michel, 22 december: ondertitels
verschillen vaak in grootte tijdens het afspelen.

- Onderzocht met de mpv-bron (v0.41, de versie in MPVKit) en een losse mpv-proef op een venster van
  1920x1080. Gewone tekstsporen (SRT, WebVTT, mov_text; ingebed of los) zijn bij dezelfde stand even
  groot op 720p, 1080p, 4K, 4:3 en 2,39:1. Na #719 klopt ook de compensatie voor zoom en beeldvullend
  in de code; op een toestel is dat nog niet bevestigd.
- Hersteld: een tekstspoor dat FFmpeg naar ASS heeft omgezet (de standaard van FFmpeg voor MKV, en wat
  een omzetting op een server oplevert) tekende mpv uit de vaste kop van FFmpeg: 16/288 van de
  beeldhoogte, dus altijd even groot, wat je ook kiest, en kleiner op 2,39:1. Gemeten: 36 px bij Klein,
  Normaal en Groot, 26 px op 1920x800, waar SRT 27, 35 en 55 px geeft. Pleya herkent precies die kop
  (384x288 en één stijl die in elk veld gelijk is aan die van FFmpeg) en zet voor dat spoor
  `sub-ass-override` op `force`; daarna 27, 35 en 56 px op beide beeldverhoudingen. Elk ander ASS-spoor
  houdt zijn eigen opmaak, ook een met alleen een eigen kleur of plek. Een gekozen `force` of `strip`
  blijft staan, en met `sub-ass-override` in de eigen mpv-configuratie doet Pleya niets. Alle platforms
  met mpv, alle backends.
- Grenzen van die fix, na review: een omgezette regel met een eigen plek of grootte houdt zijn oude
  grootte, dus binnen zo'n bestand kan verschil zitten; vet en cursief uit de instellingen werken er in
  mpv 0.41 waarschijnlijk niet op (uit de bron, niet gemeten); op 2,39:1 staat de tekst voortaan in de
  zwarte balk, net als SRT.
- Niet in de app op te lossen, wel bewezen: ASS met eigen opmaak volgt de grootte-instelling niet en
  schaalt met het beeld (kleiner bij balken); een SRT-regel met `<font size>` krijgt die grootte (70 px
  tegen 27); beeldondertitels (PGS, VobSub) en ingebrande ondertitels hebben een vaste grootte.
- Unified impact: gedeelde speler, geen backend- of bronpad. Geen toestelbewijs: deze sessie had geen
  Apple-toestel of simulator.

## [2026-12-22] Unified: een afleveringsnummer koppelt niet meer op eigen houtje

Punt 1 van de compatibiliteitsmonitor van december, DEC-220 (Een aflevering koppelt op haar eigen
bewijs, het nummer is de terugval), Roadmap A-07 onder A-26, branch `claude/afleveringskoppeling`.
Gevonden met tests, niet op echte servers.

- Nummeren twee servers een deel van een seizoen anders (dvd-volgorde, één aflevering extra vooraan) en
  blijkt dat uit de nummers van de afleveringen zelf of uit de datums, dan speelt en markeert Pleya de
  verkeerde niet meer. Blijkt het nergens uit, dan geldt het nummer zoals eerst.
- Een seizoen op gezien of ongezien zetten raakt op de andere server alleen de afleveringen die beide
  servers in hun lijst hebben. Een rij zonder afleveringsnummer telt daarbij mee als extra, en geeft een
  server geen of een lege lijst, dan gaat er niets heen.
- Weet de server van de pagina niets over een aflevering en spreken twee andere elkaar tegen, dan doet
  er één mee, niet allebei. Dat geldt voor de hele markering, ook in het menu op tv.
- Zet je tijdens zo'n markering zelf iets anders, dan wint dat, ook op de servers die nog aan de beurt
  zijn. Verder kijken ververst per server één keer per seizoen in plaats van na elke aflevering.
- Na een bestand met twee afleveringen op Jellyfin of Emby volgt de aflevering erna, niet de tweede
  helft van een andere server.
- Een Special speelt van de server waar hij staat, tenzij bewezen is dat de andere dezelfde heeft.

## [2026-12-22] Jellyfin 12 en Emby: scrubbeelden, lijstvelden, subcollecties

Punten 2, 3, 7, 9 en 10 van de compatibiliteitsmonitor, Roadmap A-26, branch `claude/jellyfin-emby-fixes`.
Uitkomst per punt: [KOPPELINGEN](plans/2026-12-21-pleya-afmaken/KOPPELINGEN.md).

- De previewbeelden bij het scrubben laden weer op Jellyfin 12. Die versie weigert het token onder de
  oude naam `api_key`; Pleya stuurt nu `ApiKey`.
- Emby: jaar, scores en laatst bekeken staan nu ook in lijsten. Verder kijken staat daardoor in de goede
  volgorde en de kijkgeschiedenis van een Emby-server komt mee. Jellyfin-verzoeken zijn ongewijzigd.
- Een download en een nieuwe sync-regel op een collectie nemen ook de titels uit subcollecties mee, elke
  titel één keer. Een bestaande regel blijft doen wat hij deed. Wil je de subcollecties erbij,
  verwijder dan de synchronisatieregel (de downloads blijven staan) en houd de collectie opnieuw
  gesynchroniseerd.
- Instellingen die tijdens het laden al gevraagd worden, geven niet meer een half geladen antwoord, en een
  mislukte keer laden wordt opnieuw geprobeerd.
- Emby: direct afspelen heet in het serverdashboard nu direct afspelen, niet direct streamen.
- Unified: Plex, Pleya Server, de lokale map en Pleya Share zijn ongewijzigd.

## [2026-12-22] Trakt klaar voor 2027 en geblokkeerde titels in Aanvragen

Roadmap BP-07 en A-21, onderdeel van A-26, branch `claude/trakt-2027`.

- Inloggen bij Trakt, de sessie verversen en loskoppelen lopen via `auth.trakt.tv`. Trakt handhaaft dat
  vanaf 1 februari 2027; daarna kan inloggen via het oude adres mislukken. Weigert het nieuwe adres het
  token van een bestaande koppeling, dan probeert Pleya één keer het oude. Lukt dat ook niet, dan vraagt
  Pleya opnieuw te koppelen. Bij een storing blijft de koppeling staan en wacht Pleya 30 seconden tot de
  volgende poging. Of een echte oude koppeling dit nodig heeft, is nog niet gemeten.
- Loskoppelen wist de koppeling eerst op het toestel en trekt haar daarna pas in bij Trakt. Een herstart
  of profielwissel brengt haar dus niet terug. Bevestigt Trakt het intrekken niet, dan zegt Pleya dat.
- Wissel je van profiel terwijl Trakt de sessie ververst, dan blijft de nieuwe sessie bewaard voor het
  profiel waar ze bij hoort.
- Antwoorden van de inlogroutes komen niet meer in het logboek, alleen de status en de foutcode, en een
  tokenverzoek volgt geen doorverwijzing naar een ander adres. De activeringspagina opent alleen op
  trakt.tv.
- "Gezien" en cijfers van Trakt lezen nu de hele lijst in plaats van de eerste pagina. Mislukt er
  onderweg iets, dan telt de laatste goede lijst, nooit een halve.
- Trakt en Simkl krijgen de appnaam en versie mee, verder niets over de gebruiker of het toestel.
- Een titel op de blokkeerlijst van Jellyseerr of Seerr (versie 2 en hoger) heet "Geblokkeerd", in alle
  16 talen, en heeft geen aanvraagknop meer. Ook Big P stelt hem niet voor als aanvraag. Bij Overseerr
  betekent dezelfde code "verwijderd": die titel blijft aan te vragen.

## [2026-12-22] Een serie zonder afleveringen staat niet meer op gezien

Roadmap A-06, branch `claude/app-nul-van-nul`.

- Een serie, seizoen of collectie met 0 van 0 telde als gezien: vinkje, "gezien" in het menu en
  weggelaten uit "niet gezien". Dat geldt nu voor geen enkele bron meer.
- De lokale bibliotheek gebruikt dezelfde regel als de rest van de app, dus ook de filters in de
  catalogus en de bibliotheek als die aan staat. De bronregel ook. Een serie die je deels zag, staat
  daar niet meer op gezien.
- Een nieuwe scan ververst het aantal afleveringen samen met het aantal gezien. Een uitgekeken serie
  blijft zo gezien als er een aflevering verdwijnt.
- Heeft een titel op een server geen afleveringen en op een andere wel, dan telt de gevulde kopie.

## [2026-12-22] Focus op Apple TV blijft bij de pagina die je opende

Roadmap A-11, CW-FOCUS1, branch `claude/tv-focus-vervolg`. Vervolg op PR #754.

- Verdwijnt er een kaart of rij uit Home terwijl een net geopende pagina nog laadt, dan houdt die
  pagina de focus.
- Verdwijnt de laatste rij van Home, dan gaat de focus naar de navigatie.
- Geregistreerd voor na de release (CW-FOCUS2): de focus valt nog weg op Films en Series als een
  hele rij verdwijnt, en in het volledige overzicht als een hele groep verdwijnt.
- Niet gedraaid: tvOS-simulator en Apple TV.

## [2026-12-22] Relay naar een ondersteunde Go-versie

Onderhoud uit Roadmap A-26, branch `claude/onderhoud-relay`.

- De relay (`server/`, `ice.pleya.app`) bouwt met een ondersteunde Go-versie, vastgezet op patch en
  digest. Nieuwe tests leggen vast wat hij van de standaardbibliotheek erft.
- De pagina's na het koppelen van MyAnimeList of AniList noemen nu Pleya.
- CI bouwt en test de relay, op dezelfde Go als de container.
- `server/README.md` beschrijft bijwerken en terugzetten.

## [2026-12-22] Meer info in Verder kijken opent de titel (Apple TV)

Roadmap A-11, CW-INFO1, branch `claude/oude-fixes-1`. Overgenomen uit PR #602.

- Lang Select op een aflevering in Verder kijken en dan Meer info opent de serie, op de juiste
  aflevering. Het begon eerst af te spelen.
- Terug zet de focus weer op dezelfde kaart. Dat geldt ook in het volledige overzicht.
- Korte Select is niet veranderd: een film opent zijn pagina, een aflevering volgt de instelling
  Aflevering-actie.
- Na een verversing blijft een kaart in zijn eigen groep van het overzicht staan (Hervatten of
  Volgende afleveringen).
- Niet gedraaid: tvOS-simulator en Apple TV.

## [2026-12-22] Big P zegt wanneer een controle zijn limiet haalde

Roadmap BP-09, BP-DOCTOR-LIMIT, branch `claude/oude-fixes-1`. Overgenomen uit PR #348.

- Een te grote bibliotheekcontrole stopt na 100 aanvragen. Big P zegt dat nu en vraagt om een
  kleiner deel van de bibliotheek, in plaats van "probeer het opnieuw". In alle zestien talen.

## [2026-12-22] Unified: één kaart als een serie per server anders heet

Roadmap A-07, FOLLOWUP-1110-CW, DEC-224 (De titel beslist in de gedeelde identiteitsketen niet meer
of twee kopieën vergeleken worden), branch `claude/oude-fixes-1`. Overgenomen uit PR #663.

- "La Casa de Papel" op de ene server en "Money Heist" op de andere is één kaart in Verder kijken
  als het nummer van de serie gelijk is. Zonder gelijk nummer blijven het twee kaarten.
- Een Plex-bibliotheek op een oude agent telt nu mee met het nummer uit haar guid.
- Verwante titels, het huboverzicht, afspeellijsten en collecties van Plex sturen de nummers mee.
- Verder kijken zoekt nummers één keer per half uur op en wacht niet eindeloos op een trage server:
  hooguit 3 seconden per antwoord en 5 seconden aan nieuwe vragen per rij.
- De focus en Terug blijven op dezelfde kaart als een tweede server erbij komt of wegvalt, ook bij
  Jellyfin en Pleya Server.
- Verdwijnt de kaart waar je op staat uit een Home-rij, dan gaat de focus naar de kaart waarin hij
  opging of naar de buurkaart. Eerst sprong de volgende druk naar de hero.
- Tijdens het afspelen ververst Verder kijken alleen nog bij het begin en het einde, niet bij elke
  voortgangsmelding (A-06; gemeten: 92 keer in 68 minuten).
- Een lokale map en Pleya Share voegen niet samen. iPad, Android-tablet en desktop tonen in Home-rijen en
  zoeken nog losse kaarten (A-17).

## [2026-12-22] iPhone-speler: één paneel voor ondertitels, audio en kwaliteit

Keuze 5 van de UI-herziening van december (scherm I8), Roadmap A-10, branch
`claude/speler-sporenpaneel`. Rij 20 in het iOS-register blijft open.

- Eén knop opent één paneel met drie tabs. Tekstgrootte, vertraging en ondertitels zoeken staan erin;
  tekstgrootte zat op de telefoon alleen in Instellingen. Een lange lijst vervaagt aan de rand waar
  hij verder loopt.
- Kiezen doet hetzelfde als voorheen: dezelfde spelersaanroepen en opgeslagen voorkeuren, ook offline.
  Een enkel audiospoor staat er nu bij als wat er speelt; te kiezen was het ook eerder niet.
- De bediening blijft staan zolang het paneel of de vertragingsbalk open is. Tijdens het wisselen van
  bron tonen de sporenlijsten dat ze laden. Kwaliteit en versie blijven dan te kiezen, ook als het
  eerste beeld uitblijft. Picture-in-picture sluit het paneel, de balk en de afspeelinstellingen.
- De vertragingsbalk past nu op een iPhone in portret, en een lange versienaam drukt de titel in de
  afspeelinstellingen op de iPhone niet meer weg.
- "Ondertitel synchronisatie" heet nu "Ondertitelvertraging", en in alle talen gebruikt de titel
  hetzelfde woord als de rij Vertraging. Dat geldt ook op de andere platforms en in Instellingen. Op de
  iPhone staat er "0 ms" en "+100 ms", met spatie.
- Op een smalle Android-telefoon loopt de vertragingsbalk niet meer over; de titel geeft mee.
- iPad, Android-telefoon, desktop en tv houden verder hun eigen sheets en paneel.

## [2026-12-22] Detailknoppen: één notatie en de reviewpunten

Vervolg op schermkeuze 3 en 10, Roadmap A-05 en A-25, branch `claude/detail-knoppen`.

- Een aflevering heet op de iPhone- en tv-detailpagina overal "S2 A1": knop, metaregel, kaarten en
  afleveringsrijen. Kijktijd en resttijd zijn hetzelfde geschreven ("2 u 46 min"). iPad, desktop en
  andere schermen houden hun eigen notatie.
- In de laatste minuut staat er geen resttijd meer op de knop, dus nooit "nog 0 min".
- Bij grote tekst breekt de resttijd op de iPhone-knop niet meer af en past de knoppenrij op tv.
- De genres staan op de iPhone één keer. Pas bij meer dan twee staat de volledige lijst eronder.

## [2026-12-22] Detail op de televisie: vier acties en één sporenregel

Schermkeuze 10 (T2, TVUX-22), Roadmap A-25, branch `claude/detail-knoppen`.

- De rij is Hervatten, Opnieuw, Kijklijst (met woord) en Meer. De hoofdknop noemt aflevering en
  resttijd: "Hervatten · S2 A1 · nog 17 min". Gezien en Beoordelen staan in Meer; Menu en een
  gegeven cijfer brengen de focus terug op Meer.
- Onder de rij staat één regel met beeld, geluid, ondertiteling en de bron. Bij één bron staat de
  bron er niet en slaat DOWN de regel over.
- Op een seizoentab staat de activiteit naast de acties, zodat de regel zonder scrollen past.
- Offline is er geen Meer, dus dan blijft Gezien op de rij.
- Android TV krijgt dezelfde rij en regel; Download blijft daar als vijfde actie staan.
- Niet gedraaid: tvOS-simulator, Apple TV en Android TV.

## [2026-12-22] Filmdetail op de iPhone: vijf acties en de bron in de tabel

Schermkeuze 3 (I2), Roadmap A-05, branch `claude/detail-knoppen`. Herziet DEC-140 op de actierij en
de plek van de bron; de opbouw van de pagina blijft.

- Vijf acties met één woord: Kijklijst, Trailer, Gezien, Download, Meer. Beoordelen staat onder Meer
  en opent hetzelfde venster, dus een cijfer bereikt nog steeds de andere bronnen van de titel.
- De hoofdknop noemt de resttijd van de bron die speelt: "Hervatten · nog 1 u 41 min".
- Bron is de eerste rij van de techtabel ("Pleya Server · 2 bronnen") en opent de bestaande
  bronkeuze. Bij één bron staat er geen rij.
- Collectie en verwante titels staan direct onder de cast, boven recensies en extra's.
- Download verschijnt alleen als de gekozen bron het kan. Het downloaden zelf blijft op de
  hoofdbron.

## [2026-12-14] Unified: een serie die servers verschillend indelen

Plex kan sinds 10 december gesplitste TMDB-series als één serie tonen, bijvoorbeeld Menendez als
Monster seizoen 2. Deelt die serie een providernummer met een losse serie op Jellyfin of Emby, dan
koppelde Pleya S1 A1 van de ene aan S1 A1 van de andere. Gevonden in de code, niet op een server
nagebootst. DEC-215 (Een seizoensnummer geldt alleen bij dezelfde indeling), Roadmap A-07, branch
`fix/unified-season-numbering`.

- Uitzenddatums bepalen of twee bronnen hetzelfde nummeren. Zo niet, dan slaan afspelen, volgende
  aflevering, "waar was ik" en kijkstatus die bron over.
- Verder kijken en zoeken voegen zulke afleveringen niet meer samen op één kaart.
- Het contextmenu op tv slaat die bron ook over. Bij een losse aflevering kijkt het alleen naar de
  eigen datum. Is een server niet te lezen, dan meldt het een onvolledige markering.
- Twee losse series van één titel op dezelfde server worden uit elkaar gehouden op serie-id.

## [2026-12-08] Series met een nieuw seizoen of nieuwe aflevering weer bovenaan

Melding: drie series met een nieuw seizoen of een nieuwe aflevering stonden op Home in
"Onlangs toegevoegd in Series", maar niet bovenaan "Recent toegevoegde series" op de Series-tab.
DEC-235 (Series ordenen op de laatst toegevoegde inhoud), Roadmap A-06, branch
`fix/series-recent-nieuwe-afleveringen`.

- De rij sorteert op wanneer er voor het laatst iets bij een serie kwam (serie, seizoen of
  aflevering), over alle servers heen. Het bleef één kaart per serie, hooguit 12.
- Plex en Pleya Server halen dat uit hun eigen lijst van recent toegevoegd; Jellyfin en Emby
  sorteren op `DateLastContentAdded`. Op Pleya Server was de rij eerder altijd leeg, omdat die
  lijst geen series bevat.
- De eigen datum van toevoegen van een serie blijft gelijk; het nieuwe veld heet
  `lastContentAddedAt`.
- Alle series heeft de sortering Nieuwste aflevering (telefoon en Apple TV), niet Alle films.
  Plex sorteert op `episode.addedAt`, Jellyfin en Emby op `DateLastContentAdded`. Met Pleya
  Server of een lokale map in de catalogus is de sortering er niet: die hebben hem niet. Een
  opgeslagen Nieuwste aflevering valt daar terug op Recent toegevoegd.
- Na review: Plex laadt voor de rij alleen de 16 series die hij nodig heeft, in één lichte
  aanvraag, en series uit verborgen bibliotheken helemaal niet. Eerder kon dat twintig zware
  aanvragen per server kosten. De hubs op Home wachten niet meer op deze rij.
- Na review: in Alle series stijgt de datum binnen één bibliotheek nooit tegen de volgorde van
  de server in. Een Plex-serie buiten het recent-toegevoegd-venster of een Jellyfin-serie zonder
  datum van de laatste aflevering kwam eerder soms te hoog uit.
- Tweede review: een Plex-serie onder dat venster sorteert op de bovengrens (het oudste item van het
  venster), niet meer op de dag dat ze binnenkwam, zodat één oude serie de rest niet omlaag trekt.
  Afgeleide datums staan alleen in de sorteersleutel; Apple TV toont onder een kaart alleen de
  datum die de server gaf. Plex vraagt per serie alleen opnieuw als de server de gebundelde
  aanvraag weigert, niet als hij niet bereikbaar is.
- Derde review: Plex dateert series in Alle series nu exact uit de afleveringen van de bibliotheek
  zelf (nieuwste eerst, tot 3000 per bibliotheek), niet meer uit de lijst van recent toegevoegd
  over de hele server. Een oude serie met een nieuwe aflevering staat daardoor goed tegenover
  Jellyfin. Apple TV toont bij deze sortering alleen een datum die een server gaf.
- Vierde review: een pagina wacht hooguit 6 seconden op die afleveringen, zodat de pagina niet
  meer op de time-out van 10 seconden strandt; wat niet op tijd gedateerd is gaat zonder datum mee
  en blijft op de plek die Plex gaf, in plaats van de hele bibliotheek onder Jellyfin te trekken.
  Een opnieuw gevraagde eerste pagina leest verder in plaats van opnieuw. Alleen Alle series leest
  afleveringen, de bibliotheektab en de gedeelde sectie niet, en zonder `includeGuids`.
- Vijfde review: een serie die de leesronde niet bereikte sorteert op de laatst gelezen
  aflevering in plaats van bovenaan; zonder enige gelezen aflevering komt ze na alles wat gedateerd
  is. De wachttijd telt de ophaling van de pagina mee (samen hooguit 9 seconden). Een eerste
  pagina gaat alleen verder met de oude leesronde na een time-out van minder dan 30 seconden
  geleden. Een collectie houdt de series erachter niet meer tegen.
- Zesde review: een collectie bovenaan een Plex-pagina krijgt de sleutel van de eerste gedateerde
  serie erna, zodat de bibliotheek niet onder een andere server zakt. Na verversen leest Plex de
  afleveringen opnieuw, ook vlak na een time-out. Een serie die de hele stroom niet tegenkwam
  krijgt geen sleutel.

## [2026-12-04] Alle films en Alle series tonen nieuwe titels

Melding: nieuwe films stonden op Home maar niet in Alle films of Alle series. DEC-214 (Alle films
en Alle series halen nieuwe titels op bij het openen), Roadmap A-06, branch
`fix/catalogus-nieuwe-titels`.

- Openen ververst de catalogus stil als hij ouder is dan twee minuten, net als Home. Zonder lokale
  index (de standaard) laadde de catalogus maar één keer per sessie.
- Een nieuwe titel komt bij het openen op zijn plek in de sortering, niet achteraan de geladen
  lijst. Op Apple TV opent de pagina dan bovenaan. Een tweede server die offline blijft houdt dat
  niet tegen; alleen een bibliotheek met kaarten in beeld die deze ronde faalde laat het wachten.
- De lokale index ziet een nieuwe titel bij de volgende synchronisatie in plaats van na een uur.

## [2026-11-13] CI: Unit Tests in vier shards, Verify per platform op een eigen runner

Twee checks bepaalden de wachttijd van elke PR: `Unit Tests` met één `flutter test` van 26 tot 28
minuten, en `Verify - macOS + iOS simulator` met drie scenario's na elkaar in 28 minuten (gemeten
op #690, #692 en #693).

- `Unit Tests` draait als vier shards, per testbestand verdeeld (gesorteerd, om en om). Gemeten op
  #697: 7 tot 9 minuten per shard. De som over de shards is gelijk aan één run op main: 14713
  tests geslaagd, 246 overgeslagen.
- `--total-shards` van `flutter test` bleek ongeschikt: elke shard laadde toch alle 1138
  testbestanden (17 minuten voor een kwart van de tests), en een test die op een eerdere test in
  hetzelfde bestand leunt faalde.
- `Verify` draait macOS en de iOS-simulator op een eigen runner: 8 en 17 minuten. De twee
  iOS-scenario's blijven samen en in volgorde. Los op een eigen runner faalde
  `ios.unified.artwork-fallback` op zijn catalogus-assert; of dat aan volgorde of aan een koude
  simulator ligt is niet uitgezocht.
- De checknamen hebben nu een achtervoegsel per poot. Main heeft geen required checks, dus niets
  wacht op de oude namen.

## [2026-10-31] Unified: één titel over servers heen

Een serie wisselde mee met de gekozen bron en voortgang op de ene server bestond op de andere niet.
DEC-205 (Eén titel over servers heen), Roadmap A-07, op branch `feat/unified-one-title`.

- Serie: pagina en afleveringslijst blijven van de hoofdbron. Afspelen koppelt op seizoen- en
  afleveringsnummer aan de gekozen server (`UnifiedTitlePlayback`, `SourceEpisodeIndex`); ontbreekt de
  aflevering daar, dan speelt hij zonder melding vanaf een server die hem wel heeft.
- Speler: de volgende aflevering blijft op de gekozen server, vult een gat aan uit een andere bron en
  keert daarna terug.
- Voortgang en gekeken-status gaan via de kijkstatuswachtrij naar alle servers met die titel
  (`mirroredProgress`), behalve bij niet-vergelijkbare runtimes. De replay slaat de trackers over.
- Wijzigen vervangt de route niet meer zolang de hoofdbron de pagina houdt. Sporen en technische
  gegevens komen van de gekozen server; menu-acties op die pagina werken op de gekozen bron.
- Ook opgelost: de TV-picker gaf ongestempelde bronnen door, waardoor de hoofdbron na een eerste keuze
  de pagina niet hield, en een bron die de picker pas later vond gaf een `StateError` in `buildRouteContext`.
- Op Apple TV was Wijzigen niet met de afstandsbediening te bereiken: de actierij stuurde DOWN er voorbij.
- Reviewronde: de speler volgt na een geleende aflevering de samengevoegde volgorde, ook voor Vorige en
  bij meerdere gaten. Sessies en markeringen zonder groep van twee bronnen zoeken de andere bronnen op
  bewezen identiteit. Eén markering telt één kijkbeurt. Herkijken op de eigen server blijft staan.
  Jellyfin- en Emby-placeholders tellen niet als aanwezig. Een verwijderde gekozen kopie verdwijnt van
  de pagina. Het posterhashen na een scan draait buiten de UI-thread.
- Fixronde na de build: een stop na een profielwissel schrijft niets meer onder het nieuwe profiel, en de
  replay-lus stopt bij een wissel. Een spiegeling verlaagt een kopie nooit, behalve als gekeken, ook niet
  bij een rij die lang wachtte. Specials krijgen geen kopie, markeringen krijgen de runtimecontrole, en
  een serie- of seizoenmarkering raakt alleen seizoenen op beide servers. `agents.none` en `local://`
  bewijzen niets. Gekeken volgt de drempel, ook bij een gemiste stop, en offline afgekeken sessies
  bereiken alsnog de kopieën. De nieuwste actie per item wint en de interface wacht niet op kopieën.
  Een replay meldt zich als kopie, zodat de pull geen tweede Trakt-telling maakt. Rijen zonder pogingen
  krijgen elke zes uur een nieuwe ronde. Spiegelen en zoeken alleen op servers die de kijker zelf beheert.
- Tweede challenge: een schrijfactie vraagt gedeeld id-bewijs, ook naar bronnen van de kaart. Een spiegeling
  pakt op Pleya Server een lopende sessie de lease niet af (`reclaim`). Een mislukte start bewaart de rij
  op Jellyfin, Emby en Pleya Server. Een herkijkpositie bereikt een eerder gekeken kopie. De verse positie
  op de gekozen server wint van de meegenomen. Pleya Server geeft alle afleveringen van een lange serie,
  ook boven 500. Offline kijken bereikt de kopieën na de replay, ook een deel. Een onderbroken wissen van
  de lokale bibliotheek wordt bij de volgende start afgemaakt.
- Eindreview: een kopie krijgt geen start en stop meer, want een start telt op Jellyfin als kijkbeurt en
  haalt op 10.x gekeken weg. Jellyfin en Emby via `UserData`, Plex via `/:/progress`, Pleya Server via
  `reclaim` zonder positie op een gekeken kopie (`CopyStateClient`). Een afgekeken stand telt één keer.
  Een rechtstreekse markering ruimt een wachtende rij op. Een server die niet verbonden is, valt niet af.
  De markering in het TV-menu valt op een eigen bron. Specials ook daar niet op nummer.
- Grenzen: downloaden op de detailpagina blijft op de hoofdbron, een externe speler schrijft niet door.

## [2026-10-29] Unified: Pleya Server voegt mee op bewezen TMDB-nummers

Dezelfde serie op Plex en Pleya Server stond twee keer in Series, Films, Zoeken, Home en Verder kijken,
omdat DEC-063 Pleya Server uit elke samenvoeging hield (`_neverMergedBackends`) en de server geen
nummers doorgaf. DEC-192 (Pleya Server in unified), Roadmap A-07, vervangt dat voor Pleya Server; Pleya Share blijft apart.

- Server: `Item.external_ids {tmdb}` voor een geslaagde match, anders `null`; additief optioneel
  antwoordveld, openapi, protocol 9.4a, fixture, web-types opnieuw gegenereerd.
- App: `fetchExternalIds`, `findByIdentity` en `findAllByIdentity` op TMDB-nummer, geen titelterugval;
  een server die een titel niet kan bewijzen gooit en staat in de dekking als niet gecontroleerd.
  Een paar met een Pleya-Serverbron krijgt nooit de titel-plus-jaar-terugval. Verborgen bibliotheken
  lekken niet via een zoektreffer zonder bibliotheek.
- 30 okt: de nummers uit lijstantwoorden (Plex `includeGuids=1` ook op bibliotheekpagina's en zoeken, Jellyfin `ProviderIds` in de browsevelden, Pleya `external_ids`) beslissen de identiteit; dezelfde serie onder een andere titel of jaar is één kaart, zonder verzoek per titel. Verify kan twee fixtureservers tegelijk draaien (`seed_second`, `fixture_mutate_second`, `connections_seed`); scenario `ios.unified.two-servers`.
- Bewijs en grenzen: `docs/reports/2026-10-29-unified-pleya-server.md`.

## [2026-10-11] CI: padscoping in ci.yml, antwoordvangst in één testrun

Een docs-PR wachtte op de Flutter-testsuite (p50 16 minuten) en de Go-databasejob (11,5), die er
allebei niets over zeggen. Op de piekdag van 10 oktober stond elke job daardoor 17 tot 30 minuten in
de rij, want de limiet van 20 gelijktijdige Linux-jobs was bereikt.

`ci.yml` heeft nu een eigen `Bereik bepalen`, volgens het patroon van `server-web.yml` en
`pleya-verify.yml`: elke job blijft verschijnen en slaagt, en alleen een geslaagde `changes`-job met
expliciet `false` slaat het werk over. Push op main en handmatige runs draaien alles, want
`scripts/ci_changed_files.sh` geeft daar alle bestanden terug.

- Unit Tests, Code Analysis en Native Formatting slaan over bij wijzigingen die alleen in `docs/`,
  `pleya_server/`, `pleya_web/`, `website/`, `.githooks/`, `.claude/` of root-markdown vallen. Ze
  draaien wel bij `docs/pleya-protocol/`, `docs/pleya-protocol-v1.md` en `docs/assets/`, en bij de
  twee scripts die `test/scripts/pleya_server_verify_local_test.dart` leest
  (`pleya_server/scripts/verify-local.sh`, `pleya_web/scripts/build-into-server.sh`).
- De Go-databasejob en het server-filter in `server-web.yml` kijken ook naar
  `pleya_verify/redact/` en `docs/pleya-protocol-v1.md` (beide door `go-tool.sh` in de testcontainer
  gemount en door Go-tests gelezen) en naar `scripts/check_server_responses.py`.
- `Verify - portable (Linux)` draait bij `pleya_verify/`, het protocol, de validator, `.fvmrc` en
  de twee bestanden buiten `pleya_verify/` die runnertests lezen of uitvoeren
  (`scripts/tvos_sim.sh`, `lib/automation/automation_input.dart`).
- De antwoorden voor de contractcontrole worden in de gewone testrun vastgelegd
  (`PLEYA_RESPONSE_DIR` met `-count=1`); de tweede run van `internal/api` (4,7 minuten) is weg.
- `Authority Files Merge` draait ook `scripts/masterlist_counts.sh --check`, ook als de
  authority-controle ervoor faalt.

`scripts/ci_scope_selftest.sh` voert de echte filterstappen uit tegen 22 voorbeeldwijzigingen en
faalt als een uitkomst afwijkt, als een stapconditie iets anders is dan een van de toegestane
open-vallende vormen, of als een test in `pleya_verify/` een bestand buiten die map leest dat het
portable-filter niet dekt. Hij draait als stap in `Bereik bepalen` van `ci.yml`; faalt hij, dan
draaien de gestuurde jobs alles. Een nieuwe Fluttertest die een bestand buiten `lib/` en `test/`
leest, hoort in de uitzonderingen van het flutter-filter; voor Fluttertests zoekt de selftest die
paden niet zelf op.

Eerste echte run (PR #264, die zelf `ci.yml` raakt en dus alle jobs liet draaien): `Bereik bepalen`
14 tot 17 seconden per workflow, `Unit Tests` 17 min 17 s, `Pleya Server (Go, database)` 5 min
27 s (de oude job rapporteerde 11,5 minuten p50), `Code Analysis` 6 min 42 s, `Verify - macOS +
iOS simulator` 12 min 23 s. De winst voor een docs- of serverwijziging blijkt pas uit de run van
een PR die geen `ci.yml` raakt; die meting staat in de PR-omschrijving van deze wijziging.

## [2026-09-25] iCloud-voorkeurensync: tweede eindfixronde DEC-134

Drie punten uit de herreview. Cloudsleutels passen nu binnen de 64 bytes die KVS per sleutel
toestaat: het Plex Home-profiel-id en de `serverId:libraryId` staan er als korte hash in, de
volledige per-bibliotheeksleutel reist in het record (`k`), en de transport weigert een te lange
sleutel. Tot nu toe reisden `hidden_libraries`, `library_order` en `library_*` op hardware dus niet.
Een accountwissel is weer strikt read-first; de heuristiek "een record van dit toestel betekent
hetzelfde account" is teruggedraaid, omdat A, B, A waarden van B naar A duwde. Een beurt legt haar
generatie vast vóór de eerste await en de v1-import stopt als de beurt niet meer actueel is.

Let op na de upgrade: voor een Plex Home-profiel wint het toestel dat als eerste synchroniseert
`hidden_libraries` en `library_order`. Wie per toestel bewust een andere inrichting had, ziet die
eenmalig overschreven. Staat in de releasenotes.

## [2026-09-24] iCloud-voorkeurensync: herstelronde DEC-134

Acht taken in `fix/icloud-sync`. De KVS-listener is in productie aangesloten, de revisie-envelop
reist mee en beslist bij het toepassen, verwijderingen reizen als tombstone en de prune verdwijnt
onder v2, de status meldt geen verzending bij een uitgelogd iCloud en laat een quota-melding staan,
een accountwissel leest eerst, de taalvoorkeuren van het Pleya-profiel reizen als
profiel-gesleutelde map, acht `JsonPref`-sleutels zijn geregistreerd en acht toestelgebonden
instellingen synchroniseren niet meer. Bewijs: unit tegen `FakeTransport`; hardware open, recept in
de spec. Zie DEC-134 en `docs/icloud-sync-repair-register.md`.

## [2026-09-24] Pleya Server S2.4 gereed en gates ronde 2

Op `integration/pleya-server-completion` zijn de rescue-migraties als `0010` (S2.4) en `0011`
(loudness) geland, de runner kreeg `Cancel`, `Retry` en `List`, de scanner stopt binnen één walk-stap
en na een mislukte probe geldt een backoff op `probe_attempts`. Protocolvenster 2 leverde zes
endpoints (`POST /libraries/{id}/scan`, `GET /scans`, `/scans/{id}`, `/jobs`, `POST /jobs/{id}/cancel`,
`/retry`) met matrixrijen 33-38 en `job` als achtste foutdomein; laatste commit `9c5ee266`. Gates
ronde 2 zijn gedraaid zonder Pleya Verify en zonder volledige `flutter test`. `verify-protocol.sh` en de
CI-stap voor `./internal/api/` kregen `-timeout 30m`. Open: 3 Fluttertests van `main`, 77 goldens en de
authority-gate (5 fail tot de main-sync).

## [2026-09-20] Pleya Server completion-re-baseline gestart

De onvoltooide S2.4-migratie is eerst zonder herschrijven vastgelegd op
`rescue/pleya-server-s2.4-2026-09-20` (`6047fb00`). Daarna is
`integration/pleya-server-completion` vanaf actueel `main` (`bc6bff47`) aangemaakt en is de oude
integratiebranch samengebracht. `main` blijft authority voor de huidige app, tvOS-registers en
besluitnummers; de unieke serverbesluiten zijn zonder inhoudsverlies naar DEC-117 tot en met
DEC-129 en DEC-135 tot en met DEC-138 verplaatst. De mergebasis staat in `0b9699ec`; 26 van 29 onafhankelijke reviewbevindingen
zijn test-first hersteld in `3734e399`, waarvoor de lokale CI-check groen was. Twee bevindingen
staan bewust RED en één is nog open. Gedragssuites, overige brede gates en het overnemen van
S2.4/loudness volgen binnen R0 en R1; dit is geen release- of productieclaim.

## [2026-09-18] TV0: reconciliatie van de tvOS-closure-administratie

Twaalf taken maakten de drie tvOS-administratiedocumenten (`docs/tvos-fysieke-correctieronde.md`,
`docs/tvos-redesign-register.md`, `docs/unified-2026-closure.md`) en de closure-spec
(`docs/superpowers/specs/2026-09-18-tvos-redesign-closure-design.md`) onderling consistent, als
laatste stap vóór TV1 begint. Geen coderegel gewijzigd.

### Fixed (documentatie)
- **MOC-09 t/m MOC-12**: het register noemde ze `IN PROGRESS`, de closure noemde dezelfde vier
  `CODE/SIM CLOSED`. Naar `CODE/SIM CLOSED · HARDWARE OPEN`, met de SHA's erbij.
- **CTX1, CTX2, CTX3**: MOC-12's drie visuele gaten (metadata-subregel, resterende tijd, icoon per
  actierij) stonden alleen in proza. Eigen ID's, toegewezen aan TV3.
- **OFF5**: de offline-tab-routingbug deelde het ID OFF2 met de dode-pills-bevinding. Eén ID kan
  geen twee problemen dragen; de routingbug is OFF5 geworden.
- **REQ1-noot bij MOC-15**: het register zei nog "fixture-blocked", terwijl REQ1 al `FIXED,
  simulator geverifieerd` stond. Noot geschrapt.
- **PS-9F-verwijzing**: closure §5 verwees naar `docs/pleya-server-ps9f-favorites-proposal.md`, een
  pad dat in geen enkele branch heeft bestaan. Verwijzing geschrapt, geen PS-9F-werk gepland.
- **SYS-1, SYS-5, SYS-6**: drie umbrella's stonden open terwijl hun kinderen een eindstatus droegen.
  SYS-5 gesloten (elf kinderen `FIXED`, verse sweep op nieuwe hardcoded strings leverde niets op).
  SYS-6 blijft open met alleen TOK2 als kind. SYS-1 blijft bewust `IN PROGRESS`: een gerichte
  controle op contentroutes die buiten `tv_content_route_registry.dart` om pushen vond een
  aangetoond defect (SYS-1d, twee kale `Navigator.push`-aanroepen naar `TvUnifiedCatalogScreen` in
  `lib/screens/tv/sections/tv_libraries_screen.dart:220` en `lib/widgets/tv/tv_content_feed.dart:369`),
  toegewezen aan TV1.
- **LANG1**: stond op `OPEN` terwijl de rij zelf een groen Verify-scenario meldde. Gelijkgetrokken
  met register-alias MOC-31 (`CODE/SIM CLOSED · HARDWARE OPEN`).
- **FOC1-duplicaat**: de correctieronde droeg het ID FOC1 voor twee verschillende bevindingen (de
  overlay-focusring uit de eerste ronde, en de verdwijnende topnav-bestemming uit een latere ronde).
  De topnav-bevinding hield het nummer, de oudere en al gesloten bevinding is FOC2 geworden.

### Notes
- De koppeltekenconventie tussen register (`FOC-1`) en correctieronde (`FOC1`) is vastgelegd in de
  register-kop: 21 alias-paren, geen hernoeming.
- VER2 (automation-ids escapen geen blokhaken) is bevestigd als `DEFERRED`.
- CTA1 en HTTP1 (twee falende tests op `main`, geen tvOS-werk) zijn geclassificeerd als
  cross-platform gate debt en gaan naar GATE0, parallel aan TV1.
- De closure-spec's hoofdstuk 3 (de gereconcilieerde open-set) is tegen de actuele documenten
  nagelopen; SYS-1d is de enige toevoeging die nodig bleek.
- De eindcontrole vond twee vals-positieve controleregels: de grep op `MOC-(09|10|11|12)…IN
  PROGRESS` matcht ook losstaand proza binnen MOC-12's eigen tekst (die SYS-3a's status noemt), en
  `fixture-blocked` matcht ook WL2's eigen actuele status naast de al-gecorrigeerde REQ1-noot. Beide
  beoordeeld, geen van beide is een defect.

## [2026-09-07] DEC-108: kijklijst, aanvragen en zoeken in de catalogustaal

Een navigatieronde over de series-rijen op hardware leverde vier nieuwe bevindingen op (CAT10,
CAT11, ROW1p, ROW1r). CAT11, dat de aanvraag- en zoekvensters veel grotere kaarten gebruikten dan
Alle films en Alle series, bleek geen bugfix maar een ontbrekend ontwerp: mockup 34 (kijklijst), 35
(aanvragen) en 36 (zoeken) zijn dezelfde dag voorgedragen en goedgekeurd als
[DEC-108](DECISIONS.md#dec-108-kijklijst-aanvragen-en-zoeken-krijgen-de-catalogustaal-en-alle-aanvragen-wordt-een-raster).

### Added
- **`TvWatchlistView`** vervangt de TV-tak van de kijklijst door de gedeelde `TvCatalogCardGrid`/
  `TvCatalogCard`, met de CAT5-rail (Soort, Beschikbaarheid, Sortering, geen Bronnen) en de melding
  bij onvolledige serverdekking uit mockup 34 C.
- **`TvSeerrRequestsView`** maakt van Alle aanvragen een raster met een statuscapsule per kaart en de
  statusfilter als railsubview; **`TvSeerrDiscoverView`** tekent Ontdekken als rijen catalogustegels.
  **`TvCatalogCardRail`** is de horizontale broer van het raster.
- **`TvSearchView`** vervangt de hele TV-tak van `search_screen.dart`: resultaten in banden van
  `TvCatalogCardRail`, de vier bronconcrete secties (collecties, afspeellijsten, personen, overig)
  via `TvCatalogItemCard`, en `services/search_recents.dart` voor de geopende titels uit een
  zoekopdracht (mockup 36 A), los van de bestaande getypte-zoektermen-geschiedenis.

### Fixed
- **CAT9**: op iOS deed geen enkele chip (Bronnen, Filters, Sorteren) iets op Alle films.
  `MobileCatalogScreen` werd gepusht op de navigator boven `MainScreen`, terwijl `OverlaySheetHost`
  juist in `MainScreen.build` zit; de gepushte route was een broer van de host-eigenaar, nooit een
  afstammeling. Het scherm draagt nu zijn eigen host, met de sheetopeners op een context uit een
  `Builder` daaronder.
- **CAT10**: de focusring om een kaart in rij 1 werd na DOWN-en-UP aan de bovenkant afgeknipt.
  `TvCatalogGrid.focusHeadroom` reserveerde ruimte die `keepVisibleAtStart` zelf weer uit beeld
  scrolde. Het raster klemt de toegestane offset nu aan beide uiteinden, ná het frame waarin de
  traversal zijn zin heeft gehad.
- **CAT12/CAT13/CAT14**: drie focusvallen in de nieuwe catalogustaalpagina's zelf, gevonden tijdens
  het bouwen. Een rail sluiten boven een lege of gefilterd-lege pagina liet de focus nergens staan
  (`TvCatalogEmptyState` kreeg een `onActionFocusNode` als terugvalbestemming); een gepushte pagina
  kwam op met de pagina zelf gefocust in plaats van het raster; en de lege-catalogus-staat op Alle
  films/series tekende alleen zijn knop conditioneel, waardoor er soms niets focusbaars stond.
- **CAT15**: `TvCatalogCardRail` beantwoordde verticale navigatie met zijn eigen focusgeheugen
  (`focusRail()`) in plaats van de vertrekkende kolom mee te nemen, wat LAND4 (geheugen mag UP/DOWN
  niet bepalen) brak op elke pagina die de rail stapelt.
- **CAT16**: een onafhankelijke Codex-challenge over de hele DEC-108-diff vond acht bevindingen in de
  gedeelde primitives. De zwaarste: `TvCatalogCardRail`'s knopen misten een attachment-toets, dus een
  weggescrolde, gevirtualiseerde kaart claimde de focus zonder hem te verplaatsen.
- **ROW1p**: het Home-aanpaspaneel liet meerdere focusindicators tegelijk zien na een keyless
  lijstherschikking. `FocusableWrapper.didUpdateWidget` nam nu de focustoestand van een gewisselde
  node over, uitgesteld tot na het frame.
- **ROW1q**: het Home-aanpaspaneel stond deels in het Engels. `unifiedCatalog.homeRows` (48 sleutels)
  ontbrak volledig in `nl.i18n.json`. Van de 119 ontbrekende sleutels die een volledige vergelijking
  blootlegde zijn de 55 zichtbare op TV vertaald; de overige 64 staan als I18N6.

### Notes
- ROW1r (rijenlijst lijkt onder de paneelrand door te lopen) is `NOT REPRODUCED`: geen defect, wel
  een ontbrekend scroll-hint signaal. Gaat als ontwerpvraag mee in een volgende mockupronde, niet als
  bugfix.
- GOLD2 (golden voor de vertaalde voetregel) staat open en wacht op een `workflow_dispatch`-run op
  `.github/workflows/goldens.yml`; lokaal bijwerken kan niet, macOS rasteriseert tekst anders dan de
  Linux-CI-runner.
- Alles in deze ronde is simulator-geverifieerd, niets op een fysieke Apple TV. Build 268 staat op
  TestFlight.

## [2026-09-06] iOS Unified 2026 fase 3: Alle films, Alle series en de filtersheet

Fase 2 liet een getekende, inerte "Alle films ›"/"Alle series ›"-actie achter op de landing. Fase 3
zet daar de complete, bronoverstijgende catalogus onder plus de filter- en sorteersheet die erbij
horen, tegen de bevroren `03-alle-films.png` en `04-filters-sheet.png`. Geen tweede visuele ronde op
wat al staat: header, rail en kaart uit fase 1 en 2 blijven ongewijzigd.

`MobileCatalogScreen(kind: MobileCatalogKind)` is één scherm voor Films en Series, gepusht vanaf
`_TitleRow` met een gewone `Navigator.push`, net als een detailpagina. Dat is geen kleinere keuze dan
een tabtoestand: `06-film-detail.png` toont Films nog gemarkeerd terwijl `media_detail_screen.dart`
vandaag al een volledige push zonder onderbalk is, dus de onderbalk in de mockups is generieke
apparaatchrome voor de reviewer, geen functionele eis. Het scherm leest `UnifiedCatalogs.forKind`,
niet een tweede bronlogica: activatie gaat via dezelfde `navigateToMediaItemDetails`-route als de
rail-kaarten. `MobileCatalogFiltersSheet` (twee zones, rail-en-opties, draft-tot-Toepassen) en
`MobileCatalogSortSheet` zijn nieuw, geen uitbreiding van de Plex-gebonden `FiltersBottomSheet` onder
Bibliotheken: die twee blijven uit elkaar, zoals DEC-104 al vastlegde.

Verify kon een gepushte, niet-tab-bestemming voorheen alleen met vaste `{x, y}`-coördinaten bereiken.
`tap` in `run_scenario.dart` accepteert nu ook `tap: {id: "..."}`, opgelost via dezelfde
`GET /v1/ui_tree`-oproep en dezelfde rect-parser die `assert`'s geometriepredikaten al gebruiken. Geen
nieuwe automation-capaciteit, één bestaande lookup op een tweede plek toegepast: 219 runnertests groen
tegen 216 bij de nulmeting. Het nieuwe scenario `ios.catalog.northstar.yaml` bereikt het scherm zo,
met `tap` op `landing.view_all[movies]` in plaats van `open`.

`UnifiedCatalogQueryStore.clearForProfileScope` kreeg zijn ene aanroeper, in de profiel-delete-flow.
`Provider<UnifiedCatalogs>` is geregistreerd in `profile_session_screen.dart`. Samen met dat het
scherm en de sheets de F0-laag nu echt aanroepen, verdwijnen acht van de zeventien F0-meldingen uit
DEC-104: gemeten met `scripts/ci_checks.sh`, niet aangenomen. `PreferredServerStore`/
`SourcePreferenceStore`'s eigen `clearForProfileScope` blijven zelf ook ongeroepen; dat is
opgeschreven voor een latere fase, niet stilzwijgend meegepakt.

Een testinfrastructuurhindernis in deze containeromgeving bleek dieper te zitten dan een eerste
diagnose liet zien: niet alleen een schrijfactie in de ene `testWidgets`-test die de volgende laat
hangen, maar dezelfde vastloop ook binnen één test, op een tweede aanroep van een van
`BaseSharedPreferencesService`'s statische async singletons. `test/screens/home/
mobile_catalog_screen_test.dart` hangt daardoor deterministisch bij een volle bestandsrun, en één test
hing ook los van de rest, in drie herhaalde pogingen. Een geïsoleerde `test()`-herhaling zonder
`testWidgets()` rondt in minder dan een seconde af: het zit in de teststack, niet in de fase-3-code.
DEC-105 schrijft de volledige diagnose uit, inclusief wat verworpen is als verklaring.

**Nagekomen op 6 september:** die hindernis was niet omgevingsspecifiek en is opgelost. Hij
reproduceerde op de Linux-runner van GitHub Actions, waar drie tests van dit bestand tien minuten
per stuk uitliepen. De oorzaak is de zone: `setUp` maakt de statische prefs-cache aan in de echte
zone, een `testWidgets`-body draait in de FakeAsync-zone, en een future die in de ene zone voltooide
levert zijn continuation in de andere nooit af. De drie tests met een kale `await`-aanroep op
`UnifiedCatalogQueryStore` gebruiken nu `tester.runAsync`; het bestand loopt in drie seconden en
hoeft niet meer uitgesloten te worden.

De stand van de poorten: analyzer 0 errors en 0 warnings op de bekende 40 info-lints. `scripts/
ci_checks.sh` daalt van de 17 F0-meldingen (10 unused-code, 7 unused-files) bij de nulmeting naar 9
(6 unused-code, 3 unused-files); de negen die overblijven horen bij latere fases
(`eligibleSourceServers`, de fase-5-bronkiezer-resolver, watchlist/search-projectie). `dart format`
stond op zes bestanden na, hersteld vóór deze commit. `format_native.sh --check` en de drie
Apple-platform-Verify-scenario's (`ios.home.northstar`, `ios.landing.northstar`,
`discover.hero.layout`) zijn in deze Linux-container niet uitvoerbaar, hetzelfde ontbrekende bewijs
als bij het sluiten van fase 2. Dit nummer was op deze branch DEC-101; `origin/main` gebruikte dat
nummer en DEC-091 tot en met DEC-100 al met eigen inhoud onder drie ervan. Bij de merge naar main is
deze entry hernummerd naar DEC-105, zie [DEC-105](DECISIONS.md#dec-105).

## [2026-09-05] Adversariële review op fase 1 en 2: 20 bevindingen verwerkt

Een reviewronde over de volledige fase 1- en fase 2-diff leverde twintig bevindingen op, van een chip
zonder terugweg tot een dode getter met drie stille duplicaten. Alle twintig zijn verwerkt: de elf
correctheidsbevindingen kregen elk een test die zonder de fix rood staat, de negen kwaliteitsbevindingen
kregen geen nieuwe verplichte test, alleen de bestaande regressie die hun opruiming bewaakt.

De zwaarste was de hero-carrousel die op elke andere tab bleef doortikken: `MobileHeroCard` luistert nu
naar `TickerMode` in plaats van een losse `Timer.periodic` die niemand ooit stopzette, en herstart
zichzelf ook als de catalogus na de eerste build met meer dan een groep binnenkomt. Een tik op de
al-geselecteerde chip op Home gaf tot nu toe niets terug; die schakelt nu terug naar Home, zonder een
derde chip te tekenen. Zoeken openen vanuit Films of Series licht voortaan die tab, niet altijd Home.
`_selectTab` en `AutomationNavigationHooks.selectTab` geven nu onderscheid tussen "geen `MainScreen`
gemount" en "bestemming niet zichtbaar op dit platform", zodat `/v1/open` niet meer de volle timeout
uitloopt op een tab die nooit ging bestaan.

Twee bevindingen raakten dezelfde wortel als DEC-104 zelf. De series/films-classificatie stond drie keer
onafhankelijk in code (een dode `MobileLandingKind.hubKind`-getter, de chip-switch, en
`TvDiscoveryLandingProvider`'s eigen switch); alle drie lezen nu `UnifiedHubKind.singleKindSurface`, met
een test die de chip-uitkomst en de landing-uitkomst tegen elkaar controleert. En `_screens` kon voor
exact één frame bij de verkeerde `_isMobile`/`_isPhone` horen na een resize, omdat de rebuild in
`build()` op een `addPostFrameCallback` wachtte; die verhuisde naar `didChangeDependencies`, dat altijd
vóór de build draait die hij voorafgaat.

Een van de kwaliteitsfixes vond tijdens het testen zelf een echte crash: de telefoon-guard op
`discover_screen.dart`'s hero-timers riep aanvankelijk `PlatformDetector.isPhone(context)` rechtstreeks
aan in `_startAutoScroll()`, die ook vanuit `initState` draait — `Theme.of(context)` (waar `isPhone` van
afhangt) mag daar nog niet aangeroepen worden. Opgelost met een `_isPhone`-veld dat in
`didChangeDependencies` wordt gezet, wat op de iPad-testfixtures een harde
`dependOnInheritedWidgetOfExactType`-crash voorkwam die anders in de app zelf was beland.

Verder: `Play on ${server}` liep via i18n in plaats van een hardcoded Engels voorzetsel, een dode
`onAvatarTap` is weggehaald (automation-rol van `button` naar `image`), `mobileFeatured`'s dubbele
geometrie-tak in `home_hero_layout.dart` is samengevoegd met de `isWideBox`-tak, twee losse kopieën van
dezelfde vier-arms `MediaBackend`-switch zijn samengevoegd tot `backendDisplayLabel`, en Home en de
landings delen nu één shell (`mobile_discovery_shell.dart`) voor hun skeleton-, fout- en staartslivers
in plaats van elk hun eigen kopie te bouwen.

De stand van de poorten: analyzer 0 errors en 0 warnings op de bekende 40 info-lints, `flutter test`
5612 geslaagd en 6 overgeslagen zonder enkele fout (5596 op de nulmeting plus 16 nieuwe testgevallen
uit deze ronde).
`ios.home.northstar`, `ios.landing.northstar` en `discover.hero.layout` zijn in deze omgeving niet
opnieuw gedraaid: die vragen een macOS/iOS-sim-target, niet beschikbaar in deze Linux-container, hetzelfde
ontbrekende bewijs dat DEC-104 al vastlegt.

## [2026-09-05] iOS Unified 2026 fase 2: Series en Films als bestemming

Een navigatiefase, geen tweede visuele ronde. Series en Films zijn tabs geworden op de iPhone,
Bibliotheken en Zoeken raakten hun balkslot kwijt zonder als bestemming te verdwijnen, en er is een
landingscherm voor beide soorten: `lib/screens/home/mobile_landing_screen.dart`, met de soort als
parameter, want de twee bevroren beelden verschillen alleen in de titel, het label van de actie en
welke projectie ze lezen. De mobiele familie uit fase 1 is niet aangeraakt, op de chipsemantiek na.

De poort voor Films en Series is een nieuwe `isPhone` op `getVisibleTabs`, die meereist in plaats van
ter plekke afgeleid te worden. Dat is dezelfde vorm als `TabBarPresentation` uit fase 1, en het houdt
de iPad buiten schot: die is wel `isMobile` en niet `isPhone`. De balkvolgorde op de telefoon zet
Series voor Films; `allNavigationTabs` houdt de TV-volgorde die het onder een TV-authority kreeg, en
alleen de balk draait om, wat kan omdat de balk nergens op index werkt.

De chip op Home filtert nu `homeProjection.hubs` en zet de titel `Voor jou`, in plaats van naar de
landingrijen te schakelen. Een chip en een tab zijn twee oppervlakken en de beelden tonen ze ook zo.
Filteren gebeurt per rij op `UnifiedMediaHub.kind`, dezelfde regel die `TvDiscoveryLandingProvider` al
toepast, dus `mixed`-rijen vallen weg en een chip kan een pagina leeg achterlaten. Vandaar dat de
landing een lege toestand heeft die Home niet had.

Zoeken is een tab gebleven. Het plan stelde een schermlaag binnen `MainScreen` voor, maar `SearchScreen`
staat in `getVisibleTabs` en wordt sowieso gebouwd, dus een tweede exemplaar in een laag erboven zou
elke `search.*`-id op hetzelfde moment twee knopen laten aanwijzen. Het zoekicoon roept nu gewoon
`_selectTab` aan, de balk blijft staan en Home blijft oplichten, zoals `05-zoeken.png` het toont.
Bibliotheken kreeg een rij in Mijn Pleya, met de long-press die de bibliotheekkiezer opende en anders
met het balkslot stil verdwenen was.

De stand van de poorten, zonder afronding naar boven: analyzer 0 errors en 0 warnings op de bekende
40 info-lints, `flutter test` 5596 geslaagd en 6 overgeslagen zonder enkele fout, alle negen
Verify-scenario's `validate` OK en de 216 runnertests groen. `scripts/ci_checks.sh` blijft **rood** op
dezelfde 10 unused-code- en 7 unused-files-meldingen als bij de nulmeting vooraf, dus fase 2 heeft er
geen aan toegevoegd; alle zeventien komen uit F0 en staan nu uitgeschreven in DEC-104, want ze stonden
nergens anders. De branch `claude/f0-unused-gate` waar het plan naar verwees bestaat niet op `origin`,
dus er viel niets te mergen en de nulmeting is in plaats daarvan het attributiemiddel.

Wat ontbreekt en niet als geverifieerd gemeld wordt: `ios.home.northstar`, `ios.landing.northstar` en
`discover.hero.layout` hebben target `ios-sim` en zijn in een Linux-container zonder Xcode niet uit te
voeren, dus punt 4, 5 en 6 van de Definition of Done staan open. `format_native.sh --check` faalt op een
ontbrekende `swift-format`; fase 2 raakt geen enkel native bestand.

Drieentwintig nieuwe tests, waaronder punt 7 van de Definition of Done als test: alles wat zijn balkslot
kwijtraakte staat nog in `getVisibleTabs`, en dat is de lijst die `_buildScreens` en `_selectTab` allebei
aflopen. DEC-104 legt de besluiten en de twee afwijkingen van het plan vast.

## 2026-09-04 (avond): re-baseline van Pleya Server als pakket

_Hersteld uit `d4af0122`: deze drie entries vielen weg in merge `0b9699ec`, die dit bestand van één ouder overnam. De DEC-nummers erin zijn die van vóór de hernummering van 20 september; de tabel onderaan `docs/DECISIONS.md` geeft de huidige nummers._

Ongecommit op `feat/pleyaserver`. `docs/pleya-server-rebaseline/` bevat preflight, dependency
map, northstar-spec en -review, twintig architectuurbesluiten (RB-1 tot RB-20), gap-analyses
voor backend, web en e-books, een masterplan met zeventien slices als DAG, het API- en
schemaplan (vier protocolvensters, migraties 0008 tot 0013), security, testmatrix met acht golden
journeys, documentatieplan, integratie- en releaseplan en een Definition of Done.
`docs/assets/pleya-web-northstar/` bevat 40 schermen op vier breedtes met HTML-bron, tokens,
renderer en `DESIGN.md`. `docs/PLEYA-SERVER-MASTERLIST.md` is de afvinklijst voor de uitvoering: 26 slices met taken,
status, bewijs en datum, plus acht poorten. Besluiten van Michel diezelfde avond (set akkoord, boeken op web,
totaalplan met metadata-providers, Plex-migratie als keuzefase, alles via MCP, branch moet weer
met `main` mergen) staan in `HANDOFF.md`; de delen B en D tot O zijn daar nog niet op bijgewerkt.

## [2026-09-04] PS-9 gesloten, met de huishoudronde op de draaiende NAS

De opdracht was om de vorige sessie niet op haar woord te geloven, en dat leverde eerst een les over
de meetopstelling op. Een `go test -v ./internal/api/...` gaf 126 keer `SKIP` en zag er in de
samenvatting uit als een normale run: `test-db.sh up` zet zijn variabelen in de shell waar hij
draait, en elke Bash-aanroep is een nieuwe shell. Draai `eval "$(scripts/test-db.sh up)"` en het
testcommando in dezelfde regel, en kijk naar de `SKIP`-regels voordat je "groen" opschrijft. Met de
database eraan: 126 tests groen in `api`, `auth` en `migrate`, nul overgeslagen, plus 4782 Dart-tests
voor criterium 5.

De audit per acceptatiecriterium hield stand. Het gat van de vorige sessie, tests die AC1 bewezen met
gebruikers uit rauwe SQL en rechtstreeks gemunte tokens, is dicht: `TestSecondUserCanBeCreatedAndLogIn`
gaat door `POST /users` en `/auth/login` en controleert dat het token haar eigen `subject` draagt en
niet stilletjes dat van de owner. De matrixtests gebruiken nog wel fixtures, en dat mag: ze toetsen de
bibliotheekcontrole en niet de inlogstroom, zolang iets anders het echte pad bewijst. Dat staat nu ook
zo in het commentaar, want daar stond nog dat er geen aanmaakendpoint bestond.

**De ronde op `web.pleya.app`.** Als owner ingelogd, een tweede gebruiker aangemaakt via de API,
precies één van de drie bibliotheken toegekend, en als haar ingelogd. Ze zag één bibliotheek; de
andere twee gaven `404` op een direct id, en een echt item uit elk daarvan gaf `404 library.not_found`
met dezelfde body als een niet-bestaand id, terwijl de owner op datzelfde id `200` kreeg. Haar sessie
intrekken maakte haar accesstoken binnen 0,4 seconde `401 auth.token_invalid` met bericht
`session revoked`, haar refreshketen eveneens, en de owner bleef `200` houden. Daarna opgeruimd, en
de server stond weer op één owner en drie bibliotheken.

Eén ding leek een bevinding en was er geen. `GET /sessions` geeft de eigen sessies en draagt geen
`user_id`; wie andermans sessies wil zien vraagt `?user_id=` en moet owner of admin zijn. Dat is
precies DEC-103 en matrixregel 15. Mijn script ging uit van een platte lijst met een `user_id`-veld,
en dat is de fout van het script.

**Vier gaten in de tests, alle vier klein en alle vier gerepareerd.** `CodeSetupCodeInvalid` stond in
het foutregister en werd door `handleSetup` gebruikt, maar geen enkele test raakte dat pad: AC4 leunde
volledig op eenmaligheid, dus een server die élke setupcode accepteerde was hier groen.
`TestSetupRejectsWrongAndExpiredCode` dekt nu een verkeerde en een verlopen code, en controleert dat
er daarna nog geen owner is. `capabilities.sessions` werd nergens geassert terwijl de vlag bij stap 6
aanging. En één testcommentaar noemde matrixregel 2 en 4 waar het regel 10 en 11 dekt.

**Twee formuleringen die door het sluiten zelf gingen lekken.** De protocolvriezing hing aan "zolang
de lopende fase loopt", en tussen twee fasen in loopt er geen fase; dat las als een open venster. Hij
hangt nu aan een expliciet besluit. En de PS-14-status zei dat er geen code komt "voordat PS-9
formeel gesloten is", wat vanzelf waar werd zonder dat iemand PS-14 had vrijgegeven. Vrijgeven blijft
een apart besluit dat niet genomen is.

De Roadmap Drift Check is tegen de code beantwoord en niet tegen de bedoeling: `library_permissions`
heeft alleen `(user_id, library_id, permission)`, `auth.Revocations` is één map op sessie-id zonder
pub/sub, en de enige rechtendrempel op een aanvraagpad is `catalog.PermissionView`. `manage` wordt
opgeslagen en teruggegeven, nergens gehandhaafd.

Wat open blijft: PS-5-criterium 4 (de hardwareronde) staat er los van en is niet gedraaid, en de twee
contractgaten (geen foutcode voor "restricted mag geen `manage`", geen endpoint voor het eigen
account-id) wachten op het eerstvolgende protocolvenster.

## [2026-09-03] PS-9 code compleet: gebruikersbeheer, sessie-intrekking en de clientkant

De eerste vondst was er geen in de code maar in de boekhouding. DEC-099, DEC-104 en DEC-105
verwijzen alle drie naar "stap N van hoofdstuk 8", en hoofdstuk 8 van het PS-9-ontwerp bestaat
nergens in de repo: die inhoud is geland in DEC-098 tot en met DEC-105 en in hoofdstuk 16 van de
protocolspecificatie, maar de volgorde zelf is nooit opgeschreven. Hij is gereconstrueerd uit
commit-onderwerpen (`c324b7d` draagt "PS-9-stap 2" letterlijk) en codecommentaar (`auth/store.go:189`
noemt stap 3, `watch/store_test.go:22` stap 4, `auth/store.go:281` stap 6), en staat nu als tabel bij
de PS-9-fasetabel in het architectuurdocument. Drie besluiten die naar iets verwijzen dat niemand kan
opslaan is een boekhoudfout, geen detail.

**Stap 4 is meer dan vijf endpoints.** DEC-100 vraagt een gebruikersbeheer-API, en die staat er:
`POST`/`GET /users`, `PATCH`/`DELETE /users/{id}` en `PUT /users/{id}/permissions`. Maar de tests die
AC1 zouden dekken maakten hun tweede gebruiker met rauwe SQL en mintten hun token rechtstreeks, en
daardoor viel niet op dat `handleLogin` nog steeds `auth_owner` las en alles weigerde waar
`req.Username != owner.Username`. Een tweede gebruiker kon dus bestaan en niet binnenkomen. Login
verifieert nu tegen `users`; een onbekende naam kost evenveel tijd als een fout wachtwoord, want het
wachtwoord wordt dan alsnog tegen de owner-hash gecontroleerd en de uitkomst weggegooid.

`UpdatePasswordHash` kreeg een `userID` mee. Zonder dat schrijft de herhash na een geslaagde login van
een huisgenoot de hash van de owner over, wat pas zou opvallen als de owner niet meer binnenkwam.

**Stap 6 is de enige plek waar een grens gemeten moest worden.** Het intrekkingsregister uit DEC-099
is een set sessie-ids in het geheugen, bij het opstarten gevuld uit `sessions`. Alle drie de
credentials die geen databaseronde doen raadplegen hem: het accesstoken, het streamtoken en de
browserstreamsessie. `copyRange` was één `io.CopyN` over de hele range en is een lus geworden met
blokken van 64 KiB.

De eerste versie van de meting faalde eerlijk op 2,7 seconden, en die uitslag was leerzaam: dat was
niet de server maar het leeglopen van de buffers die al onderweg waren. De grens uit DEC-099 gaat over
het moment dat de server stopt met leveren, en dat moment is aan de clientkant niet te zien. De test
hangt daarom aan de logregel die `copyRange` schrijft als hij afbreekt. Gemeten: **446 ms**, terwijl
de client daarna nog 2,1 MB uit zijn buffers las.

**De clientkant is de reparatie die hoofdstuk 4.1 al beschreef.** Een Pleya Server-aanmelding maakte
tot nu toe een `Profile.local`, en `_resolvePlexAuth` eindigt voor een local profile bij het
Plex-owner-token als het niets beters vindt. Op een toestel met zowel een Plex-account als een Pleya
Server-aanmelding beantwoordde dat een vraag over de ene identiteit met het credential van de andere.
`ProfileKind` heeft nu een derde waarde, `PleyaServerCredentialResolver` weigert in plaats van terug
te vallen, en de binder gebruikt hem vóór hij een client registreert: `MultiServerManager` sleutelt op
`serverId`, dus twee huisgenoten op dezelfde server zijn één slot en de verkeerde connectie daarin
zetten faalt niet, het laat de één als de ander browsen. `ProfileConnection.userIdentifier` droeg
`connection.serverId` en draagt nu de gebruikersnaam: het serverid maakte twee accounts op dezelfde
machine ononderscheidbaar.

**Twee gaten in het contract, gemeld en niet gerepareerd.** Er is geen foutcode voor "restricted mag
geen manage krijgen", terwijl hoofdstuk 16.1 het verbod wel vastlegt; `handleSetPermissions` gebruikt
`auth.user_not_found`, wat onder de 404-regel klopt maar het geval niet benoemt. En er is geen
endpoint waarmee een client zijn eigen account-id opvraagt, dus de client identificeert zich op
gebruikersnaam. Het protocolvenster is dicht en een achtste wijziging mag niet; allebei horen in het
eerstvolgende venster.

Bewijs: Go-suite groen zonder `SKIP`, `check_protocol.sh` groen, `verify-protocol.sh` valideert 34
antwoorden waaronder `User`, `UserList`, `SessionList` en `LibraryPermissionList`, `verify-local.sh`
78 controles, `ci_checks.sh` volledig groen, `flutter test` 4782 geslaagd en 1 overgeslagen.

## [2026-09-03] iOS Unified 2026 fase 1: de iPhone-Home

De Home van de iPhone is een eigen scherm geworden, `lib/screens/home/mobile_home_screen.dart`, dat
`DiscoverScreen` kiest op `PlatformDetector.isPhone`. iPad, desktop en TV lopen ongewijzigd door de
bestaande tak; de grens is één regel op één plek in plaats van breedtecondities door het oude scherm
heen. Nieuw onder `lib/widgets/mobile/`: kaart, rij, header, chipbalk, hero met carousel,
pull-to-refresh en de bronkiezer-sheet. De hero heeft een derde presentatie in
`home_hero_layout.dart`, `mobileFeatured`, naast `island` en `fullWidth`, die allebei ongemoeid
blijven inclusief hun pins. Afspelen loopt via de F0-activatielaag: één bruikbare bron start direct,
meerdere bronnen openen de sheet, en de keuze wordt onthouden. `item.serverId` is nergens de
schrijfautoriteit.

De bottom bar is gerestyled zoals stap 9 van het plan hem beschrijft: geen merkstip meer boven de
glyph, geen rode 18×3-indicator, het actieve slot in rood, en een rode ring om de avatar van Mijn
Pleya. De tabset is niet aangeraakt. Die bar is gedeeld met de iPad, en omdat fase 1 een
iPhone-fase is houdt de iPad de bar die hij had: `TabBarPresentation` kiest alleen verf, de keuze
valt op één plek in `main_screen.dart` en reist als waarde mee, net als de Home-grens (DEC-103).

De stand van de poorten, zonder afronding naar boven: analyzer 0 errors en 0 warnings op de bekende
40 info-lints, testsuite groen op de twee gedocumenteerde `backend_badge`-goldens na, beide
iOS-simulatorscenario's PASS, en `scripts/ci_checks.sh` **rood** op 10 unused-code- en
7 unused-files-meldingen die alle zeventien uit F0 komen en die deze fase niet aanraakt.

Zesentachtig nieuwe tests, `ios.home.northstar` als Verify-scenario, en DEC-102 en DEC-103 leggen de
besluiten en de drie afwijkingen van het plan vast. De twee open Home-details uit DEC-090 (de
secundaire hero-CTA en de carousel-indicator) staan als benoemde plaatshouder in de code en zijn
één regel te wisselen zodra ze vallen.

## [2026-09-03] iOS Unified 2026: northstar bevroren

De iPhone-interface krijgt zijn eigen bevroren referentieset, op dezelfde manier als tvOS die op
30 augustus kreeg. Eenentwintig mockups staan in `docs/assets/ios-unified/northstar/`, gebouwd als
HTML tegen de tokens uit `mono_theme.dart` en de brandingassets van de redesign-branch, geschoten op
een iPhone 15 Pro-viewport, en na één correctieronde op tekstmaten en uitlijning door Michel
goedgekeurd. `docs/ios-unified-2026-audit.md` legt vast welke branch de designautoriteit is (de
redesign-branch, niet `main`), welke tokens iOS overneemt, hoe de tabbalk verandert, en waar de vijf
aangeleverde comps met de TV-baseline botsten. DEC-090 bevriest de set en de authority-volgorde;
het nummer slaat DEC-069 tot en met DEC-089 over omdat de redesign-branch die al gebruikt.

Twee details op Home blijven open en blokkeren niets: de secundaire hero-CTA en de carousel-dots.
Geen productiecode gewijzigd, niets gepusht.

## [2026-09-02] De UX/focus-herstelronde: twaalf gemelde gebreken, en drie meldingen die niet klopten

Twaalf punten van een echte Apple TV, plus één bevinding die er zelf bij kwam. Wat volgt is geen
lijst van fixes maar van oorzaken; de fixes staan in de code en het bewijs in
`docs/qa/tvos-unified-edge-cases.md` (B18 t/m B29). Twee besluiten: [DEC-086] (Verder kijken staat
alleen op Home) en [DEC-087] (dichtheid, `cardHeight` 220, kortere metaregel, ruimere onderrand).
Beide superseden BINDEND-tekst in 33.2, 33.3 en 33.4; die drie referenties hebben een
afwijkingsnotitie gekregen.

**Het billboard kwam terug in de focusboom, niet in beeld.** `_focusHeroFromFirstRow` probeerde de
CTA te focussen vóór het herstellen van de scrollpositie, en keerde terug zodra dat lukte. Dat lukt
terwijl de carousel nog binnen `cacheExtent` gemonteerd is, dus volledig buiten beeld: een
gemonteerde offscreen node meldt `canRequestFocus: true`, en een kale `requestFocus()` lokt geen
`ensureVisible` uit; alleen de traversal policy doet dat, en dit ís geen traversal. De `jumpTo(0)`
een regel lager werd overgeslagen, de volgende druk vertrok naar de topnav, en het billboard was van
onderaf onbereikbaar, precies de traversal die 7.3 voorschrijft. De doc die de vroege return
verdedigde redeneerde alleen over de *gedisposede* hero, wat de andere helft van hetzelfde geval is.

**Drie code-paden hadden allemaal een mening over waar de afstandsbediening hoort.** `_selectTab`
riep `focusActiveTabIfReady` aan bij elke tabwissel, `_selectTvDestination` riep onvoorwaardelijk
`_focusContent` aan, en `DiscoverScreen`'s initial-load-postframe riep `focusPrimary()` aan zodra er
íets binnenkwam. Elk op zich verdedigbaar; samen onvoorspelbaar. Er is nu één
`TvContentFocusAuthority` met een consume-once-intent, en content die binnenkomt is geen verzoek.
Een koude start legt de focus voortaan expliciet op de balk. Vóór deze ronde deed niets dat, en
viel de uitkomst toe aan welk pad toevallig als laatste vuurde.

**Verder kijken stond op drie pagina's, en op twee ervan met de verkeerde inhoud.** Dat tweede is
niet gemeld en is de zwaardere helft: de rij werd één keer geprojecteerd over de volledige on-deck en
aan beide landingen voorgeplakt, terwijl de hubs ernaast wél op kind gesorteerd werden. De
Films-landing opende dus met halfgekeken afleveringen.

**De focusanimatie stotterde omdat de tegel per frame een ander plaatje vroeg.** De breedte is een
`AnimatedContainer`-target, de afbeelding kreeg geen expliciete maat, dus `OptimizedMediaImage` viel
in zijn `LayoutBuilder`-tak en las de meebewegende breedte. `MediaImageHelper` bucket per 40
device-pixels en TV-DPR is minimaal 2.0: negen verschillende URL's, cachekeys en disk-lookups per
focuswissel, gemeten. Beide takken geven nu hun eindmaat expliciet mee. De postertak was al stabiel,
maar bij toeval: `min(w, h·2/3)` komt bij constante hoogte op de hoogteterm uit. Dat is nu een
expliciete invariant. Dit was niet testbaar met de bestaande seam: `debugImageBuilder` keert terug op
de eerste regel van `build`, en elke discovery-widgettest installeert die. Er is een tweede seam
bijgekomen die ná `getOptimizedImageUrl` vuurt, en de test telt *distinct* URL's, geen calls.

**De Kijklijst had vier gestapelde redenen om niet te werken.** De route maakte een `GlobalKey` en
gaf hem aan niets door; het scherm implementeerde `FocusableTab` niet; de kaart accepteerde `key` en
`focusNode` en de call-site gaf geen van beide mee; en zowel de `IndexedStack` in `MainScreen` als de
`Offstage`-tak in `TvRootShell` hield een complete tweede, onzichtbare kopie van elk scherm
focusbaar in dezelfde scope. `Offstage` en `IndexedStack` halen paint en hit-testing weg, nooit
focusbaarheid; elf andere plekken in deze repo koppelen ze daarom aan een `ExcludeFocus`.

**De gefocuste kaart liep van de rail af.** De rail heeft geen eigen `ensureVisible`, en Flutter's
traversal policy kan er geen leveren: die meet de tegel op het moment dat focus landt, dus nog op
posterbreedte, waarna hij naar 2,67 keer die breedte groeit. `FocusableWrapper._scrollIntoView` zoekt
een *verticale* scrollable en een rail is horizontaal. De scroll rekent nu uit de layouttokens, niet
uit render boxes, en houdt de page inset aan beide kanten aan.

**Paginering begon pas aan het einde.** Eén regel was de hele trigger: DOWN op de laatste rij. Geen
scroll-listener, geen drempel, geen achtergrondprefetch. De drempel ligt nu op focus, twee gridrijen voor
het einde, zonder de focus te verplaatsen. Op TV *is* focus de cursor.

**Wide artwork werd opgehaald op het moment dat je het nodig had.** De prefetcher kende alleen
posters. Hij warmt nu een tweede variant op één wachtrij, één in-flight-teller en één plafond: twee
losse prefetchers van drie zouden samen de zes globale permits kunnen bezetten en precies de tegel
op het scherm uithongeren. Eigendom ligt bij de rail-state, niet bij `itemBuilder`. En de garantie
is geen wedloop: de wide-tak draagt het posterframe als placeholder, dus er is geen lege beat, ook
niet als de prefetch nog loopt.

**`tvContextMenu.menuSemantics` stond in zestien talen en werd nergens aangeroepen.** Het paneel
bevatte geen enkele `Semantics(`; de enige toegankelijkheidsuitvoer van een actierij was de kale
naam. VoiceOver kon dus niet zeggen of "Markeer als bekeken" de eerste van twee was of de derde van
zeven.

### Drie meldingen die niet klopten

- **Aanvragen heeft geen eigen `Scaffold`/`SliverAppBar` meer.** `505e8cc` en `f8c7d47` hebben dat
  al opgelost; het is niet opnieuw opgelost. Wat er wél stond zijn vier kleinere resten, waaronder
  twee inbox-knoppen waarvan er één onbereikbaar was.
- **"De laatste tegel heeft geen trailing ruimte om in uit te klappen" is onwaar.** De expansie is
  een `AnimatedContainer` *binnen* de scrollable, dus hij vergroot de content zelf, en
  `maxScrollExtent` komt op de pixel uit waar de reveal hem wil hebben. De trailing padding daarvoor
  is geschreven, getest, en weer verwijderd toen de negatieve controle ervan groen bleef.
- **Bij P4 churnt alleen de wide-tak**, niet beide, om de reden hierboven.

### Pleya Verify

Vier scenario's erbij (`tvos.home.hero-return`, `tvos.nav.destination-select`,
`tvos.discovery.density`, `tvos.discovery.overscan`), drie nieuwe ID's (`discover.rail`,
`discover.rail.item`, `discover.safe_area`) en twee bestaande ID's die nu ook op tvOS geregistreerd
worden (`discover.hero`, `discover.hero.play` op de TV-carousel; `nav.<tab>` op de topbalk, die er
geen enkele had). `discover.safe_area` staat *binnen* de insets: eromheen zou zijn rect de hele
viewport zijn en elke overscan-assertie waardeloos maken. Hier alleen gevalideerd, niet gedraaid.

## [2026-09-02] De eindaudit van fase 9, en de acht dingen die eronder lagen

Eén strikt lezende audit over `ee72260..HEAD`, tegen de DoD, het register en de DEC's. Acht
bevestigde defecten, alle acht in code die fase 9 zelf schreef of aanraakte, en alle acht met een
test die vóór de fix omvalt — bij twee daarvan is die negatieve controle ook echt gedraaid en niet
alleen beredeneerd.

**Een trage catalogus meldde zich leeg.** `_fillBuffers` begrenst zijn wachttijd op
`progressiveLoadingGrace` (E5), en dat is goed voor resultaten die er al zijn. Waren er er nog géén —
elke bibliotheek trager dan twee seconden, wat over WAN met twee servers niet exotisch is — dan gaf
`loadMore` een snapshot met nul groepen die niet `isComplete` was, en dat tekent hoofdstuk 29 als
"Deze bibliotheek is leeg", paginabreed. Niets haalde dat weg: het raster dat `onLoadMore` aanroept
wordt pas gebouwd als er groepen zijn, en de bibliotheekset was niet veranderd dus er volgde geen
herstart. Nu wacht `loadMore` in precies dat ene geval — niets gepopt, niets ooit gepopt, en een
fetch nog onderweg — op de lopende fetch. E5 blijft heel: zodra er één item is om te tonen wacht er
niets meer, en die grens staat als eigen test naast de fix. Onderweg bleek de eerste versie een
tweede aanvraag voor dezelfde pagina uit te lokken; de cursors die tijdens dat wachten alsnog falen
gaan nu op dezelfde manier op de "niet nog eens deze ronde"-lijst als na een gewone golf.

**Het concurrencyplafond telde de verkeerde dingen.** Dezelfde genadeperiode laat een golf in de
lucht, en de lus stapte per ronde een vaste `maxConcurrentFetches` op. Het aantal open verzoeken
groeide dus met elke ronde. Het plafond meet nu wat er echt loopt.

**`updateItem` haalde op een tweede server de verkeerde titel op.** Een backend-item-id is alleen
binnen zijn eigen server uniek — twee Plex-servers nummeren allebei vanaf 1 — en de eigenaar werd
gezocht door de zichtbare lijsten af te lopen op een kále id-match. De hele fase draait op
`serverId:itemId`; dit pad was de uitzondering, en juist fase 9 heeft de multi-serverschermen eraan
geknoopt. Film uitkijken op server A gaf zo een refetch van een ongerelateerde titel van server B, in
de rij waar A's kaart stond: verkeerde titel, verkeerde artwork, verkeerde route bij de volgende
Select. De eigenaar gaat nu mee en de match loopt over `globalKey`.

**Twee tellingen die iets wegdeelden.** Een auth-foute membership viel uit álle drie de emmers van
`resolveUnifiedActionTarget` — niet bruikbaar, en bewust niet uitstelbaar — dus "klaar op alle 1"
terwijl een tweede server niets kreeg, en omdat dat als compleet leest zei de app helemaal niets. De
emmer is nu de rest van de groep in plaats van een eigen conditie, waardoor elke membership in precies
één emmer valt. Dezelfde soort stilte bij het cijfer: een membership op een backend zonder
`userRating` werd overgeslagen zonder geteld te worden, en DEC-075's "bereikt wat het kan en meldt de
rest" meldde dus niets.

**En een die de verkeerde uitweg wees.** Is élke membership uitgelogd, dan zei de melding "geen bron
bereikbaar" — hoofdstuk 14.7's tekst voor het offline geval, dat naar serverbeheer stuurt. De server
is juist wél bereikbaar en wil dat je opnieuw inlogt. Er is een tweede blokkade bijgekomen die de
woorden gebruikt die de bronkiezer voor dezelfde toestand al heeft, in alle vijftien talen. Een groep
die half offline en half uitgelogd is houdt de algemene tekst: daar zijn het twee uitwegen.

**De G7-poort werd op de hele groep gelezen.** Het commentaar erboven zegt "de *overlevende*
kandidaten", de code rekende hem uit vóór tier 2. Een extended edition van een jaar geleden, die tier
2 er allang uit had gegooid, zette daarmee nog steeds de progressietiers uit voor twee theatrical
memberships: de winnaar viel terug op de volgorde van de map, en de kaart tekende een vinkje over een
half uur echte kijkpositie. De poort leest nu de overlevers. Dat de groep twee versies bevat blijft
gewoon gerapporteerd — dat is een feit over de groep, geen poort.

**Een korte pagina die geen einde was.** `PleyaServerClient` wandelt door cursorpagina's tot het
venster vol is, en stopte na tien pagina's ongeacht wat ze opleverden. Een server die vier per keer
antwoordt gaf dus veertig items voor een venster van vijftig terwijl zijn cursor nog verder wees — en
één laag hoger *is* een korte pagina het einde-van-de-bibliotheek-signaal (E8). De rest van die
bibliotheek verscheen dus nooit, onder een `isComplete` die zei dat de catalogus af was. De grens telt
nu vruchteloze pagina's: een pagina die iets bijdraagt zet hem terug.

**Twee bevindingen waren geen defect.** Dat een trage bibliotheek achteraan aansluit in plaats van
terug te sorteren is precies wat E14 vastlegt. En de attention-dot in de topnav stond op `Positioned`
met een fysieke `right`, wat onder RTL de verkeerde hoek is; dat is dezelfde verwarring die DEC-072
voor de hero-CTA's oploste en is nu richtinggevoelig, met een test die in beide richtingen meet.

**Wat blijft staan, en waarom.** `search_screen.dart` leest de verborgen-bibliothekenset synchroon.
`ensureInitialized()` afwachten hangt de zoekactie op zodra de opslag niet antwoordt — geprobeerd,
zeven schermtests liepen in een `pumpAndSettle`-timeout — en dat is een ergere fout dan het smalle
venster dat het zou dichten. Blijft staan met de redenering van de auteur. De Pleya Server-client
filtert niet op `query.kind`, en dat is nu **B16** in het register: op te lossen door de cursorledger
per kind te sleutelen, wat losstaand bewijs vraagt en niet in een bevroren protocolvenster hoort. De
lokale-mapclient, waar dezelfde belofte gold en geen wire bestaat, filtert wél. En twee opruimpunten
onderweg: een `_loadFailedFocusNode` die nergens aan hing, en een verouderd doc-blok boven
`_fillBuffers` dat het tegenovergestelde beweerde van het blok eronder.

**De visuele checkpoint over dezelfde boom leverde vier meldingen op, en geen ervan is een
productdefect** — nagelopen in plaats van aangenomen. `intro_ident_dissolve.png` is byte-identiek aan
`intro_ident_rest.png`, en dat ís het bewijs: DEC-077 zet onder het ident dezelfde tekening op
dezelfde grond, dus halverwege de dissolve verandert er niets zichtbaars. Dat het écht halverwege is,
staat als assertie op precies dat moment (`0 < overlayOpacity < 1`) en niet in het plaatje. De
"Active"-pil in `focus_contrast_separator_light.png` is wit op bijna-wit, maar die pil is de
controlegroep van de test zelf: het beeld gaat over de scheidingsschaduw van de *gefocuste* pil, en
die staat er. De tofu in de detailgoldens staat als caveat in het testbestand zelf — `monoTheme`
bouwt zijn `textTheme` uit `Typography.englishLike2021`, dat naar een familie wijst die deze app niet
bundelt, terwijl de geometrie waar die goldens voor bestaan wél exact is. En de afgeknipte vierde
bronrij in de picker is de rand van een scrollviewport.

**Eén losse verbetering uit dezelfde audit.** `.ts` telde als HLS-fragment, dus een opgenomen
uitzending op een niet-gemounte schijf las als "de transcoder loopt achter" in plaats van DEC-078's
"Bestand niet beschikbaar". Een echt segmentprobleem noemt zijn playlist of het woord zelf.

## [2026-09-02] De merkgenerator wordt deterministisch, en de laatste oude P is weg

Twee changelogregels hierboven noemen hetzelfde defect en laten het allebei staan: een kale
`gen_brand_assets.py`-run herschrijft zevenenveertig getrackte iconen die pixel-identiek blijven.
Fase 9 heeft de generator zelf gewijzigd, dus het hoorde niet nóg een keer doorgeschoven te worden.
Het besluit staat als DEC-079.

**De oorzaak is de deflate-implementatie, niet een instelling.** Gemeten: IHDR gelijk, IDAT anders,
`tobytes()` over alle zevenenveertig identiek. Sommige bestanden werden kleiner, andere groter — dat
sluit een verschoven compressieniveau uit. Deze Pillow-wielen zijn gebouwd tegen **zlib-ng 2.3.3**,
de omgeving die de getrackte assets schreef gebruikte stock zlib. De scheidslijn is in de historie
exact te trekken: wat op 2 september in deze omgeving is geschreven blijft stabiel, wat van 19 en
28 augustus op de Mac komt verschilt. Byte-identieke PNG-uitvoer is dus niet draagbaar te maken, en
FreeType komt er nog bovenop — dat rastert de tagline, en dáár verschillen de pixels wél.

**Dus is determinisme op de tekening gedefinieerd.** `save()` codeert naar geheugen, vergelijkt de
pixels met wat er al staat, en schrijft alleen bij verschil; voor de multi-size `.ico` per subbeeld.
De encoderinstellingen staan expliciet in plaats van op de Pillow-standaarden te leunen, en de
canonieke omgeving staat gepind in `scripts/requirements-brand.txt`. Het script drukt bij het starten
af waar het op draait. Bewijs: een schone tree na run #1 én run #2, ook met een afgekapte pipe. Geen
enkel van de zevenenveertig bestanden is opnieuw gecommit en er is geen pixel veranderd.

**De valkuil onderweg is de moeite waard.** De eerste versie zette de `print` van een overgeslagen
bestand binnen de `try` om het decoderen. `BrokenPipeError` is een `OSError`, dus een `| head` viel
stil door naar het schrijfpad en herschreef één icoon alsnog — precies het gedrag dat de wijziging
moest wegnemen, en alleen zichtbaar omdat de tree daarna nog werd nagekeken.

**En de laatste oude P is opgeruimd.** Een referentiegraaf over de hele boom vond drie fossielen. Een
dood `wordmark_layers()` in de generator, geschaduwd door de echte, dat nog naar het handgemaakte
lockup wees via een variabele die niet meer bestaat — weg. `assets/pleya.png`, het beeld bovenaan de
repo — hergenereerd. En het echte gat: `pleya_web/static/brand/pleya-mark-{64,256}.png` stonden als
handmatige `sips`-verkleining in een README en leverden aan `app.html`, `NavRail.svelte`,
`+layout.svelte`, `login/` en `setup/` nog altijd de oude, handgemaakte P. Die twee staan nu in de
generator, met dezelfde ondoorzichtige merkgrond en alleen de P van nu; het handmatige recept is uit
de README gehaald. `assets/branding/pleya_mark.png` is daarmee de enige autoriteit voor de P, in de
app en daarbuiten.

**Register gereconcilieerd.** De standregels liepen achter op J19. De eindstand van fase 9 staat er nu
als eigen alinea boven de tussenstanden: **180 van de 188 rijen `covered`**, acht open en allemaal
geclassificeerd — vijf hardware (J2, J4, J8, J9, I17), twee geregistreerde debts (I21, I24) en één
onopgelost productcontract (J14). Per categorie nageteld en niet overgeschreven.

**Eén hardeningspunt geregistreerd, niet opgelost.** `pubspec.yaml` bundelt `assets/branding/` als
map, dus `pleya_lettering.png`, `pleya_mark.png` en `pleya_wordmark.png` reizen mee in elke build
zonder ooit getekend te worden — samen zo'n 2,6 MB. Dat is bundelhardening en geen productgedrag, dus
het staat als fase-10A-punt onder hoofdstuk 27 en is hier bewust niet aangeraakt.

## [2026-09-02] Bestand niet beschikbaar, en een melding die weer weggaat

Twee klachten uit dezelfde avond, met dezelfde oorzaak eronder: de speler wist meer dan hij zei, en
wat hij zei bleef staan. Het besluit staat als DEC-078.

**De schijf was niet gemount, en de app zei "Afspelen gestopt".** Plex levert de metadata en de
part-key ook uit als het bestand onbereikbaar is. De speler bouwde daar een URL van, mpv kreeg een 404
terug en de gebruiker kreeg een kop zonder tekst eronder. De informatie was er wel: `checkFiles=1`
zet `Part.accessible` en `Part.exists`, en `isPlayable` gebruikte dat al — maar alleen om een andere
versie te kiezen. Waren ze állemaal onleesbaar, dan viel de keuze terug op de eerste en werd die
alsnog geopend. `hasPlayableVersion` maakt dat nu opvraagbaar en de Plex-client weigert erop, met een
eigen melding: "Bestand niet beschikbaar", met de regel dat de schijf of map waar het op staat er
misschien niet meer is.

**Eén logregel was te weinig om iets te concluderen.** ffmpeg logt de 404, mpv logt daaroverheen een
algemene "Failed to open", en alleen die laatste bleef bewaard. De speler houdt nu de laatste vier
fout-regels vast en classificeert ze samen. Daarbij is een 404 op het bestand losgetrokken van een 404
op een segment of playlist: die eerste is een bestand dat er niet is, die tweede een transcoder die
achterloopt, en ze stonden in dezelfde bak omdat het segmentpatroon eerder in de reeks kwam te staan.
Jellyfin heeft geen vlag zoals Plex, dus daar is die logregel het enige bewijs dat er is.

**Drie kaarten over een spelende video.** Een fout heeft in het meldingsysteem bewust geen looptijd,
want een fout wil een handeling. Bij afspelen klopt dat niet: de speler is al weg voordat de kaart
verschijnt, en op een tv klikt niemand hem weg. Drie mislukte pogingen lieten dus drie kaarten achter
die over de video hingen die daarna wél startte. Afspeelmeldingen delen nu het groepsvoorvoegsel
`playback:`, staan twaalf seconden, en verdwijnen zodra er beeld is. En een herhaalde blijvende
melding telt op bij de kaart die er al staat — hetzelfde drie keer onder elkaar zeggen is geen
informatie.

**Wat de tests vastleggen.** Dat een 404 op een bestand iets anders is dan een 404 op een segment, dat
een samengevoegde meerregelige log de 404 nog onder de algemene regel vindt, dat elke afspeelmelding
een looptijd heeft en het groepsvoorvoegsel draagt, dat geen ruwe logregel de kaart haalt, dat
`hasPlayableVersion` onwaar is als álle versies onleesbaar zijn en waar als de server geen vlaggen
stuurde, en dat een blijvende melding buiten het dedupe-venster optelt in plaats van te stapelen.

## [2026-09-02] Het ident is nu het lockup op de paginagrond, en verder niets

Michel vroeg of de intro ook bij het nieuwe ontwerp kon passen. Dat kon, en de reden ging verder dan
smaak: de bron van het ident noemde zichzelf "Netflix-style ident" — veertien roterende rode
lichtstralen — en hoofdstuk 31 #10 verbiedt precies dat.

**Drie merkmomenten die het niet eens waren.** tvOS-launch (zwart), daaroverheen het ident (zuiver
zwart, 2800 ms, stralen, een 5x-inslag, een glansveeg, een rechthoekige rode gloed), en daaronder de
bootsplash (warme radiale, ademende halo, de losse P plus "PLEYA" als gespatieerde tekst, dezelfde
tagline op een andere spec). De cross-dissolve op 88% was de naad die je zag.

**Wat er nu staat.** Eén grond — `#141414`, de paginagrond uit de north star, OLED zijn eigen zwart —
zodat het ident oplost in een pagina van dezelfde kleur. Het lockup zet zich van 0,96 naar 1,0 op de
focuscurve, staat even, en lost op; in en uit zijn elk de hero-crossfade van 460 ms. Achttienhonderd
milliseconden in plaats van 2800. De tagline op de spec die de generator al voor de Top Shelf en de
TV-banner hanteert, zodat het ident op het scherm hetzelfde beeld is als op de shelf. En de
bootsplash tekent voortaan hetzelfde plaatje plus de voortgangslijn, dus na het oplossen ligt er niets
anders onder. Staat als DEC-077.

**Drie gebreken die meeliepen.** De lockuplagen werden nooit vooraf gedecodeerd, dus de eerste frames
konden een lege grond tonen. Een afstandsbediening kon het ident niet overslaan — alleen een tik telde
— dus een TV-kijker zat de volle run uit; Select, Enter, Escape en spatie doen het nu. En het ident had
nul tests; er zijn er acht bij en twee goldens, waaronder één die het oplossen over de bootsplash
vastlegt.

Eén randgeval dat de tests boven water haalden: op exact de laatste milliseconde staat de waarde van de
controller op 1 maar zijn status nog niet op `completed`, en de toetsafhandelaar hing aan die status.
Hij kijkt nu naar de waarde, want het ident is weg zodra die 1 is, wat de status ook zegt.

## [2026-09-02] De backend-badge is een bronglyph, en het merkrood blijft waar het hoort

J19 stond sinds vanochtend als klasse C in het register — hij kwam uit het J18-werk van diezelfde
dag. `BackendBadge` tekent vier glyphs uit één `switch`, en de Pleya-P was de enige die de meegegeven
inkt liet liggen. De vraag eronder was niet
technisch maar productmatig, en die is nu beantwoord in DEC-076.

**Het antwoord, en waarom het niet met DEC-074 botst.** Een merk dat zegt *deze app is Pleya* houdt
zijn kleur; een glyph die zegt *dit item komt van een Pleya-server* is bronnotatie en gedraagt zich
als de tekst ernaast. De grens ligt bij de widget: `PleyaLogo` heeft geen kleurparameter en blijft
rood, `BackendBadge` heeft er wel een en honoreert hem nu op alle vier de takken.
`side_navigation_rail.dart` draagt allebei de regels in één scherm — een rode `PleyaLogo` in de kop,
een gedempte badge in de serverrijen eronder.

**De set was de eenheid, niet de tak.** `MediaBackend.local` is een kale Material-map en kan nooit
iets anders dan inkt dragen, en de twee SVG's zijn als `currentColor` getekend, dus Plex-amber en
Jellyfin-blauw waren hier allang opgegeven. Eén glyph die op tien tot achtentwintig pixels wél kleur
voert leest niet als merk maar als toestand: rood is in dit thema progress en actief. Hoofdstuk 8.2
noemt Pleya-rood voor "badges", maar dat gaat over de TV-oppervlakken, en juist daar komt deze widget
niet voor — hoofdstuk 10.3 zegt over de kaart letterlijk "geen serverlogo's op de poster".

**Een tweede gebrek in dezelfde drie regels, meegenomen omdat het geen besluit vraagt.** De badge
tekende `pleya_mark.png`, de handgemaakte bron. De P staat daar op een alpha-bbox van
(39, 128, 931, 938) binnen een kanvas van 1024x1024: 87% van de breedte, 79% van de hoogte, en een
midden dat 27 pixels naar links en 22 pixels omlaag ligt. Naast twee SVG's die hun viewBox vullen
tekende de Pleya-badge dus kleiner en scheef naast zijn buren, en hij trok er een tweede decode van
1024x1024 bij voor een glyph van twaalf pixels. Hij tekent nu het gegenereerde `pleya_logo.png`,
gecentreerd, 95% van zijn breedte vullend, en al in de image-cache omdat `PleyaLogo` het tekent.

**Het bewijs staat op drie plekken omdat geen van de drie de andere twee ziet.** De widgettests lopen
over `MediaBackend.values` in plaats van over de Pleya-tak, zodat een vijfde backend zonder tint hier
ook omvalt. De assetinvarianten staan op de bytes, want `tester.getSize` geeft de doos terug die de
`Image` kreeg en niet wat hij erin tekent — die assertie bleef in de negatieve controle dan ook
groen. En de twee goldens leggen vast dat de inkt ook echt aankomt: een verkeerde blend mode is een
gevuld vierkant, en dat is in geen van de andere twee tests zichtbaar.

**Negatieve controle gedraaid.** Met de oude tak terug vallen precies de vijf Pleya-tests en allebei
de goldens om, terwijl de dertien tests van de andere drie backends groen blijven.

Daarmee gaat J19 van klasse C naar `covered`: 180 van de 188 registerrijen. Wat overblijft zijn de
acht geclassificeerde — vijf hardwarerijen, twee geregistreerde debts en J14.

## [2026-09-02] De P had een oudere tweelingbroer, en die is nu weg

Michel keek naar het lichte beeld uit de vorige sessie en zag het meteen: dat is de P van het oude
logo. Dat klopte, en het reikte verder dan de topnav.

**Twee P's, en niets dat ze bij elkaar hield.** `pleya_wordmark.png` was handwerk en was achtergebleven
bij `pleya_mark.png`: dichte donkere binnenvorm en flauwe rode snelheidslijnen, tegenover een open
binnenvorm en amberkleurige lijnen. De generator heeft twee families — `mark_canvas()` bouwt uit de
mark, `lockup()` bouwde uit de wordmark — en die liepen dus uiteen. Alles uit `lockup()` droeg de oude
P: het tvOS-app-icoon, alle drie de Top Shelf-beelden, de Android TV-banner en het OG-beeld van de
site. Alles uit `mark_canvas()` droeg de huidige: iOS, macOS, Android, Linux, Windows, favicon,
`pleya_logo.png`. Uitgerekend het platform waar dit hele project over gaat liet de verouderde mark zien.

**Het lockup wordt nu samengesteld in plaats van bewaard.** `pleya_mark.png` plus de belettering,
volgens vastgelegde compositieparameters: dezelfde cap-height als het oude lockup, dezelfde 20px
tussenruimte, dezelfde verticale uitlijning. De huidige mark is werkelijk breder (1,099 tegen 1,002) en
wordt niet platgedrukt om binnen het oude kanvas te passen — dat groeit mee van 1452 naar 1516. De P
bestaat daarmee nog op één plek en kan niet opnieuw los van zichzelf verouderen.

**De vork is vervallen.** Die bestond om de drieëntwintig donkere goldens byte-identiek te houden, en
een merkverversing verandert die sowieso. Dus geen twee codepaden meer: `PleyaWordmark` tekent altijd
de twee lagen, de merklaag houdt altijd zijn eigen kleuren, en de belettering krijgt de inkt die de
aanroeper meegeeft. De topbar geeft de themakleur mee; de introsplash niet, want die staat op zwart en
daar hoort de belettering zijn eigen wit te houden — twee gebruiksmodi, geen twee implementaties.

**Wat er onderweg nog uit kwam.** De huidige mark heeft een *doorzichtige* binnenvorm waar de oude er
een dichtgeschilderde had. Dat is precies waarom hij op een themavlak werkt: de ondergrond schijnt
erdoor. De oude zou ook na de J18-fix nog als donkere vlek op het lichte palet hebben gestaan, dus de
verversing was niet alleen consistentie maar een voorwaarde.

De splash sizede op `width: 340`. Met een breder kanvas zou dat het ident stilletjes hebben verkleind,
dus hij gaat nu op hoogte — dezelfde hoogte die die breedte opleverde.

**Bewijs.** De generator draait deterministisch: twee runs, veertien identieke outputs. De
assetinvarianten zijn uitgebreid met een drift-guard die de P in het lockup vergelijkt met
`pleya_mark.png` op een grof raster in plaats van op een bestandshash; met de oude P erin valt hij om
op 19,7 tegen een drempel van 12, en de controle op de open binnenvorm valt daar apart naast om. Er is
een bronbewaking bij zoals `PleyaLogo` die heeft: geen enkel ander bestand in `lib/` mag een
lockup-asset noemen. Vierentwintig goldens hertekend en stuk voor stuk bekeken, plus het tvOS-icoon, de
Top Shelf, de TV-banner en het OG-beeld. De iconen die al uit `pleya_mark.png` kwamen zijn met opzet
teruggezet: die waren goed en hoeven niet mee te bewegen.

Nog steeds omgevingsdrift, en nog steeds niet meegecommit: een kale generatorrun herschrijft
zevenenveertig getrackte iconen die pixel-identiek blijven, omdat deze Pillow anders comprimeert dan
die van de vorige run.

## [2026-09-02] Het woordmerk op licht, en waarom de splitsing in het asset zit

Fase 10A liet één ding bewust open: op het lichte thema verdween het Pleya-woordmerk in de TV-topnav.
Dat is nu dicht, en het besluit eronder staat als DEC-074.

**Het gebrek, gemeten.** De balk schildert zelf niets en staat op de paginagrond van `TvRootShell`,
die op licht uitkomt op `#F2F2F3`. De witte "LEYA"-letters stonden daar op **1,12:1** — onzichtbaar —
terwijl de rode P op 4,23:1 bleef staan. Hoofdstuk 8.2 wil daar twee dingen tegelijk die op één asset
niet samengaan: donkere tekst, én Pleya-rood voor branddetails.

**Waarom er toch geen `ColorFilter` in staat.** Die zin uit het register klopt nog steeds: geen filter
hertint de letters zonder de mark mee te nemen. Hij is niet weerlegd maar omzeild. De twee kleuren
blijken ruimtelijk uit elkaar te liggen — rood links, letters rechts, met een volledig transparante
gang van kolom 659 tot 678 ertussen — dus `gen_brand_assets.py` schrijft nu twee lagen uit dezelfde
handgemaakte bron. Op licht tekent de balk de mark ongetint en de letters op `MonoTokens.text`
(16,88:1); op donker en OLED verandert er niets.

**De valkuil die geen widgettest ziet.** De bron heeft een alpha-bbox van (0,1,1424,659) op een kanvas
van 1452x659 — er zit dus transparante marge in die het beeld mee bepaalt, want de app tekent met
`BoxFit.contain` op een vaste hoogte. Een laag die op zijn eigen bbox gecropt wordt krijgt een andere
aspect ratio, daarmee een andere breedte, en dan schuift het lockup uit elkaar. Dat ziet er in review
uit als een ontwerpfout, niet als een kapotte build. Beide lagen houden daarom het volle bronkanvas,
en `test/assets/brand_wordmark_layers_test.dart` bewijst dat ze samen pixel voor pixel de bron zijn.

**De vork is een keuze, geen slordigheid.** Eén pad voor alle thema's is netter, maar de letters dragen
compressieruis: zo'n vijftienduizend ondoorzichtige pixels staan op 253-255 in plaats van zuiver wit.
Ze op donker naar wit hertinten verschuift die onmerkbaar en maakt drieëntwintig donkere goldens
ongeldig. Drieëntwintig referentiebeelden verversen om een verandering vast te leggen die niemand ziet
is precies hoe een goldensuite zijn gezag verliest. Nu beweegt er één beeld, en de andere
drieëntwintig zijn byte-identiek gebleven — dat is ook nagelopen en niet aangenomen.

**De regressietest meet contrast, geen gelijkheid.** Een assertie dat de inkt gelijk is aan `tk.text`
zou blijven staan als iemand er later een bleke constante van maakt. De test rekent daarom de
contrastverhouding uit tegen dezelfde grond die `TvRootShell` eronder schildert. Negatieve controle
gedraaid: met `_Wordmark` teruggezet op het onverdeelde bestand vallen precies de twee lichte tests om
en blijven de eenentwintig andere groen.

**Eén rij erbij.** Bij dit werk kwam `backend_badge.dart` boven water: de Pleya-tak van die `switch`
tekent zijn mark kaal, terwijl de Plex- en Jellyfin-buren wél de inktkleur krijgen en `local` ook. Hij
blijft leesbaar op licht — hij is rood, niet wit — dus dat is een consistentievraag en geen
leesbaarheidsbug, en die is niet meegenomen. Staat als **J19**, klasse C. Register daarmee op 179 van
188 `covered`.

Onderweg nog iets waar niets aan gedaan is: een kale `gen_brand_assets.py`-run herschrijft
zevenenvijftig getrackte bestanden, waarvan drieënvijftig pixel-identiek zijn en drie tvOS-icoonlagen
echt verschillen — in de taglinestrook, dus font-rasterisatie tussen Pillow-versies. Dat is
omgevingsdrift en niet van deze wijziging, dus alleen de twee nieuwe assets zijn blijven staan.

## [2026-09-01] Fase 10A: de ontwikkelpoort eruit, en het lichte thema laat iets zien

Laatste automatische fase van Pleya Unified TV 2026. Geen hardware, geen simulator, geen TestFlight —
dat is Final, en die staat expres nog open.

**De ontwikkelpoort is weg.** `DevFlags.tvUnifiedExperience` stond er sinds fase 0 en was al dood:
buiten zijn eigen rij in de Debug-sectie las niets hem nog, want `MainScreen` kiest sinds fase 7 de
TV-shell onvoorwaardelijk. `lib/config/` is daarmee ook verdwenen — dat ene bestand was de hele map.
Belangrijker dan de verwijdering is wat eronder is komen te staan: een architectuurtest die vastlegt
dat er geen poort terugkomt, dat Instellingen geen schakelaar tussen de shells aanbiedt, en dat de
TV-tak vóór de zijbalktak wordt beslist. Die laatste heeft een negatieve controle nodig en heeft er
een, want een TV *is* ook een zijbalkoppervlak — houdt dat ooit op, dan is de volgordeassertie zinloos
en moet ze omvallen in plaats van groen blijven. Rood→groen bewezen door de poort tijdelijk terug te
zetten: drie van de vijf assertions vielen om. Staat als DEC-073.

**Hoofdstuk 29 had nog vijf scenario's zonder deterministische uitvoer.** Drie zijn een golden
geworden — Home op het lichte palet, Home met een hero die alleen een poster heeft, en Mijn Pleya met
élke conditionele tegel aan. Twee bewust niet: `single-server` en `reduce-motion` kwamen byte-identiek
uit de bus met `default`, en dit bestand droeg die les al (de long-locale golden die nooit kon falen).
Ze zijn een assertie geworden die dat wél kan — geen bron die zich als meerdere voordoet, en een
billboard dat stilstaat onder Reduce Motion en beweegt zonder, uit dezelfde fixture.

**Twee dingen die de nieuwe beelden zelf aan het licht brachten.** Het volle Mijn Pleya-hub past niet
op het tvOS-canvas: drie groepen, en de onderste rij loopt van het scherm. Dat is geen fout — de pagina
scrollt — maar geen enkele test liep tot dan een hub die overloopt, dus staat er nu een die de
laatste tegel opzoekt en controleert dat hij ook echt in beeld komt. Op 1280x720 past de pagina nog
wel, dus die test draait op het echte canvas uit DEC-028; op de default-maat had hij niets bewezen.

Het tweede is een echte bevinding en blijft open: **op het lichte thema verdwijnt het woordmerk.** De
letters in `pleya_wordmark.png` zijn wit en de topnav tekent dat bestand ongewijzigd, dus rechtsboven
blijft alleen de rode P-mark over. Bereikbaar zonder iets bijzonders te doen, want het lichte thema is
een gewone instelling en volgt onder `system` de appearance van het toestel. Er staat geen fix onder,
en dat is een keuze: het is één PNG met twee kleuren erin — witte letters plus de mark die volgens
hoofdstuk 8.2 juist rood hoort te blijven — en geen `ColorFilter` hertint het ene zonder het andere.
Elke oplossing is dus een merkbeslissing die geen hoofdstuk, DEC of north-starbeeld dekt; alle acht
referentiebeelden zijn donker. Registerrij **J18**, klasse C, naast J14.

Register staat daarmee op 178 van 187 `covered`. Fase 10A heeft geen enkele rij van `open` naar
`covered` bewogen, en dat hoort ook zo: fase 9 had het register al gesloten, dit was harding erop.
Wat openblijft is vijf hardwarerijen, twee geregistreerde debts en twee onopgeloste productcontracten.

## [2026-09-01] feat/pleyaserver: integratie-gereedheidsaudit, DEC-118-hardwareronde gestart

Voordat een PS-5-branch vanaf de vernieuwde `main` kon starten, bleek `feat/pleyaserver` een aparte,
ongemergede werkboom te zijn die `main` niet kende: lokaal op DEC-073 tegen `main`'s DEC-068, met vijf
ongepushte commits. Een read-only audit zette de zes openstaande vragen op scherp. De vijf lokale
commits zijn stuk voor stuk compleet en getest (een `schema.d.ts`-sync, de goedgekeurde DEC-073 zelf,
de PS-4-hubfix, een gofmt-ronde en een releasenotes-bump); geen ervan raakt de bewezen
PS-5-checkpoint. PS-9 starten terwijl PS-5's acceptatiecriterium 4 nog open stond bleek geen
roadmapschending: [DEC-118](DECISIONS.md#dec-118-het-openstaande-hardwarecriterium-van-ps-5-blokkeert-ps-9-niet)
staat dat expliciet toe onder vier voorwaarden, en alle vier zijn onafhankelijk geverifieerd.

DEC-118's eigen tekst noemt drie triggers die de hardwareronde alsnog verplichten, wat het eerst
komt: een publieke release met PS-5- of PS-9-gedrag, een TestFlight-indiening naar App Review, of een
merge van `feat/pleyaserver` naar `main`. Dat laatste is precies de stap die nu overwogen wordt en nog
niet gebeurd was, dus de conclusie: eerst de hardwareronde, dan pas mergen (verdict B).

De ronde is gestart: een release-build van `feat/pleyaserver`'s huidige bron draait op de Mac zelf
(254,6MB, `flutter run -d macos --release`), en dezelfde bron staat gebouwd, geïnstalleerd en
gelanceerd op de echte, gepairde Apple TV 4K (3e generatie) via `xcodebuild` + `xcrun devicectl`
rechtstreeks (geen simulator, geen TestFlight-wachttijd nodig: het toestel bleek al bereikbaar). De
vier testtitels (een Plex- en een Jellyfin-titel die vandaag direct playen, een titel die
transcodeert, en een TrueHD/Dolby-titel via een fysieke AVR) en de fysieke playbackbeoordeling wachten
op Michel; simulator- of Verify-bewijs telt hier expliciet niet, dat is precies wat DEC-118 als
hardwaregrens heeft laten staan.

## [2026-09-01] DEC-118's hardwareronde gestart op echte apparaten

_Hersteld uit `d4af0122`, weggevallen in merge `0b9699ec`. De DEC-nummers zijn die van vóór de hernummering van 20 september; de tabel onderaan `docs/DECISIONS.md` geeft de huidige._

Een integratie-gereedheidsaudit vanaf `main` (zie `main`'s eigen `docs/CHANGELOG.md`) wees uit dat
deze branch al verder is dan `main` weet: PS-5 compleet en getest, PS-9 onderweg, met
[DEC-118](DECISIONS.md#dec-118-het-openstaande-hardwarecriterium-van-ps-5-blokkeert-ps-9-niet) als
geldige toestemming daarvoor. Diezelfde DEC-118 vraagt de PS-5-hardwareronde vóór een merge naar
`main`, dus die is nu gestart. `flutter run -d macos --release` bouwde en startte een lokale release
van deze branch (`Pleya.app`, 254,6MB). Voor tvOS bleek de gepairde Apple TV 4K (3e generatie) al
bereikbaar (`tunnelState: connected`), dus `xcodebuild -workspace tvos/Runner.xcworkspace -scheme
Runner -configuration Release -destination 'platform=tvOS,id=1528384F-B1C1-5688-BA78-15EE0C57F788'`
bouwde rechtstreeks voor het echte toestel; `xcrun devicectl device install app` en `device process
launch` zetten `nl.michelknoop.pleya` erop en starten hem, zonder simulator of TestFlight-omweg.

De vier testtitels per toestel (een Plex- en een Jellyfin-titel die vandaag direct playen, een titel
die transcodeert met een niet-originele preset, en een TrueHD- of Dolby-titel via een echte AVR) en de
fysieke playbackbeoordeling staan nog open. Simulator- of Pleya Verify-bewijs telt hier bewust niet
mee: AC4 is in DEC-118 expliciet een criterium dat uitsluitend met fysieke hardware te bewijzen is.

## [2026-08-31] Pleya Verify Core 1.0: hardening-pass afgerond en gemerged naar main

Vijf bevindingen uit een tweede reviewronde gefixt vóór de formele sluiting: de automation-controlplane
sluit nu fail-closed af, evidence-redactie is structureel gemaakt in plaats van exact-match, elke
subprocess- en fixture-controlcall hangt aan een echte deadline, `run`/`validate --json` garandeert
één JSON-envelope ook bij een onverwachte crash, en `set_pref`/`focus`/`back` zijn uit de
scenario-vocabulaire verwijderd omdat ze nooit een werkende implementatie hadden.
[DEC-068](DECISIONS.md#dec-068) legt de vijf vast, samen met hosted CI-bewijs (run `33391955462`) dat
de hardening ook buiten deze machine standhoudt. Daarna sloot Fase 15 het documentatiewerk af:
`docs/architecture/pleya-verify.md` kreeg een sectie "Security-grens (Core 1.0)",
`docs/testing/pleya-verify-for-agents.md` en `pleya_verify/README.md` volgden, met de agentregel in
`CLAUDE.md`/`AGENTS.md`/`CONTRIBUTING.md`. [DEC-067](DECISIONS.md#dec-067) sluit de documentatielaag.

`feat/testplane` stond op dat moment 53 commits vóór en 13 commits áchter `main` (gedivergeerd, niet
gewoon voorlopend). De 13 `main`-commits (hero fase-2, één `PleyaLogo`-widget, fastlane-hardening,
build 245) zijn met een gewone merge (niet rebase, om de bestaande DEC- en CI-run-verwijzingen naar
specifieke SHA's navolgbaar te houden) in `feat/testplane` geïntegreerd; alleen `docs/RELEASES.md` en
één sessielog botsten, en beide zijn inhoudelijk samengevoegd. Volledige gate erna: `flutter analyze`
schoon, `flutter test` op 4826 en groen, de drie `pleya_verify`-subpackages (`fixture_server` 76,
`runner` 216, `mcp` 25 tests) allemaal groen, alle zeven scenario's valideren, en `codegen.sh` gaf een
lege diff. Daarna gemerged naar `main` en gepusht naar zowel `origin` (gitea) als `github`, SHA-parity
bevestigd op `183d694` na een kleine correctie (een lokale sessielog-entry die het eerste
`git push`-attempt door de pre-push-hook's automatische `RELEASES.md`-commit dreigde te verliezen).

## [2026-08-29] Pleya Verify: de reviewbevindingen na Fase 10 dicht

Twee onafhankelijke adversariële reviews over de branch-diff vonden elf defecten. De zwaarste zes
hangen aan één faalvorm, en het is de ergste die dit gereedschap kan hebben: stil groen op bewijs uit
de verkeerde app. `runScenario` riep `terminate()` alleen aan na een gelukte `launch()`, dus een
health-check die afliep liet het net gestarte proces draaien; de drivers praatten daarna
hardgecodeerd tegen `127.0.0.1:47317` terwijl `AutomationServer` bij een bezette basispoort doorloopt
tot 47326. Het achtergebleven proces beantwoordt `/v1/health` overtuigend, en de run rapporteert PASS.
Precies dat gebeurde in Fase 10 en moest met de hand getraceerd worden.

De app publiceerde de oplossing al zonder dat iemand hem gebruikte: `AutomationServer.start()` schrijft
`<tmpdir>/pleya-verify/instance.json` met poort en pid. De drivers wissen dat bestand nu vóór de
launch en wachten erop, wat een verouderde lezing structureel onmogelijk maakt in plaats van
onwaarschijnlijk, en `/v1/health` moet daarna dezelfde poort én een boottijd ná deze launch melden.
Wijkt er iets af, dan faalt de launch met die reden erbij; terugvallen op de basispoort doet hij
nooit. macOS heeft de boot-logregel als tweede kanaal, de simulators lezen het bestand uit hun
datacontainer. De opgeloste instantie staat in het manifest, zodat een bundel kan antwoorden op de
vraag welke app hem geproduceerd heeft.

Onderweg bleek de aanname over redactie niet te kloppen. `redact()` was wel getest en nergens
aangeroepen, maar hem alsnog over een geëncodeerde JSON-regel halen maakt het erger, niet beter:
`X-Plex-Token=[^&#\s]+` heeft geen reden om bij een aanhalingsteken te stoppen en at de afsluitende
`"}` mee, terwijl `"Authorization":"Bearer …"` juist door geen enkel patroon werd geraakt. Er is nu
een `redactJson` die de gedecodeerde structuur doorloopt, elke string apart redigeert en een waarde
weggooit zodra de *sleutel* een credential noemt.

Verder: de bundle-id-herschrijving in alle drie de drivers controleert nu exitcodes én leest de
identiteit terug, want een geslaagd `plutil`-commando bewijst niet dat het bundel de geïsoleerde
identiteit draagt en die identiteit ís de hele isolatiegarantie. De transport-client heeft een
deadline per request (een opgehangen app is de regressieklasse waarvoor dit bestaat, hij mag niet de
runner gijzelen) en gooit op 401/403/404/405 zoals zijn eigen doc al beloofde. Bewust niet op 400 en
409, want `/v1/signin` en `/v1/input/key` antwoorden daarmee inhoudelijk.

App-kant: `AutomationNode` en `AutomationScreen` registreerden de closure die ze op mount-moment
hadden. Aanroepers bouwen die inline over hun eigen velden, dus na een rebuild bleef `/v1/ui_tree` de
navigatiestand van vóór de tabwissel melden en `/v1/screens` een scherm dat allang klaar was als
"loading". Ze registreren nu een indirectie, hetzelfde patroon dat `contextGetter` er een regel boven
al gebruikte. Het achtervoegsel bij dubbele automation-ids telt per id in plaats van over alle ids
samen, want `a, a, b, b, a` leverde twee keer `#4` op.

Twee dingen zitten buiten de runner. Seeden riep de volledige `reset()` van de fixture-server aan en
wiste daarmee ook de credentials, waardoor `sign_in` gevolgd door `seed` de net gemaakte sessie
sloopte en elke volgende stap faalde met een melding die nergens naar de seed wees; er is nu een
`resetCatalog()` die alleen de catalogus leegt. En `PLEYA_VERIFY` werd in `xcode_appletv.sh` uit de
omliggende shell gelezen zonder dat iets hem voor een release terugzette: een device-releasebuild met
de vlag aan wordt nu geweigerd, en `testflight_release.sh` zet zijn eigen omgeving dicht in plaats van
op de aanroeper te vertrouwen.

## [2026-08-23] PS-5: het toestel vertelt de backend eindelijk wat het aankan

_Hersteld uit `d4af0122`, weggevallen in merge `0b9699ec`. De DEC-nummers zijn die van vóór de hernummering van 20 september; de tabel onderaan `docs/DECISIONS.md` geeft de huidige._

Twee profielen gingen naar Plex en Jellyfin zonder ook maar iets van het toestel te weten. Jellyfin
kreeg `CodecProfiles: []`, dus nul condities, en één `DirectPlayProfiles`-rij voor elk toestel dat
Pleya draait. Plex kreeg `location: 'lan'` ongeacht waar de server staat en een clause-lijst zonder
resolutie, HDR, bitdiepte of kanaalaantal. Het enige signaal dat varieerde was een bandbreedtekeuze
uit een menu. Ondertussen weet de app via `AppleAudioRoute` precies hoeveel kanalen de route aankan
en of hij een Dolby-bitstream neemt, en dat hoorde geen enkele backend.

`DeviceCapabilities` staat er nu, met vier lagen en een `device_`-prefix zodat hij niet te verwarren
is met `ServerCapabilities`, dat over een backend gaat en niet over dit toestel. Handgeschreven
const-klassen, geen freezed: er is geen JSON en geen diepe waardegelijkheid nodig, serialisatie is
PS-6.

**De correctie die het type de moeite waard maakt.** Een override draagt de confidence van de
waarneming die hij vervangt, niet zijn eigen. Zonder die regel stempelt elke override `detected` op
wat eronder zit, en dan wordt een gegokte decoderlijst een meting zodra iemand hem aanzet. Precies
dat veld leest de planner in PS-6 om per eigenschap de veilige kant te kiezen. Het veld heet daarom
`observed` en niet `detected`: er kan net zo goed een `inferred` of `unknown` waarneming onder zitten.

**Wat elke laag eerlijk zegt.** De decoder is `inferred` en nooit `detected`, want niets in deze app
vraagt mpv om `decoder-list`, `audio-device-list` of `hwdec-interop`; `hwdec-current` wordt alleen
voor de prestatie-overlay uitgelezen. De weergave is alleen op Windows `detected`, want daar wordt de
echte modelijst gelezen en vraagt `isHDRSupported` de OS naar het paneel; dat de app mpv
`hdr-enabled` meegeeft zegt wat de speler moest doen en niet wat het scherm kan tonen. De audio komt
op Apple uit de route, waarbij het kanaalaantal op een digitale poort `unknown` blijft in plaats van
twee, want daar rapporteerde `maximumOutputNumberOfChannels` 2 terwijl dezelfde sessie mpv 8 gaf. En
locality blijft `unknown`: een privé-adrescheck op de server-URL is geen bewijs, want VPN, split DNS,
relay en gewone lokale routering krijgen hem in beide richtingen fout.

Onderweg is één stilzwijgende fout gerepareerd. Boven de Jellyfin-codeclijst stond dat mpv HEVC
natief decodeert op elk platform dat wij shippen. Dat is nooit waar geweest voor een standaard
Android-installatie: `use_exoplayer` staat default op `true`. De decoderlaag leest daarom de
spelersoort en niet het platform.

**De regel die de fase veilig maakt.** Een unknown capability levert exact de string op die de app
vóór PS-5 stuurde; alleen een detected of inferred waarde mag ervan afwijken. De twee builders dragen
dat bevroren record als eigen constanten, los van de inferred baseline, en de tabeltests leggen per
veld vast dat het zo blijft. Vijf van de acht commits veranderen daardoor geen byte op de lijn.

**Twee gedragswijzigingen, elk in een eigen commit en los terug te draaien.** `truehd` staat nu in de
Jellyfin direct-play-audiolijst op mpv-platforms: de oude lijst noemde `dts` maar niet `truehd`, dus
elke TrueHD-track kostte een transcode die de speler niet nodig had. Het bewijs staat in
`audio_output_decision.dart` en werkt beide kanten op, want desktop bitstreamt hem en Apple laat hem
juist weg omdat de systeemdecoder hem niet kan nemen, waarna mpv hem decodeert. ExoPlayer krijgt hem
niet, want zijn echte set komt per toestel uit `MediaCodecList` en die vraagt niemand op. De tweede is
`display_max_resolution`, de nieuwe override, die als `Width`- en `Height`-conditie op de lijn komt.
De gemeten kant blijft er bewust naast staan: een paneel dat 1080p meet is een feit, maar een server
vragen 4K daarnaartoe te transcoderen is beleid, en beleid is PS-6.

**De duplicaten zijn semantisch bekeken en niet blind samengevoegd.** Elf bestanden in `lib/` noemen
drie of meer codec- of containertokens, en die trekken zes verschillende grenzen. Wat de scanner als
video herkent, wat een download mag houden en wat een backend mag direct-playen zijn drie
verschillende dingen die toevallig tokens delen; die samenvoegen zou ze koppelen.
`test/architecture/device_capability_sources_test.dart` eist per bestand een soort, een reden en een
exacte telling. Eén samenvoeging was wel terecht: de mpv `audio-spdif`-lijst stond in
`player_native.dart` en `player_android.dart` als eigen constante, in een spelling die al uit elkaar
gelopen was (`dts-hd` daar, `dtshd` in de normalisatie). Eén gat is gevonden en bewust niet gedicht:
`pleya_share_protocol.dart` trekt dezelfde discovery-grens als `local_folder_client.dart` maar mist
`.iso`.

Twee bestanden zijn onderweg kleiner geworden omdat ze toch werden aangeraakt. `plex_client.dart`
gaat van 4397 naar 4241 regels, en daarmee vervalt `buildTranscodeParamsForTesting`: die seam bestond
alleen omdat de builder op een klasse van vierduizend regels zat.
`playback_settings_screen.dart` stond op 508 en staat nu op 454, mét de nieuwe tegel erin; de
audiosectie is ongewijzigd naar `playback/audio_section.dart` getild.

**Vooraf: de volgorde-afwijking.** De fasetabellen dragen zowel "Afhankelijkheden" als "Eerstvolgende
fase", en nergens stond wat het tweede veld betekent zodra de graaf vertakt. Bij PS-4 vertakt hij, dus
de twee velden spraken elkaar tegen. `docs/pleya-server-phase-order-deviation.md` definieert
"Eerstvolgende fase" als leeswijzer, laat "Afhankelijkheden" plus de mermaid bindend zijn, en legt de
doorloop vast: PS-5, PS-9, PS-11A, daarna PS-6 tot en met PS-8. Vier documentcorrecties liften mee,
waaronder twee telfouten in `pleya_server/README.md` die de tabel eronder tegenspraken.

**PS-5 heet "opgeleverd" en niet "gesloten".** Acceptatiecriterium 4 vraagt geen regressie op echte
hardware, minimaal tvOS plus één desktopplatform, en die ronde is er niet geweest. Bewijs dat er wel
is: `ci_checks.sh` volledig groen en 4697 tests geslaagd, 1 overgeslagen, met de gepinde SDK uit
`.fvmrc` vooraan in PATH. Die ronde vraagt een TestFlight-build, en drie andere blokkades wachten al
op een build nieuwer dan 240, dus ze kan gecombineerd worden.

## [2026-08-22] De twee PS-4-bevindingen dicht, en de releasenotes blijven staan

Het verlaten van de speler wachtte op de afsluitrapportage van de kijkstatus. Het beeld is op dat
moment al weg en de bibliotheek is nog niet terug, dus een connect-timeout werd letterlijk zwart
scherm, op 21 augustus op iOS en tvOS tegelijk gemeten (logs `xhs3j` en `kzq7c`). Het rapport vertrekt
nu zonder dat het afsluitpad erop wacht, `PlaybackProgressTracker` begrenst de schrijving zelf op vijf
seconden, en wat daarbinnen niet landt gaat naar de offline-wachtrij in plaats van naar de prullenbak.
Een terminaal rapport negeert daarvoor bewust `queueOnOnlineFailure`: bij de periodieke updates draagt
de volgende tik de positie alsnog, na een stop is er geen volgende tik. De lokaal weggeschreven
positie wordt meteen gemeld, anders staat de rij waar de kijker op terugkomt nog op de oude waarde.

De log-uploadknop vuurde elf requests in zeven seconden op een relay die er één per minuut accepteert
(log `kzq7c`, 21:53:39 tot 21:53:46). De bestaande guard dekte alleen een druk die over een lopende
request heen valt, en een weigering komt in zo'n zestig milliseconden terug, dus dat gebeurde nooit.
Het scherm houdt nu vast tot wanneer er weer gevraagd mag worden. Zegt de server met `Retry-After` hoe
lang, dan is dat het antwoord; zwijgt hij, dan verdubbelt de eigen schatting vanaf de bekende minuut
tot maximaal vijf. De datumvorm van die header wordt nu ook gelezen: `HttpDate.parse` meldt een
onleesbare waarde met een `HttpException` en niet met de `FormatException` die de naam suggereert.

Onderweg kwam er iets onder vandaan dat groter is dan allebei. `_postJson` in
`lib/services/pleya_server_client.dart` vangt elke fout af en geeft `null` terug, dus een mislukte
`POST /watch-state` bereikt de aanroeper niet. Bij de PS-4-ronde bleef dat verborgen omdat de
verbinding in een timeout liep en de deadline van de speler alsnog aansloeg; een 404, een 5xx en een
snelle verbindingsweigering vallen nog steeds stil weg. Staat als bevinding in hoofdstuk 24 van het
architectuurdocument, met de aantekening dat het elke aanroep van de client raakt en dus niet binnen
PS-5 hoort.

`main` is erin gemerged. Alleen `playback_progress_tracker_test.dart` botste, en dat was twee keer
aanbouw aan het eind van hetzelfde bestand, dus beide groepen staan er nu naast elkaar. De begrensde
stopmelding zit boven op het hervat-pad uit `b1bb268` en `25d192b`: een rapport dat over de deadline
gaat blijft in de sessie doorlopen, dus het hervatten haalt hem nog steeds in. Bewijs op de
samengevoegde boom: `ci_checks.sh` volledig groen en 4617 tests geslaagd, 1 overgeslagen, met de
gepinde SDK uit `.fvmrc` vooraan in PATH. Zonder die pin staat er 3.44.4 op PATH en valt
`check_flutter_version` om.

Daarna `/update-docs`. Build 240 is afgesloten tot een echte versiekop met het anker op de
bump-commit, en de regels erin zijn herschreven naar wat iemand merkt. Het serverwerk staat er niet
in, om dezelfde reden als bij `fbd19f3`. Twee hoofdstukken bijgewerkt: `settings-reference.md` krijgt
de statusregel onder de iCloud-schakelaar, de instellingen die per toestel blijven en de
geschiedenisschakelaar op het Tautulli-scherm, en `the-home-screen.md` legt uit waarom je die zou
aanzetten. Het Pleya Server-scherm blijft ongedocumenteerd zolang er geen server is die iemand kan
draaien.

**Waarom de releasenotes drie keer waren platgewalst.** `scripts/gen_release_notes.sh` overschrijft
het hele blok tussen `BEGIN GENERATED` en `END GENERATED` bij elke run, en de pre-push hook draait dat
script. De site knipt datzelfde blok er sowieso uit (`website/src/lib/server/releases.ts`) en
publiceert alleen wat eronder staat. De Engelse tekst stond al die tijd ín dat blok, dus hij werd
overschreven én niet gepubliceerd. Hij staat nu onder `END GENERATED`, `--check` geeft exit 0, en de
push ging in één keer door zonder `SKIP_HOOKS`. De zin op de site dat die regels nog in commit-taal
staan klopte daarmee niet meer en is vervangen.

Bij App Store Connect dragen tvOS en macOS de nieuwe tekst, allebei teruggelezen op 2041 tekens. Een
iOS-build 240 bestaat daar niet: de lane wachtte de volle 1800 seconden en `notes_show` bevestigt het
los.

## [2026-08-21] PS-4: afspelen en kijkstatus, met drie poorten dicht ervoor

PS-3 is gesloten met de meting die eraan ontbrak. Een live test legt dezelfde route die de app loopt
tegen de draaiende server op de DS920+: drie bibliotheken (Films 461, Kids 5, Series 97), artwork met
de header uit DEC-048, zoeken, en daarna een verse client die met het bewaarde refreshtoken opnieuw
inlogt. De test slaat zichzelf over zonder adres, want een suite die een NAS nodig heeft om groen te
zijn is geen suite.

Daarmee ging het contractvenster open, en het is weer dicht met drie besluiten erin.

**DEC-049, kijkstatus heeft een eigenaar.** De drie voor de hand liggende conflictregels falen elk op
een scenario dat gewoon voorkomt, en een vierde (ordenen op sessiestart) breekt op het tv/telefoon-
geval. Wat er staat is server-authoritative eigendom: een monotone `revision`, een eigenaarssessie en
een lease op de serverklok. Eigendom wordt alleen verworven met `playback_started`, een passief
voortgangsevent verwerft nooit, `base_revision` draagt de causaliteit, een expliciete handeling
negeert de lease, en een offline backlog is geschiedenis zolang er een toestand is. Achttien tests
dekken de zes regels plus het tv/telefoon-scenario.

**DEC-050, de `ETag` op `/stream` is zwak.** De belofte dat hij verandert zodra de bytes veranderen
gaat uit het contract. RFC 9110 §8.8.1 vraagt strict revision control of een hash over de bytes, en
Pleya beheert de bestanden niet. `If-Range` levert daarom altijd het hele bestand; gewone `Range`
verandert niet, en dat is het pad dat elke seek gebruikt. Gelijkheid van de validator is nergens in
Pleya grond om bytes aan elkaar te plakken.

**DEC-051, de browser krijgt een streamsessie.** Eén cookie op één pad breekt bij twee tabbladen,
want cookies met dezelfde naam, domein en pad vervangen elkaar. De cookienaam draagt daarom de
sessie-id, het geheim staat er als SHA-256 in de database, en er gaan er ten hoogste acht tegelijk
actief: de negende wordt geweigerd in plaats van dat de oudste stream stil sneuvelt.

Daar bovenop PS-4 zelf: twee voorwaartse migraties, `GET /stream/{version_id}` met volledige
range-ondersteuning, beide kijkstatus-endpoints, `POST /auth/stream-session`, en aan de clientkant
een `PleyaServerClient` die afspeelt en kijkstatus schrijft. 182 Go-tests, 214 Dart-tests in
`test/pleya_server/`, de volledige Flutter-suite op 3721, `verify-local.sh` op 72 controles, en 32
controles tegen de draaiende server op de DS920+ (seek naar 73% van een bestand van 1,87 GB in 164 ms
voor 1 MB).

Eén grens is tijdens de uitvoering hersteld. Het masterplan schreef een geweigerd kijkstatusevent
naar `play_history`, en die tabel hoort bij PS-9P. PS-4 correct laten zijn ten koste van een tabel
uit een latere fase is precies de drift die hoofdstuk 23.1 verbiedt, dus zo'n event wordt beantwoord
met de actuele toestand en gelogd, en niet bewaard.

Eén meting viel de andere kant op dan verwacht. De `MediaServerClient`-beoordeling uit PS-4 criterium
5 komt uit op 28 van de 84 members die in drie of meer van de vijf implementaties structureel leeg
zijn, tegen een drempel van 21. De klasse is te breed volgens haar eigen criterium; het getal en de
plek staan in hoofdstuk 5.3 zodat de opsplitsingsronde met een lijst kan beginnen.

**PS-4 staat op "opgeleverd, ter goedkeuring" en niet op "gesloten."** Acceptatiecriterium 1 vraagt
een direct-play-bestand dat op desktop, mobiel en TV speelt met werkende seek, en er is deze sessie
geen film gestart vanuit de app. Alles wat hierboven staat is gemeten op de lijn.

## [2026-08-21] De sync-engine reconcilieert op één plek, en de schermen volgen zonder herstart

Op `main`, nog niet gecommit. Fase A blok 2 (A8 tot en met A16), plus de vijf voorwaarden uit de
reviewronde op de v2-cutover. Hiermee is fase A af; fase B begint na het architectuurrapport.

### Fixed
- **De prune verwijderde clouddata van andere toestellen.** De bescherming "staat lokaal, alleen
  niet syncbaar" vergeleek een genamespacete v2-cloudsleutel met een kale basissleutel, dus hij
  matchte onder v2 nooit. Een lijst met uitsluitend local-folder-entries werd daardoor bij elke
  reconcile uit de store gegooid. De vergelijking gaat nu over basissleutels; de test is rood op de
  oude vergelijking.
- **Een uitgaande schrijfactie kon entries van een ander toestel overschrijven.** De merge draaide
  alleen inkomend. Voor de serverlijsten houdt de uitgaande merge nu de entries in de store die van
  een server zijn waar dit toestel niets over kan zeggen, terwijl een bewuste verwijdering op een
  gedeelde server gewoon doorreist. Kan de store niet gelezen worden, dan wordt er niet geschreven.
- **Een geslaagde schrijfactie wiste een quotastop, een transportfout of de legacy-peer-waarschuwing
  uit beeld.** Er was één `state`-veld, dus `success` overschreef alles wat nog waar was.
- **Een remote wijziging kwam pas na een herstart op het scherm.** `HiddenLibrariesProvider` las
  zijn set bij constructie, `HomeLayoutProvider` blokkeerde elke herlaadpoging met
  `if (_isInitialized) return`, en `LibrariesProvider` bakte de volgorde in zijn lijst.
- **Uitloggen bij iCloud tijdens een sessie bereikte de app nooit.**
  `NSUbiquityIdentityDidChangeNotification` werd nergens waargenomen, dus de status bleef gezond
  terwijl elke schrijfactie nergens heen ging.

### Changed
- **Eén `PreferenceReconcileScheduler` bezit alle triggers** (boot, inschakelen, foreground,
  accountwissel, profielwissel, import, reset). Triggers uit dezelfde turn worden één run; een
  trigger tijdens een lopende run levert precies één vervolgrun. Het venster is een microtask, geen
  `Future.delayed`. Een profielwissel wordt opgemerkt aan de schrijfactie op `active_app_profile_id`,
  dus elk pad dat van profiel wisselt is gedekt.
- **`PreferenceSyncStatus` heeft drie assen** (`availability`, `activity`, `health`) plus
  `legacyPeerDetected`. De acht toestanden uit het plan zijn een afgeleide getter, dus niets
  schrijft nog een toestand. Alleen een geslaagde volledige reconcile schoont health op.
- **`PreferenceMergeRegistry`** vervangt de hardgecodeerde `if` op een sleutelprefix. Een familie
  registreert `merge(local, remote)` onder de naam die in de policy staat; de engine leert nooit wat
  de waarden betekenen. `mergeProgressMaps` is daarmee een geregistreerde familie geworden.
- **`PreferenceRefreshBus`** meldt per batch welke afgeleide families verlopen zijn, en de providers
  herladen hun eigen plak. Geen herstart, geen globale rebuild. De ponytail-notitie op `main.dart`
  is daarmee weg.
- **Instellingen toont één statusregel** onder de iCloud-schakelaar, met nieuwe strings in
  `lib/i18n/en.i18n.json`. Nooit een sleutel, waarde of telling met identiteit, en nooit de claim
  dat andere toestellen bij zijn: KVS accepteert een write, het meldt geen aflevering.
- **Native gewijzigd op precies twee punten** van de negen auditpunten: een `deinit` met
  `removeObserver`, en waarneming van `NSUbiquityIdentityDidChange`. De volledige audit staat in
  `docs/qa/icloud-kvs-native-audit.md`, inclusief waarom er géén buffer voor vroege notificaties is
  gebouwd.

### Added
- `test/services/preferences/v2_only_invariant_test.dart` bewaakt dat v2-only een invariant is en
  geen standaardwaarde: geen bestand in `lib/` kiest het formaat, en een volledige levenscyclus over
  een store vol v1-records laat die records ongemoeid.
- `test/services/preferences/local_only_bookkeeping_test.dart` bewaakt dat de bootstrap-marker, de
  install-id, de revisieopslag, de quarantaine en de actieve-profielsleutel het toestel nooit
  verlaten.
- `test/services/preferences/log_safety_test.dart` scant de logregels op het syncpad en eist dat elke
  interpolatie op een veilige lijst staat. Een nieuwe logregel met een waarde erin wordt rood.
- Verder: `reconcile_scheduler_test`, `reconcile_lifecycle_test`, `runtime_refresh_test`,
  `sync_status_model_test`, `merge_strategy_test`, `quota_and_oversize_test` en
  `test/screens/settings/icloud_sync_status_test.dart`. Suite 4068 groen, dezelfde 15 rood als op
  `8fea407`.

Besluiten: [DEC-060](DECISIONS.md#dec-060) (de v2-cutover als bevroren v1) en
[DEC-061](DECISIONS.md#dec-061) (scheduler, statusassen, gerichte invalidatie, merge per familie).

## [2026-08-21] Preference-sync kreeg één pijplijn, en de grens met de legacy prefs-store ligt nu vast

Op `main`, nog niet gecommit. Fase A blok 1 van het vijffasenplan (A0 tot en met A5 en A7, plus de
vier amendementen uit de planreview). Blok 2 (A8 tot en met A16) en de cloudinhoud-migratie (A6)
volgen apart.

### Fixed
- **Een seek tijdens een netwerkstoring verdween.** `onSeek()` gooide de debouncetimer weg zodra de
  foutbackoff liep. Erger dan het lijkt: de periodieke timer draait alleen tijdens afspelen, dus wie
  seekte en daarna pauzeerde liet de oude positie op de server staan tot er toevallig weer gespeeld
  werd. De seek wordt nu uitgesteld in plaats van weggegooid, en het uitstel tikt de backoff zelf af
  zodat een gepauzeerde speler convergeert. Vijf tests erbij; drie ervan zijn rood op de oude code.
- **Een lokale verwijdering bereikte iCloud niet.** `onKeyWritten` gaf alleen een sleutel door, dus
  de consument las de waarde terug, vond `null` bij een remove en stopte. Alleen een volledige
  `pushAll` propageerde nog verwijderingen.
- **Een waarde die over de 100 KB-grens groeide werd uit de cloud verwijderd in plaats van
  overgeslagen.** `pushAll` prunede op afwezigheid uit de push-set, en een te grote waarde belandde
  daar niet in. Oversize-sleutels worden nu expliciet buiten de prune gehouden en leveren een
  zichtbare waarschuwing.
- **Een transportfout verdween.** Het `void`-terugtype dwong de consument tot `unawaited(...)`.

### Changed
- **Het hookcontract is vervangen, niet omwikkeld.** `BaseSharedPreferencesService.onMutation`
  levert een volledige `PreferenceMutation` met operatie en bron en geeft een `Future` terug.
- **Nieuwe laag `lib/services/preferences/`**: `PreferenceSyncCoordinator` (mutatie, policy, scope,
  merge, reconcile, status), `PreferenceTransport` als poort, `ICloudKvsTransport` als enige
  implementatie. `ICloudSyncService` is een dunne facade geworden en draagt geen syncgedrag meer.
- **Syncbaarheid is een expliciete registratie.** De allow-by-default denylist is weg: een
  niet-geregistreerde voorkeur is local-only. Gevolg dat een gebruiker merkt: `volume`,
  downloadmappen, hardware-decoding, HDR, `custom_relay_url` en het laatst gebruikte LAN-adres
  synchroniseren niet meer.
- **Profielidentiteit blijft aan de waarde hangen** via `PreferenceSyncScope`, dat eerlijk is over
  portabiliteit: een Plex Home-UUID is portable, een `local-<uuid>` niet.
- **Scalaire conflicten hebben een regel.** `PreferenceRevision`: deterministische last-writer-wins
  op `(updatedAt, deviceId)` met tombstones, waarbij een `migration` geen gebruikerstijdstempel zet.
- **De ~35 library- en home-callsites lopen rechtstreeks over de pijplijn**, verwijderingen
  inbegrepen. Read-path-migraties dragen `source: migration`.

### Added
- `test/no_raw_preference_write_test.dart`: 81 rauwe prefs-schrijfacties in 20 bestanden, alle 81
  geclassificeerd met een aantal per bestand. Een nieuwe schrijfactie in een onbekend bestand én een
  extra schrijfactie in een bekend bestand zijn allebei aantoonbaar rood gemaakt.
- `test/services/icloud_rolling_upgrade_test.dart`: de uitgebrachte client laat `__`-sleutels met
  rust in zowel de prune-lus als de apply-lus, met een controle die bewijst dat dezelfde payload in
  de gewone namespace wél wordt opgeruimd. Daarom krijgt de v2-namespace een `__`-voorvoegsel en is
  er geen tweefasenuitrol nodig.
- `docs/qa/preference-sync-and-playback-matrix.md`, met de drie openstaande metingen.

### Notes
- **De cloudinhoud is niet aangeraakt.** `PreferenceSyncCoordinator.v2CloudFormatEnabled` staat op
  `false`: de scoped namespace en de envelop bestaan en zijn getest, maar er is geen v2-record
  geschreven en geen v1-record verwijderd. A6 wacht op een eigen checkpoint, omdat v1-cloudsleutels
  geen profielidentiteit meer dragen en dus niet aan het toevallig actieve profiel mogen worden
  toegewezen.
- **De vijf legacy-services vallen bewust buiten de engine.** `flutter.`-sleutels en de benoemde
  historische namen bereiken iCloud niet. `mergeProgressMaps` blijft als legacy inbound
  compatibility, met de verwijderconditie op de methode. Zie DEC-059.
- **Bij het nalopen van de eigen acceptatie kwam er nog een gat uit.** De prune in `reconcile`
  verwijderde een cloudsleutel zodra hij niet meer in de push-set zat, dus het omkeren van de
  denylist zou clouddata van andere toestellen wissen, en een vergeten registratie zou dataverlies
  zijn in plaats van een gemiste sync. De prune deletet nu alleen wat lokaal echt weg is. In
  dezelfde controle bleken 26 gedeclareerde voorkeuren niet geregistreerd (`app_locale`,
  `library_density`, `buffer_size`, `default_playback_speed`, de mpv-configuratie en meer); die zijn
  alsnog geclassificeerd, en een guard scant voortaan de declaraties.
- Meting: volledige suite 3909 groen / 15 rood, byte-identiek aan de 15 op `8fea407`.
  `flutter analyze` zonder fouten of waarschuwingen, `scripts/ci_checks.sh` groen op SDK 3.44.0.

## [2026-08-21] De hervatpositie kwam uit twee plekken die elkaar tegenspraken

Op `main`, nog niet gecommit. Fase C van het vijffasenplan voor voorkeurensynchronisatie en
kijkvoortgang; A, B, D en E volgen.

### Fixed
- **Een gepauzeerde speler zette de positie van een spelende speler terug.** De melding: *Mutiny*
  stond open op de MacBook (gepauzeerd, 1:03 resterend) en op de Apple TV (actief, 0:57
  resterend), en de MacBook won. De oorzaak stond in `playback_progress_tracker.dart`: de
  periodieke timer stuurde elke zesde tik een `paused`-rapport "om de serversessie in leven te
  houden", met steeds dezelfde positie. Die heartbeat is weg. Een rapport dat zowel de staat als
  de positie van het vorige rapport herhaalt gaat nu niet meer de deur uit.
- **Een seek bereikte de server pas bij de volgende tik.** Wie sprong en binnen tien seconden
  afsloot, liet de positie van vóór de sprong staan. `PlaybackProgressTracker.onSeek()` rapporteert
  na een trailing debounce van 500 ms, herstart daarbij de periodieke timer en respecteert een
  lopende foutbackoff. De 30 seconden-drempel op `_notifyProgressIfNeeded` slikt de sprong niet
  meer op.
- **Een gedownload bestand hervatte op de lokale positie, ook online.** `_resolveOpenResumePosition`
  las bij offline afspelen eerst de lokaal bijgehouden voortgang en gaf die terug zodra hij groter
  dan nul was, ongeacht wat de server wist. Een tweede toestel dat verder had gekeken verloor het
  daarmee altijd.
- **De verse ophaalactie bij het starten sloeg juist het gevaarlijke geval over.**
  `navigateToVideoPlayer` haalde het item alleen opnieuw op als het helemaal geen `viewOffsetMs`
  droeg. Een scherm met een verouderde offset sloeg de ophaalactie dus over en hervatte op die
  verouderde waarde. `shouldRefetchForFreshResume()` haalt online elke film en aflevering vers op.

### Added
- **`lib/services/playback_resume_resolver.dart`**: de enige plek die bepaalt waar een open begint.
  Vijf lagen op intentie, herkomst en tijd, nooit op "welke positie is groter". Een lokale
  handeling wint alleen van een vers opgehaalde serverwaarde als hij aantoonbaar nieuwer is én
  als bewuste gebruikershandeling is vastgelegd; tegen een verouderde cachewaarde volstaat een
  nieuwere tijdstempel. 19 tests.
- **`lib/services/playback_write_authority.dart`**: `ObservedPlaybackAuthority`, een lokale
  waarneming van wie mag schrijven. Uitdrukkelijk geen lease: een vertraagd socketevent, een
  Plex-notificatie zonder bruikbare sessie-informatie of twee spelers die gelijk starten laten
  twee toestellen tegelijk denken dat ze mogen schrijven. `PlaybackReportSession` weigert bij een
  ingetrokken autoriteit alle drie de signalen, `stopped` incluis, want juist dat late stopbericht
  draagt de oude positie. `retakeAfterRefresh` legt de volgorde vast: eerst de serverstaat lezen,
  dan pas terugnemen. Wat de autoriteit intrekt komt in fase D. 13 tests.
- **`lib/services/playback_lifecycle_report_decision.dart`**: wat de achtergrond-, detach- en
  disposepaden schrijven. Ingetrokken autoriteit schrijft niets; een positie die niet bewoog heeft
  niets toe te voegen; een speler die nog speelde schrijft één keer af, en die schrijfactie kan
  niets terugzetten omdat hij een al verstuurde positie herhaalt. 12 tests.
- **`OfflineWatchSyncService.getLocalResumeProgress()`** geeft dezelfde offset als
  `getLocalViewOffset`, met de tijdstempel van de actie erbij. Zonder die tijdstempel bestaat er
  maar één regel, "lokaal wint altijd", en dat was de bug.

### Changed
- **`VideoPlayerScreen` krijgt `resumeProgressIsFresh`.** Alleen de startroute kan zeggen dat de
  offset deze keer bij de backend is opgehaald; de herlaadroutes dragen een eerder opgehaald
  moment.
- **`WatchStateResolver.latestAction()`** staat los van `fromActions()`, omdat de resolver de
  tijdstempel van de winnende actie nodig heeft en niet alleen de staat die eruit volgt.

### Notes
- **Het plan schreef dat de verse ophaalactie langs de cache moest.** Dat klopt niet:
  `fetchWithCacheFallback` (`lib/media/media_server_client.dart:704-732`) gaat network-first en
  raakt de cache alleen in offlinemodus of nadat het verzoek faalde. `fetchItem` levert online dus
  al verse data. Het echte gat zat in de `viewOffsetMs == null`-voorwaarde eromheen.
- **Rood aangetoond op de oude code.** Met de heartbeat teruggezet falen beide
  heartbeat-tests (`Expected: empty`); met `onSeek` leeggemaakt falen alle vijf de seektests.
  Daarna 45 van de 45 groen.
- **Er komt geen permanente DEC voor een leasemodel.** Wat landt is een tijdelijke strategie op
  basis van waarneming. Een echt toegekende lease wacht op PS-4 in de serverrepo.
- 89 gerichte tests groen, `flutter analyze` zonder fouten of waarschuwingen, `scripts/ci_checks.sh`
  groen op de gepinde SDK 3.44.0. De volledige suite geeft 3826 groen en 15 rood; diezelfde 15
  falen op een schone worktree van `8fea407`, in `logs_screen`, `watchlist`, `sync_rules` en
  `media_detail`, geen daarvan raakt afspelen.
- Niet gedaan: verificatie op echte hardware. Twee Apple-toestellen die hetzelfde item openen is de
  enige manier om te zien dat de terugzetter echt weg is.

## [2026-08-20] Hero-artwork vroeg de containerratio op, niet die van de bron

Op `main`, één commit: `40d9608`.

### Fixed
- **De home-hero croppte vierkante artwork op een smalle telefoon horizontaal weg.** `billboardArt()` koos bij een smalle hero-box terecht de vierkante `backgroundSquarePath` in plaats van een 16:9-backdrop, maar `discover_screen.dart` vroeg de afbeelding nog steeds op met de volle 16:9-hoogte van de container. Plex' server-side crop (`minSize=1&upscale=1`) vulde die box vanuit het midden en croppte zo'n 30% van de breedte al weg vóórdat Flutter iets tekende. `homeHeroArtGeometry()` (`lib/utils/home_hero_layout.dart`) ontkoppelt de framehoogte van `heroHeight` en laat de aanvraag altijd de ratio van de gekozen bron volgen, zodat de server-side crop een no-op wordt. Zie [DEC-057](DECISIONS.md#dec-057).

### Added
- **`BillboardArtKind`** (`lib/media/media_item.dart`) vervangt de bool `isBackdrop` op `BillboardArt`: `widescreen`, `square` of `fallback`, met `canRenderSharp`/`shouldBlur` als afgeleide.
- **`HomeHeroArtwork`** (`lib/widgets/home_hero_artwork.dart`, nieuw): de scherpe artworklaag van de hero geëxtraheerd uit `_buildHeroItemContent`, zodat de geometrie los van het hele scherm te toetsen is.
- **`homeHeroLogoConstraints()`** maakt het vaste 400×120-herologo responsive op telefoonbreedtes.

### Notes
- Een onafhankelijke codereview (`/code-review`) op de diff ving een echte bug in de nieuwe widget: de fade-gradient onder een korter frame stond op de onderkant van de hele hero-Stack in plaats van op de onderkant van het frame zelf. Gefixt vóór de commit, met een regressietest die de fade-rect tegen de frame-rect toetst.
- Visuele verificatie op een echt smal scherm (simulator- of TestFlight-screenshot) is nog niet gedaan.
