import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/library_query.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_playlist.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/mixins/refreshable.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/screens/actor_media_screen.dart';
import 'package:pleya/screens/collection_detail_screen.dart';
import 'package:pleya/screens/media_detail_screen.dart';
import 'package:pleya/screens/playlist/playlist_detail_screen.dart';
import 'package:pleya/screens/search_screen.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/storage_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/external_ids.dart';
import 'package:pleya/utils/media_server_http_client.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/utils/watch_state_notifier.dart';
import 'package:pleya/services/search_recency_store.dart';
import 'package:pleya/services/search_recents.dart';
import 'package:pleya/widgets/tv/tv_catalog_card_rail.dart';
import 'package:pleya/widgets/tv/tv_section_header.dart';
import 'package:pleya/widgets/tv/tv_catalog_item_card.dart';
import 'package:pleya/widgets/tv/tv_unified_media_card.dart';
import 'package:provider/provider.dart';

import 'package:pleya/providers/seerr_provider.dart';
import 'package:pleya/providers/watch_state_store.dart';

import '../test_helpers/prefs.dart';
import '../test_helpers/seerr_fake.dart';
import '../test_helpers/profile_navigation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    LocaleSettings.setLocaleSync(AppLocale.en);
  });

  setUp(() async {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    // `StorageService` first: `BaseSharedPreferencesService`'s shared cache
    // future is created by whichever subclass asks first, and a second
    // subclass's `onInit()` never actually completing when it asks second
    // is a real, if latent, ordering bug — invisible everywhere else because
    // nothing else awaits `HiddenLibrariesProvider`'s own storage-backed init
    // to completion, but the B17 tests below do exactly that.
    await StorageService.getInstance();
    await SettingsService.getInstance();
  });

  tearDown(() {
    TvDetectionService.debugSetAppleTVOverride(null);
    TvDetectionService.setForceTVSync(false);
  });

  testWidgets('stale callbacks are no-ops after SearchScreen is disposed', (tester) async {
    final key = GlobalKey<State<SearchScreen>>();

    final hiddenLibraries = HiddenLibrariesProvider();
    addTearDown(hiddenLibraries.dispose);
    await tester.pumpWidget(
      TranslationProvider(
        child: ChangeNotifierProvider<HiddenLibrariesProvider>.value(
          value: hiddenLibraries,
          child: MaterialApp(home: SearchScreen(key: key)),
        ),
      ),
    );

    final state = key.currentState!;
    final searchInput = state as SearchInputFocusable;
    searchInput.setSearchQuery('movie');
    await tester.pump();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(() => (state as Refreshable).refresh(), returnsNormally);
    expect(() => (state as dynamic).updateItem('movie_1'), returnsNormally);
    expect(() => (state as FullRefreshable).fullRefresh(), returnsNormally);
    expect(() => searchInput.setSearchQuery('new movie'), returnsNormally);
    expect(() => (state as FocusableTab).focusActiveTabIfReady(), returnsNormally);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TV OSK search key moves focus to the first result', (tester) async {
    final (client, key) = await _pumpTvSearchScreen(tester);
    await tester.pumpAndSettle();
    // Inline keyboard: always visible on the TV search page, no modal to open.
    expect(find.byKey(const Key('tv_virtual_keyboard_panel')), findsOneWidget);

    final state = key.currentState!;
    (state as SearchInputFocusable).setSearchQuery('movie');
    // Run the search via refresh() (same _performSearch path) to get results
    // in place without waiting for the typing debounce.
    (state as Refreshable).refresh();
    await tester.pumpAndSettle();
    expect(client.queries, ['movie']);
    expect(find.text('Movie 1'), findsOneWidget);

    await tester.tap(_keyboardDoneKey());
    await tester.pumpAndSettle();

    // Done also cancels the typing debounce: a second search would take
    // focus back to the input after handing it to the first result.
    expect(client.queries, ['movie']);
    // The inline keyboard stays put; Done only jumps focus to the results.
    expect(find.byKey(const Key('tv_virtual_keyboard_panel')), findsOneWidget);
    // TV draws the results as catalog cards in bands since DEC-108 (mockup
    // 36 B): "the first result" is the first card of the first band, not a
    // source-concrete card, so its debug label carries the band's own prefix
    // instead of the non-TV list's fixed 'SearchFirstResult'.
    expect(FocusManager.instance.primaryFocus?.debugLabel, startsWith('TvSearchCard(movies)'));
    expect(find.text('Movie 1'), findsOneWidget);

    // Dispose the screen so its still-armed debounce timer is cancelled.
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('TV OSK search key before the debounce fires searches immediately', (tester) async {
    final (client, key) = await _pumpTvSearchScreen(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tv_virtual_keyboard_panel')), findsOneWidget);

    (key.currentState! as SearchInputFocusable).setSearchQuery('movie');
    await tester.pump(const Duration(milliseconds: 100));
    expect(client.queries, isEmpty);

    await tester.tap(_keyboardDoneKey());
    await tester.pumpAndSettle();

    expect(client.queries, ['movie']);
    expect(find.byKey(const Key('tv_virtual_keyboard_panel')), findsOneWidget);
    // TV draws the results as catalog cards in bands since DEC-108 (mockup
    // 36 B): "the first result" is the first card of the first band, not a
    // source-concrete card, so its debug label carries the band's own prefix
    // instead of the non-TV list's fixed 'SearchFirstResult'.
    expect(FocusManager.instance.primaryFocus?.debugLabel, startsWith('TvSearchCard(movies)'));
  });

  testWidgets('TV: the requests server is asked for the query that was submitted, not for typing in progress', (
    tester,
  ) async {
    final fake = FakeSeerr()
      ..on('GET /search', {
        'page': 1,
        'totalPages': 1,
        'results': [
          {'id': 901, 'mediaType': 'movie', 'title': 'Aan te vragen film'},
        ],
      });
    final seerr = await seerrProvider(fake);
    addTearDown(seerr.dispose);
    final (client, key) = await _pumpTvSearchScreen(tester, seerr: seerr);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tv_virtual_keyboard_panel')), findsOneWidget, reason: 'the inline keyboard is up');

    // What the debounce does after a pause in typing, reached through
    // refresh() as in the tests above.
    final state = key.currentState!;
    (state as SearchInputFocusable).setSearchQuery('movie');
    (state as Refreshable).refresh();
    await tester.pumpAndSettle();
    expect(client.queries, ['movie']);
    expect(find.text('Movie 1'), findsOneWidget, reason: 'the library answers while typing');
    expect(fake.sent('GET', '/search'), isEmpty, reason: 'nothing was submitted, so the requests server is not asked');

    await tester.tap(_keyboardDoneKey());
    await tester.pumpAndSettle();
    expect(fake.sent('GET', '/search').map((c) => c.query['query']), ['movie']);
    expect(find.text('Aan te vragen film'), findsWidgets, reason: 'the band answers the submitted query');

    // Typing on leaves the submitted query behind.
    (state as SearchInputFocusable).setSearchQuery('movies');
    (state as Refreshable).refresh();
    await tester.pumpAndSettle();
    expect(fake.sent('GET', '/search'), hasLength(1));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('TV: DOWN from the inline keyboard to the results asks the requests server, once per query', (
    tester,
  ) async {
    final fake = FakeSeerr()
      ..on('GET /search', {
        'page': 1,
        'totalPages': 1,
        'results': [
          {'id': 901, 'mediaType': 'movie', 'title': 'Aan te vragen film'},
        ],
      });
    final seerr = await seerrProvider(fake);
    addTearDown(seerr.dispose);
    final (client, key) = await _pumpTvSearchScreen(tester, seerr: seerr);
    await tester.pumpAndSettle();

    final state = key.currentState!;
    (state as SearchInputFocusable).setSearchQuery('movie');
    (state as Refreshable).refresh();
    await tester.pumpAndSettle();
    expect(find.text('Movie 1'), findsOneWidget);
    expect(fake.sent('GET', '/search'), isEmpty, reason: 'still typing');

    // The inline keyboard is driven with the focus on the input, so "below the
    // keyboard" is any control of the results area.
    bool belowKeyboard() => FocusManager.instance.primaryFocus?.debugLabel != 'SearchInput';
    Future<void> downToResults() async {
      for (var i = 0; i < 8 && !belowKeyboard(); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
      }
      expect(belowKeyboard(), isTrue, reason: 'the remote reaches the results without the search key');
    }

    expect(belowKeyboard(), isFalse, reason: 'the focus starts on the keyboard');
    await downToResults();
    expect(fake.sent('GET', '/search').map((c) => c.query['query']), ['movie']);
    expect(find.text('Aan te vragen film'), findsWidgets, reason: 'the requests band is there');

    // Back up to the keyboard and down again: the same query is not asked twice.
    for (var i = 0; i < 8 && belowKeyboard(); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
    }
    expect(belowKeyboard(), isFalse);
    await downToResults();
    expect(fake.sent('GET', '/search'), hasLength(1));

    // A letter typed and deleted again leaves the band of the settled query.
    (state as SearchInputFocusable).setSearchQuery('movies');
    (state as SearchInputFocusable).setSearchQuery('movie');
    await tester.pumpAndSettle();
    expect(find.text('Aan te vragen film'), findsWidgets);
    // The same library search again (a metadata refresh) brings the band back.
    (state as Refreshable).refresh();
    await tester.pumpAndSettle();
    expect(fake.sent('GET', '/search'), hasLength(2));
    expect(find.text('Aan te vragen film'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('TV: the typing debounce firing after DOWN does not ask the requests server again', (tester) async {
    // The debounce armed by the typed text is still pending when refresh() has
    // already searched that text and DOWN settles it. Firing late, it used to
    // search the same words again and reset the requests band, which asked the
    // requests server a second time. The fake clock makes the order exact.
    final fake = FakeSeerr()
      ..on('GET /search', {
        'page': 1,
        'totalPages': 1,
        'results': [
          {'id': 901, 'mediaType': 'movie', 'title': 'Aan te vragen film'},
        ],
      });
    final seerr = await seerrProvider(fake);
    addTearDown(seerr.dispose);
    final (client, key) = await _pumpTvSearchScreen(tester, seerr: seerr);
    await tester.pumpAndSettle();

    final state = key.currentState!;
    (state as SearchInputFocusable).setSearchQuery('movie');
    (state as Refreshable).refresh();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Movie 1'), findsOneWidget);
    expect(client.queries, ['movie']);

    for (var i = 0; i < 8 && FocusManager.instance.primaryFocus?.debugLabel == 'SearchInput'; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(FocusManager.instance.primaryFocus?.debugLabel, isNot('SearchInput'));
    expect(fake.sent('GET', '/search'), hasLength(1));

    // Past the 500 ms of the debounce, and well past any answer.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(client.queries, ['movie'], reason: 'the library is not asked for the same words again');
    expect(fake.sent('GET', '/search'), hasLength(1), reason: 'nor the requests server');

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the row at rest is the titles that were opened, not the queries that were typed (36 A)', (tester) async {
    // Mockup 36 A. `search_history` still holds the query strings, and desktop
    // and mobile still draw them as chips; TV draws what those queries were
    // *for*. A row of past query strings asks a viewer to remember what "dune"
    // got them; a row of posters is the thing itself, one press away.
    await (await StorageService.getInstance()).setActiveProfileId('parent');
    await SearchRecencyStore.writeHistory(['star wars']);
    rememberSearchRecent(
      MediaItem(
        id: 'm1',
        backend: MediaBackend.plex,
        kind: MediaKind.movie,
        title: 'Andor',
        year: 2022,
        serverId: 'server_1',
        serverName: 'Server',
      ),
    );

    await _pumpTvSearchScreen(tester);
    await tester.pumpAndSettle();

    expect(find.text('Andor'), findsOneWidget);
    expect(find.text('star wars'), findsNothing, reason: 'the query chips are the desktop presentation, not this one');
    expect(find.byType(TvCatalogItemCard), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Wissen empties both recencies, and hands the focus back to the input', (tester) async {
    // 36 A draws no button beside the heading, and without one this row would
    // be the one list on TV a viewer cannot clear — the chips it replaces
    // always had a Wissen. It clears both halves, because on this page they
    // are one idea with two presentations.
    await (await StorageService.getInstance()).setActiveProfileId('parent');
    await SearchRecencyStore.writeHistory(['star wars']);
    rememberSearchRecent(
      MediaItem(
        id: 'm1',
        backend: MediaBackend.plex,
        kind: MediaKind.movie,
        title: 'Andor',
        serverId: 'server_1',
        serverName: 'Server',
      ),
    );

    final (_, key) = await _pumpTvSearchScreen(tester);
    await tester.pumpAndSettle();

    // Through the remote rather than through a tap: this control only exists
    // on TV, and `FocusableWrapper` is what carries Select there.
    final action = Focus.maybeOf(tester.element(find.text(t.search.clearHistory).last), scopeOk: true)!;
    action.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();

    expect(find.text('Andor'), findsNothing);
    expect(readSearchRecents(), isEmpty);
    expect(SearchRecencyStore.readHistory(), isEmpty);
    // The row unmounts under the button that was just pressed; without a new
    // home primary focus dies with it and the D-pad goes dead.
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'SearchInput');
    expect(key.currentState, isNotNull);
  });

  // C1: SearchScreen stays mounted in MainScreen's IndexedStack across a
  // profile switch, and `fullRefresh` is what `_invalidateAllScreens` calls.
  testWidgets('TV: a profile switch drops the previous profile\'s Recent gezocht', (tester) async {
    await (await StorageService.getInstance()).setActiveProfileId('parent');
    rememberSearchRecent(
      MediaItem(
        id: 'm1',
        backend: MediaBackend.plex,
        kind: MediaKind.movie,
        title: 'Andor',
        serverId: 'server_1',
        serverName: 'Server',
      ),
    );
    final (_, key) = await _pumpTvSearchScreen(tester);
    await tester.pumpAndSettle();
    expect(find.text('Andor'), findsOneWidget);

    await (await StorageService.getInstance()).setActiveProfileId('child');
    (key.currentState! as FullRefreshable).fullRefresh();
    await tester.pumpAndSettle();
    expect(find.text('Andor'), findsNothing, reason: 'the child must not see the parent\'s opened titles');

    await (await StorageService.getInstance()).setActiveProfileId('parent');
    (key.currentState! as FullRefreshable).fullRefresh();
    await tester.pumpAndSettle();
    expect(find.text('Andor'), findsOneWidget, reason: 'the parent gets its own row back');

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets("TV: a profile switch drops the query the previous profile settled on", (tester) async {
    final fake = FakeSeerr()..on('GET /search', {'page': 1, 'totalPages': 1, 'results': const []});
    final seerr = await seerrProvider(fake);
    addTearDown(seerr.dispose);
    final (_, key) = await _pumpTvSearchScreen(tester, seerr: seerr);
    await tester.pumpAndSettle();

    final state = key.currentState!;
    (state as SearchInputFocusable).submitSearchQuery('movie');
    await tester.pumpAndSettle();
    expect(fake.sent('GET', '/search'), hasLength(1), reason: 'the first profile submitted it');

    (state as FullRefreshable).fullRefresh();
    await tester.pumpAndSettle();

    // The next profile types the same word and has not chosen anything yet.
    (state as SearchInputFocusable).setSearchQuery('movie');
    (state as Refreshable).refresh();
    await tester.pumpAndSettle();
    expect(fake.sent('GET', '/search'), hasLength(1));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('desktop: a profile switch drops the previous profile\'s query chips and never writes them over', (
    tester,
  ) async {
    await (await StorageService.getInstance()).setActiveProfileId('parent');
    await SearchRecencyStore.writeHistory(['horror']);
    final key = await _pumpSearchScreen(tester, _FakeMediaServerClient(items: [_dune('dune-1', 'srv')]));
    await tester.pumpAndSettle();
    expect(find.text('horror'), findsOneWidget);

    await (await StorageService.getInstance()).setActiveProfileId('child');
    (key.currentState! as FullRefreshable).fullRefresh();
    await tester.pumpAndSettle();
    expect(find.text('horror'), findsNothing, reason: 'the child must not see the parent\'s queries');

    // The next search of the child must not carry the parent's terms along.
    (key.currentState! as SearchInputFocusable).setSearchQuery('dune');
    (key.currentState! as Refreshable).refresh();
    await tester.pumpAndSettle();
    expect(SearchRecencyStore.readHistory(), ['dune']);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('TV: a new search while a result is focused parks focus on the input', (tester) async {
    final (client, key) = await _pumpTvSearchScreen(tester);
    await tester.pumpAndSettle();

    final state = key.currentState!;
    (state as SearchInputFocusable).setSearchQuery('movie');
    (state as Refreshable).refresh();
    await tester.pumpAndSettle();
    await tester.tap(_keyboardDoneKey());
    await tester.pumpAndSettle();
    // TV draws the results as catalog cards in bands since DEC-108 (mockup
    // 36 B): "the first result" is the first card of the first band, not a
    // source-concrete card, so its debug label carries the band's own prefix
    // instead of the non-TV list's fixed 'SearchFirstResult'.
    expect(FocusManager.instance.primaryFocus?.debugLabel, startsWith('TvSearchCard(movies)'));

    // A new search swaps the results sliver for skeletons (zero focusables) —
    // without the safety net, primary focus dies with the unmounted card.
    (state as SearchInputFocusable).submitSearchQuery('other movie');
    await tester.pumpAndSettle();

    expect(client.queries, ['movie', 'other movie']);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'SearchInput');

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('TV search projects equivalent multi-server results onto one unified tile', (tester) async {
    // hoofdstuk 16.1/16.2: "Dune (2021) — 3 bronnen", never one row per
    // server. Two servers answer the same query with the same title and
    // matching external ids — production merge evidence — so the unified
    // rail must render exactly one tile carrying both sources, not two.
    TvDetectionService.debugSetAppleTVOverride(null);
    await TvDetectionService.getInstance(forceTv: true);
    TvDetectionService.setForceTVSync(true);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1280, 720);
    addTearDown(() {
      tester.view.resetDevicePixelRatio();
      tester.view.resetPhysicalSize();
    });

    final clientA = _FakeMediaServerClient(
      items: [_dune('dune-a', 'server_a')],
      serverId: 'server_a',
      serverName: 'Server A',
      externalIdsByItemId: {'dune-a': const ExternalIds(tmdb: 438631)},
    );
    final clientB = _FakeMediaServerClient(
      items: [_dune('dune-b', 'server_b')],
      serverId: 'server_b',
      serverName: 'Server B',
      externalIdsByItemId: {'dune-b': const ExternalIds(tmdb: 438631)},
    );
    final manager = MultiServerManager()
      ..debugRegisterClientForTesting(clientA)
      ..debugRegisterClientForTesting(clientB);
    final provider = MultiServerProvider(manager, DataAggregationService(manager));
    addTearDown(provider.dispose);
    final hiddenLibraries = HiddenLibrariesProvider();
    addTearDown(hiddenLibraries.dispose);

    final key = GlobalKey<State<SearchScreen>>();
    await tester.pumpWidget(
      TranslationProvider(
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => WatchStateStore()),
            ChangeNotifierProvider<MultiServerProvider>.value(value: provider),
            ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hiddenLibraries),
          ],
          child: MaterialApp(
            theme: monoTheme(dark: true),
            home: SearchScreen(key: key),
          ),
        ),
      ),
    );
    (key.currentState! as SearchInputFocusable).setSearchQuery('dune');
    (key.currentState! as Refreshable).refresh();
    await tester.pumpAndSettle();

    // One band (Films), one card, carrying both sources — not two rows for
    // one title. Since DEC-108 the multiplicity is the catalog card's own
    // top-left marker (hoofdstuk 10.3) rather than the discovery rail's badge.
    expect(find.byType(TvCatalogCardRail), findsOneWidget);
    expect(find.byType(TvUnifiedMediaCard), findsOneWidget);
    expect(find.text(t.unifiedCatalog.sources(count: 2)), findsOneWidget);

    final card = find.byType(TvUnifiedMediaCard);
    final node = tester.widget<TvUnifiedMediaCard>(card).focusNode;
    for (final watched in [true, false]) {
      WatchStateNotifier().notifyWatched(item: _dune('dune-b', 'server_b'), isNowWatched: watched);
      await tester.pumpAndSettle();
      final tile = tester.widget<TvUnifiedMediaCard>(card);
      expect(tile.focusNode, same(node));
      expect(tile.group.watchState.isWatched, watched);
      expect(tile.group.sources.singleWhere((s) => s.item.id == 'dune-a').item.isWatched, isFalse);
      expect(tile.group.sources.singleWhere((s) => s.item.id == 'dune-b').item.isWatched, watched);
    }

    await tester.pumpWidget(const SizedBox.shrink());
  });

  group('LAND4: TV Zoeken stacks bands, so a vertical step keeps its column', () {
    MediaItem film(String id, String title) => MediaItem(
      id: id,
      backend: MediaBackend.plex,
      kind: MediaKind.movie,
      title: title,
      serverId: 'server_1',
      serverName: 'Server',
    );

    MediaItem show(String id, String title) => MediaItem(
      id: id,
      backend: MediaBackend.plex,
      kind: MediaKind.show,
      title: title,
      serverId: 'server_1',
      serverName: 'Server',
    );

    /// The column the focus stands on, read off the card's own debug label —
    /// `TvSearchCard(<band>)(<id>)`.
    String? focusedCardId() {
      final label = FocusManager.instance.primaryFocus?.debugLabel;
      final match = RegExp(r'^TvSearchCard\([a-z]+\)\((.+)\)$').firstMatch(label ?? '');
      return match?.group(1);
    }

    Future<List<TvCatalogCardRailState>> pumpResults(WidgetTester tester) async {
      TvDetectionService.debugSetAppleTVOverride(null);
      await TvDetectionService.getInstance(forceTv: true);
      TvDetectionService.setForceTVSync(true);
      tester.view.devicePixelRatio = 1.0;
      // Taller than the usual TV fixture on purpose: two bands have to be laid
      // out at once for a step between them to mean anything.
      tester.view.physicalSize = const Size(1280, 1600);
      addTearDown(() {
        tester.view.resetDevicePixelRatio();
        tester.view.resetPhysicalSize();
      });

      final client = _FakeMediaServerClient(
        items: [
          for (var i = 0; i < 8; i++) film('f$i', 'Film $i'),
          for (var i = 0; i < 8; i++) show('s$i', 'Serie $i'),
        ],
      );
      final manager = MultiServerManager()..debugRegisterClientForTesting(client);
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(provider.dispose);
      final hiddenLibraries = HiddenLibrariesProvider();
      addTearDown(hiddenLibraries.dispose);

      final key = GlobalKey<State<SearchScreen>>();
      await tester.pumpWidget(
        TranslationProvider(
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider<MultiServerProvider>.value(value: provider),
              ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hiddenLibraries),
            ],
            child: MaterialApp(
              theme: monoTheme(dark: true),
              home: SearchScreen(key: key),
            ),
          ),
        ),
      );
      (key.currentState! as SearchInputFocusable).setSearchQuery('e');
      (key.currentState! as Refreshable).refresh();
      await tester.pumpAndSettle();
      addTearDown(() async => tester.pumpWidget(const SizedBox.shrink()));
      return tester.stateList<TvCatalogCardRailState>(find.byType(TvCatalogCardRail)).toList();
    }

    testWidgets('DOWN from the Films band lands on the same column of the Series band', (tester) async {
      final bands = await pumpResults(tester);
      expect(bands, hasLength(2), reason: 'sanity: a Films band and a Series band');
      final films = bands.first.widget.itemIds;
      final series = bands.last.widget.itemIds;

      // The lower band is parked far right, so its own focus memory would
      // answer with the card it remembers rather than with the column the step
      // came from — which is precisely what LAND4 forbids.
      expect(bands.last.focusColumn(6), isTrue);
      await tester.pumpAndSettle();
      expect(focusedCardId(), series[6], reason: 'sanity: the Series band is parked far right');

      expect(bands.first.focusColumn(2), isTrue);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(focusedCardId(), series[2]);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(focusedCardId(), films[2], reason: 'and the round trip ends where it started');
    });

    testWidgets('SEARCH1: the section is named by a heading, which the focus does not move', (tester) async {
      // The old build named a result through `TvDiscoveryRail`'s caption, with
      // `alwaysDescribesCurrent` set — one rail carrying an exception to the
      // rail contract, because on a feed that caption follows the focus and on
      // a result page it must not. Mockup 36 B settles it the other way: the
      // name is a heading above a band that owns no caption at all, so there
      // is nothing left to make an exception for.
      final bands = await pumpResults(tester);

      expect(find.text(t.unifiedCatalog.moviesTitle), findsOneWidget);
      expect(find.text(t.unifiedCatalog.seriesTitle), findsOneWidget);
      expect(
        find.descendant(of: find.byType(TvSectionHeader), matching: find.text('8')),
        findsNWidgets(2),
        reason: 'the heading states how many results the section has',
      );

      expect(bands.first.focusColumn(0), isTrue);
      await tester.pumpAndSettle();
      expect(
        find.text(t.unifiedCatalog.seriesTitle),
        findsOneWidget,
        reason: 'the Series heading stands while the focus is in Films — it names a section, not a position',
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(
        find.text(t.unifiedCatalog.moviesTitle),
        findsOneWidget,
        reason: 'and moving within a band does not rewrite its heading',
      );
    });
  });

  testWidgets('desktop search stays source-concrete for the same multi-server match', (tester) async {
    // Same fixture as the TV dedup test above, pumped through the ordinary
    // desktop SearchScreen: desktop must keep showing one card per server,
    // unchanged by the unified projection I4 gives the phone build. A large,
    // non-phone viewport is forced explicitly (`PlatformDetector.isPhone`
    // has no debug override, unlike TV's `debugSetAppleTVOverride`) —
    // without it the default flutter_test surface reads as phone-sized and
    // this test would exercise the wrong build path.
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final clientA = _FakeMediaServerClient(
      items: [_dune('dune-a', 'server_a')],
      serverId: 'server_a',
      serverName: 'Server A',
      externalIdsByItemId: {'dune-a': const ExternalIds(tmdb: 438631)},
    );
    final clientB = _FakeMediaServerClient(
      items: [_dune('dune-b', 'server_b')],
      serverId: 'server_b',
      serverName: 'Server B',
      externalIdsByItemId: {'dune-b': const ExternalIds(tmdb: 438631)},
    );
    final manager = MultiServerManager()
      ..debugRegisterClientForTesting(clientA)
      ..debugRegisterClientForTesting(clientB);
    final provider = MultiServerProvider(manager, DataAggregationService(manager));
    addTearDown(provider.dispose);
    final hiddenLibraries = HiddenLibrariesProvider();
    addTearDown(hiddenLibraries.dispose);

    final key = GlobalKey<State<SearchScreen>>();
    await tester.pumpWidget(
      TranslationProvider(
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<MultiServerProvider>.value(value: provider),
            ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hiddenLibraries),
          ],
          child: MaterialApp(
            theme: monoTheme(dark: true),
            home: SearchScreen(key: key),
          ),
        ),
      ),
    );
    await tester.pump();
    (key.currentState! as SearchInputFocusable).setSearchQuery('dune');
    (key.currentState! as Refreshable).refresh();
    await tester.pumpAndSettle();

    expect(find.byType(TvCatalogCardRail), findsNothing, reason: 'off TV the source-concrete list is unchanged');
    expect(find.text('Dune'), findsNWidgets(2));
  });

  group('I4: phone unified search sections (05-zoeken.png)', () {
    Future<GlobalKey<State<SearchScreen>>> pumpPhoneSearchScreen(
      WidgetTester tester,
      MediaServerClient client, {
      List<NavigatorObserver> navigatorObservers = const [],
      MultiServerManager? manager,
    }) async {
      // Phone-sized, unlike `_pumpSearchScreen`'s 1280×900: `PlatformDetector`
      // has no debug override for `isPhone`, so the branch under test is only
      // reached by an actual phone-shaped viewport. `physicalSize` is
      // physical, not logical, pixels, and `isTablet` divides the logical
      // diagonal by `devicePixelRatio * 160/2.54` — so getting a real iPhone
      // logical size of 393×852 needs a physical size of 393×852 *times* the
      // device pixel ratio, not 393×852 itself (`mobile_home_screen_test.dart`
      // pairs that literal 393×852 with DPR 1.0 instead, for its own
      // unrelated layout math, and a DPR of 1.0 here reads as a ~15" tablet).
      tester.view.devicePixelRatio = 3.0;
      tester.view.physicalSize = const Size(393 * 3, 852 * 3);
      addTearDown(() {
        tester.view.resetDevicePixelRatio();
        tester.view.resetPhysicalSize();
      });

      final servers = (manager ?? MultiServerManager())..debugRegisterClientForTesting(client);
      final provider = MultiServerProvider(servers, DataAggregationService(servers));
      addTearDown(provider.dispose);
      final hiddenLibraries = HiddenLibrariesProvider();
      addTearDown(hiddenLibraries.dispose);

      final key = GlobalKey<State<SearchScreen>>();
      await tester.pumpWidget(
        TranslationProvider(
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => WatchStateStore()),
              ChangeNotifierProvider<MultiServerProvider>.value(value: provider),
              ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hiddenLibraries),
            ],
            child: MaterialApp(
              theme: monoTheme(dark: true),
              navigatorObservers: navigatorObservers,
              // MediaDetailScreen (a movie/show group's activation target)
              // requires ProfileNavigationScope above it in the tree — see
              // the `_navigateToActorMedia`/detail-route gotcha in the
              // project's own CLAUDE.md. It has to sit in `builder`, above
              // the Navigator itself, not wrapped around `home` directly:
              // `home` only wraps route 1's own page, a sibling Overlay
              // entry to whatever `Navigator.push` adds next, so a route
              // this test pushes would not inherit it either way.
              builder: (context, child) => withProfileNavigationScope(child: child!),
              home: SearchScreen(key: key),
            ),
          ),
        ),
      );
      await tester.pump();
      return key;
    }

    testWidgets('renders movies/shows unified with a source count, and collections/people alongside', (tester) async {
      final client = _FakeMediaServerClient(
        items: [
          _dune('dune-a', 'server_1'),
          MediaItem(
            id: 'silo-1',
            backend: MediaBackend.plex,
            kind: MediaKind.show,
            title: 'Silo',
            serverId: 'server_1',
            serverName: 'Server',
          ),
          MediaItem(
            id: 'coll-1',
            backend: MediaBackend.plex,
            kind: MediaKind.collection,
            title: 'Denis Villeneuve',
            serverId: 'server_1',
            serverName: 'Server',
          ),
        ],
        people: [
          MediaItem(
            id: 'person-1',
            backend: MediaBackend.plex,
            kind: MediaKind.unknown,
            title: 'Denzel Washington',
            serverId: 'server_1',
            serverName: 'Server',
          ),
        ],
      );
      final key = await pumpPhoneSearchScreen(tester, client);
      (key.currentState! as SearchInputFocusable).setSearchQuery('dune');
      (key.currentState! as Refreshable).refresh();
      await tester.pumpAndSettle();

      expect(find.text('Dune'), findsOneWidget);
      // Both Dune (movie) and Silo (show) are single-source groups, so both
      // rows carry the label — `05-zoeken.png` shows "1 bron" even alone.
      expect(find.text(t.unifiedCatalog.oneSource), findsNWidgets(2));
      expect(find.text('Silo'), findsOneWidget);
      expect(find.text('Denis Villeneuve'), findsOneWidget, reason: 'collections render under their own section');
      expect(find.text('Denzel Washington'), findsOneWidget, reason: 'SRCH-2: people render as their own section');
      expect(find.byType(TvCatalogCardRail), findsNothing, reason: 'phone renders rows, not TV rails');
    });

    testWidgets('a unified group opens detail on its representative source', (tester) async {
      // MediaDetailScreen itself needs a DownloadProvider (and more) that no
      // test in this codebase stands up to mount it directly — the same
      // reason the collection case below inspects the pushed route rather
      // than letting it build.
      final observer = _RecordingNavigatorObserver();
      final client = _FakeMediaServerClient(items: [_dune('dune-a', 'server_1')]);
      final key = await pumpPhoneSearchScreen(tester, client, navigatorObservers: [observer]);
      (key.currentState! as SearchInputFocusable).setSearchQuery('dune');
      (key.currentState! as Refreshable).refresh();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Dune'));

      final pushed = observer.lastPushedRoute;
      expect(pushed, isA<MaterialPageRoute>());
      // Off TV the page comes under Big P's peek (39 H).
      final widget = (pushed! as MaterialPageRoute).builder(key.currentState!.context);
      expect((widget as Stack).children.first, isA<MediaDetailScreen>());
    });

    testWidgets('long-pressing a unified group row opens the compact quick menu with Play (A-08)', (tester) async {
      final client = _FakeMediaServerClient(items: [_dune('dune-a', 'server_1')]);
      final key = await pumpPhoneSearchScreen(tester, client);
      (key.currentState! as SearchInputFocusable).setSearchQuery('dune');
      (key.currentState! as Refreshable).refresh();
      await tester.pumpAndSettle();
      expect(find.text(t.common.play), findsNothing);

      WatchStateNotifier().notifyWatched(item: _dune('dune-a', 'server_1'));
      await tester.pumpAndSettle();
      await tester.longPress(find.text('Dune'));
      await tester.pumpAndSettle();

      expect(find.text(t.common.play), findsOneWidget);
      expect(find.text(t.mediaMenu.markAsUnwatched), findsOneWidget);
      expect(find.text(t.mediaMenu.markAsWatched), findsNothing);
      expect(find.byType(BottomSheet), findsNothing, reason: 'the anchored menu, not the sheet');
    });

    testWidgets('a title deleted from the quick menu leaves the results: the search runs again', (tester) async {
      final client = _FakeMediaServerClient(items: [_dune('dune-a', 'server_1')]);
      final key = await pumpPhoneSearchScreen(tester, client, manager: _OwnerManager());
      (key.currentState! as SearchInputFocusable).setSearchQuery('dune');
      (key.currentState! as Refreshable).refresh();
      await tester.pumpAndSettle();
      final searches = client.queries.length;

      await tester.longPress(find.text('Dune'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.mediaMenu.deleteFromServer));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, t.mediaMenu.deleteFromServer));
      await tester.pumpAndSettle();

      expect(client.deleted, ['dune-a']);
      expect(client.queries.length, greaterThan(searches), reason: 'the query runs again after the delete');
      expect(find.text('Dune'), findsNothing);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('a collection opens through the same source-concrete route every other list uses', (tester) async {
      // CollectionDetailScreen itself needs a DownloadProvider and more that
      // no test in this codebase currently stands up (nothing here mounts it
      // directly) — out of scope to build for this workitem, since
      // `_openConcrete`'s collection branch is pre-existing, unmodified
      // `navigateToMediaItem` code already relied on by TV and desktop
      // search alike. What I4 actually adds is the phone *row* calling it at
      // all, which this proves by inspecting the pushed route's builder
      // directly — a plain function call, not an inflate — so nothing here
      // attempts the real screen's own construction.
      final observer = _RecordingNavigatorObserver();
      final client = _FakeMediaServerClient(
        items: [
          MediaItem(
            id: 'coll-1',
            backend: MediaBackend.plex,
            kind: MediaKind.collection,
            title: 'Denis Villeneuve',
            serverId: 'server_1',
            serverName: 'Server',
          ),
        ],
      );
      final key = await pumpPhoneSearchScreen(tester, client, navigatorObservers: [observer]);
      (key.currentState! as SearchInputFocusable).setSearchQuery('denis');
      (key.currentState! as Refreshable).refresh();
      await tester.pumpAndSettle();

      // No `pump()` after the tap: `Navigator.push` and `didPush` both fire
      // synchronously from the tap's own pointer-event dispatch, before any
      // frame would actually build the pushed page and hit the missing
      // provider.
      await tester.tap(find.text('Denis Villeneuve'));

      final pushed = observer.lastPushedRoute;
      expect(pushed, isA<MaterialPageRoute>());
      final widget = (pushed! as MaterialPageRoute).builder(key.currentState!.context);
      expect(widget, isA<CollectionDetailScreen>());
    });

    testWidgets('a person opens ActorMediaScreen, never the generic media route (SRCH-2)', (tester) async {
      final client = _FakeMediaServerClient(
        items: const [],
        people: [
          MediaItem(
            id: 'person-1',
            backend: MediaBackend.plex,
            kind: MediaKind.unknown,
            title: 'Denzel Washington',
            serverId: 'server_1',
            serverName: 'Server',
          ),
        ],
      );
      final key = await pumpPhoneSearchScreen(tester, client);
      (key.currentState! as SearchInputFocusable).setSearchQuery('denzel');
      (key.currentState! as Refreshable).refresh();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Denzel Washington'));
      // Settle, not a single pump: mid-push-transition the incoming route is
      // still `Offstage`, which `find.byType`'s default `skipOffstage: true`
      // excludes even though the widget already exists in the tree.
      await tester.pumpAndSettle();

      expect(find.byType(ActorMediaScreen), findsOneWidget);
      expect(find.byType(MediaDetailScreen), findsNothing);
    });

    testWidgets('a person result shows its server name as a subtitle', (tester) async {
      // People are source-concrete with no cross-server identity to merge on
      // (searchAcrossServers): the same actor can legitimately surface once
      // per matching server, so without a label two such rows render as
      // indistinguishable duplicates (reported against build 270). The
      // server name is the same distinguisher a movie/show result already
      // gets via its source count.
      final client = _FakeMediaServerClient(
        items: const [],
        people: [
          MediaItem(
            id: 'person-1',
            backend: MediaBackend.plex,
            kind: MediaKind.unknown,
            title: 'Adam Sandler',
            serverId: 'server_1',
            serverName: 'Huiskamer',
          ),
        ],
      );
      final key = await pumpPhoneSearchScreen(tester, client);
      (key.currentState! as SearchInputFocusable).setSearchQuery('adam sandler');
      (key.currentState! as Refreshable).refresh();
      await tester.pumpAndSettle();

      expect(find.text('Adam Sandler'), findsOneWidget);
      expect(find.text('Huiskamer'), findsOneWidget);
    });

    testWidgets('an episode group opens detail on its representative source', (tester) async {
      // Episodes go through the same `_mobileGroupRow`/`_openMobileGroupDetails`
      // path as movies and shows (proven above) — this exercises it against
      // the section that path actually branches on for its allowWeakFallback
      // choice (search_projection.dart), a separate result group in its own
      // right for I4's "activation vanuit elke resultaatgroep" exit criterion.
      final observer = _RecordingNavigatorObserver();
      final client = _FakeMediaServerClient(
        items: [
          MediaItem(
            id: 'episode-1',
            backend: MediaBackend.plex,
            kind: MediaKind.episode,
            title: 'The Way Out',
            serverId: 'server_1',
            serverName: 'Server',
            parentIndex: 1,
            index: 1,
          ),
        ],
      );
      final key = await pumpPhoneSearchScreen(tester, client, navigatorObservers: [observer]);
      (key.currentState! as SearchInputFocusable).setSearchQuery('way out');
      (key.currentState! as Refreshable).refresh();
      await tester.pumpAndSettle();

      await tester.tap(find.text('The Way Out'));

      final pushed = observer.lastPushedRoute;
      expect(pushed, isA<MaterialPageRoute>());
      // Off TV the page comes under Big P's peek (39 H).
      final widget = (pushed! as MaterialPageRoute).builder(key.currentState!.context);
      expect((widget as Stack).children.first, isA<MediaDetailScreen>());
    });

    testWidgets('a playlist opens PlaylistDetailScreen, not the generic media route', (tester) async {
      // Search only ever hands back the neutral `MediaItem` shape for a
      // playlist hit (id/title/thumb), never the full `MediaPlaylist`
      // `PlaylistDetailScreen` needs — `navigateToMediaItem`'s playlist
      // branch fetches it by id before opening the screen. Before that
      // branch existed, `MediaKind.playlist` fell through to `default` and
      // opened the movie/show detail page on a playlist instead.
      final observer = _RecordingNavigatorObserver();
      final client = _FakeMediaServerClient(
        items: [
          MediaItem(
            id: 'playlist-1',
            backend: MediaBackend.plex,
            kind: MediaKind.playlist,
            title: 'Friday Night Movies',
            serverId: 'server_1',
            serverName: 'Server',
          ),
        ],
        playlistsById: {
          'playlist-1': const MediaPlaylist(
            id: 'playlist-1',
            backend: MediaBackend.plex,
            title: 'Friday Night Movies',
            playlistType: 'video',
          ),
        },
      );
      final key = await pumpPhoneSearchScreen(tester, client, navigatorObservers: [observer]);
      (key.currentState! as SearchInputFocusable).setSearchQuery('friday');
      (key.currentState! as Refreshable).refresh();
      await tester.pumpAndSettle();

      // No `pump()`, the same reason the collection case above avoids one:
      // `PlaylistDetailScreen` needs a `DownloadProvider` this harness never
      // stands up, so letting a frame actually build the pushed route would
      // crash on the missing provider. Unlike the synchronous collection
      // push, this one goes through an `await` (the playlist-metadata fetch)
      // before `Navigator.push`, so a couple of bare microtask turns stand in
      // for the pump: enough to let that fetch resolve and the push happen,
      // never enough to reach a frame.
      await tester.tap(find.text('Friday Night Movies'));
      await Future<void>.value();
      await Future<void>.value();

      final pushed = observer.lastPushedRoute;
      expect(pushed, isA<MaterialPageRoute>());
      final widget = (pushed! as MaterialPageRoute).builder(key.currentState!.context);
      expect(widget, isA<PlaylistDetailScreen>());
    });

    testWidgets('an "other" kind (hoofdstuk 16.1 does not name it) still opens through _openConcrete', (tester) async {
      // A backend result Pleya has no dedicated section for (music, in this
      // fixture) still renders and still activates, per search_projection.dart's
      // own reasoning: a result the servers found and Pleya silently discards
      // is worse than a section the shell chooses not to render.
      final client = _FakeMediaServerClient(
        items: [
          MediaItem(
            id: 'track-1',
            backend: MediaBackend.plex,
            kind: MediaKind.track,
            title: 'Eclipse',
            serverId: 'server_1',
            serverName: 'Server',
          ),
        ],
      );
      final key = await pumpPhoneSearchScreen(tester, client);
      (key.currentState! as SearchInputFocusable).setSearchQuery('eclipse');
      (key.currentState! as Refreshable).refresh();
      await tester.pumpAndSettle();

      expect(find.text('Eclipse'), findsOneWidget);
      // Music types are a known, pre-existing `unsupported` result (not an
      // I4 concern) — tapping must not throw, which is what this actually
      // guards against.
      await tester.tap(find.text('Eclipse'));
      await tester.pumpAndSettle();
    });
  });

  testWidgets("a requests search answered after a profile switch does not land under the new account's search", (
    tester,
  ) async {
    // Same query, two accounts, two requests servers: the words match, the
    // answer does not belong.
    final fake = FakeSeerr();
    final slow = fake.hold('GET /search');
    final store = MemorySeerrStore()..sessions['user-2'] = seerrSession(userId: 9);
    final seerr = await seerrProvider(fake, store: store);
    addTearDown(seerr.dispose);

    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1280, 900);
    addTearDown(tester.view.reset);
    final manager = MultiServerManager()..debugRegisterClientForTesting(_FakeMediaServerClient(items: const []));
    final servers = MultiServerProvider(manager, DataAggregationService(manager));
    addTearDown(servers.dispose);
    final hidden = HiddenLibrariesProvider();
    addTearDown(hidden.dispose);
    final key = GlobalKey<State<SearchScreen>>();
    await tester.pumpWidget(
      TranslationProvider(
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<MultiServerProvider>.value(value: servers),
            ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hidden),
            ChangeNotifierProvider<SeerrProvider>.value(value: seerr),
          ],
          child: MaterialApp(
            theme: monoTheme(dark: true),
            home: SearchScreen(key: key),
          ),
        ),
      ),
    );
    await tester.pump();
    (key.currentState! as SearchInputFocusable).submitSearchQuery('kust');
    await tester.pumpAndSettle();

    await tester.tap(find.text(t.seerr.searchOnSeerr));
    await tester.pump();
    expect(fake.sent('GET', '/search'), hasLength(1));

    await seerr.onActiveProfileChanged('user-2');
    await tester.pump();
    slow.complete(
      FakeSeerr.json({
        'page': 1,
        'totalPages': 1,
        'results': [
          {'id': 901, 'mediaType': 'movie', 'title': 'Kustwacht van account A'},
        ],
      }),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kustwacht van account A'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets("requests results that already landed do not stay on screen under another account (F-B3)", (
    tester,
  ) async {
    final fake = FakeSeerr()
      ..on('GET /search', {
        'page': 1,
        'totalPages': 1,
        'results': [
          {
            'id': 901,
            'mediaType': 'movie',
            'title': 'Kustwacht van account A',
            'mediaInfo': {'status': 5},
          },
        ],
      });
    final store = MemorySeerrStore()..sessions['user-2'] = seerrSession(userId: 9);
    final seerr = await seerrProvider(fake, store: store);
    addTearDown(seerr.dispose);

    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1280, 900);
    addTearDown(tester.view.reset);
    final manager = MultiServerManager()..debugRegisterClientForTesting(_FakeMediaServerClient(items: const []));
    final servers = MultiServerProvider(manager, DataAggregationService(manager));
    addTearDown(servers.dispose);
    final hidden = HiddenLibrariesProvider();
    addTearDown(hidden.dispose);
    final key = GlobalKey<State<SearchScreen>>();
    await tester.pumpWidget(
      TranslationProvider(
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<MultiServerProvider>.value(value: servers),
            ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hidden),
            ChangeNotifierProvider<SeerrProvider>.value(value: seerr),
          ],
          child: MaterialApp(
            theme: monoTheme(dark: true),
            home: SearchScreen(key: key),
          ),
        ),
      ),
    );
    await tester.pump();
    (key.currentState! as SearchInputFocusable).submitSearchQuery('kust');
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.seerr.searchOnSeerr));
    await tester.pumpAndSettle();
    expect(find.text('Kustwacht van account A'), findsOneWidget, reason: "A's answer is on screen");

    // Nothing is searched again. The account changes under a page that stays.
    final searchesBefore = fake.sent('GET', '/search').length;
    await seerr.onActiveProfileChanged('user-2');
    await tester.pumpAndSettle();

    expect(find.text('Kustwacht van account A'), findsNothing, reason: "B never said this title is available");
    expect(find.text(t.seerr.noResults), findsNothing, reason: 'nor that there is nothing: B was not asked');
    expect(find.text(t.seerr.searchIncomplete), findsNothing);
    expect(fake.sent('GET', '/search').length, searchesBefore);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a slow earlier search cannot overwrite a newer one', (tester) async {
    final client = _ProgrammableClient();
    final key = await _pumpSearchScreen(tester, client);
    final search = key.currentState! as SearchInputFocusable;

    // "bat" goes out first and hangs; "batman" is typed on top and answers.
    search.submitSearchQuery('bat');
    await tester.pump();
    search.submitSearchQuery('batman');
    await tester.pump();

    client.complete('batman', [_item('movie_batman', 'Batman')]);
    await tester.pumpAndSettle();
    expect(find.text('Batman'), findsOneWidget);

    // The stale "bat" response lands last and must be dropped entirely.
    client.complete('bat', [_item('movie_bat', 'Bat Documentary')]);
    await tester.pumpAndSettle();

    expect(find.text('Batman'), findsOneWidget);
    expect(find.text('Bat Documentary'), findsNothing);

    // ...and typing "batman" again must not be short-circuited by a
    // _lastSearchedQuery that the stale response corrupted.
    client.queries.clear();
    search.submitSearchQuery('batman');
    await tester.pump();
    expect(client.queries, ['batman']);

    // Settle the last request so its per-server timeout timer isn't left armed.
    client.complete('batman', const []);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a failing search renders an error state with retry, not "no results"', (tester) async {
    final client = _ProgrammableClient();
    final key = await _pumpSearchScreen(tester, client);
    final search = key.currentState! as SearchInputFocusable;

    search.submitSearchQuery('movie');
    await tester.pump();
    client.fail('movie', Exception('connection refused'));
    await tester.pumpAndSettle();

    expect(find.text(t.search.errorTitle), findsOneWidget);
    expect(find.text(t.search.errorNetwork), findsOneWidget);
    expect(find.text(t.common.retry), findsOneWidget);
    // The empty state would be actively misleading here.
    expect(find.text(t.search.tryDifferentTerm), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('backspacing below two characters clears the results', (tester) async {
    final client = _ProgrammableClient();
    final key = await _pumpSearchScreen(tester, client);
    final search = key.currentState! as SearchInputFocusable;

    search.submitSearchQuery('abc');
    await tester.pump();
    client.complete('abc', [_item('movie_abc', 'ABC Movie')]);
    await tester.pumpAndSettle();
    expect(find.text('ABC Movie'), findsOneWidget);

    // Backspace down to a single character: the old results no longer belong
    // to what is in the field.
    search.setSearchQuery('a');
    await tester.pumpAndSettle();
    expect(find.text('ABC Movie'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  // B17: hidden libraries are a hard visibility boundary (hoofdstuk 22), and
  // TV search reads them synchronously off `HiddenLibrariesProvider` rather
  // than awaiting its own readiness (see the comment in `_performSearch`).
  // These prove the seam that actually closes the gap: a hide or unhide that
  // lands after a search already has results on screen reruns that same
  // query through `_onHiddenLibrariesChanged`, with a dedup guard so a
  // notification that left the effective set unchanged costs nothing. The
  // same listener is what corrects the narrower cold-start race this row
  // is actually about (a query submitted before persisted visibility has
  // loaded) — `_initialize()` ends with the same unconditional notify a
  // hide/unhide fires, so the mechanism is one and the same; that specific
  // timing window is not independently reproduced here; it collapses too
  // reliably under `flutter_test`'s own scheduling to assert on directly
  // without asserting a false negative.
  group('B17: hidden-library visibility and TV search', () {
    Future<GlobalKey<State<SearchScreen>>> pumpTvSearch(
      WidgetTester tester, {
      required MediaServerClient client,
      required HiddenLibrariesProvider hiddenLibraries,
    }) async {
      TvDetectionService.debugSetAppleTVOverride(null);
      await TvDetectionService.getInstance(forceTv: true);
      TvDetectionService.setForceTVSync(true);
      addTearDown(() => TvDetectionService.setForceTVSync(false));

      final manager = MultiServerManager()..debugRegisterClientForTesting(client);
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(provider.dispose);

      final key = GlobalKey<State<SearchScreen>>();
      await tester.pumpWidget(
        TranslationProvider(
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider<MultiServerProvider>.value(value: provider),
              ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hiddenLibraries),
            ],
            child: MaterialApp(
              theme: monoTheme(dark: true),
              home: SearchScreen(key: key),
            ),
          ),
        ),
      );
      return key;
    }

    testWidgets('a library hidden after a result is already on screen removes it', (tester) async {
      final client = _FakeMediaServerClient(items: [_dune('dune-visible', 'srv', libraryId: 'lib-visible')]);
      final hiddenLibraries = HiddenLibrariesProvider();
      addTearDown(hiddenLibraries.dispose);
      await hiddenLibraries.ensureInitialized();

      final key = await pumpTvSearch(tester, client: client, hiddenLibraries: hiddenLibraries);
      (key.currentState! as SearchInputFocusable).setSearchQuery('dune');
      (key.currentState! as Refreshable).refresh();
      await tester.pumpAndSettle();
      expect(find.text('Dune'), findsOneWidget, reason: 'the library is visible so far');

      await hiddenLibraries.hideLibrary('srv:lib-visible');
      await tester.pumpAndSettle();

      expect(
        find.text('Dune'),
        findsNothing,
        reason: 'a title from a library hidden mid-session must not linger as an activation candidate',
      );
    });

    testWidgets('a library hidden after a result is on screen removes it off TV as well', (tester) async {
      TvDetectionService.setForceTVSync(false);
      final client = _FakeMediaServerClient(items: [_dune('dune-visible', 'srv', libraryId: 'lib-visible')]);
      final key = await _pumpSearchScreen(tester, client);
      (key.currentState! as SearchInputFocusable).setSearchQuery('dune');
      (key.currentState! as Refreshable).refresh();
      await tester.pumpAndSettle();
      expect(find.text('Dune'), findsOneWidget);

      await key.currentContext!.read<HiddenLibrariesProvider>().hideLibrary('srv:lib-visible');
      await tester.pumpAndSettle();
      expect(find.text('Dune'), findsNothing);
    });

    testWidgets('a library hidden while the answer is on its way is asked about again', (tester) async {
      TvDetectionService.setForceTVSync(false);
      final client = _ProgrammableClient();
      final key = await _pumpSearchScreen(tester, client);
      (key.currentState! as SearchInputFocusable).setSearchQuery('dune');
      (key.currentState! as Refreshable).refresh();
      await tester.pump();
      expect(client.queries, ['dune']);
      await key.currentContext!.read<HiddenLibrariesProvider>().hideLibrary('server_1:kids');
      await tester.pump();
      expect(client.queries, ['dune', 'dune']);
      client.complete('dune', [_dune('dune-kids', 'server_1', libraryId: 'kids')]);
      await tester.pumpAndSettle();
      expect(find.text('Dune'), findsNothing);
    });

    testWidgets('an answer that was not complete is asked for once more, without clearing the screen', (tester) async {
      TvDetectionService.setForceTVSync(false);
      final manager = MultiServerManager()..debugRegisterClientForTesting(_FakeMediaServerClient(items: const []));
      final service = _InParts(manager);
      final provider = MultiServerProvider(manager, service);
      addTearDown(provider.dispose);
      final hidden = HiddenLibrariesProvider();
      addTearDown(hidden.dispose);
      final key = GlobalKey<State<SearchScreen>>();
      await tester.pumpWidget(
        TranslationProvider(
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider<MultiServerProvider>.value(value: provider),
              ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hidden),
            ],
            child: MaterialApp(
              theme: monoTheme(dark: true),
              home: SearchScreen(key: key),
            ),
          ),
        ),
      );
      (key.currentState! as SearchInputFocusable).setSearchQuery('film');
      (key.currentState! as Refreshable).refresh();
      await tester.pumpAndSettle();
      expect(find.text('Film 1'), findsOneWidget);
      expect(find.text('Film 2'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Film 1'), findsOneWidget, reason: 'no placeholders in between');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Film 2'), findsOneWidget);
      await tester.pump(const Duration(minutes: 1));
      expect(service.asked, 2);

      for (final less in ['', 'f']) {
        service.asked = 0;
        (key.currentState! as SearchInputFocusable).setSearchQuery('film');
        (key.currentState! as Refreshable).refresh();
        await tester.pumpAndSettle();
        expect(service.asked, 1);
        (key.currentState! as SearchInputFocusable).setSearchQuery(less);
        await tester.pump(const Duration(minutes: 1));
        expect(service.asked, 1, reason: 'nobody is waiting for the rest');
        (key.currentState! as SearchInputFocusable).setSearchQuery('film');
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(find.text('Film 2'), findsOneWidget);
      }
      await tester.pump(const Duration(minutes: 1));
    });

    // V33: after the second try it is still not known whether the answer is
    // whole, so the page says that something may be missing.
    for (final second in ['is not complete either', 'fails']) {
      testWidgets('a second answer that $second leaves a line that something may be missing', (tester) async {
        TvDetectionService.setForceTVSync(false);
        final manager = MultiServerManager()..debugRegisterClientForTesting(_FakeMediaServerClient(items: const []));
        final service = _NeverWhole(manager, secondFails: second == 'fails');
        final provider = MultiServerProvider(manager, service);
        addTearDown(provider.dispose);
        final hidden = HiddenLibrariesProvider();
        addTearDown(hidden.dispose);
        final key = GlobalKey<State<SearchScreen>>();
        await tester.pumpWidget(
          TranslationProvider(
            child: MultiProvider(
              providers: [
                ChangeNotifierProvider<MultiServerProvider>.value(value: provider),
                ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hidden),
              ],
              child: MaterialApp(
                theme: monoTheme(dark: true),
                home: SearchScreen(key: key),
              ),
            ),
          ),
        );
        final line = find.text(t.search.resultsIncomplete);
        (key.currentState! as SearchInputFocusable).setSearchQuery('film');
        (key.currentState! as Refreshable).refresh();
        await tester.pumpAndSettle();
        expect(find.text('Film 1'), findsOneWidget);
        expect(line, findsNothing, reason: 'the second try is still to come');
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        expect(service.asked, 2);
        expect(find.text('Film 1'), findsOneWidget);
        expect(line, findsOneWidget);

        // A new search starts clean: the line is about the answer on screen.
        service.whole = true;
        (key.currentState! as SearchInputFocusable).setSearchQuery('films');
        (key.currentState! as Refreshable).refresh();
        await tester.pumpAndSettle();
        expect(line, findsNothing);
        await tester.pump(const Duration(minutes: 1));
        expect(line, findsNothing);
      });
    }

    testWidgets('a second answer that is complete leaves no such line', (tester) async {
      TvDetectionService.setForceTVSync(false);
      final manager = MultiServerManager()..debugRegisterClientForTesting(_FakeMediaServerClient(items: const []));
      final provider = MultiServerProvider(manager, _InParts(manager));
      addTearDown(provider.dispose);
      final hidden = HiddenLibrariesProvider();
      addTearDown(hidden.dispose);
      final key = GlobalKey<State<SearchScreen>>();
      await tester.pumpWidget(
        TranslationProvider(
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider<MultiServerProvider>.value(value: provider),
              ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hidden),
            ],
            child: MaterialApp(
              theme: monoTheme(dark: true),
              home: SearchScreen(key: key),
            ),
          ),
        ),
      );
      (key.currentState! as SearchInputFocusable).setSearchQuery('film');
      (key.currentState! as Refreshable).refresh();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      expect(find.text('Film 2'), findsOneWidget);
      expect(find.text(t.search.resultsIncomplete), findsNothing);
    });

    testWidgets('unhiding a library brings its result back', (tester) async {
      final client = _FakeMediaServerClient(items: [_dune('dune-toggle', 'srv', libraryId: 'lib-toggle')]);
      final storage = await StorageService.getInstance();
      await storage.saveHiddenLibraries({'srv:lib-toggle'});
      final hiddenLibraries = HiddenLibrariesProvider();
      addTearDown(hiddenLibraries.dispose);
      await hiddenLibraries.ensureInitialized();

      final key = await pumpTvSearch(tester, client: client, hiddenLibraries: hiddenLibraries);
      (key.currentState! as SearchInputFocusable).setSearchQuery('dune');
      (key.currentState! as Refreshable).refresh();
      await tester.pumpAndSettle();
      expect(find.text('Dune'), findsNothing, reason: 'starts hidden');

      await hiddenLibraries.unhideLibrary('srv:lib-toggle');
      await tester.pumpAndSettle();

      expect(find.text('Dune'), findsOneWidget, reason: 'the source can come back once unhidden');
    });

    testWidgets('a hidden-library change that leaves the effective set unchanged reruns nothing', (tester) async {
      final client = _FakeMediaServerClient(items: [_dune('dune-plain', 'srv', libraryId: 'lib-plain')]);
      final hiddenLibraries = HiddenLibrariesProvider();
      addTearDown(hiddenLibraries.dispose);
      await hiddenLibraries.ensureInitialized();

      final key = await pumpTvSearch(tester, client: client, hiddenLibraries: hiddenLibraries);
      (key.currentState! as SearchInputFocusable).setSearchQuery('dune');
      (key.currentState! as Refreshable).refresh();
      await tester.pumpAndSettle();
      expect(client.queries, hasLength(1));

      // Provider-initiated notification with nothing actually changed — the
      // same shape as `_initialize()`'s own unconditional notify.
      await hiddenLibraries.refresh();
      await tester.pumpAndSettle();

      expect(
        client.queries,
        hasLength(1),
        reason: 'a notification that left the effective hidden set unchanged must not cost a second fan-out',
      );
    });
  });
}

