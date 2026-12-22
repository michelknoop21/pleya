/// The episodes of one series per source, addressed by season and episode
/// number (hoofdstuk 11.8 of docs/tvos-unified-experience.md, besluit 1 of
/// DEC-205 "Eén titel over servers heen").
///
/// Rating keys are per server, so the page's episode list cannot name another
/// server's copy: the two numbers do. They only mean the same on two servers
/// that divide the series alike. Plex can hold as season 2 what another server
/// holds as season 1 of a series of its own, under one shared provider number.
/// [SourceEpisodes.numberedLike] tells those apart on air dates, and
/// [SourceEpisodes.match] tells two single episodes apart: servers can also
/// number a few episodes of one season differently.
library;

import 'dart:async';

import '../../media/episode_collection.dart';
import '../../media/media_backend.dart';
import '../../media/media_item.dart';
import '../../media/media_item_types.dart';
import '../../media/media_server_client.dart';
import '../../media/media_version.dart';
import '../../media/unified/unified_media_source.dart';
import '../../utils/app_logger.dart';
import '../../utils/media_server_timeouts.dart';
import 'episode_print.dart';

typedef EpisodeCoordinate = ({int season, int episode});

/// The coordinate of [item]. Null for anything but an episode with both
/// numbers: an episode without them has no identity outside its own server.
EpisodeCoordinate? episodeCoordinateOf(MediaItem item) {
  final season = item.parentIndex;
  final episode = item.index;
  if (!item.isEpisode || season == null || episode == null) return null;
  return (season: season, episode: episode);
}

/// One source's episodes. A coordinate held by two rows is left out: a double
/// code without stronger proof names nothing (hoofdstuk 11.8).
class SourceEpisodes {
  SourceEpisodes(Iterable<MediaItem> episodes) {
    for (final episode in episodes) {
      if (episode.isEpisode) _rows.add(episode);
      final coordinate = episodeCoordinateOf(episode);
      if (coordinate == null) {
        if (episode.isEpisode) _unnumbered.add(episode);
        continue;
      }
      if (_byCoordinate.containsKey(coordinate)) _doubled.add(coordinate);
      _byCoordinate[coordinate] = episode;
    }
    _doubled.forEach(_byCoordinate.remove);
  }

  final Map<EpisodeCoordinate, MediaItem> _byCoordinate = {};
  final Set<EpisodeCoordinate> _doubled = {};

  /// Every row the server sent, also those a double number left out.
  final List<MediaItem> _rows = [];

  /// Episodes whose season or number the server does not know. They name nothing
  /// on another server, but a mark on their season does reach them.
  final List<MediaItem> _unnumbered = [];

  /// The numbers a file with several episodes holds beyond its own.
  late final Set<EpisodeCoordinate> _insideDoubleFile = {
    for (final MapEntry(key: at, value: item) in _byCoordinate.entries)
      for (var n = at.episode + 1; n <= _lastNumberOf(item); n++) (season: at.season, episode: n),
  };

  late final Map<DateTime, List<MediaItem>> _byDay = () {
    final days = <DateTime, List<MediaItem>>{};
    for (final item in _byCoordinate.values) {
      final day = isSpecialSeasonNumber(item.parentIndex) ? null : airDateOf(item);
      if (day != null) (days[day] ??= []).add(item);
    }
    return days;
  }();

  late final Map<String, List<MediaItem>> _byNumber = () {
    final numbers = <String, List<MediaItem>>{};
    for (final item in _byCoordinate.values) {
      for (final number in episodeNumbersOf(item).values) {
        (numbers[number] ??= []).add(item);
      }
    }
    return numbers;
  }();

  /// Numbers on more than one episode here: a series number, or an error.
  late final Set<String> _seriesWide = {
    for (final MapEntry(key: number, value: items) in _byNumber.entries)
      if (items.length > 1) number,
  };

  MediaItem? at(EpisodeCoordinate coordinate) => _byCoordinate[coordinate];

