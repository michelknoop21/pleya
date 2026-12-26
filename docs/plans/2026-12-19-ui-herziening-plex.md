# UI-herziening iOS en tvOS, met Plex ernaast

Aangemaakt op 19 december 2026. **Status: voorstel.** Niets in dit document is goedgekeurd tot
Michel per scherm kiest. Roadmap: A-05, A-06, A-07, A-08, A-09, A-10, A-11, A-13, A-17, A-24 en
A-25, alleen het ontwerpdeel; de afwijking staat in [ROADMAP.md](../ROADMAP.md) onder Current
direction (19 december 2026).

De mocks, hun bron en het manifest staan in
[assets/ui-herziening-2026-12](../assets/ui-herziening-2026-12/README.md).

## Opdracht en keuzes

Michel vroeg om een plan voor de schermen van de iOS- en tvOS-app die niet goed genoeg werken,
niet intuïtief zijn, niet bij de app passen of beter kunnen, met het nieuwste Plex-ontwerp ernaast
en een mock per scherm. Zijn keuzes van 19 december 2026:

- **Scope:** een shortlist van de zwakste schermen, ongeveer tien per platform.
- **Vrijheid:** goedgekeurde northstars mogen herzien worden. Elk punt dat een gebouwd scherm
  of een uitdrukkelijk besluit verandert staat hieronder als expliciete keuze. Kleur, font en merk van Pleya blijven.
- **Navigatie:** de schermen staan in de huidige navigatie; per platform is er één alternatief.
- **Vorm:** HTML-bron in de repo, PNG's en een galerijpagina.

Dit levert ontwerp op, geen appcode. Bouwen volgt per scherm, na keuze, binnen het pakket dat in
de tabel staat en via de UI-ontwerpronde uit [ui-and-tv.md](../agents/ui-and-tv.md).

## Waar de vergelijking op rust

**Plex op iOS.** Een schermopname van Michel van 19 december 2026 (Home, detail van een aflevering
en een film, persoon, bibliotheek, filters, gebruikersmenu, instellingen). De beelden staan in de
galerij en niet in de repo.

**Plex op tvOS.** Alleen tekstbronnen: de releasenotes en forumdraden van Plex en techpers uit 2025
en 2026. Plex verving in 2025 het zijmenu door een bovenbalk en zette het zijmenu in augustus 2026
terug na een jaar klachten. Er is geen beeld van bekeken. Een opname van Plex op de Apple TV maakt
dit deel scherper.

**Pleya nu.** Uit de code, de registers en de bestaande northstars op `main` (`9f559e9`). Er is in
deze ronde geen simulator of Apple TV gebruikt, dus "wat er nu is" is niet met een vers screenshot
gecontroleerd. Een bevinding uit een audit is alleen als "nu" opgenomen nadat de status in het
register is nagelopen; waar een punt sindsdien is gebouwd, staat dat erbij.

## Wat Plex goed doet en wat niet

Overnemen waard:

1. **Eén brede knop die zegt wat er gebeurt.** "Hervatten · Nog 17 m" met een ronde herstartknop
   ernaast. Pleya toont de resttijd nu niet op de knop.
2. **Korte actielabels.** Vijf cirkels met één of twee woorden. Bij Pleya worden de labels op een
   SE en een Pro Max afgekapt ([viewport-audit](../ui-viewport-density-audit.md)).
3. **Sporen als aantikbare regels** op de detailpagina (Video, Audio, Ondertitels), zonder eerst de
   speler te starten. Pleya heeft dit op iPhone al sinds DEC-140; op tvOS ontbreekt de regel.
4. **Een persoonspagina met inhoud:** foto, bio, wat er in jouw bibliotheek staat, filmografie per
   rol met een markering.
5. **De bron als ondertitel van een rij** ("Onlangs toegevoegde films", daaronder de servernaam).
6. **Kleur uit het artwork** als achtergrond van de detailpagina. Ook dit heeft Pleya op iPhone al
   (de waas uit de poster van DEC-140); het is een bevestiging, geen wijziging.

