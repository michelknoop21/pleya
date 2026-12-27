import 'dart:async';

import 'package:flutter/foundation.dart';

import '../media/ids.dart';
import '../media/media_backend.dart';
import '../media/media_item.dart';
import '../media/media_server_client.dart';
import '../services/api_cache.dart';
import '../services/unified_catalog/source_resolver.dart' show eligibleSourceServers;
import '../services/watchlist/plex_account_watchlist_source.dart';
import '../services/watchlist/watchlist_source_factory.dart';
import '../media/watchlist_entry.dart';
import '../media/watchlist_key.dart';
import '../media/watchlist_scope.dart';
import '../media/watchlist_source.dart';
import '../mixins/disposable_change_notifier_mixin.dart';
import '../services/watchlist/watchlist_availability_resolver.dart';
import '../services/watchlist/watchlist_repository.dart';
import '../services/watchlist/watchlist_snapshot_store.dart';
import '../services/watchlist/watchlist_visibility.dart';
import '../services/watchlist_actions.dart';
import '../utils/app_logger.dart';
import '../utils/error_message_utils.dart';
import '../utils/external_ids.dart';
import '../utils/global_key_utils.dart';
import 'multi_server_provider.dart';

/// Whether a title can be requested through Seerr, and how loudly to offer it.
enum WatchlistRequestability {
  /// No Seerr, or the title is already available.
  unsupported,

  /// Not found while some servers could not be reached. Requesting is still
  /// possible but must not be the primary action, or one offline server turns
  /// into a stack of duplicate requests for titles the user already owns.
  resolvable,

  /// Not found and every server answered. Requesting is the normal next step.
  ready,
}

/// Every server the profile has, one that never connected included: it has no
/// client, and without it a title only it holds would read as asked for
/// everywhere.
List<EligibleServer> watchlistServersOf(MultiServerProvider servers) => [
  for (final s in eligibleSourceServers(
    expectedServerIds: servers.expectedServerIds,
    visibleServerIds: servers.serverIds,
    clientFor: servers.serverManager.getClient,
    isOnline: servers.isServerOnline,
    authErrorServerIds: servers.serverManager.authErrorServerIds,
    localSourceIds: servers.localSourceIds,
  ))
    (serverId: s.serverId, backend: s.backend, client: s.client, online: s.online),
];

/// Reads the merged kijklijst and answers the questions the UI actually asks:
/// can I play this, and can I request it.
///
/// Both live here rather than on the model because both depend on state the
/// model cannot see. Playability needs to know which servers are online right
/// now and what has been downloaded; requestability needs to know whether
/// Seerr is configured and how complete the last lookup was.
class WatchlistProvider extends ChangeNotifier with DisposableChangeNotifierMixin {
  WatchlistProvider({
    required this.snapshots,
    this.repository,
    this.resolver,
    this.isServerOnline = _noServersOnline,
    this.hasDownload = _noDownloads,
    this.seerrConfigured = false,
    this.onScopeChanged,
    this.visibility,
  });

  /// What the active profile may see of the servers' libraries; null when
  /// nothing can be hidden.
  WatchlistVisibility? visibility;

  /// The libraries the list at hand leaves out; null until that is known.
  Set<String>? _hiddenKeys;

  /// Rebuilt on every profile switch, so a stale repository cannot serve the
  /// previous user's list.
  WatchlistRepository? repository;
  WatchlistAvailabilityResolver? resolver;
  final WatchlistSnapshotStore snapshots;

  /// Whether a server of the active profile is reachable right now.
  bool Function(ServerId serverId) isServerOnline;

  /// Whether a completed local download exists for a `serverId:itemId` key.
  bool Function(String globalKey) hasDownload;

  bool seerrConfigured;
  final VoidCallback? onScopeChanged;

  static bool _noServersOnline(ServerId _) => false;
  static bool _noDownloads(String _) => false;

  List<WatchlistEntry> _entries = const [];
  bool _isLoading = false;
  bool _complete = true;
  bool _offline = false;
  String? _error;

  List<WatchlistEntry> get entries => List.unmodifiable(_entries);
  bool get isLoading => _isLoading;

  /// Whether every source answered on the last fetch.
  bool get isComplete => _complete;

