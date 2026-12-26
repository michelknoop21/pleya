/// A title found on a server stays found: asked again it comes from the cache,
/// and a match without its server used to come back as "not on your servers".
/// Real clients, because the backends each build their own match.
library;

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/watchlist_entry.dart';
import 'package:pleya/media/watchlist_scope.dart';
import 'package:pleya/media/watchlist_source.dart';
import 'package:pleya/models/plex/plex_config.dart';
import 'package:pleya/providers/watchlist_provider.dart';
import 'package:pleya/services/jellyfin_api_cache.dart';
import 'package:pleya/services/jellyfin_client.dart';
import 'package:pleya/services/pleya_server_api_cache.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/plex_client.dart';
import 'package:pleya/services/watchlist/watchlist_availability_resolver.dart';
import 'package:pleya/services/watchlist/watchlist_repository.dart';
import 'package:pleya/services/watchlist/watchlist_snapshot_store.dart';
import 'package:pleya/utils/external_ids.dart';

import '../pleya_server/pleya_fake_server.dart';

final _scope = WatchlistScopeId(profileId: 'viewer', backend: MediaBackend.plex, accountId: 'a', userId: 'u');

http.Response _json(Object body) => http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});

/// Plex as measured: a filter on a guid it does not know answers empty.
PlexClient _plex({String server = 'srv-1', int? tmdb = 7}) => PlexClient.forTesting(
  config: PlexConfig(
    baseUrl: 'https://plex.example',
    token: 'token',
    clientIdentifier: 'client-id',
    product: 'Pleya',
    version: 'test',
  ),
  serverId: ServerId(server),
  serverName: 'Home',
  httpClient: MockClient((request) async {
    final guid = request.url.queryParameters['guid'];
    return _json({
      'MediaContainer': {
        'Metadata': [
          if (guid == null || guid == 'plex://movie/1')
            {
              'ratingKey': 'film',
              'type': 'movie',
              'title': 'Mist',
              'year': 2020,
              'guid': 'plex://movie/1',
              'Guid': [
                if (tmdb != null) {'id': 'tmdb://$tmdb'},
              ],
            },
        ],
      },
    });
  }),
);

JellyfinClient _jellyfin({String server = 'srv-1', int? tmdb = 7}) => JellyfinClient.forTesting(
  connection: JellyfinConnection(
    id: '$server/user-1',
    baseUrl: 'https://jf.example',
    serverName: 'Home',
    serverMachineId: server,
    userId: 'user-1',
    userName: 'viewer',
    accessToken: 'tok',
    deviceId: 'dev',
    createdAt: DateTime.fromMillisecondsSinceEpoch(0),
  ),
  httpClient: MockClient(
    (_) async => _json({
      'Items': [
        {
          'Id': 'film',
          'Type': 'Movie',
          'Name': 'Mist',
          'ProductionYear': 2020,
          'ProviderIds': {if (tmdb != null) 'Tmdb': '$tmdb'},
        },
      ],
      'TotalRecordCount': 1,
    }),
  ),
);

Future<MediaServerClient> _pleyaServer() async {
  final server = PleyaFakeServer()
    ..reportsExternalIds = true
    ..addLibrary(id: 'films', title: 'Films', kind: 'movies');
  server.addItem(
    id: 'film',
    kind: 'movie',
    title: 'Mist',
    libraryId: 'films',
    year: 2020,
    durationMs: 1000,
    externalIds: {'tmdb': 7},
  );
  final client = server.client();
  await client.refreshCapabilities();
  return client;
}

WatchlistEntry _entry({String? guid, ExternalIds ids = const ExternalIds()}) => WatchlistEntry(
  key: 'film',
  kind: MediaKind.movie,
  item: MediaItem(id: 'film', backend: MediaBackend.plex, kind: MediaKind.movie, title: 'Mist', year: 2020),
  guid: guid,
  externalIds: ids,
  memberships: [WatchlistMembership(scope: _scope, remoteKey: 'film')],
);

class _Source implements WatchlistSource {
  _Source(this.entry);
  final WatchlistEntry entry;

  @override
  WatchlistScopeId get scope => _scope;

