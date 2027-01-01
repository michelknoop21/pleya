/// What a replay does with a row when the server can only half take it: the row
/// goes when the position landed, or when there is nothing left to add.
library;

import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/connection/connection_registry.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/exceptions/media_server_exceptions.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/models/plex/plex_config.dart';
import 'package:pleya/profiles/active_profile_provider.dart';
import 'package:pleya/profiles/plex_home_service.dart';
import 'package:pleya/profiles/profile_connection_registry.dart';
import 'package:pleya/profiles/profile_registry.dart';
import 'package:pleya/providers/download_provider.dart';
import 'package:pleya/providers/offline_watch_provider.dart';
import 'package:pleya/providers/watch_state_store.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/offline_watch_sync_service.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/plex_client.dart';
import 'package:pleya/services/storage_service.dart';
import 'package:pleya/services/watch_actions.dart';
import 'package:pleya/utils/watch_state_notifier.dart';

import '../test_helpers/mirror_server.dart';
import '../test_helpers/prefs.dart';

/// Plex's aggregate: a season and a series report the last viewing of any of
/// their episodes as their own `lastViewedAt`. The copy of an episode that lands
/// moves it, and in a test that runs in the same second as the mark it has to
/// land visibly later.
class _SeasonServer extends MirrorServer {
  _SeasonServer(this.kind, {super.backend, this.beforeRead, this.beforeUnwatch}) : super('other');

  final MediaKind kind;
  final Future<void> Function()? beforeRead;
  final Future<void> Function()? beforeUnwatch;
  int? aggregateViewedAt;

  @override
  Future<List<MediaItem>> fetchPlayableDescendants(String parentId) async => [];

  @override
  Future<void> markUnwatched(MediaItem item) async {
    await beforeUnwatch?.call();
    await super.markUnwatched(item);
  }

  @override
  Future<MediaItem?> fetchItem(String id) async {
    await beforeRead?.call();
    return itemFor(id);
  }

  @override
  Future<MediaItem?> readCopyState(String id) => fetchItem(id);

  MediaItem itemFor(String id) {
    final series = kind == MediaKind.show ? 'parent' : 'series';
    final season = kind == MediaKind.season ? 'parent' : 'season';
    return MediaItem(
      id: id,
      backend: backend,
      kind: id == series ? MediaKind.show : (id == season ? MediaKind.season : MediaKind.episode),
      serverId: 'other',
      parentId: id == series ? null : (id == season ? series : season),
      grandparentId: id == series || id == season ? null : series,
      durationMs: mirrorHour,
      lastViewedAt: id == 'parent' ? aggregateViewedAt : null,
    );
  }

  @override
  Future<bool> writeCopyState(
    MediaItem item, {
    required Duration position,
    Duration? duration,
    required bool watched,
  }) async {
    final landed = await super.writeCopyState(item, position: position, duration: duration, watched: watched);
    if (watched) aggregateViewedAt = DateTime(2100).millisecondsSinceEpoch ~/ 1000;
    return landed;
  }
}

class _NoDownloads extends Fake implements DownloadProvider {}

/// Accept the write under the original token, but delay the HTTP response.
class _DelayedPlex extends MirrorServer {
  _DelayedPlex({super.item, super.backend, super.gone}) : super('other');

  @override
  Future<MediaItem?> fetchItem(String id) async => gone ? null : await super.fetchItem(id);

  // An incomplete listing leaves the older row pending even after a series mark.
  @override
  Future<List<MediaItem>> fetchPlayableDescendants(String parentId) async => [];

  final sent = Completer<void>();
  final answer = Completer<void>();

  @override
  Future<void> markWatched(MediaItem item) async {
    await super.markWatched(item);
    sent.complete();
    await answer.future;
  }

  @override
  Future<bool> writeCopyState(
    MediaItem item, {
    required Duration position,
    Duration? duration,
    required bool watched,
  }) async {
    final landed = await super.writeCopyState(item, position: position, duration: duration, watched: watched);
    sent.complete();
    await answer.future;
    return landed;
  }
}

class _DelayedStart extends _SeasonServer {
  _DelayedStart({super.beforeUnwatch}) : super(MediaKind.show, backend: MediaBackend.jellyfin);

  final sent = Completer<void>();
  final answer = Completer<void>();

  @override
  MediaItem itemFor(String id) => super.itemFor(id).copyWith(lastViewedAt: lastViewedAt);

  @override
  bool get marksWatchedOnPlaybackStopped => true;

  @override
  Future<void> reportPlaybackStarted({
    required String itemId,
    required Duration position,
    Duration? duration,
    String? playSessionId,
    String? playMethod,
    String? mediaSourceId,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
  }) async {
    await super.reportPlaybackStarted(itemId: itemId, position: position, duration: duration);
    // Make the start visibly newer than the offline row even in the same second.
    lastViewedAt = DateTime(2100).millisecondsSinceEpoch ~/ 1000;
    if (!sent.isCompleted) sent.complete();
    await answer.future;
  }
}

