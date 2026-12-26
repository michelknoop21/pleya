/// All-source resolution for one identity (hoofdstuk 12.8 of
/// docs/tvos-unified-experience.md). The sources seen while paging a group
/// are not necessarily every source it has — on activation,
/// [SourceAllResolver.resolveAllSourcesForGroup] asks every relevant,
/// reachable server directly via [MediaServerClient.findAllByIdentity], the
/// hoofdstuk 4.3 "one identity pipeline" entry point for per-server lookup.
///
/// [fanOutFindAllByIdentity] is the shared low-level dispatch: bounded
/// batches, per-server error containment, and a caller-chosen stopping rule.
/// [SourceAllResolver] consumes it exhaustively (every eligible server gets
/// asked); `WatchlistAvailabilityResolver` consumes the same primitive but
/// stops at the first match, in deterministic server order — two different
/// consumption patterns over one shared dispatch loop, not two resolvers.
library;

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../exceptions/identity_lookup_exceptions.dart';
import '../../media/ids.dart';
import '../../media/media_backend.dart';
import '../../media/media_identity.dart';
import '../../media/media_item.dart';
import '../../media/media_server_client.dart';
import '../../media/unified/source_coverage_state.dart';
import '../../utils/app_logger.dart';
import '../../utils/global_key_utils.dart';
import '../api_cache.dart';
import '../pleya_server_client.dart';
import '../recommendations/title_places.dart';
import '../../media/unified/carried_external_ids.dart';

/// The minimal per-server shape [fanOutFindAllByIdentity] needs: enough to
/// decide whether a server can be asked at all, nothing about why it can't.
/// Callers that need richer bookkeeping (offline vs auth-error, expected vs
/// checked) keep that on their own richer server record and map into this
/// shape only for the dispatch call.
typedef FanOutServer = ({ServerId serverId, MediaServerClient? client, bool online});

/// One server's answer to one `findAllByIdentity` call: every match it
/// returned, and whether the lookup itself succeeded. `ok: false` covers
/// "offline/no client" and "the call threw" alike — both mean this server
/// was not actually checked.
///
/// [unsupported] marks a server that cannot answer this question at all (an
/// older Pleya Server, an identity it cannot be asked by). It is still not
/// checked, but retrying does not help, so it is reported apart from an outage.
typedef SourceLookupOutcome = ({ServerId serverId, List<MediaItem> matches, bool ok, bool unsupported});

