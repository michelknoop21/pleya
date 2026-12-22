/// Thousands of made-up seasons on two servers, with a fixed seed, to find out
/// where the print of a season ([SeasonPrint]) speaks, where it stays silent,
/// and how often it is wrong where it speaks. The thresholds in
/// `episode_print.dart` were picked on the numbers this prints.
///
/// The seasons are made up: this shows the method does not lie on the shapes
/// below, not how often it helps in a real library.
///
/// `PRINT_SWEEP=1 flutter test <this file>` also prints the table for other
/// thresholds.
library;

import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/episode_collection.dart';
import 'package:pleya/services/unified_catalog/episode_print.dart';

const _seed = 20261222;
const _seasonsPerCell = 400;

/// How the running times of one series lie apart.
enum _Spread {
  /// Every episode the same length to the millisecond.
  fixed,

  /// Anime: one length, give or take two frames.
  frames,

  /// Sitcom: within two seconds of each other.
  tight,

  /// Network drama: a standard deviation of fifteen seconds.
  small,

  /// A standard deviation of forty seconds.
  modest,

  /// A standard deviation of ninety seconds.
  medium,

  /// Streaming drama: a standard deviation of six minutes.
  wide,
}

/// How the second server holds the season.
enum _Shape {
  aligned,
  roundedToSeconds,
  missingTimes,
  oneOtherCut,
  copiesSecondsApart,
  copiesTenSecondsApart,
  wholeMinutes,
  shiftedByOne,
  shiftedHalfway,
  twoSwapped,
  shuffled,
  partOfSeason,
  partRenumbered,
  doubleFile,
  doubleFileRenumbered,
  otherEpisodes,
  halfOtherEpisodes,
  oneOtherEpisode,
  fewOfManyOtherCuts,
  wholeMinutesShifted,
  outliersShifted,
  introCut,
  introCutShifted,
  palSpeedUp,
  someOtherCuts,
  everyOtherCut,
}

/// The shapes made to mislead: the numbers do not mean what the running times
/// suggest, or the other way round.
const _hostile = {
  _Shape.shiftedByOne,
  _Shape.shiftedHalfway,
  _Shape.twoSwapped,
  _Shape.shuffled,
  _Shape.partRenumbered,
  _Shape.doubleFile,
  _Shape.doubleFileRenumbered,
  _Shape.otherEpisodes,
  _Shape.halfOtherEpisodes,
  _Shape.oneOtherEpisode,
  _Shape.fewOfManyOtherCuts,
  _Shape.copiesSecondsApart,
  _Shape.copiesTenSecondsApart,
  _Shape.wholeMinutesShifted,
  _Shape.outliersShifted,
  _Shape.introCut,
  _Shape.introCutShifted,
  _Shape.palSpeedUp,
  _Shape.someOtherCuts,
  _Shape.everyOtherCut,
};

class _Tally {
  int pairs = 0;
  int rightlySame = 0;
  int wronglySame = 0;
  int rightlyDifferent = 0;
  int wronglyDifferent = 0;
  int seasons = 0;
  int seasonsWrong = 0;

  int get silent => pairs - rightlySame - wronglySame - rightlyDifferent - wronglyDifferent;

  void add(_Tally other) {
    pairs += other.pairs;
    rightlySame += other.rightlySame;
    wronglySame += other.wronglySame;
    rightlyDifferent += other.rightlyDifferent;
    wronglyDifferent += other.wronglyDifferent;
    seasons += other.seasons;
    seasonsWrong += other.seasonsWrong;
  }

  @override
  String toString() =>
      '${'$pairs'.padLeft(6)} pairs  same ${'$rightlySame'.padLeft(5)} (wrong $wronglySame)  '
      'different ${'$rightlyDifferent'.padLeft(5)} (wrong $wronglyDifferent)  silent ${'$silent'.padLeft(6)}  seasons wrong $seasonsWrong of $seasons';
}

/// One season on two servers: per number the running time and which real
/// episodes the row holds.
class _Season {
  final mine = <int, int?>{};
  final theirs = <int, int?>{};
  final inMine = <int, Set<int>>{};
  final inTheirs = <int, Set<int>>{};
}

int _length(Random random, _Spread spread) {
  double gauss() => sqrt(-2 * log(1 - random.nextDouble())) * cos(2 * pi * random.nextDouble());
  return switch (spread) {
    _Spread.fixed => 1420043,
    _Spread.frames => 1420043 + (random.nextInt(5) - 2) * 42,
    _Spread.tight => 1320000 + random.nextInt(4001) - 2000,
    _Spread.small => 2580000 + (gauss() * 15000).round(),
    _Spread.modest => 2640000 + (gauss() * 40000).round(),
    _Spread.medium => 2700000 + (gauss() * 90000).round(),
    _Spread.wide => max(1200000, 3300000 + (gauss() * 360000).round()),
  };
}

