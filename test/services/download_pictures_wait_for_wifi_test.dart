import 'dart:convert';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/database/download_operations.dart';
import 'package:pleya/media/download_resolution.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/media_source_info.dart';
import 'package:pleya/models/download_models.dart';
import 'package:pleya/services/download_artwork_helpers.dart';
import 'package:pleya/services/download_manager_service.dart';
import 'package:pleya/services/download_storage_service.dart';
import 'package:pleya/services/download_task_records.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/preferences/preference_sync_policy.dart';
import 'package:pleya/services/preferences/preference_sync_scope.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/utils/media_server_http_client.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import '../test_helpers/prefs.dart';

/// App 20 (V38): with "Download on WiFi only" on and a mobile connection, a
/// title that is already downloaded still gets its subtitles; its poster,
/// background, logo and chapter pictures wait for Wi-Fi.
void main() {
  const mobile = [ConnectivityResult.mobile];
  const wifi = [ConnectivityResult.wifi];

  late AppDatabase db;
  late List<String> fetched;
  late List<ConnectivityResult> connection;
  late bool serverThere;
  late DownloadStorageService storage;
  // What the server does with a request for [path]: null answers it.
  late Object? Function(String path) refuse;
  // Runs while the manager reads the connection, after the reading is taken.
  Future<void> Function()? whileReading;

  bool isPicture(String path) => path != '/sub.srt';
  List<String> pictures() => fetched.where(isPicture).toList();
  List<String> subtitles() => fetched.where((path) => !isPicture(path)).toList();

  /// A manager on what is stored now: the app as it starts.
  DownloadManagerService open(MediaBackend backend) {
    final client = _Client(backend);
    final manager = DownloadManagerService(
      database: db,
      storageService: storage,
      clientResolver: (serverId, {clientScopeId}) => serverThere ? client : null,
      http: MediaServerHttpClient(client: _RecordingHttpClient(fetched, (path) => refuse(path))),
      downloadsSupportedOverride: true,
      fileDownloaderOverride: () async {},
      nativeResumeOverride: (_) async => true,
      taskRecords: DownloadTaskRecords(allRecords: (_) async => [], deleteRecords: (_) async {}),
      connectivityOverride: () async {
        final seen = connection;
        final during = whileReading;
        whileReading = null;
        await during?.call();
        return seen;
      },
    );
    addTearDown(manager.dispose);
    return manager;
  }

  Future<DownloadManagerService> start({required bool wifiOnly, required MediaBackend backend}) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    DownloadStorageService.resetForTesting();
    final root = await Directory.systemTemp.createTemp('pictures_wait_for_wifi_test_');
    PathProviderPlatform.instance = _FakePathProvider(root);
    final settings = await SettingsService.getInstance();
    await settings.write(SettingsService.downloadOnWifiOnly, wifiOnly);
    storage = DownloadStorageService.instance;
    await storage.initialize(settings);
    refuse = (_) => null;
    whileReading = null;
    db = AppDatabase.forTesting(NativeDatabase.memory());
    // The one cache in this file: every backend falls back on it.
    PlexApiCache.initialize(db);
    fetched = [];
    connection = mobile;
    serverThere = true;

    await db.insertDownload(
      serverId: ServerId('srv'),
      ratingKey: 'film',
      globalKey: 'srv:film',
      type: 'movie',
      status: DownloadStatus.downloading.index,
    );
    await db.updateBgTaskId('srv:film', 'task');
    await db.updateVideoFilePath('srv:film', 'downloads/film.mkv');
    await PlexApiCache.instance.put(ServerId('srv'), '/library/metadata/film', {
      'MediaContainer': {
        'Metadata': [
          {'ratingKey': 'film', 'type': 'movie', 'title': 'Film', 'thumb': '/film-thumb', 'art': '/film-art'},
        ],
      },
    });

    addTearDown(() async {
      await db.close();
      DownloadStorageService.resetForTesting();
      SettingsService.resetForTesting();
      if (await root.exists()) await root.delete(recursive: true);
    });
    return open(backend);
  }

  Future<void> finishVideo(DownloadManagerService manager) async {
    await manager.debugHandleTaskStatus(
      TaskStatusUpdate(
        DownloadTask(
          taskId: 'task',
          url: 'https://example.test/video.mkv',
          filename: 'film.mkv',
          directory: 'downloads',
          metaData: 'srv:film',
        ),
        TaskStatus.complete,
      ),
    );
    // The queue moves on by itself after a download; let it, before the
    // database closes.
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }

  Future<void> serverShowsUp(DownloadManagerService manager, MediaBackend backend) async {
    serverThere = true;
    manager.resumeQueuedDownloads(_Client(backend));
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }

  for (final backend in MediaBackend.values) {
    group(backend.id, () {
      test('a video that ends on mobile: subtitles now, pictures on Wi-Fi', () async {
        final manager = await start(wifiOnly: true, backend: backend);
        await finishVideo(manager);
        expect((await db.getDownloadedMedia('srv:film'))?.status, DownloadStatus.completed.index);
        expect(subtitles(), ['/sub.srt']);
        expect(pictures(), isEmpty);

        // Still mobile: a change of connection that is not Wi-Fi fetches nothing.
        await manager.debugHandleConnectivity(mobile);
        expect(pictures(), isEmpty);

        connection = wifi;
        await manager.debugHandleConnectivity(wifi);
        expect(pictures(), containsAll(['/film-thumb', '/film-art', '/chapter-1']));
        expect(subtitles(), ['/sub.srt'], reason: 'the subtitles are not fetched a second time');
      });

      test('a download that was put right at the start, on mobile: the same', () async {
        final manager = await start(wifiOnly: true, backend: backend);
        // No server when the video ends: everything is left for later.
        serverThere = false;
        await finishVideo(manager);
        expect(fetched, isEmpty);

        await serverShowsUp(manager, backend);
        // Pleya Server has no subtitle files of its own on this path.
        expect(subtitles(), backend == MediaBackend.pleyaServer ? isEmpty : ['/sub.srt']);
        expect(pictures(), isEmpty);

        connection = wifi;
        await manager.debugHandleConnectivity(wifi);
        expect(pictures(), containsAll(['/film-thumb', '/film-art', '/chapter-1']));
        expect(subtitles(), hasLength(backend == MediaBackend.pleyaServer ? 0 : 1));
      });

      test('the repair of missing pictures waits as well, and runs on Wi-Fi', () async {
        final manager = await start(wifiOnly: true, backend: backend);
        await db.updateDownloadStatus('srv:film', DownloadStatus.completed.index);
        await manager.repairMissingArtworkForDownloads();
        expect(fetched, isEmpty);

        connection = wifi;
        await manager.debugHandleConnectivity(wifi);
        expect(pictures(), containsAll(['/film-thumb', '/film-art']));
      });

      test('with the setting off nothing waits on mobile', () async {
        final manager = await start(wifiOnly: false, backend: backend);
        await finishVideo(manager);
        expect(subtitles(), ['/sub.srt']);
        expect(pictures(), containsAll(['/film-thumb', '/film-art', '/chapter-1']));
      });

      test('on Wi-Fi nothing waits', () async {
        final manager = await start(wifiOnly: true, backend: backend);
        connection = wifi;
        await finishVideo(manager);
        expect(subtitles(), ['/sub.srt']);
        expect(pictures(), containsAll(['/film-thumb', '/film-art', '/chapter-1']));
      });
    });
  }

  test('the list of what waits stays on this device: no sync, no export', () {
    const key = DownloadManagerService.picturesWaitingKey;
    expect(PreferenceSyncPolicyRegistry.maySync(key), isFalse);
    expect(PreferenceSyncPolicyRegistry.isExportable(key), isFalse);
    expect(PreferenceSyncPolicyRegistry.policyFor(key).sensitivity, PreferenceSensitivity.runtimeCache);
    expect(PreferenceSyncPolicyRegistry.policyFor(key).scope, PreferenceScopeKind.deviceLocal);
  });

  group('what waits does come', () {
    const backend = MediaBackend.plex;
    const all = ['/film-thumb', '/film-art', '/chapter-1'];

    // I1 of the review of #920: Wi-Fi comes back while a round on mobile is
    // still under way. The round then left the title behind with nothing to
    // fetch it later.
    for (final turns in [1, 3, 8, 20]) {
      test('Wi-Fi comes back $turns turns into a round that started on mobile', () async {
        final manager = await start(wifiOnly: true, backend: backend);
        serverThere = false;
        await finishVideo(manager);
        serverThere = true;
        manager.resumeQueuedDownloads(_Client(backend));
        for (var i = 0; i < turns; i++) {
          await Future<void>.microtask(() {});
        }
        connection = wifi;
        await manager.debugHandleConnectivity(wifi);
        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(pictures(), containsAll(all));
        expect(subtitles(), ['/sub.srt']);
      });
    }

    test('Wi-Fi comes back while a finished video still reads the connection as mobile', () async {
      final manager = await start(wifiOnly: true, backend: backend);
      whileReading = () async {
        connection = wifi;
        await manager.debugHandleConnectivity(wifi);
      };
      await finishVideo(manager);
      expect(pictures(), containsAll(all));
      expect(subtitles(), ['/sub.srt']);
    });

    test('the app closes before there is Wi-Fi: after a restart the pictures still come', () async {
      final first = await start(wifiOnly: true, backend: backend);
      await finishVideo(first);
      expect(pictures(), isEmpty);
      first.dispose();

      // Still mobile at the start: they keep waiting.
      final second = open(backend);
      await serverShowsUp(second, backend);
      expect(pictures(), isEmpty);
      second.dispose();

      // And once more, now on Wi-Fi from the start.
      connection = wifi;
      final third = open(backend);
      await serverShowsUp(third, backend);
      expect(pictures(), containsAll(all));
      expect(subtitles(), ['/sub.srt'], reason: 'only the pictures were left');
    });

    test('a round on Wi-Fi that does not get through leaves them waiting', () async {
      final manager = await start(wifiOnly: true, backend: backend);
      await finishVideo(manager);
      refuse = (path) => isPicture(path) ? const SocketException('gone') : null;
      connection = wifi;
      await manager.debugHandleConnectivity(wifi);
      expect(pictures(), isEmpty);

      refuse = (_) => null;
      await serverShowsUp(manager, backend);
      expect(pictures(), containsAll(all));

      // Done is done: the next round asks for nothing.
      fetched.clear();
      await serverShowsUp(manager, backend);
      expect(fetched, isEmpty);
    });

    test('the same after a restart in between', () async {
      final first = await start(wifiOnly: true, backend: backend);
      await finishVideo(first);
      refuse = (path) => isPicture(path) ? const SocketException('gone') : null;
      connection = wifi;
      await first.debugHandleConnectivity(wifi);
      first.dispose();

      refuse = (_) => null;
      final second = open(backend);
      await serverShowsUp(second, backend);
      expect(pictures(), containsAll(all));
    });

    // Only "it does not exist" is final. A server that is down behind a proxy
    // (5xx), a token that ran out (401, 403) or a server that is busy (429)
    // can have the picture later.
    for (final (status, isFinal) in [
      (404, true),
      (410, true),
      (401, false),
      (403, false),
      (429, false),
      (500, false),
      (502, false),
      (503, false),
    ]) {
      test('a picture answered with $status ${isFinal ? 'is not asked for again' : 'keeps waiting'}', () async {
        final manager = await start(wifiOnly: true, backend: backend);
        await finishVideo(manager);
        final asked = <String>[];
        int? answer = status;
        refuse = (path) {
          if (path != '/chapter-1') return null;
          asked.add(path);
          return answer;
        };
        connection = wifi;
        await manager.debugHandleConnectivity(wifi);
        expect(pictures(), containsAll(['/film-thumb', '/film-art']));
        expect(asked, hasLength(1));

        // The server is itself again by the next round.
        answer = null;
        await serverShowsUp(manager, backend);
        expect(asked, hasLength(isFinal ? 1 : 2));
        expect(pictures().contains('/chapter-1'), !isFinal);

        // One round per event, and nothing left to ask after it.
        await serverShowsUp(manager, backend);
        expect(asked, hasLength(isFinal ? 1 : 2));
      });
    }

    test('a server that keeps refusing is asked once per round, for what is missing only', () async {
      final manager = await start(wifiOnly: true, backend: backend);
      await finishVideo(manager);
      refuse = (path) => path == '/chapter-1' ? 502 : null;
      connection = wifi;
      await manager.debugHandleConnectivity(wifi);
      fetched.clear();
      final asked = <String>[];
      refuse = (path) {
        asked.add(path);
        return path == '/chapter-1' ? 502 : null;
      };
      await serverShowsUp(manager, backend);
      await serverShowsUp(manager, backend);
      expect(asked, ['/chapter-1', '/chapter-1'], reason: 'the pictures that are there are not fetched again');
    });

    test('a download that is deleted meanwhile is let go', () async {
      final manager = await start(wifiOnly: true, backend: backend);
      await finishVideo(manager);
      await db.deleteDownload('srv:film');
      connection = wifi;
      await manager.debugHandleConnectivity(wifi);
      await serverShowsUp(manager, backend);
      expect(pictures(), isEmpty);
    });
  });
}

