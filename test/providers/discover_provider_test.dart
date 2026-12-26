import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';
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
import 'package:pleya/providers/continue_watching_hidden_provider.dart';
import 'package:pleya/providers/discover_provider.dart';
import 'package:pleya/providers/discover_refresh_policy.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/providers/libraries_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/services/api_cache.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/discover_snapshot.dart';
import 'package:pleya/services/local_folder_client.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/recommendations/library_visibility.dart';
import 'package:pleya/services/recommendations/personalized_rows_builder.dart';
import 'package:pleya/services/recommendations/recommendation_service.dart';
import 'package:pleya/services/recommendations/tautulli_history_importer.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/system_shelf_service.dart';
import 'package:pleya/services/top_shelf_images.dart';
import 'package:pleya/utils/app_logger.dart';
import 'package:pleya/utils/watch_state_notifier.dart';

import '../test_helpers/prefs.dart';

MediaItem _item(String id, {String? parentId, String serverId = 'server_1', MediaKind kind = MediaKind.episode}) =>
    MediaItem(
      id: id,
      backend: MediaBackend.plex,
      kind: kind,
      title: id,
      serverId: serverId,
      serverName: 'Server',
      parentId: parentId,
    );

MediaHub _hub(
  String id, {
  String? identifier,
  String? libraryId,
  List<MediaItem>? items,
  String serverId = 'server_1',
}) => MediaHub(
  id: id,
  title: id,
  type: 'movie',
  identifier: identifier,
  items: items ?? [_item('$id-item', serverId: serverId)],
  size: 1,
  libraryId: libraryId,
  serverId: serverId,
);

/// Counting fake — the provider's fetch-cost policy is the contract under
/// test: a watch event must cost exactly one on-deck call and zero hub
/// refetches, an order change zero calls, a hidden-set change one full pass.
class _FakeAggregationService extends DataAggregationService {
  _FakeAggregationService(super.serverManager);

  int onDeckCalls = 0;
  final remembered = <String>{};

  @override
  void rememberPlaces(Iterable<MediaItem> items) => remembered.addAll([for (final item in items) item.id]);
  int hubCalls = 0;
  Set<String>? lastOnDeckServerIds;
  Set<String>? lastHubsServerIds;
  Set<String>? onDeckSucceededServerIds;
  Set<String>? hubSucceededServerIds;
  List<MediaItem> Function() onDeckResult = () => const [];

  /// Holds an answer back after its content is settled.
  Future<void> Function()? onDeckGate;
  List<MediaHub> Function() hubsResult = () => const [];

  @override
  Future<OnDeckAggregationResult> getOnDeckFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    Set<String>? serverIds,
  }) async {
    onDeckCalls++;
    lastOnDeckServerIds = serverIds;
    final items = onDeckResult();
    await onDeckGate?.call();
    return (
      items: limit != null && items.length > limit ? items.sublist(0, limit) : items,
      succeededServerIds: onDeckSucceededServerIds ?? serverIds ?? const {'server_1'},
    );
  }

  /// Null asks the servers, as the real one does.
  List<MediaItem>? latestMovies;

  @override
  Future<OnDeckAggregationResult> getLatestMoviesFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    Set<String>? serverIds,
  }) async => latestMovies == null
      ? await super.getLatestMoviesFromAllServers(
          limit: limit,
          hiddenLibraryKeys: hiddenLibraryKeys,
          serverIds: serverIds,
        )
      : (items: latestMovies!, succeededServerIds: const {'server_1'});

  @override
  Future<HubAggregationResult> getHubsFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    bool useGlobalHubs = true,
    bool includePlaybackHubs = true,
    Set<String>? serverIds,
  }) async {
    hubCalls++;
    lastHubsServerIds = serverIds;
    return (hubs: hubsResult(), succeededServerIds: hubSucceededServerIds ?? serverIds ?? const {'server_1'});
  }

  /// Holds the "Recent toegevoegde series" fetch until completed.
  Completer<void>? latestShowsGate;

  /// Null asks the servers, as the real one does.
  OnDeckAggregationResult? latestShows;

  @override
  Future<OnDeckAggregationResult> getLatestShowsFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    Set<String>? serverIds,
  }) async {
    await latestShowsGate?.future;
    if (latestShows case final result?) return result;
    return super.getLatestShowsFromAllServers(limit: limit, hiddenLibraryKeys: hiddenLibraryKeys, serverIds: serverIds);
  }
}

/// `hideLibrary` changes the set, saves it, and only then tells its listeners.
/// This one stops in between.
class _SlowSaveHiddenLibraries extends HiddenLibrariesProvider {
  Set<String> _keys = const {};

  @override
  Set<String> get hiddenLibraryKeys => _keys;

  void changeWithoutTelling(Set<String> keys) => _keys = keys;
  void tell() => notifyListeners();
}

/// Knows its keys only once [read] completes.
class _LateHiddenLibraries extends HiddenLibrariesProvider {
  _LateHiddenLibraries(this._stored);
  final Set<String> _stored;
  final read = Completer<void>();

  @override
  Set<String> get hiddenLibraryKeys => read.isCompleted ? _stored : const {};

  @override
  Future<void> ensureInitialized() => read.future;
}

/// Counts how often the feed asks for personalized rows and what the imported
/// history sync answered, so the "no new data, no extra work" contract is
/// measured rather than assumed.
class _FakeRecommendationService implements RecommendationService {
  _FakeRecommendationService({this.syncResult = false});

  bool syncResult;
  int buildCalls = 0;
  int syncCalls = 0;
  List<RecommendationSeed> seeds = const [];
  List<MediaHub> rows = const [];
  List<MediaItem> lastHubItems = const [];
  Set<String> lastExcludeKeys = const {};

  @override
  String get profileId => 'p1';

  @override
  Future<List<RecommendationSeed>> recentSeeds({int limit = 6, Set<String>? serverIds, int? nowMs}) async =>
      seeds.where((s) => serverIds == null || serverIds.contains(s.globalKey.split(':').first)).take(limit).toList();

  @override
  Future<List<MediaHub>> buildRows(
    List<MediaServerClient> clients, {
    List<MediaItem> hubItems = const [],
    Set<String> excludeKeys = const {},
    int? nowMs,
  }) async {
    buildCalls++;
    lastHubItems = hubItems;
    lastExcludeKeys = excludeKeys;
    return rows;
  }

  @override
  Future<bool> syncImportedHistory() async {
    syncCalls++;
    return syncResult;
  }

  @override
  void invalidateCandidates() {}

  @override
  Future<Set<String>> sharedHistoryServerIds() async => const {};

  @override
  Future<ProfileLibraryFilter> libraryFilter(List<MediaServerClient> clients) async =>
      ProfileLibraryFilter(hiddenKeys: const {}, listings: const {});

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The real service, with only the row build counted. Used where the point is
/// the service's own hydration logic rather than the feed's arithmetic.
class _CountingRecommendationService extends RecommendationService {
  _CountingRecommendationService({
    required AppDatabase database,
    required Set<String> Function() enabledImportServerIds,
    required Future<void> Function() importSourcesReady,
    required TautulliImporterFactory importerFactory,
  }) : super(
         profileId: 'p1',
         database: database,
         titles: PersonalizedRowTitles(
           topPicks: 'Top Picks',
           becauseYouLike: (g) => 'Because you like $g',
           hiddenGems: 'Hidden Gems',
           moreWithActor: (n) => 'More with $n',
           moreFromDirector: (n) => 'More from $n',
         ),
         enabledImportServerIds: enabledImportServerIds,
         importSourcesReady: importSourcesReady,
         importerFactory: importerFactory,
       );

  int buildCalls = 0;

  @override
  Future<List<MediaHub>> buildRows(
    List<MediaServerClient> clients, {
    List<MediaItem> hubItems = const [],
    Set<String> excludeKeys = const {},
    int? nowMs,
  }) {
    buildCalls++;
    return super.buildRows(clients, hubItems: hubItems, excludeKeys: excludeKeys, nowMs: nowMs);
  }
}

class _CountingImporter implements TautulliHistoryImporter {
  int syncs = 0;