  Iterable<MediaItem> get all => _byCoordinate.values;

  /// Whether a number means the same episode here and in [other]. Not when in
  /// one season most of the episodes both can date aired far apart. One wrong
  /// date does not cost a source its place, and without dates the numbers stand.
  /// Specials are left out: servers number those differently anyway.
  ///
  /// Two lists without a season in common can still be one season under two
  /// numbers. Then the same episode number aired on the same day in both.
  bool numberedLike(SourceEpisodes other) {
    final compared = <int, int>{};
    final apart = <int, int>{};
    for (final MapEntry(key: coordinate, value: mine) in _byCoordinate.entries) {
      final theirs = other.at(coordinate);
      if (theirs == null || isSpecialSeasonNumber(coordinate.season)) continue;
      if (airDateOf(mine) == null || airDateOf(theirs) == null) continue;
      compared.update(coordinate.season, (n) => n + 1, ifAbsent: () => 1);
      if (airedFarApart(mine, theirs)) apart.update(coordinate.season, (n) => n + 1, ifAbsent: () => 1);
    }
    if (compared.isEmpty) return !_holdsSameSeasonUnderAnotherNumber(other);
    return !apart.entries.any((e) => e.value * 2 > compared[e.key]!);
  }

  /// Whether [mine] of [mineIn] and [theirs] of [theirsIn], two rows with one
  /// number, are one episode. On top of what the rows say themselves
  /// ([matchEpisodes]) their lists can prove that the number moved: one of the
  /// two is on the other server under another number. A row without a date is
  /// only judged by the date of the other where the season has moved for sure:
  /// two episodes of one evening share a date too. The rows out of the lists
  /// are compared, because a page's own row can lack their numbers.
  ///
  /// What all of that leaves unknown, the running times may still settle
  /// ([_matchOnPrint]). They never overrule a number or a date.
  static EpisodeMatch match(MediaItem mine, SourceEpisodes? mineIn, MediaItem theirs, SourceEpisodes? theirsIn) {
    final match = matchOnProof(mine, mineIn, theirs, theirsIn);
    if (match != EpisodeMatch.unknown || mineIn == null || theirsIn == null) return match;
    return mineIn._matchOnPrint(mine, theirs, theirsIn);
  }

  /// [match] without the running times: what provider numbers, dates and a
  /// number found elsewhere prove. Where copies of three servers are weighed
  /// against each other, this outranks what only the print says.
  static EpisodeMatch matchOnProof(MediaItem mine, SourceEpisodes? mineIn, MediaItem theirs, SourceEpisodes? theirsIn) {
    final match = _matchOnOwnProof(mine, mineIn, theirs, theirsIn);
    if (match != EpisodeMatch.unknown || mineIn == null || theirsIn == null) return match;
    if (airDateOf(mineIn._listed(mine) ?? mine) != null && airDateOf(theirsIn._listed(theirs) ?? theirs) != null) {
      return match;
    }
    if (!mineIn._shiftedSeasons(theirsIn).contains(mine.parentIndex)) return match;
    return _isElsewhere(mine, mineIn, theirs, theirsIn) ? EpisodeMatch.different : match;
  }

  static EpisodeMatch _matchOnOwnProof(
    MediaItem mine,
    SourceEpisodes? mineIn,
    MediaItem theirs,
    SourceEpisodes? theirsIn,
  ) {
    final a = mineIn?._listed(mine) ?? mine;
    final b = theirsIn?._listed(theirs) ?? theirs;
    final match = matchEpisodes(a, b, seriesWide: _wide(mineIn, theirsIn));
    if (match != EpisodeMatch.unknown) return match;
    final moved =
        theirsIn?._elsewhereOnNumber(a, mineIn) != null ||
        mineIn?._elsewhereOnNumber(b, theirsIn) != null ||
        airedOnOtherDays(a, b) && _isElsewhere(a, mineIn, b, theirsIn);
    return moved ? EpisodeMatch.different : EpisodeMatch.unknown;
  }