/// Runs `findAllByIdentity(identity)` against [servers] in
/// [maxConcurrent]-sized batches, in list order — deterministic, so two
/// callers asking the same servers in the same order always try them in the
/// same order. After each batch resolves, [onBatch] sees that batch's
/// results and returns whether to stop (`true`) or continue to the next
/// batch (`false`). Returns once [onBatch] says stop, or once every server
/// has been asked.
///
/// With [hiddenLibraryKeys] only the matches outside those libraries come back.
/// [visibleTitles] finds out where a match is on a server that does not say; one
/// that could not be told is no answer.
Future<void> fanOutFindAllByIdentity({
  required List<FanOutServer> servers,
  required MediaIdentity identity,
  required int maxConcurrent,
  required bool Function(List<SourceLookupOutcome> batch) onBatch,
  Set<String> hiddenLibraryKeys = const {},
  VisibleTitlesFor? visibleTitles,
}) async {
  for (var i = 0; i < servers.length; i += maxConcurrent) {
    final batch = servers.skip(i).take(maxConcurrent).toList();
    final modes = {
      for (final server in batch)
        if (server.client is PleyaServerClient)
          server.serverId: (server.client as PleyaServerClient).externalIdentitySource,
    };
    final results = await Future.wait(
      batch.map((server) async {
        final client = server.client;
        if (!server.online || client == null) {
          return (serverId: server.serverId, matches: const <MediaItem>[], ok: false, unsupported: false);
        }
        try {
          final matches = await client.findAllByIdentity(identity);
          if (client.backend == MediaBackend.pleyaServer && client is! PleyaServerClient) {
            final proven = [
              for (final item in matches)
                if (externalIdsCarriedBy(item) case final ids?)
                  ...identity.pickAllMatches([(item: item, ids: ids)], allowTitleFallback: false),
            ];
            return (serverId: server.serverId, matches: proven, ok: proven.isNotEmpty, unsupported: false);
          }
          return (serverId: server.serverId, matches: matches, ok: true, unsupported: false);
        } on IdentityLookupUnsupported catch (e) {
          appLogger.d('findAllByIdentity unsupported on ${server.serverId}', error: e);
          return (serverId: server.serverId, matches: const <MediaItem>[], ok: false, unsupported: true);
        } catch (e, st) {
          appLogger.d('findAllByIdentity failed on ${server.serverId}', error: e, stackTrace: st);
          return (serverId: server.serverId, matches: const <MediaItem>[], ok: false, unsupported: false);
        }
      }),
    );
    final qualified = <SourceLookupOutcome>[
      for (final result in results)
        if (batch.firstWhere((s) => s.serverId == result.serverId).client case final PleyaServerClient client)
          if (client.externalIdentitySource != modes[result.serverId] ||
              result.matches.any((item) => !client.isStoredAppliedIdentityCurrent(item)) &&
                  !client.usesLegacyExternalIdentity)
            (serverId: result.serverId, matches: const <MediaItem>[], ok: false, unsupported: false)
          else
            result
        else
          result,
    ];
    final visible = hiddenLibraryKeys.isEmpty
        ? qualified
        : await Future.wait([
            for (final result in qualified)
              _visibleOutcome(
                result,
                batch.firstWhere((s) => s.serverId == result.serverId).client,
                identity,
                hiddenLibraryKeys,
                visibleTitles,
              ),
          ]);
    if (onBatch(visible)) return;
  }
}

Future<SourceLookupOutcome> _visibleOutcome(
  SourceLookupOutcome result,
  MediaServerClient? client,
  MediaIdentity identity,
  Set<String> hiddenLibraryKeys,
  VisibleTitlesFor? visibleTitles,
) async {
  if (!result.ok || result.matches.isEmpty) return result;
  SourceLookupOutcome outcome(List<MediaItem> matches, {bool ok = true}) =>
      (serverId: result.serverId, matches: matches, ok: ok, unsupported: false);
  if (visibleTitles == null || client == null) {
    return outcome(visibleMatchesFromServer(result.matches, result.serverId, hiddenLibraryKeys));
  }
  try {
    final seen = await visibleTitles(
      client,
      result.matches,
      hiddenLibraryKeys,
      (client, library) => client.findAllByIdentityInLibrary(library, identity),
    );
    return outcome(seen.items, ok: seen.items.isNotEmpty || seen.complete);
  } catch (e, st) {
    appLogger.d('Matches on ${result.serverId} could not be placed', error: e, stackTrace: st);
    return outcome(const [], ok: false);
  }
}

/// Drops the matches [serverId] returned that live in a library the active
/// profile has hidden (hoofdstuk 22/31.13: a hidden library may not leak into
/// any surface).
///
/// The server is the one that **answered**, not the one stamped on the item,
/// and that difference is the whole point. `DataAggregationService`'s
/// `filterHiddenLibraryItems` reads `item.serverId`; an item that came without
/// one would pass such a filter unseen.
/// A client only ever answers with its own items, so the answering id is the
/// authoritative one and no branch can dodge the check.
///
/// Fail-open stays exactly where hoofdstuk 22 put it: an item with no
/// `libraryId` is in no library, so no hidden key can name it. That is the
/// only case that survives — a missing server id no longer is one.
List<MediaItem> visibleMatchesFromServer(List<MediaItem> matches, ServerId serverId, Set<String> hiddenLibraryKeys) {
  if (hiddenLibraryKeys.isEmpty) return matches;
  return matches.where((item) {
    final libraryId = item.libraryId;
    if (libraryId == null) return true;
    return !hiddenLibraryKeys.contains(buildGlobalKey(serverId, libraryId));
  }).toList();
}

