/// The reported path: Apple TV, Verder kijken, a short Select on an episode
/// that plays from Pleya Server, and then the next episode.
///
/// The card is pressed with the remote on the real overview, so what reaches
/// the player (the item, and the title when there are two sources) is what the
/// app's own activation hands it; nothing here builds that context. The player
/// itself is not mounted (it would start mpv). Its `_loadAdjacentEpisodes` is
/// repeated on what it was given: [EpisodeNavigationService], then
/// [adjacentAcrossSources] with the player's own title.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/focus/dpad_navigator.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_hub.dart';
import 'package:pleya/media/media_identity.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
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
import 'package:pleya/providers/playback_state_provider.dart';
import 'package:pleya/providers/tv_home_projection_provider.dart';
import 'package:pleya/screens/tv/tv_continue_watching_screen.dart';
import 'package:pleya/screens/video_player_screen.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/episode_navigation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/offline_watch_sync_service.dart';
import 'package:pleya/services/pleya_server_client.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/unified_catalog/preferred_server_store.dart';
import 'package:pleya/services/unified_catalog/unified_adjacent_episodes.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/external_ids.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/utils/video_player_navigation.dart';
import 'package:pleya/widgets/tv/tv_continue_watching_card.dart';
import 'package:pleya/widgets/tv/tv_media_source_picker.dart';
import 'package:provider/provider.dart';

import '../../pleya_server/pleya_fake_server.dart';
import '../../test_helpers/prefs.dart';

/// Verder kijken as the servers give it; the other shelves are empty.
class _Aggregation extends DataAggregationService {
  _Aggregation(super.serverManager);

  List<MediaItem> onDeck = const [];

  @override
  Future<OnDeckAggregationResult> getOnDeckFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    Set<String>? serverIds,
  }) async => (items: onDeck, succeededServerIds: serverIds ?? {for (final item in onDeck) item.serverId!});

  @override
  Future<OnDeckAggregationResult> getLatestMoviesFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    Set<String>? serverIds,
  }) async => (items: const <MediaItem>[], succeededServerIds: serverIds ?? const <String>{});

  @override
  Future<OnDeckAggregationResult> getLatestShowsFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    Set<String>? serverIds,
  }) async => (items: const <MediaItem>[], succeededServerIds: serverIds ?? const <String>{});

  @override
  Future<HubAggregationResult> getHubsFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    bool useGlobalHubs = true,
    bool includePlaybackHubs = true,
    Set<String>? serverIds,
  }) async => (hubs: const <MediaHub>[], succeededServerIds: serverIds ?? const <String>{});
}

/// A second server that holds the same series, in the Jellyfin shape.
class _Jellyfin implements MediaServerClient {
  _Jellyfin(this.episodes);

  final List<MediaItem> episodes;

  @override
  ServerId get serverId => ServerId('jf');

  @override
  String? get serverName => 'Jellyfin';

  @override
  MediaBackend get backend => MediaBackend.jellyfin;

  @override
  ServerCapabilities get capabilities => ServerCapabilities.jellyfin;

  @override
  Future<MediaItem?> fetchItem(String id) async => episodes.where((e) => e.id == id).firstOrNull;

  @override
  Future<ExternalIds> fetchExternalIds(String itemId) async => const ExternalIds(tmdb: 1100);

  @override
  Future<List<MediaItem>> findAllByIdentity(MediaIdentity identity) async => const [];

  @override
  Future<List<MediaItem>> fetchPlayableDescendants(String parentId) async => episodes;

  @override
  Future<List<MediaItem>?> fetchClientSideEpisodeQueue(String seriesId) async => episodes;

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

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

/// Records the player route and drops it: a mounted one starts mpv.
class _PlayerSpy extends NavigatorObserver {
  final pushed = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route.settings.name != kVideoPlayerRouteName) return;
    pushed.add(route);
    scheduleMicrotask(() => route.navigator?.removeRoute(route));
  }
}