  /// What the files say about [mine] and [theirs], two rows at one number that
  /// carry no number of their own and no telling date (DEC-XXX "De afdruk van
  /// een seizoen"). One file on both servers is one episode. Else the running
  /// times of the season decide, where they stand alone ([SeasonPrint]). Not
  /// for a Special: servers number those apart so often that a fit by chance
  /// is too likely, and there the number does not couple by itself.
  EpisodeMatch _matchOnPrint(MediaItem mine, MediaItem theirs, SourceEpisodes theirsIn) {
    final at = episodeCoordinateOf(mine);
    final a = _listed(mine);
    final b = theirsIn._listed(theirs);
    if (at == null || a == null || b == null || episodeCoordinateOf(theirs) != at) return EpisodeMatch.unknown;
    if (_holdsSameFile(a, b, theirsIn)) return EpisodeMatch.same;
    if (isSpecialSeasonNumber(at.season)) return EpisodeMatch.unknown;
    final match = _printOf(at.season, theirsIn).at(at.episode);
    // Both servers date the two on one day, and nothing else on that day: the
    // dates stand for the number, and running times do not outweigh them.
    return match == EpisodeMatch.different && _datedAlone(a) && theirsIn._datedAlone(b) && !airedOnOtherDays(a, b)
        ? EpisodeMatch.unknown
        : match;
  }

  final Expando<Map<int, SeasonPrint>> _prints = Expando();

  SeasonPrint _printOf(int season, SourceEpisodes theirsIn) =>
      (_prints[theirsIn] ??= {})[season] ??= SeasonPrint(_timesOf(season), theirsIn._timesOf(season));

  /// The episode here that [theirs] is under another number of its season, on
  /// running time. The print that says a number moved also says where to: a
  /// mark on the season must still reach the episode there.
  MediaItem? _elsewhereOnPrint(MediaItem theirs, SourceEpisodes theirsIn) {
    final at = episodeCoordinateOf(theirs);
    if (at == null || isSpecialSeasonNumber(at.season) || theirsIn._listed(theirs) == null) return null;
    final number = _printOf(at.season, theirsIn).movedFrom(at.episode);
    final found = number == null ? null : this.at((season: at.season, episode: number));
    if (found == null) return null;
    return matchEpisodes(theirs, found, seriesWide: _wide(this, theirsIn)) == EpisodeMatch.different ? null : found;
  }

  Map<int, int?> _timesOf(int season) => {
    for (final MapEntry(key: at, value: item) in _byCoordinate.entries)
      if (at.season == season) at.episode: item.durationMs,
  };

  bool _datedAlone(MediaItem item) => _byDay[airDateOf(item)]?.length == 1;

