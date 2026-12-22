/// Fase 6 (hoofdstuk 10.2a of docs/tvos-unified-experience.md, hoofdstuk 13
/// "restoration", [DEC-064]): a landing pushed on top of and popped back to
/// must return the viewer to the same tile and the same scroll position.
///
/// This exercises the View All push+pop specifically — a plain
/// `Navigator.push`/`pop` of a screen built by `buildAllScreen` — because that
/// is exactly the mechanism the fase-4 activation path
/// (`tv_discovery_activation_mixin.dart`) also uses to reach a detail screen:
/// both push one route onto this landing's own (nested) `Navigator` and pop
/// it, so proving Flutter's ordinary focus-scope restoration holds for one
/// proves it for the other. Faking the full activation coordinator chain
/// (source resolution, a real detail screen) to test the second path directly
/// would exercise fase-4 code this fase does not own, for no additional
/// coverage of what fase 6 actually changed.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/focus/dpad_navigator.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_hub.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/providers/discover_provider.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/providers/libraries_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/media/unified/unified_media_hub.dart';
import 'package:pleya/providers/tv_discovery_landing_provider.dart';
import 'package:pleya/screens/tv/tv_discovery_landing_screen.dart';
import 'package:pleya/screens/tv/tv_shell_frame.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/external_ids.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/tv/tv_catalog_header_bar.dart';
import 'package:pleya/widgets/tv/tv_discovery_rail.dart';
import 'package:pleya/widgets/tv/tv_view_all_action.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/golden.dart';
import '../../test_helpers/prefs.dart';

MediaItem _movie(String id, String title) => MediaItem(
  id: id,
  backend: MediaBackend.plex,
  kind: MediaKind.movie,
  title: title,
  year: 2024,
  serverId: 'server_1',
  serverName: 'Server',
);

class _FakeAggregationService extends DataAggregationService {
  _FakeAggregationService(super.serverManager);

  List<MediaHub> Function() hubsResult = () => const [];

  /// Resumable titles. Empty by default and settable per test, so a landing can
  /// be pumped against a *full* Continue Watching list — which is the only way
  /// "the landing does not show one" (DEC-086) means anything.
  List<MediaItem> Function() onDeckResult = () => const [];

  @override
  Future<OnDeckAggregationResult> getOnDeckFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    Set<String>? serverIds,
  }) async => (items: onDeckResult(), succeededServerIds: serverIds ?? const {'server_1'});

  @override
  Future<HubAggregationResult> getHubsFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    bool useGlobalHubs = true,
    bool includePlaybackHubs = true,
    Set<String>? serverIds,
  }) async => (hubs: hubsResult(), succeededServerIds: serverIds ?? const {'server_1'});
}

class _FakeClient implements MediaServerClient {
  @override
  ServerId get serverId => ServerId('server_1');

  @override
  String? get serverName => 'Server';

  @override
  MediaBackend get backend => MediaBackend.plex;

  @override
  ServerCapabilities get capabilities => ServerCapabilities.plex;

