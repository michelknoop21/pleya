part of '../../video_player_screen.dart';

extension _VideoPlayerEpisodeNavigationMethods on VideoPlayerScreenState {
  void _clearEpisodeLoadingFlags() {
    if (!_isLoadingNext && !_isLoadingPrevious) return;
    _setPlayerState(() {
      _isLoadingNext = false;
      _isLoadingPrevious = false;
    });
  }

  /// Old screen-swap parity: after an in-place item change (or its failed
  /// rollback), surface the chrome and re-anchor focus on play/pause. The
  /// control that drove the swap (next button, queue item, play-next prompt)
  /// may have unmounted or unfocused by now — without a fresh route's
  /// autofocus, dpad navigation would be stranded until the chrome is hidden
  /// and re-shown. Focusing play/pause is invisible in pointer mode (focus
  /// visuals are keyboard/dpad-gated).
  void _showChromeForSwappedItem() {
    if (!mounted) return;
    _chromeController.show(focusTarget: PlayerChromeFocusTarget.playPause);
  }

  Future<void> _playNext() async {
    if (!mounted) return;
    if (_nextEpisode == null || _isLoadingNext) {
      appLogger.i('Autoplay: play next skipped (next=${_nextEpisode != null}, loading=$_isLoadingNext)');
      return;
    }

    _autoPlayCountdown.cancel();
    _unfocusPlayNextPrompt();
    _dismissStillWatching();

    _notifyWatchTogetherMediaChange(metadata: _nextEpisode);

    _setPlayerState(() {
      _isLoadingNext = true;
      _showPlayNextDialog = false;
    });

    await _navigateToEpisode(_nextEpisode!);
  }

  Future<void> _playPrevious() async {
    if (_previousEpisode == null || _isLoadingPrevious) return;

    _notifyWatchTogetherMediaChange(metadata: _previousEpisode);

    _setPlayerState(() {
      _isLoadingPrevious = true;
    });

    await _navigateToEpisode(_previousEpisode!);
  }

  Future<void> _restartOrPlayPrevious() async {
    final currentPlayer = player;
    if (!mounted || currentPlayer == null || _isLoadingPrevious) return;

    if (!shouldRestartBeforePreviousItem(currentPlayer.state.position) && _previousEpisode != null) {
      await _playPrevious();
      return;
    }

    _autoPlayCountdown.cancel();
    _unfocusPlayNextPrompt();
    _dismissStillWatching();

    _setPlayerState(() {
      _showPlayNextDialog = false;
      _completionLatch.reset();
    });

    final target = clampSeekPosition(currentPlayer, Duration.zero);
    await _seekPlayback(target);
    if (!mounted || currentPlayer != player) return;

    _notifyWatchTogetherSeek(target);
    _updateMediaControlsPlaybackState();
  }

  /// Replace this screen with a fresh player route — the fallback for flows
  /// the in-place reload cannot serve. Marks the screen as being replaced so
  /// dispose skips the app-level player-exit side effects the replacement
  /// route takes over (WT host-exit notify, sleep timer, system UI restore,
  /// display mode).
  Future<void> _replaceScreenWithPlayer(MediaItem metadata) async {
    _isReplacingWithVideo = true; // before any await — dispose can run mid-helper
    try {
      await navigateToVideoPlayer(
        context,
        metadata: metadata,
        usePushReplacement: true,
        isOffline: _offlineLibraryMode,
        unifiedTitle: widget.unifiedTitle,
      );
    } finally {
      // Still mounted ⇒ no push happened (external-player branch or a
      // throw): this screen stays, so restore normal-exit semantics.
      if (mounted) {
        _isReplacingWithVideo = false;
        _clearEpisodeLoadingFlags();
      }
    }
  }

  /// Navigates to a new episode by reusing the current player whenever possible.
  Future<void> _navigateToEpisode(MediaItem episodeMetadata) async {
    if (player == null) {
      if (mounted) unawaited(_replaceScreenWithPlayer(episodeMetadata));
      return;
    }

    await _reloadMediaInPlace(
      metadata: episodeMetadata,
      // A version number means nothing on another server's copy.
      selectedMediaIndex: episodeMetadata.serverId == _currentMetadata.serverId ? _effectiveSelectedMediaIndex : 0,
      selectedMediaSourceId: null,
      qualityPreset: _selectedQualityPreset,
      // Stream ids are per-part: the previous episode's audio id is
      // meaningless on the new item, so let preferences pick the track.
      useCurrentAudioStreamSelection: false,
      // False, and this is the fix behind LANG1 (DEC-109 lid 1). Carrying the
      // *playing* tracks across an item change hands the next episode a
      // resolution and calls it a preference: an episode that lacked English
      // and fell back to Dutch made Dutch the wish, and the episode after it
      // never came back. What does travel is the viewer's own intent, which
      // `TrackManager` holds and the reload passes on unchanged.
      preserveCurrentTrackSelection: false,
      reason: 'episode navigation',
    );
  }

