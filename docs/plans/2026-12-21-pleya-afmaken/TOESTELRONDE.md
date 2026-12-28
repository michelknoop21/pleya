# Toestelronde voor Michel

Je doet deze ronde één keer, met één build: **build 474**, die sinds 28 december 2026 in TestFlight staat voor
iPhone en iPad, Apple TV en Mac. Niemand heeft hem nog op een toestel gezien. Hier staat alleen wat een test niet kan zien; wat al
automatisch bewezen is staat in de [dekkingskaart](../../qa/2026-12-25-dekkingskaart-platforms.md).

**Wanneer:** nu; build 474 staat klaar. Alleen deel I wacht op de build daarna. Bundel 2 en 3 staan al op je echte server. Alleen stap A1 mag je nu al doen; die zegt ons
of er nog werk aan de speler nodig is. Android staat los en kan zodra P2 klaar is.

| Deel | Duur, geschat |
| --- | --- |
| Klaarzetten, de avond ervoor | 15 min |
| A. Apple TV | 106 min |
| B. iPhone | 54 min |
| C. Mac | 62 min |
| D. iPad | 18 min |
| E. Android TV | 28 min |
| F. Android-telefoon | 17 min |
| G. Pleya Web op het beginscherm, pas na een nieuwe serveruitrol | 14 min |
| H. Proeven van 27 december | 45 min |
| I. Proeven voor de build na 474 | 30 min |

Samen ruim vierenhalf uur, plus het klaarzetten; deel G, deel H en deel I staan los en tellen daar niet in mee. Verdelen over een paar dagen mag. Per toestel staat het belangrijkste bovenaan,
dus stoppen halverwege is niet erg.

**Zo geef je het door:** het nummer en "goed" of "fout", bijvoorbeeld "A1 goed, A3 fout: geen geluid".
"Overgeslagen" is ook een antwoord. Bij een fout: open Logboeken in Pleya, kies Logs uploaden en geef het
nummer door. Doe dat meteen, vóór je de app afsluit. Reageert de app niet meer, dan kan dat niet: doe dan wat er
bij A1 staat.

**Zo gaat er niets stuk**

- Gebruik je eigen profiel en doe het als niemand anders kijkt. Wat je speelt komt in Verder kijken te staan, en
  bij Trakt als je dat gekoppeld hebt.
- Kies nergens Uitloggen, Afmelden, Verwijderen of Ontkoppelen, tenzij de stap erom vraagt.
- Verander je een instelling, onthoud dan wat er stond en zet het aan het eind van de stap terug.

## Klaarzetten, de avond ervoor

1. Zet op elk Apple-toestel de build uit TestFlight die de sessie noemt.
2. Log op de iPhone en de Apple TV in bij al je servers, met hetzelfde account. Meldt een van de twee dat je
   opnieuw moet inloggen, doe dat dan nu.
3. Zoek deze titels op. Heb je iets niet, sla die stap dan over en zeg het erbij.
   - een aflevering met een intro, op Plex of Jellyfin
   - een 4K-film met Dolby Vision, en een met HDR
   - op Jellyfin en op Plex: een film met TrueHD-geluid, een met DTS-HD, een 4K-film met Dolby Digital Plus
     en een gewone mp4
   - een film met gewone ondertitels, en een breedbeeldfilm met ondertitels
   - een serie die op twee van je servers staat
4. Zet de Apple TV in slaap en laat hem zo tot morgen. Niet uitzetten.

## A. Apple TV (106 min)