  @override
  Future<ExternalIds> fetchExternalIds(String itemId) async => const ExternalIds();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() async {
    await loadAppFontsForGoldens();
    TvDetectionService.debugSetAppleTVOverride(true);
  });

  tearDownAll(() => TvDetectionService.debugSetAppleTVOverride(null));

  testWidgets('a landing in the TV shell leaves the top margin to the navigation', (tester) async {
    await pumpLanding(tester, inShell: true);
    final list = find.descendant(
      of: find.byType(TvDiscoveryLandingScreen),
      matching: find.byWidgetPredicate((widget) => widget is ListView && widget.scrollDirection == Axis.vertical),
    );
    expect((tester.widget<ListView>(list).padding! as EdgeInsets).top, 0);
    expect(find.byType(TvViewAllAction), findsOneWidget);
  });

  testWidgets('a catalog push+pop restores the action focus and the rail\'s remembered tile', (tester) async {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    await SettingsService.getInstance();

    final manager = MultiServerManager()..debugRegisterClientForTesting(_FakeClient());
    final aggregation = _FakeAggregationService(manager);
    final multiServer = MultiServerProvider(manager, aggregation);
    final hiddenLibraries = HiddenLibrariesProvider();
    final libraries = LibrariesProvider();
    final discover = DiscoverProvider(multiServer, hiddenLibraries, libraries, isProfileBinding: () => false);
    addTearDown(discover.dispose);
    addTearDown(libraries.dispose);
    addTearDown(hiddenLibraries.dispose);
    addTearDown(multiServer.dispose);

    aggregation.hubsResult = () => [
      MediaHub(
        id: 'recently-added-movies',
        identifier: 'recently-added-movies',
        title: 'Recently Added',
        type: 'movie',
        items: [_movie('m1', 'Harbourlight'), _movie('m2', 'Quarry Road'), _movie('m3', 'Blue Signal')],
        size: 3,
        serverId: 'server_1',
        serverName: 'Server',
      ),
      // A second rail so the landing's content overflows the viewport —
      // without it there is nothing to scroll and the offset assertion below
      // would pass vacuously at 0 either way.
      MediaHub(
        id: 'top-picks-movies',
        identifier: 'top-picks-movies',
        title: 'Top Picks',
        type: 'movie',
        items: [_movie('m4', 'Arcade Midnight')],
        size: 1,
        serverId: 'server_1',
        serverName: 'Server',
      ),
    ];
    await discover.load();

    final landing = TvDiscoveryLandingProvider(discover: discover, multiServer: multiServer);
    addTearDown(landing.dispose);
    // A microtask-only yield, not `Future.delayed` — under `testWidgets`'s
    // automated binding a real `Timer` never fires without an explicit
    // `tester.pump()`, so `Future.delayed` here would hang forever rather
    // than let the projection's own (Timer-free) async chain resolve.
    for (var i = 0; i < 50 && landing.isProjecting; i++) {
      await Future<void>.value();
    }
    expect(landing.movieRails, hasLength(2), reason: 'sanity: both movie hubs must have projected');
    // The projection assigns its own `groupId` (hoofdstuk 4.7) — not the raw
    // `MediaItem.id` this fixture used ('m2') — so the middle tile's id has
    // to be read back off the projected row. Found by content rather than
    // position: `DiscoverProvider` reorders hubs (library order, priority)
    // before this provider ever sees them, so which of the two rails ends up
    // first is not this test's contract to pin down.
    final threeItemRail = landing.movieRails.firstWhere((hub) => hub.groups.length == 3);
    final middleGroupId = threeItemRail.groups[1].groupId;

    setGoldenSurfaceSize(tester);
    final theme = monoTheme(dark: true);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<MultiServerProvider>.value(value: multiServer),
          ChangeNotifierProvider<DiscoverProvider>.value(value: discover),
          ChangeNotifierProvider<TvDiscoveryLandingProvider>.value(value: landing),
        ],
        child: TranslationProvider(
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: theme,
            home: InputModeTracker(
              child: Scaffold(
                body: TvDiscoveryLandingScreen(
                  title: t.unifiedCatalog.moviesTitle,
                  allTitle: t.unifiedCatalog.discovery.allMovies,
                  viewAllSemanticLabel: t.unifiedCatalog.discovery.semantics.viewAllMovies,
                  automationSurface: 'movies',
                  railsOf: (landing) => landing.movieRails,
                  buildAllScreen: () => const Scaffold(body: Center(child: Text('All Movies'))),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Focus the middle tile — not the one the rail autofocuses to, so the
    // test cannot pass by accident on a fresh, unfocused rebuild.
    // Found across the mounted rails rather than by key: since DEC-068 the
    // landing keys each rail with a `GlobalKey<TvDiscoveryRailState>` (so DOWN
    // out of the header action can reach the first rail's state), not the
    // `ValueKey(hubId)` this lookup used to match on.
    final railStates = tester.stateList<TvDiscoveryRailState>(find.byType(TvDiscoveryRail));
    expect(railStates.any((rail) => rail.focusGroup(middleGroupId)), isTrue);
    await tester.pumpAndSettle();
    // `TvDiscoveryRailState._nodeFor` names each tile's `FocusNode`
    // `tvDiscoveryTile_<groupId>` — the primary-focus check goes through
    // `FocusManager` rather than `Focus.of(elementForTheTile)`, since that
    // element is the tile itself and its own `Focus` is a descendant, not an
    // ancestor, of that context.
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'tvDiscoveryTile_$middleGroupId');

    // Back to the top so the page header is mounted again: focusing a tile
    // scrolled the landing down to that rail, and since DEC-068 the catalog
    // action lives in the header, which is content and scrolls with it.
    final scrollable = tester.widget<Scrollable>(find.byType(Scrollable).first);
    final controller = scrollable.controller!;
    controller.jumpTo(0);
    await tester.pumpAndSettle();

    // Focus the catalog action, *then* scroll. Focusing it scrolls the page to
    // reveal it (`FocusableWrapper`'s own ensure-visible), so doing it the
    // other way round would reset the offset and leave the assertion below
    // proving nothing.
    //
    // `TvViewAllAction` is remote-first (DEC-064 punt 3): it runs on a
    // `FocusableWrapper` Select key, not a `GestureDetector`, so it is driven
    // the same way here rather than with `tester.tap`.
    final viewAllAction = tester.widget<TvViewAllAction>(find.byType(TvViewAllAction));
    viewAllAction.focusNode!.requestFocus();
    await tester.pumpAndSettle();
    // Push the catalog, then pop it — the exact push/pop the fase-4 activation
    // path also runs to reach a detail screen.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('All Movies'), findsOneWidget, reason: 'the action must have pushed the fase-5 catalog screen');

    Navigator.of(tester.element(find.text('All Movies'))).pop();
    await tester.pumpAndSettle();

    // The landing comes back at the top, with the header action in view.
    //
    // Before DEC-068 this test also asserted a non-zero scroll offset survived
    // the round trip. That property is genuinely gone, and not by accident:
    // the launcher now lives in the page header, so restoring focus to it
    // necessarily scrolls the header back into view. Asserting a preserved
    // offset here would mean asserting the restored control stays off-screen.
    final scrollableAfterPop = tester.widget<Scrollable>(find.byType(Scrollable).first);
    expect(scrollableAfterPop.controller!.offset, 0);
    expect(find.byType(TvViewAllAction), findsOneWidget);

    // Flutter's own focus-scope stack put the primary focus back on
    // exactly the control this screen was left from, with no bespoke
    // restoration code involved.
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'TvDiscoveryViewAll');

    // The rail still remembers the tile the viewer was on before all of that:
    // asking it to restore its own focus lands on the middle tile, not on the
    // first one a fresh rail would autofocus.
    // The rail that holds that tile, not merely the first rail that will
    // restore something — every rail remembers its own tile, so `any` would
    // pass on whichever one happens to come first.
    final railAfterPop = tester
        .stateList<TvDiscoveryRailState>(find.byType(TvDiscoveryRail))
        .firstWhere((rail) => rail.widget.groups.any((g) => g.groupId == middleGroupId));
    expect(railAfterPop.focusCurrent(), isTrue);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'tvDiscoveryTile_$middleGroupId');
  });

  // DEC-068: the complete-catalog action moved from a row at the foot of the
  // page to a compact action beside the page title, and is now the landing's
  // only route into the catalog.
  testWidgets('the catalog action sits beside the page title and is the only one on the page', (tester) async {
    await pumpLanding(tester);

    expect(find.byType(TvViewAllAction), findsOneWidget, reason: 'one launcher, not two');
    expect(find.text('All movies'), findsOneWidget);

    // Beside the title, not at the page edge: the action's left edge is past
    // the title's right edge, and it stops well short of the right margin —
    // the right-aligned variant DEC-068 rejected would sit against it.
    final title = tester.getRect(find.text('Movies'));
    final action = tester.getRect(find.byType(TvViewAllAction));
    final page = tester.getRect(find.byType(TvDiscoveryLandingScreen));
    expect(action.left, greaterThan(title.right), reason: 'the two are separate semantics, not one run of text');
    expect(
      action.left - title.right,
      lessThan(page.width / 3),
      reason: 'a sibling of the title, not a far-right control',
    );
    expect(page.right - action.right, greaterThan(0));

    // And it is above the rails, not below them.
    final rail = tester.getRect(find.byType(TvDiscoveryRail).first);
    expect(action.bottom, lessThanOrEqualTo(rail.top));
  });

  testWidgets('the catalog action is focusable and opens the existing fase-5 catalog', (tester) async {
    await pumpLanding(tester);

    final action = tester.widget<TvViewAllAction>(find.byType(TvViewAllAction));
    action.focusNode!.requestFocus();
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'TvDiscoveryViewAll');

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('All Movies'), findsOneWidget, reason: 'the existing complete catalog, not a second screen');
  });

  testWidgets('DOWN from the catalog action reaches the first rail, and UP comes back', (tester) async {
    // The whole point of DEC-068: a short remote path between the header and
    // the content, with no walk through the rails to reach the catalog.
    await pumpLanding(tester);

    final action = tester.widget<TvViewAllAction>(find.byType(TvViewAllAction));
    action.focusNode!.requestFocus();
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      startsWith('tvDiscoveryTile_'),
      reason: 'one DOWN lands in the first discovery rail',
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'TvDiscoveryViewAll', reason: 'and UP comes straight back');
  });

  testWidgets('DEC-086: the first rail is a recommendation row, even with a full on-deck', (tester) async {
    // What the viewer sees, as opposed to what the provider returns: with two
    // resumable titles waiting, the landing's first heading is still Recently
    // Added, and "Verder kijken" appears nowhere on the page. Home is the one
    // surface that carries it.
    await pumpLanding(tester, onDeck: [_movie('cw1', 'The Long Harbour'), _movie('cw2', 'Kite Street')]);

    expect(find.text(t.discover.continueWatching), findsNothing);
    final headings = tester.widgetList<TvDiscoveryRail>(find.byType(TvDiscoveryRail)).map((r) => r.title).toList();
    expect(headings, isNotEmpty, reason: 'sanity: the landing has rails at all');
    expect(headings.first, isNot(t.discover.continueWatching));
  });

  testWidgets('UP from the first rail still reaches the page header after the row moved', (tester) async {
    // The traversal the removal could have broken: the first rail used to be
    // Continue Watching and is now whatever the projection put first, and UP
    // out of it has to keep landing on the header rather than on the top
    // navigation. Rails are keyed on `hubId`, not on index, so this is a
    // property to prove rather than to assume.
    await pumpLanding(tester, onDeck: [_movie('cw1', 'The Long Harbour')]);

    final rails = tester.stateList<TvDiscoveryRailState>(find.byType(TvDiscoveryRail)).toList();
    expect(rails.first.focusCurrent(), isTrue);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.debugLabel, startsWith('tvDiscoveryTile_'));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'TvDiscoveryViewAll');
  });

  group('LAND4: a vertical step on a landing arrives at the column it left from', () {
    List<MediaItem> movies(String prefix, int count) => [
      for (var i = 0; i < count; i++) _movie('$prefix$i', '$prefix $i'),
    ];

    List<MediaItem> shows(String prefix, int count) => [
      for (var i = 0; i < count; i++)
        MediaItem(
          id: '$prefix$i',
          backend: MediaBackend.plex,
          kind: MediaKind.show,
          title: '$prefix $i',
          year: 2024,
          serverId: 'server_1',
          serverName: 'Server',
        ),
    ];

    MediaHub hub(String id, String title, List<MediaItem> items, String type) => MediaHub(
      id: id,
      identifier: id,
      title: title,
      type: type,
      items: items,
      size: items.length,
      serverId: 'server_1',
      serverName: 'Server',
    );

    String? focusedTile() {
      final label = FocusManager.instance.primaryFocus?.debugLabel;
      const prefix = 'tvDiscoveryTile_';
      return label != null && label.startsWith(prefix) ? label.substring(prefix.length) : null;
    }

    Future<void> press(WidgetTester tester, LogicalKeyboardKey key, {int times = 1}) async {
      for (var i = 0; i < times; i++) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }
    }

    /// The whole contract, run against whichever landing the caller pumped.
    ///
    /// One body for both because the two landings are one screen with a
    /// different `railsOf` — a second copy of these assertions would be a
    /// second chance to prove only one of them.
    Future<void> assertColumnIsKept(WidgetTester tester) async {
      final rails = tester.stateList<TvDiscoveryRailState>(find.byType(TvDiscoveryRail)).toList();
      expect(rails, hasLength(2), reason: 'sanity: two stacked rails');
      final top = rails.first.widget.groups;
      final bottom = rails.last.widget.groups;

      // The lower rail is walked far to the right and left parked there: its
      // scroll offset is its memory, and memory has no vote in traversal.
      expect(rails.last.focusGroup(bottom.first.groupId), isTrue);
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.arrowRight, times: 7);
      expect(focusedTile(), bottom[7].groupId, reason: 'sanity: the lower rail is parked far right');

      expect(rails.first.focusGroup(top[2].groupId), isTrue);
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(focusedTile(), bottom[2].groupId);

      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(focusedTile(), top[2].groupId, reason: 'and the round trip ends where it started');
    }

    testWidgets('the Films landing', (tester) async {
      await pumpLanding(
        tester,
        hubs: [
          hub('recently-added-movies', 'Recently Added', movies('m', 10), 'movie'),
          hub('top-picks-movies', 'Top Picks', movies('p', 10), 'movie'),
        ],
      );
      await assertColumnIsKept(tester);
    });

    testWidgets('the Series landing, from the same owner', (tester) async {
      await pumpLanding(
        tester,
        title: t.unifiedCatalog.seriesTitle,
        railsOf: (landing) => landing.seriesRails,
        hubs: [
          hub('recently-added-shows', 'Recently Added', shows('s', 10), 'show'),
          hub('top-picks-shows', 'Top Picks', shows('q', 10), 'show'),
        ],
      );
      await assertColumnIsKept(tester);
    });

    testWidgets('UP out of the first rail still reaches the page header', (tester) async {
      // The edge the stack does not own: above the first rail is the catalog
      // action, and DEC-068 makes the two a pair.
      await pumpLanding(
        tester,
        hubs: [
          hub('recently-added-movies', 'Recently Added', movies('m', 10), 'movie'),
          hub('top-picks-movies', 'Top Picks', movies('p', 10), 'movie'),
        ],
      );

      final rails = tester.stateList<TvDiscoveryRailState>(find.byType(TvDiscoveryRail)).toList();
      expect(rails.first.focusGroup(rails.first.widget.groups[3].groupId), isTrue);
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.arrowUp);

      expect(FocusManager.instance.primaryFocus?.debugLabel, 'TvDiscoveryViewAll');
    });
  });

  testWidgets('the landing carries no filter or sort chrome', (tester) async {
    await pumpLanding(tester);

    expect(find.byType(TvCatalogHeaderBar), findsNothing);
  });

  testWidgets('a long locale moves the action out without overlapping or overflowing', (tester) async {
    await pumpLanding(tester, title: 'Films en series die je nog niet gezien hebt', allTitle: 'Alle films bekijken');

    final title = tester.getRect(find.text('Films en series die je nog niet gezien hebt'));
    final action = tester.getRect(find.byType(TvViewAllAction));
    expect(action.left, greaterThanOrEqualTo(title.right), reason: 'no overlap');
    expect(tester.takeException(), isNull, reason: 'and no overflow');
  });

  // ---------------------------------------------------------------------------
  // LAND6: een lege landing verbergt de catalogus niet
  // ---------------------------------------------------------------------------

  group('LAND6, an empty landing', () {
    testWidgets('still offers the route into the complete catalog', (tester) async {
      await pumpLanding(tester, hubs: const []);

      expect(find.text(t.unifiedCatalog.discovery.emptyTitle), findsOneWidget);
      // The rails are the only other way in, and there are none. Without this
      // action the complete catalog is unreachable from this screen even when
      // Bibliotheken shows a library with content in it, which is the case the
      // finding came off the simulator with.
      expect(find.text(t.unifiedCatalog.discovery.allMovies), findsOneWidget);
    });

    testWidgets('puts the remote on that action', (tester) async {
      await pumpLanding(tester, hubs: const []);
      await tester.pumpAndSettle();

      // A tvOS page with the focus and nothing focused on it is one the remote
      // can neither move within nor leave (CAT12, CAT14). The error branch
      // already had an autofocusing button; the empty branch had nothing.
      expect(FocusManager.instance.primaryFocus?.hasPrimaryFocus, isTrue);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        isNot(contains('ModalScope')),
        reason: 'the focus must be on the action, not on the page scope',
      );
    });

    testWidgets('opens it through the shell when one is listening', (tester) async {
      var opened = 0;
      await pumpLanding(tester, hubs: const [], onOpenAll: () => opened++);
      await tester.pumpAndSettle();

      // The action is a TvPanelButton (FocusableWrapper): Select, not a tap,
      // is how the remote activates it, same as every other tvOS control.
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();

      // SYS-1a's contract: the shell callback, not a bare Navigator.push that
      // would draw over the top navigation.
      expect(opened, 1);
    });
  });

  // ---------------------------------------------------------------------------
  // LAND7: de actieve rail komt op een vaste verticale positie
  // ---------------------------------------------------------------------------

  group('LAND7, the active rail', () {
    List<MediaItem> movies(String prefix, int count) => [
      for (var i = 0; i < count; i++) _movie('$prefix$i', '$prefix $i'),
    ];

    MediaHub hub(String id, String title, List<MediaItem> items) => MediaHub(
      id: id,
      identifier: id,
      title: title,
      type: 'movie',
      items: items,
      size: items.length,
      serverId: 'server_1',
      serverName: 'Server',
    );

    // Three rails to test, ten tiles deep each, so the page genuinely scrolls
    // (VER4): a fixture that cannot scroll proves nothing about a scroll
    // anchor. A fourth, untested rail follows them: without trailing content
    // the third rail *is* the last item in the list, and no scrollable has
    // room to carry the last item's heading past its own tail end. This
    // matches why Home's own DEC-095 test keeps a row after the one it
    // measures: it is a property of any finite list, not something a scroll
    // anchor can fix, so the fixture gives the assertion room to mean
    // something.
    List<MediaHub> threeRails() => [
      hub('rail-0', 'Rail Zero', movies('a', 10)),
      hub('rail-1', 'Rail One', movies('b', 10)),
      hub('rail-2', 'Rail Two', movies('c', 10)),
      hub('rail-3', 'Rail Three', movies('d', 10)),
    ];

    const railTitles = ['Rail Zero', 'Rail One', 'Rail Two'];
    String railTitle(int index) => railTitles[index];

    // By title, not by position: the page `ListView` keeps only the rails near
    // its own viewport built, so a rail further down the list is not at a
    // fixed index in `find.byType(TvDiscoveryRail)` once an earlier one has
    // scrolled out of the cache extent.
    Future<void> focusRail(WidgetTester tester, int index) async {
      final rails = tester.stateList<TvDiscoveryRailState>(find.byType(TvDiscoveryRail)).toList();
      final rail = rails.firstWhere((r) => r.widget.title == railTitle(index));
      expect(rail.focusGroup(rail.widget.groups.first.groupId), isTrue);
    }

    // The page's own ListView, not a rail's: a rail is a horizontal
    // `ListView.builder` and only the page scrolls vertically.
    final pageListFinder = find.byWidgetPredicate((w) => w is ListView && w.scrollDirection == Axis.vertical);

    double scrollOffset(WidgetTester tester) => tester.widget<ListView>(pageListFinder).controller!.offset;

    testWidgets('lands on the same anchor whichever rail takes the focus', (tester) async {
      await pumpLanding(tester, hubs: threeRails());
      final viewport = tester.getRect(pageListFinder);

      Future<double> headingTopAfterFocusing(int rail) async {
        await focusRail(tester, rail);
        await tester.pumpAndSettle();
        return tester.getRect(find.text(railTitle(rail))).top - viewport.top;
      }

      final first = await headingTopAfterFocusing(0);
      final second = await headingTopAfterFocusing(1);
      final third = await headingTopAfterFocusing(2);

      // One anchor, not three. Without it the third rail's heading sits far
      // below the first one's, which is the black band the finding describes.
      expect((second - first).abs(), lessThan(8));
      expect((third - first).abs(), lessThan(8));
    });

    testWidgets('horizontal movement does not move the page', (tester) async {
      await pumpLanding(tester, hubs: threeRails());
      await focusRail(tester, 1);
      await tester.pumpAndSettle();

      final before = scrollOffset(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();

      // LAND7's own acceptance: LEFT/RIGHT changes the card, never the page.
      expect(scrollOffset(tester), before);
    });
  });

  group('a row that goes hands the ring on', () {
    MediaHub hub(String id, List<String> titles) => MediaHub(
      id: id,
      identifier: id,
      title: id,
      type: 'movie',
      items: [for (final title in titles) _movie('$id-$title', title)],
      size: titles.length,
      serverId: 'server_1',
      serverName: 'Server',
    );
    final one = hub('one', ['Harbourlight', 'Quarry Road']);
    final two = hub('two', ['Blue Signal', 'Kite Street']);
    final three = hub('three', ['Arcade Midnight', 'Tidewater']);

    TvDiscoveryRailState rail(WidgetTester tester, String title) =>
        tester.stateList<TvDiscoveryRailState>(find.byType(TvDiscoveryRail)).firstWhere((r) => r.widget.title == title);
    FocusNode? focus() => FocusManager.instance.primaryFocus;
    void expectRingIn(WidgetTester tester, String title) =>
        expect(rail(tester, title).holdsFocus, isTrue, reason: '${focus()}');

    Future<Future<void> Function(List<MediaHub>)> boot(WidgetTester tester, List<MediaHub> hubs) async {
      final rig = await pumpLanding(tester, hubs: hubs);
      return (next) async {
        rig.aggregation.hubsResult = () => next;
        await rig.discover.load();
        for (var i = 0; i < 80; i++) {
          await Future<void>.value();
        }
        await tester.pumpAndSettle();
      };
    }

    // With the remote: a row further down is only built once the page gets there.
    Future<void> stand(WidgetTester tester, String title) async {
      expect(rail(tester, 'one').focusColumn(0), isTrue);
      await tester.pumpAndSettle();
      for (
        var i = 0;
        i < 2 && focus()!.context!.findAncestorStateOfType<TvDiscoveryRailState>()!.widget.title != title;
        i++
      ) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
      }
      expectRingIn(tester, title);
    }

    for (final (gone, next) in [('one', 'two'), ('two', 'three'), ('three', 'two')]) {
      testWidgets('row $gone leaves: the ring goes to $next', (tester) async {
        final show = await boot(tester, [one, two, three]);
        await stand(tester, gone);
        await show([
          for (final hub in [one, two, three])
            if (hub.id != gone) hub,
        ]);
        expect(find.text(gone), findsNothing);
        expectRingIn(tester, next);
      });
    }

    testWidgets('the last row leaves: the ring goes to the button of the empty page', (tester) async {
      final show = await boot(tester, [one]);
      await stand(tester, 'one');
      await show(const []);
      expect(find.byType(TvDiscoveryRail), findsNothing);
      expect(focus()?.debugLabel, 'TvDiscoveryLandingMessageAction');
    });

    testWidgets('a row nobody stands on leaves: the header keeps the focus', (tester) async {
      final show = await boot(tester, [one, two, three]);
      await stand(tester, 'two');
      for (var i = 0; i < 2; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
      }
      expect(focus()?.debugLabel, 'TvDiscoveryViewAll');
      await show([one, three]);
      expect(focus()?.debugLabel, 'TvDiscoveryViewAll');
    });

    for (final focusable in [true, false]) {
      for (final frames in [0, 40]) {
        testWidgets('a page over it (focusable $focusable, $frames frames) keeps the focus', (tester) async {
          final show = await boot(tester, [one, two, three]);
          await stand(tester, 'one');
          final landing = tester.element(find.byType(TvDiscoveryLandingScreen));
          final scope = FocusScope.of(landing);
          unawaited(
            Navigator.of(landing).push(
              MaterialPageRoute<void>(
                builder: (_) => Focus(autofocus: focusable, canRequestFocus: focusable, child: const Text('page')),
              ),
            ),
          );
          for (var i = 0; i < frames; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          await show([two, three]);
          expect(focus()!.ancestors.contains(scope), isFalse, reason: '${focus()}');
          expect(focus() is FocusScopeNode, !focusable);
        });
      }
    }

    testWidgets('the menu keeps the focus while its row leaves, and hands it on when it closes', (tester) async {
      addTearDown(SelectKeyUpSuppressor.clearSuppression);
      final show = await boot(tester, [one, two, three]);
      await stand(tester, 'one');
      final rails = rail(tester, 'one');
      rails.widget.onContextMenu!(rails.widget.groups.first);
      await tester.pumpAndSettle();
      final info = Focus.maybeOf(tester.element(find.text(t.tvContextMenu.moreInfo)), scopeOk: true)!..requestFocus();
      await tester.pumpAndSettle();
      await show([two, three]);
      expect(focus(), info);
      Navigator.of(tester.element(find.text(t.tvContextMenu.moreInfo))).pop();
      await tester.pumpAndSettle();
      expectRingIn(tester, 'two');
    });
  });
}

