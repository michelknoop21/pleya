import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'package:pleya/media/ids.dart';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/database/download_operations.dart';
import 'package:pleya/exceptions/media_server_exceptions.dart';
import 'package:pleya/media/download_resolution.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/models/download_models.dart';
import 'package:pleya/models/plex/plex_config.dart';
import 'package:pleya/profiles/profile.dart';
import 'package:pleya/profiles/profile_registry.dart';
import 'package:pleya/services/offline_mode_source.dart';
import 'package:pleya/services/download_artwork_helpers.dart';
import 'package:pleya/services/download_artwork_service.dart';
import 'package:pleya/services/download_manager_service.dart';
import 'package:pleya/services/download_storage_service.dart';
import 'package:pleya/services/download_task_records.dart';
import 'package:pleya/services/jellyfin_api_cache.dart';
import 'package:pleya/services/jellyfin_client.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/plex_client.dart';
import 'package:pleya/services/pleya_server_client.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/utils/media_server_http_client.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import '../pleya_server/pleya_fake_server.dart';
import '../test_helpers/prefs.dart';

void main() {
  group('downloadExtensionFromUrl', () {
    test('uses path extension when present', () {
      expect(downloadExtensionFromUrl('https://example.com/movie.mkv?Container=mp4'), 'mkv');
    });

    test('uses Jellyfin Container query parameter when path has no extension', () {
      expect(downloadExtensionFromUrl('https://example.com/Videos/item/stream?Static=true&Container=mkv'), 'mkv');
    });

    test('normalizes and sanitizes container extensions', () {
      expect(downloadExtensionFromUrl('https://example.com/Videos/item/stream?Container=MKV,MP4'), 'mkv');
      expect(downloadExtensionFromUrl('https://example.com/Videos/item/stream?Container=../bad'), isNull);
    });
  });

  group('artworkStorageKey', () {
    test('removes Jellyfin api_key from persisted artwork keys', () {
      final url = 'https://jf.example/Items/item-1/Images/Primary?tag=abc&api_key=secret-token';

      expect(artworkStorageKey(url), 'https://jf.example/Items/item-1/Images/Primary?tag=abc');
      expect(buildArtworkSpecs(_movie(thumbPath: url), (path) => path).single.localKey, isNot(contains('api_key')));
    });

    test('removes X-Plex-Token, including inside the encoded url= param', () {
      String plexUrl(String token) {
        final encoded = Uri.encodeComponent('/library/metadata/1/thumb?X-Plex-Token=$token');
        return 'https://plex.example/photo/:/transcode?width=300&height=450&minSize=1&upscale=1&url=$encoded&X-Plex-Token=$token';
      }

      final key = artworkStorageKey(plexUrl('token-a'));
      expect(key, isNot(contains('token-a')));
      expect(key, artworkStorageKey(plexUrl('token-b')));
      expect(key, contains('width=300'));
    });

    test('different paths keep different keys', () {
      expect(
        artworkStorageKey('https://jf.example/Items/a/Images/Primary?api_key=t'),
        isNot(artworkStorageKey('https://jf.example/Items/b/Images/Primary?api_key=t')),
      );
    });
  });

  group('lookupMetadata', () {
    test('falls back from active Jellyfin scope to the download row scope', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      PlexApiCache.initialize(db);
      JellyfinApiCache.initialize(db);
      addTearDown(db.close);

      await db
          .into(db.connections)
          .insert(
            ConnectionsCompanion.insert(
              id: 'jf-machine/user-a',
              kind: 'jellyfin',
              displayName: 'User A · Jellyfin',
              configJson: jsonEncode({
                'baseUrl': 'https://jf.example',
                'serverName': 'Jellyfin',
                'serverMachineId': 'jf-machine',
                'userId': 'user-a',
                'userName': 'User A',
                'accessToken': 'token-a',
                'deviceId': 'device-a',
              }),
              createdAt: DateTime.now().millisecondsSinceEpoch,
            ),
          );
      await db
          .into(db.downloadedMedia)
          .insert(
            DownloadedMediaCompanion.insert(
              serverId: ServerId('jf-machine'),
              clientScopeId: const Value('jf-machine/user-a'),
              ratingKey: 'item-1',
              globalKey: 'jf-machine:item-1',
              type: 'movie',
              status: DownloadStatus.completed.index,
            ),
          );
      await db
          .into(db.apiCache)
          .insert(
            ApiCacheCompanion.insert(
              cacheKey: 'jf-machine/user-a:/Users/user-a/Items/item-1',
              data: jsonEncode({'Id': 'item-1', 'Type': 'Movie', 'Name': 'Cached for User A'}),
              pinned: const Value(true),
            ),
          );

      final manager = DownloadManagerService(
        database: db,
        storageService: DownloadStorageService.instance,
        clientResolver: (serverId, {clientScopeId}) {
          return _ScopedJellyfinClient(
            serverId: ServerId(serverId),
            scopedServerId: clientScopeId ?? 'jf-machine/user-b',
          );
        },
      );

      final item = await manager.lookupMetadata(ServerId('jf-machine'), 'item-1', preferActiveScope: true);

      expect(item?.title, 'Cached for User A');
      expect(item?.serverId, 'jf-machine');
    });

    test('SAF recovery resolves show year from cached show metadata', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      PlexApiCache.initialize(db);
      JellyfinApiCache.initialize(db);
      addTearDown(db.close);

      await PlexApiCache.instance.put(ServerId('srv-1'), '/library/metadata/show-1', {
        'MediaContainer': {
          'Metadata': [
            {'ratingKey': 'show-1', 'type': 'show', 'title': 'The Show', 'year': 2008},
          ],
        },
      });

      final manager = DownloadManagerService(
        database: db,
        storageService: DownloadStorageService.instance,
        clientResolver: (serverId, {clientScopeId}) => null,
      );
      final year = await manager.debugResolveSafRecoveryShowYear(
        MediaItem(
          id: 'ep-1',
          backend: MediaBackend.plex,
          kind: MediaKind.episode,
          serverId: ServerId('srv-1'),
          title: 'Episode from 2010',
          year: 2010,
          grandparentId: 'show-1',
          grandparentTitle: 'The Show',
          parentIndex: 1,
          index: 1,
        ),
      );

      expect(year, 2008);
    });

    test('Jellyfin offline pinning keeps media segment cache rows with metadata', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      PlexApiCache.initialize(db);
      JellyfinApiCache.initialize(db);
      addTearDown(db.close);

      await JellyfinApiCache.instance.put(ServerId('jf-machine/user-a'), '/Users/user-a/Items/item-1', {
        'Id': 'item-1',
        'Type': 'Episode',
        'Name': 'Episode',
      });
      await JellyfinApiCache.instance.put(ServerId('jf-machine/user-a'), '/MediaSegments/item-1', {
        'Items': [
          {'Type': 'Intro', 'StartTicks': 10000000, 'EndTicks': 20000000},
        ],
      });

      await JellyfinApiCache.instance.pinForOffline(ServerId('jf-machine/user-a'), 'item-1');

      expect(await JellyfinApiCache.instance.isPinned(ServerId('jf-machine/user-a'), '/MediaSegments/item-1'), isTrue);

      await JellyfinApiCache.instance.deleteForItem(ServerId('jf-machine/user-a'), 'item-1');

      expect(await JellyfinApiCache.instance.get(ServerId('jf-machine/user-a'), '/Users/user-a/Items/item-1'), isNull);
      expect(await JellyfinApiCache.instance.get(ServerId('jf-machine/user-a'), '/MediaSegments/item-1'), isNull);
    });

    test('artwork repair fetches full parent metadata and backfills thumb path', () async {
      resetSharedPreferencesForTest();
      SettingsService.resetForTesting();
      DownloadStorageService.resetForTesting();
      final tmpRoot = await Directory.systemTemp.createTemp('download_manager_artwork_repair_test_');
      PathProviderPlatform.instance = _FakePathProvider(tmpRoot);
      addTearDown(() async {
        DownloadStorageService.resetForTesting();
        SettingsService.resetForTesting();
        if (await tmpRoot.exists()) await tmpRoot.delete(recursive: true);
      });

      final settings = await SettingsService.getInstance();
      final storage = DownloadStorageService.instance;
      await storage.initialize(settings);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      PlexApiCache.initialize(db);
      JellyfinApiCache.initialize(db);
      addTearDown(db.close);

      await db
          .into(db.downloadedMedia)
          .insert(
            DownloadedMediaCompanion.insert(
              serverId: ServerId('srv'),
              ratingKey: 'ep-1',
              globalKey: 'srv:ep-1',
              type: 'episode',
              parentRatingKey: const Value('season-1'),
              grandparentRatingKey: const Value('show-1'),
              status: DownloadStatus.completed.index,
            ),
          );
      await PlexApiCache.instance.put(ServerId('srv'), '/library/metadata/ep-1', {
        'MediaContainer': {
          'Metadata': [
            {
              'ratingKey': 'ep-1',
              'type': 'episode',
              'title': 'Episode',
              'thumb': '/ep-thumb',
              'parentRatingKey': 'season-1',
              'parentTitle': 'Season 1',
              'parentIndex': 1,
              'grandparentRatingKey': 'show-1',
              'grandparentTitle': 'Show',
            },
          ],
        },
      });
      await PlexApiCache.instance.put(ServerId('srv'), '/library/metadata/show-1', {
        'MediaContainer': {
          'Metadata': [
            {'ratingKey': 'show-1', 'type': 'show', 'title': 'Show', 'thumb': '/show-thumb'},
          ],
        },
      });

      final client = _ArtworkRepairClient(
        serverId: ServerId('srv'),
        items: {
          'show-1': MediaItem(
            id: 'show-1',
            backend: MediaBackend.plex,
            kind: MediaKind.show,
            serverId: ServerId('srv'),
            title: 'Show',
            thumbPath: '/show-thumb',
            clearLogoPath: '/show-logo',
            artPath: '/show-art',
            backgroundSquarePath: '/show-square',
          ),
        },
      );
      final manager = DownloadManagerService(
        database: db,
        storageService: storage,
        clientResolver: (serverId, {clientScopeId}) => client,
        http: MediaServerHttpClient(client: _FakeHttpClient(200, utf8.encode('image bytes'))),
      );

      await manager.repairMissingArtworkForDownloads();

      expect(client.fetchCounts['show-1'], isNotNull);
      expect(client.fetchCounts['show-1']!, greaterThan(0));
      final logoPath = DownloadArtworkService.localPathSync(storage, ServerId('srv'), '/show-logo');
      expect(logoPath, isNotNull);
      expect(File(logoPath!).existsSync(), isTrue);
      final row = await db.getDownloadedMedia('srv:ep-1');
      expect(row?.thumbPath, artworkStorageKey('/ep-thumb'));
    });
  });

  group('task session validation', () {
    test('ignores progress from stale native task ids', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      const globalKey = 'srv:item-1';
      await db.insertDownload(
        serverId: ServerId('srv'),
        ratingKey: 'item-1',
        globalKey: globalKey,
        type: 'movie',
        status: DownloadStatus.downloading.index,
      );
      await db.updateBgTaskId(globalKey, 'current-task');

      final manager = DownloadManagerService(
        database: db,
        storageService: DownloadStorageService.instance,
        clientResolver: (serverId, {clientScopeId}) => null,
        downloadsSupportedOverride: false,
      );
      addTearDown(manager.dispose);
      final events = <DownloadProgress>[];
      final sub = manager.progressStream.listen(events.add);
      addTearDown(sub.cancel);

      await manager.debugHandleTaskProgress(TaskProgressUpdate(_downloadTask('stale-task', globalKey), 0.5, 1000));
      await Future<void>.delayed(Duration.zero);
      expect(events, isEmpty);

      await manager.debugHandleTaskProgress(TaskProgressUpdate(_downloadTask('current-task', globalKey), 0.5, 1000));
      await Future<void>.delayed(Duration.zero);

      expect(events, hasLength(1));
      expect(events.single.globalKey, globalKey);
      expect(events.single.progress, 50);
    });

    test('ignores terminal status from stale native task ids', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      const globalKey = 'srv:item-1';
      await db.insertDownload(
        serverId: ServerId('srv'),
        ratingKey: 'item-1',
        globalKey: globalKey,
        type: 'movie',
        status: DownloadStatus.downloading.index,
      );
      await db.updateBgTaskId(globalKey, 'current-task');

      final manager = DownloadManagerService(
        database: db,
        storageService: DownloadStorageService.instance,
        clientResolver: (serverId, {clientScopeId}) => null,
        downloadsSupportedOverride: false,
      );
      addTearDown(manager.dispose);

      await manager.debugHandleTaskStatus(TaskStatusUpdate(_downloadTask('stale-task', globalKey), TaskStatus.failed));

      final row = await db.getDownloadedMedia(globalKey);
      expect(row?.status, DownloadStatus.downloading.index);
      expect(row?.errorMessage, isNull);
      expect(row?.bgTaskId, 'current-task');
    });

    test('requeues current system cancel without in-memory context', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      const globalKey = 'srv:item-1';
      await db.insertDownload(
        serverId: ServerId('srv'),
        ratingKey: 'item-1',
        globalKey: globalKey,
        type: 'movie',
        status: DownloadStatus.downloading.index,
      );
      await db.updateBgTaskId(globalKey, 'current-task');

      final manager = DownloadManagerService(
        database: db,
        storageService: DownloadStorageService.instance,
        clientResolver: (serverId, {clientScopeId}) =>
            _ScopedJellyfinClient(serverId: ServerId('srv'), scopedServerId: 'srv'),
        downloadsSupportedOverride: false,
      );
      addTearDown(manager.dispose);

      await manager.debugHandleTaskStatus(
        TaskStatusUpdate(_downloadTask('current-task', globalKey), TaskStatus.canceled),
      );

      final row = await db.getDownloadedMedia(globalKey);
      expect(row?.status, DownloadStatus.queued.index);
      expect(row?.bgTaskId, isNull);
      expect((await db.getNextQueueItem())?.mediaGlobalKey, globalKey);
    });
  });

  group('resume handling', () {
    test('failed native resume leaves paused row paused', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      const globalKey = 'srv:item-1';
      await db.insertDownload(
        serverId: ServerId('srv'),
        ratingKey: 'item-1',
        globalKey: globalKey,
        type: 'movie',
        status: DownloadStatus.paused.index,
      );
      await db.updateBgTaskId(globalKey, 'current-task');

      final manager = DownloadManagerService(
        database: db,
        storageService: DownloadStorageService.instance,
        clientResolver: (serverId, {clientScopeId}) => null,
        downloadsSupportedOverride: false,
      );
      addTearDown(manager.dispose);

      final resumed = await manager.debugTryResumeNativeTask(
        globalKey,
        'current-task',
        taskForId: (_) async => _downloadTask('current-task', globalKey),
        resumeTask: (_) async => false,
      );

      final row = await db.getDownloadedMedia(globalKey);
      expect(resumed, isFalse);
      expect(row?.status, DownloadStatus.paused.index);
      expect(row?.bgTaskId, 'current-task');
    });

    test('successful native resume transitions to downloading', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      const globalKey = 'srv:item-1';
      await db.insertDownload(
        serverId: ServerId('srv'),
        ratingKey: 'item-1',
        globalKey: globalKey,
        type: 'movie',
        status: DownloadStatus.paused.index,
      );
      await db.updateBgTaskId(globalKey, 'current-task');

      final manager = DownloadManagerService(
        database: db,
        storageService: DownloadStorageService.instance,
        clientResolver: (serverId, {clientScopeId}) => null,
        downloadsSupportedOverride: false,
      );
      addTearDown(manager.dispose);

      final resumed = await manager.debugTryResumeNativeTask(
        globalKey,
        'current-task',
        taskForId: (_) async => _downloadTask('current-task', globalKey),
        resumeTask: (_) async => true,
      );

      final row = await db.getDownloadedMedia(globalKey);
      expect(resumed, isTrue);
      expect(row?.status, DownloadStatus.downloading.index);
      expect(row?.bgTaskId, 'current-task');
    });

    test('system pause parks the row without discarding resume state', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      const globalKey = 'srv:item-1';
      await db.insertDownload(
        serverId: ServerId('srv'),
        ratingKey: 'item-1',
        globalKey: globalKey,
        type: 'movie',
        status: DownloadStatus.downloading.index,
      );
      await db.updateBgTaskId(globalKey, 'current-task');
      await db.updateDownloadProgress(globalKey, 42, 420, 1000);
      await db.addToQueue(mediaGlobalKey: globalKey);

      final manager = DownloadManagerService(
        database: db,
        storageService: DownloadStorageService.instance,
        clientResolver: (serverId, {clientScopeId}) => null,
        downloadsSupportedOverride: false,
      );
      addTearDown(manager.dispose);

      final emitted = <DownloadProgress>[];
      final sub = manager.progressStream.listen(emitted.add);
      addTearDown(sub.cancel);

      await manager.debugHandleTaskStatus(
        TaskStatusUpdate(_downloadTask('current-task', globalKey), TaskStatus.paused),
      );

      // The UI needs the flag to say "waiting for network" instead of "paused".
      expect(emitted.last.status, DownloadStatus.paused);
      expect(emitted.last.autoPaused, isTrue);
      expect(emitted.last.progress, 42);

      final row = await db.getDownloadedMedia(globalKey);
      expect(row?.status, DownloadStatus.paused.index);
      expect(row?.autoPaused, isTrue);
      expect(row?.bgTaskId, 'current-task');
      expect(row?.progress, 42);
      expect(row?.downloadedBytes, 420);
      expect(await db.getNextQueueItem(), isNull);
    });

    test('network failure auto-pauses instead of failing permanently', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      const globalKey = 'srv:item-1';
      await db.insertDownload(
        serverId: ServerId('srv'),
        ratingKey: 'item-1',
        globalKey: globalKey,
        type: 'movie',
        status: DownloadStatus.downloading.index,
      );
      await db.updateBgTaskId(globalKey, 'current-task');
      await db.updateDownloadProgress(globalKey, 42, 420, 1000);

      final manager = DownloadManagerService(
        database: db,
        storageService: DownloadStorageService.instance,
        clientResolver: (serverId, {clientScopeId}) => null,
        downloadsSupportedOverride: false,
      );
      addTearDown(manager.dispose);

      await manager.debugHandleTaskStatus(
        TaskStatusUpdate(
          _downloadTask('current-task', globalKey),
          TaskStatus.failed,
          TaskConnectionException('Unable to resolve host "plex.example"'),
        ),
      );

      final row = await db.getDownloadedMedia(globalKey);
      expect(row?.status, DownloadStatus.paused.index);
      expect(row?.autoPaused, isTrue);
      expect(row?.bgTaskId, 'current-task');
      expect(row?.progress, 42);
      // No retry budget consumed — the download is waiting, not failing.
      expect(row?.retryCount, 0);
      expect(row?.errorMessage, isNull);
    });

    test('auto-retry delay backs off per attempt and then plateaus', () {
      expect(DownloadManagerService.autoRetryDelayFor(0), const Duration(seconds: 30));
      expect(DownloadManagerService.autoRetryDelayFor(1), const Duration(minutes: 2));
      expect(DownloadManagerService.autoRetryDelayFor(2), const Duration(minutes: 5));
      expect(DownloadManagerService.autoRetryDelayFor(9), const Duration(minutes: 5));
    });

    test('auto-paused rows are re-queued when no resume data survives', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      const globalKey = 'srv:item-1';
      await db.insertDownload(
        serverId: ServerId('srv'),
        ratingKey: 'item-1',
        globalKey: globalKey,
        type: 'movie',
        status: DownloadStatus.paused.index,
      );
      await db.setAutoPaused(globalKey, true);

      final manager = DownloadManagerService(
        database: db,
        storageService: DownloadStorageService.instance,
        clientResolver: (serverId, {clientScopeId}) =>
            _ScopedJellyfinClient(serverId: ServerId('srv'), scopedServerId: 'srv'),
        downloadsSupportedOverride: false,
      );
      addTearDown(manager.dispose);

      await manager.debugResumeAutoPausedDownloads();

      final row = await db.getDownloadedMedia(globalKey);
      expect(row?.status, DownloadStatus.queued.index);
      expect(row?.autoPaused, isFalse);
      expect((await db.getNextQueueItem())?.mediaGlobalKey, globalKey);
    });
  });

  // The downloader's record of a task holds the stream URL, and with it the
  // account token. It must not outlive the task.
  group('finished task records', () {
    late AppDatabase db;
    late List<String> deleted;
    late DownloadManagerService manager;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      deleted = [];
      await db.insertDownload(
        serverId: ServerId('srv'),
        ratingKey: 'item-1',
        globalKey: 'srv:item-1',
        type: 'movie',
        status: DownloadStatus.downloading.index,
      );
      await db.updateBgTaskId('srv:item-1', 'current-task');
      manager = DownloadManagerService(
        database: db,
        storageService: DownloadStorageService.instance,
        clientResolver: (serverId, {clientScopeId}) => null,
        downloadsSupportedOverride: true,
        taskRecords: DownloadTaskRecords(
          allRecords: (group) async => [],
          deleteRecords: (ids) async => deleted.addAll(ids),
        ),
      );
      addTearDown(manager.dispose);
    });

    test('a task whose update is ignored as stale leaves no record', () async {
      await manager.debugHandleTaskStatus(
        TaskStatusUpdate(_downloadTask('stale-task', 'srv:item-1'), TaskStatus.canceled),
      );

      expect(deleted, ['stale-task']);
    });

    test('nor does a task of a download that is gone', () async {
      await manager.debugHandleTaskStatus(
        TaskStatusUpdate(_downloadTask('orphan-task', 'srv:never-queued'), TaskStatus.complete),
      );

      expect(deleted, ['orphan-task']);
    });

    test('nor does a task that ends after the service was disposed', () async {
      manager.dispose();

      await manager.debugHandleTaskStatus(
        TaskStatusUpdate(_downloadTask('late-task', 'srv:item-1'), TaskStatus.complete),
      );

      expect(deleted, ['late-task']);
    });

    test('a running task keeps its record', () async {
      await manager.debugHandleTaskStatus(
        TaskStatusUpdate(_downloadTask('current-task', 'srv:item-1'), TaskStatus.running),
      );

      expect(deleted, isEmpty);
    });
  });

  // A-02: the queue is one for the whole device, its downloads are not.
  group('whose download runs', () {
    late AppDatabase db;
    late ValueNotifier<String?> profile;

    /// `account asked for item`, in order.
    late List<String> asked;

    /// The account whose client a server hands out, or none.
    late Map<String, String> signedIn;

    /// Servers that are known to be away, though they still have a client.
    late Set<String> offline;

    /// What a server answers when asked for a file.
    late Object Function(String item) refusal;

    /// Kept tasks that were taken up again.
    late List<String> resumedTasks;
    late DownloadManagerService manager;
    Completer<void>? hold;

    /// What a server says when asked whether it is there. Unless set, one that
    /// refuses a connection refuses that one too.
    HealthStatus? health;

    /// As [health], for one account.
    late Map<String, HealthStatus> healthOf;

    /// Which accounts asked that.
    late List<String> probed;
    Completer<void>? holdProbe;

    /// As [hold], for one item.
    late Map<String, Completer<void>> holdFor;

    /// How long a server needs before it answers about an item.
    late Duration? Function(String item) takes;

    /// What a server answers when asked what an item is, unless it knows.
    Object? itemRefusal;

    /// The items a server does have, and when it said so.
    late Map<String, Duration?> served;
    late _HeldTimers timers;

    /// Answers for the server `jf` instead, when set.
    MediaServerClient? plex;

    MediaServerClient client(String server, String account) =>
        (server == 'jf' ? plex : null) ??
        _AskedClient(
          serverId: ServerId(server),
          scopedServerId: account,
          onResolve: (id) async {
            asked.add('$account:$id');
            await (holdFor[id] ?? hold)?.future;
            if (takes(id) case final Duration time) await Future<void>.delayed(time);
            if (served.containsKey(id)) {
              // The platform downloader is not here, so what went well ends as a
              // download that needs no more preparing.
              served[id] = timers.now;
              await db.updateDownloadStatus('$server:$id', DownloadStatus.cancelled.index);
            }
            throw refusal(id);
          },
          onItem: () => itemRefusal,
          health: () async {
            probed.add(account);
            await holdProbe?.future;
            return healthOf[account] ??
                health ??
                (refusal('') is SocketException ? HealthStatus.offline : HealthStatus.online);
          },
        );

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      resetSharedPreferencesForTest();
      db = AppDatabase.forTesting(NativeDatabase.memory());
      PlexApiCache.initialize(db);
      JellyfinApiCache.initialize(db);
      asked = [];
      profile = ValueNotifier('parent');
      signedIn = {'jf': 'jf/parent'};
      offline = {};
      refusal = (_) => StateError('no file');
      health = null;
      healthOf = {};
      probed = [];
      holdProbe = null;
      holdFor = {};
      takes = (_) => null;
      served = {};
      itemRefusal = null;
      plex = null;
      timers = _HeldTimers();
      resumedTasks = [];
      hold = null;
      for (final (owner, account) in [('parent', 'jf/parent'), ('kid', 'jf/kid')]) {
        await ProfileRegistry(db).upsert(Profile.local(id: owner, displayName: owner, createdAt: DateTime(2026)));
        await db
            .into(db.connections)
            .insert(
              ConnectionsCompanion.insert(
                id: account,
                kind: 'jellyfin',
                displayName: account,
                configJson: jsonEncode({
                  'baseUrl': 'https://jf.invalid',
                  'serverName': 'Server',
                  'serverMachineId': 'jf',
                  'userId': owner,
                  'userName': owner,
                  'accessToken': 'token',
                  'deviceId': 'device',
                }),
                createdAt: 0,
              ),
            );
        await db
            .into(db.profileConnections)
            .insert(
              ProfileConnectionsCompanion.insert(profileId: owner, connectionId: account, userIdentifier: account),
            );
      }
      manager = DownloadManagerService(
        database: db,
        storageService: DownloadStorageService.instance,
        // As the app does it: an account that is still registered answers for its
        // own downloads, and only without one is it whoever the server is for.
        clientResolver: (serverId, {clientScopeId}) {
          final account = signedIn[serverId];
          return account == null ? null : client(serverId, clientScopeId ?? account);
        },
        isServerOnline: (serverId) => !offline.contains(serverId.toString()),
        fileDownloaderOverride: () async {},
        nativeResumeOverride: (taskId) async {
          resumedTasks.add(taskId);
          return true;
        },
        uptimeOverride: () => timers.now,
        taskRecords: DownloadTaskRecords(allRecords: (_) async => [], deleteRecords: (_) async {}),
      )..setActiveProfileSource(() => profile.value, changes: profile);
      addTearDown(() async {
        manager.dispose();
        await db.close();
      });
    });

    Future<void> queue(String item, {List<String> owners = const [], String? scope, int priority = 0}) async {
      await db.insertDownload(
        serverId: ServerId('jf'),
        clientScopeId: scope,
        ratingKey: item,
        globalKey: 'jf:$item',
        type: 'movie',
        status: DownloadStatus.queued.index,
      );
      await db.addToQueue(mediaGlobalKey: 'jf:$item', priority: priority);
      for (final owner in owners) {
        await db.addDownloadOwner(profileId: owner, globalKey: 'jf:$item');
      }
    }

    Future<void> park(String item, {String? task}) async {
      await db.insertDownload(
        serverId: ServerId('jf'),
        ratingKey: item,
        globalKey: 'jf:$item',
        type: 'movie',
        status: DownloadStatus.paused.index,
      );
      await db.addDownloadOwner(profileId: 'parent', globalKey: 'jf:$item');
      await db.setAutoPaused('jf:$item', true);
      await db.updateBgTaskId('jf:$item', task);
    }

    Future<void> resume() async {
      manager.resumeQueuedDownloads(client('jf', signedIn['jf'] ?? 'none'));
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }

    Future<List<String>> waiting() async => [
      for (final row in await db.select(db.downloadQueue).get()) row.mediaGlobalKey,
    ];

    Future<int?> status(String item) async => (await db.getDownloadedMedia('jf:$item'))?.status;

    test('after a switch only what the active profile keeps', () async {
      await queue('of-parent', owners: ['parent'], scope: 'jf/parent');
      await queue('of-kid', owners: ['kid'], scope: 'jf/kid');
      profile.value = 'kid';
      signedIn['jf'] = 'jf/kid';
      await resume();
      expect(asked, ['jf/kid:of-kid']);
      expect(await waiting(), ['jf:of-parent']);
      expect(await status('of-parent'), DownloadStatus.queued.index);

      profile.value = 'parent';
      signedIn['jf'] = 'jf/parent';
      await resume();
      expect(asked, ['jf/kid:of-kid', 'jf/parent:of-parent']);
    });

    for (final who in ['parent', 'kid']) {
      test('what two profiles keep runs for $who, with their own account', () async {
        await queue('shared', owners: ['parent', 'kid'], scope: 'jf/parent');
        profile.value = who;
        signedIn['jf'] = 'jf/$who';
        await resume();
        expect(asked, ['jf/$who:shared']);
      });
    }

    test('what nobody is known to keep runs as before', () async {
      await queue('old', scope: 'jf/parent');
      profile.value = 'kid';
      signedIn['jf'] = 'jf/kid';
      await resume();
      expect(asked, ['jf/parent:old']);
    });

    test('leaving while a download is prepared keeps it waiting', () async {
      await queue('of-parent', owners: ['parent'], scope: 'jf/parent');
      await queue('of-kid', owners: ['kid'], scope: 'jf/kid', priority: 1);
      final preparing = hold = Completer<void>();
      await resume();
      expect(asked, ['jf/parent:of-parent']);

      profile.value = 'kid';
      signedIn['jf'] = 'jf/kid';
      await resume();
      hold = null;
      preparing.complete();
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(await status('of-parent'), DownloadStatus.queued.index);
      expect(await waiting(), contains('jf:of-parent'));
      // The kid's was skipped before the switch and asked for during that sweep.
      expect(asked, ['jf/parent:of-parent', 'jf/kid:of-kid']);
    });

    test('leaving and coming back while a download is prepared starts it again', () async {
      await queue('of-parent', owners: ['parent'], scope: 'jf/parent');
      final preparing = hold = Completer<void>();
      await resume();
      profile.value = 'kid';
      profile.value = 'parent';
      signedIn.clear();
      preparing.complete();
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(await status('of-parent'), DownloadStatus.queued.index);
      expect(await waiting(), ['jf:of-parent']);

      // Without a switch in between a failure is a failure, and not repeated.
      hold = null;
      signedIn['jf'] = 'jf/parent';
      await resume();
      expect(asked, ['jf/parent:of-parent', 'jf/parent:of-parent']);
      expect(await status('of-parent'), DownloadStatus.failed.index);
    });

    test('a parked download goes on when its own server comes back later', () async {
      await db.insertDownload(
        serverId: ServerId('jf'),
        ratingKey: 'parked',
        globalKey: 'jf:parked',
        type: 'movie',
        status: DownloadStatus.paused.index,
      );
      await db.addDownloadOwner(profileId: 'parent', globalKey: 'jf:parked');
      await db.setAutoPaused('jf:parked', true);
      signedIn.clear();
      await resume();
      expect((await db.getDownloadedMedia('jf:parked'))?.autoPaused, isTrue);

      signedIn['jf'] = 'jf/parent';
      // Two servers that come up together take one download once.
      final queued = <String>[];
      final sub = manager.progressStream.listen((p) {
        if (p.status == DownloadStatus.queued) queued.add(p.globalKey);
      });
      addTearDown(sub.cancel);
      unawaited(resume());
      await resume();
      expect(asked, ['jf/parent:parked']);
      expect(queued, ['jf:parked']);
    });

    test('a parked download waits for its profile, and does not lose its place', () async {
      await db.insertDownload(
        serverId: ServerId('jf'),
        ratingKey: 'parked',
        globalKey: 'jf:parked',
        type: 'movie',
        status: DownloadStatus.paused.index,
      );
      await db.addDownloadOwner(profileId: 'parent', globalKey: 'jf:parked');
      await db.setAutoPaused('jf:parked', true);
      profile.value = 'kid';
      await resume();
      expect(asked, isEmpty);
      final row = await db.getDownloadedMedia('jf:parked');
      expect(row?.status, DownloadStatus.paused.index);
      expect(row?.autoPaused, isTrue);

      profile.value = 'parent';
      await resume();
      expect(asked, ['jf/parent:parked']);
    });

    test('subtitles of a download that ends for a profile that left come when it returns', () async {
      await queue('of-parent', owners: ['parent'], scope: 'jf/parent');
      await db
          .into(db.apiCache)
          .insert(
            ApiCacheCompanion.insert(
              cacheKey: 'jf/parent:/Users/parent/Items/of-parent',
              data: jsonEncode({'Id': 'of-parent', 'Type': 'Movie', 'Name': 'Film'}),
              pinned: const Value(true),
            ),
          );
      await db.updateDownloadStatus('jf:of-parent', DownloadStatus.downloading.index);
      await db.updateBgTaskId('jf:of-parent', 'task');
      await db.updateVideoFilePath('jf:of-parent', 'downloads/film.mkv');
      profile.value = 'kid';
      signedIn['jf'] = 'jf/kid';
      await manager.debugHandleTaskStatus(TaskStatusUpdate(_downloadTask('task', 'jf:of-parent'), TaskStatus.complete));
      expect(await status('of-parent'), DownloadStatus.completed.index);
      expect(asked, isEmpty);

      profile.value = 'parent';
      signedIn['jf'] = 'jf/parent';
      await resume();
      expect(asked, ['jf/parent:of-parent']);
    });

    for (final (what, set) in <(String, void Function())>[
      ('a request that got no answer', () => refusal = (_) => const SocketException('gone')),
      (
        'a proxy without a server behind it',
        () {
          refusal = (_) => MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 502);
          health = HealthStatus.offline;
        },
      ),
      ('a server that turns out not to answer', () => health = HealthStatus.offline),
      (
        'a server that is marked away meanwhile',
        () => refusal = (_) {
          offline.add('jf');
          return StateError('no file');
        },
      ),
    ]) {
      test('losing the server while a download is prepared keeps it waiting: $what', () async {
        set();
        for (final item in ['one', 'two', 'three', 'four']) {
          await queue(item, owners: ['parent']);
        }
        await resume();
        // One is enough to know: the others are not tried on the same server.
        expect(asked, ['jf/parent:one']);
        expect(await status('one'), DownloadStatus.queued.index);
        expect(await waiting(), hasLength(4));
        expect(manager.debugQueueRetryPending, isTrue);

        offline.clear();
        health = HealthStatus.online;
        refusal = (_) => StateError('no file');
        asked.clear();
        await resume();
        expect(asked.first, 'jf/parent:one');
      });
    }

    test('an answer that is a refusal still fails', () async {
      for (final (item, error, state) in [
        (
          'missing',
          MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 404),
          HealthStatus.online,
        ),
        (
          'not-allowed',
          MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 403),
          HealthStatus.online,
        ),
      ]) {
        refusal = (_) => error;
        health = state;
        await queue(item, owners: ['parent']);
        await resume();
        expect(await status(item), DownloadStatus.failed.index, reason: item);
      }
    });

    test('a server that never answers for one download does not hold up the rest for ever', () async {
      await queue('one', owners: ['parent'], priority: 1);
      await queue('two', owners: ['parent']);
      refusal = (id) => id == 'one' ? TimeoutException('slow') : StateError('no file');
      for (var i = 0; i < 12; i++) {
        await resume();
      }
      expect(asked.where((a) => a.endsWith(':one')), hasLength(6));
      expect(await status('one'), DownloadStatus.failed.index);
      expect(asked, contains('jf/parent:two'));
    });

    group('the wait for a server that went away', () {
      Future<void> pass(Duration time) async {
        timers.elapse(time);
        await Future<void>.delayed(const Duration(milliseconds: 150));
      }

      test('ends in a new start, also of what else waits for that server', () async {
        await queue('one', owners: ['parent'], priority: 1);
        await queue('two', owners: ['parent']);
        refusal = (_) => const SocketException('gone');
        await timers.run(resume);
        expect(asked, ['jf/parent:one']);

        refusal = (_) => StateError('no file');
        await pass(const Duration(seconds: 29));
        expect(asked, hasLength(1));
        await pass(const Duration(seconds: 1));
        expect(asked, ['jf/parent:one', 'jf/parent:one', 'jf/parent:two']);
        expect(manager.debugQueueRetryPending, isFalse);
      });

      test('lasts as long as the device has no network, and that is not a failed try', () async {
        final network = _Network();
        manager.setOfflineSource(network);
        await queue('one', owners: ['parent']);
        refusal = (_) => const SocketException('gone');
        await timers.run(() async {
          final preparing = hold = Completer<void>();
          await resume();
          network.isOffline = true;
          hold = null;
          preparing.complete();
          await Future<void>.delayed(const Duration(milliseconds: 150));
        });
        for (var i = 0; i < 10; i++) {
          await pass(const Duration(minutes: 5));
        }
        expect(asked, hasLength(1), reason: 'without a network');
        expect(await status('one'), DownloadStatus.queued.index);

        // Nobody says that a server is back: none was ever reported away.
        network.isOffline = false;
        await pass(const Duration(seconds: 30));
        expect(asked, hasLength(2), reason: 'with the network back');
        for (var i = 0; i < 10; i++) {
          await pass(const Duration(minutes: 5));
        }
        expect(asked, hasLength(7), reason: 'the first try does not count');
        expect(await status('one'), DownloadStatus.failed.index);
      });

      test('is not lengthened by downloads of another server that fail', () async {
        signedIn['other'] = 'other/parent';
        await queue('one', owners: ['parent'], priority: 1);
        for (var i = 0; i < 3; i++) {
          await db.insertDownload(
            serverId: ServerId('other'),
            ratingKey: 'film-$i',
            globalKey: 'other:film-$i',
            type: 'movie',
            status: DownloadStatus.queued.index,
          );
          await db.addToQueue(mediaGlobalKey: 'other:film-$i');
        }
        refusal = (item) => item == 'one' ? const SocketException('gone') : StateError('no file');
        await timers.run(resume);
        expect(asked, ['jf/parent:one', for (var i = 0; i < 3; i++) 'other/parent:film-$i']);

        await pass(const Duration(seconds: 30));
        expect(asked.skip(4), ['jf/parent:one']);
      });

      test('comes before a start for which the device has no network', () async {
        final network = _Network()..isOffline = true;
        manager.setOfflineSource(network);
        await queue('one', owners: ['parent']);
        await timers.run(resume);
        await pass(const Duration(minutes: 5));
        expect(asked, isEmpty);

        network.isOffline = false;
        await pass(const Duration(seconds: 30));
        expect(asked, ['jf/parent:one']);
      });

      test('is one, however many servers went away, and ends with the service', () async {
        signedIn['other'] = 'other/parent';
        await queue('one', owners: ['parent'], priority: 1);
        await db.insertDownload(
          serverId: ServerId('other'),
          ratingKey: 'two',
          globalKey: 'other:two',
          type: 'movie',
          status: DownloadStatus.queued.index,
        );
        await db.addToQueue(mediaGlobalKey: 'other:two');
        refusal = (_) => const SocketException('gone');
        await timers.run(resume);
        expect(asked, ['jf/parent:one', 'other/parent:two']);
        expect(timers.active, 1);

        manager.dispose();
        expect(timers.active, 0);
      });

      Future<void> queueElsewhere(String item) async {
        await db.insertDownload(
          serverId: ServerId('other'),
          ratingKey: item,
          globalKey: 'other:$item',
          type: 'movie',
          status: DownloadStatus.queued.index,
        );
        await db.addToQueue(mediaGlobalKey: 'other:$item');
      }

      for (final (what, error) in <(String, Object)>[
        ('too late', TimeoutException('slow')),
        ('halfway', MediaServerHttpException(type: MediaServerHttpErrorType.receiveTimeout)),
        ('with 503', MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 503)),
        ('by hanging up', const SocketException('reset')),
      ]) {
        test('is for one download when only that is answered $what', () async {
          health = HealthStatus.online;
          for (final item in ['one', 'two']) {
            await queue(item, owners: ['parent'], priority: item == 'one' ? 1 : 0);
          }
          refusal = (item) => item == 'one' ? error : StateError('no file');
          await timers.run(resume);
          expect(asked, ['jf/parent:one', 'jf/parent:two']);
          expect(await status('one'), DownloadStatus.queued.index);
          expect(probed, isNotEmpty);

          asked.clear();
          for (final (wait, tries) in [
            (29, 0),
            (1, 1),
            (119, 1),
            (1, 2),
            (299, 2),
            (1, 3),
            (300, 4),
            (300, 5),
            (900, 5),
          ]) {
            await pass(Duration(seconds: wait));
            expect(asked, hasLength(tries), reason: 'after $wait s more');
          }
          expect(await status('one'), DownloadStatus.failed.index);
          expect(timers.active, 0);
        });
      }

      for (final (what, answer) in [('says no', HealthStatus.offline), ('says nothing', null)]) {
        test('is for all of a server that $what when asked', () async {
          health = answer;
          if (answer == null) holdProbe = Completer<void>();
          await queue('one', owners: ['parent'], priority: 1);
          await queue('two', owners: ['parent']);
          refusal = (_) => TimeoutException('slow');
          await timers.run(resume);
          await pass(const Duration(seconds: 5));
          expect(asked, ['jf/parent:one']);
          expect(await waiting(), hasLength(2));
          expect(await status('one'), DownloadStatus.queued.index);
        });
      }

      /// Lets the time pass until nothing is left to wait for.
      Future<void> passAll() async {
        for (var i = 0; i < 1000; i++) {
          final next = timers.next;
          if (next == null) return;
          timers.elapse(next);
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
        fail('it never ends');
      }

      final titles = [for (var i = 0; i < 6; i++) 'title-$i'];

      group('and a server that refuses the sign-in', () {
        test('is for all of it, and over when it is accepted again', () async {
          signedIn['other'] = 'other/parent';
          health = HealthStatus.authError;
          served = {'elsewhere': null, for (final title in titles) title: null};
          for (final title in titles) {
            await queue(title, owners: ['parent'], priority: 1);
          }
          await queueElsewhere('elsewhere');
          served.remove(titles.first);
          await timers.run(resume);
          expect(asked, ['jf/parent:title-0', 'other/parent:elsewhere']);
          expect(served['elsewhere'], Duration.zero);
          for (final title in titles) {
            expect(await status(title), DownloadStatus.queued.index);
          }

          health = HealthStatus.online;
          served[titles.first] = null;
          await pass(const Duration(seconds: 30));
          expect([for (final title in titles) served[title]], everyElement(const Duration(seconds: 30)));
          expect(await waiting(), isEmpty);
          expect(timers.active, 0);
          expect(probed.toSet(), {'jf/parent'});
        });

        const tries = Duration(minutes: 17, seconds: 30);

        /// The refused server gets as far as saying so.
        Future<void> refuseTillSaidSo() async {
          signedIn['other'] = 'other/parent';
          health = HealthStatus.authError;
          for (final (i, title) in titles.indexed) {
            await queue(title, owners: ['parent'], priority: 9 - i);
          }
          await timers.run(resume);
          for (final wait in [30, 120, 300, 300, 300]) {
            expect(await status(titles.first), DownloadStatus.queued.index);
            await pass(Duration(seconds: wait));
          }
          expect(timers.now, tries);
          expect(await status(titles.first), DownloadStatus.failed.index);
          expect(asked, List.filled(6, 'jf/parent:title-0'));
          asked.clear();
          probed.clear();
        }

        test('ends in saying so once when it stays that way, and the rest goes on when it is accepted', () async {
          served = {for (final title in titles.skip(1)) title: null};
          await refuseTillSaidSo();
          expect((await db.getDownloadedMedia('jf:title-0'))?.errorMessage, t.errors.authenticationFailed);

          // Only whether it is accepted is still asked, for as long as it takes.
          for (var i = 0; i < 24; i++) {
            await pass(const Duration(minutes: 5));
          }
          expect(asked, isEmpty);
          expect(probed, List.filled(24, 'jf/parent'));
          expect(await waiting(), [for (final title in titles.skip(1)) 'jf:$title']);
          for (final title in titles.skip(1)) {
            expect(await status(title), DownloadStatus.queued.index);
          }
          expect(timers.active, 1);

          health = HealthStatus.online;
          await pass(const Duration(minutes: 5));
          expect(served.values, everyElement(tries + const Duration(minutes: 125)));
          expect(await waiting(), isEmpty);
          expect(timers.active, 0);
        });

        test('does not hold up another server, however long it lasts', () async {
          signedIn['other'] = 'other/parent';
          health = HealthStatus.authError;
          final refusedOnes = [for (var i = 0; i < 20; i++) 'title-$i'];
          final fine = [for (var i = 0; i < 5; i++) 'fine-$i'];
          served = {for (final item in fine) item: null};
          for (final item in refusedOnes) {
            await queue(item, owners: ['parent'], priority: 1);
          }
          for (final item in fine.take(4)) {
            await queueElsewhere(item);
          }
          await timers.run(resume);
          expect(served.values.nonNulls, List.filled(4, Duration.zero));
          while (timers.now < const Duration(hours: 6)) {
            timers.elapse(timers.next!);
            await Future<void>.delayed(const Duration(milliseconds: 50));
          }
          final failed = [
            for (final item in refusedOnes)
              if (await status(item) == DownloadStatus.failed.index) item,
          ];
          expect(failed, hasLength(1));
          expect(await waiting(), hasLength(19));
          await queueElsewhere('fine-4');
          await pass(timers.next!);
          expect(served['fine-4'], isNotNull);
        });

        for (final (what, change, after) in <(String, void Function(), String?)>[
          ('the server is hidden', () => signedIn.clear(), null),
          ('the server is away', () => offline.add('jf'), null),
          ('the profile left', () => profile.value = 'kid', null),
          ('the account is another', () => signedIn['jf'] = 'jf/other', 'jf/other'),
        ]) {
          test('asks nothing more for the old account when $what', () async {
            await refuseTillSaidSo();
            change();
            await pass(const Duration(minutes: 5));
            expect(probed, [?after]);
            // Another account is not the one that was refused, so it just tries.
            expect(asked, [if (after != null) '$after:title-1']);
          });

          test('asks nothing more for the old account when $what while that is asked', () async {
            await refuseTillSaidSo();
            final probing = holdProbe = Completer<void>();
            await pass(const Duration(minutes: 5));
            expect(probed, ['jf/parent']);
            probed.clear();
            change();
            holdProbe = null;
            health = HealthStatus.online;
            probing.complete();
            await Future<void>.delayed(const Duration(milliseconds: 150));
            expect(probed.toSet(), {?after});
            expect(asked.toSet(), {
              if (after != null)
                for (final title in titles.skip(1).take(3)) '$after:$title',
            });
          });
        }

        test('starts anew for the profile that comes next', () async {
          await refuseTillSaidSo();
          await queue('of-kid', owners: ['kid']);
          profile.value = 'kid';
          signedIn['jf'] = 'jf/kid';
          await timers.run(resume);
          for (final wait in [30, 120, 300, 300, 300]) {
            expect(await status('of-kid'), DownloadStatus.queued.index);
            await pass(Duration(seconds: wait));
          }
          expect(await status('of-kid'), DownloadStatus.failed.index);
          expect({...asked, ...probed}, {'jf/kid:of-kid', 'jf/kid'});
        });

        for (final (what, act, account) in <(String, Future<void> Function(), String)>[
          (
            'the next profile came',
            () async {
              profile.value = 'kid';
              signedIn['jf'] = 'jf/kid';
              await resume();
            },
            'jf/kid',
          ),
          ('someone tried again', () => manager.retryDownload('jf:title-0', client('jf', 'jf/parent')), 'jf/parent'),
        ]) {
          test('says nothing about what is asked after $what meanwhile', () async {
            await refuseTillSaidSo();
            await db.addDownloadOwner(profileId: 'kid', globalKey: 'jf:title-1');
            final probing = holdProbe = Completer<void>();
            await pass(const Duration(minutes: 5));
            await timers.run(act);
            holdProbe = null;
            probing.complete();
            await Future<void>.delayed(const Duration(milliseconds: 150));
            expect(asked, ['$account:title-1']);
          });
        }

        test('is not said again because another server is back', () async {
          await refuseTillSaidSo();
          for (var i = 0; i < 8; i++) {
            await timers.run(resume);
          }
          expect(asked, isEmpty);
          expect(probed, hasLength(8));
          expect(await waiting(), hasLength(5));
        });

        for (final (what, owners) in [
          ('nobody is known to keep', <String>[]),
          ('the same profile keeps', ['parent']),
        ]) {
          test('is for one account of a server, of downloads that $what', () async {
            await db
                .into(db.profileConnections)
                .insert(
                  ProfileConnectionsCompanion.insert(
                    profileId: 'parent',
                    connectionId: 'jf/kid',
                    userIdentifier: 'jf/kid',
                  ),
                );
            healthOf = {'jf/kid': HealthStatus.authError, 'jf/parent': HealthStatus.online};
            served = {'new-0': null, 'new-1': null, 'late': null};
            for (final (i, item) in ['old-0', 'old-1', 'old-2'].indexed) {
              await queue(item, owners: owners, scope: 'jf/kid', priority: 9 - i);
            }
            for (final item in ['new-0', 'new-1']) {
              await queue(item, owners: owners, scope: 'jf/parent');
            }
            await timers.run(resume);
            expect([served['new-0'], served['new-1']], everyElement(Duration.zero));
            while (timers.now < const Duration(hours: 1)) {
              await pass(timers.next!);
            }
            expect(await status('old-0'), DownloadStatus.failed.index);
            expect(await waiting(), ['jf:old-1', 'jf:old-2']);
            expect(asked.where((a) => a.startsWith('jf/kid')), List.filled(6, 'jf/kid:old-0'));

            await queue('late', owners: owners, scope: 'jf/parent');
            await pass(timers.next!);
            expect(served['late'], isNotNull);
            expect(probed.toSet(), {'jf/kid'});

            served.addAll({'old-1': null, 'old-2': null});
            healthOf['jf/kid'] = HealthStatus.online;
            await pass(timers.next!);
            expect(await waiting(), isEmpty);
            expect(timers.active, 0);
          });
        }

        test('goes on, however the downloads of another account on that server fail', () async {
          healthOf = {'jf/kid': HealthStatus.authError, 'jf/parent': HealthStatus.online};
          await queue('old', scope: 'jf/kid', priority: 9);
          for (var i = 0; i < 20; i++) {
            await queue('no-$i', scope: 'jf/parent');
          }
          await timers.run(resume);
          for (final wait in [30, 120, 300, 300, 300]) {
            await pass(Duration(seconds: wait));
          }
          expect(await status('old'), DownloadStatus.failed.index);
          await queue('old-too', scope: 'jf/kid', priority: 8);
          final failed = asked.where((a) => a.startsWith('jf/parent')).length;
          probed.clear();
          for (var i = 0; i < 6; i++) {
            await pass(const Duration(minutes: 5));
          }
          // Asking for the one is no new start for the other.
          expect(probed, List.filled(6, 'jf/kid'));
          expect(asked.where((a) => a.startsWith('jf/parent')), hasLength(failed));

          served['old-too'] = null;
          healthOf['jf/kid'] = HealthStatus.online;
          await pass(const Duration(minutes: 5));
          expect(served['old-too'], isNotNull);
        });

        for (final givenUp in [true, false]) {
          test('says nothing any more after signing in again meanwhile, ${givenUp ? 'asked' : 'tried'}', () async {
            final held = Completer<void>();
            final title = givenUp ? 'title-1' : 'title-0';
            served = {title: null};
            if (givenUp) {
              await refuseTillSaidSo();
              holdProbe = held;
              await pass(const Duration(minutes: 5));
            } else {
              health = HealthStatus.authError;
              await queue(title, owners: ['parent']);
              served.clear();
              holdProbe = held;
              await timers.run(resume);
            }
            expect(probed, ['jf/parent']);
            await timers.run(resume);
            holdProbe = null;
            // The answer was on its way already.
            healthOf = _Once({'jf/parent': HealthStatus.authError});
            health = HealthStatus.online;
            served[title] = null;
            held.complete();
            await Future<void>.delayed(const Duration(milliseconds: 150));
            expect(served[title], timers.now);
          });
        }

        test('does not count for the account that came meanwhile', () async {
          health = HealthStatus.authError;
          await queue('one', owners: ['parent']);
          final held = holdProbe = Completer<void>();
          await timers.run(resume);
          signedIn['jf'] = 'jf/other';
          healthOf['jf/other'] = HealthStatus.online;
          holdProbe = null;
          served = {'one': null};
          held.complete();
          await Future<void>.delayed(const Duration(milliseconds: 150));
          expect(served['one'], timers.now);
          expect(asked, ['jf/parent:one', 'jf/other:one']);
        });

        test('is asked at once when someone tries again', () async {
          await refuseTillSaidSo();
          await timers.run(() => manager.retryDownload('jf:title-0', client('jf', 'jf/parent')));
          await pass(Duration.zero);
          expect(asked, ['jf/parent:title-1']);
          expect(await status('title-0'), DownloadStatus.queued.index);
          expect(await status('title-1'), DownloadStatus.queued.index);
        });

        test('stops asking when nothing waits for it any more', () async {
          await refuseTillSaidSo();
          for (final title in titles) {
            await manager.cancelDownload('jf:$title');
          }
          await pass(const Duration(minutes: 5));
          expect(probed, isEmpty);
          expect(timers.active, 0);
        });

        for (final has in [true, false]) {
          test('is counted from the start after ${has ? 'a file' : 'another answer'}', () async {
            health = HealthStatus.authError;
            await queue('one', owners: ['parent'], priority: 9);
            await queue('two', owners: ['parent']);
            await timers.run(resume);
            for (final wait in [30, 120, 300, 300]) {
              await pass(Duration(seconds: wait));
            }
            expect(asked, hasLength(5));
            if (has) served = {'one': null};
            health = HealthStatus.online;
            final last = holdFor['two'] = Completer<void>();
            await pass(const Duration(seconds: 300));
            expect(asked.last, 'jf/parent:two');
            health = HealthStatus.authError;
            last.complete();
            await Future<void>.delayed(const Duration(milliseconds: 150));
            expect(await status('two'), DownloadStatus.queued.index);
          });
        }

        for (final backend in [MediaBackend.plex, MediaBackend.jellyfin, MediaBackend.pleyaServer]) {
          test('by ${backend.name}: one is told, the rest goes on with the new sign-in', () async {
            final requests = <http.Request>[];
            Iterable<String> signedWithOld() =>
                requests.map((r) => '${r.headers}${r.url}${r.body}').where((said) => RegExp(r'\bold\b').hasMatch(said));
            MediaServerClient real(String token) {
              Future<http.Response> answer(http.Request request) async {
                requests.add(request);
                if (request.url.path.endsWith('/pleya/v1/info')) return PleyaFakeServer().handle(request);
                final refused = token == 'old';
                return http.Response(
                  jsonEncode(
                    refused
                        ? {
                            'error': {'code': 'auth.refresh_token_reused', 'message': 'no', 'retryable': false},
                          }
                        : {
                            'access_token': token,
                            'refresh_token': token,
                            'token_type': 'bearer',
                            'expires_in_ms': 900000,
                            'id': 'srv-1',
                            'version': '1',
                            'started_at': '2026-01-01T00:00:00Z',
                            'name': 'Server',
                          },
                  ),
                  refused ? 401 : 200,
                  headers: {'content-type': 'application/json'},
                );
              }

              final MediaServerClient made = switch (backend) {
                MediaBackend.plex => PlexClient.forTesting(
                  config: PlexConfig(
                    baseUrl: 'https://plex.invalid',
                    token: token,
                    clientIdentifier: 'client',
                    product: 'Pleya',
                    version: '1',
                  ),
                  serverId: ServerId('jf'),
                  httpClient: MockClient(answer),
                ),
                MediaBackend.jellyfin => JellyfinClient.forTesting(
                  connection: JellyfinConnection(
                    id: 'jf/parent',
                    baseUrl: 'https://jf.invalid',
                    serverName: 'Server',
                    serverMachineId: 'jf',
                    userId: 'parent',
                    userName: 'parent',
                    accessToken: token,
                    deviceId: 'device',
                    createdAt: DateTime(2026),
                  ),
                  httpClient: MockClient(answer),
                ),
                _ => PleyaServerClient.create(
                  PleyaFakeServer().connection(refreshToken: token),
                  httpClientFactory: () => MockClient(answer),
                ),
              };
              addTearDown(made.close);
              return made;
            }

            plex = real('old');
            for (final (i, title) in titles.indexed) {
              await queue(title, owners: ['parent'], priority: 9 - i);
            }
            await timers.run(resume);
            while (timers.now < const Duration(minutes: 47)) {
              await pass(timers.next!);
            }
            expect((await db.getDownloadedMedia('jf:title-0'))?.errorMessage, t.errors.authenticationFailed);
            expect(await waiting(), [for (final title in titles.skip(1)) 'jf:$title']);
            expect(requests.where((r) => r.url.path.contains('title-1')), isEmpty);

            expect(signedWithOld(), isNotEmpty);
            requests.clear();
            plex = real('new');
            await pass(const Duration(minutes: 5));
            expect(requests.where((r) => r.url.path.contains('title-1')), isNotEmpty);
            expect(signedWithOld(), isEmpty);
          });
        }

        test('only for one title is for that title', () async {
          health = HealthStatus.online;
          refusal = (item) => item == 'one'
              ? MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 401)
              : StateError('no file');
          await queue('one', owners: ['parent'], priority: 1);
          await queue('two', owners: ['parent']);
          await timers.run(resume);
          expect(asked, ['jf/parent:one', 'jf/parent:two']);
          expect(await status('one'), DownloadStatus.queued.index);
          expect(await status('two'), DownloadStatus.failed.index);
          await passAll();
          expect(await status('one'), DownloadStatus.failed.index);
          expect((await db.getDownloadedMedia('jf:one'))?.errorMessage, t.errors.authenticationFailed);
        });

        for (final (what, whole) in [('everything', true), ('titles only', false)]) {
          for (final (body, type) in [('<html>', 'text/html'), ('{}', 'application/json')]) {
            test('by Plex, for $what, with $type', () async {
              final requests = <http.BaseRequest>[];
              var refused = false;
              final real = PlexClient.forTesting(
                config: PlexConfig(
                  baseUrl: 'https://plex.invalid',
                  token: 'token',
                  clientIdentifier: 'client',
                  product: 'Pleya',
                  version: '1',
                ),
                serverId: ServerId('jf'),
                httpClient: MockClient((request) async {
                  requests.add(request);
                  final id = request.url.pathSegments.lastOrNull ?? '';
                  if (refused && (whole || id.startsWith('title'))) {
                    return http.Response(body, 401, headers: {'content-type': type});
                  }
                  return http.Response(
                    jsonEncode({
                      'MediaContainer': {
                        'Metadata': [
                          {
                            'ratingKey': id,
                            'type': 'movie',
                            'title': id,
                            'Media': [
                              {
                                'id': 1,
                                'Part': [
                                  {'id': 2, 'key': '/library/parts/2/file.mkv'},
                                ],
                              },
                            ],
                          },
                        ],
                      },
                    }),
                    200,
                    headers: {'content-type': 'application/json'},
                  );
                }),
              );
              addTearDown(real.close);
              plex = real;
              for (final title in titles) {
                await queue(title, owners: ['parent']);
                await real.fetchItem(title);
                expect((await real.getVideoPlaybackData(title)).videoUrl, isNotNull);
              }
              refused = true;
              requests.clear();
              await timers.run(resume);
              for (final title in titles) {
                expect(await status(title), DownloadStatus.queued.index, reason: title);
              }
              expect(timers.active, 1);
              // It only asks again, for the same account.
              expect(requests.map((r) => r.method).toSet(), {'GET'});
              expect(requests.map((r) => r.url.host).toSet(), {'plex.invalid'});
              expect(requests.map((r) => r.headers['X-Plex-Token']).toSet(), {'token'});
            });
          }
        }
      });

      test('leaves room for other servers, and for the rest of the queue', () async {
        signedIn['other'] = 'other/parent';
        const wait = Duration(minutes: 2);
        final slow = [for (var i = 0; i < 20; i++) 'slow-$i'];
        final fine = [for (var i = 0; i < 5; i++) 'fine-$i'];
        served = {for (final item in fine) item: null};
        takes = (item) => item.startsWith('slow') ? wait : null;
        refusal = (item) => item.startsWith('slow') ? TimeoutException('slow') : StateError('no file');
        for (final item in [...slow, 'broken-0', 'broken-1']) {
          await queue(item, owners: ['parent'], priority: 1);
        }
        for (final item in fine) {
          await queueElsewhere(item);
        }
        await timers.run(resume);
        await passAll();

        final done = served.values.nonNulls.toList();
        expect(asked.takeWhile((account) => !account.startsWith('other')), hasLength(2));
        expect(done, hasLength(5));
        expect(done.last, wait * 2);
        expect(await waiting(), isEmpty);
        for (final item in slow) {
          expect(asked.where((a) => a == 'jf/parent:$item'), hasLength(6), reason: item);
          expect(await status(item), DownloadStatus.failed.index);
        }
        expect(manager.debugQueueRetryPending, isFalse);
      });

      test('lets what a slow server does have through between what it has not', () async {
        const wait = Duration(minutes: 2);
        served = {'fine': null};
        takes = (item) => item == 'fine' ? null : wait;
        refusal = (_) => TimeoutException('slow');
        for (final item in ['slow-0', 'slow-1', 'slow-2']) {
          await queue(item, owners: ['parent'], priority: 1);
        }
        await queue('fine', owners: ['parent']);
        await timers.run(resume);
        await passAll();
        expect(served['fine'], const Duration(minutes: 6, seconds: 30));
      });

      for (final has in [true, false]) {
        test(
          'for a whole server needs two slow downloads in a row, not ${has ? 'a good one' : 'an answer'} between',
          () async {
            health = HealthStatus.online;
            if (has) served = {'other': null};
            refusal = (item) => item == 'other' ? StateError('no file') : TimeoutException('slow');
            for (final (i, item) in ['one', 'other', 'two', 'three', 'four'].indexed) {
              await queue(item, owners: ['parent'], priority: 9 - i);
            }
            await timers.run(resume);
            expect(asked, [
              for (final item in ['one', 'other', 'two', 'three']) 'jf/parent:$item',
            ]);
          },
        );
      }

      test('for a whole server is counted anew after a new start', () async {
        health = HealthStatus.online;
        refusal = (_) => TimeoutException('slow');
        await queue('one', owners: ['parent']);
        await timers.run(resume);
        asked.clear();
        for (final item in ['two', 'three']) {
          await queue(item, owners: ['parent']);
        }
        await timers.run(resume);
        expect(asked, unorderedEquals(['jf/parent:two', 'jf/parent:three']));
      });

      test('that was in vain does not count with real failures', () async {
        health = HealthStatus.online;
        signedIn['other'] = 'other/parent';
        refusal = (item) => item == 'slow' ? TimeoutException('slow') : StateError('no file');
        await queue('slow', owners: ['parent']);
        await timers.run(resume);
        for (final wait in [30, 120, 300, 300]) {
          await pass(Duration(seconds: wait));
        }
        expect(await status('slow'), DownloadStatus.queued.index);
        for (final item in ['no-1', 'no-2']) {
          await queue(item, owners: ['parent']);
        }
        final last = holdFor['slow'] = Completer<void>();
        asked.clear();
        await pass(const Duration(seconds: 300));
        expect(asked, ['jf/parent:no-1', 'jf/parent:no-2', 'jf/parent:slow']);
        await queueElsewhere('late');
        last.complete();
        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(await status('slow'), DownloadStatus.failed.index);
        expect(asked.last, 'other/parent:late');
      });

      test('that was in vain does not stop the queue', () async {
        health = HealthStatus.online;
        final slow = [for (var i = 0; i < 4; i++) 'slow-$i'];
        for (final item in slow) {
          await queue(item, owners: ['parent']);
        }
        refusal = (_) => TimeoutException('slow');
        await timers.run(resume);
        await passAll();
        expect(await waiting(), isEmpty);
        for (final item in slow) {
          expect(await status(item), DownloadStatus.failed.index);
        }
      });

      test('keeps a download that two profiles have when one leaves during the question', () async {
        await queue('shared', owners: ['parent', 'kid']);
        final probing = holdProbe = Completer<void>();
        await timers.run(resume);
        expect(probed, ['jf/parent']);
        profile.value = 'kid';
        signedIn['jf'] = 'jf/kid';
        holdProbe = null;
        final again = holdFor['shared'] = Completer<void>();
        probing.complete();
        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(asked, ['jf/parent:shared', 'jf/kid:shared']);
        expect(await status('shared'), isNot(DownloadStatus.failed.index));
        again.complete();
        await Future<void>.delayed(const Duration(milliseconds: 150));
      });

      for (final (what, act, left) in <(String, Future<void> Function(), DownloadStatus?)>[
        ('cancelled', () => manager.cancelDownload('jf:one'), DownloadStatus.cancelled),
        ('paused', () => manager.pauseDownload('jf:one'), DownloadStatus.paused),
        ('deleted', () => manager.deleteDownload('jf:one'), null),
      ]) {
        test('leaves a download alone that is $what during the question', () async {
          await queue('one', owners: ['parent']);
          refusal = (_) => TimeoutException('slow');
          health = HealthStatus.online;
          final probing = holdProbe = Completer<void>();
          await timers.run(resume);
          expect(probed, ['jf/parent']);
          await act();
          probing.complete();
          await Future<void>.delayed(const Duration(milliseconds: 150));
          expect(await status('one'), left?.index);
          expect(await waiting(), isEmpty);
          expect(timers.active, 0);
        });
      }

      for (final (what, remove) in [
        ('cancelled', () => manager.cancelDownload('jf:one')),
        ('deleted', () => manager.deleteDownload('jf:one')),
      ]) {
        test('starts anew for a download that was $what and asked for again', () async {
          await queue('one', owners: ['parent']);
          refusal = (_) => const SocketException('gone');
          for (var i = 0; i < 5; i++) {
            await timers.run(resume);
          }
          expect(await status('one'), DownloadStatus.queued.index);
          await remove();
          await db.deleteDownload('jf:one');
          await queue('one', owners: ['parent']);
          await timers.run(resume);
          expect(asked, hasLength(6));
          expect(await status('one'), DownloadStatus.queued.index);
        });
      }

      for (final (what, error) in [
        ('too late', MediaServerHttpException(type: MediaServerHttpErrorType.receiveTimeout)),
        ('401', MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: 401)),
      ]) {
        test('is also for a server that does not say what the item is: $what', () async {
          health = HealthStatus.online;
          itemRefusal = error;
          await queue('one', owners: ['parent']);
          await timers.run(resume);
          expect(await status('one'), DownloadStatus.queued.index);
          itemRefusal = StateError('no such item');
          await timers.run(resume);
          expect(await status('one'), DownloadStatus.failed.index);
        });
      }

      test('does not change what three real failures do', () async {
        health = HealthStatus.online;
        for (final (i, item) in ['no-1', 'slow', 'no-2', 'no-3', 'no-4'].indexed) {
          await queue(item, owners: ['parent'], priority: 9 - i);
        }
        refusal = (item) => item == 'slow' ? TimeoutException('slow') : StateError('no file');
        await timers.run(resume);
        expect(asked, [
          for (final item in ['no-1', 'slow', 'no-2', 'no-3']) 'jf/parent:$item',
        ]);
      });

      for (final code in [403, 404]) {
        test('three real failures, $code, stop only their own server', () async {
          signedIn['other'] = 'other/parent';
          health = HealthStatus.online;
          final fine = [for (var i = 0; i < 5; i++) 'fine-$i'];
          served = {for (final item in fine) item: null};
          refusal = (_) => MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: code);
          for (var i = 0; i < 10; i++) {
            await queue('no-$i', owners: ['parent'], priority: 1);
          }
          for (final item in fine) {
            await queueElsewhere(item);
          }
          await timers.run(resume);
          expect(asked.where((a) => a.startsWith('jf')), hasLength(3));
          expect(served.values, everyElement(Duration.zero));
          expect(await waiting(), hasLength(7));
        });
      }

      test('that ends does not start a server again that three real failures stopped', () async {
        signedIn['other'] = 'other/parent';
        health = HealthStatus.online;
        refusal = (item) => item == 'slow' ? TimeoutException('slow') : StateError('no file');
        for (var i = 0; i < 10; i++) {
          await queue('no-$i', owners: ['parent'], priority: 1);
        }
        await queueElsewhere('slow');
        await timers.run(resume);
        expect(asked, hasLength(4));
        asked.clear();
        await pass(const Duration(seconds: 30));
        expect(asked, ['other/parent:slow']);

        // One of its own does, and so does pressing.
        await queue('slow', owners: ['parent'], priority: 9);
        await timers.run(() => manager.retryDownload('jf:no-0', client('jf', 'jf/parent')));
        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(asked.where((a) => a.startsWith('jf')), hasLength(4));
        asked.clear();
        await pass(const Duration(seconds: 30));
        expect(asked.where((a) => a.startsWith('jf')), hasLength(greaterThanOrEqualTo(3)));
      });

      test('three real failures are three in a row', () async {
        health = HealthStatus.online;
        served = {'fine': null};
        final items = ['no-1', 'no-2', 'fine', 'no-3', 'no-4', 'no-5', 'no-6'];
        for (final (i, item) in items.indexed) {
          await queue(item, owners: ['parent'], priority: 9 - i);
        }
        await timers.run(resume);
        expect(asked, [for (final item in items.take(6)) 'jf/parent:$item']);
      });

      test('three real failures are over for a server that finishes a download, not for another', () async {
        health = HealthStatus.online;
        for (var i = 0; i < 10; i++) {
          await queue('no-$i', owners: ['parent']);
        }
        await timers.run(resume);
        final failed = asked.map((a) => a.split(':').last).toList();
        for (final (i, (server, tries)) in [('other', 3), ('jf', 6)].indexed) {
          await db.insertDownload(
            serverId: ServerId(server),
            ratingKey: 'running',
            globalKey: '$server:running',
            type: 'movie',
            status: DownloadStatus.downloading.index,
          );
          await db.updateBgTaskId('$server:running', 'task-$server');
          await manager.debugHandleTaskStatus(
            TaskStatusUpdate(_downloadTask('task-$server', '$server:running'), TaskStatus.complete),
          );
          await timers.run(() => manager.debugPerformAutoRetry('jf:${failed[i]}'));
          await Future<void>.delayed(const Duration(milliseconds: 150));
          expect(asked, hasLength(tries), reason: server);
        }
      });

      test('for the network starts a server again that three real failures stopped', () async {
        final network = _Network();
        manager.setOfflineSource(network);
        health = HealthStatus.online;
        for (var i = 0; i < 5; i++) {
          await queue('no-$i', owners: ['parent']);
        }
        await timers.run(resume);
        expect(asked, hasLength(3));
        network.isOffline = true;
        await timers.run(resume);
        network.isOffline = false;
        await pass(const Duration(seconds: 30));
        expect(asked, hasLength(5));
      });

      test('is not cut short by a second round right after the first', () async {
        health = HealthStatus.online;
        await queue('slow', owners: ['parent'], priority: 9);
        await queue('two', owners: ['parent'], priority: 8);
        await park('pressed');
        final held = Completer<void>();
        refusal = (item) => item == 'slow' ? TimeoutException('slow') : StateError('no file');
        holdFor = {'two': held};
        await timers.run(() async {
          await resume();
          expect(asked, ['jf/parent:slow', 'jf/parent:two']);
          await manager.retryDownload('jf:pressed', client('jf', 'jf/parent'));
          held.complete();
          await Future<void>.delayed(const Duration(milliseconds: 150));
        });
        expect(asked, ['jf/parent:slow', 'jf/parent:two', 'jf/parent:pressed']);
      });

      test('ends for one while another waits on', () async {
        health = HealthStatus.online;
        signedIn['other'] = 'other/parent';
        await queueElsewhere('one');
        refusal = (_) => TimeoutException('slow');
        await timers.run(resume);
        await pass(const Duration(seconds: 10));
        await park('pressed');
        await timers.run(() => manager.retryDownload('jf:pressed', client('jf', 'jf/parent')));
        await pass(Duration.zero);
        expect(asked, ['other/parent:one', 'jf/parent:pressed']);

        // Nothing is left of the first, so nothing but the timer is about the rest.
        asked.clear();
        refusal = (_) => StateError('no file');
        await pass(const Duration(seconds: 20));
        expect(asked, ['other/parent:one']);
        expect(timers.active, 1);
        await pass(const Duration(seconds: 10));
        expect(asked, ['other/parent:one', 'jf/parent:pressed']);
      });

      for (final (what, change, after) in <(String, void Function(), List<String>)>[
        ('the server is hidden', () => signedIn.clear(), []),
        ('the server is away', () => offline.add('jf'), []),
        ('the profile left', () => profile.value = 'kid', []),
        ('the account is another', () => signedIn['jf'] = 'jf/other', ['jf/other:one']),
      ]) {
        for (final state in [HealthStatus.online, HealthStatus.authError]) {
          test('is followed by a new look at who may, ${state.name}: $what', () async {
            health = state;
            await queue('one', owners: ['parent']);
            refusal = (_) => TimeoutException('slow');
            await timers.run(resume);
            expect(asked, ['jf/parent:one']);
            asked.clear();
            probed.clear();
            change();
            await pass(const Duration(seconds: 30));
            expect(asked, after);
            expect(probed, [for (final item in after) item.split(':').first]);
          });
        }
      }

      test('is each server its own', () async {
        signedIn['other'] = 'other/parent';
        await queue('one', owners: ['parent']);
        refusal = (_) => const SocketException('gone');
        await timers.run(resume);
        await pass(const Duration(seconds: 30));
        expect(asked, ['jf/parent:one', 'jf/parent:one']);

        // The first now waits two minutes, the second half of one.
        asked.clear();
        await queueElsewhere('two');
        await timers.run(() => manager.retryDownload('other:two', client('other', 'other/parent')));
        await pass(Duration.zero);
        expect(asked, ['other/parent:two']);
        await pass(const Duration(seconds: 30));
        expect(asked, ['other/parent:two', 'other/parent:two']);
        await pass(const Duration(seconds: 89));
        expect(asked, hasLength(2));
        await pass(const Duration(seconds: 1));
        expect(asked.last, 'jf/parent:one');
        expect(asked, hasLength(3));
      });

      for (final (what, leave) in <(String, void Function())>[
        ('is hidden', () => signedIn.clear()),
        ('is of a profile that left', () => profile.value = 'kid'),
        ('is known to be away', () => offline.add('jf')),
      ]) {
        test('asks nothing of a server that $what', () async {
          await queue('one', owners: ['parent']);
          final preparing = hold = Completer<void>();
          refusal = (_) => TimeoutException('slow');
          await timers.run(() async {
            await resume();
            leave();
            hold = null;
            preparing.complete();
            await Future<void>.delayed(const Duration(milliseconds: 150));
          });
          expect(probed, isEmpty);
          for (var i = 0; i < 10; i++) {
            await pass(const Duration(minutes: 5));
          }
          expect(probed, isEmpty);
          expect(asked, ['jf/parent:one']);
          expect(await status('one'), DownloadStatus.queued.index);

          signedIn['jf'] = 'jf/parent';
          profile.value = 'parent';
          offline.clear();
          refusal = (_) => StateError('no file');
          await timers.run(resume);
          expect(asked, ['jf/parent:one', 'jf/parent:one']);
        });
      }

      test('asks nothing on a device without a network', () async {
        final network = _Network();
        manager.setOfflineSource(network);
        await queue('one', owners: ['parent']);
        refusal = (_) {
          network.isOffline = true;
          return TimeoutException('slow');
        };
        await timers.run(resume);
        expect(asked, ['jf/parent:one']);
        expect(probed, isEmpty);
      });

      test('keeps a download whose server is hidden while that is asked', () async {
        await queue('one', owners: ['parent']);
        final probing = holdProbe = Completer<void>();
        await timers.run(resume);
        expect(probed, ['jf/parent']);
        signedIn.clear();
        probing.complete();
        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(await status('one'), DownloadStatus.queued.index);
        expect(await waiting(), ['jf:one']);
      });

      test('of one download is over when it is pressed, or cancelled and asked for again', () async {
        health = HealthStatus.online;
        await queue('one', owners: ['parent']);
        refusal = (_) => TimeoutException('slow');
        await timers.run(resume);
        await timers.run(() => manager.resumeDownload('jf:one', client('jf', 'jf/parent')));
        await pass(Duration.zero);
        expect(asked, hasLength(2));
        await timers.run(() => manager.retryDownload('jf:one', client('jf', 'jf/parent')));
        await pass(Duration.zero);
        expect(asked, hasLength(3));

        await manager.cancelDownload('jf:one');
        await manager.deleteDownload('jf:one');
        await queue('one', owners: ['parent']);
        await queueElsewhere('two');
        signedIn['other'] = 'other/parent';
        await timers.run(() => manager.retryDownload('other:two', client('other', 'other/parent')));
        await pass(Duration.zero);
        expect(asked.skip(3), unorderedEquals(['jf/parent:one', 'other/parent:two']));
      });

      for (final (what, press) in [
        ('Resume', () => manager.resumeDownload('jf:pressed', client('jf', 'jf/parent'))),
        ('Try again', () => manager.retryDownload('jf:pressed', client('jf', 'jf/parent'))),
      ]) {
        test('is over after $what', () async {
          await queue('one', owners: ['parent'], priority: 1);
          await park('pressed');
          await db.setAutoPaused('jf:pressed', false);
          refusal = (_) => const SocketException('gone');
          await timers.run(resume);
          expect(asked, ['jf/parent:one']);
          refusal = (_) => StateError('no file');
          await press();
          await Future<void>.delayed(const Duration(milliseconds: 150));
          expect(asked, contains('jf/parent:pressed'));
        });

        test('three failures do not keep $what from trying', () async {
          for (var i = 0; i < 3; i++) {
            await queue('film-$i', owners: ['parent']);
          }
          await park('pressed');
          await db.setAutoPaused('jf:pressed', false);
          await resume();
          expect(asked, hasLength(3));
          await press();
          await Future<void>.delayed(const Duration(milliseconds: 150));
          expect(asked, contains('jf/parent:pressed'));
        });
      }

      test('starts anew for a download that failed and is tried again', () async {
        await queue('one', owners: ['parent']);
        refusal = (_) => const SocketException('gone');
        for (var i = 0; i < 6; i++) {
          await timers.run(resume);
        }
        expect(await status('one'), DownloadStatus.failed.index);
        await timers.run(() => manager.retryDownload('jf:one', client('jf', 'jf/parent')));
        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(asked, hasLength(7));
        expect(await status('one'), DownloadStatus.queued.index);
      });
    });

    test('nothing is asked of a server that is known to be away', () async {
      signedIn['other'] = 'other/parent';
      offline.add('jf');
      await queue('one', owners: ['parent']);
      await park('parked');
      await resume();
      expect(asked, isEmpty);
      expect(await waiting(), ['jf:one']);
      expect((await db.getDownloadedMedia('jf:parked'))?.autoPaused, isTrue);

      offline.clear();
      await resume();
      expect(asked, containsAll(['jf/parent:one', 'jf/parent:parked']));
    });

    for (final (what, error, status) in [
      ('waits for it', 'Connection timed out', DownloadStatus.paused),
      ('fails when the disk is full', 'ENOSPC', DownloadStatus.failed),
    ]) {
      test('a running download whose server went away $what', () async {
        await park('kept', task: 'task');
        await db.updateDownloadStatus('jf:kept', DownloadStatus.downloading.index);
        offline.add('jf');
        await manager.debugHandleTaskStatus(
          TaskStatusUpdate(_downloadTask('task', 'jf:kept'), TaskStatus.failed, TaskException(error)),
        );
        final row = await db.getDownloadedMedia('jf:kept');
        expect(row?.status, status.index);
        expect(row?.autoPaused, status == DownloadStatus.paused);
        expect(manager.debugHasRetry('jf:kept'), isFalse);
      });
    }

    test('a retry that comes due while the server is away waits for it', () async {
      await park('kept', task: 'task');
      await db.updateDownloadStatus('jf:kept', DownloadStatus.failed.index);
      offline.add('jf');
      await manager.debugPerformAutoRetry('jf:kept');
      expect(resumedTasks, isEmpty);
      expect((await db.getDownloadedMedia('jf:kept'))?.autoPaused, isTrue);

      offline.clear();
      await resume();
      expect(resumedTasks, ['task']);
    });

    test('three failures do not keep a new start from trying', () async {
      for (var i = 0; i < 5; i++) {
        await queue('film-$i', owners: ['parent']);
      }
      await resume();
      expect(asked, hasLength(3));
      await resume();
      expect(asked, hasLength(5));
    });

    group('a download with kept bytes', () {
      /// Each way a kept task is taken up again.
      final ways = <String, Future<void> Function()>{
        'by itself': () => manager.debugResumeAutoPausedDownloads(),
        'when pressed': () => manager.resumeDownload('jf:kept', client('jf', 'jf/parent')),
        'when tried again': () => manager.retryDownload('jf:kept', client('jf', 'jf/parent')),
        'after a failure': () async {
          await db.updateDownloadStatus('jf:kept', DownloadStatus.failed.index);
          await manager.debugPerformAutoRetry('jf:kept');
        },
        'after a stop by the system': () async {
          await db.updateDownloadStatus('jf:kept', DownloadStatus.downloading.index);
          await manager.debugHandleTaskStatus(TaskStatusUpdate(_downloadTask('task', 'jf:kept'), TaskStatus.canceled));
        },
      };
      for (final MapEntry(key: way, value: resumeIt) in ways.entries) {
        test('goes on $way', () async {
          await park('kept', task: 'task');
          await resumeIt();
          expect(resumedTasks, ['task']);
        });

        for (final (who, leave) in <(String, void Function())>[
          ('for another profile', () => profile.value = 'kid'),
          ('without its server', () => signedIn.clear()),
        ]) {
          test('waits $who: $way', () async {
            await park('kept', task: 'task');
            leave();
            await resumeIt();
            await Future<void>.delayed(const Duration(milliseconds: 50));
            expect(resumedTasks, isEmpty);
            expect(asked, isEmpty);
            final row = await db.getDownloadedMedia('jf:kept');
            expect(row?.status, DownloadStatus.paused.index);
            expect(row?.autoPaused, isTrue);
            expect(row?.bgTaskId, 'task');

            profile.value = 'parent';
            signedIn['jf'] = 'jf/parent';
            await resume();
            expect(resumedTasks, ['task']);
          });
        }
      }
    });

    test('a retry that comes due for a profile that left parks the download', () async {
      await queue('of-parent', owners: ['parent']);
      await db.updateDownloadStatus('jf:of-parent', DownloadStatus.downloading.index);
      await db.updateBgTaskId('jf:of-parent', 'task');
      profile.value = 'kid';
      // The parent's server is not the kid's at all.
      signedIn.clear();
      final failed = TaskStatusUpdate(_downloadTask('task', 'jf:of-parent'), TaskStatus.failed);
      await manager.debugHandleTaskStatus(failed);
      expect(manager.debugHasRetry('jf:of-parent'), isTrue);
      await manager.debugPerformAutoRetry('jf:of-parent');
      expect((await db.getDownloadedMedia('jf:of-parent'))?.autoPaused, isTrue);
      expect(asked, isEmpty);
    });
  });
}