  /// Whether the list on screen came from the snapshot rather than the network.
  bool get isFromSnapshot => _offline;

  String? get error => _error;

  /// Whether there is a kijklijst to show at all.
  ///
  /// A profile with no source and no snapshot has nothing to put on screen and
  /// the section is hidden. This does **not** gate Mijn Pleya itself, which
  /// exists regardless.
  bool get hasWatchlist => _entries.isNotEmpty || (repository?.sources.isNotEmpty ?? false) || _hasSnapshot;

  bool _hasSnapshot = false;
  bool _hasLoaded = false;

  /// Whether a load has already run for this profile.
  ///
  /// Screens use it to avoid refetching every time the user returns to the
  /// tab; the kijklijst is not a feed that needs re-pulling on each visit, and
  /// a fetch on every tab switch would put a spinner over a list that is
  /// already correct.
  bool get hasLoaded => _hasLoaded;

  String? _attachedProfileId;
  WatchlistSourceFactory? _factory;
  int _generation = 0;
  Object? _pendingBinding;
  Object? _plexScopeCheck;
  Map<String, MediaServerClient> _clients = {};
  Map<String, ({MediaServerClient client, bool favorites})> _sourceClients = {};

  /// Every server of the profile, reachable or not.
  Set<String> _serverIds = const {};

  Set<String> _onlineServerIds = const {};

  /// The round in which each server last became reachable.
  final Map<String, int> _arrivedIn = {};

  /// Counts the changes of servers.
  int _serversRound = 0;

  /// Bind the provider to the active profile's connections.
  ///
  /// Rebuilding the sources is deliberately cheap to call: the wiring runs on
  /// every proxy-provider update, and only an actual profile change tears the
  /// old repository down. Everything downstream (cache keys, snapshot rows,
  /// scope checks) hangs off the profile, so serving one user's list from a
  /// repository built for another would be the exact failure this design is
  /// shaped to prevent.
  ///
  /// Within a profile only the clients that contribute a source count. A
  /// change there builds a new repository next to the old one and swaps it in
  /// when it is ready: nulling it first makes [hasWatchlist] false for that
  /// window, and the main screen then moves the viewer off the Kijklijst tab.
  ///
  /// The Plex source hangs off the account, not off a client, so it is the one
  /// source no client comparison can see arrive. Any other client change
  /// re-reads its scope and rebuilds only when that differs from what is bound:
  /// a Plex account added mid-session, or a Home binder finishing after the
  /// first build. A server merely going offline leaves the same scope.
  void attach({
    required String? profileId,
    required PlexAccountAuthResolver resolvePlexAuth,
    required Future<String> Function() clientIdentifier,
    required Map<String, MediaServerClient> Function() clientsById,
    required List<EligibleServer> Function() serversFor,
    required ApiCache cache,
    WatchlistVisibility? visibility,
  }) {
    this.visibility = visibility;
    if (profileId == null) {
      _factory?.dispose();
      _factory = null;
      repository = null;
      resolver = null;
      _attachedProfileId = null;
      _clients = {};
      _sourceClients = {};
      _serverIds = const {};
      _onlineServerIds = const {};
      reset();
      return;
    }

    final clients = clientsById();
    final sourceClients = {
      for (final entry in clients.entries)
        if (WatchlistSourceFactory.contributesSource(entry.value))
          entry.key: (client: entry.value, favorites: entry.value.capabilities.serverFavorites),
    };
    final clientsChanged = !mapEquals(_clients, clients);
    final sourcesChanged = !mapEquals(_sourceClients, sourceClients);
    if (_attachedProfileId != profileId) {
      _factory?.dispose();
      _factory = null;
      repository = null;
      reset();
    }
    _attachedProfileId = profileId;
    _askAgainAboutServers(serversFor());
    _clients = clients;
    _sourceClients = sourceClients;

    resolver ??= WatchlistAvailabilityResolver(
      profileId: profileId,
      serversFor: serversFor,
      cache: cache,
      visibility: visibility,
    );

    void rebuild() {
      final generation = _generation;
      final binding = _pendingBinding = Object();
      _plexScopeCheck = null;
      bool superseded() =>
          _generation != generation || !identical(_pendingBinding, binding) || _attachedProfileId != profileId;
      unawaited(() async {
        final factory = WatchlistSourceFactory(
          profileId: profileId,
          resolvePlexAuth: resolvePlexAuth,
          clientIdentifier: await clientIdentifier(),
          clientsById: clientsById,
          visibleTitles: visibility?.visible,
        );
        if (superseded()) {
          factory.dispose();
          return;
        }
        final sources = await factory.build();
        if (superseded()) {
          factory.dispose();
          return;
        }
        final retired = _factory;
        _pendingBinding = null;
        _factory = factory;
        repository = WatchlistRepository(sources: sources);
        retired?.dispose();
        // Held through the rebuild, but a title no remaining source vouches for
        // must not outlive it: the replaced source may have been another user's.
        final scopes = sources.map((s) => s.scope).toSet();
        _entries = _entries.where((e) => e.memberships.any((m) => scopes.contains(m.scope))).toList();
        _isLoading = false;
        _hasLoaded = false;
        safeNotifyListeners();
      }());
    }

    final building = _pendingBinding != null;
    if (sourcesChanged || (_factory == null && !building) || (building && clientsChanged)) {
      rebuild();
    } else if (clientsChanged) {
      final check = _plexScopeCheck = Object();
      unawaited(() async {
        final scope = await PlexAccountWatchlistSource.resolveScope(resolveAuth: resolvePlexAuth, profileId: profileId);
        if (identical(_plexScopeCheck, check) && scope != _boundPlexScope) rebuild();
      }());
    }
  }

