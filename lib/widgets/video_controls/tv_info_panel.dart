import 'dart:async';

import '../../../utils/playback_memory_diagnostics.dart';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../automation/automation_ids.dart';
import '../../automation/automation_node.dart';
import '../../focus/card_focus_scope.dart';
import '../../focus/dpad_navigator.dart';
import '../../focus/focusable_wrapper.dart';
import '../../focus/key_event_utils.dart';
import '../../i18n/strings.g.dart';
import '../../media/media_item.dart';
import '../../media/media_source_info.dart';
import '../../mpv/mpv.dart';
import '../../services/companion_remote/playback_handoff.dart';
import '../../services/companion_remote/playback_handoff_sender.dart';
import '../../services/companion_remote/companion_remote_receiver.dart';
import '../../watch_together/providers/watch_together_provider.dart';
import '../../services/settings_service.dart';
import '../../utils/app_logger.dart';
import '../../utils/formatters.dart';
import '../app_icon.dart';
import '../overlay_sheet.dart';
import '../tv/tv_page_surface.dart';
import 'models/track_controls_state.dart';
import 'sheets/subtitle_search_sheet.dart';
import 'sheets/version_quality_sheet.dart';
import '../tv/tv_unified_layout.dart';
import 'tv_info_panel/tv_audio_subtitle_tabs.dart';
import 'tv_info_panel/tv_chapter_sub_view.dart';
import 'tv_info_panel/tv_information_tab.dart';
import 'tv_info_panel/tv_panel_card.dart';
import 'tv_info_panel/tv_panel_types.dart';
import 'tv_info_panel/tv_panel_value_row_scope.dart';
import 'tv_info_panel/tv_panel_widgets.dart';
import 'tv_info_panel/tv_pleya_fly_sub_view.dart';
import 'tv_info_panel/tv_shader_sub_view.dart';
import 'tv_info_panel/tv_sleep_timer_sub_view.dart';
import 'tv_info_panel/tv_sync_sub_view.dart';
import 'tv_info_panel/tv_video_tab.dart';

export 'tv_info_panel/tv_panel_card.dart' show kTvPanelBlurSigma;
export 'tv_info_panel/tv_panel_types.dart';

/// The TV player panel: one floating card on the page inset with four pill
/// tabs (Info / Video / Sound / Subtitles), each with two columns of grouped
/// rows, and sub-views for sync, chapters, sleep timer, version and quality,
/// and shaders. The video keeps playing behind it. Owns its own [FocusScope]
/// so D-pad traversal stays inside; Menu closes a sub-view first, then the
/// panel, and UP on a pill closes it too.
class TvInfoPanel extends StatefulWidget {
  final Player player;
  final MediaItem metadata;
  final TrackControlsState trackControlsState;
  final ValueListenable<double>? videoZoomScaleListenable;
  final List<MediaChapter> chapters;
  final Future<void> Function(Duration)? onSeekToChapter;

  /// Reports a completed seek, the way the chapter sheet does. It is the only
  /// path to `WatchTogetherProvider.onLocalSeek`, so a chapter jump made from
  /// the panel would otherwise leave the peers behind.
  final void Function(Duration position)? onSeekCompleted;

  /// Whether ambient lighting is currently enabled.
  final bool isAmbientEnabled;

  /// Whether ambient lighting is supported at all (MPV + platform gate).
  final bool ambientSupported;

  /// Sets ambient intensity: 'off' | 'subtle' | 'balanced' | 'bright'.
  final ValueChanged<String> onSetAmbientIntensity;

  final VoidCallback onClose;

  /// Where to open. The swipe opens on information; the buttons on their tab.
  final TvInfoPanelRequest initial;

  const TvInfoPanel({
    super.key,
    required this.player,
    required this.metadata,
    required this.trackControlsState,
    this.videoZoomScaleListenable,
    required this.chapters,
    required this.onSeekToChapter,
    this.onSeekCompleted,
    required this.isAmbientEnabled,
    required this.ambientSupported,
    required this.onSetAmbientIntensity,
    required this.onClose,
    this.initial = TvInfoPanelRequest.information,
  });

