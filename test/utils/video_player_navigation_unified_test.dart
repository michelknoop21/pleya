/// `navigateToVideoPlayer` is where every play ends: the page's button, an
/// episode row, a context menu. It starts the copy on the chosen source, and
/// hands the title on to the player (DEC-205 "Eén titel over servers heen").
library;

import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/media/unified/canonical_media_identity.dart';
import 'package:pleya/media/unified/source_coverage_state.dart';
import 'package:pleya/media/unified/unified_media_source.dart';
import 'package:pleya/media/unified/unified_route_context.dart';
import 'package:pleya/providers/download_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/watch_state_store.dart';
import 'package:pleya/screens/video_player_screen.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/download_manager_service.dart';
import 'package:pleya/services/download_storage_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/offline_watch_sync_service.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/unified_catalog/unified_title_playback.dart';
import 'package:pleya/services/unified_catalog/unified_title_scope.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/utils/video_player_navigation.dart';
import 'package:provider/provider.dart';

import '../test_helpers/prefs.dart';

class _Client implements MediaServerClient {
  _Client(this._id, this.episodes);

  final String _id;
  final List<MediaItem> episodes;

  /// Set: the episode list waits for this.
  Completer<void>? listGate;

  @override
  ServerId get serverId => ServerId(_id);

  @override
  String? get serverName => _id;

  @override
  MediaBackend get backend => MediaBackend.plex;

  @override
  ServerCapabilities get capabilities => ServerCapabilities.plex;

  @override
  Future<MediaItem?> fetchItem(String id) async => null;