/// Which backends can answer a catalogue-identity lookup at all.
///
/// Same rule `WatchlistAvailabilityResolver` already established (hoofdstuk
/// 1.2): a local folder and a Pleya Share have no guid and no external ids,
/// so counting one of them as "expected" would make coverage never complete
/// for a group that includes one of their sources.
///
/// Pleya Server answers since its items carry a TMDB number (`external_ids`).
/// A server that cannot prove a title, say one that predates the field, throws
/// from `findAllByIdentity` instead of answering empty, so it lands in
/// coverage as unchecked and never as a silent "not here".
bool isIdentityEligibleBackend(MediaBackend backend) => switch (backend) {
  MediaBackend.plex || MediaBackend.jellyfin || MediaBackend.pleyaServer => true,
  MediaBackend.local => false,
};

/// One server [SourceAllResolver] is allowed to ask, plus enough state to
/// explain a coverage gap. [hasAuthError] is separate from [online]: an
/// auth-rejected server is not online, but hoofdstuk 27's "auth/offline
/// onderscheid" wants the coverage UI to say which.
typedef EligibleSourceServer = ({
  ServerId serverId,
  MediaBackend backend,
  MediaServerClient? client,
  bool online,
  bool hasAuthError,
});

/// Builds the [EligibleSourceServer] list a [SourceAllResolver] resolves over,
/// from the active profile's topology rather than from the clients that
/// happen to be instantiated (A19).
///
/// The denominator question is "which servers should have answered", and
/// `MultiServerManager.serverIds` cannot answer it: it is sourced from the
/// live client map, so a server the profile expects but never managed to
/// build a client for — never reached, rejected at connect, still racing its
/// connections — is simply absent. Absent from the list means absent from
/// [SourceCoverageState.expectedServerIds], which means coverage reports
/// *complete* while one of the profile's servers was never asked anything.
/// That is the one lie the type exists to prevent.
///
/// So [expectedServerIds] is the authority — `MultiServerProvider`'s own
/// profile-scoped expectation, the same set `authErrorServerIds` already
/// filters on, written by `ActiveProfileBinder`. A server in it with no
/// client is reported with `client: null, online: false`, and lands in
/// coverage as unchecked instead of vanishing.
///
/// [visibleServerIds] is unioned in rather than intersected: it is already
/// visibility-filtered, so it can only *add* a live server the expectation
/// has not caught up with (a connection added inline, mid-bind), never
/// re-admit one the profile hides. Server visibility itself closes upstream
/// — a server hidden from the active profile appears in neither set — which
/// is hoofdstuk 1.1 point 2's rule, applied where it already lives instead of
/// re-derived here.
///
/// A server with no client has no known backend either. It is reported as
/// [MediaBackend.plex] so it stays identity-eligible and therefore counted:
/// "we do not know, and it never answered" has to read as a gap, not as an
/// exemption. One in [localSourceIds] is known to be a local folder or a share,
/// which no title can be looked up on, so it does not count.
List<EligibleSourceServer> eligibleSourceServers({
  required Iterable<String> expectedServerIds,
  required Iterable<String> visibleServerIds,
  required MediaServerClient? Function(ServerId serverId) clientFor,
  required bool Function(ServerId serverId) isOnline,
  required Set<String> authErrorServerIds,
  Set<String> localSourceIds = const {},
}) {
  final ids = <String>{...expectedServerIds, ...visibleServerIds};
  return [
    for (final id in ids)
      (
        serverId: ServerId(id),
        backend:
            clientFor(ServerId(id))?.backend ?? (localSourceIds.contains(id) ? MediaBackend.local : MediaBackend.plex),
        client: clientFor(ServerId(id)),
        online: isOnline(ServerId(id)),
        hasAuthError: authErrorServerIds.contains(id),
      ),
  ];
}

