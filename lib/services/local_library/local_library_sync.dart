import 'package:flutter/foundation.dart' show VoidCallback;

import 'dart:async' show TimeoutException;

import '../../exceptions/identity_lookup_exceptions.dart';
import '../../exceptions/media_server_exceptions.dart';
import '../../media/library_query.dart';
import '../../media/media_item.dart';
import '../../media/media_kind.dart';
import '../../media/media_library.dart';
import '../../utils/external_ids.dart';
import '../../media/media_server_client.dart';
import '../../media/unified/carried_external_ids.dart';
import '../jellyfin_client.dart';
import '../plex_client.dart';
import '../pleya_server_client.dart';
import '../local_folder_client.dart';
import 'index_row.dart';
import 'local_library_store.dart';
import 'scan_diagnostics.dart';
import '../download_artwork_helpers.dart';
import 'bounded.dart';
import 'local_library_sync_types.dart';

export 'local_library_sync_types.dart';

/// One bounded, resumable scan. It never treats failure as an empty library.
/// Partial checkpoints merge; only a fully enumerated hierarchy can replace.
class LocalLibrarySync {
  LocalLibrarySync({
    required this.store,
    this.pageSize = 100,
    this.checkpointEvery = const Duration(seconds: 30),
    this.rootConcurrency = defaultRootConcurrency,
    this.mayContinue,
    this.posterLoader,
    this.posterRevalidator,
    DateTime Function()? clock,
    this.onProgress,
    this.onCheckpoint,
    ScanStats? stats,
  }) : clock = clock ?? DateTime.now,
       stats = stats ?? ScanStats();
  final ScanStats stats;
  final DateTime Function() clock;
  final LocalPosterRevalidator? posterRevalidator;
  final LocalLibraryStore store;
  final int pageSize;

  /// A checkpoint rewrites the whole library file, so a count of rows alone
  /// would make a scan quadratic: an unchanged library walks hundreds of rows
  /// a second, and on a 34 MB library the scan spent 57% of its time rewriting.
  /// A scan that stops loses at most this much progress.
  final Duration checkpointEvery;

  /// Root titles scanned at once, each with its subtree in order; lower it on slow hardware.
  final int rootConcurrency;
  static const defaultRootConcurrency = 4;

  /// Four at once on the Apple TV dropped 5% of the frames while scrolling Alle
  /// films during a scan (build 457), against 2% with one at a time (build 455).
  static const appleTvRootConcurrency = 2;
  final Future<bool> Function()? mayContinue;
  final LocalPosterLoader? posterLoader;
  final void Function(int done, String title)? onProgress;
  final VoidCallback? onCheckpoint;

  static List<MediaKind> _rootKinds(MediaLibrary library) => switch (library.kind) {
    MediaKind.movie => [MediaKind.movie],
    MediaKind.show => [MediaKind.show],
    _ => [MediaKind.movie, MediaKind.show],
  };

  /// The most recently added root title of each kind, one item per request.
  /// A library's own `updatedAt` does not move on any backend when a title is
  /// added, so this is what tells a recently scanned library it is behind.
  static Future<Set<String>> newestRootKeys(MediaLibrary library, MediaServerClient client) async {
    // A folder listing has no cheap newest-first answer; it costs a full walk.
    if (client is LocalFolderClient) return const {};
    final keys = <String>{};
    for (final kind in _rootKinds(library)) {
      final query = LibraryQuery(
        kind: kind,
        limit: 1,
        sort: const LibrarySort(field: 'addedAt', direction: LibrarySortDirection.descending),
      );
      // Plex the way the scan asks it: the paged call adds collections, which
      // the scan never stores, so a new collection would look like a new title.
      final page = client is PlexClient
          ? await client.fetchLibraryContent(library.id, query)
          : await client.fetchLibraryPagedContent(library.id, query: query, libraryKind: kind);
      final newest = page.items.firstOrNull?.globalKey;
      if (newest != null) keys.add(newest);
    }
    return keys;
  }