  /// Record a deliberate language choice as this playback's session intent.
  ///
  /// The transcoding path never reaches [TrackManager.onSubtitleTrackChanged] —
  /// it selects a different *source stream* and reloads — so without this a
  /// choice made while transcoding would be invisible to layer 1 and the next
  /// episode would resolve as if the viewer had said nothing.
  void _recordSessionLanguageIntent({
    String? audioLanguage,
    String? audioTitle,
    String? subtitleLanguage,
    String? subtitleTitle,
    bool subtitleForced = false,
    bool subtitlesOff = false,
  }) {
    final manager = _trackManager;
    if (manager == null) return;
    final current = manager.sessionIntent;
    final touchesSubtitles = subtitlesOff || subtitleLanguage != null;
    manager.sessionIntent = PlaybackLanguageIntent(
      origin: PlaybackIntentOrigin.session,
      audioLanguage: audioLanguage ?? current?.audioLanguage,
      audioTitle: audioLanguage != null ? audioTitle : current?.audioTitle,
      subtitleLanguage: touchesSubtitles ? subtitleLanguage : current?.subtitleLanguage,
      subtitleTitle: touchesSubtitles ? subtitleTitle : current?.subtitleTitle,
      subtitleForced: touchesSubtitles ? subtitleForced : (current?.subtitleForced ?? false),
      subtitlesOff: touchesSubtitles ? subtitlesOff : (current?.subtitlesOff ?? false),
    );
  }

  /// Remember the language behind a source-stream switch.
  ///
  /// While Plex is transcoding, the track pickers do not change an mpv track:
  /// they select a different source stream and reload. That path never reaches
  /// [TrackManager.onSubtitleTrackChanged], so nothing was written to
  /// [TrackPreferenceStore] and the next episode fell back to whatever the
  /// server had selected. Direct play remembered the choice, transcoding did
  /// not, which is why this looked like the memory working only sometimes.
  ///
  /// Best effort: a stream without a language code says nothing about what to
  /// pick next time, so the previous choice is left alone rather than cleared.
  /// [item], [subtitleTracks] and [audioTracks] are snapshotted by the caller
  /// before it awaits anything. Reading them off the state here would mean
  /// reading whatever is current by the time these writes run, and a second
  /// switch can start in the meantime: `_switchPlaybackSource` only claims
  /// `_playbackTransition` once the reload begins, so the window between the
  /// two is genuinely open.
  Future<void> _rememberSwitchedSourceLanguages({
    required MediaItem item,
    required List<MediaSubtitleTrack> subtitleTracks,
    required List<MediaAudioTrack> audioTracks,
    int? subtitleStreamId,
    int? audioStreamId,
    PlexClient? plexClient,
    bool Function()? isCurrent,
  }) async {
    // Plex writes the stream to the server itself, below. Every other backend
    // remembers a switch from the source list the way it remembers one from
    // the player's own track menu. Jellyfin had neither, so a language picked
    // while it transcoded was gone on the next episode.
    if (item.backend != MediaBackend.plex) {
      final manager = _trackManager;
      if (manager == null) return;
      await rememberSourceSwitchThroughManager(
        manager,
        audioTracks: audioTracks,
        subtitleTracks: subtitleTracks,
        audioStreamId: audioStreamId,
        subtitleStreamId: subtitleStreamId,
        isCurrent: isCurrent,
      );
      return;
    }
    // Never let remembering break the switch it is attached to: the user asked
    // for a different subtitle, not for a bookkeeping guarantee.
    try {
      if (!(isCurrent?.call() ?? true)) return;
      // No remember-switch check here any more: `TrackPreferenceStore` owns it,
      // and the session intent below is set either way — with the switch off a
      // deliberate choice still holds for the rest of this playback, it just
      // does not become a series override (DEC-109 lid 3).
      if (subtitleStreamId != null) {
        if (subtitleStreamId == 0) {
          // Turning subtitles off here is as much a decision as picking one.
          _recordSessionLanguageIntent(subtitlesOff: true);
          await TrackPreferenceStore.saveSubtitle(
            item,
            off: true,
            isCurrent: isCurrent,
            seriesIds: _trackManager?.knownSeriesIds(item),
          );
          if (!(isCurrent?.call() ?? true)) return;
          await _trackManager?.announceRememberedChoice(kind: LanguageTrackKind.subtitles, subtitlesOff: true);
        } else {
          final choice = subtitleStreamLanguage(subtitleTracks, subtitleStreamId);
          if (choice != null) {
            _recordSessionLanguageIntent(
              subtitleLanguage: choice.language,
              subtitleTitle: choice.title,
              subtitleForced: choice.forced,
            );
            await TrackPreferenceStore.saveSubtitle(
              item,
              language: choice.language,
              title: choice.title,
              forced: choice.forced,
              isCurrent: isCurrent,
              seriesIds: _trackManager?.knownSeriesIds(item),
            );
            if (!(isCurrent?.call() ?? true)) return;
            await _trackManager?.announceRememberedChoice(kind: LanguageTrackKind.subtitles, language: choice.language);
          }
        }
      }

      if (audioStreamId != null) {
        if (!(isCurrent?.call() ?? true)) return;
        final choice = audioStreamLanguage(audioTracks, audioStreamId);
        if (choice != null) {
          _recordSessionLanguageIntent(audioLanguage: choice.language, audioTitle: choice.title);
          await TrackPreferenceStore.saveAudio(
            item,
            language: choice.language,
            title: choice.title,
            isCurrent: isCurrent,
            seriesIds: _trackManager?.knownSeriesIds(item),
          );
          if (!(isCurrent?.call() ?? true)) return;
          await _trackManager?.announceRememberedChoice(kind: LanguageTrackKind.audio, language: choice.language);
        }
      }

      // Not awaited: this is a network write to the show, and the reload the
      // caller is about to start does not depend on it. Awaiting would put a
      // round trip between the user's tap and the subtitle actually changing,
      // and the next episode is minutes away regardless.
      if (!(isCurrent?.call() ?? true)) return;
      // Scoped assistant changes retain the mutation lock until this existing
      // persistence settles; ordinary UI selection keeps its current timing.
      if (isCurrent == null) {
        unawaited(_mirrorSwitchedLanguageToSeries(item, plexClient));
      } else {
        await _mirrorSwitchedLanguageToSeries(item, plexClient, isCurrent: isCurrent);
      }
    } catch (e) {
      appLogger.w('Failed to remember the switched source language', error: e);
    }
  }

