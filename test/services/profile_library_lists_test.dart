import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:fake_async/fake_async.dart';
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
import 'package:pleya/providers/watchlist_provider.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/jellyfin_client.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/pleya_server_client.dart';
import 'package:pleya/services/watchlist/server_favorites_source.dart';
import 'package:pleya/services/watchlist/watchlist_availability_resolver.dart';
import 'package:pleya/services/watchlist/watchlist_repository.dart';
import 'package:pleya/services/watchlist/watchlist_snapshot_store.dart';
import 'package:pleya/services/watchlist/watchlist_visibility.dart';
import 'package:pleya/utils/external_ids.dart';

import '../pleya_server/pleya_fake_server.dart';

class _Failing extends http.BaseClient {
  _Failing(this._inner, this._fails);
  final http.Client _inner;
  final bool Function(Uri url) _fails;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      _fails(request.url) ? http.StreamedResponse(const Stream.empty(), 500) : _inner.send(request);
}

/// Answers a request for [item] with JSON that is no item.
class _Odd extends http.BaseClient {
  _Odd(this._inner, this.item);
  final http.Client _inner;
  final String? Function() item;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async => switch (item()) {
    final id? when request.url.path.endsWith('/items/$id') => http.StreamedResponse(
      Stream.value(utf8.encode('{"odd": true}')),
      200,
      headers: const {'content-type': 'application/json'},
    ),
    _ => _inner.send(request),
  };
}

/// Hands over its answers one by one, the last one again and again.
class _Answers implements WatchlistSource {
  _Answers(this.answers, {this.slow = Duration.zero});
  final Duration slow;
  final List<({List<String> ids, bool whole})> answers;
  int fetches = 0;

  @override
  WatchlistScopeId get scope =>
      WatchlistScopeId(profileId: 'p', backend: MediaBackend.jellyfin, accountId: 'jf', userId: 'u');

  @override
  Future<List<WatchlistEntry>> fetch() async {
    final fetch = fetches++;
    if (slow > Duration.zero) await Future<void>.delayed(slow);
    final answer = answers[fetch < answers.length ? fetch : answers.length - 1];
    final entries = [
      for (final id in answer.ids)
        WatchlistEntry(
          key: id,
          kind: MediaKind.movie,
          item: MediaItem(id: id, backend: MediaBackend.jellyfin, kind: MediaKind.movie, title: id, serverId: 'jf'),
          memberships: [WatchlistMembership(scope: scope, remoteKey: id)],
        ),
    ];
    return answer.whole ? entries : throw PartialWatchlist(entries);
  }

  @override
  bool accepts(MediaItem item) => true;

  @override
  Future<WatchlistMembership> add(MediaItem item) async => WatchlistMembership(scope: scope, remoteKey: item.id);

  @override
  Future<void> remove(WatchlistMembership membership) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Kept extends WatchlistSnapshotStore {
  _Kept() : super(cache: PlexApiCache.instance);
  List<String>? ids;

  @override
  Future<void> write(WatchlistScopeId scope, List<WatchlistEntry> entries, {Set<String> hiddenKeys = const {}}) async =>
      ids = [for (final entry in entries) entry.key];

  @override
  Future<({List<WatchlistEntry> entries, Set<String> hiddenKeys})?> readFiltered(WatchlistScopeId scope) async => null;
}

/// Its titles name another server than the one that lists them.
class _Mixed implements MediaServerClient {
  final _films = [
    for (final (id, library) in [('a', 'main'), ('b', 'kids')])
      MediaItem(
        id: id,
        backend: MediaBackend.plex,
        kind: MediaKind.movie,
        title: 'Film $id',
        serverId: 'other',
        libraryId: library,
      ),
  ];

  @override
  ServerId get serverId => ServerId('srv');

  @override
  Future<List<MediaItem>> fetchContinueWatching({int? count}) async =>
      count == null ? _films : _films.take(count).toList();