String _identitySource(EligibleSourceServer server) {
  final client = server.client;
  if (client is PleyaServerClient) return 'pleya:${client.externalIdentitySource}';
  if (client == null) return 'unknown';
  return client.backend == MediaBackend.pleyaServer ? 'pleya:unknown' : 'backend:${client.backend.name}';
}

/// Result of [SourceAllResolver.resolveAllSourcesForGroup]: every concrete
/// item found across every eligible server, plus how much of the expected
/// server set was actually reached.
typedef GroupSourceResolution = ({List<MediaItem> items, SourceCoverageState coverage});

/// Asks every relevant, reachable server for every unambiguous match of one
/// identity (hoofdstuk 12.8).
///
/// **Coverage is derived from expectation, not from what happened to be
/// online** — the same rule `WatchlistAvailabilityResolver` already proved
/// out (hoofdstuk 1.2 calls its coverage semantics already finished, meant to
/// be reused rather than reinvented): the denominator is every eligible
/// server of the active profile, online or not, and the numerator is those
/// that actually answered.
///
/// Positive and negative results are cached. A negative is only cached when
/// coverage was complete — an incomplete miss might just be the one server
/// that did not answer, and caching that as "not available" would be wrong
/// for up to [negativeTtl].
class SourceAllResolver {
  SourceAllResolver({
    required this.profileId,
    required this.serversFor,
    required this.cache,
    this.hiddenLibraryKeysFor,
    this.visibleTitles,
    this.maxConcurrent = 4,
    this.now,
  });

  /// The profile these answers belong to. Part of every cache key: a result
  /// is only meaningful for the servers one profile can reach.
  final String profileId;

  /// Every server of the active profile eligible to answer, in a
  /// deterministic order. Already **server**-visibility-filtered by the
  /// caller — a server hidden from the active profile must never appear here
  /// (hoofdstuk 1.1 point 2: visibility closes before the unified fan-out).
  /// Library visibility is a separate matter and closes here, via
  /// [hiddenLibraryKeysFor].
  final List<EligibleSourceServer> Function() serversFor;

  /// Every library the active profile has hidden, as `serverId:libraryId`
  /// global keys. Read per resolve like [serversFor], not captured once — a
  /// resolver is built once per profile and outlives any number of visibility
  /// changes.
  ///
  /// Server visibility is closed by the caller before [serversFor] ever
  /// returns a server; **library** visibility cannot be, because a hidden
  /// library sits inside a visible server that must still be asked for its
  /// other libraries. So it closes here instead, and the two halves of
  /// hoofdstuk 1.1 point 2 meet: no hidden server is asked, and nothing a
  /// visible server returns out of a hidden library survives.
  ///
  /// Omitting it keeps the pre-fase-9 behaviour of no library filtering, which
  /// is correct only for a caller that genuinely has no visibility context.
  final Set<String> Function()? hiddenLibraryKeysFor;

  /// Finds out which library a match is in where the server does not say.
  final VisibleTitlesFor? visibleTitles;

  final ApiCache cache;

  /// Ceiling on parallel lookups, matching `WatchlistAvailabilityResolver`'s
  /// default.
  final int maxConcurrent;

  /// Injectable clock, so TTL tests do not have to sleep.
  final DateTime Function()? now;

  static const Duration positiveTtl = Duration(days: 7);
  static const Duration negativeTtl = Duration(hours: 6);

  static final ServerId cacheServerId = ServerId('source-all-resolver');

  DateTime get _now => (now ?? DateTime.now)();