  @override
  State<TvInfoPanel> createState() => _TvInfoPanelState();
}

class _TvInfoPanelState extends State<TvInfoPanel> with SingleTickerProviderStateMixin {
  late TvInfoPanelTab _activeTab = widget.initial.tab;
  late TvInfoPanelSubView _subView = widget.initial.subView;
  bool _closing = false;

  late final AnimationController _anim;
  final _scopeNode = FocusScopeNode(debugLabel: 'TvInfoPanelScope');

  /// Which value row Select has entered, if any (DEC-107). The footer and the
  /// panel's Menu handler both read it.
  final _valueRows = TvPanelValueRowController();
  late final List<FocusNode> _pillNodes;

  // First focusable row of the current tab; the pill's DOWN focuses it and its
  // UP returns to the active pill.
  final _contentTopNode = FocusNode(debugLabel: 'TvInfoPanelContentTop');

  // First focusable row of an open sub-view.
  final _subViewTopNode = FocusNode(debugLabel: 'TvInfoPanelSubViewTop');

  // Pleya Fly (A-23d): made when its view first opens and kept while the panel
  // is up, so Menu can close the view while a fly goes on. [_flyFrom] is the
  // position the view promised when it opened.
  PlaybackHandoffSender? _flySender;
  Duration? _flyFrom;