void main() {
  late AppDatabase db;
  late MultiServerManager manager;
  late OfflineWatchSyncService queue;

  setUp(() {
    resetSharedPreferencesForTest();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    PlexApiCache.initialize(db);
    manager = MultiServerManager();
    for (final server in const ['playing', 'other', 'third']) {
      manager.debugMarkAdministeredForTesting(ServerId(server));
    }
    queue = OfflineWatchSyncService(database: db, serverManager: manager);
  });

  tearDown(() async {
    queue.dispose();
    manager.dispose();
    await db.close();
  });

  Future<void> ownRow() => db.upsertProgressAction(
    serverId: ServerId('other'),
    ratingKey: 'film',
    viewOffset: 60000,
    duration: mirrorHour,
    shouldMarkWatched: false,
  );

  Future<void> mirroredRow({bool watched = false}) => queue.queueMirroredProgress(
    serverId: ServerId('other'),
    itemId: 'film',
    viewOffset: 60000,
    duration: mirrorHour,
    watched: watched,
    profileId: queue.activeProfileId,
  );

  group('a start that fails', () {
    test('keeps the row on a server that needs the session: the stop would land nowhere', () async {
      final other = MirrorServer('other', backend: MediaBackend.jellyfin, startFails: true);
      manager.debugRegisterClientForTesting(other);
      await ownRow();

      await queue.syncPendingItems();

      expect(other.positions, isEmpty);
      expect((await db.getLatestWatchAction('other:film'))?.syncAttempts, 1);
    });

    test('goes on to the stop on Plex, where the stop is what persists', () async {
      final other = MirrorServer('other', startFails: true);
      manager.debugRegisterClientForTesting(other);
      await ownRow();

      await queue.syncPendingItems();

      expect(other.positions, [60000]);
      expect(await queue.getPendingSyncCount(), 0);
    });
  });

  group('a copy on a watched title', () {
    MirrorServer seen({bool movesCopyWithoutViewing = true}) => MirrorServer(
      'other',
      item: mirrorFilm('other').copyWith(viewCount: 1, lastViewedAt: 1000),
      backend: MediaBackend.jellyfin,
      movesCopyWithoutViewing: movesCopyWithoutViewing,
    );

    test('takes the position of a rewatch and stays watched: nothing counts as a viewing', () async {
      final other = seen();
      manager.debugRegisterClientForTesting(other);
      await mirroredRow();

      await queue.syncPendingItems();

      expect(other.played, isTrue);
      expect(other.playCount, 1);
      expect(other.started, 0);
      expect(other.positions, [60000]);
    });

    test('is left alone where a position cannot land without a viewing', () async {
      final other = seen(movesCopyWithoutViewing: false);
      manager.debugRegisterClientForTesting(other);
      await mirroredRow();

      await queue.syncPendingItems();

      expect(other.tokens, isEmpty, reason: 'nothing was sent');
      expect(await queue.getPendingSyncCount(), 0);
    });

    test('a rewatch that finishes takes its position off the copy again', () async {
      final other = MirrorServer('other', item: mirrorFilm('other').copyWith(viewCount: 1, viewOffsetMs: 3000000));
      manager.debugRegisterClientForTesting(other);
      await mirroredRow(watched: true);

      await queue.syncPendingItems();

      expect(other.position, 0);
    });

    test('counts a finished viewing once: a stop that failed brings it back later', () async {
      final other = MirrorServer('other');
      manager.debugRegisterClientForTesting(other);

      await mirroredRow(watched: true);
      await queue.syncPendingItems();
      await mirroredRow(watched: true);
      await queue.syncPendingItems();

      expect(other.watched, hasLength(1));
      expect(other.playCount, 1);
      expect(await queue.getPendingSyncCount(), 0);
    });
  });

  group('what the copy says', () {
    test('an empty fresh read is no reason to drop the row', () async {
      final other = MirrorServer('other', freshIsEmpty: true);
      manager.debugRegisterClientForTesting(other);
      await mirroredRow();

      await queue.syncPendingItems();

      expect(other.positions, [60000]);
    });

    test('gone ends the row', () async {
      final other = MirrorServer('other', gone: true);
      manager.debugRegisterClientForTesting(other);
      await mirroredRow();

      await queue.syncPendingItems();

      expect(other.tokens, isEmpty);
      expect(await queue.getPendingSyncCount(), 0);
    });

    test('a read without an answer keeps the row', () async {
      final other = MirrorServer('other', onRead: () => throw StateError('offline'));
      manager.debugRegisterClientForTesting(other);
      await mirroredRow(watched: true);

      await queue.syncPendingItems();

      expect((await db.getLatestWatchAction('other:film'))?.syncAttempts, 1);
    });

    test('a title set back to unwatched counts as unwatched, whatever its play count on Pleya Server', () async {
      final other = MirrorServer(
        'other',
        item: mirrorFilm('other').copyWith(viewCount: 2),
        backend: MediaBackend.pleyaServer,
        movesCopyWithoutViewing: false,
      )..played = false;
      manager.debugRegisterClientForTesting(other);
      await mirroredRow();

      await queue.syncPendingItems();

      expect(other.positions, [60000]);
    });
  });

  test('a copy viewed after the row was written stays as it is', () async {
    final later = mirrorFilm('other').copyWith(lastViewedAt: DateTime(2100).millisecondsSinceEpoch ~/ 1000);
    final other = MirrorServer('other', item: later);
    manager.debugRegisterClientForTesting(other);
    await mirroredRow();

    await queue.syncPendingItems();

    expect(other.positions, isEmpty);
    expect(await queue.getPendingSyncCount(), 0);
  });

  test('the row of the source itself keeps the old rule', () async {
    final seen = mirrorFilm('other').copyWith(viewCount: 1, lastViewedAt: 1000);
    final other = MirrorServer('other', item: seen);
    manager.debugRegisterClientForTesting(other);
    await ownRow();

    await queue.syncPendingItems();

    expect(other.positions, isEmpty);
  });

  test('a copy never hears a start or a stop: nobody is watching there', () async {
    final other = MirrorServer('other');
    manager.debugRegisterClientForTesting(other);
    await mirroredRow();

    await queue.syncPendingItems();

    expect((other.started, other.stopped), (0, 0));
    expect(other.positions, [60000]);
    expect(await queue.getPendingSyncCount(), 0);
  });

  for (final change in ['switch', 'switch back', 'unchanged']) {
    test('a late Plex 503 retries a copy mark only in the original token generation: $change', () async {
      const primary = 'https://primary.example.com';
      const fallback = 'https://fallback.example.com';
      final sent = Completer<void>();
      final answer = Completer<void>();
      final writes = <(String, String, String?)>[];
      final providerTokens = <String?>[];
      final client = PlexClient.forTesting(
        config: PlexConfig(baseUrl: primary, token: 'adult', clientIdentifier: 'test', product: 'Pleya', version: '1'),
        serverId: ServerId('other'),
        prioritizedEndpoints: const [primary, fallback],
        httpClient: MockClient((request) async {
          final path = request.url.path;
          if (path == '/media/providers') providerTokens.add(request.headers['X-Plex-Token']);
          if (path == '/:/scrobble' || path == '/:/unscrobble') {
            writes.add((request.url.origin, path, request.headers['X-Plex-Token']));
            if (writes.length == 1) {
              sent.complete();
              await answer.future;
              return http.Response('unavailable', 503);
            }
          }
          return http.Response(
            '{"MediaContainer":{"Metadata":[{"ratingKey":"film","type":"movie","title":"Film"}]}}',
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      manager.debugRegisterClientForTesting(client);
      queue.setActiveProfileId('adult');
      final watched = change != 'switch back';
      final path = watched ? '/:/scrobble' : '/:/unscrobble';
      await queue.queueCopyMark(serverId: client.serverId, itemId: 'film', watched: watched, profileId: 'adult');
      final syncing = queue.syncPendingItems();
      await Future.any([sent.future, syncing]);
      expect(sent.isCompleted, isTrue);
      if (change != 'unchanged') {
        queue.setActiveProfileId('kid');
        await client.applyTokenUpdate('kid');
        if (change == 'switch back') {
          queue.setActiveProfileId('adult');
          await client.applyTokenUpdate('adult');
        }
      }
      answer.complete();
      await syncing;

      expect(providerTokens, [if (change != 'unchanged') 'kid', if (change == 'switch back') 'adult']);
      expect(writes, [(primary, path, 'adult'), if (change == 'unchanged') (fallback, path, 'adult')]);
      final pending = await db.getPendingWatchActions();
      if (change == 'unchanged') {
        expect(pending, isEmpty);
      } else {
        expect(pending.single.profileId, 'adult');
        expect(pending.single.syncAttempts, 1);
      }
    });
  }

  for (final change in ['removed', 'replaced', 'updated in place', 'unchanged']) {
    test('a second row in a sync snapshot is $change while the first write waits', () async {
      final first = _DelayedPlex();
      var reads = 0;
      final second = MirrorServer('third', onRead: () => reads++);
      manager
        ..debugRegisterClientForTesting(first)
        ..debugRegisterClientForTesting(second);
      await queue.queueCopyMark(serverId: first.serverId, itemId: 'film', watched: true, profileId: null);
      Future<void> progress(int offset) => db.upsertProgressAction(
        serverId: second.serverId,
        ratingKey: 'film',
        viewOffset: offset,
        duration: mirrorHour,
        shouldMarkWatched: false,
        actionType: OfflineActionType.mirroredProgress,
      );
      if (change == 'updated in place') {
        await progress(1000);
      } else {
        await queue.queueCopyMark(serverId: second.serverId, itemId: 'film', watched: false, profileId: null);
      }
      final original = (await db.getLatestWatchAction('third:film'))!;
      final syncing = queue.syncPendingItems();
      await first.sent.future;
      if (change == 'removed') {
        await db.deleteWatchAction(original.id);
      } else if (change == 'updated in place') {
        await progress(2000);
      } else if (change == 'replaced') {
        await queue.queueCopyMark(serverId: second.serverId, itemId: 'film', watched: true, profileId: null);
      }
      first.answer.complete();
      await syncing;

      expect(first.watched, ['film']);
      expect(reads, change == 'unchanged' ? 1 : 0);
      expect(second.unwatched, [if (change == 'unchanged') 'film']);
      expect(second.watched, isEmpty);
      final pending = await db.getPendingWatchActions();
      expect(second.positions, isEmpty);
      if (change == 'updated in place') {
        expect(pending.single.id, original.id);
        expect(pending.single.updatedAt, greaterThan(original.updatedAt));
        await queue.syncPendingItems();
        expect(second.positions, [2000]);
        expect(await db.getPendingWatchActions(), isEmpty);
      } else if (change == 'replaced') {
        expect(pending.single.id, isNot(original.id));
        expect(pending.single.actionType, 'mirroredWatched');
        expect(pending.single.syncAttempts, 0);
        await queue.syncPendingItems();
        expect(second.watched, ['film']);
        expect(await db.getPendingWatchActions(), isEmpty);
      } else {
        expect(pending, isEmpty);
      }
    });
  }

  test('a 404 under the next token ends nothing: that account may just not see the title', () async {
    queue.setActiveProfileId('adult');
    final other = MirrorServer('other', gone: true, onRead: () => queue.setActiveProfileId('kid'));
    manager.debugRegisterClientForTesting(other);
    await queue.queueMirroredProgress(
      serverId: ServerId('other'),
      itemId: 'film',
      viewOffset: 60000,
      duration: mirrorHour,
      watched: false,
      profileId: 'adult',
    );

    await queue.syncPendingItems();

    expect((await db.getLatestWatchAction('other:film'))?.profileId, 'adult');
  });

  test('a read that outlasts a profile switch sends nothing under the next token', () async {
    queue.setActiveProfileId('adult');
    late MirrorServer other;
    other = MirrorServer(
      'other',
      onRead: () {
        other.token = 'kid';
        queue.setActiveProfileId('kid');
      },
    );
    manager.debugRegisterClientForTesting(other);
    await queue.queueMirroredProgress(
      serverId: ServerId('other'),
      itemId: 'film',
      viewOffset: 60000,
      duration: mirrorHour,
      watched: false,
      profileId: 'adult',
    );

    await queue.syncPendingItems();

    expect(other.tokens, isEmpty);
    final row = await db.getLatestWatchAction('other:film');
    expect(row?.profileId, 'adult');
    expect(row?.syncAttempts, 0, reason: 'nothing went wrong with the row');
  });

  for (final action in ['copy mark', 'finished copy', 'finished playback']) {
    test('a delayed Plex $action clears only its own row and stays silent after a profile switch', () async {
      final other = _DelayedPlex();
      manager.debugRegisterClientForTesting(other);
      queue.setActiveProfileId('kid');
      await queue.queueCopyMark(serverId: other.serverId, itemId: 'film', watched: false, profileId: 'kid');
      final kid = (await db.getPendingWatchActions(profileId: 'kid')).single;
      queue.setActiveProfileId('adult');
      if (action == 'copy mark') {
        await queue.queueCopyMark(serverId: other.serverId, itemId: 'film', watched: true, profileId: 'adult');
      } else if (action == 'finished copy') {
        await mirroredRow(watched: true);
      } else {
        await db.upsertProgressAction(
          profileId: 'adult',
          serverId: other.serverId,
          ratingKey: 'film',
          viewOffset: mirrorHour,
          duration: mirrorHour,
          shouldMarkWatched: true,
        );
      }
      final events = <WatchStateEvent>[];
      final subscription = WatchStateNotifier().forServer(other.serverId).listen(events.add);
      addTearDown(subscription.cancel);

      final replay = queue.syncPendingItems();
      await other.sent.future;
      other.token = 'kid';
      queue.setActiveProfileId('kid');
      other.answer.complete();
      await replay;
      await pumpEventQueue();

      expect(events, isEmpty);
      expect(await db.getPendingWatchActions(), [kid]);
      queue.setActiveProfileId('adult');
      other.token = 'adult';
      await queue.syncPendingItems();
      expect(other.watched, ['film']);
      expect(other.tokens, everyElement('adult'));
    });
  }

  for (final action in ['copy mark', 'finished copy']) {
    for (final corrected in [false, true]) {
      test('a delayed $action announces only while current (corrected: $corrected)', () async {
        final other = _DelayedPlex();
        manager.debugRegisterClientForTesting(other);
        queue.setActiveProfileId('adult');
        if (action == 'copy mark') {
          await queue.queueCopyMark(serverId: other.serverId, itemId: 'film', watched: true, profileId: 'adult');
        } else {
          await mirroredRow(watched: true);
        }
        final events = <WatchStateEvent>[];
        final subscription = WatchStateNotifier().forServer(other.serverId).listen(events.add);
        addTearDown(subscription.cancel);

        final replay = queue.syncPendingItems();
        await other.sent.future;
        expect(other.watched, ['film']);
        if (corrected) {
          final offline = OfflineWatchProvider(syncService: queue, downloadProvider: _NoDownloads());
          addTearDown(offline.dispose);
          final writer = WatchCopyWriter(manager, offline, null);
          expect(await writer.write(mirrorFilm('other'), watched: false), WatchCopyOutcome.written);
          expect(other.unwatched, ['film']);
          expect(await db.getPendingWatchActions(), isEmpty);
        }
        other.answer.complete();
        await replay;
        await pumpEventQueue();

        expect(events.single.isCopy, isTrue);
        expect(events.single.isNowWatched, !corrected);
        expect(await db.getPendingWatchActions(), isEmpty);
      });
    }
  }

  test('a replaced playback row stays silent after the final Plex mark', () async {
    final server = _DelayedPlex();
    manager.debugRegisterClientForTesting(server);
    final store = WatchStateStore();
    addTearDown(store.dispose);
    await db.upsertProgressAction(
      serverId: server.serverId,
      ratingKey: 'film',
      viewOffset: mirrorHour,
      duration: mirrorHour,
      shouldMarkWatched: true,
    );
    final replay = queue.syncPendingItems();
    await server.sent.future;
    await queue.queueMarkUnwatched(serverId: server.serverId, itemId: 'film');
    final replacement = (await db.getPendingWatchActions()).single;
    server.answer.complete();
    await replay;
    await pumpEventQueue();

    expect(store.patchForGlobalKey('other:film'), isNull);
    expect(await db.getPendingWatchActions(), [replacement]);
  });

  for (final copy in [false, true]) {
    test('an episode correction during the season read stops the unsent mark (copy: $copy)', () async {
      final reading = Completer<void>();
      final resume = Completer<void>();
      final server = _SeasonServer(
        MediaKind.season,
        beforeRead: () {
          reading.complete();
          return resume.future;
        },
      );
      manager.debugRegisterClientForTesting(server);
      final store = WatchStateStore();
      addTearDown(store.dispose);
      if (copy) {
        await queue.queueCopyMark(serverId: server.serverId, itemId: 'parent', watched: true, profileId: null);
      } else {
        await queue.queueMarkWatched(serverId: server.serverId, itemId: 'parent');
      }
      final replay = queue.syncPendingItems();
      await reading.future;
      final episode = server.itemFor('e3');
      expect(await WatchCopyWriter(manager, null, null).write(episode, watched: false), WatchCopyOutcome.written);
      resume.complete();
      await replay;
      await pumpEventQueue();

      expect(server.watched, isEmpty);
      expect(store.patchForItem(episode)?.isWatched, isFalse);
      expect(await db.getPendingWatchActions(), isEmpty);
    });
  }

  for (final result in ['403', 'pending then 403', 'success', 'success then 403']) {
    test('an offline episode survives an unconfirmed season correction: $result', () async {
      final reading = Completer<void>();
      final resume = Completer<void>();
      final sent = Completer<void>();
      final answer = Completer<void>();
      final server = _SeasonServer(
        MediaKind.season,
        beforeRead: () async {
          if (!reading.isCompleted) reading.complete();
          await resume.future;
        },
        beforeUnwatch: () {
          sent.complete();
          return answer.future;
        },
      );
      manager.debugRegisterClientForTesting(server);
      final store = WatchStateStore();
      addTearDown(store.dispose);
      final episode = server.itemFor('e3');
      final season = server.itemFor('parent');
      await queue.queueCopyMark(serverId: server.serverId, itemId: episode.id, watched: true, profileId: null);
      final original = (await db.getPendingWatchActions()).single;
      final replay = queue.syncPendingItems();
      await reading.future;
      if (result == 'success then 403') {
        expect(await WatchCopyWriter(manager, null, null).write(season, watched: true), WatchCopyOutcome.written);
      }
      final correction = WatchCopyWriter(manager, null, null).write(season, watched: false);
      await sent.future;
      if (result == 'pending then 403') {
        resume.complete();
        await replay;
        expect(server.watched, isEmpty);
        expect(await db.getPendingWatchActions(), [original]);
      }
      if (result == 'success') {
        answer.complete();
        expect(await correction, WatchCopyOutcome.written);
      } else {
        answer.completeError(MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 403));
        expect(await correction, WatchCopyOutcome.skipped);
      }
      if (!resume.isCompleted) resume.complete();
      await replay;
      await queue.syncPendingItems();
      await pumpEventQueue();

      final accepted = result.startsWith('success');
      expect(server.watched, [if (result == 'success then 403') season.id, if (!accepted) episode.id]);
      expect(store.patchForGlobalKey(episode.globalKey)?.isWatched, accepted ? isNull : isTrue);
      expect(await db.getPendingWatchActions(), isEmpty);
    });
  }

  for (final namedParent in [true, false]) {
    test('a missed read preserves only an uncertain row for retry (known parent: $namedParent)', () async {
      final reading = Completer<void>();
      final resume = Completer<void>();
      final server = _SeasonServer(
        MediaKind.season,
        beforeRead: () async {
          reading.complete();
          await resume.future;
          throw StateError('no metadata');
        },
      );
      manager.debugRegisterClientForTesting(server);
      final key = namedParent ? 'parent' : 'film';
      await queue.queueMarkWatched(serverId: server.serverId, itemId: key);
      final original = (await db.getPendingWatchActions()).single;
      final replay = queue.syncPendingItems();
      await reading.future;
      final writer = WatchCopyWriter(manager, null, null);
      final newer = server.itemFor(namedParent ? 'e3' : 'series');
      expect(await writer.write(newer, watched: false), WatchCopyOutcome.written);
      resume.complete();
      await replay;
      expect(server.watched, isEmpty);
      expect(await db.getPendingWatchActions(), [if (!namedParent) original]);

      final recovered = MirrorServer('other', item: namedParent ? server.itemFor(key) : mirrorFilm('other'));
      manager.debugRegisterClientForTesting(recovered);
      await queue.syncPendingItems();
      expect(recovered.watched, [if (!namedParent) 'film']);
      expect(await db.getPendingWatchActions(), isEmpty);
    });
  }

  for (final change in ['same series', 'different series', 'other profile', 'replacement']) {
    test('metadata recovery keeps the original season order: $change', () async {
      final reading = Completer<void>();
      final resume = Completer<void>();
      var missing = true;
      final server = _SeasonServer(
        MediaKind.season,
        beforeRead: () async {
          if (!missing) return;
          if (!reading.isCompleted) reading.complete();
          await resume.future;
          throw StateError('no metadata');
        },
      );
      manager.debugRegisterClientForTesting(server);
      final offline = OfflineWatchProvider(syncService: queue, downloadProvider: _NoDownloads());
      addTearDown(offline.dispose);
      queue.setActiveProfileId('adult');
      await queue.queueMarkWatched(serverId: server.serverId, itemId: 'parent');
      final original = (await db.getPendingWatchActions()).single;
      final replay = queue.syncPendingItems();
      await reading.future;
      final show = server.itemFor('series');
      final newer = change == 'different series' ? show.copyWith(id: 'another') : show;
      if (change == 'other profile') queue.setActiveProfileId('kid');
      expect(await WatchCopyWriter(manager, offline, null).write(newer, watched: false), WatchCopyOutcome.written);
      resume.complete();
      await replay;
      queue.setActiveProfileId('adult');
      expect(await db.getPendingWatchActions(), [original]);
      if (change == 'replacement') {
        await queue.queueMarkWatched(serverId: server.serverId, itemId: 'parent');
      }
      missing = false;
      await queue.syncPendingItems();
      expect(server.unwatched, [newer.id]);
      expect(server.watched, [if (change != 'same series') 'parent']);
      expect(await db.getPendingWatchActions(), isEmpty);
    });
  }

  for (final finished in [true, false]) {
    test('a series correction during Jellyfin start blocks only a completed stop (finished: $finished)', () async {
      final server = _DelayedStart();
      final episode = server.itemFor('e3');
      manager.debugRegisterClientForTesting(server);
      final store = WatchStateStore();
      addTearDown(store.dispose);
      await db.upsertProgressAction(
        serverId: server.serverId,
        ratingKey: episode.id,
        viewOffset: finished ? mirrorHour : 60000,
        duration: mirrorHour,
        shouldMarkWatched: finished,
      );
      final replay = queue.syncPendingItems();
      await server.sent.future;
      final writer = WatchCopyWriter(manager, null, null);
      expect(await writer.write(server.itemFor('parent'), watched: false), WatchCopyOutcome.written);
      server.answer.complete();
      await replay;
      await pumpEventQueue();

      expect(server.positions, [if (!finished) 60000]);
      expect(store.patchForItem(episode)?.isWatched, isFalse);
      expect(await db.getPendingWatchActions(), isEmpty);
    });
  }

  test('a pending series correction that returns 403 preserves an unsent Jellyfin stop', () async {
    final sent = Completer<void>();
    final answer = Completer<void>();
    final server = _DelayedStart(
      beforeUnwatch: () {
        sent.complete();
        return answer.future;
      },
    );
    manager.debugRegisterClientForTesting(server);
    await db.upsertProgressAction(
      serverId: server.serverId,
      ratingKey: 'e3',
      viewOffset: mirrorHour,
      duration: mirrorHour,
      shouldMarkWatched: true,
    );
    final original = (await db.getPendingWatchActions()).single;
    final replay = queue.syncPendingItems();
    await server.sent.future;
    final correction = WatchCopyWriter(manager, null, null).write(server.itemFor('parent'), watched: false);
    await sent.future;
    server.answer.complete();
    await pumpEventQueue();
    expect(server.positions, isEmpty);
    expect(await db.getPendingWatchActions(), [original]);
    answer.completeError(MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 403));
    expect(await correction, WatchCopyOutcome.skipped);
    await replay;
    await queue.syncPendingItems();
    expect(server.started, 1);
    expect(server.positions, [mirrorHour]);
    expect(await db.getPendingWatchActions(), isEmpty);
  });

  final tree = _SeasonServer(MediaKind.season);
  final season = tree.itemFor('parent');
  final show = tree.itemFor('series');
  final episode = tree.itemFor('e3');
  final local = _SeasonServer(MediaKind.season, backend: MediaBackend.local);
  for (final (label, older, newer, action, conflict) in [
    ('season then episode', season, episode, 'mark', true),
    ('series then episode', show, episode, 'mark', true),
    ('series then season', show, season, 'mark', true),
    ('season then series', season, show, 'mark', true),
    ('episode then series', episode, show, 'mark', true),
    ('finished copy then season', episode, season, 'copy', true),
    ('finished play then series', episode, show, 'play', true),
    ('missing playback metadata then series', episode, show, 'bare', true),
    ('missing playback metadata then season', episode, season, 'bare', true),
    ('missing playback metadata then sibling', episode, tree.itemFor('e4'), 'bare', false),
    ('different season', season, episode.copyWith(parentId: 'other-season'), 'mark', false),
    ('local season then episode', local.itemFor('parent'), local.itemFor('e3'), 'mark', false),
    ('local episode then series', local.itemFor('e3'), local.itemFor('series'), 'mark', false),
  ]) {
    test('delayed replay keeps the newer online choice: $label', () async {
      final server = _DelayedPlex(item: older, backend: older.backend, gone: action == 'bare');
      manager.debugRegisterClientForTesting(server);
      final store = WatchStateStore();
      addTearDown(store.dispose);
      final offline = OfflineWatchProvider(syncService: queue, downloadProvider: _NoDownloads());
      addTearDown(offline.dispose);
      if (action == 'mark') {
        await queue.queueCopyMark(serverId: server.serverId, itemId: older.id, watched: true, profileId: null);
      } else {
        await db.upsertProgressAction(
          serverId: server.serverId,
          ratingKey: older.id,
          viewOffset: mirrorHour,
          duration: mirrorHour,
          shouldMarkWatched: true,
          actionType: action == 'copy' ? OfflineActionType.mirroredProgress : OfflineActionType.progress,
        );
      }
      final original = (await db.getPendingWatchActions()).single;
      final replay = queue.syncPendingItems();
      await server.sent.future;
      expect(server.watched, [older.id]);
      expect(await WatchCopyWriter(manager, offline, null).write(newer, watched: false), WatchCopyOutcome.written);
      await pumpEventQueue();
      expect(server.unwatched, [newer.id]);
      expect(store.patchForItem(newer)?.isWatched, isFalse);
      expect(await db.getPendingWatchActions(), [original]);

      server.answer.complete();
      await replay;
      await pumpEventQueue();

      expect(store.patchForItem(newer)?.isWatched, isFalse);
      expect(store.patchForGlobalKey(older.globalKey)?.isWatched, conflict ? isNull : isTrue);
      expect(store.apply(older).isWatched, !conflict);
      expect(await db.getPendingWatchActions(), isEmpty);
    });
  }

  test('a switch during the start of an own row sends no stop under the next token', () async {
    queue.setActiveProfileId('adult');
    late MirrorServer other;
    other = MirrorServer(
      'other',
      onStart: () {
        other.token = 'kid';
        queue.setActiveProfileId('kid');
      },
    );
    manager.debugRegisterClientForTesting(other);
    await db.upsertProgressAction(
      profileId: 'adult',
      serverId: ServerId('other'),
      ratingKey: 'film',
      viewOffset: 60000,
      duration: mirrorHour,
      shouldMarkWatched: false,
    );

    await queue.syncPendingItems();

    expect(other.tokens, isNot(contains('kid')));
    expect(await db.getLatestWatchAction('other:film'), isNotNull);
  });

  group('a mark held for a copy', () {
    final afterTheMark = DateTime(2100).millisecondsSinceEpoch ~/ 1000;

    Future<void> heldMark({required bool watched, String? profileId}) => queue.queueCopyMark(
      serverId: ServerId('other'),
      itemId: 'film',
      watched: watched,
      profileId: profileId ?? queue.activeProfileId,
    );

    for (final watched in const [true, false]) {
      test('stays away from a copy viewed after the mark (watched: $watched)', () async {
        final other = MirrorServer(
          'other',
          item: mirrorFilm('other').copyWith(lastViewedAt: afterTheMark, viewOffsetMs: 3000000),
          backend: MediaBackend.jellyfin,
        );
        manager.debugRegisterClientForTesting(other);
        await heldMark(watched: watched);

        await queue.syncPendingItems();

        expect(other.tokens, isEmpty, reason: 'nothing was sent');
        expect(other.position, 3000000);
        expect(await queue.getPendingSyncCount(), 0);
      });

      test('lands on a copy last viewed before the mark (watched: $watched)', () async {
        final other = MirrorServer(
          'other',
          item: mirrorFilm('other').copyWith(lastViewedAt: 1000),
          backend: MediaBackend.jellyfin,
        );
        manager.debugRegisterClientForTesting(other);
        await heldMark(watched: watched);

        await queue.syncPendingItems();

        expect(watched ? other.watched : other.unwatched, ['film']);
        expect(await queue.getPendingSyncCount(), 0);
      });

      test('stays in the queue when the read has no answer (watched: $watched)', () async {
        final other = MirrorServer('other', onRead: () => throw StateError('offline'));
        manager.debugRegisterClientForTesting(other);
        await heldMark(watched: watched);

        await queue.syncPendingItems();

        expect(other.tokens, isEmpty);
        expect((await db.getLatestWatchAction('other:film'))?.syncAttempts, 1);
      });

      test('ends when the server says the copy is gone (watched: $watched)', () async {
        final other = MirrorServer('other', gone: true);
        manager.debugRegisterClientForTesting(other);
        await heldMark(watched: watched);

        await queue.syncPendingItems();

        expect(other.tokens, isEmpty);
        expect(await queue.getPendingSyncCount(), 0);
      });
    }

    for (final kind in const [MediaKind.season, MediaKind.show]) {
      for (final watched in const [true, false]) {
        test('on a ${kind.id} lands after an episode came back and moved its aggregate (watched: $watched)', () async {
          final server = _SeasonServer(kind);
          manager.debugRegisterClientForTesting(server);
          await queue.queueMirroredProgress(
            serverId: ServerId('other'),
            itemId: 'e3',
            viewOffset: mirrorHour,
            duration: mirrorHour,
            watched: true,
            profileId: queue.activeProfileId,
          );
          await queue.queueCopyMark(
            serverId: ServerId('other'),
            itemId: 'parent',
            watched: watched,
            profileId: queue.activeProfileId,
          );

          await queue.syncPendingItems();

          expect(server.watched, contains('e3'), reason: 'the episode came first and moved the aggregate');
          expect(watched ? server.watched : server.unwatched, contains('parent'));
          expect(await queue.getPendingSyncCount(), 0);
        });
      }
    }

    test('on an episode keeps the check: that lastViewedAt is its own', () async {
      final other = MirrorServer(
        'other',
        item: mirrorFilm('other').copyWith(kind: MediaKind.episode, lastViewedAt: afterTheMark),
      );
      manager.debugRegisterClientForTesting(other);
      await heldMark(watched: false);

      await queue.syncPendingItems();

      expect(other.tokens, isEmpty);
      expect(await queue.getPendingSyncCount(), 0);
    });

    test('a read that outlasts a profile switch sends nothing under the next token', () async {
      queue.setActiveProfileId('adult');
      late MirrorServer other;
      other = MirrorServer(
        'other',
        gone: true,
        onRead: () {
          other.token = 'kid';
          queue.setActiveProfileId('kid');
        },
      );
      manager.debugRegisterClientForTesting(other);
      await heldMark(watched: true, profileId: 'adult');

      await queue.syncPendingItems();

      expect(other.tokens, isEmpty);
      final row = await db.getLatestWatchAction('other:film');
      expect(row?.profileId, 'adult', reason: 'a 404 for the next account says nothing about this one');
      expect(row?.syncAttempts, 0);
    });
  });

  group('a viewing holds the title', () {
    test('a position is gone: what that viewing reports is newer', () async {
      final other = MirrorServer('other', holdsTitle: true);
      manager.debugRegisterClientForTesting(other);
      await mirroredRow();

      await queue.syncPendingItems();

      expect(other.tokens, ['adult'], reason: 'it was asked, and it said no');
      expect(await queue.getPendingSyncCount(), 0);
    });

    test('a finished viewing waits for its turn', () async {
      manager.debugRegisterClientForTesting(MirrorServer('other', holdsTitle: true));
      await mirroredRow(watched: true);

      await queue.syncPendingItems();

      expect((await db.getLatestWatchAction('other:film'))?.syncAttempts, 1);
    });
  });

  group('a bind that is running', () {
    Future<void> rowFor(String server) => queue.queueMirroredProgress(
      serverId: ServerId(server),
      itemId: 'film',
      viewOffset: 60000,
      duration: mirrorHour,
      watched: false,
      profileId: queue.activeProfileId,
    );

    Future<void> untilQuiet() async {
      await pumpEventQueue();
      while (queue.isSyncing) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
    }

    test('sends nothing: the clients and their rights are still those of the last profile', () async {
      final other = MirrorServer('other');
      manager.debugRegisterClientForTesting(other);
      await rowFor('other');
      queue.isProfileBinding = () => true;

      await queue.syncPendingItems();

      expect(other.tokens, isEmpty);
      expect((await db.getLatestWatchAction('other:film'))?.syncAttempts, 0, reason: 'nothing went wrong with the row');
    });

    test('holds a row of the source itself too', () async {
      final other = MirrorServer('other');
      manager.debugRegisterClientForTesting(other);
      await ownRow();
      queue.isProfileBinding = () => true;

      await queue.syncPendingItems();

      expect(other.tokens, isEmpty);
      expect((await db.getLatestWatchAction('other:film'))?.syncAttempts, 0);
    });

    test('stops a pass that was running: the row on the line and the one after it stay', () async {
      var binding = false;
      final other = MirrorServer('other', onRead: () => binding = true);
      final third = MirrorServer('third');
      manager
        ..debugRegisterClientForTesting(other)
        ..debugRegisterClientForTesting(third);
      await rowFor('other');
      await rowFor('third');
      queue.isProfileBinding = () => binding;

      await queue.syncPendingItems();

      expect(other.tokens, isEmpty);
      expect(third.tokens, isEmpty);
      expect(await queue.getPendingSyncCount(), 2);
    });

    test('is followed by a pass of its own: the startup sync runs only once', () async {
      var binding = true;
      final other = MirrorServer('other');
      manager.debugRegisterClientForTesting(other);
      await rowFor('other');
      queue.isProfileBinding = () => binding;
      await queue.syncPendingItems();

      binding = false;
      queue.setActiveProfileId(queue.activeProfileId);
      await untilQuiet();

      expect(other.positions, [60000]);
      expect(await queue.getPendingSyncCount(), 0);
    });

    test('that caught the last row on the line brings that row back too', () async {
      var binding = false;
      var reads = 0;
      final other = MirrorServer('other', onRead: () => binding = reads++ == 0);
      manager.debugRegisterClientForTesting(other);
      await rowFor('other');
      queue.isProfileBinding = () => binding;
      await queue.syncPendingItems();
      expect(other.tokens, isEmpty);

      binding = false;
      queue.setActiveProfileId(queue.activeProfileId);
      await untilQuiet();

      expect(other.positions, [60000]);
      expect(await queue.getPendingSyncCount(), 0);
    });

    test('that is still running keeps the follow-up pass away', () async {
      final other = MirrorServer('other');
      manager.debugRegisterClientForTesting(other);
      await rowFor('other');
      queue.isProfileBinding = () => true;
      await queue.syncPendingItems();

      queue.setActiveProfileId(queue.activeProfileId);
      await untilQuiet();

      expect(other.tokens, isEmpty);
    });

    test('a new profile on the service starts no pass when no bind stopped one', () async {
      final other = MirrorServer('other');
      manager.debugRegisterClientForTesting(other);
      await rowFor('other');
      queue.isProfileBinding = () => false;

      queue.setActiveProfileId(queue.activeProfileId);
      await untilQuiet();

      expect(other.tokens, isEmpty);
    });
  });

  group('a bind that failed', () {
    late ActiveProfileProvider active;

    Future<void> rowFor(String server) => queue.queueMirroredProgress(
      serverId: ServerId(server),
      itemId: 'film',
      viewOffset: 60000,
      duration: mirrorHour,
      watched: false,
      profileId: queue.activeProfileId,
    );

    Future<void> untilQuiet() async {
      await pumpEventQueue();
      while (queue.isSyncing) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
    }

    void bindFinishes({required bool success}) => active
      ..markBindingStarted()
      ..markBindingFinished(success: success);

    /// What the provider tree does when the bind notifies.
    void providerTreeHearsIt() => queue.setActiveProfileId(queue.activeProfileId);

    setUp(() async {
      final connections = ConnectionRegistry(db);
      final plexHome = PlexHomeService(
        connections: connections,
        profileConnections: ProfileConnectionRegistry(db),
        storage: await StorageService.getInstance(),
        plexHomeUserFetcher: (_) async => const [],
      );
      active = ActiveProfileProvider(registry: ProfileRegistry(db), plexHome: plexHome, connections: connections);
      addTearDown(() async {
        await active.resetForTesting();
        active.dispose();
        await plexHome.dispose();
      });
      queue.isProfileBinding = () => active.isBinding || !active.lastBindingSucceeded;
    });

    test('counts as a running one where the service is wired up', () {
      expect(
        File('lib/main.dart').readAsStringSync().replaceAll(RegExp(r'\s+'), ' '),
        contains('isProfileBinding = () => activeProfile.isBinding || !activeProfile.lastBindingSucceeded;'),
      );
    });

    test('sends nothing under the merged rights of the last profile', () async {
      final other = MirrorServer('other');
      manager.debugRegisterClientForTesting(other);
      await rowFor('other');
      bindFinishes(success: false);

      await queue.syncPendingItems();

      expect(other.tokens, isEmpty);
      expect((await db.getLatestWatchAction('other:film'))?.syncAttempts, 0);
    });

    test('drops no row for a server whose owner it cannot know yet', () async {
      manager.debugRegisterClientForTesting(MirrorServer('friend'));
      await rowFor('friend');
      bindFinishes(success: false);

      await queue.syncPendingItems();

      expect(await db.getLatestWatchAction('friend:film'), isNotNull);
    });

    test('hands a stopped pass to the next bind that succeeds: no row stays behind', () async {
      final other = MirrorServer('other');
      manager.debugRegisterClientForTesting(other);
      await rowFor('other');
      bindFinishes(success: false);
      await queue.syncPendingItems();

      bindFinishes(success: true);
      providerTreeHearsIt();
      await untilQuiet();

      expect(other.positions, [60000]);
      expect(await queue.getPendingSyncCount(), 0);
    });

    test('keeps holding through a second bind that fails, and lets go after the third', () async {
      final other = MirrorServer('other');
      manager.debugRegisterClientForTesting(other);
      await rowFor('other');
      bindFinishes(success: false);
      await queue.syncPendingItems();

      bindFinishes(success: false);
      providerTreeHearsIt();
      await untilQuiet();
      expect(other.tokens, isEmpty);

      bindFinishes(success: true);
      providerTreeHearsIt();
      await untilQuiet();
      expect(other.positions, [60000]);
    });

    test('leaves a pass that starts after a good bind alone, also when none was stopped', () async {
      final other = MirrorServer('other');
      manager.debugRegisterClientForTesting(other);
      await rowFor('other');
      bindFinishes(success: false);
      bindFinishes(success: true);

      await queue.syncPendingItems();

      expect(other.positions, [60000]);
    });
  });

  group('a server that is not connected', () {
    test('keeps its row until a client can say whose server it is', () async {
      await mirroredRow();

      await queue.syncPendingItems();

      expect(await queue.getPendingSyncCount(), 1);
    });

    test('during a bind a row is passed over: the rights of the last profile still stand', () async {
      await queue.queueMirroredProgress(
        serverId: ServerId('friend'),
        itemId: 'film',
        viewOffset: 60000,
        duration: mirrorHour,
        watched: false,
        profileId: queue.activeProfileId,
      );
      manager.debugRegisterClientForTesting(MirrorServer('friend'));
      queue.isProfileBinding = () => true;

      await queue.syncPendingItems();

      expect(await db.getLatestWatchAction('friend:film'), isNotNull);
    });

    test('a row for a server that turns out to be someone else\'s is dropped', () async {
      await queue.queueMirroredProgress(
        serverId: ServerId('friend'),
        itemId: 'film',
        viewOffset: 60000,
        duration: mirrorHour,
        watched: false,
        profileId: queue.activeProfileId,
      );
      final friend = MirrorServer('friend');
      manager.debugRegisterClientForTesting(friend);

      await queue.syncPendingItems();

      expect(friend.tokens, isEmpty);
      expect(await db.getLatestWatchAction('friend:film'), isNull);
    });
  });
}
