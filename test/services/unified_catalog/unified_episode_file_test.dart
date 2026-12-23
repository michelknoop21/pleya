/// One file on two servers is one episode (DEC-XXX "Hetzelfde bestand is
/// dezelfde aflevering"). It may turn unknown into same, and nothing else:
/// against the number alone no mark may get lost and no wrong one may come.
library;

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/episode_collection.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_item_types.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_part.dart';
import 'package:pleya/media/media_version.dart';
import 'package:pleya/services/unified_catalog/source_episode_index.dart';
import 'package:pleya/services/unified_catalog/unified_copy_proof.dart';

const _same = EpisodeMatch.same;
const _different = EpisodeMatch.different;
const _unknown = EpisodeMatch.unknown;

/// Minutes and seconds as milliseconds.
int _ms(int minutes, [num seconds = 0]) => minutes * 60000 + (seconds * 1000).round();

MediaItem _ep(
  String server,
  int number,
  int? ms, {
  int season = 1,
  int? size,
  String? aired,
  int? tmdb,
  MediaBackend backend = MediaBackend.pleyaServer,
}) => MediaItem(
  id: '$server:$season:$number',
  backend: backend,
  kind: MediaKind.episode,
  parentIndex: season,
  index: number,
  serverId: server,
  durationMs: ms,
  originallyAvailableAt: aired,
  mediaVersions: [
    if (size != null)
      MediaVersion(
        id: 'v',
        parts: [MediaPart(id: 'p', sizeBytes: size)],
      ),
  ],
  raw: {
    if (tmdb != null && backend == MediaBackend.plex)
      'Guid': [
        {'id': 'tmdb://$tmdb'},
      ],
    if (tmdb != null && backend == MediaBackend.jellyfin) 'ProviderIds': {'Tmdb': '$tmdb'},
  },
);

/// What the two lists say about the rows at [number].
EpisodeMatch _at(SourceEpisodes mine, SourceEpisodes theirs, int number, {int season = 1}) {
  final at = (season: season, episode: number);
  return SourceEpisodes.match(mine.at(at)!, mine, theirs.at(at)!, theirs);
}