  @override
  void initState() {
    super.initState();
    _pillNodes = List.generate(TvInfoPanelTab.values.length, (i) => FocusNode(debugLabel: 'TvInfoPill$i'));
    _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 260))..forward();
    // Checkpoints around open and close: on Apple TV build 360 a run ended
    // within a second of closing this panel over 4K Dolby Vision, with no Dart
    // error and no crash report. The last checkpoint in the log tells whether
    // the process got through the close animation and the teardown.
    logCheckpoint('TvInfoPanel: opened tab=${_activeTab.name}');
    unawaited(logPlaybackMemoryCheckpoint(widget.player, 'panel opened'));
    _afterNextFrame(() {
      if (_subView != TvInfoPanelSubView.none) {
        _focusSubView();
      } else if (widget.initial.tab == TvInfoPanelTab.information) {
        _pillNodes[_activeTab.index].requestFocus();
      } else {
        // Opened from a button: the pill is already chosen, land on the rows.
        _focusContent(fallbackToPill: true);
      }
    });
  }

  @override
  void dispose() {
    logCheckpoint('TvInfoPanel: disposed');
    _anim.dispose();
    _valueRows.dispose();
    _scopeNode.dispose();
    for (final n in _pillNodes) {
      n.dispose();
    }
    _contentTopNode.dispose();
    _subViewTopNode.dispose();
    // A fly under way runs on; its sender goes when the fly ends.
    _flySender?.release();
    super.dispose();
  }

  void _close() {
    if (_closing) return;
    _closing = true;
    logCheckpoint('TvInfoPanel: close requested');
    unawaited(logPlaybackMemoryCheckpoint(widget.player, 'panel close requested'));
    _anim.reverse().then((_) {
      logCheckpoint('TvInfoPanel: close animation done');
      if (mounted) widget.onClose();
    });
  }

  void _selectTab(TvInfoPanelTab tab, {bool focusPill = true}) {
    if (_activeTab != tab || _subView != TvInfoPanelSubView.none) {
      setState(() {
        _activeTab = tab;
        _subView = TvInfoPanelSubView.none;
      });
    }
    if (focusPill) {
      _afterNextFrame(() => _pillNodes[tab.index].requestFocus());
    }
  }

  /// Runs [action] once the rows it wants to focus have been laid out.
  ///
  /// The frame is asked for explicitly. A post-frame callback does not request
  /// one, and the panel moves the focus on paths where nothing was marked
  /// dirty: Select on the pill that is already active rebuilds nothing, so the
  /// callback would wait for whatever draws next. Behind a playing picture that
  /// is the next video frame and nobody notices; on a paused one there is no
  /// next frame and the ring simply never leaves the pill.
  void _afterNextFrame(VoidCallback action) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) action();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _focusContent({bool fallbackToPill = false}) {
    _afterNextFrame(() {
      if (_contentTopNode.context != null) {
        _contentTopNode.requestFocus();
      } else if (fallbackToPill) {
        _pillNodes[_activeTab.index].requestFocus();
      }
    });
  }

  void _focusSubView() {
    _afterNextFrame(() {
      if (_subViewTopNode.context != null) {
        _subViewTopNode.requestFocus();
        return;
      }
      // Version and quality is built from the shared picker, whose tiles this
      // panel cannot hand a node to. Focusing the scope alone leaves the ring
      // nowhere — the AUD2 failure again — so walk it onto the first focusable
      // the sub-view actually mounted.
      _scopeNode.requestFocus();
      _scopeNode.nextFocus();
    });
  }

  void _openSubView(TvInfoPanelSubView view) {
    if (view == TvInfoPanelSubView.none) return;
    setState(() => _subView = view);
    _focusSubView();
  }

  void _closeSubView() {
    if (_subView == TvInfoPanelSubView.none) return;
    setState(() {
      _subView = TvInfoPanelSubView.none;
      _flyFrom = null;
    });
    _focusContent(fallbackToPill: true);
  }

  void _openSubtitleSearch() {
    final state = widget.trackControlsState;
    final serverId = state.serverId;
    if (serverId == null) return;
    // The search sheet lives in the overlay-sheet system; close the panel so the
    // two overlays don't stack. Resolve the controller BEFORE closing — once the
    // panel is removed our own context is defunct and maybeOf() would return
    // null (so the sheet would never open).
    final controller = OverlaySheetController.maybeOf(context);
    widget.onClose();
    controller?.show(
      builder: (_) => SubtitleSearchSheet(
        ratingKey: state.ratingKey,
        serverId: serverId,
        mediaTitle: state.mediaTitle,
        onSubtitleDownloaded: state.onSubtitleDownloaded,
      ),
    );
  }

  KeyEventResult _handleScopeKey(FocusNode node, KeyEvent event) {
    if (event.logicalKey.isBackKey) {
      return handleBackKeyAction(event, () {
        // Menu peels one layer at a time: the entered value row first
        // (DEC-107), then an open sub-view, then the panel itself.
        if (_valueRows.hasEnteredRow) {
          _valueRows.leave();
        } else if (_subView != TvInfoPanelSubView.none) {
          _closeSubView();
        } else {
          _close();
        }
      });
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _handlePillKey(TvInfoPanelTab tab, KeyEvent event) {
    if (!event.isActionable) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft) {
      final idx = tab.index;
      if (idx > 0) _selectTab(TvInfoPanelTab.values[idx - 1]);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      final idx = tab.index;
      if (idx < TvInfoPanelTab.values.length - 1) _selectTab(TvInfoPanelTab.values[idx + 1]);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      _focusContent();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _close();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Object? _automationState() => {'tab': _activeTab.name, 'subView': _subView.name};

  @override
  Widget build(BuildContext context) {
    final slide = CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    // Select on the panel's actively building context, not its retained
    // State.context from inside the deferred LayoutBuilder below.
    final flyFollowBusy =
        _subView == TvInfoPanelSubView.pleyaFly &&
        context.select<WatchTogetherProvider?, bool>(
          (wt) => wt != null && wt.isInSession && !(wt.isFlySession && wt.isHost),
        );

    return Align(
      alignment: Alignment.topCenter,
      child: FocusScope(
        node: _scopeNode,
        onKeyEvent: _handleScopeKey,
        child: AnimatedBuilder(
          animation: slide,
          builder: (context, child) {
            return Transform.translate(
              offset: Offset(0, -40 * (1 - slide.value)),
              child: Opacity(opacity: slide.value.clamp(0.0, 1.0), child: child),
            );
          },
          child: SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                // tvOS overscan insets are zeroed app-wide (see main.dart), so
                // the outer edge of the surface can be cut on sets that still
                // overscan. The card sits on the same title-safe inset every TV
                // page pays (`tvPageInset`, PLR1).
                final m = TvPanelMetrics.of(context);
                final hInset = tvPageInset(context);
                final top = (constraints.maxHeight * 0.037).clamp(24.0, 48.0);
                // The cap is the title-safe band the card may occupy, not a
                // fraction of the screen. `min(height * 0.56, 620)` was
                // unrelated to what a tab needs: at 1080 it left the Video tab
                // fifty pixels of slack, and every row past that vanished under
                // the card edge with no affordance saying so (PLR4). The card
                // still sizes itself to its content — the Column is
                // `mainAxisSize.min` — so a short tab is unchanged; only a tall
                // one is allowed to grow instead of hiding rows. The columns
                // keep their own scroll views as the last resort for a screen
                // that really is too short.
                final maxHeight = math.max(0.0, constraints.maxHeight - top * 2);
                return Padding(
                  padding: EdgeInsets.fromLTRB(hInset, top, hInset, 0),
                  child: AutomationNode(
                    id: AutomationIds.playerPanel,
                    role: 'region',
                    state: _automationState,
                    child: TvPanelCard(
                      radius: m.gap(22),
                      maxHeight: maxHeight,
                      padding: EdgeInsets.fromLTRB(m.gap(28), m.gap(20), m.gap(28), 0),
                      child: TvPanelValueRowScope(
                        notifier: _valueRows,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _subView == TvInfoPanelSubView.none ? _buildPillBar() : _buildSubViewHeader(),
                            SizedBox(height: m.gap(18)),
                            Flexible(
                              child: _subView == TvInfoPanelSubView.none
                                  ? _buildTabContent()
                                  : _buildSubView(flyFollowBusy: flyFollowBusy),
                            ),
                            ListenableBuilder(listenable: _valueRows, builder: (context, _) => _buildFooter()),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  String _nowLine(Duration position) {
    final parts = <String>[widget.metadata.displayTitle, formatDurationTimestamp(position)];
    final source = widget.metadata.serverName;
    if (source != null && source.isNotEmpty) parts.add(source);
    return parts.join(' · ');
  }

  Widget _buildNowLine() {
    return StreamBuilder<Duration>(
      stream: widget.player.streams.position,
      initialData: widget.player.state.position,
      builder: (context, snapshot) => Text(
        _nowLine(snapshot.data ?? Duration.zero),
        style: TextStyle(color: TvPanelTheme.textFaint, fontSize: TvPanelMetrics.of(context).subtitleFontSize),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.end,
      ),
    );
  }

  Widget _buildPillBar() {
    final m = TvPanelMetrics.of(context);
    return Row(
      children: [
        _pill(TvInfoPanelTab.information, Symbols.info_rounded, t.videoControls.tvPanel.information),
        SizedBox(width: m.gap(8)),
        _pill(TvInfoPanelTab.video, Symbols.tv_rounded, t.videoControls.tvPanel.video),
        SizedBox(width: m.gap(8)),
        _pill(TvInfoPanelTab.audio, Symbols.volume_up_rounded, t.videoControls.tvPanel.audio),
        SizedBox(width: m.gap(8)),
        _pill(TvInfoPanelTab.subtitles, Symbols.subtitles_rounded, t.videoControls.subtitlesLabel),
        SizedBox(width: m.gap(24)),
        Expanded(child: _buildNowLine()),
      ],
    );
  }

  Widget _pill(TvInfoPanelTab tab, IconData icon, String label) {
    final isActive = _activeTab == tab;
    return FocusableWrapper(
      focusNode: _pillNodes[tab.index],
      onSelect: () {
        _selectTab(tab, focusPill: false);
        _focusContent();
      },
      onKeyEvent: (node, event) => _handlePillKey(tab, event),
      mode: FocusIndicatorMode.delegated,
      disableScale: true,
      automationId: AutomationIds.playerPanelTab,
      automationInstance: tab.name,
      automationRole: 'tab',
      automationState: () => {'active': isActive},
      child: Builder(
        builder: (context) {
          final hasFocus = CardFocusScope.maybeOf(context) ?? false;
          final ink = isActive ? TvPanelTheme.focusInk : Colors.white;
          final m = TvPanelMetrics.of(context);
          return AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: EdgeInsets.symmetric(horizontal: m.gap(16), vertical: m.gap(8)),
            decoration: BoxDecoration(
              color: isActive ? TvPanelTheme.activePill : TvPanelTheme.inactivePillFor(glass: tvPanelGlassOn(context)),
              borderRadius: BorderRadius.circular(m.gap(22)),
              boxShadow: hasFocus
                  // Shadows paint in list order: the wide white ring first,
                  // then the dark 2 px gap over it, so both stay visible.
                  ? const [
                      BoxShadow(color: Colors.white, spreadRadius: 4),
                      BoxShadow(color: TvPanelTheme.focusInk, spreadRadius: 2),
                    ]
                  : const [],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(icon, fill: 1, color: ink, size: m.gap(18)),
                SizedBox(width: m.gap(8)),
                Text(
                  label,
                  style: TextStyle(color: ink, fontSize: m.gap(15), fontWeight: FontWeight.w600),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSubViewHeader() {
    final (title, crumb) = switch (_subView) {
      TvInfoPanelSubView.audioSync => (
        t.videoSettings.audioSync,
        '${t.videoControls.tvPanel.audio} ▸ ${t.videoControls.tvPanel.output}',
      ),
      TvInfoPanelSubView.subtitleSync => (
        t.videoSettings.subtitleSync,
        '${t.videoControls.subtitlesLabel} ▸ ${t.videoControls.tvPanel.styleAndTiming}',
      ),
      TvInfoPanelSubView.chapters => (
        t.videoControls.chapters,
        '${t.videoControls.tvPanel.video} ▸ ${t.videoControls.tvPanel.playback}',
      ),
      TvInfoPanelSubView.sleepTimer => (
        t.videoSettings.sleepTimer,
        '${t.videoControls.tvPanel.video} ▸ ${t.videoControls.tvPanel.playback}',
      ),
      TvInfoPanelSubView.versionQuality => (
        versionQualityPickerTitle(
          showVersions: widget.trackControlsState.availableVersions.length > 1,
          showQuality: widget.trackControlsState.serverSupportsTranscoding,
        ),
        '${t.videoControls.tvPanel.video} ▸ ${t.videoControls.tvPanel.playback}',
      ),
      TvInfoPanelSubView.shaders => (
        t.shaders.title,
        '${t.videoControls.tvPanel.video} ▸ ${t.videoControls.tvPanel.display}',
      ),
      TvInfoPanelSubView.pleyaFly => (
        t.playbackHandoff.title,
        '${t.videoControls.tvPanel.video} ▸ ${t.videoControls.tvPanel.playback}',
      ),
      TvInfoPanelSubView.none => ('', ''),
    };
    final m = TvPanelMetrics.of(context);
    return Row(
      children: [
        TvPanelBackButton(onPressed: _closeSubView),
        SizedBox(width: m.gap(16)),
        Text(
          title,
          style: TextStyle(
            color: Colors.white,
            fontSize: TvSourcePickerLayout.titleFontSize * m.scale,
            fontWeight: FontWeight.w700,
          ),
        ),
        SizedBox(width: m.gap(12)),
        Text(
          crumb,
          style: TextStyle(color: TvPanelTheme.textFaint, fontSize: m.subtitleFontSize),
        ),
        SizedBox(width: m.gap(24)),
        Expanded(child: _buildNowLine()),
      ],
    );
  }

  Widget _buildFooter() {
    // Three states, in the order Menu peels them (DEC-107): an entered value
    // row, an open sub-view, the panel at rest.
    final hint = _valueRows.hasEnteredRow
        ? t.videoControls.tvPanel.hintValueRow
        : (_subView == TvInfoPanelSubView.none ? t.videoControls.tvPanel.hint : t.videoControls.tvPanel.hintBack);
    final m = TvPanelMetrics.of(context);
    return Container(
      margin: EdgeInsets.only(top: m.gap(8)),
      padding: EdgeInsets.symmetric(vertical: m.gap(12)),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: TvPanelTheme.hairline)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              hint,
              // The footer hint is read, not decoration: 50% white, not 30%.
              style: TextStyle(color: TvPanelTheme.textFaint, fontSize: m.subtitleFontSize),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          _ChapterPositionLine(player: widget.player, chapters: widget.chapters),
        ],
      ),
    );
  }

  Widget _buildTabContent() {
    final state = widget.trackControlsState;
    switch (_activeTab) {
      case TvInfoPanelTab.information:
        return TvInformationTab(player: widget.player, metadata: widget.metadata);
      case TvInfoPanelTab.video:
        return TvVideoTab(
          player: widget.player,
          boxFitMode: state.boxFitMode,
          onCycleBoxFit: state.onCycleBoxFitMode,
          onSetBoxFitMode: state.onSetBoxFitMode,
          videoZoomScale: state.videoZoomScale,
          videoZoomScaleListenable: widget.videoZoomScaleListenable,
          onVideoZoomChanged: state.onVideoZoomChanged,
          chapters: widget.chapters,
          canControl: state.canControl,
          isLive: state.isLive,
          ambientSupported: widget.ambientSupported,
          ambientEnabled: widget.isAmbientEnabled,
          ambientIntensity: SettingsService.instance.read(SettingsService.ambientLightingIntensity),
          onSetAmbientIntensity: widget.onSetAmbientIntensity,
          shaderService: state.shaderService,
          hasVersionQuality:
              (state.availableVersions.length > 1 || state.serverSupportsTranscoding) &&
              (state.onSwitchVersion != null || state.onSwitchQualityPreset != null),
          availableVersions: state.availableVersions,
          selectedMediaIndex: state.selectedMediaIndex,
          selectedQualityPreset: state.selectedQualityPreset,
          serverSupportsTranscoding: state.serverSupportsTranscoding,
          canHandoff: state.canHandoff && state.serverId != null,
          firstFocusNode: _contentTopNode,
          onNavigateUp: () => _pillNodes[_activeTab.index].requestFocus(),
          onOpenSubView: _openSubView,
        );
      case TvInfoPanelTab.audio:
        return TvAudioTab(
          player: widget.player,
          state: state,
          firstFocusNode: _contentTopNode,
          onNavigateUp: () => _pillNodes[_activeTab.index].requestFocus(),
          onOpenAudioSync: () => _openSubView(TvInfoPanelSubView.audioSync),
        );
      case TvInfoPanelTab.subtitles:
        return TvSubtitlesTab(
          player: widget.player,
          state: state,
          firstFocusNode: _contentTopNode,
          onNavigateUp: () => _pillNodes[_activeTab.index].requestFocus(),
          onOpenSubtitleSync: () => _openSubView(TvInfoPanelSubView.subtitleSync),
          onOpenSubtitleSearch: state.canSearchSubtitles ? _openSubtitleSearch : null,
        );
    }
  }

  Widget _buildSubView({required bool flyFollowBusy}) {
    final state = widget.trackControlsState;
    switch (_subView) {
      case TvInfoPanelSubView.audioSync:
      case TvInfoPanelSubView.subtitleSync:
        final isSub = _subView == TvInfoPanelSubView.subtitleSync;
        return TvSyncSubView(
          player: widget.player,
          propertyName: isSub ? 'sub-delay' : 'audio-delay',
          initialOffset: isSub ? state.subtitleSyncOffset : state.audioSyncOffset,
          labelText: isSub ? t.videoSettings.subtitleSync : t.videoSettings.audioSync,
          firstFocusNode: _subViewTopNode,
          onOffsetChanged: (offset) async {
            final settings = SettingsService.instance;
            if (isSub) {
              await settings.write(SettingsService.subtitleSyncOffset, offset);
            } else {
              await settings.write(SettingsService.audioSyncOffset, offset);
            }
            state.onSyncOffsetChanged?.call(isSub ? 'sub-delay' : 'audio-delay', offset);
          },
        );
      case TvInfoPanelSubView.chapters:
        return TvChapterSubView(
          player: widget.player,
          chapters: widget.chapters,
          serverId: state.serverId,
          firstFocusNode: _subViewTopNode,
          onSeekToChapter: widget.onSeekToChapter,
          onSeekCompleted: widget.onSeekCompleted,
          onDone: _closeSubView,
        );
      case TvInfoPanelSubView.sleepTimer:
        return TvSleepTimerSubView(player: widget.player, firstFocusNode: _subViewTopNode, onDone: _closeSubView);
      case TvInfoPanelSubView.versionQuality:
        return FocusScope(
          child: VersionQualityPicker(
            availableVersions: state.availableVersions,
            selectedMediaIndex: state.selectedMediaIndex,
            selectedQualityPreset: state.selectedQualityPreset,
            serverSupportsTranscoding: state.serverSupportsTranscoding,
            sourceDurationMs: state.sourceDurationMs,
            onVersionSelected: (index) => state.onSwitchVersion?.call(index),
            onQualitySelected: (preset) => state.onSwitchQualityPreset?.call(preset),
            onDismiss: _closeSubView,
          ),
        );
      case TvInfoPanelSubView.shaders:
        return TvShaderSubView(
          shaderService: state.shaderService,
          isAmbientEnabled: widget.isAmbientEnabled,
          onDisableAmbient: () => widget.onSetAmbientIntensity('off'),
          onShaderChanged: state.onShaderChanged,
          firstFocusNode: _subViewTopNode,
          onDone: _closeSubView,
        );
      case TvInfoPanelSubView.pleyaFly:
        return _buildPleyaFly(state, followBusy: flyFollowBusy);
      case TvInfoPanelSubView.none:
        return const SizedBox.shrink();
    }
  }

  Widget _buildPleyaFly(TrackControlsState state, {required bool followBusy}) {
    final sender = _flySender ??= tvPleyaFlySender(
      context,
      onViewFailed: () {
        if (mounted && _subView == TvInfoPanelSubView.pleyaFly) _closeSubView();
      },
    );
    final title = state.mediaTitle ?? widget.metadata.displayTitle;
    return TvPleyaFlySubView(
      sender: sender,
      title: title,
      from: _flyFrom ??= widget.player.state.position,
      firstFocusNode: _subViewTopNode,
      onSelectHost: (host) {
        final serverId = state.serverId;
        if (serverId == null) return;
        unawaited(
          sender.handOff(
            host,
            serverId: serverId,
            itemId: state.ratingKey,
            // Taken at the press: this is where the phone starts.
            positionMs: widget.player.state.position.inMilliseconds,
            title: title,
          ),
        );
      },
      // Meenemen (A-23e): the open player opens the session, then the phone joins it.
      onFollowHost: (host) {
        final serverId = state.serverId;
        if (serverId == null) return;
        // Read now: the panel may be gone when the outcome arrives.
        final watchTogether = context.read<WatchTogetherProvider?>();
        unawaited(
          sender
              .handOff(
                host,
                serverId: serverId,
                itemId: state.ratingKey,
                positionMs: widget.player.state.position.inMilliseconds,
                title: title,
                follow: () async => (await CompanionRemoteReceiver.instance.onFlyFollow?.call(peek: false))?.offer,
              )
              .then((outcome) {
                // The phone did not join: no empty fly room stays open (M4).
                if (outcome != PlaybackHandoffOutcome.playing) return watchTogether?.leaveFlySessionIfAlone();
              }),
        );
      },
      followUnavailable: followBusy ? t.flyFollow.busyHere : null,
    );
  }
}

/// "Chapter 7 · The Water of Life · 46%" at the right of the footer.
class _ChapterPositionLine extends StatelessWidget {
  const _ChapterPositionLine({required this.player, required this.chapters});

  final Player player;
  final List<MediaChapter> chapters;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration>(
      stream: player.streams.position,
      initialData: player.state.position,
      builder: (context, snapshot) {
        final position = snapshot.data ?? Duration.zero;
        final duration = player.state.duration;
        final parts = <String>[];
        final index = MediaChapter.indexAtPosition(position, chapters);
        if (index != null) parts.add(chapters[index].label);
        if (duration.inMilliseconds > 0) {
          final percent = (position.inMilliseconds * 100 / duration.inMilliseconds).clamp(0, 100).round();
          parts.add('$percent%');
        }
        return Text(
          parts.join(' · '),
          style: TextStyle(color: TvPanelTheme.textFaint, fontSize: TvPanelMetrics.of(context).subtitleFontSize),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}