| # | Wat je doet | Wat je hoort te zien |
| --- | --- | --- |
| A1 | **Menu in de speler, 5 min.** Start de aflevering met intro en spoel terug tot vlak voor de intro. Veeg omlaag, zodat het paneel opengaat. Wacht tot Intro overslaan verschijnt. Druk op Menu. **Reageert hij niet meer?** Noteer hoe laat het is en op welke knop je het laatst drukte, en maak met je telefoon een foto van het scherm. Sluit de app daarna af: druk twee keer op de tv-knop en veeg Pleya omhoog weg. Een lognummer heeft dan geen zin | Het paneel gaat dicht en de aflevering loopt door. Met nog een of twee keer Menu ben je terug op de pagina. **Goed:** ga door, of stop hier als je alleen A1 doet. **Fout:** meld het en ga niet verder met de ronde tot een sessie antwoordt |
| A2 | **Na een nacht slaap, 2 min.** Zet de Apple TV aan en open Pleya | Je bent nog ingelogd, ook bij Pleya Server |
| A3 | **Geluid, 17 min.** Speel van elke geluidsfilm een paar minuten, eerst van Jellyfin en dan van Plex. Zet daarna het volume van je tv of receiver laag, start de gewone mp4 en zet in het paneel, onder Geluid, Volumeversterking op +200%. Zet de versterking weer terug voordat je verdergaat, want ze geldt voor alles wat je speelt. Heb je AirPods, wissel dan tijdens een film naar je AirPods en weer terug | Elke film heeft beeld en geluid uit alle luidsprekers. Harder zonder kraken. Bij de wissel is het geluid er snel weer en stopt de app niet. Deze stap moet slagen voordat Pleya naar de App Store kan |
| A4 | **HDR en Dolby Vision, 15 min.** Speel beide films. Open en sluit het paneel vijf keer, spoel een paar keer, zet Zoom op 120% en terug | Kleur en helderheid blijven gelijk, ook bij Zoom. De app stopt niet |
| A5 | **Lagere resolutie, 5 min.** Zet in Instellingen, bij Afspelen, Maximale resolutie op 1080p en start de 4K-film van Jellyfin. Zet hem daarna op Automatisch en start opnieuw. Stond hij eerst anders, zet hem dan zo terug | Beide keren speelt de film. De tweede keer weer in 4K |
| A6 | **Ondertitels, 8 min.** Kies in het paneel Tekstgrootte Klein en dan Groot. Doe dat bij gewoon beeld, beeldvullend en met Zoom. Start daarna de breedbeeldfilm | De grootte verandert direct en is overal ongeveer even groot. Ondertitels met eigen opmaak, zoals bij anime, volgen dit niet; dat is geen fout |
| A7 | **Twee servers, 7 min.** Zoek de serie op Home onder Verder kijken. Start een aflevering, stop, kies de andere server en speel hem weer. Laat hem doorlopen naar de volgende | Eén kaart voor de serie. Steeds dezelfde aflevering, op dezelfde plek, en daarna de juiste volgende |
| A8 | **Rondje met de afstandsbediening, 7 min.** Ga langs Home, Films, een filmpagina, een acteur, een collectie, Zoeken, Bibliotheken, Kijklijst, Aanvragen en Instellingen. Houd bij Verder kijken OK ingedrukt en kies Meer info. Vraag niets aan. Druk overal op Menu om terug te gaan | Je ziet altijd wat gekozen is, niets is afgesneden, de tekst is leesbaar vanaf de bank en Menu brengt je terug waar je was |
| A9 | **VoiceOver, 3 min.** Zet VoiceOver aan in de instellingen van de Apple TV, onder Toegankelijkheid. Loop langs Home, een filmpagina en Instellingen. Houd bij Verder kijken OK ingedrukt op een film en kies Meer info. Zet VoiceOver daarna weer uit | Alles waar je op staat wordt voorgelezen, met een naam die klopt. Meer info opent de filmpagina. Lukt het ingedrukt houden niet, meld dat dan; het is nog niet bewezen |
| A10 | **Kort op OK, 3 min.** Druk op Home, onder Verder kijken, kort op OK op een film die je bijna uit hebt. Kijk hem uit en ga terug | De film speelt meteen, vanaf waar je was. Na het uitkijken staat de selectie op de volgende kaart. Staat bij Instellingen Actie voor Verder kijken op Details openen, dan opent eerst de filmpagina; dat is dan goed. Staat de film op twee servers, dan kan Pleya eerst vragen welke je wilt |
| A11 | **Server die niet antwoordt, 6 min. Alleen als een sessie op je Mac zegt dat de testserver klaarstaat.** Trek niets uit en zet niets uit; de sessie laat de testserver zwijgen. Voeg de testserver toe zoals de sessie zegt, open de testfilm en meld dat je zover bent. Druk op Afspelen, kies Blijf wachten en wacht. Druk bij de volgende melding op Menu. Druk weer op Afspelen en vraag de sessie de server weer te laten antwoorden. Haal de testserver daarna weg zoals de sessie zegt | Na ongeveer 5 seconden komt de melding "De server antwoordt nog niet". Na Blijf wachten start de film niet vanzelf: Pleya vraagt het opnieuw. Menu brengt je terug op de filmpagina. Antwoordt de server weer, dan verdwijnt de melding en start de film waar je was |
| A12 | **Van profiel wisselen, 8 min. Alleen als er in je Plex een profiel met pincode is.** Zet Pleya in de bovenste rij van het beginscherm van de Apple TV, als hij daar nog niet staat. Kies in Pleya, in het menu achter je profielfoto, bovenaan, Wissel profiel. Open het profiel met pincode en tel hardop de seconden tussen het laatste cijfer en het openen. Kijk meteen naar Home. Druk daarna op de tv-knop, ga op Pleya staan en kijk wat erboven staat. Ga terug naar je eigen profiel en kijk nog eens naar Home. Kies weer Wissel profiel, dan Profielen beheren, en bij het profiel met pincode de drie puntjes en Beheren. Vul eerst een foute en dan de goede pincode in. Verander niets en ga met Menu terug. Kies ten slotte de drie puntjes bij je eigen Plex-profiel, dan Afmelden. **Vul daar geen pincode in:** druk op Menu. Vraagt Pleya geen pincode maar "Afmelden bij Plex?", kies dan Annuleren | Home en het beeld boven Pleya tonen steeds alleen wat bij het gekozen profiel hoort. Even leeg is goed; titels van het vorige profiel niet. Zonder de goede pincode kom je niet in Beheren; bij de foute staat er "Onjuiste PIN". Afmelden vraagt eerst de pincode van de beheerder van je Plex Home. Heeft de beheerder er geen, dan komt meteen de vraag "Afmelden bij Plex?"; dat is dan goed. Na Menu of Annuleren is er niets veranderd. Geef het aantal seconden door |
| A13 | **Broncode en licenties, 3 min.** Open Mijn Pleya, dan Over Pleya. Kies Broncode en scan de QR-code met je telefoon. Sluit het venster, open Open Source licenties, kies FFmpeg en houd Omlaag ingedrukt | Je telefoon opent een pagina op GitHub. De tekst schuift door tot het eind en Menu brengt je terug naar de lijst |
| A14 | **Een bibliotheek verbergen, 5 min. Alleen als je Jellyfin, Emby of Pleya Server hebt.** Zoek onder Verder kijken een titel van een van die servers die maar in één bibliotheek staat. Kijk op Home ook naar de rij Recent toegevoegde series. Zet Pleya in de bovenste rij van het beginscherm van de Apple TV, als hij daar nog niet staat. Druk op de tv-knop, ga op Pleya staan en kijk of de titel erboven staat. Open in Pleya Bibliotheken, kies de bibliotheek van die titel en dan Verberg bibliotheek. Er wordt niets gewist. Kijk weer naar Home, zoek de titel op en kijk met de tv-knop boven Pleya. Kies daarna bij die bibliotheek Toon bibliotheek; bij een Plex-profiel met iCloud-synchronisatie aan volgen je andere Apple-toestellen mee | De titel is weg uit Verder kijken en uit zoeken, en boven Pleya als hij daar stond, en komt terug als de bibliotheek weer zichtbaar is. Is Aanvragen gekoppeld, dan kan hij nog in de rij Via Aanvragen staan, ook als Beschikbaar; dat is geen fout. Recent toegevoegde series toont meer dan één serie, ook met de verborgen bibliotheek. Al bekend, dus geen fout: een serie die je al begon ontbreekt in die rij bij Jellyfin, en met alleen Pleya Server is er geen rij (V32) |
| A16 | **Nieuwe afleveringen op je Plex, 4 min.** Kies een serie op je eigen Plex waar net een aflevering bij is gekomen, in een seizoen dat er al stond. Open Series en kijk naar de rij Recent toegevoegde series. Open daarna Alle series en dan Filters. Kies bij Bronnen alleen je Plex en bij Sorteren Nieuwste aflevering. Zet beide daarna terug | De serie staat vooraan in de rij, of achter een serie die nog later iets kreeg. De rij is goed gevuld. Alle series loopt van nieuw naar oud: series met de nieuwste afleveringen eerst |
| A15 | **Plex nog eens koppelen, 8 min. Als laatste op de Apple TV, ook na B3, B4, C8 en F2.** Log niet uit; dat hoeft niet en wist al je servers op deze tv. Sta in je eigen Plex-profiel. Open Instellingen, dan Koppelingen, en kies onder Servers en bronnen Plex-account koppelen. Ga op je telefoon naar `plex.tv/link` en vul de vier tekens van de tv in. Kies op de tv Ander account, vul de nieuwe code in en kies Doorgaan. Open Plex-account koppelen daarna nog eens en scan nu de QR-code. Druk op Menu als de tv vraagt wie je bent; het scherm gaat dicht. Open het nog één keer, scan de nieuwe QR-code en kies Doorgaan. Gebruik steeds het Plex-account dat al op deze tv staat. Stuur geen foto van de code mee | De tv vraagt steeds "Inloggen als" met jouw naam. Ander account geeft een nieuwe code. Na Menu is er niets veranderd. Na Doorgaan sluit het scherm zonder foutmelding. Al je servers en profielen staan er nog, en een film van Plex speelt |

