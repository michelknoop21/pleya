import '../media/deferred_subtitle.dart';
import '../services/deferred_subtitle_loader.dart';
import '../media/media_kind.dart';
import 'dart:async';
import '../media/ids.dart';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:pleya/widgets/app_icon.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';
import 'package:os_media_controls/os_media_controls.dart';
import 'package:provider/provider.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../mpv/mpv.dart';
import '../assistant/assistant_playback.dart';
import '../assistant/assistant_spoiler_context.dart';
import '../profiles/active_profile_provider.dart';
import '../providers/hidden_libraries_provider.dart';
import '../widgets/video_controls/widgets/performance_overlay/performance_stats_service.dart';
import '../mpv/disc_source.dart';
import '../mpv/player/platform/player_android.dart';

import '../services/scrub_preview_source.dart';
import '../media/media_backend.dart';
import '../media/media_display_criteria.dart';
import '../media/media_server_user_profile.dart';
import '../media/media_item.dart';
import '../media/media_item_types.dart';
import '../media/media_server_client.dart';
import '../media/episode_collection.dart';
import '../media/live_tv_support.dart';
import '../models/livetv_channel.dart';
import '../services/live_seek_accumulator.dart';
import '../services/lost_stream_recovery.dart';
import '../services/plex_client.dart';
import '../services/pleya_server_client.dart';
import '../utils/session_identifier.dart';
import '../database/app_database.dart';
import '../media/media_stream.dart';
import '../media/playback_language_intent.dart';
import '../services/pleya_profile_language_preference_store.dart';
import '../services/video_display_preference_store.dart';
import '../media/media_version.dart';
import '../models/transcode_quality_preset.dart';
import '../media/media_source_info.dart';
import '../mixins/mounted_set_state_mixin.dart';
import '../providers/download_provider.dart';
import '../providers/multi_server_provider.dart';
import '../providers/playback_state_provider.dart';
import '../models/companion_remote/remote_command.dart';
import '../providers/companion_remote_provider.dart';
import '../services/companion_remote/companion_remote_receiver.dart';
import '../services/companion_remote/playback_handoff.dart';
import '../services/companion_remote/playback_handoff_receiver.dart';
import '../services/companion_remote/pleya_fly_follow.dart';
import '../services/fullscreen_state_manager.dart';
import '../services/discord_rpc_service.dart';
import '../services/trackers/tracker_coordinator.dart';
import '../services/trakt/trakt_scrobble_service.dart';
import '../services/episode_navigation_service.dart';
import '../services/app_foreground_service.dart';
import '../services/apple_tv_remote_touch_service.dart';
import '../services/media_controls_manager.dart';
import '../services/playback_initialization_service.dart';
import '../services/playback_context.dart';
import '../services/playback_session.dart';
import '../services/playback_stream_evidence.dart';
import '../services/playback_progress_tracker.dart';
import '../services/playback_lifecycle_report_decision.dart';
import '../services/playback_resume_resolver.dart';
import '../services/playback_write_authority.dart';
import '../services/playback_source_resolver.dart';
import '../services/offline_watch_sync_service.dart';
import '../services/opened_file.dart';
import '../services/display_mode_service.dart';
import '../services/audio_output_coordinator.dart';
import '../services/subtitle_override_coordinator.dart';
import '../services/loudness/loudness_planner.dart';
import '../services/settings_service.dart';
import '../services/sleep_timer_service.dart';
import '../services/track_manager.dart';
import '../services/source_stream_language.dart';
import '../services/source_subtitle_cycle.dart';
import '../services/track_preference_store.dart';
import '../services/ambient_lighting_service.dart';
import '../services/video_filter_manager.dart';
import '../services/video_pip_manager.dart';
import '../services/pip_service.dart';
import '../models/shader_preset.dart';
import '../services/shader_service.dart';
import '../services/unified_catalog/unified_adjacent_episodes.dart';
import '../services/unified_catalog/unified_progress_mirror.dart';
import '../services/unified_catalog/unified_title_discovery.dart';
import '../services/unified_catalog/unified_title_playback.dart';
import '../providers/shader_provider.dart';
import '../providers/user_profile_provider.dart';
import '../utils/app_logger.dart';
import '../utils/external_ids.dart';
import '../utils/dialogs.dart';
import '../utils/error_message_utils.dart';
import '../utils/log_redaction_manager.dart';
import '../utils/live_tv_player_navigation.dart';
import '../utils/player_utils.dart';
import '../utils/playback_failure_classifier.dart';
import '../utils/orientation_helper.dart';
import '../utils/platform_detector.dart';
import '../utils/provider_extensions.dart';
import '../utils/snackbar_helper.dart';
import '../utils/stream_buffer_sizing.dart';
import '../utils/video_player_navigation.dart';
import 'video_player/auto_play_countdown.dart';
import 'video_player/completion_latch.dart';
import 'video_player/fly_follow_mute.dart';
import 'video_player/frame_rate_matcher.dart';
import 'video_player/live_tv_session_args.dart';
import 'video_player/live_tv_session_state.dart';
import 'video_player/widgets/player_prompt_overlays.dart';
import '../widgets/overlay_sheet.dart';
import '../widgets/video_controls/player_chrome_controller.dart';
import 'video_player/deferred_focus_gate.dart';
import '../widgets/video_controls/video_controls.dart';
import '../widgets/video_controls/widgets/player_toast_indicator.dart';
import '../focus/focusable_button.dart';
import '../focus/input_mode_tracker.dart';
import '../focus/dpad_navigator.dart';
import '../focus/key_event_utils.dart';
import '../i18n/strings.g.dart';
import '../watch_together/models/watch_session.dart';
import '../watch_together/providers/watch_together_provider.dart';
import '../widgets/pleya_fly/fly_follow_indicators.dart';
import '../widgets/notice/notice_controller.dart';
import '../media/playback_language_notice.dart';
import '../utils/language_codes.dart';

part 'video_player/parts/companion_remote.dart';
part 'video_player/parts/display_matching.dart';
part 'video_player/parts/episode_navigation.dart';
part 'video_player/parts/deferred_subtitles.dart';
part 'video_player/parts/episode_queue.dart';
part 'video_player/parts/errors.dart';
part 'video_player/parts/language_toasts.dart';
part 'video_player/parts/lifecycle.dart';
part 'video_player/parts/live_tv.dart';
part 'video_player/parts/media_controls.dart';
part 'video_player/parts/pip.dart';
part 'video_player/parts/shader.dart';
part 'video_player/parts/playback_open.dart';
part 'video_player/parts/playback_prompts.dart';
part 'video_player/parts/playback_services.dart';
part 'video_player/parts/playback_start.dart';
part 'video_player/parts/seeking.dart';
part 'video_player/parts/build.dart';
part 'video_player/parts/watch_together.dart';
part 'video_player/parts/fly_follow.dart';
part 'video_player/parts/assistant_playback.dart';
part 'video_player/parts/unified_title.dart';

bool? _wakelockEnabled;

Future<void> _setWakelock(bool enabled) async {
  if (_wakelockEnabled == enabled) return;
  _wakelockEnabled = enabled;
  try {
    if (enabled) {
      await WakelockPlus.enable();
    } else {
      await WakelockPlus.disable();
    }
  } catch (e) {
    _wakelockEnabled = null;
    appLogger.w('Wakelock ${enabled ? 'enable' : 'disable'} failed: $e');
  }
}

/// The in-place media-source transitions a [VideoPlayerScreenState] can run.
/// They are mutually exclusive by construction — entry points bail while a
/// transition is in flight.
enum _PlaybackTransition { idle, reloadingMedia, restartingTranscode, switchingChannel }

/// Handle for one playback attempt (initial start, in-place reload,
/// transcode restart). Async continuations check [isCurrent] after every
/// await: it holds while the screen is mounted, the captured player is
/// still the active one, and no newer attempt has bumped the generation.
class _PlaybackAttempt {
  _PlaybackAttempt._(this._owner, this.generation, this.player);

  final VideoPlayerScreenState _owner;
  final int generation;
  final Player player;

  bool get isCurrent => _owner._isCurrentPlaybackGeneration(generation, player);
}

@visibleForTesting
class PlaybackOpenTiming {
  final Duration? mediaStart;
  final Duration timelineOffset;
  final Duration? timelineDuration;

  /// The stream keeps the title's timestamps; see [Player.open].
  final bool absoluteTimestamps;

  const PlaybackOpenTiming({
    this.mediaStart,
    required this.timelineOffset,
    this.timelineDuration,
    this.absoluteTimestamps = false,
  });
}

/// [streamStart] is where a stream that keeps the title's timestamps begins
/// (Pleya Server with `start_position_ms`). The player then reads title time
/// directly: no offset, the resume point as an absolute start, and the title's
/// duration, because the stream itself is only the rest of the film.
@visibleForTesting
PlaybackOpenTiming playbackOpenTiming({
  required MediaBackend backend,
  required bool isTranscoding,
  required Duration? resumePosition,
  required int? durationMs,
  Duration? streamStart,
}) {
  if (streamStart != null) {
    return PlaybackOpenTiming(
      mediaStart: resumePosition,
      timelineOffset: Duration.zero,
      timelineDuration: durationMs == null ? null : Duration(milliseconds: durationMs),
      absoluteTimestamps: true,
    );
  }
  final usesSourceOffsetTranscode = isTranscoding && backend == MediaBackend.plex;
  return PlaybackOpenTiming(
    mediaStart: usesSourceOffsetTranscode ? null : resumePosition,
    timelineOffset: usesSourceOffsetTranscode ? resumePosition ?? Duration.zero : Duration.zero,
    timelineDuration: isTranscoding && durationMs != null ? Duration(milliseconds: durationMs) : null,
  );
}

/// Every open of the screen goes through here, so all of [timing] reaches the
/// player, including whether the stream keeps the title's timestamps.
@visibleForTesting
Future<void> openWithTiming(
  Player player,
  Media media,
  PlaybackOpenTiming timing, {
  required bool play,
  List<SubtitleTrack>? externalSubtitles,
}) => player.open(
  media,
  play: play,
  externalSubtitles: externalSubtitles,
  timelineOffset: timing.timelineOffset,
  timelineDuration: timing.timelineDuration,
  absoluteTimestamps: timing.absoluteTimestamps,
);