/// The other server's copy of an episode that runs [ms] here: the same file,
/// another container, or another encode of the same source.
int _copy(Random random, int ms, int kind) => switch (kind) {
  0 => ms,
  1 => ms + random.nextInt(81) - 40,
  _ => ms + random.nextInt(2001) - 1000,
};

/// Another cut: seconds to a minute and a half longer or shorter.
int _otherCut(Random random, int ms) => ms + (random.nextBool() ? 1 : -1) * (8000 + random.nextInt(82000));

_Season _season(Random random, _Spread spread, _Shape shape, {int? size}) {
  final count = size ?? 3 + random.nextInt(22);
  final lengths = [for (var i = 0; i < max(count * 2 + 2, 24); i++) _length(random, spread)];
  final kind = random.nextInt(3);
  int copy(int episode) => _copy(random, lengths[episode], kind);
  final season = _Season();
  void mine(int number, int episode) {
    season.mine[number] = lengths[episode];
    season.inMine[number] = {episode};
  }

  void theirs(int number, int episode, [int? ms]) {
    season.theirs[number] = ms ?? copy(episode);
    season.inTheirs[number] = {episode};
  }

  for (var e = 0; e < count; e++) {
    mine(e + 1, e);
  }
  switch (shape) {
    case _Shape.aligned:
      for (var e = 0; e < count; e++) {
        theirs(e + 1, e);
      }
    case _Shape.roundedToSeconds:
      for (var e = 0; e < count; e++) {
        theirs(e + 1, e, (copy(e) / 1000).round() * 1000);
      }
    case _Shape.missingTimes:
      for (var e = 0; e < count; e++) {
        theirs(e + 1, e);
        if (random.nextInt(10) < 3) season.theirs[e + 1] = random.nextBool() ? null : 0;
        if (random.nextInt(10) < 2) season.mine[e + 1] = null;
      }
    case _Shape.oneOtherCut:
      final cut = random.nextInt(count);
      for (var e = 0; e < count; e++) {
        theirs(e + 1, e, e == cut ? _otherCut(random, lengths[e]) : null);
      }
    case _Shape.shiftedByOne:
      // The other server lacks the first episode and counts on from one.
      for (var e = 1; e < count; e++) {
        theirs(e, e);
      }
    case _Shape.shiftedHalfway:
      // An episode this server does not have, halfway: after it every number
      // is one further.
      final at = 1 + random.nextInt(count - 1);
      for (var e = 0; e < count; e++) {
        theirs(e < at ? e + 1 : e + 2, e);
      }
      theirs(at + 1, count);
    case _Shape.twoSwapped:
      final first = random.nextInt(count);
      final second = (first + 1 + random.nextInt(count - 1)) % count;
      for (var e = 0; e < count; e++) {
        theirs((e == first ? second : (e == second ? first : e)) + 1, e);
      }
    case _Shape.shuffled:
      final order = [for (var e = 0; e < count; e++) e]..shuffle(random);
      for (var e = 0; e < count; e++) {
        theirs(order[e] + 1, e);
      }
    case _Shape.partOfSeason:
      for (var e = 0; e < count; e++) {
        if (random.nextInt(10) < 4) theirs(e + 1, e);
      }
    case _Shape.partRenumbered:
      // A few episodes from further on, numbered from one.
      final from = 1 + random.nextInt(count - 1);
      for (var e = from; e < min(count, from + 3 + random.nextInt(4)); e++) {
        theirs(e - from + 1, e);
      }
    case _Shape.doubleFile || _Shape.doubleFileRenumbered:
      // This server holds two episodes in one file, as one row.
      final at = random.nextInt(count - 1);
      season.mine.clear();
      season.inMine.clear();
      var number = 1;
      for (var e = 0; e < count; e++) {
        if (e == at) {
          season.mine[number] = lengths[e] + lengths[e + 1];
          season.inMine[number] = {e, e + 1};
          e++;
          number += shape == _Shape.doubleFile ? 2 : 1;
        } else {
          mine(number++, e);
        }
      }
      for (var e = 0; e < count; e++) {
        theirs(e + 1, e);
      }
    case _Shape.otherEpisodes:
      // Another season under the same numbers.
      for (var e = 0; e < count; e++) {
        theirs(e + 1, count + e);
      }
    case _Shape.halfOtherEpisodes:
      // Specials: some numbers name the same one, the rest another.
      for (var e = 0; e < count; e++) {
        theirs(e + 1, random.nextBool() ? e : count + e);
      }
    case _Shape.oneOtherEpisode:
      // A season alike but for one number, which is another episode there:
      // numbered double, a recap, another pilot. Neither server has the
      // other's. No running time can tell when the two run as long.
      final other = random.nextInt(count);
      for (var e = 0; e < count; e++) {
        theirs(e + 1, e == other ? count + e : e);
      }
    case _Shape.fewOfManyOtherCuts:
      // This server has the first few of a long season, and every episode is
      // another cut there.
      season.mine.clear();
      season.inMine.clear();
      final few = 3 + random.nextInt(3);
      for (var e = 0; e < 22; e++) {
        if (e < few) mine(e + 1, e);
        theirs(e + 1, e, _otherCut(random, lengths[e]));
      }
    case _Shape.copiesSecondsApart || _Shape.copiesTenSecondsApart:
      // Copies further apart than the print allows for.
      final sd = shape == _Shape.copiesSecondsApart ? 3000 : 10000;
      for (var e = 0; e < count; e++) {
        final noise = sqrt(-2 * log(1 - random.nextDouble())) * cos(2 * pi * random.nextDouble()) * sd;
        theirs(e + 1, e, lengths[e] + noise.round());
      }
    case _Shape.wholeMinutes:
      for (var e = 0; e < count; e++) {
        theirs(e + 1, e, (lengths[e] / 60000).round() * 60000);
      }
    case _Shape.wholeMinutesShifted:
      for (var e = 1; e < count; e++) {
        theirs(e, e, (lengths[e] / 60000).round() * 60000);
      }
    case _Shape.outliersShifted:
      // One length, every fourth episode a long one, and one place off.
      season.mine.clear();
      season.inMine.clear();
      final times = [for (var e = 0; e <= count; e++) e % 4 == 0 ? lengths[e] + 600000 : 2700000 + random.nextInt(3)];
      for (var e = 0; e < count; e++) {
        season.mine[e + 1] = times[e];
        season.inMine[e + 1] = {e};
        if (e > 0) theirs(e, e, times[e]);
      }
    case _Shape.introCut:
      final cut = 20000 + random.nextInt(70000);
      for (var e = 0; e < count; e++) {
        theirs(e + 1, e, copy(e) - cut);
      }
    case _Shape.introCutShifted:
      final cut = 20000 + random.nextInt(70000);
      for (var e = 1; e < count; e++) {
        theirs(e, e, copy(e) - cut);
      }
    case _Shape.palSpeedUp:
      final factor = random.nextBool() ? 24 / 25 : 23.976 / 25;
      for (var e = 0; e < count; e++) {
        theirs(e + 1, e, (copy(e) * factor).round());
      }
    case _Shape.someOtherCuts:
      for (var e = 0; e < count; e++) {
        theirs(e + 1, e, random.nextInt(10) < 3 ? _otherCut(random, lengths[e]) : null);
      }
    case _Shape.everyOtherCut:
      for (var e = 0; e < count; e++) {
        theirs(e + 1, e, _otherCut(random, lengths[e]));
      }
  }
  return season;
}