  /// Puts back to unknown what the servers of this moment no longer bear out;
  /// the screens ask for their own entries again.
  ///
  /// A miss that asked every server stands when one of them drops out and
  /// returns, so a server that keeps doing that costs lookups only for the
  /// titles it has not answered yet.
  void _askAgainAboutServers(List<EligibleServer> servers) {
    final serverIds = {for (final s in servers) s.serverId.toString()};
    final online = {
      for (final s in servers)
        if (s.online && s.client != null) s.serverId.toString(),
    };
    final arrived = online.difference(_onlineServerIds);
    final added = !_serverIds.containsAll(serverIds);
    final removed = !serverIds.containsAll(_serverIds);
    _serverIds = serverIds;
    _onlineServerIds = online;
    if (!added && !removed && arrived.isEmpty) return;
    _serversRound++;
    for (final id in arrived) {
      _arrivedIn[id] = _serversRound;
    }
    // No server at all is a profile still binding, not one that lost them.
    if (serverIds.isEmpty) return;

    bool stale(WatchlistEntry entry) => switch (entry.availability) {
      WatchlistAvailability.unknown => _lookupFailed[entry] != null && (added || arrived.isNotEmpty),
      WatchlistAvailability.notFound => added || (arrived.isNotEmpty && !entry.coverageComplete),
      WatchlistAvailability.available => removed && !serverIds.contains(entry.lastKnownMatch?.serverId),
      _ => false,
    };
    if (!_entries.any(stale)) return;
    _lookAgainFor(_entries.where((e) => stale(e) && !isPlayable(e)));
    _entries = [for (final entry in _entries) stale(entry) && !isPlayable(entry) ? entry.unresolved() : entry];
    // Called while the tree builds.
    scheduleMicrotask(safeNotifyListeners);
  }

  WatchlistScopeId? get _boundPlexScope {
    final sources = repository?.sources ?? const <WatchlistSource>[];
    return sources.map((s) => s.scope).where((scope) => scope.backend == MediaBackend.plex).firstOrNull;
  }

  /// Priority per source, derived from the repository's own order. The
  /// comparator needs it to rank entries that no timestamp can compare.
  Map<WatchlistScopeId, int> get sourcePriority {
    final sources = repository?.sources ?? const <WatchlistSource>[];
    return {for (var i = 0; i < sources.length; i++) sources[i].scope: i};
  }

  /// The list in "recently added" order.
  ///
  /// Not stored sorted: the repository's own order is already this order for
  /// the common single-source case, and re-deriving keeps one definition of
  /// recency instead of two that can drift.
  List<WatchlistEntry> get entriesByRecentlyAdded =>
      List<WatchlistEntry>.of(_entries)..sort(WatchlistEntry.byRecentlyAdded(sourcePriority));

