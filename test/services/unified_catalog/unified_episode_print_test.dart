/// The print: what file sizes and running times say about two rows at one
/// number, where neither a provider number nor a date does (DEC-XXX "De afdruk
/// van een seizoen"). It may turn unknown into same or different, and nothing
/// else. The made-up libraries are in `episode_print_simulation_test.dart`.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/episode_collection.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_item_types.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_part.dart';
import 'package:pleya/media/media_version.dart';
import 'package:pleya/services/unified_catalog/episode_print.dart';
import 'package:pleya/services/unified_catalog/source_episode_index.dart';
import 'package:pleya/services/unified_catalog/unified_copy_proof.dart';

const _same = EpisodeMatch.same;
const _different = EpisodeMatch.different;
const _unknown = EpisodeMatch.unknown;

/// Minutes and seconds as milliseconds.
int _ms(int minutes, [num seconds = 0]) => minutes * 60000 + (seconds * 1000).round();

/// Running times no two of which come near each other.
final _drama = [_ms(52, 10), _ms(47, 31), _ms(58, 4), _ms(44, 50), _ms(61, 12), _ms(49, 3), _ms(55, 40), _ms(42, 18)];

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

/// A season of [server]: [times] from number [from] on.
SourceEpisodes _list(String server, List<int?> times, {int from = 1, int season = 1}) =>
    SourceEpisodes([for (final (i, ms) in times.indexed) _ep(server, from + i, ms, season: season)]);

/// What the two lists say about the rows at [number].
EpisodeMatch _at(SourceEpisodes mine, SourceEpisodes theirs, int number, {int season = 1}) {
  final at = (season: season, episode: number);
  return SourceEpisodes.match(mine.at(at)!, mine, theirs.at(at)!, theirs);
}

/// The episode numbers of [items]; null stands for the season as a whole.
List<int?> _numbers(List<MediaItem> items) => [for (final item in items) item.isSeason ? null : item.index];

