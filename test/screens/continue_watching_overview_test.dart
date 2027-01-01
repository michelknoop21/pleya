/// The full Verder kijken overview (DEC-144 fase 2, mockups 38 D / 23 / 40):
/// the same projected list, sectioned the same way, on iPhone, desktop and TV.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/focus/dpad_navigator.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_hub.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/navigation/main_screen_scope.dart';
import 'package:pleya/navigation/tv/tv_content_route_registry.dart';
import 'package:pleya/navigation/tv/tv_navigation_coordinator.dart';
import 'package:pleya/profiles/active_profile_provider.dart';
import 'package:pleya/providers/continue_watching_hidden_provider.dart';
import 'package:pleya/providers/discover_provider.dart';
import 'package:pleya/providers/download_provider.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/providers/home_layout_provider.dart';
import 'package:pleya/providers/libraries_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/tv_home_projection_provider.dart';
import 'package:pleya/providers/watch_state_store.dart';
import 'package:pleya/screens/home/mobile_continue_watching_screen.dart';
import 'package:pleya/screens/hub_detail_screen.dart';
import 'package:pleya/screens/media_detail_screen.dart';
import 'package:pleya/screens/tv/tv_continue_watching_screen.dart';
import 'package:pleya/screens/video_player_screen.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/offline_watch_sync_service.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/external_ids.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/utils/video_player_navigation.dart';
import 'package:pleya/utils/watch_state_notifier.dart';
import 'package:pleya/widgets/media_markers.dart';
import 'package:pleya/widgets/tv/tv_catalog_card.dart';
import 'package:pleya/widgets/tv/tv_continue_watching_card.dart';
import 'package:pleya/widgets/tv/tv_view_all_action.dart';
import 'package:provider/provider.dart';

import '../test_helpers/prefs.dart';

const _minute = 60 * 1000;
final _now = DateTime.now();
int _secondsAgo(Duration d) => _now.subtract(d).millisecondsSinceEpoch ~/ 1000;

MediaItem _episode(
  String id, {
  required String show,
  int? viewOffsetMs,
  int? lastViewedAt,
  int? addedAt,
  ContinueWatchingKind? kind,
}) => MediaItem(
  id: id,
  backend: MediaBackend.plex,
  kind: MediaKind.episode,
  title: 'Episode $id',
  grandparentTitle: show,
  grandparentId: '$show-id',
  parentId: '$show-s1',
  parentIndex: 1,
  index: 2,
  durationMs: 48 * _minute,
  viewOffsetMs: viewOffsetMs,
  lastViewedAt: lastViewedAt,
  addedAt: addedAt,
  continueWatchingKind: kind,
  serverId: 'server_1',
  serverName: 'server_1',
);

MediaItem _movie(String id, {required String title, int? viewOffsetMs, int? lastViewedAt}) => MediaItem(
  id: id,
  backend: MediaBackend.plex,
  kind: MediaKind.movie,
  title: title,
  durationMs: 120 * _minute,
  viewOffsetMs: viewOffsetMs,
  lastViewedAt: lastViewedAt,
  continueWatchingKind: ContinueWatchingKind.resume,
  serverId: 'server_1',
  serverName: 'server_1',
);

/// Four items, one per section. The next episode is a *new* episode of a
/// long-silent series (added three days ago, long after the last watch), so it
/// is not filed under Eerder begonnen; an ordinary next episode of such a
/// series is, and the sections test covers that.
final List<MediaItem> _onDeck = [
  _episode(
    'e-resume',
    show: 'The Bear',
    viewOffsetMs: 30 * _minute,
    lastViewedAt: _secondsAgo(const Duration(days: 2)),
    kind: ContinueWatchingKind.resume,
  ),
  _movie(
    'f-resume',
    title: 'Oppenheimer',
    viewOffsetMs: 30 * _minute,
    lastViewedAt: _secondsAgo(const Duration(days: 1)),
  ),
  _episode(
    'e-next',
    show: 'Andor',
    lastViewedAt: _secondsAgo(const Duration(days: 400)),
    addedAt: _secondsAgo(const Duration(days: 3)),
    kind: ContinueWatchingKind.nextUp,
  ),
  _movie(
    'f-old',
    title: 'Interstellar',
    viewOffsetMs: 20 * _minute,
    lastViewedAt: _secondsAgo(const Duration(days: 300)),
  ),
];

