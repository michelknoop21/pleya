import 'dart:async';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pleya/database/app_database.dart';
import 'package:pleya/exceptions/media_server_exceptions.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_identity.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/media/unified/canonical_media_identity.dart';
import 'package:pleya/media/unified/carried_external_ids.dart';
import 'package:pleya/media/unified/source_availability.dart';
import 'package:pleya/media/unified/source_coverage_state.dart';
import 'package:pleya/media/unified/unified_media_group.dart';
import 'package:pleya/media/unified/unified_media_source.dart';
import 'package:pleya/media/unified/unified_route_context.dart';
import 'package:pleya/media/unified/unified_watch_state.dart';
import 'package:pleya/profiles/active_profile_provider.dart';
import 'package:pleya/profiles/profile.dart';
import 'package:pleya/providers/download_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/offline_mode_provider.dart';
import 'package:pleya/providers/offline_watch_provider.dart';
import 'package:pleya/providers/watch_state_store.dart';
import 'package:pleya/screens/tv/tv_unified_context_actions.dart';
import 'package:pleya/screens/tv/tv_unified_context_menu.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/download_manager_service.dart';
import 'package:pleya/services/download_storage_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/offline_watch_sync_service.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/pleya_server_api_cache.dart';
import 'package:pleya/services/pleya_server_client.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/unified_catalog/unified_copy_proof.dart';
import 'package:pleya/services/unified_catalog/unified_title_playback.dart';
import 'package:pleya/services/unified_catalog/unified_title_scope.dart';
import 'package:pleya/services/unified_catalog/watch_mark_order.dart';
import 'package:pleya/services/watch_actions.dart';
import 'package:pleya/utils/external_ids.dart';
import 'package:pleya/utils/watch_state_notifier.dart';
import 'package:provider/provider.dart';

import '../pleya_server/pleya_fake_server.dart';
import '../test_helpers/mirror_server.dart';
import '../test_helpers/prefs.dart';

/// Watch-state marks must survive their own server being unreachable, and that
/// question is per server.
///
/// [OfflineModeProvider.isOffline] answers a different one: it is false as soon
/// as *any* visible server is up. Routing on it alone meant a mark on a server
/// that was down took the online branch, hit a client that is registered
/// regardless of health, and was lost, while the identical mark with every
/// server down was queued and synced later. Same action, two durability
/// guarantees, decided by a server the item has nothing to do with.
class _UnreachableClient implements MediaServerClient {
  _UnreachableClient(this._id);

  final String _id;

  int markWatchedCalls = 0;

  @override
  ServerId get serverId => ServerId(_id);

  @override
  MediaBackend get backend => MediaBackend.plex;

  @override
  ServerCapabilities get capabilities => ServerCapabilities.plex;

  @override
  Future<void> markWatched(MediaItem item) async {
    markWatchedCalls++;
    // What an unreachable server actually does: the transport gives up.
    throw Exception('connection refused');
  }

