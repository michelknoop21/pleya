# Dekkingskaart iPhone, iPad, Apple TV, macOS, Windows en Linux

Roadmap: REG-01. Gelezen op 25 december 2026 op `main` `42c76382d`, in de code, de workflows en de
uitgevoerde runs op GitHub. Voor deze kaart is niets op een toestel gezien. Android staat in een
[eigen kaart](../plans/2026-12-24-android/DEKKINGSKAART.md).

Dit is een kaart van het bewijs per onderdeel. Het is geen vergelijking per venster met de
goedgekeurde ontwerpen; die eis uit de [roadmap](../ROADMAP.md) blijft open onder REG-01.

## Wat er echt draait

| Taak | Wanneer | Wat hij bewijst | Wat niet |
| --- | --- | --- | --- |
| **Unit Tests** (`ci.yml`) | Elke PR en elke push naar `main` die de app raakt | Alle bestanden onder `test/`, ook de goldens, op Linux met nagebootste servers en een nagebootste speler | Geen echte video of echt geluid, geen native code. Een tak achter `Platform.isIOS`, `isMacOS` of `isWindows` draait niet; het thema van een platform instellen verandert dat niet |
| **Verify, macOS** (`pleya-verify.yml`) | Idem, niet verplicht voor een merge | `macos.smoke.boot`: de Mac-app bouwt, start, en komt na een inlog buiten het scherm om op het hoofdscherm | Geen enkel ander scherm |
| **Verify, iPhone-simulator** (idem) | Idem, niet verplicht voor een merge | `discover.layout`, `ios.unified.artwork-fallback`, `ios.library.quick-picker` | Geen iPad, geen speler, geen inlogscherm |
| **Verify, tvOS-simulator** (idem) | Elke maandag, of met de hand | `tvos.smoke.boot`, `tvos.my-pleya.libraries-remote-hold`, `tvos.nav.held-press-lands-once`, `tvos.profile.picker` | Draait niet op een PR. Geen speler, geen echte afstandsbediening |
| **Requests-scenario's** (idem) | Alleen met de hand | `tvos.`, `ios.`, `ipados.` en `macos.requests.discovery-filters` | Laatst geslaagd op 5 november 2026, op een branch, dus niet op de huidige code |
| **Verify, portable** (idem) | Bij wijzigingen aan Pleya Verify | De scenariobestanden zijn goed geschreven | Er wordt geen scenario uitgevoerd |
| **Build** (`build.yml`) | Alleen met de hand | Eén run, op 17 augustus 2026, op een branch: Linux bouwde voor x64 en arm64 | Windows, macOS en iOS stonden in die run uit |

Er zijn 184 scenario's. Vier draaien bij elke wijziging aan de app, vier elke week, vier alleen met de hand.
**De andere 172 draaien in geen enkele taak.** Wat daar ooit lokaal van slaagde staat met datum in de
registers; in deze kaart telt het niet als bewijs.

Ook zonder taak: de native tests in `ios/RunnerTests` en `macos/RunnerTests`, en de proef voor de
meldingenextensie (`scripts/test_push_content.sh`). Tests die een Verify-build of een map voor schermbeelden
vragen slaat CI over.

## Gedeeld door alle platforms

Namen van tests staan zonder `test/` ervoor en zonder `_test.dart` erachter. Alles in deze kolom draait in
Unit Tests, tenzij er een Verify-scenario staat.

| Onderdeel | Automatisch bewezen | Vraagt een toestel | Niet te bewijzen |
| --- | --- | --- | --- |
| Praten met Plex, Jellyfin, Emby en Pleya Server | `services/plex_mappers`, `services/jellyfin_mappers`, `services/jellyfin_emby_migration`, `pleya_server/`, met nagebootste antwoorden | Eén keer inloggen en afspelen per soort server | Dat een dienst zijn antwoorden niet verandert |
| Hervatten en voortgang | `services/playback_resume_resolver`, `services/playback_progress_tracker`, `screens/video_player/start_position_chain` | Stoppen op het ene toestel, verder op het andere | |
| Dezelfde titel op twee servers | `services/unified_grouping_service`, `media/canonical_media_identity`, `services/data_aggregation_bridge` | Een serie die per server anders genummerd is | Dat elke afwijkende nummering herkend wordt |
| Ondertitelgrootte | `services/subtitle_override_coordinator`, `services/video_filter_manager`, `screens/video_player/subtitle_font_size` | Hoe groot het echt in beeld staat | Beeldondertitels volgen de grootte niet |
| Audiokeuze en luidheid | `services/audio_output_decision`, `services/loudness_planner`, `mpv/mpv_apple_audio_output` | Of het uit alle luidsprekers komt | |
| iCloud | `services/icloud_sync_service`, `services/preferences/`, met een nagebootste iCloud | Twee toestellen op hetzelfde account | Hoe snel Apple iets doorgeeft |
| Pleya Fly en afstandsbediening | `services/companion_remote/`, over een lokale verbinding | Twee toestellen op dezelfde wifi, ook na slaap | |
| Downloads en offline | `services/download_manager_service`, `services/offline_watch_replay` | Een echte download en vliegtuigstand | |

