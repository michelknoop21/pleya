# Dekkingskaart Android en Android TV

Roadmap: A-27 (AN-13) en REG-01, alleen het Android-deel. Hoort bij [het plan](PLAN.md).
Gelezen op 24 december 2026 op commit `c2d738df6`. Er is niets op een Android-toestel gezien.

## Zo lees je dit

De kaart loopt alle poorten in `lib/` na die Apple apart nemen: `isAppleTV`, `isHandheldIOS`,
`isIPhone`, `isIPad`, `Platform.isIOS` en `TargetPlatform.iOS`. Regels met een eigen Android-tak
zijn meegelezen waar ze hetzelfde scherm raken. Bestandsnamen staan zonder map; elke genoemde naam
is uniek onder `lib/`. Regelnummers schuiven; zoek bij twijfel op de poort zelf. De
poorten zelf staan in `platform_detector.dart`.

| Oordeel | Betekenis |
| --- | --- |
| gelijk | Android krijgt hetzelfde of heeft een eigen, werkende route |
| Android moet mee | de poort hoort `isTV` of een capability te zijn |
| bewust Apple | platformreden of besluit |
| ontwerpkeuze | nog open voor Michel, zie onderaan |
| onbekend | alleen op een toestel te zien |

`isTV()` is Android TV en Apple TV samen, `isPhone()` ook een Android-telefoon. In een widgettest zet
`TvDetectionService.debugSetTVOverride(true)` Android TV aan en `debugSetAppleTVOverride(true)` Apple TV.

**Proef** betekent: op 24 december 2026 met een tijdelijke widgettest in Android TV-stand uitgevoerd.
Die tests zijn niet bewaard; de bouwer maakt ze opnieuw als blijvende test.

## Tellingen

