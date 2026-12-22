# Plan: A-02 afronden (rechten, geleende verbindingen en profielen)

Datum: 22 december 2026. Status: voorstel, nog niet door Michel goedgekeurd.
Roadmap: A-02. Onderdeel van fase 1 van het [plan Pleya afmaken](../2026-12-21-pleya-afmaken/PLAN.md).

`docs/ROADMAP.md` blijft de autoriteit voor volgorde. Dit plan is tot er een register is de
statusplek van A-02: de tabel onder "Branches" krijgt per regel de PR en de mergecommit. De
roadmaprij van A-02 verwijst hiernaar vanaf de eerste reparatie-PR.

## Waar dit op rust

A-02 had geen register en geen afgebakende omvang; de rij zei alleen "bewijs afronden". Op
22 december is de rechtencode op `0381be7a` in drie leesrondes nagelopen: de eigenaarsregel en
alle schrijf- en beheermethodes, de levensloop van een geleende verbinding, en de scheiding tussen
profielen. Elke bevinding hieronder is daarna tegen de code gecontroleerd. Er is niets gedraaid: de
sessie had geen Flutter. Wat van het gedrag van een echte server afhangt staat erbij.

Uitkomst in één zin: geen pad geeft een lener of een Home-lid eigenaarsrechten, maar de pincode van
een profiel is op drie plekken te omzeilen, kijkgeschiedenis komt op twee plekken bij de verkeerde
persoon terecht, en een verborgen bibliotheek lekt op twee plekken.

## Bevindingen

| # | Fout | Gevolg | Plek |
| --- | --- | --- | --- |
| F1 | Profielbeheer vraagt geen pincode | Vanuit elk profiel is de pincode van een ander lokaal profiel te wissen of te vervangen, en is dat profiel met zijn downloads en Big P-geheugen te verwijderen | `lib/screens/profile/profile_detail_screen.dart:86-127`, `profile_switch_screen.dart:471` |
| F2 | Het actieve profiel wissen activeert het volgende zonder pincode | Een beschermd Plex Home-profiel wordt actief; zijn downloads en zoekgeschiedenis zijn meteen zichtbaar, volledige servertoegang volgt na een herstart als de profielkeuze bij openen uitstaat | `lib/screens/profile/profile_delete_flow.dart:74-78`, `profile_switch_screen.dart:573` |
| F3 | Offline starten slaat "profiel kiezen bij openen" over | De app opent het laatst gebruikte profiel met zijn downloads, zonder keuze of pincode | `lib/main.dart:1305`, `lib/screens/main_screen.dart:806, 1567` |
| F4 | Een lokaal profiel telt voor Tautulli en Big P als de Plex-beheerder | Een profiel dat een ander Home-lid leende krijgt de geschiedenis van de beheerder als de zijne (in strijd met DEC-062) | `lib/profiles/plex_self_account.dart:35-37` |
| F5 | De Jellyfin-import kijkt naar "gedeeld", niet naar `borrowed` | Verdwijnt de uitlener, dan importeert de lener diens geschiedenis als eigen | `lib/services/recommendations/jellyfin_history_importer.dart:103-107` |
| F6 | Verborgen bibliotheek lekt bij Jellyfin en Emby | Afleveringen uit een verborgen bibliotheek staan in zoeken, Verder kijken, Volgende en de Top Shelf; `UnifiedSourceGate` ziet zo'n bron als leesbaar | `lib/services/jellyfin_mappers.dart:222`, `jellyfin_client/parts/browse.dart:1188, 1473` |
| F7 | Aanbevelingsrijen negeren op het profiel verborgen bibliotheken | Titels uit een verborgen bibliotheek staan in de persoonlijke rijen op Home | `lib/services/recommendations/candidate_pool.dart:155` |
| F8 | Plex Live TV en DVR hebben geen rechtencontrole | Gids herladen en een opname annuleren gaan voor elk profiel naar de server | `lib/services/plex_client/parts/live_tv.dart:209, 492-517` |
| F9 | De Plex-vlag `owned` komt uit een cache die alle Home-profielen delen | Bij een koude start of onbereikbaar plex.tv kan een Home-lid de Tautulli-gegevens van de beheerder lezen, en is de beheerder zijn beheeracties tijdelijk kwijt | `lib/profiles/active_profile_binder.dart:790, 906` |
| F10 | De Verify-seed maakt een "geleend" profiel met `borrowed == false` | Alleen tests: een scenario daarop bewijst de verkeerde rechten | `lib/automation/automation_profile_seed.dart:52` |

