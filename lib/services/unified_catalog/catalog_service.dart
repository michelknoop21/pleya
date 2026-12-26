/// The unified catalog's k-way merge engine (hoofdstuk 12 and 27 fase 3 of
/// docs/tvos-unified-experience.md): pages every participating library in
/// parallel, merges their already-sorted streams into one globally-ordered
/// sequence, and runs that sequence through the same fase-1 identity
/// pipeline (`identity_resolver.dart` / `grouping_service.dart`) every other
/// unified-catalog surface uses (hoofdstuk 4.3), so a duplicate across
/// libraries or servers still counts once.
///
/// Deliberately headless: [UnifiedCatalogService] takes its libraries (via
/// [eligibleCatalogLibraries]) and a client resolver as plain constructor
/// arguments rather than reading `LibrariesProvider`/`MultiServerProvider`
/// itself, so this file's own tests exercise the merge algorithm without a
/// widget tree. Wiring it to the real app providers and layering transient
/// loading state around [loadMore] is `unified_catalog_provider.dart`'s job
/// (also fase 3 — see hoofdstuk 27's own Fase 3 file list; it lives under
/// `ProfileSessionScreen`, profile-scoped like `LibrariesProvider`).
library;

import 'dart:async';
import '../../media/ids.dart';
import '../../media/library_query.dart';
import '../../media/media_backend.dart';
import '../../media/media_item.dart';
import '../../media/media_kind.dart';
import '../../media/media_server_client.dart';
import '../../media/unified/canonical_media_identity.dart';
import '../../media/unified/identity_evidence.dart';
import '../../media/unified/unified_media_group.dart';
import '../../media/unified/unified_media_source.dart';
import '../../utils/app_logger.dart';
import '../../utils/external_ids.dart';
import '../../utils/global_key_utils.dart';
import '../../utils/stored_identity_trust.dart';
import '../pleya_server_client.dart';
import '../../utils/media_server_http_client.dart';
import '../../utils/media_server_timeouts.dart';
import 'grouping_service.dart';
import 'identity_resolver.dart';
import 'source_cursor.dart';
import 'unified_catalog_query.dart';
import 'unified_catalog_snapshot.dart';

Set<String> _noRememberedSources() => const {};

class UnifiedCatalogService {
  /// How long one round waits for a wave of page fetches before returning
  /// with what has settled (E5, hoofdstuk 12.6). Named so a caller that builds
  /// its own service does not have to copy the number to override it.
  static const Duration defaultProgressiveLoadingGrace = Duration(seconds: 2);

  UnifiedCatalogService({
    required UnifiedCatalogQuery query,
    required List<CatalogLibrary> libraries,
    required MediaServerClient? Function(ServerId serverId) clientFor,
    this.pageSize = 50,
    this.groupsPerPage = 20,
    this.maxConcurrentFetches = 4,
    this.maxRawItemsPerLoadMore = 500,
    this.progressiveLoadingGrace = defaultProgressiveLoadingGrace,
    Set<String> Function()? preferredSourceKeys,
    this.cachedPage,
    this.cachedExternalIds,
  }) : _clientFor = clientFor,
       _preferredSourceKeys = preferredSourceKeys ?? _noRememberedSources {
    _reset(query: query, libraries: libraries);
  }

  final MediaServerClient? Function(ServerId serverId) _clientFor;
  final LibraryPage<MediaItem>? Function(CatalogLibrary library, LibraryQuery query)? cachedPage;
  final ExternalIds? Function(String serverId, String targetId)? cachedExternalIds;

  /// External-id lookups shared by every [_recomputeGroups] round of one merge
  /// generation. The resolver's own cache is per call, so without this page N
  /// re-fetched the ids of pages 1..N-1. Cleared in [_reset]; a failed lookup
  /// removes itself so the next round retries it.
  final Map<String, Future<ExternalIds>> _externalIdCache = {};

  /// Per popped item, by [MediaItem.globalKey], what [_recomputeGroups] would
  /// otherwise rebuild from scratch every round: the resolvable facts (title
  /// normalisation is the expensive part) and evidence that came from fetched
  /// ids. Together with [_externalIdCache] this keeps a round's cost to the new
  /// items plus one grouping pass instead of re-resolving the whole history.
  /// Cleared in [_reset]; an item is dropped when [applyUpdatedSourceItem]
  /// replaces it.
  final Map<String, ResolvableItem> _resolvableCache = {};
  final Map<String, IdentityEvidence> _evidenceCache = {};

  /// Per-library page size (hoofdstuk 12.1's per-cursor fetch).
  final int pageSize;

  /// hoofdstuk 12.3: the paging target is a *group* count, not a raw-item
  /// count — duplicates across libraries mean a full page of raw items can
  /// produce fewer cards than that.
  final int groupsPerPage;

