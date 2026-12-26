import 'dart:async';
import '../media/ids.dart';
import '../media/media_kind.dart';

import 'package:flutter/material.dart';

import 'package:provider/provider.dart';

import '../media/media_item.dart';
import '../media/media_server_client.dart';
import '../mpv/mpv.dart';
import '../models/transcode_quality_preset.dart';
import '../providers/download_provider.dart';
import '../providers/multi_server_provider.dart';
import '../providers/watch_state_store.dart';
import '../screens/video_player_screen.dart';
import '../services/external_player_service.dart';
import '../services/offline_watch_sync_service.dart';
import '../services/settings_service.dart';
import '../services/unified_catalog/unified_title_playback.dart';
import '../services/unified_catalog/unified_title_scope.dart';
import '../i18n/strings.g.dart';
import '../widgets/notice/notice.dart';
import '../widgets/notice/notice_controller.dart';
import 'app_logger.dart';
import 'playback_start_wait.dart';
import 'video_player_route.dart';

export 'video_player_route.dart';
import 'platform_detector.dart';

final _videoPlayerNavigationInFlightGuard = VideoPlayerNavigationInFlightGuard();

class WatchTogetherPlaybackNavigationException implements Exception {
  final String message;

  const WatchTogetherPlaybackNavigationException(this.message);

  @override
  String toString() => message;
}

/// Series (keyed by grandparent) or standalone-item key under
/// [SettingsService.mediaVersionPreferences].
String _mediaVersionPreferenceKey(MediaItem metadata) => metadata.grandparentId ?? metadata.id;

/// Saved media-version preference for [metadata], or null when none is
/// stored. Shared by launch navigation and in-player version switching so
/// reads and writes can't drift onto different keys.
Future<int?> savedMediaVersionIndexFor(MediaItem metadata) async {
  try {
    final settingsService = await SettingsService.getInstance();
    return settingsService.read(SettingsService.mediaVersionPreferences)[_mediaVersionPreferenceKey(metadata)];
  } catch (_) {
    return null;
  }
}

/// Persist [index] as the preferred media version for [metadata]'s series/movie.
Future<void> saveMediaVersionIndexFor(MediaItem metadata, int index, {bool Function()? isCurrent}) async {
  final settingsService = await SettingsService.getInstance();
  if (!(isCurrent?.call() ?? true)) return;
  await settingsService.write(SettingsService.mediaVersionPreferences, {
    ...settingsService.read(SettingsService.mediaVersionPreferences),
    _mediaVersionPreferenceKey(metadata): index,
  });
}

/// Whether this launch must refetch the item to get a current resume position.
///
/// The old rule refetched only when the item carried no view offset at all,
/// which fixed list surfaces that omit per-user data (`/library/recentlyAdded`)
/// but left the worse case untouched: a screen holding a *stale* offset skipped
/// the refetch and resumed from it, so a position another device had already
/// moved past won. Any playable item now gets a fresh read while online, and
/// [PlaybackResumeResolver] decides what to do with the result.
///
/// Only movies and episodes qualify: they are the kinds that resume.
bool shouldRefetchForFreshResume({
  required bool resolveWatchState,
  required bool isOffline,
  required bool hasClient,
  required MediaKind kind,
}) {
  if (!resolveWatchState || isOffline || !hasClient) return false;
  return kind == MediaKind.movie || kind == MediaKind.episode;
}

/// The tracks a page picked for one copy of a title, null where it picked none.
typedef PlaybackTracksFor = ({AudioTrack? audio, SubtitleTrack? subtitle}) Function(MediaItem item);

