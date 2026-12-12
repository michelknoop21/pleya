/// The merge against the two ways a server can place titles without a value,
/// across page boundaries, per sort field and per pair of backends. Where a
/// server puts its nulls is in no API document, so both are tested.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/external_rating.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/library_query.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/services/unified_catalog/catalog_service.dart';
import 'package:pleya/services/unified_catalog/source_cursor.dart';
import 'package:pleya/services/unified_catalog/unified_catalog_filters.dart';
import 'package:pleya/services/unified_catalog/unified_catalog_query.dart';
import 'package:pleya/utils/external_ids.dart';
import 'package:pleya/utils/media_server_http_client.dart';

class _Server implements MediaServerClient {
  _Server(this.items);

  final List<MediaItem> items;
  final List<LibraryQuery> queries = [];
  int calls = 0;

  @override
  Future<LibraryPage<MediaItem>> fetchLibraryPagedContent(
    String libraryId, {
    required LibraryQuery query,
    MediaKind? libraryKind,
    AbortController? abort,
  }) async {
    calls++;
    queries.add(query);
    final end = (query.offset + query.limit).clamp(0, items.length);
    final slice = query.offset >= items.length ? const <MediaItem>[] : items.sublist(query.offset, end);
    return LibraryPage<MediaItem>(items: slice, totalCount: items.length, offset: query.offset);
  }