  /// hoofdstuk 12.6: bounded concurrent library-page fetches.
  final int maxConcurrentFetches;

  /// E5/hoofdstuk 12.6's bound on how long one [_fillBuffers] wave waits for
  /// every cursor it launched before moving on with whatever has already
  /// settled — distinct from, and much shorter than,
  /// [MediaServerTimeouts.unifiedCatalogLibraryPage], which still governs how
  /// long a single fetch itself is allowed to run. Two seconds is generous
  /// for a healthy server's own page latency and short enough that a
  /// genuinely slow outlier cannot make a scrolling grid visibly stall.
  final Duration progressiveLoadingGrace;

  /// The profile's remembered source choices (hoofdstuk 14.8), as a flat set
  /// of source keys. Passed straight through to [groupUnifiedMediaSources],
  /// where it reaches hoofdstuk 13.2's tier 4 and nothing else — see that
  /// function's own doc.
  ///
  /// A supplier rather than a value because this service outlives any number
  /// of [updateQuery]/[refresh] rounds and its owner re-reads the store on
  /// each restart; a captured set would freeze the choices made before the
  /// first page ever loaded.
  final Set<String> Function() _preferredSourceKeys;

  /// Safety ceiling on how many raw items one [loadMore] call will pop
  /// before returning regardless of whether [groupsPerPage] new groups were
  /// reached — guards against a pathological all-duplicate stream
  /// (hoofdstuk 12.3's own example: twenty items collapsing into far fewer
  /// groups) turning one call into an unbounded loop.
  final int maxRawItemsPerLoadMore;

  UnifiedCatalogQuery _query = const UnifiedCatalogQuery(kind: MediaKind.movie);
  List<UnifiedSourceCursor> _cursors = [];

  /// Every raw item popped off the merge so far, in pop order — the ordered
  /// candidate history [groupUnifiedMediaSources] is a pure, order-preserving
  /// function of (hoofdstuk 11.9's "position of the first candidate"). Never
  /// truncated: re-running the full grouping pass over this list each round
  /// is what lets a late duplicate (hoofdstuk 12.5) merge into a group at its
  /// existing position instead of the caller having to hand-roll incremental
  /// union-find bookkeeping.
  final List<MediaItem> _poppedItems = [];

  /// Items their server deleted since the last reset. Kept as a filter rather
  /// than removed from [_poppedItems]: a regroup in flight pairs evidence with
  /// that list by index.
  final Set<String> _deletedKeys = {};

  /// The library each popped source came from, by its global key. Survives a
  /// reset on purpose: a caller that keeps the previous round's cards on
  /// screen asks about those, and an item never moves to another library.
  final Map<String, String> _libraryOfSource = {};

  /// The library global key [sourceKey] was popped from, or null when this
  /// service never popped it. Not every backend's item names its library, so
  /// this is the only reliable answer.
  String? libraryOf(String sourceKey) => _libraryOfSource[sourceKey];

  List<UnifiedMediaGroup> _groups = [];
  int _generation = 0;

  /// [LibraryQuery.catalogRun]: unique over every catalog in the app, new on
  /// every reset.
  static int _runs = 0;
  int _run = ++_runs;

  /// The [loadMore] round of this generation that has not finished. A reset
  /// lets go of it: that round stops at its own generation check.
  Future<UnifiedCatalogSnapshot>? _runningRound;
  bool _everSucceeded = false;

  UnifiedCatalogQuery get query => _query;

  /// True once no cursor will ever produce another group: every cursor has
  /// fetched everything its server has ([UnifiedSourceCursor.exhausted])
  /// *and* has no buffered item left to pop. A cursor can be exhausted
  /// server-side (its one and only page already arrived) while still holding
  /// several unpopped items — [isComplete] must stay false until those are
  /// actually consumed, or [loadMore]'s own `groupsPerPage` batching would
  /// falsely report completion the moment a large final page lands.
  bool get isComplete => _cursors.every((c) => c.exhausted && !c.hasBufferedItem);

  /// The library set this service currently merges over.
  List<CatalogLibrary> get libraries => [for (final c in _cursors) c.library];

  /// A page fetch is still running somewhere.
  ///
  /// A caller that is about to stop asking needs this to tell two situations
  /// apart that [UnifiedCatalogSnapshot] cannot: a library that answered with
  /// nothing, and one that has not answered yet. Only the first is covered by
  /// [UnifiedCatalogSnapshot.failedLibraryIds], because being slow is not
  /// failing (ROW1i).
  bool get hasPendingFetches => _cursors.any((c) => c.fetchInFlight);