  @override
  Future<void> markUnwatched(MediaItem item) async {
    throw Exception('connection refused');
  }

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _HealthyClient implements MediaServerClient {
  _HealthyClient(
    this._id, {
    this.ids = const ExternalIds(),
    this.matches = const [],
    this.seasons = const [],
    this.episodes = const [],
    this.lookupGate,
  });

  final String _id;
  final ExternalIds ids;
  final List<MediaItem> matches;
  final List<MediaItem> seasons;
  final List<MediaItem> episodes;
  final Future<void>? Function()? lookupGate;

  @override
  Future<List<MediaItem>> fetchPlayableDescendants(String parentId) async => episodes;

  @override
  Future<List<MediaItem>> fetchChildren(String parentId) async => seasons;

  @override
  Future<ExternalIds> fetchExternalIds(String itemId) async => ids;

  @override
  Future<List<MediaItem>> findAllByIdentity(MediaIdentity identity) async {
    await lookupGate?.call();
    return matches;
  }

  final List<({String itemId, bool watched})> writes = [];

  @override
  ServerId get serverId => ServerId(_id);

  @override
  MediaBackend get backend => MediaBackend.plex;

  @override
  ServerCapabilities get capabilities => ServerCapabilities.plex;

  @override
  Future<void> markWatched(MediaItem item) async => writes.add((itemId: item.id, watched: true));

  @override
  Future<void> markUnwatched(MediaItem item) async => writes.add((itemId: item.id, watched: false));

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ReadingShow extends _HealthyClient {
  _ReadingShow(super.id, {required super.seasons, required super.episodes});

  late final reading = Completer<void>();
  late final resume = Completer<void>();

  @override
  Future<List<MediaItem>> fetchPlayableDescendants(String parentId) async {
    if (!reading.isCompleted) reading.complete();
    await resume.future;
    return super.fetchPlayableDescendants(parentId);
  }
}

/// Answers, and refuses every write.
class _RefusingClient extends _HealthyClient {
  _RefusingClient(super.id, {Object? failure}) : _failure = failure ?? Exception('server hiccup');

  final Object _failure;

  @override
  Future<void> markWatched(MediaItem item) async => throw _failure;
}

/// Refuses what is in [failures], takes the rest.
class _PartlyFailing extends _HealthyClient {
  _PartlyFailing(super.id, this.failures, {super.seasons, super.episodes});

  final Map<String, Object> failures;

  @override
  Future<void> markWatched(MediaItem item) async {
    if (failures[item.id] case final failure?) throw failure;
    return super.markWatched(item);
  }

  @override
  Future<void> markUnwatched(MediaItem item) async {
    if (failures[item.id] case final failure?) throw failure;
    return super.markUnwatched(item);
  }
}

/// Runs [onWrite] after each mark, as a viewer who does something meanwhile.
class _Interrupted extends _HealthyClient {
  _Interrupted(super.id, {super.seasons, super.episodes, this.onWrite});

  final Future<void> Function(MediaItem item)? onWrite;

  @override
  Future<void> markWatched(MediaItem item) async {
    await super.markWatched(item);
    await onWrite?.call(item);
  }
}

class _Profiles extends ChangeNotifier implements ActiveProfileProvider {
  _Profiles(this.id);

  String id;

  @override
  String? get activeId => id;

  @override
  Profile? get active => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SwitchesThenFails extends _HealthyClient {
  _SwitchesThenFails(super.id, this.onWrite);

  final VoidCallback onWrite;

  @override
  Future<void> markWatched(MediaItem item) async {
    onWrite();
    throw const SocketException('server went away');
  }
}

class _SeasonPlex extends MirrorServer {
  _SeasonPlex({super.backend}) : super('b');

  final reads = <String>[];
  final sent = Completer<void>();
  final answer = Completer<void>();

  @override
  Future<List<MediaItem>> fetchPlayableDescendants(String parentId) async {
    reads.add(token);
    return [
      for (final id in ['ep-1', 'ep-2']) _itemOn('b', id).copyWith(kind: MediaKind.episode, parentId: parentId),
    ];
  }

  @override
  Future<void> markWatched(MediaItem item) async {
    await super.markWatched(item);
    sent.complete();
    await answer.future;
  }
}

class _ReadingSeason extends _SeasonPlex {
  final reading = Completer<void>();
  final resume = Completer<void>();

  @override
  Future<List<MediaItem>> fetchPlayableDescendants(String parentId) async {
    reading.complete();
    await resume.future;
    return super.fetchPlayableDescendants(parentId);
  }
}

class _ReadingEpisode extends _SeasonPlex {
  final reading = Completer<void>();
  final resume = Completer<void>();

  @override
  Future<MediaItem> fetchItem(String id) async {
    reading.complete();
    await resume.future;
    return _itemOn('b', id).copyWith(kind: MediaKind.episode, parentId: 'season');
  }

  @override
  Future<MediaItem> readCopyState(String id) => fetchItem(id);
}

/// Takes a write and does not answer until told to.
class _HungClient extends _HealthyClient {
  _HungClient(super.id);

  /// Made inside `runAsync`: a future from the fake zone never hears its
  /// completion out there.
  late final sent = Completer<void>();
  late Completer<void> answer;

  @override
  Future<void> markWatched(MediaItem item) {
    writes.add((itemId: item.id, watched: true));
    sent.complete();
    return answer.future;
  }
}

/// A watched mark goes out, hangs, and comes back as a server error once told.
class _SlowFailure extends _HealthyClient {
  _SlowFailure(super.id, {this.unwatchedFails = false});

  final bool unwatchedFails;

  /// Made inside `runAsync`, like [_HungClient.answer].
  late Completer<void> answer;

  static Never _serverError() =>
      throw MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 503);

  @override
  Future<void> markWatched(MediaItem item) async {
    await answer.future;
    _serverError();
  }

  @override
  Future<void> markUnwatched(MediaItem item) async {
    if (unwatchedFails) _serverError();
    return super.markUnwatched(item);
  }
}

/// Hands out the real answers, after something changed meanwhile.
class _SlowTitle implements UnifiedTitlePlayback {
  _SlowTitle(this._title, {this.onCopies, this.holdUntil});

  final UnifiedTitlePlayback _title;
  final VoidCallback? onCopies;
  final Future<void>? Function()? holdUntil;

  @override
  bool holds(MediaItem item) => _title.holds(item);

  @override
  Future<List<MediaItem>> copiesOf(MediaItem item, {List<ListedCopy>? reached}) async {
    final copies = await _title.copiesOf(item, reached: reached);
    onCopies?.call();
    await holdUntil?.call();
    return copies;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Fails every token round: `queueFailure` lasts one request, and a write can
/// make several.
class _FailingRefresh extends http.BaseClient {
  _FailingRefresh(this.server, this.status, this.code) : inner = server.asHttpClient();

  final PleyaFakeServer server;
  final http.Client inner;
  final int status;
  final String code;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (request.url.path.contains('/auth/refresh')) {
      server.queueFailure(pathPrefix: '/auth/refresh', status: status, errorCode: code);
    }
    return inner.send(request);
  }
}

MediaItem _itemOn(String serverId, String id) =>
    MediaItem(id: id, backend: MediaBackend.plex, kind: MediaKind.movie, title: 'Dune', serverId: serverId);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late MultiServerManager serverManager;
  late OfflineWatchSyncService syncService;
  late DownloadManagerService downloadManager;
  late DownloadProvider downloadProvider;
  late OfflineWatchProvider offlineWatch;
  late MultiServerProvider multiServer;
  late OfflineModeProvider offlineMode;

  setUp(() async {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    await SettingsService.getInstance();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    PlexApiCache.initialize(db);
    PleyaServerApiCache.initialize(db);
    serverManager = MultiServerManager();
    for (final server in const ['a', 'b', 'c']) {
      serverManager.debugMarkAdministeredForTesting(ServerId(server));
    }
    syncService = OfflineWatchSyncService(database: db, serverManager: serverManager);

    downloadManager = DownloadManagerService(
      database: db,
      storageService: DownloadStorageService.instance,
      clientResolver: (serverId, {clientScopeId}) => null,
    );
    downloadManager.recoveryFuture = Future<void>.value();
    downloadProvider = DownloadProvider.forTesting(downloadManager: downloadManager, database: db);
    await downloadProvider.ensureInitialized();
    offlineWatch = OfflineWatchProvider(syncService: syncService, downloadProvider: downloadProvider);
  });

  tearDown(() async {
    offlineMode.dispose();
    multiServer.dispose();
    offlineWatch.dispose();
    downloadProvider.dispose();
    downloadManager.dispose();
    syncService.dispose();
    serverManager.dispose();
    await db.close();
  });

  /// Pumps the provider tree `WatchActions` reads from and hands back a context
  /// inside it.
  Future<BuildContext> pumpTree(
    WidgetTester tester, {
    _Profiles? profiles,
    WatchStateStore? store,
    WidgetBuilder? build,
  }) async {
    multiServer = MultiServerProvider(serverManager, DataAggregationService(serverManager));
    offlineMode = OfflineModeProvider(serverManager, multiServerProvider: multiServer);

    late BuildContext ctx;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          if (profiles != null) ChangeNotifierProvider<ActiveProfileProvider>.value(value: profiles),
          if (store != null) ChangeNotifierProvider.value(value: store),
          ChangeNotifierProvider<MultiServerProvider>.value(value: multiServer),
          ChangeNotifierProvider<OfflineModeProvider>.value(value: offlineMode),
          ChangeNotifierProvider<OfflineWatchProvider>.value(value: offlineWatch),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              ctx = context;
              return build?.call(context) ?? const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    return ctx;
  }

  /// A mark and everything it sets going for its copies.
  Future<WatchMarkOutcome?> markAll(WidgetTester tester, BuildContext ctx, MediaItem item, {bool watched = true}) =>
      tester.runAsync(() async {
        final outcome = await WatchActions.setWatched(ctx, item, watched: watched);
        await WatchActions.copiesReached();
        return outcome;
      });

  group('a mark on a title with more sources', () {
    UnifiedTitlePlayback titleOf(List<MediaItem> copies, {ExternalIds ids = const ExternalIds(tmdb: 1)}) {
      final sources = [for (final copy in copies) UnifiedMediaSource.fromItem(copy, externalIds: ids)];
      return UnifiedTitlePlayback(
        routeContext: UnifiedMediaRouteContext(
          groupId: 'g',
          identity: CanonicalMediaIdentity.movie(title: 'Dune', year: 2021),
          sourceKey: sources.first.sourceKey,
          titleSources: sources,
          availableSourceKeys: [for (final s in sources) s.sourceKey],
          coverage: SourceCoverageState.none,
          intent: UnifiedActivationIntent.details,
        ),
        sources: sources,
        gate: UnifiedSourceGate(
          clientFor: serverManager.getClient,
          isOnline: serverManager.isServerOnline,
          isAuthRejected: serverManager.authErrorServerIds.map(ServerId.new).contains,
          isVisible: (_) => true,
          isOwn: (_) => true,
          hiddenLibraryKeys: () => const {},
          isRestrictedProfile: () async => false,
        ),
      );
    }

    Future<BuildContext> scoped(WidgetTester tester, BuildContext tree, UnifiedTitlePlayback title) async {
      late BuildContext inside;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<MultiServerProvider>.value(value: multiServer),
            ChangeNotifierProvider<OfflineModeProvider>.value(value: offlineMode),
            ChangeNotifierProvider<OfflineWatchProvider>.value(value: offlineWatch),
          ],
          child: MaterialApp(
            home: UnifiedTitleScope(
              title: title,
              child: Builder(
                builder: (context) {
                  inside = context;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );
      return inside;
    }

    testWidgets('reaches every other source of the title', (tester) async {
      final other = _HealthyClient('b');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(other);
      final ctx = await scoped(tester, await pumpTree(tester), titleOf([_itemOn('a', 'dune'), _itemOn('b', 'dune')]));

      await markAll(tester, ctx, _itemOn('a', 'dune'));

      expect(other.writes, [(itemId: 'dune', watched: true)]);
    });

    testWidgets('a source that refuses is the caller\'s problem no more than a log line', (tester) async {
      final first = _HealthyClient('a');
      final last = _HealthyClient('c');
      serverManager
        ..debugRegisterClientForTesting(first)
        ..debugRegisterClientForTesting(_RefusingClient('b'))
        ..debugRegisterClientForTesting(last);
      final ctx = await scoped(
        tester,
        await pumpTree(tester),
        titleOf([_itemOn('a', 'dune'), _itemOn('b', 'dune'), _itemOn('c', 'dune')]),
      );

      final outcome = await markAll(tester, ctx, _itemOn('a', 'dune'));

      expect(outcome, WatchMarkOutcome.marked);
      expect(first.writes, hasLength(1));
      expect(last.writes, hasLength(1), reason: 'one refusal does not stop the source after it');
      final held = await tester.runAsync(() => db.getLatestWatchAction('b:dune'));
      expect(held?.actionType, 'mirroredWatched', reason: 'a refusal is retried like any queued write');
    });

    // What the server itself refused. A Pleya Server client that could not get a
    // token never asked: see 'a Pleya Server copy'.
    for (final (name, failure) in <(String, Object)>[
      ('a token Plex or Jellyfin rejected', const MediaServerAuthException('rejected', statusCode: 401)),
      ('a 403', MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 403)),
      ('a 404', MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 404)),
      ('a missing endpoint', UnsupportedError('no such endpoint')),
    ]) {
      testWidgets('$name gets no row: waiting does not fix it', (tester) async {
        serverManager
          ..debugRegisterClientForTesting(_HealthyClient('a'))
          ..debugRegisterClientForTesting(_RefusingClient('b', failure: failure));
        final ctx = await scoped(tester, await pumpTree(tester), titleOf([_itemOn('a', 'dune'), _itemOn('b', 'dune')]));

        await markAll(tester, ctx, _itemOn('a', 'dune'));

        final held = await tester.runAsync(() => db.getLatestWatchAction('b:dune'));
        expect(held, isNull);
      });
    }

    testWidgets('a server error is worth a retry and gets its row', (tester) async {
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(
          _RefusingClient(
            'b',
            failure: MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 503),
          ),
        );
      final ctx = await scoped(tester, await pumpTree(tester), titleOf([_itemOn('a', 'dune'), _itemOn('b', 'dune')]));

      await markAll(tester, ctx, _itemOn('a', 'dune'));

      final held = await tester.runAsync(() => db.getLatestWatchAction('b:dune'));
      expect(held?.actionType, 'mirroredWatched');
    });

    testWidgets('a profile that took over does not write the mark of the one before it', (tester) async {
      final other = _HealthyClient('b');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(other);
      final profiles = _Profiles('adult');
      await pumpTree(tester);
      late BuildContext ctx;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<MultiServerProvider>.value(value: multiServer),
            ChangeNotifierProvider<OfflineModeProvider>.value(value: offlineMode),
            ChangeNotifierProvider<OfflineWatchProvider>.value(value: offlineWatch),
            ChangeNotifierProvider<ActiveProfileProvider>.value(value: profiles),
          ],
          child: MaterialApp(
            home: UnifiedTitleScope(
              title: _SlowTitle(
                titleOf([_itemOn('a', 'dune'), _itemOn('b', 'dune')]),
                onCopies: () => profiles.id = 'kid',
              ),
              child: Builder(
                builder: (context) {
                  ctx = context;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );

      await markAll(tester, ctx, _itemOn('a', 'dune'));

      expect(other.writes, isEmpty);
    });

    testWidgets('a write that fails after a profile switch leaves no row for the new profile', (tester) async {
      final profiles = _Profiles('adult');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(_SwitchesThenFails('b', () => profiles.id = 'kid'));
      await pumpTree(tester);
      late BuildContext ctx;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<MultiServerProvider>.value(value: multiServer),
            ChangeNotifierProvider<OfflineModeProvider>.value(value: offlineMode),
            ChangeNotifierProvider<OfflineWatchProvider>.value(value: offlineWatch),
            ChangeNotifierProvider<ActiveProfileProvider>.value(value: profiles),
          ],
          child: MaterialApp(
            home: UnifiedTitleScope(
              title: titleOf([_itemOn('a', 'dune'), _itemOn('b', 'dune')]),
              child: Builder(
                builder: (context) {
                  ctx = context;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );

      await markAll(tester, ctx, _itemOn('a', 'dune'));

      expect(await tester.runAsync(() => db.getLatestWatchAction('b:dune')), isNull);
    });

    testWidgets('one mark is one viewing: only the first source reports it', (tester) async {
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(_HealthyClient('b'));
      final ctx = await scoped(tester, await pumpTree(tester), titleOf([_itemOn('a', 'dune'), _itemOn('b', 'dune')]));
      final events = <WatchStateEvent>[];
      final subscription = WatchStateNotifier().stream.listen(events.add);
      addTearDown(subscription.cancel);

      await markAll(tester, ctx, _itemOn('a', 'dune'));

      expect({for (final e in events) e.globalKey: e.isCopy}, {'a:dune': false, 'b:dune': true});
    });

    testWidgets('a source that is down keeps the mark in the queue', (tester) async {
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(_HealthyClient('b'), online: false);
      final ctx = await scoped(tester, await pumpTree(tester), titleOf([_itemOn('a', 'dune'), _itemOn('b', 'dune')]));

      await markAll(tester, ctx, _itemOn('a', 'dune'));

      final action = await tester.runAsync(() => db.getLatestWatchAction('b:dune'));
      expect(action?.actionType, 'mirroredWatched');
    });

    testWidgets('a title on the page that is not this one still looks up its own copies', (tester) async {
      final other = _HealthyClient('b', ids: const ExternalIds(tmdb: 1), matches: [_itemOn('b', 'blade-runner')]);
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a', ids: const ExternalIds(tmdb: 1)))
        ..debugRegisterClientForTesting(other);
      final ctx = await scoped(tester, await pumpTree(tester), titleOf([_itemOn('a', 'dune'), _itemOn('b', 'dune')]));

      await markAll(tester, ctx, _itemOn('a', 'blade-runner'));

      expect(other.writes, [(itemId: 'blade-runner', watched: true)]);
    });

    testWidgets('the mark does not wait for a copy that hangs', (tester) async {
      final hung = _HungClient('b');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(hung);
      final ctx = await scoped(tester, await pumpTree(tester), titleOf([_itemOn('a', 'dune'), _itemOn('b', 'dune')]));

      final outcome = await tester.runAsync(() async {
        hung.answer = Completer<void>();
        final marked = await WatchActions.setWatched(ctx, _itemOn('a', 'dune'), watched: true);
        hung.answer.complete();
        await WatchActions.copiesReached();
        return marked;
      });

      expect(outcome, WatchMarkOutcome.marked);
    });

    testWidgets('a correction beats the mark whose lookup answers after it', (tester) async {
      final other = _HealthyClient('b');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(other);
      final copies = [_itemOn('a', 'dune'), _itemOn('b', 'dune')];
      late Completer<void> lookup;
      final tree = await pumpTree(tester);
      final slow = await scoped(tester, tree, _SlowTitle(titleOf(copies), holdUntil: () => lookup.future));

      await tester.runAsync(() async {
        lookup = Completer<void>();
        await WatchActions.setWatched(slow, _itemOn('a', 'dune'), watched: true);
        await WatchActions.setWatched(slow, _itemOn('a', 'dune'), watched: false);
        lookup.complete();
        await WatchActions.copiesReached();
      });

      expect(other.writes, [(itemId: 'dune', watched: false)], reason: 'the older mark stays away from the copy');
    });

    testWidgets('a mark made on the copy itself wins from the one still on its way to it', (tester) async {
      final other = _HealthyClient('b');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(other);
      final copies = [_itemOn('a', 'dune'), _itemOn('b', 'dune')];
      late Completer<void> lookup;
      final ctx = await scoped(
        tester,
        await pumpTree(tester),
        _SlowTitle(titleOf(copies), holdUntil: () => lookup.future),
      );

      await tester.runAsync(() async {
        lookup = Completer<void>();
        await WatchActions.setWatched(ctx, _itemOn('a', 'dune'), watched: true);
        await WatchActions.setWatched(ctx, _itemOn('b', 'dune'), watched: false);
        lookup.complete();
        await WatchActions.copiesReached();
      });

      expect(other.writes, [(itemId: 'dune', watched: false)]);
    });

    testWidgets('a mark that fails after its correction landed leaves no row', (tester) async {
      await pumpTree(tester);
      final slow = _SlowFailure('b');
      serverManager.debugRegisterClientForTesting(slow);
      final writer = WatchCopyWriter(serverManager, offlineWatch, null);

      final outcome = await tester.runAsync(() async {
        slow.answer = Completer<void>();
        final first = writer.write(_itemOn('b', 'dune'), watched: true);
        await pumpEventQueue();
        await writer.write(_itemOn('b', 'dune'), watched: false);
        slow.answer.complete();
        return first;
      });

      expect(outcome, WatchCopyOutcome.leftAlone);
      expect(slow.writes, [(itemId: 'dune', watched: false)]);
      expect(await tester.runAsync(() => db.getLatestWatchAction('b:dune')), isNull);
    });

    testWidgets('a mark that fails after its correction went into the queue leaves that row alone', (tester) async {
      await pumpTree(tester);
      final slow = _SlowFailure('b', unwatchedFails: true);
      serverManager.debugRegisterClientForTesting(slow);
      final writer = WatchCopyWriter(serverManager, offlineWatch, null);

      await tester.runAsync(() async {
        slow.answer = Completer<void>();
        final first = writer.write(_itemOn('b', 'dune'), watched: true);
        await pumpEventQueue();
        await writer.write(_itemOn('b', 'dune'), watched: false);
        slow.answer.complete();
        await first;
      });

      final held = await tester.runAsync(() => db.getLatestWatchAction('b:dune'));
      expect(held?.actionType, 'mirroredUnwatched');
    });

    testWidgets('a mark that fails while its correction is still looking up its copies leaves no row', (tester) async {
      final slow = _SlowFailure('b');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(slow);
      final copies = [_itemOn('a', 'dune'), _itemOn('b', 'dune')];
      Completer<void>? lookup;
      final ctx = await scoped(
        tester,
        await pumpTree(tester),
        _SlowTitle(titleOf(copies), holdUntil: () => lookup?.future),
      );

      final held = await tester.runAsync(() async {
        slow.answer = Completer<void>();
        await WatchActions.setWatched(ctx, _itemOn('a', 'dune'), watched: true);
        await pumpEventQueue();
        lookup = Completer<void>();
        await WatchActions.setWatched(ctx, _itemOn('a', 'dune'), watched: false);
        slow.answer.complete();
        await Future<void>.delayed(const Duration(milliseconds: 50));
        final whileLooking = await db.getLatestWatchAction('b:dune');
        lookup!.complete();
        await WatchActions.copiesReached();
        return whileLooking;
      });

      expect(held, isNull, reason: 'the row of the older mark was never written');
      expect(slow.writes, [(itemId: 'dune', watched: false)]);
    });

    testWidgets('a mark that fails on its own still gets its row', (tester) async {
      await pumpTree(tester);
      final slow = _SlowFailure('b');
      serverManager.debugRegisterClientForTesting(slow);

      final outcome = await tester.runAsync(() async {
        slow.answer = Completer<void>()..complete();
        return WatchCopyWriter(serverManager, offlineWatch, null).write(_itemOn('b', 'dune'), watched: true);
      });

      expect(outcome, WatchCopyOutcome.held);
      expect((await tester.runAsync(() => db.getLatestWatchAction('b:dune')))?.actionType, 'mirroredWatched');
    });

    testWidgets('another cut keeps its own state, as it does for a play', (tester) async {
      final other = _HealthyClient('b');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(other);
      final theatrical = _itemOn('a', 'dune').copyWith(durationMs: 2 * 3600000);
      final extended = _itemOn('b', 'dune').copyWith(durationMs: 3 * 3600000);
      final ctx = await scoped(tester, await pumpTree(tester), titleOf([theatrical, extended]));

      await markAll(tester, ctx, theatrical);

      expect(other.writes, isEmpty);
      expect(await tester.runAsync(() => db.getLatestWatchAction('b:dune')), isNull);
    });

    testWidgets('a second film under the same title and year hears nothing of the mark', (tester) async {
      final other = _HealthyClient('b');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(other);
      final ctx = await scoped(
        tester,
        await pumpTree(tester),
        titleOf([_itemOn('a', 'dune'), _itemOn('b', 'dune')], ids: const ExternalIds()),
      );

      await markAll(tester, ctx, _itemOn('a', 'dune'));

      expect(other.writes, isEmpty);
    });

    testWidgets('a correction beats the mark whose lookup on the other servers answers last', (tester) async {
      late Completer<void> answer;
      final other = _HealthyClient(
        'b',
        ids: const ExternalIds(tmdb: 1),
        matches: [_itemOn('b', 'dune')],
        lookupGate: () => answer.future,
      );
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a', ids: const ExternalIds(tmdb: 1)))
        ..debugRegisterClientForTesting(other);
      final ctx = await pumpTree(tester);

      await tester.runAsync(() async {
        answer = Completer<void>();
        await WatchActions.setWatched(ctx, _itemOn('a', 'dune'), watched: true);
        await pumpEventQueue();
        await WatchActions.setWatched(ctx, _itemOn('a', 'dune'), watched: false);
        answer.complete();
        await WatchActions.copiesReached();
      });

      expect(other.writes, [(itemId: 'dune', watched: false)]);
    });

    testWidgets('a server someone else runs hears nothing of the mark', (tester) async {
      await pumpTree(tester);
      final friend = _HealthyClient('friend');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(friend, online: false);
      final copies = WatchCopyWriter(serverManager, offlineWatch, null);

      final outcome = await copies.write(_itemOn('friend', 'dune'), watched: true);

      expect(outcome, WatchCopyOutcome.leftAlone);
      expect(friend.writes, isEmpty);
      expect(await db.getLatestWatchAction('friend:dune'), isNull);
    });

    testWidgets('a mark that lands directly clears what still waits for that copy', (tester) async {
      await pumpTree(tester);
      final other = _HealthyClient('b');
      serverManager.debugRegisterClientForTesting(other);
      await tester.runAsync(() async {
        await syncService.queueMirroredProgress(
          serverId: ServerId('b'),
          itemId: 'dune',
          viewOffset: 7000000,
          duration: 7200000,
          watched: true,
          profileId: syncService.activeProfileId,
        );
        await WatchCopyWriter(serverManager, offlineWatch, null).write(_itemOn('b', 'dune'), watched: false);
      });

      expect(await tester.runAsync(() => db.getLatestWatchAction('b:dune')), isNull);
    });

    testWidgets('a mark on the item itself clears it too', (tester) async {
      final ctx = await pumpTree(tester);
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(_HealthyClient('b'));
      await tester.runAsync(() async {
        await syncService.queueMirroredProgress(
          serverId: ServerId('b'),
          itemId: 'dune',
          viewOffset: 7000000,
          duration: 7200000,
          watched: true,
          profileId: syncService.activeProfileId,
        );
        await WatchActions.setWatched(ctx, _itemOn('b', 'dune'), watched: false);
      });

      expect(await tester.runAsync(() => db.getLatestWatchAction('b:dune')), isNull);
    });

    for (final kind in [MediaKind.movie, MediaKind.episode]) {
      for (final replaced in [false, true]) {
        testWidgets('online ${kind.id} success clears only the original offline mark (replaced: $replaced)', (
          tester,
        ) async {
          final ctx = await pumpTree(tester);
          await tester.runAsync(() async {
            final server = _SeasonPlex();
            serverManager.debugRegisterClientForTesting(server);
            syncService.setActiveProfileId('adult');
            final item = mirrorFilm('b').copyWith(kind: kind);
            expect(
              await WatchActions.setWatched(ctx, item, watched: false, offline: true),
              WatchMarkOutcome.queuedOffline,
            );
            await WatchActions.copiesReached();
            final original = (await db.getPendingWatchActions()).single;
            expect(original.actionType, 'unwatched');
            final writing = WatchActions.setWatched(ctx, item, watched: true, offline: false);
            await server.sent.future;
            if (replaced) await syncService.queueMarkUnwatched(serverId: server.serverId, itemId: item.id);
            final pending = (await db.getPendingWatchActions()).single;
            expect(pending.id != original.id, replaced);
            server.answer.complete();
            expect(await writing, WatchMarkOutcome.marked);
            await WatchActions.copiesReached();
            expect(await db.getPendingWatchActions(), [if (replaced) pending]);
            if (!replaced) await syncService.syncPendingItems();
            expect(server.watched, [item.id]);
            expect(server.unwatched, isEmpty);
          });
        });
      }

      testWidgets('a late ${kind.id} success keeps newer and other-account copy marks', (tester) async {
        final ctx = await pumpTree(tester);
        await tester.runAsync(() async {
          final server = _SeasonPlex();
          serverManager.debugRegisterClientForTesting(server);
          syncService.setActiveProfileId('adult');
          final item = _itemOn('b', 'one').copyWith(kind: kind);
          Future<void> hold(String profile, {String? scope, bool watched = true}) => db.insertWatchAction(
            profileId: profile,
            serverId: server.serverId,
            clientScopeId: scope,
            ratingKey: item.id,
            actionType: watched ? 'mirroredWatched' : 'mirroredUnwatched',
          );
          await hold('kid');
          await hold('adult', scope: 'b/other');
          await hold('adult');
          final writing = kind == MediaKind.movie
              ? WatchActions.setWatched(ctx, item, watched: true, offline: false)
              : WatchCopyWriter(serverManager, offlineWatch, null).write(item, watched: true);
          await server.sent.future;
          await hold('adult', watched: false);
          final pending = await db.getPendingWatchActions();
          expect(pending, hasLength(3));
          server.answer.complete();
          expect(await writing, kind == MediaKind.movie ? WatchMarkOutcome.marked : WatchCopyOutcome.written);
          await WatchActions.copiesReached();
          expect(await db.getPendingWatchActions(), pending);
          expect(server.reads, isEmpty);
        });
      });
    }

    testWidgets('a late mark keeps mirrored progress updated in place', (tester) async {
      await pumpTree(tester);
      await tester.runAsync(() async {
        final server = _SeasonPlex();
        serverManager.debugRegisterClientForTesting(server);
        Future<void> progress(int offset) => db.upsertProgressAction(
          serverId: server.serverId,
          ratingKey: 'one',
          viewOffset: offset,
          duration: mirrorHour,
          shouldMarkWatched: false,
          actionType: OfflineActionType.mirroredProgress,
        );
        await progress(1000);
        final original = (await db.getPendingWatchActions()).single;
        final writing = WatchCopyWriter(serverManager, offlineWatch, null).write(_itemOn('b', 'one'), watched: true);
        await server.sent.future;
        await progress(2000);
        server.answer.complete();
        expect(await writing, WatchCopyOutcome.written);
        final latest = (await db.getPendingWatchActions()).single;
        expect(latest.id, original.id);
        expect(latest.updatedAt, greaterThan(original.updatedAt));
        expect(latest.viewOffset, 2000);
      });
    });

    for (final mirrored in [false, true]) {
      testWidgets('season success cancels an episode still reading metadata (mirrored: $mirrored)', (tester) async {
        await pumpTree(tester);
        await tester.runAsync(() async {
          final server = _ReadingEpisode();
          serverManager.debugRegisterClientForTesting(server);
          syncService.setActiveProfileId('adult');
          if (mirrored) {
            await syncService.queueCopyMark(
              serverId: server.serverId,
              itemId: 'ep-1',
              watched: false,
              profileId: 'adult',
            );
          } else {
            await syncService.queueMarkUnwatched(serverId: server.serverId, itemId: 'ep-1');
          }
          final syncing = syncService.syncPendingItems();
          await server.reading.future;
          final season = _itemOn('b', 'season').copyWith(kind: MediaKind.season);
          server.answer.complete();
          final result = await WatchCopyWriter(serverManager, offlineWatch, null).write(season, watched: true);
          server.resume.complete();
          await syncing;

          expect(result, WatchCopyOutcome.written);
          expect(server.watched, ['season']);
          expect(server.unwatched, isEmpty);
          expect(await db.getPendingWatchActions(), isEmpty);
        });
      });
    }

    for (final direct in [true, false]) {
      final show = _itemOn('b', 'show').copyWith(kind: MediaKind.show);
      final season = _itemOn('b', 'season').copyWith(kind: MediaKind.season, parentId: show.id);
      final episode = _itemOn(
        'b',
        'ep-1',
      ).copyWith(kind: MediaKind.episode, parentId: season.id, grandparentId: show.id);

      testWidgets('a newer show mark wins while the season reads the held show row (direct: $direct)', (tester) async {
        final ctx = await pumpTree(tester);
        await tester.runAsync(() async {
          final server = _ReadingSeason()..answer.complete();
          serverManager.debugRegisterClientForTesting(server);
          await syncService.queueMarkUnwatched(serverId: server.serverId, itemId: show.id);
          expect((await db.getPendingWatchActions()).single.ratingKey, show.id);
          final writing = direct
              ? WatchActions.setWatched(ctx, season, watched: true, offline: false)
              : WatchCopyWriter(serverManager, offlineWatch, null).write(season, watched: true);
          await server.reading.future;
          // Only the season needs enumeration. The show can finish and clear its row first.
          expect(await WatchActions.setWatched(ctx, show, watched: false, offline: false), WatchMarkOutcome.marked);
          expect(server.unwatched, [show.id]);
          expect(await db.getPendingWatchActions(), isEmpty);
          server.resume.complete();
          expect(await writing, direct ? WatchMarkOutcome.skipped : WatchCopyOutcome.skipped);
          await WatchActions.copiesReached();
          expect(server.watched, isEmpty);
          expect(await db.getPendingWatchActions(), isEmpty);
        });
      });

      final noSeason = episode.copyWith(parentId: null);
      MediaItem local(MediaItem item) => MediaItem(
        id: item.id,
        backend: MediaBackend.local,
        kind: item.kind,
        serverId: item.serverId,
        parentId: item.parentId,
        grandparentId: item.grandparentId,
      );

      for (final (label, older, newer, skip) in [
        ('episode then season', episode, season, true),
        ('episode then show', episode, show, true),
        ('season with grandparent then show', season.copyWith(parentId: null, grandparentId: show.id), show, true),
        ('unknown show', season.copyWith(parentId: null), show, true),
        ('unknown season', noSeason, season, true),
        ('show as episode parent', episode.copyWith(parentId: show.id), season, true),
        ('unknown episode ancestry', noSeason.copyWith(grandparentId: null), show, true),
        ('unknown season and no series on newer season', noSeason, season.copyWith(parentId: null), true),
        ('different season', episode, season.copyWith(id: 'other-season'), false),
        ('different series', noSeason, season.copyWith(parentId: 'other-show'), false),
        ('different show', season, show.copyWith(id: 'other-show'), false),
        ('different server', episode, show.copyWith(serverId: 'a'), false),
        ('different server with missing season', noSeason, season.copyWith(serverId: 'a'), false),
        ('local season then show', local(season), local(show), false),
        ('local episode then season', local(episode), local(season), false),
      ]) {
        testWidgets('newer mark during queue read: $label (direct: $direct)', (tester) async {
          final store = WatchStateStore();
          addTearDown(store.dispose);
          final ctx = await pumpTree(tester, store: store);
          await tester.runAsync(() async {
            final server = MirrorServer('b', backend: older.backend);
            serverManager.debugRegisterClientForTesting(server);
            final target = newer.serverId == older.serverId ? server : MirrorServer('a');
            if (target != server) serverManager.debugRegisterClientForTesting(target);
            final writing = direct
                ? WatchActions.setWatched(ctx, older, watched: true, offline: false)
                : WatchCopyWriter(serverManager, offlineWatch, null).write(older, watched: true);
            // Both paths stamp synchronously before the first database read returns.
            expect(await WatchActions.setWatched(ctx, newer, watched: false, offline: false), WatchMarkOutcome.marked);
            if (skip) {
              expect(await writing, direct ? WatchMarkOutcome.skipped : WatchCopyOutcome.skipped);
            } else {
              expect(await writing, direct ? WatchMarkOutcome.marked : WatchCopyOutcome.written);
            }
            await WatchActions.copiesReached();
            expect(server.watched, [if (!skip) older.id]);
            expect(target.unwatched, [newer.id]);
            expect(await db.getPendingWatchActions(), isEmpty);
          });
          await tester.pump();
          expect(store.patchForItem(newer)?.isWatched, isFalse);
          expect(store.apply(older).isWatched, !skip);
        });
      }
    }

    for (final direct in [true, false]) {
      for (final (lookup, episodeId, parentId, fails) in [
        ('season enumeration', 'ep-1', 'season', false),
        ('failed season enumeration', 'ep-1', 'season', true),
        ('partial season enumeration', 'ep-3', 'season', false),
        ('partial enumeration without ancestry', 'ep-3', null, false),
      ]) {
        testWidgets('a newer episode mark wins during $lookup (direct: $direct)', (tester) async {
          final store = WatchStateStore();
          addTearDown(store.dispose);
          final ctx = await pumpTree(tester, store: store);
          final season = _itemOn('b', 'season').copyWith(kind: MediaKind.season);
          final episode = _itemOn('b', episodeId).copyWith(kind: MediaKind.episode, parentId: parentId);
          await tester.runAsync(() async {
            final server = _ReadingSeason()..answer.complete();
            serverManager.debugRegisterClientForTesting(server);
            // A different episode triggers enumeration. The newer choice has no queue row.
            await syncService.queueMarkUnwatched(serverId: server.serverId, itemId: 'ep-2');
            final pending = await db.getPendingWatchActions();
            final writing = direct
                ? WatchActions.setWatched(ctx, season, watched: true, offline: false)
                : WatchCopyWriter(serverManager, offlineWatch, null).write(season, watched: true);
            await server.reading.future;
            expect(
              await WatchActions.setWatched(ctx, episode, watched: false, offline: false),
              WatchMarkOutcome.marked,
            );
            expect(server.unwatched, [episode.id]);
            if (fails) {
              server.resume.completeError(StateError('lookup failed'));
            } else {
              server.resume.complete();
            }
            expect(await writing, direct ? WatchMarkOutcome.skipped : WatchCopyOutcome.skipped);
            await WatchActions.copiesReached();
            expect(server.watched, isEmpty);
            expect(await db.getPendingWatchActions(), pending);
          });
          await tester.pump();
          expect(store.patchForItem(season), isNull);
          expect(store.patchForItem(episode)?.isWatched, isFalse);
        });
      }

      for (final (kind, backend) in [
        (MediaKind.season, MediaBackend.plex),
        (MediaKind.show, MediaBackend.plex),
        (MediaKind.season, MediaBackend.local),
      ]) {
        testWidgets('empty queue read with a newer episode (${kind.id}, ${backend.id}, direct: $direct)', (
          tester,
        ) async {
          final ctx = await pumpTree(tester);
          await tester.runAsync(() async {
            final server = _SeasonPlex(backend: backend)..answer.complete();
            serverManager.debugRegisterClientForTesting(server);
            final container = MediaItem(id: kind.id, backend: backend, kind: kind, serverId: 'b');
            final episode = MediaItem(
              id: 'ep-1',
              backend: backend,
              kind: MediaKind.episode,
              serverId: 'b',
              parentId: 'season',
              grandparentId: 'show',
            );
            expect(await db.getPendingWatchActions(), isEmpty);
            final writing = direct
                ? WatchActions.setWatched(ctx, container, watched: true, offline: false)
                : WatchCopyWriter(serverManager, offlineWatch, null).write(container, watched: true);
            // Stamp the episode synchronously, before the database can answer.
            expect(
              await WatchActions.setWatched(ctx, episode, watched: false, offline: false),
              WatchMarkOutcome.marked,
            );
            if (backend == MediaBackend.local) {
              expect(await writing, direct ? WatchMarkOutcome.marked : WatchCopyOutcome.written);
              expect(server.watched, [container.id]);
            } else {
              expect(await writing, direct ? WatchMarkOutcome.skipped : WatchCopyOutcome.skipped);
              expect(server.watched, isEmpty);
            }
            await WatchActions.copiesReached();
            expect(server.reads, isEmpty);
            expect(server.unwatched, [episode.id]);
            expect(await db.getPendingWatchActions(), isEmpty);
          });
        });
      }

      for (final unrelated in [false, true]) {
        testWidgets('failed lookup still marks a season (direct: $direct, unrelated episode: $unrelated)', (
          tester,
        ) async {
          final ctx = await pumpTree(tester);
          await tester.runAsync(() async {
            final server = _ReadingSeason()..answer.complete();
            serverManager.debugRegisterClientForTesting(server);
            final season = _itemOn('b', 'season').copyWith(kind: MediaKind.season);
            await syncService.queueMarkUnwatched(serverId: server.serverId, itemId: 'ep-2');
            final pending = (await db.getPendingWatchActions()).single;
            await syncService.queueMarkUnwatched(serverId: server.serverId, itemId: season.id);
            final writing = direct
                ? WatchActions.setWatched(ctx, season, watched: true, offline: false)
                : WatchCopyWriter(serverManager, offlineWatch, null).write(season, watched: true);
            await server.reading.future;
            if (unrelated) {
              final other = _itemOn('b', 'other-ep').copyWith(kind: MediaKind.episode, parentId: 'other-season');
              expect(
                await WatchActions.setWatched(ctx, other, watched: false, offline: false),
                WatchMarkOutcome.marked,
              );
            }
            server.resume.completeError(StateError('lookup failed'));
            expect(await writing, direct ? WatchMarkOutcome.marked : WatchCopyOutcome.written);
            await WatchActions.copiesReached();
            expect(server.watched, [season.id]);
            expect(server.unwatched, [if (unrelated) 'other-ep']);
            expect(await db.getPendingWatchActions(), [pending]);
          });
        });
      }
    }

    for (final kind in [MediaKind.season, MediaKind.show]) {
      testWidgets('local folder and Pleya Share keep ordinary episode marks under a ${kind.id}', (tester) async {
        final ctx = await pumpTree(tester);
        await tester.runAsync(() async {
          final server = _SeasonPlex(backend: MediaBackend.local)..answer.complete();
          serverManager.debugRegisterClientForTesting(server);
          final item = MediaItem(id: 'container', backend: server.backend, kind: kind, serverId: 'b');
          await syncService.queueMarkWatched(serverId: server.serverId, itemId: 'ep-1');
          final ordinary = (await db.getPendingWatchActions()).single;
          await syncService.queueMarkUnwatched(serverId: server.serverId, itemId: item.id);
          await syncService.queueCopyMark(serverId: server.serverId, itemId: 'ep-2', watched: false, profileId: null);
          expect(await db.getPendingWatchActions(), hasLength(3));
          expect(await WatchActions.setWatched(ctx, item, watched: true, offline: false), WatchMarkOutcome.marked);
          await WatchActions.copiesReached();
          expect(server.watched, [item.id]);
          expect(await db.getPendingWatchActions(), [ordinary]);
        });
      });
    }

    testWidgets('season success removes only known unchanged ordinary episode marks in scope', (tester) async {
      await pumpTree(tester);
      await tester.runAsync(() async {
        final server = _SeasonPlex();
        serverManager.debugRegisterClientForTesting(server);
        syncService.setActiveProfileId('adult');
        Future<void> hold(String id, {String profile = 'adult', String? scope, String action = 'unwatched'}) =>
            db.insertWatchAction(
              profileId: profile,
              serverId: server.serverId,
              clientScopeId: scope,
              ratingKey: id,
              actionType: action,
            );
        await hold('ep-1', profile: 'kid');
        await hold('ep-1', scope: 'b/other');
        await hold('unknown');
        await hold('ep-1');
        await hold('ep-2', action: 'watched');
        final season = _itemOn('b', 'season').copyWith(kind: MediaKind.season);
        final writing = WatchCopyWriter(serverManager, offlineWatch, null).write(season, watched: true);
        await server.sent.future;
        await hold('ep-2');
        final pending = await db.getPendingWatchActions();
        final stale = pending.singleWhere(
          (r) => r.ratingKey == 'ep-1' && r.profileId == 'adult' && r.clientScopeId == null,
        );
        server.answer.complete();
        expect(await writing, WatchCopyOutcome.written);
        expect(await db.getPendingWatchActions(), pending.where((r) => r.id != stale.id));
      });
    });

    testWidgets('a mark on a season clears what waits for its episodes', (tester) async {
      await pumpTree(tester);
      final season = MediaItem(id: 'season', backend: MediaBackend.plex, kind: MediaKind.season, serverId: 'b');
      final other = _HealthyClient('b', episodes: [_itemOn('b', 'ep-3')]);
      serverManager.debugRegisterClientForTesting(other);
      await tester.runAsync(() async {
        await syncService.queueMirroredProgress(
          serverId: ServerId('b'),
          itemId: 'ep-3',
          viewOffset: 3000000,
          duration: 3600000,
          watched: true,
          profileId: syncService.activeProfileId,
        );
        await syncService.queueMirroredProgress(
          serverId: ServerId('b'),
          itemId: 'elsewhere',
          viewOffset: 3000000,
          duration: 3600000,
          watched: true,
          profileId: syncService.activeProfileId,
        );
        await WatchCopyWriter(serverManager, offlineWatch, null).write(season, watched: false);
      });

      expect(await tester.runAsync(() => db.getLatestWatchAction('b:ep-3')), isNull);
      expect(await tester.runAsync(() => db.getLatestWatchAction('b:elsewhere')), isNotNull);
    });

    for (final direct in [true, false]) {
      testWidgets('season success after switching profiles supersedes only the original episodes (direct: $direct)', (
        tester,
      ) async {
        final ctx = await pumpTree(tester);
        final season = MediaItem(id: 'season', backend: MediaBackend.plex, kind: MediaKind.season, serverId: 'b');
        final events = <WatchStateEvent>[];
        final subscription = WatchStateNotifier().forServer(ServerId('b')).listen(events.add);
        addTearDown(subscription.cancel);
        await tester.runAsync(() async {
          final server = _SeasonPlex();
          serverManager.debugRegisterClientForTesting(server);
          Future<void> hold(String id) async {
            await syncService.queueCopyMark(
              serverId: server.serverId,
              itemId: id,
              watched: false,
              profileId: syncService.activeProfileId,
            );
          }

          syncService.setActiveProfileId('kid');
          await hold('ep-1');
          final kid = (await db.getPendingWatchActions(profileId: 'kid')).single;
          syncService.setActiveProfileId('adult');
          await hold('ep-1');
          await hold('ep-2');
          final writing = direct
              ? WatchActions.setWatched(ctx, season, watched: true, offline: false)
              : WatchCopyWriter(serverManager, offlineWatch, null).write(season, watched: true);
          await server.sent.future;
          server.token = 'kid';
          syncService.setActiveProfileId('kid');
          server.answer.complete();
          expect(await writing, direct ? WatchMarkOutcome.skipped : WatchCopyOutcome.skipped);
          expect(await db.getPendingWatchActions(), [kid]);
          expect(server.reads, ['adult']);

          server.token = 'adult';
          syncService.setActiveProfileId('adult');
          await syncService.syncPendingItems();
          expect(server.tokens, ['adult']);
          expect(server.watched, ['season']);
          expect(server.unwatched, isEmpty);
        });
        await tester.pump();
        expect(events, isEmpty);
      });
    }

    testWidgets('a rejected season mark keeps the older episode intent', (tester) async {
      final ctx = await pumpTree(tester);
      final season = MediaItem(id: 'season', backend: MediaBackend.plex, kind: MediaKind.season, serverId: 'b');
      final server = _PartlyFailing('b', {'season': StateError('refused')}, episodes: [_itemOn('b', 'ep-1')]);
      serverManager.debugRegisterClientForTesting(server);
      syncService.setActiveProfileId('adult');
      await tester.runAsync(() async {
        await syncService.queueCopyMark(serverId: server.serverId, itemId: 'ep-1', watched: false, profileId: 'adult');
        final pending = await db.getPendingWatchActions();
        expect(pending, hasLength(1));
        await expectLater(WatchActions.setWatched(ctx, season, watched: true, offline: false), throwsStateError);
        expect(await db.getPendingWatchActions(), pending);
      });
    });

    testWidgets('a rejected token gets no row either: it would replay under the next login', (tester) async {
      await pumpTree(tester);
      final other = _HealthyClient('b');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(other, online: false)
        ..debugMarkAuthErrorForTesting(ServerId('b'));
      final copies = WatchCopyWriter(serverManager, offlineWatch, null);

      final outcome = await copies.write(_itemOn('b', 'dune'), watched: true);

      expect(outcome, WatchCopyOutcome.skipped);
      expect(await db.getLatestWatchAction('b:dune'), isNull);
    });

    testWidgets('a held mark stays with the profile that made it', (tester) async {
      await pumpTree(tester);
      serverManager.debugRegisterClientForTesting(_HealthyClient('b'), online: false);
      syncService.setActiveProfileId('adult');
      final copies = WatchCopyWriter(serverManager, offlineWatch, null);
      syncService.setActiveProfileId('kid');

      final outcome = await copies.write(_itemOn('b', 'dune'), watched: true);

      expect(outcome, WatchCopyOutcome.skipped);
      expect(await db.getLatestWatchAction('b:dune'), isNull);
    });

    testWidgets('another title on the same page stays alone', (tester) async {
      final other = _HealthyClient('b');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(other);
      final ctx = await scoped(tester, await pumpTree(tester), titleOf([_itemOn('a', 'dune'), _itemOn('b', 'dune')]));

      await markAll(tester, ctx, _itemOn('a', 'blade-runner'));

      expect(other.writes, isEmpty);
    });
  });

  group('a Pleya Server copy', () {
    late PleyaFakeServer server;
    late PleyaServerClient pleya;

    const failedRounds = [
      ('a rate limit', 429, 'auth.rate_limited'),
      ('a bare 401', 401, 'proxy'),
      ('a 409', 409, 'conflict'),
    ];

    Future<void> connect({(int, String)? failingRefresh, bool watchState = true}) async {
      server = PleyaFakeServer(watchState: watchState, watchStateOwnership: watchState);
      server.addLibrary(id: 'lib-films', title: 'Films', kind: 'movies');
      server.addItem(id: 'movie-1', kind: 'movie', title: 'Dune', libraryId: 'lib-films', durationMs: 6720000);
      pleya = failingRefresh == null
          ? server.client()
          : PleyaServerClient.create(
              server.connection(),
              httpClientFactory: () => _FailingRefresh(server, failingRefresh.$1, failingRefresh.$2),
            );
      await pleya.refreshCapabilities();
      addTearDown(pleya.close);
      serverManager
        ..debugMarkAdministeredForTesting(pleya.serverId)
        ..debugRegisterClientForTesting(pleya);
    }

    MediaItem copy() => MediaItem(
      id: 'movie-1',
      backend: MediaBackend.pleyaServer,
      kind: MediaKind.movie,
      title: 'Dune',
      serverId: pleya.serverId.value,
      // The card already carried applied identity before the token round fails.
      raw: const {
        pleyaExternalIdsRawKey: {'tmdb': 1},
        pleyaExternalIdsSourceKey: 'applied',
      },
    );

    Future<OfflineWatchProgressItem?> row() => db.getLatestWatchAction('${pleya.serverId}:movie-1');

    UnifiedMediaGroup groupOf(List<MediaItem> copies) {
      final sources = [
        for (final item in copies) UnifiedMediaSource.fromItem(item, externalIds: const ExternalIds(tmdb: 1)),
      ];
      return UnifiedMediaGroup(
        groupId: 'g',
        identity: CanonicalMediaIdentity.movie(title: 'Dune', year: 2021),
        sources: sources,
        representativeSourceKey: sources.first.sourceKey,
        watchState: UnifiedWatchState(representativeSourceKey: sources.first.sourceKey),
      );
    }

    Future<void> markGroup(BuildContext ctx, List<MediaItem> copies) async {
      await runUnifiedGroupAction(
        ctx,
        action: UnifiedGroupAction.markWatched,
        group: groupOf(copies),
        availabilityFor: (_) => SourceAvailability.online,
      );
      await WatchActions.copiesReached();
    }

    testWidgets('without watch_state neither a direct mark nor a copy announces success', (tester) async {
      final ctx = await pumpTree(tester);
      final events = <WatchStateEvent>[];
      final subscription = WatchStateNotifier().stream.listen(events.add);
      addTearDown(subscription.cancel);
      await tester.runAsync(() async {
        await connect(watchState: false);
        final writer = WatchCopyWriter.of(ctx);
        for (final watched in [true, false]) {
          expect(await WatchActions.setWatched(ctx, copy(), watched: watched), WatchMarkOutcome.skipped);
          expect(await writer.write(copy(), watched: watched), WatchCopyOutcome.skipped);
        }
        var changed = false;
        for (final availability in [SourceAvailability.online, SourceAvailability.offline]) {
          await runUnifiedGroupAction(
            ctx,
            action: UnifiedGroupAction.markWatched,
            group: groupOf([copy()]),
            availabilityFor: (_) => availability,
            onChanged: () => changed = true,
          );
        }
        expect(changed, isFalse);
        expect(await row(), isNull);
        expect(server.watchEvents, isEmpty);
      });
      await tester.pump();
      expect(events, isEmpty);
    });

    testWidgets('a supported membership still reports beside a server without watch_state', (tester) async {
      final other = _HealthyClient('b');
      serverManager.debugRegisterClientForTesting(other);
      final ctx = await pumpTree(tester);
      final events = <WatchStateEvent>[];
      final subscription = WatchStateNotifier().stream.listen(events.add);
      addTearDown(subscription.cancel);
      await tester.runAsync(() async {
        await connect(watchState: false);
        await markGroup(ctx, [copy(), _itemOn('b', 'movie-1')]);
        expect(await row(), isNull);
      });
      await tester.pump();
      expect(other.writes, [(itemId: 'movie-1', watched: true)]);
      expect(events.single.globalKey, 'b:movie-1');
      expect(events.single.isCopy, isFalse);
    });

    for (final (name, status, code) in failedRounds) {
      testWidgets('$name on the token round keeps a direct mark: the write never went out', (tester) async {
        await pumpTree(tester);
        await tester.runAsync(() async {
          await connect(failingRefresh: (status, code));

          final outcome = await WatchCopyWriter(serverManager, offlineWatch, null).write(copy(), watched: true);

          expect(outcome, WatchCopyOutcome.held);
          expect((await row())?.actionType, 'mirroredWatched');
          expect(server.watchEvents, isEmpty);
        });
      });

      testWidgets('$name on the first source of a card keeps the mark as a copy', (tester) async {
        final other = _HealthyClient('b');
        serverManager.debugRegisterClientForTesting(other);
        final ctx = await pumpTree(tester);
        await tester.runAsync(() async {
          await connect(failingRefresh: (status, code));

          await markGroup(ctx, [copy(), _itemOn('b', 'movie-1')]);

          expect((await row())?.actionType, 'mirroredWatched');
          expect(other.writes, [(itemId: 'movie-1', watched: true)]);
        });
      });

      testWidgets('$name on the only source of a card keeps the report', (tester) async {
        final ctx = await pumpTree(tester);
        await tester.runAsync(() async {
          await connect(failingRefresh: (status, code));

          await markGroup(ctx, [copy()]);

          expect((await row())?.actionType, 'watched');
        });
      });

      testWidgets('$name leaves an unproven source-only identity unmirrored when lookup fails', (tester) async {
        final other = _HealthyClient('b');
        serverManager.debugRegisterClientForTesting(other);
        final ctx = await pumpTree(tester);
        await tester.runAsync(() async {
          await connect(failingRefresh: (status, code));
          // groupOf still claims tmdb1; an unqualified claim is no carried proof.
          final unproven = copy().copyWith(raw: null);
          expect(externalIdsCarriedBy(unproven), isNull);

          await markGroup(ctx, [unproven, _itemOn('b', 'movie-1')]);

          expect(await row(), isNull);
          expect(server.watchEvents, isEmpty);
          expect(other.writes, [(itemId: 'movie-1', watched: true)]);
          expect(server.requests.where((path) => path.endsWith('/auth/refresh')), isNotEmpty);
        });
      });
    }

    testWidgets('a write the server itself refuses gets no row', (tester) async {
      await pumpTree(tester);
      await tester.runAsync(() async {
        await connect();
        server.watchStateFailureStatus = 403;

        final outcome = await WatchCopyWriter(serverManager, offlineWatch, null).write(copy(), watched: true);

        expect(outcome, WatchCopyOutcome.skipped);
        expect(await row(), isNull);
      });
    });
  });

  group('the TV menu counts one viewing too', () {
    UnifiedMediaGroup groupOf(List<MediaItem> copies, {ExternalIds ids = const ExternalIds(tmdb: 1)}) {
      final sources = [for (final copy in copies) UnifiedMediaSource.fromItem(copy, externalIds: ids)];
      return UnifiedMediaGroup(
        groupId: 'g',
        identity: CanonicalMediaIdentity.movie(title: 'Dune', year: 2021),
        sources: sources,
        representativeSourceKey: sources.first.sourceKey,
        watchState: UnifiedWatchState(representativeSourceKey: sources.first.sourceKey),
      );
    }

    testWidgets('the first membership reports it, the others only get the write', (tester) async {
      final second = _HealthyClient('b', ids: const ExternalIds(tmdb: 1), matches: [_itemOn('b', 'dune')]);
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a', ids: const ExternalIds(tmdb: 1)))
        ..debugRegisterClientForTesting(second);
      final ctx = await pumpTree(tester);
      final events = <WatchStateEvent>[];
      final subscription = WatchStateNotifier().stream.listen(events.add);
      addTearDown(subscription.cancel);

      await tester.runAsync(() async {
        await runUnifiedGroupAction(
          ctx,
          action: UnifiedGroupAction.markWatched,
          group: groupOf([_itemOn('a', 'dune'), _itemOn('b', 'dune')]),
          availabilityFor: (_) => SourceAvailability.online,
        );
        await WatchActions.copiesReached();
      });

      expect(second.writes, hasLength(1), reason: 'once: the lookup finds it too, and leaves it to the fan-out');
      expect({for (final e in events) e.globalKey: e.isCopy}, {'a:dune': false, 'b:dune': true});
    });

    for (final mirror in [true, false]) {
      testWidgets('a late success cannot undo a confirmed correction (mirror: $mirror)', (tester) async {
        final a = _HealthyClient('a');
        final b = _HungClient('b');
        serverManager
          ..debugRegisterClientForTesting(a)
          ..debugRegisterClientForTesting(b);
        final group = groupOf([if (mirror) _itemOn('a', 'dune'), _itemOn('b', 'dune')]);
        final store = WatchStateStore();
        addTearDown(store.dispose);
        late UnifiedMediaGroup displayed;
        final ctx = await pumpTree(
          tester,
          store: store,
          build: (context) {
            displayed = context.withFreshWatchStateGroup(group);
            return const SizedBox.shrink();
          },
        );
        Future<void> mark(UnifiedGroupAction action) =>
            runUnifiedGroupAction(ctx, action: action, group: group, availabilityFor: (_) => SourceAvailability.online);

        late Future<void> older;
        await tester.runAsync(() async {
          b.answer = Completer<void>();
          older = mark(UnifiedGroupAction.markWatched);
          await b.sent.future;
          await mark(UnifiedGroupAction.markUnwatched);
          await WatchActions.copiesReached();
        });
        await tester.pumpAndSettle();
        // Both writes landed in order. Only the first response is still pending.
        for (final server in [if (mirror) a, b]) {
          expect(server.writes, [(itemId: 'dune', watched: true), (itemId: 'dune', watched: false)]);
        }
        if (mirror) expect(store.patchForGlobalKey('a:dune')?.isWatched, isFalse);
        expect(store.patchForGlobalKey('b:dune')?.isWatched, isFalse);
        expect(displayed.watchState.isWatched, isFalse);
        final confirmed = store.revision;

        await tester.runAsync(() async {
          b.answer.complete();
          await older;
          await WatchActions.copiesReached();
        });
        await tester.pumpAndSettle();
        expect(displayed.watchState.isWatched, isFalse);
        expect(ctx.readFreshWatchStateGroup(group).watchState.isWatched, isFalse);
        expect(store.patchForGlobalKey('b:dune')?.isWatched, isFalse);
        expect(store.revision, confirmed);
      });
    }

    testWidgets('a series only reaches the seasons both servers hold', (tester) async {
      MediaItem show(String server) =>
          MediaItem(id: 'show', backend: MediaBackend.plex, kind: MediaKind.show, title: 'Dune', serverId: server);
      MediaItem season(int number) =>
          MediaItem(id: 'season-$number', backend: MediaBackend.plex, kind: MediaKind.season, index: number);
      MediaItem episode(int season) => MediaItem(
        id: 'ep-$season',
        backend: MediaBackend.plex,
        kind: MediaKind.episode,
        parentIndex: season,
        index: 1,
      );
      final first = _HealthyClient(
        'a',
        seasons: [season(1), season(2)],
        episodes: [for (var n = 1; n <= 2; n++) episode(n)],
      );
      final second = _HealthyClient(
        'b',
        seasons: [season(0), season(1), season(2), season(3)],
        episodes: [for (var n = 0; n <= 3; n++) episode(n)],
      );
      serverManager
        ..debugRegisterClientForTesting(first)
        ..debugRegisterClientForTesting(second);
      final ctx = await pumpTree(tester);

      await tester.runAsync(() async {
        await runUnifiedGroupAction(
          ctx,
          action: UnifiedGroupAction.markWatched,
          group: groupOf([show('a'), show('b')]),
          availabilityFor: (_) => SourceAvailability.online,
        );
        await WatchActions.copiesReached();
      });

      expect(first.writes, [(itemId: 'show', watched: true)]);
      expect(second.writes.map((w) => w.itemId), ['season-1', 'season-2']);
    });

    for (final (label, correctB, deferB) in [
      ('both servers', true, false),
      ('only A', false, false),
      ('only A with B deferred', false, true),
    ]) {
      testWidgets('a newer episode on $label cancels the entire pending series action', (tester) async {
        MediaItem show(String server) => _itemOn(server, 'show').copyWith(kind: MediaKind.show);
        MediaItem season(String server, int n) =>
            _itemOn(server, 'season-$n').copyWith(kind: MediaKind.season, parentId: 'show', index: n);
        MediaItem episode(String server, int n) => _itemOn(
          server,
          'ep-$n',
        ).copyWith(kind: MediaKind.episode, parentId: 'season-$n', grandparentId: 'show', parentIndex: n, index: 1);
        final a = _ReadingShow(
          'a',
          seasons: [season('a', 1), season('a', 2)],
          episodes: [episode('a', 1), episode('a', 2)],
        );
        final b = _HealthyClient(
          'b',
          seasons: [for (var n = 0; n <= 3; n++) season('b', n)],
          episodes: [for (var n = 0; n <= 3; n++) episode('b', n)],
        );
        serverManager
          ..debugRegisterClientForTesting(a)
          ..debugRegisterClientForTesting(b, online: !deferB);
        final ctx = await pumpTree(tester);
        await tester.runAsync(() async {
          await syncService.queueMarkUnwatched(serverId: a.serverId, itemId: 'ep-2');
          final pending = await db.getPendingWatchActions();
          expect(pending, hasLength(1));
          var changed = false;
          final older = runUnifiedGroupAction(
            ctx,
            action: UnifiedGroupAction.markWatched,
            group: groupOf([show('a'), show('b')]),
            availabilityFor: (s) =>
                deferB && s.serverId == b.serverId ? SourceAvailability.offline : SourceAvailability.online,
            onChanged: () => changed = true,
          );
          await a.reading.future;
          for (final server in ['a', if (correctB) 'b']) {
            expect(await WatchActions.setWatched(ctx, episode(server, 1), watched: false), WatchMarkOutcome.marked);
          }
          await WatchActions.copiesReached();
          a.resume.complete();
          await older;
          await WatchActions.copiesReached();
          expect(a.writes, [(itemId: 'ep-1', watched: false)]);
          expect(b.writes, [if (correctB) (itemId: 'ep-1', watched: false)]);
          expect(await db.getPendingWatchActions(), pending);
          expect(changed, isFalse);
        });
      });
    }

    testWidgets('a cancelled writer cannot restart the action as a primary or a copy', (tester) async {
      final a = _HealthyClient('a');
      final b = _HealthyClient('b');
      serverManager
        ..debugRegisterClientForTesting(a)
        ..debugRegisterClientForTesting(b);
      final ctx = await pumpTree(tester);
      await tester.runAsync(() async {
        final writer = WatchCopyWriter.of(ctx);
        final show = _itemOn('a', 'show').copyWith(kind: MediaKind.show);
        final other = _itemOn('b', 'show').copyWith(kind: MediaKind.show);
        final older = WatchActions.setWatched(ctx, show, watched: true, copies: writer);
        final episode = _itemOn('a', 'ep-1').copyWith(kind: MediaKind.episode, grandparentId: 'show');
        expect(await WatchActions.setWatched(ctx, episode, watched: false), WatchMarkOutcome.marked);
        expect(await older, WatchMarkOutcome.skipped);
        expect(await WatchActions.setWatched(ctx, other, watched: true, copies: writer), WatchMarkOutcome.skipped);
        expect(await writer.write(other, watched: true), WatchCopyOutcome.leftAlone);
        await WatchActions.copiesReached();
        expect(a.writes, [(itemId: 'ep-1', watched: false)]);
        expect(b.writes, isEmpty);
        expect(await db.getPendingWatchActions(), isEmpty);
      });
    });

    for (final correction in [null, 'a', 'b']) {
      testWidgets('fallback after refusal respects the original start (correction on $correction)', (tester) async {
        final a = _HungClient('a');
        final b = _HealthyClient('b');
        serverManager
          ..debugRegisterClientForTesting(a)
          ..debugRegisterClientForTesting(b);
        final ctx = await pumpTree(tester);
        await tester.runAsync(() async {
          a.answer = Completer<void>();
          var changed = false;
          final older = runUnifiedGroupAction(
            ctx,
            action: UnifiedGroupAction.markWatched,
            group: groupOf([_itemOn('a', 'dune'), _itemOn('b', 'dune')]),
            availabilityFor: (_) => SourceAvailability.online,
            onChanged: () => changed = true,
          );
          await a.sent.future;
          if (correction != null) {
            expect(
              await WatchActions.setWatched(ctx, _itemOn(correction, 'dune'), watched: false),
              WatchMarkOutcome.marked,
            );
          }
          a.answer.completeError(MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 403));
          await older;
          await WatchActions.copiesReached();
          expect(b.writes, [if (correction != 'a') (itemId: 'dune', watched: correction == null)]);
          expect(changed, correction == null);
          expect(await db.getPendingWatchActions(), isEmpty);
        });
      });
    }

    testWidgets('a season on a server that cannot be read is reported as missed, not left out', (tester) async {
      await pumpTree(tester);
      UnifiedMediaSource season(String server) => UnifiedMediaSource.fromItem(
        MediaItem(
          id: 'season-1',
          backend: MediaBackend.plex,
          kind: MediaKind.season,
          serverId: server,
          parentId: 'show',
          index: 1,
        ),
      );
      final other = _HealthyClient('b');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(other, online: false);

      final outcome = await tester.runAsync(
        () => WatchCopyWriter(serverManager, offlineWatch, null).writeFor(season('a'), season('b'), watched: true),
      );

      expect(outcome, WatchCopyOutcome.skipped);
      expect(other.writes, isEmpty);
    });

    // Season 1 holds episodes 1 and 2 on a, and 1 to 4 on b.
    group('a season that has more episodes on the other server', () {
      MediaItem season(String server) => MediaItem(
        id: 'season-1',
        backend: MediaBackend.plex,
        kind: MediaKind.season,
        serverId: server,
        parentId: 'show',
        index: 1,
        durationMs: 3600000,
      );
      List<MediaItem> episodes(int count) => [
        for (var n = 1; n <= count; n++)
          MediaItem(
            id: 'ep-$n',
            backend: MediaBackend.plex,
            kind: MediaKind.episode,
            parentId: 'season-1',
            grandparentId: 'show',
            parentIndex: 1,
            index: n,
            durationMs: 1320000,
          ),
      ];
      UnifiedMediaSource source(String server) =>
          UnifiedMediaSource.fromItem(season(server), externalIds: const ExternalIds(tvdb: 1));

      Future<(WatchCopyOutcome?, _PartlyFailing)> mark(
        WidgetTester tester, {
        required bool watched,
        Map<String, Object> failures = const {},
      }) async {
        await pumpTree(tester);
        final other = _PartlyFailing('b', failures, seasons: [season('b')], episodes: episodes(4));
        serverManager
          ..debugRegisterClientForTesting(_HealthyClient('a', seasons: [season('a')], episodes: episodes(2)))
          ..debugRegisterClientForTesting(other);
        final outcome = await tester.runAsync(
          () => WatchCopyWriter(serverManager, offlineWatch, null).writeFor(source('a'), source('b'), watched: watched),
        );
        return (outcome, other);
      }

      for (final watched in [true, false]) {
        final name = watched ? 'watched' : 'unwatched';

        testWidgets('only gets the shared episodes marked $name', (tester) async {
          final (outcome, other) = await mark(tester, watched: watched);

          expect(other.writes, [(itemId: 'ep-1', watched: watched), (itemId: 'ep-2', watched: watched)]);
          expect(outcome, WatchCopyOutcome.written);
        });

        testWidgets('queues the episode that failed halfway, marked $name', (tester) async {
          final (outcome, other) = await mark(
            tester,
            watched: watched,
            failures: {'ep-1': const SocketException('gone')},
          );

          expect(other.writes, [(itemId: 'ep-2', watched: watched)], reason: 'one failure does not stop the rest');
          final row = await tester.runAsync(() => db.getLatestWatchAction('b:ep-1'));
          expect(row?.actionType, watched ? 'mirroredWatched' : 'mirroredUnwatched');
          expect(await tester.runAsync(() => db.getLatestWatchAction('b:season-1')), isNull);
          expect(outcome, WatchCopyOutcome.held, reason: 'not all of it landed');
        });
      }

      /// The marks b gets when the viewer does [meanwhile] after the first one.
      Future<List<String>> interrupted(WidgetTester tester, void Function() meanwhile) async {
        await pumpTree(tester);
        final other = _Interrupted(
          'b',
          seasons: [season('b')],
          episodes: episodes(5),
          onWrite: (item) async {
            if (item.id == 'ep-1') meanwhile();
          },
        );
        serverManager
          ..debugRegisterClientForTesting(_HealthyClient('a', seasons: [season('a')], episodes: episodes(4)))
          ..debugRegisterClientForTesting(other);
        await tester.runAsync(
          () => WatchCopyWriter(serverManager, offlineWatch, null).writeFor(source('a'), source('b'), watched: true),
        );
        return [for (final w in other.writes) w.itemId];
      }

      testWidgets('leaves an episode alone that the viewer marked meanwhile', (tester) async {
        expect(await interrupted(tester, () => WatchMarkOrder.next('b:ep-3')), ['ep-1', 'ep-2', 'ep-4']);
      });

      testWidgets('a correction during the first response leaves the other episodes alone', (tester) async {
        final store = WatchStateStore();
        addTearDown(store.dispose);
        final writes = await interrupted(tester, () => WatchMarkOrder.next('b:ep-1'));
        await tester.pump();
        expect(writes, ['ep-1', 'ep-2', 'ep-3', 'ep-4']);
        expect(store.patchForGlobalKey('b:ep-1'), isNull);
        expect(store.patchForGlobalKey('b:ep-4')?.isWatched, isTrue);
      });

      for (final key in ['a:season-1', 'a:show', 'b:season-1']) {
        testWidgets('stops when the viewer marked $key again meanwhile', (tester) async {
          expect(await interrupted(tester, () => WatchMarkOrder.next(key)), ['ep-1']);
        });
      }

      testWidgets('announces every episode, and only the last one asks for a refetch', (tester) async {
        final events = <WatchStateEvent>[];
        final sub = WatchStateNotifier().stream.listen(events.add);
        addTearDown(sub.cancel);

        // The last one fails and is queued: it still closes the mark.
        await mark(tester, watched: true, failures: {'ep-2': const SocketException('gone')});
        await tester.pump();

        expect([for (final e in events) (e.itemId, e.moreToCome)], [('ep-1', true), ('ep-2', true), ('ep-2', false)]);
      });

      testWidgets('closes on the last episode that landed', (tester) async {
        final events = <WatchStateEvent>[];
        final sub = WatchStateNotifier().stream.listen(events.add);
        addTearDown(sub.cancel);

        await mark(
          tester,
          watched: true,
          failures: {'ep-2': MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 404)},
        );
        await tester.pump();

        expect([for (final e in events) (e.itemId, e.moreToCome)], [('ep-1', true), ('ep-1', false)]);
      });

      testWidgets('a refusal halfway is a miss to report', (tester) async {
        final (outcome, other) = await mark(
          tester,
          watched: true,
          failures: {'ep-2': MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 404)},
        );

        expect(other.writes, hasLength(1));
        expect(outcome, WatchCopyOutcome.skipped);
      });

      Future<List<({String itemId, bool watched})>> reachedFrom(WidgetTester tester, Set<String> reached) async {
        await pumpTree(tester);
        final other = _HealthyClient('b', seasons: [season('b')], episodes: episodes(301));
        serverManager
          ..debugRegisterClientForTesting(_HealthyClient('a', seasons: [season('a')], episodes: episodes(300)))
          ..debugRegisterClientForTesting(other);
        final sources = [source('a'), source('b')];
        final title = UnifiedTitlePlayback(
          routeContext: UnifiedMediaRouteContext(
            groupId: 'g',
            identity: CanonicalMediaIdentity.show(title: 'Show'),
            sourceKey: sources.first.sourceKey,
            titleSources: sources,
            availableSourceKeys: [for (final s in sources) s.sourceKey],
            coverage: SourceCoverageState.none,
            intent: UnifiedActivationIntent.details,
          ),
          sources: sources,
          gate: UnifiedSourceGate(
            clientFor: serverManager.getClient,
            isOnline: serverManager.isServerOnline,
            isAuthRejected: (_) => false,
            isVisible: (_) => true,
            isOwn: (_) => true,
            hiddenLibraryKeys: () => const {},
            isRestrictedProfile: () async => false,
          ),
        );

        await tester.runAsync(
          () => WatchCopyWriter(
            serverManager,
            offlineWatch,
            null,
          ).reachOtherSources(title, season('a'), reached, watched: false, stamp: WatchMarkOrder.next('a:season-1')),
        );

        return other.writes;
      }

      // Three hundred: a mark must still know it is the newest at the last one.
      testWidgets('gets them from a mark on the page too, whatever a season says about its length', (tester) async {
        expect(await reachedFrom(tester, {'a:season-1'}), [
          for (var n = 1; n <= 300; n++) (itemId: 'ep-$n', watched: false),
        ]);
      });

      testWidgets('is not written twice when the caller writes to that season itself', (tester) async {
        expect(await reachedFrom(tester, {'a:season-1', 'b:season-1'}), isEmpty);
      });
    });

    // The first server knows no numbers, so everything fits it. The other two
    // prove that they have another episode at one number.
    group('three servers', () {
      MediaItem series(String server) =>
          MediaItem(id: 'show', backend: MediaBackend.jellyfin, kind: MediaKind.show, title: 'Dune', serverId: server);
      MediaItem season(String server) => MediaItem(
        id: 'season-1',
        backend: MediaBackend.jellyfin,
        kind: MediaKind.season,
        serverId: server,
        parentId: 'show',
        index: 1,
      );
      List<MediaItem> episodes(String server, List<int?> numbers, {int? year}) => [
        for (final (i, tmdb) in numbers.indexed)
          MediaItem(
            id: 'ep-${i + 1}',
            backend: MediaBackend.jellyfin,
            kind: MediaKind.episode,
            serverId: server,
            parentId: 'season-1',
            grandparentId: 'show',
            parentIndex: 1,
            index: i + 1,
            originallyAvailableAt: year == null || i == 3 ? null : '$year-01-0${i + 1}',
            raw: {
              if (tmdb != null) 'ProviderIds': {'Tmdb': '$tmdb'},
            },
          ),
      ];
      const contradicting = {
        'a': [null, null],
        'b': [1, 2, 3],
        'c': [9, 1, 2],
      };
      List<String> idsOn(_HealthyClient client) => [for (final w in client.writes) w.itemId];

      Future<(_HealthyClient, _HealthyClient)> viaMenu(
        WidgetTester tester,
        MediaItem Function(String server) item, {
        Map<String, List<int?>> lists = contradicting,
        Map<String, int> years = const {},
        List<String> onCard = const ['a', 'b', 'c'],
        void Function()? afterFirst,
      }) async {
        final ctx = await pumpTree(tester);
        final b = _Interrupted(
          'b',
          seasons: [season('b')],
          episodes: episodes('b', lists['b']!, year: years['b']),
          onWrite: (item) async {
            if (item.id == 'ep-1') afterFirst?.call();
          },
        );
        final c = _HealthyClient(
          'c',
          ids: const ExternalIds(tmdb: 1),
          matches: [series('c')],
          seasons: [season('c')],
          episodes: episodes('c', lists['c']!, year: years['c']),
        );
        serverManager
          ..debugRegisterClientForTesting(
            _HealthyClient(
              'a',
              ids: const ExternalIds(tmdb: 1),
              seasons: [season('a')],
              episodes: episodes('a', lists['a']!),
            ),
          )
          ..debugRegisterClientForTesting(b)
          ..debugRegisterClientForTesting(c);
        await tester.runAsync(() async {
          await runUnifiedGroupAction(
            ctx,
            action: UnifiedGroupAction.markWatched,
            group: groupOf([for (final server in onCard) item(server)]),
            availabilityFor: (_) => SourceAvailability.online,
          );
          await WatchActions.copiesReached();
        });
        return (b, c);
      }

      for (final (name, item) in [
        ('a series', series),
        ('a season', season),
        ('an episode', (String server) => episodes(server, contradicting[server]!).first),
      ]) {
        testWidgets('the menu does not mark $name on two that contradict each other', (tester) async {
          final (b, c) = await viaMenu(tester, item);

          expect(idsOn(b), item('b').kind == MediaKind.episode ? ['ep-1'] : ['ep-1', 'ep-2']);
          expect(idsOn(c), isEmpty);
        });
      }

      // The menu writes to b while the lookup finds c.
      testWidgets('the menu and what is looked up beside it keep to one of the two', (tester) async {
        final (b, c) = await viaMenu(tester, series, onCard: ['a', 'b']);

        expect([idsOn(b), idsOn(c)].where((ids) => ids.isNotEmpty), hasLength(1));
      });

      // Episode 4 has no date anywhere: only the season as a whole tells.
      testWidgets('the menu leaves out a server whose season is another one altogether', (tester) async {
        const four = [null, null, null, null];
        final (b, c) = await viaMenu(
          tester,
          series,
          lists: {'a': four, 'b': four, 'c': four},
          years: {'b': 2022, 'c': 2024},
        );

        expect(idsOn(b), ['season-1']);
        expect(idsOn(c), isEmpty);
      });

      testWidgets('the menu does reach two that agree', (tester) async {
        final (b, c) = await viaMenu(
          tester,
          series,
          lists: {
            ...contradicting,
            'c': [1, 2, 3],
          },
        );

        expect([idsOn(b), idsOn(c)], everyElement(['ep-1', 'ep-2']));
      });

      for (final key in ['a:show', 'b:show']) {
        testWidgets('a newer mark on $key during the second also stops the third', (tester) async {
          final (b, c) = await viaMenu(
            tester,
            series,
            lists: {
              ...contradicting,
              'c': [1, 2, 3],
            },
            afterFirst: () => WatchMarkOrder.next(key),
          );

          expect(idsOn(b), ['ep-1']);
          expect(idsOn(c), isEmpty);
        });
      }

      for (final (name, item) in [
        ('an episode', episodes('a', [null]).single),
        ('a season', season('a')),
        ('a series', series('a')),
      ]) {
        testWidgets('$name keeps to one of the two when the title is looked up again', (tester) async {
          await pumpTree(tester);
          final clients = {
            for (final MapEntry(key: server, value: numbers) in contradicting.entries)
              server: _HealthyClient(server, seasons: [season(server)], episodes: episodes(server, numbers)),
          };
          clients.values.forEach(serverManager.debugRegisterClientForTesting);
          UnifiedTitlePlayback titleOf(List<String> order) {
            final sources = [
              for (final server in order)
                UnifiedMediaSource.fromItem(series(server), externalIds: const ExternalIds(tmdb: 1)),
            ];
            return UnifiedTitlePlayback(
              routeContext: UnifiedMediaRouteContext(
                groupId: 'g',
                identity: CanonicalMediaIdentity.show(title: 'Dune'),
                sourceKey: sources.first.sourceKey,
                titleSources: sources,
                availableSourceKeys: [for (final s in sources) s.sourceKey],
                coverage: SourceCoverageState.none,
                intent: UnifiedActivationIntent.details,
              ),
              sources: sources,
              gate: UnifiedSourceGate(
                clientFor: serverManager.getClient,
                isOnline: serverManager.isServerOnline,
                isAuthRejected: (_) => false,
                isVisible: (_) => true,
                isOwn: (_) => true,
                hiddenLibraryKeys: () => const {},
                isRestrictedProfile: () async => false,
              ),
            );
          }

          await tester.runAsync(() async {
            final reached = {item.globalKey};
            final stamp = WatchMarkOrder.next(item.globalKey);
            final writer = WatchCopyWriter(serverManager, offlineWatch, null);
            for (final order in [
              ['c', 'a', 'b'],
              ['a', 'b', 'c'],
            ]) {
              await writer.reachOtherSources(titleOf(order), item, reached, watched: true, stamp: stamp);
            }
          });

          expect(idsOn(clients['c']!), item.kind == MediaKind.episode ? ['ep-1'] : ['ep-1', 'ep-2']);
          expect(idsOn(clients['b']!), isEmpty);
        });
      }
    });

    testWidgets('an episode one number off reads the lists before it is marked', (tester) async {
      await pumpTree(tester);
      MediaItem episode(String server, int number, String aired) => MediaItem(
        id: 'ep-$number',
        backend: MediaBackend.plex,
        kind: MediaKind.episode,
        title: 'Firefly',
        serverId: server,
        grandparentId: 'show',
        parentIndex: 1,
        index: number,
        originallyAvailableAt: aired,
      );
      final a = [episode('a', 1, '2002-09-20'), episode('a', 2, '2002-09-27')];
      final b = [episode('b', 1, '2002-09-27'), episode('b', 2, '2002-10-04')];
      final other = _HealthyClient('b', episodes: b);
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a', episodes: a))
        ..debugRegisterClientForTesting(other);
      UnifiedMediaSource source(MediaItem item) =>
          UnifiedMediaSource.fromItem(item, externalIds: const ExternalIds(tvdb: 1));

      final outcome = await tester.runAsync(
        () => WatchCopyWriter(serverManager, offlineWatch, null).writeFor(source(a[1]), source(b[1]), watched: true),
      );

      expect(outcome, WatchCopyOutcome.leftAlone);
      expect(other.writes, isEmpty);
    });

    testWidgets('an episode without a date reads them too: its number can be of another one', (tester) async {
      await pumpTree(tester);
      MediaItem episode(String server, int number, int? tmdb) => MediaItem(
        id: 'ep-$number',
        backend: MediaBackend.jellyfin,
        kind: MediaKind.episode,
        title: 'Firefly',
        serverId: server,
        grandparentId: 'show',
        parentIndex: 1,
        index: number,
        raw: {
          if (tmdb != null) 'ProviderIds': {'Tmdb': '$tmdb'},
        },
      );
      final a = episode('a', 1, 101);
      final b = [episode('b', 1, null), episode('b', 2, 101)];
      final other = _HealthyClient('b', episodes: b);
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a', episodes: [a]))
        ..debugRegisterClientForTesting(other);
      UnifiedMediaSource source(MediaItem item) =>
          UnifiedMediaSource.fromItem(item, externalIds: const ExternalIds(tvdb: 1));

      final outcome = await tester.runAsync(
        () => WatchCopyWriter(serverManager, offlineWatch, null).writeFor(source(a), source(b.first), watched: true),
      );

      expect(outcome, WatchCopyOutcome.leftAlone);
      expect(other.writes, isEmpty);
    });

    // Plex holds Dahmer as season 1 of Monster, the other server holds Menendez
    // as season 1 of a series of its own, under one shared series number.
    for (final kind in [MediaKind.show, MediaKind.season, MediaKind.episode]) {
      testWidgets('a ${kind.name} under the same number that aired years apart keeps its own state', (tester) async {
        MediaItem item(String server, String aired) => MediaItem(
          id: kind.name,
          backend: MediaBackend.plex,
          kind: kind,
          title: 'Monster',
          serverId: server,
          parentId: kind == MediaKind.season ? 'show' : null,
          grandparentId: kind == MediaKind.episode ? 'show' : null,
          parentIndex: kind == MediaKind.episode ? 1 : null,
          index: 1,
          originallyAvailableAt: kind == MediaKind.episode ? aired : null,
        );
        MediaItem episode(String aired) => MediaItem(
          id: 'ep',
          backend: MediaBackend.plex,
          kind: MediaKind.episode,
          parentIndex: 1,
          index: 1,
          originallyAvailableAt: aired,
        );
        Future<List<({String itemId, bool watched})>> markedOn(String otherAired) async {
          final season = MediaItem(id: 'season-1', backend: MediaBackend.plex, kind: MediaKind.season, index: 1);
          final other = _HealthyClient('b', seasons: [season], episodes: [episode(otherAired)]);
          serverManager
            ..debugRegisterClientForTesting(_HealthyClient('a', seasons: [season], episodes: [episode('2022-09-21')]))
            ..debugRegisterClientForTesting(other);
          await WatchCopyWriter(serverManager, offlineWatch, null).writeFor(
            UnifiedMediaSource.fromItem(item('a', '2022-09-21'), externalIds: const ExternalIds(tvdb: 1)),
            UnifiedMediaSource.fromItem(item('b', otherAired), externalIds: const ExternalIds(tvdb: 1)),
            watched: true,
          );
          return other.writes;
        }

        await pumpTree(tester);
        await tester.runAsync(() async {
          expect(await markedOn('2024-09-19'), isEmpty);
          expect(await markedOn('2022-09-22'), hasLength(1));
        });
      });
    }

    testWidgets('a card folded on title and year only marks the one the viewer picked', (tester) async {
      final second = _HealthyClient('b');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(second);
      final ctx = await pumpTree(tester);

      await tester.runAsync(() async {
        await runUnifiedGroupAction(
          ctx,
          action: UnifiedGroupAction.markWatched,
          group: groupOf([_itemOn('a', 'dune'), _itemOn('b', 'dune')], ids: const ExternalIds()),
          availabilityFor: (_) => SourceAvailability.online,
        );
        await WatchActions.copiesReached();
      });

      expect(second.writes, isEmpty);
    });

    for (final fails in [false, true]) {
      testWidgets('a late ${fails ? 503 : 200} after switching profiles cannot mark the new viewer', (tester) async {
        final profiles = _Profiles('adult');
        final store = WatchStateStore()..setActiveProfileId('adult');
        addTearDown(store.dispose);
        addTearDown(profiles.dispose);
        syncService.setActiveProfileId('adult');
        final pending = _HungClient('a');
        serverManager.debugRegisterClientForTesting(pending);
        final ctx = await pumpTree(tester, profiles: profiles, store: store);
        final events = <WatchStateEvent>[];
        final subscription = WatchStateNotifier().stream.listen(events.add);
        addTearDown(subscription.cancel);
        var changed = false;
        await tester.runAsync(() async {
          pending.answer = Completer<void>();
          final marking = runUnifiedGroupAction(
            ctx,
            action: UnifiedGroupAction.markWatched,
            group: groupOf([_itemOn('a', 'dune')]),
            availabilityFor: (_) => SourceAvailability.online,
            onChanged: () => changed = true,
          );
          await pending.sent.future;
          expect(pending.writes, [(itemId: 'dune', watched: true)]);
          profiles.id = 'kid';
          syncService.setActiveProfileId('kid');
          store.setActiveProfileId('kid');
          if (fails) {
            pending.answer.completeError(
              MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 503),
            );
          } else {
            pending.answer.complete();
          }
          await marking;
          await WatchActions.copiesReached();
          expect(await db.getPendingWatchActions(profileId: 'kid'), isEmpty);
        });
        await tester.pump();
        expect(events, isEmpty);
        expect(store.patchForGlobalKey('a:dune'), isNull);
        expect(changed, isFalse);
      });
    }

    testWidgets('a late 503 without a switch still holds the original mark for replay', (tester) async {
      final pending = _HungClient('a');
      serverManager.debugRegisterClientForTesting(pending);
      syncService.setActiveProfileId('adult');
      final ctx = await pumpTree(tester);
      final events = <WatchStateEvent>[];
      final subscription = WatchStateNotifier().stream.listen(events.add);
      addTearDown(subscription.cancel);
      await tester.runAsync(() async {
        pending.answer = Completer<void>();
        final marking = runUnifiedGroupAction(
          ctx,
          action: UnifiedGroupAction.markWatched,
          group: groupOf([_itemOn('a', 'dune')]),
          availabilityFor: (_) => SourceAvailability.online,
        );
        await pending.sent.future;
        expect(pending.writes, [(itemId: 'dune', watched: true)]);
        pending.answer.completeError(MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 503));
        await marking;
        final row = (await db.getPendingWatchActions()).single;
        expect(row.profileId, 'adult');
        expect(row.actionType, 'watched');
      });
      await tester.pump();
      expect(events.single.globalKey, 'a:dune');
      expect(events.single.isNowWatched, isTrue);
    });

    for (final queueSwitched in [true, false]) {
      testWidgets('offline mark stays with its original viewer (queue switched: $queueSwitched)', (tester) async {
        final profiles = _Profiles('adult');
        addTearDown(profiles.dispose);
        syncService.setActiveProfileId('adult');
        final ctx = await pumpTree(tester, profiles: profiles);
        final events = <WatchStateEvent>[];
        final subscription = WatchStateNotifier().stream.listen(events.add);
        addTearDown(subscription.cancel);
        await tester.runAsync(() async {
          final writing = WatchActions.setWatched(ctx, _itemOn('a', 'dune'), watched: false, offline: true);
          profiles.id = 'kid';
          if (queueSwitched) syncService.setActiveProfileId('kid');
          expect(await writing, WatchMarkOutcome.skipped);
          expect((await db.getPendingWatchActions(profileId: 'adult')).single.actionType, 'unwatched');
          expect(await db.getPendingWatchActions(profileId: 'kid'), isEmpty);
        });
        await tester.pump();
        expect(events, isEmpty);
      });
    }

    Future<void> checkPartialRefusal(WidgetTester tester, {required int firstViewedAt}) async {
      final a = _PartlyFailing('a', {});
      serverManager
        ..debugRegisterClientForTesting(a)
        ..debugRegisterClientForTesting(_HealthyClient('b'));
      final store = WatchStateStore(now: () => DateTime.utc(2027));
      addTearDown(store.dispose);
      final group = groupOf([
        _itemOn('a', 'dune').copyWith(lastViewedAt: firstViewedAt, durationMs: mirrorHour),
        _itemOn('b', 'dune').copyWith(lastViewedAt: 123, durationMs: mirrorHour),
      ]);
      late UnifiedMediaGroup displayed;
      final ctx = await pumpTree(
        tester,
        store: store,
        build: (context) {
          displayed = context.withFreshWatchStateGroup(group);
          return const SizedBox.shrink();
        },
      );
      for (final watched in [true, false]) {
        if (!watched) {
          a.failures['dune'] = MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 403);
        }
        await tester.runAsync(() async {
          await runUnifiedGroupAction(
            ctx,
            action: watched ? UnifiedGroupAction.markWatched : UnifiedGroupAction.markUnwatched,
            group: group,
            availabilityFor: (_) => SourceAvailability.online,
          );
          await WatchActions.copiesReached();
        });
        await tester.pumpAndSettle();
        expect(displayed.itemOf('a:dune').isWatched, isTrue);
        expect(displayed.itemOf('b:dune').isWatched, watched);
        expect(displayed.watchState.isWatched, watched);
        expect(ctx.readFreshWatchStateGroup(group).watchState.isWatched, watched);
        if (!watched) expect(displayed.watchState.representativeSourceKey, 'b:dune');
      }
      // A repeated mark has the same value on A, but it is now newer than B.
      WatchStateNotifier().notifyWatched(item: group.itemOf('a:dune'));
      await tester.pumpAndSettle();
      expect(displayed.itemOf('b:dune').isWatched, isFalse);
      expect(displayed.watchState.isWatched, isTrue);
      WatchStateNotifier().notifyProgress(item: group.itemOf('a:dune'), viewOffset: 60000, duration: mirrorHour);
      await tester.pumpAndSettle();
      expect(displayed.watchState.hasActiveProgress, isTrue);
    }

    testWidgets('the latest successful mark breaks a tie after a partial refusal', (tester) async {
      await checkPartialRefusal(tester, firstViewedAt: 123);
    });

    testWidgets('a refused copy with a later snapshot cannot override the latest successful mark', (tester) async {
      await checkPartialRefusal(tester, firstViewedAt: 1000);
    });

    testWidgets('only the successful membership reports a mark beside a denied copy', (tester) async {
      final denied = MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 403);
      serverManager
        ..debugRegisterClientForTesting(_RefusingClient('a', failure: denied))
        ..debugRegisterClientForTesting(_HealthyClient('b'));
      final ctx = await pumpTree(tester);
      final store = WatchStateStore();
      addTearDown(store.dispose);
      final group = groupOf([_itemOn('a', 'dune'), _itemOn('b', 'dune')]);
      await tester.runAsync(() async {
        await runUnifiedGroupAction(
          ctx,
          action: UnifiedGroupAction.markWatched,
          group: group,
          availabilityFor: (_) => SourceAvailability.online,
        );
        await WatchActions.copiesReached();
      });
      await tester.pump();
      expect(store.patchForGlobalKey('a:dune'), isNull);
      expect(store.patchForGlobalKey('b:dune')?.isWatched, isTrue);
      expect(await tester.runAsync(() => db.getLatestWatchAction('a:dune')), isNull);
    });

