import 'package:flutter/foundation.dart';

import '../../../media/media_item.dart';
import '../../../media/media_version.dart';
import '../../../media/media_source_info.dart';
import '../../../models/transcode_quality_preset.dart';
import '../../../mpv/mpv.dart';
import '../../../services/deferred_subtitle_loader.dart';
import '../../../services/shader_service.dart';
import '../helpers/track_filter_helper.dart';

/// Immutable configuration for track/chapter control widgets.
class TrackControlsState {
  final List<MediaVersion> availableVersions;
  final int selectedMediaIndex;
  final TranscodeQualityPreset selectedQualityPreset;
  final bool serverSupportsTranscoding;
  final bool isTranscoding;
  final List<MediaAudioTrack> sourceAudioTracks;
  final int? selectedAudioStreamId;
  final List<MediaSubtitleTrack> sourceSubtitleTracks;

  /// Every subtitle stream the server knows about, unfiltered by transcoding.
  /// Used to label mpv's tracks during direct play, where the container tags
  /// alone often lack a language.
  final List<MediaSubtitleTrack> sourceSubtitleMetadata;
  final int? selectedSubtitleStreamId;

  /// The track the server is still preparing, for the button and the track lists.
  final DeferredSubtitleLoader? deferredSubtitles;
  final int? sourcePartId;

  /// Total media duration in milliseconds. Used by the version/quality sheet
  /// to show estimated file sizes per preset (bitrate × duration).
  final int? sourceDurationMs;
  final int boxFitMode;
  final double videoZoomScale;
  final int audioSyncOffset;
  final int subtitleSyncOffset;
  final bool isRotationLocked;
  final bool isScreenLocked;
  final bool isFullscreen;
  final bool isAlwaysOnTop;
  final VoidCallback? onTogglePIPMode;
  final VoidCallback? onCycleBoxFitMode;

  /// Sets the box-fit mode directly (0 contain, 1 cover, 2 fill), so a TV
  /// value row can step backwards as well as forwards.
  final ValueChanged<int>? onSetBoxFitMode;
  final ValueChanged<double>? onVideoZoomChanged;
  final VoidCallback? onResetVideoZoom;
  final VoidCallback? onToggleRotationLock;
  final VoidCallback? onToggleScreenLock;
  final VoidCallback? onToggleFullscreen;
  final VoidCallback? onToggleAlwaysOnTop;
  final Function(int)? onSwitchVersion;
  final ValueChanged<TranscodeQualityPreset>? onSwitchQualityPreset;
  final ValueChanged<int>? onSwitchAudioStreamId;
  final ValueChanged<int>? onSwitchSubtitleStreamId;
  final Function(AudioTrack)? onAudioTrackChanged;
  final Function(SubtitleTrack)? onSubtitleTrackChanged;
  final Function(SubtitleTrack)? onSecondarySubtitleTrackChanged;
  final VoidCallback? onLoadSeekTimes;
  final VoidCallback? onCancelAutoHide;
  final VoidCallback? onStartAutoHide;
  final void Function(String propertyName, int offset)? onSyncOffsetChanged;
  final String? serverId;
  final ShaderService? shaderService;
  final VoidCallback? onShaderChanged;
  final bool isAmbientLightingEnabled;
  final VoidCallback? onToggleAmbientLighting;
  final bool canControl;
  final bool isLive;
  final bool subtitlesVisible;
  final bool showQueueButton;
  final Function(MediaItem)? onQueueItemSelected;
  final String ratingKey;
  final String? mediaTitle;
  final Future<void> Function()? onSubtitleDownloaded;

  /// Whether OpenSubtitles search is reachable for this server. The Plex
  /// server proxies the OpenSubtitles plugin; Jellyfin doesn't expose an
  /// equivalent. The track sheet hides the "Search subtitles" tile when
  /// this is false.
  final bool subtitleSearchSupported;

  /// Whether this playback can be handed to an Apple TV (A-23): a server item
  /// that is neither live, downloaded nor a local file. Never on Android TV.
  final bool canHandoff;

  /// False while the player opens or reloads a source: until the first frame
  /// the track lists still belong to the previous one. Null means no such wait.
  final ValueListenable<bool>? hasFirstFrame;

  /// Tells the player the iPhone tracks panel (or the delay bar it opens) is up,
  /// so its controls stay for as long as that is the case.
  final ValueChanged<bool>? onTracksPanelOpenChanged;

