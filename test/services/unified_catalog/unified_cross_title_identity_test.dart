/// One title under two names on two servers is still one card.
///
/// Verder kijken used to compare series numbers only inside a shared title
/// bucket, so "La Casa de Papel" on one server and "Money Heist" on the other
/// stayed two cards. A Plex library on an old agent kept its number in the
/// guid, where the carried-id path did not look. Both are covered here, plus
/// the session cache that keeps the extra lookups from repeating.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/unified/canonical_media_identity.dart';
import 'package:pleya/media/unified/carried_external_ids.dart';
import 'package:pleya/media/unified/identity_evidence.dart';
import 'package:pleya/media/unified/unified_media_group.dart';
import 'package:pleya/media/unified/unified_media_source.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/unified_catalog/continue_watching_card_ids.dart';
import 'package:pleya/services/unified_catalog/home_projection_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/pleya_server_client.dart';
import 'package:pleya/services/unified_catalog/grouping_service.dart';
import 'package:pleya/services/unified_catalog/identity_lookup_cache.dart';
import 'package:pleya/services/unified_catalog/identity_resolver.dart';
import 'package:pleya/utils/external_ids.dart';

MediaItem _episode(
  String id, {
  required String show,
  required String showId,
  required String server,
  int season = 1,
  int episode = 8,
  int? lastViewedAt,
  String? aired,
  MediaBackend backend = MediaBackend.plex,
}) => MediaItem(
  id: id,
  backend: backend,
  kind: MediaKind.episode,
  title: 'Episode',
  grandparentId: showId,
  grandparentTitle: show,
  parentIndex: season,
  index: episode,
  serverId: server,
  serverName: server,
  lastViewedAt: lastViewedAt,
  originallyAvailableAt: aired,
);

/// The Verder kijken pipeline both call sites run (`home_projection_service.dart`
/// and `data_aggregation_service.dart`), with [seriesIds] as the servers' answers.
Future<({List<UnifiedMediaGroup> groups, List<String> lookups})> _continueWatching(
  List<MediaItem> items,
  Map<String, ExternalIds> seriesIds, {
  List<String?>? lookupKeys,
}) async {
  final lookups = <String>[];
  final resolver = UnifiedIdentityResolver(
    fetchExternalIds: (serverId, targetId) async {
      lookups.add('$serverId:$targetId');
      return seriesIds['$serverId:$targetId'] ?? const ExternalIds();
    },
  );
  final keys = lookupKeys ?? continueWatchingLookupKeys(items);
  final evidence = await resolver.resolveEvidence([
    for (final (i, item) in items.indexed)
      ResolvableItem(
        item: item,
        scope: continueWatchingScope(item) ?? '',
        bucketKeyOverride: keys[i],
        externalIdTarget: continueWatchingExternalIdTarget(item),
        externalIdDiscriminator: continueWatchingOrdinal(item),
      ),
  ]);
  final bySource = <String, IdentityEvidence>{};
  final candidates = <GroupingCandidate>[];
  for (final (i, item) in items.indexed) {
    final source = UnifiedMediaSource.fromItem(item);
    bySource[source.sourceKey] = evidence[i];
    candidates.add(GroupingCandidate(source: source, evidence: evidence[i]));
  }
  return (
    groups: oneContinueWatchingCardPerSeries(groupUnifiedMediaSources(candidates, allowWeakFallback: false), bySource),
    lookups: lookups,
  );
}

class _CountingClient implements MediaServerClient {
  _CountingClient(this._serverId, this.answer, {this.onDeck = const []});
  final String _serverId;
  Future<ExternalIds> Function(String id) answer;
  final List<MediaItem> onDeck;
  int calls = 0;

  @override
  Future<List<MediaItem>> fetchContinueWatching({int? count}) async => onDeck;

  @override
  ServerId get serverId => ServerId(_serverId);

