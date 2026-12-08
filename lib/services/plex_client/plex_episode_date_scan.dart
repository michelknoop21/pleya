/// The date each Plex show last got an episode, read from its library's own
/// episode stream.
///
/// Plex sorts a show library on `episode.addedAt` (Nieuwste aflevering) but
/// sends no such date on the show, and the unified merge needs one to place a
/// Plex series against a Jellyfin one. A server-wide recently-added list
/// cannot give it: below its window every bound misorders in one direction.
/// The library's episodes newest first can: a show's first episode in that
/// stream is its newest, and Plex's own show order is the order in which the
/// shows first appear there. So the stream is read only as far as the shows
/// on the page being dated need, page by page, up to [PlexEpisodeDateScan.cap]
/// episodes.
library;

import 'dart:async';

import '../../media/media_item.dart';
import '../../media/media_kind.dart';
import '../../utils/app_logger.dart';
import '../../utils/media_server_http_client.dart';

/// One page of the episode stream: `/library/sections/{id}/all?type=4`
/// newest first, from [start], [size] episodes at most, with the stream's
/// length when the server sent it.
typedef PlexEpisodePageReader =
    Future<({List<MediaItem> items, int? total})> Function(int start, int size, AbortController? abort);

/// The episode stream of one library, read lazily for one catalog run.
///
/// Calls run one after another, so two pages of the same library never read
/// the same stretch twice.
class PlexEpisodeDateScan {
  PlexEpisodeDateScan(this._readPage, {this.pageSize = 300, this.cap = 3000});

  final PlexEpisodePageReader _readPage;
  final int pageSize;

  /// The most episodes read for one library in one run. A show not reached by
  /// then gets [bound] as its merge key.
  final int cap;

  final Map<String, int> _latest = {};
  int _read = 0;
  int? _lastAddedAt;
  bool _exhausted = false;
  bool _cancelled = false;
  Future<void> _queue = Future.value();

  /// How long ago the scan started.
  final Stopwatch age = Stopwatch()..start();

  /// The abort of the first page that started the scan. A first page asked
  /// again after that one timed out carries on with this scan.
  AbortController? firstPageAbort;

  /// The newest episode of [showId] seen so far.
  int? latestOf(String showId) => _latest[showId];

  /// For a show not met so far: the date of the last episode read. The
  /// stream is newest first, so its own newest episode is no later than
  /// that. Null while no episode was read.
  int? get bound => _lastAddedAt;

  /// Stops reading after the read in flight: a newer scan took over.
  void cancel() => _cancelled = true;

  /// Reads on until every show in [showIds] is dated, the stream ends, the
  /// cap is reached or the scan is cancelled. A failing read is thrown; the
  /// next call carries on where this one stopped, with what it already read.
  Future<void> dateShows(Iterable<String> showIds, {AbortController? abort}) {
    final wanted = showIds.toSet();
    final run = _queue.then((_) => _readUntilDated(wanted, abort));
    _queue = run.catchError((Object _) {});
    return run;
  }

  Future<void> _readUntilDated(Set<String> wanted, AbortController? abort) async {
    while (!_cancelled && !_exhausted && _read < cap && !wanted.every(_latest.containsKey)) {
      final size = pageSize < cap - _read ? pageSize : cap - _read;
      final page = await _readPage(_read, size, abort);
      for (final episode in page.items) {
        final show = episode.grandparentId;
        final addedAt = episode.addedAt;
        if (addedAt != null) _lastAddedAt = addedAt;
        if (show == null || show.isEmpty || addedAt == null) continue;
        _latest.putIfAbsent(show, () => addedAt);
      }
      _read += page.items.length;
      final total = page.total;
      if (page.items.isEmpty || (total != null ? _read >= total : page.items.length < size)) _exhausted = true;
    }
  }
}

/// The episode scans of one Plex server, one per library, for the catalog run
/// that reads it.
class PlexEpisodeDateScans {
  PlexEpisodeDateScans(
    this._readerFor, {
    this.budget = const Duration(seconds: 6),
    this.pageDeadline = const Duration(seconds: 9),
    this.reuseWindow = const Duration(seconds: 30),
    this.pageSize = 300,
    this.cap = 3000,
  });

  final PlexEpisodePageReader Function(String libraryId) _readerFor;

  /// The most time one page waits for its dates. The catalog gives a page
  /// ten seconds in all; what is not dated by then goes out without a date
  /// and the scan reads on for the next page.
  final Duration budget;

  /// The time a page may take in all, its own fetch included, so the dates
  /// never push it past the catalog's ten seconds.
  final Duration pageDeadline;

  /// How long a first page that timed out may still carry on with its scan.
  /// Later, the dates may be stale and the scan starts over.
  final Duration reuseWindow;
  final int pageSize;
  final int cap;

  final Map<String, PlexEpisodeDateScan> _scans = {};

  /// [items] of page [offset] of library [libraryId] with `lastContentAddedAt`
  /// read from the library's episode stream.
  ///
  /// A show the scan reached gets its exact date. A show it did not reach
  /// (cap, failed read or out of time) gets no date, and as merge key
  /// (`lastContentSortKey`, never shown) the date of the last episode read:
  /// its own newest episode is no later than that. Only while not one episode
  /// was read does a show go out without either; the merge then places it
  /// below every dated title.
  ///
  /// [elapsed] is the time the page fetch already took; the dates get what is
  /// left of [pageDeadline], and [budget] at most.
  ///
  /// The first page of a catalog starts a new scan, unless the previous first
  /// page timed out less than [reuseWindow] ago: then it carries on with that
  /// one. A later page without a scan in this run gets no dates rather than a
  /// read from the top.
  Future<List<MediaItem>> date(
    String libraryId,
    List<MediaItem> items, {
    required int offset,
    AbortController? abort,
    Duration elapsed = Duration.zero,
  }) async {
    final existing = _scans[libraryId];
    final PlexEpisodeDateScan scan;
    if (offset == 0) {
      final previous = existing?.firstPageAbort;
      final carryOn =
          existing != null &&
          previous != null &&
          previous.isAborted &&
          previous.timedOut &&
          existing.age.elapsed < reuseWindow;
      if (carryOn) {
        scan = existing;
      } else {
        existing?.cancel();
        scan = _scans[libraryId] = PlexEpisodeDateScan(_readerFor(libraryId), pageSize: pageSize, cap: cap);
      }
      scan.firstPageAbort = abort;
    } else if (existing == null) {
      return items;
    } else {
      scan = existing;
    }
    // Only shows: a collection on the page has no episodes and would walk the
    // stream to its cap.
    final shows = [
      for (final item in items)
        if (item.kind == MediaKind.show) item.id,
    ];
    final dated = scan
        .dateShows(shows, abort: abort)
        .then<void>(
          (_) {},
          onError: (Object e, StackTrace st) {
            appLogger.w('PlexEpisodeDateScans: episodes of library $libraryId unreadable', error: e, stackTrace: st);
          },
        );
    final left = pageDeadline - elapsed;
    final wait = left < budget ? left : budget;
    await dated.timeout(wait.isNegative ? Duration.zero : wait, onTimeout: () {});
    final bound = scan.bound;
    return [
      for (final item in items)
        if (scan.latestOf(item.id) case final at?)
          item.copyWith(lastContentAddedAt: at)
        else if (bound != null && item.kind == MediaKind.show)
          item.copyWith(lastContentSortKey: bound)
        else
          item,
    ];
  }
}