  const TrackControlsState({
    this.availableVersions = const [],
    this.selectedMediaIndex = 0,
    this.selectedQualityPreset = TranscodeQualityPreset.original,
    this.serverSupportsTranscoding = false,
    this.isTranscoding = false,
    this.sourceAudioTracks = const [],
    this.selectedAudioStreamId,
    this.sourceSubtitleTracks = const [],
    this.sourceSubtitleMetadata = const [],
    this.selectedSubtitleStreamId,
    this.deferredSubtitles,
    this.sourcePartId,
    this.sourceDurationMs,
    this.boxFitMode = 0,
    this.videoZoomScale = 1.0,
    this.audioSyncOffset = 0,
    this.subtitleSyncOffset = 0,
    this.isRotationLocked = false,
    this.isScreenLocked = false,
    this.isFullscreen = false,
    this.isAlwaysOnTop = false,
    this.onTogglePIPMode,
    this.onCycleBoxFitMode,
    this.onSetBoxFitMode,
    this.onVideoZoomChanged,
    this.onResetVideoZoom,
    this.onToggleRotationLock,
    this.onToggleScreenLock,
    this.onToggleFullscreen,
    this.onToggleAlwaysOnTop,
    this.onSwitchVersion,
    this.onSwitchQualityPreset,
    this.onSwitchAudioStreamId,
    this.onSwitchSubtitleStreamId,
    this.onAudioTrackChanged,
    this.onSubtitleTrackChanged,
    this.onSecondarySubtitleTrackChanged,
    this.onLoadSeekTimes,
    this.onCancelAutoHide,
    this.onStartAutoHide,
    this.onSyncOffsetChanged,
    this.serverId,
    this.shaderService,
    this.onShaderChanged,
    this.isAmbientLightingEnabled = false,
    this.onToggleAmbientLighting,
    this.canControl = true,
    this.isLive = false,
    this.subtitlesVisible = true,
    this.showQueueButton = false,
    this.onQueueItemSelected,
    this.ratingKey = '',
    this.mediaTitle,
    this.onSubtitleDownloaded,
    this.subtitleSearchSupported = true,
    this.canHandoff = false,
    this.hasFirstFrame,
    this.onTracksPanelOpenChanged,
  });

  /// The caller supplies source tracks and a callback only after capability/rights gating.
  bool get canUseSourceSubtitles => sourceSubtitleTracks.isNotEmpty && onSwitchSubtitleStreamId != null;

  /// Whether there is a version or quality to choose.
  bool get canChooseVersionQuality =>
      (availableVersions.length > 1 || serverSupportsTranscoding) &&
      (onSwitchVersion != null || onSwitchQualityPreset != null);

  /// The server audio stream that plays: the user's choice while it exists,
  /// else the one the server marks as selected.
  int? get effectiveAudioStreamId {
    final explicit = selectedAudioStreamId;
    if (explicit != null && sourceAudioTracks.any((track) => track.id == explicit)) return explicit;
    for (final track in sourceAudioTracks) {
      if (track.selected) return track.id;
    }
    return null;
  }

  /// Same for the server subtitle stream; 0 is off.
  int get effectiveSubtitleStreamId {
    final explicit = selectedSubtitleStreamId;
    if (explicit != null && (explicit == 0 || sourceSubtitleTracks.any((track) => track.id == explicit))) {
      return explicit;
    }
    for (final track in sourceSubtitleTracks) {
      if (track.selected) return track.id;
    }
    return 0;
  }

  /// Use the server's audio streams when playback needs a source reload, or
  /// when the native player did not expose every embedded track. The latter
  /// happens on iOS for some direct-play containers: the server still knows
  /// about both languages, while the player reports only the active one.
  bool shouldUseSourceAudio(Tracks? tracks) {
    if (sourceAudioTracks.length <= 1 || onSwitchAudioStreamId == null) return false;
    final playerAudioTracks = TrackFilterHelper.extractAndFilterTracks<AudioTrack>(tracks, (t) => t?.audio ?? []);
    final playerExposesAlternatives = playerAudioTracks.length > 1;
    final hasExternalSourceAudio = sourceAudioTracks.any((track) => track.isExternal);
    return isTranscoding || hasExternalSourceAudio || !playerExposesAlternatives;
  }

  /// External subtitle search needs both a searchable media item and a server
  /// that can proxy the OpenSubtitles request.
  bool get canSearchSubtitles =>
      ratingKey.isNotEmpty && serverId != null && serverId!.isNotEmpty && subtitleSearchSupported;

  /// Whether the track sheet should expose subtitle controls at all. This is
  /// the single source of truth shared by the toolbar icon and the sheet layout.
  bool hasSubtitleControls(Tracks? tracks) {
    final playerSubtitles = tracks?.subtitle ?? const <SubtitleTrack>[];
    return canUseSourceSubtitles || TrackFilterHelper.hasTracks<SubtitleTrack>(playerSubtitles) || canSearchSubtitles;
  }
}
