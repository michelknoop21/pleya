/// The print of a season: what the running times of two servers' episode lists
/// say about one number naming one episode (hoofdstuk 11.8 of
/// docs/tvos-unified-experience.md, DEC-XXX "De afdruk van een seizoen").
///
/// Every server sends a running time with its episode list, also the ones that
/// send no provider number and no air date. A running time proves nothing by
/// itself: a sitcom has twenty episodes of one length. It does when it stands
/// alone in both lists. Then one episode here and one there can only be each
/// other, wherever they are numbered.
///
/// The print only speaks where [matchEpisodes] and the lists left a pair
/// unknown, and stays silent on any doubt. The thresholds below come out of
/// `test/services/unified_catalog/episode_print_simulation_test.dart`.
library;

import '../../media/episode_collection.dart';

/// How far the running times of two copies of one episode may lie apart: a
/// server that rounds to seconds, another container, another encode.
const printTolerance = Duration(seconds: 2);

/// How far every other episode of the season must stay away, on both servers,
/// for a fit to count. Wider than [printTolerance]: a copy from another source
/// can run seconds longer, and it must still be seen as a second candidate.
const printMargin = Duration(seconds: 6);

/// How many fits at their own number a season needs before one counts, and how
/// many under another number before a number counts as moved.
const printMinimumLocks = 3;

/// How far the running times of one file may lie apart on two servers, in
/// milliseconds. Jellyfin cuts its ticks off, Plex rounds.
const sameFileSlackMs = 1000;

/// The thresholds of [SeasonPrint]. Only the simulation passes other ones.
typedef PrintThresholds = ({int toleranceMs, int marginMs, int minimumLocks});

final PrintThresholds printThresholds = (
  toleranceMs: printTolerance.inMilliseconds,
  marginMs: printMargin.inMilliseconds,
  minimumLocks: printMinimumLocks,
);

/// One season on two servers, laid side by side on running time.
///
/// A *lock* is a pair, one episode of each server, whose running times fit
/// within the tolerance while neither has another episode of the other server
/// within the margin. A lock at one number says the number names one episode;
/// a lock across two numbers says it moved.
class SeasonPrint {
  /// [mine] and [theirs] hold the running time in milliseconds per episode
  /// number of one season. Null or zero is a row whose length is not known.
  factory SeasonPrint(Map<int, int?> mine, Map<int, int?> theirs, {PrintThresholds? thresholds}) {
    final limits = thresholds ?? printThresholds;
    final a = _timed(mine);
    final b = _timed(theirs);
    final nearA = _near(a, b, limits.marginMs);
    final nearB = _near(b, a, limits.marginMs);
    final toTheirs = <int, int>{};
    final toMine = <int, int>{};
    for (var i = 0; i < a.length; i++) {
      final j = nearA[i];
      if (j == null || j < 0 || nearB[j] != i) continue;
      if ((a[i].ms - b[j].ms).abs() > limits.toleranceMs) continue;
      toTheirs[a[i].number] = b[j].number;
      toMine[b[j].number] = a[i].number;
    }

    final shared = [
      for (final number in mine.keys)
        if (theirs.containsKey(number)) number,
    ];
    // A number whose two rows run clearly unlike each other. Either they moved,
    // and then each fits a row elsewhere, or one of them is another cut.
    var clashes = 0;
    var looseRows = 0;
    final differences = <({int mine, int theirs})>[];
    for (final number in shared) {
      final own = mine[number] ?? 0;
      final other = theirs[number] ?? 0;
      if (own <= 0 || other <= 0) continue;
      differences.add((mine: own, theirs: other));
      if ((own - other).abs() <= limits.marginMs) continue;
      final loose = (toTheirs.containsKey(number) ? 0 : 1) + (toMine.containsKey(number) ? 0 : 1);
      looseRows += loose;
      if (loose == 2) clashes++;
    }
    final inPlace = toTheirs.entries.where((e) => e.key == e.value).length;
    final displaced = toTheirs.length - inPlace;
    final oneWay =
        {
          for (final MapEntry(key: own, value: other) in toTheirs.entries)
            if (own != other) own - other,
        }.length ==
        1;
    final speaks = !_systematic(differences, limits);
    return SeasonPrint._(
      toTheirs,
      toMine,
      // One episode in five may be another cut without the season losing its say.
      same: speaks && inPlace >= limits.minimumLocks && clashes * 5 <= shared.length,
      // Chance fits between other cuts leave rows loose. A numbering that
      // moved leaves few, or moves every episode the same number of places.
      different: speaks && (looseRows * 2 <= displaced || oneWay && looseRows <= displaced),
      // Two that changed places only count in a season that otherwise fits.
      swaps: inPlace >= limits.minimumLocks,
      moved: displaced,
      minimumLocks: limits.minimumLocks,
    );
  }