/// Notes who is asked for a file, and never has one.
class _Network extends ChangeNotifier implements OfflineModeSource {
  @override
  bool isOffline = false;
}

/// Holds the timers that wait five seconds or more until [elapse] says that time
/// has passed. Everything shorter, and the database, runs as usual.
class _HeldTimers {
  Duration now = Duration.zero;
  final List<_HeldTimer> _held = [];

  Future<void> run(Future<void> Function() body) => runZoned(
    body,
    zoneSpecification: ZoneSpecification(
      createTimer: (self, parent, zone, duration, callback) {
        if (duration < const Duration(seconds: 5)) return parent.createTimer(zone, duration, callback);
        final timer = _HeldTimer(now + duration, callback);
        _held.add(timer);
        return timer;
      },
    ),
  );

  int get active => _held.where((timer) => timer.isActive).length;

  /// The time until the next one, or null without any.
  Duration? get next {
    final due = [
      for (final timer in _held)
        if (timer.isActive) timer.due - now,
    ];
    return due.isEmpty ? null : due.reduce((a, b) => a < b ? a : b);
  }

  void elapse(Duration time) {
    now += time;
    for (final timer in _held.where((timer) => timer.isActive && timer.due <= now).toList()) {
      timer.isActive = false;
      timer.callback();
    }
  }
}