  WatchlistEntry? entryForKey(String key) {
    for (final entry in _entries) {
      if (entry.key == key) return entry;
    }
    return null;
  }

  /// Load the list: snapshot first so something is on screen, then the network.
  Future<void> load({bool offline = false}) async {
    final generation = _generation;
    final repository = this.repository;
    // A rebind within the profile swaps the repository without a reset.
    // Nor may an answer from before a library was hidden land after it.
    final round = ++_loadRound;
    _stopAskingAgain();
    bool isCurrent() => _generation == generation && identical(this.repository, repository) && _loadRound == round;
    _isLoading = true;
    _error = null;
    _lookAgainFor(_entries);
    safeNotifyListeners();

    final scopes = repository?.sources.map((s) => s.scope).toList() ?? const <WatchlistScopeId>[];
    final hidden = await visibility?.hiddenKeys() ?? const <String>{};
    if (!isCurrent()) return;
    // Which of them may still be seen is not known here.
    if (!setEquals(_hiddenKeys, hidden)) _lookedUpAgain.clear();
    _hiddenKeys = hidden;
    final restored = await _readSnapshots(scopes, hidden);
    if (!isCurrent()) return;
    if (restored != null) {
      _entries = restored;
      _hasSnapshot = true;
      _offline = true;
      safeNotifyListeners();
    }

    if (offline || repository == null) {
      _isLoading = false;
      _hasLoaded = true;
      _offline = true;
      safeNotifyListeners();
      return;
    }

    try {
      final result = await repository.fetch();
      if (!isCurrent()) return;
      _entries = result.entries;
      _complete = result.complete;
      _offline = false;
      await _writeSnapshots(result, repository.sources, hidden);
      if (!isCurrent()) return;
      _hasSnapshot = true;
      if (result.partial) _askAgainLater(repository, hidden);
    } catch (e, st) {
      if (!isCurrent()) return;
      appLogger.w('Watchlist load failed', error: e, stackTrace: st);
      _error = friendlyError(e);
    } finally {
      if (isCurrent()) {
        _isLoading = false;
        _hasLoaded = true;
        safeNotifyListeners();
      }
    }
  }

  /// How long after a list that came in part the rest is asked for.
  static const Duration retryPartialAfter = Duration(seconds: 45);

  Timer? _askAgain;

  /// Also makes an answer that is on its way count for nothing.
  void _stopAskingAgain() {
    _askAgain?.cancel();
    _askAgain = null;
  }

  /// Asks for the rest once, without a spinner and without touching what is on
  /// screen until there is more to show.
  void _askAgainLater(WatchlistRepository repository, Set<String> hiddenKeys) {
    late final Timer timer;
    bool isCurrent() => identical(_askAgain, timer) && identical(this.repository, repository);
    timer = Timer(retryPartialAfter, () async {
      if (!isCurrent()) return;
      final result = await repository.fetch();
      if (!isCurrent() || (!result.complete && result.entries.length <= _entries.length)) return;
      final resolved = {
        for (final entry in _entries)
          if (entry.availability != WatchlistAvailability.unknown) entry.key: entry,
      };
      _entries = [
        for (final entry in result.entries)
          if (resolved[entry.key] case final known? when entry.availability == WatchlistAvailability.unknown)
            entry.copyWith(
              availability: known.availability,
              coverageComplete: known.coverageComplete,
              lastKnownMatch: known.lastKnownMatch,
            )
          else
            entry,
      ];
      _complete = result.complete;
      safeNotifyListeners();
      await _writeSnapshots(result, repository.sources, hiddenKeys);
    });
    _askAgain = timer;
  }

  @override
  void dispose() {
    _stopAskingAgain();
    super.dispose();
  }