Zoals gelezen op 24 december 2026, voor er iets gebouwd was. De rijen hieronder zijn
sindsdien bijgewerkt, ook T2 (Collectie), met AN-6c (#812) en AN-6d (#818), en T3 (Eerste inlog) met AN-6f
(#817).

| Oordeel | Android TV | Telefoon en tablet | Techniek | Samen |
| --- | --- | --- | --- | --- |
| gelijk | 2 | 4 | 5 | 11 |
| Android moet mee | 5 | 3 | 0 | 8 |
| bewust Apple | 6 | 4 | 8 | 18 |
| ontwerpkeuze | 3 | 8 | 0 | 11 |
| onbekend | 3 | 0 | 0 | 3 |
| **Rijen** | 19 | 19 | 13 | 51 |

## 1. Android TV

| Nr | Scherm | Apple TV | Android TV | Waar | Oordeel | Nodig |
| --- | --- | --- | --- | --- | --- | --- |
| T1 | Persoon | `TvPersonScreen`, met titelmenu | hetzelfde scherm, met Volledige tv-kaarten, de Nieuw-markering en het aantal ongezien | `actor_media_screen.dart` | gedaan in AN-6a (PR #810) | toestelcontrole op beide tv's |
| T2 | Collectie | `TvCollectionScreen`, met titelmenu | hetzelfde scherm, met downloaden, synchronisatieregel, Volledige tv-kaarten, de Nieuw-markering en het aantal ongezien | `collection_detail_screen.dart` | AN-6c gedaan (PR #812); AN-6d gedaan (PR #818), met de inklappende kop | toestelcontrole op beide tv's |
| T3 | Eerste inlog | `TvAuthView`, twee rijen en QR | hetzelfde scherm, zonder de knop Gebruik browser (K1) | `auth_screen.dart`, `tv_auth_view.dart` | AN-6f gedaan (PR #817) | toestelcontrole op beide tv's |
| T4 | Speler: hoofdstuk- of wachtrijstrook met Intro overslaan | focus blijft op de strook, Rechts gaat naar de knop en een pijl brengt je terug | hetzelfde | `markers.dart:101,113,287,296`, `navigation.dart:65,69`, `desktop_video_controls.dart:920,1031,1066,1068,1213`, `player_corner_offset.dart:64,136`, `video_controls.dart:1100`, `video_player_screen.dart:646` | gedaan in AN-6b (PR #808) | toestelcontrole op beide tv's |
| T5 | Speler: balk tijdens pauze | blijft staan | verdwijnt na de gewone wachttijd | `video_controls.dart:715` | ontwerpkeuze | K5 |
| T6 | Speler: kleinere verschillen | titel boven het beeld bij ondertitels, bevestigde spoelactie speelt altijd verder, geen hoofdstukstreepjes, geen instelknop | titel in beeld, pauze blijft pauze, streepjes instelbaar, instelknop zichtbaar | `desktop_video_controls.dart:670,933`, `timeline_slider.dart:422`, `playback_settings_screen.dart:113,159`, `track_chapter_controls.dart:256` | ontwerpkeuze | K5 |
| T7 | Speler: Pleya Fly | zoekt iPhones en iPads | knop en rij verborgen | `track_chapter_controls.dart:474`, `tv_video_tab.dart:372` | gedaan in AN-7 (PR #807) | toestelcontrole |
| T8 | Speler: veeg, touchpad en Omlaag | veeg opent paneel, klik opent strook | Omlaag opent paneel | `key_events.dart:23,27,337`, `desktop_video_controls.dart:517,530,607,618,773,843` | bewust Apple | niets; Siri Remote heeft een aanraakvlak |
| T9 | Bovenbalk, uiterlijk | één schuivende capsule | gevulde pil met ring | `tv_top_nav_item.dart:76`, `tv_top_navigation.dart:137-191,384,419` | ontwerpkeuze | K6 |
| T10 | Bovenbalk, focus en pagina wisselen | wisselt bij focus | zelfde regel (DEC-194 punt 5), eigen route | `main_screen.dart:2006` | gelijk | niets |
| T11 | Terugknop en afsluiten | Menu via de tvOS-engine | nog eens drukken om af te sluiten | `key_event_utils.dart:74,222`, `main_screen.dart:313-321,433-438,2107,2122,2209,2247,2254`, `media_detail_screen.dart:917`, `app_exit_service.dart:16`, `tvos_system_navigation_service.dart:67` | bewust Apple | niets; eigen Android-route bestaat |
| T12 | Tekst invoeren en spraak | toetsenbord van tvOS | eigen toetsenbord en microfoon | `search_screen.dart:212,259,1116,1150`, `focusable_text_field.dart:54,759,820`, `speech_search_service.dart:74,109` | bewust Apple | niets; `docs/tvos-unified-experience.md` §16.3. Microfoon zichtbaar maken is AN-3 |
| T13 | Zoeken: Omlaag vanuit het veld | altijd naar het eerste resultaat | Flutter kiest op ligging | `search_screen.dart:859` | onbekend | op toestel: komt Omlaag bij de resultaten? |
| T14 | Downloads | nergens (geen gebruikersopslag op tvOS, hoofdstuk 18.3) | in balk, detail, menu's en Mijn Pleya | `navigation_tabs.dart:264`, `detail_actions.dart:91`, `mobile_detail_info.dart:89`, `playlist_detail_screen.dart:88,95`, `library_home_settings_screen.dart:67`, `download_status_icon.dart:58`, `menu_actions.dart:81`, `menu_item_rows.dart:234`, `side_navigation_rail.dart:375`, `tv_my_pleya_screen.dart:153`, `tv_my_pleya_dock.dart:24` | bewust Apple | niets |
| T15 | Schaal van de interface | 1,85 (DEC-028, DEC-139) | dichtheid van het toestel zelf | `main.dart:1117` | bewust Apple | niets; elke TV-poort wel testen op 960 x 540 |
| T16 | Vervaging achter het spelerpaneel | uit, om geheugen | aan | `tv_panel_card.dart:57` | onbekend | op een zwak kastje: hapert het paneel? |
| T17 | Rij op het startscherm van het toestel | Top Shelf | Watch Next | `system_shelf_service.dart:83`, `main_screen.dart:1145` | gelijk | niets |
| T18 | Big P: knop en bevestigen | lang op Play/Pause; code via tvOS | geen snelknop; eigen dialoog | `tv_assistant_summon.dart:127`, `tv_assistant_confirm_flow.dart:128` | bewust Apple | niets; Big P valt buiten het plan |
| T19 | Mediaknoppen bij live tv | ook bij live tv | alleen bij gewone titels | `playback_services.dart:340,372,397,446`, `media_controls.dart:110` | onbekend | op toestel: doet Play/Pause van de afstandsbediening het bij live tv? |

De afspeellijst heeft op geen van beide TV's een eigen TV-scherm (`playlist_detail_screen.dart`).
Dat is geen Android-achterstand en hoort niet bij AN-6.

### Openzetten: bediening, tests en risico

**Regel: een poort gaat pas open als Android TV niets kwijtraakt.** Alleen een keuze van Michel maakt
daar een uitzondering op. Die zijn er twee: de knop Gebruik browser (K1), en lijstweergave en dichtheid op
Persoon en Collectie (K10).

| Nr | Pijltjes | Bestaande tests | Risico |
| --- | --- | --- | --- |
| T1 | Proef op 960 x 540: Omlaag, Rechts en Omlaag lopen goed door het raster. Sinds AN-6a staat de focus na het laden op de eerste titel en opent OK ingedrukt houden het titelmenu | `test/screens/tv/tv_person_focus_test.dart` (afstandsbediening, beide maten) | Lijstweergave en dichtheid vervallen, met akkoord (K10); verder niets verloren. Geen tvOS-kanaal |
| T2 | Omlaag vanaf elke knop bereikt de titels (AN-6c). Sinds AN-6d opent OK ingedrukt houden het volledige titelmenu en zijn alle knoppen met Links en Rechts te bereiken | `test/screens/tv/tv_collection_focus_test.dart`, `test/screens/tv/tv_collection_menu_test.dart` (afstandsbediening, beide maten) | Lijstweergave en dichtheid vervallen, met akkoord (K10). De kop klapt op beide tv's in zodra de focus in de titels staat; naam, jaar en poster staan dan in elke rij heel in beeld. Op Android TV begint de focus op Afspelen en sluit Terug het scherm, zoals op Apple TV. Akkoord van Michel op 25 december 2026 (DEC-230). Geen tvOS-kanaal |
| T3 | Sinds AN-6f hetzelfde scherm op beide tv's; de afstandsbediening staat in elke stand ergens op | `test/screens/auth_screen_tv_test.dart` (beide tv's), `test/screens/auth_screen_test.dart`, `test/screens/tv/tv_auth_view_test.dart`, `test/focus/secondary_action_focus_evidence_test.dart` | geen tvOS-kanaal. Past op 960 x 540, ook bij tekstgrootte 1,3 (hersteld in #817) |
| T4 | Proef, beide tv's: staat de focus op de knop, dan zet Links, Omhoog of Rechts hem op de spelerlaag (`_releaseSkipMarkerFocus`, `markers.dart:301`). OK en alle pijlen doen dan niets; alleen Terug werkt nog. Direct op OK drukken gaat goed. **Apple TV heeft deze fout nu ook** | `test/widgets/video_controls/tv_skip_focus_test.dart`, alleen Apple TV en zonder deze terugweg; twee van de tien gevallen falen in Android TV-stand | alleen de poorten omzetten maakt de fout zeldzamer, niet weg. `desktop_video_controls.dart:920` moet mee: zonder die maat eindigt de knop op 960 x 540 twee punten boven de tijdlijn (gemeten in de review) |

Het tweede falende geval bij T4 is een marker die de focus van zichtbare knoppen overneemt. De code
noemt dat voor andere TV's bestaand gedrag (`markers.dart:100`). Bij T4 gaat dat mee naar het
Apple-gedrag.

### Het titelmenu bij Persoon en Collectie

OK ingedrukt houden op een titel opent op het oude scherm het volledige menu
(`focusable_media_card.dart:136`): onder meer bekeken of niet bekeken, kijklijst, toevoegen aan,
beoordelen, downloaden en een externe speler, elk als de bron het kan.

| Scherm | Nieuw scherm, nu op Apple TV | Bedoeld? | Voorstel |
| --- | --- | --- | --- |
| Persoon | had geen menu; sinds AN-6a het bestaande titelmenu | Nee, geen besluit gevonden. Het scherm somt op wat het bewust weglaat en noemt het menu niet; PB-14 en MOC-25 ook niet | gemis: hersteld op beide tv's (K9), in AN-6a |
| Collectie | het volledige titelmenu op beide tv's, sinds AN-6d; Verwijderen uit collectie met beheerrecht, downloaden alleen op Android TV | Ja, K10 | gedaan |

De tv-spec (hoofdstuk 23) laat bekeken, kijklijst en beoordelen in het titelmenu toe en maakt voor deze
schermen geen uitzondering. Downloaden blijft op Apple TV weg.

De nieuwe schermen volgen ook drie weergave-instellingen niet; het oude raster wel
(`focusable_detail_screen_mixin.dart:295-301`):

- lijstweergave en dichtheid: vervallen op deze schermen, besloten met K10;
- Volledige tv-kaarten (`tvFullCardLayout`): **niet aan Michel voorgelegd, dus die blijft op Android TV
  werken**. Dat is een eis voor AN-6a en AN-6d. Kan het niet zonder onevenredig werk, dan gaat de vraag eerst
  terug naar Michel en blijft de poort van dat scherm dicht.

## 2. Android-telefoon en -tablet

| Nr | Scherm | iPhone of iPad | Android | Waar | Oordeel | Nodig |
| --- | --- | --- | --- | --- | --- | --- |
| H1 | Home, Films en Series, telefoon | `MobileHomeScreen` | hetzelfde scherm | `discover_screen.dart:1408` | gelijk | niets |
| H2 | Uitsnede van posters op gezicht | Vision | midden van het beeld | `mobile_home_screen.dart:101`, `mobile_poster_hero.dart:110`, `settings_studio_header.dart:351` | bewust Apple | niets; kanaal bestaat alleen op iOS |
| H3 | Home, tablet | eigen iPad-hero (DEC-193) | oude hero | `discover_screen.dart:296,415,1428,1438,1617,1807`, `home_hero_layout.dart:426`, `home_hero_artwork.dart:389` | ontwerpkeuze | K7 |
| H4 | Mijn Pleya: Aanvragen beheren en Seerr-meldingen | rijen zichtbaar met de juiste rechten | gelijk | `my_pleya_screen.dart:136` | gedaan in AN-6e (PR #816) | niets; voorwaarde staat onder de tabel |
| H5 | Aantallen meldingen bij aanvragen | zichtbaar | gelijk | `seerr_requests_screen.dart:531` | gedaan in AN-6e (PR #816) | niets |
| H6 | Mijn Pleya: Notificaties, en push | aanwezig | ontbreekt | `my_pleya_screen.dart:139`, `profile_session_screen.dart:641`, `pleya_push_notifications.dart:275` | bewust Apple | niets; buiten het plan, er is geen Android-dienst |
| H7 | Compacte Seerr-lijst en kop | telefoonvorm | gewone vorm | `seerr_phone.dart:10`, `seerr_issues_screen.dart:507` | ontwerpkeuze | K7 |
| H8 | Profielkeuze en wisselscherm | northstar 16 (DEC-090) | ronde tegels | `profile_switch_screen.dart:380`, `profile_switching_overlay.dart:67` | ontwerpkeuze | K7 |
| H9 | Kop van Instellingen | Studio (A-24) | gewone titel | `settings_studio_style.dart:59` | ontwerpkeuze | K7 |
| H10 | Spelerpaneel en filmkader | nieuw paneel, knoppen rond het beeld | oude panelen, knoppen in beeld | `track_chapter_controls.dart:224`, `video_controls.dart:862`, `player_corner_offset.dart:61` | ontwerpkeuze | K7 |
| H11 | Companion Remote | iPad op Home, iPhone in Mijn Pleya | tablet op Home, telefoon in Mijn Pleya | `discover_screen.dart:1282,1300` | gedaan in AN-8 (PR #814) | toestelproef: vindt een Android-telefoon een ontvanger? |
| H12 | Pleya Fly ontvangen en Meenemen | aanwezig | ontbreekt | `pleya_fly_receive.dart:24`, `settings_service.dart:613` | ontwerpkeuze | K3 |
| H13 | Terugvegen | iOS-gebaar | terugknop en gebaar via `onPopInvoked` | `focusable_detail_screen_mixin.dart:134`, `home_customize_screen.dart:67`, `home_row_wizard_page.dart:44`, `mobile_catalog_screen.dart:619`, `hub_detail_screen.dart:549`, `mobile_libraries_screen.dart:167`, `seerr_media_detail_screen.dart:390`, `mpv_config_screen.dart:97`, `playlist_detail_screen.dart:712` | gelijk | niets; de animatie van Android zelf alleen op een toestel te zien |
| H14 | Tik op statusbalk naar boven | aanwezig | ontbreekt | `ios_status_bar_tap_scroll_to_top.dart:43,52` | bewust Apple | niets; iOS-gewoonte |
| H15 | Snelscrollkroon | draait vast mee | eigen beweging | `scroll_crown.dart:147` | ontwerpkeuze | K7 |
| H16 | Contextmenu's, mappenboom, verversen bij terugkeer, knoppen verbergen | mobiele vorm | dezelfde vorm | `media_context_menu.dart:228`, `folder_tree_item.dart:152`, `discover_screen.dart:711`, `main_screen.dart:1571`, `visibility.dart:51`, `main.dart:220` | gelijk | niets |
| H17 | Downloadlocatie kiezen | verborgen | zichtbaar | `downloads_settings_screen.dart:43` | gelijk | niets; Android kan meer |
| H18 | Big P-instellingen | iPhone en iPad | ontbreekt | `profile_session_screen.dart:668` | bewust Apple | niets; buiten het plan |
| H19 | Geluid door in de achtergrond | speelt door | pauzeert | `lifecycle.dart:139`, `video_player_screen.dart:969`, `playback_services.dart:542` | ontwerpkeuze | K8 |

**Voorwaarde voor H4 en H5.** De poort vervalt niet, want ook desktop en de iOS-app op de Mac openen
`seerr_requests_screen.dart`:

- Seerr-meldingen, rij en aantallen: `PlatformDetector.isMobile(context)` en niet
  `TvDetectionService.isIOSAppOnMacSync()`. Mac en desktop krijgen er zo niets bij.
- Aanvragen beheren: `PlatformDetector.isMobile(context)`. De iOS-app op de Mac heeft die rij nu al.
- Notificaties houdt zijn eigen iOS-voorwaarde.

**Stand:** gebouwd op 24 december 2026, getoetst per platform en per recht in `my_pleya_screen_test.dart` en
`seerr_regiekamer_test.dart`. Nog niet op een toestel gezien.

Welke telefoons nu ten onrechte de tabletvorm krijgen, lost AN-2 op. Tot die fix geldt voor hen
kolom Android-tablet.

## 3. Techniek onder de schermen

| Nr | Onderdeel | Waar | Oordeel | Reden |
| --- | --- | --- | --- | --- |
| P1 | Liquid Glass | `glass_settings.dart:28,37` | bewust Apple | DEC-122 (Liquid Glass) |
| P2 | AirPlay, iCloud, sleutelhanger, beveiligde map | `airplay_service.dart:20`, `settings_screen.dart:144`, `icloud_kvs_transport.dart:40`, `pleya_keychain.dart:34`, `secure_folder_service.dart:21` | bewust Apple | Apple-diensten; Android bewaart tokens via de kluis van de app |
| P3 | Videolaag, HDR- en Dolby Vision-eigenschappen, beeldschermwissel | `player_native.dart:47,222,378-475`, `player.dart:398`, `video_player_screen.dart:269,337,1114-1128,1226-1247,1303,1723,1936`, `playback_open.dart:137`, `build.dart:334`, `video_filter_manager.dart:103`, `playback_rows.dart:241` | bewust Apple | andere speler; Android heeft ExoPlayer en eigen mpv-takken |
| P4 | HDR-schakelaar | `video_settings_sheet.dart:614`, `tv_video_tab.dart:99` | bewust Apple | Android kent de mpv-eigenschap niet |
| P5 | Verbeterfilters en sfeerlicht | `shader_service.dart:25`, `ambient_lighting_service.dart:40` | gelijk | juist op iOS uit |
| P6 | Audiosessie, systeembediening | `apple_audio_session_service.dart:163`, `audio_output_coordinator.dart:443,461`, `media_controls_manager.dart:137` | bewust Apple | Apple-audiosessie |
| P7 | Beeld in beeld | `pip_service.dart:11`, `video_pip_manager.dart:73`, `settings_service.dart:180`, `video_player_screen.dart:718` | gelijk | alle drie de platformen; TV uit |
| P8 | Dvd-schijven, ondertitelresolutie, externe spelers | `disc_source.dart:54`, `subtitle_styling_screen.dart:59`, `video_settings_sheet.dart:252`, `external_player_models.dart:229,232,273` | gelijk | Android heeft een eigen tak of meer keuze. De ondertitelresolutie verandert bij ExoPlayer alleen de scherpte van ASS, niet de grootte |
| P9 | Databasepad, offline sync, Pleya Share, resume-proef, vensterrand, downloadmap, logs | `app_database.dart`, `offline_watch_sync_service.dart`, `pleya_share_foreground.dart:18`, `pleya_share_host_service.dart:207,235`, `pleya_share_device_name.dart:14`, `pleya_share_host_screen.dart:185`, `resume_probe_cooldown.dart`, `desktop_window_padding.dart`, `download_storage_service.dart`, `logs_screen.dart:142` | gelijk | iOS en Android samen of naast elkaar genoemd |
| P10 | tvOS-databasekopie, aanwijzerbewaking, touchdienst, http-client | `main.dart:112,130,302,561`, `platform_http_client_io.dart:58-69` | bewust Apple | herstelt iOS- of tvOS-gedrag |
| P11 | Openen vanuit Bestanden | `opened_file_service.dart:18` | bewust Apple | roadmapafwijking van 11 oktober 2026 |
| P12 | Paginaovergang, rustige intro, aantal gelijktijdige synchronisaties | `mono_theme.dart:99`, `intro_splash.dart:73`, `sync_run.dart:112` | gelijk | elk platform zijn eigen waarde |
| P13 | Automatisering voor Pleya Verify | `automation_server.dart:325`, `automation_ids.dart:102` | bewust Apple | Pleya Verify kent geen Android; geen appfunctie |

## AN-7: Pleya Fly op Android TV

Er werkt vandaag geen betrouwbare route, wel een knop.

- De knop staat er voor elke TV (`track_chapter_controls.dart:474`); de rij in het paneel volgt
  `canHandoff` (`track_controls.dart:160`).
- De TV toont alleen ontvangers die zich als iOS melden (`pleya_fly_receive.dart:18-27`).
- Een iPhone antwoordt alleen op een oproep van een Apple TV (`lan_discovery_service.dart:341`).
  Android TV meldt zich als Android (`companion_remote_provider.dart:146`).
- De andere kant op toont de iPhone alleen Apple TV's (`playback_handoff_sheet.dart:102`,
  `fly_follow_puller.dart:189`).
- Komt de eigen oproep van een iPhone toch binnen, dan zou het kunnen werken. De code noemt die
  oproep onbetrouwbaar. Dat blijft onbekend zonder toestel.

**Doen:** verbergen op Android TV met één voorwaarde in `canHandoff`, zodat knop en rij samen gaan.
`test/widgets/video_controls/pleya_fly_button_test.dart` gebruikt Apple TV en blijft ongewijzigd groen.

**Stand:** gebouwd op 24 december 2026, getoetst in `tv_pleya_fly_platform_test.dart` (knop en rij, beide tv's).
Nog niet op een Android TV gezien.

## AN-8: Companion Remote op de Android-telefoon

In de code zit geen Apple-poort die de telefoon als afstandsbediening tegenhoudt. Wat ontbreekt is de
ingang: `MobileRemoteScreen` opent alleen vanuit de oude startpagina (`discover_screen.dart:1282,1300`),
en telefoons krijgen `MobileHomeScreen`. **Dat geldt ook voor de iPhone.**

Voorwaarden om te werken:

1. Een actief profiel met een identiteit: Plex Home, Jellyfin of een ticket van Pleya Server (DEC-207).
   Anders toont `discovery_view.dart` een melding.
2. Telefoon en ontvanger op hetzelfde netwerk. Vinden gaat met een UDP-oproep op poort 48633; adres
   zelf invullen kan ook.
3. Een ontvanger die luistert. Desktop en Apple TV staan standaard aan, **Android TV standaard uit**
   (`settings_service.dart:601`); de schakelaar staat bij Afspelen (`playback_rows.dart:70`).

De ontvanger zendt elke drie seconden een oproep naar 255.255.255.255; de telefoon luistert alleen.
Android gooit zulke broadcasts weg zolang geen app een `MulticastLock` vasthoudt (pakketfilter APF:
[documentatie](https://source.android.com/docs/core/connect/android-packet-filter), `ApfFilter.java` in
AOSP). De app houdt dat slot daarom vast tijdens het zoeken, en alleen met de app in beeld
(`wifi_multicast_lock.dart`, `BeaconMulticastLock.kt`). Zelf een adres invullen gaat over TCP en heeft
het slot niet nodig.

**Let op bij targetSdk 37:** dan vraagt elk verkeer op het eigen netwerk de toestemming
`ACCESS_LOCAL_NETWORK`, ook servers thuis
([documentatie](https://developer.android.com/privacy-and-security/local-network-permission)). Nu is het 36
en hoeft dat niet.

**Plek:** een rij naast Samen kijken in Mijn Pleya (`my_pleya_screen.dart:228`), op de
Android-telefoon en de iPhone (K4). Tablet en iPad houden hun ingang in de oude startpagina. Op een TV zou die rij de omgekeerde rol openen; dat is eerder bewust niet gedaan (DECISIONS,
"Pleya Remote is bewust níet meeverhuisd").

**Stand:** gebouwd op 24 december 2026. De rij volgt `isPhone`, dezelfde grens als de startpagina, dus elk
toestel in de hand heeft precies één ingang (`my_pleya_screen_test.dart`, `discover_screen_test.dart`). Nog niet op een toestel gezien.

## Bouwlijst

Eén PR per regel, in deze volgorde. Overal: een test in Android TV- of Android-stand die zonder de
wijziging faalt, bestaande iOS- en tvOS-tests ongewijzigd groen tenzij een besluit hieronder ze raakt, en beeldbewijs. Pleya Verify kent
geen Android; beeld komt dus uit widgettests of een emulator, en dat staat zo in de PR.

**Ook Apple TV verandert**, met akkoord van Michel (24 december 2026):

- K9, precies drie fouten: Persoon zonder titelmenu (AN-6a), vastlopen bij Intro overslaan (AN-6b) en Omlaag
  in Collectie (AN-6c). Ze gaan op Apple TV mee met de volgende TestFlight-build.
- K10: het volledige titelmenu in Collectie (AN-6d).

- Aanvulling op K9: elke plek waar de bediening vastloopt wordt op beide tv's hersteld en achteraf gemeld
  ([DEC-230, aanvulling](../../DECISIONS.md#dec-xxx-android-vier-keuzes)). Gevonden in de speler: zie bij AN-6b.

Verder verandert Apple TV niet; een andere fout of een vormkeuze gaat eerst terug naar Michel. Voor elke PR
die Apple TV raakt geldt:

- lees eerst `docs/tvos-fysieke-correctieronde.md` en zet de fout daar als regel in de tabel **voordat**
  het werk begint, met oorzaak en eigenaar; na de merge komen status en SHA erbij;
- lever ook tvOS-bewijs volgens `docs/agents/ui-and-tv.md`.

| Volgorde | Punt | Inhoud | Klaar als |
| --- | --- | --- | --- |
| 1 | AN-7 | Pleya Fly verbergen op Android TV (T7) | knop en rij weg op Android TV, aanwezig op Apple TV |
| 2 | AN-6a | Persoon: titelmenu op beide tv's, daarna de poort naar `isTV` (T1) | Volledige tv-kaarten werkt op Android TV zoals nu, met test; OK ingedrukt houden opent het menu in beide TV-standen, met downloaden alleen op Android TV; pijltjestest van opening tot raster en terug naar de balk |
| 3 | AN-6b | Speler: poorten van T4 naar `isTV`, ook `desktop_video_controls.dart:920`, en `_releaseSkipMarkerFocus` keert bij een open strook terug naar die strook, op beide tv's | rode test eerst voor Links, Omhoog en Rechts (zonder hoekkaart) vanaf de knop, in beide TV-standen: focus terug op de strook en de pijlen werken. `tv_skip_focus_test` slaagt in beide standen; de knop houdt op 960 x 540 dezelfde ruimte boven de tijdlijn als op Apple TV |
| 4 | AN-6c | Collectie: Omlaag naar het raster herstellen, ook voor Apple TV (T2) | rode test eerst, daarna groen op beide TV's |
| 5 | AN-6d | Collectie: downloaden, synchronisatieregel en titelmenu, daarna de poort open (T2) | Android TV verliest geen actie, ook niet per titel; Volledige tv-kaarten werkt op Android TV zoals nu, met test; Verwijderen uit collectie blijft met beheerrecht; Apple TV krijgt geen downloaden |
| 6 | AN-6e | Aanvragen beheren en Seerr-meldingen op Android (H4, H5) | rijen volgen de rechten; geen Notificaties op Android; niets nieuws op desktop en in de iOS-app op de Mac |
| 7 | AN-8 | Rij Companion Remote in Mijn Pleya (H11), op Android en iPhone (K4) | opent `MobileRemoteScreen` op iPhone en Android, niet op TV |
| 8 | AN-6f | Eerste inlog naar `isTV`, zonder Gebruik browser (T3, K1) | inloggen met Plex kan met de QR-code, zonder code om over te typen; Jellyfin en Emby houden naam en wachtwoord, Jellyfin ook Quick Connect; `secondary_action_focus_evidence_test.dart` aangepast; past op 960 x 540 bij tekstgrootte 1,0 en 1,3 |

**Stand 25 december 2026:** gemerged zijn AN-7 (#807), AN-6a (#810), AN-6b (#808), AN-6c (#812), AN-6d
(#818), AN-6e (#816), AN-6f (#817) en AN-8 (#814, vervolg #819). De bouwlijst is daarmee klaar; niets is op een
toestel gezien. De stand van de andere punten staat in [het plan](PLAN.md#stand-van-het-werk).

AN-6b raakt de speler, die in de roadmap als A-11/A-12 na dit plan komt. Hij staat hier omdat T4 de
bediening laat vastlopen; de rest van de speler (T5 en T6) blijft daar.
Stand 25 december 2026: gemerged in #808 en met widgettests getoetst op beide tv's, nog niet op een toestel gezien;
zie `PLR-SKIPSTRIP-1224` in de tvOS-correctieronde. Onder de aanvulling op K9 gaan in dezelfde PR zes
andere plekken mee waar de speler vastliep, op beide tv's: `PLR-SKIPBAR-1224`, `PLR-STRIPSCROLL-1224`,
`PLR-STILLSTRIP-1224`, `PLR-STRIPSWAP-1224`, `PLR-NOTIMELINE-1224` en `PLR-CONTROLLOST-1224`.
Zonder bedienrecht bij Samen kijken gaat de strook met hoofdstukken en wachtrij op beide tv's niet open.

Gevolg van T4 op Android TV, gelijk aan Apple TV: begint de intro terwijl de balk in beeld is, dan pakt
Intro overslaan de focus niet, en de knop verdwijnt samen met de balk. Vroeger pakte hij de focus en
bleef hij staan. Haalt de kijker de balk terug, dan is de knop er weer zolang de intro duurt.

## Keuzes van Michel

### Besloten op 24 december 2026

Vastgelegd in [DEC-230 (Android, vier keuzes)](../../DECISIONS.md#dec-xxx-android-vier-keuzes).

Op 25 december 2026 legden we twee onderdelen van de bouwlijst opnieuw aan Michel voor, en hij
beantwoordde ze dezelfde dag: AN-6d op de hoge kop van Collectie, omdat de naam van een
titel op Android TV anders nergens te lezen is, en AN-6f op inloggen bij Plex met alleen een QR-code.
Voor AN-6f koos hij die dag "Nu QR, code later": Plex heeft geen code om over te typen. Een korte code
komt als aparte klus voor beide tv's, met een eigen beveiligingsreview.

AN-6d is dezelfde dag beantwoord met "Ja, op beide tv's": de kop van Collectie klapt in zodra je in de
titels staat. Zie de aanvulling bij punt 4 van DEC-230.

| Nr | Vraag | Antwoord | Gevolg |
| --- | --- | --- | --- |
| K1 | Mag Gebruik browser weg bij de eerste inlog op Android TV? | "Ja, weg"; op 25 december, toen bleek dat Plex geen code om over te typen heeft: "Nu QR, code later" | AN-6f; de korte code is een aparte klus voor beide tv's |
| K4 | Rij Companion Remote ook op de iPhone? | "Ja, ook iPhone" | AN-8, op Android-telefoon en iPhone |
| K9 | Drie genoemde fouten ook op Apple TV herstellen? | "Ja, op beide tv's"; later die dag ook voor andere plekken waar de bediening vastloopt: "Ja, en ook zulke fouten" | AN-6a, AN-6b, AN-6c |
| K10 | Titelmenu in Collectie volledig, of alleen Verwijderen uit collectie? | "Volledig menu, beide" | AN-6d; lijstweergave en dichtheid gelden op Persoon en Collectie op Android TV niet meer, net als op Apple TV |

### Later, met aanbeveling

Sinds 25 december 2026 voorgelegd aan Michel als vraag V9 in
[VOOR-MICHEL](../2026-12-21-pleya-afmaken/VOOR-MICHEL.md#2-vragen), nog niet beantwoord. Ze houden dit werk
niet op; tot hij kiest blijft alles zoals het is.

| Nr | Keuze | Aanbeveling |
| --- | --- | --- |
| K2 | Android TV standaard laten luisteren als ontvanger van Companion Remote? | Nu uit laten. Na een geslaagde eigen proef met Android TV als ontvanger opnieuw aan Michel voorleggen; dan aanzetten, net als Apple TV |
| K3 | Pleya Fly echt maken voor Android TV, telefoon en tablet? | Nu niet. Eigen werkpakket: het protocol moet Android herkennen, beide kanten op |
| K5 | Kleinere spelerverschillen op Android TV (T6), en de balk laten staan tijdens pauze (T5) | Bij A-11/A-12 beslissen, niet in dit plan. Bij T5 meewegen dat een stilstaand beeld op oled kan inbranden |
| K6 | Schuivende capsule in de bovenbalk van Android TV | Zo laten. De huidige pil werkt en is getest; het uitlezen van Verminder doorzichtigheid bestaat alleen op tvOS |
| K7 | iPhone- en iPad-vormgeving op Android: tablet-Home, Seerr-lijst, profielkeuze, Studio-kop, spelerpaneel, snelscrollkroon | Zo laten voor deze uitgave, zoals het plan voor de meeste al zegt. Later per scherm kiezen |
| K8 | Geluid door laten spelen in de achtergrond op Android | Nu niet. Het is een nieuwe functie en vraagt een voorgronddienst |

## Wat alleen een toestel kan zeggen

Michel doet dit in deel E en F van de [toestelronde](../2026-12-21-pleya-afmaken/TOESTELRONDE.md).

- T13 Omlaag in Zoeken, T16 vloeiendheid van het spelerpaneel, T19 mediaknoppen bij live tv.
- Of een Android-telefoon ontvangers vindt (AN-8), op 5 GHz en 2,4 GHz, met een Mac en een Apple TV: binnen
  tien seconden in de lijst, ook na scherm uit en weer aan. Tijdens het zoeken staat `pleya:beacons` in
  `adb shell dumpsys wifi`; na verlaten van het scherm of de app niet meer. Blijft de lijst leeg, vul dan
  `<ip-adres>:48632` in: werkt dat wel, dan ligt het aan het zoeken.
- Leesbaarheid en afsnijding op echte TV's: 960 x 540 is een aanname voor de gangbare dichtheid.
- De terug-animatie van recente Android-versies (H13).
