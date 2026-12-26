import 'dart:async';
import '../media/ids.dart';

import '../media/media_hub.dart';
import '../media/media_item.dart';
import '../media/media_kind.dart';
import '../media/media_library.dart';
import '../media/media_server_client.dart';
import '../media/unified/identity_evidence.dart';
import '../media/unified/unified_media_group.dart';
import '../media/unified/unified_media_source.dart';
import '../services/unified_catalog/continue_watching_card_ids.dart';
import '../services/unified_catalog/grouping_service.dart';
import '../services/unified_catalog/identity_lookup_cache.dart';
import '../services/unified_catalog/identity_resolver.dart';
import '../services/unified_catalog/unified_catalog_query.dart' show lastContentMergeKey;
import '../utils/stored_identity_trust.dart';
import '../utils/app_logger.dart';
import '../utils/continue_watching_order.dart';
import '../utils/media_server_timeouts.dart';
import '../utils/global_key_utils.dart';
import '../utils/search_relevance.dart';
import 'multi_server_manager.dart';
import 'recommendations/library_visibility.dart';
import 'recommendations/title_places.dart';

typedef OnDeckAggregationResult = ({List<MediaItem> items, Set<String> succeededServerIds});
typedef HubAggregationResult = ({List<MediaHub> hubs, Set<String> succeededServerIds});

/// [complete] is false when titles were left out because it is not known whether
/// they are in a library the profile sees.
typedef SearchAggregationResult = ({
  List<MediaItem> items,
  List<MediaItem> people,
  Set<String> succeededServerIds,
  bool complete,
});

/// Drops items that live in a library the active profile has hidden.
///
/// Hoofdstuk 22/31.13 of docs/tvos-unified-experience.md: a hidden library may
/// not leak into any surface, and the filter belongs **before** grouping,
/// ranking or capping — not after. Filtering afterwards would let hidden items
/// consume the result budget, and on the unified path it would have to prune
/// [UnifiedMediaGroup.sources], which asserts it is never a subset.
///
/// Fail-open on an unknown library is deliberate and matches every caller: an
/// item the backend returns without a `libraryId` (a Plex Discover hit from
/// `includeExternalMedia`, say) is not in any library, so no hidden key can
/// name it.
List<MediaItem> filterHiddenLibraryItems(List<MediaItem> items, Set<String>? hiddenLibraryKeys) {
  if (hiddenLibraryKeys == null || hiddenLibraryKeys.isEmpty) return items;
  return items.where((item) {
    if (item.libraryId == null || item.serverId == null) return true;
    final globalKey = buildGlobalKey(ServerId(item.serverId!), item.libraryId!);
    return !hiddenLibraryKeys.contains(globalKey);
  }).toList();
}

/// Cross-server aggregation: fans calls out to every online client and
/// merges the results. Single-server operations now go through the
/// [MediaServerClient] interface directly (resolved via
/// [ProviderExtensions.tryGetMediaClientForServer] etc.), so this service
/// only owns the genuinely multi-server flows: home/discover hubs, on-deck,
/// search, and the global library list.
class DataAggregationService {
  final MultiServerManager _serverManager;

  DataAggregationService(this._serverManager, {DateTime Function()? now}) : _now = now ?? DateTime.now;

  /// The clock the release window is measured against. A seam for tests;
  /// production is `DateTime.now`.
  final DateTime Function() _now;

  /// Handed to the Home projection, so a card stays the same card there when
  /// this service answers with another server's copy of it.
  final continueWatchingCardIds = ContinueWatchingCardIds();

  /// How old a release may be and still count as "recent uitgebracht" for
  /// the Home hero and the row of the same name (DEC-097, 5 September 2026:
  /// 90 days). One constant, one owner; `FeaturedSelector` deliberately does
  /// not repeat it.
  static const Duration heroReleaseWindow = Duration(days: 90);

  /// Online clients, optionally restricted to [serverIds] — delta refreshes
  /// fan out to newly-online servers only. Always visibility-filtered: a
  /// server the active profile has hidden never contributes here, regardless
  /// of [serverIds]. [MultiServerManager.onlineClients] itself is NOT
  /// visibility-filtered (profile visibility lives on the manager but isn't
  /// applied there), so every aggregation entry point must go through this
  /// method rather than reading `onlineClients` directly.
  Map<String, MediaServerClient> _clientsFor(Set<String>? serverIds) {
    final clients = _serverManager.onlineClients;
    return {
      for (final entry in clients.entries)
        if (_serverManager.isServerVisible(ServerId(entry.key)) && (serverIds == null || serverIds.contains(entry.key)))
          entry.key: entry.value,
    };
  }