Nog niet uitgezocht, met een eigen stap in dit plan:

- **O1.** Mislukt een profielwissel vóór het opruimen (`active_profile_binder.dart:285-287`), dan
  blijven de clients en rechten van het vorige profiel mogelijk staan.
- **O2.** De Plex-cache (`lib/services/api_cache.dart:73`) heeft geen gebruiker in de sleutel. Een
  beperkt Home-lid kan offline mogelijk metadata en kijkstatus zien die de beheerder ophaalde.
- **O3.** De Top Shelf en Android Watch Next worden bij een profielwissel niet geleegd.
- **O4.** Een Plex-account afmelden of een verbinding helemaal verwijderen geeft de downloads van die
  servers niet vrij (`releaseDownloadsForProfileServers` wordt daar niet aangeroepen).
- **O5.** Rijen van een Home-gebruiker die uit de Home is verwijderd blijven staan en houden een
  Jellyfin-token in leven.

## Besluiten

Voorstellen. Volgens het mandaat van 21 december geldt de aanbeveling tenzij Michel anders kiest;
elk punt is terug te draaien en komt in `VOOR-MICHEL.md`.

| # | Vraag | Aanbeveling |
| --- | --- | --- |
| B1 | Wie mag een profiel beheren? | Een profiel met pincode: alleen na die pincode. Een profiel zonder pincode: iedereen, zoals nu. Voor een lokaal profiel waarvan de pincode vergeten is blijft volledig uitloggen de uitweg |
| B2 | Kinderprofiel uitzetten in de Big P-instellingen | Achter de pincode van een beschermd profiel op dit toestel. Is er geen enkel profiel met pincode, dan blijft de schakelaar vrij en zegt het scherm dat |
| B3 | "Profiel kiezen bij openen" uitzetten | Vraagt de pincode van het actieve profiel als dat er een heeft |
| B4 | Opnameregels bij Live TV | Open voor elk profiel dat de server ze toestaat. Gids herladen en een opname annuleren alleen voor de eigenaar |
| B5 | Markeren als gezien vanuit het contextmenu | Het menu volgt DEC-205: niet schrijven naar een geleende bron. Aanvulling op DEC-071 en DEC-075 |

## Branches

Elke branch is een security-branch volgens AGENTS.md: bouwen, gerichte tests met een negatieve
controle per reparatie, `scripts/ci_checks.sh`, een aanvalsgerichte review van de exacte diff, een
fixronde met scoped herreview, en dan pas de bundel. Ze worden één voor één gemerged. Branches die
hetzelfde bestand raken lopen na elkaar; de tabel noemt de gedeelde bestanden.

| Volgorde | Branch | Inhoud | Gedeelde bestanden |
| --- | --- | --- | --- |
| 1 | `a02-profielpoort` | F1, F2, F3, B1, B3 | `profile_switch_screen.dart`, `main_screen.dart` |
| 2 | `a02-eigen-geschiedenis` | F4, F5 | geen |
| 3 | `a02-verborgen-bibliotheek` | F6, F7 | geen |
| 4 | `a02-plex-eigenaar` | F8, F9, B4 | `active_profile_binder.dart` |
| 5 | `a02-testgaten` | F10, de ontbrekende tests, `_debugAdministered` | `automation_profile_seed.dart` |
| 6 | `a02-vervolg` | O1 tot en met O5, elk eerst reproduceren; B2 en B5 | `active_profile_binder.dart`, na 4 |
| 7 | docs | `docs/agents/architecture.md` gelijk met DEC-212, DEC voor B1 tot en met B5, roadmaprij | autoriteitsbestanden |