  Future<void> syncLibrary(MediaLibrary library, MediaServerClient client, {bool Function()? isCurrent}) async {
    bool valid() => (isCurrent?.call() ?? true) && !client.isOfflineMode;
    Future<void> check() async {
      if (!valid() || !(await mayContinue?.call() ?? true) || !valid()) throw LocalLibraryPaused();
    }

    final previous = {for (final i in store.libraryItems(library.globalKey)) i.globalKey: i};
    final next = <String, MediaItem>{};
    var done = 0;
    var checkpointDone = 0;
    final sinceCheckpoint = Stopwatch()..start();
    if (client is LocalFolderClient) client.invalidateScanCache();

    Future<LibraryPage<MediaItem>> rootPage(MediaKind kind, int offset, int limit) {
      final query = LibraryQuery(
        kind: kind,
        offset: offset,
        limit: limit,
        sort: const LibrarySort(field: 'title', direction: LibrarySortDirection.ascending),
      );
      stats.root++;
      return switch (client) {
        PlexClient() => client.fetchLibraryContent(library.id, query, requireTotalCount: true),
        JellyfinClient() => client.fetchLibraryPagedContent(
          library.id,
          query: query,
          libraryKind: kind,
          requireTotalCount: true,
        ),
        PleyaServerClient() => client.fetchLibraryPagedContent(
          library.id,
          query: query,
          libraryKind: kind,
          strictSnapshot: true,
        ),
        _ => client.fetchLibraryPagedContent(library.id, query: query, libraryKind: kind),
      };
    }

    // Titles left out of `next` with no stored row to keep in their place.
    var skipped = 0;

    /// Whether the title has a row in [out] afterwards.
    Future<bool> keep(MediaItem candidate, Map<String, MediaItem> out) async {
      await check();
      final old = previous[candidate.globalKey];
      // Retain full descriptive fields, but use fresh per-user watch state.
      final retained = old?.copyWith(
        viewCount: candidate.viewCount,
        viewOffsetMs: candidate.viewOffsetMs,
        // The pair moves together: a fresh watched count next to an old total
        // turns a finished series unwatched. A list without totals keeps the old.
        leafCount: candidate.leafCount ?? old.leafCount,
        viewedLeafCount: candidate.viewedLeafCount,
        lastViewedAt: candidate.lastViewedAt,
      );
      MediaItem? detail;
      if (old != null &&
          candidate.updatedAt != null &&
          candidate.updatedAt == old.updatedAt &&
          candidate.thumbPath == old.thumbPath &&
          candidate.title == old.title &&
          candidate.year == old.year) {
        detail = retained!;
      } else if (candidate.kind == MediaKind.season || candidate.kind == MediaKind.episode) {
        // The index keeps a season or episode as a list row (DEC-196), so the
        // list answer is all it needs: a detail read per episode was most of
        // the requests of a series scan.
        detail = candidate;
      } else if (client is PleyaServerClient) {
        // Pleya Server sends no updatedAt, and needs none here: a list row
        // carries the same fields as a detail row (hydrateRead in
        // store_read.go) except auxiliary-only versions, which the list leaves
        // out, and the client adds the ancestor names per page, so the
        // candidate is fresh. That holds for a title new on this scan as much
        // as for a stored one: asking anyway cost one request per title, 6698
        // on a first Series scan.
        detail = candidate;
      } else {
        try {
          stats.detail++;
          detail = await client.fetchItem(candidate.id).timeout(const Duration(seconds: 20));
        } on TimeoutException {
          detail = null;
        } on MediaServerHttpException {
          detail = null;
        }
        if (detail == null) {
          // One slow or failing title must not abort the whole scan, which then
          // restarted from zero and never completed. No answer counts the same:
          // Pleya Server and Jellyfin return null for a failed detail call, not
          // only for a gone title. Keep the stored row (its stale updatedAt makes
          // the next scan ask again) or leave the title for the next scan, which
          // then also leaves the library incomplete.
          await check();
          if (retained != null) {
            out[retained.globalKey] = retained;
          } else {
            skipped++;
          }
          done++;
          onProgress?.call(done, candidate.displayTitle);
          return retained != null;
        }
      }
      await check();
      final item = detail.copyWith(
        serverId: library.serverId,
        serverName: library.serverName,
        libraryId: library.id,
        libraryTitle: library.title,
        parentId: detail.parentId ?? candidate.parentId,
        grandparentId: detail.grandparentId ?? candidate.grandparentId,
      );
      // Preserve strong cross-server identity for offline grouping. The list
      // answer usually carried the numbers already (Plex `includeGuids`,
      // Jellyfin `ProviderIds`, Pleya `external_ids`); only without them is
      // the server asked per title.
      ExternalIds? ids;
      // Whether the stored answer may be trusted as final. Only a Pleya Server
      // that knows the field says so; the others keep the behaviour they had.
      var authoritative = false;
      String? identitySource = client is PleyaServerClient ? client.externalIdentitySource : null;
      // A Pleya row whose stored answer was not final (written by an older build,
      // or by a server that predates the field) is asked again, also when the
      // rest of the row was retained unchanged.
      final storedFinal =
          client is! PleyaServerClient ||
          (item.raw?['pleyaLocalExternalIdsFinal'] == true && client.canUseStoredExternalIds(item));
      // Numbers the fresh list answer carries always win: a retained row keeps
      // its old stored answer, which predates a match the server made since.
      final allowLegacy =
          client is PleyaServerClient &&
          !client.wireCapabilities.appliedExternalIdentity &&
          client.identityCapabilitiesKnown;
      final fresh = externalIdsCarriedBy(candidate, allowLegacyPleya: allowLegacy);
      if (fresh != null) {
        ids = fresh;
        authoritative = true;
        if (client is PleyaServerClient) identitySource = candidate.raw?[pleyaExternalIdsSourceKey] as String?;
      } else if ((item.kind == MediaKind.movie || item.kind == MediaKind.show) &&
          (client is PleyaServerClient || item.raw?['pleyaLocalExternalIds'] == null || !storedFinal)) {
        final listed = client is PleyaServerClient ? null : externalIdsCarriedBy(item);
        if (listed != null) {
          ids = listed;
          authoritative = true;
        } else {
          try {
            stats.extIds++;
            if (client is PleyaServerClient) {
              final answer = await client.fetchExternalIdsDetailed(item.id).timeout(const Duration(seconds: 20));
              ids = answer.ids;
              authoritative = answer.authoritative;
              identitySource = answer.source;
            } else {
              ids = await client.fetchExternalIds(item.id).timeout(const Duration(seconds: 20));
            }
          } on MediaServerHttpException {
            // Plex used to answer a failed lookup with no ids. Keep that here: one
            // flaky includeGuids call must not fail the whole library scan.
            ids = null;
          } on IdentityLookupException {
            // The server did not answer (offline, 429, 503, a broken body). The row
            // is kept with no stored answer, which readers treat as unknown rather
            // than as "no numbers", so the next scan or lookup asks again.
            ids = null;
          } on TimeoutException {
            ids = null;
          }
          await check();
        }
      }
      final identityRaw = client is PleyaServerClient ? <String, dynamic>{...?item.raw, ...?candidate.raw} : item.raw;
      if (client is PleyaServerClient) {
        identityRaw?.remove('pleyaLocalExternalIds');
        identityRaw?.remove('pleyaLocalExternalIdsFinal');
        identityRaw?.remove(pleyaExternalIdsRawKey);
        if (fresh != null) identityRaw?[pleyaExternalIdsRawKey] = fresh.toJson();
      }
      out[item.globalKey] = indexRow(
        ids == null
            ? item.copyWith(raw: identityRaw)
            : item.copyWith(
                raw: {
                  ...?identityRaw,
                  'pleyaLocalExternalIds': ids.toJson(),
                  if (client is PleyaServerClient) ...{
                    'pleyaLocalExternalIdsFinal': authoritative,
                    pleyaExternalIdsSourceKey: identitySource ?? 'unknown',
                    if (authoritative) pleyaExternalIdsRawKey: ids.toJson(),
                  },
                },
              ),
      );
      done++;
      onProgress?.call(done, item.displayTitle);
      return true;
    }

    late Future<void> Function(MediaItem, Map<String, MediaItem>, Set<String>) scanChildren;
    // Each root task fills its own buffer, merged into `next` in page order, so rows keep
    // the order of a sequential scan. A checkpoint also saves the buffers in flight.
    final inFlight = <Map<String, MediaItem>>[];
    Future<void> scan(
      Future<LibraryPage<MediaItem>> Function(int, int) fetch, {
      MediaKind? kind,
      (Map<String, MediaItem>, Set<String>)? task,
    }) async {
      var offset = 0;
      int? total;
      final seen = <String>{};
      String? first;
      var pages = 0;
      while (true) {
        pages++;
        await check();
        final page = await fetch(offset, pageSize).timeout(const Duration(seconds: 20));
        await check();
        total ??= page.totalCount;
        if (page.totalCount != total || page.totalCount < 0 || page.items.length > pageSize) {
          throw StateError('Library changed or returned an unverified page; keep previous snapshot');
        }
        final bound = <MediaItem>[];
        for (final item in page.items) {
          if (!seen.add(item.globalKey)) throw StateError('Library pagination did not advance');
          if (kind != null && item.kind != kind) throw StateError('Library returned a different media kind');
          first ??= item.globalKey;
          bound.add(
            item.copyWith(
              serverId: library.serverId,
              serverName: library.serverName,
              libraryId: library.id,
              libraryTitle: library.title,
            ),
          );
        }
        Future<void> run(int i, Map<String, MediaItem> out, Set<String> ancestors) async {
          // Children of a dropped show or season would be rows without a parent.
          if (await keep(bound[i], out) && (bound[i].kind == MediaKind.show || bound[i].kind == MediaKind.season)) {
            await scanChildren(page.items[i], out, ancestors);
          }
        }

        if (task != null) {
          for (var i = 0; i < bound.length; i++) {
            await run(i, task.$1, task.$2);
          }
        } else {
          final buffers = [for (final _ in bound) <String, MediaItem>{}];
          inFlight.addAll(buffers);
          await bounded(rootConcurrency, bound.length, (i) => run(i, buffers[i], <String>{}));
          inFlight.clear();
          buffers.forEach(next.addAll);
        }
        if (done - checkpointDone >= pageSize && sinceCheckpoint.elapsed >= checkpointEvery) {
          // Claim the window before the save: nested scans of several root
          // tasks reach this line together, and only the first may save.
          checkpointDone = done;
          sinceCheckpoint.reset();
          final watch = Stopwatch()..start();
          final rows = {...next, for (final buffer in inFlight) ...buffer};
          await store.saveLibrary(library, rows.values.toList(), complete: false, isCurrent: valid);
          stats
            ..checkpoints += 1
            ..checkpointMs += watch.elapsedMilliseconds;
          if (valid()) onCheckpoint?.call();
        }
        offset += page.items.length;
        if (page.items.length < pageSize || offset >= total) break;
      }
      if (seen.length != total) throw StateError('Incomplete library scan');
      // One page is one server answer and cannot drift. Rechecking it cost a
      // second request for every show and season.
      if (pages == 1) return;
      // Recheck the head/count after enumeration. A drifting scan never prunes.
      final head = await fetch(0, 1).timeout(const Duration(seconds: 20));
      await check();
      if (head.totalCount != total || head.items.firstOrNull?.globalKey != first) {
        throw StateError('Library changed during scan');
      }
    }

    // Local mutually-recursive functions use this closure so every parent is
    // paged and verified independently, including empty seasons.
    scanChildren = (MediaItem parent, Map<String, MediaItem> out, Set<String> ancestors) async {
      if (!ancestors.add(parent.globalKey)) throw StateError('Cyclic library hierarchy');
      try {
        await scan((offset, size) async {
          stats.children++;
          final page = await switch (client) {
            PleyaServerClient() => client.fetchChildrenPage(parent.id, start: offset, size: size, strictSnapshot: true),
            PlexClient() => client.fetchChildrenPage(parent.id, start: offset, size: size, requireTotalCount: true),
            JellyfinClient() => client.fetchChildrenPage(parent.id, start: offset, size: size, requireTotalCount: true),
            _ => client.fetchChildrenPage(parent.id, start: offset, size: size),
          };
          return page.copyWith(
            items: [
              for (final child in page.items)
                child.copyWith(
                  parentId: child.parentId ?? parent.id,
                  grandparentId: child.grandparentId ?? (parent.kind == MediaKind.season ? parent.parentId : null),
                  parentIndex: child.parentIndex ?? (parent.kind == MediaKind.season ? parent.index : null),
                ),
            ],
          );
        }, task: (out, ancestors));
      } finally {
        ancestors.remove(parent.globalKey);
      }
    };
    {
      final kinds = _rootKinds(library);
      for (final kind in kinds) {
        await scan((offset, size) => rootPage(kind, offset, size), kind: kind);
      }
      await check();
      if (client is LocalFolderClient && client.hasIncompleteScan) throw StateError('Folder scan is incomplete');
      // The enumeration proved membership either way, so the rows are replaced
      // and titles deleted on the server go. A skipped title had no stored row,
      // so nothing stored is lost; but a complete save would let the catalog
      // serve the library without it. A partial save leaves a first scan
      // incomplete, so the catalog keeps reading the server. A library that
      // was complete stays complete without the new title until a later scan
      // gets its detail.
      final watch = Stopwatch()..start();
      await store.saveLibrary(
        library,
        next.values.toList(),
        complete: skipped == 0,
        partial: skipped > 0,
        isCurrent: valid,
      );
      stats.saveMs += watch.elapsedMilliseconds;
      if (posterLoader != null || posterRevalidator != null) {
        await syncPosters(next.values, (_) => client, isCurrent: valid);
      }
      if (skipped > 0) throw LocalLibraryPartialScan(skipped);
    }
  }