  /// Resolve every source for [identity].
  ///
  /// [isCancelled] is polled between batches. Hoofdstuk 14.5 opens the source
  /// picker on the sources already known and enriches coverage behind it, and
  /// requires that "kiezen annuleert resterende niet-essentiële lookups" — so
  /// a user who picks a server while three others are still being asked stops
  /// paying for the rest. Omitting it keeps the exhaustive behaviour every
  /// existing caller has: every eligible server gets asked.
  ///
  /// A cancelled resolution reports the coverage it actually achieved, with
  /// the servers it never reached marked [UncheckedSourceReason.lookupFailed]
  /// — they were not checked, and saying coverage is complete because we
  /// stopped asking would be the one lie [SourceCoverageState] exists to
  /// prevent. Nothing partial is cached, for the same reason.
  Future<GroupSourceResolution> resolveAllSourcesForGroup(
    MediaIdentity identity, {
    bool Function()? isCancelled,
  }) async {
    if (!identity.isSearchable) {
      return (items: const <MediaItem>[], coverage: SourceCoverageState.none);
    }

    final servers = serversFor();
    final eligible = servers.where((s) => isIdentityEligibleBackend(s.backend)).toList();
    final expectedIds = {for (final s in eligible) s.serverId.toString()};

    // Read once and thread it through the whole resolve. Reading it again at
    // write time would let a hide that lands mid-flight store filtered items
    // under the fingerprint of the set that was *not* used to filter them.
    final hiddenLibraryKeys = hiddenLibraryKeysFor?.call() ?? const <String>{};
    final visibility = _visibilityFingerprint(hiddenLibraryKeys);

    final identitySources = {for (final server in eligible) server.serverId.value: _identitySource(server)};
    bool current() {
      final fresh = serversFor().where((s) => isIdentityEligibleBackend(s.backend)).toList();
      if (fresh.length != eligible.length ||
          _visibilityFingerprint(hiddenLibraryKeysFor?.call() ?? const {}) != visibility)
        return false;
      for (final old in eligible) {
        final match = fresh.where((s) => s.serverId == old.serverId).firstOrNull;
        if (match == null ||
            ((old.client is PleyaServerClient ||
                    match.client is PleyaServerClient ||
                    old.backend == MediaBackend.pleyaServer) &&
                !identical(match.client, old.client)) ||
            match.online != old.online ||
            match.hasAuthError != old.hasAuthError ||
            _identitySource(match) != identitySources[old.serverId.value])
          return false;
      }
      return true;
    }

    GroupSourceResolution unavailable() {
      final ids = {for (final s in serversFor().where((s) => isIdentityEligibleBackend(s.backend))) s.serverId.value};
      return (
        items: const <MediaItem>[],
        coverage: SourceCoverageState(
          expectedServerIds: ids,
          checkedServerIds: const {},
          uncheckedReasons: {for (final id in ids) id: UncheckedSourceReason.lookupFailed},
        ),
      );
    }

    final cacheKey = _identityCacheKey(identity);
    final cached = await _readCache(cacheKey, visibility, eligible, expectedIds, identity);
    if (!current()) return unavailable();
    if (cached != null &&
        _appliedItemsCurrent(cached.items, eligible, identity) &&
        _presentationsCurrent(cached.items, eligible))
      return cached;

    final items = <MediaItem>[];
    final checked = <String>{};
    final uncheckedReasons = <String, UncheckedSourceReason>{
      for (final s in eligible.where((s) => !s.online))
        s.serverId.toString(): s.hasAuthError ? UncheckedSourceReason.authError : UncheckedSourceReason.offline,
    };

    final reachable = eligible.where((s) => s.online && s.client != null).toList();
    var cancelled = false;
    await fanOutFindAllByIdentity(
      servers: [for (final s in reachable) (serverId: s.serverId, client: s.client, online: s.online)],
      identity: identity,
      maxConcurrent: maxConcurrent,
      hiddenLibraryKeys: hiddenLibraryKeys,
      visibleTitles: visibleTitles,
      onBatch: (batch) {
        for (final result in batch) {
          final id = result.serverId.toString();
          if (result.ok) {
            final visible = result.matches;
            if (identitySources[id] == 'pleya:applied' && visible.isEmpty) {
              uncheckedReasons[id] = UncheckedSourceReason.lookupFailed;
              continue;
            }
            checked.add(id);
            // Before the result is kept, and therefore before it can be
            // cached: a filter behind the cache would be undone by the next
            // warm hit for up to [positiveTtl].
            items.addAll(visible);
          } else {
            uncheckedReasons[id] = result.unsupported
                ? UncheckedSourceReason.cannotBeAsked
                : UncheckedSourceReason.lookupFailed;
          }
        }
        // Without a caller-supplied rule this never stops early: every
        // eligible server gets asked, exactly as before.
        cancelled = isCancelled?.call() ?? false;
        return cancelled;
      },
    );

    for (final server in reachable) {
      final id = server.serverId.toString();
      if (!checked.contains(id) && !uncheckedReasons.containsKey(id)) {
        uncheckedReasons[id] = UncheckedSourceReason.lookupFailed;
      }
    }

    if (!current() || (!_appliedItemsCurrent(items, eligible, identity) || !_presentationsCurrent(items, eligible)))
      return unavailable();
    final coverage = SourceCoverageState(
      expectedServerIds: expectedIds,
      checkedServerIds: checked,
      uncheckedReasons: uncheckedReasons,
    );

    // A cancelled run asked fewer servers than it was going to; caching that
    // would freeze a deliberately partial answer for the full positive TTL.
    if (!cancelled)
      await _writeCache(
        cacheKey,
        visibility,
        items: items,
        coverage: coverage,
        identitySources: identitySources,
        isCurrent: () =>
            !(isCancelled?.call() ?? false) &&
            current() &&
            _appliedItemsCurrent(items, eligible, identity) &&
            _presentationsCurrent(items, eligible),
      );
    if (!current() || (!_appliedItemsCurrent(items, eligible, identity) || !_presentationsCurrent(items, eligible)))
      return unavailable();
    return (items: items, coverage: coverage);
  }