  /// Follows a change in the libraries the profile hides. What is in one that
  /// was hidden goes at once, together with what cannot be placed without
  /// asking a server; the reload brings back what may be seen.
  void applyHidden(Set<String> hiddenKeys) {
    final previous = _hiddenKeys;
    if (visibility == null || setEquals(previous, hiddenKeys)) return;
    _hiddenKeys = Set.of(hiddenKeys);
    _stopAskingAgain();
    _lookedUpAgain.clear();
    if (previous == null) return;
    final wasLoaded = _hasLoaded || _isLoading;
    _entries = _visibleEntries(_entries, hiddenKeys);
    _hasLoaded = false;
    if (!wasLoaded) return;
    // Called while the tree builds as well, and a load notifies at once.
    scheduleMicrotask(() {
      if (!isDisposed && setEquals(_hiddenKeys, hiddenKeys)) unawaited(load());
    });
  }

  List<WatchlistEntry> _visibleEntries(List<WatchlistEntry> entries, Set<String> hiddenKeys) {
    if (hiddenKeys.isEmpty) return [for (final entry in entries) entry.unresolved()];
    final filter = visibility?.atHand(hiddenKeys);
    if (filter == null) return entries;
    return [
      for (final entry in entries)
        // The account's own list names titles, not copies in a library.
        if (entry.memberships.any((m) => m.scope.backend == MediaBackend.plex) || filter.admits(entry.item))
          entry.lastKnownMatch != null && filter.admits(entry.lastKnownMatch!) ? entry : entry.unresolved(),
    ];
  }

  /// Resolve availability for [entry] and fold the answer back into the list.
  ///
  /// Lazy and viewport-driven by design: a 300-title list must not fan out
  /// 300 lookups on open. The card asks for its own row when it scrolls into
  /// view.
  ///
  /// A server that comes while the question is out was not asked, so a miss is
  /// asked again here: whoever wants the answer asks once. Each server gives one
  /// extra round at most, or one that keeps dropping out would never let it end.
  Future<void> resolveAvailability(WatchlistEntry entry) async {
    final resolver = this.resolver;
    if (resolver == null || entry.availability != WatchlistAvailability.unknown) return;

    final askedWith = _hiddenKeys;
    final waitedFor = <String>{};
    _replace(entry.copyWith(availability: WatchlistAvailability.checking));
    try {
      var round = _serversRound;
      var asked = _serverIds;
      var result = await resolver.resolve(entry);
      bool isCurrent() => identical(this.resolver, resolver) && !isDisposed;
      while (isCurrent() && result.match == null && setEquals(askedWith, _hiddenKeys)) {
        final late = {
          for (final id in _onlineServerIds)
            if ((_arrivedIn[id] ?? 0) > round && waitedFor.add(id)) id,
        };
        if (late.isEmpty) break;
        round = _serversRound;
        asked = _serverIds;
        result = await resolver.resolve(entry);
      }
      if (!isCurrent()) return;
      if (!identical(askedWith, _hiddenKeys) && !setEquals(askedWith, _hiddenKeys)) {
        _replace(entry.unresolved());
        return;
      }
      _replace(
        entry.copyWith(
          availability: result.match != null ? WatchlistAvailability.available : WatchlistAvailability.notFound,
          // One that was added meanwhile and is not reachable went unasked.
          coverageComplete: result.coverageComplete && (result.match != null || asked.containsAll(_serverIds)),
          lastKnownMatch: result.match,
        ),
      );
    } catch (e) {
      appLogger.d('Watchlist availability resolve failed for ${entry.key}', error: e);
      final failed = entry.copyWith(availability: WatchlistAvailability.unknown);
      _lookupFailed[failed] = true;
      _replace(failed);
    }
  }

  /// Keys of the titles that were available and have to be looked up again. Only
  /// the title counts: the copy it had is not kept.
  final Set<String> _lookedUpAgain = {};

  void _lookAgainFor(Iterable<WatchlistEntry> entries) => _lookedUpAgain.addAll([
    for (final entry in entries)
      if (entry.availability == WatchlistAvailability.available) entry.key,
  ]);

  /// Whether [entry] was available and the answer that replaces that is not in
  /// yet.
  bool isLookedUpAgain(WatchlistEntry entry) =>
      _lookedUpAgain.contains(entry.key) &&
      (entry.availability == WatchlistAvailability.unknown || entry.availability == WatchlistAvailability.checking);

  /// Entries that are unknown because their lookup failed. By instance, so one
  /// that is put up for asking again is not held to it.
  final _lookupFailed = Expando<bool>();