  /// Settled-state snapshot — never mid-flight; the caller owns any
  /// transient `isInitialLoading`/`isLoadingMore` flags around calling
  /// [loadMore].
  UnifiedCatalogSnapshot get snapshot {
    final failedLibraryIds = {
      for (final c in _cursors)
        if (c.lastError != null) c.libraryGlobalKey,
    };
    final initialLoadFailed =
        !_everSucceeded && _groups.isEmpty && _cursors.isNotEmpty && _cursors.every((c) => c.lastError != null);
    return UnifiedCatalogSnapshot(
      groups: List.unmodifiable(_groups),
      initialLoadFailed: initialLoadFailed,
      failedLibraryIds: failedLibraryIds,
      isComplete: isComplete,
    );
  }

  /// Starts a fresh query/library set — a filter, sort or library-set change
  /// (hoofdstuk 12.7). Abandons every outstanding fetch via its
  /// [AbortController] and a bumped generation, so a response for the *old*
  /// query can never land in the new one's state.
  void updateQuery({required UnifiedCatalogQuery query, required List<CatalogLibrary> libraries}) =>
      _reset(query: query, libraries: libraries);

  /// Re-reads one concrete membership's state in place (I19, and every write
  /// that lands on a card the grid is already showing).
  ///
  /// This is the incremental counterpart to [refresh]: identity is untouched,
  /// so no page is refetched, no cursor moves and no group is re-resolved.
  /// [updated] must be a fresh fetch of an item this merge already popped —
  /// matched on `globalKey`, so a stale or foreign item simply finds nothing
  /// and this returns false.
  ///
  /// Both the popped history and the built groups are updated. Missing the
  /// history is the subtle half: [_recomputeGroups] rebuilds every group from
  /// it on the next page, so an update applied only to [_groups] would be
  /// silently reverted the moment the user scrolled.
  bool applyUpdatedSourceItem(MediaItem updated) {
    final key = updated.globalKey;
    var found = false;
    for (var i = 0; i < _poppedItems.length; i++) {
      if (_poppedItems[i].globalKey == key) {
        _poppedItems[i] = updated;
        _resolvableCache.remove(key);
        _evidenceCache.remove(key);
        found = true;
      }
    }
    if (!found) return false;
    final preferred = _preferredSourceKeys();
    _groups = [
      for (final group in _groups)
        group.withUpdatedSourceItem(
          updated,
          preferredSourceKey: group.sources.map((s) => s.sourceKey).where(preferred.contains).firstOrNull,
        ),
    ];
    return true;
  }

  /// Drops [globalKey], deleted on its server, from the built groups and every
  /// later regroup, without refetching a page. False when this merge never
  /// popped it.
  ///
  /// ponytail: the library cursor keeps its offset while the server's list
  /// moved up by one, so per delete one title of that library is missing from
  /// the wall (never shown twice) until the next refresh starts over.
  bool removeDeletedItem(String globalKey) {
    if (!_poppedItems.any((item) => item.globalKey == globalKey)) return false;
    _deletedKeys.add(globalKey);
    final preferred = _preferredSourceKeys();
    _groups = [for (final group in _groups) ?groupWithoutSource(group, globalKey, preferredSourceKeys: preferred)];
    return true;
  }

  /// Aborts every cursor's in-flight fetch without resetting any other
  /// state (E12, hoofdstuk 22's profile-switch contract: "annuleert
  /// requests"). The owner (`UnifiedCatalogProvider.dispose`) calls this
  /// right before this service becomes unreachable, so a page fetch already
  /// in flight for a profile the user just left does not keep running
  /// against a server nobody is looking at anymore.
  ///
  /// Deliberately not [_reset]: that also bumps [_generation] and clears
  /// every cursor, which only matters to a service someone is still going to
  /// call [loadMore] on. This service is being torn down, not restarted —
  /// there is no next call to protect from a stale response, only a live
  /// request to actually stop.
  void cancelInFlight() {
    for (final cursor in _cursors) {
      cursor.inFlight?.abort();
    }
  }

  /// Re-runs the same query from scratch — the sanctioned way to apply a
  /// reorder hoofdstuk 12.5 defers ("na scroll-idle of volgende refresh"): a
  /// full refresh re-derives every group's true sort key from a clean slate
  /// instead of this service trying to reorder already-yielded cards in
  /// place mid-session.
  void refresh({List<CatalogLibrary>? libraries}) => _reset(query: _query, libraries: libraries ?? this.libraries);

  void _reset({required UnifiedCatalogQuery query, required List<CatalogLibrary> libraries}) {
    _generation++;
    _run = ++_runs;
    for (final cursor in _cursors) {
      cursor.inFlight?.abort();
    }
    _query = query;
    _cursors = [for (final library in libraries) UnifiedSourceCursor(library)];
    _runningRound = null;
    _poppedItems.clear();
    _deletedKeys.clear();
    _externalIdCache.clear();
    _resolvableCache.clear();
    _evidenceCache.clear();
    _groups = [];
    _everSucceeded = false;
  }

