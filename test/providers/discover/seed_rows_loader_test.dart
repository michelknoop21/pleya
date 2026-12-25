import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_hub.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_library.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/providers/discover/seed_rows_loader.dart';
import 'package:pleya/services/recommendations/personalized_rows_builder.dart';
import 'package:pleya/services/recommendations/recommendation_service.dart';

class _Client implements MediaServerClient {
  _Client(this.id);

  final String id;
  Map<String, MediaItem> itemsById = {};
  List<MediaItem> recentlyWatched = const [];
  int recentlyWatchedCalls = 0;

  @override
  ServerId get serverId => ServerId(id);

  @override
  ServerCapabilities get capabilities => ServerCapabilities.plex;

  @override
  bool get isOfflineMode => offline;

  bool offline = false;
  final Map<String, int> fetchCalls = {};
  Set<String> failing = {};

  @override
  Future<MediaItem?> fetchItem(String id, {bool useCache = true}) async {
    fetchCalls[id] = (fetchCalls[id] ?? 0) + 1;
    if (failing.contains(id)) throw StateError('offline');
    return itemsById[id];
  }

  @override
  Future<List<MediaItem>> fetchRecentlyWatched({int limit = 5}) async {
    recentlyWatchedCalls++;
    return recentlyWatched.take(limit).toList();
  }

  List<MediaLibrary> libraries = const [];
  Map<String, List<MediaItem>> relatedById = {};

  /// Runs while the related titles are on their way.
  void Function()? duringRelated;

  bool failLibraries = false;

  @override
  Future<List<MediaLibrary>> fetchLibraries() async => failLibraries ? throw StateError('offline') : libraries;

