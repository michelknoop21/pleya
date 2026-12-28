import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/library_query.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/services/pleya_server_client.dart';

import 'pleya_fake_server.dart';

/// Browsing against a fake that speaks the real contract, cursors included.
///
/// The paging walk is the part worth testing here. The app counts in offsets
/// and the protocol pages with opaque cursors, and the translation between the
/// two is the only place in PS-3 where an off-by-one silently shows the wrong
/// titles instead of failing.
void main() {
  late PleyaFakeServer server;
  late PleyaServerClient client;

  Future<PleyaServerClient> connected(PleyaFakeServer fake) async {
    final c = fake.client();
    await c.refreshCapabilities();
    return c;
  }

  setUp(() {
    server = PleyaFakeServer();
    server.addLibrary(id: 'lib-films', title: 'Films', kind: 'movies', itemCount: 3);
    server.addLibrary(id: 'lib-series', title: 'Series', kind: 'shows', itemCount: 1);
  });

  tearDown(() => client.close());

  group('libraries', () {
    test('map to the neutral model with kinds', () async {
      client = await connected(server);
      final libraries = await client.fetchLibraries();
      expect(libraries, hasLength(2));
      expect(libraries.first.title, 'Films');
      expect(libraries.first.kind, MediaKind.movie);
      expect(libraries.last.kind, MediaKind.show);
      expect(libraries.every((l) => l.backend == MediaBackend.pleyaServer), isTrue);
    });

    test('a library of an unknown kind is hidden rather than shown unbrowsable', () async {
      server.addLibrary(id: 'lib-music', title: 'Muziek', kind: 'music');
      client = await connected(server);
      final libraries = await client.fetchLibraries();
      expect(libraries.map((l) => l.id), isNot(contains('lib-music')));
      expect(libraries, hasLength(2));
    });

    test('nothing is fetched before /info says browse is on', () async {
      client = server.client();
      final page = await client.fetchLibraryPagedContent('lib-films', query: const LibraryQuery());
      expect(page.items, isEmpty, reason: 'a client that has not heard from the server does not call its endpoints');
    });
  });

  group('movies', () {
    setUp(() {
      for (var i = 1; i <= 25; i++) {
        server.addItem(
          id: 'movie-${i.toString().padLeft(2, '0')}',
          kind: 'movie',
          title: 'Film ${i.toString().padLeft(2, '0')}',
          libraryId: 'lib-films',
          year: 2000 + i,
          durationMs: 6000000,
        );
      }
    });

    test('the first page comes back in sort order', () async {
      client = await connected(server);
      final page = await client.fetchLibraryPagedContent('lib-films', query: const LibraryQuery(limit: 10));
      expect(page.items, hasLength(10));
      expect(page.items.first.title, 'Film 01');
      expect(page.items.last.title, 'Film 10');
      expect(page.totalCount, 25);
      expect(page.items.every((item) => item.backend == MediaBackend.pleyaServer), isTrue);
    });

    test('a second page continues where the first stopped', () async {
      client = await connected(server);
      await client.fetchLibraryPagedContent('lib-films', query: const LibraryQuery(limit: 10));
      final second = await client.fetchLibraryPagedContent(
        'lib-films',
        query: const LibraryQuery(limit: 10, offset: 10),
      );
      expect(second.items.first.title, 'Film 11');
      expect(second.items.last.title, 'Film 20');
    });

    test('a library that pages smaller than the window still fills it', () async {
      // The walk used to stop after ten pages whatever they held, so a server
      // that answers four at a time returned forty items for a fifty-item
      // window while its cursor still pointed at more. One layer up a short
      // page *is* the end-of-library signal (E8), so the rest of the library
      // silently never appeared and the catalogue reported itself complete.
      final small = PleyaFakeServer(pageSizeCap: 4);
      small.addLibrary(id: 'lib-big', title: 'Groot', kind: 'movies', itemCount: 120);
      for (var i = 1; i <= 120; i++) {
        small.addItem(
          id: 'big-${i.toString().padLeft(3, '0')}',
          kind: 'movie',
          title: 'Film ${i.toString().padLeft(3, '0')}',
          libraryId: 'lib-big',
        );
      }
      client = await connected(small);

      final page = await client.fetchLibraryPagedContent('lib-big', query: const LibraryQuery(limit: 50));

      expect(page.items, hasLength(50), reason: 'the window is filled, not truncated at the walk bound');
      expect(page.items.map((i) => i.id).toSet(), hasLength(50), reason: 'and without repeating a page');
    });

    test('a resumed page reuses the stored cursor instead of walking again', () async {
      client = await connected(server);
      await client.fetchLibraryPagedContent('lib-films', query: const LibraryQuery(limit: 10));
      final before = server.requests.length;
      await client.fetchLibraryPagedContent('lib-films', query: const LibraryQuery(limit: 10, offset: 10));
      expect(
        server.requests.length - before,
        1,
        reason: 'the boundary at offset 10 was recorded, so one request is enough',
      );
    });

    test('a jump past anything scrolled walks forward rather than guessing', () async {
      client = await connected(server);
      final page = await client.fetchLibraryPagedContent('lib-films', query: const LibraryQuery(limit: 5, offset: 12));
      expect(page.items.first.title, 'Film 13');
      expect(page.items, hasLength(5));
    });

    test('the last page is short and does not loop', () async {
      client = await connected(server);
      final page = await client.fetchLibraryPagedContent('lib-films', query: const LibraryQuery(limit: 10, offset: 20));
      expect(page.items, hasLength(5));
      expect(page.items.last.title, 'Film 25');
    });

    test('a descending sort is spelled with a leading minus, not a direction parameter', () async {
      client = await connected(server);
      final page = await client.fetchLibraryPagedContent(
        'lib-films',
        query: const LibraryQuery(
          limit: 3,
          sort: LibrarySort(field: 'addedAt', direction: LibrarySortDirection.descending),
        ),
      );
      expect(server.requests.any((r) => r.contains('sort=-added_at')), isTrue);
      expect(page.items, hasLength(3));
    });

    test('a sort field the contract does not carry falls back to title, not to a 400', () async {
      client = await connected(server);
      await client.fetchLibraryPagedContent(
        'lib-films',
        query: const LibraryQuery(limit: 3, sort: LibrarySort(field: 'communityRating')),
      );
      expect(
        server.requests.any((r) => r.contains('sort=title') || r.contains('sort=-title')),
        isTrue,
        reason: 'the direction survives, the unknown field does not',
      );
      expect(server.requests.any((r) => r.contains('communityRating')), isFalse);
    });

    test('the sort sheet offers exactly what the contract accepts', () async {
      client = await connected(server);
      final sorts = await client.fetchSortOptions('lib-films');
      expect(sorts.map((s) => s.key), ['title', 'addedAt', 'year']);
    });

    test('one movie carries its version and edition', () async {
      server.addItem(
        id: 'movie-blade',
        kind: 'movie',
        title: 'Blade Runner',
        libraryId: 'lib-films',
        durationMs: 7020000,
        edition: "Director's Cut",
      );
      client = await connected(server);
      final item = await client.fetchItem('movie-blade');
      expect(item, isNotNull);
      expect(item!.kind, MediaKind.movie);
      expect(item.mediaVersions, hasLength(1));
      expect(item.mediaVersions!.single.name, "Director's Cut");
    });

    test('an item that is gone is null, not an exception', () async {
      client = await connected(server);
      expect(await client.fetchItem('does-not-exist'), isNull);
    });
  });

  group('shows, seasons and episodes', () {
    setUp(() {
      server.addItem(
        id: 'show-1',
        kind: 'show',
        title: 'How I Met Your Mother',
        libraryId: 'lib-series',
        childCount: 2,
        episodeCount: 40,
        watchedEpisodeCount: 5,
      );
      for (var s = 1; s <= 2; s++) {
        server.addItem(id: 'season-$s', kind: 'season', title: 'Season $s', parentId: 'show-1', index: s);
        for (var e = 1; e <= 3; e++) {
          server.addItem(
            id: 'ep-$s-$e',
            kind: 'episode',
            title: 'Episode $e',
            parentId: 'season-$s',
            index: e,
            durationMs: 1320000,
          );
        }
      }
    });

    test('a shows library lists shows, not episodes', () async {
      client = await connected(server);
      final page = await client.fetchLibraryPagedContent('lib-series', query: const LibraryQuery());
      expect(page.items.map((i) => i.kind).toSet(), {MediaKind.show});
    });

    test('a show carries its episode rollup', () async {
      client = await connected(server);
      final show = await client.fetchItem('show-1');
      expect(show!.childCount, 2);
      expect(show.leafCount, 40);
      expect(show.viewedLeafCount, 5);
    });

    test('children of a show are its seasons, in order', () async {
      client = await connected(server);
      final seasons = await client.fetchChildren('show-1');
      expect(seasons.map((s) => s.kind).toSet(), {MediaKind.season});
      expect(seasons.map((s) => s.index), [1, 2]);
    });

    test('an episode gets its season and its show columns filled', () async {
      client = await connected(server);
      final episodes = await client.fetchChildren('season-2');
      expect(episodes, hasLength(3));
      final first = episodes.first;
      expect(first.kind, MediaKind.episode);
      expect(first.parentId, 'season-2');
      expect(first.parentTitle, 'Season 2');
      expect(first.parentIndex, 2);
      expect(first.grandparentId, 'show-1');
      expect(first.grandparentTitle, 'How I Met Your Mother');
    });

    test('one ancestor read serves a whole page of episodes', () async {
      client = await connected(server);
      final before = server.requests.length;
      await client.fetchChildren('season-1');
      final itemReads = server.requests
          .skip(before)
          .where((r) => RegExp(r'/items/[^/]+$').hasMatch(r.split('?').first))
          .length;
      expect(itemReads, lessThanOrEqualTo(2), reason: 'three episodes share one season and one show');
    });

    test('a scan walk reads no ancestor: the list pages already carried the show and season', () async {
      server.addItem(
        id: 'show-art',
        kind: 'show',
        title: 'Met artwork',
        libraryId: 'lib-series',
        posterId: 'poster-show',
        backdropId: 'backdrop-show',
      );
      server.addItem(
        id: 'season-art',
        kind: 'season',
        title: 'Season 4',
        parentId: 'show-art',
        index: 4,
        posterId: 'poster-season',
      );
      server.addItem(id: 'ep-art', kind: 'episode', title: 'Pilot', parentId: 'season-art', index: 1);
      bool isItemRead(String r) => RegExp(r'/items/[^/]+$').hasMatch(r.split('?').first);
      List<Object?> ancestorColumns(MediaItem e) => [
        e.parentId,
        e.parentTitle,
        e.parentIndex,
        e.parentThumbPath,
        e.grandparentId,
        e.grandparentTitle,
        e.grandparentThumbPath,
        e.grandparentArtPath,
      ];

      // The rows as the detail reads fill them, from a client that never
      // listed the library.
      final cold = await connected(server);
      final viaDetail = (await cold.fetchChildrenPage('season-art', start: 0, size: 100, strictSnapshot: true)).items;
      cold.close();

      client = await connected(server);
      final before = server.requests.length;
      await client.fetchLibraryPagedContent('lib-series', query: const LibraryQuery(), strictSnapshot: true);
      await client.fetchChildrenPage('show-art', start: 0, size: 100, strictSnapshot: true);
      final page = await client.fetchChildrenPage('season-art', start: 0, size: 100, strictSnapshot: true);

      expect(server.requests.skip(before).where(isItemRead), isEmpty, reason: 'no GET /items/<id> during the walk');
      final episode = page.items.single;
      expect(episode.parentTitle, 'Season 4');
      expect(episode.parentIndex, 4);
      expect(episode.parentThumbPath, isNotNull);
      expect(episode.grandparentId, 'show-art');
      expect(episode.grandparentTitle, 'Met artwork');
      expect(episode.grandparentThumbPath, isNotNull);
      expect(episode.grandparentArtPath, isNotNull);
      expect(ancestorColumns(episode), ancestorColumns(viaDetail.single));
    });

    test('playable descendants of a show are its episodes across seasons', () async {
      client = await connected(server);
      final leaves = await client.fetchPlayableDescendants('show-1');
      expect(leaves, hasLength(6));
      expect(leaves.every((item) => item.kind == MediaKind.episode), isTrue);
    });

    test('show details resume a later started episode instead of returning no On Deck', () async {
      final fake = PleyaFakeServer(watchState: true);
      fake.addLibrary(id: 'lib-series', title: 'Series', kind: 'shows');
      fake.addItem(id: 'show', kind: 'show', title: 'Example', libraryId: 'lib-series');
      fake.addItem(id: 'season', kind: 'season', title: 'Season', parentId: 'show', index: 1);
      fake.addItem(id: 'e1', kind: 'episode', title: 'Episode 1', parentId: 'season', index: 1, durationMs: 3000000);
      fake.addItem(
        id: 'e2',
        kind: 'episode',
        title: 'Episode 2',
        parentId: 'season',
        index: 2,
        durationMs: 3000000,
        userState: const {
          'position_ms': 1500000,
          'watched': false,
          'play_count': 0,
          'updated_at': '2026-12-28T20:00:00Z',
        },
      );
      client = await connected(fake);
      final result = await client.fetchItemWithOnDeck('show');
      expect(result.onDeckEpisode?.id, 'e2');
      expect(result.onDeckEpisode?.viewOffsetMs, 1500000);
    });

    test('sequential episode queue contains all episodes of the chosen series in watch order', () async {
      server.addItem(id: 'specials', kind: 'season', title: 'Specials', parentId: 'show-1', index: 0);
      server.addItem(id: 'special-1', kind: 'episode', title: 'Special', parentId: 'specials', index: 1);
      // Natural children order can put Specials before the numbered seasons.
      server.children['show-1']!
        ..remove('specials')
        ..insert(0, 'specials');
      client = await connected(server);
      final queue = await client.fetchClientSideEpisodeQueue('show-1');
      expect(queue, isNotNull);
      expect(queue!.map((episode) => episode.id), [
        'ep-1-1',
        'ep-1-2',
        'ep-1-3',
        'ep-2-1',
        'ep-2-2',
        'ep-2-3',
        'special-1',
      ]);
      expect(queue.every((episode) => episode.backend == MediaBackend.pleyaServer), isTrue);
      expect(queue.every((episode) => episode.grandparentId == 'show-1'), isTrue);
    });

    // A season of loose downloads can hold more than a page of children
    // (Efteling Jokie is 112), so the client holds cursors for it. Those cursors
    // are only good until the server is updated.
    void addSeasonOfClips(int count) {
      server.addItem(id: 'show-clips', kind: 'show', title: 'Clips', libraryId: 'lib-series');
      server.addItem(id: 'season-clips', kind: 'season', title: 'Season 1', parentId: 'show-clips', index: 1);
      for (var i = 1; i <= count; i++) {
        server.addItem(
          id: 'clip-${i.toString().padLeft(3, '0')}',
          kind: 'episode',
          title: 'Clip ${i.toString().padLeft(3, '0')}',
          parentId: 'season-clips',
        );
      }
    }

    test('a series longer than one page keeps every episode', () async {
      addSeasonOfClips(620);
      client = await connected(server);

      final leaves = await client.fetchPlayableDescendants('show-clips');

      expect(leaves, hasLength(620));
    });

    test('a stale cursor restarts the walk from the top instead of ending the list', () async {
      addSeasonOfClips(130);
      client = await connected(server);

      final first = await client.fetchChildrenPage('season-clips', start: 0, size: 100);
      expect(first.items, hasLength(100));

      // The server was updated; the cursor the client kept for offset 100 is refused.
      server.rejectCursorRequests = 1;
      final second = await client.fetchChildrenPage('season-clips', start: 100, size: 100);

      expect(second.items.map((i) => i.title), [
        for (var i = 101; i <= 130; i++) 'Clip ${i.toString().padLeft(3, '0')}',
      ]);
    });

    test('the walk restarts once and then stops, even if the server keeps refusing', () async {
      addSeasonOfClips(130);
      client = await connected(server);
      await client.fetchChildrenPage('season-clips', start: 0, size: 100);

      server.rejectCursorRequests = 99;
      final before = server.requests.length;
      final second = await client.fetchChildrenPage('season-clips', start: 100, size: 100);

      final reads = server.requests.skip(before).where((r) => r.contains('/items/season-clips/children')).length;
      expect(second.items, isEmpty, reason: 'nothing usable came back, and that is not a crash');
      expect(reads, 3, reason: 'the refused cursor, one fresh start, and its refused cursor; no loop');
    });

    test('after a refused cursor the other stored boundaries are forgotten too', () async {
      addSeasonOfClips(330);
      client = await connected(server);
      for (final start in [0, 100, 200, 300]) {
        await client.fetchChildrenPage('season-clips', start: start, size: 100);
      }

      server.rejectCursorRequests = 1;
      await client.fetchChildrenPage('season-clips', start: 100, size: 100);

      // The boundary at 300 was issued before the refusal and is as old as the one
      // that was refused. Reusing it would be one request; walking from the fresh
      // boundary at 200 is two.
      final before = server.requests.length;
      final page = await client.fetchChildrenPage('season-clips', start: 300, size: 100);

      expect(page.items.first.title, 'Clip 301');
      expect(server.requests.length - before, 2, reason: 'the stale boundary at 300 must not be reused');
    });

    test('another failure on a stored cursor is not mistaken for a stale one', () async {
      addSeasonOfClips(130);
      client = await connected(server);
      await client.fetchChildrenPage('season-clips', start: 0, size: 100);

      server.queueFailure(pathPrefix: '/items/season-clips', status: 503);
      final before = server.requests.length;
      final second = await client.fetchChildrenPage('season-clips', start: 100, size: 100);

      expect(second.items, isEmpty);
      expect(server.requests.length - before, 1, reason: 'a 503 is not a reason to walk the whole list again');
    });

    test('an answer without a cursor problem is not retried', () async {
      addSeasonOfClips(130);
      client = await connected(server);
      await client.fetchChildrenPage('season-clips', start: 0, size: 100);

      final before = server.requests.length;
      final second = await client.fetchChildrenPage('season-clips', start: 100, size: 100);

      expect(second.items, hasLength(30));
      expect(server.requests.length - before, 1, reason: 'the stored cursor is still good, so one request');
    });

    test('a movie has no children and that is a list, not an error', () async {
      server.addItem(id: 'movie-solo', kind: 'movie', title: 'Solo', libraryId: 'lib-films', durationMs: 1000);
      client = await connected(server);
      expect(await client.fetchChildren('movie-solo'), isEmpty);
    });
  });

  group('hubs', () {
    setUp(() {
      for (var i = 1; i <= 3; i++) {
        server.addItem(id: 'recent-$i', kind: 'movie', title: 'Recent $i', libraryId: 'lib-films', durationMs: 6000000);
        server.hubs['recently_added']!.add('recent-$i');
      }
    });

    test('recently added is typed movie when every item in it is a movie', () async {
      client = await connected(server);
      final hubs = await client.fetchGlobalHubs();
      expect(hubs.single.type, 'movie');
    });

    test('recently added is typed mixed when the items disagree', () async {
      server.addItem(id: 'show-1', kind: 'show', title: 'A Show', libraryId: 'lib-series');
      server.hubs['recently_added']!.add('show-1');
      client = await connected(server);
      final hubs = await client.fetchGlobalHubs();
      expect(hubs.single.type, 'mixed');
    });

    test('an all-episode hub is typed show, so it still surfaces on Series', () async {
      // Continue Watching part-way through a season is every bit episodes;
      // MediaKind.episode carries no singleKindSurface of its own, so without
      // grouping it under `show` a row like this vanished from both Films and
      // Series no matter what it held.
      server.addItem(
        id: 'show-1',
        kind: 'show',
        title: 'A Show',
        libraryId: 'lib-series',
        childCount: 1,
        episodeCount: 1,
      );
      server.addItem(id: 'season-1', kind: 'season', title: 'Season 1', parentId: 'show-1', index: 1);
      server.addItem(id: 'ep-1', kind: 'episode', title: 'Episode 1', parentId: 'season-1', index: 1, durationMs: 1000);
      server.hubs['recently_added']!.clear();
      server.hubs['recently_added']!.add('ep-1');
      client = await connected(server);
      final hubs = await client.fetchGlobalHubs();
      expect(hubs.single.type, 'show');
    });

    test('a show and its episode together are still typed show, not mixed', () async {
      server.addItem(
        id: 'show-1',
        kind: 'show',
        title: 'A Show',
        libraryId: 'lib-series',
        childCount: 1,
        episodeCount: 1,
      );
      server.addItem(id: 'season-1', kind: 'season', title: 'Season 1', parentId: 'show-1', index: 1);
      server.addItem(id: 'ep-1', kind: 'episode', title: 'Episode 1', parentId: 'season-1', index: 1, durationMs: 1000);
      server.hubs['recently_added']!.clear();
      server.hubs['recently_added']!.addAll(['show-1', 'ep-1']);
      client = await connected(server);
      final hubs = await client.fetchGlobalHubs();
      expect(hubs.single.type, 'show');
    });

    test('recently added comes back as a home row', () async {
      client = await connected(server);
      final hubs = await client.fetchGlobalHubs();
      expect(hubs, hasLength(1));
      expect(hubs.single.identifier, 'home.recent');
      expect(hubs.single.items, hasLength(3));
    });

    test('a server without watch state is never asked for the playback hubs', () async {
      client = await connected(server);
      await client.fetchGlobalHubs();
      expect(server.requests.any((r) => r.contains('continue_watching')), isFalse);
      expect(server.requests.any((r) => r.contains('next_up')), isFalse);
    });

    test('Verder kijken is asked for even when the server leaves the watch-state flag out', () async {
      // The Verify fixture is such a server and still has a list; guarding the
      // fetch on the flag emptied Home's Verder kijken row there (PR #165).
      final id = server.hubs['recently_added']!.first;
      server.hubs['continue_watching']!.add(id);
      client = await connected(server);

      final items = await client.fetchContinueWatching(count: null);

      expect(items.map((i) => i.id), [id]);
      expect(server.requests.any((r) => r.contains('continue_watching')), isTrue);
    });

    test('empty playback rows do not reach the home screen as blank sections', () async {
      final withWatchState = PleyaFakeServer(watchState: true);
      withWatchState.addLibrary(id: 'lib-films', title: 'Films', kind: 'movies');
      withWatchState.addItem(
        id: 'recent-1',
        kind: 'movie',
        title: 'Recent 1',
        libraryId: 'lib-films',
        durationMs: 1000,
      );
      withWatchState.hubs['recently_added']!.add('recent-1');
      client = await connected(withWatchState);
      final hubs = await client.fetchGlobalHubs();
      expect(
        withWatchState.requests.any((r) => r.contains('continue_watching')),
        isTrue,
        reason: 'the server said it has watch state, so the row is worth asking for',
      );
      expect(hubs.map((h) => h.identifier), ['home.recent']);
      expect(hubs.every((h) => h.items.isNotEmpty), isTrue);
    });

    test('the identifiers are the ones the generic hub logic already knows', () async {
      final withWatchState = PleyaFakeServer(watchState: true);
      withWatchState.addLibrary(id: 'lib-films', title: 'Films', kind: 'movies');
      withWatchState.addItem(
        id: 'resume-1',
        kind: 'movie',
        title: 'Resume 1',
        libraryId: 'lib-films',
        durationMs: 1000,
        userState: const {'position_ms': 500, 'watched': false, 'play_count': 0, 'updated_at': '2026-08-18T20:12:44Z'},
      );
      withWatchState.hubs['continue_watching']!.add('resume-1');
      client = await connected(withWatchState);
      final hubs = await client.fetchGlobalHubs();
      final resume = hubs.firstWhere((h) => h.identifier == 'home.continue');
      expect(resume.isContinueWatchingHub, isTrue);
      expect(resume.usesContinueWatchingAction, isTrue);
      expect(resume.items.single.viewOffsetMs, 500);
    });

    test('a library hub is scoped to that library', () async {
      client = await connected(server);
      final hubs = await client.fetchLibraryHubs('lib-films', libraryName: 'Films');
      expect(hubs.single.libraryId, 'lib-films');
      expect(server.requests.any((r) => r.contains('library_id=lib-films')), isTrue);
    });

    test('more items for a hub resolve the hub id back to its endpoint', () async {
      client = await connected(server);
      final more = await client.fetchMoreHubItems('home.recent', limit: 2);
      expect(more, hasLength(2));
      expect(await client.fetchMoreHubItems('home.nonsense'), isEmpty);
    });

    test('next up never hands out an item of a kind it did not promise', () async {
      // Next Up is typed `episode` unconditionally in `_hub()` (it is a
      // per-episode queue, never classified from its content like the other
      // two hubs), so every reader downstream — UnifiedHubKind, the Next Up
      // card layout — was told this row only ever holds episodes. Paging
      // further into it must hold to that, or a stray item of another kind
      // would leak into a row nothing downstream expected to see one in.
      server.addItem(id: 'ep-1', kind: 'episode', title: 'Episode 1', durationMs: 1000);
      server.addItem(id: 'movie-stray', kind: 'movie', title: 'Not An Episode', durationMs: 1000);
      server.hubs['next_up']!.addAll(['ep-1', 'movie-stray']);
      client = await connected(server);
      final page = await client.fetchMoreHubItemsPage('home.nextup');
      expect(page.items.map((i) => i.id), ['ep-1']);
    });

    test('recently added shows folds the hub episodes onto their series, newest episode first', () async {
      server.addItem(
        id: 'show-old',
        kind: 'show',
        title: 'Oude serie',
        libraryId: 'lib-series',
        addedAt: '2024-01-01T00:00:00Z',
      );
      server.addItem(id: 'old-s38', kind: 'season', title: 'Seizoen 38', parentId: 'show-old', index: 38);
      server.addItem(
        id: 'old-s38e1',
        kind: 'episode',
        title: 'Nieuwe aflevering',
        parentId: 'old-s38',
        index: 1,
        durationMs: 1000,
        addedAt: '2026-12-07T20:00:00Z',
      );
      server.addItem(
        id: 'show-new',
        kind: 'show',
        title: 'Nieuwe serie',
        libraryId: 'lib-series',
        addedAt: '2026-11-01T00:00:00Z',
      );
      server.addItem(id: 'new-s1', kind: 'season', title: 'Seizoen 1', parentId: 'show-new', index: 1);
      server.addItem(
        id: 'new-s1e1',
        kind: 'episode',
        title: 'Pilot',
        parentId: 'new-s1',
        index: 1,
        durationMs: 1000,
        addedAt: '2026-11-01T00:00:00Z',
      );
      server.addItem(
        id: 'film',
        kind: 'movie',
        title: 'Film',
        libraryId: 'lib-films',
        durationMs: 1000,
        addedAt: '2026-12-08T00:00:00Z',
      );
      // The real hub holds movies and episodes only, newest first.
      server.hubs['recently_added']!.addAll(['film', 'old-s38e1', 'new-s1e1']);
      client = await connected(server);

      final shows = await client.fetchRecentlyAddedShows();

      expect(shows.map((s) => s.id), ['show-old', 'show-new']);
      expect(shows.map((s) => s.kind).toSet(), {MediaKind.show});
      expect(shows.first.lastContentAddedAt, DateTime.utc(2026, 12, 7, 20).millisecondsSinceEpoch ~/ 1000);
      // The series keeps the date it first arrived.
      expect(shows.first.addedAt, DateTime.utc(2024).millisecondsSinceEpoch ~/ 1000);
    });
  });

  group('a server that stops answering', () {
    test('snapshot reads refuse a missing response instead of certifying an empty library', () async {
      client = await connected(server);
      await expectLater(
        client.fetchLibraryPagedContent('lib-unknown', query: const LibraryQuery(), strictSnapshot: true),
        throwsA(isA<StateError>()),
      );
    });

    test('gives an empty page instead of throwing into the grid', () async {
      client = await connected(server);
      final page = await client.fetchLibraryPagedContent('lib-unknown', query: const LibraryQuery());
      expect(page.items, isEmpty);
    });

    test('offline mode does not reach the network at all', () async {
      client = await connected(server);
      final before = server.requests.length;
      client.setOfflineMode(true);
      expect(await client.fetchLibraries(), isEmpty);
      expect(server.requests.length, before);
    });
  });

  group('unknown-safe values', () {
    test('an item of a kind this build does not know never reaches the grid', () async {
      server.addItem(id: 'movie-1', kind: 'movie', title: 'Film', libraryId: 'lib-films', durationMs: 1000);
      server.items['concert-1'] = {
        'id': 'concert-1',
        'kind': 'concert',
        'title': 'Live at Wembley',
        'added_at': '2026-06-18T21:34:02Z',
        'artwork': const {'poster_id': null, 'backdrop_id': null},
        'versions': const [],
        'user_state': null,
      };
      server.libraryItems['lib-films']!.add('concert-1');
      client = await connected(server);
      final page = await client.fetchLibraryPagedContent('lib-films', query: const LibraryQuery());
      expect(page.items.map((i) => i.id), ['movie-1']);
    });
  });
}