Niet overnemen:

1. **Geen hero en geen samengevoegde bibliotheek.** Plex toont alles per bibliotheek. Pleya voegt
   bronnen samen (unified-first) en dat is het onderscheid; Series en Films als eigen bestemming
   blijven.
2. **Instellingen als kale lijst.** Pleya's Studio-vorm (A-24) is rijker en blijft.
3. **Eén ontwerp voor telefoon en televisie.** Dat is de grootste klacht over Plex. De tvOS-mocks
   zijn voor de afstandsbediening getekend en niet afgeleid van de telefoon.
4. **Back die naar het menu gaat en dan naar een afsluitprompt.** In de zijmenuvariant hieronder
   moet Menu voorspelbaar blijven; dat is de reden dat die variant hardwarebewijs vraagt.

## iOS

Elke regel noemt het scherm, wat er nu is, wat Plex doet, het voorstel en wat het raakt. De mock
staat in `docs/assets/ui-herziening-2026-12/ios/`.

### I1 Home (`I1-home.png`) · A-06

- **Nu:** `lib/screens/home/mobile_home_screen.dart`. De kop draagt lockup, Nu aan het kijken,
  Samen kijken, Afstandsbediening, zoeken en avatar; de audit noemt dat een goedgekeurde afwijking
  "tot de rootnavigatie migreert". Onder de kop een chipbalk Series/Films die de tabs herhaalt. De
  hero-indicator (IOS-HOME-AB) staat open.
- **Plex:** logo, zoeken, cast, kijklijst, avatar. Geen hero. Rijen met de bron als ondertitel.
- **Voorstel:** de kop houdt lockup, zoeken en avatar. De drie extra acties verdwijnen uit de kop;
  wat er nu speelt verschijnt als één regel onder de kop, alleen als er iets speelt. De chipbalk
  vervalt. De hero blijft maar wordt lager (226 punten), zodat Verder kijken zonder scrollen in
  beeld staat. Verder kijken gebruikt liggende kaarten met de resttijd; elke rij noemt zijn bron.
- **Raakt:** de Home-comps en paragraaf 9a en 10 van
  [ios-unified-2026-audit.md](../ios-unified-2026-audit.md), DEC-110 (indicator). Unified: de
  bronregel is "Uit al je bronnen" voor een samengevoegde rij en de servernaam voor een rij van één
  bron; geldt voor Plex, Jellyfin, Emby, lokaal en Pleya Server gelijk.

### I2 Filmdetail (`I2-filmdetail.png`) · A-05

- **Nu:** `lib/screens/media_detail/mobile_detail_view.dart` en `mobile/`, gebouwd naar DEC-140:
  staande poster met een waas uit de poster, hoofdknop met een aparte actie "vanaf begin", zes
  acties (Kijklijst, Trailer, Beoordeel, Bekeken, Downloaden, Meer) en een techniektabel waarin
  audio en ondertitels al aantikbaar zijn. De viewport-audit meldt afgekapte actielabels.
- **Plex:** zie de zes punten hierboven; dit scherm is waar Plex het sterkst is.
- **Voorstel:** de opbouw van DEC-140 blijft. Wat verandert: de hoofdknop noemt de resttijd
  ("Hervatten · nog 1 u 41 min"), de actierij gaat van zes naar vijf met één woord per cirkel
  (Kijklijst, Trailer, Gezien, Download, Meer) en Beoordeel verhuist naar Meer, en Bron komt als
  aantikbare regel boven Audio en Ondertitels. Onder de cast komen collectie en "Meer met".
- **Raakt:** DEC-140 en de mockups D-01 tot en met D-03b in `docs/assets/ios-unified/detail-2026/`
  (de actierij van zes, de plek van Beoordeel en de labels). Unified: de regel Bron toont het aantal bronnen en opent de
  bestaande bronkeuze; audio en ondertitels tonen wat de gekozen bron levert. Download verschijnt
  alleen als de gekozen bron het kan.

