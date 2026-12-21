/// The episodes of one series per source, addressed by season and episode
/// number (hoofdstuk 11.8 of docs/tvos-unified-experience.md, besluit 1 of
/// DEC-205 "Eén titel over servers heen").
///
/// Rating keys are per server, so the page's episode list cannot name another
/// server's copy: the two numbers do. They only mean the same on two servers
/// that divide the series alike. Plex can hold as season 2 what another server
/// holds as season 1 of a series of its own, under one shared provider number.
/// [SourceEpisodes.numberedLike] tells those apart on air dates.
library;

import 'dart:async';

import '../../media/episode_collection.dart';
import '../../media/media_item.dart';
import '../../media/media_item_types.dart';
import '../../media/media_server_client.dart';
import '../../media/unified/unified_media_source.dart';
import '../../utils/app_logger.dart';
import '../../utils/media_server_timeouts.dart';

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
    final doubled = <EpisodeCoordinate>{};
    for (final episode in episodes) {
      final coordinate = episodeCoordinateOf(episode);
      if (coordinate == null) continue;
      if (_byCoordinate.containsKey(coordinate)) doubled.add(coordinate);
      _byCoordinate[coordinate] = episode;
    }
    doubled.forEach(_byCoordinate.remove);
  }

  final Map<EpisodeCoordinate, MediaItem> _byCoordinate = {};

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
