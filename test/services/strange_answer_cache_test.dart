/// What comes back is JSON, but not from the media server: a proxy or a hotel
/// network that wants a sign-in. What was stored of a title stays then, that of
/// a download above all: after a restart without a network it is all there is.
library;

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/database/download_operations.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_identity.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/models/download_models.dart';
import 'package:pleya/models/plex/plex_config.dart';
import 'package:pleya/providers/download_provider.dart';
import 'package:pleya/services/api_cache.dart';
import 'package:pleya/services/download_manager_service.dart';
import 'package:pleya/services/download_storage_service.dart';
import 'package:pleya/services/jellyfin_api_cache.dart';
import 'package:pleya/services/jellyfin_client.dart';
import 'package:pleya/services/pleya_server_api_cache.dart';
import 'package:pleya/services/pleya_server_client.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/plex_client.dart';

import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'package:pleya/services/unified_catalog/source_resolver.dart';
import 'package:pleya/services/watchlist/watchlist_availability_resolver.dart';

import '../pleya_server/pleya_fake_server.dart';
import '../test_helpers/prefs.dart';

typedef _Reply = ({int status, String body, String type});

_Reply _json(Object body, [int status = 200]) => (status: status, body: jsonEncode(body), type: 'application/json');

final _signIn = _json({'error': 'login_required'});
const _signInPage = (status: 200, body: '<html>Sign in</html>', type: 'text/html');

final _plexFilm = {
  'ratingKey': 'film',
  'type': 'movie',
  'title': 'Mist',
  'Chapter': [
    {'id': 1, 'index': 1, 'startTimeOffset': 0, 'endTimeOffset': 60000},
  ],
  'Media': [
    {
      'id': 1,
      'Part': [
        {'id': 2, 'key': '/library/parts/2/file.mkv', 'Stream': <Object>[]},
      ],
    },
  ],
};

Map<String, Object?> _container(List<Object> metadata) => {
  'MediaContainer': {'size': metadata.length, 'totalSize': metadata.length, 'Metadata': metadata},
};

/// A server that answers [good] by path, until [strange] is set, and then still
/// for what [strangeFor] leaves out.
class _Server {
  _Server(this.good);

  final _Reply? Function(Uri url) good;
  _Reply? strange;
  String strangeFor = '';

  MockClient get http_ => MockClient((request) async {
    final reply =
        (request.url.path.startsWith(strangeFor) ? strange : null) ?? good(request.url) ?? _json(const {}, 404);
    return http.Response(reply.body, reply.status, headers: {'content-type': reply.type});
  });
}

_Server _plexServer() => _Server(
  (url) => switch (url.path) {
    '/library/metadata/film' => _json(_container([_plexFilm])),
    '/library/metadata/film/extras' => _json(
      _container([
        {'ratingKey': 'trailer', 'type': 'clip', 'title': 'Trailer'},
      ]),
    ),
    '/library/metadata/show/children' => _json(
      _container([
        {'ratingKey': 'season', 'type': 'season', 'title': 'Season 1', 'index': 1},
      ]),
    ),
    _ => null,
  },
);

PlexClient _plex(_Server server) => PlexClient.forTesting(
  config: PlexConfig(
    baseUrl: 'https://plex.example',
    token: 'token',
    clientIdentifier: 'client-id',
    product: 'Pleya',
    version: 'test',
  ),
  serverId: ServerId('srv-1'),
  httpClient: server.http_,
);

_Server _jellyfinServer() => _Server((url) {
  if (url.path == '/Users/user-1/Items/film') return _json({'Id': 'film', 'Type': 'Movie', 'Name': 'Mist'});
  if (url.path == '/MediaSegments/film') {
    return _json({
      'Items': [
        {'Id': 'a', 'ItemId': 'film', 'Type': 'Intro', 'StartTicks': 0, 'EndTicks': 600000000},
      ],
      'TotalRecordCount': 1,
    });
  }
  if (url.path == '/Items') {
    final folders = url.queryParameters['IncludeItemTypes']?.contains('Folder') ?? false;
    return _json({
      'Items': [
        if (!folders) {'Id': 'episode', 'Type': 'Episode', 'Name': 'Fog'},
      ],
      'TotalRecordCount': folders ? 0 : 1,
    });
  }
  return null;
});

