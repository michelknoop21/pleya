part of '../video_controls.dart';

extension _PlexVideoControlsTrackMethods on _PlexVideoControlsState {
  void _toggleSubtitles() {
    final currentTrack = widget.player.state.track.subtitle;
    // No-op if no subtitle track is selected
    if (currentTrack == null || currentTrack.id == 'no') return;

    final newVisible = !_subtitlesVisible;
    widget.player.setProperty('sub-visibility', newVisible ? 'yes' : 'no');
    _setControlsState(() {
      _subtitlesVisible = newVisible;
    });
  }

  void _onSubtitleTrackChanged(SubtitleTrack track) {
    // Reset visibility when user explicitly picks a new subtitle track
    if (track.id != 'no' && !_subtitlesVisible) {
      widget.player.setProperty('sub-visibility', 'yes');
      _setControlsState(() {
        _subtitlesVisible = true;
      });
    }
    widget.onSubtitleTrackChanged?.call(track);
  }

  void _toggleShader() {
    final shaderService = widget.shaderService;
    if (shaderService == null || !shaderService.isSupported) return;

    final shaderProvider = context.read<ShaderProvider>();
    final targetPreset = resolveShaderTogglePreset(
      currentPreset: shaderService.currentPreset,
      savedPreset: shaderProvider.savedPreset,
      allPresets: shaderProvider.allPresets,
    );

    if (targetPreset.isEnabled && widget.isAmbientLightingEnabled) {
      widget.onToggleAmbientLighting?.call();
    }

    unawaited(
      shaderService
          .applyPreset(targetPreset)
          .then((_) async {
            if (!mounted) return;
            if (targetPreset.isEnabled) {
              await shaderProvider.setPreset(targetPreset);
            } else {
              shaderProvider.setCurrentPreset(targetPreset);
            }
            if (!mounted) return;
            // ignore: no-empty-block - setState triggers rebuild to reflect shader changes
            _setControlsState(() {});
            widget.onShaderChanged?.call();
          })
          .catchError((Object e, StackTrace st) {
            appLogger.w('Failed to toggle shader preset', error: e, stackTrace: st);
          }),
    );
  }

  void _nextAudioTrack() {
    if (!widget.canControl) return;
    widget.onCycleAudioTrack?.call();
  }

  void _nextSubtitleTrack() {
    if (!widget.canControl) return;
    widget.onCycleSubtitleTrack?.call();
  }

  void _nextChapter() => _seekToNextChapter();

  void _previousChapter() => _seekToPreviousChapter();

