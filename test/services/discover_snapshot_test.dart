import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_hub.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_library.dart';
import 'package:pleya/services/api_cache.dart';
import 'package:pleya/services/discover_snapshot.dart';
import 'package:pleya/services/plex_api_cache.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    PlexApiCache.initialize(db);
    addTearDown(db.close);
  });

  MediaItem item(String id, {String? libraryId}) => MediaItem(
    id: id,
    backend: MediaBackend.plex,
    kind: MediaKind.movie,
    title: 'Movie $id',
    serverId: 'srv-1',
    libraryId: libraryId,
  );
  MediaHub hubOf(List<MediaItem> items) => MediaHub(
    id: 'hub-1',
    identifier: 'home.recent',
    title: 'Recently Added',
    type: 'movie',
    items: items,
    size: items.length,
    serverId: 'srv-1',
    serverName: 'Server',
  );
  MediaLibrary library(String id, {MediaKind kind = MediaKind.movie, bool neverHoldsTitles = false}) => MediaLibrary(
    id: id,
    backend: MediaBackend.plex,
    title: id,
    kind: kind,
    neverHoldsTitles: neverHoldsTitles,
    serverId: 'srv-1',
  );
  DiscoverSnapshot onDeck(String id) => DiscoverSnapshot(onDeck: [item(id)], hubs: const [], latestMovies: const []);
  Future<String?> shown(String profileId) async => (await DiscoverSnapshotStore(profileId).load())?.onDeck.single.id;
  Future<Map<String, dynamic>?> row(String endpoint) => ApiCache.instance.get(ServerId('discover-snapshot'), endpoint);

  test('save/load round-trips on-deck, hubs, and latest movies', () async {
    final hub = hubOf([item('a'), item('b')]);
    await DiscoverSnapshotStore(
      'p1',
    ).save(DiscoverSnapshot(onDeck: [item('deck')], hubs: [hub], latestMovies: [item('new')]));

    final loaded = await DiscoverSnapshotStore('p1').load();
    expect(loaded, isNotNull);
    expect(loaded!.onDeck.single.id, 'deck');
    expect(loaded.latestMovies.single.title, 'Movie new');
    final loadedHub = loaded.hubs.single;
    expect(loadedHub.title, 'Recently Added');
    expect(loadedHub.identifier, 'home.recent');
    expect([for (final i in loadedHub.items) i.id], ['a', 'b']);
    expect(loadedHub.items.first.serverId, 'srv-1');
  });

  test('load returns null when nothing is stored', () async {
    expect(await DiscoverSnapshotStore('p1').load(), isNull);
  });

  test('each profile has its own', () async {
    await DiscoverSnapshotStore('p1').save(onDeck('one'));
    expect(await shown('p2'), isNull);

    await DiscoverSnapshotStore('p2').save(onDeck('two'));
    expect(await shown('p1'), 'one');
    expect(await shown('p2'), 'two');
  });

  test('it survives the clearing of volatile rows', () async {
    await DiscoverSnapshotStore('p1').save(onDeck('one'));
    await ApiCache.instance.clearVolatile();
    expect(await shown('p1'), 'one');
  });

  test('a row that names no profile goes to nobody and is thrown away', () async {
    await ApiCache.instance.put(ServerId('discover-snapshot'), 'home', {
      'onDeck': [item('old').toJson()],
      'hubs': const [],
      'latestMovies': const [],
    });
    expect(await DiscoverSnapshotStore('p1').load(), isNull);
    expect(await row('home'), isNull);
  });

  test('a deleted profile leaves nothing, not even from a load that was still running', () async {
    final running = DiscoverSnapshotStore('p1');
    await running.save(onDeck('one'));
    await DiscoverSnapshotStore('p2').save(onDeck('two'));

    await DiscoverSnapshotStore.deleteForProfile('p1');
    expect(await row('home/p1'), isNull);
    await running.save(onDeck('late'));
    expect(await row('home/p1'), isNull);
    expect(await shown('p2'), 'two');

    // A profile that comes back under the same id starts over.
    await DiscoverSnapshotStore('p1').save(onDeck('again'));
    expect(await shown('p1'), 'again');
  });

  test('signing out leaves nothing of any profile', () async {
    final running = DiscoverSnapshotStore('p1');
    await running.save(onDeck('one'));
    await DiscoverSnapshotStore('p2').save(onDeck('two'));

    await DiscoverSnapshotStore.deleteAll();
    await running.save(onDeck('late'));
    expect(await shown('p1'), isNull);
    expect(await shown('p2'), isNull);
  });

  test('a session that outlived its profile does not read what the same id saved later', () async {
    final outlived = DiscoverSnapshotStore('p1');
    await DiscoverSnapshotStore.deleteForProfile('p1');
    await DiscoverSnapshotStore('p1').save(onDeck('later'));
    expect(await outlived.load(), isNull);
    expect(await shown('p1'), 'later');
  });

  test('nothing is written once the profile is no longer the current one', () async {
    var current = true;
    final save = DiscoverSnapshotStore('p1').save(onDeck('one'), isCurrentProfile: () => current);
    current = false;
    await save;
    expect(await shown('p1'), isNull);
  });

  group('visibleTo', () {
    Future<DiscoverSnapshot> reloaded(List<MediaLibrary> libraries) async {
      final items = [item('main', libraryId: 'main'), item('kids', libraryId: 'kids'), item('unknown')];
      await DiscoverSnapshotStore(
        'p1',
      ).save(DiscoverSnapshot(onDeck: items, hubs: [hubOf(items)], latestMovies: items, libraries: libraries));
      return (await DiscoverSnapshotStore('p1').load())!;
    }

    void expectShown(DiscoverSnapshot s, List<String> ids) {
      expect([for (final i in s.onDeck) i.id], ids);
      expect([
        for (final h in s.hubs)
          for (final i in h.items) i.id,
      ], ids);
      expect([for (final i in s.latestMovies) i.id], ids);
    }

    test('leaves out a hidden library and what cannot be placed', () async {
      final saved = await reloaded([library('main'), library('kids')]);
      expectShown(saved.visibleTo({}), ['main', 'kids', 'unknown']);
      expectShown(saved.visibleTo({'srv-1:kids'}), ['main']);
      expectShown(saved.visibleTo({'srv-2:kids'}), ['main', 'kids', 'unknown']);
    });

    test('a hidden library without films or series costs the rest nothing', () async {
      final saved = await reloaded([
        library('main'),
        library('kids'),
        library('music', kind: MediaKind.artist),
        library('tv', kind: MediaKind.unknown, neverHoldsTitles: true),
      ]);
      expectShown(saved.visibleTo({'srv-1:music', 'srv-1:tv'}), ['main', 'kids', 'unknown']);
    });

    test('without a list of libraries the server with a hidden one shows nothing', () async {
      final saved = await reloaded(const []);
      expectShown(saved.visibleTo({'srv-1:kids'}), const []);
      expect(saved.visibleTo({'srv-1:kids'}).hubs, isEmpty);
    });

    test('a library the list does not name may be a newer one', () async {
      final saved = await reloaded([library('main')]);
      expectShown(saved.visibleTo({'srv-1:later'}), ['main']);
    });
  });
}