  /// How many rows here hold a file of a size, in bytes.
  late final Map<int, int> _rowsBySize = () {
    final rows = <int, int>{};
    for (final item in _rows) {
      for (final size in {for (final file in _filesOf(item)) file.size}) {
        rows.update(size, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    return rows;
  }();

  /// Whether [mine] and [theirs] are one file: the same size to the byte and
  /// the same running time. Servers round a running time their own way, so a
  /// second of difference is the same length; the size carries the proof. Not
  /// when a server shows the file on more rows. Plex does that for a file with
  /// two episodes, and then the file names neither of them.
  bool _holdsSameFile(MediaItem mine, MediaItem theirs, SourceEpisodes theirsIn) => _filesOf(mine).any(
    (own) =>
        _rowsBySize[own.size] == 1 &&
        theirsIn._rowsBySize[own.size] == 1 &&
        _filesOf(theirs).any((other) => other.size == own.size && (other.ms - own.ms).abs() <= sameFileSlackMs),
  );

  /// The files of [episode] whose size and running time are both known. A
  /// version in several parts is left out: its size is spread over them.
  static Iterable<({int size, int ms})> _filesOf(MediaItem episode) sync* {
    for (final version in episode.mediaVersions ?? const <MediaVersion>[]) {
      if (version.parts.length != 1) continue;
      final size = version.parts.single.sizeBytes ?? 0;
      final ms = version.parts.single.durationMs ?? episode.durationMs ?? 0;
      if (size > 0 && ms > 0) yield (size: size, ms: ms);
    }
  }

  static bool _isElsewhere(MediaItem mine, SourceEpisodes? mineIn, MediaItem theirs, SourceEpisodes? theirsIn) =>
      theirsIn?._elsewhere(mineIn?._listed(mine) ?? mine, mineIn) != null ||
      mineIn?._elsewhere(theirsIn?._listed(theirs) ?? theirs, theirsIn) != null;

  /// The episodes here that can stand at their number in the order of [own].
  /// Not a different episode, not one [own] has under another number or inside
  /// a double file, and a Special only when it is proven to be the same one.
  Iterable<MediaItem> beside(SourceEpisodes own) {
    if (identical(this, own)) return all;
    final shifted = _shiftedSeasons(own);
    return _byCoordinate.entries
        .where((e) {
          final mine = own.at(e.key);
          if (isSpecialSeasonNumber(e.key.season)) {
            return mine != null && match(mine, own, e.value, this) == EpisodeMatch.same;
          }
          if (mine != null) return match(mine, own, e.value, this) != EpisodeMatch.different;
          return !own._insideDoubleFile.contains(e.key) && own._provenElsewhere(e.value, this, shifted) == null;
        })
        .map((e) => e.value);
  }

  /// Whether this list says anything about season [number]. An answer without
  /// it proves nothing about what the season holds.
  bool knowsSeason(int number) =>
      _byCoordinate.keys.followedBy(_doubled).any((at) => at.season == number) ||
      _unnumbered.any((e) => e.parentIndex == number);

  /// The episodes of season [number] here that [mine] has in that season too,
  /// or null when that is all of them: then the season itself can be marked.
  List<MediaItem>? sharedOfSeason(int number, SourceEpisodes mine) {
    if (!knowsSeason(number) || !mine.knowsSeason(number)) return const [];
    final shifted = _shiftedSeasons(mine);
    bool has(EpisodeCoordinate at) =>
        mine._byCoordinate.containsKey(at) || mine._doubled.contains(at) || mine._insideDoubleFile.contains(at);
    bool isShared(EpisodeCoordinate at, MediaItem episode) {
      final own = mine.at(at);
      if (own == null || match(own, mine, episode, this) != EpisodeMatch.different) {
        final last = _lastNumberOf(episode);
        if ([for (var n = at.episode; n <= last; n++) (season: at.season, episode: n)].every(has)) return true;
      }
      final found = mine._provenElsewhere(episode, this, shifted);
      return found?.parentIndex == number && mine._tellsApart(episode, found!, this);
    }

    final inSeason = _byCoordinate.entries.where((e) => e.key.season == number);
    // A row that names no season can sit in this one.
    final unnumbered = _unnumbered.where((e) => e.parentIndex == null || e.parentIndex == number);
    final shared = [
      for (final e in inSeason)
        if (isShared(e.key, e.value)) e.value,
      for (final episode in unnumbered)
        if (mine._hasUnnumbered(episode, this)) episode,
    ];
    final whole =
        shared.length == inSeason.length + unnumbered.length && _doubled.where((at) => at.season == number).every(has);
    return whole ? null : shared;
  }

  /// Whether [theirs], a row without a number, is here without one as well: on
  /// its own provider number, or as the only one of its day on both servers.
  bool _hasUnnumbered(MediaItem theirs, SourceEpisodes theirsIn) {
    List<MediaItem> sameDay(SourceEpisodes list) => [
      for (final e in list._unnumbered)
        if (e.parentIndex == theirs.parentIndex && airDateOf(e) == airDateOf(theirs)) e,
    ];
    if (_unnumbered.any((e) => e.parentIndex == theirs.parentIndex && matchEpisodes(e, theirs) == EpisodeMatch.same)) {
      return true;
    }
    if (airDateOf(theirs) == null || sameDay(theirsIn).length != 1) return false;
    final here = sameDay(this);
    return here.length == 1 && matchEpisodes(here.single, theirs) != EpisodeMatch.different;
  }

  final Expando<Set<int>> _shiftedFrom = Expando();

  /// The regular seasons in which a number names another episode here than in
  /// [other].
  Set<int> _shiftedSeasons(SourceEpisodes other) => _shiftedFrom[other] ??= {
    for (final MapEntry(key: at, value: item) in _byCoordinate.entries)
      if (!isSpecialSeasonNumber(at.season))
        if (other.at(at) case final theirs? when _matchOnOwnProof(item, this, theirs, other) == EpisodeMatch.different)
          at.season,
  };

  /// [_elsewhere], but a shared air date only counts in a season that is known
  /// to be [shifted]: a season out on one day has the date on every episode.
  /// What neither finds, the running times may ([_elsewhereOnPrint]).
  MediaItem? _provenElsewhere(MediaItem theirs, SourceEpisodes theirsIn, Set<int> shifted) =>
      (shifted.contains(theirs.parentIndex) ? _elsewhere(theirs, theirsIn) : _elsewhereOnNumber(theirs, theirsIn)) ??
      _elsewhereOnPrint(theirs, theirsIn);

  /// Whether [found] here really is [theirs], and not just an episode of the
  /// same day: this server must have as many of that day as the other one.
  bool _tellsApart(MediaItem theirs, MediaItem found, SourceEpisodes theirsIn) {
    if (matchEpisodes(theirs, found, seriesWide: _wide(this, theirsIn)) == EpisodeMatch.same) return true;
    final there = theirsIn._byDay[airDateOf(theirs)]?.length ?? 0;
    return there <= (_byDay[airDateOf(found)]?.length ?? 0);
  }

  /// The regular episode here that [theirs] is under another number: on its own
  /// provider number, else on its air date.
  MediaItem? _elsewhere(MediaItem theirs, SourceEpisodes? theirsIn) {
    final onNumber = _elsewhereOnNumber(theirs, theirsIn);
    final day = airDateOf(theirs);
    if (onNumber != null || day == null) return onNumber;
    final at = episodeCoordinateOf(theirs);
    final wide = _wide(this, theirsIn);
    for (final offset in const [0, -1, 1]) {
      for (final item in _byDay[day.add(Duration(days: offset))] ?? const <MediaItem>[]) {
        if (episodeCoordinateOf(item) == at) continue;
        if (matchEpisodes(theirs, item, seriesWide: wide) != EpisodeMatch.different) return item;
      }
    }
    return null;
  }

  MediaItem? _elsewhereOnNumber(MediaItem theirs, SourceEpisodes? theirsIn) {
    final at = episodeCoordinateOf(theirs);
    final wide = _wide(this, theirsIn);
    for (final number in episodeNumbersOf(theirs).values) {
      for (final item in _byNumber[number] ?? const <MediaItem>[]) {
        if (episodeCoordinateOf(item) == at || isSpecialSeasonNumber(item.parentIndex)) continue;
        if (matchEpisodes(theirs, item, seriesWide: wide) == EpisodeMatch.same) return item;
      }
    }
    return null;
  }

  MediaItem? _listed(MediaItem item) {
    final coordinate = episodeCoordinateOf(item);
    final listed = coordinate == null ? null : at(coordinate);
    return listed?.id == item.id ? listed : null;
  }

  static Set<String> _wide(SourceEpisodes? a, SourceEpisodes? b) => {...?a?._seriesWide, ...?b?._seriesWide};

  /// Jellyfin and Emby keep one row for a file with several episodes, with the
  /// last number beside it. Plex has a row per episode.
  static int _lastNumberOf(MediaItem episode) {
    final end = (episode.backend == MediaBackend.jellyfin) ? (episode.raw?['IndexNumberEnd']) : null;
    final first = episode.index ?? 0;
    return end is int && end > first ? end : first;
  }

  bool _holdsSameSeasonUnderAnotherNumber(SourceEpisodes other) {
    final theirs = <int, List<({int season, DateTime aired})>>{};
    for (final MapEntry(key: at, value: item) in other._byCoordinate.entries) {
      final aired = airDateOf(item);
      if (aired == null || isSpecialSeasonNumber(at.season)) continue;
      (theirs[at.episode] ??= []).add((season: at.season, aired: aired));
    }
    return _byCoordinate.entries.any((e) {
      final aired = airDateOf(e.value);
      if (aired == null || isSpecialSeasonNumber(e.key.season)) return false;
      // A day of difference is a time zone.
      return (theirs[e.key.episode] ?? const []).any(
        (t) => t.season != e.key.season && t.aired.difference(aired).inDays.abs() <= 1,
      );
    });
  }
}

/// The series id of [source]: its own for a series, the parent's for a season,
/// the grandparent's for an episode group out of Verder kijken.
String? seriesIdOf(UnifiedMediaSource source) => seriesIdOfItem(source.item);

/// Jellyfin names a season's series in the field of a grandparent.
String? seriesIdOfItem(MediaItem item) {
  if (item.isShow) return item.id;
  return item.isSeason ? item.grandparentId ?? item.parentId : item.grandparentId;
}

/// Loads and keeps [SourceEpisodes] for the sources of one title.
///
/// A list is fetched once and shared between the page and the player of that
/// title. [invalidate] forgets it, so the next read sees the watch state a play
/// left behind. The last good list stays readable through [loaded]: a server
/// that went away during the play can still be addressed for a queued write.
class SourceEpisodeIndex {
  SourceEpisodeIndex({this.timeout = MediaServerTimeouts.interactive});

  /// Ceiling per server. A slow second server must not hold up a play that
  /// could have started from the first.
  final Duration timeout;

  final Map<String, Future<SourceEpisodes?>> _inFlight = {};
  final Map<String, SourceEpisodes> _loaded = {};

  SourceEpisodes? loaded(UnifiedMediaSource source) => _loaded[source.sourceKey];

  /// The episodes of [source] through [client]. Null when it cannot answer,
  /// which is not the same as answering with nothing.
  Future<SourceEpisodes?> of(UnifiedMediaSource source, MediaServerClient client) {
    final seriesId = seriesIdOf(source);
    if (seriesId == null) return Future.value();
    return _inFlight[source.sourceKey] ??= _fetch(source, client, seriesId);
  }

  Future<SourceEpisodes?> _fetch(UnifiedMediaSource source, MediaServerClient client, String seriesId) async {
    try {
      final episodes = await client.fetchPlayableDescendants(seriesId).timeout(timeout);
      final list = SourceEpisodes([
        for (final episode in episodes)
          episode.copyWith(
            serverId: source.serverId.value,
            serverName: episode.serverName ?? source.serverName,
            libraryId: episode.libraryId ?? source.libraryId,
            libraryTitle: episode.libraryTitle ?? source.libraryTitle,
          ),
      ]);
      _loaded[source.sourceKey] = list;
      return list;
    } catch (e, st) {
      appLogger.d('Episodes of ${source.sourceKey} could not be read', error: e, stackTrace: st);
      // Not kept: the next read asks again. After the microtask, because a
      // client that throws before its first await lands here before [of] has
      // stored this future.
      scheduleMicrotask(() => _inFlight.remove(source.sourceKey));
      return _loaded[source.sourceKey];
    }
  }

  void invalidate() => _inFlight.clear();
}