  /// Push the freshly remembered choice onto the show itself, the way the
  /// direct-play path does through [TrackManager].
  ///
  /// This is what makes the *next* episode start correctly while transcoding.
  /// The local memory only helps where mpv can still see selectable subtitle
  /// tracks; when Plex burns the subtitle into the video the decision has to be
  /// the server's, and `selectStreams` above only covers the parts of this one
  /// episode. Episodes only: a movie has no show to carry the choice.
  Future<void> _mirrorSwitchedLanguageToSeries(
    MediaItem item,
    PlexClient? plexClient, {
    bool Function()? isCurrent,
  }) async {
    if (!(isCurrent?.call() ?? true)) return;
    if (plexClient == null) return;
    final seriesRatingKey = item.grandparentId;
    if (seriesRatingKey == null || seriesRatingKey.isEmpty) return;

    try {
      final choice = await TrackPreferenceStore.read(item, seriesIds: _trackManager?.knownSeriesIds(item));
      if (!(isCurrent?.call() ?? true)) return;
      if (choice == null || choice.isEmpty) return;

      await plexSeriesLanguagePersister(() => plexClient)(
        seriesRatingKey: seriesRatingKey,
        audioLanguage: choice.audioLanguage,
        subtitleLanguage: choice.plexSubtitleLanguage,
        subtitleMode: choice.plexSubtitleMode,
      );
    } catch (e) {
      // Runs unawaited, so nothing above would catch this.
      appLogger.w('Failed to mirror the switched language onto the series', error: e);
    }
  }