  /// Advances the merge until [groupsPerPage] new groups have been produced,
  /// every cursor is exhausted, or [maxRawItemsPerLoadMore] is hit. A no-op
  /// once [isComplete].
  ///
  /// A cursor that errors stays blocked for the rest of this call (tracked
  /// as it happens, in `_fillBuffers`'s `failedThisCall`) — without that cap,
  /// a cursor that errors early but still has buffer room left under
  /// [groupsPerPage] would get silently retried again later in the very same
  /// call once the outer loop asks for more, hiding a real failure that this
  /// round should have surfaced in [UnifiedCatalogSnapshot.failedLibraryIds].
  /// A genuine retry still happens — just on the *next* [loadMore] call,
  /// matching hoofdstuk 12.6. A cursor that *succeeds* is never blocked this
  /// way: draining a page into an already-empty buffer must not stop this
  /// same call from asking it for its next page too, or hoofdstuk 12.3's
  /// "keep going until groupsPerPage or exhausted" would give up early
  /// whenever a healthy library needs more than one page to help reach the
  /// target.
  ///
  /// One round at a time per generation: a call while one runs gets that same
  /// round, also when the last page is in and only the ids are still out, which
  /// already reads as [isComplete]. A second one beside it would see a cursor whose page is on its way
  /// as nothing to wait for and pop past it, and would grow [_poppedItems] under
  /// a [_recomputeGroups] that is still waiting for external ids.
  Future<UnifiedCatalogSnapshot> loadMore() {
    final running = _runningRound;
    if (running != null) return running;
    if (isComplete) return Future.value(snapshot);
    final round = _advance();
    _runningRound = round;
    void release() {
      if (identical(_runningRound, round)) _runningRound = null;
    }

    unawaited(round.then<void>((_) => release(), onError: (Object _) => release()));
    return round;
  }

  Future<UnifiedCatalogSnapshot> _advance() async {
    final myGeneration = _generation;
    final groupCountAtStart = _groups.length;
    var poppedThisCall = 0;
    final failedThisCall = <UnifiedSourceCursor>{};

    while (_groups.length < groupCountAtStart + groupsPerPage && poppedThisCall < maxRawItemsPerLoadMore) {
      await _fillBuffers(myGeneration, failedThisCall);
      if (myGeneration != _generation) return snapshot; // superseded by updateQuery/refresh mid-flight

      var poppedThisBatch = 0;
      while (poppedThisBatch < groupsPerPage &&
          poppedThisCall < maxRawItemsPerLoadMore &&
          !_awaitsRefill(failedThisCall) &&
          _cursors.any((c) => c.hasBufferedItem)) {
        _poppedItems.add(_popGlobalSmallestHead());
        poppedThisBatch++;
        poppedThisCall++;
      }

      if (poppedThisBatch == 0) {
        // A page that only held titles without a value, or a sibling that ran
        // dry: every such round moves an offset, marks a cursor exhausted or
        // adds it to the failed set, so this ends. At the concurrency ceiling
        // nothing was launched, and going round without waiting would spin.
        if (_awaitsRefill(failedThisCall)) {
          if (_cursors.any((c) => c.fetchInFlight)) await _awaitPendingFetches(myGeneration, failedThisCall);
          if (myGeneration != _generation) return snapshot;
          continue;
        }
        // Nothing buffered anywhere. [progressiveLoadingGrace] bounds the wait
        // for results that have *already arrived* (E5), and normally that is
        // exactly right: return with what there is, merge the slow library in
        // on a later call. The exception is having produced *nothing at all*,
        // ever — then the caller gets an empty snapshot that is not
        // `isComplete`, and hoofdstuk 29 renders that as the full-page "deze
        // bibliotheek is leeg" over a library that is merely slow. Nothing
        // clears it either: the grid that calls `onLoadMore` is only built
        // once there are groups, and the library set has not changed so no
        // restart follows. So in that one case, wait for the fetch that is
        // still running — being slow is not being empty. E5 is untouched:
        // the moment one item exists to show, this does not wait.
        if (_poppedItems.isEmpty && await _awaitPendingFetches(myGeneration, failedThisCall)) {
          if (myGeneration != _generation) return snapshot;
          continue;
        }
        break; // genuinely nothing left in flight — stuck until a retry
      }

      await _recomputeGroups();
      if (myGeneration != _generation) return snapshot;
    }

    return snapshot;
  }

