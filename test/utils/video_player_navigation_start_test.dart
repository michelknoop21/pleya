import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/models/transcode_quality_preset.dart';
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
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/utils/video_player_navigation.dart';
import 'package:pleya/widgets/notice/notice.dart';
import 'package:pleya/widgets/notice/notice_controller.dart';
import 'package:provider/provider.dart';

import '../test_helpers/prefs.dart';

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

  Future<(BuildContext, _BlockingClient, _RouteSpy)> pumpHost(WidgetTester tester) async {
    await SettingsService.getInstance();
    final client = _BlockingClient();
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
    return (hostContext, client, spy);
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

  testWidgets('a failed refetch still starts playback and clears the notice', (tester) async {
    final (context, client, spy) = await pumpHost(tester);

    unawaited(navigateToVideoPlayer(context, metadata: movie));
    await tester.pump();
    client.fail();
    await tester.pump();
    await tester.pump();

    expect(spy.names, contains(kVideoPlayerRouteName));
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

  testWidgets('an explicit restart skips the refetch and still pushes once', (tester) async {
    final (context, client, spy) = await pumpHost(tester);

    unawaited(playFromBeginning(context, movie));
    unawaited(playFromBeginning(context, movie));
    await tester.pump();
    await tester.pump();

    expect(client.fetchCalls, 0);
    expect(spy.names.where((name) => name == kVideoPlayerRouteName), hasLength(1));
  });

  group('a server that stays silent (DEC-XXX)', () {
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

    testWidgets('an error while it asks starts from this device, as a failed read always did', (tester) async {
      final (context, client, spy) = await pumpHost(tester);
      unawaited(await silentStart(tester, context));

      client.fail();
      await settle(tester);
      expect(question, findsNothing);
      expect(spy.onlyPlayer(context).metadata.viewOffsetMs, known);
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
    if (answerAtOnce case final item?) return Future.value(item);
    final pending = Completer<MediaItem?>();
    _pending.add(pending);
    return pending.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