### I3 Serie- en afleveringdetail (`I3-seriedetail.png`) · A-05

- **Nu:** `mobile/detail_seasons_rail.dart`, gebouwd naar DEC-140: een seizoensrij die naar een
  eigen seizoenspagina gaat. DEC-140 haalde de inline afleveringenlijst met seizoenpil bewust weg.
- **Plex:** de aflevering is de pagina, met de afleveringtitel als kiezer onder het logo.
- **Voorstel:** dezelfde opbouw als I2. Onder het logo de regel "S2 · A3 Laag tij" die de
  seizoen- en afleveringkiezer opent. Daaronder seizoenspillen en een afleveringenlijst met still,
  duur, één regel beschrijving en gezien of voortgang.
- **Raakt:** DEC-140 op een punt dat Michel op 28 september expliciet koos: dit voorstel brengt
  de afleveringen terug op de seriepagina en laat de eigen seizoenspagina vervallen. Ook de comp
  `serie-detail-comp.png`. Unified: seizoenen en afleveringen komen
  uit de samengevoegde serie; een aflevering die maar op één bron staat toont die bron.

### I4 Persoon (`I4-persoon.png`) · A-08

- **Nu:** `lib/screens/actor_media_screen.dart`, een raster zonder kop.
- **Plex:** grote foto, rollen, bio, "in mediabibliotheken", filmografie per rol met "Op Plex".
- **Voorstel:** foto, naam, rollen, korte bio, de rij "In jouw bibliotheek" en een filmografie met
  rolpillen en het label "Op Pleya" bij titels die je hebt.
- **Raakt:** geen iOS-northstar (de 21-set heeft geen persoonspagina). Unified: bio en filmografie
  bestaan alleen als een bron ze levert. Pleya Server stuurt vandaag geen persoonsbeeld mee (open
  beslispunt C-05 van 11 november); zonder beeld blijft het initialen, dat is geen leeg scherm.

### I5 Contextmenu (`I5-contextmenu.png`) · A-08

- **Nu:** `lib/widgets/mobile/mobile_unified_context_menu.dart`. Het register meldt dat de
  posterkop, de metaregel en vier van de zeven rijen ontbreken (northstar 09).
- **Plex:** lang indrukken opent een menu; "Meer" op detail opent een sheet met dezelfde acties.
- **Voorstel:** de volledige sheet uit northstar 09, met kop en de rijen Afspelen, Details, Aan
  kijklijst, Markeer als gezien, Downloaden, Bron wijzigen, en apart Uit Verder kijken halen.
- **Raakt:** niets nieuws; dit maakt northstar 09 af. Unified: een schrijfactie noemt zijn doel
  (Pleya zelf, het profiel of één bronkopie) en een mislukte markering mag niet stil verdwijnen
  (P1 in [functionele-audit-2026-09-openstaand.md](../functionele-audit-2026-09-openstaand.md)).

### I6 Mijn Pleya (`I6a-mijn-pleya.png`, `I6b-gebruikersmenu.png`) · A-08

- **Nu:** `lib/screens/my_pleya_screen.dart`: kijklijst, "Jouw content", Big P, en een groep met
  Servers, Activiteit, Samen kijken, Instellingen, Over, Afmelden.
- **Plex:** geen tab; alles van jou zit in een zijmenu achter de avatar.
- **Voorstel a:** de tab blijft. Kijklijst bovenaan, vier grote kaarten voor Downloads, Aanvragen,
  Collecties en Afspeellijsten, Big P als smalle kaart, beheer in één compacte groep.
- **Voorstel b:** dezelfde inhoud als zijmenu, hoort bij navigatievariant B.
- **Raakt:** de A-24b-set `02-Mijn-Pleya` (Editorial). Unified: de serverregel toont het aantal
  verbonden bronnen en een waarschuwing als er één wegvalt.

### I7 Kijklijst en Downloads (`I7a-kijklijst.png`, `I7b-downloads.png`) · A-08

- **Nu:** `lib/screens/watchlist_screen.dart` is een plat raster; `downloads/downloads_screen.dart`
  staat op OPEN (northstar 11 en 12).