### 1. Profielpoort (F1, F2, F3)

- **F1.** Eén functie vraagt de pincode van het profiel dat beheerd wordt, voor een lokaal profiel
  de lokale hash en voor een Plex Home-profiel de wissel bij plex.tv, zoals het leenscherm al doet
  (`borrow_connection_screen.dart:273-336`). Beheren, pincode zetten of wissen, verbinding
  toevoegen of verwijderen en profiel wissen lopen daarlangs. Een pincode wijzigen vraagt eerst de
  oude.
- **F2.** Na het wissen van het actieve profiel wordt geen profiel meer geactiveerd; de profielpoort
  opent, zoals bij de start. De drie gewone `activate()`-aanroepen buiten `activateProfileWithPin`
  gaan langs die functie, en de bestaande test in `profile_activation_test.dart` gaat ook daarop
  letten.
- **F3.** De offline start en het hervatten tonen de profielpoort als de instelling aanstaat. De
  pincode van een lokaal profiel is offline te controleren. Een Plex Home-pincode niet: zo'n profiel
  is offline alleen te openen als het al het actieve was en geen pincode heeft, anders zegt het
  scherm dat er verbinding nodig is.
- **Tests:** widgettests per pad (wissen zonder pincode faalt, wissen van het actieve profiel opent
  de poort, offline start met de instelling aan opent de poort). Negatieve controle per reparatie.
- **UI:** de poort en het beheerscherm krijgen Pleya Verify met schermbeelden op iPhone en tvOS; de
  Verify-fixture heeft nu één profiel, dus de seed uit branch 5 is hier nodig of het bewijs blijft
  bij widgettests en wordt zo benoemd.
- **Toestel:** Siri Remote op de pincode-invoer, en offline starten op iPhone en Apple TV.

### 2. Eigen geschiedenis (F4, F5)

- **F4.** `plexSelfAccountIdIn` leest voor een lokaal profiel de koppelrij: de `userIdentifier` van
  het geleende Home-lid bepaalt wie "ik" is. Zonder rij, of met meer dan één Plex-rij, is het
  antwoord null. De terugval op de beheerder blijft alleen als er geen profielkeuze in gebruik is.
  De test die het oude gedrag vastlegt (`plex_self_account_test.dart:44`) wordt omgedraaid.
- **F5.** De import slaat een rij met `borrowed == true` altijd over, ook als hij de enige is. De
  regel voor gedeelde verbindingen blijft ernaast bestaan.
- **Opruimen:** wat al ten onrechte is geïmporteerd blijft in `MediaInteractions` staan. Eerst
  vaststellen of die rijen te herkennen zijn (bron en profiel); zo ja een eenmalige opruiming in
  `runStartupMaintenance`, zo nee benoemen dat een profiel zijn smaakprofiel zelf kan wissen.
- **Unified impact:** Plex (F4), Jellyfin en Emby (F5). Pleya Server is niet te lenen.

### 3. Verborgen bibliotheek (F6, F7)

- **F6.** Zoeken, Verder kijken en Volgende zetten bij Jellyfin en Emby het echte bibliotheek-id,
  zoals `fetchLibraryContent` al doet (`browse.dart:558-568`). Eerst met een echt antwoord van
  Jellyfin 12 en Emby 4.10 vaststellen welk veld de bibliotheek draagt; de geïsoleerde servers van
  A-26 zijn daarvoor bruikbaar. Kan het id niet worden bepaald, dan telt het item als verborgen in
  een profiel dat op die server een bibliotheek verbergt.
- **F7.** De kandidatenpool en de rijenbouwer krijgen de verborgen sleutels van het profiel en
  gebruiken `isCatalogLibraryVisible`.
