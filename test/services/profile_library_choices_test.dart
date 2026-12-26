import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/assistant/assistant_tool_context.dart';
import 'package:pleya/assistant/assistant_tools.dart';
import 'package:pleya/assistant/assistant_trakt_services.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_identity.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_library.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/unified/canonical_media_identity.dart';
import 'package:pleya/media/unified/source_coverage_state.dart';
import 'package:pleya/media/unified/unified_media_source.dart';
import 'package:pleya/media/unified/unified_route_context.dart';
import 'package:pleya/media/watchlist_scope.dart';
import 'package:pleya/models/trakt/trakt_ids.dart';
import 'package:pleya/models/trakt/trakt_title.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/jellyfin_client.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/pleya_server_client.dart';
import 'package:pleya/services/unified_catalog/home_custom_row_loader.dart';
import 'package:pleya/services/unified_catalog/source_resolver.dart';
import 'package:pleya/services/unified_catalog/unified_title_playback.dart';
import 'package:pleya/services/unified_catalog/unified_title_discovery.dart';
import 'package:pleya/utils/external_ids.dart';
import 'package:provider/provider.dart';

import '../pleya_server/pleya_fake_server.dart';
import '../test_helpers/prefs.dart';

typedef _Title = ({String id, String name, int tmdb, List<String> libraries, int at});

/// A server whose hits name their library and not the server.
class _Unstamped implements MediaServerClient {
  @override
  ServerId get serverId => ServerId('jf');
  @override
  String get serverName => 'jf';
  @override
  MediaBackend get backend => MediaBackend.plex;

  @override
  Future<List<MediaLibrary>> fetchLibraries() async => const [
    MediaLibrary(id: 'main', backend: MediaBackend.plex, title: 'main', kind: MediaKind.movie),
    MediaLibrary(id: 'kids', backend: MediaBackend.plex, title: 'kids', kind: MediaKind.movie),
  ];

