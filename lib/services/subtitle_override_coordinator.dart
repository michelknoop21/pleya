import 'dart:async';

import '../mpv/models.dart' show SubtitleTrack, TrackSelection;
import '../mpv/player/player.dart';
import '../utils/app_logger.dart';
import 'video_filter_manager.dart';

/// Makes a plain text subtitle that reached the player as ASS follow the
/// chosen size, like the same text as SRT does.
///
/// mpv styles converted text tracks (SRT, WebVTT, mov_text) with the `sub-*`
/// options, but renders a native ASS track from its own header. FFmpeg writes
/// one fixed header whenever it turns text into ASS (its default for MKV, and
/// what a server-side conversion produces): 384x288, one style, Arial 16.
/// Such a track is drawn at 16/288 of the video height whatever size is
/// chosen. For exactly that header the coordinator switches
/// `sub-ass-override` to `force` while the track is selected, and back to the
/// configured value for every other track. ASS with its own styling never
/// matches and is left alone. ExoPlayer on Android answers the same property and
/// obeys the same override for the size, so this is the only place that decides.
class SubtitleOverrideCoordinator {
  SubtitleOverrideCoordinator({required this.player, required this.configuredOverride, bool? layerScaled})
    : layerScaled = layerScaled ?? VideoFilterManager.platformScalesVideoLayer {
    _applied = VideoFilterManager.subtitleAssOverrideForPlayer(configuredOverride, layerScaled: this.layerScaled);
    _trackSub = player.streams.track.listen(_onTrack);
    // At file load the selection can be announced before mpv has opened the
    // subtitle decoder; the header is readable once playback (re)starts.
    _restartSub = player.streams.playbackRestart.listen((_) => unawaited(_evaluate()));
    unawaited(_evaluate());
  }

  /// Starts a coordinator, unless the user's own mpv configuration sets
  /// `sub-ass-override`. The player screen writes that configuration after the
  /// subtitle settings, so that line is what mpv holds; it stays untouched for
  /// every track, as it did before this coordinator existed.
  static SubtitleOverrideCoordinator? startUnlessUserOwned({
    required Player player,
    required String configuredOverride,
    required Map<String, String> customMpvConfig,
    bool? layerScaled,
  }) {
    if (customMpvConfig.containsKey('sub-ass-override')) return null;
    return SubtitleOverrideCoordinator(
      player: player,
      configuredOverride: configuredOverride,
      layerScaled: layerScaled,
    );
  }

  final Player player;

  /// The user's `sub-ass-override` setting (`no`, `yes`, `scale`, `force`, `strip`).
  final String configuredOverride;
  final bool layerScaled;

  StreamSubscription<TrackSelection>? _trackSub;
  StreamSubscription<void>? _restartSub;
  SubtitleTrack? _track;
  bool _hasTrackEvent = false;

  /// What the player currently holds. Starts at the value the player screen
  /// writes at init, so a track that needs nothing else writes nothing.
  late String _applied;
  int _generation = 0;
  bool _disposed = false;

  void _onTrack(TrackSelection selection) {
    _hasTrackEvent = true;
    _track = selection.subtitle;
    unawaited(_evaluate());
  }

  static bool _isAssCodec(String? codec) {
    final c = codec?.toLowerCase();
    // The last one is how ExoPlayer names it.
    return c == 'ass' || c == 'ssa' || c == 'text/x-ssa';
  }

  Future<void> _evaluate() async {
    if (_disposed) return;
    final generation = ++_generation;
    try {
      final track = _hasTrackEvent ? _track : player.state.track.subtitle;
      var plain = false;
      if (track != null && _isAssCodec(track.codec)) {
        final header = await player.getProperty('sub-ass-extradata');
        if (_disposed || generation != _generation) return;
        plain = VideoFilterManager.isPlainConvertedAssHeader(header);
      }
      final wanted = VideoFilterManager.subtitleAssOverrideForPlayer(
        configuredOverride,
        layerScaled: layerScaled,
        plainConvertedText: plain,
      );
      if (wanted == _applied) return;
      final previous = _applied;
      _applied = wanted;
      try {
        await player.setProperty('sub-ass-override', wanted);
      } catch (_) {
        if (_applied == wanted) _applied = previous;
        rethrow;
      }
    } catch (e) {
      appLogger.w('Subtitle override for converted text failed', error: e);
    }
  }

  void dispose() {
    _disposed = true;
    _trackSub?.cancel();
    _restartSub?.cancel();
  }
}
