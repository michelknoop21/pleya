/// Fase 3's reactive lifecycle owner for `UnifiedCatalogService` (hoofdstuk 12
/// and 27 fase 3 of docs/tvos-unified-experience.md): wires the headless
/// k-way merge engine to the real app providers and layers the transient
/// `isInitialLoading`/`isLoadingMore` state around `loadMore` that the pure
/// `UnifiedCatalogSnapshot` deliberately does not carry (see that type's own
/// doc comment).
library;

import 'dart:async';
import 'package:flutter/foundation.dart';
import '../media/media_item.dart';
import '../media/media_kind.dart';
import '../media/unified/unified_media_group.dart';
import '../media/unified/unified_media_source.dart';
import '../media/unified/unified_watch_state.dart';
import '../mixins/disposable_change_notifier_mixin.dart';
import '../services/unified_catalog/catalog_service.dart';
import '../services/unified_catalog/grouping_service.dart';
import '../services/unified_catalog/source_cursor.dart';
import '../services/unified_catalog/source_preference_store.dart';
import '../services/unified_catalog/unified_catalog_query.dart';
import '../services/unified_catalog/unified_catalog_snapshot.dart';
import '../utils/app_logger.dart';
import '../utils/global_key_utils.dart';
import 'hidden_libraries_provider.dart';
import 'local_library_provider.dart';
import 'libraries_provider.dart';
import 'discover_refresh_policy.dart' show kHomeRefreshOnReturn;
import 'multi_server_provider.dart';

part 'unified_catalog_provider/visible_order.dart';

enum UnifiedCatalogLoadState { initial, loading, loaded, error }

/// Lives inside the profile-keyed provider subtree (`ProfileSessionScreen`),
/// alongside `LibrariesProvider`/`HiddenLibrariesProvider`/`MultiServerProvider`
/// — unified state is profile-scoped (hoofdstuk 22: "dispose unified
/// providers" on profile switch), so that subtree's `KeyedSubtree` is this
/// provider's entire disposal mechanism; there is no manual teardown to wire.
///
/// Lazy by construction, matching [LibrariesProvider]'s `initialize`-then-load
/// split: building this provider starts no catalog load and opens no
/// connection. A consumer opts in by calling [ensureStarted] (or [loadMore]/
/// [refresh]/[setQuery] directly, each of which starts the merge if it hasn't
/// already). Registering this provider in the profile tree before any
/// Films/Series screen exists to read it is therefore safe — construction
/// alone does no work.
class UnifiedCatalogProvider extends ChangeNotifier with DisposableChangeNotifierMixin {
  UnifiedCatalogProvider({
    required MultiServerProvider multiServer,
    required LibrariesProvider libraries,
    required HiddenLibrariesProvider hiddenLibraries,
    required MediaKind kind,
    LocalLibraryProvider? localLibrary,
    int groupsPerPage = 20,
    DateTime Function()? clock,
  }) : _groupsPerPage = groupsPerPage,
       _clock = clock ?? DateTime.now,
       _multiServer = multiServer,
       _libraries = libraries,
       _hiddenLibraries = hiddenLibraries,
       _localLibrary = localLibrary,
       _query = UnifiedCatalogQuery(kind: kind) {
    _localLibrary?.addListener(_onDependenciesChanged);
    // A late server connecting, a library being hidden/unhidden, or the
    // library list itself changing must feed a fresh eligible-library set
    // into the merge (hoofdstuk 27 fase 3: "late-server delta merge"). Guarded
    // inside the handlers to do nothing before [ensureStarted] — matching
    // [DiscoverProvider]'s own "no work for a consumer that never asked" rule.
    _libraries.addListener(_onDependenciesChanged);
    _hiddenLibraries.addListener(_onDependenciesChanged);
    _multiServer.addOnlineServersListener(_onOnlineServersChanged);
  }

  final int _groupsPerPage;
  final DateTime Function() _clock;

  /// When the last restart finished loading; what [refreshIfStale] measures.
  DateTime? _loadedAt;
  final MultiServerProvider _multiServer;
  final LibrariesProvider _libraries;
  final HiddenLibrariesProvider _hiddenLibraries;
  final LocalLibraryProvider? _localLibrary;

  UnifiedCatalogQuery _query;
  UnifiedCatalogService? _service;
  UnifiedCatalogSnapshot _snapshot = const UnifiedCatalogSnapshot();
  UnifiedCatalogLoadState _loadState = UnifiedCatalogLoadState.initial;
  bool _isLoadingMore = false;
  Set<String> _lastSeenLibraryKeys = const {};