  Future<void> _switchPlaybackSource({
    int? newMediaIndex,
    TranscodeQualityPreset? newPreset,
    int? newAudioStreamId,
    int? newSubtitleStreamId,
    bool Function()? isCurrent,
    bool Function()? shouldContinue,
  }) async {
    if (!(isCurrent?.call() ?? true)) return;
    final currentPlayer = player;
    if (!mounted || currentPlayer == null || _playbackTransition != _PlaybackTransition.idle) return;

    final effectiveMediaIndex = newMediaIndex ?? _effectiveSelectedMediaIndex;
    final effectivePreset = newPreset ?? _selectedQualityPreset;
    final effectiveAudioStreamId = newAudioStreamId ?? _selectedAudioStreamId;
    final currentSubtitleStreamId = _selectedSourceSubtitleStreamIdForControls(_sourceSubtitleTracksForControls());
    final effectiveSubtitleStreamId = newSubtitleStreamId ?? currentSubtitleStreamId;
    final effectiveMediaSourceId = newMediaIndex != null
        ? PlaybackSession.mediaSourceIdForIndex(_availableVersions, effectiveMediaIndex) ?? _requestedMediaSourceId
        : _requestedMediaSourceId;

    final isVersionChange =
        effectiveMediaIndex != _effectiveSelectedMediaIndex ||
        (_requestedMediaSourceId != null && effectiveMediaSourceId != _requestedMediaSourceId);
    final isPresetChange = effectivePreset != _selectedQualityPreset;
    final isAudioChange = effectiveAudioStreamId != _selectedAudioStreamId;
    final isSubtitleChange = newSubtitleStreamId != null && effectiveSubtitleStreamId != currentSubtitleStreamId;
    if (!isVersionChange && !isPresetChange && !isAudioChange && !isSubtitleChange) return;
    // After the check: tapping the track that is being prepared changes nothing,
    // and stopping the wait then would leave it selected with no subtitle coming.
    if (newSubtitleStreamId != null) _deferredSubtitles.abortPending();

    // Read the client before any await — context across an async gap. A
    // missing client leaves this null and the guard below reports it.
    final serverId = _currentMetadata.serverId;
    final isPlexBacked = _currentMetadata.backend == MediaBackend.plex;
    // Snapshot what the remembering step needs, for the same reason the client
    // is read here: everything below crosses an async gap, and a second switch
    // may start before the reload claims the transition.
    final switchedItem = _currentMetadata;
    final switchedSubtitleTracks = _sourceSubtitleTracksForControls();
    final switchedAudioTracks = _currentMediaInfo?.audioTracks ?? const <MediaAudioTrack>[];
    PlexClient? streamSelectClient;
    if (isPlexBacked && (isSubtitleChange || isAudioChange) && serverId != null) {
      try {
        streamSelectClient = context.getPlexClientForServer(ServerId(serverId));
      } catch (_) {}
    }

    try {
      if (isVersionChange) {
        await saveMediaVersionIndexFor(_currentMetadata, effectiveMediaIndex, isCurrent: isCurrent);
        if (!(isCurrent?.call() ?? true)) return;
      }

      if (isPlexBacked && (isSubtitleChange || isAudioChange)) {
        if (!(isCurrent?.call() ?? true)) return;
        final partId = _currentMediaInfo?.partId;
        if (streamSelectClient == null || partId == null) {
          throw StateError('No Plex part available for stream selection');
        }
        final saved = await streamSelectClient.selectStreams(
          partId,
          audioStreamID: isAudioChange ? effectiveAudioStreamId : null,
          subtitleStreamID: isSubtitleChange ? effectiveSubtitleStreamId : null,
          allParts: true,
        );
        if (!(isCurrent?.call() ?? true)) return;
        if (!saved) {
          throw StateError('Failed to select streams');
        }
        await _rememberSwitchedSourceLanguages(
          item: switchedItem,
          subtitleTracks: switchedSubtitleTracks,
          audioTracks: switchedAudioTracks,
          subtitleStreamId: isSubtitleChange ? effectiveSubtitleStreamId : null,
          audioStreamId: isAudioChange ? effectiveAudioStreamId : null,
          plexClient: streamSelectClient,
          isCurrent: isCurrent,
        );
        if (!(isCurrent?.call() ?? true)) return;
      }

      if (_currentMetadata.backend != MediaBackend.plex && (isAudioChange || isSubtitleChange)) {
        await _rememberSwitchedSourceLanguages(
          item: switchedItem,
          subtitleTracks: switchedSubtitleTracks,
          audioTracks: switchedAudioTracks,
          subtitleStreamId: isSubtitleChange ? effectiveSubtitleStreamId : null,
          audioStreamId: isAudioChange ? effectiveAudioStreamId : null,
          isCurrent: isCurrent,
        );
      }
      if (!(isCurrent?.call() ?? true)) return;
      await _reloadMediaInPlace(
        metadata: _currentMetadata.copyWith(viewOffsetMs: currentPlayer.state.position.inMilliseconds),
        selectedMediaIndex: effectiveMediaIndex,
        selectedMediaSourceId: effectiveMediaSourceId,
        qualityPreset: effectivePreset,
        // A version change selects a different part, and stream ids are
        // per-part — only same-part switches may carry the current id.
        selectedAudioStreamId: isVersionChange ? newAudioStreamId : effectiveAudioStreamId,
        selectedSubtitleStreamId: _serverSupportsSubtitleSelection
            ? (isVersionChange ? newSubtitleStreamId : effectiveSubtitleStreamId)
            : null,
        useCurrentAudioStreamSelection: !isVersionChange,
        resumePosition: currentPlayer.state.position,
        preserveCurrentTrackSelection: false,
        reason: 'source switch',
        shouldContinue: shouldContinue,
      );
    } catch (e) {
      if (mounted) {
        showErrorSnackBar(context, friendlyError(e));
      }
    }
  }

