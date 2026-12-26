/// "Nieuwste aflevering" in Alle series: what each backend is asked and which
/// date each item carries into the merge.
library;

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/library_query.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/models/plex/plex_config.dart';
import 'package:pleya/services/jellyfin_client.dart';
import 'package:pleya/services/local_library/local_library_query.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/plex_client.dart';
import 'package:pleya/services/unified_catalog/catalog_service.dart';
import 'package:pleya/services/unified_catalog/source_cursor.dart';
import 'package:pleya/services/unified_catalog/unified_catalog_query.dart';

http.Response _json(Object body) => http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});

const _latestEpisodeCatalog = UnifiedCatalogQuery(
  kind: MediaKind.show,
  sortField: UnifiedCatalogSortField.lastContentAdded,
  sortDirection: LibrarySortDirection.descending,
);

/// A page of Alle series on Nieuwste aflevering, as the unified catalog asks it.
final _latestEpisode = _latestEpisodeCatalog.toLibraryQuery(offset: 0, limit: 50);

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    PlexApiCache.initialize(db);
  });
  tearDown(() => db.close());

  // A Plex show library as the server holds it: the shows in its own
  // episode.addedAt order, and the episode stream newest first.
  const base = 1765000000;
  const y2019 = 1546300800;
  Map<String, dynamic> showJson(String key, int addedAt) => {
    'ratingKey': key,
    'type': 'show',
    'title': 'Show $key',
    'addedAt': addedAt,
    'librarySectionID': 2,
  };
  Map<String, dynamic> episodeJson(String show, int addedAt) => {
    'ratingKey': '$show-$addedAt',
    'type': 'episode',
    'title': 'Episode',
    'parentRatingKey': '$show-s1',
    'grandparentRatingKey': show,
    'addedAt': addedAt,
    'librarySectionID': 2,
  };

  ({PlexClient plex, List<Uri> episodeReads}) plexLibrary({
    required List<Map<String, dynamic>> shows,
    required List<Map<String, dynamic>> episodes,
    bool episodesFail = false,
    int failFirstReads = 0,
    int? failReadsFrom,
  }) {
    final episodeReads = <Uri>[];
    final plex = PlexClient.forTesting(
      config: PlexConfig(
        baseUrl: 'https://plex.example.com',
        token: 'token',
        clientIdentifier: 'client-id',
        product: 'Pleya',
        version: 'test',
      ),
      serverId: ServerId('plex-1'),
      serverName: 'Plex',
      httpClient: MockClient((req) async {
        if (req.url.path != '/library/sections/2/all' && req.url.path != '/library/shared/all') {
          return http.Response('unexpected request', 500);
        }
        final query = req.url.queryParameters;
        final start = int.parse(query['X-Plex-Container-Start'] ?? '0');
        final size = int.parse(query['X-Plex-Container-Size'] ?? '50');
        List<Map<String, dynamic>> slice(List<Map<String, dynamic>> all) =>
            start >= all.length ? const [] : all.sublist(start, (start + size).clamp(0, all.length));
        if (query['type'] == '4') {
          episodeReads.add(req.url);
          if (episodesFail ||
              episodeReads.length <= failFirstReads ||
              (failReadsFrom != null && episodeReads.length >= failReadsFrom)) {
            return http.Response('busy', 503);
          }
          return _json({
            'MediaContainer': {'totalSize': episodes.length, 'Metadata': slice(episodes)},
          });
        }
        return _json({
          'MediaContainer': {'totalSize': shows.length, 'Metadata': slice(shows)},
        });
      }),
    );
    addTearDown(plex.close);
    return (plex: plex, episodeReads: episodeReads);
  }

  test('Plex dates each show of the page from its own episode stream, exactly', () async {
    final library = plexLibrary(
      shows: [showJson('simpsons', base + 100), showJson('oldie', y2019), showJson('quiet', base + 50)],
      episodes: [
        episodeJson('simpsons', base + 900),
        episodeJson('simpsons', base + 890),
        // A season drop of other shows pushes the old show's new episode deep
        // into the stream, past anything a server-wide window would hold.
        for (var i = 0; i < 400; i++) episodeJson('noise$i', base + 800 - i),
        episodeJson('oldie', base + 300),
        episodeJson('quiet', base + 60),
      ],
    );

    final page = await library.plex.fetchLibraryPagedContent('2', query: _latestEpisode, libraryKind: MediaKind.show);

    expect(
      {for (final item in page.items) item.id: item.lastContentAddedAt},
      {'simpsons': base + 900, 'oldie': base + 300, 'quiet': base + 60},
    );
    expect(page.items.map((item) => item.lastContentSortKey), everyElement(isNull));
    expect(page.items[1].addedAt, y2019, reason: 'the show keeps the date it first arrived');
    final read = library.episodeReads.first.queryParameters;
    expect(read['sort'], 'addedAt:desc');
    expect(read, isNot(contains('includeGuids')), reason: 'dating needs no provider numbers');
    expect(read['X-Plex-Container-Size'], '300');
    expect(library.episodeReads.map((uri) => uri.queryParameters['X-Plex-Container-Start']), ['0', '300']);
  });

  test('Plex stops reading the stream once every show of the page is dated', () async {
    final library = plexLibrary(
      shows: [showJson('a', base), showJson('b', base)],
      episodes: [
        episodeJson('a', base + 900),
        episodeJson('b', base + 800),
        for (var i = 0; i < 2000; i++) episodeJson('other$i', base + 700 - i),
      ],
    );

    await library.plex.fetchLibraryPagedContent('2', query: _latestEpisode, libraryKind: MediaKind.show);

    expect(library.episodeReads, hasLength(1));
  });

  test('Plex reads no further than its cap, and dates what is left at the last episode it read', () async {
    final library = plexLibrary(
      shows: [showJson('busy', base), showJson('ancient', y2019)],
      episodes: [
        episodeJson('busy', base + 5000),
        for (var i = 0; i < 4000; i++) episodeJson('other$i', base + 4000 - i),
        episodeJson('ancient', y2019 + 10),
      ],
    );

    final page = await library.plex.fetchLibraryPagedContent('2', query: _latestEpisode, libraryKind: MediaKind.show);

    expect(library.episodeReads, hasLength(10), reason: '3000 episodes in pages of 300');
    final ancient = page.items.last;
    expect(ancient.lastContentAddedAt, isNull, reason: 'no date the server did not give');
    // The 3000th episode read is other2998: the ancient show's last episode is
    // no newer than that.
    expect(ancient.lastContentSortKey, base + 4000 - 2998);
  });

  test('Plex keeps the stream for the next page and reads it again on a reload', () async {
    final library = plexLibrary(
      shows: [for (var i = 0; i < 60; i++) showJson('s$i', base)],
      episodes: [for (var i = 0; i < 60; i++) episodeJson('s$i', base + 1000 - i)],
    );

    await library.plex.fetchLibraryPagedContent('2', query: _latestEpisode, libraryKind: MediaKind.show);
    final second = await library.plex.fetchLibraryPagedContent(
      '2',
      query: _latestEpisode.copyWith(offset: 50),
      libraryKind: MediaKind.show,
    );
    expect(library.episodeReads, hasLength(1), reason: 'the first read already dated the next page');
    expect(second.items.first.lastContentAddedAt, base + 950);

    await library.plex.fetchLibraryPagedContent('2', query: _latestEpisode, libraryKind: MediaKind.show);
    expect(library.episodeReads, hasLength(2), reason: 'a catalog that starts over reads the stream again');
  });

  test('Plex leaves a page undated when the stream cannot be read, and the next page asks again', () async {
    final library = plexLibrary(
      shows: [for (var i = 0; i < 60; i++) showJson('s$i', base)],
      episodes: [for (var i = 0; i < 60; i++) episodeJson('s$i', base + 1000 - i)],
      episodesFail: true,
    );

    final page = await library.plex.fetchLibraryPagedContent('2', query: _latestEpisode, libraryKind: MediaKind.show);
    expect(page.items.first.lastContentAddedAt, isNull);
    expect(page.items.first.lastContentSortKey, isNull);
    final before = library.episodeReads.length;

    await library.plex.fetchLibraryPagedContent(
      '2',
      query: _latestEpisode.copyWith(offset: 50),
      libraryKind: MediaKind.show,
    );
    expect(library.episodeReads.length, greaterThan(before));
  });

  test('the library browse tab keeps Plex its own sort and reads no episodes', () async {
    final library = plexLibrary(shows: [showJson('a', base)], episodes: [episodeJson('a', base + 900)]);

    await library.plex.fetchLibraryPagedContent(
      '2',
      query: const LibraryQuery(
        kind: MediaKind.show,
        sort: LibrarySort(field: 'episode.addedAt', direction: LibrarySortDirection.descending),
      ),
      libraryKind: MediaKind.show,
    );

    expect(library.episodeReads, isEmpty, reason: 'only the unified catalog merges on the date');
  });

  test('the shared section has no episode stream of its own and is not read', () async {
    final library = plexLibrary(shows: [showJson('a', base)], episodes: [episodeJson('a', base + 900)]);
    await library.plex.fetchLibraryPagedContent('shared', query: _latestEpisode, libraryKind: MediaKind.show);
    expect(library.episodeReads, isEmpty);
  });

  test('a deep page without a first page in this run does not read the stream from the top', () async {
    final library = plexLibrary(
      shows: [for (var i = 0; i < 60; i++) showJson('s$i', base)],
      episodes: [for (var i = 0; i < 60; i++) episodeJson('s$i', base + 1000 - i)],
    );
    await library.plex.fetchLibraryPagedContent(
      '2',
      query: _latestEpisode.copyWith(offset: 50),
      libraryKind: MediaKind.show,
    );
    expect(library.episodeReads, isEmpty);
  });

  test('a library whose first read fails waits below the dated series instead of above them', () async {
    final library = plexLibrary(
      shows: [showJson('a', y2019), showJson('b', y2019 + 1), showJson('c', y2019 + 2), showJson('d', y2019 + 3)],
      episodes: [
        episodeJson('a', base + 900),
        episodeJson('b', base + 700),
        episodeJson('c', base + 300),
        episodeJson('d', base + 100),
      ],
      failFirstReads: 1,
    );
    final jellyfin = _jellyfinWith([
      {'Id': 'j', 'Type': 'Series', 'Name': 'J', 'DateCreated': _iso(base + 5), 'DateLastMediaAdded': _iso(base + 500)},
    ]);

    final merged = await _mergeIds(library.plex, jellyfin, pageSize: 2);

    // The first page went out without any date: it waits below Jellyfin
    // instead of jumping above it. The second page's read worked.
    expect(merged, ['j', 'a', 'b', 'c', 'd']);
  });

  // A show the read did not reach is no newer than the last episode read:
  // the stream is newest first.
  ({List<Map<String, dynamic>> shows, List<Map<String, dynamic>> episodes}) halfRead(List<String> order) => (
    shows: [for (final key in order) showJson(key, y2019)],
    episodes: [
      episodeJson('new', base + 900),
      for (var i = 0; i < 299; i++) episodeJson('noise$i', base + 800 - i),
      episodeJson('old', base + 100),
      episodeJson('ancient', y2019 + 10),
    ],
  );

  test('a show the read did not reach sorts no later than the last episode read', () async {
    final half = halfRead(['new', 'old', 'ancient']);
    final library = plexLibrary(shows: half.shows, episodes: half.episodes, failReadsFrom: 2);
    final jellyfin = _jellyfinWith([
      {'Id': 'j', 'Type': 'Series', 'Name': 'J', 'DateCreated': _iso(base + 5), 'DateLastMediaAdded': _iso(base + 600)},
    ]);

    final merged = await _mergeIds(library.plex, jellyfin);

    // The first read ended at noise298 (+502): old and ancient are below it,
    // and so below the Jellyfin series at +600.
    expect(merged, ['new', 'j', 'old', 'ancient']);
  });

  test('oldest first a show the read did not reach keeps the same bound', () async {
    final half = halfRead(['ancient', 'old', 'new']);
    final library = plexLibrary(shows: half.shows, episodes: half.episodes, failReadsFrom: 2);
    final jellyfin = _jellyfinWith([
      {'Id': 'j', 'Type': 'Series', 'Name': 'J', 'DateCreated': _iso(base + 5), 'DateLastMediaAdded': _iso(base + 600)},
    ]);

    final merged = await _mergeIds(
      library.plex,
      jellyfin,
      query: const UnifiedCatalogQuery(
        kind: MediaKind.show,
        sortField: UnifiedCatalogSortField.lastContentAdded,
        sortDirection: LibrarySortDirection.ascending,
      ),
    );

    expect(merged, ['ancient', 'old', 'j', 'new']);
  });

  test('Emby orders series but gives no date: that comes from the episodes', () async {
    final requests = <Uri>[];
    final emby = JellyfinClient.forTesting(
      connection: JellyfinConnection(
        id: 'srv-1/user-1',
        baseUrl: 'https://emby.example.com',
        serverName: 'Home',
        serverMachineId: 'srv-1',
        userId: 'user-1',
        userName: 'edde',
        accessToken: 'tok-abc',
        deviceId: 'dev-xyz',
        createdAt: DateTime.fromMillisecondsSinceEpoch(0),
        isEmby: true,
      ),
      httpClient: MockClient((req) async {
        requests.add(req.url);
        final episodes = req.url.queryParameters['IncludeItemTypes'] == 'Episode';
        Map<String, Object?> row(String id, int day) => episodes
            ? {
                'Id': '$id-e',
                'Type': 'Episode',
                'Name': 'e',
                'SeriesId': id,
                'DateCreated': DateTime.utc(2026, 12, day).toIso8601String(),
              }
            : {'Id': id, 'Type': 'Series', 'Name': id, 'DateCreated': DateTime.utc(2025).toIso8601String()};
        return _json({
          'Items': [row('old', 7), row('new', 5)],
          'TotalRecordCount': 2,
        });
      }),
    );
    addTearDown(emby.close);

    final page = await emby.fetchLibraryPagedContent('lib-tv', query: _latestEpisode, libraryKind: MediaKind.show);
    expect(
      [for (final item in page.items) (item.id, item.lastContentAddedAt)],
      [
        for (final (id, day) in [('old', 7), ('new', 5)])
          (id, DateTime.utc(2026, 12, day).millisecondsSinceEpoch ~/ 1000),
      ],
    );
    final read = requests.singleWhere((uri) => uri.queryParameters['IncludeItemTypes'] == 'Episode');
    expect(read.path, '/Users/user-1/Items');
    expect(read.queryParameters['ParentId'], 'lib-tv');

    requests.clear();
    await emby.fetchLibraryPagedContent(
      'lib-tv',
      query: _latestEpisode.copyWith(dateLastContent: false),
      libraryKind: MediaKind.show,
    );
    expect(requests, hasLength(1), reason: 'the library tab reads no episodes');
  });

  test('an old Plex show with a recent episode sorts exactly against a Jellyfin series', () async {
    final library = plexLibrary(
      shows: [showJson('simpsons', base + 100), showJson('oldie', y2019), showJson('quiet', base + 400)],
      episodes: [
        episodeJson('simpsons', base + 900),
        for (var i = 0; i < 400; i++) episodeJson('noise$i', base + 850 - i),
        episodeJson('oldie', base + 300),
        episodeJson('quiet', base + 100),
      ],
    );
    String iso(int seconds) => DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true).toIso8601String();
    final jellyfin = JellyfinClient.forTesting(
      connection: JellyfinConnection(
        id: 'srv-1/user-1',
        baseUrl: 'https://jf.example.com',
        serverName: 'Home',
        serverMachineId: 'srv-1',
        userId: 'user-1',
        userName: 'edde',
        accessToken: 'tok-abc',
        deviceId: 'dev-xyz',
        createdAt: DateTime.fromMillisecondsSinceEpoch(0),
      ),
      httpClient: MockClient(
        (req) async => _json({
          'Items': [
            {
              'Id': 'middle',
              'Type': 'Series',
              'Name': 'Middle Series',
              'DateCreated': iso(base + 5),
              'DateLastMediaAdded': iso(base + 200),
            },
          ],
          'TotalRecordCount': 1,
        }),
      ),
    );
    addTearDown(jellyfin.close);

    CatalogLibrary catalogLibrary(String serverId, MediaBackend backend, String libraryId) => (
      serverId: ServerId(serverId),
      serverName: serverId,
      libraryId: libraryId,
      backend: backend,
      libraryTitle: 'TV',
    );
    final service = UnifiedCatalogService(
      query: const UnifiedCatalogQuery(
        kind: MediaKind.show,
        sortField: UnifiedCatalogSortField.lastContentAdded,
        sortDirection: LibrarySortDirection.descending,
      ),
      libraries: [
        catalogLibrary('plex-1', MediaBackend.plex, '2'),
        catalogLibrary('srv-1', MediaBackend.jellyfin, 'lib-tv'),
      ],
      clientFor: (id) => id.value == 'plex-1' ? library.plex : jellyfin,
      pageSize: 50,
      groupsPerPage: 10,
    );
    for (var i = 0; i < 10 && !service.isComplete; i++) {
      await service.loadMore();
    }

    final merged = [for (final group in service.snapshot.groups) group.representativeSource.item.id];
    // The 2019 show got an episode at +300, after the Jellyfin series' +200;
    // the show that arrived at +400 got nothing since +100.
    expect(merged, ['simpsons', 'oldie', 'middle', 'quiet']);
  });
  test('Plex leaves other sorts alone: no episode or recently-added request', () async {
    final paths = <String>[];
    final plex = PlexClient.forTesting(
      config: PlexConfig(
        baseUrl: 'https://plex.example.com',
        token: 'token',
        clientIdentifier: 'client-id',
        product: 'Pleya',
        version: 'test',
      ),
      serverId: ServerId('plex-1'),
      httpClient: MockClient((req) async {
        paths.add(req.url.path);
        return _json({
          'MediaContainer': {'totalSize': 0, 'Metadata': <Object>[]},
        });
      }),
    );
    addTearDown(plex.close);

    await plex.fetchLibraryPagedContent(
      '2',
      query: const LibraryQuery(
        kind: MediaKind.show,
        sort: LibrarySort(field: 'addedAt', direction: LibrarySortDirection.descending),
      ),
      libraryKind: MediaKind.show,
    );
    expect(paths, ['/library/sections/2/all']);
  });

  test('Jellyfin sorts on DateLastContentAdded and reads DateLastMediaAdded', () async {
    final requests = <Uri>[];
    final jellyfin = JellyfinClient.forTesting(
      connection: JellyfinConnection(
        id: 'srv-1/user-1',
        baseUrl: 'https://jf.example.com',
        serverName: 'Home',
        serverMachineId: 'srv-1',
        userId: 'user-1',
        userName: 'edde',
        accessToken: 'tok-abc',
        deviceId: 'dev-xyz',
        createdAt: DateTime.fromMillisecondsSinceEpoch(0),
      ),
      httpClient: MockClient((req) async {
        requests.add(req.url);
        return _json({
          'Items': [
            {
              'Id': 'hostage',
              'Type': 'Series',
              'Name': 'Voorbeeldserie',
              'DateCreated': '2025-01-01T00:00:00.0000000Z',
              'DateLastMediaAdded': '2026-12-07T20:00:00.0000000Z',
            },
          ],
          'TotalRecordCount': 1,
        });
      }),
    );
    addTearDown(jellyfin.close);

    final page = await jellyfin.fetchLibraryPagedContent('lib-tv', query: _latestEpisode, libraryKind: MediaKind.show);

    final request = requests.single;
    expect(request.queryParameters['SortBy'], 'DateLastContentAdded,SortName');
    expect(request.queryParameters['SortOrder'], 'Descending');
    expect(request.queryParameters['Fields']!.split(','), contains('DateLastMediaAdded'));
    expect(page.items.single.lastContentAddedAt, DateTime.utc(2026, 12, 7, 20).millisecondsSinceEpoch ~/ 1000);
    expect(page.items.single.addedAt, DateTime.utc(2025).millisecondsSinceEpoch ~/ 1000);
  });

  test('the local index does not answer it: it holds no last-episode date', () {
    final items = [MediaItem(id: 'a', backend: MediaBackend.plex, kind: MediaKind.show, title: 'A', addedAt: 1)];
    expect(queryLocalLibrary(items, _latestEpisode), isNull);
  });
}