  /// Fetch libraries from all online clients regardless of backend, returning
  /// the merged neutral [MediaLibrary]s alongside the ids of the servers whose
  /// fetch actually succeeded. [serverIds] restricts the fan-out to those
  /// servers.
  ///
  /// A per-server `fetchLibraries()` failure is swallowed (that server simply
  /// contributes no libraries) so one unreachable server doesn't sink the whole
  /// list. [succeededServerIds] lets callers tell a *failed* fetch apart from a
  /// server that genuinely has no libraries — both contribute nothing, so
  /// conflating them would let a transient failure be cached as "loaded" and
  /// never retried. [failures] holds the error per server that was asked and
  /// did not answer; a server that was not online is in neither.
  Future<({List<MediaLibrary> libraries, Set<String> succeededServerIds, Map<String, Object> failures})>
  getMediaLibrariesFromAllServers({Set<String>? serverIds}) async {
    final clients = _clientsFor(serverIds);
    if (clients.isEmpty) {
      appLogger.w('No online servers available for fetching libraries (neutral)');
      return (
        libraries: const <MediaLibrary>[],
        succeededServerIds: const <String>{},
        failures: const <String, Object>{},
      );
    }
    final succeededServerIds = <String>{};
    final failures = <String, Object>{};
    final futures = clients.entries.map((entry) async {
      try {
        final libraries = await entry.value.fetchLibraries();
        succeededServerIds.add(entry.key);
        if (libraries.isNotEmpty) _lastLibraries[entry.value] = libraries;
        return libraries;
      } catch (e, stackTrace) {
        appLogger.e('Failed neutral library fetch from ${entry.key}', error: e, stackTrace: stackTrace);
        failures[entry.key] = e;
        return <MediaLibrary>[];
      }
    });
    final results = await Future.wait(futures);
    return (
      libraries: [for (final list in results) ...list],
      succeededServerIds: succeededServerIds,
      failures: failures,
    );
  }

