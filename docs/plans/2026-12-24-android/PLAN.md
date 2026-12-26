# Plan: Android en Android TV bijwerken en uitleveren

Roadmap: A-27. Opdracht van Michel, 24 december 2026: "Doe maar een plan om die helemaal bij
tewerken tot aan de build op de afgesproken download locatie".

**Stand van dit document:** goedgekeurd door Michel op 24 december 2026, ook de volgorde onder
"Plaats in de roadmap". Gelezen op `main` `4e96d2cee`; bij het schrijven was er niets gebouwd en niets
op een toestel gezien. Wat er sindsdien gemerged is staat onder "Stand van het werk"; de rest van dit
document is het plan zoals het is goedgekeurd.

## Stand van het werk

Stand: 25 december 2026, `main` `ba6dfe3f2`. Niets is op een toestel of emulator gezien, er is nog
geen APK met de echte sleutel gebouwd en er is niets uitgegeven.

| Punt | Stand |
| --- | --- |
| AN-1, AN-2, AN-3, AN-11, AN-12, AN-14 | gemerged in #805 |
| AN-4 | gemerged in #809 |
| AN-5 | gemerged in #820; op geen toestel gezien. Of gewone tekst op breedbeeld even groot moet zijn als op Apple is een keuze voor later ([VOOR-MICHEL](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md#nu)) |
| AN-6a (Persoon) | gemerged in #810 |
| AN-6b (vastlopen in de speler) | gemerged in #808 |
| AN-6c (Omlaag in Collectie) | gemerged in #812 |
| AN-6d (Collectie op Android TV, titelmenu) | gemerged in #818, met de inklappende kop op beide tv's (keuze van Michel, 25 december) |
| AN-6e (Aanvragen beheren, Seerr-meldingen) | gemerged in #816 |
| AN-6f (eerste inlog) | gemerged in #817; Michel koos op 25 december: Plex nu met alleen de QR-code, een korte code om over te typen later als aparte klus voor beide tv's ([DEC-230](../../DECISIONS.md#dec-xxx-android-vier-keuzes), aanvulling op punt 1) |
| AN-7 | gemerged in #807 |
| AN-8 | gemerged in #814, vervolg (de telefoon hoort de ontvanger) in #819; op geen toestel gezien |
| AN-9, AN-10 | gemerged in #811; volgens die PR is er nog niets uitgerold |
| AN-13 | gemerged in #804 |
| Korte code voor Plex op Android TV en Apple TV | gemerged in #826, voor beide tv's samen ([DEC-231](../../DECISIONS.md#dec-xxx-korte-plex-code-op-tv)); de tv vraagt na elke Plex-inlog eerst `Inloggen als <naam>?`. Alleen met een nagebootste Plex getoetst: wacht op de proefinlog van Michel ([VOOR-MICHEL](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md#nu)). Houdt deze uitgave niet op |
| Fase 4 | prompt klaar om te plakken: #817 en #818 staan op `main`, en de prompt zelf kwam mee met #824. Of de sleutel er nog is, weet Michel niet; de sessie kijkt dat na |
| Fase 5 | wacht op fase 4, op de proef van Michel en op de uitrol van de site; wanneer die mag, staat in rij E-04 van [de roadmap](../../ROADMAP.md). De privacypagina is bijgewerkt en gaat met die uitrol live, samen met de grens op het logboek van de webserver |