  @override
  Future<List<MediaItem>> searchItems(String query, {int limit = 100}) async => _films;

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AccountList implements WatchlistSource {
  _AccountList(this.match, {this.until});
  final MediaItem? match;
  final Future<void> Function()? until;

  @override
  WatchlistScopeId get scope =>
      WatchlistScopeId(profileId: 'p', backend: MediaBackend.plex, accountId: 'a', userId: 'u');

  @override
  Future<List<WatchlistEntry>> fetch() async {
    await until?.call();
    return [
      WatchlistEntry(
        key: 'plex:x',
        kind: MediaKind.movie,
        item: MediaItem(id: 'x', backend: MediaBackend.plex, kind: MediaKind.movie, title: 'Film'),
        memberships: [WatchlistMembership(scope: scope, remoteKey: 'x')],
        availability: WatchlistAvailability.available,
        coverageComplete: true,
        lastKnownMatch: match,
      ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The lists that are asked of a whole server, for a profile that sees part of
/// its libraries: Continue Watching, search, favourites and the copy found for
/// a title on the kijklijst (A-02).
void main() {
  late AppDatabase db;
  late MultiServerManager manager;
  late DataAggregationService service;

  /// What the clock says; null for the real time.
  DateTime? clock;

  void start() {
    manager = MultiServerManager();
    service = DataAggregationService(manager, now: () => clock ?? DateTime.now());
  }

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    PlexApiCache.initialize(db);
    clock = null;
    start();
  });

  tearDown(() async {
    manager.dispose();
    await db.close();
  });

  http.Response json(Object body) =>
      http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});

  const kinds = {
    'main': 'movies',
    'tv': 'tvshows',
    'mixed': '',
    'kids': 'movies',
    'kids-tv': 'tvshows',
    'songs': 'music',
  };
  const hidden = {'jf:kids', 'jf:kids-tv'};
  const visible = {'main', 'tv', 'mixed', 'songs'};

  /// 40 titles over the libraries that hold any, watched one after the other.
  /// The parent is a folder on disk, not the library.
  final titles = <({String library, Map<String, Object?> json})>[
    for (var i = 0; i < 40; i++)
      if (const ['main', 'kids', 'tv', 'kids-tv', 'mixed'][i % 5] case final library)
        (
          library: library,
          json: {
            'Id': '$library-$i',
            'Type': library.endsWith('tv') ? 'Episode' : 'Movie',
            'Name': 'Film $i',
            'ParentId': 'folder-$i',
            if (library.endsWith('tv')) ...{'SeriesId': 'series-$library-$i', 'SeriesName': 'Series $i'},
            'RunTimeTicks': 60000000000,
            'ProviderIds': {'Tmdb': '${i < 2 ? 1000 : 2000 + i}'},
            'UserData': {
              'PlaybackPositionTicks': 6000000000,
              'LastPlayedDate': DateTime.utc(2026, 12, 25).subtract(Duration(hours: i)).toIso8601String(),
            },
          },
        ),
  ];

  /// Answers as the real servers do (measured on Jellyfin 10.10.7 and 10.11.11
  /// and Emby 4.10.3): `ParentId` narrows every list, but Jellyfin does not look
  /// at it next to `Ids`. No title names its library.
  JellyfinClient jellyfin({
    bool emby = false,
    Set<String> libraries = const {...visible, 'kids', 'kids-tv'},
    List<Uri>? asked,
    Future<http.Response?> Function(Uri url)? before,
  }) {
    final client = JellyfinClient.forTesting(
      connection: JellyfinConnection(
        id: 'jf/user-1',
        baseUrl: 'https://jf.example.com',
        serverName: 'Home',
        serverMachineId: 'jf',
        userId: 'user-1',
        userName: 'user',
        accessToken: 'token',
        deviceId: 'device',
        createdAt: DateTime.fromMillisecondsSinceEpoch(0),
        isEmby: emby,
      ),
      httpClient: MockClient((req) async {
        asked?.add(req.url);
        final answer = await before?.call(req.url);
        if (answer != null) return answer;
        final query = req.url.queryParameters;
        final path = req.url.path;
        if (path.endsWith('/Views')) {
          return json({
            'Items': [
              for (final id in libraries)
                {'Id': id, 'Name': id, 'Type': 'CollectionFolder', 'CollectionType': kinds[id]},
            ],
          });
        }
        final ids = query['Ids']?.split(',');
        final parent = query['ParentId'];
        final resume = path.endsWith('Resume');
        if (path != '/Items' && !resume) return json({'Items': <Object>[]});
        if (ids == null && query['IncludeItemTypes'] == 'Episode') return json({'Items': <Object>[]});
        final own = [
          for (final title in titles)
            if (libraries.contains(title.library) &&
                (parent == null || parent == title.library || (ids != null && !emby)))
              title.json,
        ];
        final found = ids == null
            ? own
            : [
                for (final dto in own)
                  if (ids.contains('${dto['Id']}'))
                    dto
                  else if (ids.contains('${dto['SeriesId']}'))
                    {'Id': dto['SeriesId'], 'Type': 'Series', 'Name': dto['SeriesName']},
              ];
        final from = int.parse(query['StartIndex'] ?? '0');
        return json({
          'Items': found.skip(from).take(int.parse(query['Limit'] ?? '1000')).toList(),
          'TotalRecordCount': found.length,
        });
      }),
    );
    addTearDown(client.close);
    manager.debugRegisterClientForTesting(client);
    return client;
  }

  PleyaServerClient pleya(PleyaFakeServer fake, {bool Function(Uri url)? fails, String? Function()? odd}) {
    final client = PleyaServerClient.create(
      PleyaServerConnection(
        id: 'pleyaServer.ps',
        baseUrl: 'http://ps.lan:8832',
        serverId: 'ps',
        serverName: 'ps',
        userName: 'user',
        refreshToken: 'rt-1',
        createdAt: DateTime.utc(2026, 8, 19),
      ),
      httpClientFactory: () {
        final client = odd == null ? fake.asHttpClient() : _Odd(fake.asHttpClient(), odd);
        return fails == null ? client : _Failing(client, fails);
      },
    );
    addTearDown(client.close);
    manager.debugRegisterClientForTesting(client);
    return client;
  }

  Future<List<String>> deck([Set<String> keys = hidden]) async => [
    for (final i in (await service.getOnDeckFromAllServers(hiddenLibraryKeys: keys)).items) i.id,
  ];
  Future<List<String>> found(String query, [Set<String> keys = hidden]) async => [
    for (final i in (await service.searchAcrossServers(query, hiddenLibraryKeys: keys)).items) i.id,
  ];

  /// The requests for the list of one library.
  int placing(List<Uri> asked) => asked.where((u) => u.queryParameters.containsKey('ParentId')).length;

  for (final emby in [false, true]) {
    final name = emby ? 'Emby' : 'Jellyfin';

    test('$name: Continue Watching is what a server without the hidden libraries gives, in its order', () async {
      jellyfin(emby: emby, libraries: visible);
      final expected = await deck({});
      expect(expected, hasLength(24));
      start();
      jellyfin(emby: emby);
      expect(await deck({}), hasLength(39), reason: 'one film is there twice');
      expect(await deck(), expected);
      final items = (await service.getOnDeckFromAllServers(hiddenLibraryKeys: hidden)).items;
      expect({for (final i in items) i.libraryId}, {'main', 'tv', 'mixed'}, reason: 'the library, not the folder');
    });

    test('$name: search is what a server without the hidden libraries gives, in its order', () async {
      jellyfin(emby: emby, libraries: visible);
      final expected = await found('film', {});
      expect(expected, isNotEmpty);
      start();
      jellyfin(emby: emby);
      expect(await found('film'), expected);
    });
  }

  test('a limit counts what the profile sees', () async {
    jellyfin();
    final result = await service.getOnDeckFromAllServers(limit: 20, hiddenLibraryKeys: hidden);
    expect(result.items, hasLength(20));

    start();
    manager.debugRegisterClientForTesting(_Mixed());
    final named = await service.getOnDeckFromAllServers(limit: 1, hiddenLibraryKeys: {'srv:main', 'other:main'});
    expect([for (final i in named.items) i.id], ['b']);
  });

  test('titles the whole answer missed are ranked with the others', () async {
    jellyfin(
      before: (url) async {
        final query = url.queryParameters;
        if (query['SearchTerm'] == null || query['ParentId'] != null) return null;
        return json({
          'Items': [titles[0].json, titles[10].json],
        });
      },
    );
    expect((await found('film')).where((id) => id.startsWith('main')), [
      for (final title in titles)
        if (title.library == 'main') title.json['Id'],
    ]);
  });

  test('a Pleya Server is asked again about a library that is shown again, and at most a few dozen', () async {
    PleyaFakeServer server(int count) {
      final fake = PleyaFakeServer()..filtersCapability = true;
      for (final id in [for (var i = 0; i < count; i++) 'x$i', 'kids', 'more']) {
        fake.addLibrary(id: id, title: id, kind: 'movies');
      }
      fake.addItem(id: 'a', kind: 'movie', title: 'Film A', libraryId: 'kids', year: 2000);
      return fake;
    }

    await pleya(server(1)).refreshCapabilities();
    final result = await service.searchAcrossServers('film', hiddenLibraryKeys: {'ps:kids', 'ps:more'});
    expect((result.items.length, result.complete), (0, true));
    expect(await found('film', {'ps:more'}), ['a']);

    start();
    await pleya(server(30)).refreshCapabilities();
    final many = await service.searchAcrossServers('film', hiddenLibraryKeys: {'ps:more'});
    expect((many.items.length, many.complete), (0, false));
  });

  test('without a hidden library nothing extra is asked, and with one each visible library once', () async {
    final asked = <Uri>[];
    jellyfin(asked: asked);
    await deck({'elsewhere:kids'});
    final plain = asked.length;
    await found('film', {});
    expect(placing(asked), 0);
    expect(asked.where((u) => u.path.endsWith('/Views')), isEmpty);

    asked.clear();
    final first = await deck();
    expect(first, hasLength(24));
    String route(Uri u) => '${u.queryParameters['ParentId']} ${u.path.split('/').last}';
    expect({for (final u in asked) route(u)}, containsAll(['main Resume', 'tv Resume', 'tv NextUp', 'mixed NextUp']));
    expect(placing(asked), 5, reason: 'two for each library with series, one for films');
    // Jellyfin 10.10 would add S01E01 of every untouched series in each library.
    expect(
      {
        for (final u in asked)
          if (u.path.endsWith('/NextUp')) u.queryParameters['DisableFirstEpisode'],
      },
      {'true'},
    );
    expect(asked.length - plain, 6, reason: 'and the libraries');
    asked.clear();
    await found('film');
    expect(placing(asked), 3);
    expect(asked.where((u) => u.queryParameters.containsKey('Ids')), isEmpty);
  });

  test('a title that names a hidden library of another server stays out', () async {
    manager.debugRegisterClientForTesting(_Mixed());
    expect(await deck({}), hasLength(2));
    expect(await deck({'other:kids'}), ['a']);
    expect(await found('film', {'other:kids'}), ['a']);
  });

  test(
    'on an open screen stays what is not in a hidden library, and what may be goes until it is asked again',
    () async {
      jellyfin();
      MediaItem film(String serverId, String? libraryId) => MediaItem(
        id: 'x',
        backend: MediaBackend.jellyfin,
        kind: MediaKind.movie,
        serverId: serverId,
        libraryId: libraryId,
      );
      await deck();
      expect(service.mayStay(film('jf', 'main'), hidden), isTrue);
      expect(service.mayStay(film('jf', 'kids'), hidden), isFalse);
      expect(service.mayStay(film('jf', 'folder-1'), hidden), isFalse);
      expect(service.mayStay(film('jf', 'folder-1'), {'plex:kids'}), isTrue);
      expect(service.mayStay(film('plex', null), {'plex:kids'}), isTrue);
      expect(service.mayStay(film('plex', 'kids'), {'plex:kids'}), isFalse);
    },
  );

  test('hiding music asks no library where a film is', () async {
    final asked = <Uri>[];
    jellyfin(asked: asked);
    expect(await deck({'jf:songs'}), hasLength(39));
    expect(placing(asked), 0);
  });

  test('a library hidden or shown again counts at once', () async {
    jellyfin();
    expect(await deck({'jf:kids'}), contains('kids-tv-3'));
    expect(await deck(), isNot(contains('kids-tv-3')));
    expect(await deck({'jf:kids'}), contains('kids-tv-3'));
  });

  test('a library that fails costs what was never placed, not what was there before', () async {
    var down = false;
    jellyfin(
      before: (url) async => down && url.queryParameters['ParentId'] == 'main' ? http.Response('busy', 500) : null,
    );
    down = true;
    final partial = await service.getOnDeckFromAllServers(hiddenLibraryKeys: hidden);
    expect({for (final i in partial.items) i.libraryId}, {'tv', 'mixed'});
    expect(partial.succeededServerIds, {'jf'});

    start();
    jellyfin(
      before: (url) async => down && url.queryParameters.containsKey('ParentId') ? http.Response('busy', 500) : null,
    );
    expect((await service.getOnDeckFromAllServers(hiddenLibraryKeys: hidden)).succeededServerIds, isEmpty);
    service.rememberPlaces([
      for (final title in titles.where((t) => t.library == 'main'))
        MediaItem(
          id: title.json['Id']! as String,
          backend: MediaBackend.jellyfin,
          kind: MediaKind.movie,
          serverId: 'jf',
          libraryId: 'main',
        ),
      // What an older saved Home holds: the folder.
      MediaItem(
        id: 'kids-1',
        backend: MediaBackend.jellyfin,
        kind: MediaKind.movie,
        serverId: 'jf',
        libraryId: 'folder-1',
      ),
    ]);
    final kept = await service.getOnDeckFromAllServers(hiddenLibraryKeys: hidden);
    expect({for (final i in kept.items) i.libraryId}, {'main'});
  });

  test('a slow library holds up the row for three seconds, and its titles follow by themselves', () {
    fakeAsync((async) {
      jellyfin(
        before: (url) async {
          if (url.queryParameters['ParentId'] == 'main') await Future<void>.delayed(const Duration(seconds: 20));
          return null;
        },
      );
      var late = 0;
      service.onTitlesPlacedLate = () => late++;
      OnDeckAggregationResult? result;
      unawaited(service.getOnDeckFromAllServers(hiddenLibraryKeys: hidden).then((r) => result = r));
      async.elapse(const Duration(milliseconds: 3100));
      expect({for (final i in result!.items) i.libraryId}, {'tv', 'mixed'});
      // The request itself ends after 15 seconds.
      async.elapse(const Duration(seconds: 30));
      expect(late, 0);

      result = null;
      start();
      jellyfin(
        before: (url) async {
          if (url.queryParameters['ParentId'] == 'main') await Future<void>.delayed(const Duration(seconds: 5));
          return null;
        },
      );
      service.onTitlesPlacedLate = () => late++;
      unawaited(service.getOnDeckFromAllServers(hiddenLibraryKeys: hidden).then((r) => result = r));
      async.elapse(const Duration(seconds: 6));
      expect(late, 1);
      unawaited(service.getOnDeckFromAllServers(hiddenLibraryKeys: hidden).then((r) => result = r));
      async.elapse(const Duration(milliseconds: 3100));
      expect({for (final i in result!.items) i.libraryId}, {'main', 'tv', 'mixed'});
    });
  });

  test('the list of libraries may be slow or fail once it is known, unless it does not name what is hidden', () {
    fakeAsync((async) {
      var slow = false;
      jellyfin(
        before: (url) async {
          if (slow && url.path.endsWith('/Views')) await Future<void>.delayed(const Duration(minutes: 1));
          return null;
        },
      );
      List<String>? ids;
      unawaited(deck().then((r) => ids = r));
      async.elapse(const Duration(milliseconds: 100));
      expect(ids, hasLength(24));
      slow = true;
      ids = null;
      unawaited(deck().then((r) => ids = r));
      async.elapse(const Duration(milliseconds: 3100));
      expect(ids, hasLength(24));
      ids = null;
      unawaited(deck({...hidden, 'jf:new'}).then((r) => ids = r));
      async.elapse(const Duration(minutes: 2));
      expect(ids, isEmpty);
    });
  });

  test('a server that does not list its libraries holds up no other', () {
    fakeAsync((async) {
      jellyfin(before: (url) => url.path.endsWith('/Views') ? Completer<http.Response?>().future : Future.value());
      final fake = PleyaFakeServer()
        ..addLibrary(id: 'main', title: 'Main', kind: 'movies')
        ..addItem(id: 'a', kind: 'movie', title: 'Film A', libraryId: 'main');
      pleya(fake);
      fake.hubs['continue_watching']!.add('a');
      OnDeckAggregationResult? result;
      unawaited(service.getOnDeckFromAllServers(hiddenLibraryKeys: hidden).then((r) => result = r));
      async.elapse(const Duration(seconds: 9));
      expect(result!.items.map((i) => i.id), ['a']);
      expect(result!.succeededServerIds, {'ps'});
    });
  });

  test('search finds what the hidden libraries pushed off the end of the answer', () async {
    final asked = <Uri>[];
    jellyfin(
      asked: asked,
      before: (url) async {
        final query = url.queryParameters;
        if (query['SearchTerm'] == null || query['ParentId'] != null) return null;
        return json({
          'Items': [
            for (var i = 0; i < int.parse(query['Limit']!); i++)
              {'Id': 'kids-$i', 'Type': 'Movie', 'Name': 'Film', 'ParentId': 'folder'},
          ],
        });
      },
    );
    expect(await found('film'), hasLength(24));
    expect(asked.where((u) => u.queryParameters.containsKey('SearchTerm')), hasLength(4));

    start();
    final fake = PleyaFakeServer(pageSizeCap: 500)..filtersCapability = true;
    for (final id in ['main', 'kids']) {
      fake.addLibrary(id: id, title: id, kind: 'movies');
    }
    for (var i = 0; i < 150; i++) {
      fake.addItem(id: 'kids-$i', kind: 'movie', title: 'Film $i', libraryId: 'kids', year: 2000);
    }
    fake.addItem(id: 'a', kind: 'movie', title: 'Film Z', libraryId: 'main', year: 2000);
    await pleya(fake).refreshCapabilities();
    expect(await found('film', {'ps:kids'}), ['a']);
    expect(fake.requests.where((r) => r.contains('/search')), hasLength(2));
  });

  test('favourites are those of the libraries the profile sees, in the order of the server', () async {
    final asked = <Uri>[];
    final client = jellyfin(asked: asked);
    ServerFavoritesSource source(Set<String> keys) => ServerFavoritesSource(
      client: client,
      serverId: ServerId('jf'),
      scope: WatchlistScopeId(profileId: 'p', backend: MediaBackend.jellyfin, accountId: 'jf', userId: 'user-1'),
      visibleTitles: WatchlistVisibility(hiddenKeys: () async => keys, service: service).visible,
    );
    List<String> ids(List<WatchlistEntry> entries) => [for (final e in entries) e.item.id];
    final all = ids(await source({}).fetch());
    expect(placing(asked), 0);
    asked.clear();
    expect(ids(await source(hidden).fetch()), [
      for (final id in all)
        if (!id.startsWith('kids')) id,
    ]);
    expect(placing(asked), 3);
  });

  test('an episode whose series is gone takes no other one along', () async {
    final fake = PleyaFakeServer()..filtersCapability = true;
    for (final id in ['tv', 'kids']) {
      fake.addLibrary(id: id, title: id, kind: 'shows');
    }
    for (final id in ['a', 'b', 'gone']) {
      if (id != 'gone') {
        fake.addItem(id: 'show-$id', kind: 'show', title: 'Series', libraryId: 'tv');
        fake.addItem(id: 'season-$id', kind: 'season', title: 'Season 1', parentId: 'show-$id', index: 1);
      }
      fake.addItem(id: id, kind: 'episode', title: 'Film $id', parentId: 'season-$id', index: 1);
    }
    await pleya(fake).refreshCapabilities();
    final result = await service.searchAcrossServers('film', hiddenLibraryKeys: {'ps:kids'});
    expect({for (final i in result.items) i.id}, {'a', 'b'});
    expect(result.complete, isFalse);
  });

  test('an episode whose series got no answer is looked for again, one that is gone is not', () async {
    final fake = PleyaFakeServer()..filtersCapability = true;
    for (final id in ['tv', 'kids']) {
      fake.addLibrary(id: id, title: id, kind: 'shows');
    }
    fake.addItem(id: 'show-a', kind: 'show', title: 'Series', libraryId: 'tv');
    fake.addItem(id: 'season-a', kind: 'season', title: 'Season 1', parentId: 'show-a', index: 1);
    fake.addItem(id: 'a', kind: 'episode', title: 'Film a', parentId: 'season-a', index: 1);
    fake.addItem(id: 'gone', kind: 'episode', title: 'Film gone', parentId: 'season-gone', index: 1);
    String? down;
    String? odd;
    final asked = <String>[];
    await pleya(
      fake,
      odd: () => odd,
      fails: (url) {
        final item = url.path.split('/items/').skip(1).firstOrNull;
        if (item != null) asked.add(item);
        return down != null && item == down;
      },
    ).refreshCapabilities();
    Future<(List<String>, bool)> search() async {
      final result = await service.searchAcrossServers('film', hiddenLibraryKeys: {'ps:kids'});
      return ([for (final item in result.items) item.id], result.complete);
    }

    for (final id in ['season-a', 'show-a']) {
      down = id;
      final (none, complete) = await search();
      expect((none.length, complete), (0, false), reason: id);
      expect(asked, contains(id));
    }
    expect(asked, contains('season-gone'));
    down = null;
    odd = 'show-a';
    final (none, complete) = await search();
    expect((none.length, complete), (0, false));
    odd = null;
    asked.clear();
    final (seen, _) = await search();
    expect(seen, ['a']);
    expect(asked, isNot(contains('season-gone')));
  });

  test('a library whose next episodes do not come has not answered', () async {
    final library = (await jellyfin().fetchLibraries()).firstWhere((l) => l.id == 'tv');
    expect(await jellyfin().fetchContinueWatchingInLibrary(library), isNotEmpty);
    final failing = jellyfin(
      before: (url) async =>
          url.path.endsWith('/NextUp') && url.queryParameters['ParentId'] == 'tv' ? http.Response('busy', 500) : null,
    );
    await expectLater(failing.fetchContinueWatchingInLibrary(library), throwsA(anything));
  });

  test('a title that moved to a hidden library goes', () async {
    var moved = false;
    jellyfin(
      before: (url) async => moved && url.queryParameters['ParentId'] == 'main' ? json({'Items': <Object>[]}) : null,
    );
    expect(await deck(), contains('main-0'));
    moved = true;
    expect(await deck(), isNot(contains('main-0')));
  });

  test('and on Pleya Server, where search remembers what it looked up, within a quarter of an hour', () async {
    final fake = PleyaFakeServer()..filtersCapability = true;
    for (final id in ['main', 'kids']) {
      fake.addLibrary(id: id, title: id, kind: 'movies');
    }
    fake.addItem(id: 'a', kind: 'movie', title: 'Film A', libraryId: 'main', year: 2000);
    await pleya(fake).refreshCapabilities();
    clock = DateTime.now();
    expect(await found('film', {'ps:kids'}), ['a']);
    fake.libraryItems['main']!.remove('a');
    fake.libraryItems['kids']!.add('a');
    clock = clock!.add(const Duration(minutes: 14));
    expect(await found('film', {'ps:kids'}), ['a']);
    clock = clock!.add(const Duration(minutes: 2));
    expect(await found('film', {'ps:kids'}), isEmpty);
  });

  test('what may be in a library that was not asked is not called complete', () async {
    jellyfin(libraries: {for (var i = 0; i < 40; i++) 'x$i', 'main', 'kids'});
    final result = await service.searchAcrossServers('film', hiddenLibraryKeys: {'jf:kids'});
    expect(result.items, isEmpty);
    expect(result.complete, isFalse);
    expect((await service.searchAcrossServers('film', hiddenLibraryKeys: {'jf:kids'})).complete, isFalse);

    start();
    jellyfin();
    expect((await service.searchAcrossServers('film', hiddenLibraryKeys: hidden)).complete, isTrue);
  });

  test('favourites of a server whose libraries do not answer are no empty list', () async {
    final client = jellyfin(
      before: (url) async => url.queryParameters.containsKey('ParentId') ? http.Response('busy', 500) : null,
    );
    final source = ServerFavoritesSource(
      client: client,
      serverId: ServerId('jf'),
      scope: WatchlistScopeId(profileId: 'p', backend: MediaBackend.jellyfin, accountId: 'jf', userId: 'user-1'),
      visibleTitles: WatchlistVisibility(hiddenKeys: () async => hidden, service: service).visible,
    );
    await expectLater(source.fetch(), throwsStateError);

    final fake = PleyaFakeServer()
      ..filtersCapability = true
      ..personalCapability = true;
    for (final id in ['main', 'kids']) {
      fake.addLibrary(id: id, title: id, kind: 'movies');
    }
    fake.addItem(id: 'a', kind: 'movie', title: 'Film A', libraryId: 'main', year: 2000);
    fake.favoriteIds.add('a');
    final other = pleya(fake, fails: (url) => url.path.contains('/libraries/'));
    await other.refreshCapabilities();
    final favorites = ServerFavoritesSource(
      client: other,
      serverId: ServerId('ps'),
      scope: WatchlistScopeId(profileId: 'p', backend: MediaBackend.pleyaServer, accountId: 'ps', userId: 'user'),
      visibleTitles: WatchlistVisibility(hiddenKeys: () async => {'ps:kids'}, service: service).visible,
    );
    await expectLater(favorites.fetch(), throwsStateError);
  });

  test('at most a few dozen libraries are asked, three at a time', () async {
    final asked = <Uri>[];
    var busy = 0, busiest = 0;
    jellyfin(
      libraries: {for (var i = 0; i < 40; i++) 'x$i', 'kids'},
      asked: asked,
      before: (url) async {
        busy++;
        if (busy > busiest) busiest = busy;
        await Future<void>.delayed(const Duration(milliseconds: 1));
        busy--;
        return null;
      },
    );
    await found('film', {'jf:kids'});
    expect(placing(asked), 24);
    expect(busiest, 3);
  });

  group('Pleya Server', () {
    PleyaFakeServer server({bool kidsShows = false}) {
      final fake = PleyaFakeServer()
        ..filtersCapability = true
        ..personalCapability = true;
      for (final (id, kind) in [('main', 'movies'), ('more', 'movies'), ('kids', 'movies'), ('tv', 'shows')]) {
        fake.addLibrary(id: id, title: id, kind: kind);
      }
      if (kidsShows) fake.addLibrary(id: 'kids-tv', title: 'kids-tv', kind: 'shows');
      for (var i = 0; i < 9; i++) {
        final library = const ['main', 'kids', 'more'][i % 3];
        fake.addItem(id: '$library-$i', kind: 'movie', title: 'Film $i', libraryId: library, year: 2000 + i);
      }
      for (final library in ['tv', if (kidsShows) 'kids-tv']) {
        fake.addItem(id: '$library-show', kind: 'show', title: 'Film series $library', libraryId: library);
        fake.addItem(id: '$library-s1', kind: 'season', title: 'Season 1', parentId: '$library-show', index: 1);
        fake.addItem(id: '$library-e1', kind: 'episode', title: 'Film episode', parentId: '$library-s1', index: 1);
      }
      fake.hubs['continue_watching']!.addAll(['kids-1', 'main-0', 'tv-e1', if (kidsShows) 'kids-tv-e1', 'more-2']);
      fake.favoriteIds.addAll(['kids-1', 'main-0', 'more-2', 'tv-show']);
      return fake;
    }

    Set<String> listed(PleyaFakeServer fake) => {
      for (final request in fake.requests)
        if (RegExp('/libraries/([^/]+)/items').firstMatch(request)?.group(1) case final id?) id,
    };

    test('Continue Watching and search leave the hidden library out, and only that', () async {
      final fake = server();
      await pleya(fake).refreshCapabilities();
      final all = await deck({});
      final results = await found('film', {});
      expect(results, containsAll(['kids-1', 'main-0', 'tv-show']));
      expect(listed(fake), isEmpty);
      expect(await deck({'ps:kids'}), [...all]..remove('kids-1'));
      expect(await found('film', {'ps:kids'}), [
        for (final id in results)
          if (!id.startsWith('kids')) id,
      ]);
      expect(listed(fake), isNot(contains('tv')), reason: 'a series can only be in the library of series');
      expect(fake.requests.where((r) => r.contains('/items?') && !r.contains('year=')), isEmpty);
    });

    test('an episode is where its series is', () async {
      pleya(server(kidsShows: true));
      final ids = await deck({'ps:kids-tv'});
      expect(ids, contains('tv-e1'));
      expect(ids, isNot(contains('kids-tv-e1')));
      expect(ids, contains('kids-1'));
    });

    test('favourites leave the hidden library out, in the order of the server', () async {
      final client = pleya(server());
      await client.refreshCapabilities();
      List<String> keys(List<WatchlistEntry> entries) => [for (final e in entries) e.item.id];
      ServerFavoritesSource source(Set<String> hiddenKeys) => ServerFavoritesSource(
        client: client,
        serverId: ServerId('ps'),
        scope: WatchlistScopeId(profileId: 'p', backend: MediaBackend.pleyaServer, accountId: 'ps', userId: 'user'),
        visibleTitles: WatchlistVisibility(hiddenKeys: () async => hiddenKeys, service: service).visible,
      );
      expect(keys(await source({}).fetch()), ['kids-1', 'main-0', 'more-2', 'tv-show']);
      final seen = await source({'ps:kids'}).fetch();
      expect(keys(seen), ['main-0', 'more-2', 'tv-show']);
      expect([for (final e in seen) e.memberships.single.sourcePosition], [0, 1, 2]);
      expect(seen.map((e) => e.lastKnownMatch?.id), ['main-0', 'more-2', 'tv-show']);
    });
  });

  group('a large Pleya Server', () {
    /// [films] films over a hundred years, the newest first in the list, and
    /// [series] series; `kids` holds the same kind of titles and is hidden.
    Future<PleyaFakeServer> large({
      int films = 10000,
      int series = 0,
      bool numbers = true,
      bool Function(Uri url)? fails,
    }) async {
      final fake = PleyaFakeServer(pageSizeCap: 500, watchState: true)
        ..filtersCapability = true
        ..personalCapability = true;
      for (final (id, kind) in [('main', 'movies'), ('kids', 'movies'), ('tv', 'shows'), ('kids-tv', 'shows')]) {
        fake.addLibrary(id: id, title: id, kind: kind);
      }
      final start = DateTime.utc(2020);
      for (var i = 0; i < films; i++) {
        fake.addItem(
          id: 'film-$i',
          kind: 'movie',
          title: i % 500 == 7 ? 'Water $i' : 'Film $i',
          libraryId: 'main',
          year: 1920 + (i * 7 + i ~/ 500) % 100,
          addedAt: start.add(Duration(minutes: i)).toIso8601String(),
          externalIds: numbers ? {'tmdb': 100000 + i} : null,
        );
      }
      for (var i = 0; i < series; i++) {
        fake.addItem(
          id: 'show-$i',
          kind: 'show',
          title: 'Series $i',
          libraryId: 'tv',
          year: 1920 + i % 100,
          addedAt: start.add(Duration(minutes: i)).toIso8601String(),
          externalIds: numbers ? {'tmdb': 200000 + i} : null,
        );
      }
      for (var i = 0; i < 3; i++) {
        fake.addItem(
          id: 'kids-$i',
          kind: 'movie',
          title: 'Water kids $i',
          libraryId: 'kids',
          year: 2001 + i,
          addedAt: start.toIso8601String(),
          externalIds: numbers ? {'tmdb': 300000 + i} : null,
        );
      }
      await pleya(fake, fails: fails).refreshCapabilities();
      return fake;
    }

    void watched(PleyaFakeServer fake, String id, int daysAgo, {bool next = false}) {
      fake.hubs[next ? 'next_up' : 'continue_watching']!.add(id);
      if (next) return;
      fake.watchStates[id] = {
        'item_id': id,
        'position_ms': 1000,
        'watched': false,
        'play_count': 0,
        'updated_at': DateTime.now().toUtc().subtract(Duration(days: daysAgo)).toIso8601String(),
      };
      fake.items[id]!['user_state'] = fake.watchStates[id];
    }

    void episode(PleyaFakeServer fake, int show, {String? library}) {
      if (library != null) {
        fake.addItem(id: 'show-$show', kind: 'show', title: 'Series $show', libraryId: library);
      }
      fake.addItem(id: 's-$show', kind: 'season', title: 'Season 1', parentId: 'show-$show', index: 1);
      fake.addItem(id: 'e-$show', kind: 'episode', title: 'Water episode', parentId: 's-$show', index: 1);
    }

    /// The requests [run] makes, and how long it takes.
    Future<(T, List<String>)> measured<T>(PleyaFakeServer fake, String what, Future<T> Function() run) async {
      fake.requests.clear();
      final watch = Stopwatch()..start();
      final result = await run();
      printOnFailure(
        '$what: ${fake.requests.length} requests, ${watch.elapsedMilliseconds} ms\n${fake.requests.join('\n')}',
      );
      return (result, [...fake.requests]);
    }

    const keys = {'ps:kids', 'ps:kids-tv'};

    test('Continue Watching is whole, in the same order, without reading a library', () async {
      final fake = await large(series: 3500);
      var day = 0;
      for (var i = 0; i < 14; i++) {
        watched(fake, 'film-${i * 700 + 3}', day += 1);
        if (i == 5) watched(fake, 'kids-1', day += 1);
      }
      fake.addItem(id: 'no-year', kind: 'movie', title: 'No year', libraryId: 'main', addedAt: '2020-01-01T00:00:00Z');
      watched(fake, 'no-year', day += 1);
      episode(fake, 10);
      episode(fake, 3400);
      episode(fake, 9000, library: 'kids-tv');
      watched(fake, 'e-10', day += 1);
      watched(fake, 'e-3400', 0, next: true);
      watched(fake, 'e-9000', 0, next: true);

      final (all, _) = await measured(fake, 'deck, nothing hidden', () => deck({}));
      expect(all, hasLength(19));
      final (seen, requests) = await measured(fake, 'deck, hidden', () => deck(keys));
      expect(seen, [
        for (final id in all)
          if (id != 'kids-1' && id != 'e-9000') id,
      ]);
      expect(requests.where((r) => r.contains('/hubs/')), hasLength(2 + 1 + 2));
      expect(requests.where((r) => RegExp('/libraries/.*/items').hasMatch(r)), isEmpty);
    });

    test('Continue Watching is not shorter when the hidden library fills the list of the server', () async {
      final fake = await large(films: 10);
      for (var i = 0; i < 230; i++) {
        fake.addItem(id: 'kids-x$i', kind: 'movie', title: 'Kids $i', libraryId: 'kids');
        watched(fake, 'kids-x$i', 1);
      }
      for (var i = 0; i < 10; i++) {
        watched(fake, 'film-$i', 10 + i);
      }
      expect(await deck(keys), [for (var i = 0; i < 10; i++) 'film-$i']);
    });

    test('a library that fails keeps what was on the row, and is not listed until it answers', () async {
      var down = false;
      final fake = await large(films: 10, fails: (url) => down && url.queryParameters['library_id'] == 'main');
      fake.addLibrary(id: 'more', title: 'more', kind: 'movies');
      fake.addItem(id: 'more-1', kind: 'movie', title: 'More', libraryId: 'more');
      watched(fake, 'film-3', 1);
      watched(fake, 'kids-1', 2);
      watched(fake, 'more-1', 3);
      expect(await deck(keys), ['film-3', 'more-1']);

      down = true;
      watched(fake, 'film-4', 4);
      expect(await deck(keys), ['film-3', 'more-1'], reason: 'the new one cannot be placed yet');
      down = false;
      expect(await deck(keys), ['film-3', 'more-1', 'film-4']);
    });

    test('search finds every title, whatever the size of the library', () async {
      for (final numbers in [true, false]) {
        start();
        final fake = await large(numbers: numbers);
        final what = numbers ? 'with numbers' : 'by year';
        final (all, _) = await measured(fake, 'search, nothing hidden', () => found('water', {}));
        expect(all, hasLength(23));
        final (first, pages) = await measured(
          fake,
          'search in 10000, $what',
          () => service.searchAcrossServers('water', hiddenLibraryKeys: keys),
        );
        expect(first.items.map((i) => i.id), [
          for (final id in all)
            if (!id.startsWith('kids')) id,
        ]);
        expect(first.complete, isTrue);
        if (numbers) {
          final read = pages.where((r) => r.contains('/items') && !r.contains('external_id'));
          expect(read, hasLength(lessThan(4)), reason: 'the rest is asked by number');
        }
        final (_, again) = await measured(fake, 'search again, $what', () => found('water', keys));
        expect(again.where((r) => r.contains('/items')), isEmpty);
      }
    });

    test('search finds the episodes of a series among thousands', () async {
      final fake = await large(films: 0, series: 3500);
      episode(fake, 20);
      episode(fake, 3000);
      episode(fake, 9000, library: 'kids-tv');
      final (seen, _) = await measured(fake, 'search episodes in 3500 series', () => found('water episode', keys));
      expect(seen.toSet(), {'e-20', 'e-3000'});
    });

    test('a film without a year is found by its number, and one without either only among the newest', () async {
      final fake = await large(films: 4000);
      fake.addItem(
        id: 'numbered',
        kind: 'movie',
        title: 'Water old',
        libraryId: 'main',
        addedAt: '2019-01-01T00:00:00Z',
        externalIds: {'tmdb': 9},
      );
      fake.addItem(
        id: 'new',
        kind: 'movie',
        title: 'Water new',
        libraryId: 'main',
        addedAt: DateTime.utc(2020).add(const Duration(minutes: 2000)).toIso8601String(),
      );
      final (seen, _) = await measured(
        fake,
        'search with films without a year',
        () => service.searchAcrossServers('water', hiddenLibraryKeys: keys),
      );
      expect({for (final i in seen.items) i.id}, {'numbered', 'new', for (var i = 7; i < 4000; i += 500) 'film-$i'});
      expect(seen.complete, isTrue);

      start();
      final beyond = await large(films: 4000);
      beyond.addItem(id: 'old', kind: 'movie', title: 'Water old', libraryId: 'main', addedAt: '2019-01-01T00:00:00Z');
      final (without, _) = await measured(
        beyond,
        'search with an old film that says nothing',
        () => service.searchAcrossServers('water', hiddenLibraryKeys: keys),
      );
      expect({for (final i in without.items) i.id}, {for (var i = 7; i < 4000; i += 500) 'film-$i'});
      expect(without.complete, isFalse, reason: 'it is not known where that one is');
      final (_, again) = await measured(beyond, 'the same again', () => found('water', keys));
      expect(again.where((r) => r.contains('/items')), isEmpty, reason: 'it would read the same pages again');
    });

    test('favourites that cannot all be placed come as a part', () async {
      final fake = await large(films: 4000);
      fake.addItem(id: 'old', kind: 'movie', title: 'Old', libraryId: 'main', addedAt: '2019-01-01T00:00:00Z');
      fake.favoriteIds.addAll(['film-1', 'old', 'kids-1', 'film-3900']);
      final source = ServerFavoritesSource(
        client: manager.getClient(ServerId('ps'))!,
        serverId: ServerId('ps'),
        scope: WatchlistScopeId(profileId: 'p', backend: MediaBackend.pleyaServer, accountId: 'ps', userId: 'user'),
        visibleTitles: WatchlistVisibility(hiddenKeys: () async => keys, service: service).visible,
      );
      await expectLater(
        source.fetch(),
        throwsA(
          isA<PartialWatchlist>().having((p) => [for (final e in p.entries) e.item.id], 'entries', [
            'film-1',
            'film-3900',
          ]),
        ),
      );
    });
  });

  group('the kijklijst', () {
    late PleyaFakeServer fake;
    late PleyaServerClient client;
    late Set<String> hides;
    late WatchlistSnapshotStore snapshots;
    final scope = WatchlistScopeId(profileId: 'p', backend: MediaBackend.pleyaServer, accountId: 'ps', userId: 'user');

    setUp(() async {
      fake = PleyaFakeServer()..personalCapability = true;
      for (final id in ['main', 'kids']) {
        fake.addLibrary(id: id, title: id, kind: 'movies');
        fake.addItem(id: 'of-$id', kind: 'movie', title: id, libraryId: id);
        fake.favoriteIds.add('of-$id');
      }
      hides = {};
      snapshots = WatchlistSnapshotStore(cache: PlexApiCache.instance);
      client = pleya(fake);
      await client.refreshCapabilities();
    });

    /// [saved] files it as Jellyfin favourites: a stored list of Pleya Server is
    /// not read back.
    WatchlistProvider open({bool saved = false}) {
      final visibility = WatchlistVisibility(hiddenKeys: () async => hides, service: service);
      final provider = WatchlistProvider(
        snapshots: snapshots,
        visibility: visibility,
        repository: WatchlistRepository(
          sources: [
            ServerFavoritesSource(
              client: client,
              serverId: ServerId('ps'),
              scope: saved
                  ? WatchlistScopeId(profileId: 'p', backend: MediaBackend.jellyfin, accountId: 'ps', userId: 'user')
                  : scope,
              visibleTitles: visibility.visible,
            ),
          ],
        ),
      );
      addTearDown(provider.dispose);
      return provider;
    }

    void choose(WatchlistProvider provider, Set<String> keys) => provider.applyHidden(hides = keys);
    List<String> ids(WatchlistProvider provider) => [for (final e in provider.entries) e.item.id];
    Future<void> settled(WatchlistProvider provider) async {
      for (var i = 0; i < 200 && (i == 0 || !provider.hasLoaded); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    }

    test('follows a library that is hidden and shown again, also when the server is gone', () async {
      final provider = open();
      await provider.load();
      expect(ids(provider), ['of-main', 'of-kids']);

      choose(provider, {'ps:kids'});
      expect(ids(provider), isNot(contains('of-kids')), reason: 'at once');
      await settled(provider);
      expect(ids(provider), ['of-main']);
      expect(provider.entries.single.lastKnownMatch?.libraryId, 'main');

      choose(provider, {});
      await settled(provider);
      expect(ids(provider), ['of-main', 'of-kids']);

      fake.unreachable = true;
      choose(provider, {'ps:kids'});
      await settled(provider);
      expect(ids(provider), isNot(contains('of-kids')));
    });

    test('the saved list holds for the libraries that were hidden then', () async {
      hides = {'ps:kids'};
      await open(saved: true).load();
      start();
      final later = open(saved: true);
      await later.load(offline: true);
      expect(ids(later), ['of-main'], reason: 'no server needed');

      hides = {};
      await open(saved: true).load();
      hides = {'ps:kids'};
      final hiddenSince = open(saved: true);
      await hiddenSince.load(offline: true);
      expect(ids(hiddenSince), isNot(contains('of-kids')));
    });

    test('an answer from before the choice does not land after it', () async {
      final slow = Completer<void>(), later = Completer<void>();
      var first = true;
      final visibility = WatchlistVisibility(hiddenKeys: () async => hides, service: service);
      final provider = WatchlistProvider(
        snapshots: snapshots,
        visibility: visibility,
        repository: WatchlistRepository(
          sources: [
            ServerFavoritesSource(
              client: client,
              serverId: ServerId('ps'),
              scope: scope,
              visibleTitles: visibility.visible,
            ),
            _AccountList(null, until: () => (first ? slow : later).future),
          ],
        ),
      );
      addTearDown(provider.dispose);
      final seen = <String>{};
      provider.addListener(() => seen.addAll(ids(provider)));
      final loading = provider.load();
      // The favourites are in, the other list is still under way.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      first = false;
      choose(provider, {'ps:kids'});
      slow.complete();
      await loading;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(ids(provider), isNot(contains('of-kids')));
      later.complete();
      await settled(provider);
      expect(ids(provider), unorderedEquals(['of-main', 'x']));
      expect(seen, isNot(contains('of-kids')));
    });

    test('a part is shown, not kept as the list, and the rest is asked for once in silence', () {
      fakeAsync((async) {
        for (final whole in [true, false]) {
          final source = _Answers([
            (ids: ['a'], whole: false),
            (ids: ['a', 'b'], whole: whole),
          ]);
          final kept = _Kept()..ids = ['a', 'b', 'c'];
          final provider = WatchlistProvider(
            snapshots: kept,
            repository: WatchlistRepository(sources: [source]),
          );
          unawaited(provider.load());
          async.elapse(const Duration(seconds: 1));
          expect(ids(provider), ['a']);
          expect((provider.isComplete, provider.error), (false, null));
          expect(kept.ids, ['a', 'b', 'c']);

          var spun = false;
          provider.addListener(() => spun |= provider.isLoading);
          async.elapse(const Duration(hours: 1));
          expect(ids(provider), ['a', 'b']);
          expect((provider.isComplete, spun, source.fetches), (whole, false, 2));
          expect(kept.ids, whole ? ['a', 'b'] : ['a', 'b', 'c']);
          provider.dispose();
        }
      });
    });

    test('the rest does not land on another profile, nor over a title just added or removed', () {
      fakeAsync((async) {
        for (final what in ['switch', 'switch late', 'add late', 'remove late', 'nothing']) {
          final source = _Answers([
            (ids: ['a'], whole: false),
            (ids: ['a', 'b'], whole: true),
          ], slow: const Duration(seconds: 5));
          final kept = _Kept();
          final provider = WatchlistProvider(
            snapshots: kept,
            repository: WatchlistRepository(sources: [source]),
          );
          unawaited(provider.load());
          async.elapse(const Duration(seconds: 6));
          expect(ids(provider), ['a']);
          async.elapse(Duration(seconds: what == 'switch' ? 1 : 46));
          expect(source.fetches, what == 'switch' ? 1 : 2);
          switch (what) {
            case 'switch' || 'switch late':
              provider.reset();
            case 'add late':
              final added = MediaItem(
                id: 'c',
                backend: MediaBackend.jellyfin,
                kind: MediaKind.movie,
                title: 'c',
                serverId: 'jf',
                guid: 'plex://movie/7',
              );
              unawaited(provider.addToWatchlist(added, isOffline: false));
            case 'remove late':
              unawaited(provider.removeFromWatchlist(provider.entries.single, isOffline: false));
          }
          async.elapse(const Duration(hours: 1));
          expect(source.fetches, what == 'switch' ? 1 : 2);
          expect(provider.entries.map((e) => e.item.id), switch (what) {
            'nothing' => ['a', 'b'],
            'add late' => ['c', 'a'],
            _ => isEmpty,
          }, reason: what);
          expect(kept.ids, what == 'nothing' ? ['a', 'b'] : null, reason: what);
          provider.dispose();
        }
      });
    });

    test('the title of an account list stays, the copy in the hidden library does not', () async {
      hides = {};
      final match = MediaItem(id: 'of-kids', backend: MediaBackend.pleyaServer, kind: MediaKind.movie, serverId: 'ps');
      final provider = WatchlistProvider(
        snapshots: snapshots,
        visibility: WatchlistVisibility(hiddenKeys: () async => hides, service: service),
        repository: WatchlistRepository(sources: [_AccountList(match)]),
      );
      addTearDown(provider.dispose);
      await provider.load();
      expect(provider.entries.single.lastKnownMatch, isNotNull);
      choose(provider, {'ps:kids'});
      expect(provider.entries.single.lastKnownMatch, isNull);
      expect(provider.entries.single.availability, WatchlistAvailability.unknown);
      await settled(provider);
    });
  });

  group('the copy found for a title', () {
    WatchlistEntry entry(int tmdb) => WatchlistEntry(
      key: 'tmdb:$tmdb',
      kind: MediaKind.movie,
      item: MediaItem(id: 'x', backend: MediaBackend.plex, kind: MediaKind.movie, title: 'Film'),
      externalIds: ExternalIds(tmdb: tmdb),
      memberships: [
        WatchlistMembership(
          scope: WatchlistScopeId(profileId: 'p', backend: MediaBackend.plex, accountId: 'a', userId: 'u'),
          remoteKey: 'x',
        ),
      ],
    );

    late Set<String> hides;
    var down = false;

    /// `main-0` and `kids-1` are the same film.
    WatchlistAvailabilityResolver resolver() {
      final client = jellyfin(
        before: (url) async {
          if (down && url.queryParameters.containsKey('ParentId')) return http.Response('busy', 500);
          return null;
        },
      );
      return WatchlistAvailabilityResolver(
        profileId: 'p',
        serversFor: () => [(serverId: ServerId('jf'), backend: MediaBackend.jellyfin, client: client, online: true)],
        cache: PlexApiCache.instance,
        visibility: WatchlistVisibility(hiddenKeys: () async => hides, service: service),
      );
    }

    setUp(() {
      hides = {'jf:kids'};
      down = false;
    });

    test('is the one in a library the profile sees', () async {
      expect((await resolver().resolve(entry(1000))).match?.libraryId, 'main');
      hides = {'jf:main'};
      expect((await resolver().resolve(entry(1000))).match?.id, 'kids-1', reason: 'not the remembered answer');
      hides = {'jf:main', 'jf:kids'};
      final none = await resolver().resolve(entry(1000));
      expect((none.match, none.coverageComplete), (null, true));
      hides = {};
      expect((await resolver().resolve(entry(1000))).match, isNotNull);
    });

    test('is no "not here" while the libraries do not answer', () async {
      down = true;
      final result = await resolver().resolve(entry(1000));
      expect((result.match, result.coverageComplete), (null, false));
      down = false;
      expect((await resolver().resolve(entry(1000))).match?.id, 'main-0');
    });
  });
}
