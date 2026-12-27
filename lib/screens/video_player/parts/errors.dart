part of '../../video_player_screen.dart';

extension _VideoPlayerErrorMethods on VideoPlayerScreenState {
  String _safePlaybackErrorMessage(Object error) {
    final raw = error.toString();
    if (raw.contains('No client registered')) {
      return t.notices.playbackConnectionLostBody;
    }
    // A recognised disc this build cannot play. Say that, instead of letting
    // mpv's "corrupt stream" reach the user for a perfectly fine DVD.
    if (error is UnsupportedDiscException) {
      return error.kind == DiscKind.dvd ? t.messages.dvdNotSupported : t.messages.discNotSupported;
    }
    // Plex said so before mpv opened anything: the flags from checkFiles=1
    // are the diagnosis, there is no log line to classify.
    if (error is PlaybackFileUnavailableException) {
      return t.notices.playbackFileUnavailableBody;
    }
    final redacted = LogRedactionManager.redact(raw);
    logNoticeError('playback-init', redacted);
    return switch (classifyPlaybackFailure(redacted)) {
      PlaybackFailureKind.fileUnavailable => t.notices.playbackFileUnavailableBody,
      PlaybackFailureKind.segmentUnavailable => t.notices.playbackSegmentUnavailableBody,
      PlaybackFailureKind.connectionLost => t.notices.playbackConnectionLostBody,
      PlaybackFailureKind.codecUnsupported => t.notices.playbackCodecUnsupportedBody,
      PlaybackFailureKind.serverError => t.notices.playbackServerErrorBody,
      PlaybackFailureKind.unknown => t.notices.playbackStoppedTitle,
    };
  }

  void _onPlayerError(PlayerError err) {
    appLogger.e('[Player ERROR] ${err.message}');
    if (!mounted || _isExiting.value) return;

    // Fatal, unrecoverable until server-side fix — show modal instead of a snackbar.
    if (err.cause == PlayerError.serverHttp500 || _sawServer500) {
      _showServerLimitDialog();
      return;
    }

    // Live TV: retry with progressively degraded stream settings
    // (mirrors Plex web client fallback chain).
    if (widget.isLive && _live.fallbackLevel < 2 && !_live.retrying) {
      _live.fallbackLevel++;
      _live.retrying = true;
      appLogger.w('Live stream failed, retrying with fallback level $_live.fallbackLevel');
      _retryLiveStream().whenComplete(() => _live.retrying = false);
      return;
    }

    // A stream the server took away looks like any other failure here. It says
    // which one it was, and only its own is worth another try.
    if (_playbackSession?.result.streamLease != null) {
      unawaited(
        _lostStream.check().then((gone) {
          if (!gone && mounted && !_isExiting.value) _failPlayback(err);
        }),
      );
      return;
    }
    _failPlayback(err);
  }

  void _failPlayback(PlayerError err) {
    // Fatal for this source: the notice is the report, the back is the exit,
    // and the activation site is told so it can offer another source once this
    // route is gone (hoofdstuk 15). Nothing here chooses one.
    _notePlaybackInitFailed();
    noticeController.show(noticeForPlaybackFailure(_redactPlayerError(_lastLogError ?? err.message)));
    _handleBackButton();
  }

  void _onPlayerLog(PlayerLog log) {
    if (!_sawServer500 && VideoPlayerScreenState._server500Pattern.hasMatch(log.text)) {
      _sawServer500 = true;
    }
    if (VideoPlayerScreenState._http401Pattern.hasMatch(log.text)) _lostStream.probe();
    if (log.level == PlayerLogLevel.error || log.level == PlayerLogLevel.fatal) {
      appLogger.e('[Player LOG ERROR] [${log.prefix}] ${log.text}');
      _rememberLogError(_redactPlayerError(log.text.trim()));
    }
  }

  String _redactPlayerError(String message) => LogRedactionManager.redact(message);