## B. iPhone (54 min)

| # | Wat je doet | Wat je hoort te zien |
| --- | --- | --- |
| B1 | **Ingelogd blijven.** Begin hiermee zodra de build op je iPhone staat, dus al bij het klaarzetten. Gebruik de app daarna een paar dagen gewoon. Dit telt niet mee in de 54 minuten | Je hoeft niet opnieuw in te loggen, ook niet bij Pleya Server |
| B2 | **Afspelen, 12 min.** Speel een HDR-film liggend. Open Audio, ondertitels en kwaliteit en wissel op elk tabblad iets, ook naar een lagere kwaliteit. Ga naar beeld in beeld en terug. Start daarna uit elke bibliotheek van Pleya Server één titel | Alles speelt, en de labels op de filmpagina kloppen. Elke keuze werkt, ook na beeld in beeld |
| B3 | **Meenemen, 8 min.** Doe dit na A2. Speel iets op de Apple TV en open Pleya op de iPhone. Tik op Meenemen. Stuur het daarna met Pleya Fly terug naar de tv. Doe het ook een keer met een ander profiel op de tv, en zet de tv daarna terug op je eigen profiel | De iPhone toont wat er speelt. De film gaat steeds op dezelfde plek verder. De tekst over het wisselen van profiel is duidelijk |
| B4 | **Afstandsbediening, 3 min.** Open Mijn Pleya, dan Afstandsbediening, en verbind met de Apple TV | De Apple TV staat in de lijst en doet wat je drukt |
| B5 | **Downloaden, 6 min.** Download een aflevering, zet vliegtuigstand aan, kijk een stukje en zet vliegtuigstand uit. Verwijder daarna alleen de download | De aflevering speelt zonder internet. Daarna klopt je plek ook op de Apple TV |
| B6 | **Meldingen, 5 min. Pas als geplande scans op je echte server aan staan (V36).** Zet een nieuw videobestand in een bibliotheek en noteer hoe laat. Doe het nog eens met de iPhone een paar minuten in vliegtuigstand. Ook anderen die deze meldingen aan hebben staan krijgen ze | De melding komt snel, met titel en poster. Na vliegtuigstand komt hij alsnog |
| B7 | **Profielen en scrollen, 5 min.** Kies een profiel met pincode, in het lichte en het donkere thema, en ga daarna terug naar je eigen profiel. Scroll daarna met de kroon rechts door een grote bibliotheek | Alles is leesbaar, het juiste profiel opent en scrollen hapert niet |
| B8 | **VoiceOver, 6 min.** Zet VoiceOver aan. Loop langs Home, een filmpagina en Audio, ondertitels en kwaliteit | Alles heeft een naam, en je hoort wat gekozen is |
| B9 | **Pincode zonder internet, 4 min. Alleen als er in je Plex een profiel met pincode is.** Open dat profiel terwijl je internet hebt en vul de pincode in. Zet vliegtuigstand aan en ook wifi uit. Veeg Pleya weg en open hem opnieuw. Kies het profiel, vul één keer een foute en dan de goede pincode in. Zet daarna internet weer aan en ga terug naar je eigen profiel | Pleya vraagt wie er kijkt en vraagt de pincode, ook zonder internet. Na de foute staat er "Onjuiste PIN. Probeer het opnieuw." Na de goede open je het profiel |
| B10 | **Home en licht thema, 3 min.** Veeg op Home door de grote kaart bovenaan en wacht. Zet daarna in Instellingen, bij Weergave, Thema op Licht en kijk nog eens naar Home. Zet het thema terug; met iCloud-synchronisatie volgen je andere toestellen mee | Bij het vegen komen er korte streepjes, die na ongeveer twee seconden weg zijn. Wisselt de kaart vanzelf, dan zie je ze niet. In het lichte thema zijn titel, beschrijving en Details goed te lezen. Beoordeel dit bij een titel in gewone letters. Dat een wit filmlogo in het lichte thema slecht te lezen is, is al bekend (V31) en geen fout |
| B11 | **Opnieuw inloggen bij Plex. Alleen als Pleya er zelf om vraagt.** Staat er tijdens de ronde "Plex-aanmelding verlopen", kies dan Opnieuw aanmelden en log in met het account dat er staat. Lok het niet zelf uit. Dit kan op elk toestel en telt niet mee in de 54 minuten | Pleya vraagt daar geen pincode voor. Al je profielen en servers staan er nog. Een profiel met pincode vraagt daarna gewoon zijn pincode |
| B12 | **Knoppen bij Pleya Server, 2 min. Alleen als je Pleya Server hebt.** Open in Instellingen Servers en bronnen en tik op Pleya Server toevoegen. Vul het adres van je server in en tik op Doorgaan. Tik dan op Server wijzigen en ga terug. Log hier niet in; je bent al ingelogd | Elke tik doet meteen iets. Doorgaan toont even een laadteken en daarna de velden voor je naam en wachtwoord. Moet je ergens in de ronde toch bij Pleya Server inloggen, let dan ook op Inloggen: die toont een laadteken tot het scherm sluit |