/// Height cap for the avfoundation VO's subtitle layer, `0` for no cap.
///
/// The VO sizes that layer to the display, so on a 4K Apple TV the first
/// subtitle of a session allocates a 3840x2160 BGRA pool (31.6 MiB a buffer,
/// at least three). Twice (PLR12, logs `l87js` and `6ahef`) the app stopped
/// within two seconds of that allocation, while the player panel closed. No
/// crash report exists, so the link is a measured coincidence and not a proven
/// cause; the cap takes about 70 MB out of exactly that moment. The layer is
/// upscaled to the display, so 4K subtitles are rendered at 1080p.
@visibleForTesting
int avfoundationOsdMaxHeight({required bool isAppleTV}) => isAppleTV ? 1080 : 0;

/// Push the stored subtitle style to the native rendering layer (ExoPlayer on
/// Android; a no-op on mpv backends, which style via `sub-*` properties).
Future<void> applyNativeSubtitleStyle(Player player, SettingsService settings) {
  return player.setSubtitleStyle(
    fontSize: settings.read(SettingsService.subtitleFontSize).toDouble(),
    textColor: settings.read(SettingsService.subtitleTextColor),
    borderSize: settings.read(SettingsService.subtitleBorderSize).toDouble(),
    borderColor: settings.read(SettingsService.subtitleBorderColor),
    bgColor: settings.read(SettingsService.subtitleBackgroundColor),
    bgOpacity: settings.read(SettingsService.subtitleBackgroundOpacity),
    subtitlePosition: settings.read(SettingsService.subtitlePosition),
    bold: settings.read(SettingsService.subtitleBold),
    italic: settings.read(SettingsService.subtitleItalic),
  );
}

/// Apply the stored subtitle size to a running player, on every backend.
Future<void> applySubtitleFontSize(Player player, SettingsService settings) async {
  await player.setProperty('sub-font-size', settings.read(SettingsService.subtitleFontSize).toString());
  await applyNativeSubtitleStyle(player, settings);
}

/// Writes the user's own mpv configuration to [player], after starting the
/// coordinator that makes text FFmpeg turned into ASS follow the chosen size
/// like SRT.
///
/// The coordinator starts from the `sub-ass-override` the player screen wrote
/// just before, and stays out when [customMpvConfig] owns that option: then
/// the user's line is the last write and holds for every track.
/// [onCoordinator] gets the coordinator (or null) before the first write, so
/// the caller can dispose it even when it goes away during the writes.
@visibleForTesting
Future<void> applyCustomMpvConfigWithSubtitleOverride({
  required Player player,
  required String configuredAssOverride,
  required Map<String, String> customMpvConfig,
  required void Function(SubtitleOverrideCoordinator? coordinator) onCoordinator,
  bool? layerScaled,
}) async {
  onCoordinator(
    SubtitleOverrideCoordinator.startUnlessUserOwned(
      player: player,
      configuredOverride: configuredAssOverride,
      customMpvConfig: customMpvConfig,
      layerScaled: layerScaled,
    ),
  );
  for (final entry in customMpvConfig.entries) {
    try {
      await player.setProperty(entry.key, entry.value);
      appLogger.d('Applied custom MPV property: ${entry.key}=${entry.value}');
    } catch (e) {
      appLogger.w('Failed to set MPV property ${entry.key}', error: e);
    }
  }
}

/// Demuxer limits for Apple TV in auto buffer mode ([bufferSizeMB] `0`),
/// empty elsewhere and for an explicit buffer size, which the user chose.
///
/// Ceiling: 64 MiB ahead, 16 MiB behind. Without them mpv's defaults (150 and
/// 50 MiB) hold about 200 MB during 4K playback on a 4 GB Apple TV, where the
/// kernel killed the foreground app on memory at panel open (PLR12, build 448,
/// footprint 2.1 GB). 64 MiB is several seconds of a 4K remux, enough to ride
/// out a LAN hiccup; the back buffer only serves short seeks backwards.
@visibleForTesting
Map<String, String> appleTvDemuxerLimits({required bool isAppleTV, required int bufferSizeMB}) =>
    isAppleTV && bufferSizeMB == 0
    ? const {'demuxer-max-bytes': '${64 * 1024 * 1024}', 'demuxer-max-back-bytes': '${16 * 1024 * 1024}'}
    : const {};

/// Builds a [TrackPreferencePersister] that writes the per-episode stream
/// selection out to a [PlexClient] resolved lazily on each call. Returns a
/// no-op-on-null persister so the [TrackManager] doesn't have to import
/// [PlexClient] itself; the resolver returning null (e.g. when the active
/// server is Jellyfin) makes the call short-circuit.
///
/// Only the current episode's part is touched here. The show-wide language
/// default is written separately by [plexSeriesLanguagePersister].
TrackPreferencePersister _plexTrackPersister(PlexClient? Function() resolve) {
  return ({required int partId, required String trackType, int? streamID}) async {
    if (streamID == null) return;
    final client = resolve();
    if (client == null) return;
    await (trackType == 'audio'
        ? client.selectStreams(partId, audioStreamID: streamID, allParts: true)
        : client.selectStreams(partId, subtitleStreamID: streamID, allParts: true));
  };
}

/// Writes the remembered language onto the show's Plex preferences, the same
/// fields the metadata-edit UI exposes under Advanced.
///
/// Issue #1393 argued that an in-player track change must not silently rewrite
/// the series prefs. It no longer does so silently: this runs only while the
/// profile's "Spiegel naar Plex" is on, and only for episodes. Without it the
/// choice would never reach Android, Windows or the official Plex clients,
/// because iCloud key-value sync is Apple-only.
///
/// Only on a server the active profile owns (the owner rule, see
/// `MultiServerManager.canManageServerMetadata`); the prefs are the item's,
/// shared by every user of the server.
///
/// A mirror, never the authority (DEC-109 lid 6). A failed write is logged by
/// the caller and leaves the Pleya preference exactly as it was; nothing here
/// rolls anything back, and nothing reads Plex's answer back as truth.
@visibleForTesting
SeriesLanguagePersister plexSeriesLanguagePersister(PlexClient? Function() resolve) {
  return ({required String seriesRatingKey, String? audioLanguage, String? subtitleLanguage, int? subtitleMode}) async {
    final client = resolve();
    if (client == null) return;
    // Item prefs are canonical server data: only the owner mirrors them. For
    // anyone else this is a silent skip, not a refused write in the log.
    if (client.canManageServerMetadata?.call() != true) return;

    if (!(await PleyaProfileLanguagePreferenceStore.read()).mirrorToPlex) return;

    final prefs = <String, String>{
      'audioLanguage': ?audioLanguage,
      'subtitleLanguage': ?subtitleLanguage,
      if (subtitleMode != null) 'subtitleMode': '$subtitleMode',
    };
    if (prefs.isEmpty) return;

    await client.updateMetadataPrefs(seriesRatingKey, prefs);
  };
}

class VideoPlayerScreen extends StatefulWidget {
  final MediaItem metadata;
  final AudioTrack? preferredAudioTrack;
  final SubtitleTrack? preferredSubtitleTrack;
  final SubtitleTrack? preferredSecondarySubtitleTrack;
  final int selectedMediaIndex;
  final String? selectedMediaSourceId;
  final bool isOffline;

  /// Whether [metadata]'s view offset was read from the backend during this
  /// launch, rather than carried in from a list or detail snapshot. Feeds
  /// [BackendResumeProgress.isFresh]; a stale offset must not outrank newer
  /// local progress.
  final bool resumeProgressIsFresh;

  /// Quality preset override for this playback. When `null`, the screen uses
  /// the user's [SettingsService.defaultQualityPreset].
  final TranscodeQualityPreset? selectedQualityPreset;

  /// Audio stream ID to pass to the transcoder when [selectedQualityPreset]
  /// is non-original. When `null`, the playback service picks the `selected`
  /// Plex audio track (fallback: first).
  final int? selectedAudioStreamId;

  /// Present iff this screen plays live TV; carries the whole live launch
  /// state (see [LiveTvSessionArgs]).
  final LiveTvSessionArgs? live;

  /// Reports, once, that playback never started (hoofdstuk 15 of
  /// docs/tvos-unified-experience.md).
  ///
  /// The player says only *that* it failed; it is told nothing about groups,
  /// sources or alternatives, and it neither offers nor takes one. Hoofdstuk
  /// 4.4 keeps source choice strictly before this route, so the activation site
  /// — which is the only thing holding the live group — owns the
  /// "[ Andere bron kiezen ]" offer after this screen is gone. Null for every
  /// launch that did not come through a unified activation, which is all of
  /// them today except that one.
  final VoidCallback? onPlaybackInitFailed;

  /// Explicit start position, from a Playback Handoff (A-23). Outranks every
  /// local and backend progress value in [PlaybackResumeResolver].
  final Duration? startPosition;

  /// Set when this playback answers a handoff; the first time it plays, the
  /// sending phone is told so it can stop.
  final String? handoffId;

  /// The title this item belongs to when it has more than one source: what
  /// follows it, and which copies hear about its progress. The choice of a
  /// source stays outside the player (hoofdstuk 4.4), which only asks.
  final UnifiedTitlePlayback? unifiedTitle;

  bool get isLive => live != null;

  const VideoPlayerScreen({
    super.key,
    required this.metadata,
    this.preferredAudioTrack,
    this.preferredSubtitleTrack,
    this.preferredSecondarySubtitleTrack,
    this.selectedMediaIndex = 0,
    this.selectedMediaSourceId,
    this.isOffline = false,
    this.resumeProgressIsFresh = false,
    this.selectedQualityPreset,
    this.selectedAudioStreamId,
    this.live,
    this.onPlaybackInitFailed,
    this.startPosition,
    this.handoffId,
    this.unifiedTitle,
  });

  @override
  State<VideoPlayerScreen> createState() => VideoPlayerScreenState();
}

class VideoPlayerScreenState extends State<VideoPlayerScreen> with WidgetsBindingObserver, MountedSetStateMixin {
  static const int _liveEdgeThresholdSeconds = 5;

  /// Guards [_notePlaybackInitFailed] against a retry chain reporting twice.
  bool _reportedPlaybackInitFailure = false;

  /// Tells the activation site that playback never started. Idempotent: a live
  /// fallback that fails at every level, or an error arriving after the start
  /// path already gave up, must not produce two offers.
  void _notePlaybackInitFailed() {
    if (_reportedPlaybackInitFailure) return;
    _reportedPlaybackInitFailure = true;
    widget.onPlaybackInitFailed?.call();
  }

  // Track the currently active video to guard against duplicate navigation
  static String? _activeId;
  static int? _activeMediaIndex;

  static String? get activeId => _activeId;
  static int? get activeMediaIndex => _activeMediaIndex;

  Player? player;
  bool _isPlayerInitialized = false;

