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

const _latestEpisode = LibraryQuery(
  kind: MediaKind.show,
  limit: 50,
  sort: LibrarySort(field: 'episode.addedAt', direction: LibrarySortDirection.descending),
);

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    PlexApiCache.initialize(db);
  });
  tearDown(() => db.close());

  test('Plex asks its own episode.addedAt sort and dates each show from recently added', () async {
    const base = 1765000000;
    final requests = <Uri>[];
    var recentlyAddedCalls = 0;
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
        requests.add(req.url);
        if (req.url.path == '/library/recentlyAdded') {
          recentlyAddedCalls++;
          return _json({
            'MediaContainer': {
              'Metadata': [
                {
                  'ratingKey': 'simpsons-s38e1',
                  'type': 'episode',
                  'parentRatingKey': 'simpsons-s38',
                  'grandparentRatingKey': 'simpsons',
                  'addedAt': base + 900,
                  'librarySectionID': 2,
                },
                {
                  'ratingKey': 'murders-s1',
                  'type': 'season',
                  'parentRatingKey': 'murders',
                  'addedAt': base + 800,
                  'librarySectionID': 2,
                },
              ],
            },
          });
        }
        if (req.url.path == '/library/sections/2/all') {
          return _json({
            'MediaContainer': {
              'totalSize': 4,
              'Metadata': [
                {'ratingKey': 'simpsons', 'type': 'show', 'title': 'The Simpsons', 'addedAt': base + 100},
                {'ratingKey': 'murders', 'type': 'show', 'title': 'Only Murders', 'addedAt': base + 200},
                // Below the window, yet its own date is newer than the window's
                // oldest entry (a show Plex re-dated on a rematch).
                {'ratingKey': 'redated', 'type': 'show', 'title': 'Redated Show', 'addedAt': base + 850},
                {'ratingKey': 'quiet', 'type': 'show', 'title': 'Quiet Show', 'addedAt': base + 50},
              ],
            },
          });
        }
        return http.Response('unexpected request', 500);
      }),
    );
    addTearDown(plex.close);

    final page = await plex.fetchLibraryPagedContent('2', query: _latestEpisode, libraryKind: MediaKind.show);

    final sectionRequest = requests.singleWhere((uri) => uri.path == '/library/sections/2/all');
    expect(sectionRequest.queryParameters['sort'], 'episode.addedAt:desc');
    expect(
      {for (final item in page.items) item.id: item.lastContentAddedAt},
      {
        'simpsons': base + 900,
        'murders': base + 800,
        // Below the recently-added window the server tells no date: the field
        // holds real dates only, the merge works with the window's edge (see
        // the merge test below).
        'redated': null,
        'quiet': null,
      },
    );
    expect(page.items.first.addedAt, base + 100, reason: 'the show keeps the date it first arrived');

    // The next page of the same catalog reuses the dates instead of asking again.
    await plex.fetchLibraryPagedContent('2', query: _latestEpisode.copyWith(offset: 50), libraryKind: MediaKind.show);
    expect(recentlyAddedCalls, 1);
  });

  test(
    'Plex series below the window sort above a Jellyfin series whose last episode is older than the window',
    () async {
      const base = 1765000000;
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
          if (req.url.path == '/library/recentlyAdded') {
            return _json({
              'MediaContainer': {
                'Metadata': [
                  {
                    'ratingKey': 'simpsons-s38e1',
                    'type': 'episode',
                    'parentRatingKey': 'simpsons-s38',
                    'grandparentRatingKey': 'simpsons',
                    'addedAt': base + 900,
                    'librarySectionID': 2,
                  },
                  {
                    'ratingKey': 'murders-s1',
                    'type': 'season',
                    'parentRatingKey': 'murders',
                    'addedAt': base + 800,
                    'librarySectionID': 2,
                  },
                ],
              },
            });
          }
          if (req.url.path == '/library/sections/2/all') {
            // Plex's own episode.addedAt order. The two old shows got their last
            // episode somewhere between the day they arrived and the window's
            // oldest entry; only the server knows exactly when.
            return _json({
              'MediaContainer': {
                'totalSize': 4,
                'Metadata': [
                  {'ratingKey': 'simpsons', 'type': 'show', 'title': 'The Simpsons', 'addedAt': base + 100},
                  {'ratingKey': 'murders', 'type': 'show', 'title': 'Only Murders', 'addedAt': base + 200},
                  {'ratingKey': 'old1', 'type': 'show', 'title': 'Old One', 'addedAt': base + 20},
                  {'ratingKey': 'old2', 'type': 'show', 'title': 'Old Two', 'addedAt': base + 10},
                ],
              },
            });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(plex.close);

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
          String iso(int seconds) => DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true).toIso8601String();
          return _json({
            'Items': [
              {
                'Id': 'middle',
                'Type': 'Series',
                'Name': 'Middle Series',
                'DateCreated': iso(base + 5),
                'DateLastMediaAdded': iso(base + 500),
              },
            ],
            'TotalRecordCount': 1,
          });
        }),
      );
      addTearDown(jellyfin.close);

      CatalogLibrary library(String serverId, MediaBackend backend, String libraryId) => (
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
        libraries: [library('plex-1', MediaBackend.plex, '2'), library('srv-1', MediaBackend.jellyfin, 'lib-tv')],
        clientFor: (id) => id.value == 'plex-1' ? plex : jellyfin,
        pageSize: 50,
        groupsPerPage: 10,
      );
      for (var i = 0; i < 10 && !service.isComplete; i++) {
        await service.loadMore();
      }
      final merged = [for (final group in service.snapshot.groups) group.representativeSource.item];

      expect(merged.map((item) => item.id), ['simpsons', 'murders', 'old1', 'old2', 'middle']);
      // The window's edge places the old shows; it is never shown as their date.
      expect(merged.firstWhere((item) => item.id == 'old1').lastContentAddedAt, isNull);
    },
  );

  PlexClient plexWith(Future<http.Response> Function(http.Request req) handler, {DateTime Function()? now}) {
    final plex = PlexClient.forTesting(
      config: PlexConfig(
        baseUrl: 'https://plex.example.com',
        token: 'token',
        clientIdentifier: 'client-id',
        product: 'Pleya',
        version: 'test',
      ),
      serverId: ServerId('plex-1'),
      httpClient: MockClient(handler),
      now: now,
    );
    addTearDown(plex.close);
    return plex;
  }

  final section = _json({
    'MediaContainer': {
      'totalSize': 1,
      'Metadata': [
        {'ratingKey': 'simpsons', 'type': 'show', 'title': 'The Simpsons', 'addedAt': 100},
      ],
    },
  });
  http.Response window() => _json({
    'MediaContainer': {
      'Metadata': [
        {
          'ratingKey': 'simpsons-s38e1',
          'type': 'episode',
          'parentRatingKey': 'simpsons-s38',
          'grandparentRatingKey': 'simpsons',
          'addedAt': 900,
          'librarySectionID': 2,
        },
      ],
    },
  });

  test('Plex reads the recently-added list again once two minutes have passed', () async {
    var clock = DateTime(2026, 12, 8, 12);
    var recentlyAddedCalls = 0;
    final plex = plexWith((req) async {
      if (req.url.path == '/library/recentlyAdded') {
        recentlyAddedCalls++;
        return window();
      }
      return http.Response(section.body, 200, headers: section.headers);
    }, now: () => clock);

    await plex.fetchLibraryPagedContent('2', query: _latestEpisode, libraryKind: MediaKind.show);
    clock = clock.add(const Duration(seconds: 119));
    await plex.fetchLibraryPagedContent('2', query: _latestEpisode, libraryKind: MediaKind.show);
    expect(recentlyAddedCalls, 1, reason: 'within two minutes the dates are shared');

    clock = clock.add(const Duration(seconds: 2));
    final page = await plex.fetchLibraryPagedContent('2', query: _latestEpisode, libraryKind: MediaKind.show);
    expect(recentlyAddedCalls, 2, reason: 'past two minutes a new episode must be able to move a series up');
    expect(page.items.single.lastContentAddedAt, 900);
  });

  test('Plex does not keep a failed recently-added read: the next page asks again', () async {
    var recentlyAddedCalls = 0;
    final plex = plexWith((req) async {
      if (req.url.path == '/library/recentlyAdded') {
        recentlyAddedCalls++;
        return recentlyAddedCalls == 1 ? http.Response('busy', 503) : window();
      }
      return http.Response(section.body, 200, headers: section.headers);
    });

    final first = await plex.fetchLibraryPagedContent('2', query: _latestEpisode, libraryKind: MediaKind.show);
    expect(first.items.single.lastContentAddedAt, isNull, reason: 'the page still loads, undated');

    final second = await plex.fetchLibraryPagedContent('2', query: _latestEpisode, libraryKind: MediaKind.show);
    expect(recentlyAddedCalls, 2);
    expect(second.items.single.lastContentAddedAt, 900);
  });

  test('Plex leaves other sorts alone: no recently-added request', () async {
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
              'Name': 'American Hostage',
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