  /// Pilot ceiling, not an optimal device/network budget. Sequential IO keeps
  /// at most one response body in memory (below the proposed concurrency 3).
  /// Select bounded references only; never gather the poster catalog or bytes.
  Future<void> syncPosters(
    Iterable<MediaItem> items,
    MediaServerClient? Function(String) clientFor, {
    required bool Function() isCurrent,
  }) async {
    final now = clock().toUtc();
    bool valid() => isCurrent();
    Future<void> check() async {
      if (!valid() || !(await mayContinue?.call() ?? true) || !valid()) throw LocalLibraryPaused();
    }

    await check();
    const interval = Duration(minutes: 10);
    final budget = store.posterBudget(now);
    if (budget.total >= 60) return;
    String key(MediaItem i) => '${i.serverId}|${artworkStorageKey(i.thumbPath!)}';
    // One pass reads each title's freshness once, then the eligible titles are
    // sorted once, oldest attempt first. Inserting into a sorted list per title
    // read the freshness again for every comparison: 1.4 million reads for
    // 5000 titles.
    final eligible = <String, (MediaItem, DateTime)>{};
    for (final item in items) {
      // The index keeps no episode stills (DEC-196).
      if (item.kind == MediaKind.episode) continue;
      if (item.serverId == null || item.thumbPath == null || item.thumbPath!.isEmpty) continue;
      final k = key(item);
      if (eligible.containsKey(k)) continue;
      final last = store.posterAttempted(item.serverId!, item.thumbPath!) ?? DateTime.utc(1970);
      if (now.difference(last) < interval) continue;
      final retry = DateTime.tryParse(store.posterFreshness(item.serverId!, item.thumbPath!)['retry'] as String? ?? '');
      if (retry != null && now.isBefore(retry)) continue;
      eligible[k] = (item, last);
    }
    final ordered = eligible.entries.toList()
      ..sort((a, b) {
        final order = a.value.$2.compareTo(b.value.$2);
        return order == 0 ? a.key.compareTo(b.key) : order;
      });
    final oldest = [for (final e in ordered.take(60)) e.value.$1];
    final priority = [
      for (final e in ordered)
        if (store.posterIsPriority(e.value.$1.serverId!, e.value.$1.thumbPath!)) e.value.$1,
    ];
    final selected = <MediaItem>[...priority.take(20 - budget.priority)];
    final priorityKeys = selected.map(key).toSet();
    selected.addAll(oldest.where((i) => !priorityKeys.contains(key(i))).take(40 - (budget.total - budget.priority)));
    for (final item in selected.take(60 - budget.total)) {
      await check();
      final client = clientFor(item.serverId!);
      if (client == null || client.isOfflineMode) continue;
      final path = item.thumbPath!;
      final state = store.posterFreshness(item.serverId!, path);
      state['attempted'] = clock().toUtc().toIso8601String();
      store.reservePosterAttempt(clock().toUtc(), priority: priorityKeys.contains(key(item)));
      // Reserve before IO so restart/interruption cannot replay a whole round.
      await store.savePosterFreshness(item.serverId!, path, state, isCurrent: valid);
      await check();
      try {
        final hasFile = store.posterPath(item.serverId!, path) != null;
        stats.posters++;
        final result = posterRevalidator != null
            ? await posterRevalidator!(client, item, hasFile ? state : {})
            : LocalPosterResult(
                bytes: await posterLoader!(client, item).timeout(const Duration(seconds: 30)),
                variant: path,
              );
        await check();
        if (client.isOfflineMode) throw LocalLibraryPaused();
        if (result.bytes == null && store.posterPath(item.serverId!, path) == null)
          throw StateError('304 without local bytes');
        if (result.bytes != null) await store.savePoster(item.serverId!, path, result.bytes!, isCurrent: valid);
        await check();
        state.addAll({
          'variant': result.variant,
          'etag': result.etag,
          'lastModified': result.lastModified,
          'validated': now.toIso8601String(),
          'failures': 0,
          'retry': null,
        });
        await store.savePosterFreshness(item.serverId!, path, state, isCurrent: valid);
      } on LocalLibraryPaused {
        rethrow;
      } catch (_) {
        await check();
        final failures = ((state['failures'] as int? ?? 0) + 1).clamp(1, 5);
        state['failures'] = failures;
        state['retry'] = now.add(Duration(minutes: 10 * (1 << (failures - 1)))).toIso8601String();
        await store.savePosterFreshness(item.serverId!, path, state, isCurrent: valid);
        // A failed poster never replaces valid bytes or fails metadata sync.
      }
    }
  }
}