  /// Subtitle size changed while playing (the settings screen on phone, tablet
  /// and Mac, or an iCloud sync): apply it now instead of at the next title.
  final ValueNotifier<int>? _subtitleFontSizeSetting = SettingsService.instanceOrNull?.listenable(
    SettingsService.subtitleFontSize,
  );
  String? _playerInitializationError;
  late MediaItem _currentMetadata;
  MediaItem? _nextEpisode;
  MediaItem? _previousEpisode;
  bool _isLoadingNext = false;
  bool _isLoadingPrevious = false;

  // In-flight media-source transition. At most one can run at a time: the
  // entry guards make reload / transcode-restart / channel-switch mutually
  // exclusive instead of relying on three independent booleans. Written
  // through the setter so an end-of-video signal that arrived mid-transition
  // gets replayed once the transition settles (see [_pendingCompletion]).
  _PlaybackTransition _playbackTransitionState = _PlaybackTransition.idle;
  _PlaybackTransition get _playbackTransition => _playbackTransitionState;
  set _playbackTransition(_PlaybackTransition value) {
    final wasBusy = _playbackTransitionState != _PlaybackTransition.idle;
    _playbackTransitionState = value;
    if (wasBusy && value == _PlaybackTransition.idle && _pendingCompletion) {
      scheduleMicrotask(() => _retryPendingCompletion('transition idle'));
    }
  }

  /// An end-of-video signal that could not be handled when it arrived (a media
  /// transition was in flight, or the still-watching prompt owned the screen).
  /// mpv flips `eof-reached` only once per file, so dropping it would disable
  /// autoplay for the rest of the item.
  bool _pendingCompletion = false;

  /// Most recent adjacent-episode load, so end-of-video handling can wait for
  /// it instead of closing the player on a next episode that has not resolved
  /// yet (short episodes finish before the fire-and-forget fetch returns).
  Future<void>? _adjacentEpisodesLoad;

  bool _playbackIntentShouldPlay = true;

  bool _showPlayNextDialog = false;
  bool _isPhone = false;
  late int _effectiveSelectedMediaIndex;

  /// Media source id to request on the next resolve: the caller's initial
  /// selection, then re-synced to the session's post-fallback effective id
  /// by [_commitPlaybackSession]. Post-resolve consumers must read
  /// `_playbackSession.mediaSourceId`, never this field.
  String? _requestedMediaSourceId;
  bool get _offlineLibraryMode => widget.isOffline;

  // Transcode / quality state
  late TranscodeQualityPreset _selectedQualityPreset;

  /// Set when the user picks "Try lower quality" on a playback error; forces the
  /// next [_initializePlayer] to start one preset down instead of recomputing
  /// from defaults. Cleared once consumed.
  TranscodeQualityPreset? _forcedQualityOverride;
  int? _selectedAudioStreamId;
  AudioTrack? _preferredAudioTrack;
  SubtitleTrack? _preferredSubtitleTrack;
  SubtitleTrack? _preferredSecondarySubtitleTrack;
  bool _serverSupportsTranscoding = false;
  bool _serverSupportsAudioSelection = false;
  bool _serverSupportsSubtitleSelection = false;
  // Kicked off early in `_initializePlayer` for online non-live playback so
  // the metadata fetch (and transcode-decision HTTP, if non-original preset)
  // overlaps with MPV property configuration. Awaited inside `_startPlayback`
  // immediately before `player.open()` needs the video URL.
  Future<PlaybackContext>? _playbackDataFuture;

  // The item currently loaded in the player: resolver output + effective
  // selections, swapped atomically by [_commitPlaybackSession]. Null until
  // the first resolve lands and always null for live TV (which tunes
  // through its own path). The getters below denormalize it for the many
  // existing read sites.
  PlaybackSession? _playbackSession;

  /// Brings the player back when the server took its stream away.
  late final LostStreamRecovery _lostStream = LostStreamRecovery(
    epoch: () => (_playbackGeneration, player),
    reopen: _reopenLostStream,
    giveUp: _askAboutLostStream,
    leave: () {
      if (mounted && !_isExiting.value) unawaited(_handleBackButton());
    },
  );
  VoidCallback? _releaseAssistantPlayback;
  final String _assistantPlaybackSessionId = generateSessionIdentifier();
  final AssistantPlaybackRevision _assistantPlaybackChanges = AssistantPlaybackRevision();
  void Function()? _stopAssistantPlaybackRevision;
  Player? _assistantRegisteredPlayer;
  int _playbackGeneration = 0;
  // Fired in parallel with MPV setup so the OS audio-focus negotiation
  // (~90ms on Android) doesn't sit on the critical path. Awaited before
  // `player.open()` so the semantics are unchanged — we just eat the cost
  // during otherwise-idle setup time.
  Future<void>? _audioFocusFuture;
  late final String _playbackSessionIdentifier;
  late String _playbackTranscodeSessionId;
  StreamSubscription<PlayerError>? _errorSubscription;
  StreamSubscription<bool>? _playingSubscription;
  StreamSubscription<bool>? _completedSubscription;
  StreamSubscription<dynamic>? _mediaControlSubscription;
  StreamSubscription<AppleTvRemotePlayPauseAction>? _appleTvPlayPauseSubscription;
  StreamSubscription<bool>? _bufferingSubscription;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<void>? _playbackRestartSubscription;
  StreamSubscription<void>? _backendSwitchedSubscription;
  TrackManager? _trackManager;
  AudioOutputCoordinator? _audioOutput;
  SubtitleOverrideCoordinator? _subtitleOverride;
  StreamSubscription<PlayerLog>? _logSubscription;
  StreamSubscription<void>? _sleepTimerSubscription;
  StreamSubscription<bool>? _mediaControlsPlayingSubscription;
  StreamSubscription<Duration>? _mediaControlsPositionSubscription;
  StreamSubscription<double>? _mediaControlsRateSubscription;
  StreamSubscription<bool>? _mediaControlsSeekableSubscription;
  StreamSubscription<Tracks>? _mediaControlsTracksSubscription;
  StreamSubscription<TrackSelection>? _mediaControlsTrackSubscription;
  StreamSubscription<Map<String, bool>>? _serverStatusSubscription;
  bool _isHandlingBack = false;

  /// Set just before this screen replaces itself with another player route
  /// (the fallback pushReplacement paths). Dispose then skips the app-level
  /// player-exit side effects because the replacement continues the session.
  bool _isReplacingWithVideo = false;
  ScrubPreviewSource? _scrubPreviewSource;

  /// Live TV session state (tune identity, heartbeats, capture buffer,
  /// retry ladder) — inert for VOD screens. See [LiveTvSessionState].
  late final LiveTvSessionState _live = LiveTvSessionState(widget.live);

  /// Coalesces rapid relative live-TV skips into a single transcode re-open so
  /// mashing skip-forward can't compound into an overshoot to live (#1253).
  /// Lazily built; its closures read the current live state on each call.
  late final LiveSeekAccumulator _liveSeek = LiveSeekAccumulator(
    seek: _runLiveSeek,
    currentEpoch: () => _rawPositionEpoch,
    positionSeconds: () => player?.state.position.inSeconds ?? 0,
    bounds: _liveSeekBounds,
    onChanged: _onLiveSeekTargetChanged,
  );

  final AutoPlayCountdown _autoPlayCountdown = AutoPlayCountdown();

  // End-of-video Play Next latch. Completion comes from the player EOF signal;
  // position ticks only re-arm once playback is more than 2s from the end.
  final CompletionLatch _completionLatch = CompletionLatch(rearmWindowMs: 2000);