- **Tests:** een echte Jellyfin-DTO door de mapper en het filter; een aanbevelingsrij met een
  verborgen bibliotheek. De bestaande tests gebruiken nepitems met een goed id en vangen dit niet.
- **Unified impact:** alle backends voor F7; F6 alleen Jellyfin en Emby. Een gemengde bibliotheek
  met dezelfde titel op een zichtbare en een verborgen bron hoort in de test.

### 4. Plex-eigenaar (F8, F9)

- **F8.** `reloadGuide` en `cancelGrab` krijgen `assertCanManageServerMetadata()`, en de knoppen
  verdwijnen als het predicaat onwaar is. Opnameregels volgens B4.
- **F9.** Eerst vaststellen wat plex.tv teruggeeft: `owned` voor de beheerder en voor een Home-lid op
  dezelfde server. Dat kan alleen met een echt account, dus Michel of de lokale sessie. Klopt het
  vermoeden, dan slaat de cache `owned` per Home-gebruiker op en telt een onbekende waarde als niet
  eigen. `isOwnerOrAdmin` blijft de eigen Tautulli-proef, maar leest dan de waarde van het actieve
  profiel.
- **Tests:** een bindertest waarin het lid `owned: false` wegschrijft en de beheerder koud start, en
  omgekeerd met `isOwnerOrAdmin`.

### 5. Testgaten

- **F10.** De seed zet `borrowed: true` en weigert Pleya Server, zoals de echte leenflow.
- Tests die rood worden als de controle verdwijnt: de pincode van de uitlener in het leenscherm
  (lokaal en Plex), niet-leenbare bronnen, `deleteMediaItem` op Pleya Server voor een lid en een
  geleende beheerder, de vier Pleya Server-beheermethodes en de drie Jellyfin-methodes die in de
  weigerlijsten ontbreken, en Jellyfin-"ik" bij een geleende rij.
- `_debugAdministered` gaat achter de controle op geleend, of krijgt een assert dat hij alleen in
  tests gevuld is.

### 6. Vervolg (O1 tot en met O5, B2, B5)

Elk punt begint met een reproductie in een test. Wat niet te reproduceren is sluit met de reden.
B2 en B5 worden hier gebouwd, na het besluit.

### 7. Documentatie

`docs/agents/architecture.md` zegt dat Pleya Server geen schrijfpad voor media heeft; sinds DEC-212
klopt dat niet meer. Die correctie, de besluiten B1 tot en met B5 als `DEC-XXX`, de bekende grenzen
van de eigenaarsregel en de roadmaprij gaan in één docs-PR met een onafhankelijke review.

## Bewijs en afronding

- Per branch een rapport van hooguit één pagina in `docs/reports/`.
- Deze cloudomgeving heeft geen Flutter: tests draaien in CI op de PR. Een branch gaat niet uit
  concept voordat de nieuwe tests daar groen zijn en de negatieve controle is aangetoond.
- Toestelpunten komen in de acceptatielijst in `docs/unified-2026-closure.md` en gaan mee in de
  ronde van fase 3: pincode met de Siri Remote, offline starten, een Home-lid naast de beheerder op
  Plex, een verborgen Jellyfin-bibliotheek in zoeken en op de Top Shelf.
- A-02 is klaar als F1 tot en met F10 gemerged zijn met hun tests, O1 tot en met O5 gerepareerd of
  met reden gesloten zijn, de besluiten een DEC-nummer hebben en de toestelpunten in de lijst staan.
  Het toestelbewijs zelf sluit in fase 3.

## Wat dit plan niet weet

- Of plex.tv `owned` per gebruiker anders teruggeeft (F9).
- Welk veld bij Jellyfin en Emby de bibliotheek van een film of serie draagt in zoekresultaten (F6);
  voor afleveringen staat vast dat het fout gaat.
- Of er installaties zijn met ten onrechte geïmporteerde geschiedenis (F4, F5).
- Android, Android TV, Windows en Linux zijn alleen via gedeelde code meegenomen, niet apart bekeken.