## C. Mac (62 min)

Zonder dit deel komt er geen publieke versie voor de Mac.

| # | Wat je doet | Wat je hoort te zien |
| --- | --- | --- |
| C1 | **Afspelen, 15 min.** Log in als dat nog niet zo is en speel van elke soort server die je hebt een film. Hervat, spoel, wissel geluid en ondertitels | Alles laadt en speelt, zonder melding over rechten of netwerk |
| C2 | **Geluid, 10 min.** Speel dezelfde geluidsfilms als bij A3, eerst van Jellyfin en dan van Plex. Doe met Maximale resolutie hetzelfde als bij A5 | Beeld en alle kanalen. Zit er een receiver aan de Mac, dan toont die bij de eerste film TrueHD of Atmos |
| C3 | **Speler, 6 min.** Speel een film en een aflevering, in een venster en op volledig scherm. Gebruik de panelen, Intro overslaan en de ondertitelgrootte, ook bij beeldvullend | Alles is leesbaar en werkt. De ondertitelgrootte verandert direct |
| C4 | **Vensters, 8 min.** Ga langs Home, Films, Series, Bibliotheken, Zoeken, een filmpagina, Mijn Pleya, Aanvragen, Instellingen en de speler. Het inlogscherm bekijk je alleen als je bij C1 nog moest inloggen; log er niet voor uit. Maak het venster telkens heel klein, normaal en schermvullend | Niets valt weg of loopt over de rand |
| C5 | **Toetsenbord en muis, 6 min.** Doe hetzelfde rondje met alleen het toetsenbord, daarna met alleen de muis | Alles is te openen en te sluiten, en je ziet waar je bent |
| C6 | **Bestand openen, 3 min.** Klik in Finder rechts op een mkv, mp4, mov en avi en kies Open met, Pleya | Elk bestand speelt |
| C7 | **Home en menu, 5 min.** Open Home aanpassen: verplaats een rij, verberg er een en voeg een eigen rij toe. Start de app opnieuw en zet Home daarna terug. Klik rechts op een film, serie en aflevering waar je niet halverwege bent. Probeer Kijken, Aan kijklijst toevoegen en weer verwijderen, en Markeer als gekeken en daarna als ongekeken. Klik dan rechts op een kaart in Verder kijken en kies alleen Details bekijken; markeren wist daar je plek. **Kies nooit Verwijderen van server: dat wist het bestand echt.** Laat ook Verwijderen uit Verder kijken en het bewerken van gegevens staan | De volgorde blijft staan. De keuzes die je probeert werken |
| C8 | **iCloud, 7 min.** Dit werkt alleen als iCloud-synchronisatie op beide toestellen aanstaat. Staat ze ergens uit, sla de stap dan over: aanzetten kan de instellingen van dat toestel vervangen door die uit iCloud. Verander op de Mac de ondertitelgrootte en de voorkeurstaal en verberg een bibliotheek. Kijk op de Apple TV. Verander daar de grootte terug en kijk op de Mac. Zet daarna ook de taal en de bibliotheek terug; al je toestellen met iCloud-synchronisatie volgen mee | Het andere toestel volgt binnen een minuut, zonder herstart |
| C9 | **Licht thema, 2 min. Doe dit na C8.** Zet in Instellingen, bij Weergave, Thema op Licht en open een paar films. Zet het thema terug; met iCloud-synchronisatie volgen je andere toestellen mee | De titel op de filmpagina is goed te lezen, ook op een donker filmbeeld. Beoordeel dit bij een titel in gewone letters. Dat een wit filmlogo in het lichte thema slecht te lezen is, is al bekend (V31) en geen fout |

## D. iPad (18 min)