  /// The profile's remembered source choices, re-read on every restart and
  /// handed to the merge for hoofdstuk 13.2's tier 4. Held here rather than
  /// inside the service because the service is built once and then reused
  /// across query changes, while the choices keep being made.
  Set<String> _rememberedSourceKeys = const {};

  /// The caller's source restriction; see [setQuery]. Held across reconciles so
  /// a server coming online under an active "only this server" filter is
  /// evaluated against that filter rather than silently joining the merge.
  bool Function(CatalogLibrary library)? _librarySelector;

  UnifiedCatalogQuery get query => _query;
  UnifiedCatalogSnapshot get snapshot => _snapshot;

  /// Every library this catalog *could* draw from — visible server, visible
  /// library, right kind — before the caller's own restriction.
  ///
  /// This is what a source filter panel lists: a server the user has excluded
  /// still has to appear, with its tick off, or there is no way back to it.
  List<CatalogLibrary> get eligibleLibraries => eligibleCatalogLibraries(
    libraries: {
      for (final l in [...?_localLibrary?.libraries, ..._libraries.libraries]) l.globalKey: l,
    }.values.where((library) => _localLibrary?.canReadLibrary(library) ?? true).toList(),
    kind: _query.kind,
    isServerVisible: (id) =>
        _multiServer.serverManager.isServerVisible(id) ||
        (_localLibrary?.libraries.any((l) => l.serverId == id.value) ?? false),
    hiddenLibraryKeys: _hiddenLibraries.hiddenLibraryKeys,
  );

  /// The libraries actually taking part in the current merge — [eligibleLibraries]
  /// with [setQuery]'s `librarySelector` applied.
  ///
  /// Read by the filter surface to decide which *item* filters may be offered
  /// at all: a filter is a promise about the whole result list, so it can only
  /// be offered when every backend behind these libraries executes it. Because
  /// this follows the restriction rather than preceding it, excluding a backend
  /// that cannot filter is enough to get those filters back.
  List<CatalogLibrary> get participatingLibraries => _eligibleLibraries();
  bool get isInitialLoading => _loadState == UnifiedCatalogLoadState.loading;
  bool get isLoadingMore => _isLoadingMore;

  /// Whether the last restart ended in the unexpected-error branch of
  /// [_restart].
  ///
  /// Distinct from `snapshot.initialLoadFailed`, which is the merge engine
  /// reporting that every participating library failed. This one covers the
  /// case that never reaches the engine at all — no library was eligible to be
  /// asked, or something threw outside the per-library error handling — and a
  /// surface showing a full-page error needs both, because either one leaves it
  /// with nothing to draw.
  bool get loadFailed => _loadState == UnifiedCatalogLoadState.error;

  /// Whether [ensureStarted] (or an equivalent) has been called at least
  /// once — the one bit that distinguishes "never asked" from "asked, still
  /// loading" for a consumer that only wants to know whether to opt in.
  bool get hasStarted => _service != null;

  /// Starts the merge for the current query if it hasn't already, then loads
  /// the first page. No-op once started — call [refresh] for an explicit
  /// reload of the same query. This is the one place a consumer opts this
  /// provider into doing network work.
  Future<void> ensureStarted() {
    if (_service != null) return Future<void>.value();
    return _restart();
  }

  /// Advances the merge for the current query — the reactive counterpart of
  /// `UnifiedCatalogService.loadMore`, with [isLoadingMore] layered around it.
  /// Starts the merge first if [ensureStarted] was never called.
  Future<void> loadMore() async {
    if (isDisposed) return;
    if (_service == null) return ensureStarted();
    if (_isLoadingMore || _loadState == UnifiedCatalogLoadState.loading) return;
    final restartId = _restartId;
    final service = _service!;
    _isLoadingMore = true;
    safeNotifyListeners();
    try {
      final snapshot = await service.loadMore();
      if (isDisposed || restartId != _restartId) return;
      _snapshot = _preserveOrder ? _inVisibleOrder(snapshot) : snapshot;
    } finally {
      if (!isDisposed && restartId == _restartId) {
        _isLoadingMore = false;
        safeNotifyListeners();
      }
    }
  }

  /// Re-runs the current query from scratch — hoofdstuk 12.5's sanctioned
  /// reorder path, and the pull-to-refresh / explicit-retry entry point.
  Future<void> refresh() => _restart();