class _FakeAggregationService extends DataAggregationService {
  _FakeAggregationService(super.serverManager);

  List<MediaItem> onDeck = _onDeck;

  @override
  Future<OnDeckAggregationResult> getLatestMoviesFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    Set<String>? serverIds,
  }) async => (items: const <MediaItem>[], succeededServerIds: serverIds ?? const {'server_1'});

  @override
  Future<OnDeckAggregationResult> getOnDeckFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    Set<String>? serverIds,
  }) async => (items: onDeck, succeededServerIds: serverIds ?? const {'server_1'});

  @override
  Future<OnDeckAggregationResult> getLatestShowsFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    Set<String>? serverIds,
  }) async => (items: const <MediaItem>[], succeededServerIds: serverIds ?? const {'server_1'});

  @override
  Future<HubAggregationResult> getHubsFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    bool useGlobalHubs = true,
    bool includePlaybackHubs = true,
    Set<String>? serverIds,
  }) async => (hubs: const <MediaHub>[], succeededServerIds: serverIds ?? const {'server_1'});
}

class _FakeClient implements MediaServerClient {
  @override
  final ServerId serverId = ServerId('server_1');

  @override
  String? get serverName => 'Server';

  @override
  MediaBackend get backend => MediaBackend.plex;

  @override
  ServerCapabilities get capabilities => ServerCapabilities.plex;

  @override
  Future<ExternalIds> fetchExternalIds(String itemId) async => const ExternalIds();

  @override
  Future<MediaItem?> fetchItem(String id) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// No active profile: activation then skips the cross-server source fan-out.
class _NoActiveProfile extends ChangeNotifier implements ActiveProfileProvider {
  @override
  String? get activeId => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoDownloads extends ChangeNotifier implements DownloadProvider {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoOfflineSync extends ChangeNotifier implements OfflineWatchSyncService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Records every player route and drops it again, because a mounted one starts
/// mpv; with a stand-in for the player it stays.
class _PlayerSpy extends NavigatorObserver {
  final pushed = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route.settings.name != kVideoPlayerRouteName) return;
    pushed.add(route);
    if (debugVideoPlayerStandIn == null) scheduleMicrotask(() => route.navigator?.removeRoute(route));
  }
}

bool Function(Widget) _isCardOf(String itemId) =>
    (widget) => widget is TvContinueWatchingCard && widget.group.representativeSource.item.id == itemId;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MultiServerManager manager;
  late MultiServerProvider multiServer;
  late HiddenLibrariesProvider hiddenLibraries;
  late LibrariesProvider libraries;
  late DiscoverProvider discover;
  late HomeLayoutProvider homeLayout;
  late TvHomeProjectionProvider homeProjection;
  late ContinueWatchingHiddenProvider hidden;

  setUp(() async {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    await SettingsService.getInstance();
    manager = MultiServerManager()..debugRegisterClientForTesting(_FakeClient());
    multiServer = MultiServerProvider(manager, _FakeAggregationService(manager));
    hiddenLibraries = HiddenLibrariesProvider();
    await hiddenLibraries.ensureInitialized();
    libraries = LibrariesProvider();
    hidden = ContinueWatchingHiddenProvider();
    await hidden.ensureInitialized();
    discover = DiscoverProvider(
      multiServer,
      hiddenLibraries,
      libraries,
      isProfileBinding: () => false,
      hiddenContinueWatching: hidden,
    );
    homeLayout = HomeLayoutProvider();
    homeProjection = TvHomeProjectionProvider(
      discover: discover,
      multiServer: multiServer,
      continueWatchingTitle: 'Continue Watching',
      latestMoviesTitle: 'Recently Released',
    );
  });