  /// Cache rows are addressed by profile **and** by which libraries that
  /// profile has hidden. Both are context the answer depends on: a resolve run
  /// with a library hidden holds fewer sources than the same resolve run
  /// without it, so serving one where the other was asked for is exactly the
  /// leak this key exists to prevent — in both directions. Hiding a library
  /// therefore makes the old row unreachable rather than stale, and unhiding
  /// it lands back on the row the earlier visible resolve already wrote.
  ///
  /// Rows under a fingerprint nobody asks for any more age out on the normal
  /// TTLs. A change of servers needs no clearing either: [_readCache] holds
  /// every row against the servers of this moment.
  String _endpointFor(String key, String visibility) => 'match/$profileId/$visibility/$key';

  Future<GroupSourceResolution?> _readCache(
    String key,
    String visibility,
    List<EligibleSourceServer> eligible,
    Set<String> expectedIds,
    MediaIdentity identity,
  ) async {
    final Map<String, dynamic>? row;
    try {
      row = await cache.get(cacheServerId, _endpointFor(key, visibility));
    } catch (e) {
      appLogger.d('Source-all-resolver cache read failed', error: e);
      return null;
    }
    if (row == null) return null;

    final checkedAtMs = row['checkedAtMs'];
    if (checkedAtMs is! int) return null;
    final age = _now.difference(DateTime.fromMillisecondsSinceEpoch(checkedAtMs));

    final rawItems = row['items'];
    final checkedIds = (row['checkedServerIds'] as List?)?.cast<String>().toSet() ?? const <String>{};
    final sources = row['identitySources'];
    for (final id in checkedIds.intersection(expectedIds)) {
      final server = eligible.where((s) => s.serverId.value == id).firstOrNull;
      if (server == null) return null;
      final recorded = sources is Map ? sources[id] : null;
      final live = _identitySource(server);
      if (live == 'unknown') {
        // The default Plex eligibility label is not backend proof when no client exists.
        if (recorded is! String || !recorded.startsWith('backend:')) return null;
      } else if (live == 'pleya:unknown' ||
          (recorded != null && recorded != live) ||
          (recorded == null && live == 'pleya:applied')) {
        return null;
      }
    }

    if (rawItems is List && rawItems.isNotEmpty) {
      if (age > positiveTtl) return null;
      // Every source named by a warm hit must still be reachable under the
      // *current* eligibility, or the answer no longer means anything: a
      // server that left the profile or went offline cannot serve what it
      // was cached as having.
      final currentlyReachable = {
        for (final s in eligible)
          if (s.online && s.client != null) s.serverId.toString(),
      };
      if (!checkedIds.every(currentlyReachable.contains)) return null;

      // Nor may it leave out a server that can be asked by now: one that was
      // down back then, or that the profile has gained since.
      final rawReasons = row['uncheckedReasons'];
      UncheckedSourceReason reasonFor(String id) =>
          _reasonFromName(rawReasons is Map ? rawReasons[id] as String? : null);
      for (final id in currentlyReachable.difference(checkedIds)) {
        switch (reasonFor(id)) {
          case UncheckedSourceReason.offline || UncheckedSourceReason.authError:
            return null;
          case UncheckedSourceReason.lookupFailed:
            // An applied catalogue without the title reads as failed too, and
            // asking that on every open would leave nothing of the cache.
            final server = eligible.firstWhere((s) => s.serverId.value == id);
            if (_identitySource(server) != 'pleya:applied' || age > negativeTtl) return null;
          case UncheckedSourceReason.cannotBeAsked:
            break;
        }
      }

      final List<MediaItem> items;
      try {
        items = [for (final raw in rawItems) MediaItem.fromJson(raw as Map<String, dynamic>)];
      } catch (e) {
        appLogger.d('Source-all-resolver cache row unreadable', error: e);
        return null;
      }
      if ((!_appliedItemsCurrent(items, eligible, identity) || !_presentationsCurrent(items, eligible))) return null;
      final uncheckedReasons = <String, UncheckedSourceReason>{
        for (final id in expectedIds.difference(checkedIds)) id: reasonFor(id),
      };
      return (
        items: items,
        coverage: SourceCoverageState(
          expectedServerIds: expectedIds,
          checkedServerIds: checkedIds,
          uncheckedReasons: uncheckedReasons,
        ),
      );
    }

    // Applied rows have no catalog-wide coverage proof, including old
    // unreleased negatives produced after all proven copies were hidden.
    if (expectedIds.any((id) => sources is Map && sources[id] == 'pleya:applied')) return null;

    // Only a complete negative was ever written, so reaching here means the
    // miss was worth keeping.
    if (age > negativeTtl) return null;
    // ...but only over the servers it actually asked. A server the profile
    // gained since — a re-add under a new id (A18), or any plain addition —
    // was never in that run, and replaying the miss as complete would assert
    // it holds nothing without ever having asked it. That is the one lie
    // [SourceCoverageState] exists to prevent, so a widened expectation
    // discards the row and re-resolves. A row written before negatives
    // carried their server set has no ids at all and falls out here too.
    if (!expectedIds.every(checkedIds.contains)) return null;
    return (items: const <MediaItem>[], coverage: SourceCoverageState.complete(expectedIds));
  }