class _Client implements MediaServerClient {
  _Client(this.backend);

  @override
  final MediaBackend backend;

  @override
  ServerId get serverId => ServerId('srv');

  @override
  String? get serverName => 'Server';

  @override
  Future<MediaItem?> fetchItem(String id) async => null;

  @override
  List<DownloadArtworkSpec> resolveDownloadArtwork(MediaItem item) =>
      buildArtworkSpecs(item, (path) => 'https://example.test$path');

  @override
  Future<DownloadResolution> resolveDownload(MediaItem item, {int mediaIndex = 0}) async => const DownloadResolution(
    videoUrl: null,
    externalSubtitles: [DownloadSubtitleSpec(id: 1, url: 'https://example.test/sub.srt', codec: 'srt')],
  );

  @override
  Future<PlaybackExtras> fetchPlaybackExtras(
    String itemId, {
    String? introPattern,
    String? creditsPattern,
    bool forceChapterFallback = false,
    bool forceRefresh = false,
  }) async => PlaybackExtras(
    chapters: [MediaChapter(id: 1, thumb: '/chapter-1')],
    markers: [],
  );

  @override
  String thumbnailUrl(String? path, {int? width, int? height}) => 'https://example.test$path';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingHttpClient extends http.BaseClient {
  _RecordingHttpClient(this.fetched, this.refuse);

  final List<String> fetched;

  /// An exception to throw, a status code to answer with, or null.
  final Object? Function(String path) refuse;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final refusal = refuse(request.url.path);
    if (refusal is int) return http.StreamedResponse(const Stream<List<int>>.empty(), refusal, request: request);
    if (refusal != null) throw refusal;
    fetched.add(request.url.path);
    return http.StreamedResponse(Stream<List<int>>.value(utf8.encode('image bytes')), 200, request: request);
  }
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