  @override
  Future<List<MediaItem>> fetchPlayableDescendants(String parentId) async {
    await listGate?.future;
    return episodes;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FreshClient extends _Client implements FreshMediaItemClient {
  _FreshClient(super.id, super.episodes, {required this.fresh, this.gate});

  final MediaItem fresh;

  /// Set: the position waits for this.
  final Future<MediaItem>? gate;

  @override
  Future<MediaItem?> fetchFreshItem(String id) async => await gate ?? fresh;
}

/// Answers the widget the route would build, then drops the route: a real
/// player would spin up mpv.
class _RouteSpy extends NavigatorObserver {
  final pushed = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushed.add(route);
    if (route.settings.name != kVideoPlayerRouteName) return;
    scheduleMicrotask(() => route.navigator?.removeRoute(route));
  }
}

MediaItem _show(String server) =>
    MediaItem(id: 'show-$server', backend: MediaBackend.plex, kind: MediaKind.show, title: 'S', serverId: server);

MediaItem _episode(String server, {int? viewOffsetMs, int? lastViewedAt}) => MediaItem(
  id: 'ep-$server',
  backend: MediaBackend.plex,
  kind: MediaKind.episode,
  title: 'E1',
  grandparentId: 'show-$server',
  parentIndex: 1,
  index: 1,
  durationMs: 3600000,
  viewOffsetMs: viewOffsetMs,
  lastViewedAt: lastViewedAt,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    TvDetectionService.debugSetAppleTVOverride(false);
    LocaleSettings.setLocaleSync(AppLocale.en);
  });

  tearDown(() => TvDetectionService.debugSetAppleTVOverride(null));

  UnifiedTitlePlayback titleOver(MultiServerManager manager) {
    final sources = [UnifiedMediaSource.fromItem(_show('chosen')), UnifiedMediaSource.fromItem(_show('page'))];
    return UnifiedTitlePlayback(
      routeContext: UnifiedMediaRouteContext(
        groupId: 'g',
        identity: CanonicalMediaIdentity.show(title: 'S'),
        sourceKey: 'chosen:show-chosen',
        pageSourceKey: 'page:show-page',
        titleSources: sources,
        availableSourceKeys: [for (final s in sources) s.sourceKey],
        coverage: SourceCoverageState.none,
        intent: UnifiedActivationIntent.play,
      ),
      sources: sources,
      gate: UnifiedSourceGate(
        clientFor: manager.getClient,
        isOnline: manager.isServerOnline,
        isAuthRejected: (_) => false,
        isVisible: (_) => true,
        isOwn: (_) => true,
        hiddenLibraryKeys: () => const {},
        isRestrictedProfile: () async => false,
      ),
    );
  }

  Future<(BuildContext, _RouteSpy, UnifiedTitlePlayback)> pumpHost(
    WidgetTester tester, {
    bool scoped = false,
    MediaItem? freshOnChosen,
    Completer<void>? chosenListGate,
    Future<MediaItem>? freshGate,
  }) async {
    await SettingsService.getInstance();
    final chosen = freshOnChosen == null
        ? _Client('chosen', [_episode('chosen')])
        : _FreshClient('chosen', [_episode('chosen')], fresh: freshOnChosen, gate: freshGate);
    chosen.listGate = chosenListGate;
    final manager = MultiServerManager()
      ..debugRegisterClientForTesting(_Client('page', [_episode('page', viewOffsetMs: 600000, lastViewedAt: 2000)]))
      ..debugRegisterClientForTesting(chosen);
    final title = titleOver(manager);
    final multiServerProvider = MultiServerProvider(manager, DataAggregationService(manager));
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final downloadManager = DownloadManagerService(
      database: db,
      storageService: DownloadStorageService.instance,
      clientResolver: (serverId, {clientScopeId}) => null,
    );
    downloadManager.recoveryFuture = Future<void>.value();
    final downloadProvider = DownloadProvider.forTesting(downloadManager: downloadManager, database: db);
    await downloadProvider.ensureInitialized();
    final offlineWatchSync = OfflineWatchSyncService(database: db, serverManager: manager);
    final watchStateStore = WatchStateStore();
    addTearDown(() async {
      watchStateStore.dispose();
      offlineWatchSync.dispose();
      downloadProvider.dispose();
      multiServerProvider.dispose();
      await db.close();
    });

    final spy = _RouteSpy();
    late BuildContext hostContext;
    final host = Builder(
      builder: (context) {
        hostContext = context;
        return const SizedBox.shrink();
      },
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<MultiServerProvider>.value(value: multiServerProvider),
          ChangeNotifierProvider<DownloadProvider>.value(value: downloadProvider),
          ChangeNotifierProvider<OfflineWatchSyncService>.value(value: offlineWatchSync),
          ChangeNotifierProvider<WatchStateStore>.value(value: watchStateStore),
        ],
        child: MaterialApp(
          navigatorObservers: [spy],
          home: scoped ? UnifiedTitleScope(title: title, child: host) : host,
        ),
      ),
    );
    spy.pushed.clear();
    return (hostContext, spy, title);
  }

  /// The player the last route would build, without building it.
  VideoPlayerScreen playerOf(BuildContext context, _RouteSpy spy) {
    final route = spy.pushed.last as PageRoute<dynamic>;
    return route.buildPage(context, kAlwaysCompleteAnimation, kAlwaysDismissedAnimation) as VideoPlayerScreen;
  }

  final requested = _episode('page', viewOffsetMs: 600000, lastViewedAt: 2000).copyWith(serverId: 'page');

  testWidgets('the copy on the chosen source starts, at the position of the page', (tester) async {
    final (context, spy, title) = await pumpHost(tester);

    await tester.runAsync(() => navigateToVideoPlayer(context, metadata: requested, unifiedTitle: title));
    await tester.pump();

    final player = playerOf(context, spy);
    expect(player.metadata.globalKey, 'chosen:ep-chosen');
    expect(player.startPosition, const Duration(milliseconds: 600000));
    expect(player.unifiedTitle, same(title));
  });

  testWidgets('a position the chosen server turns out to have beats the carried one', (tester) async {
    final fresh = _episode('chosen', viewOffsetMs: 900000).copyWith(serverId: 'chosen');
    final (context, spy, title) = await pumpHost(tester, freshOnChosen: fresh);

    await tester.runAsync(() => navigateToVideoPlayer(context, metadata: requested, unifiedTitle: title));
    await tester.pump();

    final player = playerOf(context, spy);
    expect(player.startPosition, isNull, reason: 'the fresh position plays, as it does for any other start');
    expect(player.metadata.viewOffsetMs, 900000);
  });

  testWidgets('a play from below a page finds the title without being told', (tester) async {
    final (context, spy, title) = await pumpHost(tester, scoped: true);

    await tester.runAsync(() => navigateToVideoPlayer(context, metadata: requested));
    await tester.pump();

    final player = playerOf(context, spy);
    expect(player.metadata.serverId, 'chosen');
    expect(player.unifiedTitle, same(title));
  });

  testWidgets('play from the beginning starts on the chosen source, at zero', (tester) async {
    final (context, spy, title) = await pumpHost(tester);

    await tester.runAsync(() => playFromBeginning(context, requested, unifiedTitle: title));
    await tester.pump();

    final player = playerOf(context, spy);
    expect(player.metadata.serverId, 'chosen');
    expect(player.metadata.viewOffsetMs, 0);
    expect(player.startPosition, isNull);
  });

  testWidgets('a version picked from a menu stays on the item it was picked from', (tester) async {
    final (context, spy, title) = await pumpHost(tester);

    await tester.runAsync(
      () => navigateToVideoPlayer(context, metadata: requested, unifiedTitle: title, selectedMediaIndex: 1),
    );
    await tester.pump();

    expect(playerOf(context, spy).metadata.serverId, 'page');
  });

  testWidgets('something else on the page, a trailer, plays as itself and tells the player nothing', (tester) async {
    final (context, spy, _) = await pumpHost(tester, scoped: true);
    final trailer = MediaItem(id: 'clip', backend: MediaBackend.plex, kind: MediaKind.clip, serverId: 'page');

    await tester.runAsync(() => navigateToVideoPlayer(context, metadata: trailer));
    await tester.pump();

    final player = playerOf(context, spy);
    expect(player.metadata.id, 'clip');
    expect(player.unifiedTitle, isNull);
  });

  // The chosen server is first asked which episode it has; it can be silent
  // there as well, and to the viewer that is the same wait (DEC-233).
  for (final choice in ['Play now', 'an answer']) {
    testWidgets('a chosen server that is silent about its episodes is asked about once, ended by $choice', (
      tester,
    ) async {
      final gate = Completer<void>();
      final fresh = _episode('chosen', viewOffsetMs: 900000).copyWith(serverId: 'chosen');
      final (context, spy, title) = await pumpHost(tester, freshOnChosen: fresh, chosenListGate: gate);
      unawaited(navigateToVideoPlayer(context, metadata: requested, unifiedTitle: title));
      await tester.pump(const Duration(milliseconds: 4900));
      expect(find.text(t.notices.serverSilentTitle), findsNothing);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text(t.notices.serverSilentTitle), findsOneWidget);

      if (choice == 'Play now') {
        await tester.tap(find.widgetWithText(FilledButton, 'Play now'));
      } else {
        gate.complete();
      }
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(t.notices.serverSilentTitle), findsNothing);
      final player = playerOf(context, spy);
      expect(player.metadata.serverId, choice == 'Play now' ? 'page' : 'chosen');
      expect(player.metadata.viewOffsetMs, choice == 'Play now' ? 600000 : 900000);

      if (!gate.isCompleted) gate.complete();
      await tester.pump(const Duration(seconds: 10));
      expect(spy.pushed.where((route) => route.settings.name == kVideoPlayerRouteName), hasLength(1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('play from the beginning asks too, says what it costs, and Play now starts at zero', (tester) async {
    final gate = Completer<void>();
    final (context, spy, title) = await pumpHost(tester, chosenListGate: gate);
    unawaited(playFromBeginning(context, requested, unifiedTitle: title));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text(t.notices.serverSilentTitle), findsOneWidget);
    expect(find.text(t.notices.serverSilentFromStartBody), findsOneWidget);
    expect(find.text(t.notices.serverSilentBody), findsNothing, reason: 'no position is at stake');
    await tester.tap(find.widgetWithText(FilledButton, 'Play now'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final player = playerOf(context, spy);
    expect(player.metadata.serverId, 'page');
    expect(player.metadata.viewOffsetMs, 0);
    gate.complete();
    await tester.pump(const Duration(seconds: 20));
  });

  testWidgets('Play while the same title waits from the beginning changes nothing', (tester) async {
    final gate = Completer<void>();
    final (context, spy, title) = await pumpHost(tester, chosenListGate: gate);
    unawaited(playFromBeginning(context, requested, unifiedTitle: title));
    await tester.pump(const Duration(seconds: 1));
    unawaited(navigateToVideoPlayer(context, metadata: requested, unifiedTitle: title));
    await tester.pump();
    gate.complete();
    await tester.pump();
    await tester.pump();
    expect(spy.pushed, hasLength(1));
    expect(playerOf(context, spy).metadata.viewOffsetMs, 0);
  });

  testWidgets('no episodes from the chosen server after Keep waiting: it asks again, no other server starts', (
    tester,
  ) async {
    final gate = Completer<void>();
    final (context, spy, title) = await pumpHost(tester, chosenListGate: gate);
    unawaited(navigateToVideoPlayer(context, metadata: requested, unifiedTitle: title));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Keep waiting'));
    await tester.pumpAndSettle();
    expect(find.text(t.notices.serverSilentTitle), findsNothing);

    // The list has a ceiling of fifteen seconds.
    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle();
    expect(find.text(t.notices.serverSilentTitle), findsOneWidget);
    expect(spy.pushed.where((route) => route.settings.name == kVideoPlayerRouteName), isEmpty);

    gate.complete();
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(t.notices.serverSilentTitle), findsNothing);
    expect(playerOf(context, spy).metadata.serverId, 'chosen');
  });

  testWidgets('a chosen server that refuses at once: Play waits for the viewer, from the beginning does not', (
    tester,
  ) async {
    final gate = Completer<void>();
    unawaited(gate.future.catchError((Object _) {}));
    gate.completeError(StateError('refused'));
    final (context, spy, title) = await pumpHost(tester, chosenListGate: gate);
    unawaited(navigateToVideoPlayer(context, metadata: requested, unifiedTitle: title));
    await tester.pump(const Duration(milliseconds: 4900));
    expect(spy.pushed, isEmpty, reason: 'another server would start at the position this device knows');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.text(t.notices.serverSilentTitle), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    spy.pushed.clear();

    unawaited(playFromBeginning(context, requested, unifiedTitle: title));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(playerOf(context, spy).metadata.serverId, 'page');
    expect(playerOf(context, spy).metadata.viewOffsetMs, 0);
  });

  testWidgets('the five seconds are those of the start, not of each request', (tester) async {
    final gate = Completer<void>();
    final position = Completer<MediaItem>();
    final (context, spy, title) = await pumpHost(
      tester,
      chosenListGate: gate,
      freshOnChosen: _episode('chosen', viewOffsetMs: 900000).copyWith(serverId: 'chosen'),
      freshGate: position.future,
    );
    unawaited(navigateToVideoPlayer(context, metadata: requested, unifiedTitle: title));
    await tester.pump(const Duration(seconds: 3));
    gate.complete();
    await tester.pump(const Duration(milliseconds: 1900));
    expect(find.text(t.notices.serverSilentTitle), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.text(t.notices.serverSilentTitle), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Keep waiting'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 20));
    expect(find.text(t.notices.serverSilentTitle), findsNothing, reason: 'the second request brings no second one');
    position.complete(_episode('chosen', viewOffsetMs: 900000).copyWith(serverId: 'chosen'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(playerOf(context, spy).metadata.viewOffsetMs, 900000);
  });

  testWidgets('a start that gave way frees its title at once, also while its server is silent', (tester) async {
    final gate = Completer<void>();
    final (context, spy, title) = await pumpHost(tester, chosenListGate: gate);
    final trailer = MediaItem(id: 'clip', backend: MediaBackend.plex, kind: MediaKind.clip, serverId: 'page');
    Iterable<String> played() => spy.pushed.map(
      (route) =>
          ((route as PageRoute<dynamic>).buildPage(context, kAlwaysCompleteAnimation, kAlwaysDismissedAnimation)
                  as VideoPlayerScreen)
              .metadata
              .id,
    );

    unawaited(playFromBeginning(context, requested, unifiedTitle: title));
    await tester.pump();
    unawaited(navigateToVideoPlayer(context, metadata: trailer));
    await tester.pump();
    await tester.pump();
    expect(played(), ['clip']);

    unawaited(playFromBeginning(context, requested, unifiedTitle: title));
    await tester.pump();
    gate.complete();
    await tester.pump();
    await tester.pump();
    expect(played(), ['clip', 'ep-chosen']);
  });
}