  /// Herlaadt na een keuze in het kaartmenu (bekeken, verwijderen) zonder het
  /// raster te legen: de zichtbare kaarten en hun volgorde blijven staan, dus
  /// geen skeleton en de scrollpositie blijft waar hij was.
  Future<void> refreshInPlace() => _restart(retainVisible: _snapshot.groups.isNotEmpty);

  /// Takes one copy its server just deleted off the wall, in place: no
  /// restart, no skeleton, the other cards keep their positions, and a title
  /// with another copy keeps its card. False when neither the merge nor the
  /// wall had it.
  ///
  /// The wall is asked as well as the merge: a restart that is still running
  /// (the offline index answers a delete with one) has already emptied the
  /// merge, and a refresh that keeps the visible cards would then keep the
  /// deleted one too, as a card that opens a title that is gone.
  bool removeDeletedSource(String globalKey) {
    if (isDisposed) return false;
    final merged = _service?.removeDeletedItem(globalKey) ?? false;
    final shown = _snapshot.groups.any((group) => group.sources.any((source) => source.sourceKey == globalKey));
    if (!merged && !shown) return false;
    _snapshot = UnifiedCatalogSnapshot(
      groups: [
        for (final group in _snapshot.groups)
          ?groupWithoutSource(group, globalKey, preferredSourceKeys: _rememberedSourceKeys),
      ],
      initialLoadFailed: _snapshot.initialLoadFailed,
      failedLibraryIds: _snapshot.failedLibraryIds,
      isComplete: _snapshot.isComplete,
    );
    safeNotifyListeners();
    return true;
  }

  /// Re-reads one concrete item and folds it back into whichever group holds
  /// it, without re-paging (I19).
  ///
  /// [fetchItem] does the network call only when a service is running and the
  /// item is actually part of this merge — a lazy supplier rather than a
  /// pre-fetched [MediaItem], so a catalog nobody has opened yet, or one whose
  /// merge never popped this item, costs nothing. Returns whether the update
  /// landed; a caller that gets false has nothing to redraw here and should
  /// fall back to whatever its own surface already does for "unknown to this
  /// provider" (a hero pool, a different projection).
  Future<bool> refreshItem(String globalKey, Future<MediaItem?> Function() fetchItem) async {
    final service = _service;
    final restartId = _restartId;
    if (isDisposed || service == null) return false;
    if (!service.snapshot.groups.any((g) => g.sources.any((s) => s.sourceKey == globalKey))) return false;
    final MediaItem? updated;
    try {
      updated = await fetchItem();
    } catch (e) {
      // A server error is not news about the item: the row stays as it was.
      appLogger.d('UnifiedCatalogProvider: refresh of $globalKey failed', error: e);
      return false;
    }
    if (updated == null || isDisposed || restartId != _restartId) return false;
    final applied = service.applyUpdatedSourceItem(updated);
    if (applied) {
      _snapshot = _preserveOrder ? _inVisibleOrder(service.snapshot) : service.snapshot;
      safeNotifyListeners();
    }
    return applied;
  }

  /// Applies a new sort/filter/kind, replacing the in-flight merge entirely
  /// (hoofdstuk 12.7: abandons every outstanding fetch via generation IDs).
  ///
  /// [librarySelector] narrows which of the eligible libraries take part —
  /// hoofdstuk 10.4's server and library filters. They are executed here, by
  /// leaving a cursor out of the merge, rather than by dropping items after it:
  /// an excluded server is then never asked at all, and — the reason it has to
  /// work this way — a page that fetched enough items for twenty groups still
  /// produces twenty, instead of three plus a hole in the paging count.
  ///
  /// Passing null clears any previous restriction, so "Alle bronnen" is the
  /// absence of a selector rather than a list that has to be kept in step with
  /// the server registry.
  Future<void> setQuery(UnifiedCatalogQuery query, {bool Function(CatalogLibrary library)? librarySelector}) {
    _query = query;
    _librarySelector = librarySelector;
    return _restart();
  }

  /// Bumped by every [_restart]. Two run into each other in the ordinary case: a
  /// library joins, this provider restarts on the query it had, and the screen
  /// answers with the query that fits. Only the newest may load and report.
  int _restartId = 0;

  bool _preserveOrder = false;

  /// A refresh that kept the visible order put a title the merge sorts among
  /// the visible ones at the end instead. Set by [_inVisibleOrder], cleared by
  /// [applyPendingOrder] and by any restart that publishes the merge's order.
  bool _outOfPlace = false;