JellyfinClient _jellyfin(_Server server) => JellyfinClient.forTesting(
  connection: JellyfinConnection(
    id: 'srv-1/user-1',
    baseUrl: 'https://jf.example',
    serverName: 'Home',
    serverMachineId: 'srv-1',
    userId: 'user-1',
    userName: 'viewer',
    accessToken: 'tok',
    deviceId: 'dev',
    createdAt: DateTime.fromMillisecondsSinceEpoch(0),
  ),
  httpClient: server.http_,
);

class _FakePathProvider extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _FakePathProvider(this.root);
  final Directory root;

  @override
  Future<String?> getApplicationSupportPath() async => root.path;

  @override
  Future<String?> getApplicationDocumentsPath() async => root.path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory directory;
  late AppDatabase db;

  void open() {
    db = AppDatabase.forTesting(NativeDatabase(File('${directory.path}/pleya.db')));
    PlexApiCache.initialize(db);
    JellyfinApiCache.initialize(db);
    PleyaServerApiCache.initialize(db);
  }

  setUp(() {
    resetSharedPreferencesForTest();
    directory = Directory.systemTemp.createTempSync('strange_answer');
    PathProviderPlatform.instance = _FakePathProvider(directory);
    open();
  });
  tearDown(() async {
    await db.close();
    directory.deleteSync(recursive: true);
  });

  /// Every stored row, by key.
  Future<Map<String, String>> stored() async => {
    for (final row in await db.select(db.apiCache).get()) row.cacheKey: row.data,
  };

  group('a downloaded film after strange JSON and a restart without a network', () {
    final clients = <String, (MediaServerClient, _Server) Function()>{
      'plex': () {
        final server = _plexServer();
        return (_plex(server), server);
      },
      'jellyfin': () {
        final server = _jellyfinServer();
        return (_jellyfin(server), server);
      },
    };
    for (final MapEntry(key: name, value: make) in clients.entries) {
      test('$name: is still in the list, and its page still opens', () async {
        var (client, server) = make();
        if (client is JellyfinClient) {
          await db
              .into(db.connections)
              .insert(
                ConnectionsCompanion.insert(
                  id: client.cacheServerId,
                  kind: 'jellyfin',
                  displayName: 'Home',
                  configJson: jsonEncode({
                    'baseUrl': 'https://jf.example',
                    'serverName': 'Home',
                    'serverMachineId': 'srv-1',
                    'userId': 'user-1',
                    'userName': 'viewer',
                    'accessToken': 'tok',
                    'deviceId': 'dev',
                  }),
                  createdAt: 0,
                ),
              );
        }
        await client.fetchItem('film');
        await ApiCache.forBackend(client.backend).pinForOffline(ServerId(client.cacheServerId), 'film');
        await db
            .into(db.downloadedMedia)
            .insert(
              DownloadedMediaCompanion.insert(
                serverId: 'srv-1',
                clientScopeId: Value(client.cacheServerId),
                ratingKey: 'film',
                globalKey: 'srv-1:film',
                type: 'movie',
                status: DownloadStatus.completed.index,
              ),
            );
        await db.addDownloadOwner(profileId: 'viewer', globalKey: 'srv-1:film');

        server.strange = _signIn;
        await client.fetchItem('film');
        client.close();

        await db.close();
        open();
        final manager = DownloadManagerService(
          database: db,
          storageService: DownloadStorageService.instance,
          clientResolver: (serverId, {clientScopeId}) => null,
        )..recoveryFuture = Future<void>.value();
        final downloads = DownloadProvider(downloadManager: manager, database: db);
        downloads.setActiveProfileId('viewer');
        await downloads.ensureInitialized();
        await pumpEventQueue();
        expect([for (final film in downloads.downloadedMovies) film.title], ['Mist']);
        (client, server) = make();
        client.setOfflineMode(true);
        expect((await client.fetchItem('film'))?.title, 'Mist');

        client.close();
        downloads.dispose();
        manager.dispose();
      });
    }
  });

  group('plex: strange JSON leaves what is stored alone', () {
    final reads = <String, Future<Object?> Function(PlexClient client)>{
      'the title': (c) => c.fetchItem('film'),
      'the title page': (c) => c.fetchItemWithOnDeck('film'),
      'chapters and markers': (c) => c.fetchPlaybackExtras('film', forceRefresh: true),
      'playback': (c) => c.getVideoPlaybackData('film'),
      'extras': (c) => c.fetchExtras('film'),
      'seasons': (c) => c.fetchChildren('show'),
    };
    for (final MapEntry(key: name, value: read) in reads.entries) {
      test(name, () async {
        final server = _plexServer();
        final client = _plex(server);
        await read(client);
        final before = await stored();
        expect(before, isNotEmpty);
        for (final strange in [
          _signIn,
          _signInPage,
          _json({'MediaContainer': 'login_required'}),
        ]) {
          server.strange = strange;
          try {
            await read(client);
          } catch (_) {}
          expect(await stored(), before, reason: strange.body);
        }
        client.close();
      });
    }

    test('halfway a long list, and the whole list is shown', () async {
      List<Object> episodes(int from, int to) => [
        for (var i = from; i < to; i++) {'ratingKey': 'e$i', 'type': 'episode', 'title': 'Episode $i', 'index': i},
      ];
      var signedOut = false;
      final client = _plex(
        _Server((url) {
          final start = int.parse(url.queryParameters['X-Plex-Container-Start'] ?? '0');
          if (start > 0 && signedOut) return _signIn;
          return _json({
            'MediaContainer': {'totalSize': 250, 'Metadata': start == 0 ? episodes(0, 200) : episodes(200, 250)},
          });
        }),
      );
      expect(await client.fetchChildren('season'), hasLength(250));
      final before = await stored();
      signedOut = true;
      expect(await client.fetchChildren('season'), hasLength(250));
      expect(await stored(), before);
      client.close();
    });

    test('an answer of the server without the title leaves the title alone', () async {
      final server = _plexServer();
      final client = _plex(server);
      await client.fetchItem('film');
      final before = await stored();
      for (final empty in [
        _container(const []),
        {
          'MediaContainer': {'size': 0},
        },
        {
          'MediaContainer': {'friendlyName': 'Home', 'machineIdentifier': 'srv-1'},
        },
      ]) {
        server.strange = _json(empty);
        expect(await client.fetchItem('film'), isNull);
        await client.fetchPlaybackExtras('film', forceRefresh: true);
        expect(await stored(), before, reason: '$empty');
      }
      client.setOfflineMode(true);
      expect((await client.fetchItem('film'))?.title, 'Mist');
      client.close();
    });

    test('an empty list of extras is stored', () async {
      final server = _plexServer();
      final client = _plex(server);
      await client.fetchExtras('film');
      server.strange = _json({
        'MediaContainer': {'size': 0},
      });
      expect(await client.fetchExtras('film'), isEmpty);
      client.setOfflineMode(true);
      expect(await client.fetchExtras('film'), isEmpty);
      client.close();
    });

    test('nor is it stored where there was nothing, for file info and chapters', () async {
      final server = _plexServer()..strange = _signIn;
      final client = _plex(server);
      final film = MediaItem(id: 'film', backend: MediaBackend.plex, kind: MediaKind.movie, serverId: 'srv-1');
      await client.getFileInfo(film);
      await client.fetchPlaybackExtras('film');
      expect(await stored(), isEmpty);
      client.close();
    });

    test('an empty list of the server itself is stored', () async {
      final server = _plexServer();
      final client = _plex(server);
      await client.fetchChildren('show');
      server.strange = _json(_container(const []));
      expect(await client.fetchChildren('show'), isEmpty);
      client.setOfflineMode(true);
      expect(await client.fetchChildren('show'), isEmpty);
      client.close();
    });
  });

  group('jellyfin: strange JSON leaves what is stored alone', () {
    final reads = <String, Future<Object?> Function(JellyfinClient client)>{
      'the title': (c) => c.fetchItem('film'),
      'chapters and markers': (c) => c.fetchPlaybackExtras('film', forceRefresh: true),
      'episodes': (c) => c.fetchChildren('season'),
      'a folder': (c) => c.fetchLibraryFolders('folder'),
    };
    for (final MapEntry(key: name, value: read) in reads.entries) {
      test(name, () async {
        final server = _jellyfinServer();
        final client = _jellyfin(server);
        await read(client);
        final before = await stored();
        expect(before, isNotEmpty);
        for (final strange in [_signIn, _signInPage]) {
          server.strange = strange;
          try {
            await read(client);
          } catch (_) {}
          expect(await stored(), before, reason: strange.body);
        }
        client.close();
      });
    }

    test('halfway a long list', () async {
      var signedOut = false;
      final client = _jellyfin(
        _Server((url) {
          if (url.path != '/Items') return null;
          final start = int.parse(url.queryParameters['StartIndex']!);
          if (start > 0 && signedOut) return _signIn;
          return _json({
            'Items': [
              for (var i = start; i < start + (start == 0 ? 500 : 50); i++)
                {'Id': 'e$i', 'Type': 'Episode', 'Name': 'Episode $i', 'IndexNumber': i},
            ],
            'TotalRecordCount': 550,
          });
        }),
      );
      expect(await client.fetchChildren('season'), hasLength(550));
      final before = await stored();
      signedOut = true;
      expect(await client.fetchChildren('season'), hasLength(550));
      expect(await stored(), before);
      client.close();
    });

    test('the markers of the server are stored', () async {
      final client = _jellyfin(_jellyfinServer());
      final online = (await client.fetchPlaybackExtras('film')).markers;
      expect(online, hasLength(1));
      client.setOfflineMode(true);
      expect((await client.fetchPlaybackExtras('film')).markers, hasLength(1));
      client.close();
    });

    test('a folder of which one half is strange', () async {
      for (final strangeHalf in ['IncludeItemTypes', 'ExcludeItemTypes']) {
        var signedOut = false;
        final client = _jellyfin(
          _Server(
            (url) => signedOut && url.queryParameters.containsKey(strangeHalf)
                ? _signIn
                : _json({
                    'Items': [
                      if (url.queryParameters.containsKey('IncludeItemTypes'))
                        {'Id': 'sub', 'Type': 'Folder', 'Name': 'Sub', 'IsFolder': true}
                      else
                        {'Id': 'episode', 'Type': 'Episode', 'Name': 'Fog'},
                    ],
                    'TotalRecordCount': 1,
                  }),
          ),
        );
        expect(await client.fetchLibraryFolders('folder'), hasLength(2));
        final before = await stored();
        signedOut = true;
        expect(await client.fetchLibraryFolders('folder'), hasLength(2), reason: strangeHalf);
        expect(await stored(), before, reason: strangeHalf);
        client.close();
      }
    });

    test('the markers alone', () async {
      final server = _jellyfinServer();
      final client = _jellyfin(server);
      expect((await client.fetchPlaybackExtras('film')).markers, isNotEmpty);
      final before = await stored();
      server
        ..strange = _signIn
        ..strangeFor = '/MediaSegments';
      await client.fetchPlaybackExtras('film');
      expect(await stored(), before);
      client.close();
    });

    test('an empty list of the server itself is stored', () async {
      final server = _jellyfinServer();
      final client = _jellyfin(server);
      await client.fetchChildren('season');
      server.strange = _json({'Items': <Object>[], 'TotalRecordCount': 0});
      expect(await client.fetchChildren('season'), isEmpty);
      client.setOfflineMode(true);
      expect(await client.fetchChildren('season'), isEmpty);
      client.close();
    });
  });

  test('pleya server: strange JSON leaves the title alone', () async {
    final fake = PleyaFakeServer()..addLibrary(id: 'films', title: 'Films', kind: 'movies');
    fake.addItem(id: 'film', kind: 'movie', title: 'Mist', libraryId: 'films', year: 2020, durationMs: 1000);
    var strange = false;
    final client = PleyaServerClient.create(
      fake.connection(),
      httpClientFactory: () => MockClient(
        (request) async => strange && request.url.path.contains('/items/')
            ? http.Response(_signIn.body, 200, headers: {'content-type': _signIn.type})
            : await fake.handle(request),
      ),
    );
    await client.refreshCapabilities();
    await client.fetchItem('film');
    final before = await stored();
    expect(before.keys, contains(endsWith('/items/film')));
    strange = true;
    await client.fetchItem('film');
    expect(await stored(), before);
    client.close();
  });

  group('a strange answer to a list', () {
    final reads =
        <String, (MediaServerClient, _Server, Future<List<MediaItem>> Function(MediaServerClient)) Function()>{
          'plex seasons': () {
            final server = _plexServer();
            return (_plex(server), server, (c) => c.fetchChildren('show'));
          },
          'jellyfin seasons': () {
            final server = _Server(
              (url) => url.path == '/Shows/show/Seasons'
                  ? _json({
                      'Items': [
                        {'Id': 'season', 'Type': 'Season', 'Name': 'Season 1'},
                      ],
                    })
                  : null,
            );
            return (_jellyfin(server), server, (c) => c.fetchChildren('show'));
          },
          'jellyfin episodes': () {
            final server = _jellyfinServer();
            return (_jellyfin(server), server, (c) => c.fetchChildren('season'));
          },
          'jellyfin folder': () {
            final server = _jellyfinServer();
            return (_jellyfin(server), server, (c) => c.fetchLibraryFolders('folder'));
          },
        };
    for (final MapEntry(key: name, value: make) in reads.entries) {
      for (final strange in [_signIn, _signInPage]) {
        test('$name: ${strange.type} shows the stored list, and without one it fails', () async {
          final (client, server, read) = make();
          server.strange = strange;
          await expectLater(read(client), throwsA(anything));
          server.strange = null;
          expect(await read(client), hasLength(1));
          server.strange = strange;
          expect(await read(client), hasLength(1));
          client.close();
        });
      }
    }
  });

  group('strange JSON is no answer to whether a title is here', () {
    const film = MediaIdentity(title: 'Mist', year: 2020, kind: MediaKind.movie);
    final plexHit = _json(
      _container([
        {'ratingKey': 'film', 'type': 'movie', 'title': 'Mist', 'year': 2020},
      ]),
    );
    final jellyfinHit = _json({
      'Items': [
        {'Id': 'film', 'Type': 'Movie', 'Name': 'Mist', 'ProductionYear': 2020},
      ],
      'TotalRecordCount': 1,
    });

    /// What the watchlist and the source picker say, one after the other.
    Future<List<({bool found, bool certain})>> ask(MediaServerClient client, MediaIdentity identity) async {
      final watchlist = await WatchlistAvailabilityResolver(
        profileId: 'viewer',
        serversFor: () => [(serverId: client.serverId, backend: client.backend, client: client, online: true)],
        cache: PlexApiCache.instance,
      ).resolveIdentity(identity, cacheKey: 'film');
      final sources = await SourceAllResolver(
        profileId: 'viewer',
        serversFor: () => [
          (serverId: client.serverId, backend: client.backend, client: client, online: true, hasAuthError: false),
        ],
        cache: PlexApiCache.instance,
      ).resolveAllSourcesForGroup(identity);
      return [
        (found: watchlist.match != null, certain: watchlist.coverageComplete),
        (found: sources.items.isNotEmpty, certain: sources.coverage.isComplete),
      ];
    }

    const unsure = (found: false, certain: false);
    const here = (found: true, certain: true);
    const notHere = (found: false, certain: true);

    final backends = <String, ({MediaServerClient Function(_Server) client, _Reply hit, _Reply none})>{
      'plex': (client: _plex, hit: plexHit, none: _json(_container(const []))),
      'jellyfin': (client: _jellyfin, hit: jellyfinHit, none: _json({'Items': <Object>[], 'TotalRecordCount': 0})),
    };
    for (final MapEntry(key: name, value: backend) in backends.entries) {
      for (final strange in [_signIn, _signInPage]) {
        test('$name: not sure after ${strange.type}, and found once the server answers', () async {
          final server = _Server((_) => backend.hit)..strange = strange;
          final client = backend.client(server);
          expect(await ask(client, film), [unsure, unsure]);
          server.strange = null;
          expect(await ask(client, film), [here, here]);
          client.close();
        });
      }

      test('$name: an empty list of the server itself says it is not here, and is remembered', () async {
        final server = _Server((_) => backend.none);
        final client = backend.client(server);
        expect(await ask(client, film), [notHere, notHere]);
        server.strange = _signIn;
        expect(await ask(client, film), [notHere, notHere]);
        client.close();
      });
    }

    test('plex: not sure when only the search by guid is strange', () async {
      final client = _plex(
        _Server((url) => url.queryParameters.containsKey('guid') ? _signIn : _json(_container(const []))),
      );
      const byGuid = MediaIdentity(guid: 'plex://movie/1', title: 'Mist', year: 2020, kind: MediaKind.movie);
      expect(await ask(client, byGuid), [unsure, unsure]);
      client.close();
    });
  });

  group('plex: what counts as an answer', () {
    Future<void> check(_Reply reply, {required Object fresh, required Object? ordinary}) async {
      final client = _plex(_plexServer()..strange = reply);
      await expectLater(client.fetchFreshItem('film'), fresh is Matcher ? fresh : completion(fresh));
      expect(await client.fetchItem('film'), ordinary);
      client.close();
    }

    test('a 404 says the title is gone, whatever its body', () async {
      for (final body in [_json(const {}, 404), (status: 404, body: '<html>', type: 'text/html')]) {
        await check(body, fresh: completion(isNull), ordinary: isNull);
      }
    });

    test('an empty Metadata is an answer: no such title', () async {
      await check(_json(_container(const [])), fresh: completion(isNull), ordinary: isNull);
    });

    test('strange JSON fails a fresh read, and an ordinary one just finds no title', () async {
      await check(_signIn, fresh: throwsStateError, ordinary: isNull);
    });
  });

  group('jellyfin: the stored list', () {
    test('offline: seasons, episodes and a folder, and nothing for what was never read', () async {
      final server = _Server((url) {
        if (url.path == '/Shows/show/Seasons') {
          return _json({
            'Items': [
              {'Id': 'season', 'Type': 'Season', 'Name': 'Season 1'},
            ],
          });
        }
        return _jellyfinServer().good(url);
      });
      final client = _jellyfin(server);
      await client.fetchChildren('show');
      await client.fetchChildren('season');
      await client.fetchLibraryFolders('folder');
      client.setOfflineMode(true);
      expect((await client.fetchChildren('show')).map((e) => e.id), ['season']);
      expect((await client.fetchChildren('season')).map((e) => e.id), ['episode']);
      expect((await client.fetchLibraryFolders('folder')).map((e) => e.id), ['episode']);
      expect(await client.fetchChildren('other'), isEmpty);
      client.close();
    });

    test('an empty one is a list too, not a failure', () async {
      final empty = _json({'Items': <Object>[], 'TotalRecordCount': 0});
      final server = _jellyfinServer()..strange = empty;
      final client = _jellyfin(server);
      expect(await client.fetchChildren('season'), isEmpty);
      expect(await client.fetchLibraryFolders('folder'), isEmpty);
      for (final strange in [_signIn, _signInPage]) {
        server.strange = strange;
        expect(await client.fetchChildren('season'), isEmpty);
        expect(await client.fetchLibraryFolders('folder'), isEmpty);
      }
      client.close();
    });
  });

  group('a strange answer to a page or a folder is an error, not an empty list', () {
    // A list of 250 episodes; past [from] a proxy answers once [signedOut].
    var signedOut = false;
    var from = 0;
    setUp(() {
      signedOut = false;
      from = 0;
    });

    _Server plexServer(_Reply strange) => _Server((url) {
      final start = int.parse(url.queryParameters['X-Plex-Container-Start'] ?? '0');
      if (signedOut && start >= from) return strange;
      final paged = url.queryParameters.containsKey('X-Plex-Container-Start');
      return _json({
        'MediaContainer': {
          'totalSize': 250,
          'Metadata': [
            for (var i = start; i < (paged ? start + 200 : 250) && i < 250; i++)
              {'ratingKey': 'e$i', 'key': '/library/metadata/e$i', 'type': 'episode', 'title': 'Episode $i'},
          ],
        },
      });
    });

    _Server jellyfinServer(_Reply strange) => _Server((url) {
      final start = int.parse(url.queryParameters['StartIndex'] ?? '0');
      if (signedOut && start >= from) return strange;
      if (url.path.endsWith('/Seasons')) return _json({'Items': <Object>[], 'TotalRecordCount': 0});
      final size = int.parse(url.queryParameters['Limit'] ?? '200');
      return _json({
        'Items': [
          for (var i = start; i < start + size && i < 1250; i++) {'Id': 'e$i', 'Type': 'Episode', 'Name': 'Episode $i'},
        ],
        'TotalRecordCount': 1250,
      });
    });

    final folder = MediaItem(
      id: 'folder',
      backend: MediaBackend.plex,
      kind: MediaKind.folder,
      backendFolderKey: '/library/sections/1/folder?parent=2',
    );
    final plexReads = <String, Future<int> Function(PlexClient client)>{
      'episodes of a season': (c) async => (await c.fetchSeasonEpisodesPage('show', 'season', size: 200)).items.length,
      'all episodes': (c) async => (await c.fetchPlayableDescendantsPage('show', size: 200)).items.length,
      'folders of a library': (c) async => (await c.fetchLibraryFolders('1')).length,
      'a folder': (c) async => (await c.fetchFolderChildren(folder)).length,
    };
    final jellyfinReads = <String, Future<int> Function(JellyfinClient client)>{
      'episodes of a season': (c) async => (await c.fetchSeasonEpisodesPage('show', 'season', size: 200)).items.length,
      'children of a title': (c) async => (await c.fetchChildrenPage('season', size: 200)).items.length,
      'all episodes': (c) async => (await c.fetchPlayableDescendantsPage('show', size: 200)).items.length,
    };
    for (final strange in [_signIn, _signInPage]) {
      for (final MapEntry(key: name, value: read) in plexReads.entries) {
        test('plex $name: ${strange.type}', () async {
          final client = _plex(plexServer(strange));
          expect(await read(client), greaterThan(0));
          signedOut = true;
          await expectLater(read(client), throwsA(anything));
          client.close();
        });
      }
      for (final MapEntry(key: name, value: read) in jellyfinReads.entries) {
        test('jellyfin $name: ${strange.type}', () async {
          final client = _jellyfin(jellyfinServer(strange));
          expect(await read(client), greaterThan(0));
          signedOut = true;
          await expectLater(read(client), throwsA(anything));
          client.close();
        });
      }

      test('all episodes at once, halfway: ${strange.type}', () async {
        from = 1;
        for (final client in <MediaServerClient>[_plex(plexServer(strange)), _jellyfin(jellyfinServer(strange))]) {
          signedOut = false;
          expect(await client.fetchPlayableDescendants('show'), hasLength(client is PlexClient ? 250 : 1250));
          signedOut = true;
          await expectLater(client.fetchPlayableDescendants('show'), throwsA(anything), reason: '${client.backend}');
          client.close();
        }
      });
    }

    test('an empty folder and an empty season of the server itself stay empty', () async {
      final empty = _json({
        'MediaContainer': {'size': 0},
      });
      final client = _plex(_Server((_) => empty));
      expect(await client.fetchLibraryFolders('1'), isEmpty);
      expect(await client.fetchFolderChildren(folder), isEmpty);
      expect((await client.fetchSeasonEpisodesPage('show', 'season')).items, isEmpty);
      client.close();
    });
  });
}