    testWidgets('a mark an own server refuses for now joins the queue', (tester) async {
      serverManager
        ..debugRegisterClientForTesting(_RefusingClient('a', failure: Exception('503')))
        ..debugRegisterClientForTesting(_HealthyClient('b'));
      final ctx = await pumpTree(tester);

      await tester.runAsync(() async {
        await runUnifiedGroupAction(
          ctx,
          action: UnifiedGroupAction.markWatched,
          group: groupOf([_itemOn('a', 'dune'), _itemOn('b', 'dune')]),
          availabilityFor: (_) => SourceAvailability.online,
        );
        await WatchActions.copiesReached();
      });

      expect((await tester.runAsync(() => db.getLatestWatchAction('a:dune')))?.actionType, 'mirroredWatched');
    });

    testWidgets('a Special on a card keeps its number to itself', (tester) async {
      MediaItem special(String server) => MediaItem(
        id: 'sp',
        backend: MediaBackend.plex,
        kind: MediaKind.episode,
        title: 'Special',
        grandparentId: 'show',
        parentIndex: 0,
        index: 5,
        serverId: server,
      );
      final second = _HealthyClient('b');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(second);
      final ctx = await pumpTree(tester);

      await tester.runAsync(() async {
        await runUnifiedGroupAction(
          ctx,
          action: UnifiedGroupAction.markWatched,
          group: groupOf([special('a'), special('b')]),
          availabilityFor: (_) => SourceAvailability.online,
        );
        await WatchActions.copiesReached();
      });

      expect(second.writes, isEmpty);
    });