List<EpisodeMatch> _all(SourceEpisodes mine, SourceEpisodes theirs, {int season = 1}) => [
  for (final episode in mine.all)
    if (episode.parentIndex == season && theirs.at(episodeCoordinateOf(episode)!) != null)
      _at(mine, theirs, episode.index!, season: season),
];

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

    test('proves a Special, which the season does not', () {
      final times = _drama.take(5).toList();
      final mine = SourceEpisodes([
        ..._list('a', times, season: 0).all,
        _ep('a', 9, _ms(12, 1.5), season: 0, size: 300000001),
      ]);
      final theirs = SourceEpisodes([
        ..._list('b', times, season: 0).all,
        _ep('b', 9, _ms(12, 1.5), season: 0, size: 300000001),
      ]);
      expect(_at(mine, theirs, 9, season: 0), _same);
      expect(_at(mine, theirs, 1, season: 0), _unknown);
      // The same running times in a regular season do speak.
      expect(_at(_list('a', times), _list('b', times), 1), _same);
    });
  });

  group('numbers and dates come first', () {
    test('a provider number that differs wins from one file', () {
      final mine = SourceEpisodes([_ep('a', 1, _ms(45), size: 1234567890, tmdb: 1, backend: MediaBackend.plex)]);
      final theirs = SourceEpisodes([_ep('b', 1, _ms(45), size: 1234567890, tmdb: 2, backend: MediaBackend.jellyfin)]);
      expect(_at(mine, theirs, 1), _different);
    });

    test('a provider number that agrees wins from a season that looks moved', () {
      List<MediaItem> rows(String server, MediaBackend backend, List<int> order) => [
        for (final (i, e) in order.indexed) _ep(server, i + 1, _drama[e], tmdb: 100 + i, backend: backend),
      ];
      final mine = SourceEpisodes(rows('a', MediaBackend.plex, [0, 1, 2, 3, 4]));
      final theirs = SourceEpisodes(rows('b', MediaBackend.jellyfin, [1, 2, 3, 4, 0]));
      expect(_all(mine, theirs), everyElement(_same));
    });

    test('dates far apart win from one file', () {
      final mine = SourceEpisodes([_ep('a', 1, _ms(45), size: 1234567890, aired: '2020-01-01')]);
      final theirs = SourceEpisodes([_ep('b', 1, _ms(45), size: 1234567890, aired: '2022-01-01')]);
      expect(_at(mine, theirs, 1), _different);
    });

    test('a day both servers give to these two alone outweighs a moved running time', () {
      String day(int n) => '2024-03-${(n + 1).toString().padLeft(2, '0')}';
      SourceEpisodes dated(String server, List<int> order, {bool withDates = true}) => SourceEpisodes([
        for (final (i, e) in order.indexed) _ep(server, i + 1, _drama[e], aired: withDates ? day(i * 7) : null),
      ]);
      final mine = dated('a', [0, 1, 2, 3, 4]);
      expect(_all(mine, dated('b', [1, 2, 3, 4, 0])), everyElement(_unknown));
      // Without the dates the running times decide.
      expect(_all(mine, dated('b', [1, 2, 3, 4, 0], withDates: false)), everyElement(_different));
    });
  });

  group('the print of a season', () {
    test('couples what stands alone at its own number', () {
      expect(_all(_list('a', _drama), _list('b', _drama)), everyElement(_same));
    });

    test('says nothing when every episode runs about as long', () {
      final sitcom = [for (var i = 0; i < 12; i++) _ms(21, 30) + i * 300];
      final anime = [for (var i = 0; i < 12; i++) _ms(23, 40)];
      expect(_all(_list('a', sitcom), _list('b', sitcom)), everyElement(_unknown));
      expect(_all(_list('a', anime), _list('b', anime)), everyElement(_unknown));
      // Not even moved one place.
      expect(_all(_list('a', sitcom), _list('b', sitcom.skip(1).toList())), everyElement(_unknown));
    });

    test('only leaves out the episodes that have a look-alike', () {
      final times = [..._drama.take(5), _drama[0] + 3000];
      expect(_all(_list('a', times), _list('b', times)), [_unknown, _same, _same, _same, _same, _unknown]);
    });

    test('takes another encode a second apart for the same, and stops there', () {
      final hd = _drama.take(5).toList();
      final uhd = [for (final ms in hd) ms + 1400];
      expect(_all(_list('a', hd), _list('b', uhd)), everyElement(_same));
      // A few seconds apart is neither a fit nor a clash.
      final other = [for (final ms in hd) ms + 4000];
      expect(_all(_list('a', hd), _list('b', other)), everyElement(_unknown));
    });

    test('couples a server that rounds to whole seconds', () {
      final exact = [for (final ms in _drama) ms + 417];
      final rounded = [for (final ms in exact) (ms / 1000).round() * 1000];
      expect(_all(_list('a', exact), _list('b', rounded)), everyElement(_same));
    });

    test('sees a numbering that is one place off', () {
      final mine = _list('a', _drama);
      final theirs = _list('b', _drama.skip(1).toList());
      expect(_all(mine, theirs), everyElement(_different));
    });

    test('sees an extra episode halfway: the same before it, different after', () {
      final mine = _list('a', _drama.take(6).toList());
      final theirs = _list('b', [..._drama.take(3), _ms(30, 30), ..._drama.skip(3).take(3)]);
      expect(_all(mine, theirs), [_same, _same, _same, _different, _different, _different]);
    });

    test('sees dvd order against broadcast order', () {
      final mine = _list('a', _drama);
      final swapped = [..._drama];
      swapped[2] = _drama[5];
      swapped[5] = _drama[2];
      expect(_all(mine, _list('b', swapped)), [_same, _same, _different, _same, _same, _different, _same, _same]);
      final shuffled = [
        for (final i in [3, 0, 1, 2, 7, 4, 5, 6]) _drama[i],
      ];
      expect(_all(mine, _list('b', shuffled)), everyElement(_different));
    });

    test('does not take one fit under another number for a move', () {
      // Episodes 2 and 4 are other cuts there, and 2 happens to run as long as
      // 4 does here. That is one fit, not a numbering that moved.
      final theirs = [..._drama.take(5)];
      theirs[1] = _drama[3] + 500;
      theirs[3] = _drama[3] + 40000;
      expect(_all(_list('a', _drama.take(5).toList()), _list('b', theirs)), [_same, _unknown, _same, _unknown, _same]);
    });

    test('needs three that moved, or two that changed places', () {
      // Two fits one place off, in a season of three: too little to go on.
      final mine = _list('a', _drama.take(3).toList());
      expect(_all(mine, _list('b', _drama.skip(1).take(2).toList())), everyElement(_unknown));
      expect(
        _all(_list('a', _drama.take(4).toList()), _list('b', _drama.skip(1).take(3).toList())),
        everyElement(_different),
      );
    });

    test('leaves a file with two episodes alone, and the rest standing', () {
      final mine = _list('a', [_drama[0], _drama[1] + _drama[2], null, _drama[3], _drama[4]]);
      final theirs = _list('b', _drama.take(5).toList());
      expect(_all(mine, theirs), [_same, _unknown, _unknown, _same, _same]);
    });

    test('couples the three episodes a server has of ten', () {
      final mine = _list('a', [..._drama, _ms(39, 9), _ms(66, 6)]);
      expect(_all(mine, _list('b', _drama.skip(3).take(3).toList(), from: 4)), everyElement(_same));
      // The same three, numbered from one.
      expect(_all(mine, _list('b', _drama.skip(3).take(3).toList())), everyElement(_different));
    });

    test('says nothing about a season of one or two', () {
      expect(_all(_list('a', _drama.take(1).toList()), _list('b', _drama.take(1).toList())), [_unknown]);
      expect(_all(_list('a', _drama.take(2).toList()), _list('b', _drama.take(2).toList())), [_unknown, _unknown]);
      // Nor about one where only two stand alone.
      final twins = [_drama[0], _drama[1], _drama[2], _drama[2] + 2500];
      expect(_all(_list('a', twins), _list('b', twins)), everyElement(_unknown));
    });

    test('says nothing about a PAL copy, also where the speed-up fits another number', () {
      // Each episode 25/24 as long as the one before: sped up, it runs as long
      // as its neighbour.
      final film = [_ms(40)];
      for (var i = 0; i < 5; i++) {
        film.add((film.last * 25 / 24).round());
      }
      final pal = [for (final ms in film) (ms * 24 / 25).round()];
      expect(_all(_list('a', film), _list('b', pal)), everyElement(_unknown));
      expect(
        _all(_list('a', _drama), _list('b', [for (final ms in _drama) (ms * 24 / 25).round()])),
        everyElement(_unknown),
      );
    });

    test('says nothing about a copy without intro, also where the cut fits another number', () {
      final full = [for (var i = 0; i < 6; i++) _ms(40) + i * 30000];
      final cut = [for (final ms in full) ms - 30000];
      expect(_all(_list('a', full), _list('b', cut)), everyElement(_unknown));
      expect(_all(_list('a', _drama), _list('b', [for (final ms in _drama) ms - 47000])), everyElement(_unknown));
    });

    test('wants a season that otherwise fits before two count as having changed places', () {
      // Four episodes, two of them as each other's and only two in place.
      final mine = _drama.take(4).toList();
      expect(_all(_list('a', mine), _list('b', [mine[0], mine[2], mine[1], mine[3]])), everyElement(_unknown));
      final longer = _drama.take(5).toList();
      expect(_all(_list('a', longer), _list('b', [longer[0], longer[2], longer[1], longer[3], longer[4]])), [
        _same,
        _different,
        _different,
        _same,
        _same,
      ]);
    });

    test('says nothing when three fit elsewhere, each another way, and as many hang loose', () {
      final mine = _drama.take(6).toList();
      final theirs = [mine[1] + 300, mine[1] + 77000, mine[4], mine[3], null, mine[2] - 200];
      expect(_all(_list('a', mine), _list('b', theirs)), everyElement(_unknown));
    });

    test('says nothing when other cuts fit here and there by chance', () {
      // Three of six fit the next number, the other three fit nothing: more
      // rows hang loose than are tied.
      final mine = _drama.take(6).toList();
      final theirs = [mine[1] + 300, mine[1] + 77000, mine[3] - 200, mine[3] + 91000, mine[5], mine[5] - 64000];
      expect(_all(_list('a', mine), _list('b', theirs)), everyElement(_unknown));
    });

    test('keeps its say when one episode in five is another cut, not two', () {
      final theirs = [..._drama.take(5)];
      theirs[4] += 45000;
      expect(_all(_list('a', _drama.take(5).toList()), _list('b', theirs)), [_same, _same, _same, _same, _unknown]);
      theirs[3] -= 38000;
      expect(_all(_list('a', _drama.take(5).toList()), _list('b', theirs)), everyElement(_unknown));
    });

    test('passes over a row without a running time, or with zero', () {
      final mine = _list('a', [_drama[0], null, _drama[2], _drama[3], _drama[4]]);
      final theirs = _list('b', [_drama[0], _drama[1], 0, _drama[3], _drama[4]]);
      expect(_all(mine, theirs), [_same, _unknown, _unknown, _same, _same]);
      // The local backend sends none at all.
      final local = _list('b', [null, null, null, null, null]);
      expect(_all(_list('a', _drama.take(5).toList()), local), everyElement(_unknown));
    });

    test('needs both lists', () {
      final mine = _list('a', _drama);
      final theirs = _list('b', _drama);
      final at = (season: 1, episode: 1);
      expect(SourceEpisodes.match(mine.at(at)!, mine, theirs.at(at)!, null), _unknown);
      expect(SourceEpisodes.match(mine.at(at)!, null, theirs.at(at)!, theirs), _unknown);
    });
  });

  group('three servers', () {
    test('one mark reaches the copy that fits and not the one that moved', () {
      final page = _list('a', _drama);
      final alike = _list('b', [for (final ms in _drama) ms + 600]);
      final moved = _list('c', _drama.skip(1).toList());
      final at = (season: 1, episode: 3);
      final reached = <ListedCopy>[]..pick(page.at(at)!, page);
      expect(reached.fitsEpisode(alike.at(at)!, alike), isTrue);
      reached.pick(alike.at(at)!, alike);
      expect(reached.fitsEpisode(moved.at(at)!, moved), isFalse);
      // The moved one first: then the page's own copy is the odd one out for
      // it, and the group still holds no two that contradict each other.
      final other = <ListedCopy>[]..pick(moved.at(at)!, moved);
      expect(other.fitsEpisode(page.at(at)!, page), isFalse);
      expect(other.fitsEpisode(alike.at(at)!, alike), isFalse);
    });

    test('a mark on the season follows an episode to its other number', () {
      final page = _list('a', _drama.take(6).toList());
      final alike = _list('b', _drama.take(6).toList());
      // The first three alike, then one this server lacks: the last three are
      // one number further, and still the episodes of the page.
      final moved = _list('c', [..._drama.take(3), _ms(30, 30), ..._drama.skip(3).take(3)]);
      final season = MediaItem(id: 'c-s1', backend: MediaBackend.pleyaServer, kind: MediaKind.season, index: 1);
      expect(_numbers(sharedPartOfSeason(season, page, alike)), [null]);
      expect(_numbers(sharedPartOfSeason(season, page, moved)), [1, 2, 3, 5, 6, 7]);
      final reached = <ListedCopy>[(item: season, list: alike)];
      expect(_numbers(sharedPartOfSeason(season, page, moved, others: reached)), [1, 2, 3]);
    });
  });

  group('a mark on the season never reaches less than the number did', () {
    // Without the print every one of these marked the whole season. Saying
    // "different" may only take an episode out when nothing says where it is.
    final season = MediaItem(id: 'b-s1', backend: MediaBackend.pleyaServer, kind: MediaKind.season, index: 1);
    final page = _list('a', _drama);

    test('one place off: the whole season, each episode is there', () {
      expect(_numbers(sharedPartOfSeason(season, page, _list('b', _drama.skip(1).toList()))), [null]);
    });

    test('dvd order: the whole season', () {
      final shuffled = [
        for (final i in [3, 0, 1, 2, 7, 4, 5, 6]) _drama[i],
      ];
      expect(_numbers(sharedPartOfSeason(season, page, _list('b', shuffled))), [null]);
    });

    test('two that changed places: the whole season', () {
      final swapped = [..._drama];
      swapped[2] = _drama[5];
      swapped[5] = _drama[2];
      expect(_numbers(sharedPartOfSeason(season, page, _list('b', swapped))), [null]);
    });

    test('an extra episode in front: every episode but that one', () {
      final theirs = _list('b', [_ms(30, 30), ..._drama]);
      expect(_numbers(sharedPartOfSeason(season, page, theirs)), [2, 3, 4, 5, 6, 7, 8, 9]);
    });

    test('a provider number that says it is another episode still keeps it out', () {
      List<MediaItem> rows(String server, MediaBackend backend, List<int> order, int base) => [
        for (final (i, e) in order.indexed) _ep(server, i + 1, _drama[e], tmdb: base + i, backend: backend),
      ];
      // The running times say the other server is one place off. Its numbers
      // say none of its episodes is one of the page's.
      final mine = SourceEpisodes(rows('a', MediaBackend.plex, [0, 1, 2, 3, 4], 100));
      final theirs = SourceEpisodes(rows('b', MediaBackend.jellyfin, [1, 2, 3, 4], 200));
      expect(_numbers(sharedPartOfSeason(season, mine, theirs)), isEmpty);
    });
  });

  group('a number outranks running times among three servers', () {
    MediaItem row(String server, MediaBackend backend, int number, int ms, {int? tmdb, String? imdb}) => MediaItem(
      id: '$server:$number',
      backend: backend,
      kind: MediaKind.episode,
      parentIndex: 1,
      index: number,
      serverId: server,
      durationMs: ms,
      raw: backend == MediaBackend.plex
          ? {
              'Guid': [
                if (tmdb != null) {'id': 'tmdb://$tmdb'},
                if (imdb != null) {'id': 'imdb://$imdb'},
              ],
            }
          : {
              'ProviderIds': {'Tmdb': ?tmdb?.toString(), 'Imdb': ?imdb},
            },
    );

    test('running times that say otherwise do not keep out a copy a number ties in', () {
      // The page knows tmdb and imdb, the second server tmdb, the third imdb:
      // both proven. On the third, 3 and 4 run as each other's.
      final swapped = [..._drama.take(6)];
      swapped[2] = _drama[3];
      swapped[3] = _drama[2];
      final page = SourceEpisodes([
        for (var n = 1; n <= 6; n++) row('a', MediaBackend.plex, n, _drama[n - 1], tmdb: n, imdb: 'tt$n'),
      ]);
      final second = SourceEpisodes([
        for (var n = 1; n <= 6; n++) row('b', MediaBackend.jellyfin, n, _drama[n - 1], tmdb: n),
      ]);
      final third = SourceEpisodes([
        for (var n = 1; n <= 6; n++) row('c', MediaBackend.jellyfin, n, swapped[n - 1], imdb: 'tt$n'),
      ]);
      final at = (season: 1, episode: 3);
      expect(SourceEpisodes.match(second.at(at)!, second, third.at(at)!, third), _different);
      expect(SourceEpisodes.matchOnProof(second.at(at)!, second, third.at(at)!, third), _unknown);
      final reached = <ListedCopy>[]
        ..pick(page.at(at)!, page)
        ..pick(second.at(at)!, second);
      expect(reached.fitsEpisode(third.at(at)!, third), isTrue);
      // Without a number to tie it in, the running times do keep it out.
      final loose = SourceEpisodes([for (var n = 1; n <= 6; n++) row('c', MediaBackend.jellyfin, n, swapped[n - 1])]);
      final unproven = <ListedCopy>[]..pick(second.at(at)!, second);
      expect(unproven.fitsEpisode(loose.at(at)!, loose), isFalse);
    });
  });

  test('a daily programme of 500 episodes costs no time to speak of', () {
    // Lengths within two minutes, as a talk show has: each has look-alikes.
    // Every twenty-fifth is a long one that stands alone.
    final times = [for (var i = 0; i < 500; i++) i % 25 == 0 ? _ms(60) + i * 20000 : _ms(38) + (i * 7919) % 120000];
    final mine = _list('a', times);
    final theirs = _list('b', [for (final ms in times) ms + 250]);
    final watch = Stopwatch()..start();
    final beside = theirs.beside(mine).length;
    final verdicts = _all(mine, theirs);
    final back = _all(theirs, mine);
    watch.stop();
    expect(beside, 500);
    expect(verdicts.where((v) => v == _same), hasLength(20));
    expect(verdicts.where((v) => v == _unknown), hasLength(480));
    expect(back, verdicts);
    // A desktop does this in a few milliseconds. The bound leaves a slow test
    // machine room and still catches work that grows with the square.
    // ignore: avoid_print
    print('500 episodes, three passes: ${watch.elapsedMilliseconds} ms');
    expect(watch.elapsedMilliseconds, lessThan(250));
  });

  test('the thresholds the simulation was run with', () {
    expect(printThresholds, (toleranceMs: 2000, marginMs: 6000, minimumLocks: 3));
    expect(sameFileSlackMs, 1000);
  });
}