  /// A screen that opens on this catalog asks for a quiet reload when the
  /// merge is older than [kHomeRefreshOnReturn], the threshold Home uses on
  /// return. Without it a catalog that lives for a whole session (the
  /// profile subtree, days on an Apple TV) never sees a title the server
  /// gained. Keeps the visible cards, reloads only that prefix, and leaves a
  /// title that arrives among them to [applyPendingOrder].
  Future<void> refreshIfStale() {
    if (!isStale) return Future<void>.value();
    return _restart(retainVisible: _snapshot.groups.isNotEmpty);
  }

  /// Whether [refreshIfStale] would reload. A screen checks this first so a
  /// fresh catalog costs it no wait, not even a microtask.
  bool get isStale {
    if (_service == null || isDisposed) return false;
    if (_isLoadingMore || _loadState != UnifiedCatalogLoadState.loaded) return false;
    final loadedAt = _loadedAt;
    return loadedAt == null || _clock().difference(loadedAt) >= kHomeRefreshOnReturn;
  }

  /// Publishes the merge's own order when a title arrived out of place since
  /// the order was last applied, and says whether it did. For a screen that
  /// is opening, never for one on screen: there it would move the cards under
  /// the remote. No request: the merge already holds this order.
  bool applyPendingOrder() {
    final service = _service;
    if (!_outOfPlace || service == null || isDisposed) return false;
    if (_isLoadingMore || _loadState != UnifiedCatalogLoadState.loaded) return false;
    // A library that failed this round is missing from the fresh order. When
    // the retained wall still shows its cards, applying would drop them, so
    // the next open tries again. A library with no card on screen (a server
    // that stays offline) loses nothing and must not hold the order back.
    if (_showsCardsFromFailedLibrary(service)) return false;
    _outOfPlace = false;
    _preserveOrder = false;
    _snapshot = service.snapshot;
    safeNotifyListeners();
    return true;
  }

  /// Whether a card on screen comes from a library that failed this round,
  /// so publishing the fresh order would take it off screen. A source the
  /// service cannot place counts as such a card.
  bool _showsCardsFromFailedLibrary(UnifiedCatalogService service) {
    final failed = service.snapshot.failedLibraryIds;
    if (failed.isEmpty) return false;
    return _snapshot.groups.any(
      (group) => group.sources.any((source) {
        final library = service.libraryOf(source.sourceKey);
        return library == null || failed.contains(library);
      }),
    );
  }

  Future<void> _restart({bool retainVisible = false}) async {
    if (isDisposed) return;
    final previousCount = retainVisible ? _snapshot.groups.length : 0;
    _preserveOrder = retainVisible;
    if (!retainVisible) _outOfPlace = false;
    final restartId = ++_restartId;
    final eligible = _eligibleLibraries();
    _lastSeenLibraryKeys = _libraryKeys(eligible);
    _lastLocalRevision = _localLibrary?.revision;
    _lastReadBoundaryRevision = _localLibrary?.readBoundaryRevision;
    final service = _service;
    if (service == null) {
      _service = UnifiedCatalogService(
        query: _query,
        libraries: eligible,
        clientFor: _multiServer.serverManager.getClient,
        groupsPerPage: _groupsPerPage,
        preferredSourceKeys: () => _rememberedSourceKeys,
        cachedPage: (library, query) => _localLibrary?.page('${library.serverId}:${library.libraryId}', query),
        cachedExternalIds: (server, id) => _localLibrary?.externalIds(server, id),
      );
    } else {
      service.updateQuery(query: _query, libraries: eligible);
    }
    // isInitialLoading must flip true synchronously with this call — a
    // caller checking it right after `ensureStarted()`/`refresh()` (before
    // awaiting) relies on that, matching every other transient-state provider
    // in this codebase. So the preference read, which needs a await, happens
    // after this point rather than before it.
    _snapshot = retainVisible ? UnifiedCatalogSnapshot(groups: _snapshot.groups) : _service!.snapshot;
    _isLoadingMore = retainVisible;
    _loadState = retainVisible ? UnifiedCatalogLoadState.loaded : UnifiedCatalogLoadState.loading;
    safeNotifyListeners();
    try {
      // Re-read on every restart rather than once at construction: the
      // choices keep being made while this provider lives, and a snapshot
      // frozen at construction would never see a later one (I19/tier 4).
      _rememberedSourceKeys = await SourcePreferenceStore.readAllForActiveScope();
      if (isDisposed || restartId != _restartId) return;
      var snapshot = await _service!.loadMore();
      if (isDisposed || restartId != _restartId) return;
      // Rebuild only the already-visible prefix, using the existing bounded
      // rounds. Never fetch a second complete catalog to refresh a viewport.
      // A failed library with cards on screen ends the rebuild: those cards
      // stay and the order waits (see [applyPendingOrder]). One without cards
      // on screen, like a server that stays offline, must not cut it short,
      // or publishing the order would drop the rest of the visible prefix.
      while (retainVisible &&
          snapshot.groups.length < previousCount &&
          !snapshot.isComplete &&
          !_showsCardsFromFailedLibrary(_service!)) {
        final count = snapshot.groups.length;
        snapshot = await _service!.loadMore();
        if (isDisposed || restartId != _restartId) return;
        if (snapshot.groups.length == count) break;
      }
      _snapshot = retainVisible ? _inVisibleOrder(snapshot) : snapshot;
      _isLoadingMore = false;
      _loadState = UnifiedCatalogLoadState.loaded;
      _loadedAt = _clock();
    } catch (_) {
      if (isDisposed || restartId != _restartId) return;
      _isLoadingMore = false;
      if (retainVisible) {
        _snapshot = UnifiedCatalogSnapshot(groups: _snapshot.groups, failedLibraryIds: _lastSeenLibraryKeys);
      }
      // UnifiedCatalogService.loadMore never lets a per-library failure
      // escape — that lands in snapshot.failedLibraryIds instead. This only
      // guards against a genuinely unexpected error, so isInitialLoading
      // never gets stuck true with nothing left to clear it.
      _loadState = UnifiedCatalogLoadState.error;
    }
    safeNotifyListeners();
  }