  @override
  Future<TautulliImportOutcome?> sync() async {
    syncs++;
    // A warm profile: everything is already stored, so nothing is new. The
    // rebuild has to happen anyway, because the rows were scored without it.
    return const TautulliImportOutcome(fetched: 3, deduplicated: 3);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeClient implements MediaServerClient {
  _FakeClient({this.id = 'server_1'});

  final String id;
  MediaItem? itemResult;
  Map<String, MediaItem> itemsById = {};
  final List<String> fetchedIds = [];
  List<MediaItem> recentlyWatched = const [];
  List<MediaItem> recentlyAddedShows = const [];
  List<MediaLibrary> libraries = const [];
  Map<String, List<MediaHub>> relatedByItem = const {};
  Set<String> relatedFailsFor = const {};
  final List<String> relatedFetchedIds = [];
  ServerCapabilities caps = ServerCapabilities.plex;
  String Function(String? path)? thumbnail;

  @override
  String thumbnailUrl(String? path, {int? width, int? height}) => thumbnail?.call(path) ?? '';

  @override
  ServerId get serverId => ServerId(id);

  @override
  String? get serverName => 'Server';

  @override
  MediaBackend get backend => MediaBackend.plex;

  @override
  ServerCapabilities get capabilities => caps;

  @override
  Future<MediaItem?> fetchItem(String id, {bool useCache = true}) async {
    fetchedIds.add(id);
    return itemsById[id] ?? itemResult;
  }

  @override
  Future<List<MediaItem>> fetchRecentlyWatched({int limit = 5}) async => recentlyWatched.take(limit).toList();

  @override
  Future<List<MediaHub>> fetchRelatedHubs(String id, {int count = 10}) async {
    relatedFetchedIds.add(id);
    if (relatedFailsFor.contains(id)) throw Exception('related hubs failed for $id');
    return relatedByItem[id] ?? const [];
  }

  // Catalogue calls the candidate pool and the latest-shows row make; empty so
  // the test output carries no NoSuchMethodError noise.
  @override
  Future<List<MediaLibrary>> fetchLibraries() async => libraries;

  @override
  Future<List<MediaItem>> fetchRecentlyAdded({int limit = 50}) async => const [];

  @override
  Future<List<MediaItem>> fetchRecentlyAddedShows({int limit = 50, Set<String>? hiddenLibraryKeys}) async =>
      recentlyAddedShows.take(limit).toList();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeClient client;
  late _FakeAggregationService aggregation;
  late MultiServerProvider multiServer;
  late HiddenLibrariesProvider hiddenLibraries;
  late LibrariesProvider libraries;
  late DiscoverProvider provider;
  bool isBinding = false;
  late DateTime clock;

  // The provider logs expected failures (no ApiCache in tests, the empty
  // aggregation paths); keep the test output to test results.
  late Logger previousLogger;
  setUpAll(() {
    previousLogger = appLogger;
    appLogger = Logger(level: Level.off);
  });
  tearDownAll(() => appLogger = previousLogger);

  setUp(() async {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    await SettingsService.getInstance();
    isBinding = false;
    clock = DateTime(2026, 9, 24, 12);

    client = _FakeClient();
    final manager = MultiServerManager()..debugRegisterClientForTesting(client);
    aggregation = _FakeAggregationService(manager);
    multiServer = MultiServerProvider(manager, aggregation);
    hiddenLibraries = HiddenLibrariesProvider();
    libraries = LibrariesProvider();
    provider = DiscoverProvider(
      multiServer,
      hiddenLibraries,
      libraries,
      isProfileBinding: () => isBinding,
      now: () => clock,
    );
  });

  test('updateItem refetches from the server that owns the item, not the first id match', () async {
    // A backend item id is unique per server: two Plex servers both number
    // their rating keys from 1. Resolving the owner by scanning for a bare id
    // match picks whichever list holds that id first, so finishing a film on
    // one server refetched an unrelated title from the other and swapped it
    // into the row — wrong title, wrong artwork, wrong route on the next
    // Select.
    final other = _FakeClient(id: 'server_2');
    multiServer.serverManager.debugRegisterClientForTesting(other);
    client.itemResult = _item('12345', serverId: 'server_1').copyWith(title: 'the right film, refreshed');
    other.itemResult = _item('12345', serverId: 'server_2').copyWith(title: 'an unrelated film');

    // server_2's copy is listed first, so a bare-id scan resolves to it.
    aggregation.onDeckResult = () => [
      _item('12345', serverId: 'server_2').copyWith(title: 'an unrelated film'),
      _item('12345', serverId: 'server_1').copyWith(title: 'the right film'),
    ];
    await provider.load();

    await provider.updateItem('12345', serverId: 'server_1');

    expect(client.fetchedIds, ['12345'], reason: 'the owning server is the one asked');
    expect(other.fetchedIds, isEmpty, reason: 'the other server holds a different title under the same id');
    expect(provider.onDeck.map((i) => (i.serverId, i.title)), [
      ('server_2', 'an unrelated film'),
      ('server_1', 'the right film, refreshed'),
    ]);
  });

  tearDown(() {
    provider.dispose();
    libraries.dispose();
    hiddenLibraries.dispose();
    multiServer.dispose();
  });

  test('load publishes on-deck and hubs; concurrent calls coalesce', () async {
    aggregation.onDeckResult = () => [_item('a')];
    aggregation.hubsResult = () => [_hub('hub-1')];

    // Three synchronous calls: one in-flight pass plus at most one trailing
    // pass (a request arriving mid-load must observe its own fresh fetch).
    await Future.wait([provider.load(), provider.load(), provider.load()]);

    expect(provider.onDeck.map((i) => i.id), ['a']);
    expect(provider.hubs.map((h) => h.id), ['hub-1']);
    expect(provider.isLoading, isFalse);
    expect(provider.areHubsLoading, isFalse);
    expect(provider.errorMessage, isNull);
    expect(aggregation.onDeckCalls, 2);
    expect(aggregation.hubCalls, 2);
  });

  test('hubs are published without waiting for the recently added series', () async {
    aggregation.onDeckResult = () => [_item('a')];
    aggregation.hubsResult = () => [_hub('hub-1')];
    final gate = aggregation.latestShowsGate = Completer<void>();

    var done = false;
    final load = provider.load().then((_) => done = true);
    for (var i = 0; i < 20 && provider.areHubsLoading; i++) {
      await Future<void>.delayed(Duration.zero);
    }

    expect(provider.areHubsLoading, isFalse, reason: 'a slow series row must not hold every other row back');
    expect(provider.hubs.map((h) => h.id), contains('hub-1'));
    expect(done, isFalse, reason: 'the pass itself still waits for the row');

    gate.complete();
    await load;
    expect(done, isTrue);
  });

  test('a pass that fails still waits for its series row, so it cannot land after a newer pass', () async {
    // The first fetch the pass awaits fails, so it ends in its error path.
    aggregation.onDeckResult = () => throw Exception('server down');
    final gate = aggregation.latestShowsGate = Completer<void>();

    var done = false;
    final load = provider.load().then((_) => done = true);
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(done, isFalse);

    gate.complete();
    await load;
    expect(done, isTrue);
  });

  test('isRefreshing brackets a pass and notifies on both edges', () async {
    // The clear happens in a whenComplete, i.e. after the pass's own last
    // notify — miss the trailing notify and a finished refresh keeps showing
    // as running until something unrelated rebuilds.
    final transitions = <bool>[];
    provider.addListener(() {
      if (transitions.isEmpty || transitions.last != provider.isRefreshing) transitions.add(provider.isRefreshing);
    });

    expect(provider.isRefreshing, isFalse);
    final pass = provider.load();
    expect(provider.isRefreshing, isTrue);

    await pass;
    expect(provider.isRefreshing, isFalse);

    await pumpEventQueue();
    expect(transitions, [true, false]);
  });

  test('a refresh with content on screen is refreshing but not loading', () async {
    aggregation.onDeckResult = () => [_item('a')];
    aggregation.hubsResult = () => [_hub('hub-1')];
    await provider.load();

    final second = provider.load();
    expect(provider.isRefreshing, isTrue);
    // Deliberate: the rows stay put instead of flipping to a skeleton, which
    // is exactly why the refresh action needs its own signal.
    expect(provider.isLoading, isFalse);
    expect(provider.areHubsLoading, isFalse);

    await second;
    expect(provider.isRefreshing, isFalse);
  });

  test('keeps the whole list, shows the first 20 and counts all of it', () async {
    aggregation.onDeckResult = () => [for (var i = 0; i < 30; i++) _item('item-$i')];

    await provider.load();

    expect(provider.onDeck, hasLength(DiscoverProvider.continueWatchingPreviewLimit));
    expect(provider.continueWatchingCount, 30);
    expect(provider.allContinueWatching, hasLength(30));
    expect(await provider.loadAllContinueWatching(), hasLength(30), reason: 'from memory, no second fetch');
  });

  test('a removal past the row still reaches the provider (DEC-144 fase 2)', () async {
    aggregation.onDeckResult = () => [for (var i = 0; i < 25; i++) _item('item-$i')];
    await provider.load();

    WatchStateNotifier().notifyRemovedFromContinueWatching(item: _item('item-23'));
    await pumpEventQueue();

    expect(provider.allContinueWatching.map((i) => i.id), isNot(contains('item-23')));
    expect(provider.continueWatchingCount, 24);
  });

  group('hidden on this device (DEC-144 fase 3)', () {
    late ContinueWatchingHiddenProvider hidden;
    late DiscoverProvider subject;
    Set<String> pending = {};

    setUp(() async {
      pending = {};
      hidden = ContinueWatchingHiddenProvider();
      await hidden.ensureInitialized();
      subject = DiscoverProvider(
        multiServer,
        hiddenLibraries,
        libraries,
        isProfileBinding: () => isBinding,
        hiddenContinueWatching: hidden,
        pendingContinueWatchingRemovalKeys: () async => pending,
      );
      aggregation.onDeckResult = () => [_item('ep-1'), _item('ep-2')];
    });

    tearDown(() {
      subject.dispose();
      hidden.dispose();
    });

    test('a hidden title is filtered out of every fetch, and stays out after a refetch', () async {
      await hidden.hide(_item('ep-1'));
      await subject.load();
      expect(subject.allContinueWatching.map((i) => i.id), ['ep-2']);

      await subject.refreshContinueWatching();
      expect(subject.allContinueWatching.map((i) => i.id), ['ep-2'], reason: 'the server never stops listing it');
    });

    test('hiding drops the card at once, without waiting for a fetch', () async {
      await subject.load();
      final callsBefore = aggregation.onDeckCalls;
      await hidden.hide(_item('ep-1'));
      expect(subject.allContinueWatching.map((i) => i.id), ['ep-2']);
      expect(aggregation.onDeckCalls, callsBefore);
    });

    test('restore brings the title back', () async {
      await hidden.hide(_item('ep-1'));
      await subject.load();

      await hidden.restore(_item('ep-1').globalKey);
      await pumpEventQueue();

      expect(subject.allContinueWatching.map((i) => i.id), ['ep-1', 'ep-2']);
    });

    test('a removal through the menu on a hidden title does not resurface it on restore of another', () async {
      await subject.load();
      await hidden.hide(_item('ep-1'));
      WatchStateNotifier().notifyRemovedFromContinueWatching(item: _item('ep-1'));
      await pumpEventQueue();
      expect(subject.allContinueWatching.map((i) => i.id), ['ep-2']);

      await hidden.restore(_item('ep-1').globalKey);
      await pumpEventQueue();
      expect(subject.allContinueWatching.map((i) => i.id), [
        'ep-1',
        'ep-2',
      ], reason: 'the suppression lifts with the hide');
    });

    test('playing a hidden title again puts it back by itself', () async {
      await hidden.hide(_item('ep-1'));
      await subject.load();

      WatchStateNotifier().notifyProgress(item: _item('ep-1'), viewOffset: 1000, duration: 100000);
      await pumpEventQueue();

      expect(hidden.count, 0);
      expect(subject.allContinueWatching.map((i) => i.id), ['ep-1', 'ep-2']);
    });

    test('a removal still queued for its server keeps the card away after a restart', () async {
      pending = {_item('ep-2').globalKey};
      await subject.load();
      expect(subject.allContinueWatching.map((i) => i.id), ['ep-1']);
    });

    test('and survives its server being unreachable, then reconnecting before the replay', () async {
      pending = {_item('ep-2').globalKey};
      // The server that owns ep-2 does not answer the first fetch at all.
      aggregation.onDeckResult = () => [_item('ep-1')];
      await subject.load();
      expect(subject.allContinueWatching.map((i) => i.id), ['ep-1']);

      // It reconnects and lists the title again; the removal is still queued.
      aggregation.onDeckResult = () => [_item('ep-1'), _item('ep-2')];
      await subject.refreshContinueWatching();
      expect(subject.allContinueWatching.map((i) => i.id), ['ep-1'], reason: 'the queue row is still there');

      // The replay lands: the row is gone and so is the title on the server.
      pending = {};
      aggregation.onDeckResult = () => [_item('ep-1')];
      await subject.refreshContinueWatching();
      expect(subject.allContinueWatching.map((i) => i.id), ['ep-1']);
    });
  });

  test('filters playback-progress hubs that duplicate the continue watching row', () async {
    aggregation.hubsResult = () => [
      _hub('keep'),
      _hub('cw', identifier: 'home.continue'),
      _hub('od', identifier: 'home.ondeck'),
      _hub('nu', identifier: 'home.nextup'),
    ];

    await provider.load();

    expect(provider.hubs.map((h) => h.id), ['keep']);
  });

  test('a running play refetches Verder kijken on its first and last report, not on each one', () async {
    aggregation.onDeckResult = () => [_item('ep-1')];
    await provider.load();
    final before = aggregation.onDeckCalls;

    Future<void> report(int offset, {bool isFinal = false}) async {
      WatchStateNotifier().notifyProgress(item: _item('ep-1'), viewOffset: offset, duration: 100000, isFinal: isFinal);
      await pumpEventQueue();
    }

    for (final offset in [1000, 2000, 3000, 4000]) {
      await report(offset);
    }
    expect(aggregation.onDeckCalls - before, 1, reason: 'the start of the play');
    await report(5000, isFinal: true);
    expect(aggregation.onDeckCalls - before, 2, reason: 'the end of the play');
  });

  test('watch event refreshes continue watching with one call and zero hub refetches', () async {
    aggregation.onDeckResult = () => [_item('ep-1', parentId: 'season-1')];
    aggregation.hubsResult = () => [_hub('hub-1')];
    await provider.load();
    final onDeckCallsBefore = aggregation.onDeckCalls;
    final hubCallsBefore = aggregation.hubCalls;

    WatchStateNotifier().notifyWatched(item: _item('ep-1', parentId: 'season-1'));
    await pumpEventQueue();

    expect(aggregation.onDeckCalls, onDeckCallsBefore + 1);
    expect(aggregation.hubCalls, hubCallsBefore);
  });

  test('a season marked episode by episode is one refresh, after the last one', () async {
    aggregation.onDeckResult = () => [_item('ep-1', parentId: 'season-1')];
    await provider.load();
    final before = aggregation.onDeckCalls;
    void mark(int n, {required bool watched, required bool moreToCome}) => WatchStateNotifier().notifyWatched(
      item: _item('ep-$n', parentId: 'season-1'),
      isNowWatched: watched,
      isCopy: true,
      moreToCome: moreToCome,
    );

    for (final (round, watched) in [true, false].indexed) {
      for (var n = 1; n <= 24; n++) {
        mark(n, watched: watched, moreToCome: true);
        await pumpEventQueue();
      }
      expect(aggregation.onDeckCalls, before + round);

      aggregation.onDeckResult = () => [_item('after-$round', parentId: 'season-1')];
      mark(24, watched: watched, moreToCome: false);
      await pumpEventQueue();
      expect(aggregation.onDeckCalls, before + round + 1);
      expect(provider.onDeck.single.id, 'after-$round');
    }
  });

  test('a refresh that answers late does not undo a newer one', () async {
    aggregation.onDeckResult = () => [_item('ep-1', parentId: 'season-1')];
    await provider.load();
    final slow = Completer<void>();
    aggregation.onDeckGate = () => slow.future;
    aggregation.onDeckResult = () => [_item('old')];
    final older = provider.refreshContinueWatching();
    await pumpEventQueue();
    aggregation.onDeckGate = null;
    aggregation.onDeckResult = () => [_item('new')];

    await provider.refreshContinueWatching();
    slow.complete();
    await older;

    expect(provider.onDeck.single.id, 'new');
  });

  test('removal event drops the row immediately, then refreshes in background', () async {
    aggregation.onDeckResult = () => [_item('ep-1'), _item('ep-2')];
    await provider.load();

    var sawImmediateRemoval = false;
    provider.addListener(() {
      if (provider.onDeck.length == 1 && provider.onDeck.single.id == 'ep-2') {
        sawImmediateRemoval = true;
      }
    });
    aggregation.onDeckResult = () => [_item('ep-2')];

    WatchStateNotifier().notifyRemovedFromContinueWatching(item: _item('ep-1'));
    await pumpEventQueue();

    expect(sawImmediateRemoval, isTrue);
    expect(provider.onDeck.map((i) => i.id), ['ep-2']);
  });

  test('G10: a removed row does not come back while the server still lists it', () async {
    // Hoofdstuk 13.4 point 6, and the case the queue exists for: a membership
    // whose removal is still queued keeps being listed by its server until
    // the replay lands. Dropping the row without suppressing it would put the
    // card back on the very next refresh.
    aggregation.onDeckResult = () => [_item('ep-1'), _item('ep-2')];
    await provider.load();

    WatchStateNotifier().notifyRemovedFromContinueWatching(item: _item('ep-1'));
    await pumpEventQueue();
    expect(provider.onDeck.map((i) => i.id), ['ep-2']);

    // The server has not processed the removal yet and still returns it.
    await provider.refreshContinueWatching();
    await pumpEventQueue();

    expect(provider.onDeck.map((i) => i.id), ['ep-2']);
  });

  test('G10: the suppression lifts once the server stops listing the row', () async {
    aggregation.onDeckResult = () => [_item('ep-1'), _item('ep-2')];
    await provider.load();

    WatchStateNotifier().notifyRemovedFromContinueWatching(item: _item('ep-1'));
    await pumpEventQueue();

    // The removal landed server-side, so the row is gone from the answer …
    aggregation.onDeckResult = () => [_item('ep-2')];
    await provider.refreshContinueWatching();

    // … and a genuine rewatch afterwards must be able to bring it back.
    aggregation.onDeckResult = () => [_item('ep-1'), _item('ep-2')];
    await provider.refreshContinueWatching();

    expect(provider.onDeck.map((i) => i.id), ['ep-1', 'ep-2']);
  });

  test('watched movie leaves the row immediately and a stale refetch cannot bring it back', () async {
    final movie = _item('movie-1', kind: MediaKind.movie);
    // The refetch keeps returning the movie (scrobble race on the server).
    aggregation.onDeckResult = () => [movie, _item('ep-1')];
    await provider.load();

    WatchStateNotifier().notifyWatched(item: movie);
    await pumpEventQueue();

    expect(provider.onDeck.map((i) => i.id), ['ep-1']);
  });

  test('watched episode keeps the series row for the refetch to advance', () async {
    aggregation.onDeckResult = () => [_item('ep-1')];
    await provider.load();

    WatchStateNotifier().notifyWatched(item: _item('ep-1'));
    await pumpEventQueue();

    expect(provider.onDeck.map((i) => i.id), ['ep-1']);
  });

  test('restarting a watched movie lifts the suppression', () async {
    final movie = _item('movie-1', kind: MediaKind.movie);
    aggregation.onDeckResult = () => [movie];
    await provider.load();

    WatchStateNotifier().notifyWatched(item: movie);
    await pumpEventQueue();
    expect(provider.onDeck, isEmpty);

    WatchStateNotifier().notifyProgress(item: movie, viewOffset: 60000, duration: 7200000);
    await pumpEventQueue();

    expect(provider.onDeck.map((i) => i.id), ['movie-1']);
  });

  test('library order change re-sorts hubs without any refetch', () async {
    aggregation.hubsResult = () => [_hub('hub-lib2', libraryId: 'lib-2'), _hub('hub-lib1', libraryId: 'lib-1')];
    await provider.load();
    expect(provider.hubs.map((h) => h.id), ['hub-lib2', 'hub-lib1']);
    final hubCallsBefore = aggregation.hubCalls;

    MediaLibrary lib(String id) => MediaLibrary(id: id, backend: MediaBackend.plex, title: id, serverId: 'server_1');
    await libraries.updateLibraryOrder([lib('lib-1'), lib('lib-2')]);
    await pumpEventQueue();

    expect(provider.hubs.map((h) => h.id), ['hub-lib1', 'hub-lib2']);
    expect(aggregation.hubCalls, hubCallsBefore);
  });

  test('hidden-library change triggers exactly one full reload', () async {
    await provider.load();
    final onDeckCallsBefore = aggregation.onDeckCalls;
    final hubCallsBefore = aggregation.hubCalls;

    await hiddenLibraries.hideLibrary('server_1:lib-1');
    await pumpEventQueue();

    expect(aggregation.onDeckCalls, onDeckCallsBefore + 1);
    expect(aggregation.hubCalls, hubCallsBefore + 1);
  });

  test('refreshContinueWatching never flips states or surfaces errors', () async {
    aggregation.onDeckResult = () => [_item('a')];
    await provider.load();

    aggregation.onDeckResult = () => throw Exception('server down');
    await provider.refreshContinueWatching();

    expect(provider.onDeck.map((i) => i.id), ['a']);
    expect(provider.errorMessage, isNull);
    expect(provider.isLoading, isFalse);
  });

  test('load failure surfaces a friendly error (not the raw exception) and ends both loading states', () async {
    aggregation.onDeckResult = () => throw Exception('boom');

    await provider.load();

    expect(provider.errorMessage, isNotNull);
    expect(provider.errorMessage, isNot(contains('boom')));
    expect(provider.errorMessage, isNot(contains('Exception')));
    expect(provider.isLoading, isFalse);
    expect(provider.areHubsLoading, isFalse);
  });

  test('no servers while the profile binder runs stays loading instead of erroring', () async {
    final emptyManager = MultiServerManager();
    final emptyAggregation = _FakeAggregationService(emptyManager);
    final emptyMultiServer = MultiServerProvider(emptyManager, emptyAggregation);
    addTearDown(emptyMultiServer.dispose);
    final binderProvider = DiscoverProvider(
      emptyMultiServer,
      hiddenLibraries,
      libraries,
      isProfileBinding: () => isBinding,
    );
    addTearDown(binderProvider.dispose);

    isBinding = true;
    await binderProvider.load();
    expect(binderProvider.isLoading, isTrue);
    expect(binderProvider.errorMessage, isNull);

    isBinding = false;
    await binderProvider.load();
    expect(binderProvider.isLoading, isFalse);
    expect(binderProvider.errorMessage, isNotNull);
  });

  test('updateItem preserves Continue Watching membership when metadata has no row context', () async {
    aggregation.onDeckResult = () => [
      _item('resume').copyWith(continueWatchingKind: ContinueWatchingKind.resume),
      _item('next').copyWith(continueWatchingKind: ContinueWatchingKind.nextUp),
    ];
    await provider.load();
    for (final id in ['resume', 'next']) {
      client.itemResult = _item(id).copyWith(title: 'refreshed $id', viewOffsetMs: 1200);
      await provider.updateItem(id, serverId: 'server_1');
    }
    expect(provider.onDeck.map((item) => item.continueWatchingKind), [
      ContinueWatchingKind.resume,
      ContinueWatchingKind.nextUp,
    ]);
    expect(provider.onDeck.map((item) => item.title), ['refreshed resume', 'refreshed next']);
    expect(provider.onDeck.map((item) => item.viewOffsetMs), [1200, 1200]);
  });

  test('updateItem accepts explicit refreshed Continue Watching membership', () async {
    aggregation.onDeckResult = () => [_item('episode').copyWith(continueWatchingKind: ContinueWatchingKind.nextUp)];
    await provider.load();
    client.itemResult = _item('episode').copyWith(continueWatchingKind: ContinueWatchingKind.resume);
    await provider.updateItem('episode', serverId: 'server_1');
    expect(provider.onDeck.single.continueWatchingKind, ContinueWatchingKind.resume);
  });

  test('updateItem refetches one item and swaps it in place', () async {
    aggregation.onDeckResult = () => [_item('ep-1')];
    aggregation.hubsResult = () => [
      _hub('hub-1', items: [_item('movie-1')]),
    ];
    await provider.load();

    client.itemResult = _item('movie-1').copyWith(title: 'Updated Title');
    await provider.updateItem('movie-1');

    expect(provider.hubs.single.items.single.title, 'Updated Title');
    expect(provider.onDeck.single.id, 'ep-1');
  });

  test('syncToOnlineServers reloads for mid-session connects only', () async {
    aggregation.onDeckResult = () => [_item('a')];
    await provider.load();
    final onDeckCallsBefore = aggregation.onDeckCalls;

    // Same server set → already covered, no fetch.
    await provider.syncToOnlineServers({'server_1'});
    expect(aggregation.onDeckCalls, onDeckCallsBefore);

    // New server mid-session → one delta fetch scoped to it.
    await provider.syncToOnlineServers({'server_1', 'server_2'});
    expect(aggregation.onDeckCalls, onDeckCallsBefore + 1);

    // During profile binding the startup priming owns loading — waves are
    // ignored so the hub fan-out doesn't run once per wave.
    isBinding = true;
    await provider.syncToOnlineServers({'server_1', 'server_2', 'server_3'});
    expect(aggregation.onDeckCalls, onDeckCallsBefore + 1);
  });

  test('mid-session connect delta-fetches only the new server and merges', () async {
    aggregation.onDeckResult = () => [_item('a')];
    aggregation.hubsResult = () => [_hub('hub-1')];
    await provider.load();
    final generationBefore = provider.loadGeneration;

    aggregation.onDeckResult = () => [_item('b', serverId: 'server_2')];
    aggregation.hubsResult = () => [_hub('hub-2', serverId: 'server_2')];
    await provider.syncToOnlineServers({'server_1', 'server_2'});

    // The fetch fanned out to the new server only…
    expect(aggregation.lastOnDeckServerIds, {'server_2'});
    expect(aggregation.lastHubsServerIds, {'server_2'});
    // …and merged into the loaded state instead of replacing it.
    expect(provider.onDeck.map((i) => i.id), containsAll(['a', 'b']));
    expect(provider.hubs.map((h) => h.id), containsAll(['hub-1', 'hub-2']));
    // A delta behaves like a background refresh: no hero carousel reset.
    expect(provider.loadGeneration, generationBefore);

    // Already merged → the next emission with the same set is a no-op.
    final callsAfterDelta = aggregation.onDeckCalls;
    await provider.syncToOnlineServers({'server_1', 'server_2'});
    expect(aggregation.onDeckCalls, callsAfterDelta);
  });

  test('full load partial hub failure retries hubs without refetching continue watching', () async {
    aggregation.onDeckResult = () => [_item('a')];
    aggregation.hubsResult = () => const [];
    aggregation.hubSucceededServerIds = const {};
    await provider.load();
    final onDeckCallsBefore = aggregation.onDeckCalls;
    final hubCallsBefore = aggregation.hubCalls;

    aggregation.hubsResult = () => [_hub('hub-1')];
    aggregation.hubSucceededServerIds = const {'server_1'};
    await provider.syncToOnlineServers({'server_1'});

    expect(aggregation.onDeckCalls, onDeckCallsBefore);
    expect(aggregation.hubCalls, hubCallsBefore + 1);
    expect(aggregation.lastHubsServerIds, {'server_1'});
    expect(provider.hubs.map((h) => h.id), ['hub-1']);
  });

  test('delta partial hub failure retries only the missing surface', () async {
    aggregation.onDeckResult = () => [_item('a')];
    aggregation.hubsResult = () => [_hub('hub-1')];
    await provider.load();

    aggregation.onDeckResult = () => [_item('b', serverId: 'server_2')];
    aggregation.hubsResult = () => const [];
    aggregation.hubSucceededServerIds = const {};
    await provider.syncToOnlineServers({'server_1', 'server_2'});
    final onDeckCallsAfterPartial = aggregation.onDeckCalls;
    final hubCallsAfterPartial = aggregation.hubCalls;

    aggregation.hubsResult = () => [_hub('hub-2', serverId: 'server_2')];
    aggregation.hubSucceededServerIds = const {'server_2'};
    await provider.syncToOnlineServers({'server_1', 'server_2'});

    expect(aggregation.onDeckCalls, onDeckCallsAfterPartial);
    expect(aggregation.hubCalls, hubCallsAfterPartial + 1);
    expect(aggregation.lastHubsServerIds, {'server_2'});
    expect(provider.onDeck.map((i) => i.id), containsAll(['a', 'b']));
    expect(provider.hubs.map((h) => h.id), containsAll(['hub-1', 'hub-2']));
  });

  test('delta failure keeps the loaded state and retries on the next emission', () async {
    aggregation.onDeckResult = () => [_item('a')];
    aggregation.hubsResult = () => [_hub('hub-1')];
    await provider.load();
    final callsBefore = aggregation.onDeckCalls;

    aggregation.onDeckResult = () => throw Exception('flaky connect');
    await provider.syncToOnlineServers({'server_1', 'server_2'});
    expect(provider.onDeck.map((i) => i.id), ['a']);
    expect(provider.errorMessage, isNull);
    expect(provider.isLoading, isFalse);

    // The failed id was not marked loaded, so the next emission retries it.
    aggregation.onDeckResult = () => [_item('b', serverId: 'server_2')];
    await provider.syncToOnlineServers({'server_1', 'server_2'});
    expect(aggregation.onDeckCalls, callsBefore + 2);
    expect(provider.onDeck.map((i) => i.id), containsAll(['a', 'b']));
  });

  test('dispose unregisters the online-servers listener', () {
    final before = multiServer.onlineServersListenerCount;
    final extra = DiscoverProvider(multiServer, hiddenLibraries, libraries, isProfileBinding: () => isBinding);
    expect(multiServer.onlineServersListenerCount, before + 1);

    extra.dispose();
    expect(multiServer.onlineServersListenerCount, before);
  });

  test('loadGeneration bumps on full loads only', () async {
    aggregation.onDeckResult = () => [_item('a')];
    final initial = provider.loadGeneration;

    await provider.load();
    expect(provider.loadGeneration, initial + 1);

    await provider.refreshContinueWatching();
    expect(provider.loadGeneration, initial + 1);
  });

  group('the saved Home (A-02)', () {
    late AppDatabase db;
    late bool current;
    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      PlexApiCache.initialize(db);
      current = true;
    });
    tearDown(() => db.close());

    MediaItem film(String id, String? libraryId) => _item(id, kind: MediaKind.movie).copyWith(libraryId: libraryId);
    MediaLibrary library(String id) =>
        MediaLibrary(id: id, backend: MediaBackend.plex, title: id, kind: MediaKind.movie, serverId: 'server_1');

    /// What a profile saved the last time: a film from each library, in each place.
    Future<void> saved(String profileId, {String tag = ''}) => DiscoverSnapshotStore(profileId).save(
      DiscoverSnapshot(
        onDeck: [film('deck-main$tag', 'main'), film('deck-kids$tag', 'kids')],
        hubs: [
          _hub('hub', items: [film('hub-main$tag', 'main'), film('hub-kids$tag', 'kids')]),
          _hub('kids-hub', items: [film('hub2-kids$tag', 'kids')]),
        ],
        latestMovies: [film('new-main$tag', 'main'), film('new-kids$tag', 'kids')],
        libraries: [library('main'), library('kids')],
      ),
    );

    DiscoverProvider open(String? profileId, {HiddenLibrariesProvider? hidden}) {
      final p = DiscoverProvider(
        multiServer,
        hidden ?? hiddenLibraries,
        libraries,
        isProfileBinding: () => isBinding,
        snapshots: profileId == null ? null : DiscoverSnapshotStore(profileId),
        isCurrentProfile: () => current,
      );
      addTearDown(() {
        if (!p.isDisposed) p.dispose();
      });
      return p;
    }

    Set<String> shown(DiscoverProvider p) => {
      for (final i in p.onDeck) i.id,
      for (final h in p.hubs)
        for (final i in h.items) i.id,
      for (final i in p.latestMovies) i.id,
    };

    /// Everything [p] ever showed during [run].
    Future<Set<String>> everShown(DiscoverProvider p, Future<void> Function() run) async {
      final all = <String>{};
      p.addListener(() => all.addAll(shown(p)));
      await run();
      await pumpEventQueue();
      return all;
    }

    const everything = {'deck-main', 'deck-kids', 'hub-main', 'hub-kids', 'hub2-kids', 'new-main', 'new-kids'};
    const onlyMain = {'deck-main', 'hub-main', 'new-main'};

    test('comes back for the profile that saved it, and for no other', () async {
      await saved('p1');
      aggregation.onDeckResult = () => throw StateError('offline');

      final other = open('p2');
      expect(await everShown(other, other.load), isEmpty);
      final nobody = open(null);
      expect(await everShown(nobody, nobody.load), isEmpty);
      final own = open('p1');
      expect(await everShown(own, own.load), everything);
    });

    test('a load saves under its own profile, with the libraries it knew', () async {
      client.libraries = [library('main')];
      libraries.initialize(aggregation);
      await libraries.refresh();
      aggregation.onDeckResult = () => [film('a', 'main')];
      final p = open('p1');
      await p.load();
      await pumpEventQueue();
      // The save is not awaited by the load, and encodes in another isolate.
      DiscoverSnapshot? stored;
      for (var i = 0; i < 200 && stored == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        stored = await DiscoverSnapshotStore('p1').load();
      }
      final own = stored!;
      expect(own.onDeck.single.id, 'a');
      expect(own.libraries.single.globalKey, 'server_1:main');
      expect(await DiscoverSnapshotStore('p2').load(), isNull);
      final nobody = open(null);
      await nobody.load();
    });

    test('a library hidden since then is left out from the first frame on', () async {
      await saved('p1');
      aggregation.onDeckResult = () => throw StateError('offline');
      final hidden = HiddenLibrariesProvider(profileId: 'p1');
      addTearDown(hidden.dispose);
      await hidden.hideLibrary('server_1:kids');
      final p = open('p1', hidden: hidden);
      expect(await everShown(p, p.load), onlyMain);
      expect(p.hubs.map((h) => h.id), ['hub'], reason: 'a row without titles goes');
    });

    test('says where its titles were, and only what is on it', () async {
      await saved('p1');
      final p = open('p1');
      await p.load();
      expect(aggregation.remembered, {'deck-main', 'deck-kids'});
    });

    test('a title that was placed late brings the row up to date by itself', () async {
      final p = open('p1');
      await p.load();
      aggregation.onDeckResult = () => [film('late', 'main')];
      aggregation.onTitlesPlacedLate!();
      await pumpEventQueue();
      expect(p.onDeck.map((i) => i.id), ['late']);
      p.dispose();
      expect(aggregation.onTitlesPlacedLate, isNull);
    });

    test('the choice is read before anything is shown', () async {
      await saved('p1');
      aggregation.onDeckResult = () => throw StateError('offline');
      final hidden = _LateHiddenLibraries({'server_1:kids'});
      addTearDown(hidden.dispose);
      final p = open('p1', hidden: hidden);
      final all = <String>{};
      p.addListener(() => all.addAll(shown(p)));
      final load = p.load();
      await pumpEventQueue();
      expect(all, isEmpty, reason: 'not read yet');
      hidden.read.complete();
      await load;
      expect(all, onlyMain);
    });

    test('hiding a library while the saved rows are up takes it out, also when the refresh fails', () async {
      await saved('p1');
      aggregation.onDeckResult = () => throw StateError('offline');
      final p = open('p1');
      await p.load();
      expect(shown(p), everything);

      await hiddenLibraries.hideLibrary('server_1:kids');
      expect(shown(p), onlyMain);
      await pumpEventQueue();
      expect(shown(p), onlyMain);
    });

    test('hiding a library takes it out of the rows the network brought, also when the reload fails', () async {
      client.libraries = [library('main'), library('kids')];
      client.recentlyAddedShows = [
        for (final id in ['main', 'kids']) _item('show-$id', kind: MediaKind.show).copyWith(libraryId: id, addedAt: 1),
      ];
      libraries.initialize(aggregation);
      await libraries.refresh();
      aggregation.onDeckResult = () => [film('deck-main', 'main'), film('deck-kids', 'kids')];
      aggregation.latestMovies = [film('new-main', 'main'), film('new-kids', 'kids')];
      aggregation.hubsResult = () => [
        _hub('hub', items: [film('hub-main', 'main'), film('hub-kids', 'kids')]),
      ];
      final p = open('p1');
      await p.load();
      const visible = {'deck-main', 'new-main', 'show-main', 'hub-main'};
      expect(shown(p), {...visible, 'deck-kids', 'new-kids', 'show-kids', 'hub-kids'});

      aggregation.onDeckResult = () => throw StateError('offline');
      await hiddenLibraries.hideLibrary('server_1:kids');
      expect(shown(p), visible, reason: 'at once');
      expect(p.allContinueWatching.map((i) => i.id), ['deck-main']);
      await pumpEventQueue();
      expect(shown(p), visible, reason: 'after the failed reload');
    });

    test('a pass that was already asking does not bring the hidden library back', () async {
      client.libraries = [library('main'), library('kids')];
      libraries.initialize(aggregation);
      await libraries.refresh();
      final gate = Completer<void>();
      aggregation.onDeckResult = () => [film('deck-main', 'main'), film('deck-kids', 'kids')];
      aggregation.latestMovies = [film('new-main', 'main'), film('new-kids', 'kids')];
      client.recentlyAddedShows = [
        for (final id in ['main', 'kids']) _item('show-$id', kind: MediaKind.show).copyWith(libraryId: id, addedAt: 1),
      ];
      aggregation.hubsResult = () => [
        _hub('hub', items: [film('hub-main', 'main'), film('hub-kids', 'kids')]),
      ];
      aggregation.onDeckGate = () => gate.future;
      final p = open('p1');
      final all = <String>{};
      p.addListener(() => all.addAll(shown(p)));
      final load = p.load();
      await pumpEventQueue();
      // The series row does not wait for the others, so it was already there.
      expect(all, {'show-main', 'show-kids'});
      all.clear();
      await hiddenLibraries.hideLibrary('server_1:kids');
      aggregation.onDeckResult = () => throw StateError('offline');
      gate.complete();
      await load;
      await pumpEventQueue();
      expect(all, {'deck-main', 'new-main', 'show-main', 'hub-main'});
    });

    test('a series row that lands after a library was hidden leaves it out', () async {
      client.libraries = [library('main'), library('kids')];
      libraries.initialize(aggregation);
      await libraries.refresh();
      client.recentlyAddedShows = [
        for (final id in ['main', 'kids']) _item('show-$id', kind: MediaKind.show).copyWith(libraryId: id, addedAt: 1),
      ];
      final gate = aggregation.latestShowsGate = Completer<void>();
      final slow = _SlowSaveHiddenLibraries();
      addTearDown(slow.dispose);
      final p = open('p1', hidden: slow);
      final all = <String>{};
      p.addListener(() => all.addAll(shown(p)));
      final load = p.load();
      await pumpEventQueue();
      slow.changeWithoutTelling({'server_1:kids'});
      gate.complete();
      await load;
      expect(all, contains('show-main'));
      expect(all, isNot(contains('show-kids')));
    });

    test('hiding while a server that just connected answers keeps the library out', () async {
      client.libraries = [library('main'), library('kids')];
      libraries.initialize(aggregation);
      await libraries.refresh();
      final p = open('p1');
      await p.load();

      final gate = Completer<void>();
      aggregation.onDeckResult = () => [film('deck-main', 'main'), film('deck-kids', 'kids')];
      aggregation.hubsResult = () => [
        _hub('hub', items: [film('hub-main', 'main'), film('hub-kids', 'kids')]),
      ];
      aggregation.onDeckGate = () => gate.future;
      final all = <String>{};
      p.addListener(() => all.addAll(shown(p)));
      final delta = p.syncToOnlineServers({'server_1', 'server_2'});
      await pumpEventQueue();
      await hiddenLibraries.hideLibrary('server_1:kids');
      aggregation.onDeckResult = () => throw StateError('offline');
      gate.complete();
      await delta;
      await pumpEventQueue();
      expect(all, {'deck-main', 'hub-main'});
    });

    test('a refresh of Verder kijken from before the choice is not shown', () async {
      client.libraries = [library('main'), library('kids')];
      libraries.initialize(aggregation);
      await libraries.refresh();
      final p = open('p1');
      await p.load();
      final gate = Completer<void>();
      aggregation.onDeckResult = () => [film('deck-kids', 'kids')];
      aggregation.onDeckGate = () => gate.future;
      final refresh = p.refreshContinueWatching();
      await pumpEventQueue();
      aggregation.onDeckGate = null;
      aggregation.onDeckResult = () => throw StateError('offline');
      await hiddenLibraries.hideLibrary('server_1:kids');
      await pumpEventQueue();
      gate.complete();
      await refresh;
      expect(shown(p), isEmpty);
    });

    test('a switch while the saved Home is read shows none of it', () async {
      await saved('p1');
      final gone = open('p1');
      final load = gone.load();
      gone.dispose();
      await load;
      expect(shown(gone), isEmpty);

      current = false;
      aggregation.onDeckResult = () => throw StateError('offline');
      final outlived = open('p1');
      expect(await everShown(outlived, outlived.load), isEmpty);
    });

    test('a load that ends after the switch does not overwrite what the profile saved', () async {
      await saved('p1');
      aggregation.onDeckResult = () => [film('of-the-next-profile', 'x')];
      final p = open('p1');
      aggregation.onDeckGate = () async => current = false;
      await p.load();
      await Future<void>.delayed(const Duration(milliseconds: 500)); // room for the save's isolate
      expect((await DiscoverSnapshotStore('p1').load())!.onDeck.first.id, 'deck-main');
    });
  });

