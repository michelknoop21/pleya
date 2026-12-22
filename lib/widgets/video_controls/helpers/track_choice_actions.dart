import '../../../mpv/mpv.dart';
import '../models/track_controls_state.dart';

/// What a choice in a track list does. One copy for every sheet that draws the
/// lists, so the player call and the callback that stores the preference
/// cannot drift apart.
class TrackChoiceActions {
  final Player player;
  final TrackControlsState state;

  const TrackChoiceActions({required this.player, required this.state});

  void selectAudio(AudioTrack track) {
    player.selectAudioTrack(track);
    state.onAudioTrackChanged?.call(track);
  }

  /// Turning off the primary track also clears the secondary one.
  void selectSubtitleOff({required bool hasSecondary}) {
    if (hasSecondary) clearSecondarySubtitle();
    player.selectSubtitleTrack(SubtitleTrack.off);
    state.onSubtitleTrackChanged?.call(SubtitleTrack.off);
  }

  /// A track cannot be primary and secondary at once: choosing the current
  /// secondary clears that slot first.
  void selectSubtitle(SubtitleTrack track, {required bool isSecondary}) {
    if (isSecondary) clearSecondarySubtitle();
    player.selectSubtitleTrack(track);
    state.onSubtitleTrackChanged?.call(track);
  }

  void toggleSecondarySubtitle(SubtitleTrack track, {required bool isPrimary, required bool isSecondary}) {
    if (isSecondary) {
      clearSecondarySubtitle();
    } else if (!isPrimary) {
      player.selectSecondarySubtitleTrack(track);
      state.onSecondarySubtitleTrackChanged?.call(track);
    }
  }

  void clearSecondarySubtitle() {
    player.selectSecondarySubtitleTrack(SubtitleTrack.off);
    state.onSecondarySubtitleTrackChanged?.call(SubtitleTrack.off);
  }
}