  @override
  Future<List<MediaItem>> searchItems(String query, {int limit = 100}) async => [
    for (final (id, library) in const [('m', 'main'), ('k', 'kids')])
      MediaItem(id: id, backend: MediaBackend.plex, kind: MediaKind.movie, title: id, libraryId: library),
  ];

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The titles of the Jellyfin below: id, name, TMDB number, library and
/// position in minutes. `copy-*` is one film in two libraries. No title says
/// which library it is in; `ParentId` is a folder on disk.
const List<_Title> _titles = [
  (id: 'copy-kids', name: 'Kopie', tmdb: 1, libraries: ['kids'], at: 40),
  (id: 'copy-main', name: 'Kopie', tmdb: 1, libraries: ['main'], at: 10),
  (id: 'only-kids', name: 'Alleen', tmdb: 2, libraries: ['kids'], at: 20),
  (id: 'only-mixed', name: 'Gemengd', tmdb: 3, libraries: ['mixed'], at: 0),
  (id: 'both', name: 'Gedeeld', tmdb: 4, libraries: ['main', 'more'], at: 30),
];

class _Failing extends http.BaseClient {
  _Failing(this._inner, this._fails);
  final http.Client _inner;
  final bool Function(Uri url) _fails;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      _fails(request.url) ? http.StreamedResponse(const Stream.empty(), 500) : _inner.send(request);
}

void main() {
  late AppDatabase db;
  late MultiServerManager manager;
  late DataAggregationService service;
  final asked = <Uri>[];

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    PlexApiCache.initialize(db);
    manager = MultiServerManager();
    service = DataAggregationService(manager);
    asked.clear();
  });
  tearDown(() async {
    manager.dispose();
    await db.close();
  });

  http.Response json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

  MediaLibrary library(String id, {MediaBackend backend = MediaBackend.jellyfin, String server = 'jf'}) => MediaLibrary(
    id: id,
    backend: backend,
    title: id,
    kind: id == 'mixed' ? MediaKind.unknown : MediaKind.movie,
    serverId: server,
  );
  const all = ['main', 'more', 'kids', 'mixed'];

  /// `ParentId` narrows a list, and is not looked at next to `Ids`. [cut] is a
  /// library that says it has more than it gives, [listed] what the server
  /// names, [there] what it finds by id, and [noRoomFor] a title only a list of
  /// its library has.
  JellyfinClient jellyfin({
    List<String> listed = all,
    String? noRoomFor,
    List<String> there = const [],
    bool Function(Uri url)? fails,
    bool Function(Uri url)? hangs,
    String? cut,
    String server = 'jf',
  }) {
    final client = JellyfinClient.forTesting(
      connection: JellyfinConnection(
        id: '$server/u',
        baseUrl: 'https://$server.example.com',
        serverName: 'Home',
        serverMachineId: server,
        userId: 'u',
        userName: 'user',
        accessToken: 'token',
        deviceId: 'device',
        isAdministrator: true,
        createdAt: DateTime(2026),
      ),
      httpClient: MockClient((req) async {
        asked.add(req.url);
        if (fails?.call(req.url) ?? false) return http.Response('busy', 500);
        if (hangs?.call(req.url) ?? false) return Completer<http.Response>().future;
        final query = req.url.queryParameters;
        final path = req.url.path;
        if (path.endsWith('/Views')) {
          return json({
            'Items': [
              for (final id in listed)
                {'Id': id, 'Name': id, 'Type': 'CollectionFolder', 'CollectionType': id == 'mixed' ? '' : 'movies'},
            ],
          });
        }
        Map<String, Object?> dto(_Title t) => {
          'Id': t.id,
          'Type': 'Movie',
          'Name': t.name,
          'ProductionYear': 2000,
          'ParentId': 'folder-${t.id}',
          'ProviderIds': {'Tmdb': '${t.tmdb}'},
          'RunTimeTicks': 60000000000,
          'UserData': {'Played': false, 'PlaybackPositionTicks': t.at * 600000000},
        };
        for (final t in _titles) {
          if (path.endsWith('/${t.id}')) return json(dto(t));
        }
        if (path == '/Users') {
          return json([
            {'Id': 'u', 'Name': 'user', 'Policy': <String, Object?>{}},
          ]);
        }
        if (query['Filters'] == 'IsPlayed') {
          final played = DateTime.now().subtract(const Duration(hours: 5)).toUtc().toIso8601String();
          return json({
            'Items': [
              {
                'Id': 'only-kids',
                'Name': 'Alleen',
                'Type': 'Movie',
                'UserData': {'LastPlayedDate': played},
              },
            ],
          });
        }
        if (path == '/Persons') {
          return json({
            'Items': [
              {'Id': 'actor', 'Name': 'Speler', 'Type': 'Person'},
            ],
          });
        }
        final resume = path.endsWith('Resume');
        if (path != '/Items' && !resume) return json({'Items': <Object>[], 'TotalRecordCount': 0});
        final ids = query['Ids']?.split(',');
        final libraries = [...?ids?.where(there.contains)];
        if (libraries.isNotEmpty) {
          return json({
            'Items': [
              for (final id in libraries) {'Id': id},
            ],
          });
        }
        final found = [
          for (final t in _titles)
            if ((query['ParentId'] != null || t.id != noRoomFor) &&
                (ids != null
                    ? ids.contains(t.id)
                    : query['ParentId'] == null || t.libraries.contains(query['ParentId'])) &&
                (query['SearchTerm'] == null || t.name.toLowerCase().contains(query['SearchTerm']!.toLowerCase())) &&
                (!resume || t.at > 0))
              dto(t),
        ];
        return json({'Items': found, 'TotalRecordCount': query['ParentId'] == cut && cut != null ? 500 : found.length});
      }),
    );
    addTearDown(client.close);
    manager.debugRegisterClientForTesting(client);
    return client;
  }

  int perLibrary() => asked.where((u) => u.queryParameters.containsKey('ParentId')).length;

  group('the positions of the viewer', () {
    Future<Map<String, String?>?> positions(List<String> visible, {bool Function(Uri url)? fails}) async {
      final items = await jellyfin(
        fails: fails,
      ).readCurrentUserResumePositions(visibleLibraries: [for (final id in visible) library(id)], checkCurrent: () {});
      return items == null ? null : {for (final item in items) item.id: item.libraryId};
    }

    test('are those in the libraries of the profile, with one or more of them', () async {
      expect(await positions(['main']), {'copy-main': 'main', 'both': 'main'});
      expect(await positions(['main', 'more', 'mixed']), {'copy-main': 'main', 'both': 'main'});
      expect(await positions(['mixed']), isEmpty);
    });

    test('are unknown when one library does not answer', () async {
      await expectLater(
        positions(['main', 'more'], fails: (u) => u.queryParameters['ParentId'] == 'more'),
        throwsA(anything),
      );
    });
  });

  group('the copies of a title', () {
    MediaIdentity identity(String title, int tmdb) => MediaIdentity(
      title: title,
      kind: MediaKind.movie,
      externalIds: ExternalIds(tmdb: tmdb),
    );

    Future<GroupSourceResolution> resolve(String title, int tmdb, Set<String> hidden) => SourceAllResolver(
      profileId: 'p',
      serversFor: () => eligibleSourceServers(
        expectedServerIds: const ['jf'],
        visibleServerIds: const ['jf'],
        clientFor: manager.getClient,
        isOnline: manager.isServerOnline,
        authErrorServerIds: const {},
      ),
      hiddenLibraryKeysFor: () => hidden,
      visibleTitles: service.visibleTitlesOf,
      cache: PlexApiCache.instance,
    ).resolveAllSourcesForGroup(identity(title, tmdb));

    test('are those in the libraries of the profile', () async {
      jellyfin();
      final everything = await resolve('Kopie', 1, {});
      expect(everything.items.map((i) => i.id), ['copy-kids', 'copy-main']);
      expect(perLibrary(), 0, reason: 'nothing hidden costs nothing');

      final seen = await resolve('Kopie', 1, {'jf:kids'});
      expect(seen.items.map((i) => (i.id, i.libraryId)), [('copy-main', 'main')]);
      expect(seen.coverage.isComplete, isTrue);

      final none = await resolve('Alleen', 2, {'jf:kids'});
      expect((none.items.length, none.coverage.isComplete), (0, true));
      expect((await resolve('Gedeeld', 4, {'jf:more'})).items.single.libraryId, 'main');
    });

    test('are kept apart from the answers saved before every match was placed', () async {
      jellyfin();
      await resolve('Kopie', 1, {'jf:kids'});
      final keys = [for (final row in await db.select(db.apiCache).get()) row.cacheKey];
      expect(keys.where((k) => k.contains(RegExp('w[0-9a-f]{16}'))), hasLength(1));
    });

    test('and none at all when the server does not say which libraries it has', () async {
      jellyfin(fails: (u) => u.path.endsWith('/Views'));
      final seen = await resolve('Kopie', 1, {'jf:kids'});
      expect((seen.items.length, seen.coverage.isComplete), (0, false));
    });

    test('are not called absent when the libraries do not answer', () async {
      jellyfin(fails: (u) => u.queryParameters.containsKey('ParentId'));
      final seen = await resolve('Kopie', 1, {'jf:kids'});
      expect((seen.items.length, seen.coverage.isComplete), (0, false));
    });

    test('every lookup in lib/ that hides libraries finds out where a match is', () {
      for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
        if (!file.path.endsWith('.dart') || file.path.endsWith('source_resolver.dart')) continue;
        final source = file.readAsStringSync();
        final hides = RegExp('hiddenLibraryKeys(For)?: ').allMatches(source).length;
        if (hides == 0 || !source.contains(RegExp(r'(SourceAllResolver|fanOutFindAllByIdentity)\('))) continue;
        expect(source, contains('visibleTitles: '), reason: file.path);
      }
      for (final path in [
        'lib/assistant/assistant_controller_session.dart',
        'lib/assistant/assistant_find_route.dart',
      ]) {
        expect(File(path).readAsStringSync(), contains('visibleTitles: '), reason: path);
      }
      expect(
        File('lib/services/unified_catalog/unified_title_scope.dart').readAsStringSync(),
        contains('mayStay: (item) => multiServer.aggregationService.mayStay('),
      );
    });
  });

  group('a page that was open when a library is hidden', () {
    MediaItem film(String id, {String server = 'jf', String? libraryId, int at = 0, int? viewed}) => MediaItem(
      id: id,
      backend: server == 'jf' ? MediaBackend.jellyfin : MediaBackend.plex,
      kind: MediaKind.movie,
      title: 'Kopie',
      serverId: server,
      libraryId: libraryId ?? 'folder-$id',
      durationMs: 6000000,
      viewOffsetMs: at,
      lastViewedAt: viewed,
    );

    UnifiedTitlePlayback title(List<MediaItem> items, Set<String> hidden, {MediaItem? chosen}) {
      final sources = [for (final item in items) UnifiedMediaSource.fromItem(item)];
      return UnifiedTitlePlayback(
        routeContext: UnifiedMediaRouteContext(
          groupId: 'g',
          identity: canonicalIdentityOf(items.first)!,
          sourceKey: (chosen ?? items.first).globalKey,
          titleSources: sources,
          availableSourceKeys: [for (final s in sources) s.sourceKey],
          coverage: SourceCoverageState.none,
          intent: UnifiedActivationIntent.play,
        ),
        sources: sources,
        identityProven: true,
        gate: UnifiedSourceGate(
          clientFor: manager.getClient,
          isOnline: (id) => id.value == 'plex' || manager.isServerOnline(id),
          isAuthRejected: (_) => false,
          isVisible: (_) => true,
          isOwn: (_) => true,
          hiddenLibraryKeys: () => hidden,
          isRestrictedProfile: () async => false,
          mayStay: (item) => service.mayStay(item, hidden),
        ),
      );
    }

    Future<void> known() => service.getMediaLibrariesFromAllServers();

    test('takes no position from a copy that may be in there, and writes none to it', () async {
      jellyfin();
      await known();
      final page = film('p', server: 'plex', libraryId: 'films', viewed: 1000);
      final other = film('copy-kids', at: 2400000, viewed: 900000);
      expect(title([page, other], {}).movieTarget(page).carriedResume, const Duration(minutes: 40));
      expect((await title([page, other], {}).copiesOf(page)).map((i) => i.id), ['copy-kids']);

      final hidden = title([page, other], {'jf:kids'});
      expect(hidden.movieTarget(page).carriedResume, isNull);
      expect(hidden.movieTarget(page).item.id, 'p');
      expect(await hidden.copiesOf(page), isEmpty);

      final named = title([page, film('x', server: 'plex2', libraryId: 'k', at: 2400000, viewed: 900000)], {'plex2:k'});
      expect(named.movieTarget(page).carriedResume, isNull);

      final placed = film('copy-main', libraryId: 'main', at: 2400000, viewed: 900000);
      expect(title([page, placed], {'jf:kids'}).movieTarget(page).carriedResume, const Duration(minutes: 40));
    });

    test('keeps playing what the viewer chose, wherever that is', () async {
      jellyfin();
      await known();
      final chosen = film('copy-kids', at: 2400000, viewed: 900000);
      final other = film('p', server: 'plex', libraryId: 'films', viewed: 1000);
      final target = title([chosen, other], {'jf:kids'}).movieTarget(chosen);
      expect((target.item.id, target.item.viewOffsetMs), ('copy-kids', 2400000));
    });

    test('still queues a mark for a copy on a server that is away', () async {
      jellyfin();
      await known();
      manager.updateServerStatus(ServerId('jf'), false);
      final page = film('p', server: 'plex', libraryId: 'films');
      final copies = await title([page, film('copy-main', libraryId: 'main')], {'jf:kids'}).copiesOf(page);
      expect(copies.map((i) => i.id), ['copy-main']);
    });
  });

  AssistantToolContext context(Set<String> hidden, {List<String> known = all, bool places = true}) =>
      AssistantToolContext(
        servers: manager,
        trakt: AssistantTraktServices(
          blocked: () => null,
          watchlist: () async => [
            for (final t in _titles.take(3))
              if (t.id != 'copy-kids')
                TraktTitle(
                  title: t.name,
                  year: 2000,
                  ids: TraktIds(tmdb: t.tmdb),
                  isShow: false,
                  at: '2026-10-01T00:00:00.000Z',
                ),
          ],
        ),
        insights: AssistantInsightServices(tautulliFor: (_) => null),
        catalog: AssistantCatalogServices(
          rowLoader: CatalogHomeCustomRowLoader(
            libraries: () => [for (final id in known) library(id)],
            isServerVisible: manager.isServerVisible,
            hiddenLibraryKeys: () => hidden,
            clientFor: manager.getClient,
          ),
          visibleTitles: places ? service.visibleTitlesOf : null,
          profileId: 'p',
          activeProfileId: () => 'p',
        ),
      );
  Future<Map<String, Object?>> run(
    String name,
    Map<String, Object?> args,
    Set<String> hidden, {
    List<String> known = all,
    bool places = true,
  }) async {
    final tool = assistantTools.firstWhere((t) => t.name == name);
    return ((await tool.run(context(hidden, known: known, places: places), ServerId('jf'), args))
            as AssistantToolResult)
        .data;
  }

  testWidgets('a play marks only the copies the profile sees', (tester) async {
    resetSharedPreferencesForTest();
    jellyfin();
    var hanging = false;
    jellyfin(server: 'jf2', hangs: (u) => hanging && u.queryParameters['ParentId'] == 'more');
    ['jf', 'jf2'].map(ServerId.new).forEach(manager.debugMarkAdministeredForTesting);
    final multiServer = MultiServerProvider(manager, service);
    final hidden = HiddenLibrariesProvider(profileId: 'p');
    addTearDown(multiServer.dispose);
    addTearDown(hidden.dispose);
    late BuildContext context;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<MultiServerProvider>.value(value: multiServer),
          ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hidden),
        ],
        child: Builder(
          builder: (host) {
            context = host;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    final film = MediaItem(
      id: 'copy-main',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.movie,
      title: 'Kopie',
      serverId: 'jf',
      libraryId: 'main',
    );
    Future<List<String>?> marked() => tester.runAsync(() async {
      final title = await UnifiedTitleDiscovery.of(context)!.titleOf(film);
      return [for (final copy in await title!.copiesOf(film)) copy.globalKey];
    });
    expect(await marked(), ['jf2:copy-kids', 'jf2:copy-main']);
    await tester.runAsync(() => hidden.hideLibrary('jf2:kids'));
    expect(await marked(), ['jf2:copy-main']);

    // One that hangs costs what is in there, not the copy another one gave.
    hanging = true;
    expect(await marked(), ['jf2:copy-main']);
  });

  List<Object?> ids(Map<String, Object?> data, [String key = 'items']) => [
    for (final row in (data[key]! as List).cast<Map<String, Object?>>()) row['item_id'],
  ];

  group('Big P', () {
    test('find_media finds what the profile sees', () async {
      jellyfin();
      expect(ids(await run('find_media', {'query': 'Kopie'}, {})), ['copy-kids', 'copy-main']);
      expect(perLibrary(), 0);
      expect(ids(await run('find_media', {'query': 'Kopie'}, {'jf:kids'})), ['copy-main']);
      final none = await run('find_media', {'query': 'Alleen'}, {'jf:kids'});
      expect((ids(none).length, none['partial']), (0, null));
      expect(ids(await run('find_media', {'query': 'Gemengd'}, {'jf:mixed'})), isEmpty);
    });

    test('find_media says so when it could not tell', () async {
      jellyfin(fails: (u) => u.queryParameters.containsKey('ParentId'));
      final data = await run('find_media', {'query': 'Kopie'}, {'jf:kids'});
      expect((ids(data).length, data['partial']), (0, true));
      final catalog = await run('search_catalog', {'text': 'Kopie'}, {'jf:kids'});
      expect(((catalog['results']! as List).length, catalog['partial']), (0, true));
    });

    test('search_catalog finds what the profile sees, on text and on a person', () async {
      jellyfin();
      List<Object?> titles(Map<String, Object?> data) => [
        for (final row in (data['results']! as List).cast<Map<String, Object?>>()) row['title'],
      ];
      expect(titles(await run('search_catalog', {'text': 'Alleen'}, {})), ['Alleen']);
      expect(titles(await run('search_catalog', {'text': 'Alleen'}, {'jf:kids'})), isEmpty);
      expect(titles(await run('search_catalog', {'person': 'Speler'}, {})), contains('Alleen'));
      final seen = titles(await run('search_catalog', {'person': 'Speler'}, {'jf:kids'}));
      expect(seen, containsAll(['Kopie', 'Gedeeld']));
      expect(seen, isNot(contains('Alleen')));
    });
  });

  group('Big P, with a library the app has not listed yet', () {
    Map<Object?, Object?> statuses(Map<String, Object?> data) => {
      for (final row in (data['titles']! as List).cast<Map<String, Object?>>()) row['title']: row['library_status'],
    };
    Map<String, Object?> find(String title) => {
      'candidates': [
        {'title': title, 'year': 2000},
      ],
      'variants': ['a film', 'een film'],
    };

    for (final (name, known) in [
      ('new on the server', const ['main', 'more', 'mixed']),
      ('none listed', const <String>[]),
    ]) {
      test('$name: a profile that hides nothing has all of it, and asks nothing extra', () async {
        jellyfin();
        expect(ids(await run('find_media', {'query': 'Alleen'}, {}, known: known)), ['only-kids']);
        final catalog = await run('search_catalog', {'text': 'Alleen'}, {}, known: known);
        expect(((catalog['results']! as List).length, catalog['partial']), (1, null));
        final trakt = await run('trakt_watchlist', {}, {}, known: known);
        expect(statuses(trakt), {'Kopie': 'in_library', 'Alleen': 'in_library'});
        expect(asked.where((u) => u.queryParameters.containsKey('ParentId')), isEmpty);
      });

      test('$name: a profile that hides one here hears that the answer is not complete', () async {
        jellyfin();
        const hidden = {'jf:mixed'};
        final media = await run('find_media', {'query': 'Alleen'}, hidden, known: known);
        expect((ids(media).length, media['partial']), (0, true));
        final catalog = await run('search_catalog', {'text': 'Alleen'}, hidden, known: known);
        expect(((catalog['results']! as List).length, catalog['partial']), (0, true));
        expect(statuses(await run('trakt_watchlist', {}, hidden, known: known))['Alleen'], 'not_checked');
        final found = await run('find_title', find('Alleen'), hidden, known: known);
        expect(jsonEncode(found['matches']), isNot(contains('only-kids')));
        expect(found['partial'], isTrue);
      });
    }

    test('a title that was not left out needs no such note', () async {
      jellyfin();
      final media = await run('find_media', {'query': 'Gedeeld'}, {'jf:mixed'}, known: ['main', 'more', 'mixed']);
      expect((ids(media).length, media['partial']), (1, null));
    });

    test('a title that came in from a library does not hide that another was left out', () async {
      jellyfin(noRoomFor: 'copy-main');
      final media = await run('find_media', {'query': 'Kopie'}, {'jf:mixed'}, known: ['main', 'more', 'mixed']);
      expect((ids(media).single, media['partial']), ('copy-main', true));
    });

    test('find_title waits for the choice of the profile to say that it is not complete', () async {
      jellyfin();
      final hidden = <String>{};
      final waiting = AssistantToolContext(
        servers: manager,
        catalog: AssistantCatalogServices(
          rowLoader: context(hidden, known: const []).catalog!.rowLoader,
          visibleTitles: service.visibleTitlesOf,
          hiddenLibrariesLoaded: () async {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            hidden.add('jf:kids');
          },
          profileId: 'p',
          activeProfileId: () => 'p',
        ),
      );
      final tool = assistantTools.firstWhere((t) => t.name == 'find_title');
      final result = await tool.run(waiting, ServerId('jf'), find('Alleen')) as AssistantToolResult;
      expect(result.data['partial'], isTrue);
    });

    test('nothing is answered before the choice of the profile is read', () async {
      jellyfin();
      final hidden = <String>{};
      final ctx = context(hidden);
      final waiting = AssistantToolContext(
        servers: manager,
        catalog: AssistantCatalogServices(
          rowLoader: ctx.catalog!.rowLoader,
          visibleTitles: service.visibleTitlesOf,
          hiddenLibrariesLoaded: () async => hidden.add('jf:kids'),
          profileId: 'p',
          activeProfileId: () => 'p',
        ),
      );
      final tool = assistantTools.firstWhere((t) => t.name == 'find_media');
      final result = await tool.run(waiting, ServerId('jf'), {'query': 'Alleen'}) as AssistantToolResult;
      expect(ids(result.data), isEmpty);
      expect(
        File('lib/assistant/assistant_controller_session.dart').readAsStringSync(),
        contains('hiddenLibrariesLoaded: hidden.ensureInitialized'),
      );
    });
  });

  group('the choice of the profile next to a shorter list of libraries', () {
    const visible = ['main', 'more', 'mixed'];
    for (final listed in [visible, const <String>[]]) {
      final name = listed.isEmpty ? 'empty' : 'one short';
      test('$name: Big P keeps to it', () async {
        jellyfin(listed: listed);
        const hidden = {'jf:kids'};
        for (final known in [visible, all, const <String>[]]) {
          final media = run('find_media', {'query': 'Alleen'}, hidden, known: known);
          if (listed.isEmpty) {
            await expectLater(media, throwsStateError, reason: 'nothing to look through is no answer');
          } else {
            expect(ids(await media), isEmpty);
          }
          expect((await run('search_catalog', {'text': 'Alleen'}, hidden, known: known))['results'], isEmpty);
          final trakt = await run('trakt_watchlist', {}, hidden, known: known);
          final rows = (trakt['titles']! as List).cast<Map<String, Object?>>();
          expect(rows.firstWhere((r) => r['title'] == 'Alleen')['library_status'], isNot('in_library'));
          final found = await run(
            'find_title',
            {
              'candidates': [
                {'title': 'Alleen', 'year': 2000},
              ],
              'variants': ['a film', 'een film'],
            },
            hidden,
            known: known,
          );
          expect(jsonEncode(found['matches']), isNot(contains('only-kids')));
        }
      });
    }

    test('the titles of the others stay', () async {
      jellyfin(listed: visible);
      const hidden = {'jf:kids'};
      expect(ids(await run('find_media', {'query': 'Kopie'}, hidden, known: visible)), ['copy-main']);
      expect(ids(await run('find_media', {'query': 'Gedeeld'}, hidden, known: visible)), ['both']);
      final search = await service.searchAcrossServers('e', hiddenLibraryKeys: hidden);
      expect({for (final i in search.items) i.id}, {'copy-main', 'only-mixed', 'both'});
      final deck = await service.getOnDeckFromAllServers(hiddenLibraryKeys: hidden);
      expect({for (final i in deck.items) i.id}, {'copy-main', 'both'});
    });

    test('a choice about a library that is gone costs nothing', () async {
      jellyfin(listed: visible, there: visible);
      final search = await service.searchAcrossServers('e', hiddenLibraryKeys: {'jf:gone'});
      expect({for (final i in search.items) i.id}, containsAll(['copy-main', 'only-kids', 'both']));
      expect((search.complete, perLibrary()), (true, 0));
    });

    test('a choice on another server says nothing of a library here', () async {
      jellyfin();
      final media = await run('find_media', {'query': 'Alleen'}, {'other:kids'}, known: visible);
      expect((ids(media).single, media['partial'], perLibrary()), ('only-kids', null, 0));
    });

    test('a profile that hides nothing has everything, and asks nothing extra', () async {
      jellyfin(listed: visible);
      expect(ids(await run('find_media', {'query': 'Alleen'}, {}, known: visible)), ['only-kids']);
      final deck = await service.getOnDeckFromAllServers(hiddenLibraryKeys: {});
      expect({for (final i in deck.items) i.id}, contains('only-kids'));
      expect(perLibrary(), 0);
    });
  });

  test('a hit that does not name its server counts for the one that gave it', () async {
    manager.debugRegisterClientForTesting(_Unstamped());
    expect(ids(await run('find_media', {'query': 'x'}, {'jf:kids'}, places: false)), ['m']);
  });

  group('Big P, on other questions', () {
    test('find_title opens a copy the profile sees', () async {
      jellyfin();
      Future<Map<String, Object?>> find(String title, Set<String> hidden) => run('find_title', {
        'candidates': [
          {'title': title, 'year': 2000},
        ],
        'variants': ['a film', 'een film'],
      }, hidden);
      expect(jsonEncode((await find('Alleen', {}))['matches']), contains('only-kids'));
      expect(jsonEncode((await find('Alleen', {'jf:kids'}))['matches']), isNot(contains('only-kids')));
      final both = jsonEncode((await find('Kopie', {'jf:kids'}))['matches']);
      expect(both, contains('copy-main'));
      expect(both, isNot(contains('copy-kids')));
    });

    test('trakt_watchlist says what the profile has, and what it could not check', () async {
      jellyfin();
      Future<Map<Object?, Object?>> statuses(Set<String> hidden) async => {
        for (final row in ((await run('trakt_watchlist', {}, hidden))['titles']! as List).cast<Map<String, Object?>>())
          row['title']: row['library_status'],
      };
      expect(await statuses({}), {'Kopie': 'in_library', 'Alleen': 'in_library'});
      expect(await statuses({'jf:kids'}), {'Kopie': 'in_library', 'Alleen': 'not_found_in_library'});
    });

    test('trakt_watchlist does not call a title missing when it could not tell', () async {
      jellyfin(fails: (u) => u.queryParameters.containsKey('ParentId'));
      final rows = ((await run('trakt_watchlist', {}, {'jf:kids'}))['titles']! as List).cast<Map<String, Object?>>();
      expect({for (final row in rows) row['library_status']}, {'not_checked'});
    });

    test('watch_stats opens a watched title only where the profile sees it', () async {
      jellyfin();
      final tool = assistantTools.firstWhere((t) => t.name == 'watch_stats');
      Future<String?> opens(Set<String> hidden) async {
        final result = await tool.run(context(hidden), ServerId('jf'), {'scope': 'period', 'days': 7});
        final stats = (result as AssistantToolResult).display! as AssistantWatchStats;
        expect(stats.titles.single.title, 'Alleen');
        return stats.titles.single.target?.item.id;
      }

      expect(await opens({}), 'only-kids');
      expect(await opens({'jf:kids'}), isNull);
    });
  });

  test('a server that says too little about one library gives no positions at all', () async {
    final positions = await jellyfin(
      cut: 'more',
    ).readCurrentUserResumePositions(visibleLibraries: [library('main'), library('more')], checkCurrent: () {});
    expect(positions, isNull);
  });

  test('the newest titles of a Pleya Server are not called empty when it does not answer', () async {
    final fake = PleyaFakeServer();
    for (final id in ['main', 'kids']) {
      fake.addLibrary(id: id, title: id, kind: 'movies');
    }
    fake.addItem(id: 'a', kind: 'movie', title: 'Film', libraryId: 'main', year: 2026);
    var down = false;
    final client = PleyaServerClient.create(
      PleyaServerConnection(
        id: 'pleyaServer.ps',
        baseUrl: 'http://ps.lan:8832',
        serverId: 'ps',
        serverName: 'ps',
        userName: 'user',
        refreshToken: 'rt-1',
        createdAt: DateTime(2026),
      ),
      httpClientFactory: () => _Failing(fake.asHttpClient(), (url) => down && url.path.contains('/hubs/')),
    );
    addTearDown(client.close);
    manager.debugRegisterClientForTesting(client);
    Future<OnDeckAggregationResult> newest() => service.getLatestMoviesFromAllServers(hiddenLibraryKeys: {'ps:kids'});
    expect((await newest()).succeededServerIds, {'ps'});
    down = true;
    final result = await newest();
    expect((result.items.length, result.succeededServerIds.length), (0, 0));
  });

  test('the scope of a saved list reads back for every kind of server', () {
    for (final backend in MediaBackend.values) {
      final scope = WatchlistScopeId(profileId: 'p', backend: backend, accountId: 'a', userId: 'u');
      expect(WatchlistScopeId.fromJson(scope.toJson()), scope);
    }
    expect(WatchlistScopeId.fromJson({'profileId': 'p', 'backend': 'x', 'accountId': 'a', 'userId': 'u'}), isNull);
  });
}