Twee fouten die bij dit werk opvielen maar niet van Android zijn, gingen apart: #813 (bibliotheken
opnieuw laden) en #815 (iCloud niet op de hoofdthread), allebei A-01 en gemerged. Restpunten voor later
staan in de [lijst voor na de release](../../unified-2026-closure.md#voor-na-de-release).

## Doel

Eén ondertekende APK met alles wat op `main` staat, voor Android TV, telefoon en tablet, op de
bestaande plek: de niet-gelinkte pagina `pleya.app/install`. De knop daar gaat via
`/get/android-tv` naar `pleya-latest.apk` op de NAS (`website/README.md`, "TV download and
counter"). Wie de vorige versie heeft, installeert er overheen zonder gegevens te verliezen.

Google Play en Amazon horen niet bij dit plan. De fastlane-lane in `android/fastlane/Fastfile`
komt uit het oorspronkelijke project, gaat naar Play-productie en wordt niet gebruikt.

## Waar we staan

- De app-code is gedeeld. Van de nagelopen schermen volgt Android TV vaak de tvOS-vorm, de telefoon
  de nieuwe telefoonschermen en de tablet nog de oude opbouw. Dat overzicht is niet volledig:
  `isAppleTV()` staat op ruim honderd plekken, onder meer in de afspeellijst, het zoeken en de
  bovenbalk. Hoeveel Android TV echt mist, zegt pas de dekkingskaart (AN-13).
- CI bouwt een debug-APK. Een ondertekende release-APK en een Android-toestel zitten in geen enkele
  controle. Pleya Verify kent geen Android.
- De downloadpagina bestaat sinds 2 oktober 2026 en noemt een bestand van 245 MB. Welke versie er
  nu staat en met welke sleutel, is vanuit de repo niet te zien.

## Fase 1: klaarmaken om uit te geven (code, cloud)

Alles wat moet kloppen voordat een build zin heeft. Elk punt met een test die zonder de fix faalt.

| Nr | Wat | Waarom | Waar |
| --- | --- | --- | --- |
| AN-1 | Een release zonder sleutelbestand stopt met een duidelijke fout | Nu bouwt hij door zonder ondertekening; het commentaar belooft iets anders | `android/app/build.gradle.kts`, `buildTypes.release` |
| AN-2 | Telefoons niet als tablet behandelen | De maat deelt door de schermdichtheid. Een toestel van 384 x 853 op 1,875 komt op 7,9 en krijgt de tabletopbouw. Op Android wordt de kortste zijde vanaf 600 de grens | `lib/utils/platform_detector.dart`, `isTablet` |
| AN-3 | Zoeken met spraak zichtbaar op Android 11 en nieuwer | De app vraagt of er een spraakherkenner is, maar het manifest meldt die vraag niet aan. Waarschijnlijk blijft de knop daardoor weg | `AndroidManifest.xml`, `<queries>` |
| AN-4 | Tokens niet mee in de Android-back-up | `allowBackup` staat niet uit. Beveiligingsgevoelig: eigen aanvalsgerichte review | `AndroidManifest.xml` |
| AN-5 | Ondertitelgrootte na terugval van ExoPlayer naar mpv | Nagebootst met rode tests en hersteld, ook bij ExoPlayer zelf: omgezette tekst volgt de gekozen grootte vanaf de start en na een terugval. Gelijk aan Apple (PLR-SUBKIND-1222) houdt ASS met eigen opmaak de grootte van de maker, tenzij ASS-overschrijving op Force of Strip staat; dat wijzigt het oude gedrag, waarbij die na een aanpassing tijdens het kijken meeschaalde. Open: toestelcontrole, en of gewone tekst op breedbeeld even groot moet zijn als op Apple (nu kleiner, [CHANGELOG](../../CHANGELOG.md)) | `player_android.dart`, `subtitle_override_coordinator.dart`, `ExoPlayerPlugin.kt`, `AssHandler.kt` |
| AN-6 | Schermen die Android TV mist gelijktrekken met Apple TV | Zeker zijn persoon, collectie en eerste inlog; de rest volgt uit de dekkingskaart, die dus eerst komt. Alleen openzetten waar het scherm met de afstandsbediening te bedienen is, met beeldbewijs volgens de UI-regels | `actor_media_screen.dart`, `collection_detail_screen.dart`, `auth_screen.dart` |
| AN-7 | Knoppen die op Android niets kunnen, verbergen | Pleya Fly op Android TV zoekt alleen Apple-toestellen. Eerst nagaan of iets ervan werkt | `tv_video_tab.dart`, `track_chapter_controls.dart` |
| AN-8 | Ingang voor Companion Remote op de telefoon | De enige gevonden ingang zit in de oude startpagina. Eerst nagaan of de functie op een Android-telefoon werkt | `discover_screen.dart` |

## Fase 2: weten dat er een nieuwe versie is

- AN-9: naast de APK komt een klein bestand met versie, buildnummer, grootte en SHA-256. De app
  vergelijkt op buildnummer en verwijst naar de installatiepagina. De huidige controle kijkt naar
  GitHub-releases, die er niet zijn, en vergelijkt geen buildnummers.
- AN-10: de pagina toont versie, datum en grootte uit datzelfde bestand in plaats van een vast
  getal, en noemt ook telefoon en tablet.
- De melding werkt pas vanaf de eerste versie die deze controle bevat. Wie nu de oude app heeft,
  krijgt er geen; die moet zelf naar de pagina.
- Automatisch installeren vanuit de app hoort hier niet bij.

## Fase 3: bewijs zonder toestel

- AN-11: een CI-taak die een release-APK bouwt met een wegwerpsleutel, zodat releasefouten eerder
  opvallen. Geen geheimen, geen upload.
- AN-12: de vier bestaande Kotlin-tests in CI, en tests voor de Android-takken uit fase 1.
- AN-13: dekkingskaart voor Android en Android TV per scherm. Dit is het Android-deel van REG-01 en
  komt vóór AN-6.
- AN-14: `.github/workflows/build.yml` kan ook een release-APK maken, met een sleutel uit GitHub en
  één bestand per processortype. Die route levert niets aan de downloadpagina. Opschrijven in
  `docs/release-baseline.md`, zodat niemand zo'n bestand daar neerzet.

## Fase 4: bouwen en neerzetten (lokale sessie op de Mac)

De prompt is [`android-fase-4-zonder-michel.md`](../2026-12-21-pleya-afmaken/prompts/android-fase-4-zonder-michel.md),
nu te gebruiken. In deze volgorde, en elke stap moet slagen voor de volgende begint:

1. Van de APK die nu op de NAS staat, alleen lezen: pakket-id, versiecode, processortypen,
   vingerafdruk van het certificaat en SHA-256. Staat er geen APK, of een met een testsleutel:
   stoppen en melden.
2. Nagaan of de sleutel op de Mac dezelfde vingerafdruk geeft. **Anders of afwezig: stoppen.** Geen
   nieuwe sleutel maken; een andere sleutel dwingt iedereen de app te verwijderen. De sleutel en
   wachtwoorden komen nooit in beeld, log of repo.
3. Eén universele APK bouwen vanaf een vaste commit op `main`, met
   `--dart-define=ENABLE_ANDROID_UPDATE_CHECK=true`. Zonder die vlag meldt deze versie later nooit dat
   er een nieuwe is. Universeel, omdat er één bestand wordt
   aangeboden en sommige tv-kastjes 32-bits zijn.
4. **De gebouwde APK zelf** controleren, niet alleen het sleutelbestand: zelfde pakket-id, zelfde
   vingerafdruk als de oude, en een hogere versiecode. Een oude APK per processortype kan een
   duizendtal hoger genummerd zijn. Klopt een van de drie niet: stoppen.
5. Op een emulator voor telefoon en voor Android TV: schoon installeren, en over de oude APK heen
   bijwerken met behoud van instellingen. Starten, bladeren met de pijltjes, een testfilm uit een
   testbron, en de ondertitelproeven van #820 met zelfgemaakte bestanden. Geen inlog van Michel. Past de oude APK niet op het processortype van de emulator, dan
   staat het bijwerken open voor fase 5.
6. Klaarzetten als `pleya-kandidaat-<buildnummer>.apk` naast de huidige met
   `scripts/android_apk_publish.sh` (`voorbereiden`, uploaden, `klaarzetten`; zie
   [`website/README.md`](../../../website/README.md#android-version-file)). Dat controleert de SHA-256
   op de NAS. `pleya-latest.apk` blijft de oude en niemand krijgt een melding.

## Fase 5: proef door Michel, daarna openzetten

**Waarom eerst een proef.** Android installeert geen lagere versie over een hogere. Wie een slechte
versie heeft binnengehaald, kan alleen terug door de app te verwijderen en raakt dan zijn inlog en
instellingen kwijt. Het oude bestand terugzetten op de pagina helpt alleen wie nog niet bijwerkte.

1. Michel installeert de kandidaat op één Android TV en één telefoon over de oude versie heen, en
   kijkt of hij ingelogd blijft en een film speelt. Van
   Michels kant is dat het enige wat vóór het openzetten nodig is.
2. Eerst moet voldaan zijn aan de voorwaarde voor uitrol in rij E-04 van
   [de roadmap](../../ROADMAP.md); tot dan gaan de site en de APK niet open. Daarna leest de sessie de drie gegevens uit fase 4 stap 4 en de SHA-256 opnieuw, zet de
   site met de regel voor het versiebestand live als dat nog niet zo is, en draait
   `scripts/android_apk_publish.sh openzetten <buildnummer> --huidig <versiecode van de oude APK>`.
   Dat bewaart de oude APK in het archief buiten de site, wisselt de naam en schrijft daarna pas het
   versiebestand. Nooit met de hand hernoemen. Ze downloadt via de gewone
   knop en vergelijkt.
3. Versie en resultaat vastleggen in `docs/RELEASES.md` en `docs/qa/`.
4. De uitgebreide ronde hoort bij de grote acceptatieronde: 4K, HDR, een omgezette film, ondertitels
   in drie groottes, de terugknop en een download. Tot dan heet de build een testversie, zoals de
   pagina nu ook zegt.

## Bewust niet in dit plan

- **Meldingen op Android.** Er is niets voor gebouwd. Het vraagt een Google-dienst of een open
  alternatief, een uitbreiding van Pleya Server en een account van Michel. Eigen besluit.
- **Casten naar Chromecast.** Bestaat niet in Pleya; nieuwe functie.
- **Tablet-startpagina en het nieuwe spelerpaneel, de nieuwe profielkeuze en de Studio-kop op de
  Android-telefoon.** De functies werken; de vormgeving is op iPhone gericht en vraagt een
  ontwerpkeuze.
- **Vloeibaar glas, AirPlay, iCloud, Top Shelf en Big P** blijven Apple.
- **Doorspoelen naar het hervatpunt bij omgezette films.** Wacht op een meting op een toestel
  (S18.3-START).

## Risico's

- **De sleutel is onvindbaar of anders.** Dan kan er geen bijwerking uit. Dat is het eerste wat de
  Mac-sessie nagaat, voordat er iets wordt gebouwd.
- **De downloadlink is niet geheim.** Het volledige pad staat in deze openbare repo
  (`website/download_counter.py`), en `/get/android-tv` verwijst er voor iedereen naar door. De
  pagina is dus alleen niet-gelinkt. Voorstel: dat zo accepteren en het niet langer geheim noemen.
- **Er komen geen crashrapporten binnen.** Fouten bij testers zien we alleen als zij ze melden.

## Plaats in de roadmap

- **Reden:** alle uitgaven sinds oktober gingen alleen naar Apple; Android heeft geen actuele build.
- **Stroom:** app. De roadmap staat per stroom één bouwklus tegelijk toe, dus de punten gaan na
  elkaar. De eerste is AN-13, dan fase 1, 3 en 2.
- **Wat ervoor wijkt:** de speler (A-11 en A-12) en de restpunten van A-09 schuiven op tot fase 1
  tot en met 3 klaar zijn. A-03 en A-04 zijn al gemerged. Het bewijs dat voor A-02 nog open staat
  loopt gewoon door en gaat voor als het een fout oplevert, net als elke hotfix. Michel ging op
  24 december 2026 met die volgorde akkoord.
- **Afhankelijk van:** niets van Pleya Server, dus niet van bundel 2 of 3. Wel van het sleutelbestand.
- **Verhouding tot REG-01:** AN-13 vult de rijen voor Android en Android TV; de rest van REG-01 blijft.

## Klaar

Klaar als `pleya.app/install` de nieuwe APK geeft, die met dezelfde sleutel is ondertekend, op de
twee toestellen van Michel over de oude heen is geïnstalleerd, en in `docs/RELEASES.md` staat. De
uitgebreide toestelronde blijft daarna open.

Unified impact: AN-2, AN-6, AN-7 en AN-8 raken gedeelde schermen. iOS en tvOS veranderen niet, behalve
wat Michel op 24 december 2026 na het akkoord op dit plan apart goedkeurde
([DEC-230](../../DECISIONS.md#dec-xxx-android-vier-keuzes)): drie benoemde fouten die op beide tv's zitten worden ook op Apple TV
hersteld (K9), en volgens de aanvulling van dezelfde dag ook elke andere plek waar de bediening op
beide tv's vastloopt, Collectie krijgt op beide tv's het volledige titelmenu (K10), en de rij Companion Remote
komt ook op de iPhone (K4). Bestaande tests blijven, tenzij een van deze besluiten ze raakt.
