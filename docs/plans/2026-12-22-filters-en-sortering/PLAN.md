# Filters en sortering: overal volledig, logisch en gelijk

Status: deels gebouwd. Michel koos op 22 december 2026 F1, F2, F3 en F10; F4 tot en met F9 en fase 3 zijn
nog een voorstel. Wat gemerged is staat onder [Stand per branch](#stand-per-branch).
Roadmap: A-06 (catalogus en filters) en A-13 (zoeken en filtergedrag met echte servers); de
kijklijst en lijsten vallen onder A-08, Seerr onder A-21.

Aanleiding (Michel, 22 december 2026): de filterlogica en de sorteermogelijkheden nakijken en ze zo
uitgebreid, logisch, gebruiksvriendelijk en kloppend maken als die van Plex, op elke plek waar nu
gefilterd kan worden.

## Waar dit op rust

Twee leesrondes door de code (logica en schermen) op `063a067db`. Er is niets gedraaid en geen echte
server geraadpleegd. Wat Plex biedt komt uit algemene kennis van Plex Web, niet uit een meting.
Fase 1 punt 1, 2 en 4 zijn door de schrijver zelf in de code nagelezen; de rest komt uit de
leesrondes en wordt bij het bouwen eerst gereproduceerd in een test.

## Stand vóór dit plan

Gelezen op `063a067db`, dus van vóór het werk hieronder. Er waren vier bedieningen voor hetzelfde werk:

| Bediening | Waar | Aanbod |
| --- | --- | --- |
| Bibliotheek | telefoon, iPad, desktop (`library_browse_tab.dart`) | wat de server opsomt; één waarde per categorie; sluit na elke keuze |
| Alle films/series, telefoon | `mobile_catalog_screen.dart` | zes filters, negen sorteringen; meerdere waarden; knop Toepassen |
| Alle films/series, tv, zijpaneel | `tv_catalog_side_panel.dart` | tien snelle keuzes, alle categorieën, dertien sorteringen |
| Alle films/series, tv, oud paneel | `tv_catalog_filter_rail.dart` | als de telefoon; verschijnt bij een bibliotheek, een eigen Home-rij en offline |

Daarnaast eigen, kleinere bedieningen: kijklijst, Seerr ontdekken, aanvragen, meldingen, zoeken,
hub "alles bekijken", Live TV en de wizard voor een eigen Home-rij. Collecties, afspeellijsten,
downloads, filmografie en de mappenweergave hebben niets. iPad en desktop hebben geen samengevoegd
Alle films/series.

## Fase 1: fouten (geen keuze nodig)

| # | Fout | Plek |
| --- | --- | --- |
| 1 | Decennium plus een jaar daarbuiten toont op Pleya Server de hele bibliotheek: de query stuurt jaar 0 als "niets", en de Pleya Server-client gooit jaren buiten 1800 tot 2200 weg | `unified_catalog_filters.dart:461-463`, `pleya_server_client/parts/browse.dart:153-156` |
| 2 | Twee genres geven op een volledig geïndexeerde bibliotheek alleen titels met beide (EN); elders is het OF | `local_library_query.dart:17` |
| 3 | Een Plex-genre in de bibliotheek kan leeg uitkomen zodra de lokale index compleet is: de sheet bewaart het id, de index vergelijkt namen | `library_browse_tab.dart:807-808` |
| 4 | Sortering wissen in de bibliotheek wordt niet opgeslagen en komt terug | `library_browse_tab.dart:1138-1144` |
| 5 | Een tijdelijke filter (bibliotheek op tv, "Alle" van een eigen Home-rij) overschrijft de vaste keuze voor Alle films/series, met de bibliotheekbeperking erbij | `tv_unified_catalog_screen.dart:381, 536-539`, `mobile_catalog_screen.dart:109-113, 289-295` |
| 6 | "Filters wissen" in één bibliotheek op tv heft ook de bibliotheekbeperking op | `tv_unified_catalog_screen.dart:1203-1206` |
| 7 | Hub "alles bekijken" biedt sorteringen aan die stil op titel sorteren; releasedatum sorteert op jaartal; titel negeert de sorteertitel | `hub_detail_screen.dart:194-226` |
| 8 | Een gefilterde lege bibliotheek zegt "Deze bibliotheek is leeg", zonder wisknop | `library_browse_tab.dart:1938-1940` |
| 9 | Filternamen leven alleen in het geheugen; na een herstart kan het menu een id tonen | `filters_bottom_sheet.dart:58, 203-207` |
| 10 | Servercategorieën (regisseur, acteur) over twee Plex-servers worden op id samengevoegd | `unified_filter_options.dart:281` |
| 11 | Filterwaarden komen ook van bronnen die je hebt uitgesloten, wat lege resultaten geeft | `tv_catalog_filter_model.dart:114, 269` |
| 12 | Lokale map en Pleya Share sorteren hoofdlettergevoelig en zonder sorteertitel; in de bibliotheek hebben ze geen sorteermenu terwijl de client zes velden kent | `local_folder_client.dart:1405`, `pleya_share_client.dart:272` |
| 13 | De titelsleutel voor het samenvoegen gooit alles buiten a-z en 0-9 weg: "Élite" sorteert onder de L, een niet-Latijnse titel heeft geen sleutel | `unified_catalog_query.dart:180` |
| 14 | Seerr-beschikbaarheid filtert alleen de geladen pagina's | `seerr_discover_screen.dart:754-758` |
| 15 | "Afgewezen" bij aanvragen wordt aangeboden en geeft altijd "niet ondersteund" | `seerr_requests_screen.dart:270-278` |

### Stand per branch

Stand: 25 december 2026, `main` `ca18201cc`. Gemerged betekent niet geaccepteerd: de controles op een
toestel staan in de [toestelcontroles van bundel 1](../../unified-2026-closure.md#toestelcontroles-bundel-1).

| Onderdeel | PR | Stand |
| --- | --- | --- |
| Punt 1, 2 en de sortering uit 12, plus een labelfilter op Pleya Server dat op dezelfde manier wegviel als de jaarfilter | #768 | gemerged op 23 december (`6226c7186`) |
| Punt 4, 7 en 8 | #770 | gemerged op 23 december (`457c529da`) |
| F10, met punt 5 en 6 (DEC-217, catalogusbezoek) | #772 | gemerged op 23 december (`0c8fd9475`) |
| F2 en een deel van F3, in de bibliotheek | #773 | gemerged op 23 december (`562d7bc99`) |
| F1 op de telefoon (DEC-218) | #776 | gemerged op 23 december (`24adf12c9`) |
| F1 op tv, het zijpaneel (DEC-219) | #778 | gemerged op 23 december (`887aae3e0`) |
| F1, de wizard op tv | #785 | concept-PR, open |
| Punt 3 en 13 | geen | wachten op de metingen hieronder |
| Punt 9, 10, 11 en het ontbrekende sorteermenu uit 12 | geen | open |
| Punt 14 en 15 (Seerr) | geen | open, onder A-21 |
| De rest van F3: snelle keuzes sluiten in de bibliotheek nog de sheet | geen | open |
| F4 tot en met F9 | geen | wachten op Michel |
| Fase 3 | geen | niet begonnen |

- Punt 5 en 6 waren geen fout maar een vastgelegde keuze: de code zei bij `initialFilterOverride` dat een bewuste wijziging tijdens zo'n bezoek wordt bewaard "like any other". Ze werden daarom keuze F10 en zijn daarmee vervangen.
- Punt 13 wacht op een meting: de samenvoeging gaat ervan uit dat elke server in dezelfde volgorde aanlevert als de sleutel van de client. Wie de sleutel wijzigt zonder te weten hoe Plex en Jellyfin "Élite" sorteren, verplaatst de fout.

Eerst live meten, dan pas wijzigen: hoe Plex, Jellyfin en Emby een titel met accenten en een niet-Latijnse titel sorteren (punt 13); welke waarde de bibliotheek-filtersheet voor een Plex-genre bewaart, id of naam (punt 3); of Plex in Alle films/series de genrenaam of het id verwacht
(de bibliotheek stuurt het id, de samengevoegde catalogus de naam), en of Jellyfin en Emby de
audiotaalfilter uitvoeren.

## Fase 2: één bediening (keuzes voor Michel)

Gekozen door Michel op 22 december 2026, volgens de aanbeveling: F1, F2, F3 en F10. Wat daarvan gebouwd is staat onder [Stand per branch](#stand-per-branch). F4 tot en met F9 staan nog open.

| # | Vraag | Aanbeveling |
| --- | --- | --- |
| F1 | Eén aanbod op elk scherm, uit de gedeelde definitie (`library_menu_definition.dart`)? | Ja. De telefoon krijgt de dertien sorteringen en de snelle keuzes van het tv-zijpaneel; het oude tv-paneel vervalt |
| F2 | Meerdere waarden per categorie, ook in de bibliotheek? | Ja, overal OF binnen een categorie en EN ertussen |
| F3 | Toepassen: direct of met een knop? | Direct, de sheet blijft open, met het aantal resultaten op de sluitknop |
| F4 | Richting: omdraaien door nogmaals te kiezen, met één pijlbetekenis? | Ja, pijl omhoog is oplopend, overal |
| F5 | Eén woord per begrip ("Ongekeken", "Bezig", "Toegevoegd", "Leeftijd", "Wissen")? | Ja |
| F6 | Actieve filters als losse, wegtikbare tags boven het raster, ook op iPad? | Ja |
| F7 | Zoeken binnen lange waardelijsten (acteur, regisseur, jaar, genre)? | Ja, vanaf twintig waarden |
| F8 | Kijklijst, Seerr en hub onthouden hun keuze per profiel? | Ja voor kijklijst en Seerr; een hub niet |
| F9 | iPad en desktop krijgen het samengevoegde Alle films/series? | Ja, dat is unified-first; het is wel een eigen stuk werk |
| F10 | Een bibliotheek op tv of "Alle" van een eigen Home-rij opent Alle films/series met een tijdelijke filter. Nu wordt een wijziging tijdens dat bezoek je vaste keuze, met de bibliotheekbeperking erbij, en "Filters wissen" heft ook die beperking op. Moet dat zo blijven? | Nee. Wijzigingen tijdens zo'n bezoek gelden voor dat bezoek, en wissen brengt je terug naar de filter waarmee je binnenkwam |

## Fase 3: wat Plex heeft en Pleya niet

| Onderdeel | Nu | Voorstel |
| --- | --- | --- |
| Filters op regisseur, acteur, schrijver, studio, land, netwerk, collectie, label, resolutie, ondertiteltaal | alleen als elke bron Plex is, niet op de telefoon | op elk scherm; per backend vastleggen wat de server kan, en de rest uit de lokale index |
| HDR, Dolby Vision, Atmos, resolutie | alleen Plex | uit de mediagegevens in de lokale index, zodat het ook voor Jellyfin en Pleya Server werkt |
| Ongekeken en Bezig met een lokale map erbij | uit | aan, de client kan het zelf |
| Bekeken | alleen zonder Plex | overal |
| Sorteren op duur, afgespeeld, waardering, critici, publiek | per backend wisselend | aanbieden waar elke deelnemende bron het kan, anders uit de index |
| Laatste aflevering toegevoegd (series) | alleen in de bibliotheek | ook in Alle series |
| Willekeurig | alleen in de bibliotheek, op Jellyfin met dubbele titels bij bladeren | één schudvolgorde per sessie aan de clientkant |
| Series, seizoenen of afleveringen als niveau | alleen in de bibliotheek | ook in Alle series |
| Sorteren in collecties, afspeellijsten, filmografie, downloads, zoekresultaten | niets | titel, jaar, toegevoegd; een afspeellijst houdt daarnaast haar eigen volgorde |
| Operatoren (is niet, bevat, voor, na, groter dan, in de laatste N dagen) en EN/OF-groepen | het veld `op` bestaat, geen vertaler leest het | apart ontwerp; dit is het geavanceerde filter van Plex |
| Een filter bewaren | een eigen Home-rij | ook als slimme collectie; hangt aan de operatoren |

## Volgorde

1. Fase 1 in twee branches: logica (1, 2, 3, 10, 11, 12, 13) en bibliotheek en hub (4, 7, 8, 9).
   De catalogusstate (5, 6) volgt na keuze F10. Seerr (14, 15) apart onder A-21. Elke fout krijgt eerst een test die
   hem reproduceert.
2. De twee live metingen.
3. Fase 2 na Michels keuzes, met een voorstel in beeld voor telefoon, iPad en tv.
4. Fase 3 per rij, in de volgorde van de tabel.

## Bewijs

Logica: gerichte tests met een negatieve controle per fix. Schermen: Pleya Verify en schermbeelden
per platform; die draaien niet in de cloudomgeving. `tvos.library.filters` staat in DEC-080 op
uitgesteld wegens het ontbrekende filtercontract van Pleya Server; DEC-156 levert dat contract, dus
die blokkade lijkt vervallen en hoort bij fase 2 opnieuw bekeken.

## Wat dit plan niet weet

Gedrag op een echt toestel; wat Plex, Jellyfin en Emby werkelijk terugsturen bij de twee metingen;
of de voorkeur voor Alle films/series tussen apparaten synchroniseert; de lege staat van Live
TV-favorieten.
