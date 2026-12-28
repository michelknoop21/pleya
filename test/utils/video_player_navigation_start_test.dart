import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pleya/automation/automation_ids.dart';
import 'package:pleya/automation/automation_node.dart';
import 'package:pleya/automation/automation_registry.dart';
import 'package:pleya/automation/pleya_verify.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/models/livetv_channel.dart';
import 'package:pleya/models/transcode_quality_preset.dart';
import 'package:pleya/navigation/main_screen_scope.dart';
import 'package:pleya/navigation/tv/tv_nested_surface.dart';
import 'package:pleya/providers/companion_remote_provider.dart';
import 'package:pleya/providers/download_provider.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/watch_state_store.dart';
import 'package:pleya/screens/media_detail_screen.dart';
import 'package:pleya/screens/profile/profile_switch_screen.dart';
import 'package:pleya/screens/video_player_screen.dart';
import 'package:pleya/services/companion_remote/playback_handoff.dart';
import 'package:pleya/services/companion_remote/playback_handoff_receiver.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/download_manager_service.dart';
import 'package:pleya/services/download_storage_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/offline_watch_sync_service.dart';
import 'package:pleya/services/pleya_server_api_cache.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/layout_constants.dart';
import 'package:pleya/utils/live_tv_player_navigation.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/utils/video_player_navigation.dart';
import 'package:pleya/widgets/notice/notice.dart';
import 'package:pleya/widgets/notice/notice_controller.dart';
import 'package:pleya_verify_fixture_server/named_fixtures.dart';
import 'package:provider/provider.dart';

import '../pleya_server/pleya_fake_server.dart';
import '../test_helpers/prefs.dart';
import '../test_helpers/profile_navigation.dart';