MediaItem _jellyfinEpisode(int number, {int? viewOffsetMs}) => MediaItem(
  id: 'jf-e$number',
  backend: MediaBackend.jellyfin,
  kind: MediaKind.episode,
  title: 'S1E$number',
  grandparentId: 'jf-show',
  grandparentTitle: 'Show',
  parentId: 'jf-season1',
  parentIndex: 1,
  index: number,
  durationMs: 1500000,
  viewOffsetMs: viewOffsetMs,
  lastViewedAt: viewOffsetMs == null ? null : DateTime.utc(2026, 12, 27).millisecondsSinceEpoch ~/ 1000,
  continueWatchingKind: viewOffsetMs == null ? null : ContinueWatchingKind.resume,
  serverId: 'jf',
  serverName: 'Jellyfin',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PleyaFakeServer server;
  late PleyaServerClient pleya;
  late PlaybackStateProvider playback;
  late HiddenLibrariesProvider hiddenLibraries;
  late ContinueWatchingHiddenProvider hidden;

  setUp(() async {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    PreferredServerStore.resetForTesting();
    await SettingsService.getInstance();
    hiddenLibraries = HiddenLibrariesProvider();
    await hiddenLibraries.ensureInitialized();
    hidden = ContinueWatchingHiddenProvider();
    await hidden.ensureInitialized();
    TvDetectionService.debugSetAppleTVOverride(true);
    TvDetectionService.debugSetTVOverride(true);
  });

  tearDown(() {
    TvDetectionService.debugSetAppleTVOverride(null);
    TvDetectionService.debugSetTVOverride(null);
    SelectKeyUpSuppressor.clearSuppression();
  });

  /// The overview with episode 1 of a three-episode series on Pleya Server in
  /// Verder kijken, a short Select on its card, and the player that follows.
  Future<(VideoPlayerScreen, BuildContext)> pressSelectOnTheEpisode(
    WidgetTester tester, {
    required bool twoSources,
  }) async {
    server = PleyaFakeServer()
      ..addItem(id: 'show', kind: 'show', title: 'Show', libraryId: 'lib-series', externalIds: {'tmdb': 1100})
      ..addItem(id: 'season1', kind: 'season', title: 'Season 1', parentId: 'show', index: 1);
    for (var n = 1; n <= 3; n++) {
      server.addItem(id: 's1e$n', kind: 'episode', title: 'S1E$n', parentId: 'season1', index: n, durationMs: 1500000);
    }
    server.acceptTick('s1e1', positionMs: 600000, at: DateTime.utc(2026, 12, 28));
    server.hubs['continue_watching']!.add('s1e1');

    late List<MediaItem> shelf;
    await tester.runAsync(() async {
      pleya = server.client();
      await pleya.refreshCapabilities();
      shelf = await pleya.fetchContinueWatching();
    });
    addTearDown(pleya.close);
    expect(shelf.map((e) => e.id), ['s1e1']);

    final manager = MultiServerManager()..debugRegisterClientForTesting(pleya);
    if (twoSources) {
      manager.debugRegisterClientForTesting(_Jellyfin([for (var n = 1; n <= 3; n++) _jellyfinEpisode(n)]));
      // The viewer's standing choice, so the remote is not asked which server.
      await tester.runAsync(() => PreferredServerStore.remember(pleya.serverId.toString()));
    }
    final aggregation = _Aggregation(manager)
      ..onDeck = [...shelf, if (twoSources) _jellyfinEpisode(1, viewOffsetMs: 300000)];
    final multiServer = MultiServerProvider(manager, aggregation);
    final libraries = LibrariesProvider();
    final discover = DiscoverProvider(
      multiServer,
      hiddenLibraries,
      libraries,
      isProfileBinding: () => false,
      hiddenContinueWatching: hidden,
    );
    final homeLayout = HomeLayoutProvider();
    final homeProjection = TvHomeProjectionProvider(
      discover: discover,
      multiServer: multiServer,
      continueWatchingTitle: 'Continue Watching',
      latestMoviesTitle: 'Recently Released',
    );
    final profile = _NoActiveProfile();
    playback = PlaybackStateProvider();
    addTearDown(() {
      playback.dispose();
      profile.dispose();
      homeProjection.dispose();
      homeLayout.dispose();
      discover.dispose();
      hidden.dispose();
      libraries.dispose();
      hiddenLibraries.dispose();
      multiServer.dispose();
    });

    final players = _PlayerSpy();
    final pages = <TvNestedRoute>[];
    Future<Object?> capture(TvNestedRoute route) async {
      pages.add(route);
      return null;
    }

    tvContentRouteRegistry.attach(capture);
    addTearDown(() => tvContentRouteRegistry.detach(capture));

    tester.view.physicalSize = const Size(1038, 584);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<MultiServerProvider>.value(value: multiServer),
          ChangeNotifierProvider<DiscoverProvider>.value(value: discover),
          ChangeNotifierProvider<HomeLayoutProvider>.value(value: homeLayout),
          ChangeNotifierProvider<TvHomeProjectionProvider>.value(value: homeProjection),
          ChangeNotifierProvider<ContinueWatchingHiddenProvider>.value(value: hidden),
          ChangeNotifierProvider<ActiveProfileProvider>.value(value: profile),
          ChangeNotifierProvider<PlaybackStateProvider>.value(value: playback),
          ChangeNotifierProvider<DownloadProvider>(create: (_) => _NoDownloads()),
          ChangeNotifierProvider<OfflineWatchSyncService>(create: (_) => _NoOfflineSync()),
        ],
        child: MaterialApp(
          theme: monoTheme(dark: true),
          navigatorObservers: [players],
          home: const Scaffold(body: TvContinueWatchingScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(discover.load);
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump();
    }

    // One card for the series, whichever server it is on.
    final card = tester.widget<TvContinueWatchingCard>(find.byType(TvContinueWatchingCard));
    expect(card.group.sources.length, twoSources ? 2 : 1);
    card.focusNode!.requestFocus();
    await tester.pump();
    SelectKeyUpSuppressor.clearSuppression();

    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.byType(TvMediaSourcePicker), findsNothing);
    expect(pages, isEmpty, reason: 'a short Select on an episode plays, it does not open the page');
    final context = tester.element(find.byType(TvContinueWatchingScreen));
    final player =
        (players.pushed.single as PageRoute<dynamic>).buildPage(
              context,
              kAlwaysCompleteAnimation,
              kAlwaysDismissedAnimation,
            )
            as VideoPlayerScreen;
    return (player, context);
  }

  /// Runs [body] where the app ran: the title's episode lists were started by
  /// the press, in the test's own zone, and only move when it is pumped.
  Future<T> inTheApp<T>(WidgetTester tester, Future<T> Function() body) async {
    T? result;
    var done = false;
    unawaited(
      body().then((value) {
        result = value;
        done = true;
      }),
    );
    for (var i = 0; i < 60 && !done; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(done, isTrue, reason: 'the episodes did not arrive');
    return result as T;
  }

  /// The player's own `_loadAdjacentEpisodes`, on what the player was given.
  Future<AdjacentEpisodes> adjacentIn(WidgetTester tester, VideoPlayerScreen player, BuildContext context) async {
    final queued = await inTheApp(
      tester,
      () => EpisodeNavigationService().loadAdjacentEpisodes(context: context, metadata: player.metadata),
    );
    return inTheApp(
      tester,
      () => adjacentAcrossSources(
        title: player.unifiedTitle,
        current: player.metadata,
        queued: queued,
        queue: playback,
        inWatchTogether: false,
      ),
    );
  }

  testWidgets('a series with one source: the player starts without a title and still has a next episode', (
    tester,
  ) async {
    final (player, context) = await pressSelectOnTheEpisode(tester, twoSources: false);

    expect(player.metadata.id, 's1e1');
    expect(player.metadata.backend, MediaBackend.pleyaServer);
    expect(player.metadata.grandparentId, 'show');
    expect(player.unifiedTitle, isNull, reason: 'one source: nothing reads the episodes for the player');

    final adjacent = await adjacentIn(tester, player, context);
    expect(adjacent.next?.id, 's1e2');
    expect(adjacent.next?.serverId, pleya.serverId.toString());
    expect(adjacent.previous, isNull);
  });

  testWidgets('a series with two sources, Pleya Server chosen: the next episode stays on Pleya Server', (tester) async {
    final (player, context) = await pressSelectOnTheEpisode(tester, twoSources: true);

    expect(player.metadata.id, 's1e1');
    expect(player.metadata.backend, MediaBackend.pleyaServer);
    expect(player.unifiedTitle, isNotNull, reason: 'two sources: the player gets the title');

    final adjacent = await adjacentIn(tester, player, context);
    expect(adjacent.next?.id, 's1e2');
    expect(adjacent.next?.serverId, pleya.serverId.toString());
  });
}
