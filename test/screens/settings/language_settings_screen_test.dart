/// LANG1 / DEC-109, negatieve controles O tot en met R: de pagina Taal en
/// ondertitels (31 A) en de serievoorkeur-sheet (31 B).
///
/// Verwijst naar `LanguageSettingsScreen`, die vóór deze bouwronde niet
/// bestaat: dit bestand compileert niet op de code van `eae19cb4`, en dat is de
/// vastgelegde rode uitkomst.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/widgets/setting_tile.dart';
import 'package:pleya/focus/focusable_wrapper.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_user_profile.dart';
import 'package:pleya/media/pleya_profile_language_preferences.dart';
import 'package:pleya/media/track_language_choice.dart';
import 'package:pleya/screens/settings/language_settings_screen.dart';
import 'package:pleya/services/pleya_profile_language_preference_store.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/storage_service.dart';
import 'package:pleya/services/track_preference_store.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/pleya_server_client.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/widgets/notice/notice_controller.dart';
import 'package:provider/provider.dart';
import 'package:pleya/utils/external_ids.dart';

import '../../test_helpers/prefs.dart';

MediaItem _episode({String show = 'show7', String title = 'Severance'}) => MediaItem(
  id: '$show-ep',
  backend: MediaBackend.plex,
  kind: MediaKind.episode,
  grandparentId: show,
  grandparentTitle: title,
  serverId: 'nas',
  parentIndex: 2,
  index: 4,
);

/// Een Pleya Server die de taalkeuze per account bewaart. [answer] is wat hij
/// op een wisverzoek zegt; [cleared] houdt bij welke series hij moest wissen.
class _PleyaServer implements PleyaServerClient {
  _PleyaServer({this.account = 'acct', this.answer = true, this.answered = true, this.keeps = true});
  final String account;
  final bool answer;

  /// Of de server sinds de start al gezegd heeft wat hij kan, en of hij de
  /// taalkeuze bewaart. Zolang hij niet antwoordde staat alles op "niet".
  final bool answered;
  final bool keeps;
  @override
  bool get identityCapabilitiesKnown => answered;
  final List<String> cleared = [];

  @override
  ServerId get serverId => ServerId('pleya');
  @override
  MediaBackend get backend => MediaBackend.pleyaServer;
  @override
  PleyaServerConnection get connection => PleyaServerConnection(
    id: pleyaServerConnectionId(serverId: 'pleya', userId: account),
    baseUrl: 'http://pleya.test',
    serverId: 'pleya',
    serverName: 'Pleya',
    userName: 'kijker',
    refreshToken: 'x',
    createdAt: DateTime(2026, 1, 1),
  );
  @override
  ServerCapabilities get capabilities => ServerCapabilities(trackPreferencePersistence: answered && keeps);
  @override
  Future<bool> clearItemTrackPreference(String itemId, {String? expectedAccountId}) async {
    cleared.add(itemId);
    return answer;
  }

  @override
  // De beheerder hangt er bij het aanmelden zijn rechtencontroles aan.
  dynamic noSuchMethod(Invocation invocation) => invocation.isSetter ? null : super.noSuchMethod(invocation);
}

MediaItem _pleyaEpisode() => MediaItem(
  id: 'ep-uuid',
  backend: MediaBackend.pleyaServer,
  kind: MediaKind.episode,
  grandparentId: 'show-uuid',
  grandparentTitle: 'Severance',
  serverId: 'pleya',
  parentIndex: 2,
  index: 5,
);

const _numbers = ExternalIds(tmdb: 95396, tvdb: 371980);

/// Plex heeft de audiotaal, op Pleya Server koos de kijker een ondertitel.
Future<void> _seriesOnTwoServers() async {
  await TrackPreferenceStore.saveAudio(_episode(), language: 'nl', seriesIds: _numbers);
  await Future<void>.delayed(const Duration(milliseconds: 3));
  await TrackPreferenceStore.saveSubtitle(
    _pleyaEpisode(),
    language: 'en',
    serverAccountId: 'acct',
    seriesIds: _numbers,
    ownOnly: true,
  );
}