| # | Wat je doet | Wat je hoort te zien |
| --- | --- | --- |
| D1 | **Afspelen, 5 min.** Speel een film en gebruik de knoppen voor geluid en ondertitels | Beeld, geluid en knoppen werken |
| D2 | **Draaien, 5 min.** Open Home, een filmpagina en Mijn Pleya, liggend en staand | De indeling past zich aan en gezichten staan in beeld |
| D3 | **Naast een andere app, 5 min.** Zet Pleya in Split View, smal en breed | Alles blijft bruikbaar |
| D4 | **Licht thema, 3 min.** Zet in Instellingen, bij Weergave, Thema op Licht. Bekijk Home rechtop en veeg door de grote kaart. Open daarna een filmpagina, rechtop en gekanteld. Zet het thema terug; met iCloud-synchronisatie volgen je andere toestellen mee | De titels zijn goed te lezen en de labels met genres zijn heel, ook de onderrand. Rechtop zie je bij het vegen korte streepjes. Beoordeel dit bij een titel in gewone letters. Dat een wit filmlogo in het lichte thema slecht te lezen is, is al bekend (V31) en geen fout |

## E. Android TV (28 min)

E1 en F1 zijn nodig voordat de nieuwe versie op de downloadpagina komt.

| # | Wat je doet | Wat je hoort te zien |
| --- | --- | --- |
| E1 | **Bijwerken, 5 min.** Zet de nieuwe versie over de oude heen en speel een film. Zegt Android dat het niet lukt of dat je de oude eerst moet verwijderen, stop dan en meld het; verwijder niets, want dan ben je je inlog en downloads kwijt | Je bent nog ingelogd en de film speelt |
| E2 | **Speler, 5 min.** Doe A1, met Omlaag voor het paneel en Terug in plaats van Menu | Terug sluit het paneel |
| E3 | **Ondertitels, 3 min.** Zet ze op Groot, stop, en start een andere film. Zet ze daarna terug | Ze staan meteen groot |
| E4 | **4K en geluid, 4 min.** Speel een 4K-film met HDR. Open het paneel een paar keer | Beeld en geluid kloppen, het paneel hapert niet |
| E5 | **Rondje, 3 min.** Zoek een titel en druk op Omlaag. Kijk naar een acteur en een collectie. Kijk je live tv, druk dan op Play/Pause | Omlaag gaat naar de resultaten. Niets is afgesneden. Play/Pause doet iets |
| E6 | **Kort op OK, 2 min.** Doe A10 op Android TV | De film speelt meteen, vanaf waar je was |
| E7 | **Profiel wisselen, broncode en licenties, 6 min.** Open een Plex-profiel met pincode en tel de seconden, zoals bij A12. Kijk naar Home en daarna, als je tv die heeft, naar de rij met verder kijken op het beginscherm van de tv. Ga terug naar je eigen profiel en doe A13 | Home en die rij tonen niets van het vorige profiel; even leeg is goed. Geef het aantal seconden door. Broncode opent de browser, of toont een QR-code als je tv die niet heeft |

## F. Android-telefoon (17 min)

| # | Wat je doet | Wat je hoort te zien |
| --- | --- | --- |
| F1 | **Bijwerken, 5 min.** Zet de nieuwe versie over de oude heen en speel een film. Zegt Android dat het niet lukt of dat je de oude eerst moet verwijderen, stop dan en meld het; verwijder niets, want dan ben je je inlog en downloads kwijt | Je bent nog ingelogd en de film speelt |
| F2 | **Afstandsbediening, 5 min.** Open Pleya op de Apple TV. Open op de telefoon, op dezelfde wifi en met hetzelfde account, Mijn Pleya en dan Afstandsbediening. Verbind en druk een paar knoppen | De Apple TV staat binnen tien seconden in de lijst en luistert |
| F3 | **Ondertitels en terug, 5 min.** Doe E3 op de telefoon. Veeg daarna een paar keer terug door de app | De grootte blijft staan en terug brengt je steeds één scherm terug |
| F4 | **Home en licht thema, 2 min.** Doe B10 op de telefoon | Hetzelfde als bij B10, ook voor een wit filmlogo: dat is al bekend en geen fout |

## G. Pleya Web op het beginscherm (14 min)

Dit deel kan pas als een sessie zegt dat je echte server de web-app als app aanbiedt. Je hebt er het
https-adres van je server voor nodig en een iPhone; G1 en G2 doe je ook een keer op de iPad.

| # | Wat je doet | Wat je hoort te zien |
| --- | --- | --- |
| G1 | **Op het beginscherm zetten, 2 min.** Open Pleya Web in Safari. Tik op Deel en dan op Zet op beginscherm. Open Pleya daarna vanaf het beginscherm | Het icoon is het Pleya-teken op een donker vlak en de naam is Pleya. De app opent zonder adresbalk |
| G2 | **Randen, 2 min.** Kijk staand en liggend naar Home, een filmpagina en de speler | Niets valt onder de klok, de notch of de balk onderaan. De balk bovenaan is zwart |
| G3 | **Ingelogd blijven.** Log in de app op het beginscherm in. Sluit hem en open hem de volgende dag weer. Telt niet mee in de 14 minuten | Je bent nog ingelogd. Moest je in de app opnieuw inloggen terwijl je in Safari al ingelogd was, zeg dat erbij; dat mag |
| G4 | **Afspelen, 5 min.** Speel een film, ga naar volledig scherm en terug, en vergrendel de iPhone terwijl hij speelt | De film speelt en volledig scherm werkt. Geef door wat er bij vergrendelen gebeurt: speelt het geluid door of stopt het |
| G5 | **Zonder internet, 2 min.** Sluit de app, zet vliegtuigstand aan en open hem weer. Zet vliegtuigstand uit en tik op Opnieuw proberen | Eerst "Geen verbinding met de server" op een donkere pagina, daarna de app |
| G6 | **Na een update, 3 min. Pas als een sessie zegt dat er daarna nog een nieuwe server op staat.** Laat de app op de achtergrond staan en open hem na de update weer. Sluit en open hem nog een keer | De app werkt, uiterlijk na de tweede keer openen met de nieuwe versie. Je hoeft hem niet van het beginscherm te halen |

