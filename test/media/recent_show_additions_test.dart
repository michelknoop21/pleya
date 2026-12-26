import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/recent_show_additions.dart';

MediaItem _item(String id, MediaKind kind, int addedAt, {String? parentId, String? grandparentId}) => MediaItem(
  id: id,
  backend: MediaBackend.plex,
  kind: kind,
  title: id,
  addedAt: addedAt,
  parentId: parentId,
  grandparentId: grandparentId,
  serverId: 'plex-1',
);

void main() {
  test('a season and an episode of one show plus a movie fold into one series at its newest addition', () {
    final latest = latestAdditionPerSeries([
      _item('movie', MediaKind.movie, 950),
      _item('s12e2', MediaKind.episode, 900, parentId: 's12', grandparentId: 'harbour'),
      _item('orchard-s1', MediaKind.season, 800, parentId: 'orchard'),
      _item('s12', MediaKind.season, 700, parentId: 'harbour'),
      _item('new-show', MediaKind.show, 600),
      // Out of order on purpose: the newest addition counts, not the first seen.
      _item('orchard-s2e1', MediaKind.episode, 990, parentId: 'orchard-s2', grandparentId: 'orchard'),
    ]);

    expect(latest, {'orchard': 990, 'harbour': 900, 'new-show': 600});
    expect(latest.keys.toList(), ['orchard', 'harbour', 'new-show']);
  });

  test(
    'seriesByLatestAddition loads only the missing series it needs, in one call, keeping their own addedAt',
    () async {
      final calls = <List<String>>[];
      final shows = await seriesByLatestAddition(
        [
          _item('s12e1', MediaKind.episode, 900, grandparentId: 'harbour'),
          _item('listed', MediaKind.show, 800),
          _item('orchard-s1', MediaKind.season, 700, parentId: 'orchard'),
          _item('beyond-e1', MediaKind.episode, 600, grandparentId: 'beyond'),
        ],
        fetchSeries: (ids) async {
          calls.add(ids);
          return [for (final id in ids) _item(id, MediaKind.show, 100)];
        },
        serverLabel: 'test',
        limit: 3,
      );

      expect(shows.map((s) => s.id), ['harbour', 'listed', 'orchard']);
      expect(shows.map((s) => s.lastContentAddedAt), [900, 800, 700]);
      expect(shows.map((s) => s.addedAt), [100, 800, 100]);
      expect(calls, [
        ['harbour', 'orchard'],
      ], reason: 'the listed show is not asked, and nothing past the limit is');
    },
  );

  test('seriesByLatestAddition keeps the listed shows when loading the others fails', () async {
    final shows = await seriesByLatestAddition(
      [_item('e1', MediaKind.episode, 900, grandparentId: 'gone'), _item('listed', MediaKind.show, 800)],
      fetchSeries: (ids) async => throw StateError('server said no'),
      serverLabel: 'test',
    );
    expect(shows.map((s) => s.id), ['listed']);
  });

  test('newest series are never left out, and stand on their newest addition when the list has one', () async {
    final shows = await seriesByLatestAddition(
      [
        _item('e1', MediaKind.episode, 900, grandparentId: 'old'),
        _item('e2', MediaKind.episode, 800, grandparentId: 'past the limit'),
      ],
      newestSeries: [
        for (final (id, at) in [('new', 850), ('older', 500), ('past the limit', 400)]) _item(id, MediaKind.show, at),
      ],
      fetchSeries: (ids) async => [for (final id in ids) _item(id, MediaKind.show, 100)],
      serverLabel: 'test',
      limit: 1,
    );
    expect(shows.map((s) => (s.id, s.lastContentAddedAt)), [
      ('old', 900),
      ('new', null),
      ('past the limit', 800),
      ('older', null),
    ]);
  });

  test('a list that names series and gives none of them is a failure', () async {
    await expectLater(
      seriesByLatestAddition(
        [_item('e1', MediaKind.episode, 900, grandparentId: 'gone')],
        fetchSeries: (_) async => const [],
        serverLabel: 'test',
      ),
      throwsStateError,
    );
    expect(
      await seriesByLatestAddition(
        [_item('film', MediaKind.movie, 900)],
        fetchSeries: (_) async => const [],
        serverLabel: 'test',
      ),
      isEmpty,
    );
  });

  test('loadSeriesOneByOne skips a series that fails', () async {
    final loaded = await loadSeriesOneByOne(
      ['a', 'broken', 'b'],
      fetchOne: (id) async => id == 'broken' ? throw StateError('no') : _item(id, MediaKind.show, 1),
      serverLabel: 'test',
    );
    expect(loaded.map((s) => s.id), ['a', 'b']);
  });

  test('seriesByLatestAddition never returns a season or episode card', () async {
    final shows = await seriesByLatestAddition(
      [_item('e1', MediaKind.episode, 900, grandparentId: 'show'), _item('listed', MediaKind.show, 800)],
      // A backend that answers the series id with something that is not a show.
      fetchSeries: (ids) async => [for (final id in ids) _item(id, MediaKind.season, 100)],
      serverLabel: 'test',
    );
    expect(shows.map((s) => s.id), ['listed']);
  });

  test('one series that cannot be read is left out, all of them is a failure', () async {
    Future<MediaItem?> read(String id) async => id == 'gone' ? null : throw StateError('no answer about $id');
    expect(await loadSeriesOneByOne(['gone', 'x'], fetchOne: read, serverLabel: 'test'), isEmpty);
    await expectLater(loadSeriesOneByOne(['x', 'y'], fetchOne: read, serverLabel: 'test'), throwsStateError);
  });
}
