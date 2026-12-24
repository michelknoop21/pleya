# Plan: Android en Android TV bijwerken en uitleveren

Roadmap: A-27. Opdracht van Michel, 24 december 2026: "Doe maar een plan om die helemaal bij
tewerken tot aan de build op de afgesproken download locatie".

**Stand van dit document:** voorstel. Bouwen begint na Michels akkoord. Gelezen op `main`
`4e96d2cee`; er is niets gebouwd en niets op een toestel gezien.

## Doel

Eén ondertekende APK met alles wat op `main` staat, voor Android TV, telefoon en tablet, op de
bestaande plek: de niet-gelinkte pagina `pleya.app/install`. De knop daar gaat via
`/get/android-tv` naar `pleya-latest.apk` op de NAS (`website/README.md`, "TV download and
counter"). Wie de vorige versie heeft, installeert er overheen zonder gegevens te verliezen.

Google Play en Amazon horen niet bij dit plan. De fastlane-lane in `android/fastlane/Fastfile`
komt uit het oorspronkelijke project, gaat naar Play-productie en wordt niet gebruikt.

## Waar we staan

- De app-code is gedeeld. Wat sinds oktober voor iOS en tvOS is gebouwd, zit voor het grootste deel
  ook in Android: Android TV volgt meestal de tvOS-schermen, de telefoon de nieuwe
  telefoonschermen, de tablet nog de oude opbouw.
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
| AN-5 | Ondertitelgrootte na terugval van ExoPlayer naar mpv | De fix voor omgezette ondertitels werkt niet na een terugval. Eerst reproduceren in een test | `subtitle_override_coordinator.dart`, `player_android.dart` |
| AN-6 | Persoon, collectie en eerste inlog op Android TV gelijk aan Apple TV | Die drie kregen alleen op Apple TV de nieuwe vorm. Alleen openzetten waar het scherm met de afstandsbediening te bedienen is | `actor_media_screen.dart`, `collection_detail_screen.dart`, `auth_screen.dart` |
| AN-7 | Knoppen die op Android niets kunnen, verbergen | Pleya Fly op Android TV zoekt alleen Apple-toestellen. Eerst nagaan of iets ervan werkt | `tv_video_tab.dart`, `track_chapter_controls.dart` |
| AN-8 | Ingang voor Companion Remote op de telefoon | De enige gevonden ingang zit in de oude startpagina | `discover_screen.dart` |

## Fase 2: weten dat er een nieuwe versie is

- AN-9: naast de APK komt een klein bestand met versie, buildnummer, grootte en SHA-256. De app
  vergelijkt op buildnummer en verwijst naar de installatiepagina. De huidige controle kijkt naar
  GitHub-releases, die er niet zijn, en vergelijkt geen buildnummers.
- AN-10: de pagina toont versie, datum en grootte uit datzelfde bestand in plaats van een vast
  getal, en noemt ook telefoon en tablet.
- Automatisch installeren vanuit de app hoort hier niet bij.

## Fase 3: bewijs zonder toestel

- AN-11: een CI-taak die een release-APK bouwt met een wegwerpsleutel, zodat releasefouten eerder
  opvallen. Geen geheimen, geen upload.
- AN-12: de vier bestaande Kotlin-tests in CI, en tests voor de Android-takken uit fase 1.
- AN-13: dekkingskaart voor Android en Android TV per scherm, als deel van REG-01.

## Fase 4: bouwen en neerzetten (lokale sessie op de Mac)

Een eigen prompt in deze map, geschreven zodra fase 1 en 2 gemerged zijn. In deze volgorde, en elke
stap moet slagen voor de volgende begint:

1. Van de APK die nu op de NAS staat, alleen lezen: buildnummer, vingerafdruk van de sleutel en
   SHA-256.
2. Het sleutelbestand op de Mac vergelijken met die vingerafdruk. **Ander of geen sleutelbestand:
   stoppen.** Geen nieuwe sleutel maken; een andere sleutel dwingt iedereen de app te verwijderen.
   De sleutel en wachtwoorden komen nooit in beeld, log of repo.
3. Eén universele APK bouwen vanaf een vaste commit op `main`, met een hoger buildnummer dan de
   oude. Universeel, omdat er één bestand wordt aangeboden en sommige tv-kastjes 32-bits zijn.
4. Op een emulator voor telefoon en voor Android TV: schoon installeren, en over de oude APK heen
   bijwerken met behoud van instellingen. Starten, bladeren met de pijltjes, een testfilm uit een
   testbron. Geen inlog van Michel.
5. De oude APK bewaren onder een eigen naam met buildnummer. Dan de nieuwe onder een tijdelijke naam
   uploaden, de SHA-256 op de NAS controleren en pas daarna de naam wisselen.
6. Via de gewone knop downloaden, SHA-256 vergelijken en de teller nakijken. Klopt er iets niet, dan
   de oude terugzetten.
7. Versie en resultaat vastleggen in `docs/RELEASES.md` en `docs/qa/`.

## Fase 5: toestelronde (Michel)

Een emulator bewijst geen 4K, HDR, Dolby, echte afstandsbediening of een traag kastje. Op één
Android TV en één telefoon: inloggen, een 4K-film, een omgezette film, ondertitels in drie groottes,
de terugknop, een download, en bijwerken over de vorige versie. Hoort bij de grote
acceptatieronde; tot dan heet de build een testversie, zoals de pagina nu ook zegt.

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

## Volgorde en klaar

Fase 1 en 3 kunnen naast elkaar; fase 2 raakt de website en volgt. Alle code gaat via gewone PR's
met review. Raakt geen Pleya Server, dus wacht niet op bundel 2 of 3.

Klaar als `pleya.app/install` de nieuwe APK geeft, die met dezelfde sleutel is ondertekend, op de
emulators over de oude heen is geïnstalleerd, en in `docs/RELEASES.md` staat. De toestelronde
blijft daarna open bij Michel.

Unified impact: AN-2, AN-6 en AN-7 raken gedeelde schermen; iOS en tvOS mogen niet veranderen en
houden hun bestaande tests.