  /// A cursor can still deliver but holds nothing to compare.
  ///
  /// Popping past it would rank the other libraries against a head that is
  /// simply not here yet, so its next page, which may start lower, would land
  /// behind items that should have come after it. One still in flight past the
  /// grace period does not count: that is the slow outlier E5 refuses to wait
  /// for.
  bool _awaitsRefill(Set<UnifiedSourceCursor> failedThisCall) =>
      _cursors.any((c) => c.isFetchable && !c.hasBufferedItem && !failedThisCall.contains(c));

  /// Launches a bounded wave of fetchable cursors' next pages and waits for
  /// the wave, capped at [progressiveLoadingGrace] (E5, hoofdstuk 12.6: "een
  /// langzame server blokkeert niet de eerste gezonde resultaten").
  ///
  /// Waiting for the *whole* wave — not just the first to answer — is not
  /// negotiable: hoofdstuk 12.2's k-way merge orders items by comparing each
  /// cursor's currently-buffered head, so popping while a same-speed sibling's
  /// buffer is still empty would trivially "win" every comparison for the one
  /// cursor that happens to answer first, silently breaking the "globally
  /// title-ordered stream" guarantee for the ordinary case where every
  /// library answers within the same fraction of a second. [Future.any]
  /// looked like the obvious fix and was tried first; it broke exactly that
  /// guarantee, because two libraries an event loop happens to settle a tick
  /// apart are not "one of them is slow" — E5 is specifically about the
  /// outlier that is *actually* slow.
  ///
  /// [progressiveLoadingGrace] is that distinction, and a bound on this
  /// method's *wait*, not on the request itself:
  /// [MediaServerTimeouts.unifiedCatalogLibraryPage] still governs how long a
  /// single fetch is allowed to run before it is treated as failed. A cursor
  /// still in flight when the grace period elapses is not abandoned — this
  /// returns with whatever settled, [_fetchOnePage] keeps mutating its
  /// `buffer` in the background regardless of whether anything is still
  /// awaiting it, [isFetchable] excludes an in-flight cursor from being asked
  /// again, and the very next [_fillBuffers] call — later in this same
  /// [loadMore], or a follow-up call — pops it exactly like any other
  /// cursor's data once it lands. That is hoofdstuk 12.6's "wordt in-place
  /// gemerged": nothing here treats a late answer as a special case, because
  /// [loadMore]'s existing exhausted/buffered checks already are the merge.
  Future<void> _fillBuffers(int myGeneration, Set<UnifiedSourceCursor> failedThisCall) async {
    final toFetch = _cursors.where((c) => c.isFetchable && !c.hasBufferedItem && !failedThisCall.contains(c)).toList();
    for (var i = 0; i < toFetch.length;) {
      // Room is measured against what is *actually* running, not against the
      // slice this loop is on. The grace period means a wave can be left in
      // flight when the next slice starts, so advancing by a fixed
      // [maxConcurrentFetches] each time let the number of open requests grow
      // with every round — the bound hoofdstuk 12.6 asks for stopped being one.
      final room = maxConcurrentFetches - _cursors.where((c) => c.fetchInFlight).length;
      if (room <= 0) return; // at the ceiling: the rest waits for the next round
      final batch = toFetch.skip(i).take(room).toList();
      i += batch.length;
      final futures = [for (final cursor in batch) cursor.pending = _fetchOnePage(cursor, myGeneration)];
      // `.timeout` bounds only this *wait* — it never cancels the underlying
      // fetches, so a wave that is still running when the grace elapses
      // keeps completing normally in the background.
      await Future.wait(futures).timeout(progressiveLoadingGrace, onTimeout: () => const <void>[]);
      if (myGeneration != _generation) return;
      // A cursor that just failed must not be retried again within this same
      // call — that would silently mask the failure this round should
      // surface in UnifiedCatalogSnapshot.failedLibraryIds; it gets a real
      // retry on the *next* loadMore() call instead (hoofdstuk 12.6). A
      // cursor that succeeded, or is still in flight past the grace period,
      // is deliberately left alone: draining a page into an already-empty
      // buffer must not stop this same call from asking it for its next page
      // too (hoofdstuk 12.3), and a still-running fetch is exactly the case
      // [progressiveLoadingGrace] exists to not wait out.
      for (final cursor in batch) {
        if (!cursor.fetchInFlight && cursor.lastError != null) failedThisCall.add(cursor);
      }
    }
  }

  /// Waits for whatever page fetches are still running, and reports whether
  /// there was anything to wait for.
  ///
  /// Only [loadMore] calls this, and only when the merge has produced nothing
  /// at all this round: an empty catalog and a slow one are indistinguishable
  /// from the buffers alone, and telling them apart is the difference between
  /// a grid that fills in a moment and a permanent empty state. Every fetch is
  /// already bounded by [MediaServerTimeouts.unifiedCatalogLibraryPage], so
  /// this cannot wait longer than one page fetch is allowed to take.
  /// Waits out every page fetch still running, and says whether there was one.
  ///
  /// [loadMore] does this on its own only when a round produced nothing at all,
  /// and that is right for a grid: a slow library merges in on the next
  /// `onLoadMore` or the next restart. A caller that asks exactly once and then
  /// tears the service down has no next round, so this is the seam that lets it
  /// finish the question it started (ROW1i).
  Future<bool> awaitPendingFetches() => _awaitPendingFetches(_generation, <UnifiedSourceCursor>{});