/// Answers each key one time.
class _Once extends MapView<String, HealthStatus> {
  _Once(super.map);

  @override
  HealthStatus? operator [](Object? key) => remove(key);
}

class _HeldTimer implements Timer {
  _HeldTimer(this.due, this.callback);

  final Duration due;
  final void Function() callback;

  @override
  bool isActive = true;

  @override
  int get tick => isActive ? 0 : 1;

  @override
  void cancel() => isActive = false;
}

class _AskedClient extends _ScopedJellyfinClient {
  _AskedClient({
    required super.serverId,
    required super.scopedServerId,
    required this.onResolve,
    required this.onItem,
    required this.health,
  });

  /// Always ends in an error.
  final Future<Never> Function(String id) onResolve;
  final Object? Function() onItem;
  final Future<HealthStatus> Function() health;

  @override
  Future<HealthStatus> checkHealth() => health();

  @override
  Future<MediaItem?> fetchItem(String id, {bool useCache = true}) async {
    if (onItem() case final Object error) throw error;
    return MediaItem(id: id, backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: serverId);
  }

  @override
  Future<DownloadResolution> resolveDownload(MediaItem item, {int mediaIndex = 0, String? mediaSourceId}) =>
      onResolve(item.id);
}

DownloadTask _downloadTask(String taskId, String globalKey) {
  return DownloadTask(
    taskId: taskId,
    url: 'https://example.test/video.mp4',
    filename: 'video.mp4',
    directory: 'downloads',
    metaData: globalKey,
  );
}