## H. Proeven van 27 december (45 min)

Voor wat je op 27 december meldde. Doe dit met build 474, op al je toestellen bijgewerkt: de taalkeuze per
serie gaat via iCloud mee, en een toestel op de oude build kan haar weer weggooien. Laat de grens voor
streamsessies in Pleya Web op 8 staan.

| # | Wat je doet | Wat je hoort te zien |
| --- | --- | --- |
| H1 | **Audiotaal op de Apple TV, 10 min.** Neem een Nederlandse serie die op je beide servers staat. Start een aflevering vanuit Verder kijken en zet het geluid op Nederlands. Stop, en start de volgende aflevering weer vanuit Verder kijken. Laat daarna een aflevering aflopen, zodat de volgende vanzelf begint | Beide keren Nederlands. Heel kort Engels in de eerste seconde kan. Gaat het mis: open Info in de speler, noteer de bron, en stuur het logboek meteen |
| H2 | **Lang kijken, 20 min.** Kijk op een toestel naar keuze langer dan een kwartier achter elkaar naar een aflevering van je Pleya Server en laat de volgende aflevering beginnen | Het beeld blijft lopen, ook na een kwartier, en de volgende aflevering start. Valt het weg: noteer na hoeveel minuten en stuur het logboek |
| H3 | **Downloads en het filter Beschikbaar, 5 min.** Zet op je iPhone twee downloads klaar en kijk of ze allebei binnenkomen. Open daarna je kijklijst en zet het filter Beschikbaar aan | Beide downloads komen binnen. Het filter toont alleen titels die op een van je servers staan |
| H4 | **Beeld-in-beeld op de iPhone: niet opnieuw melden.** De fout die je meldde is in deze build nog niet hersteld. Het herstel komt in de build daarna; de proef daarvoor is I2 | Niets te doen. Zie je het weer, dan is dat bekend |
| H5 | **Een serie in Taal en ondertitels, 5 min.** Open op je Apple TV en op je iPhone Instellingen, Taal en ondertitels. Zoek de serie van H1, die op je beide servers staat. Hiervan is nog geen schermbeeld gemaakt; wat jij ziet is het eerste echte beeld | De serie staat er één keer, als een rij met haar titel. Koos je op Plex later iets anders dan op Pleya Server, dan kunnen er twee rijen staan; dat is een bekende grens. Zeg erbij wat je zag |
| H6 | **De keuze wissen, 5 min.** Wis die rij; staan er twee, wis ze allebei. Speel daarna een aflevering van die serie vanaf je ene server en een vanaf je andere | De gewiste keuze komt niet terug: beide afleveringen beginnen met de taal van je profiel. Komt ze wel terug: noteer vanaf welke server en stuur het logboek |

## I. Proeven voor de build na 474 (30 min)

