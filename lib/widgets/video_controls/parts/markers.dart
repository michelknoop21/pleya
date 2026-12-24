part of '../video_controls.dart';

extension _PlexVideoControlsMarkerMethods on _PlexVideoControlsState {
  void _listenToPosition() {
    _positionSubscription = widget.player.streams.position.listen((position) {
      _syncCurrentMarkerForPosition(position);
    });
  }

  void _syncCurrentMarkerForCurrentPosition() {
    _syncCurrentMarkerForPosition(widget.player.state.position);
  }

  void _syncCurrentMarkerForPosition(Duration position) {
    if (!_hasRenderedFirstFrame || _markers.isEmpty || !_markersLoaded) {
      _clearCurrentMarker();
      return;
    }

    MediaMarker? foundMarker;
    for (final marker in _markers) {
      // Filtered here rather than when the markers are loaded: `_markers` also
      // feeds the chapter marks on the timeline, and those stay.
      if (marker.containsPosition(position) && markerCanOfferSkip(marker: marker, kind: widget.metadata.kind)) {
        foundMarker = marker;
        break;
      }
    }

    if (foundMarker != _currentMarker && mounted) {
      _updateCurrentMarker(foundMarker);
    }
  }

  void _clearCurrentMarker() {
    final hasMarkerState =
        _currentMarker != null ||
        _skipButtonDismissed ||
        _autoSkipTimer != null ||
        _autoSkipProgress != 0.0 ||
        _skipButtonDismissTimer != null;
    if (!hasMarkerState) return;

    if (_currentMarker != null || _skipButtonDismissed) {
      _setControlsState(() {
        _currentMarker = null;
        _skipButtonDismissed = false;
      });
    }
    _restoreFocusFromSkipMarker();
    if (_skipMarkerFocusNode.hasFocus) _skipMarkerFocusNode.unfocus();
    _cancelAutoSkipTimer();
    _cancelSkipButtonDismissTimer();
  }