/// Has one film the first time and two after that.
class _InParts extends DataAggregationService {
  _InParts(super.manager);
  int asked = 0;

  @override
  Future<SearchAggregationResult> searchAcrossServers(
    String query, {
    int? limit,
    Set<String>? hiddenLibraryKeys,
  }) async {
    if (asked++ > 0) await Future<void>.delayed(const Duration(seconds: 1));
    return (
      items: [_item('1', 'Film 1'), if (asked > 1) _item('2', 'Film 2')],
      people: const <MediaItem>[],
      succeededServerIds: const {'server_1'},
      complete: asked > 1,
    );
  }
}

/// Never sure that its answer is whole, until [whole] says so. With
/// [secondFails] the second try throws instead of answering.
class _NeverWhole extends DataAggregationService {
  _NeverWhole(super.manager, {this.secondFails = false});
  final bool secondFails;
  bool whole = false;
  int asked = 0;

  @override
  Future<SearchAggregationResult> searchAcrossServers(
    String query, {
    int? limit,
    Set<String>? hiddenLibraryKeys,
  }) async {
    asked++;
    if (!whole && secondFails && asked > 1) throw StateError('no answer');
    return (
      items: [_item('1', 'Film 1')],
      people: const <MediaItem>[],
      succeededServerIds: const {'server_1'},
      complete: whole,
    );
  }
}