  /// Every seed gets one unwatched related title, so each seed is one row.
  @override
  Future<List<MediaHub>> fetchRelatedHubs(String id, {int count = 10}) async {
    duringRelated?.call();
    return [
      MediaHub(
        id: 'rel-$id',
        title: 'rel',
        type: 'movie',
        items: relatedById[id] ?? [_movie('$id-related', server: this.id)],
        size: 1,
        serverId: this.id,
      ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MediaItem _movie(String id, {String server = 'plex', int viewCount = 0, MediaKind kind = MediaKind.movie}) => MediaItem(
  id: id,
  backend: MediaBackend.plex,
  kind: kind,
  title: id,
  serverId: server,
  serverName: 'Server',
  viewCount: viewCount,
);

void main() {
  late AppDatabase db;
  final now = DateTime.now().millisecondsSinceEpoch;
  const day = Duration.millisecondsPerDay;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() async => db.close());

  RecommendationService service({Future<Set<String>> Function()? shared, Future<Set<String>> Function()? hidden}) =>
      RecommendationService(
        hiddenLibraryKeys: hidden,
        profileId: 'p1',
        database: db,
        titles: PersonalizedRowTitles(
          topPicks: 'Top Picks',
          becauseYouLike: (g) => 'Because you like $g',
          hiddenGems: 'Hidden Gems',
          moreWithActor: (n) => 'More with $n',
          moreFromDirector: (n) => 'More from $n',
        ),
        sharedHistoryServerIds: shared,
      );

  Future<void> play(String globalKey, {double weight = 1.0, required int at}) => db.insertMediaInteraction(
    MediaInteractionsCompanion.insert(
      profileId: 'p1',
      globalKey: globalKey,
      mediaKind: 'movie',
      eventType: weight >= 1.0 ? 'completed' : (weight < 0 ? 'skipped' : 'partial'),
      eventWeight: weight,
      occurredAt: at,
      seriesKey: const Value(null),
    ),
    profileId: 'p1',
  );

  Future<List<String?>> rowTitles(RecommendationService svc, List<_Client> clients) async {
    final byId = {for (final c in clients) c.serverId: c};
    final loaded = await SeedRowsLoader(
      recommendations: svc,
      clientFor: (id) => byId[id],
    ).load(clients: clients, alreadyShown: const {});
    return [for (final row in loaded.rows) row.title];
  }

  test('six seeds on a source that cannot seed do not starve the Plex seeds', () async {
    final plex = _Client('plex')
      ..itemsById = {
        for (final id in ['a', 'b', 'c']) id: _movie(id),
      };
    for (var i = 0; i < 6; i++) {
      await play('pleya:$i', at: now - i * 1000);
    }
    for (final (i, id) in ['a', 'b', 'c'].indexed) {
      await play('plex:$id', at: now - day - i * 1000);
    }

    expect(await rowTitles(service(), [plex]), [
      for (final id in ['a', 'b', 'c']) t.discover.becauseYouWatched(title: id),
    ]);
  });

  test('a partial that was then taken out of Continue Watching does not headline a row', () async {
    final plex = _Client('plex')..itemsById = {'film': _movie('film')};
    await play('plex:film', weight: 0.4, at: now - 2 * day);
    await play('plex:film', weight: -0.3, at: now - day);

    final titles = await rowTitles(service(), [plex]);

    expect(titles, isNot(contains(t.discover.becauseYouAreWatching(title: 'film'))));
    expect(titles, isEmpty);
  });

  test('a film whose newest row is a partial but that is watched elsewhere reads "watched"', () async {
    final plex = _Client('plex')..itemsById = {'film': _movie('film', viewCount: 1)};
    await play('plex:film', weight: 0.4, at: now - day);

    expect(await rowTitles(service(), [plex]), [t.discover.becauseYouWatched(title: 'film')]);
  });

  test('on a shared Jellyfin server the other profile\'s watched state does not rename the row', () async {
    final jf = _Client('jf')..itemsById = {'film': _movie('film', server: 'jf', viewCount: 1)};
    await play('jf:film', weight: 0.4, at: now - day);

    expect(await rowTitles(service(shared: () async => {'jf'}), [jf]), [
      t.discover.becauseYouAreWatching(title: 'film'),
    ]);
    expect(
      await rowTitles(service(shared: () async => throw StateError('registry down')), [jf]),
      [t.discover.becauseYouAreWatching(title: 'film')],
      reason: 'an unknown answer counts as shared',
    );
  });

  group('a seed whose item the server no longer has', () {
    var clock = DateTime(2026, 10, 12, 10);

    SeedRowsLoader loaderFor(RecommendationService svc, _Client plex) =>
        SeedRowsLoader(recommendations: svc, clientFor: (_) => plex, now: () => clock);

    Future<List<String?>> titles(SeedRowsLoader loader, _Client plex) async => [
      for (final row in (await loader.load(clients: [plex], alreadyShown: const {})).rows) row.title,
    ];

    setUp(() => clock = DateTime(2026, 10, 12, 10));

    test('is asked for once, and its place goes to the next seed', () async {
      final live = ['b', 'c', 'd', 'e', 'f', 'g'];
      final plex = _Client('plex')..itemsById = {for (final id in live) id: _movie(id)};
      // 'gone' is the newest; six live titles follow it, which is all six seeds.
      await play('plex:gone', at: now);
      for (final (i, id) in live.indexed) {
        await play('plex:$id', at: now - (i + 1) * 1000);
      }
      final loader = loaderFor(service(), plex);

      final first = await loader.load(clients: [plex], alreadyShown: const {});
      final second = await loader.load(clients: [plex], alreadyShown: const {});

      expect(plex.fetchCalls['gone'], 1, reason: 'the second refresh does not ask again');
      expect(
        [for (final row in first.rows) row.title],
        [
          for (final id in ['b', 'c', 'd']) t.discover.becauseYouWatched(title: id),
        ],
      );
      expect(second.rows.map((r) => r.title), first.rows.map((r) => r.title));
      // Seeds four to six feed the candidate layer; the dead one took no place.
      expect({for (final item in second.candidates) item.id}, {'e-related', 'f-related', 'g-related'});
    });

    test('is not remembered while the client is offline: a cache miss says nothing about the server', () async {
      final plex = _Client('plex')..offline = true;
      await play('plex:film', at: now);
      final loader = loaderFor(service(), plex);

      expect(await titles(loader, plex), isEmpty);
      plex
        ..offline = false
        ..itemsById = {'film': _movie('film')};
      expect(await titles(loader, plex), [t.discover.becauseYouWatched(title: 'film')]);
    });

    test('is asked again when the request itself failed', () async {
      final plex = _Client('plex')
        ..itemsById = {'film': _movie('film')}
        ..failing = {'film'};
      await play('plex:film', at: now);
      final loader = loaderFor(service(), plex);

      expect(await titles(loader, plex), isEmpty);
      plex.failing = {};
      expect(await titles(loader, plex), [t.discover.becauseYouWatched(title: 'film')]);
      expect(plex.fetchCalls['film'], 2);
    });

    test('is asked again once the memory runs out', () async {
      final plex = _Client('plex');
      await play('plex:back', at: now);
      final loader = loaderFor(service(), plex);

      expect(await titles(loader, plex), isEmpty);
      plex.itemsById = {'back': _movie('back')};
      expect(await titles(loader, plex), isEmpty, reason: 'still remembered');

      clock = clock.add(const Duration(minutes: 31));
      expect(await titles(loader, plex), [t.discover.becauseYouWatched(title: 'back')]);
    });
  });

  group('top-up from the servers', () {
    test('one log seed is topped up to three from the server list, without repeating the title', () async {
      final plex = _Client('plex')
        ..itemsById = {'log': _movie('log')}
        ..recentlyWatched = [
          _movie('log', viewCount: 1),
          _movie('s1', viewCount: 1),
          _movie('s2', viewCount: 1),
          _movie('s3', viewCount: 1),
        ];
      await play('plex:log', at: now - day);

      expect(await rowTitles(service(), [plex]), [
        for (final id in ['log', 's1', 's2']) t.discover.becauseYouWatched(title: id),
      ]);
    });

    test('three log seeds need no server call', () async {
      final plex = _Client('plex')
        ..itemsById = {
          for (final id in ['a', 'b', 'c']) id: _movie(id),
        };
      for (final (i, id) in ['a', 'b', 'c'].indexed) {
        await play('plex:$id', at: now - i * 1000);
      }

      await rowTitles(service(), [plex]);

      expect(plex.recentlyWatchedCalls, 0);
    });

    test('a Jellyfin connection shared with another profile never feeds the server path', () async {
      final plex = _Client('plex')..recentlyWatched = [_movie('mine', viewCount: 1)];
      final jf = _Client('jf')..recentlyWatched = [_movie('lenders', server: 'jf', viewCount: 1)];

      final titles = await rowTitles(service(shared: () async => {'jf'}), [plex, jf]);

      expect(titles, [t.discover.becauseYouWatched(title: 'mine')]);
      expect(jf.recentlyWatchedCalls, 0);
    });

    test('an own Jellyfin connection does feed the server path', () async {
      final jf = _Client('jf')..recentlyWatched = [_movie('own', server: 'jf', viewCount: 1)];

      expect(await rowTitles(service(shared: () async => const {}), [jf]), [
        t.discover.becauseYouWatched(title: 'own'),
      ]);
    });

    test('when the sharing check fails, the server path is left out entirely', () async {
      final plex = _Client('plex')..recentlyWatched = [_movie('mine', viewCount: 1)];

      final titles = await rowTitles(service(shared: () async => throw StateError('registry down')), [plex]);

      expect(titles, isEmpty);
      expect(plex.recentlyWatchedCalls, 0);
    });
  });

  group('libraries the profile hides (A-02 F7)', () {
    MediaItem inLibrary(String id, String? library) => _movie(id).copyWith(libraryId: library);
    _Client server() => _Client('plex')
      ..libraries = [
        for (final id in ['main', 'kids'])
          MediaLibrary(id: id, backend: MediaBackend.plex, title: id, kind: MediaKind.movie),
      ];
    Future<({List<MediaHub> rows, List<MediaItem> candidates})> load(
      _Client plex,
      Future<Set<String>> Function() hidden,
    ) => SeedRowsLoader(
      recommendations: service(hidden: hidden),
      clientFor: (_) => plex,
    ).load(clients: [plex], alreadyShown: const {});

    test('neither names a row nor fills one, from the log and from the server', () async {
      final plex = server()
        ..itemsById = {'secret': inLibrary('secret', 'kids'), 'open': inLibrary('open', 'main')}
        ..recentlyWatched = [inLibrary('secret2', 'kids'), inLibrary('open2', 'main')]
        ..relatedById = {
          'open': [inLibrary('r-kids', 'kids'), inLibrary('r-main', 'main'), inLibrary('r-unknown', null)],
          'open2': [inLibrary('r2-kids', 'kids')],
        };
      await play('plex:secret', at: now);
      await play('plex:open', at: now - 1000);

      final loaded = await load(plex, () async => {'plex:kids'});
      expect(loaded.rows.map((r) => r.title), [t.discover.becauseYouWatched(title: 'open')]);
      expect(loaded.rows.single.items.map((i) => i.id), ['r-main']);
    });

    test('hidden seeds take no slot from visible ones, in the log or in the server list', () async {
      final plex = server()
        ..itemsById = {for (var i = 0; i < 3; i++) 'log$i': inLibrary('log$i', 'kids')}
        ..recentlyWatched = [for (var i = 0; i < 3; i++) inLibrary('srv$i', 'kids'), inLibrary('open', 'main')]
        ..relatedById = {
          'open': [inLibrary('r-main', 'main')],
        };
      for (var i = 0; i < 3; i++) {
        await play('plex:log$i', at: now - i * 1000);
      }

      final loaded = await load(plex, () async => {'plex:kids'});
      expect(loaded.rows.map((r) => r.title), [t.discover.becauseYouWatched(title: 'open')]);
    });

    test('a library hidden while the related titles load is left out', () async {
      var hidden = <String>{};
      final plex = server()
        ..itemsById = {'open': inLibrary('open', 'main'), 'secret': inLibrary('secret', 'kids')}
        ..duringRelated = (() => hidden = {'plex:kids'})
        ..relatedById = {
          'open': [inLibrary('r-kids', 'kids'), inLibrary('r-main', 'main')],
          'secret': [inLibrary('s-main', 'main')],
        };
      await play('plex:open', at: now);
      await play('plex:secret', at: now - 1000);

      final loaded = await load(plex, () async => hidden);
      expect(loaded.rows.map((r) => r.title), [t.discover.becauseYouWatched(title: 'open')]);
      expect(loaded.rows.single.items.map((i) => i.id), ['r-main']);
    });

    test('a server that cannot list its libraries costs its own rows, not another server\'s', () async {
      final down = server()
        ..failLibraries = true
        ..itemsById = {'film': inLibrary('film', 'folder')};
      final up = _Client('up')..itemsById = {'fine': _movie('fine', server: 'up')};
      await play('plex:film', at: now);
      await play('up:fine', at: now - 1000);

      final loaded = await SeedRowsLoader(
        recommendations: service(hidden: () async => {'plex:kids'}),
        clientFor: (id) => id == ServerId('up') ? up : down,
      ).load(clients: [down, up], alreadyShown: const {});
      expect(loaded.rows.map((r) => r.title), [t.discover.becauseYouWatched(title: 'fine')]);
    });

    test('titles of seeds four to six do not reach the candidates either', () async {
      final plex = server()
        ..itemsById = {for (var i = 0; i < 4; i++) 's$i': inLibrary('s$i', 'main')}
        ..relatedById = {
          's3': [inLibrary('c-kids', 'kids'), inLibrary('c-main', 'main')],
        };
      for (var i = 0; i < 4; i++) {
        await play('plex:s$i', at: now - i * 1000);
      }
      final loaded = await load(plex, () async => {'plex:kids'});
      expect(loaded.candidates.map((i) => i.id), ['c-main']);
    });
  });
}