  // Presentation freshness is independent of applied identity. A changed pin
  // or manual field does not alter which title this server has proven.
  bool _presentationsCurrent(List<MediaItem> items, List<EligibleSourceServer> eligible) {
    for (final item in items.where((item) => item.backend == MediaBackend.pleyaServer)) {
      final client = eligible.where((s) => s.serverId.value == item.serverId).firstOrNull?.client;
      if (client is PleyaServerClient && !client.isStoredPresentationCurrent(item)) return false;
    }
    return true;
  }

  bool _appliedItemsCurrent(List<MediaItem> items, List<EligibleSourceServer> eligible, MediaIdentity identity) {
    for (final item in items.where((item) => item.backend == MediaBackend.pleyaServer)) {
      final server = eligible.where((s) => s.serverId.value == item.serverId).firstOrNull;
      if (server == null) return false;
      final client = server.client;
      if (client is PleyaServerClient && client.usesLegacyExternalIdentity) continue;
      final ids = externalIdsCarriedBy(item);
      if (ids == null || identity.pickAllMatches([(item: item, ids: ids)], allowTitleFallback: false).isEmpty)
        return false;
      if (client is PleyaServerClient && !client.isStoredAppliedIdentityCurrent(item)) return false;
    }
    return true;
  }

  Future<void> _writeCache(
    String key,
    String visibility, {
    required List<MediaItem> items,
    required SourceCoverageState coverage,
    required Map<String, String> identitySources,
    required bool Function() isCurrent,
  }) async {
    // An incomplete negative says nothing durable: the server that did not
    // answer may be exactly the one holding the title.
    if (items.isEmpty && !coverage.isComplete) return;

    try {
      await cache.putIfCurrent(cacheServerId, _endpointFor(key, visibility), {
        'checkedAtMs': _now.millisecondsSinceEpoch,
        'identitySources': {for (final id in coverage.checkedServerIds) id: identitySources[id]},
        // Written for a negative too: the read side needs to know which
        // servers the miss actually covers, so a later-added server cannot
        // inherit an answer nobody asked it for.
        'checkedServerIds': coverage.checkedServerIds.toList(),
        if (items.isNotEmpty) ...{
          'items': [for (final item in items) item.toJson()],
          'uncheckedReasons': {for (final e in coverage.uncheckedReasons.entries) e.key: e.value.name},
        },
      }, isCurrent);
    } catch (e) {
      appLogger.d('Source-all-resolver cache write failed', error: e);
    }
  }
}