MediaItem _item(String id, String title) => MediaItem(
  id: id,
  backend: MediaBackend.plex,
  kind: MediaKind.movie,
  title: title,
  serverId: 'server_1',
  serverName: 'Server',
);

// Same title, deliberately different serverId per call — the shape a real
// multi-server merge candidate takes. `_item` above always claims
// 'server_1', which is wrong for these fixtures' per-server fake clients.
MediaItem _dune(String id, String serverId, {String? libraryId}) => MediaItem(
  id: id,
  backend: MediaBackend.plex,
  kind: MediaKind.movie,
  title: 'Dune',
  serverId: serverId,
  serverName: serverId,
  libraryId: libraryId,
);

Future<GlobalKey<State<SearchScreen>>> _pumpSearchScreen(WidgetTester tester, MediaServerClient client) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(1280, 900);
  addTearDown(() {
    tester.view.resetDevicePixelRatio();
    tester.view.resetPhysicalSize();
  });

  final manager = MultiServerManager()..debugRegisterClientForTesting(client);
  final provider = MultiServerProvider(manager, DataAggregationService(manager));
  addTearDown(provider.dispose);
  final hiddenLibraries = HiddenLibrariesProvider();
  addTearDown(hiddenLibraries.dispose);

  final key = GlobalKey<State<SearchScreen>>();
  await tester.pumpWidget(
    TranslationProvider(
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider<MultiServerProvider>.value(value: provider),
          ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hiddenLibraries),
        ],
        child: MaterialApp(
          theme: monoTheme(dark: true),
          home: SearchScreen(key: key),
        ),
      ),
    ),
  );
  await tester.pump();
  return key;
}