  @override
  Future<ExternalIds> fetchExternalIds(String itemId) async => const ExternalIds();

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

CatalogLibrary _library(String serverId, MediaBackend backend) =>
    (serverId: ServerId(serverId), serverName: serverId, libraryId: 'lib', backend: backend, libraryTitle: 'lib');

MediaItem _plex(String title, double? rating, {String server = 'p'}) =>
    PlexMediaItem(id: title, kind: MediaKind.movie, title: title, rating: rating, serverId: server);

MediaItem _jellyfin(String title, double? critic, {String server = 'j'}) => JellyfinMediaItem(
  id: title,
  kind: MediaKind.movie,
  title: title,
  serverId: server,
  externalRatings: [
    if (critic != null) ExternalRating(source: ExternalRatingSource.rottenTomatoesCritic, value: critic),
  ],
);

Future<List<String?>> _merge(
  Map<CatalogLibrary, List<MediaItem>> sources,
  UnifiedCatalogQuery query, {
  int pageSize = 2,
  int groupsPerPage = 3,
}) async {
  final servers = {for (final e in sources.entries) e.key.serverId: _Server(e.value)};
  final service = UnifiedCatalogService(
    query: query,
    libraries: sources.keys.toList(),
    clientFor: (id) => servers[id],
    pageSize: pageSize,
    groupsPerPage: groupsPerPage,
  );
  for (var i = 0; i < 40 && !service.isComplete; i++) {
    await service.loadMore();
  }
  return [for (final group in service.snapshot.groups) group.representativeSource.item.title];
}

const _criticDown = UnifiedCatalogQuery(
  kind: MediaKind.movie,
  sortField: UnifiedCatalogSortField.criticRating,
  sortDirection: LibrarySortDirection.descending,
);
const _criticUp = UnifiedCatalogQuery(
  kind: MediaKind.movie,
  sortField: UnifiedCatalogSortField.criticRating,
  sortDirection: LibrarySortDirection.ascending,
);

void main() {
  group('one library', () {
    test('a server that sends its nulls first still ends on them', () async {
      final titles = await _merge({
        _library('p', MediaBackend.plex): [
          _plex('NoneA', null),
          _plex('NoneB', null),
          _plex('NoneC', null),
          _plex('Low', 2),
          _plex('High', 9),
        ],
      }, _criticUp);
      expect(titles, ['Low', 'High', 'NoneA', 'NoneB', 'NoneC']);
    });

    test('a server that sends its nulls last is not read to its end for a first page', () async {
      final items = [_plex('Top', 9), for (var i = 0; i < 40; i++) _plex('None$i', null)];
      final server = _Server(items);
      final service = UnifiedCatalogService(
        query: _criticDown,
        libraries: [_library('p', MediaBackend.plex)],
        clientFor: (_) => server,
        pageSize: 10,
        groupsPerPage: 5,
      );
      await service.loadMore();
      expect(service.snapshot.groups.first.representativeSource.item.title, 'Top');
      expect(server.calls, 1);
    });

    test('a library without a single value still shows, past the bound', () async {
      final cursor = UnifiedSourceCursor(_library('p', MediaBackend.plex));
      cursor.accept([_plex('A', null), _plex('B', null)], hasSortValue: (_) => false, maxHeldBack: 2);
      expect(cursor.buffer, hasLength(2));
      expect(cursor.heldBack, isEmpty);
    });

    test('a library that is nothing but titles without a value completes', () async {
      final titles = await _merge({
        _library('p', MediaBackend.plex): [_plex('B', null), _plex('A', null), _plex('C', null)],
      }, _criticDown);
      expect(titles, ['B', 'A', 'C']);
    });
  });

  group('the first card is not paid for with a whole library', () {
    test('5000 leading titles without a value cost the normal budget, not sixty requests', () async {
      final items = [for (var i = 0; i < 5000; i++) _plex('None$i', null), _plex('Low', 2), _plex('High', 9)];
      final server = _Server(items);
      final service = UnifiedCatalogService(
        query: _criticUp,
        libraries: [_library('p', MediaBackend.plex)],
        clientFor: (_) => server,
        pageSize: 50,
        groupsPerPage: 20,
      );
      await service.loadMore();
      expect(service.snapshot.groups, isNotEmpty);
      expect(server.calls, lessThanOrEqualTo(service.maxRawItemsPerLoadMore ~/ service.pageSize));
    });

    test('a short run of them still ends up behind the values', () async {
      final titles = await _merge(
        {
          _library('p', MediaBackend.plex): [for (var i = 0; i < 80; i++) _plex('None$i', null), _plex('Low', 2)],
        },
        _criticUp,
        pageSize: 50,
        groupsPerPage: 100,
      );
      expect(titles.first, 'Low');
    });

    test('the bound counts per library, so a second one does not starve', () async {
      final titles = await _merge(
        {
          _library('p', MediaBackend.plex): [for (var i = 0; i < 700; i++) _plex('None$i', null)],
          _library('j', MediaBackend.jellyfin): [_jellyfin('J10', 10)],
        },
        _criticUp,
        pageSize: 50,
        groupsPerPage: 20,
      );
      expect(titles.first, 'J10');
    });
  });

  group('a key that does not know what the server sorted on', () {
    const recentSeries = UnifiedCatalogQuery(
      kind: MediaKind.show,
      sortField: UnifiedCatalogSortField.recentlyWatched,
      sortDirection: LibrarySortDirection.descending,
    );

    MediaItem jellyfinSeries(String title, {int? lastViewedAt, String server = 'j'}) =>
        JellyfinMediaItem(id: title, kind: MediaKind.show, title: title, lastViewedAt: lastViewedAt, serverId: server);

    test('Jellyfin series without LastPlayedDate stay in SeriesDatePlayed order', () async {
      final titles = await _merge({
        _library('j', MediaBackend.jellyfin): [
          jellyfinSeries('Zebra'),
          jellyfinSeries('Monk'),
          jellyfinSeries('Alias'),
        ],
      }, recentSeries);
      expect(titles, ['Zebra', 'Monk', 'Alias']);
    });

    test('the first page is the server\'s first page, from one request', () async {
      final server = _Server([for (var i = 0; i < 60; i++) jellyfinSeries('S${99 - i}')]);
      final service = UnifiedCatalogService(
        query: recentSeries,
        libraries: [_library('j', MediaBackend.jellyfin)],
        clientFor: (_) => server,
        pageSize: 50,
        groupsPerPage: 20,
      );
      await service.loadMore();
      expect(service.snapshot.groups.first.representativeSource.item.title, 'S99');
      expect(service.snapshot.groups, hasLength(20));
      expect(server.calls, 1);
    });

    test('one series that does carry a date moves nothing', () async {
      final titles = await _merge({
        _library('j', MediaBackend.jellyfin): [
          jellyfinSeries('Zebra'),
          jellyfinSeries('Monk'),
          jellyfinSeries('Marked', lastViewedAt: 5),
          jellyfinSeries('Alias'),
        ],
      }, recentSeries);
      expect(titles, ['Zebra', 'Monk', 'Marked', 'Alias']);
    });

    group('two sources cannot be ranked on a key one of them cannot read', () {
      UnifiedFilterCapabilities capabilities(List<MediaBackend> backends) =>
          unifiedFilterCapabilitiesFor(backends, kind: MediaKind.show);

      test('Recent bekeken goes for Jellyfin series beside Plex, and the page reads title', () async {
        final caps = capabilities([MediaBackend.plex, MediaBackend.jellyfin]);
        expect(caps.supportsSort(UnifiedCatalogSortField.recentlyWatched), isFalse);
        final query = buildUnifiedCatalogQuery(
          kind: MediaKind.show,
          preferences: const UnifiedCatalogPreferences(sort: UnifiedCatalogSort.recentlyWatched),
          capabilities: caps,
        );
        expect(query.sortField, UnifiedCatalogSortField.title);
        MediaItem plex(String title, int? at) =>
            PlexMediaItem(id: title, kind: MediaKind.show, title: title, lastViewedAt: at, serverId: 'p');
        final titles = await _merge({
          _library('p', MediaBackend.plex): [plex('Alias', 9), plex('Monk', 5)],
          _library('j', MediaBackend.jellyfin): [jellyfinSeries('Lost'), jellyfinSeries('Zebra')],
        }, query);
        expect(titles, ['Alias', 'Lost', 'Monk', 'Zebra']);
      });

      test('two Jellyfin libraries of series lose it too', () {
        final caps = capabilities([MediaBackend.jellyfin, MediaBackend.jellyfin]);
        expect(caps.supportsSort(UnifiedCatalogSortField.recentlyWatched), isFalse);
      });

      test('Pleya Server loses Duur on series beside another source', () {
        final caps = capabilities([MediaBackend.jellyfin, MediaBackend.pleyaServer]);
        expect(caps.supportsSort(UnifiedCatalogSortField.duration), isFalse);
      });

      test('one library keeps them, because there is nothing to rank against', () {
        expect(capabilities([MediaBackend.jellyfin]).supportsSort(UnifiedCatalogSortField.recentlyWatched), isTrue);
        expect(capabilities([MediaBackend.pleyaServer]).supportsSort(UnifiedCatalogSortField.duration), isTrue);
      });

      test('films carry the value, so they keep it in a merge', () {
        final caps = unifiedFilterCapabilitiesFor([
          MediaBackend.plex,
          MediaBackend.jellyfin,
          MediaBackend.pleyaServer,
        ], kind: MediaKind.movie);
        expect(caps.supportsSort(UnifiedCatalogSortField.recentlyWatched), isTrue);
      });

      test('title always stays, whichever sources take part', () {
        final caps = capabilities([MediaBackend.plex, MediaBackend.jellyfin, MediaBackend.pleyaServer]);
        expect(caps.supportsSort(UnifiedCatalogSortField.title), isTrue);
      });
    });

    test('Afgespeeld on Jellyfin series: the mapper reads 0 unless Played, so nothing moves', () async {
      MediaItem series(String title, int plays) =>
          JellyfinMediaItem(id: title, kind: MediaKind.show, title: title, viewCount: plays, serverId: 'j');
      final titles = await _merge(
        {
          _library('j', MediaBackend.jellyfin): [
            series('Zebra', 0),
            series('Monk', 0),
            series('Marked', 3),
            series('Alias', 0),
          ],
        },
        const UnifiedCatalogQuery(
          kind: MediaKind.show,
          sortField: UnifiedCatalogSortField.plays,
          sortDirection: LibrarySortDirection.descending,
        ),
      );
      expect(titles, ['Zebra', 'Monk', 'Marked', 'Alias']);
    });

    test('Afgespeeld stays for a single Jellyfin library and goes beside a second source', () {
      const field = UnifiedCatalogSortField.plays;
      bool offered(List<MediaBackend> backends, MediaKind kind) =>
          unifiedFilterCapabilitiesFor(backends, kind: kind).supportsSort(field);
      expect(offered([MediaBackend.jellyfin], MediaKind.show), isTrue);
      expect(offered([MediaBackend.plex, MediaBackend.jellyfin], MediaKind.show), isFalse);
      expect(offered([MediaBackend.plex, MediaBackend.jellyfin], MediaKind.movie), isTrue);
    });

    test('Pleya Server series run on episodes the show state does not carry', () async {
      MediaItem pleya(String title) =>
          MediaItem(id: title, backend: MediaBackend.pleyaServer, kind: MediaKind.show, title: title, serverId: 'x');
      final titles = await _merge({
        _library('x', MediaBackend.pleyaServer): [pleya('Zebra'), pleya('Monk'), pleya('Alias')],
      }, recentSeries);
      expect(titles, ['Zebra', 'Monk', 'Alias']);
    });

    test('Jellyfin films carry the date, so a leading gap is still held back', () async {
      MediaItem film(String title, int? at) =>
          JellyfinMediaItem(id: title, kind: MediaKind.movie, title: title, lastViewedAt: at, serverId: 'j');
      final titles = await _merge(
        {
          _library('j', MediaBackend.jellyfin): [film('None', null), film('Seen', 5)],
        },
        const UnifiedCatalogQuery(
          kind: MediaKind.movie,
          sortField: UnifiedCatalogSortField.recentlyWatched,
          sortDirection: LibrarySortDirection.descending,
        ),
      );
      expect(titles, ['Seen', 'None']);
    });

    test('a library with no value at all keeps the order it was sent in, whatever the field', () async {
      final titles = await _merge({
        _library('p', MediaBackend.plex): [_plex('Zebra', null), _plex('Monk', null), _plex('Alias', null)],
      }, _criticDown);
      expect(titles, ['Zebra', 'Monk', 'Alias']);
    });
  });

  group('two backends, one scale', () {
    test('Plex and Jellyfin interleave high to low across pages, nulls last', () async {
      final titles = await _merge({
        _library('p', MediaBackend.plex): [
          _plex('P96', 9.6),
          _plex('P80', 8.0),
          _plex('P40', 4.0),
          _plex('PNone', null),
        ],
        _library('j', MediaBackend.jellyfin): [
          _jellyfin('J91', 91),
          _jellyfin('J60', 60),
          _jellyfin('J10', 10),
          _jellyfin('JNone', null),
        ],
      }, _criticDown);
      expect(titles, ['P96', 'J91', 'P80', 'J60', 'P40', 'J10', 'JNone', 'PNone']);
    });

    test('one server sends nulls first, the other last: low to high, nulls last', () async {
      final titles = await _merge({
        _library('p', MediaBackend.plex): [
          _plex('PNoneA', null),
          _plex('PNoneB', null),
          _plex('PNoneC', null),
          _plex('P20', 2.0),
          _plex('P70', 7.0),
        ],
        _library('j', MediaBackend.jellyfin): [_jellyfin('J10', 10), _jellyfin('J50', 50), _jellyfin('JNone', null)],
      }, _criticUp);
      expect(titles, ['J10', 'P20', 'J50', 'P70', 'JNone', 'PNoneA', 'PNoneB', 'PNoneC']);
    });

    test('Jellyfin and Pleya Server merge on year without either dropping out', () async {
      MediaItem pleya(String title, int year) => MediaItem(
        id: title,
        backend: MediaBackend.pleyaServer,
        kind: MediaKind.movie,
        title: title,
        year: year,
        serverId: 'x',
      );
      MediaItem jelly(String title, int year) =>
          JellyfinMediaItem(id: title, kind: MediaKind.movie, title: title, year: year, serverId: 'j');
      final titles = await _merge(
        {
          _library('x', MediaBackend.pleyaServer): [pleya('X2024', 2024), pleya('X2001', 2001)],
          _library('j', MediaBackend.jellyfin): [jelly('J2020', 2020), jelly('J1999', 1999)],
        },
        const UnifiedCatalogQuery(
          kind: MediaKind.movie,
          sortField: UnifiedCatalogSortField.year,
          sortDirection: LibrarySortDirection.descending,
        ),
      );
      expect(titles, ['X2024', 'J2020', 'X2001', 'J1999']);
    });
  });

  group('Leeftijd, whose server order is not the comparator\'s', () {
    MediaItem rated(String title, String rating, String server, MediaBackend backend) => MediaItem(
      id: title,
      backend: backend,
      kind: MediaKind.movie,
      title: title,
      contentRating: rating,
      serverId: server,
    );

    // Plex sorts the string, so 6 and 9 stand behind 16. Jellyfin sorts the age.
    final plexLibrary = _library('p', MediaBackend.plex);
    final jellyfinLibrary = _library('j', MediaBackend.jellyfin);
    final lexical = [
      rated('p12', '12', 'p', MediaBackend.plex),
      rated('p16', '16', 'p', MediaBackend.plex),
      rated('p6', '6', 'p', MediaBackend.plex),
      rated('p9', '9', 'p', MediaBackend.plex),
    ];
    final numeric = [
      rated('j6', '6', 'j', MediaBackend.jellyfin),
      rated('j12', '12', 'j', MediaBackend.jellyfin),
      rated('j18', '18', 'j', MediaBackend.jellyfin),
    ];

    UnifiedCatalogQuery queryFor(List<CatalogLibrary> libraries) => buildUnifiedCatalogQuery(
      kind: MediaKind.movie,
      preferences: const UnifiedCatalogPreferences(sort: UnifiedCatalogSort.contentRatingYoungest),
      capabilities: unifiedFilterCapabilitiesFor(libraries.map((l) => l.backend), kind: MediaKind.movie),
    );

    test('two sources are not merged on it: the page reads title, never j6, j12, p12, p16, p6, p9, j18', () async {
      final titles = await _merge({
        plexLibrary: lexical,
        jellyfinLibrary: numeric,
      }, queryFor([plexLibrary, jellyfinLibrary]));
      expect(titles, ['j6', 'j12', 'j18', 'p12', 'p16', 'p6', 'p9']);
    });

    test('nor are two libraries of one backend, which do not promise an order either', () {
      expect(queryFor([plexLibrary, _library('q', MediaBackend.plex)]).sortField, UnifiedCatalogSortField.title);
    });

    test('one source needs no merge, so its own order stands', () async {
      final titles = await _merge({plexLibrary: lexical}, queryFor([plexLibrary]));
      expect(titles, ['p12', 'p16', 'p6', 'p9']);
    });

    test('the row goes as soon as a second library takes part, and only then', () {
      const field = UnifiedCatalogSortField.contentRating;
      expect(unifiedFilterCapabilitiesFor([MediaBackend.jellyfin]).supportsSort(field), isTrue);
      expect(unifiedFilterCapabilitiesFor([MediaBackend.plex, MediaBackend.jellyfin]).supportsSort(field), isFalse);
      expect(unifiedFilterCapabilitiesFor([MediaBackend.plex, MediaBackend.plex]).supportsSort(field), isFalse);
    });
  });

  group('page boundaries', () {
    test('a library that ran dry is refilled before the other runs ahead', () async {
      // Page size 2 with groups per page 3: without the refill, A's third item
      // lands behind B's whole buffer.
      final titles = await _merge(
        {
          _library('p', MediaBackend.plex): [_plex('A', 1), _plex('C', 1), _plex('E', 1), _plex('G', 1)],
          _library('q', MediaBackend.plex): [_plex('B', 1), _plex('D', 1), _plex('F', 1), _plex('H', 1)],
        },
        const UnifiedCatalogQuery(kind: MediaKind.movie),
        pageSize: 2,
        groupsPerPage: 8,
      );
      expect(titles, ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H']);
    });

    test('sorted on title the pages of 500 titles from two libraries stay in order', () async {
      String name(int i) => 'T${i.toString().padLeft(3, '0')}';
      final titles = await _merge(
        {
          _library('p', MediaBackend.plex): [for (var i = 0; i < 500; i += 2) _plex(name(i), null)],
          _library('q', MediaBackend.plex): [for (var i = 1; i < 500; i += 2) _plex(name(i), null)],
        },
        const UnifiedCatalogQuery(kind: MediaKind.movie),
        pageSize: 50,
        groupsPerPage: 20,
      );
      expect(titles, [for (var i = 0; i < 500; i++) name(i)]);
    });
  });

  group('Nieuwste aflevering', () {
    const latestEpisode = UnifiedCatalogQuery(
      kind: MediaKind.show,
      sortField: UnifiedCatalogSortField.lastContentAdded,
      sortDirection: LibrarySortDirection.descending,
    );
    const oldestEpisodeFirst = UnifiedCatalogQuery(
      kind: MediaKind.show,
      sortField: UnifiedCatalogSortField.lastContentAdded,
      sortDirection: LibrarySortDirection.ascending,
    );
    MediaItem plexShow(String title, {int? last, required int added}) => PlexMediaItem(
      id: title,
      kind: MediaKind.show,
      title: title,
      serverId: 'p',
      addedAt: added,
      lastContentAddedAt: last,
    );
    MediaItem jellyfinShow(String title, {int? last, required int added}) => JellyfinMediaItem(
      id: title,
      kind: MediaKind.show,
      title: title,
      serverId: 'j',
      addedAt: added,
      lastContentAddedAt: last,
    );

    Future<List<MediaItem>> merge(Map<CatalogLibrary, List<MediaItem>> sources, UnifiedCatalogQuery query) async {
      final servers = {for (final e in sources.entries) e.key.serverId: _Server(e.value)};
      final service = UnifiedCatalogService(
        query: query,
        libraries: sources.keys.toList(),
        clientFor: (id) => servers[id],
        pageSize: 2,
        groupsPerPage: 3,
      );
      for (var i = 0; i < 40 && !service.isComplete; i++) {
        await service.loadMore();
      }
      return [for (final group in service.snapshot.groups) group.representativeSource.item];
    }

    test('a title without a date stays where its own server put it, across pages', () async {
      // Plex sends its own episode.addedAt order. C and D carry no date (the
      // episode read failed or ran out of time): the date the show first
      // arrived says nothing about its last episode, so they keep B's place
      // instead of pulling the rest of the library down.
      final merged = await merge({
        _library('p', MediaBackend.plex): [
          plexShow('A', last: 900, added: 10),
          plexShow('B', last: 800, added: 20),
          plexShow('C', added: 100),
          plexShow('D', added: 600),
        ],
        _library('j', MediaBackend.jellyfin): [
          jellyfinShow('J1', last: 750, added: 30),
          // Jellyfin without DateLastMediaAdded: same fallback, same rule.
          jellyfinShow('J2', added: 700),
          jellyfinShow('J3', last: 400, added: 40),
        ],
      }, latestEpisode);

      expect(merged.map((item) => item.title), ['A', 'B', 'C', 'D', 'J1', 'J2', 'J3']);
      // What the card shows stays what the server said: the merge keeps its
      // own key for the order.
      expect(merged.map((item) => item.lastContentAddedAt), [900, 800, null, null, 750, null, 400]);
      expect(merged.map(lastContentMergeKey), [900, 800, 800, 800, 750, 750, 400]);
    });

    test('a date that does come in still never climbs above the one before it', () async {
      final merged = await merge({
        _library('p', MediaBackend.plex): [
          plexShow('A', last: 900, added: 10),
          plexShow('B', last: 500, added: 20),
          plexShow('C', last: 700, added: 30),
        ],
      }, latestEpisode);

      expect(merged.map(lastContentMergeKey), [900, 500, 500]);
    });

    test('a library that opens without any date waits below the dated series of another server', () async {
      // X arrived long before J and no episode of it could be read: nothing
      // says it is newer than J, so it does not jump above it.
      final merged = await merge({
        _library('p', MediaBackend.plex): [
          plexShow('X', added: 10),
          plexShow('A', last: 900, added: 20),
          plexShow('B', last: 300, added: 30),
        ],
        _library('j', MediaBackend.jellyfin): [jellyfinShow('J', last: 500, added: 40)],
      }, latestEpisode);

      expect(merged.map((item) => item.title), ['J', 'X', 'A', 'B']);
      expect(merged.map(lastContentMergeKey), [500, 0, 900, 300]);
    });

    test('a collection in the row does not hold the shows after it behind another server', () async {
      final merged = await merge({
        _library('p', MediaBackend.plex): [
          plexShow('A', last: 900, added: 10),
          PlexMediaItem(id: 'box', kind: MediaKind.collection, title: 'Box', serverId: 'p', addedAt: 100),
          plexShow('B', last: 800, added: 20),
        ],
        _library('j', MediaBackend.jellyfin): [jellyfinShow('J', last: 700, added: 30)],
      }, latestEpisode);

      expect(merged.map((item) => item.title), ['A', 'Box', 'B', 'J']);
      expect(merged.map(lastContentMergeKey), [900, 900, 800, 700]);
    });

    test('a collection at the head of a page takes the key of the first dated show after it', () async {
      final merged = await merge({
        _library('p', MediaBackend.plex): [
          PlexMediaItem(id: 'box', kind: MediaKind.collection, title: 'Box', serverId: 'p', addedAt: 100),
          plexShow('A', last: 900, added: 10),
          plexShow('B', last: 800, added: 20),
        ],
        _library('j', MediaBackend.jellyfin): [jellyfinShow('J', last: 700, added: 30)],
      }, latestEpisode);

      expect(merged.map((item) => item.title), ['Box', 'A', 'B', 'J']);
      expect(merged.map(lastContentMergeKey), [900, 900, 800, 700]);
    });

    test('a refresh asks the libraries again under a new catalog run', () async {
      final server = _Server([plexShow('A', last: 900, added: 10)]);
      final service = UnifiedCatalogService(
        query: latestEpisode,
        libraries: [_library('p', MediaBackend.plex)],
        clientFor: (_) => server,
        pageSize: 2,
        groupsPerPage: 3,
      );
      await service.loadMore();
      service.refresh();
      await service.loadMore();

      final runs = server.queries.map((query) => query.catalogRun).toList();
      expect(runs, hasLength(2));
      expect(runs, everyElement(isNotNull));
      expect(runs.first, isNot(runs.last), reason: 'a timed-out first page of the old run is not carried on');
    });

    test('oldest first the dates never drop below the ones before them', () async {
      final merged = await merge({
        _library('p', MediaBackend.plex): [
          plexShow('D', added: 600),
          plexShow('C', added: 100),
          plexShow('B', last: 800, added: 20),
          plexShow('A', last: 900, added: 10),
        ],
      }, oldestEpisodeFirst);

      expect(merged.map((item) => item.title), ['D', 'C', 'B', 'A']);
      expect(merged.map((item) => item.lastContentAddedAt), [null, null, 800, 900]);
      expect(merged.map(lastContentMergeKey), [253402300799, 253402300799, 800, 900]);
    });
  });
}
