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
      _item('s38e2', MediaKind.episode, 900, parentId: 's38', grandparentId: 'simpsons'),
      _item('murders-s1', MediaKind.season, 800, parentId: 'murders'),
      _item('s38', MediaKind.season, 700, parentId: 'simpsons'),
      _item('new-show', MediaKind.show, 600),
      // Out of order on purpose: the newest addition counts, not the first seen.
      _item('murders-s2e1', MediaKind.episode, 990, parentId: 'murders-s2', grandparentId: 'murders'),
    ]);

    expect(latest, {'murders': 990, 'simpsons': 900, 'new-show': 600});
    expect(latest.keys.toList(), ['murders', 'simpsons', 'new-show']);
  });

  test(
    'seriesByLatestAddition loads only the missing series it needs, in one call, keeping their own addedAt',
    () async {
      final calls = <List<String>>[];
      final shows = await seriesByLatestAddition(
        [
          _item('s38e1', MediaKind.episode, 900, grandparentId: 'simpsons'),
          _item('listed', MediaKind.show, 800),
          _item('murders-s1', MediaKind.season, 700, parentId: 'murders'),
          _item('beyond-e1', MediaKind.episode, 600, grandparentId: 'beyond'),
        ],
        fetchSeries: (ids) async {
          calls.add(ids);
          return [for (final id in ids) _item(id, MediaKind.show, 100)];
        },
        serverLabel: 'test',
        limit: 3,
      );

      expect(shows.map((s) => s.id), ['simpsons', 'listed', 'murders']);
      expect(shows.map((s) => s.lastContentAddedAt), [900, 800, 700]);
      expect(shows.map((s) => s.addedAt), [100, 800, 100]);
      expect(calls, [
        ['simpsons', 'murders'],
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
      [_item('e1', MediaKind.episode, 900, grandparentId: 'show')],
      // A backend that answers the series id with something that is not a show.
      fetchSeries: (ids) async => [for (final id in ids) _item(id, MediaKind.season, 100)],
      serverLabel: 'test',
    );
    expect(shows, isEmpty);
  });

  test('one series that cannot be read is left out, all of them is a failure', () async {
    Future<MediaItem?> read(String id) async => id == 'gone' ? null : throw StateError('no answer about $id');
    expect(await loadSeriesOneByOne(['gone', 'x'], fetchOne: read, serverLabel: 'test'), isEmpty);
    await expectLater(loadSeriesOneByOne(['x', 'y'], fetchOne: read, serverLabel: 'test'), throwsStateError);
  });
}