**Niet met build 474.** Je meldde op 28 december een dubbele rand op het scherm Plex-servers beheren. Het
herstel (#908) is gemerged ná de bron van build 474 en zit er dus niet in; in 474 zie je de dubbele rand nog.
Ook het herstel voor beeld-in-beeld op de iPhone (#899, gemerged op 28 december) zit pas in de build na 474. Doe dit deel pas met die build.

| # | Wat je doet | Wat je hoort te zien |
| --- | --- | --- |
| I1 | **Bronnen beheren, 5 min.** Open op je iPhone en op je Apple TV Instellingen en daar Plex-servers beheren. Open daarna de andere bronnenschermen (Jellyfin, Emby, Pleya Server, bronnen op dit toestel). Kijk bij een bron die je hebt en, als dat kan, bij een soort bron waarvan je er geen hebt | Met een bron: om de lijst staat één rand, niet twee in elkaar. Zonder bron: de uitleg staat los op de pagina, zonder rand eromheen. Dit is nog op geen toestel bekeken; wat jij ziet is het eerste echte beeld. Zie je toch twee randen: zeg op welk scherm en welk toestel |
| I2 | **Beeld-in-beeld op de iPhone, 25 min. Verplicht voor het herstel #899.** Zet in Instellingen Debuglogging aan en laat Hardwaredecodering aan staan. Neem dezelfde 4K-aflevering als waarbij je de fout meldde. (a) Doe vijf keer achter elkaar: start het afspelen, ga naar beeld-in-beeld, sluit het kleine venster met het kruisje, wacht een minuut, open de app, druk op afspelen en laat 30 seconden spelen. (b) Doe daarna elk één keer: terug naar de app met de terugknop van beeld-in-beeld terwijl de aflevering op pauze staat; hetzelfde terwijl ze speelt; de iPhone vergrendelen en ontgrendelen zonder beeld-in-beeld; naar een andere app wisselen en terug zonder beeld-in-beeld; en bij een live zender: beeld-in-beeld, kruisje, app openen, afspelen. Upload daarna meteen het logboek, vóór je iets anders in de app doet | Elke keer hetzelfde beeld op dezelfde plek in de aflevering, zonder zwart beeld, blokken of haperen. Zie je iets anders: zeg bij welke keer en welke handeling. De rest leest een sessie in je logboek |

**Wat de sessie in het logboek van I2 controleert.** De regels komen uit de code van #899
(`ios/Runner/MpvPlayer/MpvPlayerCore.swift`, in het applog met het voorvoegsel `decoder`). De app vernieuwt de
decoder alleen als die de achtergrond overleefde, de speler bij terugkeer op pauze staat en de bron doorzoekbaar
is. Er is geen logregel van vóór een keer; de toestand vooraf is dus niet uit het log te halen.

- **Eerst: staat alles erin?** Het applog bewaart hooguit 5 MB en gooit de oudste regels weg. Staat de eerste
  keer van (a) er niet meer in, dan is de proef onvolledig en moet ze opnieuw.
- **Bij elk van de vijf keren van (a), en bij "terugknop, op pauze" van (b):** de regel
  `kept through the background, renewing it before the redraw`, daarna `after renewal: hwdec-current=videotoolbox`,
  en daarna geen melding -12903 van de decoder tot de volgende keer. Ontbreekt de eerste regel, dan liep de
  vernieuwing niet en telt die keer niet als geslaagd, ook niet als er geen -12903 staat. De regel
  `after renewal: hwdec-current=no, asking for ... once more` gevolgd door `hwdec-current=videotoolbox` is een
  geslaagde tweede poging; noteer haar.
- **Bij de live zender:** als de speler op pauze terugkomt hoort er
  `kept through the background, not renewed: the source is not seekable` te staan. Hier wordt bewust niet
  vernieuwd.
- **Bij spelend terugkeren, vergrendelen en app wisselen zonder beeld-in-beeld:** #899 doet hier bewust niets.
  Een fout of -12903 op deze plekken, zonder vernieuwing ervoor, meld je apart; het is geen reden om #899
  terug te draaien.

**Terugvalregel.** #899 wordt teruggedraaid als er `software decoding stays for this file` staat bij een
bestand dat eerst hardware gebruikte, of als -12903 opnieuw voorkomt ná een vernieuwing. Zonder een geslaagde
I2 gaat het herstel niet breder uit dan TestFlight en wordt het niet als opgelost gemeld. De tests bij #899
bewijzen alleen dat de herstelroute wordt aangeroepen, niet dat ze op een echt toestel werkt.

## Voor de sessie die dit verwerkt

Dit deel is niet voor Michel. Een geslaagde stap sluit alleen de genoemde rijen, met datum, build en toestel
in het eigen register. Wat hier niet staat blijft daar open; deze ronde vervangt A-22, A-18a en P7 niet.

**Vóór de ronde:** kies één build met #826, #832, #834, #835, #840, #842, #844, #845,
#846, #847, #849, #850, #851, #852 en #855 erin, noem het nummer, en doe poort 0 uit
[P7](../../qa/ps5-hardware-round.md) voor de Apple TV en de Mac. Leg tijdens A3 en C2 vast of het
Jellyfin-dashboard Direct Play meldt; zonder dat telt de stap niet voor P7.

- **A10 en E6** vragen een build met #832.
- **G1 tot en met G6** horen bij #878 (S7.7 in de [masterlijst](../../PLEYA-SERVER-MASTERLIST.md)) en vragen geen app-build maar een
  server met die wijziging, bereikbaar via https; via http en een IP-adres is er geen service worker. G6 vraagt een
  tweede uitrol met een nieuwe webbuild erna. Het resultaat van G3 en G4 is nog nooit op een toestel gezien; noteer het
  ook als het geen fout is. Pas met G1 tot en met G6 goed mag S7.7 dicht.
- **A11** hoort bij #834. Met #834 in de build vraagt Pleya na Blijf wachten opnieuw (DEC-233). Laat Michel tijdens het
  wachten Pleya niet verlaten, want dan vervalt de start; dat hoort zo. Een sessie op de Mac zet vooraf
  een nagebootste server klaar die op commando zwijgt, met een testfilm die nergens anders bestaat en geen
  TMDB-nummer heeft, zodat er niets naar Plex of Trakt gaat. Geef hem een herkenbare naam, zodat Michel niet zijn
  eigen server weghaalt. Nooit zijn echte server, de NAS of een netwerkkabel. Lukt een van deze dingen niet, dan
  vervalt de stap en hoort hij bij "Niet in de ronde".
- **A12, B9 en E7** horen bij #835 (DEC-234). Laat Michel nooit echt afmelden. Bij een goede invoer online maakt Pleya
  de controlewaarde voordat het profiel opent; de getelde seconden zijn dus plex.tv en die berekening samen. Noteer
  ze per toestel. Alleen een Plex-profiel telt; een eigen Pleya-profiel met pincode gebruikt die berekening niet. Heeft de
  iPhone een lokale map of Pleya Share, dan start Pleya zonder internet langs een andere weg; noteer dat bij B9.
- **B10, C9, D4 en F4** in het lichte thema horen bij #842 (Home) en #846 (titelpagina). Een wit filmlogo dat slecht te
  lezen is, is IOS-HOME-LIGHT2 in het [iOS-register](../../ios-unified-implementation-register.md); V31 is beantwoord
  maar nog niet gebouwd. Dat is geen regressie.
- **A13 en E7:** controleer vooraf dat de commit van de build openbaar op GitHub staat, anders wijst de QR-code nergens naar.
- **A12 en E7** horen ook bij #851. Boven Pleya verschijnt pas iets als het nieuwe profiel zelf Home geladen heeft; hoe
  lang dat leeg blijft is nog nooit op een toestel gezien, dus noteer het.
- **A14** hoort bij #844 en #850. Zoek de titel vooraf met Michel uit, liefst op Jellyfin of Emby, want daar zegt de
  server zelf niet in welke bibliotheek een titel staat. Noteer de versie van de server. Een titel die ook in een
  zichtbare bibliotheek staat hoort te blijven. Is Aanvragen gekoppeld, dan kan een verborgen titel in de rij Via
  Aanvragen staan, met de stand die Aanvragen kent, ook Beschikbaar; dat is geen fout. Stond de titel vooraf niet boven
  Pleya, noteer dan dat dat deel niet gezien is.
- **B12** hoort bij #847 en #852. Laat Michel niet voor de proef opnieuw inloggen: dat raakt de bestaande verbinding.
- **A15** loopt via Plex-account koppelen. Dat is dezelfde inlog met korte code en dezelfde vraag als op het eerste
  inlogscherm, en het bestaande account wordt bijgewerkt, niet gewist. Niet gezien worden dan: het eerste inlogscherm
  zelf, en of Plex een geweigerd account echt afmeldt, want een account dat al op de tv staat meldt Pleya bewust niet af.

| Stap | Rijen |
| --- | --- |
| A1, E2 | PLR6, PLR13 in de [tvOS-correctieronde](../../tvos-fysieke-correctieronde.md) |
| A2, B1 | AUTH-PIN416 (deel inlog), FOLLOWUP-1220-PLEYAAUTH |
| A3, A5, C2 | P7: T1 tot en met T4, R1 en R2; AUD1, AUD3; de wissel naar AirPods uit [DEC-174](../../DECISIONS.md) |
| A4 | PLR8, PLR12 |
| A6, C3 | PLR-SUBSIZE-1218, PLR-SUBKIND-1222; #774 en #781 uit [bundel 1](../../unified-2026-closure.md#toestelcontroles-bundel-1); M7 en M8 |
| A7 | FOLLOWUP-1110-CW; #754, #757 en #775 uit bundel 1 |
| A8, A9 | routes en systeem uit de [eindronde](../../tvos-hardware-eindronde.md) (J2, J8, DENS1); Meer info uit #754 |
| A10, E6 | #832 (A-11) |
| A11 | #834, RESUME-PLAY1 (A-12). Dit sluit de oude melding niet; alleen de nieuwe vraag is dan gezien |
| A12, B9, E7 | A-02 stap 1: #835, [DEC-234](../../DECISIONS.md#dec-xxx-profielpoort) |
| A12, E7 | A-02 O1 en O3: #851; het opruimen na een wissel uit TS1 |
| A14 | A-02 stap 3: #844; A-26: #850 |
| B12 | A-09: #847, #852 |
| A13, E7 | E-02: #845 |
| B10, D4, F4 | IOS-HOME-AB: #840; IOS-HOME-LIGHT1: #842 |
| B11 | A-02 stap 1: opnieuw inloggen bij Plex, #835 |
| C9, D4 | DETAIL-LIGHT1: #846 |
| D4 | DETAIL-LABELS1: #849 |
| A15 | [DEC-231](../../DECISIONS.md#dec-xxx-korte-plex-code-op-tv), #826 |
| A16 | [KOPPELINGEN](KOPPELINGEN.md), #715 |
| B2, B8 | #748 uit bundel 1; iOS-register rij 20 |
| B3, B4 | FOLLOWUP-1220-FLY; [besluit 3](BESLUITEN.md) (A-23b); de iPhone-rij van AN-8 |
| B5 | downloads en offline, geen eigen registerrij |
| B6 | S2.15 en #796, bundel 3 |
| B7 | #739 uit bundel 1; IOS-CROWN-FIXED1 |
| C1, C3 tot en met C8 | M1 tot en met M9 van de [macOS-lijst](../../unified-2026-closure.md#macos-acceptatielijst). M10, en van M9 de rijen S12, R2, H2 en H9, zitten niet in de ronde |
| D1 tot en met D3 | A-17, #744 uit bundel 1 |
| E1 tot en met E5, F1 tot en met F3 | A-27: fase 5, AN-5, AN-6, AN-8; T13, T16 en T19 uit de [Android-kaart](../2026-12-24-android/DEKKINGSKAART.md) |

**Niet in de ronde, wel nog open.** De overige rijen van bundel 1 (onder meer het actiemenu bij verborgen bibliotheken, Emby,
scrubbeelden, subcollecties, Seerr en Big P), de rest van de tvOS-correctieronde en van de sync-matrix, Live tv
op Apple TV, overscan (J4), Verminder beweging (J9), AirPlay vanaf de iPhone, het eerste Plex-inlogscherm op tv,
de pincode zonder internet op Apple TV (die heeft geen vliegtuigstand), een wachtende start op de Mac met het venster
achter een ander venster (#834) en, als de testserver er niet komt, de server die niet antwoordt (A11). Een verlopen
Plex-aanmelding lokken we niet uit: dan moet Michel op plex.tv een apparaat verwijderen, terwijl Pleya zich daar op elk
toestel met dezelfde naam meldt, zonder naam van het toestel. Komt B11 niet voor, dan blijft dat punt open. Een deel daarvan heeft al tests op de logica; het
toestelbewijs ontbreekt. De sessie die A-22 afrondt legt per rij vast wat ermee gebeurt.

De oude nummers uit VOOR-MICHEL: T1 is A1, T2 is A2, T3 is B1, T5 is A6, T6 is A3 tot en met A6 en B2, T7 is
B6, T8 is E1 en F1, T9 is F2, T10 is E3 en F3, T11 is A15. T4, de proef tegen de testserver, staat nog in
[VOOR-MICHEL](VOOR-MICHEL.md#3-toestelronde).