- **Plex:** kijklijst als eigen knop in de kop; downloads als instellingenpagina met opslaglimiet.
- **Voorstel:** kijklijst als lijst met een statusregel die iets zegt ("Nieuw seizoen sinds 12
  dec", "Nog 1 u 41 min", "Aangevraagd"). Downloads met een opslagbalk, wat bezig is, wat klaar is
  en de regels voor automatisch downloaden.
- **Raakt:** northstar 11 en 12. Unified: de kijklijst is van het profiel en niet van één server;
  een titel die nog nergens staat toont dat. Downloads noemen de bron van het bestand.

### I8 Speler (`I8a-speler.png`, `I8b-speler-sporen.png`) · A-10

- **Nu:** `lib/widgets/video_controls/mobile_video_controls.dart`. Michel koos op 8 november
  mockup A (Filmbeeld); die is gebouwd en op 13 november op density nagelopen
  (PLAYER-FILMBEELD-1108, DENS1-SPELER-1113). Sporen, beeld, hoofdstukken en kwaliteit zijn losse
  sheets. Northstar 20 staat in het iOS-register nog open.
- **Plex:** op de opname niet te zien.
- **Voorstel:** mockup A blijft zoals hij gebouwd is. De enige wijziging is één sheet met drie
  tabs (Ondertitels, Audio, Kwaliteit) in plaats van drie losse sheets. `I8a-speler.png` toont de
  speler ter context, geen nieuw ontwerp.
- **Raakt:** northstar 20 en de roadmapafwijking A-11 van 8 november. Unified: de kwaliteitstab
  toont alleen wat de gekozen bron kan (transcoderen bij Plex en Jellyfin, direct bij lokaal).

### I9 Live TV (`I9-live-tv.png`) · A-10

- **Nu:** `lib/screens/livetv/live_tv_screen.dart` met tabs; northstar 10 staat open.
- **Plex:** op de opname niet te zien.
- **Voorstel:** opent op Nu op TV: één uitgelichte uitzending en je favoriete zenders met wat er
  nu loopt en wat erna komt. Gids, Opnames en Regels als pillen.
- **Raakt:** northstar 10. Unified: Live TV bestaat alleen voor een profiel met een tuner-bron;
  opnemen alleen waar de bron DVR heeft.

### I10 Profiel kiezen en inloggen (`I10a-profielen.png`, `I10b-inloggen.png`) · A-09

- **Nu:** `lib/screens/profile/profile_switch_screen.dart` en `lib/screens/auth_screen.dart`.
  Northstar 16 en 17 staan open; A-09 is P0 en vraagt herijking.
- **Plex:** "Van profiel wisselen" in het gebruikersmenu.
- **Voorstel:** "Wie kijkt er?" met de PIN-invoer op hetzelfde scherm. Inloggen als vier duidelijke
  keuzes met één regel uitleg en een zichtbare herstelstaat als een server niet gevonden wordt.
- **Raakt:** northstar 16 en 17. Dit is authenticatie: bouwen vraagt de eigen adversarial review
  uit AGENTS.md. Unified: elke koppeling heeft zijn eigen inlogvorm; de mock verzint er geen bij.

### I11 iPad, shell en Home (`I11-ipad-home.png`) · A-17

- **Nu:** `lib/screens/discover_screen.dart` met `home/ipad_home_hero.dart` en de klassieke
  tabbalk. DEC-103 liet de iPad zijn bestaande presentatie houden; DEC-193 (31 oktober) gaf de
  iPad-Home liggend al de tvOS-billboard en staand de iPhone-kaart. De shell is niet ontworpen.
- **Plex:** niet bekeken op iPad.
- **Voorstel:** een smalle zijbalk met bestemmingen en bibliotheken, en Home in landschap met een
  brede hero. Eén beeld als startpunt voor het iPad-ontwerp, geen volledige set.
- **Raakt:** DEC-103 (de shell) en DEC-193 (de hero liggend; de mock tekent een brede hero in
  dezelfde geest, geen vervanging). Unified: de bibliothekenlijst in de zijbalk noemt de bron per bibliotheek.

### IN Navigatievariant iPhone (`IN-navigatie.png`) · A-06

- **A, zoals nu:** vijf tabs (Home, Series, Films, Live TV, Mijn Pleya), zoeken in de kop.
- **B:** een capsule met drie tabs (Home, Bibliotheek, Zoeken), Series, Films en Live TV als keuze
  boven Home, kijklijst in de kop en de rest achter de avatar (I6b).
- **Advies:** A houden. B geeft meer beeld en grotere doelen, maar haalt Series en Films als eigen
  bestemming weg (DEC-104) en dat is precies waar Pleya het beter doet dan Plex. De winst van B is
  te halen binnen A door de kop op te ruimen (I1) en Mijn Pleya te herschikken (I6a).

## tvOS

De mocks staan in `docs/assets/ui-herziening-2026-12/tvos/`. Elk beeld toont precies één
gefocust element. Een mock bewijst geen focusgedrag: bouwen vraagt Pleya Verify en een run op een
Apple TV.

### T1 Home (`T1-home.png`) · A-06

- **Nu:** `lib/widgets/tv/tv_content_feed.dart`. De Netflix-audit van 23 september noemt de
  rijlabels niet van elkaar te onderscheiden (P2); TVUX-10 (P1) mist feedback na Select op Verder
  kijken.
- **Plex:** rijen tonen de bovenkant van de volgende rij; Verder kijken is per bibliotheek gesplitst.
- **Voorstel:** een rijkop met de bron en het aantal, en rechts "Alles bekijken". De volgende rij
  staat zichtbaar onder de gefocuste. Na Select verschijnt op de kaart direct een witte pil
  "Hervatten" met een draaiende ring tot de speler er staat. Verder kijken blijft één rij uit alle
  bronnen.
- **Raakt:** mockup 30 (de rijkop krijgt bron en aantal). Het kaartbijschrift van DEC-095 punt 5
  en de maten van DEC-087 blijven. De startpil is TVUX-10 en hoort bij het uitgestelde pakket
  A-11/A-12: alleen na Michels akkoord om daaruit te bouwen. Focusroute: ongewijzigd; de startpil is geen focusstop.

### T2 Detail (`T2-detail.png`) · A-25

- **Nu:** `lib/screens/media_detail/tv/tv_detail_screen.dart`. TVUX-22: te veel acties in de balk.
  TVUX-21 (P1): geen bezig-staat op Afspelen. De sporensectie is weggelaten.
- **Plex:** seizoensnavigatie boven de afleveringen; audio en ondertitels in "meer acties".
- **Voorstel:** één primaire knop met de resttijd, daarnaast herstart, Kijklijst en Meer. Onder de
  knoppen één regel met beeld, audio, ondertitels en bron. Seizoenen als pillen boven de
  afleveringen, die al onder de vouw zichtbaar zijn.
- **Raakt:** detailset 37 en de northstars van 30 oktober (A-25). De bezig-staat op de knop is
  TVUX-21 en hoort bij het uitgestelde pakket A-11/A-12. Focusroute: rust op de primaire
  knop, DOWN naar de seizoenspillen, DOWN naar de afleveringen.

### T3 Persoon en collectie (`T3a-persoon.png`, `T3b-collectie.png`) · A-08

- **Nu:** `lib/screens/tv/tv_person_screen.dart` en `tv_collection_screen.dart`. MOC-24 en MOC-25
  lieten bio, de splitsing Films/Series, sorteerchips en "Vanaf het begin" buiten scope.
- **Voorstel:** persoon met portret, bio, pillen Alles/Films/Series en een tweede rij voor werk dat
  niet in de bibliotheek staat. Collectie met "Verder met deel 4", "Vanaf het begin", "Willekeurig"
  en een volgordekeuze.
- **Raakt:** mockup 24 en 25. Unified: zie I4 voor personen; een collectie over meerdere bronnen
  toont per deel de bron alleen als die afwijkt.

### T4 Mijn Pleya (`T4-mijn-pleya.png`) · A-08, A-24

- **Nu:** `lib/screens/tv/tv_my_pleya_screen.dart`, gebouwd naar DEC-167 (26 oktober): Big P-kaart
  links, de kijklijst als posterpaneel rechts en één rij "Snel naar". Servers, logboeken en Over
  staan al onder Instellingen; daarmee is TVUX-31 van 8 oktober al beantwoord.
- **Voorstel:** een verfijning van v4, geen nieuwe richting: verder kijken krijgt een eigen paneel
  naast de kijklijst en Big P wordt een smalle kaart in plaats van de linkerkolom.
- **Raakt:** de A-24c-set `02-Mijn-Pleya-v4` en punt 1 van DEC-167 (de plek van Big P en het
  extra paneel).

### T5 Instellingen, diepe pagina (`T5-instellingen-subpagina.png`) · A-24

- **Nu:** diepe pagina's gebruiken de gedeelde instellingenpagina in plaats van de TV-vorm
  (Netflix-audit P1). DENS1 (te groot op een 77-inch televisie) is in code en simulator gesloten;
  de hardwarecontrole staat open.
- **Voorstel:** één TV-vorm voor elke diepte: broodkruimel, dichte rijen links, rechts een
  voorbeeld dat laat zien wat de gefocuste instelling doet.
- **Raakt:** de A-24b-set `01-Instellingen`; de inklapbare balk van DEC-166 blijft.

### T6 Servers (`T6-servers.png`) · A-07

- **Nu:** `lib/screens/tv/sections/tv_servers_page.dart`. TVUX-56 (Select op een infotegel startte
  ontkoppelen) is gebouwd en getest: Select opent nu een statusdialoog met Sluiten eerst en
  ontkoppelen als secundaire actie. De hardwarecontrole staat open.
- **Voorstel:** de volgende stap na die correctie: geen dialoog meer, maar links de servers met
  status en rechts de details van de gefocuste server. Acties in
  de volgorde Opnieuw verbinden, Bibliotheken kiezen, en apart onderaan Ontkoppelen, met
  bevestiging.
- **Raakt:** mockup 27 en punt 5 van DEC-167, dat de statusdialoog met Sluiten als standaardfocus
  voorschrijft (zie keuze 14). Dit raakt koppelingen en dus gegevens van bestaande verbindingen: bouwen
  vraagt de eigen adversarial review uit AGENTS.md.

### T7 Speler (`T7a-speler.png`, `T7b-speler-paneel.png`) · A-11

- **Nu:** de TV gebruikt `desktop_video_controls.dart` en `tv_info_panel.dart`. Sinds Filmbeeld
  (PLAYER-FILMBEELD-1108, 8 november) toont de OSD titel, duur en een kwaliteitsregel. Van de
  afwijkingen uit MOC-18 resteren de knoppen zonder tekst en de hoofdstuktitel; de eindtijd staat
  al in de transportrij.
- **Plex:** grotere zoekbalk, klok in de speler, knoppen voor intro en aftiteling.
- **Voorstel:** bouwt voort op het concept in `docs/assets/tvos-player-20261110/`. Klok en eindtijd
  rechtsboven, hoofdstuk en kwaliteitsregel boven de tijdlijn, knoppen met tekst. Het paneel houdt
  één ingang met tabs Ondertitels, Audio, Beeld en Info.
- **Raakt:** mockup 18 en 33, en de afwijking A-11 van 8 november (Filmbeeld). PLR6 (Menu sluit het
  paneel niet op hardware) blijft een open hardwareregel en wordt hier niet opgelost.

### T8 Live TV (`T8-live-tv.png`) · A-10

- **Nu:** `lib/screens/livetv/live_tv_screen.dart`. LIVE7: "Regels" staat als kop in Opnames,
  mockup 17 tekent het als vierde pil.
- **Voorstel:** vier pillen, een detailband voor het gefocuste programma en daaronder de gids.
- **Raakt:** mockup 17.

### T9 Profielen en offline (`T9a-profielen.png`, `T9b-offline.png`) · A-09

- **Nu:** `lib/screens/profile/profile_switch_screen.dart` opent op TV sinds TV9 de poort van
  mockup 21 (PROF1 is in code en simulator gesloten, hardware open). De offline-Home wijkt af van mockup 23: focus start op de Home-pil en de serverlijst staat onder
  de knoppen.
- **Voorstel:** de profielpoort blijft die van mockup 21; de mock toont alleen de PIN-staat
  erbij. Offline met "Opnieuw verbinden" als eerste
  focus, de servers met reden rechts en wat zonder verbinding kan eronder.
- **Raakt:** mockup 21 en 23. Profielwissel met PIN is authenticatie (zie I10).

### T10 Zoeken (`T10-zoeken.png`) · A-13

- **Nu:** `lib/screens/tv/tv_search_view.dart`. TVUX-19 en 20 zijn voorstellen.
- **Plex:** native tvOS-zoeken en recente zoekopdrachten.
- **Voorstel:** recent gezocht links, resultaten per type met aantallen rechts, en bij een titel op
  meer dan één bron "2 bronnen".
- **Raakt:** mockup 36.

### T11 Bibliothekenbeheer (`T11-bibliotheken.png`) · A-06

- **Nu:** `lib/screens/tv/sections/tv_libraries_screen.dart`, op 1 november herbouwd naar Cinema A
  (LIB-CINEMA1, keuze Michel), na de Netflix-audit van 23 september die grote kaarten met veel
  ongebruikte breedte noemde. Open uit die ronde: de kolomkop `items` ontbreekt
  ([qa/2026-11-01-tvos-cinema-libraries.md](../qa/2026-11-01-tvos-cinema-libraries.md)).
- **Voorstel:** per server een dichte tabel met kolomkoppen en schakelaars voor Op Home en
  Zichtbaar.
- **Raakt:** mockup 26 en de goedgekeurde Cinema A van LIB-CINEMA1 (roadmap A-06 / LIB7). Dit is
  een alternatief voor een ontwerp van zes weken oud; zie keuze 13.

### TN Navigatievariant tvOS (`TN-navigatie.png`) · A-11

- **A, zoals nu:** de bovenbalk van DEC-167 en DEC-194. Op Instellingen, Aanvragen, detail en de
  volledige catalogus schuift hij weg in de pagina (DEC-166, DEC-199, DEC-115, A-06c); elders
  blijft hij staan.
- **B:** een inklapbaar zijmenu dat met Menu of links opent.
- **Telling op papier** vanaf de derde rij op Home, tot de bestemming in beeld staat: Films 3
  drukken in A en 4 in B, Instellingen 6 en 7 (met Live TV in de balk), profiel wisselen 5 en 4.
  Menu zet in A de focus vanaf de pagina in één druk in de balk (`tvBackStep` in
  `lib/screens/main_screen.dart`) en de pagina wisselt al bij focus (DEC-194). Profiel wisselen
  kost in A een druk meer omdat de avatar eerst het accountmenu opent (DEC-167 punt 4). Geteld uit
  de code, niet gemeten op een Apple TV. Het verschil is per taak één druk, de ene keer voor A en
  de andere keer voor B.
- **Advies:** A houden. Plex ging terug naar het zijmenu omdat hun bovenbalk meer drukken kostte;
  dat nadeel heeft Pleya niet. B wint alleen een vaste plek voor het menu en kost de volle breedte
  voor het beeld, een nieuw besluit over DEC-167 en DEC-194 en een nieuwe betekenis voor Menu, op
  de Apple TV het gebied met de meeste hardwarebevindingen
  ([tvos-remote-input-authority.md](../tvos-remote-input-authority.md)).

## Keuzes voor Michel

Elk punt hieronder vervangt of wijzigt iets dat al is goedgekeurd.

De uitkomst per keuze (besloten op 21 december 2026, gedelegeerd door Michel) staat in de
[README van de galerij](../assets/ui-herziening-2026-12/README.md#keuzes-en-uitkomst).

| # | Keuze | Vervangt of wijzigt |
|---|---|---|
| 1 | iPhone-Home zonder chipbalk en met een kop van drie elementen (I1) | Home-comps, audit §9a |
| 2 | Lagere hero op iPhone-Home (I1) | Home-comps |
| 3 | Vijf acties met korte labels, Beoordeel onder Meer, resttijd op de knop (I2) | DEC-140, D-01 tot D-03b |
| 4 | Afleveringen terug op de seriepagina in plaats van een seizoenspagina (I3) | DEC-140 (keuze van 28 september) |
| 5 | Eén sheet voor sporen en kwaliteit in de speler (I8) | northstar 20 |
| 6 | Mijn Pleya herschikt, of als zijmenu (I6a tegen I6b) | A-24b `02-Mijn-Pleya` |
| 7 | Navigatie iPhone: A of B (IN) | DEC-104 bij keuze B |
| 8 | iPad met zijbalk (I11) | DEC-103, DEC-193 |
| 9 | Bron en aantal in de rijkop en een startpil op tvOS-Home (T1) | mockup 30; startpil is TVUX-10 (uitgesteld pakket) |
| 10 | Vier knoppen op tvOS-detail, rest in Meer (T2) | detailset 37 |
| 11 | Mijn Pleya op tvOS: eigen paneel verder kijken, Big P smal (T4) | A-24c v4, DEC-167 punt 1 |
| 12 | Navigatie tvOS: A of B (TN) | DEC-167, DEC-194 bij keuze B |
| 13 | Bibliothekenbeheer op tvOS als dichte tabel (T11) | Cinema A, LIB-CINEMA1 |
| 14 | Servers op tvOS als twee kolommen zonder statusdialoog (T6) | DEC-167 punt 5, de dialoog van TVUX-56 |

De tabel noemt wat een gebouwd scherm of een uitdrukkelijk besluit zou veranderen. Voorstellen die
een nog open northstar of mockup uitwerken (I7, I9, I10, T3, T7, T8, T9, T10) staan niet in de
tabel; wat ze raken staat per scherm onder "Raakt".

## Volgorde, op gebruikersimpact

1. **T2 Detail** (vier knoppen en de sporenregel): kleine wijziging, direct merkbaar. De
   startfeedback van T1 en T2 (TVUX-10 en 21) valt onder punt 4.
2. **I2 en I3 detail** en **I5 contextmenu**: het meest gebruikte scherm van de telefoon, en I5
   maakt een bestaande northstar af.
3. **T1 en I1 Home**: rijkoppen en bron.
4. **T7 speler** en de startfeedback van T1 en T2: binnen het uitgestelde pakket A-11/A-12;
   alleen na Michels akkoord om daaruit te bouwen. **I8** (de ene sheet op iPhone, A-10) kan los.
5. **I4 en T3 persoon**, **I7 kijklijst en downloads**, **T10 zoeken**.
6. **T5, T11 instellingen en bibliotheken**, **T6 servers**, **T4 en I6 Mijn Pleya**.
7. **I9 en T8 Live TV**, **I10 en T9 profielen en inloggen** (A-09, met security-review).
8. **I11 iPad** en de navigatiekeuzes: grootste ingreep, eerst een besluit.

De WIP-limiet en de volgorde van de roadmap blijven gelden; deze lijst is input voor die volgorde
en vervangt haar niet.

## Beperkingen

- Geen vers screenshot van de draaiende app; "wat er nu is" komt uit code en documenten.
- De tvOS-vergelijking met Plex rust op tekst.
- Posters en achtergronden in de mocks zijn getekende plaatshouders met verzonnen titels, omdat
  TMDb-beeld niet in git hoort. Beoordeel indeling, hiërarchie en tekst, niet het artwork.
- Een mock bewijst geen focusgedrag, geen prestaties en geen gedrag op hardware.
