/// Two servers that number some episodes of one series differently, in seasons
/// that look alike on the whole (hoofdstuk 11.8 of
/// docs/tvos-unified-experience.md). A number may not carry a play, a position
/// or a mark to another real episode. Whole seasons that mean something else
/// are in `unified_season_numbering_test.dart`.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/episode_collection.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/unified/canonical_media_identity.dart';
import 'package:pleya/media/unified/identity_evidence.dart';
import 'package:pleya/media/unified/source_coverage_state.dart';
import 'package:pleya/media/unified/unified_media_source.dart';
import 'package:pleya/media/unified/unified_route_context.dart';
import 'package:pleya/services/unified_catalog/grouping_service.dart';
import 'package:pleya/services/unified_catalog/source_episode_index.dart';
import 'package:pleya/services/unified_catalog/unified_copy_proof.dart';
import 'package:pleya/services/unified_catalog/unified_title_playback.dart';
import 'package:pleya/utils/external_ids.dart';

class _Server implements MediaServerClient {
  _Server(this.episodes, {this.failing = false});
  final List<MediaItem> episodes;
  final bool failing;

  @override
  Future<List<MediaItem>> fetchPlayableDescendants(String parentId) async =>
      failing ? throw StateError('down') : episodes;

  @override
  Future<List<MediaItem>> fetchChildren(String parentId) async => [
    for (final n in {for (final e in episodes) e.parentIndex!}) _season(parentId, n),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MediaItem _show(String server) =>
    MediaItem(id: server, backend: MediaBackend.plex, kind: MediaKind.show, title: 'X', serverId: server);

MediaItem _season(String show, int n) => MediaItem(
  id: '$show-s$n',
  backend: MediaBackend.plex,
  kind: MediaKind.season,
  parentId: show,
  index: n,
  serverId: show,
);

/// [name] is the real episode, [tmdb] its own number where Plex (`Guid`) and
/// Jellyfin (`ProviderIds`) put it.
MediaItem _ep(
  String server,
  int season,
  int? number,
  String name, {
  String? aired,
  int minutes = 45,
  int? viewed,
  int? offsetMin,
  int? tmdb,
  int? end,
}) => MediaItem(
  id: '$server:$name',
  backend: server == 'plex' ? MediaBackend.plex : MediaBackend.jellyfin,
  kind: MediaKind.episode,
  title: name,
  grandparentId: server,
  parentId: '$server-s$season',
  parentIndex: season,
  index: number,
  serverId: server,
  originallyAvailableAt: aired,
  durationMs: minutes * 60000,
  viewCount: viewed,
  viewOffsetMs: offsetMin == null ? null : offsetMin * 60000,
  raw: {
    if (tmdb != null && server == 'plex')
      'Guid': [
        {'id': 'tmdb://$tmdb'},
      ],
    if (tmdb != null && server != 'plex') 'ProviderIds': {'Tmdb': '$tmdb'},
    'IndexNumberEnd': ?end,
  },
);

UnifiedTitlePlayback _title(
  String chosen, {
  required List<MediaItem> plex,
  required List<MediaItem> jf,
  List<MediaItem>? third,
  bool plexFails = false,
}) {
  final sources = [
    for (final s in [chosen, chosen == 'plex' ? 'jf' : 'plex', if (third != null) 'third'])
      UnifiedMediaSource.fromItem(_show(s), externalIds: const ExternalIds(tvdb: 1)),
  ];
  final clients = <String, MediaServerClient>{
    'plex': _Server(plex, failing: plexFails),
    'jf': _Server(jf),
    'third': _Server(third ?? const []),
  };
  return UnifiedTitlePlayback(
    routeContext: UnifiedMediaRouteContext(
      groupId: 'g',
      identity: CanonicalMediaIdentity.show(title: 'X'),
      sourceKey: sources.first.sourceKey,
      pageSourceKey: sources.first.sourceKey,
      titleSources: sources,
      availableSourceKeys: [for (final s in sources) s.sourceKey],
      coverage: SourceCoverageState.none,
      intent: UnifiedActivationIntent.details,
    ),
    sources: sources,
    gate: UnifiedSourceGate(
      clientFor: (id) => clients[id.value],
      isOnline: (_) => true,
      isAuthRejected: (_) => false,
      isVisible: (_) => true,
      isOwn: (_) => true,
      hiddenLibraryKeys: () => const {},
      isRestrictedProfile: () async => false,
    ),
  );
}

Future<List<String>> _written(UnifiedTitlePlayback title, MediaItem item) async => [
  for (final c in await title.copiesOf(item)) c.id,
];

String _week(int n) => DateTime.utc(2024, 1, 1 + 7 * n).toIso8601String().substring(0, 10);

/// One season, one episode a week. [from] is the first number.
List<MediaItem> _weekly(String server, Iterable<int> weeks, {int from = 1, bool ids = false, int? viewed}) => [
  for (final (i, week) in weeks.indexed)
    _ep(server, 1, from + i, 'week$week', aired: _week(week), tmdb: ids ? 100 + week : null, viewed: viewed),
];

void main() {
  group('what proves one episode', () {
    MediaItem plex(Map<String, Object?> raw, {String? guid, String? aired}) =>
        _ep('plex', 1, 1, 'a', aired: aired).copyWith(guid: guid, raw: raw);
    MediaItem jf(Map<String, Object?> ids, {String? aired}) =>
        _ep('jf', 1, 1, 'b', aired: aired).copyWith(guid: 'local-id', raw: {'ProviderIds': ids});
    Map<String, Object?> guids(List<String> ids) => {
      'Guid': [
        for (final id in ids) {'id': id},
      ],
    };

    test('a number of its own, whatever the dates say', () {
      final a = plex(guids(['tvdb://5']), aired: '2010-01-01');
      expect(matchEpisodes(a, jf({'Tvdb': '5'}, aired: '2020-01-01')), EpisodeMatch.same);
      expect(matchEpisodes(a, jf({'Tvdb': '6'}, aired: '2010-01-01')), EpisodeMatch.different);
    });

    test('only against the same provider', () {
      expect(matchEpisodes(plex(guids(['tvdb://5'])), jf({'Tmdb': '6'})), EpisodeMatch.unknown);
      expect(matchEpisodes(plex(guids(['tvdb://5'])), jf({'Tmdb': '5'})), EpisodeMatch.unknown);
    });

    test('numbers that contradict each other leave it to the dates', () {
      final a = plex(guids(['tmdb://1', 'imdb://tt2']), aired: '2020-01-01');
      expect(matchEpisodes(a, jf({'Tmdb': '1', 'Imdb': 'tt3'}, aired: '2020-01-01')), EpisodeMatch.unknown);
      expect(matchEpisodes(a, jf({'Tmdb': '1', 'Imdb': 'tt3'}, aired: '2021-01-01')), EpisodeMatch.different);
    });

    test('nothing that cannot be the number of an episode', () {
      expect(
        matchEpisodes(plex(guids(['tmdb://0', 'imdb://5'])), jf({'Tmdb': '7', 'Imdb': 'tt5'})),
        EpisodeMatch.unknown,
      );
      final show = _show('plex').copyWith(raw: guids(['tmdb://1']));
      expect(episodeNumbersOf(show), isEmpty);
      expect(matchEpisodes(show, jf({'Tmdb': '1'})), EpisodeMatch.unknown);
    });

    test('a plex episode guid, not one of a series or of an older agent', () {
      EpisodeMatch years(String guid) =>
          matchEpisodes(plex({}, guid: guid, aired: '2010-01-01'), plex({}, guid: guid, aired: '2020-01-01'));
      expect(years('plex://episode/1'), EpisodeMatch.same);
      expect(years('plex://show/1'), EpisodeMatch.different);
      expect(years('com.plexapp.agents.thetvdb://1/1/1'), EpisodeMatch.different);
    });

    test('a series number that stands on every episode counts for nothing', () {
      final a = SourceEpisodes([for (var n = 1; n <= 3; n++) _ep('plex', 1, n, 'p$n', aired: '201$n-01-01', tmdb: 9)]);
      final b = SourceEpisodes([for (var n = 1; n <= 3; n++) _ep('jf', 1, n, 'j$n', aired: '202$n-01-01', tmdb: 9)]);
      final other = SourceEpisodes([_ep('jf', 1, 1, 'x', tmdb: 4)]);

      expect(SourceEpisodes.match(a.all.first, a, b.all.first, b), EpisodeMatch.different, reason: 'years apart');
      expect(SourceEpisodes.match(a.all.first, a, other.all.first, other), EpisodeMatch.unknown);
    });
  });

  for (final ids in [true, false]) {
    group('dvd order against broadcast order, ${ids ? 'with' : 'without'} episode numbers', () {
      MediaItem e(String s, int n, String name, String aired, int id, {int? offsetMin}) =>
          _ep(s, 1, n, name, aired: aired, tmdb: ids ? id : null, offsetMin: offsetMin);
      final plex = [
        e('plex', 1, 'train', '2002-09-20', 11),
        e('plex', 2, 'bushwhacked', '2002-09-27', 12),
        e('plex', 3, 'jaynestown', '2002-10-18', 13, offsetMin: 20),
      ];
      final jf = [
        e('jf', 1, 'bushwhacked', '2002-09-27', 12),
        e('jf', 2, 'jaynestown', '2002-10-18', 13),
        e('jf', 3, 'train', '2002-09-20', 11),
      ];

      test('a write reaches no other episode', () async {
        expect(await _written(_title('plex', plex: plex, jf: jf), plex.first), isEmpty);
      });

      test('a play stays on the server that has the episode', () async {
        // The page can hold a row without its numbers: the list has them.
        final row = plex.first.copyWith(raw: null);
        final target = await _title('jf', plex: plex, jf: jf).targetFor(row);

        expect(target.item.id, 'plex:train');
      });

      test('a position does not come along', () async {
        final target = await _title('jf', plex: plex, jf: jf).targetFor(jf.last);

        expect((target.item.title, target.carriedResume), ('train', null));
      });

      test('a season with the same episodes in it is still one mark', () async {
        expect(await _written(_title('plex', plex: plex, jf: jf), _season('plex', 1)), ['jf-s1']);
      });
    });

    group('a weekly series whose numbers are one off, ${ids ? 'with' : 'without'} episode numbers', () {
      // Jellyfin counts the pilot as episode 1, Plex does not have it.
      final plex = _weekly('plex', [1, 2, 3, 4, 5], ids: ids);
      final jf = _weekly('jf', [0, 1, 2, 3, 4, 5], ids: ids);

      test('a write reaches no other episode', () async {
        expect(await _written(_title('plex', plex: plex, jf: jf), plex[1]), isEmpty);
      });

      test('the next episode repeats and skips nothing', () async {
        final title = _title('jf', plex: plex, jf: jf);

        expect((await title.neighbourOf(plex[1], forward: true))?.title, 'week3');
        expect((await title.neighbourOf(plex[1], forward: false))?.title, 'week1');
        expect(await title.neighbourOf(plex.last, forward: true), isNull, reason: 'week5 again, as episode 6');
      });

      test('also when the server that plays gives no list', () async {
        final title = _title('jf', plex: plex, jf: jf, plexFails: true);

        expect(await title.neighbourOf(plex[1], forward: true), isNull);
        // A third server on the numbering of Plex does know what follows.
        final third = _weekly('third', [1, 2, 3, 4, 5], ids: ids);
        final known = _title('jf', plex: plex, jf: jf, third: third, plexFails: true);
        expect((await known.neighbourOf(plex[1], forward: true))?.id, 'third:week3');
        expect((await known.neighbourOf(plex[1], forward: false))?.id, 'third:week1');
        expect((await title.targetFor(plex[1])).item.id, 'plex:week2');
      });

      test('the series goes on where it was', () async {
        final seen = [for (final e in jf) e.index! <= 3 ? e.copyWith(viewCount: 1, lastViewedAt: 5000) : e];
        // Seen on Jellyfin: weeks 0 to 2, there episode 1 to 3.
        final deck = await _title('plex', plex: plex, jf: seen).onDeckAcross(plex[2]);

        expect(deck?.title, 'week3');
      });

      test('a season mark reaches what both have, under its own number there', () async {
        expect(await _written(_title('plex', plex: plex, jf: jf), _season('plex', 1)), [
          for (var week = 1; week <= 5; week++) 'jf:week$week',
        ]);
        expect(await _written(_title('jf', plex: plex, jf: jf), _season('jf', 1)), ['plex-s1']);
      });
    });
  }

  group('an episode the other server has first and knows nothing about', () {
    for (final ids in [true, false]) {
      final plex = _weekly('plex', [1, 2, 3, 4], ids: ids);
      final jf = [
        _ep('jf', 1, 1, 'pilot'),
        ..._weekly('jf', [1, 2, 3, 4], from: 2, ids: ids),
      ];
      final name = ids ? 'with' : 'without';

      test('gets no mark, $name episode numbers', () async {
        final title = _title('plex', plex: plex, jf: jf);

        expect(await _written(title, plex.first), isEmpty);
        expect(await _written(title, _season('plex', 1)), ['jf:week1', 'jf:week2', 'jf:week3', 'jf:week4']);
      });

      test('does not play for it, $name episode numbers', () async {
        final title = _title('jf', plex: plex, jf: jf);

        expect((await title.targetFor(plex.first)).item.id, 'plex:week1');
        expect((await title.neighbourOf(plex[1], forward: false))?.id, 'plex:week1');
      });

      test('gets no position, $name episode numbers', () async {
        final started = [plex.first.copyWith(viewOffsetMs: 1200000), ...plex.skip(1)];
        final target = await _title('jf', plex: started, jf: jf).targetFor(jf.first);

        expect((target.item.id, target.carriedResume), ('jf:pilot', null));
      });
    }

    // The dates agree everywhere, so only the number in the list can tell.
    test('is found by number in a season out on one day', () async {
      final plex = [for (var n = 1; n <= 3; n++) _ep('plex', 1, n, 'e$n', aired: '2024-05-01', tmdb: n)];
      final jf = [
        _ep('jf', 1, 1, 'extra', aired: '2024-05-01'),
        for (var n = 1; n <= 3; n++) _ep('jf', 1, n + 1, 'e$n', aired: '2024-05-01', tmdb: n),
      ];

      expect(await _written(_title('plex', plex: plex, jf: jf), plex.first), isEmpty);
      expect(
        await _written(_title('jf', plex: plex, jf: jf), jf.first),
        isEmpty,
        reason: 'nor the other way',
      );
    });

    // Two episodes of one evening share a date, which says nothing by itself.
    test('one without a date in a season that has not moved keeps its number', () async {
      final plex = [_ep('plex', 1, 1, 'e1', aired: '2024-01-01'), _ep('plex', 1, 2, 'e2', aired: '2024-01-01')];
      final jf = [_ep('jf', 1, 1, 'e1'), _ep('jf', 1, 2, 'e2', aired: '2024-01-01')];

      expect(await _written(_title('plex', plex: plex, jf: jf), plex.first), ['jf:e1']);
    });

    test('one evening with two episodes in a season that did move keeps both', () async {
      final evening = [('w1', 1), ('w2', 2), ('w2b', 2), ('w3', 3)];
      final plex = [for (final (i, e) in evening.indexed) _ep('plex', 1, i + 1, e.$1, aired: _week(e.$2))];
      final jf = [
        for (final (i, e) in evening.take(3).indexed) _ep('jf', 1, i + 1, e.$1, aired: _week(e.$2)),
        _ep('jf', 1, 4, 'extra', aired: _week(9)),
        _ep('jf', 1, 5, 'w3', aired: _week(3)),
      ];

      expect(await _written(_title('plex', plex: plex, jf: jf), plex[1]), ['jf:w2']);
      expect(await _written(_title('plex', plex: plex, jf: jf), plex[3]), isEmpty);
    });

    test('is found when the two servers date a day apart', () async {
      final plex = _weekly('plex', [1, 2, 3, 4]);
      final jf = [
        for (var n = 0; n <= 3; n++)
          _ep('jf', 1, n + 1, 'week$n', aired: DateTime.utc(2024, 1, 2 + 7 * n).toIso8601String().substring(0, 10)),
      ];

      expect(await _written(_title('plex', plex: plex, jf: jf), plex.first), isEmpty);
    });

    test("is told by the list when the page's own row lacks the number", () async {
      final plex = [_ep('plex', 1, 1, 'e1', tmdb: 1), _ep('plex', 1, 2, 'e2', tmdb: 2)];
      final jf = [_ep('jf', 1, 1, 'other', tmdb: 99), _ep('jf', 1, 2, 'e2', tmdb: 2)];

      expect(await _written(_title('plex', plex: plex, jf: jf), _ep('plex', 1, 1, 'e1')), isEmpty);
    });

    test('known limit: with nothing to go on anywhere the number counts', () async {
      final plex = [for (var n = 1; n <= 3; n++) _ep('plex', 1, n, 'e$n')];
      final jf = [_ep('jf', 1, 1, 'pilot'), for (var n = 1; n <= 3; n++) _ep('jf', 1, n + 1, 'e$n')];

      expect(await _written(_title('plex', plex: plex, jf: jf), plex.first), ['jf:pilot']);
    });
  });

  // The page's server knows no dates or numbers, so everything fits it. The
  // other two prove that they have another episode at one number.
  group('two servers that contradict each other beside a third that knows nothing', () {
    final third = [_ep('third', 1, 1, 'x1'), _ep('third', 1, 2, 'x2')];
    final plex = [
      _ep('plex', 1, 1, 'a', tmdb: 1, aired: '2024-01-01'),
      _ep('plex', 1, 2, 'b', tmdb: 2, aired: '2024-01-08'),
    ];
    final jf = [
      _ep('jf', 1, 1, 'b', tmdb: 2, aired: '2024-01-08', offsetMin: 20),
      _ep('jf', 1, 2, 'a', tmdb: 1, aired: '2024-01-01'),
    ];
    final title = _title('plex', plex: plex, jf: jf, third: third);

    test('share no position', () async {
      final target = await title.targetFor(third.first);

      expect((target.item.id, target.carriedResume), ('plex:a', null));
    });

    test('do not both get the mark, on an episode, a season or the series', () async {
      expect(await _written(title, third.first), ['plex:a']);
      expect(await _written(title, _season('third', 1)), ['plex-s1']);
      expect(await _written(title, _show('third')), ['plex-s1']);
    });

    test('do not fill each other up: the next one would be the one just seen', () async {
      final loose = _title('plex', plex: [plex.first], jf: jf, third: [third.first]);

      expect(await loose.neighbourOf(third.first, forward: true), isNull);
    });

    test('and one with another season altogether gets nothing, dated or not', () async {
      List<MediaItem> run(String server, int year) => [
        for (var n = 1; n <= 4; n++) _ep(server, 1, n, 'e$n', aired: n == 4 ? null : '$year-01-0$n'),
      ];
      final apart = _title('plex', plex: run('plex', 2022), jf: run('jf', 2024), third: third);

      expect(await _written(apart, _season('third', 1)), ['plex:e1', 'plex:e2']);
      expect(
        await _written(
          _title(
            'plex',
            plex: run('plex', 2022),
            jf: run('jf', 2024),
            third: [for (var n = 1; n <= 4; n++) _ep('third', 1, n, 'x$n')],
          ),
          _season('third', 1),
        ),
        ['plex-s1'],
      );
    });

    test('a proven copy goes before one that only shares the number', () async {
      MediaItem at(String server, Map<String, String> ids) =>
          _ep(server, 1, 1, 'e').copyWith(raw: {'ProviderIds': ids});
      final mixed = _title(
        'plex',
        plex: [_ep('plex', 1, 1, 'e', tmdb: 1)],
        jf: [
          at('jf', {'Imdb': 'tt2'}),
        ],
        third: [
          at('third', {'Imdb': 'tt1', 'Tmdb': '1'}),
        ],
      );

      expect(await _written(mixed, _ep('plex', 1, 1, 'e', tmdb: 1)), ['third:e']);
    });

    test('one that is longer than the other loses nothing', () async {
      List<MediaItem> run(String server, int count) => [
        for (var n = 1; n <= count; n++) _ep(server, 1, n, 'e$n', aired: _week(n), tmdb: n),
      ];
      final uneven = _title(
        'plex',
        plex: run('plex', 2),
        jf: run('jf', 4),
        third: [for (var n = 1; n <= 4; n++) _ep('third', 1, n, 'x$n')],
      );

      expect(await _written(uneven, _season('third', 1)), ['plex-s1', 'jf-s1']);
    });
  });

  group('a whole season out on one day, in another order', () {
    const day = '2024-05-01';
    List<MediaItem> pair(String s, String first, String second, {required bool ids}) => [
      _ep(s, 1, 1, first, aired: day, tmdb: ids ? first.codeUnitAt(0) : null),
      _ep(s, 1, 2, second, aired: day, tmdb: ids ? second.codeUnitAt(0) : null),
    ];

    test('is told apart by the numbers of the episodes', () async {
      final plex = pair('plex', 'a', 'b', ids: true);

      expect(await _written(_title('plex', plex: plex, jf: pair('jf', 'b', 'a', ids: true)), plex.first), isEmpty);
    });

    test('known limit: without them the number still counts', () async {
      final plex = pair('plex', 'a', 'b', ids: false);

      expect(await _written(_title('plex', plex: plex, jf: pair('jf', 'b', 'a', ids: false)), plex.first), ['jf:b']);
    });

    test('an episode only one server has still fills the gap', () async {
      List<MediaItem> run(String s, int n) => [for (var i = 1; i <= n; i++) _ep(s, 1, i, 'e$i', aired: day)];
      final title = _title('plex', plex: run('plex', 2), jf: run('jf', 4));

      expect((await title.neighbourOf(run('plex', 2).last, forward: true))?.id, 'jf:e3');
      expect(await _written(title, _season('plex', 1)), ['jf:e1', 'jf:e2']);
    });
  });

  test('known limit: a server without dates or numbers is matched on number', () async {
    final plex = _weekly('plex', [1, 2], ids: true);
    final other = [_ep('jf', 1, 1, 'week2'), _ep('jf', 1, 2, 'week1')];

    expect(await _written(_title('plex', plex: plex, jf: other), plex.first), ['jf:week2']);
  });

  test('known limit: one order under dates of another source looks like it moved', () async {
    final plex = [for (var n = 1; n <= 6; n++) _ep('plex', 1, n, 'e$n', aired: _week(n <= 3 ? 1 : n - 2))];
    final title = _title('plex', plex: plex, jf: _weekly('jf', [1, 2, 3, 4, 5, 6]));

    expect([for (final e in plex) (await _written(title, e)).length], [1, 0, 0, 0, 0, 0]);
  });

  test('known limit: a daily series that is one off looks like a time zone', () async {
    String day(int n) => DateTime.utc(2024, 1, n).toIso8601String().substring(0, 10);
    final plex = [for (var n = 1; n <= 9; n++) _ep('plex', 1, n, 'd$n', aired: day(n + 1))];
    final jf = [for (var n = 1; n <= 9; n++) _ep('jf', 1, n, 'd${n - 1}', aired: day(n))];

    expect(await _written(_title('plex', plex: plex, jf: jf), plex[4]), ['jf:d4']);
  });

  test('a daily series a time zone apart is one numbering', () async {
    String day(int n) => DateTime.utc(2024, 1, n).toIso8601String().substring(0, 10);
    final plex = [for (var n = 1; n <= 9; n++) _ep('plex', 1, n, 'd$n', aired: day(n))];
    final jf = [for (var n = 1; n <= 9; n++) _ep('jf', 1, n, 'd$n', aired: day(n + 1))];

    expect(await _written(_title('plex', plex: plex, jf: jf), plex[4]), ['jf:d5']);
    expect((await _title('jf', plex: plex, jf: jf).targetFor(plex[4])).item.id, 'jf:d5');
  });

  group('Specials', () {
    List<MediaItem> run(String s, String special, {int? tmdb}) => [
      _ep(s, 0, 1, special, tmdb: tmdb),
      _ep(s, 0, 2, '$special 2'),
      _ep(s, 1, 1, 'pilot', aired: '2011-01-01'),
    ];

    test('a play does not start another one', () async {
      final plex = run('plex', 'christmas');
      final title = _title('jf', plex: plex, jf: run('jf', 'making of'));

      expect((await title.targetFor(plex.first)).item.title, 'christmas');
      expect((await title.neighbourOf(plex.first, forward: true))?.id, 'plex:christmas 2');
      expect((await title.targetFor(plex.last)).item.id, 'jf:pilot', reason: 'the series itself still switches');
    });

    test('a proven one does play from the chosen server', () async {
      final plex = run('plex', 'christmas', tmdb: 7);
      final title = _title('jf', plex: plex, jf: run('jf', 'christmas', tmdb: 7));

      expect((await title.targetFor(plex.first)).item.id, 'jf:christmas');
    });

    test('a write reaches none', () async {
      final plex = run('plex', 'christmas', tmdb: 7);
      final title = _title('plex', plex: plex, jf: run('jf', 'christmas', tmdb: 7));

      expect(await _written(title, plex.first), isEmpty);
    });
  });

  group('one episode years apart in a season that agrees', () {
    List<MediaItem> run(String s, String first, String aired, {int? tmdb}) => [
      _ep(s, 1, 1, first, aired: aired, tmdb: tmdb),
      for (var n = 2; n <= 4; n++) _ep(s, 1, n, 'e$n', aired: _week(n)),
    ];
    final plex = run('plex', 'pilot', '2017-01-01');

    test('does not play as the other one', () async {
      final title = _title('jf', plex: plex, jf: run('jf', 'new pilot', _week(1)));

      expect((await title.targetFor(plex.first)).item.title, 'pilot');
      expect((await title.neighbourOf(plex.first, forward: true))?.id, 'jf:e2', reason: 'the rest still switches');
    });

    test('is one episode after all when its number says so', () async {
      final numbered = run('plex', 'pilot', '2017-01-01', tmdb: 3);
      final title = _title('jf', plex: numbered, jf: run('jf', 'pilot', _week(1), tmdb: 3));

      expect((await title.targetFor(numbered.first)).item.id, 'jf:pilot');
    });
  });

  group('two episodes in one file on Jellyfin', () {
    final plex = [for (var n = 1; n <= 3; n++) _ep('plex', 1, n, 'e$n', aired: '2020-01-0$n')];
    List<MediaItem> jf({int? viewed}) => [
      _ep('jf', 1, 1, 'e1+e2', aired: '2020-01-01', minutes: 90, end: 2, viewed: viewed),
      _ep('jf', 1, 3, 'e3', aired: '2020-01-03'),
    ];

    test('episode 3 comes after it, and it comes before episode 3', () async {
      final title = _title('jf', plex: plex, jf: jf());

      expect((await title.neighbourOf(jf().first, forward: true, queued: jf().last))?.title, 'e3');
      expect((await title.neighbourOf(jf().last, forward: false, queued: jf().first))?.title, 'e1+e2');
    });

    test('a play on Plex still goes from the first to the second', () async {
      final title = _title('plex', plex: plex, jf: jf());

      expect((await title.neighbourOf(plex.first, forward: true, queued: plex[1]))?.id, 'plex:e2');
    });

    test('the series goes on at episode 3', () async {
      final deck = await _title('jf', plex: plex, jf: jf(viewed: 1)).onDeckAcross(jf().last);

      expect(deck?.title, 'e3');
    });

    test('a season mark counts both episodes of the file', () async {
      expect(await _written(_title('jf', plex: plex, jf: jf()), _season('jf', 1)), ['plex-s1']);
      expect(await _written(_title('plex', plex: plex, jf: jf()), _season('plex', 1)), ['jf-s1']);
      expect(await _written(_title('plex', plex: [plex.first, plex.last], jf: jf()), _season('plex', 1)), ['jf:e3']);
    });
  });

  group('a mark on a season', () {
    test('leaves the episodes alone that this server does not have in it', () async {
      final title = _title('plex', plex: _weekly('plex', [1, 2, 3]), jf: _weekly('jf', [1, 2, 3, 4, 5, 6]));

      expect(await _written(title, _season('plex', 1)), ['jf:week1', 'jf:week2', 'jf:week3']);
      expect(await _written(title, _show('plex')), ['jf:week1', 'jf:week2', 'jf:week3']);
    });

    test('marks neither of two episodes of one evening when this server has one', () async {
      final plex = _weekly('plex', [1, 2, 3]);
      final jf = [
        for (final (i, e) in [('w0', 0), ('w1', 1), ('w2', 2), ('w2b', 2), ('w3', 3)].indexed)
          _ep('jf', 1, i + 1, e.$1, aired: _week(e.$2)),
      ];

      expect(await _written(_title('plex', plex: plex, jf: jf), _season('plex', 1)), ['jf:w1', 'jf:w3']);
    });

    test('leaves a row without a number alone, also when that is all there is', () async {
      final jf = [
        ..._weekly('jf', [1, 2]),
        _ep('jf', 1, null, 'unnumbered'),
      ];
      final loose = [for (var n = 1; n <= 3; n++) _ep('jf', 1, null, 'loose$n')];

      expect(await _written(_title('plex', plex: _weekly('plex', [1, 2]), jf: jf), _season('plex', 1)), [
        'jf:week1',
        'jf:week2',
      ]);
      expect(await _written(_title('plex', plex: _weekly('plex', [1, 2]), jf: loose), _season('plex', 1)), isEmpty);
    });

    test('takes an empty list of either server as no proof', () {
      final filled = SourceEpisodes(_weekly('plex', [1, 2]));
      final empty = SourceEpisodes(const []);

      expect(empty.sharedOfSeason(1, filled), isEmpty);
      expect(filled.sharedOfSeason(1, empty), isEmpty);
      expect(sharedPartOfSeason(_season('jf', 1), filled, null), isEmpty);
    });

    test('stays one mark when the seasons are the same, or this server has more', () async {
      final same = _title('plex', plex: _weekly('plex', [1, 2, 3]), jf: _weekly('jf', [1, 2, 3]));
      final more = _title('plex', plex: _weekly('plex', [1, 2, 3, 4]), jf: _weekly('jf', [1, 2, 3]));

      expect(await _written(same, _season('plex', 1)), ['jf-s1']);
      expect(await _written(more, _season('plex', 1)), ['jf-s1']);
    });

    test('a number the other server has twice, and this one not at all, is not marked along', () async {
      final jf = [
        ..._weekly('jf', [1, 2]),
        _ep('jf', 1, 3, 'x'),
        _ep('jf', 1, 3, 'y'),
      ];
      final title = _title('plex', plex: _weekly('plex', [1, 2]), jf: jf);

      expect(await _written(title, _season('plex', 1)), ['jf:week1', 'jf:week2']);
    });
  });

  test('a source that is refused costs neither the play nor the source that does match', () async {
    final plex = _weekly('plex', [1, 2, 3], ids: true);
    final title = _title(
      'jf',
      plex: plex,
      jf: _weekly('jf', [0, 1, 2, 3], ids: true),
      third: _weekly('third', [1, 2, 3], ids: true),
    );

    expect((await title.targetFor(plex[1])).item.id, 'plex:week2');
    expect((await title.targetFor(_weekly('jf', [0, 1, 2, 3], ids: true)[1])).item.id, 'jf:week1');
    expect(await _written(title, plex[1]), ['third:week2']);
  });

  test('known limit (DEC-215 point 2): one season that disagrees costs the source its place', () async {
    List<MediaItem> run(String s, String last, int id) => [
      for (var n = 1; n <= 5; n++) _ep(s, n, 1, 's$n', aired: '201$n-01-01', tmdb: n),
      _ep(s, 6, 1, 'z$last', aired: last, tmdb: id),
    ];
    final plex = run('plex', '2016-01-01', 60);

    expect(await _written(_title('plex', plex: plex, jf: run('jf', '2024-01-01', 61)), plex.first), isEmpty);
  });

  group('one number in Verder kijken', () {
    List<List<String>> cards(List<MediaItem> items) => [
      for (final group in groupUnifiedMediaSources([
        for (final item in items)
          GroupingCandidate(
            source: UnifiedMediaSource.fromItem(item),
            evidence: IdentityEvidence(
              identity: canonicalIdentityOf(item)!,
              strongTokens: externalIdTokens(scope: 'episode', ids: const ExternalIds(tvdb: 1), discriminator: 's1e1'),
            ),
          ),
      ], allowWeakFallback: false))
        [for (final source in group.sources) source.item.id],
    ];
    MediaItem e(String s, String name, {int? tmdb, String? aired}) => _ep(s, 1, 1, name, tmdb: tmdb, aired: aired);

    test('is two cards when the episodes have another number of their own', () {
      expect(cards([e('plex', 'a', tmdb: 1), e('jf', 'b', tmdb: 2)]), [
        ['plex:a'],
        ['jf:b'],
      ]);
    });

    test('a third source goes with the one it is proven to be, or stands alone', () {
      final split = [e('plex', 'a', tmdb: 1), e('jf', 'b', tmdb: 2)];

      expect(cards([...split, e('jf', 'b2', tmdb: 2)]), [
        ['plex:a'],
        ['jf:b', 'jf:b2'],
      ]);
      expect(cards([...split, e('jf', 'c')]), hasLength(3));
    });

    test('stays one card without evidence, or with a number that agrees', () {
      expect(cards([e('plex', 'a', tmdb: 1), e('jf', 'b')]), hasLength(1));
      expect(
        cards([e('plex', 'a', tmdb: 1, aired: '2010-01-01'), e('jf', 'a', tmdb: 1, aired: '2020-01-01')]),
        hasLength(1),
      );
    });
  });
}