  /// Updates the current marker and manages auto-skip/focus behavior.
  void _updateCurrentMarker(MediaMarker? foundMarker) {
    if (!_hasRenderedFirstFrame) {
      _clearCurrentMarker();
      return;
    }

    if (foundMarker == null) {
      _clearCurrentMarker();
      return;
    }

    _setControlsState(() {
      _currentMarker = foundMarker;
      _skipButtonDismissed = false;
    });

    _startAutoSkipTimer(foundMarker);

    // Auto-skip OFF: dismiss button after 7s if no interaction.
    // Auto-skip ON: the countdown consumes the marker, so the button goes with
    // it -- but only if there is a countdown. With a delay of zero
    // _startAutoSkipTimer returns without arming anything, and without the
    // dismiss timer as well the button would then sit there indefinitely.
    if (!_shouldAutoSkipForMarker(foundMarker) || _autoSkipDelay <= 0) {
      _startSkipButtonDismissTimer();
    }

    // Auto-focus skip button on TV when marker appears (only in keyboard/TV mode).
    // Never while the TV panel is open: the button sits outside the panel's
    // scope, so taking focus there strands Menu outside the panel (build 389).
    // Only from the neutral video (PLR-REMOTE-UX1): not over the panel, a sheet,
    // the queue, a scrub preview or visible controls, which each own focus.
    if (PlatformDetector.isTV() && InputModeTracker.isKeyboardMode(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isVideoFocusNeutral) {
          _skipMarkerFocusNode.requestFocus();
        }
      });
    }
  }

  bool get _isVideoFocusNeutral {
    if (_tvInfoPanelVisible) return false;
    // The visible bar or strip keeps the focus it has. Only a TV asks this.
    if (_showControls) return false;
    if (OverlaySheetController.maybeOf(context)?.isOpen ?? false) return false;
    return !AppleTvRemoteTouchService.instance.isScrubPanActive;
  }

  /// The chapter or queue strip is open on a TV, where it is the only element of
  /// the bar that can take focus.
  bool get _tvContentStripOpen => PlatformDetector.isTV() && widget.chromeController.contentStripVisible;

  /// The skip button is going away under focus: hand focus to a place that
  /// exists, the way the controls hide does, unless another layer has it. In an
  /// open strip that is the chapter that plays, not the one beside the button:
  /// a skip moves playback, and the strip scrolls along with it.
  void _restoreFocusFromSkipMarker() {
    if (!_skipMarkerFocusNode.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _tvInfoPanelVisible) return;
      if (OverlaySheetController.maybeOf(context)?.isOpen ?? false) return;
      if (_tvContentStripOpen) {
        _desktopControlsKey.currentState?.showContentStrip();
      } else if (_showControls) {
        _desktopControlsKey.currentState?.requestPlayPauseFocus();
      } else {
        _focusNode.requestFocus();
      }
    });
  }

  Future<void> _skipMarker({bool skipAutoPlayCountdown = false}) async {
    if (_currentMarker == null || !_hasRenderedFirstFrame) return;

    final marker = _currentMarker!;
    final endTime = marker.endTime;
    final duration = widget.player.state.duration;
    final isAtEnd = duration > Duration.zero && (duration - endTime).inMilliseconds <= 1000;

    if (marker.isCredits && isAtEnd) {
      if (!skipAutoPlayCountdown && widget.onNext != null) {
        widget.onNext!.call();
      } else {
        // Drop the marker before the await: the parent opens its Play Next card
        // off the back of onReachedEnd, and a marker that is still set would
        // leave this button on screen next to that card.
        _restoreFocusFromSkipMarker();
        _setControlsState(() {
          _currentMarker = null;
        });
        // Seeking to EOF is unreliable due to position stream throttling,
        // so pause and defer to the parent's completion flow.
        await widget.player.pause();
        widget.onReachedEnd?.call(skipAutoPlayCountdown: skipAutoPlayCountdown);
      }
    } else {
      await _seekToPosition(endTime);
    }

    if (!mounted) return;
    _restoreFocusFromSkipMarker();
    _setControlsState(() {
      _currentMarker = null;
    });
    _cancelAutoSkipTimer();
    _cancelSkipButtonDismissTimer();
  }

  void _startAutoSkipTimer(MediaMarker marker) {
    _cancelAutoSkipTimer();
    if (!_hasRenderedFirstFrame) return;

    final shouldAutoSkip = _shouldAutoSkipForMarker(marker);

    if (!shouldAutoSkip || _autoSkipDelay <= 0) return;

    _autoSkipProgress = 0.0;
    const tickDuration = Duration(milliseconds: 200);
    final totalTicks = (_autoSkipDelay * 1000) / tickDuration.inMilliseconds;

    if (totalTicks <= 0) return;

    _autoSkipTimer = Timer.periodic(tickDuration, (timer) {
      if (!mounted || _currentMarker != marker) {
        timer.cancel();
        return;
      }

      _setControlsState(() {
        _autoSkipProgress = (timer.tick / totalTicks).clamp(0.0, 1.0);
      });

      if (timer.tick >= totalTicks) {
        timer.cancel();
        _performAutoSkip(skipAutoPlayCountdown: true);
      }
    });
  }

  void _cancelAutoSkipTimer() {
    final hadTimer = _autoSkipTimer != null;
    _autoSkipTimer?.cancel();
    _autoSkipTimer = null;
    if (mounted && (hadTimer || _autoSkipProgress != 0.0)) {
      _setControlsState(() {
        _autoSkipProgress = 0.0;
      });
    }
  }

  bool _cancelAutoSkipFromUserInteraction() {
    final hadActiveTimer = _autoSkipTimer?.isActive ?? false;
    if (!hadActiveTimer) return false;

    _cancelAutoSkipTimer();
    if (_currentMarker != null && !_skipButtonDismissed) {
      _startSkipButtonDismissTimer();
    }
    return true;
  }

  /// Starts/restarts the skip button dismiss timer. When it fires, hides the
  /// button and cancels any active auto-skip countdown.
  void _startSkipButtonDismissTimer() {
    _skipButtonDismissTimer?.cancel();
    if (!_hasRenderedFirstFrame) return;
    _skipButtonDismissTimer = Timer(const Duration(seconds: 7), () {
      if (!mounted || _currentMarker == null) return;
      // Never pull the button out from under the focus it holds while the
      // marker still applies; look again in seven seconds.
      if (_skipMarkerFocusNode.hasFocus) {
        _startSkipButtonDismissTimer();
        return;
      }
      _setControlsState(() {
        _skipButtonDismissed = true;
      });
      _cancelAutoSkipTimer();
    });
  }

  void _cancelSkipButtonDismissTimer() {
    _skipButtonDismissTimer?.cancel();
    _skipButtonDismissTimer = null;
  }

  /// Perform the appropriate skip action based on marker type and next episode availability
  void _performAutoSkip({bool skipAutoPlayCountdown = false}) {
    if (_currentMarker == null || !_hasRenderedFirstFrame) return;
    unawaited(_skipMarker(skipAutoPlayCountdown: skipAutoPlayCountdown));
  }

  bool _shouldAutoSkipForMarker(MediaMarker marker) {
    return shouldAutoSkipMarker(
      marker: marker,
      kind: widget.metadata.kind,
      autoSkipIntro: _autoSkipIntro,
      autoSkipCredits: _autoSkipCredits,
    );
  }

  bool _shouldShowAutoSkip() {
    if (_currentMarker == null) return false;
    return _shouldAutoSkipForMarker(_currentMarker!);
  }

  bool get _isSkipMarkerButtonVisible => shouldShowSkipMarkerButton(
    hasFirstFrame: _hasRenderedFirstFrame,
    hasMarker: _currentMarker != null,
    hasPlayNextPrompt: widget.playNextFocusNode != null,
    skipButtonDismissed: _skipButtonDismissed,
    controlsVisible: _showControls,
  );

  void _activateSkipMarker() {
    if (!_isSkipMarkerButtonVisible) return;
    _cancelAutoSkipTimer();
    _performAutoSkip();
  }

  Widget _buildSkipMarkerButton() {
    final isAutoSkipActive = _autoSkipTimer?.isActive ?? false;
    return SkipMarkerButton(
      marker: _currentMarker!,
      playerDuration: widget.player.state.duration,
      hasNextEpisode: widget.onNext != null,
      isAutoSkipActive: isAutoSkipActive,
      shouldShowAutoSkip: _shouldShowAutoSkip(),
      autoSkipDelay: _autoSkipDelay,
      autoSkipProgress: _autoSkipProgress,
      focusNode: _skipMarkerFocusNode,
      onActivate: _activateSkipMarker,
      onFocusDown: () {
        // Play/pause only exists while the controls are up; otherwise open them
        // so DOWN still lands somewhere.
        if (_tvContentStripOpen) {
          _desktopControlsKey.currentState?.returnToContentStrip();
        } else if (_showControls) {
          _desktopControlsKey.currentState?.requestPlayPauseFocus();
        } else {
          _showControlsWithFocus();
        }
      },
      onFocusExit: _releaseSkipMarkerFocus,
      onFocusRight: PlatformDetector.isTV() ? widget.cornerCardEntryFocusNode?.requestFocus : null,
    );
  }

  /// Hand focus back so the skip button is not a dead end. On a TV that is the
  /// open strip or the visible bar: the player root swallows every arrow while
  /// the chrome is up, so it would be a dead end itself (AN-6b).
  void _releaseSkipMarkerFocus() {
    if (_tvContentStripOpen) {
      _desktopControlsKey.currentState?.returnToContentStrip();
    } else if (PlatformDetector.isTV() && _showControls) {
      _desktopControlsKey.currentState?.requestPlayPauseFocus();
    } else {
      _focusNode.requestFocus();
    }
  }
}
