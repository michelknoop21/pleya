/// Fase 8: the production TV Home, over real providers.
///
/// Where `tv_hero_billboard_carousel_test.dart` proves the carousel's own
/// contract in isolation, this file proves the things that only exist once the
/// hero and the feed are mounted together and fed by
/// `TvHomeProjectionProvider`:
///
/// * **Row focus does not change the hero.** The regression guard for the
///   behaviour this phase exists to remove (hoofdstuk 7.3, 31.9; deferred here
///   by DEC-066 punt 3 and DEC-067 punt 3). It is a behavioural assertion, not
///   a grep: walk a content row with the remote and read the billboard back.
/// * **The two deferred fase-6 Home-row requirements**
///   (`docs/tvos-unified-fase6-home-rows-deviation.md`): no duplicate logical
///   title inside one Home row, and activation through the fase-4 coördinator
///   rather than `navigateToMediaItem`.
/// * Continue Watching keeps exact-episode identity; a row whose sources did
///   not all answer says so; the feed's lifecycle flag reaches the carousel.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/exceptions/media_server_exceptions.dart';
import 'package:pleya/providers/home_extra_rows_provider.dart';
import 'package:pleya/models/livetv_program.dart';
import 'package:pleya/models/livetv_hub_result.dart';
import 'package:pleya/models/livetv_channel.dart';
import 'package:pleya/focus/dpad_navigator.dart';
import 'package:pleya/focus/focus_theme.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_hub.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_library.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/media/unified/unified_media_group.dart';
import 'package:pleya/media/unified/unified_media_hub.dart';
import 'package:pleya/navigation/tv/tv_content_focus_authority.dart';
import 'package:pleya/navigation/tv/tv_content_route_registry.dart';
import 'package:pleya/navigation/tv/tv_destination.dart';
import 'package:pleya/navigation/tv/tv_navigation_coordinator.dart';
import 'package:pleya/focus/focus_memory_tracker.dart';
import 'package:pleya/profiles/active_profile_provider.dart';
import 'package:pleya/providers/discover_provider.dart';
import 'package:pleya/providers/download_provider.dart';
import 'package:pleya/providers/local_library_provider.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/providers/home_custom_rows_provider.dart';
import 'package:pleya/providers/home_layout_provider.dart';
import 'package:pleya/providers/libraries_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/offline_mode_provider.dart';
import 'package:pleya/providers/tv_home_projection_provider.dart';
import 'package:pleya/providers/unified_catalogs.dart';
import 'package:pleya/providers/watch_state_store.dart';
import 'package:pleya/screens/media_detail_screen.dart';
import 'package:pleya/screens/tv/tv_root_shell.dart';
import 'package:pleya/screens/video_player_screen.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/local_library/local_library_store.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/offline_watch_sync_service.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/unified_catalog/home_custom_row.dart';
import 'package:pleya/services/unified_catalog/home_custom_row_loader.dart';
import 'package:pleya/services/unified_catalog/home_custom_row_view_all.dart';
import 'package:pleya/services/unified_catalog/unified_catalog_filters.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/external_ids.dart';
import 'package:pleya/utils/layout_constants.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/utils/video_player_navigation.dart';
import 'package:pleya/utils/watch_state_notifier.dart';
import 'package:pleya/widgets/notice/notice_controller.dart';
import 'package:pleya/widgets/tv/tv_content_feed.dart';
import 'package:pleya/widgets/tv/tv_content_row.dart';
import 'package:pleya/widgets/tv/tv_discovery_rail.dart';
import 'package:pleya/widgets/tv/tv_expandable_media_tile.dart';
import 'package:pleya/widgets/tv/tv_hero_billboard_card.dart';
import 'package:pleya/widgets/tv/tv_section_header.dart';
import 'package:pleya/widgets/tv/tv_hero_billboard_carousel.dart';
import 'package:pleya/widgets/tv/tv_top_navigation.dart';
import 'package:pleya/widgets/tv/tv_unified_layout.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../test_helpers/golden.dart';
import '../../test_helpers/prefs.dart';
import '../../test_helpers/tv_discovery_fixtures.dart';

const _servers = [
  (id: 'nas', name: 'NAS', backend: MediaBackend.plex),
  (id: 'attic', name: 'Zolder', backend: MediaBackend.jellyfin),
];

MediaItem _film(
  String id, {
  required String title,
  String serverId = 'nas',
  MediaBackend backend = MediaBackend.plex,
  String? releasedAt,
  int year = 2024,
}) => MediaItem(
  id: id,
  backend: backend,
  kind: MediaKind.movie,
  title: title,
  year: year,
  originallyAvailableAt: releasedAt,
  summary: '$title has enough prose for the hero and the rail context block.',
  genres: const ['Drama'],
  durationMs: 100 * 60 * 1000,
  serverId: serverId,
  serverName: serverId,
);

MediaItem _episode(String id, {required String show, required int season, required int episode}) => MediaItem(
  id: id,
  backend: MediaBackend.plex,
  kind: MediaKind.episode,
  title: 'Episode $episode',
  grandparentTitle: show,
  grandparentId: 'show-${show.toLowerCase()}',
  parentIndex: season,
  index: episode,
  durationMs: 45 * 60 * 1000,
  viewOffsetMs: 15 * 60 * 1000,
  serverId: 'nas',
  serverName: 'nas',
);

MediaHub _hub(String id, String title, List<MediaItem> items, {String type = 'movie'}) => MediaHub(
  id: id,
  identifier: id,
  title: title,
  type: type,
  items: items,
  size: items.length,
  serverId: 'nas',
  serverName: 'NAS',
);

class _FakeAggregation extends DataAggregationService {
  _FakeAggregation(super.serverManager);

  List<MediaItem> onDeck = const [];
  List<MediaHub> hubs = const [];
  List<MediaItem> latestMovies = const [];
  List<MediaItem> latestShows = const [];

  /// Which servers answered. `null` means all of them — the honest default for
  /// every scenario except the partial-coverage one.
  Set<String>? succeeded;

  Set<String> get _all => {for (final s in _servers) s.id};

  @override
  Future<OnDeckAggregationResult> getOnDeckFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    Set<String>? serverIds,
  }) async => (items: onDeck, succeededServerIds: succeeded ?? serverIds ?? _all);

  @override
  Future<HubAggregationResult> getHubsFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    bool useGlobalHubs = true,
    bool includePlaybackHubs = true,
    Set<String>? serverIds,
  }) async => (hubs: hubs, succeededServerIds: succeeded ?? serverIds ?? _all);

  @override
  Future<OnDeckAggregationResult> getLatestMoviesFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    Set<String>? serverIds,
  }) async => (items: latestMovies, succeededServerIds: succeeded ?? serverIds ?? _all);

  @override
  Future<OnDeckAggregationResult> getLatestShowsFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    Set<String>? serverIds,
  }) async => (items: latestShows, succeededServerIds: succeeded ?? serverIds ?? _all);
}

class _FakeClient implements MediaServerClient {
  _FakeClient({String serverId = 'nas', this.backend = MediaBackend.plex, this.externalIds = const {}})
    : serverId = ServerId(serverId);

  /// External ids per item id, so a test can hand two rows of one series the
  /// same series-wide tmdb/tvdb — the evidence hoofdstuk 11.8 forbids folding
  /// two different episodes on.
  final Map<String, ExternalIds> externalIds;

  @override
  final ServerId serverId;

  @override
  String? get serverName => serverId.value;

  @override
  final MediaBackend backend;

  @override
  ServerCapabilities get capabilities => ServerCapabilities.plex;

  @override
  Future<ExternalIds> fetchExternalIds(String itemId) async => externalIds[itemId] ?? const ExternalIds();

  /// What `WatchActions.setWatched`'s server write should record, and what
  /// `DiscoverProvider.updateItem`'s follow-up refetch should answer with —
  /// two different calls on the same client, both needed to prove the
  /// context menu's write actually reaches the card: [markWatchedCalls] shows
  /// the write landed, [fetchItemCalls] plus [fetchItemResult] show whether
  /// anything asked the server for the refreshed item afterwards.
  final List<String> markWatchedCalls = [];
  final List<String> markUnwatchedCalls = [];
  final List<String> fetchItemCalls = [];

  /// Keyed by item id — what [fetchItem] answers, so a test can hand back the
  /// post-write item (e.g. `withWatchedFlag(true)`) the way a real server
  /// would once the mark-watched call above has landed.
  final Map<String, MediaItem> fetchItemResult = {};

  /// Holds every [fetchItem] open until it completes, for a slow server.
  Completer<void>? fetchGate;
  Completer<void>? markGate;
  bool denyMark = false;

