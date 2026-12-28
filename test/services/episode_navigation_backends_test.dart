/// The next and previous episode of a plain start, per backend, with the real
/// client of that backend behind [EpisodeNavigationService].
///
/// - Plex keeps its queue on the server: `fetchClientSideEpisodeQueue` is null
///   and the player's `_ensurePlayQueue` publishes what `/playQueues` answers.
///   That method is private to the player screen, so its two steps are repeated
///   here: [PlexClient.createShowPlayQueue], then `setPlaybackFromPlayQueue`.
/// - A local folder answers from its own scan.
/// - Jellyfin's list is asserted in `jellyfin_client_urls_test.dart` and the
///   service on its shape in `episode_navigation_service_test.dart`; Pleya
///   Server in `test/pleya_server/pleya_server_next_episode_test.dart`.
library;

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/models/plex/plex_config.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/playback_state_provider.dart';
import 'package:pleya/services/api_cache.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/episode_navigation_service.dart';
import 'package:pleya/services/local_folder_client.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/plex_client.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late BuildContext context;
  late PlaybackStateProvider playback;
  late EpisodeNavigationService navigation;

  Future<void> pumpHost(WidgetTester tester, MediaServerClient client) async {
    final manager = MultiServerManager()..debugRegisterClientForTesting(client);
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

  Future<AdjacentEpisodes> adjacentOf(WidgetTester tester, MediaItem current) async =>
      (await tester.runAsync(() => navigation.loadAdjacentEpisodes(context: context, metadata: current)))!;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    PlexApiCache.initialize(db);
    addTearDown(db.close);
  });

  group('Plex, the queue on the server', () {
    // Seasons 1 and 2, two episodes each: rating keys 11, 12, 21, 22.
    const episodes = [(1, 1), (1, 2), (2, 1), (2, 2)];
    late List<http.Request> requests;
    late PlexClient plex;

    Map<String, Object?> row(int season, int number) => {
      'ratingKey': '$season$number',
      'key': '/library/metadata/$season$number',
      'type': 'episode',
      'title': 'S${season}E$number',
      'grandparentRatingKey': '1',
      'parentRatingKey': '${season}0',
      'parentIndex': season,
      'index': number,
      'playQueueItemID': 1000 + season * 10 + number,
    };

    setUp(() {
      requests = [];
      plex = PlexClient.forTesting(
        config: PlexConfig(
          baseUrl: 'https://plex.example',
          token: 'token',
          clientIdentifier: 'client-id',
          product: 'Pleya',
          version: 'test',
          machineIdentifier: 'machine-1',
        ),
        serverId: ServerId('plex-1'),
        serverName: 'Plex',
        httpClient: MockClient((request) async {
          requests.add(request);
          if (request.method != 'POST' || request.url.path != '/playQueues') return http.Response('{}', 404);
          final start = request.url.queryParameters['key']!.split('/').last;
          return http.Response(
            jsonEncode({
              'MediaContainer': {
                'size': episodes.length,
                'playQueueID': 7,
                'playQueueSelectedItemID': 1000 + int.parse(start),
                'playQueueShuffled': false,
                'playQueueTotalCount': episodes.length,
                'playQueueVersion': 1,
                'Metadata': [for (final (season, number) in episodes) row(season, number)],
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(plex.close);
    });

    /// The player's `_ensurePlayQueue`, then `_loadAdjacentEpisodes`.
    Future<AdjacentEpisodes> play(WidgetTester tester, String ratingKey) async {
      final queue = (await tester.runAsync(
        () => plex.createShowPlayQueue(showRatingKey: '1', startingEpisodeKey: ratingKey),
      ))!;
      await tester.runAsync(() => playback.setPlaybackFromPlayQueue(queue, '1'));
      final current = queue.items!.firstWhere((e) => e.id == ratingKey);
      return adjacentOf(tester, current);
    }

    testWidgets('the client builds no list of its own', (tester) async {
      await pumpHost(tester, plex);
      expect(await tester.runAsync(() => plex.fetchClientSideEpisodeQueue('1')), isNull);
      expect(requests, isEmpty);
    });

    testWidgets('a plain start offers the next and the previous, across the season', (tester) async {
      await pumpHost(tester, plex);

      final seasonEnd = await play(tester, '12');
      expect(seasonEnd.previous?.id, '11');
      expect(seasonEnd.next?.id, '21');
      expect(seasonEnd.next?.serverId, 'plex-1');
      expect(requests.single.url.queryParameters['uri'], endsWith('/library/metadata/1/allLeaves'));
    });

    testWidgets('the last episode of the series has no next, the first no previous', (tester) async {
      await pumpHost(tester, plex);

      expect((await play(tester, '22')).next, isNull);
      expect((await play(tester, '11')).previous, isNull);
    });

    testWidgets('without the queue of the server there is no next episode', (tester) async {
      // What the service alone does for Plex: nothing, by design.
      await pumpHost(tester, plex);
      final current = PlexMediaItem(
        id: '11',
        kind: MediaKind.episode,
        title: 'S1E1',
        grandparentId: '1',
        parentIndex: 1,
        index: 1,
        serverId: 'plex-1',
      );

      expect((await adjacentOf(tester, current)).next, isNull);
    });
  });

  group('a local folder', () {
    late LocalFolderClient local;

    MediaItem episode(int season, int number) => MediaItem(
      id: 's${season}e$number',
      backend: MediaBackend.local,
      kind: MediaKind.episode,
      title: 'S${season}E$number',
      serverId: 'local-1',
      parentId: 'season-$season',
      grandparentId: 'show-1',
      parentIndex: season,
      index: number,
    );

    setUp(() {
      local = LocalFolderClient(
        connection: LocalFolderConnection(
          id: 'local-1',
          directoryUri: 'file:///tmp/media',
          displayName: 'Test',
          createdAt: DateTime(2026),
        ),
        cache: ApiCache.forBackend(MediaBackend.local),
      );
      // Scan order, not watch order.
      for (final (season, number) in [(2, 2), (1, 2), (2, 1), (1, 1)]) {
        local.cacheItemForTest(episode(season, number));
      }
    });

    testWidgets('a plain start offers the next and the previous, across the season', (tester) async {
      await pumpHost(tester, local);

      final seasonEnd = await adjacentOf(tester, episode(1, 2));
      expect(seasonEnd.previous?.id, 's1e1');
      expect(seasonEnd.next?.id, 's2e1');
    });

    testWidgets('the last episode of the series has no next, the first no previous', (tester) async {
      await pumpHost(tester, local);

      expect((await adjacentOf(tester, episode(2, 2))).next, isNull);
      expect((await adjacentOf(tester, episode(1, 1))).previous, isNull);
    });
  });
}