  Future<bool> _awaitPendingFetches(int myGeneration, Set<UnifiedSourceCursor> failedThisCall) async {
    final waited = [
      for (final cursor in _cursors)
        if (cursor.fetchInFlight && cursor.pending != null) cursor,
    ];
    if (waited.isEmpty) return false;
    await Future.wait([for (final cursor in waited) cursor.pending!]);
    if (myGeneration != _generation) return false;
    // The same bookkeeping [_fillBuffers] does after its own wave, and for
    // the same reason: a cursor that has now failed must not be asked again
    // inside this call. Without this the retry would re-ask a library whose
    // page fetch just timed out — a second request for the page still
    // notionally out there, and a failure this round should surface rather
    // than mask.
    for (final cursor in waited) {
      if (!cursor.fetchInFlight && cursor.lastError != null) failedThisCall.add(cursor);
    }
    return true;
  }

  Future<void> _fetchOnePage(UnifiedSourceCursor cursor, int myGeneration) async {
    cursor.fetchInFlight = true;
    final abort = AbortController();
    cursor.inFlight = abort;
    try {
      final client = _clientFor(cursor.library.serverId);
      final libraryQuery = _query.toLibraryQuery(offset: cursor.offset, limit: pageSize).copyWith(catalogRun: _run);
      final localPage = cachedPage?.call(cursor.library, libraryQuery);
      if (client == null && localPage == null) {
        cursor.lastError = StateError('No client for ${cursor.library.serverId}');
        return;
      }
      final page =
          localPage ??
          await client!
              .fetchLibraryPagedContent(
                cursor.library.libraryId,
                query: libraryQuery,
                libraryKind: _query.kind,
                abort: abort,
              )
              .timeout(
                MediaServerTimeouts.unifiedCatalogLibraryPage,
                onTimeout: () {
                  abort.abort(timedOut: true);
                  throw TimeoutException(
                    'Unified catalog page fetch timed out',
                    MediaServerTimeouts.unifiedCatalogLibraryPage,
                  );
                },
              );
      if (myGeneration != _generation) return; // superseded while in flight — discard

      // E8: totalCount is advisory and never the sole authority for
      // exhaustion — it can rise, fall or be briefly inconsistent while a
      // library changes underneath the merge, and a raw `offset >=
      // totalCount` check would let a shrinking total call a still-unfinished
      // library done, or let a growing one keep a genuinely finished library
      // fetching forever. Termination comes from the concrete page protocol
      // instead: an empty page, a short one, or the no-progress guard below
      // catching an offset the backend silently never advanced past.
      final requestedKeys = [for (final item in page.items) item.globalKey];
      final isStalledPage = requestedKeys.isNotEmpty && _sameKeys(requestedKeys, cursor.lastFetchedItemKeys);
      if (isStalledPage) {
        // The backend answered with exactly the same page as last time —
        // the offset it was given had no effect. Nothing here decides that
        // by counting requests; it decides it the moment repetition is
        // actually observed, so a library that pages normally for a million
        // items is never penalised for it.
        appLogger.w(
          'Unified catalog: ${cursor.libraryGlobalKey} returned an unchanged page at offset ${cursor.offset}; '
          'treating the library as exhausted rather than looping.',
        );
        cursor.sourceTotal = page.totalCount;
        cursor.lastError = null;
        cursor.exhausted = true;
        cursor.releaseHeldBack(unifiedCatalogItemComparator(_query));
        _everSucceeded = true;
        return;
      }

      final sortField = _query.sortField;
      cursor.accept(
        sortField == UnifiedCatalogSortField.lastContentAdded
            ? _keepLastContentAddedMonotonic(cursor, page.items)
            : page.items,
        hasSortValue: unifiedCatalogKeyProvesNoValue(sortField, _query.kind, cursor.library.backend)
            ? (item) => unifiedCatalogHasSortValue(item, sortField)
            : null,
        maxHeldBack: maxRawItemsPerLoadMore,
      );
      cursor.offset += page.items.length;
      cursor.sourceTotal = page.totalCount;
      cursor.lastFetchedItemKeys = requestedKeys;
      cursor.lastError = null;
      _everSucceeded = true;
      if (page.items.isEmpty || page.items.length < pageSize) {
        cursor.exhausted = true;
        cursor.releaseHeldBack(unifiedCatalogItemComparator(_query));
      }
    } catch (e, st) {
      if (myGeneration != _generation) return;
      appLogger.d('Unified catalog page fetch failed for ${cursor.libraryGlobalKey}', error: e, stackTrace: st);
      cursor.lastError = e;
    } finally {
      if (myGeneration == _generation) {
        cursor.fetchInFlight = false;
        cursor.inFlight = null;
        cursor.pending = null;
      }
    }
  }