MediaItem _movie({String? thumbPath}) {
  return MediaItem(
    id: 'item-1',
    backend: MediaBackend.jellyfin,
    kind: MediaKind.movie,
    serverId: ServerId('jf-machine'),
    thumbPath: thumbPath,
  );
}

class _ScopedJellyfinClient implements MediaServerClient, ScopedMediaServerClient {
  _ScopedJellyfinClient({required this.serverId, required this.scopedServerId});

  @override
  final ServerId serverId;

  @override
  final String scopedServerId;

  @override
  MediaBackend get backend => MediaBackend.jellyfin;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePathProvider extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _FakePathProvider(this.root);

  final Directory root;

  @override
  Future<String?> getApplicationDocumentsPath() async => _ensure('documents');

  @override
  Future<String?> getApplicationSupportPath() async => _ensure('support');

  @override
  Future<String?> getApplicationCachePath() async => _ensure('cache');

  @override
  Future<String?> getTemporaryPath() async => _ensure('temp');

  String _ensure(String name) {
    final path = p.join(root.path, name);
    Directory(path).createSync(recursive: true);
    return path;
  }
}

class _FakeHttpClient extends http.BaseClient {
  _FakeHttpClient(this.statusCode, this.body);

  final int statusCode;
  final List<int> body;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return http.StreamedResponse(Stream<List<int>>.value(body), statusCode, request: request);
  }
}

class _ArtworkRepairClient implements MediaServerClient {
  _ArtworkRepairClient({required this.serverId, required this.items});

  @override
  final ServerId serverId;

  final Map<String, MediaItem> items;
  final fetchCounts = <String, int>{};

  @override
  String? get serverName => 'Server';

  @override
  MediaBackend get backend => MediaBackend.plex;

  @override
  Future<MediaItem?> fetchItem(String id) async {
    fetchCounts[id] = (fetchCounts[id] ?? 0) + 1;
    return items[id];
  }

  @override
  List<DownloadArtworkSpec> resolveDownloadArtwork(MediaItem item) {
    return buildArtworkSpecs(item, (path) => 'https://example.test$path');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