    testWidgets('the mark lands on the viewer\'s own server, whatever ranks first', (tester) async {
      // `rankSources` ends on the server name: this friend comes first.
      final friend = _HealthyClient('a-friend');
      final mine = _HealthyClient('zz');
      serverManager
        ..debugMarkAdministeredForTesting(ServerId('zz'))
        ..debugRegisterClientForTesting(friend)
        ..debugRegisterClientForTesting(mine);
      final ctx = await pumpTree(tester);
      final events = <WatchStateEvent>[];
      final subscription = WatchStateNotifier().stream.listen(events.add);
      addTearDown(subscription.cancel);

      await tester.runAsync(() async {
        await runUnifiedGroupAction(
          ctx,
          action: UnifiedGroupAction.markWatched,
          group: groupOf([_itemOn('a-friend', 'dune'), _itemOn('zz', 'dune')]),
          availabilityFor: (_) => SourceAvailability.online,
        );
        await WatchActions.copiesReached();
      });

      expect(friend.writes, isEmpty);
      expect(mine.writes, hasLength(1));
      expect(events.singleWhere((e) => e.globalKey == 'zz:dune').isCopy, isFalse, reason: 'it reports the viewing');
    });

    testWidgets('held for later it goes to the viewer\'s own server as well', (tester) async {
      serverManager
        ..debugMarkAdministeredForTesting(ServerId('zz'))
        ..debugRegisterClientForTesting(_HealthyClient('a-friend'), online: false)
        ..debugRegisterClientForTesting(_HealthyClient('zz'), online: false);
      final ctx = await pumpTree(tester);

      await tester.runAsync(
        () => runUnifiedGroupAction(
          ctx,
          action: UnifiedGroupAction.markWatched,
          group: groupOf([_itemOn('a-friend', 'dune'), _itemOn('zz', 'dune')]),
          availabilityFor: (_) => SourceAvailability.offline,
        ),
      );

      expect(await tester.runAsync(() => db.getLatestWatchAction('a-friend:dune')), isNull);
      expect((await tester.runAsync(() => db.getLatestWatchAction('zz:dune')))?.actionType, 'watched');
    });