void main() {
  group('the same file', () {
    test('is one episode, also in a season of one', () {
      final mine = SourceEpisodes([_ep('a', 1, _ms(45, 3.217), size: 1234567890)]);
      final theirs = SourceEpisodes([_ep('b', 1, _ms(45, 3.217), size: 1234567890)]);
      expect(_at(mine, theirs, 1), _same);
      expect(_at(theirs, mine, 1), _same);
    });

    test('is not proven by a running time without a size', () {
      // Fixed-length series repeat a running time to the millisecond, and a
      // server that lacks the real one cannot show it is not alone.
      final mine = SourceEpisodes([_ep('a', 1, _ms(45, 3.217), size: 1234567890)]);
      final theirs = SourceEpisodes([_ep('b', 1, _ms(45, 3.217))]);
      expect(_at(mine, theirs, 1), _unknown);
    });

    test('needs the size to the byte', () {
      final mine = SourceEpisodes([_ep('a', 1, _ms(45, 3.217), size: 1234567890)]);
      final theirs = SourceEpisodes([_ep('b', 1, _ms(45, 3.217), size: 1234567891)]);
      expect(_at(mine, theirs, 1), _unknown);
    });

    test('survives a server that rounds the running time its own way', () {
      final mine = SourceEpisodes([_ep('a', 1, _ms(45, 3.217), size: 1234567890)]);
      expect(_at(mine, SourceEpisodes([_ep('b', 1, _ms(45, 3.216), size: 1234567890)]), 1), _same);
      expect(_at(mine, SourceEpisodes([_ep('b', 1, _ms(45, 3), size: 1234567890)]), 1), _same);
      expect(_at(mine, SourceEpisodes([_ep('b', 1, _ms(45, 9), size: 1234567890)]), 1), _unknown);
    });

    test('names no episode when a server shows it on two rows', () {
      // Seen on a real Plex server: one file with two episodes is two rows of
      // one size and one running time.
      final mine = SourceEpisodes([
        _ep('a', 1, _ms(88), size: 2000000001),
        _ep('a', 2, _ms(88), size: 2000000001),
        _ep('a', 3, _ms(44), size: 1000000007),
      ]);
      final theirs = SourceEpisodes([
        _ep('b', 1, _ms(88), size: 2000000001),
        _ep('b', 2, _ms(41), size: 900000001),
        _ep('b', 3, _ms(44), size: 1000000007),
      ]);
      expect(_at(mine, theirs, 1), _unknown);
      expect(_at(mine, theirs, 2), _unknown);
      expect(_at(theirs, mine, 1), _unknown);
      expect(_at(mine, theirs, 3), _same);
    });

    test('names no episode when the second row stands at a number the server gave twice', () {
      final mine = SourceEpisodes([
        _ep('a', 1, _ms(44), size: 1000000007),
        _ep('a', 2, _ms(44), size: 1000000007).copyWith(id: 'a:first'),
        _ep('a', 2, _ms(41), size: 900000001).copyWith(id: 'a:second'),
      ]);
      final theirs = SourceEpisodes([_ep('b', 1, _ms(44), size: 1000000007)]);
      expect(_at(mine, theirs, 1), _unknown);
    });

    test('names no episode when the second row of that size has no running time', () {
      // A row whose running time the server does not give still shows the
      // file a second time: the size alone makes it a second candidate.
      final twice = SourceEpisodes([_ep('a', 1, _ms(44), size: 1000000007), _ep('a', 2, null, size: 1000000007)]);
      final once = SourceEpisodes([_ep('b', 1, _ms(44), size: 1000000007)]);
      expect(_at(twice, once, 1), _unknown);
      expect(_at(once, twice, 1), _unknown);
    });

    test('leaves out a version in several parts', () {
      // The size of such a version is spread over its parts, so one part of
      // it is not the file another server holds whole.
      MediaItem split(String server) => _ep(server, 1, _ms(88)).copyWith(
        mediaVersions: [
          MediaVersion(
            id: 'v',
            parts: [
              MediaPart(id: 'p1', sizeBytes: 1000000007, durationMs: _ms(44)),
              MediaPart(id: 'p2', sizeBytes: 900000001, durationMs: _ms(44)),
            ],
          ),
        ],
      );
      final whole = SourceEpisodes([_ep('b', 1, _ms(44), size: 1000000007)]);
      expect(_at(SourceEpisodes([split('a')]), whole, 1), _unknown);
      expect(_at(whole, SourceEpisodes([split('a')]), 1), _unknown);
      expect(_at(SourceEpisodes([split('a')]), SourceEpisodes([split('b')]), 1), _unknown);
    });

    test('proves a Special, which a number alone does not', () {
      final mine = SourceEpisodes([
        _ep('a', 1, _ms(12, 1.5), season: 0, size: 300000001),
        _ep('a', 2, _ms(30), season: 0),
      ]);
      final theirs = SourceEpisodes([
        _ep('b', 1, _ms(12, 1.5), season: 0, size: 300000001),
        _ep('b', 2, _ms(30), season: 0),
      ]);
      expect(_at(mine, theirs, 1, season: 0), _same);
      expect(_at(mine, theirs, 2, season: 0), _unknown);
      expect([for (final e in theirs.beside(mine)) e.index], [1]);
    });

    test('says nothing on running times alone, however well a season fits', () {
      // Tried and dropped: a season laid side by side on running time could
      // not tell a moved numbering from chance without losing marks.
      final times = [_ms(52, 10), _ms(47, 31), _ms(58, 4), _ms(44, 50), _ms(61, 12)];
      SourceEpisodes list(String server, List<int> order) =>
          SourceEpisodes([for (final (i, e) in order.indexed) _ep(server, i + 1, times[e])]);
      final mine = list('a', [0, 1, 2, 3, 4]);
      for (final order in [
        [0, 1, 2, 3, 4],
        [1, 2, 3, 4, 0],
        [0, 2, 1, 3, 4],
      ]) {
        final theirs = list('b', order);
        expect([for (var n = 1; n <= 5; n++) _at(mine, theirs, n)], everyElement(_unknown));
      }
    });

    test('needs both lists', () {
      final mine = SourceEpisodes([_ep('a', 1, _ms(45), size: 1234567890)]);
      final theirs = SourceEpisodes([_ep('b', 1, _ms(45), size: 1234567890)]);
      final at = (season: 1, episode: 1);
      expect(SourceEpisodes.match(mine.at(at)!, mine, theirs.at(at)!, null), _unknown);
      expect(SourceEpisodes.match(mine.at(at)!, null, theirs.at(at)!, theirs), _unknown);
    });
  });

  group('numbers and dates come first', () {
    test('a provider number that differs wins from one file', () {
      final mine = SourceEpisodes([_ep('a', 1, _ms(45), size: 1234567890, tmdb: 1, backend: MediaBackend.plex)]);
      final theirs = SourceEpisodes([_ep('b', 1, _ms(45), size: 1234567890, tmdb: 2, backend: MediaBackend.jellyfin)]);
      expect(_at(mine, theirs, 1), _different);
    });

    test('dates far apart win from one file', () {
      final mine = SourceEpisodes([_ep('a', 1, _ms(45), size: 1234567890, aired: '2020-01-01')]);
      final theirs = SourceEpisodes([_ep('b', 1, _ms(45), size: 1234567890, aired: '2022-01-01')]);
      expect(_at(mine, theirs, 1), _different);
    });
  });

  test('the slack the same file allows', () => expect(sameFileSlackMs, 1000));

  group('against the number alone', () {
    // What `main` did is what this code does without file sizes: the size is
    // the only thing it reads that `main` did not. So each made-up season is
    // judged twice, with and without sizes, and against which episode a row
    // really is.
    const seed = 20261222;
    final season = MediaItem(id: 's1', backend: MediaBackend.jellyfin, kind: MediaKind.season, index: 1);
    final specials = MediaItem(id: 's0', backend: MediaBackend.jellyfin, kind: MediaKind.season, index: 0);

    test('no good mark is lost and no wrong one comes, in 1500 seasons on two and three servers', () {
      final random = Random(seed);
      final watch = Stopwatch()..start();
      var marks = 0;
      var changed = 0;
      var gained = 0;
      var doubleFileRows = 0;
      for (var i = 0; i < 1500; i++) {
        final count = 3 + random.nextInt(14);
        final inSeason = i % 4 == 0 ? 0 : 1;
        final shape = i % 6;
        final paddedSize = random.nextInt(20) == 0;
        // Per real episode a running time and the size of the file most servers hold.
        final ms = [for (var e = 0; e < 40; e++) _ms(20 + random.nextInt(40), random.nextInt(60))];
        final size = [for (var e = 0; e < 40; e++) paddedSize ? 734003200 : 300000000 + random.nextInt(900000000)];
        // The order of a server: which real episode stands at each number.
        List<int> order(int server) {
          final plain = [for (var e = 0; e < count; e++) e];
          if (server == 0) return plain;
          return switch ((shape + server) % 6) {
            0 => plain,
            1 => [30, ...plain], // an extra episode in front
            2 => [for (var s = 0; s < count; s += 4) ...plain.skip(s).take(4).toList().reversed], // dvd order
            3 => plain.skip(count ~/ 2).toList(), // the second half, counted from one
            4 => plain.take(count ~/ 2 + 1).toList(), // the first half
            _ => [...plain]..shuffle(random),
          };
        }

        final servers = <({List<int> episodes, List<MediaItem> sized, List<MediaItem> bare})>[];
        for (var server = 0; server < 3; server++) {
          final episodes = order(server);
          final ids = random.nextInt(3) == 0;
          final backend = server == 0 ? MediaBackend.plex : MediaBackend.jellyfin;
          // The half of a season this server lacks starts at another number.
          final from = (shape + server) % 6 == 4 && server == 2 ? count ~/ 2 + 1 : 1;
          // Plex shows a file with two episodes on two rows: the second row
          // then carries the size and the running time of the first.
          final inDoubleFile = [
            for (var n = 0; n < episodes.length; n++) server == 0 && n.isOdd && random.nextInt(8) == 0,
          ];
          doubleFileRows += inDoubleFile.where((double) => double).length;
          final rows = [
            for (final (n, e) in episodes.indexed)
              _ep(
                's$server',
                from + n,
                ms[inDoubleFile[n] ? episodes[n - 1] : e] + random.nextInt(900),
                season: inSeason,
                // Most hold the same file, some another one.
                size: inDoubleFile[n] || inDoubleFile.elementAtOrNull(n + 1) == true || random.nextInt(10) < 7
                    ? size[inDoubleFile[n] ? episodes[n - 1] : e]
                    : size[e] + 1 + server,
                tmdb: ids && random.nextInt(6) > 0 ? 100 + e : null,
                backend: backend,
              ),
          ];
          servers.add((
            episodes: episodes,
            sized: rows,
            bare: [for (final row in rows) row.copyWith(mediaVersions: const [])],
          ));
        }
        final sized = [for (final s in servers) SourceEpisodes(s.sized)];
        final bare = [for (final s in servers) SourceEpisodes(s.bare)];
        final mark = inSeason == 0 ? specials : season;
        Set<String> marked(List<MediaItem> items, SourceEpisodes theirs) => {
          for (final item in items)
            if (item.isSeason) ...[for (final e in theirs.all) e.id] else item.id,
        };
        // Which real episode a row is, and whether the page has it.
        final episodeOf = <String, int>{
          for (final s in servers)
            for (final (n, row) in s.sized.indexed) row.id: s.episodes[n],
        };
        for (final (mine, theirs, third) in [(0, 1, 2), (1, 0, 2), (0, 2, 1), (2, 1, 0)]) {
          final own = {for (final row in servers[mine].sized) episodeOf[row.id]};
          for (final others in [false, true]) {
            Set<String> run(List<SourceEpisodes> lists) => marked(
              sharedPartOfSeason(
                mark,
                lists[mine],
                lists[theirs],
                others: [if (others) (item: mark, list: lists[third])],
              ),
              lists[theirs],
            );
            final now = run(sized);
            final before = run(bare);
            marks += before.length;
            for (final id in before.difference(now)) {
              expect(own.contains(episodeOf[id]), isFalse, reason: 'season $i: a good mark on $id is lost');
            }
            for (final id in now.difference(before)) {
              expect(own.contains(episodeOf[id]), isTrue, reason: 'season $i: a wrong mark on $id is new');
              gained++;
            }
            if (now.length != before.length) changed++;
          }
          // The order for next and previous: nothing leaves it, and what joins
          // it is the page's own episode at that number.
          final nowBeside = {for (final e in sized[theirs].beside(sized[mine])) e.id};
          final wasBeside = {for (final e in bare[theirs].beside(bare[mine])) e.id};
          expect(nowBeside.containsAll(wasBeside), isTrue, reason: 'season $i: an episode left the order');
          for (final id in nowBeside.difference(wasBeside)) {
            final number = sized[theirs].all.firstWhere((e) => e.id == id).index!;
            final mineThere = sized[mine].at((season: inSeason, episode: number));
            expect(episodeOf[mineThere?.id], episodeOf[id], reason: 'season $i: a wrong episode joined the order');
            gained++;
          }
        }
      }
      watch.stop();
      // ignore: avoid_print
      print(
        '1500 seasons: $marks marks as before, $changed season marks changed, $gained rows gained, ${watch.elapsedMilliseconds} ms',
      );
      expect(marks, greaterThan(50000));
      expect(gained, greaterThan(0), reason: 'the rule did nothing at all in these seasons');
      expect(
        doubleFileRows,
        greaterThan(100),
        reason: 'no file stood on two rows, so nothing asked for one row per list',
      );
      expect(watch.elapsed, lessThan(const Duration(seconds: 60)));
    });
  });
}