## iPhone

| Onderdeel | Automatisch bewezen | Vraagt een toestel | Niet te bewijzen |
| --- | --- | --- | --- |
| Starten en inloggen | `discover.layout` start de app; `screens/auth_screen` toetst de keuzes. De scenario's loggen buiten het inlogscherm om in | Zelf inloggen en na dagen nog ingelogd zijn | |
| Profielkeuze en pincode | `screens/profile/profile_switch_screen`, `widgets/pin_entry_dialog`, `widgets/profile_switching_overlay` | Leesbaar in licht en donker | |
| Home, Films, Series | `discover.layout`, `ios.unified.artwork-fallback`, `screens/home/mobile_home_screen`, `screens/home/mobile_landing_screen`, `screens/home/mobile_catalog_screen` | Vloeiend scrollen in een grote bibliotheek, de kroon onder je duim | |
| Titelpagina en bronkeuze | `screens/media_detail/mobile_poster_hero`, `screens/media_detail/detail_primary_actions`, `widgets/mobile/mobile_source_picker_sheet` | Uitsnede op gezichten (Vision) | |
| Bibliotheken en Mijn Pleya | `ios.library.quick-picker`, `screens/libraries/mobile_libraries_screen`, `screens/my_pleya_screen` | niets extra | |
| Zoeken, kijklijst, aanvragen, instellingen | `screens/search_screen`, `screens/watchlist_screen`, `screens/seerr/mobile_seerr_discover_view`, `screens/settings/settings_phone_page` | niets extra | |
| Bediening van de speler | `widgets/video_controls/phone_tracks_panel`, `widgets/video_controls/mobile_video_controls_glass` | Draaien, beeld in beeld, bellen tijdens een film | |
| Beeld en geluid | Niets | Alles: HDR, geluid, lange film, andere kwaliteit | |
| Meldingen | `screens/pleya_notifications_screen`, alleen de instellingen | Aankomst, poster, na vliegtuigstand | Dat Apple elke melding aflevert |
| VoiceOver | Losse namen, in `widgets/video_controls/phone_tracks_panel` en `screens/media_detail/mobile_poster_hero` | De volgorde en of het te volgen is | |

## iPad

Geen enkel iPad-scenario draait vanzelf. Wat hier staat komt uit widgettests op iPad-maat.

| Onderdeel | Automatisch bewezen | Vraagt een toestel | Niet te bewijzen |
| --- | --- | --- | --- |
| Starten | Niets; de iPhone-simulator bouwt wel dezelfde app | Starten en inloggen | |
| Home liggend en staand | `screens/home/ipad_home_hero`, `screens/discover_hero_activation` (ook met toetsenbord) | Draaien terwijl Home open staat | |
| Titelpagina | `screens/media_detail_desktop_header_density` | Uitsnede en leesbaarheid | |
| Navigatie en panelen | `navigation/phone_tabset`, `widgets/overlay_sheet_geometry` | Split View, smal en breed | |
| Profielkeuze | `screens/profile/profile_switch_screen`, op iPad-maat | niets extra | |
| Aanvragen | `screens/seerr/seerr_iphone_only_chrome`, `screens/seerr/seerr_discovery_filters` | niets extra | |
| Speler | Alleen dat de iPad zijn eigen spoorkeuze houdt: `widgets/video_controls/phone_tracks_panel` | Alles: beeld, geluid, bediening | |

## Apple TV