    testWidgets('a card with only someone else\'s servers gets it on the one the viewer sees', (tester) async {
      final first = _HealthyClient('friend');
      final second = _HealthyClient('neighbour');
      serverManager
        ..debugRegisterClientForTesting(first)
        ..debugRegisterClientForTesting(second);
      final ctx = await pumpTree(tester);

      await tester.runAsync(() async {
        await runUnifiedGroupAction(
          ctx,
          action: UnifiedGroupAction.markWatched,
          group: groupOf([_itemOn('friend', 'dune'), _itemOn('neighbour', 'dune')]),
          availabilityFor: (_) => SourceAvailability.online,
        );
        await WatchActions.copiesReached();
      });

      expect(first.writes.length + second.writes.length, 1);
    });

    testWidgets('another cut in the group keeps its own state', (tester) async {
      final second = _HealthyClient('b');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(second);
      final ctx = await pumpTree(tester);

      await tester.runAsync(() async {
        await runUnifiedGroupAction(
          ctx,
          action: UnifiedGroupAction.markWatched,
          group: groupOf([
            _itemOn('a', 'dune').copyWith(durationMs: 2 * 3600000),
            _itemOn('b', 'dune').copyWith(durationMs: 3 * 3600000),
          ]),
          availabilityFor: (_) => SourceAvailability.online,
        );
        await WatchActions.copiesReached();
      });

      expect(second.writes, isEmpty);
    });

