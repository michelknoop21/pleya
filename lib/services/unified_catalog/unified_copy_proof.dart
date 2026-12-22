/// What a write to another copy of a title needs first. Grouping may fold two
/// cards on title and year, which is good enough to show one card and not good
/// enough to write: two films can share both (hoofdstuk 13.2).
library;

import 'dart:async';

import '../../media/ids.dart';
import '../../media/media_identity.dart';
import '../../media/episode_collection.dart';
import '../../media/media_item.dart';
import '../../media/media_backend.dart';
import '../../media/media_item_types.dart';
import '../../media/media_kind.dart';
import '../../media/media_server_client.dart';
import '../../media/unified/carried_external_ids.dart';
import '../../media/unified/identity_evidence.dart';
import '../../media/unified/unified_media_source.dart';
import '../../utils/app_logger.dart';
import '../../utils/external_ids.dart';
import '../../utils/stored_identity_trust.dart';
import 'source_episode_index.dart';

/// [guid] when it says what the title is. An unmatched item carries a
/// server-local one, and two servers can hold the same `local://` number for
/// two different home videos. The raw value stays: servers compare it as they
/// stored it.
String? provingGuid(String? guid) {
  if (normalizeStableGuid(guid) == null) return null;
  return guid!.trim().toLowerCase().startsWith('local://') ? null : guid.trim();
}

/// A copy of an episode, a season or a series, and the episode list of its
/// server.
typedef ListedCopy = ({MediaItem item, SourceEpisodes? list});

/// The copies one mark reaches, in the order they were picked. Whoever picks
/// the next one compares it with those before it and adds it in one go: two
/// that contradict each other must not both get the mark.
extension ReachedCopies on List<ListedCopy> {
  /// What was picked before [item], or everything when it is not in here yet.
  Iterable<ListedCopy> before(MediaItem item) => takeWhile((c) => c.item.globalKey != item.globalKey);

  void pick(MediaItem item, SourceEpisodes? list) {
    if (every((c) => c.item.globalKey != item.globalKey)) add((item: item, list: list));
  }

  /// Whether [item] can be the episode the ones before it are.
  /// A number or a date that says otherwise always keeps it out. Running
  /// times that say otherwise do not, once a number ties it to one of them.
  bool fitsEpisode(MediaItem item, SourceEpisodes? list) {
    EpisodeMatch proof(ListedCopy c) => SourceEpisodes.matchOnProof(c.item, c.list, item, list);
    if (before(item).any((c) => proof(c) == EpisodeMatch.different)) return false;
    if (before(item).any((c) => proof(c) == EpisodeMatch.same)) return true;
    return before(item).every((c) => SourceEpisodes.match(c.item, c.list, item, list) != EpisodeMatch.different);
  }

  /// Whether the seasons in [list], of [item], are numbered like those before.
  bool fitsNumbering(MediaItem item, SourceEpisodes list) =>
      before(item).every((c) => c.list?.numberedLike(list) ?? true);
}

/// Decides whether two sources are one title, on a shared guid or provider
/// number. Reads what a source does not carry itself, once per source, from a
/// server [clientFor] hands out.
class UnifiedCopyProof {
  UnifiedCopyProof(this.clientFor, {this.wait = const Duration(seconds: 3)});

  final MediaServerClient? Function(ServerId serverId) clientFor;
  final Duration wait;
  final Map<String, Future<ExternalIds?>> _ids = {};

  Future<bool> sameTitle(UnifiedMediaSource a, UnifiedMediaSource b) async {
    final trustedA = canTrustStoredIdentity(a.item, clientFor(a.serverId));
    final trustedB = canTrustStoredIdentity(b.item, clientFor(b.serverId));
    final idsOf = await Future.wait([_idsOf(a), _idsOf(b)]);
    final lostA = trustedA && !canTrustStoredIdentity(a.item, clientFor(a.serverId));
    final lostB = trustedB && !canTrustStoredIdentity(b.item, clientFor(b.serverId));
    if (lostA || lostB) {
      if (lostA) _ids.remove(a.sourceKey);
      if (lostB) _ids.remove(b.sourceKey);
      return false;
    }
    final claim = MediaIdentity(guid: _titleGuid(a), externalIds: idsOf.first, title: a.item.title, kind: a.item.kind);
    final other = (item: b.item.copyWith(guid: _titleGuid(b)), ids: idsOf.last);
    return claim.pickAllMatches([other], allowTitleFallback: false).isNotEmpty;
  }