/// `navigateToVideoPlayer` used to await the resume refetch before it took the
/// in-flight guard and before anything showed on screen. With a slow server
/// that left Select unanswered, and a second Select started a second
/// preparation. These tests hold the refetch open and look at what the shared
/// function does in that window.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    TvDetectionService.debugSetAppleTVOverride(true);
    LocaleSettings.setLocaleSync(AppLocale.en);
    noticeController.debugReset();
  });

  tearDown(() {
    TvDetectionService.debugSetAppleTVOverride(null);
    noticeController.debugReset();
  });

  final movie = MediaItem(
    id: 'movie_1',
    backend: MediaBackend.plex,
    kind: MediaKind.movie,
    title: 'Movie 1',
    serverId: 'server_1',
  );

  Future<(BuildContext, _RouteSpy)> pumpHostWith(WidgetTester tester, MediaServerClient client) async {
    await SettingsService.getInstance();
    final manager = MultiServerManager()..debugRegisterClientForTesting(client);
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
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<MultiServerProvider>.value(value: multiServerProvider),
          ChangeNotifierProvider<DownloadProvider>.value(value: downloadProvider),
          ChangeNotifierProvider<OfflineWatchSyncService>.value(value: offlineWatchSync),
          ChangeNotifierProvider<WatchStateStore>.value(value: watchStateStore),
          ChangeNotifierProvider<CompanionRemoteProvider>(create: (_) => CompanionRemoteProvider()),
        ],
        child: MaterialApp(
          navigatorObservers: [spy],
          home: Builder(
            builder: (context) {
              hostContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    spy.pushed.clear();
    return (hostContext, spy);
  }

  Future<(BuildContext, _BlockingClient, _RouteSpy)> pumpHost(WidgetTester tester) async {
    final client = _BlockingClient();
    final (context, spy) = await pumpHostWith(tester, client);
    return (context, client, spy);
  }

  Iterable<String> startNotices() =>
      noticeController.visible.map((e) => e.notice.groupKey).where((key) => key.startsWith('playback-start:'));

  testWidgets('a blocked refetch shows the start notice until the player route is pushed', (tester) async {
    final (context, client, spy) = await pumpHost(tester);

    unawaited(navigateToVideoPlayer(context, metadata: movie));
    await tester.pump();

    expect(client.fetchCalls, 1, reason: 'the refetch is in flight');
    expect(spy.names, isNot(contains(kVideoPlayerRouteName)), reason: 'still preparing');
    expect(startNotices(), hasLength(1), reason: 'Select is answered while the server is still thinking');
    final notice = noticeController.visible.single.notice;
    expect(notice.duration, isNull, reason: 'stays for as long as the preparation takes');
    expect(notice.body, 'Movie 1');

    client.release(movie);
    await tester.pump();
    await tester.pump();

    expect(spy.names, contains(kVideoPlayerRouteName));
    expect(startNotices(), isEmpty, reason: 'the player takes over from here');
  });

  testWidgets('a second start during the blocked refetch is dropped', (tester) async {
    final (context, client, spy) = await pumpHost(tester);

    unawaited(navigateToVideoPlayer(context, metadata: movie));
    await tester.pump();
    final second = navigateToVideoPlayer(context, metadata: movie);
    await tester.pump();

    expect(client.fetchCalls, 1, reason: 'the duplicate never reaches the server');
    expect(await second, isNull);

    client.release(movie);
    await tester.pump();
    await tester.pump();

    expect(spy.names.where((name) => name == kVideoPlayerRouteName), hasLength(1));
  });

  testWidgets('the guard holds from the push until the frame that mounts the player', (tester) async {
    final (context, client, spy) = await pumpHost(tester);

    unawaited(navigateToVideoPlayer(context, metadata: movie));
    await tester.pump();
    client.release(movie);
    // Microtasks only: the route is pushed, no frame has built it yet, so the
    // player state that owns `activeId` does not exist.
    await tester.idle();
    expect(spy.names.where((name) => name == kVideoPlayerRouteName), hasLength(1));

    final second = navigateToVideoPlayer(context, metadata: movie);
    await tester.idle();
    expect(client.fetchCalls, 1, reason: 'a press in that gap is still a duplicate');
    expect(await second, isNull);

    await tester.pump();
    unawaited(navigateToVideoPlayer(context, metadata: movie));
    await tester.pump();
    expect(client.fetchCalls, 2, reason: 'after the handover frame the guard is free again');
    client.release(movie);
    await tester.pump();
  });

  testWidgets('the guard is released under the requested identity when the refetch returns another item', (
    tester,
  ) async {
    final (context, client, spy) = await pumpHost(tester);

    unawaited(navigateToVideoPlayer(context, metadata: movie));
    await tester.pump();
    // A server may answer with a merged or re-keyed item. The guard was taken
    // for `movie_1`, so that is the key that has to be given back.
    client.release(movie.copyWith(id: 'movie_1_rekeyed'));
    await tester.pump();
    await tester.pump();
    expect(spy.names.where((name) => name == kVideoPlayerRouteName), hasLength(1));

    unawaited(navigateToVideoPlayer(context, metadata: movie));
    await tester.pump();
    expect(client.fetchCalls, 2, reason: 'the first start no longer holds the guard');
    client.release(movie);
    await tester.pump();
    await tester.pump();
    expect(spy.names.where((name) => name == kVideoPlayerRouteName), hasLength(2));
  });

  testWidgets('a start whose screen went away releases the guard and clears the notice', (tester) async {
    final (context, client, spy) = await pumpHost(tester);

    final first = navigateToVideoPlayer(context, metadata: movie);
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    client.release(movie);
    await tester.pump();

    expect(await first, isNull);
    expect(spy.names, isNot(contains(kVideoPlayerRouteName)));
    expect(startNotices(), isEmpty);

    final (context2, client2, spy2) = await pumpHost(tester);
    unawaited(navigateToVideoPlayer(context2, metadata: movie));
    await tester.pump();
    expect(client2.fetchCalls, 1, reason: 'the abandoned start did not keep the title locked');
    client2.release(movie);
    await tester.pump();
    await tester.pump();
    expect(spy2.names, contains(kVideoPlayerRouteName));
  });

  testWidgets('a failed refetch is made again within the second, and playback starts from that answer', (tester) async {
    final (context, client, spy) = await pumpHost(tester);

    unawaited(navigateToVideoPlayer(context, metadata: movie));
    await tester.pump();
    client.fail();
    await tester.pump();
    await tester.pump();
    expect(spy.players, isEmpty, reason: 'nobody chose to start from what this device knows');
    expect(startNotices(), hasLength(1));

    await tester.pump(const Duration(seconds: 1));
    expect(client.fetchCalls, 2);
    client.release(movie.copyWith(viewOffsetMs: 7000));
    await tester.pump();
    await tester.pump();
    expect(spy.onlyPlayer(context).metadata.viewOffsetMs, 7000);
    expect(startNotices(), isEmpty);
  });

  testWidgets('the start notice shows over three standing errors, which all return afterwards', (tester) async {
    final (context, client, spy) = await pumpHost(tester);
    for (var i = 0; i < NoticeController.maxVisible; i++) {
      noticeController.show(Notice(level: NoticeLevel.error, title: 'e$i', groupKey: 'error-$i'));
    }

    unawaited(navigateToVideoPlayer(context, metadata: movie));
    await tester.pump();

    expect(startNotices(), hasLength(1), reason: 'standing errors must not hide the answer to Select');

    client.release(movie);
    await tester.pump();
    await tester.pump();

    expect(spy.names, contains(kVideoPlayerRouteName));
    expect(noticeController.visible.map((e) => e.notice.title), ['e0', 'e1', 'e2']);
  });

  for (final savedFirst in [true, false]) {
    testWidgets(
      'the saved version and that same version by number are one start (${savedFirst ? 'saved' : 'numbered'} first)',
      (tester) async {
        final (context, client, spy) = await pumpHost(tester);

        // No preference is stored, so "saved" resolves to version 0.
        unawaited(navigateToVideoPlayer(context, metadata: movie, selectedMediaIndex: savedFirst ? null : 0));
        await tester.pump();
        unawaited(navigateToVideoPlayer(context, metadata: movie, selectedMediaIndex: savedFirst ? 0 : null));
        await tester.pump();

        // Both answers land before a frame is built. No player state exists
        // yet to answer for duplicates through `activeId`, so the guard is
        // all there is between these two starts.
        client.releaseAll(movie);
        await tester.pump();
        await tester.pump();

        expect(spy.names.where((name) => name == kVideoPlayerRouteName), hasLength(1));
        expect(startNotices(), isEmpty);

        // Both keys are given back: the title can be started again.
        unawaited(navigateToVideoPlayer(context, metadata: movie));
        await tester.pump();
        client.release(movie);
        await tester.pump();
        await tester.pump();
        expect(spy.names.where((name) => name == kVideoPlayerRouteName), hasLength(2));
      },
    );
  }

  // The version menu (`_handlePlayVersion`) always passes the number and a
  // quality, Original unless the viewer picked another, plus the source id of
  // the picked version when there is one (an empty version list leaves it
  // null); a plain play passes none of them. Nothing in the guard looks at
  // the backend, so every backend runs the same two orders.
  for (final backend in MediaBackend.values) {
    for (final plainFirst in [true, false]) {
      testWidgets('a plain start and version 0 from the version menu are one start '
          '(${backend.id}, ${plainFirst ? 'plain' : 'source id'} first)', (tester) async {
        final (context, client, spy) = await pumpHost(tester);
        final item = MediaItem(
          id: 'movie_1',
          backend: backend,
          kind: MediaKind.movie,
          title: 'Movie 1',
          serverId: 'server_1',
        );
        Future<bool?> start({required bool plain}) => plain
            ? navigateToVideoPlayer(context, metadata: item)
            : navigateToVideoPlayer(
                context,
                metadata: item,
                selectedMediaIndex: 0,
                selectedMediaSourceId: 'source_a',
                selectedQualityPreset: TranscodeQualityPreset.original,
              );

        // No preference is stored, so the plain start resolves to version 0.
        unawaited(start(plain: plainFirst));
        await tester.pump();
        unawaited(start(plain: !plainFirst));
        await tester.pump();

        client.releaseAll(item);
        await tester.pump();
        await tester.pump();

        expect(spy.names.where((name) => name == kVideoPlayerRouteName), hasLength(1));
        expect(spy.onlyPlayer(context).selectedMediaSourceId, 'source_a', reason: 'the pick from the menu stays');
        expect(startNotices(), isEmpty);

        // Every key is given back: the title can be started again.
        unawaited(start(plain: false));
        await tester.pump();
        client.release(item);
        await tester.pump();
        await tester.pump();
        expect(spy.names.where((name) => name == kVideoPlayerRouteName), hasLength(2));
      });
    }
  }

  for (final plainFirst in [true, false]) {
    testWidgets('a plain start and version 0 from the version menu with a lower quality are one start '
        '(${plainFirst ? 'plain' : 'menu'} first)', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      Future<bool?> start({required bool plain}) => plain
          ? navigateToVideoPlayer(context, metadata: movie)
          : navigateToVideoPlayer(
              context,
              metadata: movie,
              selectedMediaIndex: 0,
              selectedMediaSourceId: 'source_a',
              selectedQualityPreset: TranscodeQualityPreset.p720_4mbps,
            );

      // No preference is stored, so the plain start resolves to version 0.
      unawaited(start(plain: plainFirst));
      await tester.pump();
      unawaited(start(plain: !plainFirst));
      await tester.pump();

      client.releaseAll(movie);
      await tester.pump();
      await tester.pump();

      expect(spy.names.where((name) => name == kVideoPlayerRouteName), hasLength(1));
      expect(spy.onlyPlayer(context).selectedQualityPreset, TranscodeQualityPreset.p720_4mbps);
      expect(startNotices(), isEmpty);
    });

    testWidgets('a plain start and another version from the menu: the picked version plays '
        '(${plainFirst ? 'plain' : 'menu'} first)', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      Future<bool?> start({required bool plain}) =>
          navigateToVideoPlayer(context, metadata: movie, selectedMediaIndex: plain ? null : 1);

      final first = start(plain: plainFirst);
      await tester.pump();
      final second = start(plain: !plainFirst);
      await tester.pump();
      client.releaseLast(movie);
      if (plainFirst) client.release(movie);
      await tester.pump();
      await tester.pump();

      expect(await (plainFirst ? first : second), isNull);
      expect(spy.onlyPlayer(context).selectedMediaIndex, 1);
      expect(startNotices(), isEmpty);

      // The plain start gave its key back.
      client.answerAtOnce = movie;
      unawaited(start(plain: true));
      await tester.pump();
      expect(spy.players, hasLength(2));
    });
  }

  // The chosen limit: within the guard window the first quality wins and a
  // second menu start for the same version is dropped without a message.
  testWidgets('the version menu at Original and at a lower quality for the same version are one start', (tester) async {
    final (context, client, spy) = await pumpHost(tester);
    Future<bool?> menuStart(TranscodeQualityPreset quality) => navigateToVideoPlayer(
      context,
      metadata: movie,
      selectedMediaIndex: 0,
      selectedMediaSourceId: 'source_a',
      selectedQualityPreset: quality,
    );

    unawaited(menuStart(TranscodeQualityPreset.original));
    await tester.pump();
    final second = menuStart(TranscodeQualityPreset.p720_4mbps);
    await tester.pump();

    // Counted before the await: a start that got through would still be
    // waiting on the server here.
    expect(client.fetchCalls, 1, reason: 'the second quality never reaches the server');
    expect(await second, isNull);

    client.release(movie);
    await tester.pump();
    await tester.pump();

    expect(spy.names.where((name) => name == kVideoPlayerRouteName), hasLength(1));
    expect(startNotices(), isEmpty);
  });

  // Two titles, and two versions of one title, are two starts: only the last
  // one the viewer picked may open a player. A plain start after a picked version
  // picks nothing; see "the picked version plays" above.
  final seconds = <String, (MediaItem, int?)>{
    'another title': (movie.copyWith(id: 'movie_2'), null),
    'another version': (movie, 1),
  };
  for (final second in seconds.entries) {
    for (final order in ['first', 'last']) {
      testWidgets('${second.key} right after it takes over, its answer $order', (tester) async {
        final (context, client, spy) = await pumpHost(tester);
        final (item, version) = second.value;

        var firstOver = false;
        unawaited(
          navigateToVideoPlayer(
            context,
            metadata: movie,
            selectedMediaIndex: version == null ? null : 0,
          ).whenComplete(() => firstOver = true),
        );
        await tester.pump();
        unawaited(navigateToVideoPlayer(context, metadata: item, selectedMediaIndex: version));
        await tester.pump();
        expect(client.fetchCalls, 2);
        expect(firstOver, isTrue);
        expect(startNotices(), hasLength(1), reason: 'the notice of the first left with it');

        if (order == 'last') {
          client.release(movie);
          await tester.pump();
          expect(spy.players, isEmpty, reason: 'the first gave way');
          client.release(item);
        } else {
          client.releaseLast(item);
          await tester.pump();
          client.release(movie);
        }
        await tester.pump();
        await tester.pump();

        final player = spy.onlyPlayer(context);
        expect(player.metadata.id, item.id);
        expect(player.selectedMediaIndex, version ?? 0);
        expect(startNotices(), isEmpty);

        // Both are free again.
        client.answerAtOnce = movie;
        unawaited(navigateToVideoPlayer(context, metadata: movie));
        await tester.pump();
        expect(spy.players, hasLength(2));
      });
    }
  }

  // Play alone asks for nothing new. These say something themselves, so they
  // start, also while the same title still waits for its server.
  final deliberate = <String, (Future<bool?> Function(BuildContext), void Function(VideoPlayerScreen))>{
    'a download': (
      (context) => navigateToVideoPlayer(context, metadata: movie, isOffline: true),
      (player) => expect(player.isOffline, isTrue),
    ),
    'from the beginning': (
      (context) => playFromBeginning(context, movie.copyWith(viewOffsetMs: 5000)),
      (player) => expect(player.metadata.viewOffsetMs, 0),
    ),
    'a named place': (
      (context) => navigateToVideoPlayer(
        context,
        metadata: movie,
        resolveWatchState: false,
        startPosition: const Duration(minutes: 7),
      ),
      (player) => expect(player.startPosition, const Duration(minutes: 7)),
    ),
  };
  for (final start in deliberate.entries) {
    testWidgets('${start.key} starts while the same title waits for its server', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      var over = false;
      unawaited(navigateToVideoPlayer(context, metadata: movie).whenComplete(() => over = true));
      await tester.pump(const Duration(seconds: 1));

      unawaited(start.value.$1(context));
      await tester.pump();
      start.value.$2(spy.onlyPlayer(context));
      expect(over, isTrue);

      client.release(movie);
      await tester.pump(const Duration(seconds: 10));
      expect(spy.players, hasLength(1), reason: 'the late answer opens nothing over it');
      expect(startNotices(), isEmpty);
    });

    testWidgets('${start.key} first, then Play in the same frame: one player, the first', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      client.answerAtOnce = movie;
      unawaited(start.value.$1(context));
      unawaited(navigateToVideoPlayer(context, metadata: movie));
      await tester.pump();
      await tester.pump();
      start.value.$2(spy.onlyPlayer(context));
    });
  }

  for (final chosenFirst in [true, false]) {
    testWidgets('a version chosen by its source alone wins from Play, '
        '${chosenFirst ? 'first' : 'last'}', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      void choose() => unawaited(navigateToVideoPlayer(context, metadata: movie, selectedMediaSourceId: 'source-4k'));
      void play() => unawaited(navigateToVideoPlayer(context, metadata: movie));
      chosenFirst ? choose() : play();
      await tester.pump();
      chosenFirst ? play() : choose();
      await tester.pump();
      client.releaseAll(movie);
      await tester.pump();
      await tester.pump();
      expect(spy.onlyPlayer(context).selectedMediaSourceId, 'source-4k');
    });
  }

  group('live TV follows the same rule', () {
    final channel = LiveTvChannel(key: 'ch1', title: 'One', serverId: 'server_1', liveDvrKey: 'dvr');
    void tune(BuildContext context) {
      final servers = context.read<MultiServerProvider>()
        ..debugSetLiveTvServersForTesting([LiveTvServerInfo(serverId: 'server_1', dvrKey: 'dvr')]);
      unawaited(navigateToLiveTv(context, multiServer: servers, channel: channel, channels: [channel]));
    }

    testWidgets('a waiting film gives way to a channel and never opens over it', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      var filmOver = false;
      unawaited(navigateToVideoPlayer(context, metadata: movie).whenComplete(() => filmOver = true));
      await tester.pump(const Duration(seconds: 1));
      tune(context);
      await tester.pump();
      expect(spy.onlyPlayer(context).live, isNotNull);
      expect(filmOver, isTrue);
      client.release(movie);
      await tester.pump(const Duration(seconds: 10));
      expect(spy.players, hasLength(1));
      expect(find.text(t.notices.serverSilentTitle), findsNothing);
    });

    testWidgets('a film in the frame that mounts the channel opens no second player, after it one does', (
      tester,
    ) async {
      final (context, client, spy) = await pumpHost(tester);
      client.answerAtOnce = movie;
      tune(context);
      unawaited(navigateToVideoPlayer(context, metadata: movie));
      await tester.pump();
      await tester.pump();
      expect(spy.onlyPlayer(context).live, isNotNull);
      unawaited(navigateToVideoPlayer(context, metadata: movie));
      await tester.pump();
      expect(spy.players, hasLength(2));
    });
  });

  testWidgets('a file that replaces the player on screen gives up a waiting start', (tester) async {
    final (context, client, spy) = await pumpHost(tester);
    var over = false;
    unawaited(navigateToVideoPlayer(context, metadata: movie).whenComplete(() => over = true));
    await tester.pump(const Duration(seconds: 1));
    // The player on screen.
    unawaited(Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SizedBox.shrink())));
    await tester.pumpAndSettle();
    unawaited(
      navigateToVideoPlayer(
        context,
        metadata: movie.copyWith(id: 'file'),
        resolveWatchState: false,
        isOffline: true,
        usePushReplacement: true,
      ),
    );
    await tester.pump();
    expect(over, isTrue);
    client.release(movie);
    await tester.pump(const Duration(seconds: 10));
    expect(spy.replaced, hasLength(1));
    expect(spy.players, isEmpty);
  });

  group('a handoff from the phone always gets an answer', () {
    PlaybackHandoffRequest request(String id) => PlaybackHandoffRequest(
      id: id,
      serverId: 'server_1',
      itemId: 'movie_1',
      positionMs: 420000,
      title: 'Movie 1',
      from: 'iPhone',
    );

    testWidgets('it plays while the same title waits for its server', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      unawaited(navigateToVideoPlayer(context, metadata: movie));
      await tester.pump(const Duration(seconds: 1));
      client.answerAtOnce = movie;
      unawaited(receivePlaybackHandoff(context, request('over')));
      await tester.pump();
      await tester.pump();
      expect(spy.onlyPlayer(context).startPosition, const Duration(minutes: 7));
      expect(spy.onlyPlayer(context).handoffId, 'over');
      expect(playbackHandoffLedger.outcomeOf('over'), isNull, reason: 'the player answers once it plays');
      client.release(movie);
      await tester.pump(const Duration(seconds: 20));
      expect(spy.players, hasLength(1));
    });

    testWidgets('without a player it hears that it failed', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      client.answerAtOnce = movie;
      // Its player is on its way to the screen, so no second one may follow.
      unawaited(navigateToVideoPlayer(context, metadata: movie));
      await tester.idle();
      expect(spy.players, hasLength(1));
      unawaited(receivePlaybackHandoff(context, request('late')));
      await tester.idle();
      expect(spy.players, hasLength(1));
      expect(playbackHandoffLedger.outcomeOf('late'), PlaybackHandoffOutcome.failed);
      await tester.pump(const Duration(seconds: 20));
    });
  });

  testWidgets('back to the first title plays the first title', (tester) async {
    final (context, client, spy) = await pumpHost(tester);
    final other = movie.copyWith(id: 'movie_2');
    for (final item in [movie, other, movie]) {
      unawaited(navigateToVideoPlayer(context, metadata: item));
      await tester.pump();
    }
    expect(client.fetchCalls, 3);
    for (final item in [movie, other, movie]) {
      client.release(item);
    }
    await tester.pump();
    await tester.pump();
    expect(spy.onlyPlayer(context).metadata.id, 'movie_1');
  });

  testWidgets('another title in the frame that mounts the player opens no second player', (tester) async {
    final (context, client, spy) = await pumpHost(tester);
    unawaited(navigateToVideoPlayer(context, metadata: movie));
    await tester.pump();
    client.release(movie);
    await tester.idle();
    expect(spy.players, hasLength(1));

    unawaited(navigateToVideoPlayer(context, metadata: movie.copyWith(id: 'movie_2')));
    await tester.idle();
    expect(client.fetchCalls, 1);
    await tester.pump();
    expect(spy.players, hasLength(1));
    expect(startNotices(), isEmpty);
  });

  testWidgets('a question of the first title leaves when another start takes over', (tester) async {
    final (context, client, spy) = await pumpHost(tester);
    unawaited(navigateToVideoPlayer(context, metadata: movie));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text(t.notices.serverSilentTitle), findsOneWidget);
    final other = movie.copyWith(id: 'movie_2');
    unawaited(navigateToVideoPlayer(context, metadata: other));
    await tester.pumpAndSettle();
    expect(find.text(t.notices.serverSilentTitle), findsNothing);
    client.releaseLast(other);
    client.release(movie);
    await tester.pump();
    await tester.pump();
    expect(spy.onlyPlayer(context).metadata.id, 'movie_2');
  });

  for (final asked in [false, true]) {
    testWidgets('a start that waits gives way to the profile chooser; question up: $asked', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      var over = false;
      unawaited(navigateToVideoPlayer(context, metadata: movie).whenComplete(() => over = true));
      await tester.pump(asked ? const Duration(seconds: 5) : const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(t.notices.serverSilentTitle), asked ? findsOneWidget : findsNothing);

      // Only the route: the chooser itself needs a whole profile session, so
      // it is gone again before a frame builds it.
      final chooser = ProfileSwitchScreen.gateRoute();
      final navigator = Navigator.of(context);
      unawaited(navigator.push(chooser));
      await tester.idle();
      navigator.removeRoute(chooser);

      // The answer is for whoever watched before the chooser.
      client.release(movie);
      await tester.pumpAndSettle();
      expect(over, isTrue);
      expect(spy.players, isEmpty);
      expect(find.text(t.notices.serverSilentTitle), findsNothing);
      expect(startNotices(), isEmpty);
    });
  }

  testWidgets('an explicit restart skips the refetch and still pushes once', (tester) async {
    final (context, client, spy) = await pumpHost(tester);

    unawaited(playFromBeginning(context, movie));
    unawaited(playFromBeginning(context, movie));
    await tester.pump();
    await tester.pump();

    expect(client.fetchCalls, 0);
    expect(spy.names.where((name) => name == kVideoPlayerRouteName), hasLength(1));
  });

  group('a server that stays silent (DEC-233)', () {
    // What the row or the page holds, and what the server would say.
    const known = 3 * 60 * 1000;
    const elsewhere = 45 * 60 * 1000;
    final stored = movie.copyWith(viewOffsetMs: known);
    final answer = movie.copyWith(viewOffsetMs: elsewhere);
    final question = find.text(t.notices.serverSilentTitle);
    final keepWaiting = find.widgetWithText(TextButton, 'Keep waiting');
    final playNow = find.widgetWithText(FilledButton, 'Play now');

    /// Starts and waits until the question stands.
    Future<Future<bool?>> silentStart(WidgetTester tester, BuildContext context) async {
      final start = navigateToVideoPlayer(context, metadata: stored);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(question, findsOneWidget);
      return start;
    }

    Future<void> settle(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('an answer at once starts the player without a frame, a wait or a question', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      client.answerAtOnce = answer;
      final before = tester.binding.clock.now();

      unawaited(navigateToVideoPlayer(context, metadata: stored));
      // Microtasks only: no frame is drawn and the clock stands still.
      await tester.idle();

      expect(spy.onlyPlayer(context).metadata.viewOffsetMs, elsewhere);
      expect(tester.binding.clock.now(), before);
      // The binding fails the test on a timer that is still pending here.
      await tester.pump();
      expect(question, findsNothing);
    });

    testWidgets('an answer just inside five seconds asks nothing, also not later', (tester) async {
      final (context, client, spy) = await pumpHost(tester);

      unawaited(navigateToVideoPlayer(context, metadata: stored));
      await tester.pump(const Duration(milliseconds: 4900));
      expect(question, findsNothing);
      client.release(answer);
      await tester.idle();
      expect(spy.onlyPlayer(context).metadata.viewOffsetMs, elsewhere);

      await tester.pump(const Duration(seconds: 30));
      expect(question, findsNothing);
      expect(spy.pushed, hasLength(1));
    });

    testWidgets('after five seconds it asks, names the drawback, and focus is on Keep waiting', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      unawaited(navigateToVideoPlayer(context, metadata: stored));
      await tester.pump(const Duration(milliseconds: 4999));
      expect(question, findsNothing);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pumpAndSettle();

      expect(question, findsOneWidget);
      expect(find.textContaining('you may lose newer progress from another device'), findsOneWidget);
      expect(playNow, findsOneWidget);
      expect(spy.players, isEmpty);
      final focused = FocusManager.instance.primaryFocus!.context!;
      expect(find.ancestor(of: keepWaiting, matching: find.byWidget(focused.widget)), findsWidgets);
      expect(find.ancestor(of: playNow, matching: find.byWidget(focused.widget)), findsNothing);

      // The impatient Select therefore loses nothing.
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(question, findsNothing);
      expect(spy.players, isEmpty);
      expect(startNotices(), hasLength(1), reason: 'the start is still running, and says so');

      // Gives the guard back; it outlives a test.
      client.release(answer);
      await settle(tester);
    });

    testWidgets('Keep waiting asks once and plays from the answer', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      unawaited(await silentStart(tester, context));

      await tester.tap(keepWaiting);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 60));
      expect(question, findsNothing);
      expect(spy.players, isEmpty);

      client.release(answer);
      await settle(tester);
      expect(spy.onlyPlayer(context).metadata.viewOffsetMs, elsewhere);
      expect(startNotices(), isEmpty);
    });

    for (final late in ['answer', 'error']) {
      testWidgets('Play now uses the position of this device, and a late $late changes nothing', (tester) async {
        final (context, client, spy) = await pumpHost(tester);
        unawaited(await silentStart(tester, context));

        await tester.tap(playNow);
        await settle(tester);
        expect(spy.onlyPlayer(context).metadata.viewOffsetMs, known);
        expect(spy.onlyPlayer(context).resumeProgressIsFresh, isFalse, reason: 'the server never said so');
        expect(question, findsNothing);
        expect(startNotices(), isEmpty);

        late == 'answer' ? client.release(answer) : client.fail();
        await settle(tester);
        expect(spy.players, hasLength(1));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('an answer while it asks takes the question away and plays from there', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      unawaited(await silentStart(tester, context));

      client.release(answer);
      await settle(tester);
      expect(question, findsNothing);
      expect(spy.onlyPlayer(context).metadata.viewOffsetMs, elsewhere);
      expect(startNotices(), isEmpty);
    });

    testWidgets('an error while it asks starts nothing: it stays, and the server is asked again', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      unawaited(await silentStart(tester, context));

      client.fail();
      await settle(tester);
      expect(question, findsOneWidget);
      expect(spy.players, isEmpty);
      await tester.pump(const Duration(seconds: 5));
      expect(client.fetchCalls, 2);

      client.release(answer);
      await settle(tester);
      expect(question, findsNothing);
      expect(spy.onlyPlayer(context).metadata.viewOffsetMs, elsewhere);
    });

    testWidgets('no answer after Keep waiting: it asks again, every time, and never starts by itself', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      unawaited(await silentStart(tester, context));

      for (var round = 1; round <= 3; round++) {
        await tester.tap(keepWaiting);
        await tester.pumpAndSettle();
        expect(question, findsNothing);
        await tester.pump(const Duration(seconds: 6));
        expect(client.fetchCalls, round);
        client.fail();
        await tester.pumpAndSettle();
        expect(question, findsOneWidget, reason: 'round $round');
        expect(spy.players, isEmpty);
        await tester.pump(const Duration(seconds: 5));
      }

      await tester.tap(playNow);
      await settle(tester);
      expect(spy.onlyPlayer(context).metadata.viewOffsetMs, known);
      expect(startNotices(), isEmpty);
      await tester.pump(const Duration(minutes: 1));
      expect(client.fetchCalls, 4, reason: 'nothing is asked for a start that is over');
    });

    testWidgets('a server that refuses at once is not asked more than once in five seconds', (tester) async {
      final (context, client, _) = await pumpHost(tester);
      unawaited(await silentStart(tester, context));
      client.refuseAtOnce = true;
      client.fail();
      await tester.pump();
      final asked = client.fetchCalls;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(client.fetchCalls - asked, inInclusiveRange(3, 4), reason: 'asked again, but not in a rush');
      expect(question, findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
    });

    group('without a TV', () {
      setUp(() => TvDetectionService.debugSetAppleTVOverride(false));
      Iterable<Notice> waiting() => noticeController.visible
          .map((entry) => entry.notice)
          .where((notice) => notice.title == t.notices.serverSilentWaitingTitle);

      testWidgets('Keep waiting shows that it waits, until the player opens', (tester) async {
        final (context, client, spy) = await pumpHost(tester);
        unawaited(await silentStart(tester, context));
        expect(waiting(), isEmpty);

        await tester.tap(keepWaiting);
        await tester.pumpAndSettle();
        expect(waiting().single.busy, isTrue);
        expect(waiting().single.body, movie.title);

        // Never together with the question: on a small phone it would lie over it.
        client.fail();
        await settle(tester);
        expect(question, findsOneWidget);
        expect(waiting(), isEmpty);
        await tester.tap(keepWaiting);
        await tester.pumpAndSettle();
        expect(waiting(), hasLength(1));
        await tester.pump(const Duration(seconds: 5));

        client.release(answer);
        await settle(tester);
        expect(spy.players, hasLength(1));
        expect(waiting(), isEmpty);
      });

      testWidgets('Cancel in it stops the start and frees the title', (tester) async {
        final (context, client, spy) = await pumpHost(tester);
        final start = await silentStart(tester, context);
        await tester.tap(keepWaiting);
        await tester.pumpAndSettle();
        waiting().single.primary!.onPressed();
        await tester.pump();
        expect(await start, isNull);
        expect(waiting(), isEmpty);
        client.release(answer);
        await settle(tester);
        expect(spy.players, isEmpty);

        client.answerAtOnce = answer;
        unawaited(navigateToVideoPlayer(context, metadata: stored));
        await tester.idle();
        expect(spy.players, hasLength(1));
        await tester.pump();
      });
    });

    final waysOut = <String, Future<void> Function(WidgetTester)>{
      'Menu': (tester) => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      'the system back button': (tester) => tester.binding.handlePopRoute(),
      'a tap beside it': (tester) => tester.tapAt(const Offset(5, 5)),
    };
    for (final way in waysOut.entries) {
      testWidgets('${way.key} cancels the start and frees the title', (tester) async {
        final (context, client, spy) = await pumpHost(tester);
        final start = await silentStart(tester, context);

        await way.value(tester);
        await tester.pumpAndSettle();
        expect(await start, isNull);
        expect(question, findsNothing);
        expect(startNotices(), isEmpty);

        client.release(answer);
        await settle(tester);
        expect(spy.players, isEmpty, reason: 'the late answer belongs to a start that is over');

        client.answerAtOnce = answer;
        unawaited(navigateToVideoPlayer(context, metadata: stored));
        await tester.idle();
        expect(spy.players, hasLength(1));
        await tester.pump();
      });
    }

    testWidgets('double presses never start two players', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      unawaited(await silentStart(tester, context));

      expect(await navigateToVideoPlayer(context, metadata: stored), isNull);
      expect(client.fetchCalls, 1, reason: 'the title is still starting');

      // Two presses before a frame, then the answer on top.
      await tester.tap(playNow);
      await tester.tap(playNow, warnIfMissed: false);
      client.release(answer);
      await settle(tester);
      expect(spy.players, hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a server that refuses from the start is asked every second, then the viewer is', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      client.refuseAtOnce = true;
      unawaited(navigateToVideoPlayer(context, metadata: stored));
      for (var i = 0; i < 49; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(client.fetchCalls, 5);
      expect(question, findsNothing);
      expect(spy.players, isEmpty);

      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(question, findsOneWidget);
      await tester.tap(playNow);
      await settle(tester);
      expect(spy.onlyPlayer(context).metadata.viewOffsetMs, known);
    });

    for (final away in [AppLifecycleState.hidden, AppLifecycleState.paused]) {
      for (final asked in [false, true]) {
        testWidgets('the app goes ${away.name} ${asked ? 'with' : 'before'} the question: the start is over', (
          tester,
        ) async {
          addTearDown(() => tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
          final (context, client, spy) = await pumpHost(tester);
          final start = navigateToVideoPlayer(context, metadata: stored);
          await tester.pump(Duration(seconds: asked ? 5 : 1));
          if (asked) {
            await tester.pumpAndSettle();
            expect(question, findsOneWidget);
          }

          tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
          if (away == AppLifecycleState.paused) {
            tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
          }
          var over = false;
          unawaited(start.whenComplete(() => over = true));
          // Once a server that answers unseen, once one that never does.
          if (!asked) client.release(answer);
          await tester.pump(const Duration(hours: 1));
          expect(over, isTrue);
          expect(client.fetchCalls, 1, reason: 'nothing is asked in the background');

          if (away == AppLifecycleState.paused) {
            tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
          }
          tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
          if (asked) client.release(answer);
          await tester.pumpAndSettle();
          expect(question, findsNothing);
          expect(startNotices(), isEmpty);
          expect(spy.players, isEmpty, reason: 'nothing plays by itself on the return');

          client.answerAtOnce = answer;
          unawaited(navigateToVideoPlayer(context, metadata: stored));
          await tester.idle();
          expect(spy.players, hasLength(1), reason: 'the title is free again');
          await tester.pump();
        });
      }
    }

    testWidgets('inactive only, for the control center or a call that rings, changes nothing', (tester) async {
      addTearDown(() => tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
      final (context, client, spy) = await pumpHost(tester);
      unawaited(await silentStart(tester, context));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump(const Duration(seconds: 1));
      expect(question, findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      client.release(answer);
      await settle(tester);
      expect(spy.onlyPlayer(context).metadata.viewOffsetMs, elsewhere);
    });

    testWidgets('a start in the background asks nobody and ends', (tester) async {
      addTearDown(() => tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
      final (context, client, spy) = await pumpHost(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      var over = false;
      unawaited(navigateToVideoPlayer(context, metadata: stored).whenComplete(() => over = true));
      await tester.pump(const Duration(seconds: 6));
      expect(over, isTrue);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      client.release(answer);
      await tester.pumpAndSettle();
      expect(question, findsNothing);
      expect(spy.players, isEmpty);
    });

    testWidgets('Menu stops the wait without the question, and still does what it does on the page', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      final menu = <LogicalKeyboardKey>[];
      final page = FocusNode(
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent) menu.add(event.logicalKey);
          return KeyEventResult.handled;
        },
      );
      addTearDown(page.dispose);
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => Focus(focusNode: page, autofocus: true, child: const SizedBox.shrink()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      unawaited(await silentStart(tester, context));
      await tester.tap(keepWaiting);
      await tester.pumpAndSettle();
      expect(startNotices(), hasLength(1));

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(startNotices(), isEmpty);
      expect(menu, [LogicalKeyboardKey.escape]);
      client.release(answer);
      await settle(tester);
      expect(spy.players, isEmpty);
    });

    testWidgets('a start whose screen went away does not hold its title', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      late BuildContext row;
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (context) {
              row = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      unawaited(navigateToVideoPlayer(row, metadata: stored));
      await tester.pump();
      Navigator.of(context).pop();
      await tester.pumpAndSettle();

      client.answerAtOnce = answer;
      unawaited(navigateToVideoPlayer(context, metadata: stored));
      await tester.idle();
      expect(spy.players, hasLength(1));
      await tester.pump();
      expect(startNotices(), isEmpty);
    });

    testWidgets('a screen that went away takes its notice along within five seconds', (tester) async {
      final (context, client, _) = await pumpHost(tester);
      unawaited(navigateToVideoPlayer(context, metadata: stored));
      await tester.pump(const Duration(seconds: 1));
      expect(startNotices(), hasLength(1));
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pump(const Duration(seconds: 5));
      expect(startNotices(), isEmpty);
      client.release(answer);
      await tester.pump();
    });

    testWidgets('a screen that went away is asked nothing', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      final start = navigateToVideoPlayer(context, metadata: stored);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pump(const Duration(seconds: 10));
      expect(question, findsNothing);
      client.release(answer);
      await tester.pump();
      expect(await start, isNull);
      expect(spy.players, isEmpty);
    });

    // V29: a start that still waits is over once the viewer is on another page.
    group('another page while it waits', () {
      Future<BuildContext> openPage(WidgetTester tester, BuildContext host, {ValueNotifier<bool>? inFront}) async {
        late BuildContext page;
        unawaited(
          Navigator.of(host).push(
            MaterialPageRoute<void>(
              builder: (_) => ValueListenableBuilder<bool>(
                valueListenable: inFront ?? ValueNotifier(true),
                builder: (_, shown, _) => TickerMode(
                  enabled: shown,
                  child: Builder(
                    builder: (context) {
                      page = context;
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        return page;
      }

      testWidgets('a page opened over it: the answer starts nothing', (tester) async {
        final (context, client, spy) = await pumpHost(tester);
        final start = navigateToVideoPlayer(context, metadata: stored);
        await tester.pump(const Duration(seconds: 1));
        await openPage(tester, context);
        // A page that covers the first one ends the start once it is in.
        expect(await start, isNull);
        expect(startNotices(), isEmpty);
        client.release(answer);
        await tester.pump();
        expect(spy.players, isEmpty);
      });

      testWidgets('a page opened over it is asked nothing, and the notice goes within five seconds', (tester) async {
        final (context, client, spy) = await pumpHost(tester);
        final start = navigateToVideoPlayer(context, metadata: stored);
        await tester.pump(const Duration(seconds: 1));
        expect(startNotices(), hasLength(1));
        await openPage(tester, context);
        await tester.pump(const Duration(seconds: 5));
        await tester.pump();
        expect(question, findsNothing);
        expect(startNotices(), isEmpty);
        expect(await start, isNull);
        client.release(answer);
        await tester.pump();
        expect(spy.players, isEmpty);
      });

      testWidgets('the title is free again for a start from the new page', (tester) async {
        final (context, client, spy) = await pumpHost(tester);
        unawaited(navigateToVideoPlayer(context, metadata: stored));
        await tester.pump(const Duration(seconds: 1));
        final page = await openPage(tester, context);
        await tester.pump(const Duration(seconds: 5));
        client.answerAtOnce = answer;
        unawaited(navigateToVideoPlayer(page, metadata: stored));
        await tester.idle();
        expect(spy.players, hasLength(1));
        await tester.pump();
      });

      testWidgets('a tab that goes out of sight ends the start at once', (tester) async {
        final (context, client, spy) = await pumpHost(tester);
        final inFront = ValueNotifier(true);
        addTearDown(inFront.dispose);
        final tab = await openPage(tester, context, inFront: inFront);
        final start = navigateToVideoPlayer(tab, metadata: stored);
        await tester.pump(const Duration(seconds: 1));
        expect(startNotices(), hasLength(1));
        inFront.value = false;
        await tester.pump();
        await tester.pump();
        expect(await start, isNull);
        expect(startNotices(), isEmpty);
        client.release(answer);
        await tester.pump();
        expect(spy.players, isEmpty);
      });

      testWidgets('a dialog over the page is no other page: the answer still plays', (tester) async {
        final (context, client, spy) = await pumpHost(tester);
        unawaited(navigateToVideoPlayer(context, metadata: stored));
        await tester.pump(const Duration(seconds: 1));
        unawaited(showDialog<void>(context: context, builder: (_) => const SizedBox.shrink()));
        await tester.pump(const Duration(seconds: 1));
        client.release(answer);
        await tester.pump();
        await tester.pump();
        expect(spy.players, hasLength(1));
      });

      testWidgets('a start from a tab that was already out of sight is left alone', (tester) async {
        final (context, client, spy) = await pumpHost(tester);
        final inFront = ValueNotifier(false);
        addTearDown(inFront.dispose);
        final tab = await openPage(tester, context, inFront: inFront);
        unawaited(navigateToVideoPlayer(tab, metadata: stored));
        await tester.pump(const Duration(seconds: 1));
        client.release(answer);
        await tester.pump();
        await tester.pump();
        expect(spy.players, hasLength(1));
      });

      testWidgets('the question does not count as another page, a page over the question does', (tester) async {
        final (context, client, spy) = await pumpHost(tester);
        final start = await silentStart(tester, context);
        await tester.pump(const Duration(seconds: 6));
        expect(question, findsOneWidget);
        await openPage(tester, context);
        client.release(answer);
        await tester.pump();
        await tester.pumpAndSettle();
        expect(await start, isNull);
        expect(question, findsNothing);
        expect(spy.players, isEmpty);
      });
    });
  });

  // `tvos.playback.silent-server`, with the real client and the server that
  // scenario talks to.
  group('the Verify fixture server that answers late', () {
    final question = find.text(t.notices.serverSilentTitle);

    Future<(BuildContext, PleyaFakeServer, MediaItem, _RouteSpy)> pumpFixture(WidgetTester tester) async {
      final server = PleyaFakeServer.standalone();
      applyNamedFixture(server, 'catalog.mixed.v1');
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      PleyaServerApiCache.initializeWithEncoder(db, (data) async => jsonEncode(data));
      final client = server.client();
      final (context, spy) = await pumpHostWith(tester, client);
      MediaItem? film;
      unawaited(
        client.refreshCapabilities().then((_) async {
          final id = server.items.values.firstWhere((item) => item['kind'] == 'movie')['id'] as String;
          film = await client.fetchItem(id);
        }),
      );
      for (var i = 0; i < 20 && film == null; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      addTearDown(() async {
        client.close();
        await db.close();
      });
      server.requests.clear();
      return (context, server, film!, spy);
    }

    /// The page of [film] as the TV opens it, with the remote on Play.
    Future<void> openPage(WidgetTester tester, BuildContext context, MediaItem film) async {
      final hidden = HiddenLibrariesProvider();
      addTearDown(hidden.dispose);
      const size = Size(1038, 584);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TranslationProvider(
              child: ChangeNotifierProvider<HiddenLibrariesProvider>.value(
                value: hidden,
                child: Theme(
                  data: monoTheme(dark: true),
                  child: withProfileNavigationScope(
                    child: InputModeTracker(
                      child: MainScreenFocusScope(
                        focusSidebar: () {},
                        focusContent: () {},
                        isSidebarFocused: false,
                        sideNavigationWidth: 0,
                        child: TvDisplayMetrics(
                          size: size,
                          child: TvNestedRouteScope(
                            dismiss: ([_]) {},
                            markResult: (_) {},
                            child: MediaDetailScreen(metadata: film),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
    }

    /// What a scenario reads off [id]: from the registry in a Verify build, off
    /// the widget that fills it everywhere else. Null: not on screen.
    bool? focused(WidgetTester tester, String id) {
      final nodes = tester
          .widgetList<AutomationNode>(find.byWidgetPredicate((widget) => widget is AutomationNode && widget.id == id))
          .toList();
      final has = nodes.isEmpty ? null : nodes.single.focusNode?.hasFocus ?? false;
      if (kPleyaVerify) {
        final declared = (AutomationRegistry.instance.snapshot()['declared']! as List).cast<Map<String, Object?>>();
        final entries = declared.where((entry) => entry['id'] == id).toList();
        expect(entries.isEmpty ? null : entries.single['focused'], has);
      }
      return has;
    }

    /// Select on Play while the server is silent, up to the question.
    Future<void> silentStart(WidgetTester tester, PleyaFakeServer server, Duration latency, {int count = 1}) async {
      expect(focused(tester, AutomationIds.mediaDetailPlay), isTrue);
      server.queueLatency(latency, count: count, pathPrefix: '/items/');
      // Something else the app asks in between does not use the wait up.
      unawaited(server.handle(http.Request('GET', Uri.parse('http://fixture/pleya/v1/info'))));
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump(const Duration(milliseconds: 4900));
      expect(question, findsNothing);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 500));
      expect(question, findsOneWidget);
      expect(focused(tester, AutomationIds.playbackStartKeepWaiting), isTrue);
      final playNow = tester.getRect(find.text(t.notices.serverSilentPlayNow));
      expect((Offset.zero & tester.view.physicalSize).expandToInclude(playNow), Offset.zero & tester.view.physicalSize);
    }

    testWidgets('tvos.playback.silent-server, step by step: Menu cancels, keep waiting opens the player', (
      tester,
    ) async {
      final (context, server, film, spy) = await pumpFixture(tester);
      await openPage(tester, context, film);
      await silentStart(tester, server, const Duration(seconds: 12), count: 3);
      // The first request ran out; the question stands, without a second one.
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 1));
      expect(question, findsOneWidget);
      expect(focused(tester, AutomationIds.playbackStartKeepWaiting), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      expect(question, findsNothing);
      expect(focused(tester, AutomationIds.playbackStartKeepWaiting), isNull);
      expect(focused(tester, AutomationIds.mediaDetailPlay), isTrue);
      await tester.pump(const Duration(seconds: 5));
      expect(spy.players, isEmpty);

      await silentStart(tester, server, const Duration(seconds: 12), count: 3);
      // Select after the first request ran out, 11.5 seconds into the start.
      await tester.pump(const Duration(milliseconds: 4500));
      await tester.pump(const Duration(milliseconds: 1500));
      expect(focused(tester, AutomationIds.playbackStartKeepWaiting), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(focused(tester, AutomationIds.playbackStartKeepWaiting), isNull);
      expect(focused(tester, AutomationIds.mediaDetailPlay), isTrue);
      expect(spy.players, isEmpty);
      await tester.pump(const Duration(milliseconds: 7500));
      expect(question, findsNothing);
      expect(spy.players, isEmpty);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(spy.players, hasLength(1));
      expect(question, findsNothing);

      // The page may still have a wait of its own running.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 30));
    });
  });
}

/// Records what was pushed, then drops a player again: a real
/// [VideoPlayerScreen] would spin up mpv. Same approach as `discover_hero_activation_test.dart`.
class _RouteSpy extends NavigatorObserver {
  final pushed = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushed.add(route);
    if (route.settings.name != kVideoPlayerRouteName) return;
    scheduleMicrotask(() => route.navigator?.removeRoute(route));
  }

  final replaced = <Route<dynamic>>[];

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    replaced.add(newRoute!);
    scheduleMicrotask(() => newRoute.navigator?.removeRoute(newRoute));
  }

  Iterable<String?> get names => pushed.map((route) => route.settings.name);

  Iterable<Route<dynamic>> get players => pushed.where((route) => route.settings.name == kVideoPlayerRouteName);

  /// The one player that was started, without mounting it.
  VideoPlayerScreen onlyPlayer(BuildContext context) =>
      (players.single as PageRoute<dynamic>).buildPage(context, kAlwaysCompleteAnimation, kAlwaysDismissedAnimation)
          as VideoPlayerScreen;
}

class _BlockingClient implements MediaServerClient {
  int fetchCalls = 0;

  /// Set: every fetch is answered in the microtask that asked.
  MediaItem? answerAtOnce;
  bool refuseAtOnce = false;
  final _pending = <Completer<MediaItem?>>[];

  /// Answers everything still asked for. A start that was refused at the door
  /// asked nothing, so the number of requests differs per order.
  void releaseAll(MediaItem? item) {
    while (_pending.isNotEmpty) {
      release(item);
    }
  }

  /// Answers the oldest open fetch.
  void release(MediaItem? item) => _pending.removeAt(0).complete(item);
  void releaseLast(MediaItem? item) => _pending.removeLast().complete(item);
  void fail() => _pending.removeAt(0).completeError(StateError('server unreachable'));

  @override
  ServerId get serverId => ServerId('server_1');

  @override
  String? get serverName => 'Server';

  @override
  MediaBackend get backend => MediaBackend.plex;

  @override
  ServerCapabilities get capabilities => ServerCapabilities.plex;

  @override
  Future<MediaItem?> fetchItem(String id) {
    fetchCalls++;
    if (refuseAtOnce) return Future.error(StateError('refused'));
    if (answerAtOnce case final item?) return Future.value(item);
    final pending = Completer<MediaItem?>();
    _pending.add(pending);
    return pending.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