  /// Reload a VOD item/source while keeping the route, player instance, and
  /// native renderer alive. This is the common path for episode navigation,
  /// queue item jumps, Watch Together media switches, and source changes.
  Future<bool> _reloadMediaInPlace({
    required MediaItem metadata,
    int? selectedMediaIndex,
    String? selectedMediaSourceId,
    TranscodeQualityPreset? qualityPreset,
    int? selectedAudioStreamId,
    int? selectedSubtitleStreamId,
    Duration? resumePosition,
    bool preserveCurrentTrackSelection = false,
    bool useCurrentAudioStreamSelection = true,
    String reason = 'media reload',
    bool Function()? shouldContinue,
    bool reopeningFailedReload = false,
    bool startPaused = false,
    void Function(Object error)? onFailed,
  }) async {
    if (!(shouldContinue?.call() ?? true)) return false;
    if (widget.isLive) {
      _clearEpisodeLoadingFlags();
      return false;
    }
    final existingPlayer = player;
    if (!mounted || existingPlayer == null || _playbackTransition != _PlaybackTransition.idle) {
      if (mounted) _clearEpisodeLoadingFlags();
      return false;
    }

    _playbackTransition = _PlaybackTransition.reloadingMedia;
    final currentPlayer = player!;
    final attempt = _beginPlaybackAttempt(currentPlayer, isMediaReload: true);
    bool isCurrentReload() => attempt.isCurrent && (shouldContinue?.call() ?? true);

    // The session itself swaps atomically at the open boundary, so the only
    // rollback state is the eagerly-set identity (shown by the loading UI)
    // and the first-frame flag.
    final previousMetadata = _currentMetadata;
    final previousMediaIndex = _effectiveSelectedMediaIndex;
    final previousPartId = _currentMediaInfo?.partId;
    final previousHasFirstFrame = _hasFirstFrame.value;
    final isItemChange = previousMetadata.globalKey != metadata.globalKey;
    // Here and not at the callers: a refused reload leaves the title playing and
    // its track on the way, and every path to another title passes this line. The
    // old track's wait would otherwise run on until after open(), and landing in
    // that gap puts the previous title's text on this one.
    if (isItemChange) _deferredSubtitles.abortPending();

    final currentAudioTrack = preserveCurrentTrackSelection ? currentPlayer.state.track.audio : null;
    final currentSubtitleTrack = preserveCurrentTrackSelection ? currentPlayer.state.track.subtitle : null;
    final currentSecondarySubtitleTrack = preserveCurrentTrackSelection
        ? currentPlayer.state.track.secondarySubtitle
        : null;
    final wasPlayingBeforeReload = _playbackIntentShouldPlay;
    var didOpenReplacement = false;
    // The answer this reload got and has not handed to the player yet.
    PlaybackInitializationResult? unopened;
    Duration? reopenAt;

    // Capture context-dependent values before async gaps. The neutral
    // [PlaybackInitializationService] consumes [mediaClient] regardless of
    // backend. We still narrow to [plexClient] for [TrackManager]'s
    // server-side track persistence, which is Plex-only — Jellyfin
    // sessions get a null `getPlexClient` and skip that path.
    final offlineWatchService = context.read<OfflineWatchSyncService>();
    final userProfileProvider = context.read<UserProfileProvider>();
    final playbackState = context.read<PlaybackStateProvider>();
    final database = context.read<AppDatabase>();
    final serverManager = context.read<MultiServerProvider>().serverManager;
    // Cycle the Watch Together attachment across every reload: the reload's
    // internal pause/open churn must not leak into the sync layer as user
    // intents. Readiness re-handshakes on re-attach (item changes start a
    // new media epoch; same-item source switches group-wait while we
    // reload).
    final watchTogether = _activeWatchTogetherSession();
    final watchTogetherWasAttached = watchTogether?.hasAttachedPlayer ?? false;
    final cycleWatchTogetherAttachment = watchTogetherWasAttached;
    // Watch Together starts the group itself; a reload that stays paused is
    // opened the same way and started by the viewer.
    final wtOwnsStart = startPaused || _watchTogetherOwnsPlaybackStart();

    if (!isCurrentReload()) return true;

    final targetMediaIndex = selectedMediaIndex ?? _effectiveSelectedMediaIndex;
    final targetQualityPreset = qualityPreset ?? _selectedQualityPreset;
    final targetAudioStreamId = useCurrentAudioStreamSelection
        ? selectedAudioStreamId ?? _selectedAudioStreamId
        : selectedAudioStreamId;
    // Eager identity-only: the loading UI shows the new title immediately,
    // while the selection/source state flips with the session commit at the
    // open boundary.
    _currentMetadata = metadata;
    VideoPlayerScreenState._activeId = metadata.id;
    VideoPlayerScreenState._activeMediaIndex = targetMediaIndex;
    _unfocusPlayNextPrompt();
    _showPlayNextDialog = false;
    _autoPlayCountdown.cancel();
    _hasFirstFrame.value = false;

    try {
      // Detach before pausing so the reload's internal pause can't broadcast
      // a party-wide pause; the finally below restores the attachment.
      if (cycleWatchTogetherAttachment) {
        watchTogether!.detachPlayer();
      }
      try {
        await currentPlayer.pause();
      } catch (e) {
        appLogger.w('Failed to pause before $reason', error: e);
      }
      if (!isCurrentReload()) return true;

      // Overlap the old item's stop report with the resolve round-trip; it
      // is awaited again right before the open below.
      final stoppedProgressFuture = _sendStoppedProgressOnce();
      // Pleya stop owns the item's held conversion; finish before binding its replacement.
      if (metadata.backend == MediaBackend.pleyaServer) {
        await stoppedProgressFuture;
        if (!isCurrentReload()) return true;
      }

      final playbackResolver = PlaybackSourceResolver(serverManager: serverManager, database: database);
      final playbackContext = await playbackResolver.resolve(
        metadata: metadata,
        selectedMediaIndex: targetMediaIndex,
        selectedMediaSourceId: selectedMediaSourceId,
        offlineLibraryMode: _offlineLibraryMode,
        qualityPreset: targetQualityPreset,
        selectedAudioStreamId: targetAudioStreamId,
        selectedSubtitleStreamId: selectedSubtitleStreamId,
        selectSourceTracks: metadata.backend == MediaBackend.pleyaServer
            ? (info) => _selectSourceTracksBeforeOpen(
                info,
                forPlayer: currentPlayer,
                metadata: metadata,
                isCurrent: isCurrentReload,
              )
            : null,
        sessionIdentifier: _playbackSessionIdentifier,
        transcodeSessionId: _playbackTranscodeSessionId,
        startAtViewOffset: currentPlayer.keepsAbsoluteTimestamps,
      );
      unopened = playbackContext.result;
      if (!isCurrentReload()) return true;
      final result = playbackContext.result;
      final mediaClient = playbackContext.reportingClient;
      final plexClient = mediaClient is PlexClient ? mediaClient : null;
      final streamHeaders = playbackContext.streamHeaders;

      if (result.videoUrl == null) {
        throw PlaybackException('No video URL available');
      }

      // Build the replacement session now, commit it only once open()
      // succeeds — until then every session-derived getter still describes
      // the item that is actually playing.
      final session = PlaybackSession.fromContext(
        playbackContext,
        requestedQualityPreset: targetQualityPreset,
        requestedMediaSourceId: selectedMediaSourceId,
      );
      if (result.fallbackReason != null && !targetQualityPreset.isOriginal && mounted) {
        showErrorSnackBar(context, t.videoControls.transcodeUnavailableFallback);
      }

      final openResumePosition = await resolveOpenResumePosition(
        metadata: metadata,
        isOffline: _offlineLibraryMode || result.isOffline,
        offlineWatchService: offlineWatchService,
        requested: resumePosition,
      );
      if (!isCurrentReload()) return true;

      final displayCriteria = result.mediaInfo?.displayCriteria;
      final settingsService = await SettingsService.getInstance();
      if (!isCurrentReload()) return true;

      // Same pre-open frame-rate orchestration as the initial start flow —
      // including the Android MPV startup decoder refresh, whose gate is
      // armed before open and released after track setup below.
      final frameRatePlan = await _prepareFrameRateForOpen(
        currentPlayer: currentPlayer,
        settingsService: settingsService,
        preKnownFps: displayCriteria?.fps,
        preKnownWidth: displayCriteria?.width ?? 0,
        preKnownHeight: displayCriteria?.height ?? 0,
        hasVideoUrl: true,
        ensureAudioFocus: () => currentPlayer.requestAudioFocus(),
      );
      if (frameRatePlan == null || !isCurrentReload()) return true;
      _frameRate.resetForNewItem();
      if (frameRatePlan.countsAsApplied) _frameRate.applied = true;

      await _primeDisplayCriteria(
        player: currentPlayer,
        settingsService: settingsService,
        displayCriteria: displayCriteria,
        isTranscoding: result.isTranscoding,
      );
      if (!isCurrentReload()) return true;
      final openTiming = playbackOpenTiming(
        backend: metadata.backend,
        isTranscoding: result.isTranscoding,
        resumePosition: openResumePosition,
        durationMs: metadata.durationMs,
        streamStart: result.streamStart,
      );
      await stoppedProgressFuture;
      if (!isCurrentReload()) return true;
      _progressTracker?.stopTracking();
      _progressTracker?.dispose();
      _progressTracker = null;
      unawaited(DiscordRPCService.instance.stopPlayback());
      unawaited(TraktScrobbleService.instance.stopPlayback());
      unawaited(TrackerCoordinator.instance.stopPlayback());
      // DEC-111 (7): another item is another title, so its loudness evidence
      // starts over before loadfile. A reopen of the same item keeps it.
      if (isItemChange) await _audioOutput?.beginTitle();
      if (!isCurrentReload()) return true;

      frameRatePlan.armStartupRefreshGate(currentPlayer);
      final externalSubtitlePlan = _prepareExternalSubtitleOpenPlan(
        player: currentPlayer,
        externalSubtitles: result.externalSubtitles,
        deferredSubtitle: result.deferredSubtitle,
      );
      final didOpen = await _openMediaOnPlayer(
        player: currentPlayer,
        settingsService: settingsService,
        videoUrl: result.videoUrl!,
        isTranscoding: result.isTranscoding,
        // Not _isOfflinePlayback: the replacement session commits later, in
        // onOpened, so the getter still describes the previous item here.
        isLocalMedia: _offlineLibraryMode || result.usesLocalMedia,
        selectedVersion: result.selectedVersion,
        timing: openTiming,
        headers: result.usesLocalMedia ? null : streamHeaders,
        play: !frameRatePlan.holdPlaybackStart && !wtOwnsStart && externalSubtitlePlan.canStartBeforeTrackSetup,
        externalSubtitlesAtOpen: externalSubtitlePlan.subtitlesAtOpen,
        shouldContinue: isCurrentReload,
        onOpened: () {
          // The player now owns the new file — publish the session at the
          // same boundary so identity and source state flip together.
          didOpenReplacement = true;
          unopened = null;
          _commitPlaybackSession(session);
        },
      );
      if (!didOpen || !isCurrentReload()) return true;
      await _initVideoFilterAndPip();
      if (!isCurrentReload()) return true;
      _completionLatch.reset();

      // Versions/mediaInfo come from the committed session; rebuild so the
      // controls pick them up. Same-part switches (quality/audio/subtitle)
      // keep the scrub-preview source — BIF/trickplay is per part, so a
      // reset would re-download identical bytes.
      final reusesScrubPreview =
          previousMetadata.globalKey == metadata.globalKey &&
          previousPartId != null &&
          previousPartId == result.mediaInfo?.partId;
      if (reusesScrubPreview) {
        _setPlayerState(() {});
      } else {
        _resetScrubPreviewForNewItem(metadata: metadata, mediaInfo: result.mediaInfo, mediaClient: mediaClient);
      }
      _clearEpisodeLoadingFlags();
      if (isItemChange) _showChromeForSwappedItem();

      // The manager is per item, the session intent is per playback: read it
      // off the outgoing manager before disposing it, so a language the viewer
      // chose two episodes ago still outranks anything the new file suggests.
      final carriedSessionIntent = _trackManager?.sessionIntent;
      _trackManager?.dispose();
      final trackManager = _buildTrackManager(
        forPlayer: currentPlayer,
        metadata: metadata,
        plexClient: plexClient,
        getProfileSettings: () => userProfileProvider.profileSettings,
        sessionIntent: carriedSessionIntent,
        preferredAudioTrack: currentAudioTrack,
        preferredSubtitleTrack: currentSubtitleTrack,
        preferredSecondarySubtitleTrack: currentSecondarySubtitleTrack,
      );
      _trackManager = trackManager;
      trackManager.cacheExternalSubtitles(result.externalSubtitles);

      final resumeForStartupFrame =
          frameRatePlan.needsStartupRefresh && externalSubtitlePlan.requiresPostOpenAdd && !wtOwnsStart;
      await _applyTracksAfterOpen(
        trackManager: trackManager,
        externalSubtitlePlan: externalSubtitlePlan,
        isCurrent: shouldContinue == null ? null : isCurrentReload,
        // Same guard as the start path: don't resume a player a newer flow
        // owns, and let a pending startup gate (or Watch Together's group
        // start) own the resume instead. Post-open external-subtitle paths
        // resume once here so the startup refresh gate can observe a frame.
        shouldResumeAfterSubtitleLoad: () =>
            (!frameRatePlan.holdPlaybackStart || resumeForStartupFrame) &&
            !wtOwnsStart &&
            mounted &&
            player == currentPlayer &&
            isCurrentReload(),
        applySelectionWhenResumeSkipped: wtOwnsStart && !frameRatePlan.holdPlaybackStart,
      );
      if (!isCurrentReload()) return true;

      await _releaseFrameRateStartupGate(
        currentPlayer: currentPlayer,
        settingsService: settingsService,
        plan: frameRatePlan,
        isCurrent: shouldContinue == null ? null : isCurrentReload,
        resumeAfterStartupGate: (reason) async {
          if (!isCurrentReload()) return;
          await _resumeAfterStartupGateOrYieldToWatchTogether(
            currentPlayer: currentPlayer,
            externalSubtitlePlan: externalSubtitlePlan,
            reason: reason,
            wtOwnsStart: wtOwnsStart,
            isCurrent: shouldContinue == null ? null : isCurrentReload,
          );
        },
        playbackResumedForStartupFrame: resumeForStartupFrame,
      );
      if (!isCurrentReload()) return true;

      // Same helper as the initial start flow, so any future change lands in
      // both paths together.
      _wirePerItemPlaybackServices(
        metadata: metadata,
        mediaClient: mediaClient,
        offlineWatchService: offlineWatchService,
        playSessionId: _playbackPlaySessionId,
        playMethod: _playbackPlayMethod,
        mediaInfo: _currentMediaInfo,
      );

      try {
        playbackState.setCurrentItem(metadata);
      } catch (e) {
        appLogger.d('playbackState.setCurrentItem failed', error: e);
      }

      unawaited(_startAdjacentEpisodesLoad(metadata: metadata, attempt: attempt));
      if (!isCurrentReload()) return true;

      if (_autoPipEnabled) {
        unawaited(_videoPIPManager?.updateAutoPipState(isPlaying: currentPlayer.state.playing));
      }
      return true;
    } catch (e) {
      if (!isCurrentReload()) return true;
      _completionLatch.reset();
      if (!didOpenReplacement) {
        // Nothing was opened: the previous session is still committed, so
        // only the eagerly-set identity needs restoring before resuming.
        _currentMetadata = previousMetadata;
        VideoPlayerScreenState._activeId = previousMetadata.id;
        VideoPlayerScreenState._activeMediaIndex = previousMediaIndex;
        _hasFirstFrame.value = previousHasFirstFrame;
        if ((_playbackSession?.holdsServerConversion ?? false) && !reopeningFailedReload) {
          // The stop that preceded the failed plan ended this conversion, so
          // resuming would play out the buffer and stop. It has to come first:
          // with every slot taken a new plan is refused while the old one runs.
          reopenAt = currentPlayer.state.position;
        } else {
          // If the stop report already went out, un-latch the tracker so the
          // resumed session keeps reporting (and its eventual real stop sends).
          _progressTracker?.resumeAfterStoppedReport();
          if (wasPlayingBeforeReload && mounted && player == currentPlayer) {
            unawaited(_playWithPlaybackIntent(currentPlayer));
          }
        }
      } else if (_progressTracker == null && player == currentPlayer) {
        // The new file is playing and its session is committed — keep the
        // new identity and make sure progress reporting is wired to the
        // item actually on screen (the failure may have hit before
        // _wirePerItemPlaybackServices ran).
        _wirePerItemPlaybackServices(
          metadata: metadata,
          mediaClient: _playbackSession?.reportingClient,
          offlineWatchService: offlineWatchService,
          playSessionId: _playbackPlaySessionId,
          playMethod: _playbackPlayMethod,
          mediaInfo: _currentMediaInfo,
        );
      }
      // Unconditional setState — beyond the flags this also publishes the
      // rolled-back identity (_clearEpisodeLoadingFlags skips the rebuild
      // when no loading flags are set).
      _setPlayerState(() {
        _isLoadingNext = false;
        _isLoadingPrevious = false;
      });
      if (isItemChange) _showChromeForSwappedItem();
      appLogger.e('Failed to reload media in-place during $reason', error: e);
      // Past the open the caller has its new stream, so the viewer hears of it
      // the usual way.
      if (onFailed != null && !didOpenReplacement) {
        onFailed(e);
      } else if (mounted) {
        showErrorSnackBar(context, friendlyError(e));
      }
    } finally {
      unopened?.release?.call();
      // Release the reload transition unless a newer flow already took
      // ownership (a non-reload attempt force-idles it; a newer reload can
      // then re-acquire it).
      if (attempt.isCurrent && _playbackTransition == _PlaybackTransition.reloadingMedia) {
        _playbackTransition = _PlaybackTransition.idle;
      }
      // The `!isCurrentReload()` exits above hand the screen to a newer flow
      // without touching the loading flags. Only a newer *reload* clears them
      // itself; every other take-over (transcode restart, channel switch,
      // unmount) would leave `_isLoadingNext` stuck true, which turns Play
      // Next into a silent no-op for the rest of the session.
      final newerReloadOwnsFlags = !attempt.isCurrent && _playbackTransition == _PlaybackTransition.reloadingMedia;
      if (!newerReloadOwnsFlags) _clearEpisodeLoadingFlags();
      // Restore Watch Together sync on every exit: after a successful item
      // change (readiness re-handshakes for the new item), after a failed
      // reload (the still-playing old item must stay synced), and when the
      // controller auto-detached itself on a mid-reload player failure.
      // _currentMetadata is correct on both the success and rollback paths
      // by the time we get here.
      final reattachServerId = _currentMetadata.serverId;
      if (watchTogetherWasAttached &&
          watchTogether != null &&
          watchTogether.isInSession &&
          mounted &&
          player == currentPlayer &&
          reattachServerId != null &&
          !watchTogether.hasAttachedPlayer) {
        watchTogether.attachPlayer(
          currentPlayer,
          ratingKey: _currentMetadata.id,
          serverId: reattachServerId,
          mediaTitle: _currentMetadata.displayTitle,
          hasFirstFrame: _hasFirstFrame.value,
          remoteSeek: _seekPlayback,
        );
      }
    }

    // Past the finally, so this reload can claim the transition for itself.
    if (reopenAt != null) {
      await _reloadMediaInPlace(
        metadata: previousMetadata.copyWith(viewOffsetMs: reopenAt.inMilliseconds),
        selectedMediaIndex: previousMediaIndex,
        selectedMediaSourceId: _requestedMediaSourceId,
        qualityPreset: _selectedQualityPreset,
        selectedAudioStreamId: _selectedAudioStreamId,
        selectedSubtitleStreamId: _serverSupportsSubtitleSelection
            ? _selectedSourceSubtitleStreamIdForControls(_sourceSubtitleTracksForControls())
            : null,
        resumePosition: reopenAt,
        reason: 'reopen after a failed reload',
        shouldContinue: shouldContinue,
        reopeningFailedReload: true,
      );
    }
    return true;
  }
}