/// Mounts the landing with two movie rails, settled — the shape the DEC-068
/// header tests need and the existing restoration test builds inline.
Future<({DiscoverProvider discover, TvDiscoveryLandingProvider landing, _FakeAggregationService aggregation})>
pumpLanding(
  WidgetTester tester, {
  String? title,
  String? allTitle,
  List<MediaItem> onDeck = const [],
  List<MediaHub>? hubs,

  /// Which half of the projection the screen reads. The Films and Series
  /// landings are one implementation with this callback swapped, so a contract
  /// that has to hold on both is proved by pumping both.
  List<UnifiedMediaHub> Function(TvDiscoveryLandingProvider)? railsOf,

  /// SYS-1a's shell hook. Null (the default) exercises the standalone fallback
  /// a golden or a plain mount uses; LAND6 needs the shell path itself.
  VoidCallback? onOpenAll,
  bool inShell = false,
}) async {
  resetSharedPreferencesForTest();
  SettingsService.resetForTesting();
  await SettingsService.getInstance();

  final manager = MultiServerManager()..debugRegisterClientForTesting(_FakeClient());
  final aggregation = _FakeAggregationService(manager);
  final multiServer = MultiServerProvider(manager, aggregation);
  final hiddenLibraries = HiddenLibrariesProvider();
  final libraries = LibrariesProvider();
  final discover = DiscoverProvider(multiServer, hiddenLibraries, libraries, isProfileBinding: () => false);
  addTearDown(discover.dispose);
  addTearDown(libraries.dispose);
  addTearDown(hiddenLibraries.dispose);
  addTearDown(multiServer.dispose);

  aggregation.onDeckResult = () => onDeck;
  aggregation.hubsResult = () =>
      hubs ??
      [
        MediaHub(
          id: 'recently-added-movies',
          identifier: 'recently-added-movies',
          title: 'Recently Added',
          type: 'movie',
          items: [_movie('m1', 'Harbourlight'), _movie('m2', 'Quarry Road'), _movie('m3', 'Blue Signal')],
          size: 3,
          serverId: 'server_1',
          serverName: 'Server',
        ),
        MediaHub(
          id: 'top-picks-movies',
          identifier: 'top-picks-movies',
          title: 'Top Picks',
          type: 'movie',
          items: [_movie('m4', 'Arcade Midnight')],
          size: 1,
          serverId: 'server_1',
          serverName: 'Server',
        ),
      ];
  await discover.load();

  final landing = TvDiscoveryLandingProvider(discover: discover, multiServer: multiServer);
  addTearDown(landing.dispose);
  for (var i = 0; i < 50 && landing.isProjecting; i++) {
    await Future<void>.value();
  }

  setGoldenSurfaceSize(tester);
  final screen = TvDiscoveryLandingScreen(
    title: title ?? t.unifiedCatalog.moviesTitle,
    allTitle: allTitle ?? t.unifiedCatalog.discovery.allMovies,
    viewAllSemanticLabel: t.unifiedCatalog.discovery.semantics.viewAllMovies,
    automationSurface: 'movies',
    railsOf: railsOf ?? (landing) => landing.movieRails,
    buildAllScreen: () => const Scaffold(body: Center(child: Text('All Movies'))),
    onOpenAll: onOpenAll,
  );
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<MultiServerProvider>.value(value: multiServer),
        ChangeNotifierProvider<DiscoverProvider>.value(value: discover),
        ChangeNotifierProvider<TvDiscoveryLandingProvider>.value(value: landing),
      ],
      child: TranslationProvider(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: monoTheme(dark: true),
          home: InputModeTracker(
            child: Scaffold(body: inShell ? TvShellSurface(child: screen) : screen),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  // The handle a test needs to change what the provider projects *after* the
  // screen is mounted, which is the only way to reproduce a rail order that
  // differs from the order the rails were first built in.
  return (discover: discover, landing: landing, aggregation: aggregation);
}