| Onderdeel | Automatisch bewezen | Vraagt een toestel | Niet te bewijzen |
| --- | --- | --- | --- |
| Starten | `tvos.smoke.boot`, wekelijks | Starten na een nacht slaap | |
| Inloggen, QR en korte code | `screens/auth_screen_tv`, `screens/auth/plex_pin_auth_flow`, met een nagebootste Plex | Echt inloggen bij Plex, met code en met QR | |
| Ingelogd blijven | `connection/tvos_login_backup`, `profiles/pleya_server_credentials` | Een paar dagen gewoon gebruiken | Dat tvOS de opslag wist; dat kan niet op commando |
| Bovenbalk en terugknop | `tvos.nav.held-press-lands-once`, `widgets/tv/tv_top_navigation`, `screens/tv/tv_back_affordance` | Het gevoel van de echte afstandsbediening | |
| Home en Verder kijken | `screens/tv/tv_content_feed`, `goldens/tv_home_production_golden` | Leesbaar vanaf de bank, scherp in 4K, niets afgesneden | |
| Films, Series, filters | `screens/tv/tv_catalog_filter_rail`, `widgets/tv/tv_unified_media_grid`, `goldens/tv_unified_catalog_golden` | Vloeiend in een grote bibliotheek | |
| Titelpagina, persoon, collectie | `screens/media_detail/tv/tv_detail_movie`, `screens/media_detail/tv/tv_detail_series`, `screens/tv/tv_person_focus`, `screens/tv/tv_collection_menu` | Eén rondje met de afstandsbediening | |
| Mijn Pleya, bibliotheken, profielen | `tvos.my-pleya.libraries-remote-hold`, `tvos.profile.picker`, `screens/tv/tv_my_pleya_screen` | niets extra | |
| Zoeken | `screens/tv/tv_search_view`, `screens/search_screen` | Het toetsenbord en dicteren van tvOS | |
| Aanvragen en instellingen | `screens/tv/tv_seerr_requests_view`, `screens/settings/settings_tv_page` | niets extra | |
| Live tv | `screens/livetv/live_tv_tv_shell`, `services/live_tv_playback_session` | Een zender kijken, als je een tuner hebt | |
| Speler: paneel, Menu, Intro overslaan | `widgets/video_controls/tv_panel_skip_marker_focus`, `widgets/video_controls/tv_player_focus_trap`, `widgets/tv_info_panel` | PLR6: het stuk tussen afstandsbediening en app zit in geen test | |
| Beeld en geluid | `screens/video_player/apple_tv_demuxer_limits` toetst alleen de grenzen van de buffer | Alles: Dolby Vision, HDR, meerkanaals geluid, geheugen bij 4K | Of kleuren "goed" zijn; dat blijft kijken |
| VoiceOver en minder beweging | Namen in `widgets/tv/tv_unified_media_card_semantics` en `widgets/tv/tv_unified_context_menu_semantics` | Of het te volgen is | |

## macOS

| Onderdeel | Automatisch bewezen | Vraagt een toestel | Niet te bewijzen |
| --- | --- | --- | --- |
| Bouwen en starten | `macos.smoke.boot` | De versie uit TestFlight: die is anders ondertekend dan de testbuild | |
| iCloud houdt de app niet op | `scripts/test_icloud_kvs_thread.sh`, in dezelfde taak | Synchroniseren met een tweede toestel | |
| Zijbalk en vensterindeling | `widgets/side_navigation_rail`, `screens/main_screen_layout`, `widgets/overlay_sheet_geometry` | Vensters verslepen, volledig scherm | |
| Titelpagina en kaarten | `screens/media_detail_desktop_header_density`, `widgets/hover_boxart_overlay` | Muis en toetsenbord door elkaar | |
| Bediening van de speler | `widgets/video_controls`, `services/keyboard_shortcuts_service` | Filmbeeld in venster en volledig scherm | |
| Bestand openen vanuit Finder | `services/opened_file`, alleen nadat de app het bestand kreeg | "Openen met" zelf | |
| Beeld en geluid | Niets | Alles, ook geluid naar een receiver | |

## Windows

Er is geen uitgave en geen testtoestel. In de zichtbare runs op GitHub is de Windows-app nooit gebouwd.

| Onderdeel | Automatisch bewezen | Vraagt een toestel | Niet te bewijzen |
| --- | --- | --- | --- |
| Bouwen, installeren, starten | Niets | Een build en een Windows-pc | |
| Schermen | Alleen het gedeelde deel, en dat drie zaken er terecht niet staan: `screens/my_pleya_screen`, `screens/seerr/seerr_regiekamer`, `screens/settings/appearance_liquid_glass` | Alles | |
| Venster, schermmodus en speler (`windows/runner`, `services/native_window_service.dart`) | Niets | Alles | |

## Linux

Er is geen uitgave. De tests draaien op Linux, maar zonder venster en zonder echte speler.

| Onderdeel | Automatisch bewezen | Vraagt een toestel | Niet te bewijzen |
| --- | --- | --- | --- |
| Bouwen | Eén keer, 17 augustus 2026, op een branch; sindsdien niet | Een nieuwe build, en starten op een echte pc | Dat het op elke distributie werkt |
| Schermen | Het gedeelde deel, en dezelfde drie tests als bij Windows | Alles | |
| Venster, pakketten en speler (`linux/runner`, `linux/packaging`) | Niets | Alles | |

## Wat dit betekent

1. **Afspelen is nergens automatisch bewezen.** De toestelronde is daarvoor het enige bewijs.
2. **De iPad en de Mac staan er het magerst voor** van de toestellen met een uitgave.
3. **Een groen scenario in een register kan oud zijn.** Kijk naar de datum; CI herhaalt het niet.
4. **De wekelijkse tvOS-taak kan ongemerkt rood zijn.** Op 7 december faalde het starten; op 14 en 21 december
   slaagden alle vier. Op 21 december faalde wel een iPhone-scenario (`ios.unified.artwork-fallback`), dat op 25 december op `main` weer slaagde.
5. **Over Windows en Linux is geen uitspraak mogelijk** tot er een build is die iemand gestart heeft.

Wat een toestel vraagt staat in gewone stappen in de
[toestelronde](../plans/2026-12-21-pleya-afmaken/TOESTELRONDE.md). Windows en Linux zitten daar niet in.