/// Navigates to the VideoPlayerScreen with instant transitions to prevent white flash.
///
/// This utility function provides a consistent way to navigate to the video player
/// across the app, using PageRouteBuilder with zero-duration transitions to eliminate
/// the white flash that occurs with MaterialPageRoute.
///
/// Parameters:
/// - [context]: The build context for navigation
/// - [metadata]: The neutral [MediaItem] for the content to play
/// - [preferredAudioTrack]: Optional audio track to select on playback start
/// - [preferredSubtitleTrack]: Optional subtitle track to select on playback start
/// - [selectedMediaIndex]: Optional media version index to use; if not provided,
///   loads the saved preference for the series/movie. Defaults to 0 if no preference exists.
/// - [selectedMediaSourceId]: Optional stable backend source id for the chosen version.
/// - [usePushReplacement]: If true, replaces current route instead of pushing;
///   useful for episode-to-episode navigation. Defaults to false.
/// - [isOffline]: If true, plays from downloaded content without requiring server connection.
/// - [resolveWatchState]: Resolve [metadata] through [WatchStateStore] so the
///   resume offset/watched flag are session-fresh even when the caller holds a
///   stale list snapshot. Pass false for explicit intents like play-from-start.
///
/// Returns a Future that completes with a boolean indicating whether the content
/// was watched, or null if navigation was cancelled.
Future<bool?> navigateToVideoPlayer(
  BuildContext context, {
  required MediaItem metadata,
  AudioTrack? preferredAudioTrack,
  SubtitleTrack? preferredSubtitleTrack,
  SubtitleTrack? preferredSecondarySubtitleTrack,
  int? selectedMediaIndex,
  String? selectedMediaSourceId,
  TranscodeQualityPreset? selectedQualityPreset,
  bool usePushReplacement = false,
  bool isOffline = false,
  bool resolveWatchState = true,
  VoidCallback? onPlaybackInitFailed,

  /// Explicit start position (Playback Handoff), and the handoff to answer once
  /// playing. See [VideoPlayerScreen.startPosition].
  Duration? startPosition,
  String? handoffId,

  /// The title [metadata] belongs to when it has more than one source. Read
  /// from the [UnifiedTitleScope] above [context] when the caller has none: a
  /// play from a row or a menu on a detail page ends here too.
  UnifiedTitlePlayback? unifiedTitle,

  /// The tracks for the copy that is going to play, asked once that is known.
  /// It is the caller's page that has them, and it must not wait for the copy
  /// itself: that wait belongs to the start (DEC-233).
  PlaybackTracksFor? tracksFor,

  /// Called when the player's route is pushed, with a future that completes
  /// when that route is gone. Never called when no player starts.
  void Function(Future<void> gone)? onPlayerRoute,
}) async {
  // The item as the caller handed it over. The refetch below replaces
  // [metadata], and a server may answer under another id, so the guard is
  // taken and given back under this one.
  final requested = metadata;
  // A start that names its own place is another request than one that resumes,
  // and so is one that names its version by source alone.
  final intent = [
    resolveWatchState ? 'resume' : 'at ${startPosition?.inMilliseconds ?? 0} $handoffId',
    if (selectedMediaIndex == null) ?selectedMediaSourceId,
  ].join(' ');
  var markedInFlight = false;
  PlaybackStartWait.withdrawGone();
  if (!usePushReplacement) {
    markedInFlight = _videoPlayerNavigationInFlightGuard.tryStart(
      requested,
      mediaIndex: selectedMediaIndex,
      isOffline: isOffline,
      intent: intent,
    );
    if (!markedInFlight) {
      appLogger.d('Video player navigation already in flight for ${requested.id}, skipping duplicate navigation');
      return null;
    }
  }
  var handedToPlayer = false;
  // The version a start without one resolved to, while this start holds the
  // guard under it as well.
  int? resolvedIndexInFlight;
  void releaseInFlight() {
    if (!markedInFlight) return;
    markedInFlight = false;
    _videoPlayerNavigationInFlightGuard.finish(
      requested,
      mediaIndex: selectedMediaIndex,
      isOffline: isOffline,
      intent: intent,
    );
    final resolved = resolvedIndexInFlight;
    if (resolved == null) return;
    resolvedIndexInFlight = null;
    _videoPlayerNavigationInFlightGuard.finish(requested, mediaIndex: resolved, isOffline: isOffline, intent: intent);
  }

  // Bounds the silence, not the requests (DEC-233).
  String? startNoticeId;
  // Without a TV the wait shows only after Keep waiting, and not together with
  // the question: on a small phone the card would lie over its buttons.
  String? waitingNoticeId;
  void hideWaiting() {
    if (waitingNoticeId case final id?) noticeController.dismiss(id);
    waitingNoticeId = null;
  }

  late final PlaybackStartWait wait;
  wait = PlaybackStartWait(
    context,
    message: resolveWatchState ? null : t.notices.serverSilentFromStartBody,
    onAsk: hideWaiting,
    onKeepWaiting: () {
      // On TV the start notice below already stands there.
      if (startNoticeId != null) return;
      waitingNoticeId = noticeController.show(
        Notice(
          level: NoticeLevel.info,
          title: t.notices.serverSilentWaitingTitle,
          body: requested.displayTitle,
          groupKey: 'playback-start:${requested.globalKey}',
          busy: true,
          primary: NoticeAction(label: t.common.cancel, onPressed: wait.cancel),
        ),
      );
    },
  );
  // Whatever still waits would open over the player this one puts on screen.
  if (usePushReplacement) PlaybackStartWait.withdraw();
  // A start picked after this one takes over, except an ordinary one of the same
  // title; two players must never stack.
  // The player's own replacement holds no guard and is not a second start.
  if (markedInFlight &&
      !wait.claim(
        item: requested,
        ordinary: resolveWatchState && !isOffline && selectedMediaIndex == null && selectedMediaSourceId == null,
        onSuperseded: () {
          appLogger.d('Video player navigation for ${requested.id} gives way to a later one');
          if (startNoticeId case final id?) noticeController.dismiss(id);
          hideWaiting();
          releaseInFlight();
        },
      )) {
    appLogger.d('Video player navigation for ${requested.id} skipped, an earlier start is on its way');
    releaseInFlight();
    return null;
  }

  // Answer Select before the first await. The notice lives in the app shell,
  // takes no focus and pushes no route, so the card or button that started
  // this keeps focus if the start is abandoned. TV only: there the refetch
  // was the whole gap between the press and the player.
  startNoticeId = markedInFlight && PlatformDetector.isTV()
      ? noticeController.show(
          Notice(
            level: NoticeLevel.info,
            title: t.notices.playbackStartingTitle,
            body: requested.displayTitle,
            groupKey: 'playback-start:${requested.globalKey}',
            busy: true,
          ),
        )
      : null;

  // What another server knows about this title. Only for a source that turns
  // out to have no position of its own, so it waits for the fresh read below.
  Duration? carriedResume;

  try {
    // A download on this device plays without the server, as it always did.
    final downloads = context.read<DownloadProvider>();
    Future<bool> isOnDevice(MediaItem item) async =>
        downloads.isDownloaded(item.globalKey) &&
        await downloads.getVideoFilePath(
              item.globalKey,
              mediaIndex: selectedMediaIndex,
              mediaSourceId: selectedMediaSourceId,
            ) !=
            null;

    final candidateTitle = isOffline ? null : unifiedTitle ?? UnifiedTitleScope.maybeOf(context);
    final title = candidateTitle != null && candidateTitle.holds(metadata) ? candidateTitle : null;
    // A version picked from a menu names this very item, so it stays.
    if (title != null && selectedMediaIndex == null && selectedMediaSourceId == null) {
      // Null only when the viewer left the wait: the item then stays the one
      // the viewer pressed, at the position this device knows.
      final pressed = metadata;
      final target = await wait.answerTo(
        () => title.targetFor(pressed),
        silent: (target) => target.chosenSilent,
        // From the beginning no position is at stake.
        canDoWithout: () async => !resolveWatchState || await isOnDevice(pressed),
      );
      if (!context.mounted || wait.cancelled) return null;
      if (target != null) metadata = resolveWatchState ? target.item : target.item.copyWith(viewOffsetMs: 0);
      if (resolveWatchState) carriedResume = target?.carriedResume;
    }
    if (tracksFor != null) {
      final tracks = tracksFor(metadata);
      preferredAudioTrack = tracks.audio;
      preferredSubtitleTrack = tracks.subtitle;
    }
    if (resolveWatchState) {
      metadata = context.readFreshWatchState(metadata);
    }
    final navigator = Navigator.of(context);
    // Use the manager-routed lookup so Jellyfin items don't trip the
    // Plex-only client. The player branches on the returned type internally.
    final manager = context.read<MultiServerProvider>().serverManager;
    final offlineWatchService = context.read<OfflineWatchSyncService>();
    final serverId = serverIdOrNull(metadata.serverId);
    // Looked up each time: a reconnect closes the client and registers another.
    MediaServerClient? clientNow() =>
        serverId != null && (!isOffline || manager.isClientOnline(serverId)) ? manager.getClient(serverId) : null;

    // A normal fetchItem can silently return cached data. Only the explicit
    // fresh-read capability may replace the local fallback. Capture the
    // store's revision before awaiting so a late response cannot wipe a local
    // event received while this request was in flight.
    var resumeProgressIsFresh = false;
    if (!wait.playNow &&
        shouldRefetchForFreshResume(
          resolveWatchState: resolveWatchState,
          isOffline: isOffline,
          hasClient: clientNow() != null,
          kind: metadata.kind,
        )) {
      final watchStateStore = context.read<WatchStateStore?>();
      final beforeRead = watchStateStore?.revision;
      final stored = metadata;
      try {
        final answer = await wait.answerTo(() async {
          final client = clientNow();
          if (client == null) throw StateError('No connection with server $serverId');
          return client is FreshMediaItemClient
              ? (item: await client.fetchFreshItem(stored.id), fresh: true)
              : (item: await client.fetchItem(stored.id), fresh: false);
        }, canDoWithout: () => isOnDevice(stored));
        if (!context.mounted || wait.cancelled) return null;
        final fetched = answer?.item;
        if (answer != null && fetched != null) {
          metadata = answer.fresh
              ? watchStateStore?.apply(fetched, afterRevision: beforeRead) ?? fetched
              : context.readFreshWatchState(fetched);
          // A concurrent local event is useful, but is not server evidence.
          resumeProgressIsFresh = answer.fresh && identical(metadata, fetched);
        } else {
          metadata = context.readFreshWatchState(metadata);
        }
      } catch (_) {
        if (!context.mounted) return null;
        metadata = context.readFreshWatchState(metadata);
      }
    }
    wait.end();
    if (!context.mounted || wait.cancelled) return null;
    if ((metadata.viewOffsetMs ?? 0) <= 0) startPosition ??= carriedResume;

    final mediaIndex = selectedMediaIndex ?? await savedMediaVersionIndexFor(metadata) ?? 0;
    if (wait.cancelled) return null;
    if (markedInFlight && selectedMediaIndex == null) {
      final free = _videoPlayerNavigationInFlightGuard.tryStart(
        requested,
        mediaIndex: mediaIndex,
        isOffline: isOffline,
        intent: intent,
      );
      if (!free) {
        appLogger.d(
          'Video player navigation already in flight for ${requested.id} (mediaIndex=$mediaIndex), skipping duplicate navigation',
        );
        return null;
      }
      resolvedIndexInFlight = mediaIndex;
    }

    // Check if external player is enabled
    try {
      final settingsService = await SettingsService.getInstance();
      if (wait.cancelled) return null;
      if (PlatformDetector.supportsExternalPlayers() && settingsService.read(SettingsService.useExternalPlayer)) {
        bool launched = false;

        if (isOffline) {
          final globalKey = metadata.globalKey;
          final videoPath = await downloads.getVideoFilePath(
            globalKey,
            mediaIndex: mediaIndex,
            mediaSourceId: selectedMediaSourceId,
          );
          if (videoPath != null && context.mounted) {
            final videoUrl = videoPath.contains('://') ? videoPath : 'file://$videoPath';
            launched = await ExternalPlayerService.launch(
              context: context,
              videoUrl: videoUrl,
              metadata: metadata,
              client: clientNow(),
              offlineWatchService: offlineWatchService,
              mediaIndex: mediaIndex,
              mediaSourceId: selectedMediaSourceId,
            );
          }
        } else if (context.mounted) {
          launched = await ExternalPlayerService.launch(
            context: context,
            metadata: metadata,
            client: clientNow(),
            offlineWatchService: offlineWatchService,
            mediaIndex: mediaIndex,
            mediaSourceId: selectedMediaSourceId,
          );
        }

        if (launched) return null;
      }
    } catch (e) {
      appLogger.w('External player launch failed, falling back to built-in player', error: e);
    }

    if (wait.cancelled) return null;

    // Prevent stacking an identical video player when already active
    if (!usePushReplacement &&
        VideoPlayerScreenState.activeId == metadata.id &&
        VideoPlayerScreenState.activeMediaIndex == mediaIndex) {
      appLogger.d(
        'Video player already active for ${metadata.id} (mediaIndex=$mediaIndex), skipping duplicate navigation',
      );
      return null;
    }

    final route = createVideoPlayerRoute(
      onPlayerRoute: onPlayerRoute,
      builder: (context) => VideoPlayerScreen(
        metadata: metadata,
        preferredAudioTrack: preferredAudioTrack,
        preferredSubtitleTrack: preferredSubtitleTrack,
        preferredSecondarySubtitleTrack: preferredSecondarySubtitleTrack,
        selectedMediaIndex: mediaIndex,
        selectedMediaSourceId: selectedMediaSourceId,
        selectedQualityPreset: selectedQualityPreset,
        isOffline: isOffline,
        resumeProgressIsFresh: resumeProgressIsFresh,
        onPlaybackInitFailed: onPlaybackInitFailed,
        startPosition: startPosition,
        handoffId: handoffId,
        unifiedTitle: title,
      ),
    );

    final result = usePushReplacement ? navigator.pushReplacement<bool, bool>(route) : navigator.push<bool>(route);
    if (markedInFlight) {
      // The route is pushed but not built yet. Keep the guard through the
      // frame that mounts the player: from then on `VideoPlayerScreenState`
      // answers for duplicates through `activeId`, and it clears that in its
      // own dispose, so no key can outlive a navigator that was torn down.
      handedToPlayer = true;
      wait.pushed();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        releaseInFlight();
        wait.release();
      });
    }
    return result;
  } finally {
    wait.end();
    hideWaiting();
    if (startNoticeId case final id?) noticeController.dismiss(id);
    if (!handedToPlayer) {
      releaseInFlight();
      wait.release();
    }
  }
}