_Tally _judge(_Season season, {PrintThresholds? thresholds}) {
  final tally = _Tally();
  final print = SeasonPrint(season.mine, season.theirs, thresholds: thresholds);
  for (final number in season.mine.keys) {
    final theirs = season.inTheirs[number];
    if (theirs == null) continue;
    final same = season.inMine[number]!.intersection(theirs).isNotEmpty;
    tally.pairs++;
    switch (print.at(number)) {
      case EpisodeMatch.same:
        same ? tally.rightlySame++ : tally.wronglySame++;
      case EpisodeMatch.different:
        same ? tally.wronglyDifferent++ : tally.rightlyDifferent++;
      case EpisodeMatch.unknown:
        break;
    }
  }
  tally.seasons = 1;
  tally.seasonsWrong = tally.wronglySame + tally.wronglyDifferent > 0 ? 1 : 0;
  return tally;
}

Map<_Spread, Map<_Shape, _Tally>> _simulate({PrintThresholds? thresholds, int seasons = _seasonsPerCell}) {
  final random = Random(_seed);
  return {
    for (final spread in _Spread.values)
      spread: {
        for (final shape in _Shape.values)
          shape: () {
            final tally = _Tally();
            for (var i = 0; i < seasons; i++) {
              tally.add(_judge(_season(random, spread, shape), thresholds: thresholds));
            }
            return tally;
          }(),
      },
  };
}

_Tally _sum(Iterable<_Tally> tallies) {
  final sum = _Tally();
  tallies.forEach(sum.add);
  return sum;
}

