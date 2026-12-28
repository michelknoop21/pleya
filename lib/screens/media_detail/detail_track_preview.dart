import '../../media/media_file_info.dart';
import '../../media/media_item.dart';
import '../../media/media_source_info.dart';
import '../../mpv/models.dart';
import '../../services/pleya_profile_language_preference_store.dart';
import '../../services/track_preference_store.dart';
import '../../services/track_selection_service.dart';
import '../../utils/external_ids.dart';

/// A detail-page audio track as the player's track type, so a pick can be
/// handed to the player and the table can run the player's own cascade.
AudioTrack detailPlayerAudioTrack(MediaAudioTrack track) => AudioTrack(
  id: track.id.toString(),
  title: track.title ?? track.displayTitle,
  language: track.languageCode ?? track.language,
  codec: track.codec,
  channels: track.channels,
  profile: track.profile,
  isDefault: track.selected,
);

SubtitleTrack detailPlayerSubtitleTrack(MediaSubtitleTrack track) => SubtitleTrack(
  id: track.id.toString(),
  title: track.title ?? track.displayTitle,
  language: track.languageCode ?? track.language,
  codec: track.codec,
  isDefault: track.selected,
  isForced: track.forced,
);

/// Stores a pick from the detail page as the series preference. [keepsOwn]
/// is for a server that keeps the choice itself: only the field picked here
/// is stored for it, as in the player, so the other field stays the server's.
Future<void> rememberDetailAudio(
  MediaItem target,
  MediaAudioTrack track, {
  ExternalIds? seriesIds,
  bool keepsOwn = false,
}) async {
  final language = track.languageCode ?? track.language;
  if (language == null || language.isEmpty) return;
  await TrackPreferenceStore.saveAudio(
    target,
    language: language,
    title: track.title,
    seriesIds: seriesIds,
    ownOnly: keepsOwn,
  );
}

/// [track] null is subtitles off.
Future<void> rememberDetailSubtitle(
  MediaItem target,
  MediaSubtitleTrack? track, {
  ExternalIds? seriesIds,
  bool keepsOwn = false,
}) async {
  if (track == null) {
    await TrackPreferenceStore.saveSubtitle(target, off: true, seriesIds: seriesIds, ownOnly: keepsOwn);
  } else if ((track.languageCode ?? track.language) case final language? when language.isNotEmpty) {
    await TrackPreferenceStore.saveSubtitle(
      target,
      language: language,
      title: track.title,
      forced: track.forced,
      seriesIds: seriesIds,
      ownOnly: keepsOwn,
    );
  }
}

/// The audio and subtitle track ids playback of [item] starts with from the
/// detail page, "off" being a null subtitle id, and whether a pick there is
/// stored as the series preference ("per serie onthouden"): [TrackSelectionService]'s
/// cascade over the stored series choice, the profile language, the page's
/// pick and then the source, the same reads `TrackManager` does. The table
/// shows this, so it agrees with what Play does. [seriesIds] are the show's
/// numbers, under which a choice made on another copy of the series stands.
///
/// ponytail: the source layer is the server's `selected` flag as the file's
/// default track; the player also matches the live stream list and the
/// server profile, which can differ for files with external subtitles.
Future<({int? audioId, int? subtitleId, bool remembered})> resolveDetailTracks(
  MediaItem item,
  MediaFileInfo info, {
  AudioTrack? audioPick,
  SubtitleTrack? subtitlePick,
  ExternalIds? seriesIds,
}) async {
  final profile = await PleyaProfileLanguagePreferenceStore.read();
  final service = TrackSelectionService.preview(
    metadata: item,
    stickyChoice: await TrackPreferenceStore.read(item, seriesIds: seriesIds),
    globalPreferences: profile,
  );
  final audio = service.selectAudioTrack([for (final t in info.audioTracks) detailPlayerAudioTrack(t)], audioPick);
  final subtitle = service.selectSubtitleTrack(
    [for (final t in info.subtitleTracks) detailPlayerSubtitleTrack(t)],
    subtitlePick,
    audio?.track,
  );
  return (
    audioId: int.tryParse(audio?.track.id ?? ''),
    subtitleId: int.tryParse(subtitle.track.id),
    remembered: profile.rememberPerSeries,
  );
}