  /// Whether a season number means the same on [a] and [b], read from their
  /// episode lists. Null when either does not answer: nothing is marked on a
  /// guess, and the viewer can be told it was not.
  Future<bool?> numberedAlike(UnifiedMediaSource a, UnifiedMediaSource b, SourceEpisodeIndex index) async {
    final (mine, theirs) = await (_listOf(a, index), _listOf(b, index)).wait;
    return mine == null || theirs == null ? null : mine.numberedLike(theirs);
  }

  /// Whether the episode groups [a] and [b] are one episode. Reads the episode
  /// lists only when the two rows do not decide it: they can show that the
  /// number moved. A list that does not answer leaves the number as it stands.
  Future<EpisodeMatch> matchEpisode(UnifiedMediaSource a, UnifiedMediaSource b, SourceEpisodeIndex index) async {
    final match = matchEpisodes(a.item, b.item);
    if (match != EpisodeMatch.unknown) return match;
    final (mine, theirs) = await (_listOf(a, index), _listOf(b, index)).wait;
    return SourceEpisodes.match(a.item, mine, b.item, theirs);
  }

  Future<SourceEpisodes?> _listOf(UnifiedMediaSource source, SourceEpisodeIndex index) async {
    final client = clientFor(source.serverId);
    return client == null ? index.loaded(source) : index.of(source, client);
  }

  /// An episode's guid names that episode, and each server has its own.
  static String? _titleGuid(UnifiedMediaSource source) => source.item.isEpisode ? null : provingGuid(source.item.guid);

  Future<ExternalIds> _idsOf(UnifiedMediaSource source) async {
    final trusted = canTrustStoredIdentity(source.item, clientFor(source.serverId));
    if (source.item.backend != MediaBackend.pleyaServer && source.externalIds.hasAny) return source.externalIds;
    final carried = externalIdsCarriedBy(source.item, allowLegacyPleya: trusted);
    if (carried != null) return carried;
    if (!trusted) _ids.remove(source.sourceKey);
    final read = await (_ids[source.sourceKey] ??= _read(source));
    // A server that did not answer gets asked again next time.
    if (read == null) _ids.remove(source.sourceKey);
    return read ?? const ExternalIds();
  }

  Future<ExternalIds?> _read(UnifiedMediaSource source) async {
    final client = clientFor(source.serverId);
    final id = source.item.kind == MediaKind.movie ? source.item.id : seriesIdOf(source);
    if (client == null || id == null) return null;
    try {
      return await client.fetchExternalIds(id).timeout(wait);
    } catch (e) {
      appLogger.d('No provider numbers for ${source.sourceKey}', error: e);
      return null;
    }
  }
}

/// What a mark on a season reaches of [season], its copy on the server of
/// [theirs]: the season, or only the episodes [mine] holds as well. Leaves out
/// what contradicts one of [others], the copies this mark already reaches.
/// Nothing when a list is missing: that is no proof that all of it is shared.
List<MediaItem> sharedPartOfSeason(
  MediaItem season,
  SourceEpisodes? mine,
  SourceEpisodes? theirs, {
  Iterable<ListedCopy> others = const [],
}) {
  final number = season.index;
  if (number == null || mine == null || theirs == null) return const [];
  final part = theirs.sharedOfSeason(number, mine);
  final episodes = part ?? [...theirs.all.where((e) => e.parentIndex == number)];
  final fitting = [
    for (final other in others)
      if (other.list case final list?) {for (final e in theirs.beside(list)) e.id},
  ];
  final kept = [...episodes.where((e) => episodeCoordinateOf(e) == null || fitting.every((ids) => ids.contains(e.id)))];
  return part == null && kept.length == episodes.length ? [season] : kept;
}

/// The seasons of [copy] that [show] holds too, Specials left out. Empty when
/// either side does not answer: nothing is marked on a guess.
Future<List<MediaItem>> seasonsInCommon(
  MediaItem show,
  MediaItem copy, {
  required MediaServerClient? Function(ServerId serverId) clientFor,
}) async {
  final mine = serverIdOrNull(show.serverId);
  final theirs = serverIdOrNull(copy.serverId);
  if (mine == null || theirs == null) return const [];
  try {
    final own = await clientFor(mine)?.fetchChildren(show.id);
    final other = await clientFor(theirs)?.fetchChildren(copy.id);
    final numbers = {
      for (final season in own ?? const <MediaItem>[])
        if (season.isSeason && season.index != null && !isSpecialSeasonNumber(season.index)) season.index,
    };
    return [
      for (final season in other ?? const <MediaItem>[])
        if (season.isSeason && numbers.contains(season.index)) season.copyWith(serverId: theirs.value),
    ];
  } catch (e) {
    appLogger.d('Seasons of ${show.globalKey} and ${copy.globalKey} could not be compared', error: e);
    return const [];
  }
}