  /// [items] with a Nieuwste aflevering date that never runs against the
  /// library's own order: newest first no date is above the one before it,
  /// oldest first none is below it. A title whose date would is given the
  /// date of the title before it, the latest date consistent with where its
  /// own server put it, as a merge key only: the date a card shows stays the
  /// server's. See [UnifiedSourceCursor.monotonicKey].
  ///
  /// A show without any date (not one episode of its library could be read
  /// in time) says nothing about its last episode, only where its server put
  /// it: it takes the key of the title before it, or at the head of the
  /// library the last place in the sort, so a library whose dates have not
  /// arrived waits below every dated title instead of jumping above them. It
  /// never moves the floor for the titles after it. Anything but a show (a
  /// collection in the row) never moves the floor either: it takes the key
  /// of the title before it, and at the head of the library the key of the
  /// first dated show after it on the page, so it does not hold those shows
  /// back against another server. Only a page without any dated show gives
  /// it the last place.
  List<MediaItem> _keepLastContentAddedMonotonic(UnifiedSourceCursor cursor, List<MediaItem> items) {
    final descending = _query.sortDirection == LibrarySortDirection.descending;
    final sink = descending ? 0 : _latestPossibleKey;
    bool dated(MediaItem item) =>
        item.kind == MediaKind.show && (item.lastContentAddedAt != null || item.lastContentSortKey != null);
    final result = <MediaItem>[];
    for (final (index, item) in items.indexed) {
      final previous = cursor.monotonicKey;
      if (item.kind != MediaKind.show) {
        final next = previous == null ? items.skip(index + 1).where(dated).firstOrNull : null;
        result.add(item.copyWith(lastContentSortKey: previous ?? (next == null ? sink : lastContentMergeKey(next))));
        continue;
      }
      if (!dated(item)) {
        result.add(item.copyWith(lastContentSortKey: previous ?? sink));
        continue;
      }
      final own = lastContentMergeKey(item)!;
      final overtakes = previous != null && (descending ? own > previous : own < previous);
      if (overtakes) {
        result.add(item.copyWith(lastContentSortKey: previous));
      } else {
        cursor.monotonicKey = own;
        result.add(item);
      }
    }
    return result;
  }

  /// 9999-12-31: oldest first, a show without a date at the head of its
  /// library merges after every dated one.
  static const int _latestPossibleKey = 253402300799;

  /// hoofdstuk 12.2's k-way merge step: pop the buffered head that compares
  /// smallest under the query's sort, across every cursor. Ties (same sort
  /// key value on two different libraries) break deterministically on server
  /// id then library id, so two callers merging the same servers always pop
  /// in the same order.
  MediaItem _popGlobalSmallestHead() {
    final compare = unifiedCatalogItemComparator(_query);
    UnifiedSourceCursor? winner;
    for (final cursor in _cursors) {
      if (!cursor.hasBufferedItem) continue;
      if (winner == null) {
        winner = cursor;
        continue;
      }
      final cmp = compare(cursor.head, winner.head);
      if (cmp < 0 || (cmp == 0 && _tieBreak(cursor, winner) < 0)) winner = cursor;
    }
    final item = winner!.popHead();
    _libraryOfSource[item.globalKey] = winner.libraryGlobalKey;
    return item;
  }

  int _tieBreak(UnifiedSourceCursor a, UnifiedSourceCursor b) {
    final serverCmp = a.library.serverId.value.compareTo(b.library.serverId.value);
    if (serverCmp != 0) return serverCmp;
    return a.library.libraryId.compareTo(b.library.libraryId);
  }