  @override
  Future<void> markWatched(MediaItem item) async {
    markWatchedCalls.add(item.id);
    await markGate?.future;
    if (denyMark) throw MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 403);
  }

  @override
  Future<void> markUnwatched(MediaItem item) async {
    markUnwatchedCalls.add(item.id);
    await markGate?.future;
    if (denyMark) throw MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 403);
  }

  @override
  Future<MediaItem?> fetchItem(String id) async {
    fetchItemCalls.add(id);
    await fetchGate?.future;
    return fetchItemResult[id];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A [HomeCustomRowLoader] that answers a saved row with [groups] straight
/// away: SYS-1d only needs a non-empty custom row to draw its "Alle N" tile,
/// not a real merge. Mutable so a test can simulate a background reload
/// (ROW1i) landing a different [HomeCustomRowContent.loadedCount] between two
/// presses on the same tile.
class _ImmediateRowLoader implements HomeCustomRowLoader {
  _ImmediateRowLoader(this.groups);

  List<UnifiedMediaGroup> groups;

  @override
  Future<HomeCustomRowContent> load(HomeCustomRow row, {required int limit}) async =>
      HomeCustomRowContent(groups: groups, isExact: true);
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

/// A library kept on this device that holds [film].
Future<LocalLibraryProvider> _localCopyOf(MediaItem film, Directory root) async {
  final library = MediaLibrary(
    id: film.libraryId!,
    backend: film.backend,
    title: 'Films',
    kind: MediaKind.movie,
    serverId: film.serverId,
  );
  final store = LocalLibraryStore(root);
  await store.load();
  await store.saveLibrary(library, [film], complete: true);
  final provider = LocalLibraryProvider(
    profileId: 'a',
    directory: root,
    librariesForSync: () => [library],
    clientFor: (_) => null,
    mayReadServer: (_) => true,
    mayReadLibrary: (_) => true,
    networkConnected: () => false,
    wifiConnected: () => false,
    changes: ValueNotifier(0),
    availableBytes: () async => 1024 * 1024 * 1024,
  );
  await provider.ready;
  return provider;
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

void main() {
  setUpAll(() async {
    await loadAppFontsForGoldens();
    TvDetectionService.debugSetAppleTVOverride(true);
  });

  tearDownAll(() => TvDetectionService.debugSetAppleTVOverride(null));

  late _FakeAggregation aggregation;
  late MultiServerProvider multiServer;
  late DiscoverProvider discover;
  late TvHomeProjectionProvider projection;
  late MultiServerManager manager;

  /// The fake client `boot()` registered for [serverId], so a test can
  /// program its write/refetch behaviour (`markWatchedCalls`,
  /// `fetchItemResult`) before driving a context-menu write.
  _FakeClient fakeClient(String serverId) => manager.getClient(ServerId(serverId)) as _FakeClient;

  Future<void> boot(
    WidgetTester tester, {
    List<MediaItem> latestMovies = const [],
    List<MediaItem> latestShows = const [],
    List<MediaItem> onDeck = const [],
    List<MediaHub> hubs = const [],
    Set<String>? succeeded,
    Map<String, ExternalIds> externalIds = const {},
    List<SingleChildWidget> Function()? extraProviders,
    Future<void> Function()? beforePump,
    Widget home = const TvContentFeed(),
    List<NavigatorObserver> observers = const [],
  }) async {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    await SettingsService.getInstance();
    LocaleSettings.setLocaleSync(AppLocale.en);

    manager = MultiServerManager();
    for (final server in _servers) {
      manager.debugRegisterClientForTesting(
        _FakeClient(serverId: server.id, backend: server.backend, externalIds: externalIds),
      );
    }
    aggregation = _FakeAggregation(manager)
      ..latestMovies = latestMovies
      ..latestShows = latestShows
      ..onDeck = onDeck
      ..hubs = hubs
      ..succeeded = succeeded;
    multiServer = MultiServerProvider(manager, aggregation);
    final hiddenLibraries = HiddenLibrariesProvider();
    final libraries = LibrariesProvider();
    discover = DiscoverProvider(multiServer, hiddenLibraries, libraries, isProfileBinding: () => false);
    addTearDown(discover.dispose);
    addTearDown(libraries.dispose);
    addTearDown(hiddenLibraries.dispose);
    addTearDown(multiServer.dispose);

    await discover.load();
    projection = TvHomeProjectionProvider(
      discover: discover,
      multiServer: multiServer,
      continueWatchingTitle: t.discover.continueWatching,
      latestMoviesTitle: t.discover.recentlyReleased,
    );
    addTearDown(projection.dispose);
    // Microtask-only yield: under `testWidgets` a real `Timer` never fires
    // without an explicit pump, so `Future.delayed` here would hang.
    for (var i = 0; i < 80 && projection.isProjecting; i++) {
      await Future<void>.value();
    }

    // Providers that read storage are built here, off the fake clock.
    if (beforePump != null) await tester.runAsync(beforePump);

    setGoldenSurfaceSize(tester);
    final offlineMode = OfflineModeProvider(manager, multiServerProvider: multiServer);
    addTearDown(offlineMode.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<MultiServerProvider>.value(value: multiServer),
          ChangeNotifierProvider<DiscoverProvider>.value(value: discover),
          ChangeNotifierProvider<TvHomeProjectionProvider>.value(value: projection),
          ChangeNotifierProvider<OfflineModeProvider>.value(value: offlineMode),
          ...?extraProviders?.call(),
        ],
        child: TranslationProvider(
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: monoTheme(dark: true),
            navigatorObservers: observers,
            home: InputModeTracker(child: Scaffold(body: home)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  UnifiedMediaGroup heroGroup(WidgetTester tester) =>
      tester.widget<TvHeroBillboardCard>(find.byType(TvHeroBillboardCard)).group;

  FocusNode heroNode(WidgetTester tester, String label) => tester
      .widgetList<Focus>(find.byType(Focus))
      .map((f) => f.focusNode)
      .whereType<FocusNode>()
      .firstWhere((n) => n.debugLabel == label);

  List<TvContentRow> rows(WidgetTester tester) => tester.widgetList<TvContentRow>(find.byType(TvContentRow)).toList();

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(key);
    await tester.sendKeyUpEvent(key);
    await tester.pump();
    await tester.pump();
  }

  /// A content-row tile's own focus node — `tv_discovery_rail.dart` labels it
  /// `tvDiscoveryTile_$groupId`, so a test can focus one card without walking
  /// the remote across every tile in front of it.
  FocusNode tileNode(WidgetTester tester, String groupId) => heroNode(tester, 'tvDiscoveryTile_$groupId');

  /// Holds Select past `FocusableWrapper`'s long-press threshold — the
  /// hoofdstuk 23 gesture that opens a card's context menu, per
  /// `tv_unified_context_menu_reachability_test.dart`.
  Future<void> holdSelect(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
  }

  /// Focuses the control showing [label] inside an open overlay sheet and
  /// presses Select on it — `FocusableWrapper`/`TvPanelButton` carry no tap
  /// handler, so `tester.tap` silently does nothing on one of these (see
  /// `media_detail_screen_test.dart`'s helper of the same name).
  Future<void> activateByLabel(WidgetTester tester, String label) async {
    final focus = Focus.maybeOf(tester.element(find.text(label)), scopeOk: true)!;
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue, reason: 'the control under test must actually hold the focus');
    SelectKeyUpSuppressor.clearSuppression();
    await press(tester, LogicalKeyboardKey.select);
  }

  List<MediaItem> twoRecentFilms() => [
    _film('dune-nas', title: 'Dune', releasedAt: '2024-03-01'),
    _film('arrival-nas', title: 'Arrival', releasedAt: '2024-02-01'),
  ];

  // VIS-0925-E with Michel's D3: hero title, CTA fill and the rail heading
  // on the page inset, the edge every nested page uses; a rail tile's artwork
  // one ring gap further in (VER3). Build 303 drew title, CTA and tile on
  // three x-positions; the first fix moved the title off the heading.
  testWidgets('hero title, CTA fill and rail heading share the page inset, artwork one ring gap in', (tester) async {
    await boot(
      tester,
      latestMovies: twoRecentFilms(),
      onDeck: [_episode('e1', show: 'Harbourlight', season: 2, episode: 4)],
    );
    final scale = TvLayoutConstants.scaleOf(tester.element(find.byType(TvContentFeed)));
    final page = TvDiscoveryLayout.pageInset * scale;
    final hero = find.byType(TvHeroBillboardCard);
    final title = tester.getRect(
      find.descendant(of: hero, matching: find.text(heroGroup(tester).representativeSource.item.title!)).first,
    );
    final play = tester.getRect(find.byKey(const ValueKey('tvHeroCta.play.fill')));
    final heading = tester.getRect(
      find.descendant(of: find.byType(TvSectionHeader).first, matching: find.text(t.discover.continueWatching)),
    );
    final firstTile = find.byType(TvExpandableMediaTile).first;
    final artwork = tester.getRect(find.descendant(of: firstTile, matching: find.byType(AnimatedContainer)).first);
    expect(title.left, closeTo(page, 0.5));
    expect(play.left, closeTo(page, 0.5));
    expect(heading.left, closeTo(page, 0.5));
    expect(artwork.left, closeTo(page + TvDiscoveryLayout.cardFocusRingGap * scale, 0.5));

    // D1: the CTA ring stands a clear band off the fill, as on the category
    // rail, so a white ring still shows around a white (focused) fill.
    final fill = tester.widget<AnimatedContainer>(find.byKey(const ValueKey('tvHeroCta.play.fill')));
    final ring = ((fill.foregroundDecoration! as ShapeDecoration).shape as FocusRingBorder).ring;
    expect(ring.strokeOutset, greaterThan(FocusTheme.focusBorderWidth + 1));
  });

  group('rowfocus is not hero state (hoofdstuk 7.3 / 31.9)', () {
    testWidgets('walking a content row leaves the featured slide exactly where it was', (tester) async {
      // The regression this phase exists to prevent. Before fase 8,
      // `TvBrowseRail.onFocusedItemChanged` fed `_setSpotlightDebounced` and
      // the billboard became whatever the remote passed over, 180ms later.
      await boot(
        tester,
        latestMovies: twoRecentFilms(),
        hubs: [
          _hub('top-picks', 'Top Picks', [
            _film('tp1', title: 'Quarry Road'),
            _film('tp2', title: 'Arcade Midnight'),
            _film('tp3', title: 'Wintering'),
          ]),
        ],
      );

      final before = heroGroup(tester).groupId;
      expect(before, isNotEmpty);

      // Into the first row, then along it — three deliberate D-pad steps, and
      // well past the 180ms the old debounce used to wait.
      heroNode(tester, 'tvHeroPlay').requestFocus();
      await tester.pump();
      await press(tester, LogicalKeyboardKey.arrowDown);
      final firstCard = FocusManager.instance.primaryFocus?.debugLabel;
      expect(firstCard, startsWith('tvDiscoveryTile_'), reason: 'sanity: the remote really is in a content row');

      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 600));
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        isNot(firstCard),
        reason: 'sanity: the walk really passed over other titles',
      );

      // Back up to the hero and read it. Coming back rather than reading in
      // place is not a workaround: focusing a row scrolls the feed, so the
      // billboard is off screen while the walk happens (33.2), and the claim
      // being made is precisely that it is unchanged when the viewer returns
      // to it.
      await press(tester, LogicalKeyboardKey.arrowUp);
      // The feed jumps back to the top and focuses the hero in a post-frame
      // callback, so the billboard is one more frame away than the key press.
      await tester.pump();
      await tester.pump();
      expect(heroGroup(tester).groupId, before, reason: 'row focus must not select the featured title');
      expect(
        heroNode(tester, 'tvHeroPlay').hasFocus || heroNode(tester, 'tvHeroMoreInfo').hasFocus,
        isTrue,
        reason: 'hoofdstuk 7.3: UP from the first row reaches the hero even after the feed scrolled it away',
      );
    });

    testWidgets('the hero keeps its slide across a row focus round trip', (tester) async {
      await boot(
        tester,
        latestMovies: twoRecentFilms(),
        hubs: [
          _hub('top-picks', 'Top Picks', [_film('tp1', title: 'Quarry Road')]),
        ],
      );

      // Advance the carousel deliberately, then go down and come back.
      heroNode(tester, 'tvHeroMoreInfo').requestFocus();
      await tester.pump();
      await press(tester, LogicalKeyboardKey.arrowRight);
      final chosen = heroGroup(tester).groupId;

      await press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 600));
      expect(heroGroup(tester).groupId, chosen);

      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(heroGroup(tester).groupId, chosen, reason: 'coming back must not reset the slide either');
      expect(
        heroNode(tester, 'tvHeroMoreInfo').hasFocus,
        isTrue,
        reason: 'hoofdstuk 7.3: UP from the first row returns to the last used CTA',
      );
    });

    testWidgets('a content row exposes no way to name a featured title', (tester) async {
      // The architectural half of the same guarantee, and the reason this is
      // not a brittle grep: `TvContentRow.onActivate` is
      // `ValueChanged<UnifiedMediaGroup>` and the row has no other callback at
      // all. There is no parameter through which a focused card could reach
      // the carousel, so the coupling cannot be reintroduced by wiring — only
      // by adding a new parameter, which changes this type.
      await boot(
        tester,
        latestMovies: twoRecentFilms(),
        hubs: [
          _hub('top-picks', 'Top Picks', [_film('tp1', title: 'Quarry Road')]),
        ],
      );

      for (final row in rows(tester)) {
        expect(row.onActivate, isA<ValueChanged<UnifiedMediaGroup>>());
        expect(row.onFocusedGroupChanged, isA<ValueChanged<String>?>());
      }
    });
  });

  group('Home rows are unified (fase-6 deviation, closed here)', () {
    testWidgets('one logical title on two servers is one card, carrying both sources', (tester) async {
      // The first deferred requirement. `getLatestMoviesFromAllServers`
      // collapses identical guids only, so two servers' copies under different
      // ids survive into `latestMovies` as two concrete films — and used to
      // take two cards in the Recently Released row, directly under a hero
      // that showed them as one slide.
      await boot(
        tester,
        latestMovies: [
          _film('dune-nas', title: 'Dune', releasedAt: '2024-03-01'),
          _film(
            'dune-attic',
            title: 'Dune',
            releasedAt: '2024-03-01',
            serverId: 'attic',
            backend: MediaBackend.jellyfin,
          ),
        ],
      );

      expect(discover.latestMovies, hasLength(2), reason: 'precondition: two concrete films');

      final recentRow = rows(tester).firstWhere((r) => r.hub.title == t.discover.recentlyReleased);
      expect(recentRow.hub.groups, hasLength(1), reason: 'one logical title, one card');
      expect(recentRow.hub.groups.single.sources, hasLength(2), reason: 'both concrete sources survive on the group');
      expect(recentRow.hub.groups.single.sources.map((s) => s.serverId).toSet(), {'nas', 'attic'});
    });

    testWidgets('a title the pipeline cannot prove equal stays two cards', (tester) async {
      // False merge is worse than false negative (fase-8 brief §13). Two
      // different films that merely share a genre must not be collapsed, and
      // nothing here adds a title-only fuzzy merge.
      await boot(
        tester,
        latestMovies: [
          _film('a', title: 'Alpha', releasedAt: '2024-03-01'),
          _film('b', title: 'Bravo', releasedAt: '2024-02-01'),
        ],
      );

      final recentRow = rows(tester).firstWhere((r) => r.hub.title == t.discover.recentlyReleased);
      expect(recentRow.hub.groups, hasLength(2));
    });

    testWidgets('every row activates through the group, never through a concrete item', (tester) async {
      // The second deferred requirement. The type is the proof — see the
      // architectural test above — and this asserts the wiring reaches every
      // row rather than only the first.
      await boot(
        tester,
        latestMovies: twoRecentFilms(),
        onDeck: [_episode('e1', show: 'Harbourlight', season: 2, episode: 4)],
        hubs: [
          _hub('top-picks', 'Top Picks', [_film('tp1', title: 'Quarry Road')]),
        ],
      );

      expect(rows(tester), hasLength(3), reason: 'Continue Watching, Recently Released, Top Picks');
      for (final row in rows(tester)) {
        expect(row.hub.groups, isNotEmpty);
        expect(row.onActivate, isNotNull);
      }
    });
  });

  group('Nu op tv (DEC-145)', () {
    testWidgets('Select on a Nu op tv card tunes its channel, and a long press opens no menu', (tester) async {
      final tuned = <String>[];
      late HomeLayoutProvider layout;
      late HomeExtraRowsProvider extraRows;
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

      Future<void> buildRow() async {
        layout = HomeLayoutProvider();
        await layout.ensureInitialized();
        await layout.setRowHidden(homeLiveTvRowId, false);
        extraRows = HomeExtraRowsProvider(
          layout: layout,
          multiServer: multiServer,
          watchlistTitle: 'Kijklijst',
          liveTvTitle: 'Nu op tv',
          loadLiveTv: () async => (
            entries: [
              LiveTvHubEntry(
                metadata: _film('news', title: 'Journaal'),
                program: LiveTvProgram(
                  title: 'Journaal',
                  beginsAt: now - 600,
                  endsAt: now + 600,
                  channelIdentifier: 'npo1',
                ),
              ),
            ],
            channels: [
              LiveTvChannel(key: 'npo1'),
              LiveTvChannel(key: 'npo2'),
            ],
          ),
          tuneChannel: (_, channel, all) async => tuned.add('${channel.key}/${all.length}'),
        );
        for (var i = 0; i < 20 && extraRows.visibleRows().isEmpty; i++) {
          await Future<void>.delayed(Duration.zero);
        }
      }

      addTearDown(() {
        extraRows.dispose();
        layout.dispose();
      });
      addTearDown(SelectKeyUpSuppressor.clearSuppression);
      await boot(
        tester,
        beforePump: buildRow,
        hubs: [
          _hub('top-picks', 'Top Picks', [_film('tp1', title: 'Quarry Road')]),
        ],
        extraProviders: () => [
          ChangeNotifierProvider<HomeLayoutProvider>.value(value: layout),
          ChangeNotifierProvider<HomeExtraRowsProvider>.value(value: extraRows),
        ],
      );

      final liveRow = rows(tester).firstWhere((row) => row.hub.title == 'Nu op tv');
      final libraryRow = rows(tester).firstWhere((row) => row.hub.title == 'Top Picks');

      tileNode(tester, liveRow.hub.groups.single.groupId).requestFocus();
      await tester.pump();
      SelectKeyUpSuppressor.clearSuppression();
      await press(tester, LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(tuned, ['npo1/2'], reason: 'the matching channel, with the full list for channel up/down');

      SelectKeyUpSuppressor.clearSuppression();
      await holdSelect(tester);
      expect(find.text(t.mediaMenu.markAsWatched), findsNothing, reason: 'a live card has no library actions');
      expect(tuned, hasLength(1), reason: 'the long press did not tune a second time');

      // The control: the same gesture on a library card does open the menu.
      tileNode(tester, libraryRow.hub.groups.single.groupId).requestFocus();
      await tester.pump();
      SelectKeyUpSuppressor.clearSuppression();
      await holdSelect(tester);
      expect(find.text(t.mediaMenu.markAsWatched), findsOneWidget);
    });
  });

  group('Continue Watching (fase-8 brief §14)', () {
    testWidgets('two episodes of one proven show are one card holding one episode', (tester) async {
      // DEC-195: one Verder kijken card per series. Both rows resolve the same
      // series tmdb and tvdb, so one card stays; the exact-episode identity of
      // hoofdstuk 11.8 still keeps the other episode out of it as a source.
      await boot(
        tester,
        onDeck: [
          _episode('e1', show: 'Harbourlight', season: 2, episode: 4),
          _episode('e2', show: 'Harbourlight', season: 3, episode: 1),
        ],
        externalIds: {'show-harbourlight': const ExternalIds(tmdb: 95396, tvdb: 371980)},
      );

      final cw = rows(tester).firstWhere((r) => r.hub.title == t.discover.continueWatching);
      expect(cw.hub.groups, hasLength(1));
      expect(cw.hub.groups.single.sources, hasLength(1));
    });

    testWidgets('Continue Watching leads the feed', (tester) async {
      await boot(
        tester,
        latestMovies: twoRecentFilms(),
        onDeck: [_episode('e1', show: 'Harbourlight', season: 2, episode: 4)],
      );
      expect(rows(tester).first.hub.title, t.discover.continueWatching);
    });
  });

  group('honest projection (fase-8 brief §21)', () {
    testWidgets('a row whose sources did not all answer says so, and still shows what it has', (tester) async {
      await boot(
        tester,
        latestMovies: twoRecentFilms(),
        // The attic never answered. The row is real, and partial.
        succeeded: {'nas'},
      );

      final recentRow = rows(tester).firstWhere((r) => r.hub.title == t.discover.recentlyReleased);
      expect(recentRow.hub.isPartial, isTrue);
      expect(recentRow.hub.groups, isNotEmpty, reason: 'healthy content stays fully usable (hoofdstuk 21.4)');
      // Hoofdstuk 41: a footnote, not a banner — the heading carries a glyph
      // with the wording on its semantics label, never a visible sentence
      // competing with the row title.
      // Hoofdstuk 41: the heading carries the state as a glyph with the wording
      // on its semantics label — a footnote, never a visible sentence competing
      // with the row title it annotates.
      final headers = tester
          .widgetList<TvSectionHeader>(find.byType(TvSectionHeader, skipOffstage: false))
          .where((h) => h.title == t.discover.recentlyReleased);
      expect(headers, hasLength(1));
      expect(headers.single.isPartial, isTrue);
      expect(headers.single.partialLabel, t.unifiedCatalog.discovery.partial);
      expect(find.text(t.unifiedCatalog.discovery.partial, skipOffstage: false), findsNothing);
    });
  });

  group('the empty and near-empty hero (fase-8 brief §22)', () {
    testWidgets('no recent films falls back to the first Continue Watching title', (tester) async {
      await boot(tester, onDeck: [_episode('e1', show: 'Harbourlight', season: 2, episode: 4)]);

      expect(find.byType(TvHeroBillboardCarousel), findsOneWidget);
      expect(heroGroup(tester).representativeSource.item.grandparentTitle, 'Harbourlight');
      // One slide, not a rotation over the library: this is a stand-in for a
      // featured title and must not claim these are new releases.
      await tester.pump(TvHomeLayout.heroAutoAdvance * 3);
      expect(heroGroup(tester).representativeSource.item.grandparentTitle, 'Harbourlight');
    });

    testWidgets('no hero and no rows at all is the empty state, not a blank page', (tester) async {
      await boot(tester);
      expect(find.byType(TvHeroBillboardCarousel), findsNothing);
      expect(find.text(t.discover.noContentAvailable), findsOneWidget);
    });

    testWidgets('a single-slide hero renders and does not rotate', (tester) async {
      await boot(
        tester,
        latestMovies: [_film('only', title: 'The Only Recent One', releasedAt: '2024-03-01')],
      );

      final only = heroGroup(tester).groupId;
      await tester.pump(TvHomeLayout.heroAutoAdvance * 3);
      expect(heroGroup(tester).groupId, only);
    });
  });

  group('lifecycle (hoofdstuk 9.6)', () {
    testWidgets('leaving the destination stops the rotation, and returning resumes it', (tester) async {
      await boot(tester, latestMovies: twoRecentFilms());

      final key = tester.state<TvContentFeedState>(find.byType(TvContentFeed));
      final first = heroGroup(tester).groupId;

      key.setDestinationActive(false);
      await tester.pump();
      await tester.pump(TvHomeLayout.heroAutoAdvance * 3);
      expect(heroGroup(tester).groupId, first, reason: 'a Home nobody is looking at must not rotate');

      key.setDestinationActive(true);
      await tester.pump();
      await tester.pump(TvHomeLayout.heroAutoAdvance);
      expect(heroGroup(tester).groupId, isNot(first), reason: 'and coming back resumes it');
    });

    testWidgets('a focused content row holds the rotation and fades the hero text', (tester) async {
      await boot(
        tester,
        latestMovies: twoRecentFilms(),
        hubs: [
          _hub('top-picks', 'Top Picks', [_film('tp1', title: 'Quarry Road')]),
        ],
      );

      final before = heroGroup(tester).groupId;
      heroNode(tester, 'tvHeroPlay').requestFocus();
      await tester.pump();
      await press(tester, LogicalKeyboardKey.arrowDown);

      await tester.pump(TvHomeLayout.heroAutoAdvance * 3);
      expect(heroGroup(tester).groupId, before, reason: 'hoofdstuk 9.6: a focused content row holds the timer');
      expect(
        tester.widget<TvHeroBillboardCard>(find.byType(TvHeroBillboardCard)).textOpacity,
        0,
        reason: '33.2: focus leaving the hero dims its text',
      );
    });

    testWidgets('PB-10: tvHeroAutoAdvance off holds the rotation even though every other condition allows it', (
      tester,
    ) async {
      await boot(tester, latestMovies: twoRecentFilms());
      final first = heroGroup(tester).groupId;
      await SettingsService.instance.write(SettingsService.tvHeroAutoAdvance, false);

      // Forces `_autoplayEnabled` to be recomputed against the new pref, the
      // same technique the "leaving the destination" test above uses.
      final key = tester.state<TvContentFeedState>(find.byType(TvContentFeed));
      key.setDestinationActive(false);
      await tester.pump();
      key.setDestinationActive(true);
      await tester.pump();

      await tester.pump(TvHomeLayout.heroAutoAdvance * 3);
      expect(heroGroup(tester).groupId, first);
    });
  });

  group('P1: the hero comes back into view, not just back into the focus tree', () {
    /// The feed's own scroll offset. Exposed by `TvContentFeedState` for this
    /// assertion specifically — the defect satisfied "a hero CTA is focused"
    /// while failing "the hero is on screen", so a test that checked only the
    /// first would have stayed green through the whole bug.
    double offset(WidgetTester tester) => tester.state<TvContentFeedState>(find.byType(TvContentFeed)).scrollOffset;

    Future<void> bootTallFeed(WidgetTester tester) => boot(
      tester,
      latestMovies: twoRecentFilms(),
      hubs: [
        _hub('top-picks', 'Top Picks', [_film('tp1', title: 'Quarry Road'), _film('tp2', title: 'Arcade Midnight')]),
        _hub('hidden-gems', 'Hidden Gems', [_film('hg1', title: 'Wintering'), _film('hg2', title: 'Salt Flats')]),
        _hub('for-you', 'For You', [_film('fy1', title: 'Longline'), _film('fy2', title: 'Nightjar')]),
      ],
    );

    testWidgets('UP from the first row restores the scroll position and the CTA together', (tester) async {
      await bootTallFeed(tester);

      heroNode(tester, 'tvHeroPlay').requestFocus();
      await tester.pump();
      expect(offset(tester), 0, reason: 'the feed opens at the top');

      // DOWN into the first row. One rail is ~57% of the canvas, so focusing it
      // scrolls the billboard off the top — which is the state UP has to
      // recover from, and the reason this is asserted rather than assumed.
      await press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(
        offset(tester),
        greaterThan(0),
        reason: 'if the feed never scrolled, this test is not exercising the case it exists for',
      );

      await press(tester, LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();

      expect(offset(tester), 0, reason: 'the billboard is back on screen, not merely back in the focus tree');
      expect(FocusManager.instance.primaryFocus?.debugLabel, anyOf('tvHeroPlay', 'tvHeroMoreInfo'));
    });

    testWidgets('and does it again on the second round trip', (tester) async {
      // The early return only fired while the carousel was still mounted, which
      // is exactly the *second* visit: the first UP may have found it disposed
      // and taken the post-frame path by luck.
      await bootTallFeed(tester);
      heroNode(tester, 'tvHeroPlay').requestFocus();
      await tester.pump();

      for (var round = 0; round < 2; round++) {
        await press(tester, LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        await press(tester, LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        expect(offset(tester), 0, reason: 'round $round left the hero off screen');
        expect(FocusManager.instance.primaryFocus?.debugLabel, anyOf('tvHeroPlay', 'tvHeroMoreInfo'));
      }
    });

    testWidgets('UP returns to the CTA the viewer last used, not always to Afspelen', (tester) async {
      // Hoofdstuk 7.3's actual wording. Restoring the scroll first must not cost
      // the "last used" half of it.
      await bootTallFeed(tester);
      heroNode(tester, 'tvHeroMoreInfo').requestFocus();
      await tester.pump();
      await press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();

      expect(offset(tester), 0);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'tvHeroMoreInfo');
    });

    testWidgets('HERO4: DOWN out of the top navigation restores the scroll too', (tester) async {
      // `focusPrimary()` is what the shell calls for DOWN out of the bar
      // (`focusActiveTabIfReady`), and it reaches the hero without any
      // traversal in between — so nothing scrolls on its behalf. The feed it
      // arrives at is very often not at the top: leaving Home for another
      // destination keeps the scroll position (hoofdstuk 9.6), and so does
      // coming back from a pushed content route. Before this, the CTA took the
      // ring on a billboard 721 px above the fold, its button row drawn under
      // the opaque top band with no artwork behind it (HERO4, photographed on
      // hardware and measured in `/v1/ui_tree`).
      await bootTallFeed(tester);

      heroNode(tester, 'tvHeroPlay').requestFocus();
      await tester.pump();
      await press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(
        offset(tester),
        greaterThan(0),
        reason: 'if the feed never scrolled, this test is not exercising the case it exists for',
      );

      // The destination switch the shell performs, which is what leaves the
      // feed scrolled with the ring outside it.
      final feed = tester.state<TvContentFeedState>(find.byType(TvContentFeed));
      feed.setDestinationActive(false);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      feed.setDestinationActive(true);
      await tester.pump();

      expect(feed.focusPrimary(), isTrue);
      await tester.pumpAndSettle();

      expect(offset(tester), 0, reason: 'the billboard is on screen under the CTA that just took the ring');
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'tvHeroPlay');
    });

    testWidgets('HERO4: the billboard comes back into view whoever hands the CTA the ring', (tester) async {
      // The press the report was photographed on does not go through any entry
      // point of this widget, which is why hardening them was not enough.
      //
      // Play something from a Home row and come back. `onPlaybackReturned`
      // refreshes the item, Home re-projects, and the tile the push left from
      // is gone — so the shared content scope has no remembered child, and
      // `FocusScopeNode.requestFocus` descends into the *first focusable
      // descendant* of the content instead. Since DEC-095 the carousel is a
      // layer beside the list rather than a child of it, so it is mounted at
      // any scroll offset and that first descendant is the Afspelen pill. The
      // ring lands on it, `focusPrimary()` is never called, and the feed stays
      // 721 px down: artwork above the fold, the pill drawn at y=19 behind the
      // opaque top band. Measured over the real remote path in
      // `tvos.home.hero-return-after-playback`, focus-trace hop 14
      // (`play_button -> tvHeroPlay` on `key:Escape`).
      //
      // So the invariant is not "these three callers scroll first" but "the
      // billboard holding the ring means the billboard is on screen", and it
      // is asserted here the only way that distinguishes them: by focusing the
      // node directly, exactly as the scope does.
      await bootTallFeed(tester);

      heroNode(tester, 'tvHeroPlay').requestFocus();
      await tester.pump();
      await press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(
        offset(tester),
        greaterThan(0),
        reason: 'if the feed never scrolled, this test is not exercising the case it exists for',
      );

      // What the pop does: the remembered child is gone, the scope descends.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      heroNode(tester, 'tvHeroPlay').requestFocus();
      await tester.pumpAndSettle();

      expect(FocusManager.instance.primaryFocus?.debugLabel, 'tvHeroPlay');
      expect(offset(tester), 0, reason: 'the CTA holds the ring, so the billboard is under it');
    });

    testWidgets('HERO6: a scrolled feed keeps the hero text hidden when the focus leaves the rows', (tester) async {
      // The other half of HERO4. There the CTA took the ring on a scrolled
      // feed; here nothing in the feed has it (the ring went to the top
      // navigation), and the text faded back in on the row the scroll had
      // moved to y=19, straight through the bar.
      double textOpacity() => tester.widget<TvHeroBillboardCard>(find.byType(TvHeroBillboardCard)).textOpacity;
      await bootTallFeed(tester);

      heroNode(tester, 'tvHeroPlay').requestFocus();
      await tester.pump();
      await press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(offset(tester), greaterThan(0), reason: 'the feed has to be scrolled for this case to exist');

      // Focus leaves for the top navigation, which lives outside this widget.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(offset(tester), greaterThan(0), reason: 'leaving the rows keeps the scroll position (9.6)');
      expect(textOpacity(), 0, reason: 'a hero scrolled out of view does not draw its CTAs over the bar');

      heroNode(tester, 'tvHeroPlay').requestFocus();
      await tester.pumpAndSettle();
      expect(offset(tester), 0);
      expect(textOpacity(), 1, reason: 'back in view, the CTAs are back with it');
    });
  });

  group('restoration (hoofdstuk 7.6 / fase-8 brief §19)', () {
    testWidgets('the feed returns the remote to the card it left, by group id', (tester) async {
      await boot(
        tester,
        latestMovies: twoRecentFilms(),
        hubs: [
          _hub('top-picks', 'Top Picks', [_film('tp1', title: 'Quarry Road'), _film('tp2', title: 'Arcade Midnight')]),
        ],
      );

      heroNode(tester, 'tvHeroPlay').requestFocus();
      await tester.pump();
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.arrowRight);
      final left = FocusManager.instance.primaryFocus?.debugLabel;
      expect(left, startsWith('tvDiscoveryTile_'));

      // A destination switch: focus goes elsewhere, the feed stays mounted.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();

      expect(tester.state<TvContentFeedState>(find.byType(TvContentFeed)).focusRestored(), isTrue);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus?.debugLabel, left);
    });

    testWidgets('HERO7: restoreTvFocus puts the ring on the rowId+groupId a pushed route was opened from', (
      tester,
    ) async {
      // Simulates the shell's own resolver (`main_screen.dart._restoreTvFocus`)
      // after a detail route pops: it does not touch the ambient
      // `contentFocusScope` at all, it asks this host directly with the target
      // the card recorded at push time.
      await boot(
        tester,
        latestMovies: twoRecentFilms(),
        hubs: [
          _hub('top-picks', 'Top Picks', [_film('tp1', title: 'Quarry Road'), _film('tp2', title: 'Arcade Midnight')]),
        ],
      );
      final row = rows(tester).first;
      final target = TvFocusRestoreTarget(itemId: row.hub.groups[1].groupId, containerId: row.hub.hubId);

      // Flutter's own fallback after a scope's history goes empty: the first
      // focusable descendant, `tvHeroPlay` — the exact HERO7 symptom.
      heroNode(tester, 'tvHeroPlay').requestFocus();
      await tester.pump();

      final restored = tester.state<TvContentFeedState>(find.byType(TvContentFeed)).restoreTvFocus(target);
      await tester.pump();

      expect(restored, isTrue);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'tvDiscoveryTile_${target.itemId}');
    });

    testWidgets('HERO7 negative: a target whose whole row is gone reports false, not a wrong card', (tester) async {
      await boot(
        tester,
        latestMovies: twoRecentFilms(),
        hubs: [
          _hub('top-picks', 'Top Picks', [_film('tp1', title: 'Quarry Road'), _film('tp2', title: 'Arcade Midnight')]),
          _hub('hidden-gems', 'Hidden Gems', [_film('hg1', title: 'Wintering')]),
        ],
      );
      final goneRow = rows(tester).firstWhere((r) => r.hub.title == 'Top Picks');
      final target = TvFocusRestoreTarget(itemId: goneRow.hub.groups[1].groupId, containerId: goneRow.hub.hubId);

      // The row the route was opened from is gone entirely by the time it
      // pops — its server went offline, or the viewer hid it — same
      // re-projection technique the "DOWN out of the hero lands on the first
      // row on screen" test above uses to avoid rebuilding the whole tree.
      aggregation.hubs = [
        _hub('hidden-gems', 'Hidden Gems', [_film('hg1', title: 'Wintering')]),
      ];
      await discover.load();
      for (var i = 0; i < 80 && projection.isProjecting; i++) {
        await Future<void>.value();
      }
      await tester.pumpAndSettle();
      expect(rows(tester).map((r) => r.hub.title), isNot(contains('Top Picks')), reason: 'sanity: the row is gone');

      final restored = tester.state<TvContentFeedState>(find.byType(TvContentFeed)).restoreTvFocus(target);

      expect(
        restored,
        isFalse,
        reason: 'a gone row must not be approximated to another one — the caller decides the further fallback',
      );
    });

    testWidgets('DOWN out of the hero lands on the first row on screen, not the first row ever built', (tester) async {
      // `_rowKeys` is a `putIfAbsent` map, so its iteration order is
      // first-ever-insertion. A Home-layout reorder changes what is drawn first
      // without changing that, and walking the keys would then hand DOWN to a
      // row further down the page. Simulated here by re-projecting with the
      // hubs in the other order, which is the same thing from the feed's side:
      // the row list changes, the key map does not.
      await boot(
        tester,
        latestMovies: twoRecentFilms(),
        hubs: [
          _hub('top-picks', 'Top Picks', [_film('tp1', title: 'Quarry Road')]),
          _hub('hidden-gems', 'Hidden Gems', [_film('hg1', title: 'Wintering')]),
        ],
      );
      expect(rows(tester).map((r) => r.hub.title), containsAllInOrder(['Top Picks', 'Hidden Gems']));

      aggregation.hubs = [
        _hub('hidden-gems', 'Hidden Gems', [_film('hg1', title: 'Wintering')]),
        _hub('top-picks', 'Top Picks', [_film('tp1', title: 'Quarry Road')]),
      ];
      await discover.load();
      for (var i = 0; i < 80 && projection.isProjecting; i++) {
        await Future<void>.value();
      }
      await tester.pumpAndSettle();

      final first = rows(tester).first;
      tester.state<TvContentFeedState>(find.byType(TvContentFeed)).focusPrimary();
      await tester.pump();
      await press(tester, LogicalKeyboardKey.arrowDown);

      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'tvDiscoveryTile_${first.hub.groups.first.groupId}',
        reason: 'DOWN goes to the row the viewer can see at the top, whatever order the keys were made in',
      );
    });

    testWidgets('a silent reload that adds a title in front keeps the focus on the same title, in place', (
      tester,
    ) async {
      // Home refreshes itself now (tab return, resume, every five minutes).
      // New titles land at the front of Recently Added while the remote may be
      // standing on the third card: the ring must stay on that title, not on
      // whatever now sits at index 2, and the card must not slide sideways.
      final films = [for (var i = 0; i < 8; i++) _film('tp$i', title: 'Film $i')];
      await boot(tester, hubs: [_hub('recent', 'Recently Added', films)]);
      final third = rows(tester).single.hub.groups[2].groupId;
      Finder tile(String groupId) =>
          find.byWidgetPredicate((w) => w is TvExpandableMediaTile && w.group.groupId == groupId);

      tileNode(tester, third).requestFocus();
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'tvDiscoveryTile_$third');
      final xBefore = tester.getTopLeft(tile(third)).dx;
      final widthBefore = tester.getSize(tile(third)).width;

      aggregation.hubs = [
        _hub('recent', 'Recently Added', [_film('brand-new', title: 'Brand New'), ...films]),
      ];
      await discover.refreshIfStale(maxAge: Duration.zero);
      for (var i = 0; i < 80 && projection.isProjecting; i++) {
        await Future<void>.value();
      }
      await tester.pump();
      expect(tester.getTopLeft(tile(third)).dx, moreOrLessEquals(xBefore, epsilon: 0.5), reason: 'not even one frame');
      await tester.pumpAndSettle();

      final groups = rows(tester).single.hub.groups;
      expect(groups.first.representativeSource.item.title, 'Brand New', reason: 'sanity: the new title is in front');
      expect(groups.indexWhere((g) => g.groupId == third), 3, reason: 'sanity: the focused title moved one place');
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'tvDiscoveryTile_$third');
      expect(tester.getTopLeft(tile(third)).dx, moreOrLessEquals(xBefore, epsilon: 0.5));
      // The card keeps its focused look, not only the focus node: on the
      // simulator the ring and the wide artwork were gone while the node
      // still held the focus, because the tile's state was rebuilt at its new
      // index instead of moved there.
      expect(tester.getSize(tile(third)).width, moreOrLessEquals(widthBefore, epsilon: 0.5));
    });

    testWidgets('a reload while the rail is left keeps the remembered card in place in a scrolled rail', (
      tester,
    ) async {
      // Back from a detail page: the reload can land before the ring is back
      // on the card. The rail does not hold the focus at that moment, but it
      // was walked and scrolled, so its remembered card must not slide
      // sideways (review M8; seen on the simulator as a one-place jump).
      final films = [for (var i = 0; i < 12; i++) _film('tp$i', title: 'Film $i')];
      await boot(tester, hubs: [_hub('recent', 'Recently Added', films)]);
      final seventh = rows(tester).single.hub.groups[6].groupId;
      Finder tile(String groupId) =>
          find.byWidgetPredicate((w) => w is TvExpandableMediaTile && w.group.groupId == groupId);

      tileNode(tester, seventh).requestFocus();
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final xBefore = tester.getTopLeft(tile(seventh)).dx;

      aggregation.hubs = [
        _hub('recent', 'Recently Added', [_film('brand-new', title: 'Brand New'), ...films]),
      ];
      await discover.refreshIfStale(maxAge: Duration.zero);
      for (var i = 0; i < 80 && projection.isProjecting; i++) {
        await Future<void>.value();
      }
      await tester.pumpAndSettle();

      expect(tester.getTopLeft(tile(seventh)).dx, moreOrLessEquals(xBefore, epsilon: 0.5));
      expect(tester.state<TvContentFeedState>(find.byType(TvContentFeed)).focusRestored(), isTrue);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'tvDiscoveryTile_$seventh');
    });

    testWidgets('an unscrolled rail that is not being looked at shows the new title', (tester) async {
      final films = [for (var i = 0; i < 12; i++) _film('tp$i', title: 'Film $i')];
      await boot(tester, hubs: [_hub('recent', 'Recently Added', films)]);
      Finder tile(String groupId) =>
          find.byWidgetPredicate((w) => w is TvExpandableMediaTile && w.group.groupId == groupId);
      final firstX = tester.getTopLeft(tile(rows(tester).single.hub.groups.first.groupId)).dx;

      aggregation.hubs = [
        _hub('recent', 'Recently Added', [_film('brand-new', title: 'Brand New'), ...films]),
      ];
      await discover.refreshIfStale(maxAge: Duration.zero);
      for (var i = 0; i < 80 && projection.isProjecting; i++) {
        await Future<void>.value();
      }
      await tester.pumpAndSettle();

      final newGroup = rows(tester).single.hub.groups.first.groupId;
      expect(tester.getTopLeft(tile(newGroup)).dx, moreOrLessEquals(firstX, epsilon: 0.5), reason: 'first in view');
    });

    testWidgets('rows keep their own state identity across a re-projection', (tester) async {
      await boot(
        tester,
        latestMovies: twoRecentFilms(),
        hubs: [
          _hub('top-picks', 'Top Picks', [_film('tp1', title: 'Quarry Road')]),
        ],
      );

      final keysBefore = [for (final row in rows(tester)) row.railKey];
      // A rebuild with the same projection must not hand a row a different key
      // — that is what would remount its `TvDiscoveryRailState` and lose its
      // focus nodes and scroll offset.
      await tester.pump();
      final keysAfter = [for (final row in rows(tester)) row.railKey];
      expect(keysAfter, keysBefore);
      expect(keysBefore.toSet(), hasLength(keysBefore.length), reason: 'no two rows may share a GlobalKey');
      expect(rows(tester).map((r) => r.railKey), everyElement(isA<GlobalKey<TvDiscoveryRailState>>()));
    });
  });

  group('LAND4: a vertical step on Home arrives at the column it left from', () {
    List<MediaItem> films(String prefix, int count) => [
      for (var i = 0; i < count; i++) _film('$prefix$i', title: '$prefix $i'),
    ];

    Future<void> bootTwoRows(WidgetTester tester) => boot(
      tester,
      hubs: [_hub('top-picks', 'Top Picks', films('tp', 10)), _hub('hidden-gems', 'Hidden Gems', films('hg', 10))],
    );

    String? focusedTile() {
      final label = FocusManager.instance.primaryFocus?.debugLabel;
      const prefix = 'tvDiscoveryTile_';
      return label != null && label.startsWith(prefix) ? label.substring(prefix.length) : null;
    }

    testWidgets('DOWN out of a walked row lands under the card it left', (tester) async {
      await bootTwoRows(tester);
      final feedRows = rows(tester);
      expect(feedRows, hasLength(2), reason: 'sanity: two stacked rows');

      tileNode(tester, feedRows.first.hub.groups.first.groupId).requestFocus();
      await tester.pumpAndSettle();
      for (var i = 0; i < 4; i++) {
        await press(tester, LogicalKeyboardKey.arrowRight);
      }
      await tester.pumpAndSettle();
      expect(focusedTile(), feedRows.first.hub.groups[4].groupId);

      await press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(focusedTile(), feedRows.last.hub.groups[4].groupId);
    });

    testWidgets('the row below may remember where it was left, but it does not decide', (tester) async {
      // The negative control at feed level: a row's scroll offset is its
      // memory, and geometry read that memory as a destination.
      await bootTwoRows(tester);
      final feedRows = rows(tester);

      tileNode(tester, feedRows.last.hub.groups.first.groupId).requestFocus();
      await tester.pumpAndSettle();
      for (var i = 0; i < 8; i++) {
        await press(tester, LogicalKeyboardKey.arrowRight);
      }
      await tester.pumpAndSettle();
      expect(focusedTile(), feedRows.last.hub.groups[8].groupId, reason: 'sanity: the lower row is parked far right');

      tileNode(tester, feedRows.first.hub.groups[1].groupId).requestFocus();
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();

      expect(focusedTile(), feedRows.last.hub.groups[1].groupId);
    });

    testWidgets('UP out of the top row still reaches the hero', (tester) async {
      // The edge the stack deliberately does not own: above the first row is
      // the billboard, and hoofdstuk 7.3 sends UP back to its last-used CTA.
      await bootTwoRows(tester);
      final feedRows = rows(tester);

      tileNode(tester, feedRows.first.hub.groups[3].groupId).requestFocus();
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();

      expect(focusedTile(), isNull, reason: 'the focus left the rows');
      expect(FocusManager.instance.primaryFocus?.debugLabel, isNot(startsWith('tvDiscoveryTile_')));
    });
  });

  group('Verder kijken: Meer info opens the title, Select keeps its own behaviour', () {
    late List<TvNestedRoute> opened;

    late _PlayerSpy players;

    Future<void> bootRow(WidgetTester tester, MediaItem item, {LocalLibraryProvider? local}) async {
      opened = [];
      players = _PlayerSpy();
      Future<Object?> capture(TvNestedRoute route) async {
        opened.add(route);
        return null;
      }

      tvContentRouteRegistry.attach(capture);
      addTearDown(() => tvContentRouteRegistry.detach(capture));
      addTearDown(SelectKeyUpSuppressor.clearSuppression);
      final profile = _NoActiveProfile();
      addTearDown(profile.dispose);
      await boot(
        tester,
        latestMovies: twoRecentFilms(),
        onDeck: [item],
        observers: [players],
        extraProviders: () => [
          ChangeNotifierProvider<ActiveProfileProvider>.value(value: profile),
          ChangeNotifierProvider<DownloadProvider>(create: (_) => _NoDownloads()),
          ChangeNotifierProvider<OfflineWatchSyncService>(create: (_) => _NoOfflineSync()),
          if (local != null) ChangeNotifierProvider<LocalLibraryProvider>.value(value: local),
        ],
      );
      // The defaults, spelled out: both settings say "play".
      final settings = SettingsService.instance;
      expect(settings.read(SettingsService.episodeAction), EpisodeAction.play);
      expect(settings.read(SettingsService.continueWatchingAction), ContinueWatchingAction.play);
      tileNode(tester, rows(tester).first.hub.groups.single.groupId).requestFocus();
      await tester.pump();
      SelectKeyUpSuppressor.clearSuppression();
    }

    // Bounded on purpose: a player opened by mistake never settles, and that
    // has to fail this group rather than hang it.
    Future<void> pumpRoute(WidgetTester tester) async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    MediaDetailScreen detail(WidgetTester tester) =>
        opened.single.builder(tester.element(find.byType(TvContentFeed))) as MediaDetailScreen;

    VideoPlayerScreen player(WidgetTester tester) =>
        (players.pushed.single as PageRoute<dynamic>).buildPage(
              tester.element(find.byType(TvContentFeed)),
              kAlwaysCompleteAnimation,
              kAlwaysDismissedAnimation,
            )
            as VideoPlayerScreen;

    testWidgets('More info on an episode opens its series, and Back returns to the card', (tester) async {
      await bootRow(tester, _episode('e1', show: 'Harbourlight', season: 2, episode: 4));
      final row = rows(tester).first.hub;

      await holdSelect(tester);
      expect(opened, isEmpty, reason: 'the long press only opens the menu');
      await activateByLabel(tester, t.tvContextMenu.moreInfo);
      await pumpRoute(tester);

      expect(opened, hasLength(1), reason: 'More info must open a page, not the player');
      expect(detail(tester).metadata.id, 'show-harbourlight');
      expect(detail(tester).initialEpisodeId, 'e1');

      // The shell hands this target back on pop. Without the row in it the
      // feed cannot tell which rail the card sits in.
      expect(opened.single.restoreTarget?.containerId, row.hubId);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      final feed = tester.state<TvContentFeedState>(find.byType(TvContentFeed));
      expect(feed.restoreTvFocus(opened.single.restoreTarget!), isTrue);
      await tester.pump();
      expect(tileNode(tester, row.groups.single.groupId).hasFocus, isTrue);
    });

    void onAndroidTv() {
      TvDetectionService.debugSetAppleTVOverride(false);
      TvDetectionService.debugSetTVOverride(true);
      addTearDown(() {
        TvDetectionService.debugSetTVOverride(null);
        TvDetectionService.debugSetAppleTVOverride(true);
      });
    }

    for (final appleTv in [true, false]) {
      testWidgets('More info on a film opens its detail page (${appleTv ? 'Apple TV' : 'Android TV'})', (tester) async {
        if (!appleTv) onAndroidTv();
        await bootRow(tester, _film('dune-nas', title: 'Dune').copyWith(viewOffsetMs: 600000));
        await holdSelect(tester);
        await activateByLabel(tester, t.tvContextMenu.moreInfo);
        await pumpRoute(tester);
        expect(players.pushed, isEmpty);
        expect(detail(tester).metadata.id, 'dune-nas');
      });
    }

    // DEC-232: both TVs, films only, at the saved position.
    for (final (backend, appleTv) in [
      for (final backend in MediaBackend.values) ...[(backend, true), (backend, false)],
    ]) {
      final tv = appleTv ? 'Apple TV' : 'Android TV';
      testWidgets('a short Select on a film plays it from its saved position (${backend.id}, $tv)', (tester) async {
        if (!appleTv) onAndroidTv();
        await bootRow(
          tester,
          _film('dune', title: 'Dune', serverId: 'home', backend: backend).copyWith(viewOffsetMs: 600000),
        );
        final home = _FakeClient(serverId: 'home', backend: backend);
        // Watched further elsewhere: the start asks the server, as any other.
        home.fetchItemResult['dune'] = _film(
          'dune',
          title: 'Dune',
          serverId: 'home',
          backend: backend,
        ).copyWith(viewOffsetMs: 900000);
        manager.debugRegisterClientForTesting(home);
        await press(tester, LogicalKeyboardKey.select);
        await pumpRoute(tester);
        expect(opened, isEmpty, reason: 'the player, not a page');
        expect(player(tester).metadata.id, 'dune');
        expect(player(tester).metadata.viewOffsetMs, 900000);
        expect(players.pushed, hasLength(1));
      });
    }

    testWidgets('a second quick Select on a film opens no second player', (tester) async {
      await bootRow(tester, _film('dune-nas', title: 'Dune').copyWith(viewOffsetMs: 600000));
      final gate = fakeClient('nas').fetchGate = Completer<void>();
      await press(tester, LogicalKeyboardKey.select);
      await press(tester, LogicalKeyboardKey.select);
      await pumpRoute(tester);
      expect(players.pushed, isEmpty, reason: 'both presses fell while the server was thinking');
      gate.complete();
      await pumpRoute(tester);
      expect(players.pushed, hasLength(1));
    });

    for (final appleTv in [true, false]) {
      testWidgets('the Continue Watching setting "details" still opens the film page '
          '(${appleTv ? 'Apple TV' : 'Android TV'})', (tester) async {
        if (!appleTv) onAndroidTv();
        await bootRow(tester, _film('dune-nas', title: 'Dune').copyWith(viewOffsetMs: 600000));
        await SettingsService.instance.write(SettingsService.continueWatchingAction, ContinueWatchingAction.details);
        await press(tester, LogicalKeyboardKey.select);
        await pumpRoute(tester);
        expect(players.pushed, isEmpty);
        expect(detail(tester).metadata.id, 'dune-nas');
      });
    }

    /// Puts [items] in the row and the remote on the card at [index].
    Future<void> bootCards(WidgetTester tester, List<MediaItem> items, {int index = 0}) async {
      await bootRow(tester, items.first);
      aggregation.onDeck = items;
      await discover.load();
      await pumpRoute(tester);
      tileNode(tester, rows(tester).first.hub.groups[index].groupId).requestFocus();
      await tester.pump();
      SelectKeyUpSuppressor.clearSuppression();
    }

    // CW-FOCUS2: a title watched to the end leaves the row while the player is
    // open. Episodes and Android TV run the same code.
    MediaItem film(String id) => _film(id, title: 'Film $id').copyWith(viewOffsetMs: 600000);
    MediaItem show(String id) => _episode(id, show: 'Show$id', season: 1, episode: 1);
    for (final (name, appleTv, item) in [
      ('a film', true, film),
      ('an episode', true, show),
      ('an episode on Android TV', false, show),
    ]) {
      for (final (what, ids, at, next) in [
        ('first card', ['a', 'b', 'c'], 0, 'b'),
        ('middle card', ['a', 'b', 'c'], 1, 'c'),
        ('last card', ['a', 'b', 'c'], 2, 'b'),
        ('only card', ['a'], 0, null),
      ]) {
        testWidgets('back from $name watched to the end, $what: the ring is on what is nearest', (tester) async {
          if (!appleTv) {
            TvDetectionService.debugSetAppleTVOverride(false);
            TvDetectionService.debugSetTVOverride(true);
            addTearDown(() {
              TvDetectionService.debugSetTVOverride(null);
              TvDetectionService.debugSetAppleTVOverride(true);
            });
          }
          debugVideoPlayerStandIn = (_) => const Scaffold(body: Focus(autofocus: true, child: Text('PLAYER')));
          addTearDown(() => debugVideoPlayerStandIn = null);
          final items = [for (final id in ids) item(id)];
          await bootCards(tester, items, index: at);
          await press(tester, LogicalKeyboardKey.select);
          await pumpRoute(tester);
          expect(find.text('PLAYER'), findsOneWidget);

          aggregation.onDeck = [...items]..removeAt(at);
          await discover.load();
          await pumpRoute(tester);
          tester.state<NavigatorState>(find.byType(Navigator).first).pop(true);
          await pumpRoute(tester);

          expect(find.text('PLAYER'), findsNothing);
          final row = rows(tester).first.hub.groups;
          final expected = next == null
              ? row.first.groupId
              : row.firstWhere((g) => g.representativeSource.item.id == next).groupId;
          expect(tileNode(tester, expected).hasPrimaryFocus, isTrue);
          players.pushed.clear();
          opened.clear();
          await press(tester, LogicalKeyboardKey.select);
          await pumpRoute(tester);
          expect(players.pushed.length + opened.length, 1, reason: 'OK does something again');
        });
      }
    }

    testWidgets('back from a film that stays in the row: the ring is on its own card', (tester) async {
      debugVideoPlayerStandIn = (_) => const Scaffold(body: Focus(autofocus: true, child: Text('PLAYER')));
      addTearDown(() => debugVideoPlayerStandIn = null);
      await bootCards(tester, [film('a'), film('b'), film('c')], index: 1);
      final card = rows(tester).first.hub.groups[1].groupId;
      await press(tester, LogicalKeyboardKey.select);
      await pumpRoute(tester);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop(true);
      await pumpRoute(tester);
      expect(tileNode(tester, card).hasPrimaryFocus, isTrue);
    });

    // One film on two servers: one card, two sources.
    List<MediaItem> onTwoServers() => [
      _film('dune-nas', title: 'Dune').copyWith(viewOffsetMs: 600000, guid: 'plex://movie/dune'),
      _film('dune-attic', title: 'Dune', serverId: 'attic').copyWith(viewOffsetMs: 100000, guid: 'plex://movie/dune'),
    ];

    testWidgets('a film on two servers asks where to play', (tester) async {
      await bootCards(tester, onTwoServers());
      expect(rows(tester).first.hub.groups.single.sources, hasLength(2));
      await press(tester, LogicalKeyboardKey.select);
      await pumpRoute(tester);
      expect(find.text(t.sourcePicker.playTitle), findsOneWidget);
      expect(players.pushed, isEmpty);
      expect(opened, isEmpty);
    });

    testWidgets('a film on two servers plays from the other one when its own is gone', (tester) async {
      await bootCards(tester, onTwoServers());
      final own = rows(tester).first.hub.groups.single.representativeSource;
      manager.updateServerStatus(own.serverId, false);
      await tester.pump();
      await press(tester, LogicalKeyboardKey.select);
      await pumpRoute(tester);
      expect(opened, isEmpty);
      expect(player(tester).metadata.id, own.item.id == 'dune-nas' ? 'dune-attic' : 'dune-nas');
    });

    testWidgets('with the setting "details" the picker asks for the page, not the player', (tester) async {
      await bootCards(tester, onTwoServers());
      await SettingsService.instance.write(SettingsService.continueWatchingAction, ContinueWatchingAction.details);
      await press(tester, LogicalKeyboardKey.select);
      await pumpRoute(tester);
      expect(find.text(t.sourcePicker.detailsTitle), findsOneWidget);
      expect(find.text(t.sourcePicker.playTitle), findsNothing);
    });

    testWidgets('a film outside Verder kijken still opens its page on a short Select', (tester) async {
      await bootRow(tester, _film('dune-nas', title: 'Dune').copyWith(viewOffsetMs: 600000));
      final other = rows(tester)[1].hub.groups.firstWhere((g) => g.representativeSource.item.title == 'Arrival');
      tileNode(tester, other.groupId).requestFocus();
      await tester.pump();
      await press(tester, LogicalKeyboardKey.select);
      await pumpRoute(tester);
      expect(players.pushed, isEmpty);
      expect(detail(tester).metadata.id, 'arrival-nas');
    });

    testWidgets('a film whose copy is on this device still opens its page when the server is gone', (tester) async {
      final film = _film('dune-nas', title: 'Dune').copyWith(viewOffsetMs: 600000, libraryId: 'films');
      final root = Directory.systemTemp.createTempSync('pleya-verder-kijken-');
      final local = (await tester.runAsync(() => _localCopyOf(film, root)))!;
      addTearDown(() async {
        local.dispose();
        await tester.runAsync(() => local.pendingStoreWrites);
        root.deleteSync(recursive: true);
      });
      await bootRow(tester, film, local: local);
      manager.updateServerStatus(ServerId('nas'), false);
      await tester.pump();
      await press(tester, LogicalKeyboardKey.select);
      await pumpRoute(tester);
      expect(players.pushed, isEmpty);
      expect(detail(tester).metadata.id, 'dune-nas');
      expect(detail(tester).isOffline, isTrue);
    });

    testWidgets('a short Select on an episode still follows the Episode Action setting', (tester) async {
      await bootRow(tester, _episode('e1', show: 'Harbourlight', season: 2, episode: 4));
      // Opposite values, so the test can tell which of the two is read.
      await SettingsService.instance.write(SettingsService.episodeAction, EpisodeAction.details);
      await press(tester, LogicalKeyboardKey.select);
      await pumpRoute(tester);
      expect(opened, hasLength(1), reason: 'a page, not the player');
      expect(detail(tester).metadata.id, 'show-harbourlight');
    });
  });

  group('Verder kijken: the ring stays on its card when a second server comes or goes', () {
    MediaItem episode(String id, String show, int viewed, {String server = 'nas', String? guid}) => _episode(
      id,
      show: show,
      season: 1,
      episode: 2,
    ).copyWith(serverId: server, serverName: server, guid: guid, lastViewedAt: viewed);
    const numbers = {
      'show-harbourlight': ExternalIds(imdb: 'tt1', tmdb: 11),
      'show-tidewater': ExternalIds(imdb: 'tt2', tmdb: 12),
      'show-wintering': ExternalIds(imdb: 'tt4', tmdb: 14),
    };

    for (final guid in [null, 'plex://episode/zz']) {
      final own = [
        episode('e1', 'Harbourlight', 300, guid: guid == null ? null : '${guid}1'),
        episode('e2', 'Tidewater', 200, guid: guid == null ? null : '${guid}2'),
      ];
      final withOther = [...own, episode('x1', 'Wintering', 50, server: 'attic')];
      for (final (name, before, after) in [('joins', own, withOther), ('leaves', withOther, own)]) {
        testWidgets('a second server $name, card guid $guid', (tester) async {
          await boot(tester, latestMovies: twoRecentFilms(), onDeck: before, externalIds: numbers);
          final row = rows(tester).first.hub;
          final card = row.groups[1].groupId;
          tileNode(tester, card).requestFocus();
          await tester.pumpAndSettle();

          aggregation.onDeck = after;
          await discover.refreshContinueWatching();
          for (var i = 0; i < 80; i++) {
            await Future<void>.value();
          }
          await tester.pumpAndSettle();

          final groups = rows(tester).first.hub.groups;
          expect(groups, hasLength(after.length), reason: 'the row did change');
          expect(groups[1].sources.single.item.id, 'e2');
          expect(FocusManager.instance.primaryFocus, tileNode(tester, groups[1].groupId));

          // And the way back from a page opened before the change.
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pump();
          final feed = tester.state<TvContentFeedState>(find.byType(TvContentFeed));
          expect(feed.restoreTvFocus(TvFocusRestoreTarget(itemId: card, containerId: row.hubId)), isTrue);
          await tester.pump();
          expect(tileNode(tester, groups[1].groupId).hasFocus, isTrue);
        });
      }
    }

    testWidgets('the row answers with the other server\'s copy of the same card', (tester) async {
      final first = episode('e1', 'Harbourlight', 300);
      await boot(
        tester,
        latestMovies: twoRecentFilms(),
        onDeck: [first, episode('e2', 'Tidewater', 200)],
        externalIds: numbers,
      );
      final card = rows(tester).first.hub.groups[1].groupId;
      tileNode(tester, card).requestFocus();
      await tester.pumpAndSettle();

      // What the real aggregation records when it folds the two copies.
      aggregation.continueWatchingCardIds.assign([
        ['attic:x2', 'nas:e2'],
      ]);
      aggregation.onDeck = [first, episode('x2', 'Tidewater', 250, server: 'attic')];
      await discover.refreshContinueWatching();
      for (var i = 0; i < 80; i++) {
        await Future<void>.value();
      }
      await tester.pumpAndSettle();

      final groups = rows(tester).first.hub.groups;
      expect(groups[1].sources.single.sourceKey, 'attic:x2');
      expect(FocusManager.instance.primaryFocus, tileNode(tester, groups[1].groupId));
    });
  });

  group('Verder kijken: a card that goes hands the ring on', () {
    MediaItem episode(String id, String show, int viewed, {String server = 'nas'}) => _episode(
      id,
      show: show,
      season: 1,
      episode: 2,
    ).copyWith(serverId: server, serverName: server, lastViewedAt: viewed);
    final a = episode('a', 'Harbourlight', 300);
    final b = episode('b', 'Tidewater', 200);
    final c = episode('c', 'Quarry', 100);

    Future<void> refresh(WidgetTester tester, List<MediaItem> deck) async {
      aggregation.onDeck = deck;
      await discover.refreshContinueWatching();
      for (var i = 0; i < 80; i++) {
        await Future<void>.value();
      }
      await tester.pumpAndSettle();
    }

    UnifiedMediaHub cards(WidgetTester tester) => rows(tester).first.hub;
    UnifiedMediaGroup card(WidgetTester tester, String itemId) =>
        cards(tester).groups.firstWhere((g) => g.sources.any((s) => s.item.id == itemId));
    void expectRingOn(WidgetTester tester, String itemId) =>
        expect(FocusManager.instance.primaryFocus, tileNode(tester, card(tester, itemId).groupId));
    Future<String> stand(WidgetTester tester, String itemId) async {
      final id = card(tester, itemId).groupId;
      tileNode(tester, id).requestFocus();
      await tester.pumpAndSettle();
      return id;
    }

    // One series, two servers, two titles. The first answer has no numbers, so
    // the row opens with two cards; the next refresh proves they are one.
    for (final otherViewed in [150, 250]) {
      for (final on in ['b', 'x']) {
        testWidgets('two cards become one, ring on $on, other copy viewed at $otherViewed', (tester) async {
          final x = episode('x', 'Wintering', otherViewed, server: 'attic');
          final numbers = <String, ExternalIds>{
            'numbered-b': const ExternalIds(tmdb: 7),
            'numbered-x': const ExternalIds(tmdb: 7),
          };
          await boot(tester, latestMovies: twoRecentFilms(), onDeck: [a, b, x, c], externalIds: numbers);
          expect(cards(tester).groups, hasLength(4));
          final old = await stand(tester, on);

          await refresh(tester, [
            a,
            b.copyWith(grandparentId: 'numbered-b'),
            x.copyWith(grandparentId: 'numbered-x'),
            c,
          ]);
          expect(cards(tester).groups, hasLength(3));
          expect(card(tester, 'b').groupId, card(tester, 'x').groupId);
          expectRingOn(tester, on);

          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pump();
          final feed = tester.state<TvContentFeedState>(find.byType(TvContentFeed));
          expect(feed.restoreTvFocus(TvFocusRestoreTarget(itemId: old, containerId: cards(tester).hubId)), isTrue);
          await tester.pumpAndSettle();
          expectRingOn(tester, on);
        });
      }
    }

    testWidgets('two cards become one and the row only names the other server\'s copy', (tester) async {
      final x = episode('x', 'Wintering', 350, server: 'attic');
      await boot(tester, latestMovies: twoRecentFilms(), onDeck: [x, a, b, c]);
      await stand(tester, 'b');
      // What the real aggregation records when it folds the two.
      aggregation.continueWatchingCardIds.assign([
        ['attic:x', 'nas:b'],
      ]);
      await refresh(tester, [x, a, c]);
      expectRingOn(tester, 'x');
    });

    for (final (gone, next) in [('b', 'c'), ('c', 'b')]) {
      testWidgets('card $gone simply leaves: the ring goes to $next, and RIGHT stays in the row', (tester) async {
        await boot(tester, latestMovies: twoRecentFilms(), onDeck: [a, b, c]);
        await stand(tester, gone);
        await refresh(tester, [
          for (final item in [a, b, c])
            if (item.id != gone) item,
        ]);
        expectRingOn(tester, next);
        await press(tester, LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        expectRingOn(tester, 'a');
      });
    }

    testWidgets('the last card leaves: the ring goes to the next row', (tester) async {
      await boot(tester, latestMovies: twoRecentFilms(), onDeck: [a]);
      await stand(tester, 'a');
      final below = rows(tester)[1].hub.groups.first.groupId;
      await refresh(tester, const []);
      expect(rows(tester).first.hub.groups.first.groupId, below, reason: 'the row is gone');
      expect(FocusManager.instance.primaryFocus, tileNode(tester, below));
    });

    testWidgets('a rail nobody stands on does not take the focus: the hero keeps it', (tester) async {
      await boot(tester, latestMovies: twoRecentFilms(), onDeck: [a, b, c]);
      await stand(tester, 'b');
      heroNode(tester, 'tvHeroPlay').requestFocus();
      await tester.pumpAndSettle();
      await refresh(tester, [a, c]);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'tvHeroPlay');
      await refresh(tester, const []);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'tvHeroPlay');
    });

    for (final (name, left, landsOn) in [
      ('one card', ['a', 'c'], 'c'),
      ('the whole row', <String>[], null),
    ]) {
      testWidgets('the menu keeps the focus while $name leaves, and hands it on when it closes', (tester) async {
        addTearDown(SelectKeyUpSuppressor.clearSuppression);
        await boot(tester, latestMovies: twoRecentFilms(), onDeck: [a, b, c]);
        await stand(tester, 'b');
        SelectKeyUpSuppressor.clearSuppression();
        await holdSelect(tester);
        final info = Focus.maybeOf(tester.element(find.text(t.tvContextMenu.moreInfo)), scopeOk: true)!..requestFocus();
        await tester.pumpAndSettle();

        await refresh(tester, [
          for (final item in [a, b, c])
            if (left.contains(item.id)) item,
        ]);
        expect(FocusManager.instance.primaryFocus, info);

        Navigator.of(tester.element(find.text(t.tvContextMenu.moreInfo))).pop();
        await tester.pumpAndSettle();
        expect(find.text(t.tvContextMenu.moreInfo), findsNothing);
        landsOn == null
            ? expect(FocusManager.instance.primaryFocus, tileNode(tester, rows(tester).first.hub.groups.first.groupId))
            : expectRingOn(tester, landsOn);
      });
    }

    testWidgets('a page over Home keeps the focus, and Back lands on the neighbour', (tester) async {
      await boot(tester, latestMovies: twoRecentFilms(), onDeck: [a, b, c]);
      final old = await stand(tester, 'b');
      final row = cards(tester).hubId;
      final feed = tester.state<TvContentFeedState>(find.byType(TvContentFeed));
      final page = FocusNode(debugLabel: 'page');
      addTearDown(page.dispose);
      unawaited(
        Navigator.of(feed.context).push(
          MaterialPageRoute<void>(
            builder: (_) => Focus(focusNode: page, autofocus: true, child: const SizedBox()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(page.hasPrimaryFocus, isTrue);

      // Twice: the neighbour that took its place leaves as well.
      final d = episode('d', 'Longline', 50);
      await refresh(tester, [a, c, d]);
      await refresh(tester, [a, d]);
      expect(page.hasPrimaryFocus, isTrue);

      Navigator.of(page.context!).pop();
      await tester.pumpAndSettle();
      expect(feed.restoreTvFocus(TvFocusRestoreTarget(itemId: old, containerId: row)), isTrue);
      await tester.pumpAndSettle();
      expectRingOn(tester, 'd');
    });

    // A page that is still loading has nothing to focus, so the focus is on
    // its scope and not on a control.
    for (final (name, left) in [
      ('one card', ['a', 'c']),
      ('the whole row', <String>[]),
    ]) {
      for (final material in [true, false]) {
        for (final frames in [0, 1, 3, 40]) {
          testWidgets('a page with nothing to focus (material $material, $frames frames) keeps it: $name leaves', (
            tester,
          ) async {
            await boot(tester, latestMovies: twoRecentFilms(), onDeck: [a, b, c]);
            await stand(tester, 'b');
            final feed = tester.element(find.byType(TvContentFeed));
            unawaited(
              Navigator.of(feed).push(
                material
                    ? MaterialPageRoute<void>(builder: (_) => const Text('loading'))
                    : PageRouteBuilder<void>(opaque: false, pageBuilder: (_, _, _) => const Text('loading')),
              ),
            );
            for (var i = 0; i < frames; i++) {
              await tester.pump(const Duration(milliseconds: 16));
            }
            await refresh(tester, [
              for (final item in [a, b, c])
                if (left.contains(item.id)) item,
            ]);
            final focus = FocusManager.instance.primaryFocus;
            expect(focus is FocusScopeNode, isTrue, reason: 'no control in Home took it: $focus');
          });
        }
      }
    }

    // What a nested page does to Home (`TvNestedSurface`), in one route.
    testWidgets('a nested page over Home keeps the focus: nothing is handed on, not even to the navigation', (
      tester,
    ) async {
      final covered = ValueNotifier(false);
      addTearDown(covered.dispose);
      var toNavigation = 0;
      await boot(
        tester,
        onDeck: [a],
        home: ValueListenableBuilder(
          valueListenable: covered,
          builder: (_, value, child) => ExcludeFocus(excluding: value, child: child!),
          child: TvContentFeed(onNavigateUp: () => toNavigation++),
        ),
      );
      await stand(tester, 'a');
      aggregation.onDeck = const [];
      await discover.refreshContinueWatching();
      covered.value = true;
      for (var i = 0; i < 80; i++) {
        await Future<void>.value();
      }
      await tester.pumpAndSettle();
      expect(find.byType(TvDiscoveryRail), findsNothing);
      expect(toNavigation, 0);
    });

    testWidgets('the last row leaves: the ring goes to the navigation, not to a control that is gone', (tester) async {
      final nav = FocusNode(debugLabel: 'nav');
      addTearDown(nav.dispose);
      await boot(
        tester,
        onDeck: [a],
        home: Column(
          children: [
            Focus(focusNode: nav, child: const SizedBox(width: 10, height: 10)),
            Expanded(child: TvContentFeed(onNavigateUp: nav.requestFocus)),
          ],
        ),
      );
      await stand(tester, 'a');
      await refresh(tester, const []);
      expect(find.byType(TvDiscoveryRail), findsNothing);
      expect(nav.hasPrimaryFocus, isTrue, reason: '${FocusManager.instance.primaryFocus}');
    });
  });

  group('hoofdstuk 23\'s menu reacts on every row, not only Continue Watching', () {
    testWidgets('Latest shows and recommendations follow the series on its own server', (tester) async {
      final show = MediaItem(
        id: 's1',
        backend: MediaBackend.plex,
        kind: MediaKind.show,
        title: 'The Bear',
        serverId: 'nas',
        leafCount: 3,
        viewedLeafCount: 0,
      );
      await boot(
        tester,
        latestShows: [show],
        hubs: [
          _hub('top-picks', 'Top Picks', [show], type: 'show'),
        ],
        extraProviders: () => [ChangeNotifierProvider(create: (_) => WatchStateStore())],
      );
      expect(rows(tester).first.hub.title, t.discover.latestShows);
      WatchStateNotifier().notifyWatched(item: show.copyWith(serverId: 'attic'));
      await tester.pumpAndSettle();
      expect(find.byType(TvWatchedTick), findsNothing);
      for (final watched in [true, false]) {
        WatchStateNotifier().notifyWatched(item: show, isNowWatched: watched);
        await tester.pumpAndSettle();
        expect(find.byType(TvWatchedTick), findsNWidgets(watched ? 2 : 0));
        for (final card in tester.widgetList<TvExpandableMediaTile>(find.byType(TvExpandableMediaTile))) {
          expect(card.group.representativeSource.item.viewedLeafCount, watched ? 3 : 0);
        }
      }
    });

    testWidgets('Recently Released: long Select updates both rows despite stale reads', (tester) async {
      final movie = twoRecentFilms().first;
      await boot(
        tester,
        latestMovies: [movie],
        hubs: [
          _hub('top-picks', 'Top Picks', [movie]),
        ],
        extraProviders: () => [ChangeNotifierProvider(create: (_) => WatchStateStore())],
      );
      addTearDown(SelectKeyUpSuppressor.clearSuppression);
      final client = fakeClient('nas');
      client.fetchItemResult[movie.id] = movie;
      final cards = find.byType(TvExpandableMediaTile);
      expect(cards, findsNWidgets(2));
      expect(rows(tester).first.hub.title, t.discover.recentlyReleased);
      final node = tester.widget<TvExpandableMediaTile>(cards.first).focusNode!;

      Future<void> choose(bool watched) async {
        node.requestFocus();
        await tester.pumpAndSettle();
        SelectKeyUpSuppressor.clearSuppression();
        await holdSelect(tester);
        final label = watched ? t.mediaMenu.markAsWatched : t.mediaMenu.markAsUnwatched;
        expect(find.text(label), findsOneWidget);
        expect(find.text(watched ? t.mediaMenu.markAsUnwatched : t.mediaMenu.markAsWatched), findsNothing);
        await activateByLabel(tester, label);
        await tester.pumpAndSettle();
      }

      void check(bool watched) {
        expect(cards, findsNWidgets(2));
        expect(find.byType(TvWatchedTick), findsNWidgets(watched ? 2 : 0));
        expect(heroGroup(tester).watchState.isWatched, watched);
        for (final card in tester.widgetList<TvExpandableMediaTile>(cards)) {
          expect(card.group.watchState.isWatched, watched);
          expect(card.semanticLabel.contains(t.unifiedCatalog.semantics.watched), watched);
          expect(card.group.representativeSource.item.isWatched, watched);
        }
        expect(tester.widget<TvExpandableMediaTile>(cards.first).focusNode, same(node));
      }

      check(false);
      for (final watched in [true, false]) {
        client.denyMark = true;
        await choose(watched);
        check(!watched);
        client.denyMark = false;
        client.markGate = Completer<void>();
        await choose(watched);
        check(!watched);
        node.requestFocus();
        await tester.pumpAndSettle();
        SelectKeyUpSuppressor.clearSuppression();
        await holdSelect(tester);
        final before = watched ? t.mediaMenu.markAsWatched : t.mediaMenu.markAsUnwatched;
        final after = watched ? t.mediaMenu.markAsUnwatched : t.mediaMenu.markAsWatched;
        final focus = Focus.of(tester.element(find.text(before)));
        focus.requestFocus();
        await tester.pump();
        expect(focus.hasPrimaryFocus, isTrue);
        client.markGate!.complete();
        await tester.pumpAndSettle();
        expect(find.text(before), findsNothing);
        expect(find.text(after), findsOneWidget);
        expect(focus.hasPrimaryFocus, isTrue);
        Navigator.of(tester.element(find.text(after))).pop();
        await tester.pumpAndSettle();
        check(watched);
        client.fetchItemResult[movie.id] = movie.withWatchedFlag(watched);
      }
      expect(client.markWatchedCalls, [movie.id, movie.id]);
      expect(client.markUnwatchedCalls, [movie.id, movie.id]);
      noticeController.debugReset();
    });

    testWidgets('marking a hub-row title watched updates that exact card', (tester) async {
      final movie = _film('dune-nas', title: 'Dune', releasedAt: '2024-01-01');
      await boot(
        tester,
        hubs: [
          _hub('top-picks', 'Top Picks', [movie]),
        ],
      );
      addTearDown(SelectKeyUpSuppressor.clearSuppression);

      final groupId = rows(tester).single.hub.groups.single.groupId;
      expect(rows(tester).single.hub.groups.single.watchState.isWatched, isFalse, reason: 'starts unwatched');

      // What the server answers once `markWatched` has actually landed —
      // proof the refresh this test is about really asked for it, not just
      // that a write happened somewhere.
      fakeClient('nas').fetchItemResult['dune-nas'] = movie.withWatchedFlag(true);

      tileNode(tester, groupId).requestFocus();
      await tester.pump();
      SelectKeyUpSuppressor.clearSuppression();
      await holdSelect(tester);
      expect(find.text(t.mediaMenu.markAsWatched), findsOneWidget, reason: 'the long press must open the menu');

      await activateByLabel(tester, t.mediaMenu.markAsWatched);
      // The write, the notify and the incremental refetch are all async;
      // settle every microtask/timer this scenario schedules.
      await tester.pumpAndSettle();

      expect(fakeClient('nas').markWatchedCalls, contains('dune-nas'), reason: 'the write itself must still happen');
      expect(
        fakeClient('nas').fetchItemCalls,
        contains('dune-nas'),
        reason:
            'onChanged must ask DiscoverProvider to refresh this exact item — '
            'refreshContinueWatching() never refetches hubs, so without this '
            'call nothing on this row ever asks the server again',
      );
      expect(
        rows(tester).single.hub.groups.single.watchState.isWatched,
        isTrue,
        reason: 'the card the user pressed menu on must show the mark it just made, not a stale badge',
      );
    });
  });
  group('HOME1 / DEC-095: the hero is full-bleed and the first rail peeks under it', () {
    Future<void> bootHome(WidgetTester tester) => boot(
      tester,
      latestMovies: twoRecentFilms(),
      hubs: [
        _hub('top-picks', 'Top Picks', [_film('tp1', title: 'Quarry Road'), _film('tp2', title: 'Arcade Midnight')]),
        _hub('hidden-gems', 'Hidden Gems', [_film('hg1', title: 'Wintering'), _film('hg2', title: 'Salt Flats')]),
        _hub('for-you', 'For You', [_film('fy1', title: 'Longline'), _film('fy2', title: 'Nightjar')]),
      ],
    );

    Rect feedRect(WidgetTester tester) => tester.getRect(find.byType(TvContentFeed));
    Rect headerRect(WidgetTester tester, String title) => tester.getRect(find.widgetWithText(TvSectionHeader, title));

    testWidgets('the billboard spans the feed edge to edge and at least its full height', (tester) async {
      await bootHome(tester);
      final feed = feedRect(tester);
      final card = tester.getRect(find.byType(TvHeroBillboardCard));
      expect(card.left, feed.left, reason: '9.2: the backdrop is full-bleed, no page inset on the left');
      expect(card.width, feed.width, reason: '9.2: the backdrop is full-bleed, no page inset on the right');
      expect(card.height, greaterThanOrEqualTo(feed.height), reason: '9.2: the backdrop covers the whole content box');
    });

    testWidgets('the landing shows the first rail label with its band only partly in view', (tester) async {
      await bootHome(tester);
      final feed = feedRect(tester);
      final header = tester.getRect(find.byType(TvSectionHeader).first);
      expect(header.bottom, lessThan(feed.bottom), reason: 'the label of the first rail is on screen');
      final tile = tester.getRect(find.byType(TvExpandableMediaTile).first);
      expect(tile.top, lessThan(feed.bottom), reason: 'the posters peek above the bottom edge');
      expect(tile.bottom, greaterThan(feed.bottom), reason: 'A1: the first rail is not fully in view on the landing');
    });

    testWidgets('DOWN out of the hero puts the first rail label under the top navigation', (tester) async {
      await bootHome(tester);
      heroNode(tester, 'tvHeroPlay').requestFocus();
      await tester.pump();
      await press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      final feed = feedRect(tester);
      // bootHome seeds no on-deck items, so the first row is Recently Released.
      final header = headerRect(tester, t.discover.recentlyReleased);
      expect(
        header.top - feed.top,
        closeTo(0, 1.0),
        reason: 'DEC-095 (3): no band is held open for the hero — the focused rail sits at the top',
      );
    });

    testWidgets('a focused row steps the backdrop back with a veil that stays fixed to the screen', (tester) async {
      await bootHome(tester);
      expect(tester.widget<TvHeroDimVeil>(find.byType(TvHeroDimVeil)).dim, 0, reason: 'nothing dims the landing');
      heroNode(tester, 'tvHeroPlay').requestFocus();
      await tester.pump();
      await press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(tester.widget<TvHeroDimVeil>(find.byType(TvHeroDimVeil)).dim, 1, reason: 'mockup 30 B: row focus dims');
      final feed = feedRect(tester);
      final veil = tester.getRect(find.byType(TvHeroDimVeil));
      expect(veil.top, feed.top, reason: 'the veil is screen-fixed while the picture scrolls under it');
      expect(veil.bottom, feed.bottom);
      final card = tester.getRect(find.byType(TvHeroBillboardCard));
      expect(card.top, lessThan(feed.top), reason: 'the picture itself did scroll with the list');
    });

    testWidgets('a rail deeper on the page anchors the same way, by the same rule', (tester) async {
      await bootHome(tester);
      final second = rows(tester)[2];
      tileNode(tester, second.hub.groups.first.groupId).requestFocus();
      await tester.pumpAndSettle();
      final feed = feedRect(tester);
      final header = headerRect(tester, second.hub.title);
      expect(
        header.top - feed.top,
        closeTo(0, 1.0),
        reason: 'DEC-095 (4): one anchor for every row, so the rail below the focused one is wholly on screen',
      );
    });
  });

  group('SYS-1d: a custom row\'s "Alle N" keeps the TV shell mounted', () {
    late TvNavigationCoordinator coordinator;
    late HomeLayoutProvider layout;
    late HomeCustomRowsProvider customRows;
    late _ImmediateRowLoader loader;
    late FocusMemoryTracker navNodes;
    late FocusScopeNode navScope;
    late FocusScopeNode contentScope;

    setUp(() {
      coordinator = TvNavigationCoordinator()..updateConditions(const TvNavConditions(hasLiveTv: false));
      navNodes = FocusMemoryTracker(debugLabelPrefix: 'sys1dNav');
      navScope = FocusScopeNode(debugLabel: 'nav');
      contentScope = FocusScopeNode(debugLabel: 'content');
    });

    tearDown(() {
      coordinator.dispose();
      layout.dispose();
      customRows.dispose();
      navNodes.dispose();
      navScope.dispose();
      contentScope.dispose();
    });

    // What `main_screen.dart`'s `_pushTvContentRoute` does once attached: open
    // the route inside the destination that is already active.
    Future<Object?> pushViaRegistry(TvNestedRoute route) {
      final destination = coordinator.active;
      return coordinator.pushNested(destination, route).result;
    }

    Future<void> bootInShell(WidgetTester tester) async {
      resetSharedPreferencesForTest();
      SettingsService.resetForTesting();
      await SettingsService.getInstance();
      LocaleSettings.setLocaleSync(AppLocale.en);

      manager = MultiServerManager();
      for (final server in _servers) {
        manager.debugRegisterClientForTesting(_FakeClient(serverId: server.id, backend: server.backend));
      }
      aggregation = _FakeAggregation(manager);
      multiServer = MultiServerProvider(manager, aggregation);
      final hiddenLibraries = HiddenLibrariesProvider();
      final libraries = LibrariesProvider();
      discover = DiscoverProvider(multiServer, hiddenLibraries, libraries, isProfileBinding: () => false);
      addTearDown(discover.dispose);
      addTearDown(libraries.dispose);
      addTearDown(hiddenLibraries.dispose);
      addTearDown(multiServer.dispose);
      await discover.load();

      projection = TvHomeProjectionProvider(
        discover: discover,
        multiServer: multiServer,
        continueWatchingTitle: t.discover.continueWatching,
        latestMoviesTitle: t.discover.recentlyReleased,
      );
      addTearDown(projection.dispose);
      for (var i = 0; i < 80 && projection.isProjecting; i++) {
        await Future<void>.value();
      }

      layout = HomeLayoutProvider();
      await layout.ensureInitialized();
      const row = HomeCustomRow(id: 'r1', kind: MediaKind.movie, preferences: UnifiedCatalogPreferences.defaults);
      await layout.saveCustomRow(row);

      loader = _ImmediateRowLoader([
        tvDiscoveryGroup('row1-item', [_film('row1-item', title: 'Row One Item')]),
      ]);
      customRows = HomeCustomRowsProvider(
        layout: layout,
        multiServer: multiServer,
        libraries: libraries,
        hiddenLibraries: hiddenLibraries,
        loader: loader,
      );
      // Not `pumpEventQueue()`: it schedules through a zero-duration `Timer`,
      // which the fake clock `testWidgets` installs never fires on its own.
      // `tester.pump()` is what actually drains the microtasks and lets the
      // loader's answer land.
      await tester.pump();

      setGoldenSurfaceSize(tester);
      final offlineMode = OfflineModeProvider(manager, multiServerProvider: multiServer);
      addTearDown(offlineMode.dispose);

      final catalogs = UnifiedCatalogs(
        multiServer: multiServer,
        libraries: libraries,
        hiddenLibraries: hiddenLibraries,
      );
      addTearDown(catalogs.dispose);

      tvContentRouteRegistry.attach(pushViaRegistry);
      addTearDown(() => tvContentRouteRegistry.detach(pushViaRegistry));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<MultiServerProvider>.value(value: multiServer),
            ChangeNotifierProvider<DiscoverProvider>.value(value: discover),
            ChangeNotifierProvider<TvHomeProjectionProvider>.value(value: projection),
            ChangeNotifierProvider<OfflineModeProvider>.value(value: offlineMode),
            ChangeNotifierProvider<HomeLayoutProvider>.value(value: layout),
            ChangeNotifierProvider<HomeCustomRowsProvider>.value(value: customRows),
            Provider<UnifiedCatalogs>.value(value: catalogs),
          ],
          child: TranslationProvider(
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: monoTheme(dark: true),
              home: InputModeTracker(
                child: TvRootShell(
                  coordinator: coordinator,
                  contentFocus: TvContentFocusAuthority(),
                  navNodes: navNodes,
                  navFocusScope: navScope,
                  contentFocusScope: contentScope,
                  isNavFocused: false,
                  profile: null,
                  onSelectDestination: (_) {},
                  onFocusDestination: coordinator.activate,
                  onFocusContent: ({bool restorePreviousFocus = true}) {},
                  onFocusNav: () {},
                  onOpenProfiles: () {},
                  onOverlaySheetOpenChanged: (_) {},
                  onKeyEvent: (_) => KeyEventResult.ignored,
                  selectLibrary: null,
                  openSettings: null,
                  dismissNestedRoute: ([_]) {},
                  child: const TvContentFeed(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('opening a custom row\'s Alle N tile keeps the TV shell mounted', (tester) async {
      await bootInShell(tester);

      final viewAllNode = heroNode(tester, 'tvDiscoveryViewAllTile');
      viewAllNode.requestFocus();
      await tester.pump();
      await press(tester, LogicalKeyboardKey.select);
      await tester.pumpAndSettle();

      // Hoofdstuk 33's shared shell is binding on all eight references; a
      // kale Navigator.push draws a new route over TvRootShell entirely and
      // takes the bar with it, which is exactly SYS-1's symptom.
      expect(find.byType(TvTopNavigation), findsOneWidget);
    });

    testWidgets('a repeated press after the row reloads does not stack a second route', (tester) async {
      await bootInShell(tester);

      // The row's real `onViewAll` callback, exactly as `TvDiscoveryViewAllTile`
      // calls it on Select (`tv_content_row.dart:144`), invoked directly here
      // so the assertion is about the route id `_openViewAll` derives, not
      // about winning a race against `TvNestedSurface`'s focus exclusion once
      // a route is already on top (which a synthetic second key press would
      // have to fight and does not reliably reach the same tile).
      final row = tester.widget<TvContentRow>(find.byType(TvContentRow));
      final onViewAll = row.onViewAll!;
      final target = row.viewAllTarget!;

      onViewAll(target);
      await tester.pumpAndSettle();

      expect(
        coordinator.nestedRoutesFor(coordinator.active),
        hasLength(1),
        reason: 'sanity: the first press opened exactly one nested route',
      );

      // The row answers with more cards in the background (ROW1i) before the
      // next press on the same tile: `HomeCustomRowViewAllTarget.count` is
      // `content.loadedCount`, what has loaded so far, not a fixed row
      // property, so the target the tile hands to `_openViewAll` differs.
      final reloadedTarget = HomeCustomRowViewAllTarget(
        kind: target.kind,
        filters: target.filters,
        sort: target.sort,
        count: target.count + 1,
      );
      onViewAll(reloadedTarget);
      await tester.pumpAndSettle();

      // `openTvContentRoute`'s whole dedup contract (`pushNested` discards a
      // re-push of the id already on top) exists so a second Select on a
      // tile that is already open costs one Back, not two. A route id that
      // bakes in `target.count` breaks that the moment the row reloads
      // between two presses on the same tile.
      expect(
        coordinator.nestedRoutesFor(coordinator.active),
        hasLength(1),
        reason: 'a second press on the same "Alle N" tile must not stack a second screen',
      );
    });
  });
}
