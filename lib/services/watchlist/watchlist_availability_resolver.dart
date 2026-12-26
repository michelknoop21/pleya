import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../media/ids.dart';
import '../../media/media_backend.dart';
import '../../media/media_identity.dart';
import '../../media/media_item.dart';
import '../../media/media_server_client.dart';
import '../../media/watchlist_entry.dart';
import '../../utils/app_logger.dart';
import '../api_cache.dart';
import '../unified_catalog/source_resolver.dart' show fanOutFindAllByIdentity;
import 'watchlist_visibility.dart';

/// Where a title turned out to live, and how sure we are that the answer is
/// the whole story.
typedef WatchlistMatchResult = ({MediaItem? match, bool coverageComplete});

/// One server the resolver is allowed to ask.
///
/// [online] is separate from the client on purpose. A server that belongs to
/// the profile but is offline right now still counts in the denominator, which
/// is the whole reason `coverageComplete` can be false.
typedef EligibleServer = ({ServerId serverId, MediaBackend backend, MediaServerClient? client, bool online});

/// Looks up watchlist titles on the servers of the active profile.
///
/// **Coverage is derived from expectation, not from what happened to be
/// online.** Fanning out over the reachable clients only would make
/// `coverageComplete` meaningless: an offline server is not in that set, so
/// coverage would always be complete and a title sitting on the one server
/// that is down would read as "not in your libraries" and invite a request for
/// content the user already owns.
///
/// So the denominator is every server of this profile whose client can answer
/// a `findAllByIdentity` at all, and the numerator is those that actually did:
///
/// ```
/// eligible = servers of the active profile whose client can findAllByIdentity
/// checked  = eligible servers that answered without error
/// coverageComplete = checked == eligible
/// ```
///
/// Offline, timeout and transport error all count as not checked. A local
/// folder, a Pleya Share and a Pleya Server cannot match on catalogue identity
/// at all, so they are not eligible: they stay out of the denominator instead
/// of pretending to have looked.
class WatchlistAvailabilityResolver {
  WatchlistAvailabilityResolver({
    required this.profileId,
    required this.serversFor,
    required this.cache,
    this.maxConcurrent = 4,
    this.now,
    this.visibility,
  });

  /// Keeps a copy in a library the profile hides from being the match; null
  /// when nothing can be hidden.
  final WatchlistVisibility? visibility;

  /// The profile these answers belong to. Part of every cache key, because a
  /// match is only meaningful for the servers one profile can reach.
  final String profileId;

  /// Every server of the active profile, in a deterministic order.
  final List<EligibleServer> Function() serversFor;

  final ApiCache cache;

  /// Ceiling on parallel lookups. Plex Discover's rate limits are unknown, and
  /// a 300-title list would otherwise open 300 sockets at once.
  final int maxConcurrent;

  /// Injectable clock, so the TTL tests do not have to sleep.
  final DateTime Function()? now;

  /// A hit stays good for a week. It is still revalidated on read: the server
  /// it names has to still belong to this profile and be online.
  static const Duration positiveTtl = Duration(days: 7);

  /// A miss is only worth six hours, only when coverage was complete, and only
  /// for the servers that were asked.
  static const Duration negativeTtl = Duration(hours: 6);

  static final ServerId cacheServerId = ServerId('watchlist-availability');

  DateTime get _now => (now ?? DateTime.now)();

  /// Resolve one title.
  ///
  /// Returns the matching server item plus whether every eligible server was
  /// reached. A caller that gets `coverageComplete: false` with no match knows
  /// only that the servers it could reach do not have it.
  Future<WatchlistMatchResult> resolve(WatchlistEntry entry) => resolveIdentity(identityOf(entry), cacheKey: entry.key);

  /// The same lookup for a title that is not a watchlist entry, such as one
  /// Seerr reports as available. [cacheKey] names it in the answer cache.
  Future<WatchlistMatchResult> resolveIdentity(MediaIdentity identity, {required String cacheKey}) async {
    if (!identity.isSearchable) return (match: null, coverageComplete: true);

    final servers = serversFor();
    final eligible = servers.where(_isEligible).toList();

    final hidden = await visibility?.hiddenKeys() ?? const <String>{};
    final endpoint = _endpointFor(cacheKey, hidden);
    final cached = await _readCache(endpoint, eligible);
    if (cached != null) return cached;

    final reachable = eligible.where((s) => s.online && s.client != null).toList();
    MediaItem? match;
    var checked = 0;

    // Delegates the actual per-server dispatch to the same primitive the
    // all-source resolver uses (hoofdstuk 4.3: one identity pipeline, not a
    // second ad hoc resolver) — findAllByIdentity per server, in bounded,
    // deterministically-ordered batches. This resolver's own contract only
    // needs the first match, so it stops the shared fan-out as soon as one
    // turns up, in the same deterministic server order as before.
    for (var i = 0; i < reachable.length && match == null; i += maxConcurrent) {
      final servers = reachable.skip(i).take(maxConcurrent).toList();
      final answers = <ServerId, List<MediaItem>>{};
      await fanOutFindAllByIdentity(
        servers: [for (final s in servers) (serverId: s.serverId, client: s.client, online: s.online)],
        identity: identity,
        maxConcurrent: maxConcurrent,
        onBatch: (batch) {
          for (final result in batch) {
            if (result.ok) answers[result.serverId] = result.matches;
          }
          return false;
        },
      );
      // Only the copies this profile may see, and before one is picked: the
      // title can be in another library as well.
      final visible = await Future.wait([
        for (final s in servers)
          if (answers[s.serverId] case final matches?) _visibleMatches(s.client!, matches, identity),
      ]);
      for (final matches in visible) {
        if (matches == null) continue;
        checked++;
        // First match in the deterministic server order wins, so the same
        // watchlist resolves to the same server on every device.
        match ??= matches.firstOrNull;
      }
    }

    // Everything that was not reached is a hole in the coverage, whether it
    // was offline before the fan-out or errored during it.
    final complete = checked == eligible.length;
    await _writeCache(endpoint, match: match, complete: complete, eligible: eligible);
    return (match: match, coverageComplete: complete);
  }