/// Navigates to the video player and optionally refreshes content when returning.
///
/// This helper consolidates the common pattern of:
/// 1. Navigating to the video player
/// 2. Logging the return
/// 3. Calling a refresh callback if not offline
///
/// Parameters:
/// - [context]: The build context for navigation
/// - [metadata]: The neutral [MediaItem] for the content to play
/// - [isOffline]: If true, plays from downloaded content
/// - [onRefresh]: Optional callback to refresh data when returning from playback
///   (only called when not offline)
/// - All other parameters are passed through to [navigateToVideoPlayer]
Future<bool?> navigateToVideoPlayerWithRefresh(
  BuildContext context, {
  required MediaItem metadata,
  bool isOffline = false,
  VoidCallback? onRefresh,
  AudioTrack? preferredAudioTrack,
  SubtitleTrack? preferredSubtitleTrack,
  SubtitleTrack? preferredSecondarySubtitleTrack,
  int? selectedMediaIndex,
  String? selectedMediaSourceId,
  bool usePushReplacement = false,
  Duration? startPosition,
  UnifiedTitlePlayback? unifiedTitle,
  PlaybackTracksFor? tracksFor,
}) async {
  final result = await navigateToVideoPlayer(
    context,
    metadata: metadata,
    isOffline: isOffline,
    startPosition: startPosition,
    unifiedTitle: unifiedTitle,
    tracksFor: tracksFor,
    preferredAudioTrack: preferredAudioTrack,
    preferredSubtitleTrack: preferredSubtitleTrack,
    preferredSecondarySubtitleTrack: preferredSecondarySubtitleTrack,
    selectedMediaIndex: selectedMediaIndex,
    selectedMediaSourceId: selectedMediaSourceId,
    usePushReplacement: usePushReplacement,
  );

  appLogger.d('Returned from playback, refreshing metadata');

  if (!isOffline && onRefresh != null && context.mounted) {
    onRefresh();
  }

  return result;
}