/// Client whose per-query futures the test completes by hand, so responses can
/// be made to arrive out of order.
class _ProgrammableClient implements MediaServerClient {
  final List<String> queries = [];
  final Map<String, Completer<List<MediaItem>>> _pending = {};

  void complete(String query, List<MediaItem> items) => _pending.remove(query)?.complete(items);

  void fail(String query, Object error) => _pending.remove(query)?.completeError(error);

  @override
  ServerId get serverId => ServerId('server_1');

  @override
  String? get serverName => 'Server';

  @override
  MediaBackend get backend => MediaBackend.plex;

  @override
  ServerCapabilities get capabilities => ServerCapabilities.plex;

  @override
  Future<List<MediaItem>> searchItems(String query, {int limit = 100}) {
    queries.add(query);
    return (_pending[query] ??= Completer<List<MediaItem>>()).future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<(_FakeMediaServerClient, GlobalKey<State<SearchScreen>>)> _pumpTvSearchScreen(
  WidgetTester tester, {
  SeerrProvider? seerr,
}) async {
  TvDetectionService.debugSetAppleTVOverride(null);
  await TvDetectionService.getInstance(forceTv: true);
  TvDetectionService.setForceTVSync(true);
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(1280, 720);
  addTearDown(() {
    tester.view.resetDevicePixelRatio();
    tester.view.resetPhysicalSize();
  });

  final client = _FakeMediaServerClient(
    items: [
      MediaItem(
        id: 'movie_1',
        backend: MediaBackend.plex,
        kind: MediaKind.movie,
        title: 'Movie 1',
        serverId: 'server_1',
        serverName: 'Server',
      ),
    ],
  );
  final manager = MultiServerManager()..debugRegisterClientForTesting(client);
  final provider = MultiServerProvider(manager, DataAggregationService(manager));
  addTearDown(provider.dispose);
  final hiddenLibraries = HiddenLibrariesProvider();
  addTearDown(hiddenLibraries.dispose);

  final key = GlobalKey<State<SearchScreen>>();
  await tester.pumpWidget(
    TranslationProvider(
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider<MultiServerProvider>.value(value: provider),
          ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hiddenLibraries),
          if (seerr != null) ChangeNotifierProvider<SeerrProvider>.value(value: seerr),
        ],
        child: MaterialApp(
          theme: monoTheme(dark: true),
          home: SearchScreen(key: key),
        ),
      ),
    ),
  );
  return (client, key);
}