  /// Resolves identity evidence for the *entire* popped history and re-runs
  /// [groupUnifiedMediaSources] over it (hoofdstuk 4.3: one identity
  /// pipeline, not a second ad hoc merge; `allowWeakFallback` stays at its
  /// default `true` here — unlike Continue Watching's deliberate opt-out,
  /// the main catalog is exactly the caller hoofdstuk 11.6's title+year
  /// fallback was built for). Re-resolving already-seen items on every round
  /// re-fetches external ids for any item still sitting in a duplicate
  /// bucket — real but bounded waste (only bucket-colliding items cost a
  /// fetch at all, per `identity_resolver.dart`'s own two-phase rule) —
  /// which [_externalIdCache] now makes a one-time cost per item per
  /// generation instead of a per-round one.
  Future<void> _recomputeGroups() async {
    final generation = _generation;
    final resolver = UnifiedIdentityResolver(
      trustStoredIdentity: (item) =>
          canTrustStoredIdentity(item, item.serverId == null ? null : _clientFor(ServerId(item.serverId!))),
      fetchExternalIds: (serverId, targetId) async {
        final currentClient = _clientFor(ServerId(serverId));
        // This callback returns bare ids, without their proof source. Only
        // an explicitly old Pleya server may reuse that legacy cache.
        final recordedItem = _resolvableCache[buildGlobalKey(ServerId(serverId), targetId)]?.item;
        final isPleyaSource =
            currentClient is PleyaServerClient ||
            recordedItem?.backend == MediaBackend.pleyaServer ||
            _cursors.any(
              (cursor) =>
                  cursor.library.serverId.value == serverId && cursor.library.backend == MediaBackend.pleyaServer,
            );
        final canReuseBareIds =
            !isPleyaSource || (currentClient is PleyaServerClient && currentClient.usesLegacyExternalIdentity);
        if (!canReuseBareIds) _externalIdCache.remove('$serverId:$targetId');
        final cached = canReuseBareIds ? cachedExternalIds?.call(serverId, targetId) : null;
        if (cached != null) return cached;
        final key = '$serverId:$targetId';
        final cache = _externalIdCache;
        final future = cache.putIfAbsent(key, () {
          final client = _clientFor(ServerId(serverId));
          if (client == null) return Future<ExternalIds>.error(StateError('No client for server $serverId'));
          return client.fetchExternalIds(targetId);
        });
        // Only this generation's own failed entry is dropped: after a reset the
        // key may already hold the next generation's future.
        return future.catchError((Object error) {
          if (identical(cache[key], future)) cache.remove(key);
          throw error;
        });
      },
    );
    final resolvables = [
      for (final item in _poppedItems)
        _resolvableCache.putIfAbsent(
          item.globalKey,
          () => ResolvableItem(
            item: item,
            identity: canonicalIdentityOf(item),
            scope: _scopeOf(item),
            externalIdTarget: _externalIdTargetFor(item),
          ),
        ),
    ];
    final evidence = await resolver.resolveEvidence(
      resolvables,
      known: (i) => _evidenceCache[resolvables[i].item.globalKey],
      // A reset while the fetches ran must not leak this generation's evidence,
      // and neither may an update that replaced the item meanwhile: its
      // resolvable is gone from the cache, so evidence derived from the old
      // item is dropped instead of stored.
      onResolved: (i, resolved) {
        final key = resolvables[i].item.globalKey;
        if (generation == _generation && identical(_resolvableCache[key], resolvables[i])) {
          _evidenceCache[key] = resolved;
        }
      },
    );
    // A reset while the ids were out: [_poppedItems] is another merge's now, and
    // [evidence] belongs to the list this round started from.
    if (generation != _generation) return;

    final candidates = <GroupingCandidate>[];
    for (var i = 0; i < _poppedItems.length; i++) {
      final item = _poppedItems[i];
      if (_deletedKeys.contains(item.globalKey)) continue;
      final serverId = item.serverId;
      // UnifiedMediaSource.fromItem requires a resolvable server id — never
      // expected from a real library-page mapper, but a group is
      // unrenderable without one (no playable route, no globalKey), so this
      // can only be dropped with a warning rather than passed through as its
      // own card (unlike _deduplicateContinueWatching's equivalent guard,
      // whose output is a bare MediaItem list that *can* represent one).
      if (serverId == null || serverId.isEmpty) {
        appLogger.w('Unified catalog: dropping item ${item.id} with no resolvable serverId');
        continue;
      }
      candidates.add(GroupingCandidate(source: UnifiedMediaSource.fromItem(item), evidence: evidence[i]));
    }
    _groups = groupUnifiedMediaSources(candidates, preferredSourceKeys: _preferredSourceKeys());
  }

  /// Whether [a] and [b] name exactly the same items in the same order —
  /// E8's no-progress guard. Order matters: a backend that is genuinely
  /// paging returns a *different slice*, not a re-shuffled one, so comparing
  /// order as well as membership keeps a coincidental content overlap between
  /// two real, different pages from ever reading as a stall.
  bool _sameKeys(List<String> a, List<String>? b) {
    if (b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  String _scopeOf(MediaItem item) => (canonicalIdentityOf(item) ?? CanonicalMediaIdentity.opaque()).granularity.name;

  ExternalIdTarget? _externalIdTargetFor(MediaItem item) {
    final serverId = item.serverId;
    if (serverId == null || serverId.isEmpty) return null;
    return (serverId: serverId, targetId: item.id);
  }
}