Future<void> _pumpPage(WidgetTester tester, {MediaServerClientForTest? server}) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final app = MaterialApp(theme: monoTheme(dark: true), home: const LanguageSettingsScreen());
  await tester.pumpWidget(
    InputModeTracker(
      child: server == null
          ? app
          : ChangeNotifierProvider<MultiServerProvider>.value(value: _servers(server), child: app),
    ),
  );
  // The page's own load is async (profile scope, stored preferences) and the
  // preference stores go through `SharedPreferencesWithCache`, which testWidgets
  // will not drive on its own.
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pumpAndSettle();
}

typedef MediaServerClientForTest = _PleyaServer;

MultiServerProvider _servers(_PleyaServer server) {
  final manager = MultiServerManager()..debugRegisterClientForTesting(server);
  final provider = MultiServerProvider(manager, DataAggregationService(manager));
  addTearDown(provider.dispose);
  return provider;
}

/// "Gebruik globale voorkeur" op de rij van Severance, met de afstandsbediening.
Future<void> _clearSeverance(WidgetTester tester) async {
  await _selectByText(tester, 'Severance');
  await _selectByText(tester, 'Use global preference');
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
  await tester.pumpAndSettle();
}

/// Focus the row carrying [text] and press SELECT, the way a remote does.
///
/// `FocusableWrapper` is deliberately keyboard and remote only — it has no tap
/// handler of its own — so a row inside a TV panel is reached this way and not
/// with `tester.tap`.
Future<void> _selectByText(WidgetTester tester, String text) async {
  final candidates = tester
      .widgetList<Focus>(find.ancestor(of: find.text(text), matching: find.byType(Focus)))
      .where((focus) => focus.focusNode != null)
      .toList();
  expect(candidates, isNotEmpty, reason: 'no focusable ancestor for "$text"');
  candidates.first.focusNode!.requestFocus();
  await tester.pumpAndSettle();
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    resetSharedPreferencesForTest();
    // Both stores serialise writes through a static future chain, and a link
    // created in a torn-down test zone never completes: without this the second
    // test in this file waits on the first one's queue forever, behind a
    // spinner that never settles.
    TrackPreferenceStore.resetForTesting();
    PleyaProfileLanguagePreferenceStore.resetForTesting();
    SettingsService.resetForTesting();
    await (await StorageService.getInstance()).clearActiveProfileId();
    await (await SettingsService.getInstance()).write(
      SettingsService.trackLanguagePreferences,
      const <String, TrackLanguageChoice>{},
    );
    await (await SettingsService.getInstance()).write(
      SettingsService.pleyaProfileLanguagePreferences,
      const <String, PleyaProfileLanguagePreferences>{},
    );
    TrackPreferenceStore.deviceNameProvider = () async => 'Apple TV';
    noticeController.debugReset(notify: false);
    addTearDown(() => noticeController.debugReset(notify: false));
  });

  // A page that is disposed mid-load leaves its store reads in flight, and the
  // stores serialise every write through one static lock. Resetting
  // `SettingsService` underneath a queued action strands that lock, and the
  // *next* test then waits on it forever behind a spinner that never settles.
  // Draining here costs a tick and keeps each test independent.
  tearDown(() => Future<void>.delayed(const Duration(milliseconds: 100)));

  // ────────────────────────────────────────────────────────────────
  // CONTROL O — de pagina toont de globale voorkeur en de twee schakelaars
  // ────────────────────────────────────────────────────────────────
  testWidgets('CONTROL O — de globale rijen en de twee schakelaars staan op deze pagina', (tester) async {
    await tester.runAsync(
      () => PleyaProfileLanguagePreferenceStore.write(
        const PleyaProfileLanguagePreferences(
          subtitleLanguage: 'nl',
          subtitleFallbackLanguage: 'en',
          useOriginalAudio: true,
        ),
      ),
    );

    await _pumpPage(tester);

    // A-24b (series `ios/05`): the rows carry the Studio labels.
    expect(find.text(t.settingsStudio.preferredAudio), findsOneWidget);
    expect(find.text(t.settingsStudio.preferredSubtitles), findsOneWidget);
    expect(find.text('Original language'), findsOneWidget);
    expect(find.text('Dutch'), findsOneWidget);
    // The subtitle fallback, and App-taal's own value (the test runs in English).
    expect(find.text('English'), findsNWidgets(2));
    // The two switches moved here from Instellingen ▸ Afspelen (DEC-109 lid 9).
    expect(find.byType(Switch), findsNWidgets(2));
  });

  // Michel, 25 October 2026: App-taal is the first row of Taal en ondertitels,
  // above the audio and subtitle preferences, under its own id.
  testWidgets('A-24b: App-taal opens the page, above the audio and subtitle preferences', (tester) async {
    await _pumpPage(tester);

    final appLanguage = find.text(t.settings.language);
    expect(appLanguage, findsOneWidget);
    expect(
      tester.getTopLeft(appLanguage).dy,
      lessThan(tester.getTopLeft(find.text(t.settingsStudio.preferredAudio)).dy),
    );
    expect(
      find.byWidgetPredicate((w) => w is SettingNavigationTile && w.automationInstance == 'setting.app_locale'),
      findsOneWidget,
    );
  });

  // ────────────────────────────────────────────────────────────────
  // CONTROL P — een serievoorkeur staat er met keuze en herkomst
  // ────────────────────────────────────────────────────────────────
  testWidgets('CONTROL P — de serierij toont de talen en waar de keuze vandaan komt', (tester) async {
    await tester.runAsync(() async {
      await TrackPreferenceStore.saveSubtitle(_episode(), language: 'en', title: 'English');
      await TrackPreferenceStore.saveAudio(_episode(), language: 'en');
    });

    await _pumpPage(tester);

    expect(find.text('Severance'), findsOneWidget);
    expect(find.text('Audio: English · Subtitles: English'), findsOneWidget);
    expect(find.textContaining('S2E4'), findsOneWidget);
    expect(find.textContaining('Apple TV'), findsOneWidget);
  });

  // ────────────────────────────────────────────────────────────────
  // V44 — de lijst is vol: dat staat onder de lijst
  // ────────────────────────────────────────────────────────────────
  for (final tv in [false, true]) {
    testWidgets('V44 — een volle lijst zegt dat de oudste keuze wegvalt (${tv ? 'tv' : 'telefoon'})', (tester) async {
      if (tv) {
        TvDetectionService.debugSetAppleTVOverride(true);
        addTearDown(() => TvDetectionService.debugSetAppleTVOverride(null));
      }
      Map<String, TrackLanguageChoice> shows(int count) => {
        for (var i = 0; i < count; i++)
          '|show$i': TrackLanguageChoice(
            audioLanguage: 'en',
            updatedAt: 1000 + i,
            provenance: TrackChoiceProvenance(title: 'Serie $i', serverId: 'nas', backend: MediaBackend.plex),
          ),
      };
      final full = find.text(t.languageSettings.seriesFull, skipOffstage: false);
      // The phone list builds its rows as they come into view.
      Future<void> toEnd(WidgetTester tester) async {
        if (tv) return;
        final list = tester.state<ScrollableState>(find.byType(Scrollable).first);
        for (var i = 0; i < 40 && list.position.pixels < list.position.maxScrollExtent; i++) {
          list.position.jumpTo(list.position.maxScrollExtent);
          await tester.pumpAndSettle();
        }
      }

      await tester.runAsync(
        () async => (await SettingsService.getInstance()).write(
          SettingsService.trackLanguagePreferences,
          shows(TrackPreferenceStore.maxEntries - 1),
        ),
      );
      await _pumpPage(tester);
      await toEnd(tester);
      expect(find.text(t.languageSettings.seriesFootnote, skipOffstage: false), findsOneWidget);
      expect(full, findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () async => (await SettingsService.getInstance()).write(
          SettingsService.trackLanguagePreferences,
          shows(TrackPreferenceStore.maxEntries),
        ),
      );
      await _pumpPage(tester);
      await toEnd(tester);
      expect(full, findsOneWidget);
      // The cap is one for every profile together, and the line says so: a
      // profile with a short list of its own reads it too.
      expect(t.languageSettings.seriesFull, contains('all profiles together'));
      expect(
        (await tester.runAsync(AppLocale.nl.build))!.languageSettings.seriesFull,
        contains('alle profielen samen'),
      );
      // A line of text, not a stop for the remote.
      expect(find.ancestor(of: full, matching: find.byType(FocusableWrapper)), findsNothing);
    });
  }

  // ────────────────────────────────────────────────────────────────
  // CONTROL T — een serie op twee servers staat er een keer, met titel
  // ────────────────────────────────────────────────────────────────
  //
  // Bevinding 28 december 2026: Plex had de audiotaal, op Pleya Server koos de
  // kijker alleen een ondertitel, en de pagina toonde drie rijen waarvan een
  // zonder titel.
  testWidgets('CONTROL T — een serie op twee servers is een rij met titel en de hele keuze', (tester) async {
    await tester.runAsync(_seriesOnTwoServers);

    await _pumpPage(tester);

    expect(find.text('Severance'), findsOneWidget);
    expect(find.text('Audio: Dutch · Subtitles: English'), findsOneWidget);
    expect(find.textContaining('Audio:'), findsOneWidget, reason: 'geen tweede of titelloze rij');
  });

  // ────────────────────────────────────────────────────────────────
  // CONTROL U — wissen van een rij met een Pleya Server erin
  // ────────────────────────────────────────────────────────────────
  //
  // Review 28 december 2026: was de Pleya Server van de rij verwijderd, dan
  // gaf wissen een fout en bleef de rij voorgoed staan.
  testWidgets('CONTROL U1 — de Pleya Server van de rij is weg: de rij is toch te wissen', (tester) async {
    await tester.runAsync(_seriesOnTwoServers);
    await _pumpPage(tester);
    await _clearSeverance(tester);

    expect(find.text('Severance'), findsNothing);
    expect(await tester.runAsync(TrackPreferenceStore.readAllForActiveScope), isEmpty);
  });

  testWidgets('CONTROL U2 — de server is nu van een ander account: overslaan en lokaal wissen', (tester) async {
    final server = _PleyaServer(account: 'iemand-anders');
    await tester.runAsync(_seriesOnTwoServers);
    await _pumpPage(tester, server: server);
    await _clearSeverance(tester);

    expect(server.cleared, isEmpty, reason: 'geen verzoek voor een account dat niet verbonden is');
    expect(await tester.runAsync(TrackPreferenceStore.readAllForActiveScope), isEmpty);
  });

  testWidgets('CONTROL U3 — de server van de rij wist zijn deel, ook als Plex de rij leidt', (tester) async {
    final server = _PleyaServer();
    await tester.runAsync(() async {
      // Gekozen op Plex; de Pleya Server nam bij afspelen alleen de ondertitel over.
      await TrackPreferenceStore.saveAudio(_episode(), language: 'nl', seriesIds: _numbers);
      await TrackPreferenceStore.saveSubtitle(_episode(), language: 'en', seriesIds: _numbers);
      await TrackPreferenceStore.alignShared(
        _pleyaEpisode(),
        _numbers,
        serverAccountId: 'acct',
        serverChoice: const TrackLanguageChoice(audioLanguage: 'en', updatedAt: 0),
      );
      expect((await TrackPreferenceStore.readAllForActiveScope()).single.key, 'show7');
    });
    await _pumpPage(tester, server: server);
    await _clearSeverance(tester);

    expect(server.cleared, ['show-uuid']);
    expect(await tester.runAsync(TrackPreferenceStore.readAllForActiveScope), isEmpty);
  });

  testWidgets('CONTROL U4 — de server is bekend maar weigert: de rij blijft en er volgt een melding', (tester) async {
    final server = _PleyaServer(answer: false);
    await tester.runAsync(_seriesOnTwoServers);
    await _pumpPage(tester, server: server);
    await _clearSeverance(tester);

    expect(server.cleared, ['show-uuid']);
    expect(await tester.runAsync(TrackPreferenceStore.readAllForActiveScope), hasLength(1));
    expect(find.text('Severance'), findsOneWidget);
    expect(noticeController.visible.map((e) => e.notice.title), contains(t.states.errorTitle));
  });

  // Hercontrole 28 december 2026: zolang een bekende server nog niet
  // antwoordde, staat "bewaart de keuze" ook op nee. Dat is geen reden om
  // over te slaan: zijn keuze kwam dan later terug.
  testWidgets('CONTROL U5 — de server antwoordde nog niet: de rij blijft en er volgt een melding', (tester) async {
    final server = _PleyaServer(answered: false);
    await tester.runAsync(_seriesOnTwoServers);
    await _pumpPage(tester, server: server);
    await _clearSeverance(tester);

    expect(server.cleared, isEmpty);
    expect(await tester.runAsync(TrackPreferenceStore.readAllForActiveScope), hasLength(1));
    expect(find.text('Severance'), findsOneWidget);
    expect(noticeController.visible.map((e) => e.notice.title), contains(t.states.errorTitle));
  });

  testWidgets('CONTROL U6 — de server antwoordde en bewaart de keuze niet: overslaan en lokaal wissen', (tester) async {
    final server = _PleyaServer(keeps: false);
    await tester.runAsync(_seriesOnTwoServers);
    await _pumpPage(tester, server: server);
    await _clearSeverance(tester);

    expect(server.cleared, isEmpty);
    expect(await tester.runAsync(TrackPreferenceStore.readAllForActiveScope), isEmpty);
    expect(noticeController.visible, isEmpty);
  });

  // ────────────────────────────────────────────────────────────────
  // CONTROL Q — de sheet van 31 B opent en leest beide waarden
  // ────────────────────────────────────────────────────────────────
  testWidgets('CONTROL Q — de sheet zet de serievoorkeur naast de globale', (tester) async {
    await tester.runAsync(() async {
      await PleyaProfileLanguagePreferenceStore.write(const PleyaProfileLanguagePreferences(subtitleLanguage: 'nl'));
      await TrackPreferenceStore.saveSubtitle(_episode(), language: 'en');
    });

    await _pumpPage(tester);
    await tester.tap(find.text('Severance'));
    await tester.pumpAndSettle();

    expect(find.text('Use global preference'), findsOneWidget);
    expect(find.text('Pleya profile: Dutch'), findsOneWidget);
  });

  // ────────────────────────────────────────────────────────────────
  // CONTROL R — "Gebruik globale voorkeur" wist de regel en de rij verdwijnt
  // ────────────────────────────────────────────────────────────────
  testWidgets('CONTROL R — de actie wist de serievoorkeur en de lijst is daarna leeg', (tester) async {
    await tester.runAsync(() => TrackPreferenceStore.saveSubtitle(_episode(), language: 'en'));

    await _pumpPage(tester);
    // SELECT rather than a tap, for both steps: this is the remote's journey,
    // and a tapped settings row that takes the focus back when the sheet closes
    // paints its ink under the focused row's own surface, which Flutter asserts
    // about in debug. Control Q covers the pointer path.
    await _selectByText(tester, 'Severance');
    // The action row is a `TvCatalogOptionRow`, and `FocusableWrapper` is
    // remote input only: no tap handler, on purpose. So the test activates it
    // the way a viewer does, with SELECT on the focused row.
    await _selectByText(tester, 'Use global preference');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('Severance'), findsNothing);
    expect(
      find.text('Series preferences appear by themselves when you pick another language during a series.'),
      findsOneWidget,
    );
    final remaining = await tester.runAsync(TrackPreferenceStore.readAllForActiveScope);
    expect(remaining, isEmpty);
  });

  // ────────────────────────────────────────────────────────────────
  // CONTROL S — een keuze op deze pagina sluit de seed
  // ────────────────────────────────────────────────────────────────
  //
  // De seed mag maar één keer lopen, en hij mag nooit over een keuze van de
  // kijker heen. `isUnset` kan een bewust gewiste rij niet onderscheiden van
  // een rij die nooit is aangeraakt, dus de grendel moet bij de bewerking zelf
  // dichtgaan. Dat gebeurt doordat elke editor op deze pagina
  // `updateFromViewer` gebruikt in plaats van `update`.
  //
  // Zonder deze test bewijst niets die bedrading: de winkeltest roept
  // `updateFromViewer` rechtstreeks aan en blijft groen wanneer een van de vier
  // editors terugvalt op `update`, of wanneer er later een vijfde rij bij komt
  // die de grendel vergeet.
  testWidgets('CONTROL S — een keuze op deze pagina sluit de seed voor een later serverprofiel', (tester) async {
    await _pumpPage(tester);

    final before = await tester.runAsync(PleyaProfileLanguagePreferenceStore.read);
    expect(before!.seeded, isFalse, reason: 'zonder serverprofiel blijft de seed open staan');

    // Met de aanwijzer, niet met SELECT: een instellingenrij die de focus
    // terugpakt wanneer de dialoog sluit tekent zijn ink onder het eigen
    // oppervlak, waar Flutter in debug over klaagt. Control Q loopt om dezelfde
    // reden over dit pad.
    await tester.tap(find.text(t.settingsStudio.subtitleWhen));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Always'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    final edited = await tester.runAsync(PleyaProfileLanguagePreferenceStore.read);
    expect(edited!.subtitlePolicy, SubtitleDisplayPolicy.always, reason: 'de keuze is opgeslagen');
    expect(edited.seeded, isTrue, reason: 'en de pagina heeft de seed gesloten');

    // Zet de taalrijen daarna weer leeg, zoals "gebruik globale voorkeur" op
    // elke rij doet. Dat gebeurt hier via de winkel in plaats van via de
    // dialoog, omdat de tekst van die optie ook op de pagina erachter staat en
    // een tekstmatch dan de verkeerde rij pakt. De opzet is het punt, niet de
    // route ernaartoe: waar het om gaat is dat de voorkeur weer `isUnset` is
    // terwijl de grendel dicht blijft.
    await tester.runAsync(
      () => PleyaProfileLanguagePreferenceStore.update((p) => p.copyWith(clearSubtitlePolicy: true)),
    );

    final cleared = await tester.runAsync(PleyaProfileLanguagePreferenceStore.read);
    expect(cleared!.isUnset, isTrue, reason: 'terug naar geen mening');
    expect(cleared.seeded, isTrue, reason: 'maar de pagina had de grendel al gesloten');

    await tester.runAsync(() => PleyaProfileLanguagePreferenceStore.ensureInitialised(_dutchServerProfile));

    final after = await tester.runAsync(PleyaProfileLanguagePreferenceStore.read);
    expect(after!.audioLanguage, isNull, reason: 'een serverprofiel dat later inlogt overschrijft niets meer');
    expect(after.subtitleLanguage, isNull);
    expect(after.subtitlePolicy, isNull);
  });
}

/// Minimaal serverprofiel met talen, om te bewijzen dat de seed na een
/// bewerking op de pagina niets meer overneemt.
class _ServerProfile implements MediaServerUserProfile {
  const _ServerProfile();

  @override
  bool get autoSelectAudio => true;

  @override
  String? get defaultAudioLanguage => 'eng';

  @override
  List<String>? get defaultAudioLanguages => null;

  @override
  String? get defaultSubtitleLanguage => 'nld';

  @override
  List<String>? get defaultSubtitleLanguages => const ['nld', 'eng'];

  @override
  SubtitlePlaybackMode? get subtitleMode => SubtitlePlaybackMode.always;
}

const _dutchServerProfile = _ServerProfile();