/// Deterministic, order-free digest of the hidden-library set, short enough to
/// sit in a cache key.
///
/// A digest rather than the set itself: `hiddenLibraryKeys` is unordered and
/// unbounded, so joining it raw would give two orderings of the same set two
/// different rows, and a profile that hides forty libraries a key longer than
/// the identity it is keying. Sorting first makes the digest depend on the set
/// and not on iteration order; `sha1` matches the key-derivation the codebase
/// already uses for artwork storage keys.
String _visibilityFingerprint(Set<String> hiddenLibraryKeys) {
  if (hiddenLibraryKeys.isEmpty) return 'v0';
  final sorted = hiddenLibraryKeys.toList()..sort();
  // The separator is a character no `serverId:libraryId` key can contain, so
  // {"a:b", "c"} and {"a", "b:c"} cannot digest to the same string.
  // `w`: rows from before every match was placed do not count.
  return 'w${sha1.convert(utf8.encode(sorted.join('\u0000')))}'.substring(0, 17);
}

UncheckedSourceReason _reasonFromName(String? name) =>
    UncheckedSourceReason.values.firstWhere((r) => r.name == name, orElse: () => UncheckedSourceReason.offline);

/// Deterministic cache key for a [MediaIdentity]: guid first, then external
/// ids, then title/year/kind as the last resort — same priority order as
/// [MediaIdentity.pickAllMatches], so two callers asking "the same identity" always land on the same cache row.
String _identityCacheKey(MediaIdentity identity) {
  final guid = identity.guid;
  if (guid != null && guid.isNotEmpty) return 'guid:$guid';
  final ids = identity.externalIds;
  if (ids.imdb != null && ids.imdb!.isNotEmpty) return 'imdb:${ids.imdb}';
  if (ids.tmdb != null) return 'tmdb:${ids.tmdb}';
  if (ids.tvdb != null) return 'tvdb:${ids.tvdb}';
  final title = identity.title?.trim().toLowerCase() ?? '';
  return 'title:$title:${identity.year ?? ''}:${identity.kind.name}';
}
