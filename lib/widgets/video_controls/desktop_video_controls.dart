import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:pleya/widgets/app_icon.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';

import '../../focus/dpad_navigator.dart';
import '../../focus/key_event_utils.dart';
import '../../media/media_item.dart';
import '../../mpv/mpv.dart';
import '../../media/media_source_info.dart';
import '../../services/apple_tv_remote_touch_service.dart';
import '../../services/fullscreen_state_manager.dart';
import '../../services/scrub_preview_source.dart';
import '../../utils/desktop_window_padding.dart';
import '../../automation/automation_ids.dart';
import '../../automation/automation_node.dart';
import '../../utils/platform_detector.dart';
import '../../utils/layout_constants.dart';
import '../tv/tv_page_surface.dart';
import '../tv/tv_unified_layout.dart';
import '../../utils/formatters.dart';
import '../../i18n/strings.g.dart';
import '../../focus/card_focus_scope.dart';
import '../../utils/tv_hig.dart';
import '../../focus/focusable_wrapper.dart';
import '../../focus/input_mode_tracker.dart';
import '../../models/livetv_capture_buffer.dart';
import 'film_frame_palette.dart';
import 'helpers/apple_tv_scrub_pan.dart';
import 'models/track_controls_state.dart';
import 'player_corner_offset.dart';
import 'tv_info_panel/tv_panel_types.dart';
import 'widgets/content_strip.dart';
import 'widgets/live_timeline_bar.dart';
import 'widgets/first_frame_guard.dart';
import 'widgets/play_pause_stream_builder.dart';
import 'widgets/tv_title_scrim.dart';
import 'widgets/video_controls_header.dart';
import 'widgets/video_timeline_bar.dart';
import 'widgets/tv_quality_summary_line.dart';
import '../pleya_fly/fly_follow_indicators.dart';
import 'widgets/volume_control.dart';
import 'widgets/track_chapter_controls.dart';

/// Corner radius of the filled play/pause button in the transport row.
const double _kPrimaryButtonRadius = 12;

/// Seek step multiplier for a streak of quickly repeated LEFT/RIGHT presses.
///
/// The streak counts follow-up presses that arrive inside the streak window,
/// which covers both a held d-pad (key repeats) and repeated remote clicks or
/// touchpad swipes. A lone press stays at 1x so a single tap keeps seeking by
/// exactly the configured step.
double seekMultiplierForStreak(int streak) {
  if (streak <= 0) {
    return 1.0;
  } else if (streak <= 5) {
    return 1.5;
  } else if (streak <= 15) {
    return 3.0;
  } else if (streak <= 30) {
    return 6.0;
  } else {
    return 10.0;
  }
}

/// Desktop-specific video controls layout with top bar and bottom controls
class DesktopVideoControls extends StatefulWidget {
  final Player player;
  final MediaItem metadata;
  final VoidCallback? onNext;
  final VoidCallback? onPrevious;
  final List<MediaChapter> chapters;
  final bool chaptersLoaded;
  final bool showChapterMarkersOnTimeline;
  final int seekTimeSmall;
  final VoidCallback onSeekToPreviousChapter;
  final VoidCallback onSeekToNextChapter;
  final VoidCallback? onSeekBackward;
  final VoidCallback? onSeekForward;
  final ValueChanged<Duration> onSeek;
  final ValueChanged<Duration> onSeekEnd;
  final VoidCallback? onScrubStart;
  final VoidCallback? onScrubEnd;
  final IconData Function(int) getReplayIcon;
  final IconData Function(int) getForwardIcon;

  /// Called when focus activity occurs (to reset hide timer)
  final VoidCallback? onFocusActivity;

  /// Called to request focus on play/pause button (e.g., when controls shown via keyboard)
  final VoidCallback? onRequestPlayPauseFocus;

  /// Called when user navigates up from timeline (to hide controls)
  final VoidCallback? onHideControls;

  final TrackControlsState trackControlsState;
  final VoidCallback? onBack;

  /// Notifier for whether first video frame has rendered (shows loading state when false).
  final ValueNotifier<bool>? hasFirstFrame;

  /// Optional callback that returns thumbnail image bytes for a given timestamp.
  final ScrubFrame? Function(Duration time)? thumbnailDataBuilder;

  /// Channel name for live TV display
  final String? liveChannelName;

  // Live TV time-shift
  final CaptureBuffer? captureBuffer;
  final bool isAtLiveEdge;
  final double streamStartEpoch;
  final int? currentPositionEpoch;
  final ValueChanged<int>? onLiveSeek;

  /// Relative live-TV skip callback (delta seconds); parent accumulates+debounces.
  final ValueChanged<int>? onLiveSeekBy;
  final VoidCallback? onJumpToLive;

  /// Whether to use dpad navigation for content strip (TV or keyboard nav mode)
  final bool useDpadNavigation;

  /// Server ID for content strip images
  final String? serverId;

  /// Whether to show the queue tab in the content strip
  final bool showQueueTab;

  /// Called when a queue item is selected in the content strip
  final Function(MediaItem)? onQueueItemSelected;

  /// Called to cancel auto-hide timer (e.g., when content strip is shown)
  final VoidCallback? onCancelAutoHide;

  /// Called to start auto-hide timer
  final VoidCallback? onStartAutoHide;

  /// Called when content strip visibility changes
  final ValueChanged<bool>? onContentStripVisibilityChanged;

  /// Called when a swipe-down on the Apple TV remote should open the TV info
  /// panel instead of the content strip.
  final VoidCallback? onTvInfoPanelRequested;

  /// Called when a button in the bar asks for the TV panel on a given tab: the
  /// tune button for Video, the tracks button for Sound or Subtitles, the
  /// chapters button for the chapter list. On TV the panel is the only player
  /// menu (DEC-101); the sheets stay for desktop and mobile.
  final ValueChanged<TvInfoPanelRequest>? onTvInfoPanelTabRequested;

  /// TV only: the share of this overlay's height the bottom block (controls
  /// or content strip) takes, reported after layout when it changes. The
  /// player lifts subtitles by it while the chrome is up (PLR-SUBS1).
  final ValueChanged<double>? onBottomChromeFractionChanged;
  final ValueChanged<double?>? onAppleTvPromptClearanceChanged;
  final FocusNode? stripPromptFocusNode;
  final bool reserveTwoStripPromptLanes;
  final bool subtitlesVisible;

  /// Called when a seek should be executed by the owning screen.
  final Future<void> Function(Duration position)? onSeekRequested;

  /// Called when a seek operation completes successfully.
  final Function(Duration position)? onSeekCompleted;

  const DesktopVideoControls({
    super.key,
    required this.player,
    required this.metadata,
    this.onNext,
    this.onPrevious,
    required this.chapters,
    required this.chaptersLoaded,
    this.showChapterMarkersOnTimeline = true,
    required this.seekTimeSmall,
    required this.onSeekToPreviousChapter,
    required this.onSeekToNextChapter,
    this.onSeekBackward,
    this.onSeekForward,
    required this.onSeek,
    required this.onSeekEnd,
    this.onScrubStart,
    this.onScrubEnd,
    required this.getReplayIcon,
    required this.getForwardIcon,
    this.onFocusActivity,
    this.onRequestPlayPauseFocus,
    this.onHideControls,
    this.trackControlsState = const TrackControlsState(),
    this.onBack,
    this.hasFirstFrame,
    this.thumbnailDataBuilder,
    this.liveChannelName,
    this.captureBuffer,
    this.isAtLiveEdge = true,
    this.streamStartEpoch = 0,
    this.currentPositionEpoch,
    this.onLiveSeek,
    this.onLiveSeekBy,
    this.onJumpToLive,
    this.useDpadNavigation = false,
    this.serverId,
    this.showQueueTab = false,
    this.onQueueItemSelected,
    this.onCancelAutoHide,
    this.onStartAutoHide,
    this.onContentStripVisibilityChanged,
    this.onTvInfoPanelRequested,
    this.onTvInfoPanelTabRequested,
    this.onBottomChromeFractionChanged,
    this.onAppleTvPromptClearanceChanged,
    this.stripPromptFocusNode,
    this.reserveTwoStripPromptLanes = false,
    this.subtitlesVisible = true,
    this.onSeekRequested,
    this.onSeekCompleted,
  });