Finder _keyboardDoneKey() {
  return find.descendant(
    of: find.byKey(const Key('tv_virtual_keyboard_panel')),
    matching: find.byIcon(Icons.search_rounded),
  );
}

/// Captures the last pushed route without ever letting the test frame build
/// it — see the collection-activation test above for why.
class _RecordingNavigatorObserver extends NavigatorObserver {
  Route<dynamic>? lastPushedRoute;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    lastPushedRoute = route;
  }
}

/// Owner of every server, for the one test that needs the delete row.
class _OwnerManager extends MultiServerManager {
  @override
  bool canManageServerMetadata(ServerId serverId) => true;
}

class _FakeMediaServerClient implements MediaServerClient, PersonSearchClient {
  final List<MediaItem> items;
  final List<MediaItem> people;
  final List<String> queries = [];
  final String _serverId;
  final String _serverName;
  // Keyed by item id. A missing entry degrades that item to guid-only
  // evidence (search_projection.dart's own documented failure mode) rather
  // than crashing the test — same contract `_fetchExternalIds` relies on in
  // production.
  final Map<String, ExternalIds> externalIdsByItemId;

  // Keyed by playlist id (SRCH-2-style follow-up for playlist activation):
  // a search hit only carries the neutral `MediaItem` shape, so
  // `navigateToMediaItem`'s playlist branch fetches the real `MediaPlaylist`
  // by id before it can open `PlaylistDetailScreen`.
  final Map<String, MediaPlaylist> playlistsById;