/// Hands a switch made in the source list to [manager] as the deliberate
/// choice it is: the same call a pick in the player's own track menu makes, so
/// it becomes the session intent and, with "Onthoud keuzes per serie" on, the
/// series preference.
@visibleForTesting
Future<void> rememberSourceSwitchThroughManager(
  TrackManager manager, {
  required List<MediaAudioTrack> audioTracks,
  required List<MediaSubtitleTrack> subtitleTracks,
  int? audioStreamId,
  int? subtitleStreamId,
  bool Function()? isCurrent,
}) async {
  final audio = audioTracks.where((t) => t.id == audioStreamId).firstOrNull;
  if (audio != null) {
    await manager.onAudioTrackChanged(
      AudioTrack(id: '${audio.id}', language: audio.languageCode, title: audio.title, codec: audio.codec),
      isCurrent: isCurrent,
    );
  }
  if (!(isCurrent?.call() ?? true)) return;
  final subtitle = subtitleTracks.where((t) => t.id == subtitleStreamId).firstOrNull;
  if (subtitleStreamId == 0 || subtitle != null) {
    await manager.onSubtitleTrackChanged(
      subtitleStreamId == 0
          ? SubtitleTrack.off
          : SubtitleTrack(
              id: '${subtitle!.id}',
              language: subtitle.languageCode,
              title: subtitle.title,
              codec: subtitle.codec,
              isForced: subtitle.forced,
            ),
      isCurrent: isCurrent,
    );
  }
}
