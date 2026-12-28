# Spec audioboeken: product, bron, formaten, afspelen en voortgang

Roadmap: D-04. Bundel AB1 uit het [plan](PLAN.md#spoor-4-audioboeken). Datum: 28 december 2026.
Status: **spec, niet gereviewd, niet geaccepteerd.** Dit document geeft geen bouwrecht en opent geen
venster.

Gelezen op `origin/main` `a36b2b976`.

**Grenzen.** `docs/pleya-protocol/v1/openapi.yaml` is niet gewijzigd. Er is geen code, geen migratie
en geen fixture gewijzigd. De masterlijst is niet gewijzigd. Er is niets gebouwd en niets gemeten.

**De volgorde is strikt** ([roadmap, Audiobooks](../../ROADMAP.md#audiobooks)): eerst deze spec
(D-04), dan het ontwerp (D-05, bundel AB2), dan de bouw (D-06, bundel AB3).

- Het ontwerp vraagt het akkoord van Michel voor er gebouwd wordt. Dat akkoord is er niet.
- Elke toevoeging aan het protocol vraagt een eigen venster. Dat venster opent Michel. Het is niet
  geopend en dit document vraagt er niet om.
- Een antwoord in [ANTWOORDEN](ANTWOORDEN.md) geeft richting, geen toestemming
  ([harde grens 8](PLAN.md#harde-grenzen)).

**Vaste uitgangspunten.** Ze komen uit [ANTWOORDEN](ANTWOORDEN.md#e-books-en-audioboeken-15). Het zijn
werkaannames van de regie ([DEC-240](../../DECISIONS.md#dec-xxx-open-vragen-beantwoord-door-de-regie)),
niet apart door Michel bevestigd. Hij kan elk punt terugdraaien door het nummer te noemen.

| Uitgangspunt | Antwoord |
| --- | --- |
| Alleen de eigen Pleya Server is de bron. Geen koppeling met een bestaande audioboekenserver | Boek 12 |
| Afspeelsnelheid en slaaptimer in de eerste versie. Bladwijzers later | Boek 13 |
| De plek in de app is onder Boeken | Boek 14 |
| De spec mag nu geschreven worden | Boek 15 |
| Audio zit niet in golf 1 van boeken | Onderzoek 1 |

**Voorwaarden die nog niet vervuld zijn.** Waar dit document ervan uitgaat, is het een voorwaarde en
geen feit.

| Voorwaarde | Bij wie | Stand |
| --- | --- | --- |
| Het boekenvoorstel (werk, editie, bestand; leespositie) is geaccepteerd en het boekenvenster is open | Michel, na de meting op echte toestellen | Niet genomen |
| Boek 1 en Boek 4 bevestigd | Michel | Niet bevestigd |
| De boekencatalogus (B3) en de leespositie (B7) zijn gebouwd | de bouw, na het venster | Niet gebouwd |
| Hoofdstukken uit een bestand lezen op de server (serverbundel 8) | de bouw | Niet gebouwd |
| Een onafhankelijke review van deze spec | een stoel die haar niet schreef | Niet gedaan |
| Het ontwerp AB2, met akkoord van Michel voor de bouw | Michel | Niet gedaan |
| Een eigen venster voor audioboeken | Michel | Niet geopend |

## Hoe dit te lezen

- **[code]**: zelf nagekeken in code op de commit hierboven. Bestand en symbool staan erbij.
- **[doc]**: gelezen in een document. Niet in code getoetst.
- **[voorstel]**: mijn eigen ontwerp of afleiding. Geen besluit.

Wat niet is gedaan: geen tests, geen builds, geen proef met een audiobestand, geen meting op een
toestel. Getallen zijn een voorstel. Vaktermen staan onder [Woorden](PLAN.md#woorden) in het plan.

## 1. Doel en omvang

**Doel.** Wie audioboeken op zijn eigen Pleya Server zet, kan ze in Pleya vinden onder Boeken,
beluisteren, en op een ander toestel verdergaan waar hij was.

### 1.1 Wat de eerste versie wel en niet doet

**[voorstel]**

| Wel | Niet in de eerste versie |
| --- | --- |
| Audioboeken uit een boekenbibliotheek op Pleya Server | Een andere bron dan Pleya Server |
| Een bestand met hoofdstukken, of een map met losse bestanden | Bestanden met kopieerbeveiliging (nooit) |
| Titel, makers, voorlezer, reeks en cover uit het bestand en de map | Gegevens van internet |
| Afspelen, pauzeren, spoelen, overslaan in seconden | Bladwijzers en notities |
| Hoofdstuklijst, vorig en volgend hoofdstuk | Offline luisteren in de app |
| Afspeelsnelheid met behoud van toonhoogte | Meelezen: tekst en audio aan elkaar gekoppeld |
| Slaaptimer, ook "tot einde hoofdstuk" | Statistieken en luistergeschiedenis |
| Positie per gebruiker, hervatten op een ander toestel | Bladeren in de auto (CarPlay, Android Auto) |
| Luisteren met vergrendeld scherm op iPhone en iPad | Omzetten van audio op de server |
| Zoeken en sorteren via de boekenlijst | Een eigen bestemming naast Boeken |

Zoeken, sorteren en filteren volgen de boekenlijst uit het boekenvoorstel. Deze spec voegt een
keuze toe: alles, lezen of luisteren. Meer filters beslist het ontwerp.

### 1.2 Per platform

**[voorstel]** De plek is onder Boeken. Een platform kan dus pas audioboeken tonen als het de
bestemming Boeken heeft. Die volgorde komt uit het plan **[doc]**: eerst browser, iPhone en iPad,
daarna Android en de Mac (B12), geen lezer op tv in golf 1.

| Platform | Eerste versie | Reden |
| --- | --- | --- |
| iPhone | Ja | Boeken komt hier eerst (B9). De app speelt hier al door met vergrendeld scherm (hoofdstuk 5) |
| iPad | Ja | Zelfde code als de iPhone |
| Pleya Web | Ja | Boeken komt hier eerst (B5). Een browser speelt deze formaten zelf af. Dat is een aanname; de proef bevestigt het |
| Mac | Ja, als tweede stap | De speler is dezelfde als op de iPhone. De bestemming Boeken komt op de Mac pas met B12. Tot dan luister je op de Mac in Pleya Web |
| Android (telefoon, tablet) | Ja, als tweede stap | De bestemming Boeken komt met B12. Doorspelen op de achtergrond is hier nieuw werk en moet eerst op een echt toestel bewezen zijn |
| Apple TV | Later, eigen besluit | Er is op tv geen bestemming Boeken in golf 1. De speler zou het kunnen; de plek ontbreekt. Een ontwerp voor tv hoort bij dat latere besluit |
| Android TV | Later, eigen besluit | Zelfde reden als Apple TV |

Het ontwerp AB2 tekent alleen de platforms waar het komt. Wil Michel tv eerder, dan is dat een
keuze voor hem, want het raakt het antwoord op Boek 6.

## 2. Formaten

**[voorstel]** Er wordt niets omgezet. De server levert het bestand zoals het is. De eerste versie
neemt daarom alleen formaten aan die app en browser zelf afspelen.

| Vorm | Extensies | Hoofdstukken | Eerste versie |
| --- | --- | --- | --- |
| Een bestand met hoofdstukken | `.m4b` | Uit het bestand | Ja |
| Een map met losse bestanden | `.mp3`, `.m4a` | Een bestand is een hoofdstuk, in volgorde van schijfnummer, tracknummer en dan de naam | Ja |
| Een enkel groot bestand zonder hoofdstukken | `.mp3`, `.m4a`, `.m4b` | Een hoofdstuk: het hele boek | Ja, zie hieronder |
| Een hoofdstukkenlijst ernaast | `.cue` | Tijden en namen uit de lijst | Ja, alleen het eenvoudige geval, zie hieronder |
| Andere audioformaten | `.flac`, `.ogg`, `.opus`, `.aac`, `.wav`, `.wma` | n.v.t. | Nee. Niet onderzocht; later, met een eigen besluit |
| Audible | `.aax`, `.aa` | n.v.t. | Nooit |
| Elk bestand met kopieerbeveiliging | onder meer een beveiligde `.m4b` of `.m4p` | n.v.t. | Nooit |

De extensies van `.m4b`, `.mp3`, `.m4a`, `.aax` en `.aa` komen uit het
[boekenonderzoek](BOEKEN-ONDERZOEK.md#formaten-en-extensies) **[doc]**. De rest van de tabel is
**[voorstel]**.

**Herkennen op inhoud.** De scanner kijkt naar wat het bestand is, niet alleen naar de extensie,
zoals het boekenvoorstel dat voor boeken doet **[doc]**. Een `.m4a` met een geluidsvorm die de
browser niet afspeelt wordt herkend en getoond, maar niet aangeboden om af te spelen waar het niet
kan. Welke geluidsvormen dat zijn stelt de proef vast (hoofdstuk 9).

**Een enkel groot bestand zonder hoofdstukken.** Het is een boek met een hoofdstuk. De server knipt
niet en raadt geen hoofdstukken uit stiltes. De luisteraar heeft de tijdbalk, overslaan in seconden,
en de slaaptimer op tijd. "Tot einde hoofdstuk" betekent dan: tot het einde van het boek, en de app
zegt dat erbij.

**Cue-bestanden.** Advies: de eerste versie leest een `.cue` alleen in het eenvoudige geval. Het
staat in dezelfde map, heeft dezelfde naam als een enkel audiobestand, en levert alleen begintijden
en namen van hoofdstukken. De server volgt nooit een pad uit het cue-bestand. Een cue dat naar meer
bestanden wijst, of dat niet past bij de lengte van het bestand, wordt overgeslagen en dat staat in
het logboek. Reden voor dit advies: het is de enige manier om een groot bestand zonder hoofdstukken
toch hoofdstukken te geven, zonder iets aan het bestand te veranderen. De vorm op de lijn is gelijk
aan die van andere hoofdstukken. Schuift cue naar later, dan verandert het contract niet.

**Kopieerbeveiliging.** Herkennen, melden, niet openen. De server ontsleutelt nooit en haalt nooit
een beveiliging weg **[doc]** DEC-149 en het boekenvoorstel, 3.2. Een beveiligd bestand staat in de
lijst met de markering "beveiligd", zodat duidelijk is waarom het er is en niet speelt. Voorstel
voor de tekst: "Dit audioboek is beveiligd. Pleya kan het niet afspelen." De definitieve tekst hoort
bij het ontwerp. Hoe de server een beveiligd audiobestand herkent zonder iets te ontsleutelen is
niet uitgeprobeerd; de bouw legt het vast met een test.

## 3. Model

### 3.1 Werk, editie, bestand

**[voorstel]** Een audioboek is geen nieuw soort ding. Het is een **editie** van een werk, naast
een leeseditie. Dat volgt het
[boekenvoorstel, 2.2](BOEKEN-VENSTERVOORSTEL.md#22-de-drie-lagen-voor-boeken) **[doc]**.

| Laag | Voor een audioboek |
| --- | --- |
| Werk | Het boek als titel: een kaart in de lijst. Een werk kan een leeseditie hebben, een luistereditie, of beide |
| Editie | De luistereditie: een opname met een voorlezer, een taal, een totale duur en een hoofdstuklijst. Hier hangt de positie aan |
| Bestand | Een audiobestand. Een luistereditie heeft een of meer bestanden, in een vaste volgorde |

Wat dit toevoegt aan het boekenvoorstel:

- Een editie krijgt een soort: lezen of luisteren.
- Een bestand krijgt een volgnummer binnen de editie en een duur.
- Een luistereditie krijgt een hoofdstuklijst. Elk hoofdstuk heeft een naam, een begintijd op de
  tijdlijn van de hele editie, en het bestand waarin het begint.
- De rol voorlezer komt bij de rollen van makers. Het onderzoek noemt die rol al **[doc]**.

**Geen eigen bibliotheeksoort.** Advies: een luistereditie staat in een bibliotheek van de soort
`books`. Reden: in het boekenvoorstel hoort een werk bij precies een bibliotheek **[doc]** 2.3 punt
6. Een werk met een leeseditie en een luistereditie kan dus alleen bestaan als beide in dezelfde
bibliotheek staan. Een eigen soort zou die koppeling onmogelijk maken. Een bibliotheek mag wel
alleen audioboeken bevatten. De grens uit DEC-128 blijft: de tabellen voor film en serie blijven
voor film en serie **[doc]**.

### 3.2 Van een map naar een boek

**[voorstel]** De regels, in volgorde. Bij twijfel kiest de scanner voor los, zoals in het
boekenvoorstel.

1. Een enkel audiobestand in een map, of los in de bibliotheek, is een luistereditie.
2. Een map met meer audiobestanden en geen submappen met audio is een luistereditie. De volgorde is
   schijfnummer, dan tracknummer, dan de naam in natuurlijke volgorde (2 komt voor 10).
3. Submappen die alleen een deel aanduiden (een schijf of een deel met een nummer) horen bij dezelfde
   editie. De volgorde is eerst de submap, dan het bestand.
4. Staan er in een map bestanden met verschillende boektitels in de tags, dan wordt er per titel een
   editie gemaakt.
5. Meer `.m4b`-bestanden in een map zijn elk een eigen editie, tenzij de tags dezelfde boektitel
   noemen en een doorlopende nummering hebben. Dan zijn het delen van een editie.
6. Een luistereditie komt bij een bestaand werk op genormaliseerde titel plus eerste maker, binnen
   dezelfde bibliotheek. Zonder maker wordt nooit op titel samengevoegd. Dit is de regel van het
   boekenvoorstel **[doc]** 2.3 punt 6.
7. Een bijbestand naast het boek kan een groepering afdwingen of verbreken. De vorm legt de bouw
   van de boekencatalogus vast **[doc]**.

### 3.3 Identiteit

Nooit het pad. De regels zijn die van het
[boekenvoorstel, 2.3](BOEKEN-VENSTERVOORSTEL.md#23-identiteit) **[doc]**:

- Werk, editie en bestand hebben elk een eigen id van de server.
- Een bestand houdt zijn id bij hernoemen en verplaatsen binnen de bibliotheek. De herkenning is
  grootte plus gedeeltelijke hash; de volledige hash loopt als achtergrondtaak.
- Een map hernoemen verandert dus niets aan de editie of de positie.
- Een verdwenen editie gaat eerst naar de prullenbak en houdt haar gegevens en posities.

Twee dingen zijn bij audio anders dan bij een boek, en het venstervoorstel moet ze toetsen:

- **Tags bewerken verandert het bestand.** Dat komt bij audioboeken vaak voor. Het pad blijft
  gelijk, dus het bestand houdt zijn id. Zijn vingerafdruk wordt wel anders. Wat dat voor de positie
  betekent staat in [4.3](#43-een-vervangen-bestand).
- **Audiobestanden zijn groot.** Een volledige hash kost een leesronde per bestand. Hoe zwaar dat is
  op een grote verzameling is niet gemeten.

### 3.4 Metadata uit tags

**[voorstel]** De rangorde is die van het boekenvoorstel **[doc]** 2.5, van hoog naar laag: een
bijbestand naast het boek, gegevens in het bestand, map en bestandsnaam. Er is in de eerste versie
geen bewerkroute en geen bron van internet.

| Gegeven | Uit de tags | Terugval |
| --- | --- | --- |
| Titel van het werk | De albumtitel | De mapnaam, of de bestandsnaam bij een los bestand |
| Makers | De albumartiest, anders de artiest | Geen. Zonder maker blijft het veld leeg |
| Voorlezer | Een eigen veld voor de voorlezer als het bestand dat heeft | Geen. Er wordt niet geraden |
| Reeks en volgnummer | Een eigen veld voor reeks als het bestand dat heeft | De mapstructuur, als die eenduidig is |
| Taal, uitgever, jaar | De overeenkomstige velden | Geen |
| Naam van een hoofdstuk | De hoofdstuknaam in het bestand, of de titel van de track | "Hoofdstuk" met het volgnummer |
| Duur | Gemeten door de server bij het inlezen | Geen |

Welke tagvelden precies gelden, en wat te doen met de gewoonte om de voorlezer in een veld voor een
andere rol te zetten, legt de bouw vast met voorbeeldbestanden die we zelf maken. Dat is niet
nagelezen.

### 3.5 Cover

**[voorstel]**

1. De afbeelding in het eerste bestand van de editie.
2. Anders een afbeelding in de map met een gangbare covernaam.
3. Anders geen cover; de app toont dan zijn gewone lege kaart.

De cover wordt een keer gemaakt en daarna bewaard, zoals het boekenvoorstel voor boeken eist
**[doc]** 6.5 punt 4. Een audiocover is meestal vierkant en een boekcover staand. Hoe een werk met
beide edities zijn kaart toont, beslist het ontwerp (hoofdstuk 9).

## 4. Voortgang

### 4.1 De regel

**[voorstel]** De positie is een tijd in de luistereditie, per gebruiker en per editie. Ze volgt
dezelfde regel als de leespositie in het
[boekenvoorstel, 4.5](BOEKEN-VENSTERVOORSTEL.md#45-pakket-f-leespositie-en-verder-lezen) na de
review. Die regel is die van
[DEC-183](../../DECISIONS.md#dec-183-p5-en-ps-15-vrijgegeven-voor-afronding-van-pleya-server-en-apps)
en het [P5-voorstel](../../pleya-server-p5-locator-proposal.md) **[doc]**:

- De server beslist op `base_revision`. Is die gelijk aan de actuele `revision`, dan wordt de
  schrijving toegepast. Anders niet, en het antwoord is de actuele staat met `applied: false`.
- **Geen "nieuwste klok wint".** De server beslist nooit op de klok van een toestel. De tijd van het
  toestel mag mee als hulpgegeven voor weergave, zoals in het boekenvoorstel.
- "Uitgeluisterd" zetten of wissen is een uitdrukkelijke handeling en volgt de regel voor
  `finished` uit P5.
- Krijgt de app `applied: false`, dan springt hij niet stil. Hij legt de luisteraar beide plekken
  voor.

Kijkstatus voor film en serie werkt op dezelfde manier **[code]** `Event.BaseRevision` en `Decide`
in `pleya_server/internal/watch/watch.go`. Een audioboek gebruikt die route niet: ze hoort bij de
tabellen voor film en serie.

**Geen tweede voortgangsroute.** Advies: de luisterpositie gebruikt de route en de vorm van de
leespositie. De plek wordt uitgedrukt als bestand binnen de editie, tijd binnen dat bestand, en
voortgang over de hele editie. Het onderzoek zegt dat het Readium Locator-model ook audio dekt
**[doc]**. P5 legt de vorm alleen vast voor een EPUB **[doc]**. Hoe de verwijzing naar een
audiobestand en de tijd er precies in staan, is een punt voor het venstervoorstel (hoofdstuk 9).

**Hoe vaak schrijven.** Bij pauze, bij stoppen, bij het wisselen van hoofdstuk, bij het afgaan van
de slaaptimer, en tijdens het spelen met een vaste tussenpoos (voorstel: 30 seconden). De grens per
sessie uit het boekenvoorstel geldt **[doc]** 6.5 punt 7.

### 4.2 Hervatten met een kleine terugsprong

**[voorstel]** Wie verder luistert, hoort eerst een paar seconden die hij al kende.

- Na een korte pauze: geen terugsprong.
- Na een pauze van meer dan een paar minuten, of bij verdergaan op een ander toestel: een kleine
  terugsprong (voorstel: 10 seconden; na meer dan een dag 30 seconden).
- De terugsprong gaat nooit voorbij het begin van het boek.
- **De bewaarde positie blijft de echte plek.** De terugsprong geldt alleen voor het starten. Er
  wordt pas weer geschreven als er echt geluisterd is. Zo loopt de plek niet achteruit bij telkens
  openen en sluiten.

De getallen zijn een voorstel. Het ontwerp en een luisterproef leggen ze vast.

### 4.3 Een vervangen bestand

De regel van P5 blijft **[doc]**: een positie hoort bij de vingerafdruk van het bestand dat de
speler open had. Is het bestand daarna vervangen, dan wordt een schrijving op de oude vingerafdruk
niet toegepast, zonder foutcode.

Voor audio **[voorstel]**:

- Is het bestand waar de plek in ligt ongewijzigd, dan is de plek exact, ook als een ander bestand
  van de editie is vervangen.
- Is dat bestand vervangen of zijn de tags bewerkt, dan valt de speler terug op de voortgang over de
  hele editie, met een melding. Bij audio is dat dichtbij: tags bewerken verandert de duur niet.
- Nooit stil naar het begin. "Uitgeluisterd" blijft staan.
- Zonder volledige hash is er geen vingerafdruk en wordt de plek nog niet bewaard. De speler mag
  starten en zegt dat erbij. Dat is het gevolg van P5 dat het boekenvoorstel ook noemt **[doc]**.
  Bij grote audiobestanden duurt dat langer dan bij een boek; zie de open vraag in hoofdstuk 9.

### 4.4 Geen koppeling tussen tekst en audio

In de eerste versie heeft de leeseditie haar eigen positie en de luistereditie de hare. Er wordt
niets omgerekend. Redenen:

- De positie hangt in het model aan de editie, niet aan het werk.
- Omrekenen op percentage klopt niet: een pagina tekst en een minuut audio lopen niet gelijk op
  **[doc]** boekenonderzoek, Voortgang.
- Een echte overdracht kan alleen met een boek waarin tekst en tijd aan elkaar gekoppeld zijn. Het
  onderzoek noemt dat een latere golf **[doc]**.
- Een verkeerde sprong is erger dan geen sprong.

De app mag op de detailpagina wel beide tonen: "gelezen tot" en "geluisterd tot".

## 5. Afspelen in de app

### 5.1 Wat er nu is

Alles **[code]**, in `lib/` tenzij anders vermeld.

| Onderwerp | Hoe het nu werkt | Bestand en symbool |
| --- | --- | --- |
| Speler | Een gedeelde spelerlaag. Op Apple en desktop is dat mpv; op Android ExoPlayer, met mpv als tweede kern | `Player` in `mpv/player/player.dart`; `PlayerNative` in `player_native.dart`; `PlayerAndroid` in `platform/player_android.dart`; `android/.../exoplayer/ExoPlayerPlugin.kt` |
| Spelerscherm | Een scherm, gebouwd voor video | `screens/video_player_screen.dart` en `screens/video_player/parts/` |
| Muziek | De app toont geen muziekbibliotheken en opent geen artiest, album of nummer. Er is geen muziekspeler | het filter in `LibrariesProvider` (`providers/libraries_provider.dart`); `utils/media_navigation_helper.dart`; `MediaKind.isMusic` in `media/media_kind.dart` |
| Afspeelsnelheid | `setRate` op de speler, van 0,25 tot 4. Een keuze in het instellingenblad van de speler en een standaardsnelheid in de instellingen | `Player.setRate`; `PlayerNative.setRate`; `widgets/video_controls/sheets/video_settings_sheet.dart`; `defaultPlaybackSpeed` in `services/settings_service.dart` |
| Slaaptimer | Een timer op tijd, en een stand "tot einde van de video" | `SleepTimerService` in `services/sleep_timer_service.dart`: `startTimer`, `armEndOfVideo`, `notifyVideoCompleted` |
| Hoofdstukken | Een model voor hoofdstukken bij video, en een hoofdstuklijst in het tv-paneel | `MediaChapter` in `media/media_source_info.dart`; `TvInfoPanelSubView.chapters` in `widgets/video_controls/tv_info_panel/tv_panel_types.dart` |
| Overslaan in seconden | Een instelling voor de kleine sprong, standaard 10 seconden | `seekTimeSmall` in `services/settings_service.dart` |
| Vergrendelscherm en bediening | Titel, cover, positie en snelheid gaan naar het systeem; afspelen, pauzeren, vorige, volgende en spoelen komen terug | `MediaControlsManager` in `services/media_controls_manager.dart`; het pakket `third_party/os_media_controls` |
| Achtergrondaudio op iPhone en iPad | De app mag audio op de achtergrond spelen. Bij vergrendelen speelt het geluid door | `UIBackgroundModes` met `audio` in `ios/Runner/Info.plist`; `iosBackgroundAudio` in `screens/video_player/parts/lifecycle.dart`; `AppleAudioSessionService` in `services/apple_audio_session_service.dart` |
| Achtergrond op Android en tv | De videospeler pauzeert als de app naar de achtergrond gaat | `shouldPauseForBackground` in `screens/video_player/parts/lifecycle.dart` |
| CarPlay en Android Auto | Er is geen CarPlay-app en geen bladerdienst voor Android Auto. Het pakket voor systeembediening noemt beide als plek waar de bediening kan verschijnen | geen treffer op een CarPlay-sjabloon in `ios/` en `lib/`; commentaar in `third_party/os_media_controls/lib/os_media_controls.dart` |
| Wachtrij | Een wachtrij voor afleveringen en afspeellijsten | `PlaybackStateProvider` in `providers/playback_state_provider.dart`; `MediaListPlaybackLauncher` in `services/media_list_playback_launcher.dart` |
| Downloads | Downloads van film en serie, met een lokale database | `DownloadManagerService` in `services/download_manager_service.dart`; `DownloadProvider` in `providers/download_provider.dart` |
| Afspelen vanaf Pleya Server | Een streamsessie per toestel, met het geheim in een kopregel en niet in het adres | `services/pleya_server_client/parts/stream_session.dart` en `parts/playback.dart` |
| Verbergen per profiel | Een profiel kan een bibliotheek verbergen | `HiddenLibrariesProvider` in `providers/hidden_libraries_provider.dart` |

### 5.2 Wat hergebruikt wordt en wat nieuw is

**[voorstel]** Er komt **geen tweede speler**. Een audioboek speelt op dezelfde spelerlaag als
video. Dat volgt de regel van de eigenaar: geen dubbele functionaliteit en niet meer bouwen dan
nodig. De roadmap zegt er wel bij: hergebruik alleen waar het contract echt past, en vervorm video
of boeken niet om een grens te vermijden **[doc]** D-06.

| Onderdeel | Hergebruik | Nieuw |
| --- | --- | --- |
| Spelerlaag | `Player` en zijn platformkernen, ongewijzigd | Niets |
| Snelheid | `Player.setRate` | Een eigen onthouden snelheid voor audioboeken, los van die voor video. Bewijs dat de toonhoogte gelijk blijft op elk platform |
| Slaaptimer | `SleepTimerService`, de timer op tijd | Een stand "tot einde hoofdstuk", naast de bestaande stand voor het einde van de video |
| Hoofdstukken | Het model `MediaChapter` | Een hoofdstuklijst voor telefoon en tablet, met vorig en volgend hoofdstuk |
| Overslaan in seconden | Spoelen op de speler; de knoppen voor de sprong op het vergrendelscherm bestaan in het pakket | Eigen waarden voor audioboeken (voorstel: 15 terug, 30 vooruit; het ontwerp beslist) |
| Vergrendelscherm | `MediaControlsManager` | De gegevens van een boek: titel, maker, hoofdstuk, cover. Sprongknoppen in plaats van vorige en volgende |
| Achtergrond op iPhone en iPad | Het bestaande gedrag | Bewijs op een echt toestel dat het ook voor een stream van alleen audio geldt |
| Achtergrond op Android | Niets vastgesteld | Doorspelen op de achtergrond. De rechten staan in het manifest **[code]** `FOREGROUND_SERVICE_MEDIA_PLAYBACK` in `android/app/src/main/AndroidManifest.xml`; of er een dienst is die dit voor de speler doet, is niet vastgesteld |
| Scherm | Bestaande bouwstenen voor knoppen en bladen | Een luisterscherm. Het videoscherm is voor beeld gebouwd |
| Meer bestanden in een editie | Niets vastgesteld | Doorspelen van het ene bestand naar het volgende, zonder hoorbare hapering. Een proef zegt of de spelerlaag dat kan |
| Wachtrij | Geen. De wachtrij is voor afleveringen en lijsten | Geen eigen wachtrij. De volgorde van bestanden in de editie is de volgorde |
| Voortgang | Het patroon met `base_revision` | Het schrijven van de luisterpositie, hoofdstuk 4 |
| Downloads | Niets in de eerste versie | Niets, hoofdstuk 7 |

**Snelheid met behoud van toonhoogte.** Sneller luisteren mag de stem niet hoger maken. De code
voor mpv verwijst naar het onderdeel dat het tempo aanpast **[code]** commentaar in
`mpv/player/audio_path_arbiter.dart` en `PlayerNative.setRate`. Of de toonhoogte op elk platform
hoorbaar gelijk blijft is niet vastgesteld, ook niet voor ExoPlayer en de browser. De bouw bewijst
het per platform met een luisterproef. Voorstel voor het bereik: 0,5 tot 3, in kleine stappen.

**Slaaptimer.** Vaste tijden en "tot einde hoofdstuk". Gaat hij af, dan pauzeert de speler en wordt
de positie geschreven. De bestaande dienst is gedeeld met video. Een wijziging daar krijgt dus ook
tests voor video.

**Blijven luisteren terwijl je door de app bladert** (een kleine speler onderaan) is een keuze voor
het ontwerp. De eerste versie kan zonder: een luisterscherm, en luisteren met het scherm vergrendeld.

### 5.3 Unified impact

Volgens [Unified-first](../../ROADMAP.md#unified-first):

- **Gedeelde eigenaar.** De spelerlaag, de systeembediening en de slaaptimer zijn gedeeld met video
  van elke koppeling. Audioboeken bouwen daarop en maken geen tweede pad.
- **Welke koppelingen.** Audioboeken komen alleen van Pleya Server (Boek 12, DEC-128 voor boeken
  **[doc]**). Plex, Jellyfin, Emby, de lokale map en Pleya Share leveren geen audioboeken en
  veranderen niet. Een audioboek dat op zo'n server in een muziekbibliotheek staat blijft buiten
  beeld, zoals nu.
- **Geen gefingeerde gelijkheid.** Er komt geen audioboek in de Unified-catalogus, in zoeken over
  alles of in de rijen op Home. De bestemming Boeken verschijnt alleen als de server de mogelijkheid
  meldt en er een zichtbare boekenbibliotheek is.
- **Bron en rechten.** De luisterpositie is per server en per gebruiker en wordt niet samengevoegd.
  Een bibliotheek die het profiel verbergt geeft geen bestemming, geen rij en geen zoekresultaat.
- **Bewijs.** Een bron: Pleya Server met een boekenbibliotheek. Gemengd: een profiel met Pleya
  Server en een andere koppeling, waar video van die andere koppeling blijft werken met snelheid,
  slaaptimer en vergrendelscherm.

## 6. Server en protocol

Alles in dit hoofdstuk is een **schets voor een later venstervoorstel**. Het is uitdrukkelijk
**additief**: er komt alleen iets bij, niets bestaands verandert. Het is geen contract en geen
verzoek om een venster. Namen zijn voorlopig. De toets blijft de zes regels uit
[hoofdstuk 3 van de specificatie](../../pleya-protocol-v1.md#3-versionering-en-compatibiliteit)
**[doc]**.

### 6.1 Wat dit vraagt bovenop het boekenvoorstel

**[voorstel]**

| # | Toevoeging | Vorm | Waarom |
| --- | --- | --- | --- |
| 1 | Een vlag `capabilities.audiobooks` | boolean; ontbreekt op elke oudere server | Een app toont luisteren alleen als de vlag waar is |
| 2 | De soort van een editie | optioneel veld op `BookEdition`; afwezig betekent lezen | Zo weet de app of een editie gelezen of beluisterd wordt |
| 3 | Luisteredities alleen op verzoek | een optionele parameter op de boekenlijst en het detail, pas te sturen bij de vlag | Een app die audio niet kent krijgt geen werk te zien dat hij niet kan openen |
| 4 | Nieuwe waarden voor `BookFile.format` | `m4b`, `mp3`, `m4a` | De enum is in het boekenvoorstel al veilig voor onbekende waarden **[doc]** |
| 5 | Een nieuwe waarde voor de rol van een maker | `narrator` | Idem; een onbekende rol wordt niet getoond **[doc]** |
| 6 | Volgnummer en duur op een bestand | optionele velden op `BookFile` | De volgorde en de tijdlijn van de editie |
| 7 | Totale duur en hoofdstuklijst op een editie | optionele velden op `BookEdition`; een hoofdstuk heeft naam, begintijd en bestand | De hoofdstuklijst en "tot einde hoofdstuk" |
| 8 | Een route om een audiobestand af te spelen | `GET`, met het recht `view`, met bereikverzoeken | Afspelen is iets anders dan downloaden, zie 6.3 |
| 9 | De luisterpositie | de route en de vorm van de leespositie, met de plek als tijd | Hoofdstuk 4; geen tweede voortgangsroute |
| 10 | "Verder luisteren" | de bestaande lijst van lopende posities, met de soort van de editie erbij | Een rij verder luisteren naast verder lezen |
| 11 | Een keuze lezen of luisteren in de boekenlijst | een optionele parameter, achter de vlag | Hoofdstuk 1 |

Punt 3 verdient aandacht in het venstervoorstel. Een app uit de eerste boekengolf kent geen
luistereditie. Een werk met alleen een luistereditie zou daar een kaart zijn die niet opent. Daarom
de regel: zonder het verzoek levert de server alleen leesedities, en werken zonder leeseditie niet.

Niet in deze schets: bladwijzers, een route voor offline, omzetten van audio, gegevens van internet,
en een veld dat tekst en tijd koppelt.

### 6.2 Rechten per bibliotheek en profiel

De eisen van het
[boekenvoorstel, 6.1](BOEKEN-VENSTERVOORSTEL.md#61-rechten) gelden onverkort **[doc]**. Kort:

- Elke route toetst het recht op de bibliotheek van het werk, bij elke aanvraag opnieuw, met de
  bestaande functies **[code]** `MayAccess` en `VisibleLibraries` in
  `pleya_server/internal/catalog/permissions.go`. Buiten zicht is `404`.
- Luisteren vraagt `view`. De bijlageroute vraagt `download`. Wie mag luisteren kan technisch het
  hele bestand ophalen, zoals bij afspelen van een film. `download` is geen kopieerbeveiliging.
- Een luisterpositie is van een gebruiker. Niemand anders leest of schrijft haar.
- Verbergen per profiel is gedrag van de app en vervangt het recht op de server niet.
- Hoe profielen in de app op gebruikers van de server afbeelden is in het boekenvoorstel een open
  vraag (V19). Die geldt hier ook: delen twee profielen een gebruiker, dan delen ze een
  luisterpositie.
- Wat iemand luistert is gevoelig. De regels voor het logboek uit het boekenvoorstel gelden: geen
  titel, geen maker, geen positie **[doc]** 6.6.

Eisen aan het inlezen **[voorstel]**: de server leest audiobestanden die hij niet vertrouwt. Het
uitlezen van tags, hoofdstukken, cover en cue krijgt grenzen op tijd, op aantal hoofdstukken, op de
grootte van tekstvelden en van de cover. De server wijzigt of verwijdert nooit een audiobestand bij
het inlezen. De getallen legt de bouw vast met tests en een zelfgemaakt kwaadaardig bestand.

### 6.3 Streamen met bereikverzoeken

**[voorstel]** Afspelen is rechtstreeks: de server levert de bytes van het bestand, zonder omzetten.

- Een enkel bereik per aanvraag krijgt een deelantwoord. Dat is nodig om te spoelen in een groot
  bestand. Meer bereiken in een aanvraag geven het hele bestand, zoals nu **[code]** `resolveRange`
  in `pleya_server/internal/api/handlers_stream.go`.
- Tijdens de overdracht wordt per blok gekeken of de toegang er nog is, zoals bij video **[code]**
  `copyRange` en `streamBlockBytes` in hetzelfde bestand.
- Het geheim staat niet in het adres, zoals bij video **[code]**
  `lib/services/pleya_server_client/parts/playback.dart`.
- Of een deelantwoord een sterke controlewaarde eist (zoals de bijlageroute van het boekenvoorstel)
  of de regel van de afspeelroute volgt (DEC-050 **[doc]**), is een punt voor het venstervoorstel.
  Het hangt aan het besluit over de sterke controlewaarde in het boekenvoorstel, hoofdstuk 7.

### 6.4 De afspeelsessie per toestel en de limiet

Hoe het nu is **[code]** en **[doc]**:

- Een toestel dat video afspeelt vraagt een streamsessie aan voor een versie van een film of
  aflevering **[code]** `CreateStreamSession` en `VerifyStreamSession` in
  `pleya_server/internal/auth/stream_session.go`.
- De limiet telt toestellen die kijken, per gebruiker, met de instelling `max_stream_sessions`
  **[code]** `MaxStreamSessions` in `pleya_server/internal/settings/values.go`; **[doc]**
  [DEC-238](../../DECISIONS.md#dec-xxx-streamsessie-teruggeven-en-vervangen).
- Een streamsessie hoort bij een videoversie. Een audiobestand van een boek is dat niet.

**[voorstel]** Twee mogelijkheden, met een advies:

| Keuze | Gevolg |
| --- | --- |
| A. Luisteren telt mee in dezelfde limiet | Een regel voor het hele huishouden. Een toestel dat al speelt krijgt zijn sessie altijd. Vraagt dat een streamsessie ook naar een audiobestand kan wijzen: een toevoeging aan het protocol |
| B. Luisteren telt niet mee | Eenvoudiger. Een audiostream kost de server weinig. Er is dan geen grens op het aantal toestellen dat tegelijk luistert, behalve de algemene grens op overdrachten uit het boekenvoorstel **[doc]** 6.5 punt 5 |

Advies: A, omdat de limiet per toestel telt en een tweede telling naast de eerste dubbel werk is.
Het is een productkeuze en hoort bij Michel (hoofdstuk 9). Tot zijn antwoord legt deze spec niets
vast.

## 7. Offline

**Advies: de eerste versie is alleen online.**

- Het antwoord voor boeken is: eerst alleen online, offline later met een eigen ontwerp en een eigen
  vrijgave (Boek 7 **[doc]**). Audioboeken volgen dezelfde lijn.
- De downloads in de app zijn gebouwd voor film en serie **[code]** `DownloadManagerService`. Het
  boekenvoorstel houdt een downloadstatus op een boekbestand uitdrukkelijk buiten het venster
  **[doc]** hoofdstuk 9.
- Offline luisteren vraagt meer dan een bestand bewaren: de positie moet zonder verbinding bewaard
  blijven en later volgens de regel van hoofdstuk 4 worden aangeboden. Dat verdient een eigen
  ontwerp.

Eerlijk gezegd: luisteren zonder verbinding is voor veel luisteraars de belangrijkste wens,
bijvoorbeeld onderweg. De eerste versie heeft dat niet. Het is de eerste kandidaat voor een vervolg.

Wat wel kan: wie het recht `download` heeft, kan het bestand in Pleya Web downloaden via de
bijlageroute van het boekenvoorstel. Dat volgt uit het model en kost geen extra route. Of het
ontwerp daar een knop voor toont, beslist AB2.

Valt de verbinding weg tijdens het luisteren, dan pauzeert de speler met een melding en bewaart hij
de laatste plek zodra de server weer bereikbaar is, volgens de regel van hoofdstuk 4.

## 8. Wat andere projecten doen

Alleen wat in het [boekenonderzoek](BOEKEN-ONDERZOEK.md) staat **[doc]**. Er zijn geen nieuwe
bronnen gelezen.

| Onderwerp | Wat het onderzoek vond | Wat wij anders doen |
| --- | --- | --- |
| Herkennen | Audiobookshelf herkent een boek aan map of bestand en valt terug op het bestandsnummer op schijf. Jellyfin gebruikt het pad | Nooit het pad. Grootte plus gedeeltelijke hash, en een volledige hash op de achtergrond. Het bestandsnummer is hooguit een extra aanwijzing |
| Gegevens | Audiobookshelf leest audiotags, bijbestanden en een eigen gegevensbestand, in een instelbare rangorde, en zoekt bij meer externe bronnen met een drempel op gelijkenis | Een vaste rangorde: bijbestand, tags, map en naam. Geen externe bron in de eerste versie |
| Model | Audiobookshelf hangt audio en een e-book onder een item. Het onderzoek noemt dat de ondergrens | Werk, editie, bestand: een leeseditie en een luistereditie onder een werk, elk met eigen bestanden |
| Voortgang | Audiobookshelf bewaart tijd, duur, voortgang en klaar, met de positie in het e-book ernaast als vrije tekst | Een positie per editie in een gedeelde vorm. Geen vrije tekst |
| Twee toestellen | Het patroon bij andere projecten is: de nieuwste tijdstempel wint | Niet gekozen. De server beslist op `base_revision` (DEC-183) |
| Tekst en audio | Een e-book en een audioboek krijgen elk een eigen positie; echte overdracht kan alleen met een boek waarin tekst en tijd gekoppeld zijn | Hetzelfde. Geen koppeling in de eerste versie |
| Formaten | Audiobookshelf en Jellyfin ondersteunen een bestand (`.m4b`) en een map (`.mp3`, `.m4a`), met de volgorde op schijf- en tracknummer | Dezelfde set, zonder omzetten |
| Beveiligd | Niemand ondersteunt Audible-bestanden. Geen onderzocht project ontsleutelt zelf | Hetzelfde: herkennen, melden, niet openen |
| Voorlezer | Rollen zijn een lijst van persoon en rol, met voorlezer | Hetzelfde, als rol bij de makers |

De servers gebruiken we als voorbeeld. Hun code nemen we niet over **[doc]**.

## 9. Open vragen, acceptatie en bewijs

### 9.1 Open vragen en wie ze beantwoordt

| # | Vraag | Wie | Nodig voor |
| --- | --- | --- | --- |
| A1 | Blijven de vaste uitgangspunten staan (Boek 12 tot en met 15, Onderzoek 1) | Michel; hij kan elk terugdraaien | alles |
| A2 | Telt luisteren mee in de limiet op gelijktijdige streams ([6.4](#64-de-afspeelsessie-per-toestel-en-de-limiet)) | Michel | het venstervoorstel |
| A3 | Komt audio op Apple TV en Android TV, en wanneer | Michel; het raakt Boek 6 | AB2 |
| A4 | Hoort een audioboek in een bibliotheek van de soort `books`, of krijgt audio een eigen soort ([3.1](#31-werk-editie-bestand)) | het venstervoorstel; een eigen soort is nieuwe scope en dan van Michel | het venstervoorstel |
| A5 | Hoe staan de verwijzing naar een audiobestand en de tijd in de positie ([4.1](#41-de-regel)) | het venstervoorstel, met de aanvalsgerichte review | AB3 |
| A6 | Hoe krijgt een app die audio niet kent geen luisteredities te zien ([6.1](#61-wat-dit-vraagt-bovenop-het-boekenvoorstel), punt 3) | het venstervoorstel | AB3 |
| A7 | Sterke of zwakke controlewaarde op de afspeelroute ([6.3](#63-streamen-met-bereikverzoeken)) | het venstervoorstel; hangt aan het besluit van Michel in het boekenvoorstel, hoofdstuk 7 | AB3 |
| A8 | Hoe duur is de volledige hash op een grote verzameling audio, en hoe lang is een nieuw boek zonder bewaarde plek | een proef op de testserver | het venstervoorstel |
| A9 | Speelt de spelerlaag van het ene bestand naar het volgende zonder hoorbare hapering | een proef | AB3 |
| A10 | Blijft de toonhoogte gelijk bij sneller afspelen, op mpv, ExoPlayer en in de browser | een proef per platform | AB3 |
| A11 | Speelt Android door op de achtergrond, en wat is daarvoor nodig | een proef op een echt toestel | Android in de tweede stap |
| A12 | Welke geluidsvormen in `.m4a` en `.m4b` spelen overal, ook in de browser | een proef | hoofdstuk 2 |
| A13 | Toont het systeem de bediening ook in de auto, zonder eigen app voor de auto | een proef op een echt toestel; niets wordt beloofd | n.v.t. |
| A14 | Het luisterscherm, de hoofdstuklijst, de kaart van een werk met twee edities, de vierkante cover, een kleine speler onderaan, en de teksten van de meldingen | het ontwerp AB2 | AB3 |
| A15 | De getallen: terugsprong, sprongen in seconden, stappen van de snelheid, tijden van de slaaptimer | het ontwerp AB2, met een luisterproef | AB3 |
| A16 | Blijft cue in de eerste versie ([hoofdstuk 2](#2-formaten)) | de regie; schrappen verandert het contract niet | AB3 |
| A17 | Welke tagvelden gelden voor voorlezer en reeks ([3.4](#34-metadata-uit-tags)) | de bouw, met zelfgemaakte bestanden | AB3 |
| A18 | Hoe herkent de server een beveiligd audiobestand zonder te ontsleutelen | de bouw, met een test | AB3 |
| A19 | Delen profielen die een gebruiker delen een luisterpositie (V19 in het boekenvoorstel) | de regie, na lezen van de code; een productkeuze is van Michel | AB3 |
| A20 | Wanneer geldt een boek als uitgeluisterd | het ontwerp AB2; de app zet het veld, de server beslist het niet | AB3 |

### 9.2 Acceptatiecriteria voor de eerste versie

Onder de voorwaarden bovenaan dit document. Dit zijn eisen aan wat gebouwd wordt, geen stand.

1. Een `.m4b` met hoofdstukken verschijnt als een boek onder Boeken, met titel, maker, voorlezer als
   die in het bestand staat, cover, duur en hoofdstuklijst.
2. Een map met losse `.mp3`-bestanden verschijnt als een boek, met de bestanden in de juiste
   volgorde als hoofdstukken.
3. Een enkel groot bestand zonder hoofdstukken speelt, met een hoofdstuk.
4. Een beveiligd bestand staat in de lijst met een melding en speelt niet. Een `.aax` wordt nergens
   afgespeeld.
5. Een werk met een leeseditie en een luistereditie is een kaart, met beide acties.
6. Afspelen, pauzeren, spoelen, overslaan in seconden, vorig en volgend hoofdstuk werken.
7. Sneller en langzamer afspelen verandert de toonhoogte niet hoorbaar.
8. De slaaptimer pauzeert op tijd en aan het einde van een hoofdstuk, en bewaart de plek.
9. De plek reist tussen twee toestellen. Een oudere stand overschrijft nooit stil een nieuwere. De
   luisteraar springt nooit stil terug.
10. Hervatten begint een paar seconden eerder en verschuift de bewaarde plek niet.
11. Na het vervangen van een bestand begint de luisteraar niet stil bij het begin.
12. Op iPhone en iPad speelt het geluid door met vergrendeld scherm, met bediening op het
    vergrendelscherm.
13. Wie geen recht heeft op de bibliotheek ziet het boek nergens en krijgt op elke route `404`.
14. Een app die audio niet kent toont geen kaart die niet opent. Een oudere server toont geen
    luisteren.
15. Een profiel dat de bibliotheek verbergt ziet geen bestemming, rij of zoekresultaat.
16. Video van elke koppeling werkt als voorheen, met snelheid, slaaptimer en vergrendelscherm.
17. De leespositie van de leeseditie verandert niet door luisteren, en andersom.

### 9.3 Het bewijs dat de bouw moet leveren

De bouw (AB3) begint pas na het akkoord van Michel op het ontwerp en na een eigen venster. Dan geldt:

| Soort | Wat |
| --- | --- |
| Servertests | Groeperen van map naar boek, volgorde, hoofdstukken, tags, cover, cue, met bestanden die we zelf maken. De beslisregel voor de positie als pure functie, met een oudere stand en een vervangen bestand. Rechten per route, met `404` buiten zicht. Bereikverzoeken |
| Negatieve controles | Per herstel een test die zonder het herstel faalt. Een zelfgemaakt kwaadaardig audiobestand en cue-bestand tegen de grenzen bij het inlezen |
| Migratie | Een veilige migratie, en terug naar een oudere serverversie zonder schade aan bestaande gegevens |
| Contract | De contractcontroles groen. Een oudere app en een oudere server blijven werken; bewijs per toevoeging tegen de zes regels |
| Eigen aanvalsgerichte review | Voor het venstervoorstel, en voor de exacte diff van rechten, routes en de positie ([harde grens 3](PLAN.md#harde-grenzen)) |
| Tests in de app | Gerichte tests voor de luisterpositie, de slaaptimer tot einde hoofdstuk, de terugsprong en de hoofdstuklijst. Tests dat video ongewijzigd blijft waar gedeelde code is geraakt |
| Pleya Verify met beeld | Het luisterscherm, de hoofdstuklijst, de detailpagina met twee edities, de melding voor een beveiligd bestand, de lege en de fouttoestand, per platform waar het komt, naast het goedgekeurde ontwerp. De proef draait tegen de nagebootste server, nooit tegen echte gegevens |
| Pleya Web | Componenttests, browsertests en schermbeelden naast het ontwerp |
| Een echt toestel | Achtergrondaudio en het vergrendelscherm op een echte iPhone: starten, vergrendelen, een hoofdstuk verder, de slaaptimer, een telefoontje tussendoor, de verbinding kwijt en terug. Voor Android hetzelfde voor de tweede stap. Dit kan niet op een nagebootst toestel bewezen worden en blijft bij de eigenaar |
| Twee toestellen | De plek reist van iPhone naar browser en terug, met een geweigerde oudere stand |
| Testserver en uitrol | Eerst de testserver met een echt audioboek. Naar de echte server alleen met de volle poort en een eigen ja van Michel ([harde grens 1](PLAN.md#harde-grenzen)) |

Gemerged, tests geslaagd en op een toestel geaccepteerd zijn drie verschillende standen.

## Niet vastgesteld

- Of Michel de uitgangspunten laat staan, het ontwerp goedkeurt en een venster opent.
- Of het boekenvoorstel wordt geaccepteerd. Deze spec bouwt erop; verandert dat voorstel, dan
  verandert hoofdstuk 3, 4 en 6 mee.
- Of het Readium Locator-model een tijd in een audiobestand uitdrukt in de vorm die P5 toelaat. Het
  onderzoek zegt dat het model audio dekt; de vorm is hier niet nagelezen.
- Of de toonhoogte bij sneller afspelen op elk platform gelijk blijft. In de code is alleen de
  verwijzing naar het tempo-onderdeel van mpv gezien.
- Of Android nu een dienst heeft die de speler op de achtergrond laat doorspelen. Alleen de rechten
  in het manifest zijn gezien.
- Of de systeembediening in de auto verschijnt. Alleen het commentaar in het pakket is gelezen.
- Of de browser de drie formaten en het behoud van toonhoogte biedt. Niet in de code van Pleya Web
  nagekeken en niet uitgeprobeerd.
- Of de spelerlaag zonder hapering van bestand naar bestand speelt.
- Hoe de server nu hoofdstukken uit een bestand leest. Dat hoort bij serverbundel 8 en is niet
  nagekeken.
- Welke tagvelden audiobestanden in de praktijk dragen voor voorlezer en reeks.
- De kosten van een volledige hash op een grote verzameling audio.