  tearDown(() {
    homeProjection.dispose();
    homeLayout.dispose();
    discover.dispose();
    hidden.dispose();
    libraries.dispose();
    hiddenLibraries.dispose();
    multiServer.dispose();
  });

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    Size size = const Size(393, 852),
    ActiveProfileProvider? profile,
    List<NavigatorObserver> observers = const [],
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => WatchStateStore()),
          ChangeNotifierProvider<MultiServerProvider>.value(value: multiServer),
          ChangeNotifierProvider<DiscoverProvider>.value(value: discover),
          ChangeNotifierProvider<HomeLayoutProvider>.value(value: homeLayout),
          ChangeNotifierProvider<TvHomeProjectionProvider>.value(value: homeProjection),
          ChangeNotifierProvider<ContinueWatchingHiddenProvider>.value(value: hidden),
          if (profile != null) ChangeNotifierProvider<ActiveProfileProvider>.value(value: profile),
          ChangeNotifierProvider<DownloadProvider>(create: (_) => _NoDownloads()),
          ChangeNotifierProvider<OfflineWatchSyncService>(create: (_) => _NoOfflineSync()),
        ],
        child: MaterialApp(theme: monoTheme(dark: true), navigatorObservers: observers, home: screen),
      ),
    );
    await tester.pump();
    await tester.runAsync(discover.load);
    await tester.pump();
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(tester.takeException(), isNull);
  }

  test('the provider holds the whole list and counts it', () async {
    await discover.load();
    expect(discover.continueWatchingCount, 4);
    expect(discover.allContinueWatching.map((i) => i.id), ['e-resume', 'f-resume', 'e-next', 'f-old']);
    expect(discover.onDeck, hasLength(4), reason: 'four fits the row');
  });

  testWidgets('iPhone: the menu follows a mark even when the episode stays on deck', (tester) async {
    await pump(tester, const MobileContinueWatchingScreen());
    WatchStateNotifier().notifyWatched(item: _onDeck.first);
    await tester.pumpAndSettle();
    expect(find.textContaining('18 min left'), findsNothing);
    await tester.longPress(find.text('The Bear'));
    await tester.pumpAndSettle();
    expect(find.text(t.mediaMenu.markAsUnwatched), findsOneWidget);
  });

  testWidgets('TV: a retained episode follows both marks without losing its focus node', (tester) async {
    await pump(tester, const Scaffold(body: TvContinueWatchingScreen()), size: const Size(1038, 584));
    TvContinueWatchingCard card() => tester
        .widgetList<TvContinueWatchingCard>(find.byType(TvContinueWatchingCard))
        .singleWhere((card) => card.group.representativeSource.item.id == 'e-resume');
    final node = card().focusNode;
    for (final watched in [true, false]) {
      WatchStateNotifier().notifyWatched(item: _onDeck.first, isNowWatched: watched);
      await tester.pumpAndSettle();
      expect(card().group.watchState.isWatched, watched);
      expect(card().focusNode, same(node));
    }
  });

  testWidgets('iPhone: four sections, each item once, Eerder begonnen for the old film only', (tester) async {
    await pump(tester, const MobileContinueWatchingScreen());
    for (final label in ['RESUME SERIES', 'RESUME FILMS', 'NEXT EPISODES', 'STARTED EARLIER']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('The Bear'), findsOneWidget);
    expect(find.text('Oppenheimer'), findsOneWidget);
    expect(find.text('Andor'), findsOneWidget, reason: 'a next episode of a silent series is not old');
    expect(find.text('Interstellar'), findsOneWidget);
    expect(find.textContaining('18 min left · 2 days ago'), findsOneWidget);
    expect(find.textContaining('New episode'), findsOneWidget);
    expect(find.text('4'), findsOneWidget, reason: 'the count beside the title');
  });

  testWidgets('iPhone: the progress bar is a thin line on the still, not a block over it', (tester) async {
    await pump(tester, const MobileContinueWatchingScreen());
    final lines = find.byType(ResumeLine);
    expect(lines, findsWidgets);
    for (final line in lines.evaluate()) {
      expect(tester.getSize(find.byWidget(line.widget)).height, 3);
    }
  });

  testWidgets('desktop: the hub detail groups Verder kijken into the same sections', (tester) async {
    await pump(
      tester,
      HubDetailScreen(
        hub: MediaHub(
          id: 'cw',
          identifier: '_continue_watching_',
          title: 'Continue Watching · 4',
          type: 'mixed',
          items: _onDeck,
          size: 4,
        ),
        isInContinueWatching: true,
      ),
      // Tall enough that the fourth band is built: off TV the poster spacing is
      // a fixed 12pt (F-D2), so the sections no longer shrink with the window
      // height and a shorter window leaves the last band beyond the lazily
      // built extent.
      size: const Size(1200, 1000),
    );
    for (final label in ['Resume series', 'Resume films', 'Next episodes', 'Started earlier']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('S1 E2 · 18 min left'), findsOneWidget);
    expect(find.text('S1 E2 · New episode'), findsOneWidget);
  });

  testWidgets('TV: stacked bands with their counts, and DOWN steps to the next band', (tester) async {
    // Under the shell a content route sits on the shell's Material; the
    // harness stands in for it.
    await pump(tester, const Scaffold(body: TvContinueWatchingScreen()), size: const Size(1038, 584));
    for (final label in ['Resume series', 'Resume films', 'Next episodes', 'Started earlier']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.byType(TvContinueWatchingCard), findsNWidgets(4));
    // Mockup 38 D: the picture of the thing you resume, 16:9, never a still
    // cropped into a 2:3 poster slot.
    for (final card in tester.widgetList<TvCatalogCard>(find.byType(TvCatalogCard))) {
      expect(card.aspectRatio, closeTo(16 / 9, 0.001));
      expect(card.overlay, isNotNull, reason: 'title and status sit on the picture');
    }
    await expectLater(
      find.byType(TvContinueWatchingScreen),
      matchesGoldenFile('../goldens/tv_continue_watching_overview.png'),
    );

    final first = tester.widget<TvContinueWatchingCard>(find.byType(TvContinueWatchingCard).first);
    first.focusNode!.requestFocus();
    await tester.pump();
    expect(first.focusNode!.hasFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final second = tester.widget<TvContinueWatchingCard>(find.byType(TvContinueWatchingCard).at(1));
    expect(second.focusNode!.hasFocus, isTrue, reason: 'DOWN off Series hervatten lands on Films hervatten');
  });

  testWidgets('TV: Back finds a card that went into another one, and the nearest band when it is gone', (tester) async {
    await pump(tester, const Scaffold(body: TvContinueWatchingScreen()), size: const Size(1038, 584));
    final aggregation = multiServer.aggregationService as _FakeAggregationService;
    String idOf(String itemId) =>
        homeProjection.continueWatchingAll!.groups.firstWhere((g) => g.representativeSource.item.id == itemId).groupId;
    final folded = idOf('f-resume');
    final gone = idOf('f-old');

    aggregation.continueWatchingCardIds.assign([
      ['server_1:e-next', 'server_1:f-resume'],
    ]);
    aggregation.onDeck = [
      for (final item in _onDeck)
        if (!item.id.startsWith('f-')) item,
    ];
    await tester.runAsync(discover.refreshContinueWatching);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    final screen = tester.state<TvContinueWatchingScreenState>(find.byType(TvContinueWatchingScreen));
    FocusNode node(int index) =>
        tester.widget<TvContinueWatchingCard>(find.byType(TvContinueWatchingCard).at(index)).focusNode!;
    expect(find.byType(TvContinueWatchingCard), findsNWidgets(2));
    expect(screen.restoreTvFocus(TvFocusRestoreTarget(itemId: folded)), isTrue);
    await tester.pumpAndSettle();
    expect(node(1).hasFocus, isTrue, reason: 'the card it went into, in its own band');
    expect(screen.restoreTvFocus(TvFocusRestoreTarget(itemId: gone)), isTrue);
    await tester.pumpAndSettle();
    expect(node(1).hasFocus, isTrue, reason: 'Eerder begonnen is gone, the band above it is the nearest');
  });

  for (final appleTv in [true, false]) {
    testWidgets(
      '${appleTv ? 'Apple TV' : 'Android TV'}: More info opens the title, a short Select on a film starts playing',
      (tester) async {
        TvDetectionService.debugSetAppleTVOverride(appleTv);
        TvDetectionService.debugSetTVOverride(true);
        addTearDown(() {
          TvDetectionService.debugSetAppleTVOverride(null);
          TvDetectionService.debugSetTVOverride(null);
        });
        final players = _PlayerSpy();
        final opened = <TvNestedRoute>[];
        Future<Object?> capture(TvNestedRoute route) async {
          opened.add(route);
          return null;
        }

        tvContentRouteRegistry.attach(capture);
        addTearDown(() => tvContentRouteRegistry.detach(capture));
        addTearDown(SelectKeyUpSuppressor.clearSuppression);
        final profile = _NoActiveProfile();
        addTearDown(profile.dispose);
        await pump(
          tester,
          const Scaffold(body: TvContinueWatchingScreen()),
          size: const Size(1038, 584),
          profile: profile,
          observers: [players],
        );
        MediaDetailScreen detail() =>
            opened.single.builder(tester.element(find.byType(TvContinueWatchingScreen))) as MediaDetailScreen;
        Future<void> focusCard(int index) async {
          tester
              .widget<TvContinueWatchingCard>(find.byType(TvContinueWatchingCard).at(index))
              .focusNode!
              .requestFocus();
          await tester.pump();
          SelectKeyUpSuppressor.clearSuppression();
        }

        Future<void> select() async {
          await tester.sendKeyEvent(LogicalKeyboardKey.select);
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          // Bounded: a player opened by mistake never settles.
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }
        }

        Future<void> openMoreInfo() async {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
          await tester.pump(const Duration(milliseconds: 600));
          await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
          await tester.pumpAndSettle();
          expect(opened, isEmpty, reason: 'the long press only opens the menu');
          Focus.maybeOf(tester.element(find.text(t.tvContextMenu.moreInfo)), scopeOk: true)!.requestFocus();
          await tester.pump();
          SelectKeyUpSuppressor.clearSuppression();
          await select();
        }

        // Films hervatten: Oppenheimer plays at its saved position (DEC-232).
        await focusCard(1);
        await select();
        expect(opened, isEmpty, reason: 'the player, not a page');
        final played =
            (players.pushed.single as PageRoute<dynamic>).buildPage(
                  tester.element(find.byType(TvContinueWatchingScreen)),
                  kAlwaysCompleteAnimation,
                  kAlwaysDismissedAnimation,
                )
                as VideoPlayerScreen;
        expect(played.metadata.id, 'f-resume');
        expect(played.metadata.viewOffsetMs, 30 * _minute);

        // Held, its page is still there.
        await focusCard(1);
        await openMoreInfo();
        expect(detail().metadata.id, 'f-resume');
        opened.clear();

        // Series hervatten: The Bear, held for the menu.
        await focusCard(0);
        await openMoreInfo();
        expect(detail().metadata.id, 'The Bear-id');
        expect(detail().initialEpisodeId, 'e-resume');
        expect(opened.single.restoreTarget?.containerId, tvContinueWatchingSurface);
      },
    );
  }

  group('TV: a title watched to the end or hidden leaves the ring somewhere (CW-FOCUS2)', () {
    var toNavigation = 0;
    final filmTwo = _movie(
      'f-two',
      title: 'Dune',
      viewOffsetMs: 40 * _minute,
      lastViewedAt: _secondsAgo(const Duration(days: 3)),
    );

    Future<void> frames(WidgetTester tester) async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    /// The overview with [items], the remote on the card of [on].
    Future<void> open(WidgetTester tester, List<MediaItem> items, String on, {bool appleTv = true}) async {
      TvDetectionService.debugSetAppleTVOverride(appleTv);
      TvDetectionService.debugSetTVOverride(true);
      addTearDown(() {
        TvDetectionService.debugSetAppleTVOverride(null);
        TvDetectionService.debugSetTVOverride(null);
      });
      addTearDown(SelectKeyUpSuppressor.clearSuppression);
      debugVideoPlayerStandIn = (_) => const Scaffold(body: Focus(autofocus: true, child: Text('PLAYER')));
      addTearDown(() => debugVideoPlayerStandIn = null);
      final profile = _NoActiveProfile();
      addTearDown(profile.dispose);
      toNavigation = 0;
      (multiServer.aggregationService as _FakeAggregationService).onDeck = items;
      await pump(
        tester,
        MainScreenFocusScope(
          focusSidebar: () => toNavigation++,
          focusContent: () {},
          isSidebarFocused: false,
          sideNavigationWidth: 0,
          child: const Scaffold(body: TvContinueWatchingScreen()),
        ),
        size: const Size(1038, 584),
        profile: profile,
      );
      // Over every card above it, as the remote walks: the scope then remembers
      // cards that must not get the ring back.
      for (final card in tester.widgetList<TvContinueWatchingCard>(find.byType(TvContinueWatchingCard)).toList()) {
        card.focusNode!.requestFocus();
        await tester.pump();
        if (_isCardOf(on)(card)) break;
      }
      SelectKeyUpSuppressor.clearSuppression();
    }

    Future<void> leaves(WidgetTester tester, String id) async {
      final aggregation = multiServer.aggregationService as _FakeAggregationService;
      aggregation.onDeck = [
        for (final item in aggregation.onDeck)
          if (item.id != id) item,
      ];
      await tester.runAsync(discover.load);
      await frames(tester);
    }

    String? onCard(WidgetTester tester) => tester
        .widgetList<TvContinueWatchingCard>(find.byType(TvContinueWatchingCard))
        .where((card) => card.focusNode!.hasPrimaryFocus)
        .firstOrNull
        ?.group
        .representativeSource
        .item
        .id;

    for (final (name, items, watched, next, appleTv) in [
      ('a film: the next card of its band', [_onDeck[0], _onDeck[1], filmTwo], 'f-resume', 'f-two', true),
      ('the last film of a band: the one before it', [_onDeck[0], _onDeck[1], filmTwo], 'f-two', 'f-resume', true),
      ('the only film of its band: the band below', _onDeck, 'f-resume', 'e-next', true),
      ('a film in the last band: the band above', _onDeck, 'f-old', 'e-next', true),
      ('the only episode of its band: the band below', _onDeck, 'e-resume', 'f-resume', true),
      ('the only episode of its band on Android TV', _onDeck, 'e-resume', 'f-resume', false),
    ]) {
      testWidgets('back from the player after $name', (tester) async {
        await open(tester, items, watched, appleTv: appleTv);
        expect(onCard(tester), watched);
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await frames(tester);
        expect(find.text('PLAYER'), findsOneWidget);
        await leaves(tester, watched);
        tester.state<NavigatorState>(find.byType(Navigator).first).pop(true);
        await frames(tester);
        expect(onCard(tester), next);
      });
    }

    // Watching files a title under another band. Each old band keeps a card, so
    // the ring has a wrong place to go to.
    final newEpisode = _episode(
      'e-next-two',
      show: 'Severance',
      addedAt: _secondsAgo(const Duration(days: 2)),
      lastViewedAt: _secondsAgo(const Duration(days: 390)),
      kind: ContinueWatchingKind.nextUp,
    );
    final oldFilm = _movie(
      'f-old-two',
      title: 'Heat',
      viewOffsetMs: 20 * _minute,
      lastViewedAt: _secondsAgo(const Duration(days: 310)),
    );
    for (final (name, watched) in [('a film from Eerder begonnen', _onDeck[3]), ('a next episode', _onDeck[2])]) {
      for (final whilePlaying in [true, false]) {
        testWidgets('$name goes to another band ${whilePlaying ? 'during' : 'after'} playback: '
            'the ring follows the title', (tester) async {
          await open(tester, [..._onDeck, newEpisode, oldFilm], watched.id);
          final before = tester.getTopLeft(find.byWidgetPredicate(_isCardOf(watched.id))).dy;
          Future<void> moves() async {
            final aggregation = multiServer.aggregationService as _FakeAggregationService;
            aggregation.onDeck = [
              for (final item in aggregation.onDeck)
                if (item.id == watched.id)
                  item.copyWith(
                    viewOffsetMs: 25 * _minute,
                    lastViewedAt: _secondsAgo(Duration.zero),
                    continueWatchingKind: ContinueWatchingKind.resume,
                  )
                else
                  item,
            ];
            await tester.runAsync(discover.load);
            await frames(tester);
          }

          await tester.sendKeyEvent(LogicalKeyboardKey.select);
          await frames(tester);
          expect(find.text('PLAYER'), findsOneWidget);
          if (whilePlaying) await moves();
          tester.state<NavigatorState>(find.byType(Navigator).first).pop(true);
          await frames(tester);
          if (!whilePlaying) await moves();

          expect(onCard(tester), watched.id);
          final card = tester.getRect(find.byWidgetPredicate(_isCardOf(watched.id)));
          expect(card.top, lessThan(before), reason: 'sanity: it is in a band higher up');
          expect(card.top, greaterThanOrEqualTo(0));
          expect(card.bottom, lessThanOrEqualTo(584), reason: 'and on screen');
        });
      }
    }

    testWidgets('a film that stays keeps the ring on its own card', (tester) async {
      await open(tester, [_onDeck[1], filmTwo], 'f-two');
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await frames(tester);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop(true);
      await frames(tester);
      expect(onCard(tester), 'f-two');
    });

    testWidgets('the band goes from under the remote after the player is closed', (tester) async {
      await open(tester, _onDeck, 'f-resume');
      await leaves(tester, 'f-resume');
      expect(onCard(tester), 'e-next');
    });

    testWidgets('the last card goes: Hidden items when there are any', (tester) async {
      await tester.runAsync(() => hidden.hide(_onDeck.last));
      await open(tester, [_onDeck[1], _onDeck.last], 'f-resume');
      await leaves(tester, 'f-resume');
      expect(tester.widget<TvViewAllAction>(find.byType(TvViewAllAction)).focusNode!.hasPrimaryFocus, isTrue);
      expect(toNavigation, 0);
    });

    testWidgets('the last card goes and the page is empty: the navigation', (tester) async {
      await open(tester, [_onDeck[1]], 'f-resume');
      await leaves(tester, 'f-resume');
      expect(find.byType(TvContinueWatchingCard), findsNothing);
      expect(toNavigation, 1);
    });

    testWidgets('hiding the only card of a band from its menu', (tester) async {
      await open(tester, _onDeck, 'f-resume');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
      await frames(tester);
      expect(find.text(t.tvContextMenu.moreInfo), findsOneWidget);
      await tester.runAsync(() => hidden.hide(_onDeck[1]));
      await frames(tester);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await frames(tester);
      expect(find.text(t.tvContextMenu.moreInfo), findsNothing);
      expect(onCard(tester), 'e-next');
    });
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('iPhone: a hidden title leaves its section, is counted under Hidden items, and comes back', (
    tester,
  ) async {
    await pump(tester, const MobileContinueWatchingScreen());
    expect(find.textContaining('Hidden items'), findsNothing, reason: 'no entry while nothing is hidden');

    await tester.runAsync(() => hidden.hide(_onDeck.last));
    await settle(tester);
    expect(find.text('Interstellar'), findsNothing);
    expect(find.text('STARTED EARLIER'), findsNothing, reason: 'an empty section disappears');
    expect(find.text('Hidden items · 1'), findsOneWidget);

    await tester.runAsync(() => hidden.restore(_onDeck.last.globalKey));
    await settle(tester);
    expect(find.text('Interstellar'), findsOneWidget);
    expect(find.textContaining('Hidden items'), findsNothing);
  });

  testWidgets('desktop: the sectioned detail carries the same Hidden items entry', (tester) async {
    await tester.runAsync(() => hidden.hide(_onDeck.last));
    await pump(
      tester,
      HubDetailScreen(
        hub: MediaHub(
          id: 'cw',
          identifier: '_continue_watching_',
          title: 'Continue Watching',
          type: 'mixed',
          items: _onDeck.take(3).toList(),
          size: 3,
        ),
        isInContinueWatching: true,
      ),
      size: const Size(1200, 1000),
    );
    expect(find.text('Hidden items · 1'), findsOneWidget);
  });

  testWidgets('TV: DOWN off the last band lands on Hidden items', (tester) async {
    await tester.runAsync(() => hidden.hide(_onDeck.last));
    await pump(tester, const Scaffold(body: TvContinueWatchingScreen()), size: const Size(1038, 584));
    expect(find.byType(TvContinueWatchingCard), findsNWidgets(3));
    expect(find.text('Hidden items · 1'), findsOneWidget);

    final last = tester.widget<TvContinueWatchingCard>(find.byType(TvContinueWatchingCard).last);
    last.focusNode!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final action = tester.widget<TvViewAllAction>(find.byType(TvViewAllAction));
    expect(action.focusNode!.hasFocus, isTrue);
  });
}
