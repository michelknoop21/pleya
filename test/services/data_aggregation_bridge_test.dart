import 'dart:async';
import 'dart:convert';
import 'dart:math' show max;

import 'package:fake_async/fake_async.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_library.dart';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/models/plex/plex_config.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/jellyfin_client.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/pleya_server_client.dart';
import 'package:pleya/services/plex_client.dart';
import 'package:pleya/utils/global_key_utils.dart';

import '../pleya_server/pleya_fake_server.dart';

JellyfinConnection _conn() => _connFor(serverId: 'srv-1', baseUrl: 'https://jf.example.com');

JellyfinConnection _connFor({required String serverId, required String baseUrl}) => JellyfinConnection(
  id: '$serverId/user-1',
  baseUrl: baseUrl,
  serverName: 'Home',
  serverMachineId: serverId,
  userId: 'user-1',
  userName: 'edde',
  accessToken: 'tok-abc',
  deviceId: 'dev-xyz',
  createdAt: DateTime.fromMillisecondsSinceEpoch(0),
);

http.Response _json(Object body) => http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});

/// What is in each library of the fake server, newest first.
final _shelves = {
  'main': List.filled(9, 'Movie'),
  'kids': List.filled(9, 'Movie'),
  'tv': List.filled(9, 'Series'),
  'extra': List.filled(9, 'Movie'),
  'kids-tv': List.filled(9, 'Series'),
  'mixed': ['Movie', 'Series', 'Movie', 'Series'],
  'docs': List.filled(9, 'Series'),
};

String? _orNull(String value) => value.isEmpty ? null : value;

/// Asked for one library, answers with a title of another as well.
class _Misplacing implements LibraryScopedClient {
  @override
  ServerId get serverId => ServerId('srv-1');

  @override
  void close() {}

  @override
  Future<List<MediaLibrary>> fetchLibraries() async => [
    for (final id in ['main', 'kids'])
      MediaLibrary(id: id, backend: MediaBackend.jellyfin, title: id, kind: MediaKind.movie, serverId: 'srv-1'),
  ];

  @override
  Future<List<MediaItem>> fetchNewestInLibrary(String libraryId, {required MediaKind kind, required int limit}) async =>
      [
        for (final id in ['main', 'kids', 'folder'])
          MediaItem(
            id: 'of-$id',
            backend: MediaBackend.jellyfin,
            kind: kind,
            serverId: 'srv-1',
            libraryId: id,
            originallyAvailableAt: '2026-12-01',
          ),
      ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Smoke tests for the surviving cross-server aggregation surface on
/// [DataAggregationService]. Single-server passthroughs were removed in
/// favour of `context.tryGetMediaClientForServer(...).<method>()`; what's
/// left here is the multi-client fan-out, which is testable without a
/// real backend by simply asserting the empty-state behaviour.
void main() {
  late AppDatabase db;
  late MultiServerManager manager;
  late DataAggregationService service;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    PlexApiCache.initialize(db);
    manager = MultiServerManager();
    service = DataAggregationService(manager);
  });

  tearDown(() async {
    manager.dispose();
    await db.close();
  });