  group('imported history refresh', () {
    Future<DiscoverProvider> loadWith(_FakeRecommendationService service) async {
      final p = DiscoverProvider(
        multiServer,
        hiddenLibraries,
        libraries,
        isProfileBinding: () => isBinding,
        recommendations: service,
      );
      aggregation.onDeckResult = () => [_item('a')];
      aggregation.hubsResult = () => [_hub('hub-1')];
      await p.load();
      // The recommendation pass runs unawaited off the load.
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      return p;
    }

    test('no new data means one personalized pass and no hub refetch', () async {
      final service = _FakeRecommendationService(syncResult: false);
      final p = await loadWith(service);
      addTearDown(p.dispose);

      expect(service.syncCalls, 1);
      expect(service.buildCalls, 1, reason: 'nothing new, so nothing to rebuild');
      expect(aggregation.hubCalls, 1, reason: 'the sync never triggers a hub refetch');
    });

    test('new data means exactly one extra personalized pass', () async {
      final service = _FakeRecommendationService(syncResult: true);
      final p = await loadWith(service);
      addTearDown(p.dispose);

      expect(service.syncCalls, 1);
      expect(service.buildCalls, 2, reason: 'once before the sync, once after');
      expect(aggregation.hubCalls, 1, reason: 'still no hub refetch');
    });

    test('a cold start imports once when the integration store answers late', () async {
      // The race this is about: Discover has servers and renders before
      // TautulliProvider has finished reading the device's integrations, so the
      // enabled set is empty at the moment the first rows are built.
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final hydration = Completer<void>();
      var enabled = <String>{};
      final importer = _CountingImporter();
      var factoryProfiles = <String>[];

      final service = _CountingRecommendationService(
        database: db,
        enabledImportServerIds: () => enabled,
        importSourcesReady: () => hydration.future,
        importerFactory: (profileId, _) {
          factoryProfiles.add(profileId);
          return importer;
        },
      );

      final p = DiscoverProvider(
        multiServer,
        hiddenLibraries,
        libraries,
        isProfileBinding: () => isBinding,
        recommendations: service,
      );
      addTearDown(p.dispose);
      aggregation.onDeckResult = () => [_item('a')];
      aggregation.hubsResult = () => [_hub('hub-1')];

      await p.load();
      await pumpEventQueue();

      // The feed is already on screen and the sync is still waiting.
      expect(p.hubs.map((h) => h.id), ['hub-1']);
      expect(service.buildCalls, 1, reason: 'existing rows are shown without waiting for the import');
      expect(importer.syncs, 0);

      // Hydration lands: a saved, enabled integration for a server this profile
      // has. Nothing else happens — no profile switch, no reload, no tap.
      enabled = {'server_1'};
      hydration.complete();
      await pumpEventQueue();

      expect(importer.syncs, 1, reason: 'exactly one import, unprompted');
      expect(factoryProfiles, ['p1'], reason: 'bound to this profile and no other');
      expect(service.buildCalls, 2, reason: 'the personalized rows are rebuilt once, with the server in scope');
      expect(aggregation.hubCalls, 1, reason: 'no hub refetch');
      expect(aggregation.onDeckCalls, 1, reason: 'no continue-watching refetch');

      // A second load does not re-import: the rows now match the enabled set.
      await p.load();
      await pumpEventQueue();
      expect(importer.syncs, 2, reason: 'one pass per load, never two');
      expect(service.buildCalls, 3, reason: 'nothing new and nothing out of date, so no extra rebuild');
    });

    test('without a recommendation service the feed behaves exactly as before', () async {
      aggregation.onDeckResult = () => [_item('a')];
      aggregation.hubsResult = () => [_hub('hub-1')];
      await provider.load();
      await Future<void>.delayed(Duration.zero);
      expect(provider.hubs.map((h) => h.id), ['hub-1']);
      expect(aggregation.hubCalls, 1);
    });
  });

