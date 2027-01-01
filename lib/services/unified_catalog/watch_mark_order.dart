/// Which mark came last, per item. Marks and settled plays reach their copies
/// after a lookup that can take seconds, and two of them can answer in the
/// wrong order: the older one must not win on the copy.
library;

import 'dart:async';

import '../../media/ids.dart';
import '../../media/media_backend.dart';
import '../../media/media_item.dart';
import '../../media/media_kind.dart';
import '../../utils/global_key_utils.dart';
import 'source_episode_index.dart';

typedef _Mark = ({int stamp, int intent, String? serverId, MediaKind? kind, String? parentId, String? seriesId});

class WatchMarkOrder {
  WatchMarkOrder._();

  /// Above the episodes of the longest season: a mark on one can be written per
  /// episode, and must still find its own stamp at the end.
  static const int _capacity = 4096;
  static final Map<String, _Mark> _latest = {};
  static final _replay = <int, ({String key, _Mark mark, String? profileId, String cacheServerId})>{};
  static final _pending = <int, Completer<void>>{};
  static int _clock = 0;
  static int _lastIntent = 0;

  static int get now => _clock;
  static int get lastIntent => _lastIntent;

  /// One intent can take several attempts. Each attempt still needs its own
  /// stamp for queue cleanup and notifications.
  static int begin() => ++_lastIntent;

  static int next(String key, {MediaItem? item, int? intent}) {
    _latest.remove(key);
    _latest[key] = (
      stamp: ++_clock,
      intent: intent ?? begin(),
      serverId: item?.serverId,
      kind: item?.kind,
      parentId: item?.parentId,
      seriesId: item == null ? null : seriesIdOfItem(item),
    );
    if (_latest.length > _capacity) _latest.remove(_latest.keys.first);
    return _clock;
  }

  static bool isLatest(String key, int stamp) => _latest[key]?.stamp == stamp;

  static bool newerIntent(String key, int intent) => (_latest[key]?.intent ?? 0) > intent;

  // Keep the result of each attempt separately: a refusal must not hide an
  // earlier success on the same item, even if the responses arrive reversed.
  static void track(String key, int stamp, String? profileId, String cacheServerId) {
    final mark = _latest[key];
    if (mark == null || mark.stamp != stamp) return;
    _replay[stamp] = (key: key, mark: mark, profileId: profileId, cacheServerId: cacheServerId);
    _pending[stamp] = Completer<void>();
    if (_replay.length > _capacity) settle(_replay.keys.first, accepted: false);
  }

  static void settle(int stamp, {required bool accepted}) {
    _pending.remove(stamp)?.complete();
    if (!accepted) _replay.remove(stamp);
  }

  /// A pending request can defer a replay, but only a successful write can retire it.
  static ({bool? overlap, Future<void>? pending}) replayOverlap(
    MediaItem item,
    int intent,
    MediaBackend backend,
    String? profileId,
    String cacheServerId,
  ) {
    if (_lastIntent == intent) return (overlap: false, pending: null);
    final accepted = <String, _Mark>{};
    Future<void>? pending;
    for (final entry in _replay.values) {
      if (entry.mark.intent <= intent || entry.profileId != profileId || entry.cacheServerId != cacheServerId) continue;
      final request = _pending[entry.mark.stamp];
      if (request == null) {
        accepted[entry.key] = entry.mark;
      } else if (pending == null && _overlap({entry.key: entry.mark}, item, intent, backend) != false) {
        pending = request.future;
      }
    }
    final overlap = _overlap(accepted, item, intent, backend);
    if (overlap != false) return (overlap: overlap, pending: null);
    return (overlap: pending == null ? false : null, pending: pending);
  }

  /// Online writes and queued replies compete over the same items. Local
  /// folders and Pleya Share only change the container itself.
  /// Null means a bare key could be an episode under a newer container.
  static bool? overlapsNewer(MediaItem item, int intent, MediaBackend backend, [Set<String> episodeKeys = const {}]) =>
      _overlap(_latest, item, intent, backend, episodeKeys);

  static bool? _overlap(
    Map<String, _Mark> marks,
    MediaItem item,
    int intent,
    MediaBackend backend, [
    Set<String> episodeKeys = const {},
  ]) {
    if ((marks[item.globalKey]?.intent ?? 0) > intent) return true;
    if (backend == MediaBackend.local || _lastIntent == intent) return false;
    if (item.kind == MediaKind.unknown) {
      var possible = false;
      for (final mark in marks.values) {
        if (mark.intent <= intent || mark.serverId != item.serverId) continue;
        if (mark.parentId == item.id || mark.seriesId == item.id) return true;
        if (mark.kind == MediaKind.show || mark.kind == MediaKind.season) possible = true;
      }
      return possible ? null : false;
    }
    if (!item.kind.isShowRelated) return false;
    return (item.kind != MediaKind.show && _hasNewerAncestor(marks, item, intent)) ||
        (item.kind != MediaKind.episode && _hasNewerDescendant(marks, item, intent, episodeKeys));
  }

  static bool _hasNewerAncestor(Map<String, _Mark> marks, MediaItem item, int intent) {
    if (keysOf(item).skip(1).any((key) => (marks[key]?.intent ?? 0) > intent)) return true;

    // Missing links cannot rule out a newer container mark on the same server.
    final series = seriesIdOfItem(item);
    final unknownShow = series == null || series.isEmpty;
    final parent = item.parentId;
    final unknownSeason = item.kind == MediaKind.episode && (parent == null || parent.isEmpty || parent == series);
    if (!unknownShow && !unknownSeason) return false;
    for (final mark in marks.values) {
      if (mark.intent <= intent || mark.serverId != item.serverId) continue;
      if (unknownShow && mark.kind == MediaKind.show) return true;
      if (unknownSeason && mark.kind == MediaKind.season) {
        final other = mark.seriesId;
        if (unknownShow || other == null || other.isEmpty || other == series) return true;
      }
    }
    return false;
  }

  static bool _hasNewerDescendant(Map<String, _Mark> marks, MediaItem container, int intent, Set<String> episodeKeys) {
    final season = container.kind == MediaKind.season;
    final seriesId = seriesIdOfItem(container);
    for (final entry in marks.entries) {
      final mark = entry.value;
      if (mark.intent <= intent) continue;
      if (episodeKeys.contains(entry.key)) return true;
      if (mark.serverId != container.serverId) continue;
      final childSeason = !season && mark.kind == MediaKind.season;
      if (!childSeason && mark.kind != MediaKind.episode) continue;
      final parent = mark.parentId;
      if (season && parent != null && parent.isNotEmpty && parent != mark.seriesId) {
        if (parent == container.id) return true;
        continue;
      }
      // Without a known season, only a different series rules out membership.
      final otherSeries = mark.seriesId;
      if (seriesId == null ||
          seriesId.isEmpty ||
          otherSeries == null ||
          otherSeries.isEmpty ||
          otherSeries == seriesId) {
        return true;
      }
    }
    return false;
  }

  /// [item] and the season and series it is in, as marks are recorded.
  static List<String> keysOf(MediaItem item) {
    final server = serverIdOrNull(item.serverId);
    return [
      item.globalKey,
      if (server != null)
        for (final id in item.parentChain) buildGlobalKey(server, id),
    ];
  }

  /// Whether [key] was marked after [stamp].
  static bool markedAfter(String key, int stamp) => (_latest[key]?.stamp ?? 0) > stamp;
}