  @override
  Future<List<WatchlistEntry>> fetch() async => [entry];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  var clock = DateTime(2026, 12, 26);

  setUp(() {
    clock = DateTime(2026, 12, 26);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    PlexApiCache.initialize(db);
    JellyfinApiCache.initialize(db);
    PleyaServerApiCache.initialize(db);
  });
  tearDown(() => db.close());

  WatchlistAvailabilityResolver resolverFor(MediaServerClient client) => WatchlistAvailabilityResolver(
    profileId: 'viewer',
    serversFor: () => [(serverId: client.serverId, backend: client.backend, client: client, online: true)],
    cache: PlexApiCache.instance,
    now: () => clock,
  );

  final cases = <String, (Future<MediaServerClient> Function(), WatchlistEntry)>{
    'plex by title': (() async => _plex(), _entry()),
    'plex by number': (() async => _plex(), _entry(ids: const ExternalIds(tmdb: 7))),
    'plex by guid': (() async => _plex(), _entry(guid: 'plex://movie/1')),
    'plex by title after an unknown guid': (() async => _plex(), _entry(guid: 'plex://movie/2')),
    'jellyfin by title': (() async => _jellyfin(), _entry()),
    'jellyfin by number': (() async => _jellyfin(), _entry(ids: const ExternalIds(tmdb: 7))),
    'pleya server by number': (_pleyaServer, _entry(ids: const ExternalIds(tmdb: 7))),
  };
  for (final MapEntry(key: name, value: (make, entry)) in cases.entries) {
    test('$name: opens, is not offered for a request, and so again when the list is opened later', () async {
      final client = await make();
      for (final visit in ['first', 'second']) {
        final provider = WatchlistProvider(
          snapshots: WatchlistSnapshotStore(cache: PlexApiCache.instance),
          repository: WatchlistRepository(sources: [_Source(entry)]),
          isServerOnline: (id) => id == client.serverId,
          hasDownload: (_) => false,
          seerrConfigured: true,
        )..resolver = resolverFor(client);
        await provider.load();
        await provider.resolveAvailability(provider.entries.single);

        final found = provider.entries.single;
        expect(found.availability, WatchlistAvailability.available, reason: visit);
        expect(found.lastKnownMatch?.serverId, client.serverId.value, reason: visit);
        expect(provider.isPlayable(found), isTrue, reason: visit);
        expect(provider.requestability(found), WatchlistRequestability.unsupported, reason: visit);
        provider.dispose();
      }
      client.close();
    });
  }

  final libraries = <String, MediaServerClient Function({String server, int? tmdb})>{
    'plex': _plex,
    'jellyfin': _jellyfin,
  };
  for (final MapEntry(key: name, value: make) in libraries.entries) {
    test('$name: a namesake with another number loses to the film itself on a later server', () async {
      final clients = <MediaServerClient>[make(server: 'srv-1', tmdb: 99), make(server: 'srv-2', tmdb: 7)];
      final resolver = WatchlistAvailabilityResolver(
        profileId: 'viewer',
        serversFor: () => [
          for (final client in clients)
            (serverId: client.serverId, backend: client.backend, client: client, online: true),
        ],
        cache: PlexApiCache.instance,
        now: () => clock,
      );
      expect((await resolver.resolve(_entry(ids: const ExternalIds(tmdb: 7)))).match?.serverId, 'srv-2');
      for (final client in clients) {
        client.close();
      }
    });

    test('$name: a copy without a number is still found by name', () async {
      final client = make(tmdb: null);
      final result = await resolverFor(client).resolve(_entry(ids: const ExternalIds(tmdb: 7)));
      expect(result.match?.id, 'film');
      client.close();
    });
  }

  test('a miss an older version stored for a found title is asked again', () async {
    final client = _plex();
    final resolver = resolverFor(client);
    await PlexApiCache.instance.put(WatchlistAvailabilityResolver.cacheServerId, 'match/viewer/film', {
      'checkedAtMs': clock.millisecondsSinceEpoch,
    });
    expect((await resolver.resolve(_entry())).match?.id, 'film');
    clock = clock.add(const Duration(hours: 1));
    expect((await resolver.resolve(_entry())).match?.id, 'film');
    client.close();
  });
}
