/// The next and previous episode of a series that plays from Pleya Server,
/// started the plain way: from the title page of a title with one source, or
/// from Continue watching, where the player has no title context at all.
///
/// The steps are the player's own (`_loadAdjacentEpisodes`): the real
/// [PleyaServerClient] against the fake server, the real
/// [EpisodeNavigationService] and [PlaybackStateProvider], then
/// [adjacentAcrossSources] without a title.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/playback_state_provider.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/episode_navigation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/pleya_server_client.dart';
import 'package:pleya/services/unified_catalog/unified_adjacent_episodes.dart';
import 'package:provider/provider.dart';

import 'pleya_fake_server.dart';

void main() {
  late BuildContext context;
  late PlaybackStateProvider playback;
  late PleyaFakeServer server;
  late PleyaServerClient pleya;
  late EpisodeNavigationService navigation;

  /// A show with [seasons] as `{season number: episode count}`. Episode ids are
  /// `s<season>e<number>`.
  void seedShow(Map<int, int> seasons) {
    server.addItem(id: 'show', kind: 'show', title: 'Show', libraryId: 'lib-series');
    for (final MapEntry(key: season, value: count) in seasons.entries) {
      server.addItem(id: 'season$season', kind: 'season', title: 'S$season', parentId: 'show', index: season);
      for (var n = 1; n <= count; n++) {
        server.addItem(
          id: 's${season}e$n',
          kind: 'episode',
          title: 'S${season}E$n',
          parentId: 'season$season',
          index: n,
        );
      }
    }
  }

  Future<void> pumpHost(WidgetTester tester, void Function() seed) async {
    server = PleyaFakeServer();
    seed();
    await tester.runAsync(() async {
      pleya = server.client();
      await pleya.refreshCapabilities();
    });
    addTearDown(pleya.close);
    final manager = MultiServerManager()..debugRegisterClientForTesting(pleya);
    playback = PlaybackStateProvider();
    navigation = EpisodeNavigationService();
    final multiServer = MultiServerProvider(manager, DataAggregationService(manager));
    addTearDown(multiServer.dispose);
    addTearDown(playback.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<MultiServerProvider>.value(value: multiServer),
          ChangeNotifierProvider<PlaybackStateProvider>.value(value: playback),
        ],
        child: Builder(
          builder: (host) {
            context = host;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }

  /// The episode as the player holds it: the fresh read of `/items/{id}`.
  Future<MediaItem> read(WidgetTester tester, String id) async => (await tester.runAsync(() => pleya.fetchItem(id)))!;

  /// What the player shows around [current], without a title context.
  Future<AdjacentEpisodes> adjacentOf(WidgetTester tester, MediaItem current) async {
    final queued = (await tester.runAsync(() => navigation.loadAdjacentEpisodes(context: context, metadata: current)))!;
    return (await tester.runAsync(
      () =>
          adjacentAcrossSources(title: null, current: current, queued: queued, queue: playback, inWatchTogether: false),
    ))!;
  }

  int childReads() => server.requests.where((r) => r.contains('/children')).length;

  testWidgets('from the title page, an episode row offers the next and the previous', (tester) async {
    await pumpHost(tester, () => seedShow({1: 3}));
    // The row the season list of the title page starts.
    final rows = (await tester.runAsync(() => pleya.fetchChildrenPage('season1')))!.items;
    final row = rows.firstWhere((e) => e.id == 's1e2');

    final adjacent = await adjacentOf(tester, row);

    expect(adjacent.next?.id, 's1e3');
    expect(adjacent.previous?.id, 's1e1');
    expect(adjacent.next?.serverId, pleya.serverId.toString());
  });

  testWidgets('from Continue watching, without a title, the next episode is offered', (tester) async {
    await pumpHost(tester, () {
      seedShow({1: 3});
      server.acceptTick('s1e1', positionMs: 60000, at: DateTime.utc(2026, 12, 28));
      server.hubs['continue_watching']!.add('s1e1');
    });
    final shelf = (await tester.runAsync(() => pleya.fetchContinueWatching()))!;
    expect(shelf.map((e) => e.id), contains('s1e1'));

    // The shelf card, and the fresh read the player swaps it for.
    expect((await adjacentOf(tester, shelf.firstWhere((e) => e.id == 's1e1'))).next?.id, 's1e2');
    expect((await adjacentOf(tester, await read(tester, 's1e1'))).next?.id, 's1e2');
  });

  testWidgets('the next episode crosses the season, and the last of the series has none', (tester) async {
    await pumpHost(tester, () => seedShow({1: 2, 2: 2}));

    final seasonEnd = await adjacentOf(tester, await read(tester, 's1e2'));
    expect(seasonEnd.next?.id, 's2e1');

    final seasonStart = await adjacentOf(tester, await read(tester, 's2e1'));
    expect(seasonStart.previous?.id, 's1e2');

    final seriesEnd = await adjacentOf(tester, await read(tester, 's2e2'));
    expect(seriesEnd.next, isNull);
    expect(seriesEnd.previous?.id, 's2e1');

    final seriesStart = await adjacentOf(tester, await read(tester, 's1e1'));
    expect(seriesStart.previous, isNull);
  });

  testWidgets('a watched episode is still the next one', (tester) async {
    await pumpHost(tester, () {
      seedShow({1: 3});
      server.items['s1e2']!['user_state'] = {
        'position_ms': 0,
        'watched': true,
        'play_count': 1,
        'updated_at': '2026-12-01T10:00:00Z',
      };
    });

    expect((await adjacentOf(tester, await read(tester, 's1e1'))).next?.id, 's1e2');
  });

  testWidgets('Specials follow the regular seasons, never between or before them', (tester) async {
    // The server lists season 0 first. This backend carries no air date, so the
    // shared watch order (the one a local folder and a download use) puts the
    // Specials after the regular run.
    await pumpHost(tester, () => seedShow({0: 2, 1: 2}));

    final first = await adjacentOf(tester, await read(tester, 's1e1'));
    expect(first.previous, isNull);
    expect(first.next?.id, 's1e2');
    expect((await adjacentOf(tester, await read(tester, 's1e2'))).next?.id, 's0e1');
    expect((await adjacentOf(tester, await read(tester, 's0e1'))).next?.id, 's0e2');
    expect((await adjacentOf(tester, await read(tester, 's0e2'))).next, isNull);
  });

  testWidgets('an episode without a number does not break the neighbours', (tester) async {
    await pumpHost(tester, () {
      seedShow({1: 3});
      server.items['s1e2']!.remove('index');
    });

    // Without a number it sorts first in its season; every episode stays reachable.
    final order = <String>[];
    MediaItem? at = await read(tester, 's1e2');
    while (at != null) {
      order.add(at.id);
      at = (await adjacentOf(tester, at)).next;
    }
    expect(order, ['s1e2', 's1e1', 's1e3']);
  });

  testWidgets('an episode the server does not list for this profile is not offered', (tester) async {
    await pumpHost(tester, () {
      seedShow({1: 3});
      // What a profile without access gets: the row is not in the listing.
      server.children['season1']!.remove('s1e2');
    });

    expect((await adjacentOf(tester, await read(tester, 's1e1'))).next?.id, 's1e3');
  });

  testWidgets('a long series is read once, not again for every episode', (tester) async {
    await pumpHost(tester, () => seedShow({1: 150, 2: 150, 3: 60}));

    var current = await read(tester, 's1e150');
    final first = await adjacentOf(tester, current);
    expect(first.next?.id, 's2e1');
    final reads = childReads();
    // The seasons of the show, and each season in pages: not one read per episode.
    expect(reads, lessThan(12));

    for (final id in ['s2e1', 's2e2', 's3e59']) {
      current = await read(tester, id);
      await adjacentOf(tester, current);
    }
    expect((await adjacentOf(tester, await read(tester, 's3e59'))).next?.id, 's3e60');
    expect(childReads(), reads, reason: 'the list of the series is kept for the play');
  });

  testWidgets('a server that does not answer gives no next episode and no error', (tester) async {
    await pumpHost(tester, () => seedShow({1: 3}));
    final current = await read(tester, 's1e1');
    server.unreachable = true;

    final adjacent = await adjacentOf(tester, current);

    expect(adjacent.next, isNull);
    expect(adjacent.previous, isNull);
  });
}