  /// Whether [resolveAllUnknown] has something to ask that did not just fail.
  bool get hasUnasked =>
      resolver != null &&
      _entries.any((e) => e.availability == WatchlistAvailability.unknown && _lookupFailed[e] == null);

  /// Resolve everything still unknown, bounded by the resolver's own
  /// concurrency cap.
  ///
  /// Only used while the "Available" filter is on. Lazy resolving
  /// and filtering on availability contradict each other: entries outside the
  /// viewport are still unknown, so the filter would hide titles that are in
  /// fact there. Asking for the filter is asking for the full sweep.
  ///
  /// Stops as soon as [isWanted] says no, and with the profile it began for.
  Future<void> resolveAllUnknown({bool Function()? isWanted}) async {
    final resolver = this.resolver;
    final pending = [
      for (final entry in _entries)
        if (entry.availability == WatchlistAvailability.unknown) entry.key,
    ];
    for (final key in pending) {
      if (isDisposed || !identical(this.resolver, resolver) || !(isWanted?.call() ?? true)) return;
      final entry = entryForKey(key);
      if (entry != null) await resolveAvailability(entry);
    }
  }

  /// Whether the user can press play on [entry] right now.
  ///
  /// Two independent routes. Either the last known match is on a server this
  /// profile can reach and that server is up, or there is a finished local
  /// download, in which case the origin server being unreachable is beside the
  /// point. Without the second route the offline screen would offer a list of
  /// titles it cannot open.
  bool isPlayable(WatchlistEntry entry) {
    final match = entry.lastKnownMatch;
    if (match == null) return false;

    final serverId = match.serverId;
    if (serverId != null && hasDownload(buildGlobalKey(ServerId(serverId), match.id))) return true;

    return serverId != null && isServerOnline(ServerId(serverId));
  }

  /// How prominently to offer a Seerr request for [entry].
  WatchlistRequestability requestability(WatchlistEntry entry) {
    if (!seerrConfigured) return WatchlistRequestability.unsupported;
    if (entry.availability != WatchlistAvailability.notFound) return WatchlistRequestability.unsupported;
    return entry.coverageComplete ? WatchlistRequestability.ready : WatchlistRequestability.resolvable;
  }

  /// Load once per profile, and only if nothing has yet.
  ///
  /// The detail screen needs this: its button has to read Add or Remove
  /// correctly on first paint, and only a loaded list can tell those apart.
  /// The guard is what keeps that affordable, one fetch per profile session
  /// rather than one per title opened.
  Future<void> ensureLoaded({bool offline = false}) async {
    if (_hasLoaded || _isLoading || repository == null) return;
    await load(offline: offline);
  }

  /// Put [item] on the list and keep the in-memory list in step.
  ///
  /// The new entry is inserted locally rather than refetched. A refetch after
  /// every add would put a spinner over a list that is already right, and the
  /// source hands back the membership needed to build the row anyway.
  Future<WatchlistOutcome> addToWatchlist(MediaItem item, {required bool isOffline, ExternalIds? externalIds}) async {
    final repository = this.repository;
    if (repository == null) return WatchlistOutcome.unsupported;

    final key = watchlistKeyForItem(item, externalIds: externalIds);
    if (key == null) return WatchlistOutcome.unsupported;
    // It may have been put together before this title was on the list.
    _stopAskingAgain();

    final generation = _generation;
    bool isCurrent() => !isDisposed && _generation == generation && identical(this.repository, repository);
    WatchlistMembership? created;
    final outcome = await WatchlistActions.add(
      repository: repository,
      item: item,
      isOffline: isOffline,
      isCurrent: isCurrent,
      onAdded: (membership) => created = membership,
    );

    if (!isCurrent()) return outcome;
    final membership = created;
    if (outcome != WatchlistOutcome.added || membership == null) return outcome;

    final existing = entryForKey(key);
    final entry = WatchlistEntry(
      key: key,
      kind: item.kind,
      item: item,
      guid: item.guid,
      externalIds: externalIds ?? const ExternalIds(),
      memberships: [membership],
      // A title added from a server item is on that server by definition, and
      // saying so beats making the card look it up again. A discover item with
      // no server stays unknown, which is the truth about it.
      availability: item.serverId != null ? WatchlistAvailability.available : WatchlistAvailability.unknown,
      coverageComplete: item.serverId != null,
      lastKnownMatch: item.serverId != null ? item : null,
    );

    _entries = [if (existing == null) entry else existing.mergeWith(entry), ..._entries.where((e) => e.key != key)];
    safeNotifyListeners();
    return outcome;
  }