  TrackControlsState _buildTrackControlsState({
    required PlaybackStateProvider playbackState,
    required VoidCallback? onToggleAlwaysOnTop,
  }) {
    final versionQuality = effectiveVersionQualityControls(
      isOfflinePlayback: widget.isOfflinePlayback,
      availableVersions: widget.availableVersions,
      serverSupportsTranscoding: widget.serverSupportsTranscoding,
      isTranscoding: widget.isTranscoding,
      sourceAudioTracks: widget.sourceAudioTracks,
      selectedAudioStreamId: widget.selectedAudioStreamId,
      sourceSubtitleTracks: widget.sourceSubtitleTracks,
      selectedSubtitleStreamId: widget.selectedSubtitleStreamId,
    );
    final canSwitchSourceSubtitles =
        versionQuality.canSwitch &&
        ((versionQuality.isTranscoding && widget.metadata.backend == MediaBackend.plex) ||
            widget.serverSupportsSubtitleSelection);
    return TrackControlsState(
      availableVersions: versionQuality.availableVersions,
      selectedMediaIndex: widget.selectedMediaIndex,
      selectedQualityPreset: widget.selectedQualityPreset,
      serverSupportsTranscoding: versionQuality.serverSupportsTranscoding,
      isTranscoding: versionQuality.isTranscoding,
      sourceAudioTracks: versionQuality.sourceAudioTracks,
      selectedAudioStreamId: versionQuality.selectedAudioStreamId,
      sourceSubtitleMetadata: widget.sourceSubtitleMetadata,
      sourceSubtitleTracks: canSwitchSourceSubtitles
          ? versionQuality.sourceSubtitleTracks
          : const <MediaSubtitleTrack>[],
      selectedSubtitleStreamId: canSwitchSourceSubtitles ? versionQuality.selectedSubtitleStreamId : null,
      deferredSubtitles: widget.deferredSubtitles,
      sourcePartId: canSwitchSourceSubtitles ? widget.sourcePartId : null,
      sourceDurationMs: widget.metadata.durationMs,
      boxFitMode: widget.boxFitMode,
      videoZoomScale: widget.videoZoomScale,
      audioSyncOffset: _audioSyncOffset,
      subtitleSyncOffset: _subtitleSyncOffset,
      isRotationLocked: _isRotationLocked,
      isScreenLocked: _isScreenLocked,
      isFullscreen: _isFullscreen,
      isAlwaysOnTop: _isAlwaysOnTop,
      onTogglePIPMode: (_isPipSupported && !PlatformDetector.isTV()) ? widget.onTogglePIPMode : null,
      onCycleBoxFitMode: widget.onCycleBoxFitMode,
      onSetBoxFitMode: widget.onSetBoxFitMode,
      onVideoZoomChanged: widget.onVideoZoomChanged,
      onResetVideoZoom: widget.onResetVideoZoom,
      onToggleRotationLock: _toggleRotationLock,
      onToggleScreenLock: _toggleScreenLock,
      onToggleFullscreen: _toggleFullscreen,
      onToggleAlwaysOnTop: onToggleAlwaysOnTop,
      onSwitchVersion: versionQuality.canSwitch ? (i) => _switchVersionAndQuality(newMediaIndex: i) : null,
      onSwitchQualityPreset: versionQuality.canSwitch ? (p) => _switchVersionAndQuality(newPreset: p) : null,
      onSwitchAudioStreamId: versionQuality.canSwitch && widget.serverSupportsAudioSelection
          ? (id) => _switchVersionAndQuality(newAudioStreamId: id)
          : null,
      onSwitchSubtitleStreamId: canSwitchSourceSubtitles
          ? (id) => _switchVersionAndQuality(newSubtitleStreamId: id)
          : null,
      onAudioTrackChanged: widget.onAudioTrackChanged,
      onSubtitleTrackChanged: _onSubtitleTrackChanged,
      onSecondarySubtitleTrackChanged: widget.onSecondarySubtitleTrackChanged,
      onLoadSeekTimes: null,
      onCancelAutoHide: widget.chromeController.cancelAutoHide,
      onStartAutoHide: _startHideTimer,
      // Sync offsets are now driven by listenable rebuilds — the sheet writes
      // to SettingsService and the parent re-reads via `_audioSyncOffset` /
      // `_subtitleSyncOffset` getters. Callback kept for sheet API compat.
      onSyncOffsetChanged: null,
      serverId: widget.metadata.serverId,
      shaderService: widget.shaderService,
      onShaderChanged: widget.onShaderChanged,
      isAmbientLightingEnabled: widget.isAmbientLightingEnabled,
      onToggleAmbientLighting: widget.player.playerType != 'exoplayer' ? widget.onToggleAmbientLighting : null,
      canControl: widget.canControl,
      isLive: widget.isLive,
      subtitlesVisible: _subtitlesVisible,
      showQueueButton: playbackState.isQueueActive,
      onQueueItemSelected: playbackState.isQueueActive ? _onQueueItemSelected : null,
      ratingKey: widget.metadata.id,
      mediaTitle: widget.metadata.title,
      onSubtitleDownloaded: _onSubtitleDownloaded,
      subtitleSearchSupported: _canOfferSubtitleSearch(),
      // Android TV has no working fly (AN-7): it only lists iPhones and iPads,
      // and those answer an Apple TV only. One gate for the button and the row.
      canHandoff:
          (!PlatformDetector.isTV() || PlatformDetector.isAppleTV()) &&
          !widget.isLive &&
          !widget.isOfflinePlayback &&
          widget.metadata.serverId != null &&
          widget.metadata.backend != MediaBackend.local,
      hasFirstFrame: widget.hasFirstFrame,
      onTracksPanelOpenChanged: _holdForTracksPanel,
    );
  }

  /// Any play, first-frame or pointer event restarts the hide timer, so a
  /// one-off cancel is not enough while the panel is up. A hold is.
  void _holdForTracksPanel(bool open) {
    if (!mounted) return;
    if (open) {
      widget.chromeController.hold(PlayerChromeHold.tracksPanel);
    } else {
      widget.chromeController.release(PlayerChromeHold.tracksPanel);
    }
  }

  /// See [canOfferSubtitleSearch].
  bool _canOfferSubtitleSearch() {
    try {
      return canOfferSubtitleSearch(context.read<MultiServerProvider>().serverManager, widget.metadata.serverId);
    } catch (_) {
      return false;
    }
  }

  Widget _buildTrackChapterControlsWidget({
    bool hideChaptersAndQueue = false,
    FilmFrameControlsLayout? filmFrameLayout,
  }) {
    final playbackState = context.watch<PlaybackStateProvider>();
    final trackControlsState = _buildTrackControlsState(
      playbackState: playbackState,
      onToggleAlwaysOnTop: _toggleAlwaysOnTop,
    );

    return TrackChapterControls(
      player: widget.player,
      chapters: _chapters,
      chaptersLoaded: _chaptersLoaded,
      trackControlsState: trackControlsState,
      onSeekRequested: widget.onSeekRequested,
      onSeekCompleted: widget.onSeekCompleted,
      hideChaptersAndQueue: hideChaptersAndQueue,
      filmFrameLayout: filmFrameLayout,
    );
  }
}

/// Whether the player offers "Search subtitles" for an item on [serverId].
///
/// Plex proxies OpenSubtitles through its server; Jellyfin has no equivalent,
/// so the backend has to advertise `externalSubtitleSearch`. A downloaded
/// subtitle lands on the shared server item for every user, so the tile is
/// also owner-only. Choosing an existing track stays open to everyone.
bool canOfferSubtitleSearch(MultiServerManager manager, String? serverId) {
  if (serverId == null) return false;
  final id = ServerId(serverId);
  final searchable = manager.getClient(id)?.capabilities.externalSubtitleSearch ?? false;
  return searchable && manager.canManageServerMetadata(id);
}