  Future<void> _showServerLimitDialog() async {
    if (!mounted) return;
    // Offer a one-step-lower restart when the server can transcode and we're
    // not already at the lowest preset — a common recovery for shared-server
    // bandwidth / transcode-limit rejections.
    final lowerPreset = _lowerQualityFallback();
    final tryLower = await showServerLimitDialog(context, canTryLowerQuality: lowerPreset != null);
    if (!mounted) return;
    if (tryLower && lowerPreset != null) {
      _retryWithLowerQuality(lowerPreset);
      return;
    }
    unawaited(_handleBackButton());
  }

  /// mpv ends a file whose source stops answering the way it ends one that
  /// played out. Only asked for a stream the server can take away.
  bool _stoppedBeforeTheEnd(Player currentPlayer) {
    if (_playbackSession?.result.streamLease == null) return false;
    final duration = currentPlayer.state.duration;
    return duration > Duration.zero && duration - currentPlayer.state.position > const Duration(seconds: 10);
  }

  /// Opens the title again where it was, or at [at], with the same choices and
  /// still paused when it was paused.
  Future<LostStreamReopen> _reopenLostStream(Duration? at) async {
    final currentPlayer = player;
    if (!mounted || currentPlayer == null || _playbackTransition != _PlaybackTransition.idle) {
      return LostStreamReopen.postponed;
    }
    final position = at ?? currentPlayer.state.position;
    Object? failure;
    final reloading = await _reloadMediaInPlace(
      metadata: _currentMetadata.copyWith(viewOffsetMs: position.inMilliseconds),
      selectedMediaIndex: _effectiveSelectedMediaIndex,
      selectedMediaSourceId: _requestedMediaSourceId,
      qualityPreset: _selectedQualityPreset,
      selectedAudioStreamId: _selectedAudioStreamId,
      selectedSubtitleStreamId: _serverSupportsSubtitleSelection
          ? _selectedSourceSubtitleStreamIdForControls(_sourceSubtitleTracksForControls())
          : null,
      resumePosition: position,
      preserveCurrentTrackSelection: true,
      reason: 'the server took the stream away',
      // One try: the old stream is gone, so there is nothing to reopen after it.
      reopeningFailedReload: true,
      startPaused: !_playbackIntentShouldPlay && !currentPlayer.state.playing,
      onFailed: (error) => failure = error,
    );
    if (failure case final error?) throw error;
    return reloading ? LostStreamReopen.reopened : LostStreamReopen.postponed;
  }

  Future<void> _showLostStream(Object? error) async {
    final currentPlayer = player;
    if (!mounted || _isExiting.value) return;
    if (currentPlayer != null) await _pauseWithPlaybackIntent(currentPlayer);
    if (!mounted) return;
    final retry = await showPlaybackRefusedDialog(
      context,
      title: t.notices.playbackStoppedTitle,
      message: error is PlaybackDeviceLimitException ? deviceLimitMessage(error.limit) : t.messages.streamLostBody,
      canRetry: true,
    );
    if (!mounted) return;
    if (retry) {
      _playbackIntentShouldPlay = true;
      _lostStream.retry();
      return;
    }
    unawaited(_handleBackButton());
  }

  /// Too many other devices watch: nothing was opened, so the only way is back
  /// to the title.
  Future<void> _showDeviceLimit(PlaybackDeviceLimitException error) async {
    await showPlaybackRefusedDialog(
      context,
      title: t.messages.serverLimitTitle,
      message: deviceLimitMessage(error.limit),
    );
    if (mounted) unawaited(_handleBackButton());
  }

  /// Handle notification when native player switched from ExoPlayer to MPV
  Future<void> _onBackendSwitched() async {
    _playerBackendLabel = 'mpv';
    _recordLifecycleState('backend_switched', action: 'mpv_fallback');

    _toastController.show(
      Symbols.swap_horiz_rounded,
      t.messages.switchingToCompatiblePlayer,
      duration: const Duration(seconds: 2),
    );

    await _trackManager?.onBackendSwitched();
    await _deferredSubtitles.reattach();
  }
}