  @override
  State<DesktopVideoControls> createState() => DesktopVideoControlsState();
}

class DesktopVideoControlsState extends State<DesktopVideoControls> {
  TrackControlsState get _trackControlsState => widget.trackControlsState;
  bool get _canControl => _trackControlsState.canControl;
  bool get _isLive => _trackControlsState.isLive;

  // Focus nodes for playback control buttons
  late final FocusNode _prevItemFocusNode;
  late final FocusNode _prevChapterFocusNode;
  late final FocusNode _skipBackFocusNode;
  late final FocusNode _playPauseFocusNode;
  late final FocusNode _skipForwardFocusNode;
  late final FocusNode _nextChapterFocusNode;
  late final FocusNode _nextItemFocusNode;
  late final FocusNode _goToLiveFocusNode;
  late final FocusNode _timelineFocusNode;

  // Focus node for volume control
  late final FocusNode _volumeFocusNode;

  // Focus nodes for track/chapter controls (max 8 buttons possible)
  late final List<FocusNode> _trackControlFocusNodes;

  // List of button focus nodes for horizontal navigation
  late final List<FocusNode> _buttonFocusNodes;

  // Progressive seek acceleration state
  LogicalKeyboardKey? _seekDirection; // Current direction being pressed
  int _seekStreak = 0; // Consecutive quick presses/repeats for acceleration
  DateTime? _lastSeekKeyAt; // Timestamp of the previous LEFT/RIGHT press

  // Preview thumbnail during sustained dpad/keyboard seeking
  bool _showKeyRepeatThumbnail = false;
  Timer? _keyRepeatThumbnailTimer;
  Timer? _timelineSeekDebounceTimer;
  Timer? _timelinePreviewClearTimer;
  Duration? _timelinePreviewPosition;
  Duration? _lastFlushedTimelinePreviewPosition;
  static const _keyRepeatThumbnailTimeout = Duration(milliseconds: 400);
  static const _timelineSeekDebounce = Duration(milliseconds: 350);
  static const _timelinePreviewClearDelay = Duration(seconds: 2);
  static const _seekStreakWindow = Duration(milliseconds: 800);

  // Explicit scrub mode: the timeline shows a preview position that LEFT/RIGHT
  // moves without seeking, select commits it and back cancels it.
  bool _timelineScrubMode = false;
  bool _resumeAfterTimelineScrub = false;

  // SCRUB1 (Apple TV): a stable handler identity for release, and the cursor
  // at touch-down for the first pan sample of a gesture.
  late final ScrubPanHandler _appleTvScrubPan = _onAppleTvScrubPan;
  Duration? _scrubGestureBase;
  Duration _scrubGestureOffset = Duration.zero;

  // Content strip state
  bool _contentStripVisible = false;
  bool _preferQueueTabOnOpen = false;
  final GlobalKey<ContentStripState> _contentStripKey = GlobalKey<ContentStripState>();
  final GlobalKey _bottomBlockKey = GlobalKey(debugLabel: 'playerBottomBlock');
  final GlobalKey _bottomTitleKey = GlobalKey(debugLabel: 'playerBottomTitle');

  // Track which button was last focused (for returning from content strip)
  FocusNode? _lastFocusedButtonNode;

  /// Whether the content strip has any content to show
  bool get _hasStripContent {
    return widget.chapters.isNotEmpty || hasQueueContent;
  }

  /// Whether the content strip may open. Everything in it moves playback, so on
  /// a TV it stays shut for a Watch Together guest without control.
  bool get _canOpenStrip => _hasStripContent && (_canControl || !PlatformDetector.isTV());

  /// Whether the content strip has a queue to show (independent of chapters).
  bool get hasQueueContent => widget.showQueueTab && widget.onQueueItemSelected != null;

  /// Whether a remote down-press may open the strip on the queue.
  bool get canOpenQueue => hasQueueContent && _canOpenStrip;

  /// Open the content strip from outside this widget (remote down-press).
  void showContentStrip({bool preferQueueTab = false}) => _showContentStrip(preferQueueTab: preferQueueTab);

  /// Focus back into the open strip from the prompt beside it, on the item it
  /// was left from.
  void returnToContentStrip() => _contentStripKey.currentState?.returnFocus();

  @override
  void initState() {
    super.initState();
    _prevItemFocusNode = FocusNode(debugLabel: 'PrevItem');
    _prevChapterFocusNode = FocusNode(debugLabel: 'PrevChapter');
    _skipBackFocusNode = FocusNode(debugLabel: 'SkipBack');
    _playPauseFocusNode = FocusNode(debugLabel: 'PlayPause');
    _skipForwardFocusNode = FocusNode(debugLabel: 'SkipForward');
    _nextChapterFocusNode = FocusNode(debugLabel: 'NextChapter');
    _nextItemFocusNode = FocusNode(debugLabel: 'NextItem');
    _goToLiveFocusNode = FocusNode(debugLabel: 'GoToLive');
    _timelineFocusNode = FocusNode(debugLabel: 'Timeline');
    _volumeFocusNode = FocusNode(debugLabel: 'Volume');

    // Create focus nodes for track controls (up to 8 buttons)
    _trackControlFocusNodes = List.generate(8, (i) => FocusNode(debugLabel: 'TrackControl$i'));

    _buttonFocusNodes = [
      _prevItemFocusNode,
      _prevChapterFocusNode,
      _skipBackFocusNode,
      _playPauseFocusNode,
      _skipForwardFocusNode,
      _nextChapterFocusNode,
      _nextItemFocusNode,
      _goToLiveFocusNode,
    ];
  }