  _FakeMediaServerClient({
    required this.items,
    this.people = const [],
    String serverId = 'server_1',
    String serverName = 'Server',
    this.externalIdsByItemId = const {},
    this.playlistsById = const {},
  }) : _serverId = serverId,
       _serverName = serverName;

  @override
  ServerId get serverId => ServerId(_serverId);

  @override
  String? get serverName => _serverName;

  @override
  MediaBackend get backend => MediaBackend.plex;

  @override
  ServerCapabilities get capabilities => ServerCapabilities.plex;

  @override
  Future<List<MediaItem>> searchItems(String query, {int limit = 100}) async {
    queries.add(query);
    return items;
  }

  @override
  Future<List<MediaItem>> searchPeople(String query, {int limit = 100}) async => people;

  // ActorMediaScreen's own data need (I4/SRCH-2 activation coverage below):
  // an empty page is enough to mount without a real backend.
  @override
  Future<LibraryPage<MediaItem>> fetchPersonMediaPage(
    String personId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async => LibraryPage<MediaItem>(items: const [], totalCount: 0, offset: 0);

  @override
  Future<ExternalIds> fetchExternalIds(String itemId) async => externalIdsByItemId[itemId] ?? const ExternalIds();

  @override
  Future<MediaPlaylist?> fetchPlaylistMetadata(String id) async => playlistsById[id];

  /// Ids removed through `deleteMediaItem`; a deleted item no longer turns up
  /// in [searchItems], as on a real server.
  final List<String> deleted = [];

  @override
  Future<bool> deleteMediaItem(MediaItem item) async {
    deleted.add(item.id);
    items.removeWhere((candidate) => candidate.id == item.id);
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