  /// Fetch "On Deck" (Continue Watching) from all servers and merge by recency.
  /// Items are tagged with server info by the underlying client. Returns
  /// neutral [MediaItem]s plus the ids of servers whose fetch succeeded.
  /// [serverIds] restricts the fan-out to those servers.
  Future<OnDeckAggregationResult> getOnDeckFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    Set<String>? serverIds,
  }) async {
    final clients = _clientsFor(serverIds);
    if (clients.isEmpty) {
      appLogger.w('No online servers available for fetching on deck');
      return (items: const <MediaItem>[], succeededServerIds: const <String>{});
    }

    final futures = clients.entries.map((entry) async {
      final client = entry.value;
      final hides = hiddenKeysOf(entry.key, hiddenLibraryKeys ?? const {}).isNotEmpty;
      // Per server: one that does not list its libraries holds up no other.
      final visible = _visibleTitles([if (client is LibraryScopedClient) client], hiddenLibraryKeys);
      try {
        // The whole list where something may drop out, or that would leave a gap.
        final items = await client.fetchContinueWatching(count: hides ? null : limit);
        if (!hides) return (serverId: entry.key, items: items);
        final filter = await visible.timeout(TitlePlaces.patienceWhenEmpty);
        void late() => onTitlesPlacedLate?.call();
        final seen = client is LibraryScopedClient
            ? await _places.listed(client, items, filter, client.fetchContinueWatchingInLibrary, onLate: late)
            : TitlePlaces.named(client, items, filter);
        return (serverId: seen.answered ? entry.key : null, items: seen.items);
      } catch (e, st) {
        appLogger.e('Failed on-deck fetch from ${entry.key}', error: e, stackTrace: st);
        return (serverId: null, items: <MediaItem>[]);
      }
    });
    final results = await Future.wait(futures);
    final succeededServerIds = {
      for (final result in results)
        if (result.serverId != null) result.serverId!,
    };
    final allOnDeck = results.expand((result) => result.items).toList();

    // `_places` went by the server that answered; this by what a title says
    // itself, also when it names another server.
    var filteredOnDeck = filterHiddenLibraryItems(allOnDeck, hiddenLibraryKeys);

    // Sort by most recently viewed, falling back to addedAt for unwatched items.
    // Same key as JellyfinClient's continue-watching merge (MediaItem.recencySortKey)
    // so per-server and cross-server ordering can't drift apart.
    filteredOnDeck.sort(_compareContinueWatchingRecency);

    // A few servers' own list is not the row: a card id fixed on it would
    // compete with the card already on screen once the two are merged.
    filteredOnDeck = await _deduplicateContinueWatching(filteredOnDeck, isWholeRow: serverIds == null);

    // The recency sort above only decides which source represents a title.
    // The order of the list is the Verder kijken order: last watched, new
    // episodes, active titles, Eerder begonnen.
    filteredOnDeck = orderContinueWatching(filteredOnDeck, itemOf: (item) => item);

    // Apply limit if specified
    final items = limit != null && limit < filteredOnDeck.length ? filteredOnDeck.sublist(0, limit) : filteredOnDeck;

    appLogger.i('Fetched ${items.length} on deck items from all servers');

    return (items: items, succeededServerIds: succeededServerIds);
  }

  /// The library lists on their way, so two rows that load side by side share
  /// one request. Under the hidden keys as well: a list asked for before a
  /// choice cannot vouch for it.
  final Map<(MediaServerClient, String), Future<List<MediaLibrary>>> _listingsUnderway = {};

  /// The last library list each server gave, for when it is slow to repeat it.
  final Expando<List<MediaLibrary>> _lastLibraries = Expando();

  late final TitlePlaces _places = TitlePlaces(now: _now);

  /// Called when a Continue Watching title was found in a visible library after
  /// its list had already gone out without it. Asking again then has it.
  void Function()? onTitlesPlacedLate;

  /// Takes over which libraries titles from a saved Home were in.
  void rememberPlaces(Iterable<MediaItem> items) => _places.remember(items);

  /// The part of [items], listed by [client], that a profile hiding
  /// [hiddenLibraryKeys] may see; [inLibrary] asks for the list of one library.
  Future<VisibleTitles> visibleTitlesOf(
    MediaServerClient client,
    List<MediaItem> items,
    Set<String> hiddenLibraryKeys,
    AskLibrary inLibrary, {
    Duration patience = TitlePlaces.patienceWhenEmpty,
  }) async {
    if (items.isEmpty || hiddenKeysOf(client.serverId.toString(), hiddenLibraryKeys).isEmpty) {
      return (items: items, complete: true, answered: true);
    }
    final filter = await _visibleTitles([if (client is LibraryScopedClient) client], hiddenLibraryKeys);
    return _places.visible(client, items, filter, inLibrary, patience: patience);
  }

  /// The part of [items] that [filter] admits, where [client] does not name a
  /// title's library in the list and cannot give the list per library either.
  ///
  /// Throws when no library answered: that is not an empty list.
  Future<List<MediaItem>> admittedTitles(
    MediaServerClient client,
    List<MediaItem> items,
    ProfileLibraryFilter filter,
  ) async {
    if (client is! LibraryLookupClient) return items.where(filter.admits).toList();
    final visible = await visibleTitlesOf(client, items, filter.hiddenKeys, (_, _) async => const []);
    if (!visible.answered) throw StateError('No library of ${client.serverId} answered');
    return visible.items;
  }

  /// The filter over the library lists at hand; a server that never gave one
  /// has all its titles kept out as soon as something there is hidden.
  ProfileLibraryFilter libraryFilterAtHand(Set<String> hiddenLibraryKeys) => ProfileLibraryFilter(
    hiddenKeys: hiddenLibraryKeys,
    listings: {
      // Also of a server that is away: its list still tells where a title is.
      for (final serverId in _serverManager.serverIds)
        if (_serverManager.getClient(ServerId(serverId)) case final client?)
          if (_lastLibraries[client] case final libraries?) serverId: (libraries: libraries, hiddenKeys: const {}),
    },
  );

  /// Whether [item] can stay on a screen that is up when the profile comes to
  /// hide [hiddenLibraryKeys], until its list has been asked for again.
  bool mayStay(MediaItem item, Set<String> hiddenLibraryKeys) {
    final serverId = item.serverId;
    if (serverId == null || hiddenKeysOf(serverId, hiddenLibraryKeys).isEmpty) return true;
    final filter = libraryFilterAtHand(hiddenLibraryKeys);
    if (filter.isInHiddenLibrary(item)) return false;
    return _serverManager.getClient(ServerId(serverId)) is! LibraryScopedClient || filter.admits(item);
  }

  Future<List<MediaLibrary>> _listLibraries(MediaServerClient client, Set<String> hidden) async {
    final keys = (hidden.toList()..sort()).join('\n');
    final asked = _listingsUnderway[(client, keys)] ??= client.fetchLibraries().whenComplete(() {
      unawaited(_listingsUnderway.remove((client, keys)));
    });
    final last = _lastLibraries[client];
    try {
      final libraries = await (last == null ? asked : asked.timeout(TitlePlaces.patience));
      if (libraries.isNotEmpty) _lastLibraries[client] = libraries;
      return libraries;
    } catch (_) {
      // An older list cannot vouch for a hidden library it does not name.
      final serverId = client.serverId.toString();
      final named = {for (final library in last ?? const <MediaLibrary>[]) buildGlobalKey(client.serverId, library.id)};
      if (last == null || !named.containsAll(hiddenKeysOf(serverId, hidden))) rethrow;
      return last;
    }
  }

  /// The recommendation rows' own test, for the lists here that ask a server
  /// for its titles as a whole: not every backend says which library those are
  /// in.
  Future<ProfileLibraryFilter> _visibleTitles(Iterable<MediaServerClient> clients, Set<String>? hiddenLibraryKeys) {
    final hidden = hiddenLibraryKeys ?? const <String>{};
    return ProfileLibraryListings(list: (client) => _listLibraries(client, hidden)).filter(clients, () async => hidden);
  }

  /// The most libraries of one server a Home row asks one by one.
  static const int _maxLibrariesAsked = 12;

  /// [client]'s newest titles of [kind]: [whole] for all its libraries at once,
  /// or, where [visible] could not place those, one request per library the
  /// profile sees. Both give the [limit] titles added last.
  ///
  /// [complete] is false when some libraries did not answer; none at all
  /// throws, like [whole] does.
  Future<({List<MediaItem> items, bool complete})> _newest(
    MediaServerClient client, {
    required MediaKind kind,
    required int limit,
    required Future<ProfileLibraryFilter> visible,
    required Set<String>? hiddenLibraryKeys,
    required Future<List<MediaItem>> Function() whole,
  }) async {
    final serverId = client.serverId.toString();
    if (client is! LibraryScopedClient || hiddenKeysOf(serverId, hiddenLibraryKeys ?? const {}).isEmpty) {
      return (items: await whole(), complete: true);
    }
    final libraries = (await visible).librariesToAsk(serverId, kind: kind);
    if (libraries == null) return (items: await whole(), complete: true);
    if (libraries.length > _maxLibrariesAsked) {
      appLogger.w('Newest ${kind.id}: asking $_maxLibrariesAsked of ${libraries.length} libraries on $serverId');
    }
    final asked = libraries.take(_maxLibrariesAsked).toList();
    final answers = await askPerLibrary(asked, (library) async {
      try {
        return await client.fetchNewestInLibrary(library.id, kind: kind, limit: limit);
      } catch (e, st) {
        appLogger.w('Newest ${kind.id} failed for ${library.globalKey}', error: e, stackTrace: st);
        return null;
      }
    });
    if (asked.isNotEmpty && answers.every((items) => items == null)) {
      throw StateError('No library of $serverId answered');
    }
    final items = [for (final answer in answers) ...?answer]..sort((a, b) => _lastAdded(b).compareTo(_lastAdded(a)));
    return (items: items.take(limit).toList(), complete: !answers.contains(null));
  }

  /// Newest *released* movies across all servers, for the home hero.
  ///
  /// [fetchRecentlyAdded] only supplies the candidate pool; selection and
  /// ordering are release-date based, never added-date based. The server
  /// endpoint sorts by *added*, so we over-fetch (pool cap 100 per server) and
  /// re-sort hard on release date — otherwise a small pool would silently make
  /// this "recently added" instead of "newest released". Movies only, no series
  /// fallback: no films → empty list (the hero hides).
  Future<OnDeckAggregationResult> getLatestMoviesFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    Set<String>? serverIds,
  }) async {
    final clients = _clientsFor(serverIds);
    if (clients.isEmpty) {
      appLogger.w('No online servers available for fetching latest movies');
      return (items: const <MediaItem>[], succeededServerIds: const <String>{});
    }

    final visible = _visibleTitles(clients.values, hiddenLibraryKeys);
    final futures = clients.entries.map((entry) async {
      try {
        // ponytail: 100 = candidate pool, not the output cap.
        final newest = await _newest(
          entry.value,
          kind: MediaKind.movie,
          limit: 100,
          visible: visible,
          hiddenLibraryKeys: hiddenLibraryKeys,
          whole: () => entry.value.fetchRecentlyAdded(limit: 100),
        );
        return (serverId: newest.complete ? entry.key : null, items: newest.items);
      } catch (e, st) {
        appLogger.e('Failed latest-movies fetch from ${entry.key}', error: e, stackTrace: st);
        return (serverId: null, items: <MediaItem>[]);
      }
    });
    final results = await Future.wait(futures);
    final succeededServerIds = {
      for (final result in results)
        if (result.serverId != null) result.serverId!,
    };

    var candidates = results.expand((result) => result.items).toList();

    candidates = candidates.where((await visible).admits).toList();

    // Hard films-only: no series, no series fallback.
    candidates = candidates.where((item) => item.kind == MediaKind.movie).toList();

    // "Recent uitgebracht" is a window on the release date, not an ordering
    // (DEC-097). Before this there was no lower bound at all: the 100 most
    // recently *added* items were sorted by release date and the top 12 kept,
    // so a library back-filled with old films put a 1998 title in the hero
    // under a heading that promised the opposite. A film without a release
    // date cannot be recently released by any reading, so it is out as well:
    // Pleya Server, Pleya Share and the local folder carry no date over the
    // line today, and that is a protocol gap to close where the contract may
    // change, not a reason to show "recently added" under this name.
    final cutoff = _now().subtract(heroReleaseWindow);
    final dated = <({MediaItem item, DateTime released})>[
      for (final item in candidates)
        if (_releaseDate(item) case final released? when !released.isBefore(cutoff)) (item: item, released: released),
    ];
    dated.sort((a, b) => b.released.compareTo(a.released));
    candidates = [for (final entry in dated) entry.item];

    // Lightweight cross-server dedup on shared identity (guid) then globalKey.
    final seen = <String>{};
    final deduped = <MediaItem>[];
    for (final item in candidates) {
      final key = item.guid ?? item.globalKey;
      if (!seen.add(key)) continue;
      deduped.add(item);
    }

    final cap = limit ?? 12;
    final items = cap < deduped.length ? deduped.sublist(0, cap) : deduped;

    appLogger.i('Fetched ${items.length} latest movies from all servers');
    return (items: items, succeededServerIds: succeededServerIds);
  }

  /// Series that most recently got new content (a new series, season or
  /// episode) across all servers, one tile per series.
  ///
  /// Mirrors [getLatestMoviesFromAllServers] except for the sort. A series'
  /// release date is its first-aired year and its own `addedAt` the day it
  /// first arrived, so neither moves when a new season lands; the key is
  /// `lastContentAddedAt`, falling back to `addedAt` for a backend that does
  /// not report it.
  Future<OnDeckAggregationResult> getLatestShowsFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    Set<String>? serverIds,
  }) async {
    final clients = _clientsFor(serverIds);
    if (clients.isEmpty) {
      appLogger.w('No online servers available for fetching latest shows');
      return (items: const <MediaItem>[], succeededServerIds: const <String>{});
    }

    final cap = limit ?? 12;
    final visible = _visibleTitles(clients.values, hiddenLibraryKeys);
    final results = await Future.wait(
      clients.entries.map((entry) async {
        try {
          // Plex and Pleya Server load each series the row shows, so ask for
          // the row plus a margin for duplicates across servers, not fifty.
          final newest = await _newest(
            entry.value,
            kind: MediaKind.show,
            limit: cap + _latestShowsMargin,
            visible: visible,
            hiddenLibraryKeys: hiddenLibraryKeys,
            whole: () => entry.value.fetchRecentlyAddedShows(
              limit: cap + _latestShowsMargin,
              hiddenLibraryKeys: hiddenLibraryKeys,
            ),
          );
          return (serverId: newest.complete ? entry.key : null, items: newest.items);
        } catch (e, st) {
          appLogger.e('Failed latest-shows fetch from ${entry.key}', error: e, stackTrace: st);
          return (serverId: null, items: <MediaItem>[]);
        }
      }),
    );
    final succeededServerIds = {
      for (final result in results)
        if (result.serverId != null) result.serverId!,
    };

    var candidates = results.expand((result) => result.items).toList();

    candidates = candidates.where((await visible).admits).toList();

    // Defensive: a backend that ignores the series-level filter must not leak
    // episodes into a shows row.
    candidates = candidates.where((item) => item.kind == MediaKind.show).toList();

    candidates.sort((a, b) => _lastAdded(b).compareTo(_lastAdded(a)));

    final seen = <String>{};
    final deduped = <MediaItem>[];
    for (final item in candidates) {
      if (!seen.add(item.guid ?? item.globalKey)) continue;
      deduped.add(item);
    }

    final items = cap < deduped.length ? deduped.sublist(0, cap) : deduped;

    appLogger.i('Fetched ${items.length} latest shows from all servers');
    return (items: items, succeededServerIds: succeededServerIds);
  }

  /// When something last came in: for a series its newest season or episode.
  static int _lastAdded(MediaItem item) => lastContentMergeKey(item) ?? 0;

  /// Series each server resolves beyond the row's cap, for the cards that one
  /// series on two servers merges into one.
  static const int _latestShowsMargin = 4;

  /// Parsed release date, or null when the item has no usable
  /// `originallyAvailableAt` (those items are outside the release window).
  DateTime? _releaseDate(MediaItem item) {
    final raw = item.originallyAvailableAt;
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  /// Merge an [existing] Continue Watching list with [fresh] rows from
  /// newly-online servers: same recency ordering and cross-server identity
  /// dedup as [getOnDeckFromAllServers], applied to the union.
  Future<List<MediaItem>> mergeContinueWatching(List<MediaItem> existing, List<MediaItem> fresh, {int? limit}) async {
    final combined = [...existing, ...fresh]..sort(_compareContinueWatchingRecency);
    final deduped = orderContinueWatching(await _deduplicateContinueWatching(combined), itemOf: (item) => item);
    return limit != null && limit < deduped.length ? deduped.sublist(0, limit) : deduped;
  }

  /// Same dedup this method has always done — bucket by scope+title, then
  /// only for a shared bucket check whether two items' external ids/guid
  /// actually agree — now built on the shared unified identity/grouping layer
  /// (`unified_catalog/identity_resolver.dart`, `unified_catalog/grouping_service.dart`)
  /// instead of ad hoc private helpers, per
  /// [DEC-063](../../docs/DECISIONS.md#dec-063) fase 1. `allowWeakFallback:
  /// false` keeps the merge rule itself exactly what it always was: Continue
  /// Watching has only ever merged on shared external ids/guid, never on
  /// title+year alone (see `continueWatchingBucketKey`'s doc comment) — that
  /// bucket key only ever decides which items are worth an external-id fetch,
  /// same as before.
  Future<List<MediaItem>> _deduplicateContinueWatching(List<MediaItem> items, {bool isWholeRow = true}) async {
    if (items.length < 2) return items.where(isContinueWatchingEligible).toList();

    // Even unique title buckets can share a carried ID or exact episode GUID.
    // Preserve all sources until that strong evidence and watch state resolve.
    final resolver = UnifiedIdentityResolver(
      trustStoredIdentity: (item) => canTrustStoredIdentity(
        item,
        item.serverId == null ? null : _serverManager.getClient(ServerId(item.serverId!)),
      ),
      fetchExternalIds: withinRowBudget((serverId, targetId) async {
        try {
          return await fetchExternalIdsForIdentity(_serverManager, serverId, targetId);
        } catch (e, stackTrace) {
          appLogger.d(
            'Failed to resolve Continue Watching identity for $serverId:$targetId',
            error: e,
            stackTrace: stackTrace,
          );
          rethrow;
        }
      }, now: _now),
    );
    final lookupKeys = continueWatchingLookupKeys(items);
    final resolvables = [
      for (final (i, item) in items.indexed)
        ResolvableItem(
          item: item,
          scope: continueWatchingScope(item) ?? '',
          bucketKeyOverride: lookupKeys[i],
          externalIdTarget: _hasOnlineClient(item) ? continueWatchingExternalIdTarget(item) : null,
          // An episode/season row's external ids are fetched from its
          // *series*, so they are narrowed to the exact row before they
          // become a token (hoofdstuk 11.8) — otherwise every episode of one
          // series would share `episode:tmdb:<series id>` and fold into one
          // entry. Its own guid needs no such narrowing: it already names the
          // concrete episode, which is the granularity this groups at.
          externalIdDiscriminator: continueWatchingOrdinal(item),
        ),
    ];
    final evidence = await resolver.resolveEvidence(resolvables);

    // A row with no serverId can never become a UnifiedMediaSource — its
    // sourceKey is `serverId:id` — and can never legitimately merge with
    // anything either way. Such a row is set aside before grouping and
    // spliced back in at its own original position afterward, rather than
    // letting one malformed item throw and crash dedup for the whole batch
    // (every other per-item path in this file contains a bad row the same
    // way instead of losing the good ones next to it).
    final malformedIndexes = <int>{
      for (var i = 0; i < items.length; i++)
        if (items[i].serverId == null || items[i].serverId!.isEmpty) i,
    };

    final originalIndexOf = <String, int>{};
    final evidenceBySourceKey = <String, IdentityEvidence>{};
    final candidates = <GroupingCandidate>[];
    for (var i = 0; i < items.length; i++) {
      if (malformedIndexes.contains(i)) continue;
      final source = UnifiedMediaSource.fromItem(items[i]);
      originalIndexOf[source.sourceKey] = i;
      evidenceBySourceKey[source.sourceKey] = evidence[i];
      candidates.add(GroupingCandidate(source: source, evidence: evidence[i]));
    }
    final droppedInto = <UnifiedMediaGroup, List<UnifiedMediaGroup>>{};
    final groups = oneContinueWatchingCardPerSeries(
      groupUnifiedMediaSources(
        candidates,
        allowWeakFallback: false,
      ).where((group) => isContinueWatchingEligible(continueWatchingItemOf(group))).toList(),
      evidenceBySourceKey,
      droppedInto: droppedInto,
    );
    // This method returns one source per card; what else belongs to the card
    // is known only here.
    if (isWholeRow) withContinueWatchingCardIds(groups, continueWatchingCardIds, droppedInto: droppedInto);

    // Keep group order stable, but return the same concrete watch-state holder
    // that passed eligibility. An artwork/first source may be a completed copy
    // beside an active rewatch within the timestamp reliability margin.
    final resultByIndex = <int, MediaItem>{
      for (final group in groups) originalIndexOf[group.sources.first.sourceKey]!: continueWatchingItemOf(group),
      for (final i in malformedIndexes) i: items[i],
    };
    return [for (final i in resultByIndex.keys.toList()..sort()) resultByIndex[i]!];
  }

  static int _compareContinueWatchingRecency(MediaItem a, MediaItem b) {
    final viewed = (b.lastViewedAt ?? -1).compareTo(a.lastViewedAt ?? -1);
    return viewed != 0 ? viewed : b.recencySortKey.compareTo(a.recencySortKey);
  }

  bool _hasOnlineClient(MediaItem item) {
    final serverId = item.serverId;
    return serverId != null && _serverManager.getClient(ServerId(serverId)) != null;
  }

  /// Fetch recommendation hubs from all servers as neutral [MediaHub]s.
  /// When useGlobalHubs is true (default), rich-hub backends use their true
  /// home page hubs (Plex's promoted/global hub endpoint).
  /// Backends without rich home hubs fall back to per-library hubs so one
  /// capped "Latest" response cannot hide whole library types.
  /// [serverIds] restricts the fan-out (including the library prefetch) to
  /// those servers. Returns the ids of servers whose hub fetch succeeded so
  /// callers do not cache transient per-server failures as loaded.
  Future<HubAggregationResult> getHubsFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    bool useGlobalHubs = true,
    bool includePlaybackHubs = true,
    Set<String>? serverIds,
  }) async {
    final clients = _clientsFor(serverIds);
    if (clients.isEmpty) {
      appLogger.w('No online servers available for fetching hubs');
      return (hubs: const <MediaHub>[], succeededServerIds: const <String>{});
    }

    // Only fallback clients need a library prefetch when home layout is on;
    // rich-hub backends return the intended home rows directly.
    final needsLibraryPrefetch = useGlobalHubs && clients.values.any((client) => !client.capabilities.richHubs);
    final libraries = needsLibraryPrefetch
        ? _groupLibrariesByServer((await getMediaLibrariesFromAllServers(serverIds: serverIds)).libraries)
        : null;

    final futures = clients.entries.map((entry) async {
      final serverId = entry.key;
      final client = entry.value;
      try {
        final serverLibraries = libraries?[serverId];
        final shouldUseGlobalHubs = useGlobalHubs && client.capabilities.richHubs;
        final hubItemLimit = limit ?? defaultHubPreviewLimit;
        final hubs = shouldUseGlobalHubs
            ? await client.fetchGlobalHubs(limit: hubItemLimit, includePlaybackHubs: includePlaybackHubs)
            : await _fetchLibraryHubsForClient(
                client,
                limit: hubItemLimit,
                hiddenLibraryKeys: hiddenLibraryKeys,
                includePlaybackHubs: includePlaybackHubs,
                libraries: useGlobalHubs ? serverLibraries : null,
              );
        return (
          serverId: serverId,
          hubs: _postProcessHubs(hubs, serverId: ServerId(serverId), hiddenLibraryKeys: hiddenLibraryKeys),
        );
      } catch (e, stackTrace) {
        appLogger.e('Failed to fetch hubs from server $serverId', error: e, stackTrace: stackTrace);
        return (serverId: null, hubs: <MediaHub>[]);
      }
    });

    final results = await Future.wait(futures);
    final succeededServerIds = {
      for (final result in results)
        if (result.serverId != null) result.serverId!,
    };
    final all = <MediaHub>[];
    for (final result in results) {
      all.addAll(result.hubs);
    }
    final hubs = limit != null && limit < all.length ? all.sublist(0, limit) : all;
    return (hubs: hubs, succeededServerIds: succeededServerIds);
  }

  /// Per-library hub fetch for a single client. Filters to visible
  /// movie/show libraries (Plex hides music libraries from this surface) and
  /// concatenates the results.
  Future<List<MediaHub>> _fetchLibraryHubsForClient(
    MediaServerClient client, {
    required int limit,
    Set<String>? hiddenLibraryKeys,
    required bool includePlaybackHubs,
    List<MediaLibrary>? libraries,
  }) async {
    final libs = libraries ?? await client.fetchLibraries();
    final visible = libs.where((l) {
      if (l.kind != MediaKind.movie && l.kind != MediaKind.show) return false;
      if (l.hidden) return false;
      if (hiddenLibraryKeys != null && hiddenLibraryKeys.contains(l.globalKey)) return false;
      return true;
    }).toList();

    const concurrency = 3;
    final all = <MediaHub>[];
    for (var start = 0; start < visible.length; start += concurrency) {
      final batch = visible.skip(start).take(concurrency);
      final results = await Future.wait(
        batch.map((l) async {
          try {
            return await client.fetchLibraryHubs(
              l.id,
              libraryName: l.title,
              limit: limit,
              includePlaybackHubs: includePlaybackHubs,
              libraryKind: l.kind,
            );
          } catch (e, st) {
            appLogger.e('Failed to fetch library hubs for ${l.globalKey}', error: e, stackTrace: st);
            return <MediaHub>[];
          }
        }),
      );
      for (final list in results) {
        all.addAll(list);
      }
    }
    return all;
  }

  /// Filter hidden-library items and drop empty hubs.
  List<MediaHub> _postProcessHubs(List<MediaHub> hubs, {required ServerId serverId, Set<String>? hiddenLibraryKeys}) {
    var filtered = hubs;
    if (hiddenLibraryKeys != null && hiddenLibraryKeys.isNotEmpty) {
      filtered = filtered
          .map((hub) {
            final filteredItems = hub.items.where((item) {
              final libraryId = item.libraryId;
              if (libraryId == null) return true;
              final globalKey = buildGlobalKey(ServerId(serverId), libraryId);
              return !hiddenLibraryKeys.contains(globalKey);
            }).toList();
            if (filteredItems.isEmpty) return null;
            return hub.copyWith(items: filteredItems, size: filteredItems.length);
          })
          .whereType<MediaHub>()
          .toList();
    }
    return filtered;
  }

  /// Search across all online servers (Plex + Jellyfin). Returns neutral
  /// [MediaItem]s plus the ids of the servers that actually answered.
  ///
  /// Per-server failures are contained (that server just contributes nothing),
  /// but the caller needs to tell "every server failed" apart from "nobody has
  /// a match" — otherwise a dead connection renders as a plain "no results".
  ///
  /// [hiddenLibraryKeys] are `serverId:libraryId` keys the active profile has
  /// hidden; matching results are dropped before ranking.
  Future<SearchAggregationResult> searchAcrossServers(
    String query, {
    int? limit,
    Set<String>? hiddenLibraryKeys,
  }) async {
    if (query.trim().isEmpty) {
      return (
        items: const <MediaItem>[],
        people: const <MediaItem>[],
        succeededServerIds: const <String>{},
        complete: true,
      );
    }

    final clients = _clientsFor(null);
    if (clients.isEmpty) {
      return (
        items: const <MediaItem>[],
        people: const <MediaItem>[],
        succeededServerIds: const <String>{},
        complete: true,
      );
    }

    final resultLimit = limit ?? defaultMediaSearchLimit;
    final fetchLimit = resultLimit < defaultMediaSearchLimit ? defaultMediaSearchLimit : resultLimit;

    final futures = clients.entries.map((entry) async {
      final client = entry.value;
      final hides = hiddenKeysOf(entry.key, hiddenLibraryKeys ?? const {}).isNotEmpty;
      final visible = _visibleTitles([if (client is LibraryScopedClient) client], hiddenLibraryKeys);
      Future<VisibleTitles> search(int limit) async {
        final items = await client.searchItems(query, limit: limit).timeout(MediaServerTimeouts.searchPerServer);
        if (!hides || items.isEmpty) return (items: items, complete: true, answered: true);
        final filter = await visible.timeout(MediaServerTimeouts.searchPerServer);
        final seen = await _places.visible(
          client,
          items,
          filter,
          (client, library) => client.searchItemsInLibrary(library, query, limit: limit),
        );
        // What is left out took places of a full answer: ask once for more,
        // unless every library gave a full answer of its own.
        if (client is LibraryListsClient ||
            items.length < limit ||
            seen.items.length == items.length ||
            limit > fetchLimit)
          return seen;
        try {
          final more = await search(fetchLimit * 5);
          return more.items.length > seen.items.length ? more : seen;
        } catch (e) {
          appLogger.d('Second search on ${entry.key} failed, keeping the first', error: e);
          return seen;
        }
      }

      try {
        // Per-server budget. Errors were already contained, but a server that
        // is marked online and simply never answers used to hold up the whole
        // fan-out for the full receive timeout (×2 with endpoint failover) —
        // minutes of skeletons while the healthy servers were long done. A
        // timeout counts as a failure, not as "this server has no matches".
        final found = await search(fetchLimit);
        // SRCH-2: an optional side capability (like SeasonEpisodePagingClient),
        // so a backend that cannot search people (local folder, Pleya Server,
        // Pleya Share today) simply contributes none rather than failing.
        // `searchPeople` never throws (see each client's own try/catch), so
        // only the timeout needs guarding here.
        List<MediaItem> people = const [];
        if (client case final PersonSearchClient personClient) {
          people = await personClient
              .searchPeople(query, limit: fetchLimit)
              .timeout(MediaServerTimeouts.searchPerServer, onTimeout: () => const <MediaItem>[]);
        }
        return (
          serverId: found.answered ? entry.key : null,
          items: found.items,
          people: people,
          complete: found.complete,
        );
      } catch (e, st) {
        appLogger.e('Search failed on ${entry.key}', error: e, stackTrace: st);
        return (serverId: null, items: <MediaItem>[], people: const <MediaItem>[], complete: true);
      }
    });

    final perServer = await Future.wait(futures);
    final succeededServerIds = {
      for (final entry in perServer)
        if (entry.serverId != null) entry.serverId!,
    };
    // Visibility came before ranking (hoofdstuk 22/31.13): every server's titles
    // passed `_places` above, and the titles that name a hidden library of
    // another server go here. Filtering in this method rather than in a caller
    // keeps hidden items from consuming the result budget, and keeps the TV
    // path honest — searchProjection groups what it is handed, and
    // UnifiedMediaGroup.sources asserts it is never a subset.
    final allResults = filterHiddenLibraryItems(perServer.expand((entry) => entry.items).toList(), hiddenLibraryKeys);
    final result = rankMediaSearchResults(allResults, query, limit: resultLimit);
    // People stay source-concrete (hoofdstuk 16.1's rule for collections and
    // playlists applies here too: there is no identity to merge two servers'
    // actors on), so no ranking or dedup — just capped to the same budget.
    final people = perServer.expand((entry) => entry.people).take(resultLimit).toList();

    appLogger.i('Found ${result.length} search results across ${succeededServerIds.length} servers');

    return (
      items: result,
      people: people,
      succeededServerIds: succeededServerIds,
      complete: perServer.every((entry) => entry.complete),
    );
  }

  /// Group libraries by server (internal aggregation helper).
  Map<String, List<MediaLibrary>> _groupLibrariesByServer(List<MediaLibrary> libraries) {
    final grouped = <String, List<MediaLibrary>>{};

    for (final library in libraries) {
      final serverId = library.serverId;
      if (serverId != null) {
        grouped.putIfAbsent(serverId, () => []).add(library);
      }
    }

    return grouped;
  }
}