  @override
  void didUpdateWidget(DesktopVideoControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trackControlsState.canControl && !_canControl && PlatformDetector.isTV()) _onControlLost();
  }

  /// A Watch Together guest lost control: the transport and the timeline stop
  /// answering and the strip may no longer be used. Move the remote off them.
  void _onControlLost() {
    // Read before the children rebuild: a disabled button drops its focus.
    final onTransport = _timelineFocusNode.hasFocus || _buttonFocusNodes.any((node) => node.hasFocus);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _canControl) return;
      if (_contentStripVisible) {
        // Beside the strip, on the skip button or a card, focus can stay.
        final inStrip = _contentStripKey.currentState?.hasFocus ?? false;
        inStrip ? _onContentStripNavigateUp() : hideContentStrip();
      } else if (onTransport) {
        requestPlayPauseFocus();
      }
    });
  }

  @override
  void dispose() {
    if (_timelineScrubMode) {
      _releaseAppleTvScrubPan();
      widget.onScrubEnd?.call();
    }
    _keyRepeatThumbnailTimer?.cancel();
    _timelineSeekDebounceTimer?.cancel();
    _timelinePreviewClearTimer?.cancel();
    _prevItemFocusNode.dispose();
    _prevChapterFocusNode.dispose();
    _skipBackFocusNode.dispose();
    _playPauseFocusNode.dispose();
    _skipForwardFocusNode.dispose();
    _nextChapterFocusNode.dispose();
    _nextItemFocusNode.dispose();
    _goToLiveFocusNode.dispose();
    _timelineFocusNode.dispose();
    _volumeFocusNode.dispose();
    for (final node in _trackControlFocusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  /// Request focus on the play/pause button (called when controls shown via keyboard)
  void requestPlayPauseFocus() => _requestBarFocus(_playPauseFocusNode);

  /// Request focus on the timeline (called when controls shown via LEFT/RIGHT)
  void requestTimelineFocus() => _requestBarFocus(_timelineFocusNode);

  /// Focus on [wanted], or on a TV on the nearest part of the bar that takes it.
  /// Without this a request that lands nowhere leaves focus on the player root,
  /// which swallows every arrow while the bar is up: live TV without a buffer
  /// has no timeline, and a Watch Together guest without control has neither a
  /// working timeline nor a play button.
  void _requestBarFocus(FocusNode wanted) {
    if (!PlatformDetector.isTV() || _takesFocus(wanted)) {
      wanted.requestFocus();
      return;
    }
    final fallbacks = [_playPauseFocusNode, ..._buttonFocusNodes, ..._trackControlFocusNodes];
    // Nothing built yet: the wanted node takes focus as soon as it is.
    fallbacks.firstWhere(_takesFocus, orElse: () => wanted).requestFocus();
  }

  /// Built, enabled, and for the timeline: listening to the remote.
  bool _takesFocus(FocusNode node) =>
      (node.context?.mounted ?? false) && node.canRequestFocus && (node != _timelineFocusNode || _canControl);

  /// UP from the row under the timeline. On a TV without a usable timeline it
  /// goes straight to the prompt above it, or stays.
  void _navigateUpFromRow() {
    if (PlatformDetector.isTV() && !_takesFocus(_timelineFocusNode)) {
      widget.stripPromptFocusNode?.requestFocus();
    } else {
      _timelineFocusNode.requestFocus();
    }
    widget.onFocusActivity?.call();
  }

  /// Get focus node for volume control
  FocusNode get volumeFocusNode => _volumeFocusNode;

  /// Get focus nodes for track controls
  List<FocusNode> get trackControlFocusNodes => _trackControlFocusNodes;

  /// Hide content strip (called by parent when controls hide)
  void hideContentStrip() {
    if (_contentStripVisible) {
      setState(() {
        _contentStripVisible = false;
      });
      widget.onContentStripVisibilityChanged?.call(false);
    }
  }

  /// Dismiss content strip and restore focus (called by parent on BACK key)
  void dismissContentStrip() {
    if (!_contentStripVisible) return;
    _onContentStripNavigateUp();
  }

  /// Handle left navigation from first track control - go to volume (or last button on TV)
  void navigateFromTrackToVolume() {
    if (PlatformDetector.isTV()) {
      // On TV (no volume), go to last mounted button
      for (int i = _buttonFocusNodes.length - 1; i >= 0; i--) {
        if (_isFocusTarget(_buttonFocusNodes[i])) {
          _buttonFocusNodes[i].requestFocus();
          widget.onFocusActivity?.call();
          return;
        }
      }
      _playPauseFocusNode.requestFocus(); // fallback
    } else {
      _volumeFocusNode.requestFocus();
    }
    widget.onFocusActivity?.call();
  }

  void _onFocusChange(bool hasFocus) {
    if (hasFocus) {
      widget.onFocusActivity?.call();
    } else {
      // Reset progressive seek state when timeline loses focus. An unconfirmed
      // scrub preview is dropped rather than committed — navigating away must
      // never seek behind the user's back.
      if (_timelineScrubMode) {
        _cancelTimelineScrub();
      } else {
        _flushTimelinePreviewSeek();
      }
      _resetSeekState();
    }
  }

  /// Track the last focused button node for returning from content strip
  void _onButtonRowFocusChange(bool hasFocus) {
    if (hasFocus) {
      widget.onFocusActivity?.call();
      // Find which button or track control has focus
      for (final node in _buttonFocusNodes) {
        if (node.hasFocus) {
          _lastFocusedButtonNode = node;
          return;
        }
      }
      for (final node in _trackControlFocusNodes) {
        if (node.hasFocus) {
          _lastFocusedButtonNode = node;
          return;
        }
      }
      if (_volumeFocusNode.hasFocus) {
        _lastFocusedButtonNode = _volumeFocusNode;
      }
    }
  }

  void _showContentStrip({bool preferQueueTab = false}) {
    if (PlatformDetector.isTV() && _contentStripVisible && !_canOpenStrip) {
      // Another episode emptied the open strip: nothing in it can take focus.
      _onContentStripNavigateUp();
      return;
    }
    if (!widget.useDpadNavigation || !_canOpenStrip) return;
    if (_contentStripVisible) {
      // Already visible - focus back into it
      _contentStripKey.currentState?.requestInitialFocus();
      return;
    }

    setState(() {
      _preferQueueTabOnOpen = preferQueueTab;
      _contentStripVisible = true;
    });
    widget.onContentStripVisibilityChanged?.call(true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _contentStripKey.currentState?.requestInitialFocus();
    });
  }

  void _onContentStripNavigateUp() {
    // Hide content strip and show normal controls again
    setState(() {
      _contentStripVisible = false;
    });
    widget.onContentStripVisibilityChanged?.call(false);

    // Return focus to the last focused button (or play/pause as fallback)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = _lastFocusedButtonNode;
      _requestBarFocus(target != null && target.context != null ? target : _playPauseFocusNode);
      widget.onFocusActivity?.call();
    });
  }

  /// Handle directional navigation for bottom control row.
  ///
  /// Returns [KeyEventResult.handled] if the key was processed,
  /// [KeyEventResult.ignored] otherwise.
  /// UP always navigates to timeline.
  KeyEventResult _handleDirectionalNavigation(KeyEvent event, {FocusNode? leftTarget, FocusNode? rightTarget}) {
    if (!event.isActionable) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.arrowLeft) {
      leftTarget?.requestFocus();
      widget.onFocusActivity?.call();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowRight) {
      rightTarget?.requestFocus();
      widget.onFocusActivity?.call();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowUp) {
      _navigateUpFromRow();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowDown) {
      if (_maybeRedirectSwipeDownToInfoPanel(event)) return KeyEventResult.handled;
      if (widget.useDpadNavigation && _canOpenStrip) {
        _showContentStrip(preferQueueTab: PlatformDetector.isAppleTV());
        return KeyEventResult.handled;
      }
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  /// Apple TV: a swipe-down asks for the TV info panel, a directional press
  /// keeps the normal arrowDown behavior. The touch service owns the verdict.
  bool _maybeRedirectSwipeDownToInfoPanel(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (!PlatformDetector.isAppleTV()) return false;
    final onTvInfoPanelRequested = widget.onTvInfoPanelRequested;
    if (onTvInfoPanelRequested == null) return false;
    if (!AppleTvRemoteTouchService.instance.isSwipeDirectional(LogicalKeyboardKey.arrowDown)) return false;
    onTvInfoPanelRequested();
    return true;
  }

  /// A mounted button that can take focus; a disabled one (`onPressed: null`) cannot.
  static bool _isFocusTarget(FocusNode node) => node.context != null && node.canRequestFocus;

  /// Handle key events for horizontal button navigation
  KeyEventResult _handleButtonKeyEvent(FocusNode _, KeyEvent event, int index) {
    // Find nearest mounted left neighbor
    FocusNode? leftTarget;
    for (int i = index - 1; i >= 0; i--) {
      if (_isFocusTarget(_buttonFocusNodes[i])) {
        leftTarget = _buttonFocusNodes[i];
        break;
      }
    }

    // Find nearest mounted right neighbor, falling through to volume/track controls
    FocusNode? rightTarget;
    for (int i = index + 1; i < _buttonFocusNodes.length; i++) {
      if (_isFocusTarget(_buttonFocusNodes[i])) {
        rightTarget = _buttonFocusNodes[i];
        break;
      }
    }
    rightTarget ??= PlatformDetector.isTV()
        ? (_trackControlFocusNodes.isNotEmpty ? _trackControlFocusNodes.first : null)
        : _volumeFocusNode;

    return _handleDirectionalNavigation(event, leftTarget: leftTarget, rightTarget: rightTarget);
  }

  /// Handle key events for volume control navigation
  KeyEventResult _handleVolumeKeyEvent(FocusNode _, KeyEvent event) {
    return _handleDirectionalNavigation(
      event,
      leftTarget: _nextItemFocusNode,
      rightTarget: _trackControlFocusNodes.isNotEmpty ? _trackControlFocusNodes.first : null,
    );
  }

  /// Reset progressive seek state
  void _resetSeekState() {
    _seekDirection = null;
    _seekStreak = 0;
    _lastSeekKeyAt = null;
    _keyRepeatThumbnailTimer?.cancel();
    _keyRepeatThumbnailTimer = null;
    if (_showKeyRepeatThumbnail) {
      setState(() => _showKeyRepeatThumbnail = false);
    }
  }

  /// Whether the explicit scrub mode can run: it needs a controllable VOD
  /// timeline with a known duration (live TV has its own time-shift path).
  bool get _canScrubTimeline => _canControl && !_isLive && widget.player.state.duration.inMilliseconds > 0;

  /// Enter scrub mode: pause (remembering whether we did), seed the preview at
  /// the current position and keep the thumbnail and the chrome on screen.
  void _enterTimelineScrubMode() {
    if (_timelineScrubMode) return;
    final wasPlaying = widget.player.state.playing;
    if (wasPlaying) widget.player.pause();
    _keyRepeatThumbnailTimer?.cancel();
    _keyRepeatThumbnailTimer = null;
    setState(() {
      _timelineScrubMode = true;
      _resumeAfterTimelineScrub = wasPlaying;
      _showKeyRepeatThumbnail = true;
    });
    _setTimelinePreviewPosition(widget.player.state.position);
    // SCRUB1: on Apple TV the touch surface moves the cursor freely.
    if (PlatformDetector.isAppleTV()) {
      _scrubGestureBase = null;
      _scrubGestureOffset = Duration.zero;
      final touch = AppleTvRemoteTouchService.instance;
      touch.setScrubPanHandler(_appleTvScrubPan);
      touch.touchActiveListenable.addListener(_onAppleTvTouchActiveChanged);
    }
    widget.onScrubStart?.call();
  }

  void _releaseAppleTvScrubPan() {
    if (!PlatformDetector.isAppleTV()) return;
    final touch = AppleTvRemoteTouchService.instance;
    touch.releaseScrubPanHandler(_appleTvScrubPan);
    touch.touchActiveListenable.removeListener(_onAppleTvTouchActiveChanged);
  }

  /// Touch-down in scrub mode: remember where the cursor stood. The cursor of
  /// a panning gesture is that base plus the gesture's own pan, so a system
  /// arrow that stepped it in between is not added on top. A ring click never
  /// pans, so its step stays.
  void _onAppleTvTouchActiveChanged() {
    if (!AppleTvRemoteTouchService.instance.isTouchActive) return;
    _scrubGestureBase = _timelinePreviewPosition ?? widget.player.state.position;
    _scrubGestureOffset = Duration.zero;
  }

  void _onAppleTvScrubPan(double dx, double speed) {
    if (!mounted || !_timelineScrubMode) return;
    final duration = widget.player.state.duration;
    final delta = appleTvScrubPanDelta(
      dx: dx,
      speed: speed,
      fullTravel: AppleTvRemoteTouchService.scrubPanFullTravel,
      duration: duration,
    );
    // Scrub entered with the finger already down: the gesture starts here.
    final base = _scrubGestureBase ??= _timelinePreviewPosition ?? widget.player.state.position;
    final target = Duration(
      milliseconds: (base + _scrubGestureOffset + delta).inMilliseconds.clamp(0, duration.inMilliseconds),
    );
    _scrubGestureOffset = target - base;
    _setTimelinePreviewPosition(target);
    widget.onFocusActivity?.call();
  }

  /// Leave scrub mode, resuming playback when entering it did the pausing.
  void _exitTimelineScrubMode() {
    if (!_timelineScrubMode) return;
    final shouldResume = _resumeAfterTimelineScrub;
    _timelineScrubMode = false;
    _resumeAfterTimelineScrub = false;
    _releaseAppleTvScrubPan();
    _resetSeekState();
    widget.onScrubEnd?.call();
    if (shouldResume) widget.player.play();
  }

  /// Select in scrub mode: commit the previewed position as a real seek.
  void _confirmTimelineScrub() {
    if (!_timelineScrubMode) return;
    _flushTimelinePreviewSeek();
    // Confirming a position on Apple TV is an explicit request to play.
    if (PlatformDetector.isAppleTV()) _resumeAfterTimelineScrub = true;
    _exitTimelineScrubMode();
  }

  /// Back/menu in scrub mode: drop the preview without seeking.
  void _cancelTimelineScrub() {
    if (!_timelineScrubMode) return;
    _timelineSeekDebounceTimer?.cancel();
    _timelineSeekDebounceTimer = null;
    _timelinePreviewClearTimer?.cancel();
    _timelinePreviewClearTimer = null;
    _lastFlushedTimelinePreviewPosition = null;
    if (_timelinePreviewPosition != null) {
      setState(() => _timelinePreviewPosition = null);
    }
    _exitTimelineScrubMode();
  }

  void _clearTimelinePreviewIfStill(Duration target) {
    if (!mounted || _timelinePreviewPosition != target) return;
    setState(() => _timelinePreviewPosition = null);
  }

  void _scheduleTimelinePreviewClear(Duration target) {
    _timelinePreviewClearTimer?.cancel();
    _timelinePreviewClearTimer = Timer(_timelinePreviewClearDelay, () => _clearTimelinePreviewIfStill(target));
  }

  void _flushTimelinePreviewSeek() {
    final target = _timelinePreviewPosition;
    _timelineSeekDebounceTimer?.cancel();
    _timelineSeekDebounceTimer = null;
    if (target == null) return;
    if (_lastFlushedTimelinePreviewPosition == target) return;
    _lastFlushedTimelinePreviewPosition = target;
    widget.onSeekEnd(target);
    _scheduleTimelinePreviewClear(target);
  }

  void _scheduleTimelinePreviewSeekFlush() {
    _timelineSeekDebounceTimer?.cancel();
    _timelineSeekDebounceTimer = Timer(_timelineSeekDebounce, _flushTimelinePreviewSeek);
  }

  void _setTimelinePreviewPosition(Duration position) {
    _timelinePreviewClearTimer?.cancel();
    _timelinePreviewClearTimer = null;
    if (_timelinePreviewPosition == position) return;
    _lastFlushedTimelinePreviewPosition = null;
    setState(() => _timelinePreviewPosition = position);
  }

  /// Show the timeline preview thumbnail during sustained key-repeat seeking.
  /// Arms a short timer that hides the thumbnail once repeats stop.
  void _triggerKeyRepeatThumbnail() {
    if (!_showKeyRepeatThumbnail) {
      setState(() => _showKeyRepeatThumbnail = true);
    }
    _keyRepeatThumbnailTimer?.cancel();
    _keyRepeatThumbnailTimer = Timer(_keyRepeatThumbnailTimeout, () {
      if (!mounted) return;
      setState(() => _showKeyRepeatThumbnail = false);
    });
  }

  /// Record a LEFT/RIGHT press and update the acceleration streak.
  ///
  /// The streak grows on every press that follows the previous one within
  /// [_seekStreakWindow] and starts over on a pause or a direction change.
  /// Timing rather than [KeyRepeatEvent] drives it, so repeated remote clicks
  /// and touchpad swipes (which only produce down/up pairs) accelerate the
  /// same way a held d-pad does.
  void _registerSeekKeyPress(LogicalKeyboardKey key) {
    final now = DateTime.now();
    final last = _lastSeekKeyAt;
    if (_seekDirection != key || last == null || now.difference(last) > _seekStreakWindow) {
      _seekStreak = 0;
    } else {
      _seekStreak++;
    }
    _seekDirection = key;
    _lastSeekKeyAt = now;
    // In scrub mode the thumbnail is already pinned on screen.
    if (_seekStreak > 0 && !_timelineScrubMode) {
      _triggerKeyRepeatThumbnail();
    }
  }

  /// Handle key events for timeline navigation
  KeyEventResult _handleTimelineKeyEvent(FocusNode _, KeyEvent event) {
    final key = event.logicalKey;

    // Select drives the explicit scrub mode: the first press pauses and starts
    // previewing, the next one commits the previewed position.
    if (key.isSelectKey && (_timelineScrubMode || _canScrubTimeline)) {
      return handleOneShotSelect(event, () {
        if (_timelineScrubMode) {
          _confirmTimelineScrub();
        } else {
          _enterTimelineScrubMode();
          // SCRUB1: clicked with the finger resting on the surface, so no
          // touch-down follows. The gesture starts now, before any early
          // system arrow could step the preview.
          if (PlatformDetector.isAppleTV() && AppleTvRemoteTouchService.instance.isTouchActive) {
            _scrubGestureBase = widget.player.state.position;
          }
        }
        widget.onFocusActivity?.call();
      });
    }

    // Back/menu cancels an in-progress preview instead of leaving the player.
    // Outside scrub mode the parent keeps its normal back handling.
    if (_timelineScrubMode && key.isBackKey) {
      return handleBackKeyAction(event, _cancelTimelineScrub);
    }

    // Handle key release. The acceleration streak deliberately survives the
    // release so repeated clicks keep climbing the tiers; it ages out on time.
    if (event is KeyUpEvent) {
      if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.arrowRight) {
        if (_trackControlsState.isTranscoding && !_timelineScrubMode) {
          _flushTimelinePreviewSeek();
          return KeyEventResult.handled;
        }
      }
      return KeyEventResult.ignored;
    }

    if (!event.isActionable) {
      return KeyEventResult.ignored;
    }

    final duration = widget.player.state.duration;
    final position = widget.player.state.position;

    // UP arrow - hide controls and reset seek state
    if (key == LogicalKeyboardKey.arrowUp) {
      if (_timelineScrubMode) {
        _cancelTimelineScrub();
      } else {
        _flushTimelinePreviewSeek();
      }
      _resetSeekState();
      widget.onHideControls?.call();
      return KeyEventResult.handled;
    }

    // DOWN arrow - move focus to play/pause button and reset seek state
    if (key == LogicalKeyboardKey.arrowDown) {
      // The timeline is left behind either way, also when the swipe hands the
      // key to the info panel below, so tidy the scrub state first.
      if (_timelineScrubMode) {
        _cancelTimelineScrub();
      } else {
        _flushTimelinePreviewSeek();
      }
      _resetSeekState();
      if (_maybeRedirectSwipeDownToInfoPanel(event)) return KeyEventResult.handled;
      _playPauseFocusNode.requestFocus();
      widget.onFocusActivity?.call();
      return KeyEventResult.handled;
    }

    // LEFT/RIGHT for smooth scrubbing with progressive acceleration
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.arrowRight) {
      // Ignore seeking if user cannot control
      if (!_canControl) return KeyEventResult.handled;

      // Apple TV: a touch-surface swipe must not seek or scrub while playing.
      // Swipe-scrubbing is for a paused video; ring clicks still step.
      if (!_timelineScrubMode &&
          widget.player.state.playing &&
          PlatformDetector.isAppleTV() &&
          AppleTvRemoteTouchService.instance.isSwipeDirectional(key)) {
        widget.onFocusActivity?.call();
        return KeyEventResult.handled;
      }

      // Implicit entry on a remote: LEFT/RIGHT on a paused video starts the
      // preview instead of seeking straight away, so the user can pick a spot
      // and confirm it. Playing video keeps the direct per-press seek.
      if (!_timelineScrubMode && widget.useDpadNavigation && !widget.player.state.playing && _canScrubTimeline) {
        _enterTimelineScrubMode();
      }

      _registerSeekKeyPress(key);

      final isForward = key == LogicalKeyboardKey.arrowRight;
      final effectiveMultiplier = seekMultiplierForStreak(_seekStreak);

      // Live TV: relative epoch-based seeking via the parent accumulator, which
      // coalesces a rapid/held burst into one transcode re-open (#1253). The
      // acceleration multiplier still grows the per-press step; the accumulator
      // sums them.
      if (_isLive && widget.onLiveSeekBy != null) {
        final stepSeconds = (widget.seekTimeSmall * effectiveMultiplier).clamp(1, 300).round();
        widget.onLiveSeekBy!(isForward ? stepSeconds : -stepSeconds);
        widget.onFocusActivity?.call();
        return KeyEventResult.handled;
      }

      if (duration.inMilliseconds <= 0) return KeyEventResult.handled;

      final baseStepMs = widget.seekTimeSmall * 1000;
      final stepMs = (baseStepMs * effectiveMultiplier).clamp(500, 120_000).toInt();
      final step = Duration(milliseconds: stepMs);

      final newPosition = isForward ? position + step : position - step;

      // Clamp to valid range
      final clampedPosition = Duration(milliseconds: newPosition.inMilliseconds.clamp(0, duration.inMilliseconds));

      final previewBase = _timelinePreviewPosition ?? position;
      final previewPosition = isForward ? previewBase + step : previewBase - step;
      final clampedPreview = Duration(milliseconds: previewPosition.inMilliseconds.clamp(0, duration.inMilliseconds));

      // Scrub mode only moves the preview; the seek waits for select.
      if (_timelineScrubMode) {
        _setTimelinePreviewPosition(clampedPreview);
        widget.onFocusActivity?.call();
        return KeyEventResult.handled;
      }

      if (_trackControlsState.isTranscoding) {
        _setTimelinePreviewPosition(clampedPreview);
        _scheduleTimelinePreviewSeekFlush();
        widget.onFocusActivity?.call();
        return KeyEventResult.handled;
      }

      widget.onSeek(clampedPosition);
      widget.onFocusActivity?.call();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  /// Measures the bottom block against the whole overlay after this frame.
  /// Both the controls and the content strip sit in that slot; with neither
  /// laid out (no first frame yet) the share is 0.
  void _reportBottomChromeFraction() {
    if (widget.onBottomChromeFractionChanged == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final report = widget.onBottomChromeFractionChanged;
      if (!mounted || report == null) return;
      final total = context.size?.height ?? 0;
      final block = _bottomBlockKey.currentContext?.size?.height ?? 0;
      report(total > 0 ? block / total : 0);
      if (PlatformDetector.isTV()) {
        // The title can share the prompt's band horizontally; the timeline and
        // transport stay below it. The title is in the header when subs are on.
        final title = _bottomTitleKey.currentContext?.size?.height ?? 0;
        widget.onAppleTvPromptClearanceChanged?.call(
          !_contentStripVisible && block > title + 16 ? block - title - 16 : null,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!PlatformDetector.isAppleTV()) return _buildControls(context, titleAboveVideo: false);
    return StreamBuilder<TrackSelection>(
      stream: widget.player.streams.track,
      initialData: widget.player.state.track,
      builder: (context, snapshot) {
        final subtitle = snapshot.data?.subtitle;
        // Keep the title out of the dialogue's band when a subtitle is selected.
        final titleAboveVideo = widget.subtitlesVisible && subtitle != null && subtitle.id != SubtitleTrack.off.id;
        return _buildControls(context, titleAboveVideo: titleAboveVideo);
      },
    );
  }

  Widget _buildControls(BuildContext context, {required bool titleAboveVideo}) {
    Widget header(bool ready) {
      _reportBottomChromeFraction();
      final showTitle = !ready || _contentStripVisible || titleAboveVideo;
      if (PlatformDetector.isTV() && !showTitle) return const SizedBox.shrink();
      return _buildTopBar(showTitle: showTitle);
    }

    return Column(
      children: [
        if (widget.hasFirstFrame case final frame?)
          ValueListenableBuilder<bool>(valueListenable: frame, builder: (_, ready, _) => header(ready))
        else
          header(true),
        FirstFrameGuard(
          hasFirstFrame: widget.hasFirstFrame,
          placeholder: const Expanded(child: SizedBox.shrink()),
          builder: (context) => Expanded(
            child: Column(
              children: [
                const Spacer(),
                // One keyed slot for whichever bottom block is up, so its height
                // can be measured; the notifier catches later growth (a strip
                // whose rows load after it opens).
                NotificationListener<SizeChangedLayoutNotification>(
                  onNotification: (_) {
                    _reportBottomChromeFraction();
                    return true;
                  },
                  child: SizeChangedLayoutNotifier(
                    child: KeyedSubtree(
                      key: _bottomBlockKey,
                      child: Column(
                        mainAxisSize: .min,
                        children: [
                          // When content strip is visible, hide the normal controls (like mobile)
                          if (!_contentStripVisible)
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Positioned.fill(
                                  top: -40 * TvLayoutConstants.scaleOf(context),
                                  child: IgnorePointer(
                                    child: LayoutBuilder(
                                      builder: (context, constraints) {
                                        // The TV's title-safe bottom band (DENS1, T1) adds height
                                        // under the controls only, so the fade still reaches full
                                        // strength at the same distance from its top.
                                        final extra = _bottomInset(context) - 16;
                                        final height = constraints.maxHeight;
                                        final full = height > 0
                                            ? (0.23 * (height - extra) / height).clamp(0.0, 1.0)
                                            : 0.23;
                                        return DecoratedBox(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              colors: const [Colors.transparent, kTvTitleScrimColor],
                                              stops: [0, full],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                _buildBottomControlsContent(context, hasFrame: true, showTitle: !titleAboveVideo),
                                // Down arrow hint when strip content is available
                                if (widget.useDpadNavigation && _canOpenStrip)
                                  const Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 12,
                                    child: Icon(Symbols.keyboard_arrow_down_rounded, color: Colors.white24, size: 24),
                                  ),
                              ],
                            ),
                          // Content strip (TV/dpad only) — replaces normal controls
                          if (_contentStripVisible && widget.useDpadNavigation)
                            Container(
                              padding: EdgeInsets.only(
                                left: tvPageInset(context),
                                right:
                                    tvPageInset(context) +
                                    (PlatformDetector.isTV() && widget.stripPromptFocusNode != null
                                        ? appleTvStripPromptReserve(context, paired: widget.reserveTwoStripPromptLanes)
                                        : 0),
                                bottom: 8,
                                top: 32,
                              ),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: 0.65),
                                    Colors.black.withValues(alpha: 0.7),
                                  ],
                                  stops: const [0.0, 0.42, 1.0],
                                ),
                              ),
                              child: Column(
                                mainAxisSize: .min,
                                children: [
                                  const Icon(Symbols.keyboard_arrow_up_rounded, color: Colors.white38, size: 20),
                                  const SizedBox(height: 4),
                                  ContentStrip(
                                    key: _contentStripKey,
                                    player: widget.player,
                                    chapters: widget.chapters,
                                    chaptersLoaded: widget.chaptersLoaded,
                                    serverId: widget.serverId,
                                    showQueueTab: widget.showQueueTab,
                                    preferQueueTab: _preferQueueTabOnOpen,
                                    onQueueItemSelected: widget.onQueueItemSelected,
                                    onSeekRequested: widget.onSeekRequested,
                                    onSeekCompleted: widget.onSeekCompleted,
                                    useFocusNavigation: true,
                                    clipToViewport: PlatformDetector.isTV() && widget.stripPromptFocusNode != null,
                                    onNavigateUp: _onContentStripNavigateUp,
                                    onNavigateRightAtEnd: PlatformDetector.isTV()
                                        ? () {
                                            final prompt = widget.stripPromptFocusNode;
                                            if (prompt != null && prompt.context != null && prompt.canRequestFocus) {
                                              prompt.requestFocus();
                                            }
                                          }
                                        : null,
                                    onFocusActivity: widget.onFocusActivity,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar({required bool showTitle}) {
    // Use global fullscreen state for padding
    return ListenableBuilder(
      listenable: FullscreenStateManager(),
      builder: (context, _) {
        final isFullscreen = FullscreenStateManager().isFullscreen;
        // In fullscreen on macOS, use less left padding since traffic lights auto-hide
        // In normal mode on macOS, need more padding to avoid traffic lights
        double leftPadding;
        if (Platform.isMacOS) {
          leftPadding = isFullscreen ? DesktopWindowPadding.macOSLeftFullscreen : DesktopWindowPadding.macOSLeft;
        } else {
          leftPadding = DesktopWindowPadding.macOSLeftFullscreen;
        }

        return _buildTopBarContent(leftPadding, showTitle: showTitle);
      },
    );
  }

  Widget _buildTopBarContent(double leftPadding, {required bool showTitle}) {
    // On TV the overlay pays the same title-safe inset as every other TV
    // surface. `main.dart` zeroes tvOS's own overscan insets app-wide, so
    // `SafeArea` gives nothing here and the macOS branch above resolved to 0:
    // the first glyph of the title sat on scan line zero of a 1080p canvas,
    // and a set that overscans cut it off (PLR1). The top edge pays the same
    // band as the catalog header and the Verify probe `PlayerSafeArea`: on an
    // Apple TV that is 47.6 logical, 88 pt, past the 60 pt title-safe line
    // (PLR-TITLE1).
    final isTv = PlatformDetector.isTV();
    final tvInset = isTv ? tvPageInset(context) : null;
    final topBar = Padding(
      padding: .only(
        left: tvInset ?? leftPadding,
        right: tvInset ?? 16,
        top: isTv ? TvCatalogLayout.topSafeInset * TvLayoutConstants.scaleOf(context) : 0,
      ),
      child: _buildTitleBlock(showTitle: showTitle),
    );

    final bar = DesktopAppBarHelper.wrapWithGestureDetector(topBar, opaque: true);
    if (!isTv) return bar;
    // PLR-SCRIM1: after PLR-TITLE1 the title block sits where the shared
    // top fade had dropped to about 35% black, too thin over a bright frame.
    // On TV the scrim follows the block instead, flat down to the bottom of
    // the quality line and then fading out over the height of the top inset.
    return TvTitleScrim(fade: TvCatalogLayout.topSafeInset * TvLayoutConstants.scaleOf(context), child: bar);
  }

  Widget _buildTitleBlock({bool filmFrame = false, bool showTitle = true}) {
    final header = VideoControlsHeader(
      metadata: widget.metadata,
      style: filmFrame ? VideoHeaderStyle.filmFrame : VideoHeaderStyle.multiLine,
      showTitle: showTitle,
      showBack: !filmFrame,
      onBack: widget.onBack,
    );
    return Column(
      crossAxisAlignment: .start,
      mainAxisSize: .min,
      children: [
        Row(
          children: [
            Expanded(
              child: showTitle ? AutomationNode(id: AutomationIds.playerTitle, role: 'region', child: header) : header,
            ),
            if (showTitle && _isLive && (widget.captureBuffer == null || widget.isAtLiveEdge)) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: const BoxDecoration(color: Colors.red, borderRadius: BorderRadius.all(Radius.circular(4))),
                child: Text(
                  t.liveTv.live,
                  style: const TextStyle(color: Colors.white, fontWeight: .bold, fontSize: 12),
                ),
              ),
            ],
          ],
        ),
        // Quality/source line (mockup 18): TV only, source data does not
        // apply to a live channel.
        if (showTitle && PlatformDetector.isTV() && !_isLive) ...[
          const SizedBox(height: 4),
          Row(
            mainAxisSize: .min,
            children: [
              Flexible(
                child: TvQualitySummaryLine(player: widget.player, isTranscoding: _trackControlsState.isTranscoding),
              ),
              // A phone follows this Apple TV (Meenemen, 45-t5).
              const Padding(padding: EdgeInsets.only(left: 10), child: FlyFollowersLabel()),
            ],
          ),
        ],
      ],
    );
  }

  /// Space under the transport row: the HIG's 60 pt title-safe band on a TV,
  /// a desktop window's 16 elsewhere.
  double _bottomInset(BuildContext context) => PlatformDetector.isTV() ? TvHig.titleSafeBottom * TvHig.of(context) : 16;

  Widget _buildBottomControlsContent(BuildContext _, {required bool hasFrame, required bool showTitle}) {
    final canInteract = _canControl && hasFrame;
    return Padding(
      // 24 is a desktop-window margin; a television pays its title-safe inset
      // instead, so "3:09" and "Eindigt om" stay clear of the overscan band.
      // The bottom on a TV is the HIG's 60 pt title-safe band (DENS1, T1):
      // with 16 the transport row ended about 30 pt above the panel edge.
      padding: PlatformDetector.isTV()
          ? EdgeInsets.fromLTRB(tvPageInset(context), 16, tvPageInset(context), _bottomInset(context))
          : const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        children: [
          if (showTitle)
            Padding(
              key: _bottomTitleKey,
              padding: EdgeInsets.only(
                bottom: 10,
                right: PlatformDetector.isTV() && widget.stripPromptFocusNode != null
                    ? appleTvStripPromptReserve(context, paired: widget.reserveTwoStripPromptLanes)
                    : 0,
              ),
              child: _buildTitleBlock(filmFrame: true),
            ),
          // Row 1: Timeline (LiveTimelineBar for time-shifted live, VideoTimelineBar for VOD)
          if (_isLive && widget.captureBuffer != null) ...[
            LiveTimelineBar(
              player: widget.player,
              captureBuffer: widget.captureBuffer!,
              streamStartEpoch: widget.streamStartEpoch,
              isAtLiveEdge: widget.isAtLiveEdge,
              onSeekEnd: widget.onLiveSeek,
              horizontalLayout: true,
              focusNode: _timelineFocusNode,
              onKeyEvent: _handleTimelineKeyEvent,
              onFocusChange: _onFocusChange,
              enabled: canInteract,
            ),
          ] else if (!_isLive) ...[
            AutomationNode(
              id: AutomationIds.playerTimeline,
              role: 'region',
              child: VideoTimelineBar(
                player: widget.player,
                chapters: widget.chapters,
                chaptersLoaded: widget.chaptersLoaded,
                showChapterMarkersOnTimeline: widget.showChapterMarkersOnTimeline,
                onSeek: widget.onSeek,
                onSeekEnd: widget.onSeekEnd,
                onScrubStart: widget.onScrubStart,
                onScrubEnd: widget.onScrubEnd,
                horizontalLayout: true,
                focusNode: _timelineFocusNode,
                onKeyEvent: _handleTimelineKeyEvent,
                onFocusChange: _onFocusChange,
                enabled: canInteract,
                thumbnailDataBuilder: widget.thumbnailDataBuilder,
                showKeyRepeatThumbnail: _showKeyRepeatThumbnail,
                previewPosition: _timelinePreviewPosition,
              ),
            ),
          ],
          // Row 2: Playback controls and options
          Focus(
            onFocusChange: _onButtonRowFocusChange,
            skipTraversal: true,
            child: Row(
              children: [
                if (!_isLive) ...[
                  // Previous item
                  Opacity(
                    opacity: _canControl ? 1.0 : 0.5,
                    child: _buildFocusableButton(
                      focusNode: _prevItemFocusNode,
                      index: 0,
                      icon: Symbols.skip_previous_rounded,
                      color: widget.onPrevious != null && _canControl ? Colors.white : Colors.white54,
                      onPressed: _canControl ? widget.onPrevious : null,
                      semanticLabel: t.videoControls.previousButton,
                    ),
                  ),
                  // Previous chapter
                  StreamBuilder<Duration>(
                    stream: widget.player.streams.position,
                    initialData: widget.player.state.position,
                    builder: (context, posSnapshot) {
                      final prevLabel = _getPreviousChapterLabel(posSnapshot.data ?? Duration.zero);
                      return Opacity(
                        opacity: _canControl ? 1.0 : 0.5,
                        child: _buildFocusableButton(
                          focusNode: _prevChapterFocusNode,
                          index: 1,
                          icon: Symbols.fast_rewind_rounded,
                          color: widget.chapters.isNotEmpty && _canControl ? Colors.white : Colors.white54,
                          onPressed: _canControl && widget.chapters.isNotEmpty ? widget.onSeekToPreviousChapter : null,
                          semanticLabel: t.videoControls.previousChapterButton,
                          tooltip: prevLabel,
                        ),
                      );
                    },
                  ),
                ],
                if (!_isLive || widget.captureBuffer != null) ...[
                  // Skip backward
                  Opacity(
                    opacity: _canControl ? 1.0 : 0.5,
                    child: _buildFocusableButton(
                      focusNode: _skipBackFocusNode,
                      index: 2,
                      icon: widget.getReplayIcon(widget.seekTimeSmall),
                      onPressed: _canControl ? widget.onSeekBackward : null,
                      semanticLabel: t.videoControls.seekBackwardButton(seconds: widget.seekTimeSmall),
                    ),
                  ),
                ],
                // Play/Pause
                Opacity(
                  opacity: _canControl ? 1.0 : 0.5,
                  child: PlayPauseStreamBuilder(
                    player: widget.player,
                    builder: (context, isPlaying) {
                      return AutomationNode(
                        id: AutomationIds.playerPlayPause,
                        role: 'button',
                        focusNode: _playPauseFocusNode,
                        state: () => {'playing': isPlaying},
                        child: _buildFocusableButton(
                          focusNode: _playPauseFocusNode,
                          index: 3,
                          icon: isPlaying ? Symbols.pause_rounded : Symbols.play_arrow_rounded,
                          iconSize: 32,
                          onPressed: _canControl
                              ? () {
                                  if (isPlaying) {
                                    widget.player.pause();
                                  } else {
                                    widget.player.play();
                                  }
                                }
                              : null,
                          semanticLabel: isPlaying ? t.videoControls.pauseButton : t.videoControls.playButton,
                        ),
                      );
                    },
                  ),
                ),
                if (!_isLive || widget.captureBuffer != null) ...[
                  // Skip forward
                  Opacity(
                    opacity: _canControl ? 1.0 : 0.5,
                    child: _buildFocusableButton(
                      focusNode: _skipForwardFocusNode,
                      index: 4,
                      icon: widget.getForwardIcon(widget.seekTimeSmall),
                      onPressed: _canControl ? widget.onSeekForward : null,
                      semanticLabel: t.videoControls.seekForwardButton(seconds: widget.seekTimeSmall),
                    ),
                  ),
                ],
                // Go to Live button (only when time-shifted behind live edge)
                if (_isLive && widget.captureBuffer != null && !widget.isAtLiveEdge && widget.onJumpToLive != null) ...[
                  _buildFocusableButton(
                    focusNode: _goToLiveFocusNode,
                    index: 7,
                    icon: Symbols.stream_rounded,
                    onPressed: _canControl ? widget.onJumpToLive : null,
                    semanticLabel: t.liveTv.goToLive,
                    tooltip: t.liveTv.goToLive,
                  ),
                ],
                if (!_isLive) ...[
                  // Next chapter
                  StreamBuilder<Duration>(
                    stream: widget.player.streams.position,
                    initialData: widget.player.state.position,
                    builder: (context, posSnapshot) {
                      final nextLabel = _getNextChapterLabel(posSnapshot.data ?? Duration.zero);
                      return Opacity(
                        opacity: _canControl ? 1.0 : 0.5,
                        child: _buildFocusableButton(
                          focusNode: _nextChapterFocusNode,
                          index: 5,
                          icon: Symbols.fast_forward_rounded,
                          color: widget.chapters.isNotEmpty && _canControl ? Colors.white : Colors.white54,
                          onPressed: _canControl && widget.chapters.isNotEmpty ? widget.onSeekToNextChapter : null,
                          semanticLabel: t.videoControls.nextChapterButton,
                          tooltip: nextLabel,
                        ),
                      );
                    },
                  ),
                  // Next item
                  Opacity(
                    opacity: _canControl ? 1.0 : 0.5,
                    child: AutomationNode(
                      id: AutomationIds.playerNextItem,
                      role: 'button',
                      focusNode: _nextItemFocusNode,
                      state: () => {'enabled': widget.onNext != null},
                      child: _buildFocusableButton(
                        focusNode: _nextItemFocusNode,
                        index: 6,
                        icon: Symbols.skip_next_rounded,
                        color: widget.onNext != null && _canControl ? Colors.white : Colors.white54,
                        onPressed: _canControl ? widget.onNext : null,
                        semanticLabel: t.videoControls.nextButton,
                      ),
                    ),
                  ),
                ],
                // Finish time (hidden for live TV, faded when too narrow)
                if (_isLive)
                  const Spacer()
                else
                  Expanded(
                    child: StreamBuilder<Duration>(
                      stream: widget.player.streams.position,
                      initialData: widget.player.state.position,
                      builder: (context, posSnap) {
                        return StreamBuilder<Duration>(
                          stream: widget.player.streams.duration,
                          initialData: widget.player.state.duration,
                          builder: (context, durSnap) {
                            return StreamBuilder<double>(
                              stream: widget.player.streams.rate,
                              initialData: widget.player.state.rate,
                              builder: (context, rateSnap) {
                                final position = posSnap.data ?? Duration.zero;
                                final duration = durSnap.data ?? Duration.zero;
                                final remaining = duration - position;
                                final rate = rateSnap.data ?? 1.0;
                                if (remaining.inSeconds <= 0) return const SizedBox.shrink();

                                final text = t.videoControls.endsAt(
                                  time: formatFinishTime(
                                    remaining,
                                    rate: rate,
                                    is24Hour: MediaQuery.alwaysUse24HourFormatOf(context),
                                  ),
                                );
                                const style = TextStyle(color: Colors.white70, fontSize: 13);

                                return Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: Text(text, style: style, maxLines: 1, softWrap: false, overflow: .fade),
                                );
                              },
                            );
                          },
                        );
                      },
                    ),
                  ),
                // Volume control (hidden on TV — hardware handles volume)
                if (!PlatformDetector.isTV()) ...[
                  VolumeControl(
                    player: widget.player,
                    focusNode: _volumeFocusNode,
                    onKeyEvent: _handleVolumeKeyEvent,
                    onFocusChange: _onFocusChange,
                    onFocusActivity: widget.onFocusActivity,
                  ),
                  const SizedBox(width: 16),
                ],
                // Audio track, subtitle, and chapter controls
                TrackChapterControls(
                  player: widget.player,
                  chapters: widget.chapters,
                  chaptersLoaded: widget.chaptersLoaded,
                  trackControlsState: _trackControlsState,
                  onSeekRequested: widget.onSeekRequested,
                  onSeekCompleted: widget.onSeekCompleted,
                  focusNodes: _trackControlFocusNodes,
                  onFocusChange: _onFocusChange,
                  onNavigateLeft: navigateFromTrackToVolume,
                  onNavigateUp: _navigateUpFromRow,
                  onNavigateDown: () {
                    if (widget.useDpadNavigation && _canOpenStrip) {
                      _showContentStrip();
                    }
                  },
                  hideChaptersAndQueue: widget.useDpadNavigation && _hasStripContent,
                  onOpenTvPanel: PlatformDetector.isTV() ? widget.onTvInfoPanelTabRequested : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Returns the label of the next chapter the user would seek to, or null.
  String? _getNextChapterLabel(Duration position) {
    if (widget.chapters.isEmpty) return null;
    final currentPositionMs = position.inMilliseconds;
    for (final chapter in widget.chapters) {
      final chapterStart = chapter.startTimeOffset ?? 0;
      if (chapterStart > currentPositionMs) {
        return chapter.label;
      }
    }
    return null;
  }

  /// Returns the label of the previous chapter the user would seek to, or null.
  String? _getPreviousChapterLabel(Duration position) {
    if (widget.chapters.isEmpty) return null;
    final currentPositionMs = position.inMilliseconds;
    for (int i = widget.chapters.length - 1; i >= 0; i--) {
      final chapterStart = widget.chapters[i].startTimeOffset ?? 0;
      if (currentPositionMs > chapterStart + 3000) {
        return widget.chapters[i].label;
      }
    }
    return null;
  }

  Widget _buildFocusableButton({
    required FocusNode focusNode,
    required int index,
    required IconData icon,
    required VoidCallback? onPressed,
    required String semanticLabel,
    Color color = Colors.white,
    double iconSize = 24,
    String? tooltip,
  }) {
    final primary = focusNode == _playPauseFocusNode && onPressed != null;
    // One focus language for the whole row (DENS1, T4): the focused button
    // becomes the solid Filmbeeld tile with a dark glyph, the rest stay bare.
    // Play keeps a quieter tile of its own while focus is elsewhere, and the
    // solid one whenever no remote or keyboard is driving. No ring, so every
    // button keeps the same outer size and the row the same pitch; the ring
    // used to add its own width around play only (98 against 89 pt on tvOS).
    return FocusableWrapper(
      focusNode: focusNode,
      canRequestFocus: onPressed != null,
      onSelect: onPressed,
      onKeyEvent: (node, event) => _handleButtonKeyEvent(node, event, index),
      onFocusChange: _onFocusChange,
      autoScroll: false,
      mode: FocusIndicatorMode.delegated,
      disableScale: true,
      semanticLabel: semanticLabel,
      child: Builder(
        builder: (context) {
          final focused = CardFocusScope.maybeOf(context) ?? false;
          final solid = focused || (primary && !InputModeTracker.isKeyboardMode(context));
          final Color? tile = solid ? kFilmPrimary : (primary ? Colors.white.withValues(alpha: 0.2) : null);
          return Semantics(
            label: semanticLabel,
            button: true,
            excludeSemantics: true,
            child: IconButton(
              style: IconButton.styleFrom(
                backgroundColor: tile,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_kPrimaryButtonRadius)),
              ),
              icon: AppIcon(icon, fill: 1, color: solid ? kFilmInk : color, size: iconSize),
              iconSize: iconSize,
              tooltip: tooltip,
              onPressed: onPressed,
            ),
          );
        },
      ),
    );
  }
}