void _report(String title, Map<_Spread, Map<_Shape, _Tally>> result) {
  final lines = StringBuffer('$title\n');
  for (final MapEntry(key: spread, value: shapes) in result.entries) {
    lines.writeln('${spread.name.padRight(8)} ${_sum(shapes.values)}');
  }
  for (final MapEntry(key: spread, value: shapes) in result.entries) {
    lines.writeln('${'aligned, ${spread.name}'.padRight(22)} ${shapes[_Shape.aligned]}');
  }
  for (final shape in _Shape.values) {
    lines.writeln('${shape.name.padRight(22)} ${_sum(result.values.map((s) => s[shape]!))}');
  }
  // ignore: avoid_print
  print(lines);
}

void main() {
  late final result = _simulate();

  test(
    'the print costs no coupling and couples wrongly only where no running time can tell, in ${_Spread.values.length * _Shape.values.length * _seasonsPerCell} seasons',
    () {
      _report(
        'tolerance ${printTolerance.inSeconds} s, margin ${printMargin.inSeconds} s, locks $printMinimumLocks',
        result,
      );
      final all = _sum(result.values.expand((shapes) => shapes.values));
      final hostile = _sum(
        result.values.expand((shapes) => shapes.entries.where((e) => _hostile.contains(e.key)).map((e) => e.value)),
      );
      expect(hostile.pairs, greaterThan(100000));
      // Taking one episode for two costs a coupling the number had right: that
      // is worse than today, and may not happen in any shape.
      expect(all.wronglyDifferent, 0, reason: 'one episode taken for two');
      // Coupling two episodes cannot be ruled out where a number names another
      // episode on each server, neither has the other's, and the two happen to
      // run as long: nothing in a running time tells. The number couples those
      // two today as well, so between two servers nothing gets worse. It must
      // stay rare, and happen nowhere else.
      final blind = {_Shape.oneOtherEpisode, _Shape.halfOtherEpisodes};
      for (final shape in _Shape.values) {
        final sum = _sum(result.values.map((shapes) => shapes[shape]!));
        if (!blind.contains(shape)) {
          expect(sum.wronglySame, 0, reason: shape.name);
          continue;
        }
        // ignore: avoid_print
        print(
          '${shape.name}: wrongly the same in ${sum.wronglySame} of ${sum.pairs} pairs '
          '(${(sum.wronglySame * 100 / sum.pairs).toStringAsFixed(3)}%), '
          '${sum.seasonsWrong} of ${sum.seasons} seasons (${(sum.seasonsWrong * 100 / sum.seasons).toStringAsFixed(2)}%)',
        );
        expect(sum.seasonsWrong * 100, lessThan(sum.seasons), reason: '${shape.name}: under one season in a hundred');
      }
    },
  );

  test('it says nothing where every episode runs as long', () {
    for (final spread in [_Spread.fixed, _Spread.frames, _Spread.tight]) {
      final sum = _sum(result[spread]!.values);
      expect(sum.silent, sum.pairs, reason: spread.name);
    }
  });

  test('it does speak where the running times differ', () {
    // Not a promise about real libraries: only that the method is not silent
    // on everything, which would make the zeroes above worthless.
    final wide = result[_Spread.wide]!;
    expect(wide[_Shape.aligned]!.rightlySame, greaterThan(wide[_Shape.aligned]!.pairs ~/ 2));
    expect(wide[_Shape.roundedToSeconds]!.rightlySame, greaterThan(wide[_Shape.roundedToSeconds]!.pairs ~/ 2));
    expect(wide[_Shape.shiftedByOne]!.rightlyDifferent, greaterThan(wide[_Shape.shiftedByOne]!.pairs ~/ 2));
    expect(wide[_Shape.shuffled]!.rightlyDifferent, greaterThan(wide[_Shape.shuffled]!.pairs ~/ 3));
    expect(_sum(result[_Spread.medium]!.values).rightlySame, greaterThan(0));
  });

  test('a season of one or two episodes is too little to go on', () {
    final random = Random(_seed);
    for (var i = 0; i < 2000; i++) {
      final tally = _judge(_season(random, _Spread.wide, _Shape.aligned, size: 1 + i % 2));
      expect(tally.silent, tally.pairs);
    }
  });

  test(
    'other thresholds, for whoever wants to move them',
    () {
      for (final (tolerance, margin, locks) in [
        (1, 3, 3),
        (2, 4, 3),
        (2, 6, 2),
        (2, 6, 3),
        (2, 6, 4),
        (2, 10, 3),
        (3, 9, 3),
        (5, 15, 3),
      ]) {
        _report(
          'tolerance $tolerance s, margin $margin s, locks $locks',
          _simulate(thresholds: (toleranceMs: tolerance * 1000, marginMs: margin * 1000, minimumLocks: locks)),
        );
      }
    },
    skip: Platform.environment['PRINT_SWEEP'] == null ? 'set PRINT_SWEEP=1 to print the sweep' : false,
  );
}