  List<CatalogLibrary> _eligibleLibraries() {
    final eligible = eligibleLibraries;
    final selector = _librarySelector;
    return selector == null ? eligible : eligible.where(selector).toList();
  }

  Set<String> _libraryKeys(List<CatalogLibrary> libraries) => {
    for (final library in libraries) buildGlobalKey(library.serverId, library.libraryId),
  };

  int? _lastLocalRevision;
  int? _lastReadBoundaryRevision;
  void _onDependenciesChanged() {
    if (isDisposed) return;
    final revision = _localLibrary?.revision;
    final boundary = _localLibrary?.readBoundaryRevision;
    final hardBoundary = boundary != _lastReadBoundaryRevision;
    _lastReadBoundaryRevision = boundary;
    if (hardBoundary || _lastLocalRevision != revision) {
      _lastLocalRevision = revision;
      if (_service != null) {
        final sameLibraries = setEquals(_libraryKeys(_eligibleLibraries()), _lastSeenLibraryKeys);
        appLogger.d(
          'catalog restart reason=${hardBoundary ? 'boundary' : 'revision'} '
          'retainVisible=${!hardBoundary && sameLibraries && _snapshot.groups.isNotEmpty} groups=${_snapshot.groups.length}',
        );
        unawaited(_restart(retainVisible: !hardBoundary && sameLibraries && _snapshot.groups.isNotEmpty));
        return;
      }
    }
    _reconcileEligibleLibraries();
  }

  void _onOnlineServersChanged(Set<String> onlineServerIds) => _reconcileEligibleLibraries();

  void _reconcileEligibleLibraries() {
    if (_service == null) return;
    final eligible = _eligibleLibraries();
    final keys = _libraryKeys(eligible);
    if (setEquals(keys, _lastSeenLibraryKeys)) return;
    appLogger.d('catalog restart reason=libraries retainVisible=false groups=${_snapshot.groups.length}');
    unawaited(_restart());
  }

  @override
  void dispose() {
    _restartId++;
    _snapshot = const UnifiedCatalogSnapshot();
    _isLoadingMore = false;
    _loadState = UnifiedCatalogLoadState.initial;
    _localLibrary?.removeListener(_onDependenciesChanged);
    _libraries.removeListener(_onDependenciesChanged);
    _hiddenLibraries.removeListener(_onDependenciesChanged);
    _multiServer.removeOnlineServersListener(_onOnlineServersChanged);
    // E12/hoofdstuk 22: a profile switch "annuleert requests" — this
    // provider is profile-scoped (its `KeyedSubtree` disposes it on switch),
    // so a page fetch still in flight for the profile the user just left
    // must stop rather than keep running against a server nobody is
    // watching anymore. Aborting is enough; nothing here can land in this
    // object's state again once it is disposed.
    _service?.cancelInFlight();
    super.dispose();
  }
}