  group('seed rows from the interaction log', () {
    MediaItem movie(String id, {String server = 'server_1', int viewCount = 0}) => MediaItem(
      id: id,
      backend: MediaBackend.plex,
      kind: MediaKind.movie,
      title: id,
      serverId: server,
      serverName: 'Server',
      viewCount: viewCount,
    );

    Future<DiscoverProvider> loadWith(_FakeRecommendationService service, List<_FakeClient> clients) async {
      final manager = MultiServerManager();
      for (final c in clients) {
        manager.debugRegisterClientForTesting(c);
      }
      aggregation = _FakeAggregationService(manager);
      multiServer = MultiServerProvider(manager, aggregation);
      final p = DiscoverProvider(
        multiServer,
        hiddenLibraries,
        libraries,
        isProfileBinding: () => isBinding,
        recommendations: service,
      );
      aggregation.onDeckResult = () => const [];
      aggregation.hubsResult = () => const [];
      await p.load();
      for (var i = 0; i < 4; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      return p;
    }

    Iterable<MediaHub> seedRows(DiscoverProvider p) => p.hubs.where((h) => h.identifier == 'home.becauseyouwatched');

    test('a partial seed becomes "because you are watching", a completed one keeps the old title', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      client.itemsById = {'sev': movie('sev'), 'heat': movie('heat')};
      client.relatedByItem = {
        'sev': [
          _hub('rel-sev', items: [movie('a'), movie('b'), movie('c')]),
        ],
        'heat': [
          _hub('rel-heat', items: [movie('d'), movie('e'), movie('f')]),
        ],
      };
      final service = _FakeRecommendationService()
        ..seeds = [
          RecommendationSeed(globalKey: 'server_1:sev', completed: false, occurredAtMs: now),
          RecommendationSeed(globalKey: 'server_1:heat', completed: true, occurredAtMs: now - 1000),
        ];
      final p = await loadWith(service, [client]);
      addTearDown(p.dispose);

      expect(seedRows(p).map((h) => h.title), [
        t.discover.becauseYouAreWatching(title: 'sev'),
        t.discover.becauseYouWatched(title: 'heat'),
      ]);
    });

    test('hiding a library takes the rows off screen at once, and a failing reload does not bring them back', () async {
      client.itemsById = {'heat': movie('heat')};
      client.relatedByItem = {
        'heat': [
          _hub('rel', items: [movie('d'), movie('e'), movie('f')]),
        ],
      };
      final service = _FakeRecommendationService()
        ..rows = [
          _hub('home.toppicks', items: [movie('x')]),
        ]
        ..seeds = [
          RecommendationSeed(
            globalKey: 'server_1:heat',
            completed: true,
            occurredAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
        ];
      final p = await loadWith(service, [client]);
      addTearDown(p.dispose);
      bool shown(String id) => p.hubs.any((h) => h.identifier == id || h.id == id);
      expect(seedRows(p), hasLength(1));
      expect(shown('home.toppicks'), isTrue);

      aggregation.onDeckResult = () => throw StateError('offline');
      await hiddenLibraries.hideLibrary('server_1:lib-1');
      expect(seedRows(p), isEmpty);
      expect(shown('home.toppicks'), isFalse);

      await p.load();
      await pumpEventQueue();
      expect(seedRows(p), isEmpty);
      expect(shown('home.toppicks'), isFalse);
    });

    test('a refresh that read the choice before it was announced, and then fails, does not keep the rows', () async {
      final hidden = _SlowSaveHiddenLibraries();
      addTearDown(hidden.dispose);
      final service = _FakeRecommendationService()
        ..rows = [
          _hub('home.toppicks', items: [movie('x')]),
        ];
      aggregation.onDeckResult = () => [_item('a')];
      final p = DiscoverProvider(
        multiServer,
        hidden,
        libraries,
        isProfileBinding: () => isBinding,
        recommendations: service,
      );
      addTearDown(p.dispose);
      await p.load();
      await pumpEventQueue();
      expect(p.hubs.any((h) => h.id == 'home.toppicks'), isTrue);

      hidden.changeWithoutTelling({'server_1:lib-1'});
      aggregation.onDeckResult = () => throw StateError('offline');
      await p.load();
      final calls = aggregation.onDeckCalls;
      hidden.tell();
      await pumpEventQueue();

      expect(p.hubs.any((h) => h.id == 'home.toppicks'), isFalse);
      expect(aggregation.onDeckCalls, calls + 1, reason: 'the choice still gets its own pass');
    });

    test('hiding a library and showing it again at once brings the rows back', () async {
      final service = _FakeRecommendationService()
        ..rows = [
          _hub('home.toppicks', items: [movie('x')]),
        ];
      final p = await loadWith(service, [client]);
      addTearDown(p.dispose);
      await pumpEventQueue();
      expect(p.hubs.any((h) => h.id == 'home.toppicks'), isTrue);

      final calls = aggregation.onDeckCalls;
      await hiddenLibraries.hideLibrary('server_1:lib-1');
      expect(p.hubs.any((h) => h.id == 'home.toppicks'), isFalse);
      await pumpEventQueue();
      service.rows = [
        _hub('home.toppicks', items: [movie('y')]),
      ];
      await hiddenLibraries.unhideLibrary('server_1:lib-1');
      await pumpEventQueue();
      expect(aggregation.onDeckCalls, calls + 2, reason: 'both choices get a pass');
      expect(p.hubs.firstWhere((h) => h.id == 'home.toppicks').items.single.id, 'y');
    });

    test('a seed on a server without related hubs takes no slot and costs no fetch', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      final pleya = _FakeClient(id: 'pleya_1')..caps = ServerCapabilities.local;
      client.itemsById = {'heat': movie('heat')};
      client.relatedByItem = {
        'heat': [
          _hub('rel', items: [movie('d'), movie('e'), movie('f')]),
        ],
      };
      final service = _FakeRecommendationService()
        ..seeds = [
          RecommendationSeed(globalKey: 'pleya_1:42', completed: true, occurredAtMs: now),
          RecommendationSeed(globalKey: 'server_1:heat', completed: true, occurredAtMs: now - 1000),
        ];
      final p = await loadWith(service, [client, pleya]);
      addTearDown(p.dispose);

      expect(seedRows(p), hasLength(1));
      expect(pleya.fetchedIds, isEmpty);
    });

    test('finished titles are dropped from a seed row', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      client.itemsById = {'heat': movie('heat')};
      client.relatedByItem = {
        'heat': [
          _hub('rel', items: [movie('seen', viewCount: 1), movie('d'), movie('e'), movie('f')]),
        ],
      };
      final service = _FakeRecommendationService()
        ..seeds = [RecommendationSeed(globalKey: 'server_1:heat', completed: true, occurredAtMs: now)];
      final p = await loadWith(service, [client]);
      addTearDown(p.dispose);

      final row = seedRows(p).single;
      expect(row.items.map((i) => i.id), isNot(contains('seen')));
    });

    test('an empty log falls back to the servers own recently watched list', () async {
      client.recentlyWatched = [movie('old', viewCount: 1)];
      client.relatedByItem = {
        'old': [
          _hub('rel', items: [movie('d'), movie('e'), movie('f')]),
        ],
      };
      final p = await loadWith(_FakeRecommendationService(), [client]);
      addTearDown(p.dispose);

      expect(seedRows(p), hasLength(1));
      expect(seedRows(p).single.title, t.discover.becauseYouWatched(title: 'old'));
    });

    test('a log whose seeds all fail to resolve falls back to the servers own list', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      final pleya = _FakeClient(id: 'pleya_1')..caps = ServerCapabilities.local;
      client.recentlyWatched = [movie('old', viewCount: 1)];
      client.relatedByItem = {
        'old': [
          _hub('rel', items: [movie('d'), movie('e'), movie('f')]),
        ],
      };
      final service = _FakeRecommendationService()
        ..seeds = [RecommendationSeed(globalKey: 'pleya_1:42', completed: true, occurredAtMs: now)];
      final p = await loadWith(service, [client, pleya]);
      addTearDown(p.dispose);

      expect(seedRows(p).map((h) => h.title), [t.discover.becauseYouWatched(title: 'old')]);
    });