  late final FocusNode _playNextCancelFocusNode;
  late final FocusNode _playNextConfirmFocusNode;
  bool _sheetOpen = false;
  // Play Next waits for the active player layer to release directional focus.
  bool get _tvContentStripOpen => PlatformDetector.isTV() && _chromeController.contentStripVisible;
  bool get _playNextAutoFocusBlocked => _chromeController.tvInfoPanelOpen || _sheetOpen || _tvContentStripOpen;
  late final DeferredFocusGate _playNextFocusGate = DeferredFocusGate(
    isBlocked: () => _playNextAutoFocusBlocked,
    request: () => WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_showPlayNextDialog) return;
      if (_playNextAutoFocusBlocked) {
        _playNextFocusGate.ask();
        return;
      }
      if (_playNextCancelFocusNode.hasFocus || _playNextConfirmFocusNode.hasFocus) return;
      _playNextConfirmFocusNode.requestFocus();
    }),
  );

  bool _showStillWatchingPrompt = false;
  int _stillWatchingCountdown = 30;
  Timer? _stillWatchingTimer;
  late final FocusNode _stillWatchingPauseFocusNode;
  late final FocusNode _stillWatchingContinueFocusNode;

  // Screen-level focus node: persists across loading/initialized phases so
  // key events never escape the video player route.
  late final FocusNode _screenFocusNode;

  // VLC-style in-player toast controller (rate changes, backend switch, etc.).
  final PlayerToastController _toastController = PlayerToastController();
  late final DeferredSubtitleLoader _deferredSubtitles = DeferredSubtitleLoader(attach: _attachDeferredSubtitle)
    ..addListener(_onDeferredSubtitleStatus);
  Timer? _deferredSubtitleNotice;
  bool _reclaimingFocus = false;

  // Cached setting: when false on Windows/Linux, ESC should not exit the player
  bool _videoPlayerNavigationEnabled = false;

  // App lifecycle state tracking
  bool _wasPlayingBeforeInactive = false;
  // Guards _wasPlayingBeforeInactive against the second 'hidden' event that
  // fires on the way back to foreground (paused → hidden → inactive → resumed):
  // re-capturing there would clobber "was playing" with the paused state.
  bool _backgroundPauseCaptured = false;
  bool _hiddenForBackground = false;
  bool _mediaControlsSuspendedForTvBackground = false;
  bool _resumeFromSuspendedMediaControlOnForeground = false;
  bool _resumeAfterAppleAudioSessionPause = false;
  DateTime? _lastPlaybackPauseAt;
  bool _autoPipEnabled = false;
  bool _exitFullscreenOnPlayerClose = false;
  bool _androidAutoPipTransitionInFlight = false;
  bool _pipFiltersPrepared = false;
  VoidCallback? _autoPipEnteringCallback;
  int _rewindOnResume = 0;
  Future<void> _lifecycleTransition = Future<void>.value();

  /// Counts lifecycle events as they arrive, before any of them is handled.
  /// A queued transition compares its own number against this to find out that
  /// the world moved on while it was waiting.
  int _lifecycleEventSequence = 0;

  /// Whether the most recent lifecycle event put the app on screen. Set
  /// synchronously with [_lifecycleEventSequence], because the whole point is
  /// to know the truth at the moment a queued handler finally runs.
  bool _lifecycleLatestIsForeground = true;
  String _playerBackendLabel = 'unknown';
  Timer? _tvBackgroundMediaControlResumeTimer;

  /// Whether to skip lifecycle actions because PiP is active or about to start.
  /// Apple auto-PiP is system-initiated during the background transition, and
  /// Android auto-PiP on API 26-30 has a brief native transition window before
  /// onPipChanged fires.
  bool get _shouldSkipForPip =>
      PipService().isPipActive.value ||
      ((Platform.isIOS || Platform.isMacOS) && _autoPipEnabled) ||
      (Platform.isAndroid && _androidAutoPipTransitionInFlight);

  MediaControlsManager? _mediaControlsManager;
  final _systemSubtitleVisibility = ValueNotifier<bool>(true);
  PlaybackProgressTracker? _progressTracker;

  /// Local observation of whether this player may still write watch state.
  /// Rebuilt per tracked item alongside [_progressTracker].
  ObservedPlaybackAuthority? _playbackWriteAuthority;
  VideoFilterManager? _videoFilterManager;
  VideoDisplayPreferenceStore? _videoDisplayPreferenceStore;
  VideoPIPManager? _videoPIPManager;
  ShaderService? _shaderService;
  AmbientLightingService? _ambientLightingService;
  Size? _lastVideoLayoutSize;
  Size? _pendingVideoLayoutSize;
  Player? _lastVideoLayoutPlayer;
  bool _videoLayoutUpdateScheduled = false;
  double? _pinchStartZoomScale;
  int _pinchZoomActivationUpdateCount = 0;
  bool _isPinchZooming = false;
  bool _pinchZoomChanged = false;
  final EpisodeNavigationService _episodeNavigation = EpisodeNavigationService();

  WatchTogetherProvider? _watchTogetherProvider;

  CompanionRemoteProvider? _companionRemoteProvider;
  bool _handoffAcknowledged = false;
  VoidCallback? _savedOnHome;

  /// A phone that follows an Apple TV plays muted until "Geluid aan" (A-23e).
  final FlyFollowMute _flyMute = FlyFollowMute();

  /// A fly session that opens now; a second phone that asks meanwhile waits for it.
  Future<bool>? _flySessionOpening;

  /// Backend-neutral lookup. Returns whichever client (Plex or Jellyfin)
  /// owns this item. Used by the playback-init path in [_initializePlayer].
  MediaServerClient? _getMediaServerClient(BuildContext context) {
    final id = _currentMetadata.serverId;
    if (id == null) return null;
    return context.read<MultiServerProvider>().serverManager.getClient(ServerId(id));
  }

  /// The TMDB and TVDB numbers of the show [item] belongs to, as [client]
  /// reports them: what a series language choice is shared on across servers
  /// (DEC-XXX). Asked once a show; a server that does not answer in time
  /// leaves the choice on its own server and is asked again next time.
  final Map<String, Future<ExternalIds?>> _seriesIds = {};

  Future<ExternalIds?> _seriesIdsOf(MediaServerClient client, MediaItem item) {
    final showId = item.grandparentId;
    if (!item.isEpisode || showId == null || client.serverId.value != item.serverId) return Future.value();
    final key = '${item.serverId}:$showId';
    return _seriesIds[key] ??= () async {
      try {
        return await client.fetchExternalIds(showId).timeout(const Duration(seconds: 3));
      } catch (e) {
        unawaited(_seriesIds.remove(key));
        appLogger.d('No provider numbers for the series of ${item.id}', error: e);
        return null;
      }
    }();
  }

  MediaServerClient? _getOnlineMediaServerClient(BuildContext context) {
    final id = _currentMetadata.serverId;
    if (id == null) return null;
    final manager = context.read<MultiServerProvider>().serverManager;
    if (!manager.isClientOnline(ServerId(id))) return null;
    return manager.getClient(ServerId(id));
  }

  // Denormalized views over the committed [PlaybackSession]. Read sites
  // keep their historical names; live TV (no session) gets the defaults.
  PlaybackContext? get _playbackContext => _playbackSession?.context;
  bool get _isTranscoding => _playbackSession?.isTranscoding ?? false;
  bool get _effectiveIsOffline => _playbackSession?.isOffline ?? false;
  String? get _playbackPlaySessionId => _playbackSession?.playSessionId;
  String? get _playbackPlayMethod => _playbackSession?.playMethod;
  List<MediaVersion> get _availableVersions => _playbackSession?.availableVersions ?? const [];
  MediaSourceInfo? get _currentMediaInfo => _playbackSession?.mediaInfo;

  bool get _usesLocalPlaybackSource => _effectiveIsOffline;

  bool get _isOfflinePlayback => _offlineLibraryMode || _effectiveIsOffline;

  /// Atomically publish a freshly opened [PlaybackSession] and refine the
  /// selection-intent fields from what the backend actually delivered
  /// (clamped version index, active audio stream, post-fallback preset).
  ///
  /// Reload-style flows call this from the open boundary: a failure before
  /// the commit leaves the previous session — and everything derived from
  /// it — untouched, so there is nothing to roll back.
  void _commitPlaybackSession(PlaybackSession session) {
    final previous = _playbackSession;
    _playbackSession = session;
    PlaybackSession.handOver(
      previous: previous,
      next: session,
      playerAlive: mounted,
      lostStream: _lostStream,
      playing: _playbackIntentShouldPlay,
    );
    _effectiveSelectedMediaIndex = session.mediaIndex;
    _requestedMediaSourceId = session.mediaSourceId;
    _selectedQualityPreset = session.qualityPreset;
    _selectedAudioStreamId = session.audioStreamId;
    _registerAssistantPlayback();
  }

  ScrubFrame? _getThumbnailData(Duration time) => _scrubPreviewSource?.getFrame(time);

  int _beginPlaybackGeneration({bool isMediaReload = false}) {
    // A new attempt owns playback from here on, so a completion deferred for
    // the file it replaces must not be replayed against it.
    _pendingCompletion = false;
    if (!isMediaReload) _playbackTransition = _PlaybackTransition.idle;
    return ++_playbackGeneration;
  }

  /// Start a new playback attempt: bumps the generation and captures the
  /// owning player so async continuations can check [_PlaybackAttempt.isCurrent]
  /// uniformly instead of threading (generation, player) pairs around.
  _PlaybackAttempt _beginPlaybackAttempt(Player currentPlayer, {bool isMediaReload = false}) {
    return _PlaybackAttempt._(this, _beginPlaybackGeneration(isMediaReload: isMediaReload), currentPlayer);
  }

  bool _isCurrentPlaybackGeneration(int generation, Player currentPlayer) {
    return mounted && player == currentPlayer && _playbackGeneration == generation;
  }

  Future<void> _playWithPlaybackIntent(Player currentPlayer) {
    _playbackIntentShouldPlay = true;
    return currentPlayer.play();
  }

  Future<void> _pauseWithPlaybackIntent(Player currentPlayer) {
    _playbackIntentShouldPlay = false;
    return currentPlayer.pause();
  }

  Future<void> _playOrPauseWithPlaybackIntent(Player currentPlayer) {
    _playbackIntentShouldPlay = !currentPlayer.state.playing;
    return currentPlayer.playOrPause();
  }

  final ValueNotifier<bool> _isBuffering = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _hasFirstFrame = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _isExiting = ValueNotifier<bool>(false);
  final PlayerChromeController _chromeController = PlayerChromeController();

  @override
  void initState() {
    super.initState();

    _systemSubtitleVisibility.addListener(_onSystemSubtitleVisibilityChanged);
    _subtitleFontSizeSetting?.addListener(_onSubtitleFontSizeChanged);
    _currentMetadata = widget.metadata;
    _activeId = widget.metadata.id;
    _activeMediaIndex = widget.selectedMediaIndex;
    _effectiveSelectedMediaIndex = widget.selectedMediaIndex;
    _requestedMediaSourceId = widget.selectedMediaSourceId;

    // Reused across in-place quality/version/audio switches so the
    // server-side transcode session is preserved.
    _playbackSessionIdentifier = generateSessionIdentifier();
    _playbackTranscodeSessionId = generateSessionIdentifier();
    _selectedAudioStreamId = widget.selectedAudioStreamId;
    _preferredAudioTrack = widget.preferredAudioTrack;
    _preferredSubtitleTrack = widget.preferredSubtitleTrack;
    _preferredSecondarySubtitleTrack = widget.preferredSecondarySubtitleTrack;
    _selectedQualityPreset = widget.selectedQualityPreset ?? TranscodeQualityPreset.original;

    _playNextCancelFocusNode = FocusNode(debugLabel: 'PlayNextCancel');
    _playNextConfirmFocusNode = FocusNode(debugLabel: 'PlayNextConfirm');

    _stillWatchingPauseFocusNode = FocusNode(debugLabel: 'StillWatchingPause');
    _stillWatchingContinueFocusNode = FocusNode(debugLabel: 'StillWatchingContinue');

    // Screen-level focus node that wraps the entire build output.
    // Ensures a single stable focus target across loading → initialized phases.
    _screenFocusNode = FocusNode(debugLabel: 'VideoPlayerScreen');
    _screenFocusNode.addListener(_onScreenFocusChanged);
    _chromeController.addListener(() {
      _syncSubtitleLift();
      _playNextFocusGate.retry();
    });

    appLogger.d('VideoPlayerScreen initialized for: ${_currentMetadata.title}');
    if (_preferredAudioTrack != null) {
      appLogger.d(
        'Preferred audio track: ${_preferredAudioTrack!.title ?? _preferredAudioTrack!.id} (${_preferredAudioTrack!.language ?? "unknown"})',
      );
    }
    if (_preferredSubtitleTrack != null) {
      final subtitleDesc = _preferredSubtitleTrack!.id == "no"
          ? "OFF"
          : "${_preferredSubtitleTrack!.title ?? _preferredSubtitleTrack!.id} (${_preferredSubtitleTrack!.language ?? "unknown"})";
      appLogger.d('Preferred subtitle track: $subtitleDesc');
    }

    try {
      final playbackState = context.read<PlaybackStateProvider>();

      // Defer both operations until after the first frame to avoid calling
      // notifyListeners() during build
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // Keep the queue when this item belongs to it — that covers both
        // server-side queues (Plex `playQueueItemId`) and client-side
        // launcher-seeded queues (Jellyfin playlist/collection, with
        // synthetic ids tracked in the provider). For genuine standalone
        // playback (continue-watching, direct episode tap with no queue
        // launcher) clear any stale queue so prev/next stays consistent.
        final meta = _currentMetadata;
        if (playbackState.isItemInActiveQueue(meta)) {
          playbackState.setCurrentItem(meta);
        } else {
          playbackState.clearShuffle();
        }
      });
    } catch (e) {
      appLogger.d('Deferred playback state update (provider not ready)', error: e);
    }

    WidgetsBinding.instance.addObserver(this);

    _setupCompanionRemoteCallbacks();
    _setupAppleTvRemotePlaybackActions();

    _sleepTimerSubscription = SleepTimerService().onPrompt.listen((_) {
      if (mounted) _showStillWatchingDialog();
    });

    _initializePlayer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // Cache device type for safe access in dispose()
    try {
      _isPhone = PlatformDetector.isPhone(context);
    } catch (e) {
      appLogger.w('Failed to determine device type', error: e);
      _isPhone = false; // Default to tablet/desktop (all orientations)
    }

    // Update video filter when dependencies change (orientation, screen size, etc.)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _videoFilterManager?.debouncedUpdateVideoFilter();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    // Stamped for every event, before anything is queued: a handler that runs
    // later needs to know whether it is still describing the current world.
    _lifecycleEventSequence++;
    _lifecycleLatestIsForeground = state == AppLifecycleState.resumed;

    switch (state) {
      case AppLifecycleState.inactive:
        _recordLifecycleState('inactive');
        break;
      case AppLifecycleState.hidden:
        _recordLifecycleState('hidden');
        _enqueueLifecycleTransition('hidden', _handleAppHidden);
        break;
      case AppLifecycleState.paused:
        if (_shouldSkipForPip) {
          _recordLifecycleState('paused', action: 'skipped_for_pip');
          break;
        }
        if (Platform.isIOS && !PlatformDetector.isTV()) {
          // Background audio keeps playing (native vid=no) — keep the
          // lock-screen media controls and let the wakelock stay managed by
          // the OS; clearing controls here would kill the Now Playing card.
          _recordLifecycleState('paused', action: 'background_audio');
          break;
        }
        // We don't support background playback
        if (_shouldSuspendMediaControlsForTvBackground) {
          unawaited(_suspendMediaControlsForTvBackground('paused'));
        } else {
          unawaited(_mediaControlsManager?.clear());
        }
        unawaited(_setWakelock(false));
        _recordLifecycleState('paused', action: 'backgrounded');
        break;
      case AppLifecycleState.resumed:
        _recordLifecycleState('resumed');
        _enqueueLifecycleTransition('resumed', _handleAppResumed);
        break;
      case AppLifecycleState.detached:
        _recordLifecycleState('detached');
        // Safety net for a process teardown that never went through the exit
        // flow. Same conditions as every other lifecycle write, so a paused
        // player at an unchanged position still says nothing.
        _enqueueLifecycleTransition(
          'detached',
          (_) => _flushFinalPlaybackReportForLifecycle('detached', wasPlaying: player?.state.isActive ?? false),
        );
        break;
    }
  }

  Future<void> _initializePlayer() async {
    var initPhase = 'starting';
    try {
      if (mounted) {
        setState(() => _playerInitializationError = null);
      }
      initPhase = 'loading settings';
      final settingsService = await SettingsService.getInstance();
      if (!mounted) return;
      _videoPlayerNavigationEnabled = settingsService.read(SettingsService.videoPlayerNavigationEnabled);
      _autoPipEnabled = settingsService.read(SettingsService.autoPip);
      _exitFullscreenOnPlayerClose = settingsService.read(SettingsService.exitFullscreenOnPlayerClose);
      _rewindOnResume = settingsService.read(SettingsService.rewindOnResume);
      final bufferSizeMB = settingsService.read(SettingsService.bufferSize);
      final enableHardwareDecoding = settingsService.read(SettingsService.enableHardwareDecoding);
      final debugLoggingEnabled = settingsService.read(SettingsService.enableDebugLogging);
      final useExoPlayer = settingsService.read(SettingsService.useExoPlayer);

      if (Platform.isWindows) {
        initPhase = 'syncing display mode';
        _displayModeService = DisplayModeService(settingsService, FullscreenStateManager());
        await _displayModeService!.syncWithNative();
        if (!mounted) return;
        FullscreenStateManager().addListener(_onFullscreenChanged);
      }

      initPhase = 'creating player';
      final currentPlayer = Player(useExoPlayer: useExoPlayer);
      player = currentPlayer;
      _playerBackendLabel = currentPlayer.playerType;
      if (Platform.isAndroid && useExoPlayer) {
        await currentPlayer.setLogLevel(debugLoggingEnabled ? 'v' : 'warn');
        if (!mounted || player != currentPlayer) return;
      }

      // Kick off getPlaybackData() in parallel with the rest of MPV setup.
      // The network/DB work has no dependency on the player — it just needs
      // the context (providers), which is still safe to touch here because
      // no async gaps invalidate it before the calls below read it.
      // Skipped for live TV (has its own tune path) and offline (its own
      // branch in _startPlayback).
      if (!widget.isLive && !_offlineLibraryMode && mounted) {
        // Backend-neutral lookup so Jellyfin items also flow through here.
        // Plex-specific transcoder caching is gated on capabilities below;
        // Jellyfin's `streamHeaders` is empty because it embeds api_key in
        // the query string, while Plex returns the X-Plex-* identity headers.
        final genericClient = _getMediaServerClient(context);
        if (genericClient == null) {
          throw StateError('No client registered for ${_currentMetadata.serverId}');
        }
        // Single source of truth for showing quality controls and applying the
        // saved startup quality. Backends that cannot transcode always start at
        // Original even if the user picked a lower default quality.
        _serverSupportsTranscoding = genericClient.capabilities.videoTranscoding;
        _serverSupportsAudioSelection = genericClient.capabilities.sourceAudioSelection;
        _serverSupportsSubtitleSelection = genericClient.capabilities.sourceSubtitleSelection;
        final forcedPreset = _forcedQualityOverride;
        if (forcedPreset != null && _serverSupportsTranscoding) {
          // Error-recovery fallback wins over the saved default for this reload.
          _selectedQualityPreset = forcedPreset;
        } else if (widget.selectedQualityPreset == null) {
          _selectedQualityPreset = _serverSupportsTranscoding
              ? settingsService.read(SettingsService.defaultQualityPreset)
              : TranscodeQualityPreset.original;
        } else {
          _selectedQualityPreset = widget.selectedQualityPreset!;
        }
        _forcedQualityOverride = null;
        final playbackResolver = PlaybackSourceResolver(
          serverManager: context.read<MultiServerProvider>().serverManager,
          database: context.read<AppDatabase>(),
        );
        // A Pleya Server conversion starts where the player will: an explicit
        // start (a handoff, a resume carried from another source) wins over the
        // item's own offset, as it does in [resolveOpenResumePosition].
        final explicitStart = widget.startPosition;
        _playbackDataFuture = playbackResolver.resolve(
          metadata: genericClient.backend == MediaBackend.pleyaServer && explicitStart != null
              ? _currentMetadata.copyWith(viewOffsetMs: explicitStart.inMilliseconds)
              : _currentMetadata,
          selectedMediaIndex: _effectiveSelectedMediaIndex,
          selectedMediaSourceId: _requestedMediaSourceId,
          offlineLibraryMode: false,
          qualityPreset: _selectedQualityPreset,
          selectedAudioStreamId: _selectedAudioStreamId,
          selectSourceTracks: genericClient.backend == MediaBackend.pleyaServer
              ? (info) => _selectSourceTracksBeforeOpen(
                  info,
                  forPlayer: currentPlayer,
                  metadata: _currentMetadata,
                  isCurrent: () =>
                      mounted && player == currentPlayer && identical(_getMediaServerClient(context), genericClient),
                )
              : null,
          sessionIdentifier: _playbackSessionIdentifier,
          transcodeSessionId: _playbackTranscodeSessionId,
          startAtViewOffset: currentPlayer.keepsAbsoluteTimestamps,
        );
        // If MPV setup below throws before `_startPlayback` awaits this,
        // tell Dart we've "handled" the future so it's not reported as an
        // unhandled async error. The later `await` still receives the error.
        _playbackDataFuture!.ignore();
      }

      if (!mounted || player != currentPlayer) return;
      initPhase = 'configuring player';
      await currentPlayer.configureSubtitleFonts();
      await currentPlayer.setProperty('sub-ass', 'yes'); // Enable libass
      if (Platform.isAndroid && useExoPlayer) {
        final tunneledPlayback = settingsService.read(SettingsService.tunneledPlayback);
        await currentPlayer.setProperty('tunneled-playback', tunneledPlayback ? 'yes' : 'no');
      }
      if ((Platform.isAndroid && useExoPlayer) || Platform.isIOS || Platform.isMacOS) {
        final dvConversionMode = settingsService.read(SettingsService.dvConversionMode);
        await currentPlayer.setProperty('dv-conversion-mode', dvConversionMode.nativeValue);
      }
      if (Platform.isIOS || Platform.isMacOS) {
        await currentPlayer.setProperty('dv-conversion-log', debugLoggingEnabled ? 'yes' : 'no');
      }
      if (bufferSizeMB > 0) {
        final bufferSizeBytes = bufferSizeMB * 1024 * 1024;
        await currentPlayer.setProperty('demuxer-max-bytes', bufferSizeBytes.toString());
        final backBytes = bufferSizeBytes ~/ 4;
        await currentPlayer.setProperty('demuxer-max-back-bytes', backBytes.toString());
      }
      for (final MapEntry(:key, :value) in appleTvDemuxerLimits(
        isAppleTV: PlatformDetector.isAppleTV(),
        bufferSizeMB: bufferSizeMB,
      ).entries) {
        await currentPlayer.setProperty(key, value);
      }
      if (Platform.isAndroid) {
        // Cap demuxer buffers based on device heap to prevent OOM crashes.
        // Without limits, mpv defaults can consume 225MB+ just for demuxer
        // buffering, which combined with decoded frames and GPU textures
        // exhausts the process address space on memory-constrained devices.
        final heapMB = await PlayerAndroid.getHeapSize();
        if (!mounted || player != currentPlayer) return;
        if (heapMB > 0) {
          int autoBackMB;
          if (heapMB <= 256) {
            autoBackMB = 16;
          } else if (heapMB <= 512) {
            autoBackMB = 32;
          } else {
            autoBackMB = 48;
          }
          if (bufferSizeMB == 0) {
            int autoForwardMB;
            if (heapMB <= 256) {
              autoForwardMB = 32;
            } else if (heapMB <= 512) {
              autoForwardMB = 64;
            } else {
              autoForwardMB = 100;
            }
            await currentPlayer.setProperty('demuxer-max-bytes', '${autoForwardMB * 1024 * 1024}');
            await currentPlayer.setProperty('demuxer-max-back-bytes', '${autoBackMB * 1024 * 1024}');
          } else {
            // Manual mode: cap back-buffer relative to heap if 1/4 ratio is too high
            final maxBackBytes = min(bufferSizeMB * 1024 * 1024 ~/ 4, autoBackMB * 1024 * 1024);
            await currentPlayer.setProperty('demuxer-max-back-bytes', maxBackBytes.toString());
          }
        }
      }
      // requestAudioFocus initializes Android players, so start it only after
      // init-time ExoPlayer options above have been cached.
      if (Platform.isAndroid && !widget.isLive) {
        _audioFocusFuture = currentPlayer.requestAudioFocus();
        _audioFocusFuture!.ignore();
      }
      // ad_spdif/ao at warn even when debug logging is off: that is where mpv
      // reports the compressed renderer failing, and AudioOutputCoordinator
      // needs to hear it to fall back to PCM instead of leaving silence.
      await currentPlayer.setProperty(
        'msg-level',
        debugLoggingEnabled ? 'all=debug,ffmpeg/video=warn' : 'all=error,ad_spdif=warn,ao=warn',
      );
      await currentPlayer.setLogLevel(debugLoggingEnabled ? 'v' : 'warn');
      await currentPlayer.setProperty('hwdec', _getHwdecValue(enableHardwareDecoding));

      await currentPlayer.setProperty(
        'sub-font-size',
        settingsService.read(SettingsService.subtitleFontSize).toString(),
      );
      await currentPlayer.setProperty('sub-color', settingsService.read(SettingsService.subtitleTextColor));
      await currentPlayer.setProperty(
        'sub-border-size',
        settingsService.read(SettingsService.subtitleBorderSize).toString(),
      );
      await currentPlayer.setProperty('sub-border-color', settingsService.read(SettingsService.subtitleBorderColor));
      await currentPlayer.setProperty('sub-bold', settingsService.read(SettingsService.subtitleBold) ? 'yes' : 'no');
      await currentPlayer.setProperty(
        'sub-italic',
        settingsService.read(SettingsService.subtitleItalic) ? 'yes' : 'no',
      );
      final bgOpacity = (settingsService.read(SettingsService.subtitleBackgroundOpacity) * 255 / 100).toInt();
      final bgColor = settingsService.read(SettingsService.subtitleBackgroundColor).replaceFirst('#', '');
      await currentPlayer.setProperty(
        'sub-back-color',
        '#${bgOpacity.toRadixString(16).padLeft(2, '0').toUpperCase()}$bgColor',
      );
      if (settingsService.read(SettingsService.subtitleBackgroundOpacity) > 0) {
        await currentPlayer.setProperty('sub-border-style', 'background-box');
      }
      final configuredAssOverride = settingsService.read(SettingsService.subAssOverride).name;
      await currentPlayer.setProperty(
        'sub-ass-override',
        VideoFilterManager.subtitleAssOverrideForPlayer(
          configuredAssOverride,
          layerScaled: VideoFilterManager.platformScalesVideoLayer,
        ),
      );
      await currentPlayer.setProperty('sub-ass-video-aspect-override', '1');
      // sub-pos is owned by VideoFilterManager (crop/zoom compensation); a
      // direct write here would go stale in its diff-cache. Only write it
      // directly when no manager exists yet.
      // (Android keeps the direct write: the manager skips sub-pos there.)
      if (_videoFilterManager == null || Platform.isAndroid) {
        await currentPlayer.setProperty('sub-pos', settingsService.read(SettingsService.subtitlePosition).toString());
      } else {
        _videoFilterManager!.debouncedUpdateVideoFilter();
      }

      if (Platform.isIOS) {
        // No `audio-exclusive` here. It used to be set once at playback start,
        // which left two owners for one policy: the player deliberately skips
        // the option on iOS/tvOS while this wrote it anyway. It has no consumer
        // in the shipped libmpv either — the AO list is `audiounit,
        // avfoundation, lavc, null, pcm`, and only `coreaudio` and `wasapi`
        // read it — so an Apple TV log showed `audio-exclusive="yes"` next to a
        // route that never looked at it. Ownership now sits entirely in
        // PlayerNative.applyPassthrough, which sets it on the platforms that
        // act on it.

        // Rasterize subtitles at the video's resolution instead of the
        // display's; the OSD layer upscales them with the video.
        await currentPlayer.setProperty(
          'avfoundation-osd-video-res',
          settingsService.read(SettingsService.subtitleRenderResolution) == SubtitleRenderResolution.video
              ? 'yes'
              : 'no',
        );
        await currentPlayer.setProperty(
          'avfoundation-osd-max-height',
          avfoundationOsdMaxHeight(isAppleTV: PlatformDetector.isAppleTV()).toString(),
        );
      }

      // Honour dialogue normalization when decoding Dolby. FFmpeg's AC-3/E-AC-3
      // decoder ships with `target_level=0`, which its own documentation spells
      // "not applied", so Pleya was the only party in the chain ignoring the
      // level the mixing engineer wrote into the stream — a receiver decoding
      // the same bitstream does apply it. Measured on an E-AC-3 title with
      // dialnorm -27 the difference is exactly 4,0 dB, and it varies per title
      // (-27, -28 and -31 across four files), which is precisely why a fixed
      // compensation constant would be wrong. Setting the reference to -31
      // makes the decoded route land where the bitstream route lands, per
      // title, with no filter and no compression.
      //
      // Only `ac3` and `eac3` expose the option; `truehd`, `mlp` and `dts` do
      // not, and fall through to the loudness stage below. mpv applies this at
      // decoder init, so it has to be set before loadfile.
      await currentPlayer.setProperty('ad-lavc-o', 'target_level=-31');

      // DEC-111 (7): a coordinator per title, and its title boundary comes
      // first. The previous title's evidence has to be gone before
      // setAudioNormalization plans, and this title's lookup only runs after
      // loadfile.
      _audioOutput?.dispose();
      final audioOutput = AudioOutputCoordinator(
        player: currentPlayer,
        settings: settingsService,
        onPassthroughUnavailable: () {
          if (mounted) showAppSnackBar(context, t.videoSettings.audioPassthroughUnavailable);
        },
      );
      _audioOutput = audioOutput;
      await audioOutput.beginTitle();

      // Loudness next, and unconditionally: the filter chain lives in the
      // shared mpv core, so an empty chain still has to clear whatever the
      // previous title left behind. Writing it before the output path is what
      // keeps `af` from landing after `audio-spdif`, which mpv reports as a
      // passthrough failure.
      final loudness = audioLoudnessPrefs(settingsService);
      await currentPlayer.setAudioNormalization(loudness);

      // Audio output path: Dolby bitstream, multichannel PCM or stereo. Runs
      // before loadfile because the Apple audio output samples the route once
      // at init — a session widened afterwards no longer helps.
      await audioOutput.prepare(audioCodec: _preferredAudioCodec());

      // Passthrough wins from loudness normalization (DEC-013), so say so
      // rather than leaving the user with a setting that quietly does nothing.
      // The player hands this out once per session, at the transition.
      if (currentPlayer.consumeNormalizationSuspendedNotice() && mounted) {
        showAppSnackBar(context, t.videoSettings.audioNormalizationSuspended);
      }

      // HDR is controlled via custom hdr-enabled property on iOS/macOS/Windows
      if (Platform.isIOS || Platform.isMacOS || Platform.isWindows) {
        final enableHDR = settingsService.read(SettingsService.enableHDR);
        await currentPlayer.setProperty('hdr-enabled', enableHDR ? 'yes' : 'no');
      }

      final audioSyncOffset = settingsService.read(SettingsService.audioSyncOffset);
      if (audioSyncOffset != 0) {
        final offsetSeconds = audioSyncOffset / 1000.0;
        await currentPlayer.setProperty('audio-delay', offsetSeconds.toString());
      }

      final subtitleSyncOffset = settingsService.read(SettingsService.subtitleSyncOffset);
      if (subtitleSyncOffset != 0) {
        final offsetSeconds = subtitleSyncOffset / 1000.0;
        await currentPlayer.setProperty('sub-delay', offsetSeconds.toString());
      }

      if (PlatformDetector.isDesktopOS()) {
        await currentPlayer.setProperty('screenshot-directory', '~/Pictures');
      }

      final customMpvConfig = SettingsService.parseMpvConfigText(settingsService.read(SettingsService.mpvConfigText));
      _subtitleOverride?.dispose();
      await applyCustomMpvConfigWithSubtitleOverride(
        player: currentPlayer,
        configuredAssOverride: configuredAssOverride,
        customMpvConfig: customMpvConfig,
        onCoordinator: (coordinator) => _subtitleOverride = coordinator,
      );

      // Unity, always. A boost above it is a gain stage in the loudness chain
      // (`AudioLoudness.boostPercent`), where the limiter can still see it;
      // mpv's software volume sits behind every filter and scales cubically.
      await currentPlayer.setProperty('volume-max', kNormalVolumeMax.toString());
      await currentPlayer.setVolume(settingsService.read(SettingsService.volume));

      if (!mounted || player != currentPlayer) return;

      initPhase = 'wiring player streams';
      await _wirePlayerStreams(
        currentPlayer: currentPlayer,
        settingsService: settingsService,
        useExoPlayer: useExoPlayer,
      );
      if (!mounted || player != currentPlayer) return;

      if (mounted) {
        setState(() {
          _isPlayerInitialized = true;
        });

        // Restart sleep timer if we're starting a new playback session
        SleepTimerService().restartIfNeeded(() => unawaited(_pauseWithPlaybackIntent(currentPlayer)));

        // Enable wakelock to prevent screen from turning off during playback
        unawaited(_setWakelock(true));
        appLogger.d('Wakelock enabled for video playback');
      }

      initPhase = 'starting playback';
      await _startPlayback();
      if (!mounted || player != currentPlayer) return;

      // Set fullscreen mode and orientation based on rotation lock setting
      initPhase = 'applying orientation';
      if (mounted) {
        try {
          // Check rotation lock setting before applying orientation
          final isRotationLocked = settingsService.read(SettingsService.rotationLocked);

          if (isRotationLocked) {
            // Locked: Apply landscape orientation only
            OrientationHelper.setLandscapeOrientation();
          } else {
            // Unlocked: Allow all orientations immediately
            unawaited(OrientationHelper.allowAllOrientations());
            unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
          }
        } catch (e) {
          appLogger.w('Failed to set orientation', error: e);
          // Don't crash if orientation fails - video can still play
        }
      }

      if (!mounted || player != currentPlayer) return;
      // Player streams are wired before open so broadcast first-frame events
      // cannot be dropped. Service init follows immediately after open.
      // `_loadAdjacentEpisodes` depends on the play queue being in state
      // (EpisodeNavigationService bails when !isQueueActive), so chain it
      // after `_ensurePlayQueue`. Both stay fire-and-forget so HTTP latency
      // is off the critical path; the user can't hit next/previous buttons
      // until after first frame anyway.
      unawaited(
        _ensurePlayQueue().whenComplete(() {
          if (mounted) unawaited(_startAdjacentEpisodesLoad());
        }),
      );
      initPhase = 'initializing playback services';
      await _initializeServices();
    } catch (e, st) {
      appLogger.e('Failed to initialize player during $initPhase', error: e, stackTrace: st);
      if (mounted) {
        setState(() {
          _isPlayerInitialized = false;
          _playerInitializationError = _safePlaybackErrorMessage(e);
        });
      }
    }
  }

  /// Windows display mode matching service.
  DisplayModeService? _displayModeService;

  /// Android display frame-rate matching state (retry counter, applied
  /// latch, MediaSession pause-suppression window) — see [FrameRateMatcher].
  final FrameRateMatcher _frameRate = FrameRateMatcher();

  Future<Duration?> _pauseAndHidePlayerForRouteExit() async {
    final currentPlayer = player;
    if (currentPlayer == null || !_isPlayerInitialized) return null;

    final exitPosition = currentPlayer.state.position;
    if (currentPlayer.state.isActive) {
      try {
        await _pauseWithPlaybackIntent(currentPlayer);
      } catch (e, st) {
        appLogger.w('Failed to pause player during route exit', error: e, stackTrace: st);
      }
    }

    if (!mounted || currentPlayer != player) return exitPosition;

    if (Platform.isAndroid && PlatformDetector.isTV()) {
      try {
        await currentPlayer.setVisible(false);
      } catch (e, st) {
        appLogger.w('Failed to hide Android TV player surface during route exit', error: e, stackTrace: st);
      }
    }

    return exitPosition;
  }

  Future<void> _disposePlayerBeforeRoutePop() async {
    final playerToDispose = player;
    player = null;
    _isPlayerInitialized = false;
    if (playerToDispose == null) return;

    await playerToDispose.dispose();
  }

  /// Handle back button press
  /// For non-host participants in Watch Together, shows leave session confirmation
  Future<void> _handleBackButton() async {
    if (_showPlayNextDialog || _showStillWatchingPrompt) {
      _dismissPlaybackPromptForBack();
      return;
    }
    if (_isHandlingBack) return;
    _isHandlingBack = true;
    try {
      // For non-host participants, show leave session confirmation
      if (_watchTogetherProvider != null && _watchTogetherProvider!.isInSession && !_watchTogetherProvider!.isHost) {
        // A phone that follows an Apple TV just stops following (A-23e): no
        // question, and leaving first keeps the exit's pause off the Apple TV.
        final confirmed =
            leavesWithoutConfirm(_watchTogetherProvider!) ||
            await showConfirmDialog(
              context,
              title: t.watchTogether.leaveSessionQuestion,
              message: t.watchTogether.leaveSessionConfirm,
              confirmText: t.watchTogether.leave,
              isDestructive: true,
            );

        if (confirmed && mounted) {
          await _watchTogetherProvider!.leaveSession();
          if (mounted) {
            final navigator = Navigator.of(context);
            if (navigator.canPop()) {
              _isExiting.value = true;
              final exitPosition = await _pauseAndHidePlayerForRouteExit();
              if (!mounted) return;
              // Fired, not awaited. The picture is already gone here and the
              // library is not back yet, so every millisecond spent on the
              // network is a millisecond of black screen. The tracker bounds
              // the write itself and queues what does not land.
              unawaited(_sendStoppedProgressOnce(positionOverride: exitPosition));
              await _restoreSystemUiAndOrientation();
              if (!mounted) return;
              await _disposePlayerBeforeRoutePop();
              if (!mounted) return;
              navigator.pop(true);
            }
          }
        }
        return;
      }

      // Default behavior for hosts or non-session users
      if (!mounted) return;
      final navigator = Navigator.of(context);
      if (navigator.canPop()) {
        _isExiting.value = true;
        final exitPosition = await _pauseAndHidePlayerForRouteExit();
        if (!mounted) return;
        // Fired, not awaited — same reason as the leave-session path above.
        unawaited(_sendStoppedProgressOnce(positionOverride: exitPosition));
        await _restoreSystemUiAndOrientation();
        if (!mounted) return;
        await _disposePlayerBeforeRoutePop();
        if (!mounted) return;
        navigator.pop(true);
      }
    } finally {
      _isHandlingBack = false;
    }
  }

  Future<void> _restoreSystemUiAndOrientation() async {
    if (PlatformDetector.isDesktopOS() && _exitFullscreenOnPlayerClose) {
      unawaited(FullscreenStateManager().exitFullscreen());
    }

    try {
      await OrientationHelper.restoreSystemUI();
    } catch (e) {
      appLogger.w('Failed to restore system UI', error: e);
    }

    try {
      await OrientationHelper.applyDefaultOrientations(isPhone: _isPhone);
    } catch (e) {
      appLogger.w('Failed to restore orientation', error: e);
    }
  }

  @override
  void dispose() {
    _systemSubtitleVisibility.removeListener(_onSystemSubtitleVisibilityChanged);
    _systemSubtitleVisibility.dispose();
    _subtitleFontSizeSetting?.removeListener(_onSubtitleFontSizeChanged);
    _releaseAssistantPlayback?.call();
    _releaseAssistantPlayback = null;
    _stopAssistantPlaybackRevision?.call();
    _assistantRegisteredPlayer = null;
    WidgetsBinding.instance.removeObserver(this);

    _cleanupCompanionRemoteCallbacks();

    // Notify Watch Together guests that host is exiting the player.
    // Use stored reference since context.read() may fail in dispose.
    final isReplacingWithVideo = _isReplacingWithVideo;
    if (!isReplacingWithVideo &&
        _watchTogetherProvider != null &&
        _watchTogetherProvider!.isHost &&
        _watchTogetherProvider!.isInSession) {
      _watchTogetherProvider!.notifyHostExitedPlayer();
    }

    _detachFromWatchTogetherSession();

    _isBuffering.dispose();
    _flyMute.dispose();
    _hasFirstFrame.dispose();
    _isExiting.dispose();
    _chromeController.dispose();
    _deferredSubtitleNotice?.cancel();
    _deferredSubtitles.dispose();
    _toastController.dispose();

    // Stop progress tracking and send final state. Normal back navigation
    // awaits this before popping; dispose keeps a fallback for externally
    // removed routes where dispose() cannot await. The same conditions apply
    // here: a revoked authority, or a player that neither moved nor was
    // playing, writes nothing.
    if (_shouldFlushFinalPlaybackReport('dispose', wasPlaying: player?.state.isActive ?? false)) {
      unawaited(_sendStoppedProgressOnce());
    }
    _progressTracker?.stopTracking();
    _progressTracker?.dispose();
    // Whatever the report decision above, the stream credential's keep-alive
    // ends with the player: a held one counts against the server's cap.
    _playbackSession?.result.release?.call();
    _lostStream.dispose();
    // Resolved but never taken, because the player left first.
    _playbackDataFuture?.then((context) => context.result.release?.call()).ignore();
    _sendLiveTimeline('stopped');
    _stopLiveTimelineUpdates();

    _detachPipStateListener();
    _videoPIPManager?.onBeforeEnterPip = null;
    unawaited(_videoPIPManager?.disableAutoPip());
    _clearAutoPipEnteringCallback();
    _videoFilterManager?.dispose();
    _videoPIPManager = null;
    _videoFilterManager = null;

    _scrubPreviewSource?.dispose();

    if (!isReplacingWithVideo) {
      SleepTimerService().markNeedsRestart();
    }

    _playingSubscription?.cancel();
    _completedSubscription?.cancel();
    _errorSubscription?.cancel();
    _mediaControlSubscription?.cancel();
    _appleTvPlayPauseSubscription?.cancel();
    _bufferingSubscription?.cancel();
    _trackManager?.dispose();
    _audioOutput?.dispose();
    _subtitleOverride?.dispose();
    _positionSubscription?.cancel();
    _playbackRestartSubscription?.cancel();
    _backendSwitchedSubscription?.cancel();
    _logSubscription?.cancel();
    _sleepTimerSubscription?.cancel();
    _mediaControlsPlayingSubscription?.cancel();
    _mediaControlsPositionSubscription?.cancel();
    _mediaControlsRateSubscription?.cancel();
    _mediaControlsSeekableSubscription?.cancel();
    _mediaControlsTracksSubscription?.cancel();
    _mediaControlsTrackSubscription?.cancel();
    _serverStatusSubscription?.cancel();

    _autoPlayCountdown.cancel();
    _tvBackgroundMediaControlResumeTimer?.cancel();

    _stillWatchingTimer?.cancel();

    _liveSeek.dispose();

    _playNextCancelFocusNode.dispose();
    _playNextConfirmFocusNode.dispose();

    _stillWatchingPauseFocusNode.dispose();
    _stillWatchingContinueFocusNode.dispose();

    _screenFocusNode.removeListener(_onScreenFocusChanged);
    _screenFocusNode.dispose();

    _mediaControlsManager?.clear();
    _mediaControlsManager?.dispose();

    DiscordRPCService.instance.stopPlayback();
    TraktScrobbleService.instance.stopPlayback();
    TrackerCoordinator.instance.stopPlayback();

    if (Platform.isWindows && _displayModeService != null) {
      FullscreenStateManager().removeListener(_onFullscreenChanged);
    }
    if (!isReplacingWithVideo &&
        Platform.isWindows &&
        _displayModeService != null &&
        _displayModeService!.anyChangeApplied) {
      if (_displayModeService!.hdrStateChanged && player != null) {
        player!.setProperty('target-colorspace-hint', 'no');
      }
      _displayModeService!.restoreAll();
    }

    // Clear frame rate matching and abandon audio focus before disposing player (Android only)
    if (Platform.isAndroid && player != null) {
      // Native dispose deliberately leaves the display mode for Dart to clear
      // (ExoPlayerCore.releasePending) — skip it during a player→player
      // replacement, the Android analog of preserveDisplayMode below.
      if (!isReplacingWithVideo) {
        player!.clearVideoFrameRate();
      }
      player!.abandonAudioFocus();
    }

    unawaited(_setWakelock(false));
    appLogger.d('Wakelock disabled');

    if (!isReplacingWithVideo) {
      unawaited(_restoreSystemUiAndOrientation());
    }

    Sentry.addBreadcrumb(Breadcrumb(message: 'Player dispose', category: 'player'));
    final playerToDispose = player;
    player = null;
    if (playerToDispose != null) {
      // Keep the native display mode (tvOS HDMI criteria) across a
      // player→player handoff; the replacement screen primes its own.
      unawaited(playerToDispose.dispose(preserveDisplayMode: isReplacingWithVideo));
    }
    if (_activeId == _currentMetadata.id) {
      _activeId = null;
      _activeMediaIndex = null;
    }
    super.dispose();
  }

  /// When focus leaves the entire video player subtree, reclaim it.
  /// `_screenFocusNode.hasFocus` is true when the node itself OR any
  /// descendant has focus, so internal movement between child controls
  /// does NOT trigger this.
  void _onScreenFocusChanged() {
    if (_reclaimingFocus) return;
    if (!_screenFocusNode.hasFocus && mounted && !_isExiting.value) {
      _reclaimingFocus = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _reclaimingFocus = false;
        if (mounted && !_isExiting.value && !_screenFocusNode.hasFocus) {
          _screenFocusNode.requestFocus();
        }
      });
    }
  }

  void _setupAppleTvRemotePlaybackActions() {
    if (!PlatformDetector.isAppleTV()) return;

    _appleTvPlayPauseSubscription = AppleTvRemoteTouchService.instance.playPauseActions.listen((action) {
      unawaited(_handleAppleTvRemotePlayPause(action));
    });
  }

  Future<void> _handleAppleTvRemotePlayPause(AppleTvRemotePlayPauseAction action) async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;

    final currentPlayer = player;
    if (!_isPlayerInitialized || currentPlayer == null) {
      appLogger.d('Apple TV remote play/pause ignored: player not ready');
      return;
    }

    if (!_canControlPlaybackFromRemote()) {
      appLogger.d('Apple TV remote play/pause ignored: playback control unavailable');
      return;
    }

    appLogger.d(
      'Apple TV remote play/pause received source=${action.source}'
      '${action.detail == null ? '' : ' detail=${action.detail}'}',
    );

    try {
      if (!currentPlayer.state.playing) {
        await _seekBackForRewind(currentPlayer);
        if (!mounted || player != currentPlayer) return;
      }
      final wasPlaying = currentPlayer.state.playing;
      await _playOrPauseWithPlaybackIntent(currentPlayer);
      // Pausing from the native remote opens the bar on Play, like the key path.
      if (wasPlaying && mounted && player == currentPlayer) _chromeController.requestExplicitPauseChrome();
    } catch (e, st) {
      appLogger.w('Apple TV remote play/pause failed', error: e, stackTrace: st);
    }
  }

  bool _canControlPlaybackFromRemote() {
    try {
      final watchTogether = _watchTogetherProvider ?? context.read<WatchTogetherProvider>();
      return !watchTogether.isInSession || watchTogether.canControl();
    } catch (e) {
      return true;
    }
  }

  /// The last few error-level lines mpv logged for the current source, oldest
  /// first. One line is not enough to say what happened: for a file that is
  /// gone ffmpeg logs the `404` and mpv then logs a generic "Failed to open",
  /// and only the last line used to survive, which is how a missing disk
  /// became a bare "Playback stopped".
  final List<String> _recentLogErrors = [];
  static const int _recentLogErrorLimit = 4;
  bool _sawServer500 = false;

  /// The recent error lines joined for classification, or null when mpv
  /// logged nothing at error level for this source.
  String? get _lastLogError => _recentLogErrors.isEmpty ? null : _recentLogErrors.join('\n');

  void _rememberLogError(String line) {
    _recentLogErrors.add(line);
    if (_recentLogErrors.length > _recentLogErrorLimit) _recentLogErrors.removeAt(0);
  }

  static final RegExp _server500Pattern = RegExp(r'\b(?:HTTP error |Response code: )500\b');
  static final RegExp _http401Pattern = RegExp(r'\b(?:HTTP error |Response code: )401\b');

  // OS Media Controls Integration

  /// Navigate to a specific queue item (called from QueueSheet)
  Future<void> navigateToQueueItem(MediaItem metadata) async {
    _notifyWatchTogetherMediaChange(metadata: metadata);
    await _navigateToEpisode(metadata);
  }

  void _setPlayerState(VoidCallback fn) => setStateIfMounted(fn);

  /// Wait briefly for profile settings to load in offline mode.
  /// This prevents default-track fallback when playback starts before
  /// UserProfileProvider finishes initialization.
  Future<void> _waitForProfileSettingsIfNeeded() async {
    if (!_isOfflinePlayback || !mounted) return;

    final provider = context.read<UserProfileProvider>();
    if (provider.profileSettings != null) return;

    final completer = Completer<void>();
    late VoidCallback listener;
    listener = () {
      if (provider.profileSettings != null && !completer.isCompleted) {
        completer.complete();
      }
    };

    provider.addListener(listener);
    try {
      await Future.any<void>([completer.future, Future.delayed(const Duration(seconds: 2))]);
    } finally {
      provider.removeListener(listener);
    }
  }

  /// Audio codec of the track playback will most likely land on, read from the
  /// server metadata before mpv has reported any tracks.
  ///
  /// Only a hint, and a rough one — with several versions it reports the first
  /// one that has audio, and offline items carry no versions at all. That is
  /// fine: [AudioOutputCoordinator] watches the player's track selection and
  /// corrects itself against the track mpv really picked. Getting the hint
  /// right just saves an audible output reload on Dolby titles.
  String? _preferredAudioCodec() {
    for (final version in _currentMetadata.mediaVersions ?? const <MediaVersion>[]) {
      for (final part in version.parts) {
        final audio = part.streams.where((s) => s.kind == MediaStreamKind.audio);
        if (audio.isEmpty) continue;
        return audio.firstWhere((s) => s.selected, orElse: () => audio.first).codec;
      }
    }
    return null;
  }

  Future<void> _onAudioTrackChanged(AudioTrack track, {bool Function()? isCurrent}) async {
    if (!(isCurrent?.call() ?? true)) return;
    await _audioOutput?.onAudioTrackChanged(track);
    if (!(isCurrent?.call() ?? true)) return;
    await _trackManager?.onAudioTrackChanged(track, isCurrent: isCurrent);
  }

  Future<void> _onSubtitleTrackChanged(SubtitleTrack track, {bool Function()? isCurrent}) async {
    if (!(isCurrent?.call() ?? true)) return;
    await _trackManager?.onSubtitleTrackChanged(track, isCurrent: isCurrent);
  }

  void _onSecondarySubtitleTrackChanged(SubtitleTrack track) => _trackManager?.onSecondarySubtitleTrackChanged(track);

  Future<void> _sendStoppedProgressOnce({Duration? positionOverride}) {
    final tracker = _progressTracker;
    if (tracker == null) return Future<void>.value();

    return tracker.sendStoppedProgressOnce(positionOverride: positionOverride).catchError((Object e, StackTrace st) {
      appLogger.d('Stopped progress flush failed', error: e, stackTrace: st);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? true;
    // Screen-level Focus wraps ALL phases (loading + initialized).
    // - autofocus: grabs focus when no deeper child claims it.
    // - onKeyEvent: self-heals when this node has primary focus (no descendant
    //   focused). Nav keys are only consumed in that case; otherwise they pass
    //   through so DirectionalFocusAction can drive dpad nav in overlay sheets.
    return Focus(
      focusNode: _screenFocusNode,
      autofocus: isCurrentRoute,
      canRequestFocus: isCurrentRoute,
      onKeyEvent: (node, event) {
        if (!isCurrentRoute) return KeyEventResult.ignored;
        // On Windows/Linux with navigation off, consume ESC so Flutter's
        // DismissAction doesn't trigger a route pop. The video controls'
        // global key handler manages fullscreen/controls toggle instead.
        if (!_videoPlayerNavigationEnabled && (Platform.isWindows || Platform.isLinux) && event.logicalKey.isBackKey) {
          return KeyEventResult.handled;
        }
        // Back keys pass through — handled by PopScope (system back
        // gesture) or overlay sheet's onKeyEvent.
        if (event.logicalKey.isBackKey) return KeyEventResult.ignored;
        // Self-heal: if this node itself has primary focus (no descendant
        // focused, e.g. after controls auto-hide), redirect to first descendant.
        if (node.hasPrimaryFocus) {
          if (event.isActionable) {
            _chromeController.show(focusTarget: PlayerChromeFocusTarget.playPause);
          }
          return event.logicalKey.isNavigationKey ? KeyEventResult.handled : KeyEventResult.ignored;
        }
        // A descendant has focus — let events pass through so
        // DirectionalFocusAction / ActivateAction can process them.
        return KeyEventResult.ignored;
      },
      child: OverlaySheetHost(
        // Host owns sheet + system back: a back with a sheet open closes it;
        // with no sheet, exit the player. canPop:false keeps swipe-back disabled
        // so it doesn't fight timeline scrubbing.
        canPop: false,
        onOpenChanged: (open) {
          _sheetOpen = open;
          if (!open) _playNextFocusGate.retry();
        },
        // Compact on a phone in landscape, glass with Liquid Glass on (A-23).
        overVideo: true,
        onSystemBack: () {
          if (BackKeyCoordinator.consumeIfHandled()) return;
          BackKeyCoordinator.markHandled();
          _handleBackButton();
        },
        child: Builder(
          builder: (sheetContext) => _isPlayerInitialized && player != null
              ? _buildVideoPlayer(sheetContext)
              : (_playerInitializationError != null
                    ? _buildInitializationError(_playerInitializationError!)
                    : _buildLoadingSpinner()),
        ),
      ),
    );
  }
}

/// Returns the appropriate hwdec value based on platform and user preference.
String _getHwdecValue(bool enabled) {
  if (!enabled) return 'no';

  if (Platform.isMacOS || Platform.isIOS) {
    return 'videotoolbox';
  } else if (Platform.isAndroid) {
    return 'mediacodec,mediacodec-copy';
  } else {
    return 'auto'; // Windows, Linux
  }
}
