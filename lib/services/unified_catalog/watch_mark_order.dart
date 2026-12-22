/// Which mark came last, per item. Marks and settled plays reach their copies
/// after a lookup that can take seconds, and two of them can answer in the
/// wrong order: the older one must not win on the copy.
library;

import '../../media/ids.dart';
import '../../media/media_item.dart';
import '../../utils/global_key_utils.dart';

class WatchMarkOrder {
  WatchMarkOrder._();

  /// Above the episodes of the longest season: a mark on one can be written per
  /// episode, and must still find its own stamp at the end.
  static const int _capacity = 4096;
  static final Map<String, int> _latest = {};
  static int _clock = 0;

  static int get now => _clock;

  /// Records a mark on [key] and answers its stamp.
  static int next(String key) {
    _latest.remove(key);
    _latest[key] = ++_clock;
    if (_latest.length > _capacity) _latest.remove(_latest.keys.first);
    return _clock;
  }

  static bool isLatest(String key, int stamp) => _latest[key] == stamp;

  /// [item] and the season and series it is in, as marks are recorded.
  static List<String> keysOf(MediaItem item) {
    final server = serverIdOrNull(item.serverId);
    return [
      item.globalKey,
      if (server != null)
        for (final id in item.parentChain) buildGlobalKey(server, id),
    ];
  }

  /// Whether [item] was marked after [stamp], itself or with its season or
  /// series.
  static bool itemMarkedAfter(MediaItem item, int stamp) => keysOf(item).any((key) => markedAfter(key, stamp));

  /// Whether [key] was marked after [stamp].
  static bool markedAfter(String key, int stamp) => (_latest[key] ?? 0) > stamp;
}