  group('DataAggregationService cross-server aggregation', () {
    test('getMediaLibrariesFromAllServers returns empty when no clients connected', () async {
      final result = await service.getMediaLibrariesFromAllServers();
      expect(result.libraries, isEmpty);
      expect(result.succeededServerIds, isEmpty);
    });

    test('searchAcrossServers and getOnDeckFromAllServers return empty when no clients', () async {
      expect((await service.searchAcrossServers('hello')).items, isEmpty);
      final onDeck = await service.getOnDeckFromAllServers();
      expect(onDeck.items, isEmpty);
      expect(onDeck.succeededServerIds, isEmpty);
    });

    test('searchAcrossServers overfetches and ranks before trimming across backends', () async {
      final plexRequests = <Uri>[];
      final jellyfinRequests = <Uri>[];

      final plexClient = PlexClient.forTesting(
        config: PlexConfig(
          baseUrl: 'https://plex.example.com',
          token: 'token',
          clientIdentifier: 'client-id',
          product: 'Plezy',
          version: 'test',
        ),
        serverId: ServerId('plex-1'),
        serverName: 'Plex',
        httpClient: MockClient((req) async {
          plexRequests.add(req.url);
          if (req.url.path == '/library/search') {
            return _json({
              'MediaContainer': {
                'SearchResult': [
                  {
                    'score': 100,
                    'Metadata': {'ratingKey': 'plex-movie', 'type': 'movie', 'title': 'The Boys in the Boat'},
                  },
                ],
              },
            });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(plexClient.close);
      manager.debugRegisterClientForTesting(plexClient);

      final jellyfinClient = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          jellyfinRequests.add(req.url);
          if (req.url.path == '/Items') {
            return _json({
              'Items': [
                {'Id': 'jf-show', 'Type': 'Series', 'Name': 'The Boys'},
              ],
            });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(jellyfinClient.close);
      manager.debugRegisterJellyfinClientForTesting(jellyfinClient);

      final results = await service.searchAcrossServers('The Boys', limit: 1);

      expect(results.items.map((item) => item.id), ['jf-show']);
      expect(results.succeededServerIds, {'plex-1', 'srv-1'});
      // SRCH-2: every client now also fans out a person search alongside its
      // item search, so `/library/search`/`/Items` is no longer the only
      // request either backend makes.
      final plexItemRequest = plexRequests.singleWhere((u) => u.path == '/library/search');
      expect(plexItemRequest.queryParameters['limit'], '100');
      expect(plexItemRequest.queryParameters['searchTypes'], 'movies,tv');
      final jellyfinItemRequest = jellyfinRequests.singleWhere((u) => u.path == '/Items');
      expect(jellyfinItemRequest.queryParameters['Limit'], '100');
    });

    test('searchAcrossServers fans out searchPeople (SRCH-2) across every PersonSearchClient', () async {
      final plexClient = PlexClient.forTesting(
        config: PlexConfig(
          baseUrl: 'https://plex.example.com',
          token: 'token',
          clientIdentifier: 'client-id',
          product: 'Plezy',
          version: 'test',
        ),
        serverId: ServerId('plex-1'),
        serverName: 'Plex',
        httpClient: MockClient((req) async {
          if (req.url.path == '/library/search') {
            return _json({'MediaContainer': {}});
          }
          if (req.url.path == '/hubs/search') {
            return _json({
              'MediaContainer': {
                'Hub': [
                  {
                    'type': 'actor',
                    'Directory': [
                      {'id': 'plex-person', 'tag': 'Plex Actor'},
                    ],
                  },
                ],
              },
            });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(plexClient.close);
      manager.debugRegisterClientForTesting(plexClient);

      final jellyfinClient = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          if (req.url.path == '/Items') return _json({'Items': []});
          if (req.url.path == '/Persons') {
            return _json({
              'Items': [
                {'Id': 'jf-person', 'Name': 'Jellyfin Actor'},
              ],
            });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(jellyfinClient.close);
      manager.debugRegisterJellyfinClientForTesting(jellyfinClient);

      final results = await service.searchAcrossServers('denzel');

      expect(results.people.map((p) => p.id), containsAll(['plex-person', 'jf-person']));
      expect(results.people, everyElement(predicate<MediaItem>((p) => p.kind == MediaKind.unknown)));
    });

    // B8 / hoofdstuk 22: a hidden library is a hard visibility boundary, and
    // search is a fan-out like every other. Servers were already excluded by
    // _clientsFor; libraries were excluded by nobody, so a title in a hidden
    // library reached the results and — on TV — became a source under a
    // unified group. These cases pin the boundary at the aggregation layer,
    // which is where the sibling fan-outs already apply it.
    group('searchAcrossServers applies hidden-library visibility', () {
      _StubSearchClient clientWith(List<MediaItem> items, {String id = 'srv-a'}) =>
          _StubSearchClient(id: id, items: items);

      test('A: a result that only exists in a hidden library is not returned', () async {
        manager.debugRegisterClientForTesting(
          clientWith([_stubItem('hidden-1', 'Dune', serverId: 'srv-a', libraryId: 'lib-hidden')]),
        );

        final result = await service.searchAcrossServers('Dune', hiddenLibraryKeys: {'srv-a:lib-hidden'});

        expect(result.items, isEmpty);
        // The server still answered — this is "nothing visible", not "nothing
        // reachable", and the screen must not render a connection failure.
        expect(result.succeededServerIds, {'srv-a'});
      });

      test('B: the same title in a visible and a hidden library keeps only the visible source', () async {
        manager.debugRegisterClientForTesting(
          clientWith([
            _stubItem('visible-1', 'Dune', serverId: 'srv-a', libraryId: 'lib-visible'),
            _stubItem('hidden-1', 'Dune', serverId: 'srv-a', libraryId: 'lib-hidden'),
          ]),
        );

        final result = await service.searchAcrossServers('Dune', hiddenLibraryKeys: {'srv-a:lib-hidden'});

        expect(result.items.map((i) => i.id), ['visible-1']);
      });

      test('C: every membership hidden makes the result disappear entirely', () async {
        manager.debugRegisterClientForTesting(
          clientWith([
            _stubItem('hidden-1', 'Dune', serverId: 'srv-a', libraryId: 'lib-hidden'),
            _stubItem('hidden-2', 'Dune', serverId: 'srv-a', libraryId: 'lib-also-hidden'),
          ]),
        );

        final result = await service.searchAcrossServers(
          'Dune',
          hiddenLibraryKeys: {'srv-a:lib-hidden', 'srv-a:lib-also-hidden'},
        );

        expect(result.items, isEmpty);
      });

      test('D: a hidden source never reaches the caller, so it can never be activated', () async {
        manager.debugRegisterClientForTesting(
          clientWith([
            _stubItem('visible-1', 'Dune', serverId: 'srv-a', libraryId: 'lib-visible'),
            _stubItem('hidden-1', 'Dune', serverId: 'srv-a', libraryId: 'lib-hidden'),
          ]),
        );

        final result = await service.searchAcrossServers('Dune', hiddenLibraryKeys: {'srv-a:lib-hidden'});

        // Activation resolves against exactly what aggregation returns, so
        // absence here is the whole guarantee.
        expect(result.items.any((i) => i.libraryId == 'lib-hidden'), isFalse);
      });

      test('E: hiding a library and searching again drops the now-stale source', () async {
        manager.debugRegisterClientForTesting(
          clientWith([
            _stubItem('visible-1', 'Dune', serverId: 'srv-a', libraryId: 'lib-visible'),
            _stubItem('hidden-1', 'Dune', serverId: 'srv-a', libraryId: 'lib-hidden'),
          ]),
        );

        final before = await service.searchAcrossServers('Dune', hiddenLibraryKeys: const {});
        expect(before.items.map((i) => i.id), containsAll(['visible-1', 'hidden-1']));

        final after = await service.searchAcrossServers('Dune', hiddenLibraryKeys: {'srv-a:lib-hidden'});
        expect(after.items.map((i) => i.id), ['visible-1']);
      });

      test('F: unhiding the library brings its source back', () async {
        manager.debugRegisterClientForTesting(
          clientWith([_stubItem('hidden-1', 'Dune', serverId: 'srv-a', libraryId: 'lib-hidden')]),
        );

        expect((await service.searchAcrossServers('Dune', hiddenLibraryKeys: {'srv-a:lib-hidden'})).items, isEmpty);
        expect((await service.searchAcrossServers('Dune', hiddenLibraryKeys: const {})).items.map((i) => i.id), [
          'hidden-1',
        ]);
      });

      test('the key is scoped per server: the same library id elsewhere stays visible', () async {
        manager.debugRegisterClientForTesting(
          clientWith([_stubItem('a-1', 'Dune', serverId: 'srv-a', libraryId: 'lib-1')], id: 'srv-a'),
        );
        manager.debugRegisterClientForTesting(
          clientWith([_stubItem('b-1', 'Dune', serverId: 'srv-b', libraryId: 'lib-1')], id: 'srv-b'),
        );

        final result = await service.searchAcrossServers('Dune', hiddenLibraryKeys: {'srv-a:lib-1'});

        expect(result.items.map((i) => i.id), ['b-1']);
      });

      test('H: callers that pass nothing are unaffected — non-TV keeps its results', () async {
        manager.debugRegisterClientForTesting(
          clientWith([
            _stubItem('visible-1', 'Dune', serverId: 'srv-a', libraryId: 'lib-visible'),
            _stubItem('hidden-1', 'Dune', serverId: 'srv-a', libraryId: 'lib-hidden'),
          ]),
        );

        final result = await service.searchAcrossServers('Dune');

        expect(result.items.map((i) => i.id), containsAll(['visible-1', 'hidden-1']));
      });

      test('an item with no library is kept — nothing hidden can name it', () async {
        // Plex /library/search returns Discover hits (includeExternalMedia)
        // with no librarySectionID. Those are in no library at all, so the
        // fail-open branch is correct rather than a hole. Same semantics as
        // the on-deck, latest-movies and hubs fan-outs.
        manager.debugRegisterClientForTesting(clientWith([_stubItem('no-library', 'Dune', serverId: 'srv-a')]));

        final result = await service.searchAcrossServers('Dune', hiddenLibraryKeys: {'srv-a:lib-hidden'});

        expect(result.items.map((i) => i.id), ['no-library']);
      });
    });

    test('a hanging server does not hold back the healthy ones', () {
      // FakeAsync so the per-server timeout elapses without a real 8s wait.
      fakeAsync((async) {
        final healthy = _StubSearchClient(id: 'healthy', items: [_stubItem('healthy-1', 'Healthy Result')]);
        // Never completes — the "marked online but silently dead" server.
        final hanging = _StubSearchClient(id: 'hanging', items: const [], hang: true);
        manager.debugRegisterClientForTesting(healthy);
        manager.debugRegisterClientForTesting(hanging);

        SearchAggregationResult? result;
        service.searchAcrossServers('anything').then((r) => result = r);

        // Before the budget expires the fan-out is still waiting on the hang.
        async.elapse(const Duration(seconds: 7));
        async.flushMicrotasks();
        expect(result, isNull);

        // Once it does, the healthy server's results come through and the
        // hanging server is reported as *not* succeeded.
        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        expect(result, isNotNull);
        expect(result!.items.map((i) => i.id), ['healthy-1']);
        expect(result!.succeededServerIds, {'healthy'});
      });
    });

    test('getOnDeckFromAllServers forwards preview limit to clients', () async {
      final captured = <Uri>[];

      final client = PlexClient.forTesting(
        config: PlexConfig(
          baseUrl: 'https://plex.example.com',
          token: 'token',
          clientIdentifier: 'client-id',
          product: 'Plezy',
          version: 'test',
        ),
        serverId: ServerId('plex-1'),
        serverName: 'Plex',
        httpClient: MockClient((req) async {
          captured.add(req.url);
          if (req.url.path == '/hubs') {
            return _json({
              'MediaContainer': {
                'Hub': [
                  {
                    'key': '/hubs/home/continueWatching',
                    'title': 'Continue Watching',
                    'type': 'mixed',
                    'hubIdentifier': 'home.continue',
                    'size': 1,
                    'Metadata': [
                      {'ratingKey': 'movie-1', 'type': 'movie', 'title': 'Movie 1'},
                    ],
                  },
                ],
              },
            });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(client.close);
      manager.debugRegisterClientForTesting(client);

      final result = await service.getOnDeckFromAllServers(limit: 21);

      expect(result.items.map((item) => item.id), ['movie-1']);
      expect(result.succeededServerIds, {'plex-1'});
      expect(captured.single.path, '/hubs');
      expect(captured.single.queryParameters['count'], '21');
    });

    test('getOnDeckFromAllServers filters hidden Plex continue-watching libraries', () async {
      final client = PlexClient.forTesting(
        config: PlexConfig(
          baseUrl: 'https://plex.example.com',
          token: 'token',
          clientIdentifier: 'client-id',
          product: 'Plezy',
          version: 'test',
        ),
        serverId: ServerId('plex-1'),
        serverName: 'Plex',
        httpClient: MockClient((req) async {
          if (req.url.path == '/hubs') {
            return _json({
              'MediaContainer': {
                'Hub': [
                  {
                    'key': '/hubs/home/continueWatching',
                    'title': 'Continue Watching',
                    'type': 'mixed',
                    'hubIdentifier': 'home.continue',
                    'size': 2,
                    'Metadata': [
                      {
                        'ratingKey': 'movie-visible',
                        'type': 'movie',
                        'title': 'Visible Movie',
                        'lastViewedAt': 100,
                        'librarySectionID': 1,
                      },
                      {
                        'ratingKey': 'movie-hidden',
                        'type': 'movie',
                        'title': 'Hidden Movie',
                        'lastViewedAt': 200,
                        'librarySectionID': 2,
                      },
                    ],
                  },
                ],
              },
            });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(client.close);
      manager.debugRegisterClientForTesting(client);

      final result = await service.getOnDeckFromAllServers(limit: 10, hiddenLibraryKeys: {'plex-1:2'});

      expect(result.items.map((item) => item.id), ['movie-visible']);
      expect(result.succeededServerIds, {'plex-1'});
    });

    // Hoofdstuk 11.8, upstream half. `_deduplicateContinueWatching` runs
    // *before* any Home projection sees the row, so a fold here is invisible
    // downstream — these two tests pin both directions at the aggregation
    // boundary itself.
    //
    // Here: one show sitting in two Plex library sections, so the same next-up
    // episode is listed twice. Neither row's own guid is usable (Plex's
    // `agents.none://` marker), so the *only* evidence is the show's tvdb
    // narrowed by the episode ordinal — edge case D4 — and the duplicate has
    // to collapse on it.
    test('getOnDeckFromAllServers hides the same episode listed twice under one stable show id', () async {
      final client = PlexClient.forTesting(
        config: PlexConfig(
          baseUrl: 'https://plex.example.com',
          token: 'token',
          clientIdentifier: 'client-id',
          product: 'Plezy',
          version: 'test',
        ),
        serverId: ServerId('plex-1'),
        serverName: 'Plex',
        httpClient: MockClient((req) async {
          if (req.url.path == '/hubs') {
            return _json({
              'MediaContainer': {
                'Hub': [
                  {
                    'key': '/hubs/home/continueWatching',
                    'title': 'Continue Watching',
                    'type': 'mixed',
                    'hubIdentifier': 'home.continue',
                    'size': 2,
                    'Metadata': [
                      {
                        'ratingKey': 'old-episode',
                        'type': 'episode',
                        'title': 'The Fourth Crossing',
                        'grandparentRatingKey': 'old-show',
                        'grandparentTitle': 'Shared Show',
                        'guid': 'com.plexapp.agents.none://old-episode',
                        'parentIndex': 2,
                        'index': 4,
                        'lastViewedAt': 100,
                        'librarySectionID': 1,
                      },
                      {
                        'ratingKey': 'new-episode',
                        'type': 'episode',
                        'title': 'The Fourth Crossing',
                        'grandparentRatingKey': 'new-show',
                        'grandparentTitle': 'Shared Show',
                        'guid': 'com.plexapp.agents.none://new-episode',
                        'parentIndex': 2,
                        'index': 4,
                        'lastViewedAt': 200,
                        'librarySectionID': 2,
                      },
                    ],
                  },
                ],
              },
            });
          }
          if (req.url.path == '/library/metadata/old-show' || req.url.path == '/library/metadata/new-show') {
            return _json({
              'MediaContainer': {
                'Metadata': [
                  {
                    'ratingKey': req.url.pathSegments.last,
                    'type': 'show',
                    'title': 'Shared Show',
                    'Guid': [
                      {'id': 'tvdb://12345'},
                    ],
                  },
                ],
              },
            });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(client.close);
      manager.debugRegisterClientForTesting(client);

      final result = await service.getOnDeckFromAllServers(limit: 10);

      expect(result.items.map((item) => item.id), ['new-episode']);
      expect(result.succeededServerIds, {'plex-1'});
    });

    // DEC-195: same show, same show tvdb, two episode numbers. One Continue
    // Watching row per series: the most recently watched episode stays and the
    // other is dropped, never folded into it as a second source.
    test('getOnDeckFromAllServers keeps only the newest of two episodes of one proven show', () async {
      final client = PlexClient.forTesting(
        config: PlexConfig(
          baseUrl: 'https://plex.example.com',
          token: 'token',
          clientIdentifier: 'client-id',
          product: 'Plezy',
          version: 'test',
        ),
        serverId: ServerId('plex-1'),
        serverName: 'Plex',
        httpClient: MockClient((req) async {
          if (req.url.path == '/hubs') {
            return _json({
              'MediaContainer': {
                'Hub': [
                  {
                    'key': '/hubs/home/continueWatching',
                    'title': 'Continue Watching',
                    'type': 'mixed',
                    'hubIdentifier': 'home.continue',
                    'size': 2,
                    'Metadata': [
                      {
                        'ratingKey': 'episode-s2e4',
                        'type': 'episode',
                        'title': 'The Fourth Crossing',
                        'grandparentRatingKey': 'old-show',
                        'grandparentTitle': 'Shared Show',
                        'guid': 'com.plexapp.agents.none://episode-s2e4',
                        'parentIndex': 2,
                        'index': 4,
                        'lastViewedAt': 100,
                        'librarySectionID': 1,
                      },
                      {
                        'ratingKey': 'episode-s2e5',
                        'type': 'episode',
                        'title': 'Slack Water',
                        'grandparentRatingKey': 'new-show',
                        'grandparentTitle': 'Shared Show',
                        'guid': 'com.plexapp.agents.none://episode-s2e5',
                        'parentIndex': 2,
                        'index': 5,
                        'lastViewedAt': 200,
                        'librarySectionID': 2,
                      },
                    ],
                  },
                ],
              },
            });
          }
          if (req.url.path == '/library/metadata/old-show' || req.url.path == '/library/metadata/new-show') {
            return _json({
              'MediaContainer': {
                'Metadata': [
                  {
                    'ratingKey': req.url.pathSegments.last,
                    'type': 'show',
                    'title': 'Shared Show',
                    'Guid': [
                      {'id': 'tvdb://12345'},
                    ],
                  },
                ],
              },
            });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(client.close);
      manager.debugRegisterClientForTesting(client);

      final result = await service.getOnDeckFromAllServers(limit: 10);

      expect(result.items.map((item) => item.id), ['episode-s2e5'], reason: 'DEC-195: one entry per series');
    });

    test('getOnDeckFromAllServers keeps duplicate titles without stable ids', () async {
      final client = PlexClient.forTesting(
        config: PlexConfig(
          baseUrl: 'https://plex.example.com',
          token: 'token',
          clientIdentifier: 'client-id',
          product: 'Plezy',
          version: 'test',
        ),
        serverId: ServerId('plex-1'),
        serverName: 'Plex',
        httpClient: MockClient((req) async {
          if (req.url.path == '/hubs') {
            return _json({
              'MediaContainer': {
                'Hub': [
                  {
                    'key': '/hubs/home/continueWatching',
                    'title': 'Continue Watching',
                    'type': 'mixed',
                    'hubIdentifier': 'home.continue',
                    'size': 2,
                    'Metadata': [
                      {
                        'ratingKey': 'old-unmatched',
                        'type': 'episode',
                        'title': 'Episode 1',
                        'grandparentRatingKey': 'old-unmatched-show',
                        'grandparentTitle': 'Shared Show',
                        'guid': 'com.plexapp.agents.none://old-unmatched',
                        'lastViewedAt': 100,
                      },
                      {
                        'ratingKey': 'new-unmatched',
                        'type': 'episode',
                        'title': 'Episode 2',
                        'grandparentRatingKey': 'new-unmatched-show',
                        'grandparentTitle': 'Shared Show',
                        'guid': 'com.plexapp.agents.none://new-unmatched',
                        'lastViewedAt': 200,
                      },
                    ],
                  },
                ],
              },
            });
          }
          if (req.url.path == '/library/metadata/old-unmatched-show' ||
              req.url.path == '/library/metadata/new-unmatched-show') {
            return _json({
              'MediaContainer': {
                'Metadata': [
                  {'ratingKey': req.url.pathSegments.last, 'type': 'show', 'title': 'Shared Show'},
                ],
              },
            });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(client.close);
      manager.debugRegisterClientForTesting(client);

      final result = await service.getOnDeckFromAllServers(limit: 10);

      expect(result.items.map((item) => item.id), ['new-unmatched', 'old-unmatched']);
      expect(result.succeededServerIds, {'plex-1'});
    });

    // Fase 1 (docs/DECISIONS.md#dec-063) rewires Continue Watching dedup onto
    // the shared unified-catalog identity primitives. The new
    // `grouping_service.dart` those primitives feed *does* merge on title+year
    // alone when nothing conflicts (hoofdstuk 11.6) — a real capability
    // improvement fase 3+ eventually gives Continue Watching too. This test
    // pins that Continue Watching itself does not get that behavior yet: its
    // compatibility shim in `identity_resolver.dart` only ever merges on
    // shared external ids/guid, matching every pre-fase-1 build, so this
    // scenario keeps both movies instead of silently starting to merge them.
    test(
      'getOnDeckFromAllServers never merges two movies on title+year alone, unlike the new grouping engine',
      () async {
        final client = PlexClient.forTesting(
          config: PlexConfig(
            baseUrl: 'https://plex.example.com',
            token: 'token',
            clientIdentifier: 'client-id',
            product: 'Plezy',
            version: 'test',
          ),
          serverId: ServerId('plex-1'),
          serverName: 'Plex',
          httpClient: MockClient((req) async {
            if (req.url.path == '/hubs') {
              return _json({
                'MediaContainer': {
                  'Hub': [
                    {
                      'key': '/hubs/home/continueWatching',
                      'title': 'Continue Watching',
                      'type': 'mixed',
                      'hubIdentifier': 'home.continue',
                      'size': 2,
                      'Metadata': [
                        {
                          'ratingKey': 'old-movie',
                          'type': 'movie',
                          'title': 'Shared Title',
                          'year': 2019,
                          'viewOffsetMs': 100,
                          'duration': 1000,
                          'lastViewedAt': 100,
                        },
                        {
                          'ratingKey': 'new-movie',
                          'type': 'movie',
                          'title': 'Shared Title',
                          'year': 2019,
                          'viewOffsetMs': 100,
                          'duration': 1000,
                          'lastViewedAt': 200,
                        },
                      ],
                    },
                  ],
                },
              });
            }
            if (req.url.path == '/library/metadata/old-movie' || req.url.path == '/library/metadata/new-movie') {
              return _json({
                'MediaContainer': {
                  'Metadata': [
                    {'ratingKey': req.url.pathSegments.last, 'type': 'movie', 'title': 'Shared Title'},
                  ],
                },
              });
            }
            return http.Response('unexpected request', 500);
          }),
        );
        addTearDown(client.close);
        manager.debugRegisterClientForTesting(client);

        final result = await service.getOnDeckFromAllServers(limit: 10);

        expect(result.items.map((item) => item.id), ['new-movie', 'old-movie']);
        expect(result.succeededServerIds, {'plex-1'});
      },
    );

    test('getLatestMoviesFromAllServers keeps only films released inside the window, newest first', () async {
      // DEC-097: 90 days on the release date. A 2010 film and a film without a
      // date used to be kept (this test once asserted exactly that); now they
      // are out, because "recent uitgebracht" is a promise about the date.
      service = DataAggregationService(manager, now: () => DateTime(2024, 7, 1));
      final client = PlexClient.forTesting(
        config: PlexConfig(
          baseUrl: 'https://plex.example.com',
          token: 'token',
          clientIdentifier: 'client-id',
          product: 'Plezy',
          version: 'test',
        ),
        serverId: ServerId('plex-1'),
        serverName: 'Plex',
        httpClient: MockClient((req) async {
          if (req.url.path == '/library/recentlyAdded') {
            return _json({
              'MediaContainer': {
                'Metadata': [
                  // Added most recently but oldest release → must sort last of the dated films.
                  {
                    'ratingKey': 'old-film',
                    'type': 'movie',
                    'title': 'Old Film',
                    'originallyAvailableAt': '2010-01-01',
                    'addedAt': 900,
                  },
                  // A series must be dropped entirely (no fallback).
                  {
                    'ratingKey': 'a-show',
                    'type': 'show',
                    'title': 'A Show',
                    'originallyAvailableAt': '2025-01-01',
                    'addedAt': 800,
                  },
                  // Newest release → first.
                  {
                    'ratingKey': 'new-film',
                    'type': 'movie',
                    'title': 'New Film',
                    'originallyAvailableAt': '2024-06-01',
                    'addedAt': 100,
                  },
                  // No release date → sinks below every dated film via addedAt.
                  {'ratingKey': 'dateless', 'type': 'movie', 'title': 'Dateless', 'addedAt': 999},
                ],
              },
            });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(client.close);
      manager.debugRegisterClientForTesting(client);

      final result = await service.getLatestMoviesFromAllServers(limit: 12);

      expect(result.items.map((item) => item.id), ['new-film']);
      expect(result.succeededServerIds, {'plex-1'});
    });

    // HERO3 / DEC-097 — the window has an edge, and the edge is the date.
    Future<List<String>> latestIds(DateTime now, List<Map<String, Object?>> metadata) async {
      final client = PlexClient.forTesting(
        config: PlexConfig(
          baseUrl: 'https://plex.example.com',
          token: 'token',
          clientIdentifier: 'client-id',
          product: 'Plezy',
          version: 'test',
        ),
        serverId: ServerId('plex-1'),
        serverName: 'Plex',
        httpClient: MockClient((req) async {
          if (req.url.path == '/library/recentlyAdded') {
            return _json({
              'MediaContainer': {'Metadata': metadata},
            });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(client.close);
      manager.debugRegisterClientForTesting(client);
      service = DataAggregationService(manager, now: () => now);
      final result = await service.getLatestMoviesFromAllServers(limit: 12);
      return result.items.map((item) => item.id).toList();
    }

    Map<String, Object?> film(String id, String? released, {int addedAt = 1}) => {
      'ratingKey': id,
      'type': 'movie',
      'title': id,
      if (released != null) 'originallyAvailableAt': released,
      'addedAt': addedAt,
    };

    test('HERO3: a film released 30 days ago is in, one released 91 days ago is out', () async {
      final ids = await latestIds(DateTime(2026, 9, 5), [
        film('thirty', '2026-08-06'),
        film('ninety-one', '2026-06-06'),
      ]);
      expect(ids, ['thirty']);
    });

    test('HERO3: exactly 90 days ago is still inside the window', () async {
      final ids = await latestIds(DateTime(2026, 9, 5), [film('ninety', '2026-06-07')]);
      expect(ids, ['ninety']);
    });

    test('HERO3: a film without a release date is out, however recently it was added', () async {
      final ids = await latestIds(DateTime(2026, 9, 5), [
        film('dateless', null, addedAt: 999),
        film('dated', '2026-09-01'),
      ]);
      expect(ids, ['dated']);
    });

    test('HERO3: a pool with nothing inside the window is empty, never padded from older films', () async {
      final ids = await latestIds(DateTime(2026, 9, 5), [film('old', '2010-01-01'), film('older', '1998-05-01')]);
      expect(ids, isEmpty);
    });

    test('getLatestShowsFromAllServers ranks series on their last added content across servers', () async {
      // Epoch seconds, the unit of MediaItem.addedAt on every backend.
      const base = 1765000000;
      String iso(int seconds) => DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true).toIso8601String();
      Map<String, dynamic> show(String key, int addedAt, {String? guid}) => {
        'ratingKey': key,
        'key': '/library/metadata/$key/children',
        'type': 'show',
        'title': 'Show $key',
        'guid': guid ?? 'plex://show/$key',
        'addedAt': addedAt,
        'librarySectionID': 2,
      };

      final plexPaths = <String>[];
      final metadataQueries = <Map<String, String>>[];
      final plex = PlexClient.forTesting(
        config: PlexConfig(
          baseUrl: 'https://plex.example.com',
          token: 'token',
          clientIdentifier: 'client-id',
          product: 'Plezy',
          version: 'test',
        ),
        serverId: ServerId('plex-1'),
        serverName: 'Plex',
        httpClient: MockClient((req) async {
          plexPaths.add(req.url.path);
          switch (req.url.path) {
            // The server's own recently-added list: episodes, seasons, movies
            // and new shows mixed, newest first.
            case '/library/recentlyAdded':
              return _json({
                'MediaContainer': {
                  'Metadata': [
                    {
                      'ratingKey': 'harbour-s12e1',
                      'type': 'episode',
                      'title': 'S12E1',
                      'parentRatingKey': 'harbour-s12',
                      'grandparentRatingKey': 'harbour',
                      'addedAt': base + 900,
                      'librarySectionID': 2,
                    },
                    {
                      'ratingKey': 'film',
                      'type': 'movie',
                      'title': 'Film',
                      'addedAt': base + 880,
                      'librarySectionID': 1,
                    },
                    {
                      'ratingKey': 'orchard-s1',
                      'type': 'season',
                      'title': 'Season 1',
                      'parentRatingKey': 'orchard',
                      'addedAt': base + 800,
                      'librarySectionID': 2,
                    },
                    show('brand-new', base + 700),
                    {
                      'ratingKey': 'harbour-s11e9',
                      'type': 'episode',
                      'title': 'S11E9',
                      'parentRatingKey': 'harbour-s11',
                      'grandparentRatingKey': 'harbour',
                      'addedAt': base + 600,
                      'librarySectionID': 2,
                    },
                  ],
                },
              });
            // One light read for every series the list does not carry.
            case '/library/metadata/harbour,orchard':
              metadataQueries.add(req.url.queryParameters);
              return _json({
                'MediaContainer': {
                  'Metadata': [
                    show('harbour', base + 100),
                    // Shares its guid with a Jellyfin series below: one card.
                    show('orchard', base + 200, guid: 'jf-old'),
                  ],
                },
              });
            // The shows themselves, ordered on the date each series first
            // arrived. The two older ones are past its end here.
            case '/library/all':
              return _json({
                'MediaContainer': {
                  'Metadata': [show('brand-new', base + 700)],
                },
              });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(plex.close);
      manager.debugRegisterClientForTesting(plex);

      final jellyfinRequests = <Uri>[];
      final jellyfin = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          jellyfinRequests.add(req.url);
          final series = [
            // An old series that just got a new episode.
            {
              'Id': 'lantern',
              'Type': 'Series',
              'Name': 'Voorbeeldserie',
              'DateCreated': iso(base + 50),
              'DateLastMediaAdded': iso(base + 850),
            },
            {
              'Id': 'jf-old',
              'Type': 'Series',
              'Name': 'Old Series',
              'DateCreated': iso(base + 300),
              'DateLastMediaAdded': iso(base + 300),
            },
          ];
          if (req.url.path == '/Items' || req.url.path == '/Users/user-1/Items') {
            return _json({'Items': series, 'TotalRecordCount': series.length});
          }
          if (req.url.path == '/Users/user-1/Items/Latest') return _json(series);
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(jellyfin.close);
      manager.debugRegisterClientForTesting(jellyfin);

      final result = await service.getLatestShowsFromAllServers(limit: 12);

      // The series with a new episode and the one with a new season lead; the
      // movie, the seasons and the episodes never become cards of their own.
      expect(result.items.map((item) => item.id), ['harbour', 'lantern', 'orchard', 'brand-new']);
      expect(result.items.every((item) => item.kind == MediaKind.show), isTrue);
      // The row never moves a series' own first-added date.
      expect(result.items.firstWhere((item) => item.id == 'harbour').addedAt, base + 100);
      expect(result.succeededServerIds, {'plex-1', 'srv-1'});
      // A show the recently-added list already carries is not fetched again,
      // and the others come in one request without files, streams or reviews.
      expect(plexPaths.where((path) => path.startsWith('/library/metadata/')), ['/library/metadata/harbour,orchard']);
      expect(metadataQueries.single['includeGuids'], '1');
      expect(
        metadataQueries.single.keys,
        isNot(anyOf(contains('checkFiles'), contains('includeStreams'), contains('includeReviews'))),
      );

      final seriesRequest = jellyfinRequests.singleWhere((uri) => uri.path != '/Users/user-1/Items/Latest');
      expect(seriesRequest.queryParameters['SortBy'], 'DateLastContentAdded');
      expect(seriesRequest.queryParameters['SortOrder'], 'Descending');
      expect(seriesRequest.queryParameters['IncludeItemTypes'], 'Series');
      expect(seriesRequest.queryParameters['Recursive'], 'true');
      expect(seriesRequest.queryParameters['Fields'], contains('DateLastMediaAdded'));
    });

    test('getLatestShowsFromAllServers keeps the row when one server fails', () async {
      final plex = PlexClient.forTesting(
        config: PlexConfig(
          baseUrl: 'https://plex.example.com',
          token: 'token',
          clientIdentifier: 'client-id',
          product: 'Plezy',
          version: 'test',
        ),
        serverId: ServerId('plex-1'),
        serverName: 'Plex',
        httpClient: MockClient((req) async => http.Response('down', 503)),
      );
      addTearDown(plex.close);
      manager.debugRegisterClientForTesting(plex);

      final jellyfin = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          if (req.url.path == '/Users/user-1/Items/Latest' || req.url.path == '/Items') {
            final series = [
              {'Id': 'jf-show', 'Type': 'Series', 'Name': 'Show', 'DateCreated': '2026-12-01T10:00:00Z'},
            ];
            return req.url.path == '/Items' ? _json({'Items': series, 'TotalRecordCount': 1}) : _json(series);
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(jellyfin.close);
      manager.debugRegisterClientForTesting(jellyfin);

      final result = await service.getLatestShowsFromAllServers(limit: 12);

      expect(result.items.map((item) => item.id), ['jf-show']);
    });

    group('Plex resolves only the series the row can show', () {
      PlexClient plexWithWindow(
        List<Map<String, dynamic>> window, {
        required List<Uri> requests,
        bool batchFails = false,
        bool batchUnreachable = false,
        int batchStatus = 414,
      }) {
        final plex = PlexClient.forTesting(
          config: PlexConfig(
            baseUrl: 'https://plex.example.com',
            token: 'token',
            clientIdentifier: 'client-id',
            product: 'Plezy',
            version: 'test',
          ),
          serverId: ServerId('plex-1'),
          serverName: 'Plex',
          httpClient: MockClient((req) async {
            requests.add(req.url);
            if (req.url.path == '/library/recentlyAdded') {
              return _json({
                'MediaContainer': {'Metadata': window},
              });
            }
            if (req.url.path == '/library/sections') {
              return _json({
                'MediaContainer': {
                  'Directory': [
                    {'key': '2', 'type': 'show', 'title': 'Main'},
                    {'key': '3', 'type': 'show', 'title': 'Kids'},
                  ],
                },
              });
            }
            const prefix = '/library/metadata/';
            if (req.url.path.startsWith(prefix)) {
              final keys = req.url.path.substring(prefix.length).split(',');
              if (batchFails && keys.length > 1) return http.Response('refused', batchStatus);
              if (batchUnreachable) throw http.ClientException('connection refused', req.url);
              return _json({
                'MediaContainer': {
                  'Metadata': [
                    for (final key in keys)
                      {
                        'ratingKey': key,
                        'type': 'show',
                        'title': 'Show $key',
                        'addedAt': 1,
                        'librarySectionID': key == 'hidden' ? 3 : 2,
                      },
                  ],
                },
              });
            }
            return http.Response('unexpected request', 500);
          }),
        );
        addTearDown(plex.close);
        manager.debugRegisterClientForTesting(plex);
        return plex;
      }

      Map<String, dynamic> episode(String series, int addedAt, {int library = 2}) => {
        'ratingKey': '$series-e$addedAt',
        'type': 'episode',
        'parentRatingKey': '$series-s1',
        'grandparentRatingKey': series,
        'addedAt': addedAt,
        'librarySectionID': library,
      };

      List<Uri> metadataRequests(List<Uri> requests) =>
          requests.where((uri) => uri.path.startsWith('/library/metadata/')).toList();

      test('a dozen cards cost one request for sixteen series, not one heavy read per series', () async {
        final requests = <Uri>[];
        plexWithWindow([for (var i = 0; i < 30; i++) episode('s$i', 1000 - i)], requests: requests);

        final result = await service.getLatestShowsFromAllServers(limit: 12);

        expect(result.items.map((item) => item.id), [for (var i = 0; i < 12; i++) 's$i']);
        final reads = metadataRequests(requests);
        expect(reads, hasLength(1));
        expect(reads.single.path, '/library/metadata/${[for (var i = 0; i < 16; i++) 's$i'].join(',')}');
        expect(reads.single.queryParameters, isNot(contains('checkFiles')));
      });

      test('a server that refuses the batched read is asked per series, still light', () async {
        final requests = <Uri>[];
        plexWithWindow([for (var i = 0; i < 3; i++) episode('s$i', 1000 - i)], requests: requests, batchFails: true);

        final result = await service.getLatestShowsFromAllServers(limit: 12);

        expect(result.items.map((item) => item.id), ['s0', 's1', 's2']);
        final single = metadataRequests(requests).where((uri) => !uri.path.contains(',')).toList();
        expect(
          single.map((uri) => uri.path),
          unorderedEquals(['/library/metadata/s0', '/library/metadata/s1', '/library/metadata/s2']),
        );
        for (final uri in single) {
          expect(uri.queryParameters, isNot(contains('checkFiles')));
          expect(uri.queryParameters['includeGuids'], '1');
        }
      });

      test('a server that turns the request away for a reason one key would share is not asked per series', () async {
        for (final status in [401, 403, 408, 429]) {
          final requests = <Uri>[];
          plexWithWindow(
            [for (var i = 0; i < 3; i++) episode('s$i', 1000 - i)],
            requests: requests,
            batchFails: true,
            batchStatus: status,
          );

          await service.getLatestShowsFromAllServers(limit: 12);

          expect(metadataRequests(requests).where((uri) => !uri.path.contains(',')), isEmpty, reason: 'HTTP $status');
          manager.dispose();
          manager = MultiServerManager();
          service = DataAggregationService(manager);
        }
      });

      test('a server that cannot be reached is not asked again per series', () async {
        final requests = <Uri>[];
        plexWithWindow(
          [for (var i = 0; i < 3; i++) episode('s$i', 1000 - i)],
          requests: requests,
          batchUnreachable: true,
        );

        final result = await service.getLatestShowsFromAllServers(limit: 12);

        expect(result.items, isEmpty);
        expect(result.succeededServerIds, isEmpty, reason: 'a refresh keeps the row it had');
        expect(
          metadataRequests(requests).where((uri) => !uri.path.contains(',')),
          isEmpty,
          reason: 'only an answer that refuses the joined keys is worth a request per series',
        );
      });

      test('a series in a hidden library is never loaded, and leaves its slot to a visible one', () async {
        final requests = <Uri>[];
        plexWithWindow([
          episode('hidden', 1000, library: 3),
          for (var i = 0; i < 20; i++) episode('s$i', 900 - i),
        ], requests: requests);

        final result = await service.getLatestShowsFromAllServers(
          limit: 12,
          hiddenLibraryKeys: {buildGlobalKey(ServerId('plex-1'), '3')},
        );

        expect(result.items.map((item) => item.id), [for (var i = 0; i < 12; i++) 's$i']);
        final keys = metadataRequests(requests).expand((uri) => uri.path.split('/').last.split(',')).toList();
        expect(keys, isNot(contains('hidden')));
        expect(keys, hasLength(16), reason: 'the hidden series does not eat into the margin');
      });
    });

    group('Plex: the row is never shorter than its newest series alone', () {
      Map<String, dynamic> show(String id, int addedAt, {int library = 2, String? guid}) => {
        'ratingKey': id,
        'type': 'show',
        'title': id,
        'guid': guid ?? 'plex://show/$id',
        'addedAt': addedAt,
        'librarySectionID': library,
      };
      Map<String, dynamic> episode(String series, int addedAt) => {
        'ratingKey': '$series-e$addedAt',
        'type': 'episode',
        'parentRatingKey': '$series-s1',
        'grandparentRatingKey': series,
        'addedAt': addedAt,
        'librarySectionID': 2,
      };
      Map<String, dynamic> film(int i) => {
        'ratingKey': 'film-$i',
        'type': 'movie',
        'title': 'film-$i',
        'addedAt': 5000 - i,
        'librarySectionID': 1,
      };
      http.Response list(List<Object?> titles) => _json({
        'MediaContainer': {'Metadata': titles},
      });

      /// A server with [shows] and a recently-added list of [added], newest
      /// first. [read] answers the keys of `/library/metadata/{keys}`.
      List<Uri> plex({
        required List<Map<String, dynamic>> shows,
        required List<Map<String, dynamic>> added,
        http.Response Function(List<String> keys)? read,
        http.Response Function()? newestSeries,
        http.Response Function()? recentlyAdded,
      }) {
        final requests = <Uri>[];
        final client = PlexClient.forTesting(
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
            final size = int.tryParse(req.url.queryParameters['X-Plex-Container-Size'] ?? '') ?? 1000;
            if (req.url.path == '/library/recentlyAdded') {
              return recentlyAdded?.call() ?? list(added.take(size).toList());
            }
            if (req.url.path == '/library/all') {
              expect(req.url.queryParameters['type'], '2');
              expect(req.url.queryParameters['sort'], 'addedAt:desc');
              final newest = [...shows]..sort((a, b) => (b['addedAt'] as int).compareTo(a['addedAt'] as int));
              return newestSeries?.call() ?? list(newest.take(size).toList());
            }
            if (req.url.path == '/library/sections') {
              return _json({
                'MediaContainer': {
                  'Directory': [
                    {'key': '1', 'type': 'movie', 'title': 'Films'},
                    {'key': '2', 'type': 'show', 'title': 'Main'},
                    {'key': '3', 'type': 'show', 'title': 'Kids'},
                  ],
                },
              });
            }
            const prefix = '/library/metadata/';
            if (req.url.path.startsWith(prefix)) {
              final keys = req.url.path.substring(prefix.length).split(',');
              return read?.call(keys) ?? list([...shows.where((show) => keys.contains('${show['ratingKey']}'))]);
            }
            return http.Response('unexpected request', 500);
          }),
        );
        addTearDown(client.close);
        manager.debugRegisterClientForTesting(client);
        return requests;
      }

      Future<List<String>> row({Set<String>? hidden}) async {
        final result = await service.getLatestShowsFromAllServers(limit: 12, hiddenLibraryKeys: hidden);
        expect(result.succeededServerIds, {'plex-1'});
        return [for (final item in result.items) item.id];
      }

      final twenty = [for (var i = 0; i < 20; i++) show('s$i', 1000 - i)];
      final newest = [for (var i = 0; i < 12; i++) 's$i'];

      test('a hundred newer films', () async {
        plex(shows: twenty, added: [for (var i = 0; i < 100; i++) film(i)]);
        expect(await row(), newest);
      });

      test('an import of one long series: that one first, the others after it', () async {
        plex(shows: twenty, added: [for (var i = 0; i < 100; i++) episode('s15', 5000 - i)]);
        expect(await row(), ['s15', ...newest.take(11)]);
      });

      test('the same series in two libraries takes one place', () async {
        plex(
          shows: [
            for (var i = 0; i < 20; i++) show('s$i', 1000 - i),
            for (var i = 0; i < 8; i++) show('copy$i', 500 - i, guid: 'plex://show/s$i'),
          ],
          added: [
            for (var i = 0; i < 8; i++) ...[episode('s$i', 5000 - i * 2), episode('copy$i', 4999 - i * 2)],
          ],
        );
        expect(await row(), newest);
      });

      test('newer series in a hidden library', () async {
        plex(
          shows: [for (var i = 0; i < 30; i++) show('kids$i', 2000 - i, library: 3), ...twenty],
          added: [for (var i = 0; i < 30; i++) show('kids$i', 2000 - i, library: 3)],
        );
        expect(await row(hidden: {buildGlobalKey(ServerId('plex-1'), '3')}), newest);
      });

      test('an episode that does not say its library brings no series from a hidden one', () async {
        plex(
          shows: [show('kids', 1, library: 3), ...twenty],
          added: [episode('kids', 5000)..remove('librarySectionID')],
        );
        expect(await row(hidden: {buildGlobalKey(ServerId('plex-1'), '3')}), newest);
      });

      final twelve = [for (var i = 0; i < 12; i++) show('s$i', 100 + i)];
      final episodes = [for (var i = 0; i < 12; i++) episode('s$i', 1000 - i)];
      for (final (name, answer) in [
        ('that is no list', () => _json({'message': 'sign in'})),
        ('that is empty', () => list(const [])),
        ('with the first series alone', () => list([twelve.first])),
      ]) {
        test('an answer to the joined keys $name: the others are asked one by one', () async {
          final requests = plex(
            shows: twelve,
            added: episodes,
            read: (keys) =>
                keys.length > 1 ? answer() : list([twelve.firstWhere((s) => s['ratingKey'] == keys.single)]),
            newestSeries: () => http.Response('busy', 500),
          );
          expect(await row(), newest);
          expect(requests.where((uri) => uri.path.startsWith('/library/metadata/')).length, lessThanOrEqualTo(13));
        });
      }

      test('no card by its key at all: the newest series, in the new order', () async {
        plex(shows: twelve, added: episodes, read: (_) => _json({'message': 'sign in'}));
        expect(await row(), newest);
      });

      test('no recently-added list: the newest series', () async {
        plex(shows: twenty, added: const [], recentlyAdded: () => _json({'message': 'sign in'}));
        expect(await row(), newest);
      });

      test('nothing for a list that does name series is no empty row', () async {
        for (final answer in [
          () => _json({'message': 'sign in'}),
          () => list(const []),
        ]) {
          plex(shows: twelve, added: episodes, read: (_) => answer(), newestSeries: () => http.Response('busy', 500));
          expect((await service.getLatestShowsFromAllServers(limit: 12)).succeededServerIds, isEmpty);
          manager.dispose();
          manager = MultiServerManager();
          service = DataAggregationService(manager);
        }
      });

      test('films alone and no answer about the series is no empty row', () async {
        plex(shows: const [], added: [film(1)], newestSeries: () => http.Response('busy', 500));
        expect((await service.getLatestShowsFromAllServers(limit: 12)).succeededServerIds, isEmpty);
      });
    });

    test('Plex: an answer that is no list is no empty row', () async {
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
        httpClient: MockClient((req) async => _json({'message': 'sign in'})),
      );
      addTearDown(plex.close);
      manager.debugRegisterClientForTesting(plex);

      expect((await service.getLatestShowsFromAllServers()).succeededServerIds, isEmpty);
    });

    test('Emby asks its series under the user, without a userId parameter', () async {
      final requests = <Uri>[];
      final emby = JellyfinClient.forTesting(
        connection: _conn().copyWith(isEmby: true),
        httpClient: MockClient((req) async {
          requests.add(req.url);
          if (req.url.path == '/Users/user-1/Items') {
            // It has no date on a series, only on its episodes (4.10.3).
            if (req.url.queryParameters['IncludeItemTypes'] == 'Episode') {
              return _json({
                'Items': [
                  {
                    'Id': 'e1',
                    'Type': 'Episode',
                    'Name': 'New',
                    'SeriesId': 'emby-show',
                    'DateCreated': '2026-12-07T20:00:00.0000000Z',
                  },
                ],
                'TotalRecordCount': 1,
              });
            }
            return _json({
              'Items': [
                {
                  'Id': 'emby-show',
                  'Type': 'Series',
                  'Name': 'Emby Show',
                  'DateCreated': '2025-01-01T00:00:00.0000000Z',
                },
              ],
              'TotalRecordCount': 1,
            });
          }
          if (req.url.path == '/Users/user-1/Items/Latest') return _json(const <Object>[]);
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(emby.close);
      manager.debugRegisterClientForTesting(emby);

      final result = await service.getLatestShowsFromAllServers(limit: 12);

      expect(result.items.map((item) => item.id), ['emby-show']);
      expect(result.items.single.lastContentAddedAt, DateTime.utc(2026, 12, 7, 20).millisecondsSinceEpoch ~/ 1000);
      expect(result.items.single.addedAt, DateTime.utc(2025).millisecondsSinceEpoch ~/ 1000);
      final request = requests.firstWhere((uri) => uri.path == '/Users/user-1/Items');
      expect(request.queryParameters, isNot(contains('userId')));
      expect(request.queryParameters['SortBy'], 'DateLastContentAdded');
      expect(requests.where((uri) => uri.path == '/Items'), isEmpty);
    });

    group('Emby: the dates of the series row', () {
      String day(int hoursAgo) => DateTime.utc(2026, 12, 20).subtract(Duration(hours: hoursAgo)).toIso8601String();
      int seconds(int hoursAgo) => DateTime.parse(day(hoursAgo)).millisecondsSinceEpoch ~/ 1000;

      /// Three series in the order of Emby, 'last' added after the others.
      /// [episodes] are the series of its episodes, newest first, an hour apart.
      List<Uri> emby(List<String> episodes, {Future<http.Response> Function()? dates}) {
        final asked = <Uri>[];
        final client = JellyfinClient.forTesting(
          connection: _conn().copyWith(isEmby: true),
          httpClient: MockClient((req) async {
            final query = req.url.queryParameters;
            if (query['IncludeItemTypes'] == 'Series') {
              return _json({
                'Items': [
                  for (final (i, id) in ['first', 'second', 'last'].indexed)
                    {'Id': id, 'Type': 'Series', 'Name': id, 'DateCreated': day(100000 - i)},
                ],
              });
            }
            asked.add(req.url);
            if (dates != null) return dates();
            final start = int.parse(query['StartIndex']!);
            return _json({
              'Items': [
                for (final (i, series) in episodes.indexed.skip(start).take(int.parse(query['Limit']!)))
                  {'Id': 'e$i', 'Type': 'Episode', 'Name': 'e$i', 'SeriesId': series, 'DateCreated': day(i)},
              ],
              'TotalRecordCount': episodes.length,
            });
          }),
        );
        addTearDown(client.close);
        manager.debugRegisterClientForTesting(client);
        return asked;
      }

      test('no dates: the series all the same, on the day they arrived', () async {
        emby(const [], dates: () async => http.Response('busy', 500));
        final result = await service.getLatestShowsFromAllServers(limit: 12);
        expect(result.items.map((item) => item.id), ['last', 'second', 'first']);
        expect(result.succeededServerIds, {'srv-1'});
      });

      test('dates that never come do not hold the row', () {
        fakeAsync((async) {
          emby(const [], dates: () => Completer<http.Response>().future);
          OnDeckAggregationResult? result;
          service.getLatestShowsFromAllServers(limit: 12).then((r) => result = r);
          async.elapse(const Duration(seconds: 5));
          expect(result, isNull);
          async.elapse(const Duration(seconds: 2));
          expect(result?.items, hasLength(3));
          expect(result?.succeededServerIds, {'srv-1'});
        });
      });

      test('reads nine hundred episodes and no more; a series not met by then stands after the rest', () async {
        final asked = emby([
          'first',
          for (var i = 0; i < 700; i++) 'elsewhere',
          'second',
          for (var i = 0; i < 900; i++) 'elsewhere',
          'last',
        ]);
        final result = await service.getLatestShowsFromAllServers(limit: 12);
        expect(asked.map((uri) => uri.queryParameters['StartIndex']), ['0', '300', '600']);
        expect(result.items.map((item) => item.id), ['first', 'second', 'last']);
        expect(result.items.map((item) => item.lastContentAddedAt), [seconds(0), seconds(701), null]);
        expect(result.items.last.lastContentSortKey, seconds(899), reason: 'no later than the last episode read');
      });
    });

    group('newest films and series with a library the profile hides (A-02)', () {
      /// A server that answers `Items/Latest` as Jellyfin does: newest first,
      /// below `ParentId` when there is one. With items grouped, a TV library
      /// asked for nothing but series answers just one, and so does the whole
      /// server when its first library holds TV (seen on 10.11.11).
      ///
      /// As Emby (4.10.3) it takes no notice of the types while grouping, and
      /// without grouping it has no series to give, only their episodes.
      ///
      /// The series in [begun] are left out of `Items/Latest`, as 10.11.11 does
      /// for whoever watched an episode of them. The ordinary list has them. It
      /// orders series on their newest episode, which is here the reverse of
      /// the order they arrived in.
      JellyfinClient jellyfin(
        Map<String, String> libraries, {
        Set<String> failing = const {},
        bool emby = false,
        Set<String> begun = const {},
        List<Uri>? asked,
        Future<void> Function()? wait,
      }) {
        final titles = <(String, String, Map<String, Object?>)>[
          for (final (l, library) in _shelves.entries.indexed)
            if (libraries.containsKey(library.key))
              for (final (i, type) in library.value.indexed)
                (
                  library.key,
                  type,
                  {
                    'Id': '${library.key}-$i',
                    'Type': type,
                    'Name': '${library.key}-$i',
                    // The parent is a folder on disk, not the library.
                    'ParentId': 'folder-${library.key}',
                    // Added in turns, released in another order.
                    'DateCreated': DateTime.utc(2026, 12, 20).subtract(Duration(hours: i * 10 + l)).toIso8601String(),
                    'PremiereDate': DateTime.utc(2026, 12, 1 + (i * 7 + l * 3) % 20).toIso8601String(),
                    if (type == 'Series')
                      'DateLastMediaAdded': DateTime.utc(
                        2026,
                        12,
                        21,
                      ).add(Duration(hours: i * 10 + l)).toIso8601String(),
                  },
                ),
        ]..sort((a, b) => (b.$3['DateCreated']! as String).compareTo(a.$3['DateCreated']! as String));
        final client = JellyfinClient.forTesting(
          connection: _conn().copyWith(isEmby: emby),
          httpClient: MockClient((req) async {
            asked?.add(req.url);
            await wait?.call();
            if (req.url.path == '/Users/user-1/Views') {
              return _json({
                'Items': [
                  for (final MapEntry(:key, :value) in libraries.entries)
                    {'Id': key, 'Name': key, 'Type': 'CollectionFolder', 'CollectionType': ?_orNull(value)},
                ],
              });
            }
            if (req.url.path == (emby ? '/Users/user-1/Items' : '/Items')) {
              final query = req.url.queryParameters;
              final parent = query['ParentId'];
              if (failing.contains(parent)) return http.Response('busy', 500);
              expect(query['Recursive'], 'true');
              if (emby && query['IncludeItemTypes'] == 'Episode') {
                expect(query['SortBy'], 'DateCreated');
                final episodes = [
                  for (final (library, type, json) in titles)
                    if ((parent == null || parent == library) && type == 'Series')
                      {
                        'Id': '${json['Id']}-e1',
                        'Type': 'Episode',
                        'Name': 'e1',
                        'SeriesId': json['Id'],
                        'DateCreated': json['DateLastMediaAdded'],
                      },
                ]..sort((a, b) => (b['DateCreated']! as String).compareTo(a['DateCreated']! as String));
                return _json({
                  'Items': episodes.skip(int.parse(query['StartIndex']!)).take(int.parse(query['Limit']!)).toList(),
                  'TotalRecordCount': episodes.length,
                });
              }
              expect(query['SortBy'], 'DateLastContentAdded');
              expect(query['IncludeItemTypes'], 'Series');
              final series = [
                for (final (library, type, json) in titles)
                  if ((parent == null || parent == library) && type == 'Series') json,
              ]..sort((a, b) => (b['DateLastMediaAdded']! as String).compareTo(a['DateLastMediaAdded']! as String));
              return _json({
                'Items': [
                  for (final json in series.take(int.parse(query['Limit']!)))
                    // Emby orders on it and does not say it.
                    emby ? ({...json}..remove('DateLastMediaAdded')) : json,
                ],
              });
            }
            if (req.url.path == '/Users/user-1/Items/Latest') {
              final query = req.url.queryParameters;
              final parent = query['ParentId'];
              if (failing.contains(parent)) return http.Response('busy', 500);
              final types = query['IncludeItemTypes']!.split(',');
              if (emby) {
                final grouped = query['GroupItems'] != 'false';
                return _json(
                  [
                    for (final (library, type, json) in titles)
                      if (parent == null || parent == library)
                        if (grouped || (type == 'Movie' && !types.contains('Series')))
                          json
                        else if (types.contains('Series'))
                          type == 'Series' ? {...json, 'Id': '${json['Id']}-e1', 'Type': 'Episode'} : json,
                  ].take(int.parse(query['Limit']!)).toList(),
                );
              }
              final first = libraries[parent ?? libraries.keys.first];
              final grouped = first == 'tvshows' && query['IncludeItemTypes'] == 'Series';
              final one = grouped && query['GroupItems'] != 'false';
              return _json(
                [
                  for (final (library, type, json) in titles)
                    if ((parent == null || parent == library) &&
                        types.contains(type) &&
                        !begun.contains('${json['Id']}'))
                      json,
                ].take(one ? 1 : int.parse(query['Limit']!)).toList(),
              );
            }
            return http.Response('unexpected request', 500);
          }),
        );
        addTearDown(client.close);
        manager.debugRegisterClientForTesting(client);
        service = DataAggregationService(manager, now: () => DateTime(2026, 12, 25));
        return client;
      }

      Future<List<String>> films(Set<String> hidden) async => [
        for (final i in (await service.getLatestMoviesFromAllServers(hiddenLibraryKeys: hidden)).items) i.id,
      ];
      Future<List<String>> series(Set<String> hidden) async => [
        for (final i in (await service.getLatestShowsFromAllServers(hiddenLibraryKeys: hidden)).items) i.id,
      ];
      const visible = {'main': 'movies', 'extra': 'movies', 'mixed': '', 'tv': 'tvshows', 'docs': 'tvshows'};
      const everything = {...visible, 'kids': 'movies', 'kids-tv': 'tvshows'};
      const hidden = {'srv-1:kids', 'srv-1:kids-tv'};

      for (final emby in [false, true]) {
        test('${emby ? 'Emby' : 'Jellyfin'}: the rows are what a server without the hidden libraries gives', () async {
          jellyfin(visible, emby: emby);
          final expectedFilms = await films({});
          final expectedSeries = await series({});
          expect(expectedFilms, hasLength(12));
          expect(expectedSeries, hasLength(12));

          jellyfin(everything, emby: emby);
          expect(await films({}), contains(startsWith('kids-')));
          expect(await series({}), contains(startsWith('kids-tv-')));
          expect(await films(hidden), expectedFilms);
          expect(await series(hidden), expectedSeries);
        });
      }

      test(
        'Jellyfin: a library that does not answer costs only its own titles, and the pass is not complete',
        () async {
          jellyfin(everything, failing: {'main', 'tv'});
          final movies = await service.getLatestMoviesFromAllServers(hiddenLibraryKeys: hidden);
          final shows = await service.getLatestShowsFromAllServers(hiddenLibraryKeys: hidden);
          Set<String> from(List<MediaItem> items) => {for (final i in items) i.libraryId!};
          expect(from(movies.items), {'extra', 'mixed'});
          expect(from(shows.items), {'docs', 'mixed'});
          expect(movies.succeededServerIds, isEmpty);
          expect(shows.succeededServerIds, isEmpty);
        },
      );

      test('Jellyfin: without its list of libraries the server did not answer', () async {
        jellyfin(const {});
        final movies = await service.getLatestMoviesFromAllServers(hiddenLibraryKeys: hidden);
        expect(movies.items, isEmpty);
        expect(movies.succeededServerIds, isEmpty);
      });

      test('a title from the hidden library stays out whatever library was asked', () async {
        final client = _Misplacing();
        manager.debugRegisterClientForTesting(client);
        service = DataAggregationService(manager, now: () => DateTime(2026, 12, 25));
        expect(await films({'srv-1:kids'}), ['of-main']);
      });

      test('Jellyfin: hiding a music library costs both lists nothing, in one request each', () async {
        final asked = <Uri>[];
        jellyfin({...visible, 'kids': 'music'}, asked: asked);
        final all = (await films({}), await series({}));
        asked.clear();
        expect(await films({'srv-1:kids'}), all.$1);
        expect(await series({'srv-1:kids'}), all.$2);
        expect(asked.map((u) => u.path).where((path) => path != '/Users/user-1/Views'), [
          '/Users/user-1/Items/Latest',
          '/Items',
        ]);
      });

      test('one request per visible library that can hold the kind, a few at a time, at most twelve', () async {
        final asked = <Uri>[];
        var busy = 0, busiest = 0;
        Future<void> wait() async {
          busiest = max(busiest, ++busy);
          await Future<void>.delayed(const Duration(milliseconds: 2));
          busy--;
        }

        List<String?> parents() => [
          for (final u in asked)
            if (u.path.endsWith('/Latest') || u.path == '/Items') u.queryParameters['ParentId'],
        ];
        jellyfin({...everything, 'music': 'music'}, asked: asked, wait: wait);
        await films(hidden);
        expect(parents(), ['main', 'extra', 'mixed']);
        asked.clear();
        await series(hidden);
        expect(parents(), ['mixed', 'tv', 'docs']);
        asked.clear();
        jellyfin({for (var i = 0; i < 20; i++) 'm$i': 'movies', 'kids': 'movies'}, asked: asked, wait: wait);
        await films({'srv-1:kids'});
        expect(parents(), hasLength(12));
        expect(busiest, 3);
      });

      test('the libraries are listed once per load, and only where one is hidden', () async {
        final asked = <Uri>[];
        jellyfin(everything, asked: asked);
        int listed() => asked.where((u) => u.path.endsWith('/Views')).length;
        await films({'elsewhere:kids'});
        await series({});
        expect(listed(), 0);
        await Future.wait([films(hidden), series(hidden)]);
        expect(listed(), 1);
        await Future.wait([films(hidden), series(hidden)]);
        expect(listed(), 2, reason: 'nothing kept for the next load');
        await Future.wait([
          films(hidden),
          series({'srv-1:kids'}),
        ]);
        expect(listed(), 4, reason: 'another choice asks for itself');
      });

      test('Jellyfin: a series the profile has begun keeps its place, with a hidden library too', () async {
        jellyfin(everything, begun: {'docs-8'});
        expect((await series({})).first, isIn(['kids-tv-8', 'docs-8']));
        expect(await series({}), contains('docs-8'));
        expect((await series(hidden)).first, 'docs-8');
      });

      test('asked per library, series stand on their newest episode too', () async {
        for (final emby in [false, true]) {
          jellyfin(everything, emby: emby);
          final row = await service.getLatestShowsFromAllServers(hiddenLibraryKeys: hidden);
          final dates = [for (final item in row.items) item.lastContentAddedAt!];
          expect(dates, [...dates]..sort((a, b) => b.compareTo(a)));
          expect(row.items.first.id, 'docs-8', reason: 'the oldest series there, with the newest episode');
        }
      });

      test('an answer that is no list is no empty row', () async {
        for (final emby in [false, true]) {
          final client = JellyfinClient.forTesting(
            connection: _conn().copyWith(isEmby: emby),
            httpClient: MockClient((req) async => _json({'message': 'sign in'})),
          );
          addTearDown(client.close);
          manager.debugRegisterClientForTesting(client);
          final row = await service.getLatestShowsFromAllServers();
          expect(row.items, isEmpty);
          expect(row.succeededServerIds, isEmpty);
          for (final kind in [MediaKind.show, MediaKind.movie]) {
            await expectLater(client.fetchNewestInLibrary('tv', kind: kind, limit: 5), throwsException);
          }
        }
      });

      test('Jellyfin: the row is as full with a TV library in front', () async {
        jellyfin(const {'main': 'movies', 'tv': 'tvshows', 'docs': 'tvshows'});
        final expected = await series({});
        expect(expected, hasLength(12));

        jellyfin(const {'tv': 'tvshows', 'docs': 'tvshows', 'main': 'movies'});
        expect(await series({}), expected);
      });

      test('per library Emby gives only series or only films', () async {
        final client = jellyfin(everything, emby: true);
        for (final (library, kind, limit, count) in [
          ('tv', MediaKind.show, 50, 9),
          ('mixed', MediaKind.show, 50, 2),
          // The second newest title there is a series.
          ('mixed', MediaKind.movie, 2, 2),
          ('main', MediaKind.movie, 50, 9),
        ]) {
          final items = await client.fetchNewestInLibrary(library, kind: kind, limit: limit);
          expect(items, hasLength(count), reason: '$library ${kind.id}');
          expect(items.map((i) => (i.kind, i.libraryId)).toSet(), {(kind, library)});
        }
      });

      test('Pleya Server: only the hidden library goes', () async {
        final fake = PleyaFakeServer();
        fake.addLibrary(id: 'main', title: 'Main', kind: 'shows');
        fake.addLibrary(id: 'kids', title: 'Kids', kind: 'shows');
        // The hub holds episodes, never series, and names no library.
        for (final (id, library) in [('a', 'main'), ('b', 'kids')]) {
          fake.addItem(id: id, kind: 'show', title: id, libraryId: library);
          fake.addItem(id: '$id-s1', kind: 'season', title: 'S1', parentId: id, libraryId: library, index: 1);
          fake.addItem(
            id: '$id-e1',
            kind: 'episode',
            title: 'E1',
            parentId: '$id-s1',
            libraryId: library,
            index: 1,
            durationMs: 1000,
          );
        }
        fake.hubs['recently_added']!.addAll(['a-e1', 'b-e1']);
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
          httpClientFactory: fake.asHttpClient,
        );
        addTearDown(client.close);
        manager.debugRegisterClientForTesting(client);

        expect(await series({}), unorderedEquals(['a', 'b']));
        expect(await series({'ps:kids'}), ['a']);
        expect(await series({'srv-1:kids'}), unorderedEquals(['a', 'b']));
        final perLibrary = await client.fetchNewestInLibrary('kids', kind: MediaKind.show, limit: 5);
        expect(perLibrary.map((i) => (i.id, i.libraryId)), [('b', 'kids')]);
        expect(perLibrary.single.lastContentAddedAt, isNotNull);

        fake.unreachable = true;
        final row = await service.getLatestShowsFromAllServers();
        expect(row.items, isEmpty);
        expect(row.succeededServerIds, isEmpty, reason: 'a refresh keeps the row it had');
      });

      test('Plex: only the hidden library goes, the copy elsewhere stays', () async {
        final client = PlexClient.forTesting(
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
            Map<String, Object?> title(String id, int section, [String type = 'movie']) => {
              'ratingKey': id,
              'type': type,
              'title': id,
              'addedAt': 1000,
              'guid': 'plex://$type/same',
              'librarySectionID': section,
              'originallyAvailableAt': '2026-12-01',
            };
            return switch (req.url.path) {
              '/library/recentlyAdded' => _json({
                'MediaContainer': {
                  'Metadata': [
                    title('in-kids', 2),
                    title('in-main', 1),
                    title('show-kids', 2, 'show'),
                    title('show-main', 1, 'show'),
                  ],
                },
              }),
              '/library/sections' => _json({
                'MediaContainer': {
                  'Directory': [
                    {'key': '1', 'type': 'movie', 'title': 'Main'},
                    {'key': '2', 'type': 'movie', 'title': 'Kids'},
                  ],
                },
              }),
              _ => http.Response('unexpected request', 500),
            };
          }),
        );
        addTearDown(client.close);
        manager.debugRegisterClientForTesting(client);
        service = DataAggregationService(manager, now: () => DateTime(2026, 12, 25));
        expect(await films({'plex-1:2'}), ['in-main']);
        expect(await series({'plex-1:2'}), ['show-main']);
      });
    });

    test('per-library hubs skip playback rows and fetch in bounded batches', () async {
      final captured = <Uri>[];
      var activeLatest = 0;
      var maxActiveLatest = 0;

      final client = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          captured.add(req.url);
          if (req.url.path == '/Users/user-1/Views') {
            return _json({
              'Items': [
                {'Id': 'lib-1', 'Name': 'Lib 1', 'CollectionType': 'movies'},
                {'Id': 'lib-2', 'Name': 'Lib 2', 'CollectionType': 'movies'},
                {'Id': 'lib-3', 'Name': 'Lib 3', 'CollectionType': 'tvshows'},
                {'Id': 'lib-4', 'Name': 'Lib 4', 'CollectionType': 'tvshows'},
              ],
            });
          }
          if (req.url.path == '/Users/user-1/Items/Latest') {
            activeLatest++;
            if (activeLatest > maxActiveLatest) maxActiveLatest = activeLatest;
            try {
              await Future<void>.delayed(const Duration(milliseconds: 10));
              final parentId = req.url.queryParameters['ParentId']!;
              return _json({
                'Items': [
                  {'Id': 'item-$parentId', 'Type': 'Movie', 'Name': 'Latest $parentId', 'ParentLibraryId': parentId},
                ],
              });
            } finally {
              activeLatest--;
            }
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(client.close);
      manager.debugRegisterJellyfinClientForTesting(client);

      final result = await service.getHubsFromAllServers(useGlobalHubs: false, includePlaybackHubs: false);
      final hubs = result.hubs;

      expect(result.succeededServerIds, {'srv-1'});
      expect(hubs.map((h) => h.identifier), [
        'library.lib-1.recent',
        'library.lib-2.recent',
        'library.lib-3.recent',
        'library.lib-4.recent',
      ]);
      expect(hubs.map((h) => h.items.single.id), ['item-lib-1', 'item-lib-2', 'item-lib-3', 'item-lib-4']);
      expect(maxActiveLatest, lessThanOrEqualTo(3));
      expect(captured.where((uri) => uri.path == '/UserItems/Resume' || uri.path == '/Shows/NextUp'), isEmpty);
      expect(
        captured.where((uri) => uri.path == '/Users/user-1/Items/Latest').map((uri) => uri.queryParameters['ParentId']),
        ['lib-1', 'lib-2', 'lib-3', 'lib-4'],
      );
      expect(
        captured.where((uri) => uri.path == '/Users/user-1/Items/Latest').map((uri) => uri.queryParameters['Limit']),
        everyElement(defaultHubPreviewLimit.toString()),
      );
    });

    test('global home layout falls back to per-library hubs for Jellyfin', () async {
      final captured = <Uri>[];

      final client = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          captured.add(req.url);
          if (req.url.path == '/Users/user-1/Views') {
            return _json({
              'Items': [
                {'Id': 'movies', 'Name': 'Movies', 'CollectionType': 'movies'},
                {'Id': 'shows', 'Name': 'Shows', 'CollectionType': 'tvshows'},
              ],
            });
          }
          if (req.url.path == '/Users/user-1/Items/Latest') {
            final parentId = req.url.queryParameters['ParentId'];
            return switch (parentId) {
              'movies' => _json({
                'Items': [
                  {'Id': 'movie-1', 'Type': 'Movie', 'Name': 'Latest Movie', 'ParentLibraryId': 'movies'},
                ],
              }),
              'shows' => _json({
                'Items': [
                  {'Id': 'show-1', 'Type': 'Series', 'Name': 'Latest Show', 'ParentLibraryId': 'shows'},
                ],
              }),
              _ => http.Response('mixed latest should not be requested', 500),
            };
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(client.close);
      manager.debugRegisterJellyfinClientForTesting(client);

      final result = await service.getHubsFromAllServers(useGlobalHubs: true, includePlaybackHubs: false);
      final hubs = result.hubs;

      expect(result.succeededServerIds, {'srv-1'});
      expect(hubs.map((h) => h.identifier), ['library.movies.recent', 'library.shows.recent']);
      expect(hubs.map((h) => h.items.single.id), ['movie-1', 'show-1']);
      expect(captured.where((uri) => uri.path == '/Users/user-1/Views'), hasLength(1));
      expect(
        captured.where((uri) => uri.path == '/Users/user-1/Items/Latest').map((uri) => uri.queryParameters['ParentId']),
        ['movies', 'shows'],
      );
      expect(
        captured.where((uri) => uri.path == '/Users/user-1/Items/Latest').map((uri) => uri.queryParameters['Limit']),
        everyElement(defaultHubPreviewLimit.toString()),
      );
    });

    test('Plex home layout keeps promoted hubs instead of splitting by preview libraries', () async {
      final captured = <Uri>[];

      final client = PlexClient.forTesting(
        config: PlexConfig(
          baseUrl: 'https://plex.example.com',
          token: 'token',
          clientIdentifier: 'client-id',
          product: 'Plezy',
          version: 'test',
        ),
        serverId: ServerId('plex-1'),
        serverName: 'Plex',
        promotedHubKey: '/hubs/promoted',
        httpClient: MockClient((req) async {
          captured.add(req.url);
          if (req.url.path == '/hubs/promoted') {
            return _json({
              'MediaContainer': {
                'Hub': [
                  {
                    'key': '/hubs/home/recentlyAdded?type=2',
                    'title': 'Recently Added TV',
                    'type': 'mixed',
                    'hubIdentifier': 'home.television.recent',
                    'size': 7,
                    'more': true,
                    'Metadata': [
                      for (var i = 1; i <= 7; i++)
                        {
                          'ratingKey': 'show-$i',
                          'type': 'show',
                          'title': 'Show $i',
                          'librarySectionID': i,
                          'librarySectionTitle': 'Library $i',
                        },
                    ],
                  },
                ],
              },
            });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(client.close);
      manager.debugRegisterClientForTesting(client);

      final result = await service.getHubsFromAllServers(useGlobalHubs: true, includePlaybackHubs: false);
      final hubs = result.hubs;

      expect(result.succeededServerIds, {'plex-1'});
      expect(hubs, hasLength(1));
      expect(hubs.single.title, 'Recently Added TV');
      expect(hubs.single.identifier, 'home.television.recent');
      expect(hubs.single.libraryId, isNull);
      expect(hubs.single.items, hasLength(7));
      expect(captured.map((uri) => uri.path), ['/hubs/promoted']);
      expect(captured.single.queryParameters['count'], defaultHubPreviewLimit.toString());
    });
  });

  // Fase 2 (docs/tvos-unified-experience.md hoofdstuk 27, hoofdstuk 1.1 punt 2):
  // MultiServerManager.onlineClients itself is NOT visibility-filtered — the
  // profile visibility filter lives on the manager but only MultiServerProvider
  // applied it. DataAggregationService._clientsFor() used to read onlineClients
  // directly, so a profile-hidden server's items could still reach every
  // cross-server aggregation call. This closes that gap ahead of the unified
  // fan-out (findAllByIdentity in a later phase), which must never let a
  // hidden server's items reach identity/grouping.
  group('DataAggregationService respects profile visibility', () {
    test('getMediaLibrariesFromAllServers excludes a server hidden by the active profile', () async {
      final visible = JellyfinClient.forTesting(
        connection: _connFor(serverId: 'srv-visible', baseUrl: 'https://jf-visible.example.com'),
        httpClient: MockClient((req) async {
          if (req.url.path == '/Users/user-1/Views') {
            return _json({
              'Items': [
                {'Id': 'lib-visible', 'Name': 'Visible Library', 'CollectionType': 'movies'},
              ],
            });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      final hidden = JellyfinClient.forTesting(
        connection: _connFor(serverId: 'srv-hidden', baseUrl: 'https://jf-hidden.example.com'),
        httpClient: MockClient((req) async => http.Response('server should never be called', 500)),
      );
      addTearDown(visible.close);
      addTearDown(hidden.close);
      manager.debugRegisterJellyfinClientForTesting(visible);
      manager.debugRegisterJellyfinClientForTesting(hidden);
      manager.setVisibleServerIds({'srv-visible'});

      final result = await service.getMediaLibrariesFromAllServers();

      expect(result.libraries.map((l) => l.id), ['lib-visible']);
      expect(result.succeededServerIds, {'srv-visible'});
    });

    test('an explicit serverIds restriction never re-admits a profile-hidden server', () async {
      final hidden = JellyfinClient.forTesting(
        connection: _connFor(serverId: 'srv-hidden', baseUrl: 'https://jf-hidden.example.com'),
        httpClient: MockClient((req) async => http.Response('server should never be called', 500)),
      );
      addTearDown(hidden.close);
      manager.debugRegisterJellyfinClientForTesting(hidden);
      manager.setVisibleServerIds(const {});

      final result = await service.getMediaLibrariesFromAllServers(serverIds: {'srv-hidden'});

      expect(result.libraries, isEmpty);
      expect(result.succeededServerIds, isEmpty);
    });

    test('a null visibility filter (no active restriction) still sees every online server', () async {
      final client = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          if (req.url.path == '/Users/user-1/Views') {
            return _json({
              'Items': [
                {'Id': 'lib-1', 'Name': 'Library 1', 'CollectionType': 'movies'},
              ],
            });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(client.close);
      manager.debugRegisterJellyfinClientForTesting(client);
      expect(manager.visibleServerIds, isNull);

      final result = await service.getMediaLibrariesFromAllServers();

      expect(result.succeededServerIds, {'srv-1'});
    });

    // searchAcrossServers reads MultiServerManager.onlineClients directly
    // instead of going through _clientsFor(), so it missed the fix above:
    // a profile-hidden server's items could still surface in cross-server
    // search results. Confirmed independently against an unauthorized
    // remote commit's claim (see fase-2 handoff) before writing this test.
    test('searchAcrossServers excludes a server hidden by the active profile', () async {
      final visible = PlexClient.forTesting(
        config: PlexConfig(
          baseUrl: 'https://plex-visible.example.com',
          token: 'token',
          clientIdentifier: 'client-id',
          product: 'Plezy',
          version: 'test',
        ),
        serverId: ServerId('plex-visible'),
        serverName: 'Visible',
        httpClient: MockClient((req) async {
          if (req.url.path == '/library/search') {
            return _json({
              'MediaContainer': {
                'SearchResult': [
                  {
                    'score': 100,
                    'Metadata': {'ratingKey': 'visible-movie', 'type': 'movie', 'title': 'Visible Movie'},
                  },
                ],
              },
            });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      // A 500 response alone is not a strong enough canary: searchAcrossServers
      // already contains a per-server search failure, so a hidden server that
      // gets contacted and errors would still leave the final result looking
      // correct by accident. Track requests directly instead.
      final hiddenRequests = <Uri>[];
      final hidden = PlexClient.forTesting(
        config: PlexConfig(
          baseUrl: 'https://plex-hidden.example.com',
          token: 'token',
          clientIdentifier: 'client-id',
          product: 'Plezy',
          version: 'test',
        ),
        serverId: ServerId('plex-hidden'),
        serverName: 'Hidden',
        httpClient: MockClient((req) async {
          hiddenRequests.add(req.url);
          return http.Response('server should never be called', 500);
        }),
      );
      addTearDown(visible.close);
      addTearDown(hidden.close);
      manager.debugRegisterClientForTesting(visible);
      manager.debugRegisterClientForTesting(hidden);
      manager.setVisibleServerIds({'plex-visible'});

      final result = await service.searchAcrossServers('Visible Movie');

      expect(result.items.map((i) => i.id), ['visible-movie']);
      expect(result.succeededServerIds, {'plex-visible'});
      expect(hiddenRequests, isEmpty, reason: 'a profile-hidden server must never even be asked');
    });
  });

  // _deduplicateContinueWatching calls UnifiedMediaSource.fromItem
  // unconditionally for every item once any duplicate bucket exists in the
  // batch, and that factory throws on a null/empty MediaItem.serverId (every
  // MediaItem variant's serverId is a plain nullable String, so this is a
  // real, reachable shape, not a hypothetical). Confirmed independently
  // against an unauthorized remote commit's claim (see fase-2 handoff)
  // before writing this test.
  group('DataAggregationService Continue Watching tolerates a malformed row', () {
    test('a duplicate bucket elsewhere in the batch must not crash dedup for a row missing serverId', () async {
      final good = MediaItem(
        id: 'good',
        backend: MediaBackend.plex,
        kind: MediaKind.movie,
        title: 'Shared Movie',
        year: 2020,
        serverId: 's1',
        lastViewedAt: 200,
      );
      // Shares good's bucket key (same normalized title) so
      // duplicateBuckets is non-empty and the vulnerable path runs, but its
      // own serverId is missing — the malformed row.
      final malformed = MediaItem(
        id: 'malformed',
        backend: MediaBackend.plex,
        kind: MediaKind.movie,
        title: 'Shared Movie',
        year: 2020,
        lastViewedAt: 100,
      );

      final result = await service.mergeContinueWatching(const [], [good, malformed]);

      expect(result.map((i) => i.id), ['good', 'malformed'], reason: 'both rows survive at their own recency position');
    });
  });

  group('DataAggregationService Continue Watching order', () {
    final now = DateTime.now();
    int secondsAgo(int days) => now.subtract(Duration(days: days)).millisecondsSinceEpoch ~/ 1000;

    MediaItem film(String id, int watchedDaysAgo) => MediaItem(
      id: id,
      backend: MediaBackend.plex,
      kind: MediaKind.movie,
      title: id,
      serverId: 's1',
      viewOffsetMs: 1000,
      lastViewedAt: secondsAgo(watchedDaysAgo),
      continueWatchingKind: ContinueWatchingKind.resume,
    );

    MediaItem newEpisode(String id, {required int seriesWatchedDaysAgo, required int addedDaysAgo}) => MediaItem(
      id: id,
      backend: MediaBackend.plex,
      kind: MediaKind.episode,
      title: id,
      grandparentTitle: 'Show $id',
      serverId: 's1',
      parentIndex: 2,
      index: 5,
      lastViewedAt: secondsAgo(seriesWatchedDaysAgo),
      addedAt: secondsAgo(addedDaysAgo),
      continueWatchingKind: ContinueWatchingKind.nextUp,
    );

    test('a new episode of a series left alone for months comes right after the last watched title', () async {
      final result = await service.mergeContinueWatching(const [], [
        film('older', 5),
        film('last', 1),
        newEpisode('new', seriesWatchedDaysAgo: 200, addedDaysAgo: 2),
      ]);

      expect(result.map((i) => i.id), ['last', 'new', 'older']);
    });

    test('the limit cuts after the order, not before', () async {
      final result = await service.mergeContinueWatching(const [], [
        film('last', 1),
        film('b', 5),
        film('c', 9),
        newEpisode('new', seriesWatchedDaysAgo: 200, addedDaysAgo: 2),
      ], limit: 2);

      expect(result.map((i) => i.id), ['last', 'new']);
    });
  });

  // Fase-0 baseline for Pleya Unified TV 2026 (docs/tvos-unified-experience.md
  // hoofdstuk 27): this group locks in the existing DataAggregationService
  // call-count behavior that fase 0 must not change before any
  // unified-catalog/pagination work (hoofdstuk 12) lands. It is a tripwire,
  // not a correctness test: if a later phase changes the fan-out shape (e.g.
  // batches libraries into one request, or adds a prefetch call), this test
  // goes red and forces an explicit decision instead of a silent drift in how
  // many requests Home/Libraries makes per server.
  group('DataAggregationService call-count baseline', () {
    test('call-count baseline: 5 libraries across 2 servers fetch in exactly 7 network calls', () async {
      var serverACalls = 0;
      var serverBCalls = 0;

      final clientA = JellyfinClient.forTesting(
        connection: _connFor(serverId: 'srv-a', baseUrl: 'https://jf-a.example.com'),
        httpClient: MockClient((req) async {
          serverACalls++;
          if (req.url.path == '/Users/user-1/Views') {
            return _json({
              'Items': [
                {'Id': 'lib-a1', 'Name': 'Movies A', 'CollectionType': 'movies'},
                {'Id': 'lib-a2', 'Name': 'Shows A', 'CollectionType': 'tvshows'},
              ],
            });
          }
          if (req.url.path == '/Users/user-1/Items/Latest') {
            final parentId = req.url.queryParameters['ParentId']!;
            return _json({
              'Items': [
                {'Id': 'item-$parentId', 'Type': 'Movie', 'Name': 'Latest $parentId', 'ParentLibraryId': parentId},
              ],
            });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      final clientB = JellyfinClient.forTesting(
        connection: _connFor(serverId: 'srv-b', baseUrl: 'https://jf-b.example.com'),
        httpClient: MockClient((req) async {
          serverBCalls++;
          if (req.url.path == '/Users/user-1/Views') {
            return _json({
              'Items': [
                {'Id': 'lib-b1', 'Name': 'Movies B', 'CollectionType': 'movies'},
                {'Id': 'lib-b2', 'Name': 'Shows B', 'CollectionType': 'tvshows'},
                {'Id': 'lib-b3', 'Name': 'Docs B', 'CollectionType': 'movies'},
              ],
            });
          }
          if (req.url.path == '/Users/user-1/Items/Latest') {
            final parentId = req.url.queryParameters['ParentId']!;
            return _json({
              'Items': [
                {'Id': 'item-$parentId', 'Type': 'Movie', 'Name': 'Latest $parentId', 'ParentLibraryId': parentId},
              ],
            });
          }
          return http.Response('unexpected request', 500);
        }),
      );
      addTearDown(clientA.close);
      addTearDown(clientB.close);
      manager.debugRegisterJellyfinClientForTesting(clientA);
      manager.debugRegisterJellyfinClientForTesting(clientB);

      final result = await service.getHubsFromAllServers(useGlobalHubs: false, includePlaybackHubs: false);

      expect(result.succeededServerIds, {'srv-a', 'srv-b'});
      expect(result.hubs, hasLength(5), reason: 'one hub per library across both servers');
      // Per server: 1 library-list call ("Views") + 1 "Latest" call per
      // visible library. Server A has 2 libraries (3 calls), server B has 3
      // (4 calls). This is the exact, named baseline — not a bound — so a
      // change in fan-out shape (batching, an added prefetch, a dropped
      // library-list call) shows up as a hard failure here.
      expect(serverACalls, 3, reason: '1 Views + 2 Latest for server A (2 libraries)');
      expect(serverBCalls, 4, reason: '1 Views + 3 Latest for server B (3 libraries)');
      expect(serverACalls + serverBCalls, 7, reason: 'total network calls for 5 libraries across 2 servers');
    });
  });
}

MediaItem _stubItem(String id, String title, {String serverId = 'healthy', String? libraryId}) => MediaItem(
  id: id,
  backend: MediaBackend.plex,
  kind: MediaKind.movie,
  title: title,
  serverId: serverId,
  serverName: 'Healthy',
  libraryId: libraryId,
);

/// Minimal search-only client. With [hang] it never answers, standing in for a
/// server that is marked online but silently unreachable.
class _StubSearchClient implements MediaServerClient {
  _StubSearchClient({required this.id, required this.items, this.hang = false});

  final String id;
  final List<MediaItem> items;
  final bool hang;

  @override
  ServerId get serverId => ServerId(id);

  @override
  String? get serverName => id;

  @override
  MediaBackend get backend => MediaBackend.plex;

  @override
  ServerCapabilities get capabilities => ServerCapabilities.plex;

  @override
  Future<List<MediaItem>> searchItems(String query, {int limit = 100}) {
    if (hang) return Completer<List<MediaItem>>().future;
    return Future.value(items);
  }

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