  @override
  Future<ExternalIds> fetchExternalIds(String itemId) {
    calls++;
    return answer(itemId);
  }

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PleyaCountingClient extends _CountingClient implements PleyaServerClient {
  _PleyaCountingClient(super.serverId, super.answer);

  @override
  Future<void> closeGracefully({Duration drainTimeout = Duration.zero}) async {}

  // The manager wires its authority callbacks into a guarded client.
  @override
  dynamic noSuchMethod(Invocation invocation) => invocation.isSetter ? null : super.noSuchMethod(invocation);
}

void main() {
  group('Verder kijken across servers with differing series titles', () {
    final plex = _episode('p-e8', show: 'La Casa de Papel', showId: 'p-show', server: 'srv-plex');
    final other = _episode(
      'j-e8',
      show: 'Money Heist',
      showId: 'j-show',
      server: 'srv-jf',
      backend: MediaBackend.jellyfin,
    );
    const sameSeries = {'srv-plex:p-show': ExternalIds(tmdb: 71446), 'srv-jf:j-show': ExternalIds(tmdb: 71446)};

    test('the same episode under two series titles is one card with two sources', () async {
      final result = await _continueWatching([plex, other], sameSeries);

      expect(result.groups, hasLength(1));
      expect(result.groups.single.sources, hasLength(2));
      expect(result.lookups, unorderedEquals(['srv-plex:p-show', 'srv-jf:j-show']));
    });

    test('negative control: the title bucket alone leaves two cards and asks nothing', () async {
      final result = await _continueWatching(
        [plex, other],
        sameSeries,
        lookupKeys: [continueWatchingBucketKey(plex), continueWatchingBucketKey(other)],
      );

      expect(result.groups, hasLength(2));
      expect(result.lookups, isEmpty);
    });

    test('two different episodes of that series keep only the most recently watched card', () async {
      final older = _episode(
        'p-e7',
        show: 'La Casa de Papel',
        showId: 'p-show',
        server: 'srv-plex',
        episode: 7,
        lastViewedAt: 100,
      );
      final newer = _episode(
        'j-e8',
        show: 'Money Heist',
        showId: 'j-show',
        server: 'srv-jf',
        backend: MediaBackend.jellyfin,
        lastViewedAt: 200,
      );

      final result = await _continueWatching([older, newer], sameSeries);

      expect(result.groups.map((g) => g.sources.single.item.id), ['j-e8']);
    });

    test('series with different numbers stay apart, whatever their titles', () async {
      final result = await _continueWatching(
        [plex, other],
        const {'srv-plex:p-show': ExternalIds(tmdb: 71446), 'srv-jf:j-show': ExternalIds(tmdb: 1399)},
      );

      expect(result.groups, hasLength(2));
    });

    // DEC-215: Plex can show Menendez as a season of Monster, while Jellyfin
    // has it as its own series. The numbers now meet across the titles, so the
    // air date is what keeps S1 E1 of one from being S1 E1 of the other.
    test('one number, divided differently: S1 E1 of each never becomes one card with two sources', () async {
      final monster = _episode(
        'p-e1',
        show: 'Monster',
        showId: 'p-show',
        server: 'srv-plex',
        episode: 1,
        aired: '2022-09-21',
        lastViewedAt: 100,
      );
      final menendez = _episode(
        'j-e1',
        show: 'Menendez',
        showId: 'j-show',
        server: 'srv-jf',
        backend: MediaBackend.jellyfin,
        episode: 1,
        aired: '2024-09-19',
        lastViewedAt: 200,
      );

      final result = await _continueWatching([monster, menendez], sameSeries);

      expect(result.lookups, hasLength(2), reason: 'the numbers were compared');
      // DEC-195 leaves the most recently watched card of a proven series.
      expect(result.groups.single.sources.map((s) => s.item.id), ['j-e1']);
    });

    for (final backend in [MediaBackend.jellyfin, MediaBackend.pleyaServer]) {
      test('Plex and $backend meet on the number, a local folder never does', () async {
        final mate = _episode('m-e8', show: 'Money Heist', showId: 'j-show', server: 'srv-jf', backend: backend);
        final local = _episode(
          'l-e8',
          show: 'La Casa de Papel',
          showId: 'l-show',
          server: 'srv-local',
          backend: MediaBackend.local,
        );
        final result = await _continueWatching([plex, mate, local], sameSeries);

        expect(result.groups.map((g) => g.sources.length), [2, 1]);
      });
    }

    test('a failed lookup keeps the two cards apart instead of guessing', () async {
      final result = await _continueWatching([plex, other], const {'srv-plex:p-show': ExternalIds(tmdb: 71446)});

      expect(result.groups, hasLength(2));
    });
  });

  group('the production Verder kijken aggregation', () {
    test('folds a series that carries another title per server, and asks each server once', () async {
      MediaItem inProgress(MediaItem item) => item.copyWith(viewOffsetMs: 600000, durationMs: 2400000);
      final plexClient = _CountingClient(
        'srv-plex',
        (_) async => const ExternalIds(tmdb: 71446),
        onDeck: [inProgress(_episode('p-e8', show: 'La Casa de Papel', showId: 'p-show', server: 'srv-plex'))],
      );
      final otherClient = _CountingClient(
        'srv-jf',
        (_) async => const ExternalIds(tmdb: 71446),
        onDeck: [
          inProgress(
            _episode('j-e8', show: 'Money Heist', showId: 'j-show', server: 'srv-jf', backend: MediaBackend.jellyfin),
          ),
        ],
      );
      final manager = MultiServerManager()
        ..debugRegisterClientForTesting(plexClient)
        ..debugRegisterClientForTesting(otherClient);
      addTearDown(manager.dispose);
      final service = DataAggregationService(manager);

      final first = await service.getOnDeckFromAllServers();
      final second = await service.getOnDeckFromAllServers();

      expect(first.items, hasLength(1));
      expect(second.items, hasLength(1));
      expect([plexClient.calls, otherClient.calls], [1, 1], reason: 'the second refresh reads the session cache');
    });
  });

  group('a Verder kijken card keeps its id', () {
    MediaItem copy(String server, String id, {int episode = 8, required int viewed}) => _episode(
      id,
      show: 'Money Heist',
      showId: 'show-$server',
      server: server,
      backend: MediaBackend.jellyfin,
      episode: episode,
      lastViewedAt: viewed,
    ).copyWith(viewOffsetMs: 600000, durationMs: 2400000);

    /// The aggregation and the projection wired as in production; each entry of
    /// [rounds] is what the servers list in that refresh.
    Future<List<List<String>>> idsPerRound(String prefix, List<Map<String, MediaItem>> rounds) async {
      final decks = {'$prefix-a': <MediaItem>[], '$prefix-b': <MediaItem>[]};
      final manager = MultiServerManager();
      for (final entry in decks.entries) {
        manager.debugRegisterClientForTesting(
          _CountingClient(entry.key, (_) async => const ExternalIds(tmdb: 71446), onDeck: entry.value),
        );
      }
      addTearDown(manager.dispose);
      final aggregation = DataAggregationService(manager);
      final projection = HomeProjectionService(
        fetchExternalIds: (_, _) async => const ExternalIds(tmdb: 71446),
        cardIds: aggregation.continueWatchingCardIds,
      );
      final result = <List<String>>[];
      for (final round in rounds) {
        for (final entry in decks.entries) {
          entry.value
            ..clear()
            ..addAll([?round[entry.key]]);
        }
        final row = await projection.projectContinueWatching(
          (await aggregation.getOnDeckFromAllServers()).items,
          title: 'Verder kijken',
        );
        result.add([for (final group in row.groups) group.groupId]);
      }
      return result;
    }

    test('when the row answers with the other server\'s newer copy, and back', () async {
      final a = copy('swap-a', 'e8', viewed: 100);
      final b = copy('swap-b', 'x8', viewed: 200);
      final ids = await idsPerRound('swap', [
        {'swap-a': a},
        {'swap-a': a, 'swap-b': b},
        {'swap-b': b},
        {'swap-a': a},
      ]);
      expect(ids.map((round) => round.length), [1, 1, 1, 1]);
      expect(ids.expand((round) => round).toSet(), hasLength(1));
    });

    test('when the other server is at a later episode of the same series, and back', () async {
      final a = copy('later-a', 'e8', viewed: 100);
      final b = copy('later-b', 'x9', episode: 9, viewed: 200);
      final ids = await idsPerRound('later', [
        {'later-a': a},
        {'later-a': a, 'later-b': b},
        {'later-a': a},
      ]);
      expect(ids.map((round) => round.length), [1, 1, 1]);
      expect(ids.expand((round) => round).toSet(), hasLength(1));
    });

    test('when the other server comes online later and its list is merged in', () async {
      Future<ExternalIds> number(String id) async =>
          ExternalIds(tmdb: id == 'show-late-a' || id == 'show-late-b' ? 71446 : id.hashCode.abs());
      MediaItem own(String server, String id, int viewed) => _episode(
        id,
        show: 'Own $id',
        showId: 'own-$id',
        server: server,
        backend: MediaBackend.jellyfin,
        lastViewedAt: viewed,
      ).copyWith(viewOffsetMs: 600000, durationMs: 2400000);
      final manager = MultiServerManager()
        ..debugRegisterClientForTesting(
          _CountingClient('late-a', number, onDeck: [copy('late-a', 'e8', viewed: 100), own('late-a', 'e1', 90)]),
        );
      addTearDown(manager.dispose);
      final aggregation = DataAggregationService(manager);
      final projection = HomeProjectionService(
        fetchExternalIds: (_, id) => number(id),
        cardIds: aggregation.continueWatchingCardIds,
      );
      Future<UnifiedMediaGroup> card(List<MediaItem> items) async => (await projection.projectContinueWatching(
        items,
        title: 'Verder kijken',
      )).groups.firstWhere((g) => g.representativeSource.item.grandparentTitle == 'Money Heist');
      final first = (await aggregation.getOnDeckFromAllServers()).items;
      final before = await card(first);

      // Two titles, the shared one watched later: what Home does on a connect.
      manager.debugRegisterClientForTesting(
        _CountingClient('late-b', number, onDeck: [copy('late-b', 'x8', viewed: 200), own('late-b', 'x1', 50)]),
      );
      final late = (await aggregation.getOnDeckFromAllServers(serverIds: {'late-b'})).items;
      final after = await card(await aggregation.mergeContinueWatching(first, late));

      expect(after.representativeSource.sourceKey, 'late-b:x8', reason: 'the newer copy is what the row shows');
      expect(after.groupId, before.groupId);
    });

    test('and a card that splits again gives two different ids', () {
      final cardIds = ContinueWatchingCardIds();
      final merged = cardIds.assign([
        ['a:1', 'b:1'],
      ]).single;
      final split = cardIds.assign([
        ['b:1'],
        ['a:1'],
      ]);
      expect(split.first, merged);
      expect(split.toSet(), hasLength(2));
      expect(
        cardIds.assign([
          ['a:1'],
          ['b:1'],
        ]),
        split.reversed,
        reason: 'order does not decide once both have an id',
      );
    });
  });

  group('the row budget is wired in', () {
    final row = [
      for (var i = 0; i < 6; i++)
        _episode(
          'e$i',
          show: 'Show $i',
          showId: 'budget-$i',
          server: i.isEven ? 'budget-a' : 'budget-b',
          backend: MediaBackend.jellyfin,
          lastViewedAt: 100 - i,
        ).copyWith(viewOffsetMs: 600000, durationMs: 2400000),
    ];
    late DateTime clock;
    late List<String> asked;
    // Every question costs two seconds: the fourth would start at six.
    Future<ExternalIds> slow(String id) async {
      asked.add(id);
      clock = clock.add(const Duration(seconds: 2));
      return const ExternalIds();
    }

    setUp(() {
      clock = DateTime(2026, 12, 22, 20);
      asked = [];
    });

    test('in the aggregation', () async {
      final manager = MultiServerManager();
      for (final server in ['budget-a', 'budget-b']) {
        manager.debugRegisterClientForTesting(
          _CountingClient(server, slow, onDeck: [...row.where((item) => item.serverId == server)]),
        );
      }
      addTearDown(manager.dispose);
      final result = await DataAggregationService(manager, now: () => clock).getOnDeckFromAllServers();
      expect(result.items, hasLength(6), reason: 'the row is complete, only not compared');
      expect(asked, hasLength(3));
    });

    test('in the Home projection', () async {
      final service = HomeProjectionService(fetchExternalIds: (_, id) => slow(id), now: () => clock);
      final hub = await service.projectContinueWatching(row, title: 'Verder kijken');
      expect(hub.groups, hasLength(6));
      expect(asked, hasLength(3));
    });
  });

  group('continueWatchingLookupKeys', () {
    test('one server keeps the title bucket, so a single-server row asks nothing extra', () {
      final a = _episode('a', show: 'Harbourlight', showId: 's1', server: 'srv-plex');
      final b = _episode('b', show: 'Tidewater', showId: 's2', server: 'srv-plex');

      expect(continueWatchingLookupKeys([a, b]), [continueWatchingBucketKey(a), continueWatchingBucketKey(b)]);
    });

    test('a scope present on two servers shares one bucket per scope', () {
      final a = _episode('a', show: 'Harbourlight', showId: 's1', server: 'srv-plex');
      final b = _episode('b', show: 'Tidewater', showId: 's2', server: 'srv-jf', backend: MediaBackend.jellyfin);
      final movie = MediaItem(
        id: 'm',
        backend: MediaBackend.plex,
        kind: MediaKind.movie,
        title: 'Dune',
        serverId: 'srv-plex',
      );

      expect(continueWatchingLookupKeys([a, b, movie]), ['episode:*', 'episode:*', continueWatchingBucketKey(movie)]);
    });

    test('a local source and an episode without ordinal never join the shared bucket', () {
      final a = _episode('a', show: 'Harbourlight', showId: 's1', server: 'srv-plex');
      final local = _episode('l', show: 'Harbourlight', showId: 's9', server: 'srv-local', backend: MediaBackend.local);
      final noOrdinal = MediaItem(
        id: 'n',
        backend: MediaBackend.jellyfin,
        kind: MediaKind.episode,
        grandparentId: 's3',
        grandparentTitle: 'Harbourlight',
        serverId: 'srv-jf',
      );

      expect(continueWatchingLookupKeys([a, local, noOrdinal]), [
        continueWatchingBucketKey(a),
        continueWatchingBucketKey(local),
        null,
      ]);
    });
  });

  group('a Plex library on an old agent', () {
    MediaItem legacyPlex(String guid, {String title = 'Die Verurteilten', Map<String, Object?>? raw}) => MediaItem.plex(
      id: 'p1',
      kind: MediaKind.movie,
      title: title,
      year: 1995,
      guid: guid,
      serverId: 'srv-plex',
      serverName: 'srv-plex',
      raw: raw,
    );
    final jellyfin = MediaItem.jellyfin(
      id: 'j1',
      kind: MediaKind.movie,
      title: 'The Shawshank Redemption',
      year: 1994,
      serverId: 'srv-jf',
      serverName: 'srv-jf',
      raw: const {
        'ProviderIds': {'Imdb': 'tt0111161'},
      },
    );

    test('its guid number counts as a carried number', () {
      expect(externalIdsCarriedBy(legacyPlex('com.plexapp.agents.imdb://tt0111161?lang=de'))?.imdb, 'tt0111161');
      expect(externalIdsCarriedBy(legacyPlex('com.plexapp.agents.themoviedb://278?lang=en'))?.tmdb, 278);
    });

    test('a usable Guid array still wins over the guid', () {
      final item = legacyPlex(
        'com.plexapp.agents.imdb://tt0000001',
        raw: const {
          'Guid': [
            {'id': 'imdb://tt0111161'},
          ],
        },
      );
      expect(externalIdsCarriedBy(item)?.imdb, 'tt0111161');
    });

    test('an imdb value that is not shaped like one is no evidence', () {
      expect(externalIdsCarriedBy(legacyPlex('com.plexapp.agents.imdb://local-4521?lang=en')), isNull);
    });

    test('an unmatched or modern guid carries nothing more than before', () {
      expect(externalIdsCarriedBy(legacyPlex('com.plexapp.agents.none://abc')), isNull);
      expect(
        externalIdsCarriedBy(legacyPlex('plex://movie/abc', raw: const {'Guid': <Object>[]})),
        const ExternalIds(),
      );
    });

    test('merges with the same film under another title and year, without a request', () async {
      var calls = 0;
      final resolver = UnifiedIdentityResolver(
        fetchExternalIds: (_, _) async {
          calls++;
          return const ExternalIds();
        },
      );
      final items = [legacyPlex('com.plexapp.agents.imdb://tt0111161?lang=de'), jellyfin];
      final evidence = await resolver.resolveEvidence([
        for (final item in items)
          ResolvableItem(
            item: item,
            identity: canonicalIdentityOf(item),
            scope: 'movie',
            externalIdTarget: (serverId: item.serverId!, targetId: item.id),
          ),
      ]);
      final groups = groupUnifiedMediaSources([
        for (final (i, item) in items.indexed)
          GroupingCandidate(source: UnifiedMediaSource.fromItem(item), evidence: evidence[i]),
      ]);

      expect(groups, hasLength(1));
      expect(groups.single.sources, hasLength(2));
      expect(calls, 0);
    });
  });

  group('a caller that declines the lookup', () {
    test('still reads the numbers the item carries, so guid and number meet', () async {
      final plex = MediaItem.plex(
        id: 'p1',
        kind: MediaKind.movie,
        title: 'Léon',
        year: 1994,
        guid: 'plex://movie/5d7768296f4521001ea9c1a5',
        serverId: 'srv-plex',
        serverName: 'srv-plex',
        raw: const {
          'Guid': [
            {'id': 'tmdb://101'},
          ],
        },
      );
      final jellyfin = MediaItem.jellyfin(
        id: 'j1',
        kind: MediaKind.movie,
        title: 'Léon: The Professional',
        year: 1995,
        serverId: 'srv-jf',
        serverName: 'srv-jf',
        raw: const {
          'ProviderIds': {'Tmdb': '101'},
        },
      );
      final items = [plex, jellyfin];
      final evidence =
          await UnifiedIdentityResolver(
            fetchExternalIds: (_, _) async => fail('the numbers are on the items'),
          ).resolveEvidence([
            for (final item in items)
              // The assistant's shape: no target for an item with a stable guid.
              ResolvableItem(
                item: item,
                identity: canonicalIdentityOf(item),
                scope: 'movie',
                externalIdTarget: normalizeStableGuid(item.guid) == null
                    ? (serverId: item.serverId!, targetId: item.id)
                    : null,
              ),
          ]);
      final groups = groupUnifiedMediaSources([
        for (final (i, item) in items.indexed)
          GroupingCandidate(source: UnifiedMediaSource.fromItem(item), evidence: evidence[i]),
      ]);

      expect(groups, hasLength(1));
    });
  });

  test('a row stops asking after its budget, so a long row on a slow server cannot hold Home', () async {
    var clock = DateTime(2026, 12, 22, 20);
    final asked = <String>[];
    final fetch = withinRowBudget((serverId, targetId) async {
      asked.add(targetId);
      clock = clock.add(const Duration(seconds: 2));
      return const ExternalIds(tmdb: 1);
    }, now: () => clock);

    for (final id in ['a', 'b', 'c']) {
      expect((await fetch('srv', id)).tmdb, 1);
    }
    await expectLater(fetch('srv', 'd'), throwsA(isA<TimeoutException>()));
    expect(asked, ['a', 'b', 'c'], reason: 'six seconds in, the fourth is not asked');
  });

  group('fetchExternalIdsForIdentity', () {
    late MultiServerManager manager;
    late _CountingClient client;
    setUp(() {
      manager = MultiServerManager();
      addTearDown(manager.dispose);
      client = _CountingClient('srv-plex', (_) async => const ExternalIds(tmdb: 71446));
      manager.debugRegisterClientForTesting(client);
    });

    test('asks a server once per target and reuses the answer', () async {
      final first = await fetchExternalIdsForIdentity(manager, 'srv-plex', 'show-1');
      final second = await fetchExternalIdsForIdentity(manager, 'srv-plex', 'show-1');
      await fetchExternalIdsForIdentity(manager, 'srv-plex', 'show-2');

      expect(first, second);
      expect(client.calls, 2);
    });

    test('a failed lookup is not remembered', () async {
      client.answer = (_) async => throw StateError('offline');
      await expectLater(fetchExternalIdsForIdentity(manager, 'srv-plex', 'show-1'), throwsStateError);
      client.answer = (_) async => const ExternalIds(tmdb: 71446);

      expect((await fetchExternalIdsForIdentity(manager, 'srv-plex', 'show-1')).tmdb, 71446);
      expect(client.calls, 2);
    });

    test('an answer older than the ttl is asked again', () async {
      var clock = DateTime(2026, 11, 13, 20);
      await fetchExternalIdsForIdentity(manager, 'srv-plex', 'show-1', now: () => clock);
      clock = clock.add(identityLookupTtl + const Duration(seconds: 1));
      await fetchExternalIdsForIdentity(manager, 'srv-plex', 'show-1', now: () => clock);

      expect(client.calls, 2);
    });

    test('a slow server keeps a caller waiting once, then fails at once while the request still lands', () async {
      var clock = DateTime(2026, 11, 13, 20);
      final late = Completer<ExternalIds>();
      client.answer = (_) => late.future;
      const patience = Duration(milliseconds: 20);

      await expectLater(
        fetchExternalIdsForIdentity(manager, 'srv-plex', 'show-1', now: () => clock, patience: patience),
        throwsA(isA<TimeoutException>()),
      );
      await expectLater(
        fetchExternalIdsForIdentity(manager, 'srv-plex', 'show-2', now: () => clock, patience: patience),
        throwsA(isA<TimeoutException>()),
      );
      expect(client.calls, 1, reason: 'the second title did not wait on, or ask, the slow server');

      late.complete(const ExternalIds(tmdb: 71446));
      final answered = await fetchExternalIdsForIdentity(manager, 'srv-plex', 'show-1', now: () => clock);
      expect(answered.tmdb, 71446, reason: 'the request ran on and filled the cache');
      expect(client.calls, 1);

      clock = clock.add(identityLookupCooldown);
      client.answer = (_) async => const ExternalIds(tmdb: 1399);
      expect((await fetchExternalIdsForIdentity(manager, 'srv-plex', 'show-2', now: () => clock)).tmdb, 1399);
    });

    test('a Pleya Server answer is never remembered: its proof depends on the source of the moment', () async {
      final pleya = _PleyaCountingClient('srv-pleya', (_) async => const ExternalIds(tmdb: 71446));
      manager.debugRegisterClientForTesting(pleya);

      await fetchExternalIdsForIdentity(manager, 'srv-pleya', 'show-1');
      await fetchExternalIdsForIdentity(manager, 'srv-pleya', 'show-1');

      expect(pleya.calls, 2);
    });

    test('a server without a client throws, so the item degrades to its guid', () async {
      await expectLater(fetchExternalIdsForIdentity(manager, 'srv-gone', 'show-1'), throwsStateError);
    });
  });
}