String _iso(int seconds) => DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true).toIso8601String();

JellyfinClient _jellyfinWith(List<Map<String, dynamic>> series) {
  final jellyfin = JellyfinClient.forTesting(
    connection: JellyfinConnection(
      id: 'srv-1/user-1',
      baseUrl: 'https://jf.example.com',
      serverName: 'Home',
      serverMachineId: 'srv-1',
      userId: 'user-1',
      userName: 'edde',
      accessToken: 'tok-abc',
      deviceId: 'dev-xyz',
      createdAt: DateTime.fromMillisecondsSinceEpoch(0),
    ),
    httpClient: MockClient((req) async => _json({'Items': series, 'TotalRecordCount': series.length})),
  );
  addTearDown(jellyfin.close);
  return jellyfin;
}

Future<List<String>> _mergeIds(
  PlexClient plex,
  JellyfinClient jellyfin, {
  int pageSize = 50,
  UnifiedCatalogQuery query = _latestEpisodeCatalog,
}) async {
  CatalogLibrary catalogLibrary(String serverId, MediaBackend backend, String libraryId) =>
      (serverId: ServerId(serverId), serverName: serverId, libraryId: libraryId, backend: backend, libraryTitle: 'TV');
  final service = UnifiedCatalogService(
    query: query,
    libraries: [
      catalogLibrary('plex-1', MediaBackend.plex, '2'),
      catalogLibrary('srv-1', MediaBackend.jellyfin, 'lib-tv'),
    ],
    clientFor: (id) => id.value == 'plex-1' ? plex : jellyfin,
    pageSize: pageSize,
    groupsPerPage: 10,
  );
  for (var i = 0; i < 20 && !service.isComplete; i++) {
    await service.loadMore();
  }
  return [for (final group in service.snapshot.groups) group.representativeSource.item.id];
}
