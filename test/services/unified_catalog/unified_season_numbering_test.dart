/// One series that two servers divide differently (hoofdstuk 11.8 of
/// docs/tvos-unified-experience.md). Plex holds Dahmer and Menendez as seasons
/// 1 and 2 of Monster; Jellyfin holds each as a series of its own, season 1.
/// All of them carry one tvdb number, so they are sources of one title.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/unified/canonical_media_identity.dart';
import 'package:pleya/media/unified/source_coverage_state.dart';
import 'package:pleya/media/unified/unified_media_source.dart';
import 'package:pleya/media/unified/unified_route_context.dart';
import 'package:pleya/services/unified_catalog/source_episode_index.dart';
import 'package:pleya/services/unified_catalog/unified_title_playback.dart';
import 'package:pleya/utils/external_ids.dart';

const _dahmer = '2022-09-21';
const _menendez = '2024-09-19';

class _Server implements MediaServerClient {
  _Server(this.episodes, {this.failing = false});

  final List<MediaItem> episodes;
  final bool failing;

  @override
  Future<List<MediaItem>> fetchPlayableDescendants(String parentId) async {
    if (failing) throw StateError('down');
    return [
      for (final e in episodes)
        if (e.grandparentId == parentId) e,
    ];
  }

  @override
  Future<List<MediaItem>> fetchChildren(String parentId) async => [
    for (final number in {
      for (final e in episodes)
        if (e.grandparentId == parentId) e.parentIndex!,
    })
      _season(parentId, number),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MediaItem _show(String server, String id) =>
    MediaItem(id: id, backend: MediaBackend.plex, kind: MediaKind.show, title: 'Monster', serverId: server);

MediaItem _season(String show, int number, {String? server}) => MediaItem(
  id: '$show-s$number',
  backend: MediaBackend.plex,
  kind: MediaKind.season,
  parentId: show,
  index: number,
  serverId: server,
);

MediaItem _ep(String server, String show, int season, int episode, String? aired, {int? viewCount}) => MediaItem(
  id: '$show-s${season}e$episode',
  backend: MediaBackend.plex,
  kind: MediaKind.episode,
  grandparentId: show,
  parentIndex: season,
  index: episode,
  serverId: server,
  originallyAvailableAt: aired,
  viewCount: viewCount,
  durationMs: 3600000,
);

List<MediaItem> _run(String server, String show, int season, String? aired, {int? viewCount}) => [
  for (var e = 1; e <= 3; e++) _ep(server, show, season, e, aired, viewCount: viewCount),
];

final _plexShow = _show('plex', 'monster');
final _dahmerShow = _show('jf', 'dahmer');
final _menendezShow = _show('jf', 'menendez');

final _plexEpisodes = [..._run('plex', 'monster', 1, _dahmer), ..._run('plex', 'monster', 2, _menendez)];

/// Jellyfin dates an episode a day later than Plex: a time zone, not a conflict.
List<MediaItem> _jellyfinEpisodes({int? menendezViews}) => [
  ..._run('jf', 'dahmer', 1, '2022-09-22'),
  ..._run('jf', 'menendez', 1, _menendez, viewCount: menendezViews),
];

UnifiedTitlePlayback _title(
  MediaItem chosen, {
  MediaItem? page,
  List<MediaItem>? items,
  List<MediaItem>? plex,
  List<MediaItem>? jellyfin,
  bool plexFails = false,
}) {
  final all = items ?? [_plexShow, _dahmerShow, _menendezShow];
  final sources = [
    for (final item in [chosen, ...all.where((i) => i.globalKey != chosen.globalKey)])
      UnifiedMediaSource.fromItem(item, externalIds: const ExternalIds(tvdb: 1)),
  ];
  final clients = <String, MediaServerClient>{
    'plex': _Server(plex ?? _plexEpisodes, failing: plexFails),
    'jf': _Server(jellyfin ?? _jellyfinEpisodes()),
  };
  return UnifiedTitlePlayback(
    routeContext: UnifiedMediaRouteContext(
      groupId: 'g',
      identity: CanonicalMediaIdentity.show(title: 'Monster'),
      sourceKey: chosen.globalKey,
      pageSourceKey: (page ?? chosen).globalKey,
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

Iterable<String> _ids(List<MediaItem> items) => items.map((i) => i.id);

void main() {
  group('a play', () {
    test('does not start another episode that has the same number', () async {
      final title = _title(_plexShow, page: _menendezShow);

      final target = await title.targetFor(_ep('jf', 'menendez', 1, 1, _menendez));

      expect(target.item.id, 'menendez-s1e1');
    });

    test('still starts on the chosen server where the numbers do agree', () async {
      final title = _title(_dahmerShow, page: _plexShow);

      expect((await title.targetFor(_plexEpisodes.first)).item.id, 'dahmer-s1e1');
    });

    test('an episode group out of Verder kijken counts on its own date', () async {
      final mine = _ep('jf', 'menendez', 1, 1, _menendez);
      final title = _title(_plexEpisodes.first, items: [_plexEpisodes.first, mine], plexFails: true);

      expect((await title.targetFor(mine)).item.id, 'menendez-s1e1');
    });

    test('does not go on with the same season under its other number', () async {
      final title = _title(_menendezShow);

      expect(await title.neighbourOf(_ep('jf', 'menendez', 1, 3, _menendez), forward: true), isNull);
    });

    test('goes on into the next season where the numbers agree', () async {
      final title = _title(_dahmerShow);

      final next = await title.neighbourOf(_ep('jf', 'dahmer', 1, 3, '2022-09-22'), forward: true);

      expect(next?.id, 'monster-s2e1');
    });
  });

  test('a finished season elsewhere does not move the page on by its number', () async {
    final title = _title(_plexShow, jellyfin: _jellyfinEpisodes(menendezViews: 1));

    expect((await title.onDeckAcross(_plexEpisodes.first))?.id, 'monster-s1e1');
  });

  group('without a season in common, the same episodes under another number', () {
    final plexSecond = _run('plex', 'monster', 2, _menendez);

    test('do not follow the finale', () async {
      final title = _title(_menendezShow, items: [_plexShow, _menendezShow], plex: plexSecond);

      expect(await title.neighbourOf(_ep('jf', 'menendez', 1, 3, _menendez), forward: true), isNull);
    });

    test('are not where a finished season goes on', () async {
      final title = _title(
        _menendezShow,
        items: [_plexShow, _menendezShow],
        plex: plexSecond,
        jellyfin: _jellyfinEpisodes(menendezViews: 1),
      );

      expect(await title.onDeckAcross(null), isNull);
    });

    test('while a real next season does follow', () async {
      final title = _title(_dahmerShow, items: [_plexShow, _dahmerShow], plex: plexSecond);

      final next = await title.neighbourOf(_ep('jf', 'dahmer', 1, 3, '2022-09-22'), forward: true);

      expect(next?.id, 'monster-s2e1');
    });
  });

  test('a season whose series sits in the grandparent field is found', () {
    final season = _season('x', 1).copyWith(parentId: null, grandparentId: 'series');

    expect(seriesIdOfItem(season), 'series');
  });

  group('a write', () {
    test('of an episode only reaches the copy that is that episode', () async {
      expect(_ids(await _title(_plexShow).copiesOf(_plexEpisodes.first)), ['dahmer-s1e1']);
      expect(await _title(_menendezShow).copiesOf(_ep('jf', 'menendez', 1, 1, _menendez)), isEmpty);
    });

    test('of a season or series does the same', () async {
      expect(_ids(await _title(_plexShow).copiesOf(_season('monster', 1, server: 'plex'))), ['dahmer-s1']);
      expect(await _title(_menendezShow).copiesOf(_season('menendez', 1, server: 'jf')), isEmpty);
      expect(_ids(await _title(_plexShow).copiesOf(_plexShow)), ['dahmer-s1']);
      expect(await _title(_menendezShow).copiesOf(_menendezShow), isEmpty);
    });

    test('of a season waits for proof: a list that does not answer marks nothing', () async {
      expect(await _title(_dahmerShow, plexFails: true).copiesOf(_season('dahmer', 1, server: 'jf')), isEmpty);
    });

    test('skips the one episode whose date disagrees', () async {
      final plex = [_ep('plex', 'monster', 1, 1, '1999-01-01'), ..._plexEpisodes.skip(1)];

      expect(await _title(_dahmerShow, plex: plex).copiesOf(_ep('jf', 'dahmer', 1, 1, '2022-09-22')), isEmpty);
    });
  });

  group('two lists are numbered alike', () {
    bool alike(List<MediaItem> a, List<MediaItem> b) => SourceEpisodes(a).numberedLike(SourceEpisodes(b));
    final mine = _run('a', 'x', 1, _dahmer);

    test('within the margin, and not beyond it', () {
      expect(alike(mine, _run('b', 'x', 1, '2022-12-20')), isTrue);
      expect(alike(mine, _run('b', 'x', 1, '2022-12-21')), isFalse);
    });

    test('with one wrong date', () {
      expect(alike(mine, [_ep('b', 'x', 1, 1, '1999-01-01'), ..._run('b', 'x', 1, _dahmer).skip(1)]), isTrue);
    });

    test('without dates', () => expect(alike(mine, _run('b', 'x', 1, null)), isTrue));

    test('when only the Specials disagree', () {
      expect(alike(_run('a', 'x', 0, _dahmer), _run('b', 'x', 0, _menendez)), isTrue);
    });

    test('not when one season of several disagrees', () {
      final first = [...mine, ..._run('a', 'x', 2, _menendez)];
      expect(alike(first, [..._run('b', 'x', 1, _dahmer), ..._run('b', 'x', 2, '2025-10-03')]), isFalse);
    });
  });
}