/// Plays [item] from 0:00, ignoring its saved progress. The context menu's
/// "Play from beginning" and the detail page's restart button share this.
Future<bool?> playFromBeginning(
  BuildContext context,
  MediaItem item, {
  bool isOffline = false,
  PlaybackTracksFor? tracksFor,
  UnifiedTitlePlayback? unifiedTitle,
}) {
  return navigateToVideoPlayer(
    context,
    metadata: item.copyWith(viewOffsetMs: 0),
    tracksFor: tracksFor,
    resolveWatchState: false,
    isOffline: isOffline,
    unifiedTitle: unifiedTitle,
  );
}

/// Resolves the current Watch Together media and opens the video player.
Future<void> navigateToWatchTogetherPlayback(
  BuildContext context, {
  required String ratingKey,
  required ServerId serverId,
  VoidCallback? onBeforeNavigate,
}) async {
  final multiServer = context.read<MultiServerProvider>();
  final client = multiServer.getClientForServer(serverId);

  if (client == null) {
    throw const WatchTogetherPlaybackNavigationException('Watch Together server is unavailable');
  }

  final metadata = await client.fetchItem(ratingKey);
  if (metadata == null) {
    throw const WatchTogetherPlaybackNavigationException('Current Watch Together media is unavailable');
  }

  if (!context.mounted) return;

  onBeforeNavigate?.call();
  unawaited(navigateToVideoPlayer(context, metadata: metadata));
}