    testWidgets('a membership held for later is a copy once another one reported', (tester) async {
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(_HealthyClient('b'), online: false);
      final ctx = await pumpTree(tester);

      await tester.runAsync(
        () => runUnifiedGroupAction(
          ctx,
          action: UnifiedGroupAction.markWatched,
          group: groupOf([_itemOn('a', 'dune'), _itemOn('b', 'dune')]),
          availabilityFor: (source) =>
              source.serverId.value == 'a' ? SourceAvailability.online : SourceAvailability.offline,
        ),
      );

      final held = await tester.runAsync(() => db.getLatestWatchAction('b:dune'));
      expect(held?.actionType, 'mirroredWatched');
    });

    for (final (action, primary, copy) in [
      (UnifiedGroupAction.markWatched, 'watched', 'mirroredWatched'),
      (UnifiedGroupAction.markUnwatched, 'unwatched', 'mirroredUnwatched'),
    ]) {
      testWidgets('DEC-071: with nothing reachable the first held row carries the $primary report', (tester) async {
        final a = _HealthyClient('a');
        final b = _HealthyClient('b');
        serverManager
          ..debugRegisterClientForTesting(a, online: false)
          ..debugRegisterClientForTesting(b, online: false);
        final ctx = await pumpTree(tester);

        await tester.runAsync(() async {
          await runUnifiedGroupAction(
            ctx,
            action: action,
            group: groupOf([_itemOn('a', 'dune'), _itemOn('b', 'dune')]),
            availabilityFor: (_) => SourceAvailability.offline,
          );
          final rows = await db.getPendingWatchActions();
          expect(
            rows.map((row) => (row.globalKey, row.actionType)),
            unorderedEquals([('a:dune', primary), ('b:dune', copy)]),
          );
        });

        expect(a.writes, isEmpty);
        expect(b.writes, isEmpty);
      });
    }
  });

  group('a mark on an unreachable server stays durable', () {
    testWidgets('one server down while another is up still queues the mark', (tester) async {
      final down = _UnreachableClient('b');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(down, online: false);

      final ctx = await pumpTree(tester);
      expect(offlineMode.isOffline, isFalse, reason: 'server a is up, so the app is not in offline mode');

      final outcome = await WatchActions.setWatched(ctx, _itemOn('b', 'i1'), watched: true);

      expect(outcome, WatchMarkOutcome.queuedOffline);
      expect(
        await syncService.getPendingSyncCount(),
        1,
        reason: 'the mark belongs to server b, which is down, so it has to wait for server b',
      );
      expect(down.markWatchedCalls, 0, reason: 'no point spending a doomed request on a server known to be down');
    });

    testWidgets('unmarking on an unreachable server queues too', (tester) async {
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(_UnreachableClient('b'), online: false);

      final ctx = await pumpTree(tester);

      final outcome = await WatchActions.setWatched(ctx, _itemOn('b', 'i1'), watched: false);

      expect(outcome, WatchMarkOutcome.queuedOffline);
      expect(await syncService.getPendingSyncCount(), 1);
    });

    testWidgets('a server with no client at all queues rather than doing nothing', (tester) async {
      // `skipped` used to be the answer here: the button reacted, nothing
      // happened, and nothing said so.
      serverManager.debugRegisterClientForTesting(_HealthyClient('a'));

      final ctx = await pumpTree(tester);

      final outcome = await WatchActions.setWatched(ctx, _itemOn('b', 'i1'), watched: true);

      expect(outcome, WatchMarkOutcome.queuedOffline);
      expect(await syncService.getPendingSyncCount(), 1);
    });
  });

  group('the reachable paths are untouched', () {
    testWidgets('a mark on a healthy server still goes straight to it', (tester) async {
      final healthy = _HealthyClient('a');
      serverManager.debugRegisterClientForTesting(healthy);

      final ctx = await pumpTree(tester);

      final outcome = await WatchActions.setWatched(ctx, _itemOn('a', 'i1'), watched: true);

      expect(outcome, WatchMarkOutcome.marked);
      expect(healthy.writes, [(itemId: 'i1', watched: true)]);
      expect(await syncService.getPendingSyncCount(), 0, reason: 'a write that landed has nothing to queue');
    });

    testWidgets('a server outside the profile filter is still written to directly', (tester) async {
      // Profile visibility scopes what a surface *shows*, not what a server can
      // accept. Reading the filtered answer here deferred a write to a server
      // that was up, while `tv_unified_context_actions` read the unfiltered one
      // and had already counted the same membership as written.
      final hidden = _HealthyClient('b');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(hidden);

      final ctx = await pumpTree(tester);
      multiServer.setVisibleServerIds({'a'});
      expect(multiServer.isServerOnline(ServerId('b')), isFalse, reason: 'invisible to the active profile');
      expect(serverManager.isServerOnline(ServerId('b')), isTrue, reason: 'but the server itself is up');

      final outcome = await WatchActions.setWatched(ctx, _itemOn('b', 'i1'), watched: true);

      expect(outcome, WatchMarkOutcome.marked);
      expect(hidden.writes, [(itemId: 'i1', watched: true)]);
      expect(await syncService.getPendingSyncCount(), 0);
    });

    testWidgets('a rejected token reaches the caller instead of the queue', (tester) async {
      // An auth rejection reads as not-online, but no reconnect fixes it, so
      // queueing would swap the re-auth prompt for a silent "marked offline"
      // while the app is plainly online. `tv_unified_context_actions` refuses
      // to queue an auth error for the same reason.
      final rejected = _UnreachableClient('b');
      serverManager
        ..debugRegisterClientForTesting(_HealthyClient('a'))
        ..debugRegisterClientForTesting(rejected)
        ..debugMarkAuthErrorForTesting(ServerId('b'));

      final ctx = await pumpTree(tester);

      await expectLater(WatchActions.setWatched(ctx, _itemOn('b', 'i1'), watched: true), throwsA(isA<Exception>()));
      expect(rejected.markWatchedCalls, 1, reason: 'the write is attempted so the 401 can surface');
      expect(await syncService.getPendingSyncCount(), 0, reason: 'nothing waits for a reconnect that cannot help');
    });

    testWidgets('an item with no server id is still skipped', (tester) async {
      serverManager.debugRegisterClientForTesting(_HealthyClient('a'));

      final ctx = await pumpTree(tester);
      final item = MediaItem(id: 'i1', backend: MediaBackend.plex, kind: MediaKind.movie, title: 'Dune');

      expect(await WatchActions.setWatched(ctx, item, watched: true), WatchMarkOutcome.skipped);
      expect(await syncService.getPendingSyncCount(), 0, reason: 'the queue is keyed by server, so there is no row');
    });

    testWidgets('an explicit offline caller keeps queueing', (tester) async {
      serverManager.debugRegisterClientForTesting(_HealthyClient('a'));

      final ctx = await pumpTree(tester);

      final store = WatchStateStore();
      addTearDown(store.dispose);
      final item = _itemOn('a', 'i1');
      final outcome = await WatchActions.setWatched(ctx, item, watched: true, offline: true);
      await tester.pump();
      expect(store.apply(item).isWatched, isTrue);

      expect(outcome, WatchMarkOutcome.queuedOffline);
      expect(await syncService.getPendingSyncCount(), 1);
    });
  });
}
