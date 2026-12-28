# Plan: A-02 afronden (rechten, geleende verbindingen en profielen)

Datum: 22 december 2026. Status: in uitvoering; de stand per stap staat onder [Branches](#branches).
K1 en K2 zijn beantwoord ([DEC-234](../../DECISIONS.md#dec-xxx-profielpoort)), K3 tot en met K8 op 28 december 2026
([DEC-240](../../DECISIONS.md#dec-xxx-open-vragen-beantwoord-door-de-regie), App 7 en App 8; gedelegeerd door Michel, terug te draaien).
Roadmap: A-02. Onderdeel van fase 1 van het [plan Pleya afmaken](../2026-12-21-pleya-afmaken/PLAN.md).

`docs/ROADMAP.md` blijft de autoriteit voor volgorde. A-02 heeft geen register; tot dat er is
draagt de tabel onder "Branches" de status per branch (PR en mergecommit). De PR die dit plan
merget zet die verwijzing in de roadmaprij van A-02, met de gewone review van een roadmapdiff.

## Waar dit op rust

De rij van A-02 zei alleen "bewijs afronden". Op 22 december is de rechtencode op `0381be7a` in drie
leesrondes nagelopen: de eigenaarsregel met alle schrijf- en beheermethodes, de levensloop van een
geleende verbinding, en de scheiding tussen profielen. Elke bevinding is daarna tegen de code
gecontroleerd, en een onafhankelijke review heeft F1 tot en met F8 en F10 nagelezen. Er is niets
gedraaid. Wat van een echte server afhangt staat erbij.

Uitkomst: geen pad geeft een lener of een Home-lid eigenaarsrechten. Wel is de pincode van een
profiel op drie plekken te omzeilen, komt kijkgeschiedenis op twee plekken bij de verkeerde persoon
terecht, en lekt een verborgen bibliotheek op twee plekken.

## Bevindingen

| # | Fout | Gevolg | Plek |
| --- | --- | --- | --- |
| F1 | Profielbeheer vraagt geen pincode | Vanuit elk profiel is de pincode van een ander lokaal profiel te wissen of te vervangen, is dat profiel met zijn downloads en Big P-geheugen te verwijderen, en is het Plex-account van een beschermd Home-profiel af te melden | `lib/screens/profile/profile_detail_screen.dart:86-127`, `profile_switch_screen.dart:471-473, 533` |
| F2 | Het actieve profiel wissen activeert het volgende zonder pincode | Een beschermd Plex Home-profiel wordt actief en zijn downloads en zoekgeschiedenis zijn zichtbaar. Niet nagelezen: of na een herstart ook de servers zonder pincode binden | `lib/screens/profile/profile_delete_flow.dart:74-78`, `profile_switch_screen.dart:571-573` |
| F3 | Offline starten slaat "profiel kiezen bij openen" over | De app opent het laatst gebruikte profiel met zijn downloads, zonder keuze of pincode | `lib/main.dart:1305`, `lib/screens/main_screen.dart:806, 1567` |
| F4 | Een lokaal profiel telt voor Tautulli en Big P als de Plex-beheerder | Een profiel dat een ander Home-lid leende krijgt de geschiedenis van de beheerder als de zijne (in strijd met DEC-062) | `lib/profiles/plex_self_account.dart:34-37` |
| F5 | De Jellyfin-import kijkt naar "gedeeld", niet naar `borrowed` | Verdwijnt de uitlener, dan importeert de lener diens geschiedenis als eigen | `lib/services/recommendations/jellyfin_history_importer.dart:70, 103-107` |
| F6 | Verborgen bibliotheek lekt bij Jellyfin en Emby | Afleveringen uit een verborgen bibliotheek staan in zoeken, Verder kijken en Volgende. Niet nagelezen: het vervolg naar de Top Shelf en `UnifiedSourceGate` | `lib/services/jellyfin_mappers.dart:222`, `jellyfin_client/parts/browse.dart:1188, 1473` |
| F7 | Aanbevelingsrijen negeren op het profiel verborgen bibliotheken | Titels uit een verborgen bibliotheek staan in de persoonlijke rijen op Home | `lib/services/recommendations/candidate_pool.dart:155` |
| F8 | Plex Live TV en DVR hebben geen rechtencontrole | Gids herladen (`reloadGuide`, 209) en een opname annuleren (`cancelGrab`, 517) gaan voor elk profiel naar de server | `lib/services/plex_client/parts/live_tv.dart` |
| F9 | De Plex-vlag `owned` komt uit een cache die alle Home-profielen delen | Vermoeden, hangt af van plex.tv: een Home-lid leest de Tautulli-gegevens van de beheerder, en de beheerder is zijn beheeracties tijdelijk kwijt. Schrijfrechten lekken niet | `lib/profiles/active_profile_binder.dart:772, 790, 872, 906` |
| F10 | De Verify-seed maakt een "geleend" profiel met `borrowed == false` | Alleen tests: een scenario daarop bewijst de verkeerde rechten | `lib/automation/automation_profile_seed.dart:52` |

Vervolgpunten, elk met een eigen stap; de stand staat onder [Branches](#branches):

- **O1.** Mislukt een profielwissel vóór het opruimen (`active_profile_binder.dart:285-287`), dan
  blijven de clients en rechten van het vorige profiel mogelijk staan. Opgelost in #851.
- **O2.** De Plex-cache (`lib/services/api_cache.dart:71-73`) heeft geen gebruiker in de sleutel. Een
  beperkt Home-lid kan offline mogelijk metadata en kijkstatus zien die de beheerder ophaalde.
- **O3.** De Top Shelf en Android Watch Next worden bij een profielwissel niet geleegd. Opgelost in #851.
- **O4.** Een Plex-account afmelden of een verbinding helemaal verwijderen geeft de downloads van die
  servers niet vrij; alleen `profile_connection_removal.dart:54` doet dat.
- **O5.** Rijen van een Home-gebruiker die uit de Home is verwijderd blijven staan en houden een
  Jellyfin-token in leven.

## Keuzes voor Michel

Deze punten staan niet in de besluitenlijst van 21 december en vallen dus niet onder het mandaat.
Er wordt niets van gebouwd voor Michel kiest; elk antwoord krijgt een `DEC-XXX` in de PR die het
uitvoert. Ze staan sinds 22 december in [`VOOR-MICHEL.md`](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md).

| # | Vraag | Aanbeveling |
| --- | --- | --- |
| K1 | Wie mag een profiel beheren (hernoemen, pincode, verbindingen, wissen)? En wie mag een Plex-account afmelden, wat alle Home-profielen van dat account weghaalt? | Een profiel met pincode: alleen na die pincode. Zonder pincode: iedereen, zoals nu. Een account afmelden: na de pincode van de beheerder van dat account, als die er een heeft. Pincode vergeten: volledig uitloggen blijft de uitweg |
| K2 | Een Plex Home-profiel met pincode openen terwijl het toestel offline is, bij de start of bij een wissel, ongeacht de instelling "profiel kiezen bij openen". De pincode is alleen bij plex.tv te controleren | Na een geslaagde invoer online bewaart Pleya een eigen controlewaarde in de kluis, zodat de pincode ook offline te controleren is. Na de update heeft nog geen installatie die waarde. Tot hij er is opent het laatst actieve profiel offline zoals nu, zodat niemand van zijn downloads wordt afgesloten; het lek van F3 blijft voor dat ene profiel tot de eerste invoer online. De strengere keuze sluit het meteen en kost die gebruiker offline zijn downloads. Niet nagelezen: op welke momenten de app de pincode online opnieuw vraagt |
| K3 | Kinderprofiel uitzetten in de Big P-instellingen; nu kan het kind dat zelf | Achter de pincode van een beschermd profiel op dit toestel. Is er geen, dan blijft de schakelaar vrij en zegt het scherm dat |
| K4 | "Profiel kiezen bij openen" uitzetten; nu kan elk profiel dat | Vraagt de pincode van het actieve profiel als dat er een heeft |
| K5 | Mag een profiel dat een geleende Plex-verbinding gebruikt ook opnames beheren (maken, wijzigen, wissen en annuleren)? | Nee, alleen kijken. Voor de rest geldt de gewone regel: een gedeelde kijker beheert zijn eigen opnames, als de server hem laat opnemen |
| K6 | Een cijfer geven vanuit het contextmenu gaat naar elke kopie van de titel, ook op een server die je niet beheert (`tv_unified_context_menu.dart:576-613`). Markeren als gezien doet dat al niet: dat blijft bij eigen servers (`watch_actions.dart:338`, DEC-205 punt 4) | Het cijfer volgt dezelfde regel als de markering. Dat herroept DEC-075 voor kopieën op andermans server |
| K7 | Een lokaal profiel is op Plex sinds #762 niemand: geen Tautulli-import, geen herkenning van de eigen stream, Big P kent "ik" daar niet. Dat geldt ook als het profiel de Home-gebruiker van dezelfde persoon leende. Mag een lokaal profiel een geleende Home-gebruiker als zichzelf aanmerken? | Nee, zo laten. Wie zijn eigen Plex-geschiedenis wil, gebruikt zijn Plex Home-profiel. Openzetten vraagt een expliciete bevestiging bij het lenen en herroept DEC-132 voor Plex |
| K8 | De startrijen op Home ("Omdat je X gekeken hebt") lezen bij Plex wat de server als laatst gekeken meldt, ook met een geleend token (`seed_rows_loader.dart:169-181`). Bij Jellyfin en Emby wordt een geleende of gedeelde server daar overgeslagen. Moet Plex dat ook? | Ja, dezelfde regel: een geleende Plex-rij levert geen startrijen. Verder kijken en Recent blijven wel zichtbaar, want dat is wat lenen is |

Beantwoord op 28 december 2026 ([DEC-240](../../DECISIONS.md#dec-xxx-open-vragen-beantwoord-door-de-regie)): K5 is nee, alleen kijken (App 7); K3, K4, K6,
K7 en K8 volgen de aanbeveling (App 8), met K3 en K4 voor de release. K4 en K5 zijn gebouwd op branch
`claude/rel4-rechten-profielen-2812`. K3 staat daar als drempel: de schakelaar vraagt de pincode, zoals het besluit
letterlijk zegt. K3 is daarmee nog niet af; het vervolg is een vraag voor Michel. K6 en K8 zitten niet in die branch,
K7 vraagt geen bouw.

## Waar het gebouwd wordt

De cloudomgeving van 22 december heeft geen Flutter. Codegeneratie (nieuwe schermteksten, een
gewijzigd model), `scripts/ci_checks.sh`, Pleya Verify en de negatieve controle kunnen daar niet
draaien. Voor de eerste branch start valt één van deze twee:

1. De cloudomgeving krijgt de vastgepinde Flutter uit `.fvmrc` in haar setup, of
2. de branches worden gebouwd in de lokale sessie op de Mac, via de wachtrij voor zwaar werk.

Gegenereerde bestanden worden nooit met de hand bijgewerkt en de gate wordt niet overgeslagen. De
negatieve controle is een lokale run die zonder de reparatie rood is; de uitvoer komt in het rapport.

## Branches

Elke branch is een security-branch volgens AGENTS.md: bouwen, gerichte tests met een negatieve
controle per reparatie, `scripts/ci_checks.sh`, een aanvalsgerichte review van de exacte diff, een
fixronde met scoped herreview, dan de bundel. Ze lopen na elkaar, één tegelijk, volgens de WIP-regel
van de roadmap. Status per branch komt in de laatste kolom.

| # | Branch | Inhoud | Wacht op | Status |
| --- | --- | --- | --- | --- |
| 0 | `a02-docs-en-seed` | `docs/agents/architecture.md` gelijk met DEC-212; F10 | niets | gemerged in #760 (`60210a2c6`, 23 december 2026) |
| 1 | `a02-profielpoort` | F1, F2, F3 | K1, K2 | gemerged in #835 (`85253af04`, 26 december 2026); toestelproef open |
| 2 | `a02-eigen-geschiedenis` | F4, F5, Big P-eigenaar | niets | gemerged in #762 (`ca085d1dd`, 23 december 2026); toestelproef open |
| 3 | `a02-verborgen-bibliotheek` | F6, F7 | niets | gemerged in #829 (`6ec7a9c56`, 25 december 2026), #838 (`5ca502b88`, 26 december 2026) en #844 (`30f87ba05`, 26 december 2026); gedraaid tegen testservers met Jellyfin en Emby, toestelproef open; vervolg gemerged in #855 (`a02407917`, 26 december 2026), getest tegen nagebootste servers |
| 4 | `a02-plex-eigenaar` | F8, F9 | proef F9; K5 alleen voor de opnameregels | F8: gids herladen gemerged in #839 (`e63e4a9f6`, 25 december 2026); opnames beheren op een geleende verbinding (K5) gebouwd op branch `claude/rel4-rechten-profielen-2812`, review open; F9 open |
| 5 | `a02-testgaten` | de ontbrekende tests, `_debugAdministered` | 4 | gemerged in #851 (`121e010af`, 26 december 2026) |
| 6 | per punt een eigen branch | O1 tot en met O5, K3, K4, K6 | reproductie of keuze | O1, O3 en het deel van O2 bij een wissel gemerged in #851 (`121e010af`, 26 december 2026), toestelproef open; rest van O2, O4 en O5 nagespeeld, na de release; K4 gebouwd op branch `claude/rel4-rechten-profielen-2812`, review open; K3 daar als drempel, nog niet af; K6 open |

Gedeelde bestanden, de reden dat niets parallel loopt: `profile_switch_screen.dart` (1 en O4),
`profile_session_screen.dart` (2 en 4), `multi_server_manager.dart` (4 en 5),
`active_profile_binder.dart` (4 en O1), `automation_profile_seed.dart` (0, en de scenario's van 1),
`docs/agents/architecture.md` (0 en 2).

### 0. Documentatie en seed

- `docs/agents/architecture.md:18` zegt dat de client op Pleya Server geen pad heeft om canonieke
  metadata te schrijven. Sinds DEC-212 wist een beheerder daar media
  (`pleya_server_client/parts/media_delete.dart`). De tekst volgt het besluit; instructiebestand,
  dus onafhankelijke review.
- **F10.** De seed zet `borrowed: true` op elke gekopieerde rij, ook die van Pleya Server. De
  Verify-fixture spreekt alleen het Pleya-protocol, en de twee scenario's die de seed gebruiken
  (`tvos.profile.pin`, `tvos.search.profile-scope`) loggen daar in; een seed die Pleya Server
  weigert zou ze breken en branch 1 zijn tweede profiel afnemen. Een geleende Pleya Server-rij komt
  in de echte app niet voor: het commentaar bij de seed zegt dat, en dat de rij geen beheerrechten
  geeft. Beide scenario's draaien opnieuw in CI. Dit gaat voor branch 1.
- Unified impact: geen bibliotheekgedrag; alleen documentatie en testgereedschap.

### 1. Profielpoort (F1, F2, F3)

- **F1.** Eén functie vraagt de pincode van het profiel dat beheerd wordt: voor een lokaal profiel de
  lokale hash, voor een Plex Home-profiel de wissel bij plex.tv met het accounttoken, zoals het
  leenscherm doet (`borrow_connection_screen.dart:273-336`). Beheren, pincode zetten of wissen,
  verbinding toevoegen of verwijderen, profiel wissen en het Plex-account afmelden lopen daarlangs.
  Een pincode wijzigen vraagt eerst de oude. Is plex.tv onbereikbaar, dan is een beschermd
  Home-profiel niet te beheren en zegt het scherm dat; de controlewaarde van K2 is alleen voor het
  openen van een profiel. Afmelden staat op elke Home-tegel en haalt het hele account weg
  (`profile_switch_screen.dart:473, 533-558`), dus ook via de tegel van een onbeschermd lid: dat
  pad vraagt de pincode volgens K1.
- **F2.** Na het wissen van het actieve profiel wordt geen profiel geactiveerd. Het wisscherm opent
  zelf de profielkiezer in zijn startvorm, die niet weg te klikken is (de vorm van
  `profile_switch_screen_test.dart:194`). `_promptForInitialProfileSelection` loopt alleen in
  `initState` en vangt dit niet; zonder deze stap staat de gebruiker op een leeg scherm
  (`main_screen.dart:1043-1046`). In die vorm verlaat Back of Menu de app
  (`profile_switch_screen.dart:166-170`); dat blijft zo, ook na het wissen van een profiel. Het
  afmeldpad activeert nu `remainingProfiles.first` zonder pincode (`:571-573`) en krijgt dezelfde
  behandeling.
- **F2, de andere aanroepen.** `auth_screen.dart:130`, `add_jellyfin_screen.dart:394` en
  `add_pleya_server_screen.dart:239` roepen `activate()` rechtstreeks aan, direct na een geslaagde
  login. Per aanroep vaststellen of dat een eigen bewijs is; de test in `profile_activation_test.dart`
  krijgt een lijst van toegestane aanroepers (met `automation_signin.dart:312`) in plaats van een
  zoektocht op `.activate(`, die ook `_tvNav.activate` en `super.activate()` zou raken.
- **F3.** De offline start en het hervatten tonen de profielkiezer als de instelling aanstaat. Let
  op: offline start de binder niet en loopt `userProfileProvider.initialize()` niet
  (`main_screen.dart:803-811`), en `_isOffline` wisselt tijdens een sessie (`:1915`); het bestaande
  online-blok wordt dus niet verplaatst maar krijgt een offline tegenhanger. Een lokale pincode is
  offline te controleren, een Plex Home-pincode volgens K2. Een Home-profiel zonder pincode opent
  offline gewoon.
- **Tests:** per pad een widgettest met negatieve controle: beheren zonder pincode faalt, het actieve
  profiel wissen opent de kiezer, offline starten met de instelling aan opent de kiezer.
- **Verify:** verplicht, met de seed uit branch 0 voor een tweede profiel met pincode: het
  beheerscherm en de kiezer op iPhone en tvOS, met schermbeelden in een manifest.
- **Toestel:** de pincode met de Siri Remote, en offline starten op iPhone en Apple TV.
- **Unified impact:** profielen staan boven de backends; de Plex Home-pincode is het enige
  backendspecifieke pad. Pleya Server-profielen hebben geen pincode (PS-9) en veranderen niet.

### 2. Eigen geschiedenis (F4, F5)

- **F4.** Gebouwd in #762, anders dan eerst gepland. De eerste versie liet de koppelrij bepalen wie
  "ik" is. De aanvalsgerichte review wees erop dat dat het lek verlegt: wie het kind of de
  beheerder leent, importeert diens Tautulli-geschiedenis. Een geleende login is van een ander
  (DEC-132), dus `plexSelfAccountIdIn` geeft voor elk lokaal profiel null. De terugval op de
  beheerder blijft alleen zonder profiel. Of een lokaal profiel een geleende Home-gebruiker als
  zichzelf mag aanmerken is K7.
- **Big P.** `plexOwner` in `current_user_binding.dart` volgde `owned` van het account, ook via een
  geleende rij. Het volgt in #762 de eigenaarsregel (`canManageServerMetadata`).
- **Open na #762:** de Plex-startrijen (K8); de terugval op de beheerder kan in een kort venster
  antwoorden als het actieve profiel wegvalt terwijl een binding loopt (vermoeden uit de herreview,
  niet gereproduceerd, hoort bij branch 5); `architecture.md` noemt de import nog niet bij de
  pre-v20-rest.
- **F5.** De import slaat een rij met `borrowed == true` altijd over, ook als hij de enige is.
- **Bekende rest:** een geleende rij van vóór schema v20 waarvan het bronprofiel al gewist was, heeft
  `borrowed == false` en is niet van een eigen login te onderscheiden (`architecture.md:23`). Voor
  die installaties verandert F5 niets; `architecture.md` noemt die rest al en krijgt er de import
  bij.
- **Opruimen:** eerst vaststellen of ten onrechte geïmporteerde rijen in `MediaInteractions` te
  herkennen zijn. Zo ja een eenmalige opruiming in `runStartupMaintenance`; zo nee benoemen dat een
  profiel zijn smaakprofiel zelf kan wissen.
- **Unified impact:** Plex (F4), Jellyfin en Emby (F5). Pleya Server, de lokale map en Pleya Share
  zijn niet te lenen.

### 3. Verborgen bibliotheek (F6, F7)

- **F6, eerst meten.** Met een echt antwoord van Jellyfin 12 en Emby 4.10 (de geïsoleerde servers van
  A-26) vaststellen welk veld de bibliotheek draagt in zoekresultaten, Verder kijken en Volgende,
  voor film, serie en aflevering. `browse.dart:558-568` (`fetchLibraryPagedContent`) is geen
  voorbeeld: daar geeft de aanroeper het bibliotheek-id mee.
- **F6, route.** Draagt geen veld de bibliotheek, dan vraagt de client deze lijsten per zichtbare
  bibliotheek op, of haalt hij de bibliotheek op via de voorouders van het item. Welke van de twee
  hangt af van de meting en van het aantal extra aanroepen. Er komt geen terugval die alles van een
  server verbergt: dat zou voor elk profiel dat daar één bibliotheek verbergt alle afleveringen uit
  Verder kijken halen.
- **F7.** De kandidatenpool en de rijenbouwer krijgen de verborgen sleutels van het profiel en
  gebruiken `isCatalogLibraryVisible` (`unified_catalog/source_cursor.dart:36`).
- **F7, tijdelijke uitzondering op de regel hierboven.** Verbergt een profiel op een Jellyfin- of
  Emby-server een bibliotheek die films of series kan bevatten, dan blijven de startrijen van die
  server weg tot de meting van F6 een route per bibliotheek oplevert. Dit geldt alleen voor de
  aanbevelingsrijen, niet voor zoeken, Verder kijken of Volgende.
- **F7, vervolg-PR.** Recent toegevoegd wordt voor de aanbevelingsrijen per zichtbare bibliotheek
  opgevraagd op een server waar het profiel iets verbergt, voor alle backends.
- **Tests:** een echte Jellyfin-DTO door de mapper en het filter; een aanbevelingsrij met een
  verborgen bibliotheek. De bestaande tests gebruiken nepitems met een goed id.
- **Unified impact:** F7 alle backends; F6 Jellyfin en Emby. Dezelfde titel op een zichtbare en een
  verborgen bron hoort in de test, ook voor de Top Shelf.

### 4. Plex-eigenaar (F8, F9)

- **F8, gids herladen.** `reloadGuide` krijgt `assertCanManageServerMetadata()`: het is een
  beheeractie, ook in Plex zelf. Wie geen server met een DVR beheert, ziet op die plek Vernieuwen en
  haalt alleen de zenders opnieuw op; een eigenaar vraagt het alleen aan zijn eigen servers.
- **F8, opnames beheren hoort bij K5.** De eigenaarsregel past daar niet: een gedeelde kijker beheert
  zijn eigen opnames. Een [beschrijving van de Plex-API door derden](https://github.com/LukeHagar/plex-api-spec)
  (nagelezen op 25 december 2026) noemt voor gids herladen het beheerdersrecht, en laat een opname
  annuleren door wie haar maakte en door de beheerder. Voor regels wijzigen en wissen beslist de server
  per gebruiker. Te beproeven op een echte server.
- **F9, eerst de proef.** Wat geeft plex.tv terug voor `owned`, voor de beheerder en voor een Home-lid
  op dezelfde server? Dat vraagt een echt account: Michel of de lokale sessie. Klopt het vermoeden,
  dan bewaart de cache `owned` per Home-gebruiker en telt een onbekende waarde als niet eigen.
  `isOwnerOrAdmin` blijft de eigen Tautulli-proef. Klopt het niet, dan sluit F9 met de uitkomst.
- **Tests:** een bindertest waarin het lid `owned: false` wegschrijft en de beheerder koud start, en
  omgekeerd met `isOwnerOrAdmin`.
- **Unified impact:** alleen Plex. Jellyfin, Emby en Pleya Server lezen hun rol per verbinding.

### 5. Testgaten

Tests die rood worden als de controle verdwijnt: de pincode van de uitlener in het leenscherm
(lokaal en Plex), niet-leenbare bronnen, `deleteMediaItem` op Pleya Server voor een lid en een
geleende beheerder, de vier Pleya Server-beheermethodes en de drie Jellyfin-methodes die in de
weigerlijsten ontbreken, en Jellyfin-"ik" bij een geleende rij. `_debugAdministered` gaat achter de
controle op geleend. Unified impact: Plex, Jellyfin, Emby en Pleya Server, alleen tests.

### 6. Vervolg

O1 tot en met O5 beginnen elk met een reproductie in een test; wat niet te reproduceren is sluit met
de reden. K3, K4, K6, K7 en K8 worden na Michels keuze gebouwd. K4 geldt ook voor instellingen herstellen en
importeren: zolang de schakelaar aanstaat vragen die dezelfde pincode. Elk punt krijgt een eigen branch, zodat de
review de exacte diff kan lezen. Unified impact: K6 raakt elke backend en wordt met één bron en een
gemengde bibliotheek getest; O2 alleen Plex; de rest staat boven de backends.

## Bewijs en afronding

- Per branch een rapport van hooguit één pagina in `docs/reports/`.
- Toestelpunten komen in de acceptatielijst in `docs/unified-2026-closure.md` en gaan mee in de
  ronde van fase 3: de pincode met de Siri Remote, offline starten, een Home-lid naast de beheerder
  op Plex, een verborgen Jellyfin-bibliotheek in zoeken en op de Top Shelf.
- Als F1 tot en met F10 gemerged zijn met hun tests (F9 mag sluiten met de uitkomst van de proef),
  O1 tot en met O5 gerepareerd of met reden
  gesloten zijn en de keuzes een DEC-nummer hebben, is de stand van A-02 "gemerged, hardware open".
  A-02 is een P0 met toestelbewijs en heet volgens de roadmap pas afgerond na de ronde van fase 3.

## Wat dit plan niet weet

- Of plex.tv `owned` per gebruiker anders teruggeeft (F9).
- Of er installaties zijn met ten onrechte geïmporteerde geschiedenis (F4, F5).
- Android, Android TV, Windows en Linux zijn alleen via gedeelde code meegenomen.