    test('a series still in progress reads "watching" even when its newest episode was finished', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      client.itemsById = {
        'sev': MediaItem(
          id: 'sev',
          backend: MediaBackend.plex,
          kind: MediaKind.show,
          title: 'sev',
          serverId: 'server_1',
          serverName: 'Server',
          leafCount: 10,
          viewedLeafCount: 4,
        ),
      };
      client.relatedByItem = {
        'sev': [
          _hub('rel', items: [movie('d'), movie('e'), movie('f')]),
        ],
      };
      final service = _FakeRecommendationService()
        ..seeds = [RecommendationSeed(globalKey: 'server_1:sev', completed: true, occurredAtMs: now)];
      final p = await loadWith(service, [client]);
      addTearDown(p.dispose);

      expect(seedRows(p).map((h) => h.title), [t.discover.becauseYouAreWatching(title: 'sev')]);
    });

    test('up to six seeds resolve, in order, and the first three build rows', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      final ids = ['m1', 'm2', 'm3', 'm4', 'm5', 'm6', 'm7'];
      client.itemsById = {for (final id in ids) id: movie(id)};
      client.relatedByItem = {
        for (final id in ids)
          id: [
            _hub('rel-$id', items: [movie('$id-a')]),
          ],
      };
      final service = _FakeRecommendationService()
        ..seeds = [
          for (final (i, id) in ids.indexed)
            RecommendationSeed(globalKey: 'server_1:$id', completed: true, occurredAtMs: now - i),
        ];
      final p = await loadWith(service, [client]);
      addTearDown(p.dispose);

      expect(client.fetchedIds, ['m1', 'm2', 'm3', 'm4', 'm5', 'm6']);
      expect(seedRows(p).map((h) => h.title), [
        for (final id in ['m1', 'm2', 'm3']) t.discover.becauseYouWatched(title: id),
      ]);
    });

    test('the same title on two servers seeds one row', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      final other = _FakeClient(id: 'server_2');
      client.itemsById = {'sev': movie('Severance')};
      other.itemsById = {'sev': movie('Severance', server: 'server_2')};
      for (final c in [client, other]) {
        c.relatedByItem = {
          'Severance': [
            _hub('rel', items: [movie('d', server: c.id)]),
          ],
        };
      }
      final service = _FakeRecommendationService()
        ..seeds = [
          RecommendationSeed(globalKey: 'server_1:sev', completed: false, occurredAtMs: now),
          RecommendationSeed(globalKey: 'server_2:sev', completed: false, occurredAtMs: now - 1),
        ];
      final p = await loadWith(service, [client, other]);
      addTearDown(p.dispose);

      expect(seedRows(p).map((h) => h.title), [t.discover.becauseYouAreWatching(title: 'Severance')]);
    });

    test('a film and a series with the same title are two seeds', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      client.itemsById = {
        'dune-film': MediaItem(
          id: 'dune-film',
          backend: MediaBackend.plex,
          kind: MediaKind.movie,
          title: 'Dune',
          serverId: 'server_1',
          serverName: 'Server',
        ),
        'dune-series': MediaItem(
          id: 'dune-series',
          backend: MediaBackend.plex,
          kind: MediaKind.show,
          title: 'Dune',
          serverId: 'server_1',
          serverName: 'Server',
          leafCount: 6,
          viewedLeafCount: 2,
        ),
      };
      client.relatedByItem = {
        for (final id in ['dune-film', 'dune-series'])
          id: [
            _hub('rel-$id', items: [movie('$id-a')]),
          ],
      };
      final service = _FakeRecommendationService()
        ..seeds = [
          RecommendationSeed(globalKey: 'server_1:dune-film', completed: true, occurredAtMs: now),
          RecommendationSeed(globalKey: 'server_1:dune-series', completed: false, occurredAtMs: now - 1),
        ];
      final p = await loadWith(service, [client]);
      addTearDown(p.dispose);

      expect(seedRows(p).map((h) => h.title), [
        t.discover.becauseYouWatched(title: 'Dune'),
        t.discover.becauseYouAreWatching(title: 'Dune'),
      ]);
    });

    test('an episode shares its series identity on the fallback path', () async {
      MediaItem episode(String id, String series) => MediaItem(
        id: id,
        backend: MediaBackend.plex,
        kind: MediaKind.episode,
        title: 'Episode $id',
        grandparentTitle: series,
        serverId: 'server_1',
        serverName: 'Server',
        viewCount: 1,
      );
      client.recentlyWatched = [
        episode('e2', 'Severance'),
        episode('e1', 'severance'),
        movie('Severance', viewCount: 1),
      ];
      client.relatedByItem = {
        for (final id in ['e2', 'e1', 'Severance'])
          id: [
            _hub('rel-$id', items: [movie('$id-a')]),
          ],
      };
      final p = await loadWith(_FakeRecommendationService(), [client]);
      addTearDown(p.dispose);

      expect(seedRows(p), hasLength(2), reason: 'two episodes of one series are one seed, the film is its own');
      expect(client.relatedFetchedIds, containsAll(['e2', 'Severance']));
      expect(client.relatedFetchedIds, isNot(contains('e1')));
    });

    test('a non-episode with a grandparent title keeps its own identity', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      MediaItem grouped(String id) => MediaItem(
        id: id,
        backend: MediaBackend.plex,
        kind: MediaKind.movie,
        title: id,
        grandparentTitle: 'Shared',
        serverId: 'server_1',
        serverName: 'Server',
      );
      client.itemsById = {'a': grouped('a'), 'b': grouped('b')};
      client.relatedByItem = {
        for (final id in ['a', 'b'])
          id: [
            _hub('rel-$id', items: [movie('$id-x')]),
          ],
      };
      final service = _FakeRecommendationService()
        ..seeds = [
          RecommendationSeed(globalKey: 'server_1:a', completed: true, occurredAtMs: now),
          RecommendationSeed(globalKey: 'server_1:b', completed: true, occurredAtMs: now - 1),
        ];
      final p = await loadWith(service, [client]);
      addTearDown(p.dispose);

      expect(seedRows(p).map((h) => h.title), [
        t.discover.becauseYouWatched(title: 'a'),
        t.discover.becauseYouWatched(title: 'b'),
      ]);
    });

    test('Recently Added Shows items are excluded from the personalized rows', () async {
      client.recentlyAddedShows = [
        MediaItem(
          id: 'new-show',
          backend: MediaBackend.plex,
          kind: MediaKind.show,
          title: 'New show',
          serverId: 'server_1',
          serverName: 'Server',
        ),
      ];
      final service = _FakeRecommendationService();
      final p = await loadWith(service, [client]);
      addTearDown(p.dispose);

      expect(p.hubs.any((h) => h.identifier == 'home.latestshows'), isTrue);
      expect(service.lastExcludeKeys, contains('server_1:new-show'));
    });

    test('a title already in Recently Added Shows is left out of a seed row', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      final newShow = MediaItem(
        id: 'new-show',
        backend: MediaBackend.plex,
        kind: MediaKind.show,
        title: 'New show',
        serverId: 'server_1',
        serverName: 'Server',
      );
      client.recentlyAddedShows = [newShow];
      client.itemsById = {'heat': movie('heat')};
      client.relatedByItem = {
        'heat': [
          _hub('rel', items: [newShow, movie('d')]),
        ],
      };
      final service = _FakeRecommendationService()
        ..seeds = [RecommendationSeed(globalKey: 'server_1:heat', completed: true, occurredAtMs: now)];
      final p = await loadWith(service, [client]);
      addTearDown(p.dispose);

      expect(seedRows(p).single.items.map((i) => i.id), ['d']);
    });

    test('seed rows are dropped when no source that answers related hubs is left', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      client.itemsById = {'heat': movie('heat')};
      client.relatedByItem = {
        'heat': [
          _hub('rel', items: [movie('d')]),
        ],
      };
      final service = _FakeRecommendationService()
        ..seeds = [RecommendationSeed(globalKey: 'server_1:heat', completed: true, occurredAtMs: now)];
      final p = await loadWith(service, [client]);
      addTearDown(p.dispose);
      expect(seedRows(p), hasLength(1));

      client.caps = ServerCapabilities.local;
      await p.load();
      for (var i = 0; i < 4; i++) {
        await Future<void>.delayed(Duration.zero);
      }

      expect(seedRows(p), isEmpty);
    });

    test('seeds four to six feed the candidate pool, not the rows', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      final ids = ['s1', 's2', 's3', 's4', 's5', 's6'];
      client.itemsById = {for (final id in ids) id: movie(id)};
      client.relatedByItem = {
        for (final id in ids)
          id: [
            _hub('rel-$id', items: [movie('$id-a'), movie('$id-b'), movie('$id-c', viewCount: 1)]),
          ],
      };
      final service = _FakeRecommendationService()
        ..seeds = [
          for (var i = 0; i < ids.length; i++)
            RecommendationSeed(globalKey: 'server_1:${ids[i]}', completed: true, occurredAtMs: now - i * 1000),
        ];
      final p = await loadWith(service, [client]);
      addTearDown(p.dispose);

      expect(seedRows(p), hasLength(3));
      final candidateIds = service.lastHubItems.map((i) => i.id).toSet();
      expect(candidateIds, containsAll(['s4-a', 's5-a', 's6-a']));
      expect(candidateIds, isNot(contains('s4-c')), reason: 'a finished title is no candidate');
      expect(service.lastExcludeKeys, contains('server_1:s1-a'), reason: 'a shown seed row is excluded');
      expect(
        service.lastExcludeKeys,
        isNot(contains('server_1:s4-a')),
        reason: 'a candidate is free input, not an exclusion',
      );
      expect(client.fetchedIds, ids, reason: 'seeds four to six are reused, not fetched again');
      expect(client.relatedFetchedIds..sort(), ids, reason: 'one related-hub call per seed, three extra at most');
    });

    test('a failing related hub for a candidate seed costs only that seed', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      final ids = ['s1', 's2', 's3', 's4', 's5'];
      client.itemsById = {for (final id in ids) id: movie(id)};
      client.relatedByItem = {
        for (final id in ids)
          id: [
            _hub('rel-$id', items: [movie('$id-a')]),
          ],
      };
      client.relatedFailsFor = {'s4'};
      final service = _FakeRecommendationService()
        ..seeds = [
          for (var i = 0; i < ids.length; i++)
            RecommendationSeed(globalKey: 'server_1:${ids[i]}', completed: true, occurredAtMs: now - i * 1000),
        ];
      final p = await loadWith(service, [client]);
      addTearDown(p.dispose);

      expect(seedRows(p), hasLength(3));
      expect(service.lastHubItems.map((i) => i.id), contains('s5-a'));
    });
  });

  group('refreshIfStale (Home ververst nieuwe titels)', () {
    test('fresh data: no hub refetch, only Continue Watching', () async {
      aggregation.hubsResult = () => [_hub('hub-1')];
      await provider.load();
      final onDeckBefore = aggregation.onDeckCalls;
      final hubsBefore = aggregation.hubCalls;

      clock = clock.add(const Duration(minutes: 1));
      await provider.refreshIfStale(maxAge: kHomeRefreshOnReturn);

      expect(aggregation.hubCalls, hubsBefore);
      expect(aggregation.onDeckCalls, onDeckBefore + 1);
    });

    test('stale data: hubs are refetched silently and the new title lands', () async {
      aggregation.onDeckResult = () => [_item('a')];
      aggregation.hubsResult = () => [_hub('hub-1')];
      await provider.load();
      await pumpEventQueue();
      final hubsBefore = aggregation.hubCalls;
      final generationBefore = provider.loadGeneration;

      final observed = <String>[];
      provider.addListener(() {
        if (provider.hubs.isEmpty) observed.add('hubs empty');
        if (provider.isLoading || provider.areHubsLoading) observed.add('loading state');
        if (provider.isRefreshing) observed.add('refreshing indicator');
      });

      aggregation.hubsResult = () => [
        _hub(
          'hub-1',
          items: [
            _item('new-film', kind: MediaKind.movie),
            _item('hub-1-item'),
          ],
        ),
      ];
      clock = clock.add(const Duration(minutes: 3));
      await provider.refreshIfStale(maxAge: kHomeRefreshOnReturn);
      await pumpEventQueue();

      expect(aggregation.hubCalls, hubsBefore + 1);
      expect(provider.hubs.single.items.map((i) => i.id), contains('new-film'));
      expect(observed, isEmpty, reason: 'a silent reload never shows a skeleton, spinner or empty row');
      expect(provider.loadGeneration, generationBefore, reason: 'a background pass must not reset the hero');
    });

    test('a failure during the silent load keeps the old content', () async {
      aggregation.onDeckResult = () => [_item('a')];
      aggregation.hubsResult = () => [_hub('hub-1')];
      await provider.load();

      // How the real aggregation reports a server that did not answer: no
      // exception, just nothing from it and its id missing from the answer.
      aggregation.onDeckResult = () => const [];
      aggregation.onDeckSucceededServerIds = const {};
      aggregation.hubsResult = () => const [];
      aggregation.hubSucceededServerIds = const {};
      clock = clock.add(const Duration(minutes: 3));
      await provider.refreshIfStale(maxAge: kHomeRefreshOnReturn);

      expect(provider.hubs.map((h) => h.id), ['hub-1']);
      expect(provider.onDeck.map((i) => i.id), ['a']);
      expect(provider.errorMessage, isNull);
      expect(provider.areHubsLoading, isFalse);

      // Still stale, so the next trigger tries again.
      final hubsBefore = aggregation.hubCalls;
      await provider.refreshIfStale(maxAge: kHomeRefreshOnReturn);
      expect(aggregation.hubCalls, hubsBefore + 1);
    });

    test('a server that does not answer for the series row keeps it, one that answers empties it', () async {
      Iterable<String> row() => [
        for (final hub in provider.hubs)
          if (hub.identifier == 'home.latestshows') ...hub.items.map((item) => item.id),
      ];
      Future<void> refresh() async {
        clock = clock.add(const Duration(minutes: 3));
        await provider.refreshIfStale(maxAge: kHomeRefreshOnReturn);
      }

      aggregation.hubsResult = () => [_hub('hub-1')];
      aggregation.latestShows = (items: [_item('show', kind: MediaKind.show)], succeededServerIds: {'server_1'});
      await provider.load();
      expect(row(), ['show']);

      aggregation.latestShows = (items: const [], succeededServerIds: const {});
      await refresh();
      expect(row(), ['show']);

      aggregation.latestShows = (items: const [], succeededServerIds: {'server_1'});
      await refresh();
      expect(row(), isEmpty);
    });

    test('two quick calls start one load', () async {
      aggregation.hubsResult = () => [_hub('hub-1')];
      await provider.load();
      final hubsBefore = aggregation.hubCalls;

      clock = clock.add(const Duration(minutes: 3));
      await Future.wait([
        provider.refreshIfStale(maxAge: kHomeRefreshOnReturn),
        provider.refreshIfStale(maxAge: kHomeRefreshOnReturn),
      ]);

      expect(aggregation.hubCalls, hubsBefore + 1);
    });

    test('the default threshold is the periodic interval', () async {
      aggregation.hubsResult = () => [_hub('hub-1')];
      await provider.load();
      final hubsBefore = aggregation.hubCalls;

      clock = clock.add(kHomeRefreshInterval - const Duration(seconds: 1));
      await provider.refreshIfStale();
      expect(aggregation.hubCalls, hubsBefore);

      clock = clock.add(const Duration(seconds: 2));
      await provider.refreshIfStale();
      expect(aggregation.hubCalls, hubsBefore + 1);
    });

    test('a stale reload invalidates the local-folder scan first', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      PlexApiCache.initialize(db);
      final local = _SpyLocalFolderClient();
      multiServer.serverManager.debugRegisterClientForTesting(local);
      aggregation.onDeckSucceededServerIds = const {'server_1', 'local-1'};
      aggregation.hubSucceededServerIds = const {'server_1', 'local-1'};
      aggregation.hubsResult = () => [_hub('hub-1')];
      await provider.load();

      clock = clock.add(const Duration(minutes: 1));
      await provider.refreshIfStale(maxAge: kHomeRefreshOnReturn, rescanLocalFolders: true);
      expect(local.invalidations, 0, reason: 'fresh data leaves the scan alone');

      clock = clock.add(const Duration(minutes: 3));
      await provider.refreshIfStale(maxAge: kHomeRefreshOnReturn, rescanLocalFolders: true);
      expect(local.invalidations, 1);

      // The periodic tick does not pay for a full folder listing (M5).
      clock = clock.add(const Duration(minutes: 6));
      final hubsBefore = aggregation.hubCalls;
      await provider.refreshIfStale();
      expect(aggregation.hubCalls, hubsBefore + 1, reason: 'sanity: the tick did reload');
      expect(local.invalidations, 1);
    });

    test('a load in which a server did not answer a surface does not count as full', () async {
      aggregation.hubsResult = () => [_hub('hub-1')];
      aggregation.onDeckSucceededServerIds = const {};
      await provider.load();
      final hubsBefore = aggregation.hubCalls;

      clock = clock.add(const Duration(minutes: 1));
      await provider.refreshIfStale(maxAge: kHomeRefreshOnReturn);

      expect(aggregation.hubCalls, hubsBefore + 1, reason: 'the missing server is asked again on the next trigger');
    });

    test('an online id without a client does not keep every pass incomplete', () async {
      multiServer.serverManager.updateServerStatus(ServerId('ghost'), true);
      aggregation.hubsResult = () => [_hub('hub-1')];
      await provider.load();
      clock = clock.add(const Duration(minutes: 3));
      await provider.refreshIfStale(maxAge: kHomeRefreshOnReturn);
      final hubsBefore = aggregation.hubCalls;

      clock = clock.add(const Duration(minutes: 1));
      await provider.refreshIfStale(maxAge: kHomeRefreshOnReturn);

      expect(aggregation.hubCalls, hubsBefore, reason: 'nothing was asked of the ghost, so nothing is missing');
    });

    test('a silent pass over an error state keeps the message until a pass succeeds', () async {
      await provider.load();
      multiServer.serverManager.updateServerStatus(ServerId('server_1'), false);
      await provider.load();
      expect(provider.errorMessage, isNotNull, reason: 'sanity: an error state');

      clock = clock.add(const Duration(minutes: 3));
      await provider.refreshIfStale(maxAge: kHomeRefreshOnReturn);
      expect(provider.errorMessage, isNotNull, reason: 'the error is still true, so it stays on screen');

      multiServer.serverManager.updateServerStatus(ServerId('server_1'), true);
      aggregation.hubsResult = () => [_hub('hub-1')];
      await provider.refreshIfStale(maxAge: kHomeRefreshOnReturn);
      expect(provider.errorMessage, isNull);
      expect(provider.areHubsLoading, isFalse);
      expect(provider.hubs.map((h) => h.id), ['hub-1']);
    });

    test('a load() that arrives mid silent pass is visible and runs its own pass', () async {
      aggregation.hubsResult = () => [_hub('hub-1')];
      await provider.load();
      await pumpEventQueue();
      final generationBefore = provider.loadGeneration;
      final hubsBefore = aggregation.hubCalls;

      clock = clock.add(const Duration(minutes: 3));
      final silent = provider.refreshIfStale(maxAge: kHomeRefreshOnReturn);
      expect(provider.isRefreshing, isFalse, reason: 'sanity: the silent pass shows nothing');
      final manual = provider.load();
      expect(provider.isRefreshing, isTrue, reason: 'the refresh action now shows progress');
      await Future.wait([silent, manual]);

      expect(aggregation.hubCalls, hubsBefore + 2, reason: 'the silent pass plus the trailing visible one');
      expect(provider.loadGeneration, greaterThan(generationBefore), reason: 'the visible pass may reset the hero');
    });

    test('a silent pass that throws over an empty Home leaves no loading or error state', () async {
      await provider.load();
      expect(provider.hubs, isEmpty, reason: 'sanity: an empty Home');
      multiServer.serverManager.updateServerStatus(ServerId('server_1'), false);

      final observed = <String>[];
      provider.addListener(() {
        if (provider.isLoading || provider.areHubsLoading) observed.add('loading');
        if (provider.errorMessage != null) observed.add('error');
      });
      clock = clock.add(const Duration(minutes: 3));
      await provider.refreshIfStale(maxAge: kHomeRefreshOnReturn);
      await pumpEventQueue();

      expect(observed, isEmpty);
    });
  });

  // Review B, M-5 (plus M-2 and M-3): the hero reaches the Top Shelf carousel
  // through ContinueWatchingRow, driven over the real tvOS channel name.
  group('Top Shelf hero', () {
    const channel = MethodChannel('com.pleya/system_shelf');
    late Directory tmp;
    late List<Map<Object?, Object?>> syncs;
    late List<bool> watchedExistedAtSync;
    File? watched;
    String? imageDirectoryOverride;

    List<Object?> carouselTitles(Map<Object?, Object?> args) => [
      for (final item in (args['carousel'] as List? ?? const [])) (item as Map)['title'],
    ];

    /// Waits for the sync whose carousel reads [titles]; load() may sync more
    /// than once, so a count is not a reliable signal.
    Future<Map<Object?, Object?>> syncWith(List<Object?> titles) async {
      for (var i = 0; i < 400; i++) {
        final match = syncs.where((args) => listEquals(carouselTitles(args), titles));
        if (match.isNotEmpty) return match.last;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      fail('no sync with carousel $titles; got ${syncs.map(carouselTitles).toList()}');
    }

    MediaItem film(String id) => _item(id, kind: MediaKind.movie).copyWith(artPath: '/art/$id');

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('shelf_hero');
      syncs = [];
      watchedExistedAtSync = [];
      watched = null;
      imageDirectoryOverride = null;
      client.thumbnail = (path) => 'https://plex.local$path?X-Plex-Token=s3cr3t';
      SystemShelfService.debugForceTopShelf = true;
      SystemShelfService().topShelfImages = TopShelfImages(
        fetch: (url) async => File('${tmp.path}/src')..writeAsBytesSync([1, 2, 3]),
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'isSupported':
            return true;
          case 'imageDirectory':
            return imageDirectoryOverride ?? '${tmp.path}/TopShelfImages';
          case 'sync':
            final file = watched;
            if (file != null) watchedExistedAtSync.add(file.existsSync());
            syncs.add(call.arguments as Map<Object?, Object?>);
            return true;
        }
        return null;
      });
    });

    tearDown(() async {
      // load() and setTopShelfHero start syncs nobody awaits. Let them land
      // before the channel and the folder go away, or one finishes during
      // the next test and logs its failure there.
      var stable = 0;
      for (var i = 0, last = -1; i < 200 && stable < 10; i++, last = syncs.length) {
        stable = syncs.length == last ? stable + 1 : 0;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
      SystemShelfService.debugForceTopShelf = false;
      SystemShelfService().topShelfImages = TopShelfImages();
      tmp.deleteSync(recursive: true);
    });

    test('the hero leads the carousel, a film also in Continue Watching keeps its CW entry, no token', () async {
      final cw1 = _item('cw1').copyWith(artPath: '/art/cw1');
      aggregation.onDeckResult = () => [cw1];
      await provider.load();
      await syncWith(['cw1']);

      provider.setTopShelfHero([film('h1'), cw1, film('h2')]);
      final args = await syncWith(['h1', 'h2', 'cw1']);
      for (final item in args['carousel']! as List) {
        expect((item as Map)['imageUri'] as String, startsWith('file://'));
      }
      expect(args['carousel'].toString(), isNot(contains('s3cr3t')));
    });

    test('hiding a library takes it off the shelf, also when the reload fails', () async {
      MediaItem at(String id, String library) => film(id).copyWith(libraryId: library);
      client.libraries = [
        for (final id in ['main', 'kids'])
          MediaLibrary(id: id, backend: MediaBackend.plex, title: id, kind: MediaKind.movie, serverId: 'server_1'),
      ];
      libraries.initialize(aggregation);
      await libraries.refresh();
      aggregation.onDeckResult = () => [at('cw-main', 'main'), at('cw-kids', 'kids')];
      await provider.load();
      provider.setTopShelfHero([at('h-main', 'main'), at('h-kids', 'kids')]);
      await syncWith(['h-main', 'h-kids', 'cw-main', 'cw-kids']);

      aggregation.onDeckResult = () => throw StateError('offline');
      await hiddenLibraries.hideLibrary('server_1:kids');
      final args = await syncWith(['h-main', 'cw-main']);
      expect(args['sections'].toString(), isNot(contains('cw-kids')));
    });

    // Build 360 on an Apple TV: the system refused the folder on every sync and
    // the exception stopped the sync before the row was written at all.
    test('a folder that cannot be created still syncs the Continue Watching row, without a carousel', () async {
      File('${tmp.path}/blocker').writeAsBytesSync([0]);
      imageDirectoryOverride = '${tmp.path}/blocker/TopShelfImages';
      // This file runs with logging off; the refusal line is part of the fix.
      final silent = appLogger;
      appLogger = Logger(printer: MemoryAwareLogPrinter(SimplePrinter()), level: Level.debug);
      addTearDown(() => appLogger = silent);
      MemoryLogOutput.clearLogs();
      final cw1 = _item('cw1').copyWith(artPath: '/art/cw1');
      aggregation.onDeckResult = () => [cw1];

      await provider.load();
      for (var i = 0; i < 400 && syncs.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(syncs, isNotEmpty, reason: 'the refused folder must not stop the sync');
      provider.setTopShelfHero([film('h1')]);
      await Future<void>.delayed(const Duration(milliseconds: 150));

      for (final args in syncs) {
        expect(args.containsKey('carousel'), isFalse);
        final sections = args['sections']! as List;
        expect(((sections.single as Map)['items'] as List), hasLength(1));
      }
      final messages = MemoryLogOutput.getLogs().map((e) => e.message).toList();
      expect(messages.where((m) => m.startsWith('Top Shelf artwork folder unavailable')), hasLength(1));
      expect(messages.where((m) => m.startsWith('Failed to sync system shelf')), isEmpty);
    });

    test('new instances of the same hero films do not sync again', () async {
      await provider.load();
      provider.setTopShelfHero([film('h1')]);
      await syncWith(['h1']);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final before = syncs.length;
      provider.setTopShelfHero([film('h1')]);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(syncs, hasLength(before));
    });

    test('a replaced image is deleted only after the new payload is written', () async {
      await provider.load();
      provider.setTopShelfHero([film('h1')]);
      final first = await syncWith(['h1']);
      final old = File(Uri.parse((first['carousel']! as List).single['imageUri'] as String).toFilePath());
      expect(old.existsSync(), isTrue);

      watched = old;
      provider.setTopShelfHero([film('h2')]);
      await syncWith(['h2']);
      expect(watchedExistedAtSync.last, isTrue, reason: 'the payload being replaced still points at it');
      // The delete runs after the channel call returns, so it lands a moment
      // after the sync this test saw.
      for (var i = 0; i < 400 && old.existsSync(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(old.existsSync(), isFalse);
    });
  });
}

class _SpyLocalFolderClient extends LocalFolderClient {
  _SpyLocalFolderClient()
    : super(
        connection: LocalFolderConnection(
          id: 'local-1',
          directoryUri: '/tmp/none',
          displayName: 'Local',
          createdAt: DateTime(2026),
        ),
        cache: ApiCache.forBackend(MediaBackend.local),
      );

  int invalidations = 0;

  @override
  void invalidateScanCache() => invalidations++;
}