  /// Take [entry] off every list Pleya merged it from.
  ///
  /// A partial failure is not swallowed: the list is then in a state neither
  /// the user nor the app chose, so it is refetched before the caller reports
  /// anything, and the caller still learns that it went half way.
  Future<WatchlistOutcome> removeFromWatchlist(WatchlistEntry entry, {required bool isOffline}) async {
    final repository = this.repository;
    if (repository == null) return WatchlistOutcome.unsupported;
    _stopAskingAgain();

    final generation = _generation;
    bool isCurrent() => !isDisposed && _generation == generation && identical(this.repository, repository);
    final outcome = await WatchlistActions.remove(
      sources: repository.sources,
      entry: entry,
      isOffline: isOffline,
      isCurrent: isCurrent,
    );

    if (!isCurrent()) return outcome;
    switch (outcome) {
      case WatchlistOutcome.removed:
        _entries = _entries.where((e) => e.key != entry.key).toList();
        safeNotifyListeners();
      case WatchlistOutcome.partiallyFailed:
        await load(offline: isOffline);
      case _:
        break;
    }
    return outcome;
  }

  int _loadRound = 0;

  /// Drop everything and rebind. Called on a profile switch.
  void reset() {
    _generation++;
    _stopAskingAgain();
    _hiddenKeys = null;
    _pendingBinding = null;
    _plexScopeCheck = null;
    onScopeChanged?.call();
    _isLoading = false;
    resolver = null;
    _entries = const [];
    _lookedUpAgain.clear();
    _hasLoaded = false;
    _complete = true;
    _offline = false;
    _hasSnapshot = false;
    _error = null;
    safeNotifyListeners();
  }

  void _replace(WatchlistEntry updated) {
    if (updated.availability != WatchlistAvailability.checking) _lookedUpAgain.remove(updated.key);
    final index = _entries.indexWhere((e) => e.key == updated.key);
    if (index < 0) return;
    final next = List<WatchlistEntry>.of(_entries);
    next[index] = updated;
    _entries = next;
    safeNotifyListeners();
  }

  Future<List<WatchlistEntry>?> _readSnapshots(List<WatchlistScopeId> scopes, Set<String> hiddenKeys) async {
    if (scopes.isEmpty) return null;
    final restored = <WatchlistEntry>[];
    var found = false;
    for (final scope in scopes) {
      final stored = await snapshots.readFiltered(scope);
      if (stored == null) continue;
      found = true;
      if (hiddenKeys.isNotEmpty) visibility?.remember([for (final entry in stored.entries) entry.item]);
      // Written while less was hidden: it may name what is hidden now.
      restored.addAll(
        stored.hiddenKeys.containsAll(hiddenKeys) ? stored.entries : _visibleEntries(stored.entries, hiddenKeys),
      );
    }
    return found ? WatchlistRepository.mergeEntries(restored) : null;
  }

  /// Write one snapshot per source, but only for sources that answered.
  ///
  /// Overwriting a failed source's snapshot with nothing would delete the last
  /// good offline copy on the strength of a timeout.
  Future<void> _writeSnapshots(
    WatchlistFetchResult result,
    List<WatchlistSource> sources,
    Set<String> hiddenKeys,
  ) async {
    final failed = result.failed.map((s) => s.scope).toSet();
    final bySource = <WatchlistScopeId, List<WatchlistEntry>>{};
    for (final source in sources) {
      if (failed.contains(source.scope)) continue;
      bySource[source.scope] = <WatchlistEntry>[];
    }
    for (final entry in result.entries) {
      for (final membership in entry.memberships) {
        bySource[membership.scope]?.add(entry);
      }
    }
    for (final scope in bySource.keys) {
      await snapshots.write(scope, bySource[scope]!, hiddenKeys: hiddenKeys);
    }
  }
}
