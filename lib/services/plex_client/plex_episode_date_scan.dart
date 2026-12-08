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
/// on the page being dated need, page by page, up to [cap] episodes.
library;

import 'dart:async';

import '../../media/media_item.dart';

/// One page of the episode stream: `/library/sections/{id}/all?type=4`
/// newest first, from [start], [size] episodes at most.
typedef PlexEpisodePageReader = Future<List<MediaItem>> Function(int start, int size);

/// The episode stream of one library, read lazily for one catalog run.
///
/// Calls run one after another, so two pages of the same library never read
/// the same stretch twice.
class PlexEpisodeDateScan {
  PlexEpisodeDateScan(this._readPage, {this.pageSize = 300, this.cap = 3000});

  final PlexEpisodePageReader _readPage;
  final int pageSize;

  /// The most episodes read for one library in one run. A show not reached by
  /// then gets [boundAfterCap] as its merge key.
  final int cap;

  final Map<String, int> _latest = {};
  int _read = 0;
  int? _lastAddedAt;
  bool _exhausted = false;
  Future<void> _queue = Future.value();

  /// The newest episode of [showId] seen so far.
  int? latestOf(String showId) => _latest[showId];

  /// For a show not met within [cap]: the date of the last episode read, which
  /// its own newest episode is no later than. Null while the stream was read
  /// to its end (an unmet show has no episode at all) or not read at all.
  int? get boundAfterCap => _exhausted || _read < cap ? null : _lastAddedAt;

  /// Reads on until every show in [showIds] is dated, the stream ends or the
  /// cap is reached. A failing read is thrown; the next call carries on where
  /// this one stopped.
  Future<void> dateShows(Iterable<String> showIds) {
    final wanted = showIds.toSet();
    final run = _queue.then((_) => _readUntilDated(wanted));
    _queue = run.catchError((Object _) {});
    return run;
  }

  Future<void> _readUntilDated(Set<String> wanted) async {
    while (!_exhausted && _read < cap && !wanted.every(_latest.containsKey)) {
      final size = pageSize < cap - _read ? pageSize : cap - _read;
      final page = await _readPage(_read, size);
      for (final episode in page) {
        final show = episode.grandparentId;
        final addedAt = episode.addedAt;
        if (addedAt != null) _lastAddedAt = addedAt;
        if (show == null || show.isEmpty || addedAt == null) continue;
        _latest.putIfAbsent(show, () => addedAt);
      }
      _read += page.length;
      if (page.length < size) _exhausted = true;
    }
  }
}