  /// [matches] this profile may see, or null when that could not be told.
  Future<List<MediaItem>?> _visibleMatches(
    MediaServerClient client,
    List<MediaItem> matches,
    MediaIdentity identity,
  ) async {
    final visibility = this.visibility;
    if (visibility == null || matches.isEmpty) return matches;
    try {
      final visible = await visibility.visible(
        client,
        matches,
        (client, library) => client.findAllByIdentityInLibrary(library, identity),
      );
      return visible.items.isEmpty && !visible.complete ? null : visible.items;
    } catch (e) {
      appLogger.d('Watchlist matches on ${client.serverId} could not be placed', error: e);
      return null;
    }
  }

  /// The identity to look up for [entry]: guid first, then external ids, with
  /// title and year as the last resort.
  static MediaIdentity identityOf(WatchlistEntry entry) => MediaIdentity(
    guid: entry.guid,
    externalIds: entry.externalIds,
    title: entry.item.title,
    year: entry.item.year,
    kind: entry.kind,
  );

  /// A server can be asked when its backend knows catalogue identity at all.
  ///
  /// A local folder and a Pleya Share have no guid, no external ids and no
  /// search that could answer the question, so they never count. Reading the
  /// backend off the record rather than off the client matters: an offline
  /// server has no client, and it still has to count in the denominator.
  static bool _isEligible(EligibleServer server) => switch (server.backend) {
    // A Pleya Server answers since its items carry a TMDB number
    // (`external_ids`). When it cannot prove a title, say because the entry has
    // no TMDB number or the server predates the field, `findAllByIdentity` throws
    // and the server lands in coverage as not checked instead of "not here".
    MediaBackend.plex || MediaBackend.jellyfin || MediaBackend.pleyaServer => true,
    // A local folder and a Pleya Share have no guid, no external ids and no
    // search that could answer the question.
    MediaBackend.local => false,
  };

  /// An answer holds for the libraries that were hidden when it was given.
  String _endpointFor(String key, Set<String> hiddenKeys) => hiddenKeys.isEmpty
      ? 'match/$profileId/$key'
      : 'match/$profileId/${sha1.convert(utf8.encode((hiddenKeys.toList()..sort()).join('\n')))}/$key';

  /// A warm answer is validated, never trusted blindly.
  ///
  /// A cached match names a server. If that server has since left the profile
  /// or is offline, the answer is worthless and the resolve runs again. A
  /// cached miss names every server it asked, and one the profile has gained
  /// since makes it worthless too. Nothing has to clear the cache when the
  /// servers change, and a server that drops out and returns costs no lookup.
  Future<WatchlistMatchResult?> _readCache(String endpoint, List<EligibleServer> eligible) async {
    final Map<String, dynamic>? row;
    try {
      row = await cache.get(cacheServerId, endpoint);
    } catch (e) {
      appLogger.d('Watchlist availability cache read failed', error: e);
      return null;
    }
    if (row == null) return null;

    final checkedAtMs = row['checkedAtMs'];
    if (checkedAtMs is! int) return null;
    final age = _now.difference(DateTime.fromMillisecondsSinceEpoch(checkedAtMs));

    final serverId = row['serverId'];
    if (serverId is String && serverId.isNotEmpty) {
      if (age > positiveTtl) return null;
      final server = eligible.where((s) => s.serverId == serverId).firstOrNull;
      if (server == null || !server.online || server.client == null) return null;
      final itemJson = row['item'];
      if (itemJson is! Map<String, dynamic>) return null;
      try {
        return (match: MediaItem.fromJson(itemJson), coverageComplete: true);
      } catch (e) {
        appLogger.d('Watchlist availability cache row unreadable', error: e);
        return null;
      }
    }

    // Only a complete negative was written, so reaching here means the miss
    // was worth keeping. It still expires quickly: the missing title may have
    // been added to a library five minutes ago.
    if (age > negativeTtl) return null;
    // A row from before misses named their servers falls out here as well.
    final asked = row['checkedServerIds'];
    if (asked is! List || !eligible.every((s) => asked.contains(s.serverId.toString()))) return null;
    return (match: null, coverageComplete: true);
  }

  Future<void> _writeCache(
    String endpoint, {
    required MediaItem? match,
    required bool complete,
    required List<EligibleServer> eligible,
  }) async {
    // An incomplete negative says nothing durable: the server that did not
    // answer may be exactly the one holding the title. Writing it would turn a
    // temporary outage into six hours of wrong answers.
    if (match == null && !complete) return;

    try {
      await cache.put(cacheServerId, endpoint, {
        'checkedAtMs': _now.millisecondsSinceEpoch,
        if (match?.serverId != null) ...{'serverId': match!.serverId, 'item': match.toJson()},
        if (match == null) 'checkedServerIds': [for (final s in eligible) s.serverId.toString()],
      });
    } catch (e) {
      appLogger.d('Watchlist availability cache write failed', error: e);
    }
  }
}