  SeasonPrint._(
    this._toTheirs,
    this._toMine, {
    required bool same,
    required bool different,
    required bool swaps,
    required int moved,
    required int minimumLocks,
  }) : _same = same,
       _different = different,
       _swaps = swaps,
       _moved = moved,
       _minimumLocks = minimumLocks;

  final Map<int, int> _toTheirs;
  final Map<int, int> _toMine;
  final bool _same;
  final bool _different;
  final bool _swaps;
  final int _moved;
  final int _minimumLocks;

  /// What the print says about the two rows that stand at [number].
  EpisodeMatch at(int number) {
    final theirs = _toTheirs[number];
    final mine = _toMine[number];
    if (theirs == number) return _same ? EpisodeMatch.same : EpisodeMatch.unknown;
    if (theirs == null && mine == null) return EpisodeMatch.unknown;
    if (!_different) return EpisodeMatch.unknown;
    // Two that changed places prove each other; a loose one needs company.
    final swapped = _swaps && theirs != null && _toTheirs[theirs] == number;
    return swapped || _moved >= _minimumLocks ? EpisodeMatch.different : EpisodeMatch.unknown;
  }

  /// The number here of the episode that stands at [theirs] on the other
  /// server, when the print can tell it moved. Null when it did not, or when
  /// the print does not say.
  int? movedFrom(int theirs) {
    final mine = _toMine[theirs];
    if (mine == null || mine == theirs || !_different) return null;
    return _swaps && _toTheirs[theirs] == mine || _moved >= _minimumLocks ? mine : null;
  }

  static List<({int number, int ms})> _timed(Map<int, int?> season) => [
    for (final MapEntry(key: number, value: ms) in season.entries)
      if (ms != null && ms > 0) (number: number, ms: ms),
  ]..sort((x, y) => x.ms.compareTo(y.ms));

  /// Per row of [from], sorted on running time: the index of the only row of
  /// [to] within [margin], -1 when there are more, null when there is none.
  static List<int?> _near(List<({int number, int ms})> from, List<({int number, int ms})> to, int margin) {
    final near = List<int?>.filled(from.length, null);
    var low = 0;
    for (var i = 0; i < from.length; i++) {
      while (low < to.length && to[low].ms < from[i].ms - margin) {
        low++;
      }
      if (low == to.length || to[low].ms > from[i].ms + margin) continue;
      near[i] = low + 1 < to.length && to[low + 1].ms <= from[i].ms + margin ? -1 : low;
    }
    return near;
  }

  /// Whether one server runs shorter or longer than the other all season: by a
  /// fixed time (an intro cut off) or a fixed factor (PAL speed-up, 4%). The
  /// numbers then fit, the running times never do, and a fit under another
  /// number is chance. Nothing is said about such a season.
  static bool _systematic(List<({int mine, int theirs})> pairs, PrintThresholds limits) {
    if (pairs.length < 3) return false;
    final byOffset = [for (final p in pairs) p.theirs - p.mine]..sort();
    final byFactor = [for (final p in pairs) p.theirs / p.mine]..sort();
    final offset = byOffset[byOffset.length ~/ 2];
    final factor = byFactor[byFactor.length ~/ 2];
    if (offset.abs() <= limits.marginMs) return false;
    bool most(bool Function(({int mine, int theirs}) pair) fits) => pairs.where(fits).length * 2 > pairs.length;
    return most((p) => (p.theirs - p.mine - offset).abs() <= limits.marginMs) ||
        most((p) => (p.theirs - p.mine * factor).abs() <= limits.marginMs);
  }
}
