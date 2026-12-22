import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../automation/automation_ids.dart';
import '../../../automation/automation_node.dart';
import '../../../i18n/strings.g.dart';
import '../../../models/transcode_quality_preset.dart';
import '../../../mpv/mpv.dart';
import '../../../services/apple_audio_session_service.dart';
import '../../../services/settings_service.dart';
import '../../../utils/audio_output_labels.dart';
import '../../../utils/formatters.dart';
import '../../../utils/player_subtitle_labeling.dart';
import '../../../utils/quality_preset_labels.dart';
import '../../../utils/track_label_builder.dart';
import '../../../widgets/overlay_sheet.dart';
import '../helpers/track_choice_actions.dart';
import '../helpers/track_filter_helper.dart';
import '../helpers/track_selection_helper.dart';
import '../models/track_controls_state.dart';
import '../tv_info_panel/tv_audio_subtitle_tabs.dart' show TvSubtitlesTab, kTvPanelSubtitleSizes;
import '../widgets/deferred_subtitle_status.dart';
import 'base_video_control_sheet.dart';
import 'phone_panel_widgets.dart';
import 'subtitle_search_sheet.dart';
import 'version_quality_sheet.dart';

enum PhoneTracksTab { subtitles, audio, quality }

/// The iPhone player's one panel for subtitles, audio and quality (I8, A-10,
/// choice 5 of the December 2026 design round).
///
/// It draws; it decides nothing. Every choice goes through the same callbacks
/// in the same order as [TrackSheet] and [VersionQualityPicker], which iPad,
/// Android phones and desktop keep, and closes the panel as those do.
class PhoneTracksPanel extends StatefulWidget {
  final Player player;

  /// Live, not a snapshot: a reload or the next episode replaces the tracks
  /// and their callbacks while the panel is open.
  final ValueListenable<TrackControlsState> state;
  final PhoneTracksTab initialTab;
  final VoidCallback onOpenAudioSync;
  final VoidCallback onOpenSubtitleSync;

  const PhoneTracksPanel({
    super.key,
    required this.player,
    required this.state,
    required this.initialTab,
    required this.onOpenAudioSync,
    required this.onOpenSubtitleSync,
  });

  @override
  State<PhoneTracksPanel> createState() => _PhoneTracksPanelState();
}

class _PhoneTracksPanelState extends State<PhoneTracksPanel> {
  late PhoneTracksTab _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    return PlayerSheetTheme(
      child: _PanelFrame(
        child: ValueListenableBuilder<TrackControlsState>(
          valueListenable: widget.state,
          builder: (context, state, _) => ListenableBuilder(
            listenable: Listenable.merge([state.hasFirstFrame, state.deferredSubtitles]),
            builder: (context, _) => _buildPanel(context, state),
          ),
        ),
      ),
    );
  }

  Widget _buildPanel(BuildContext context, TrackControlsState state) {
    String label(PhoneTracksTab tab) => switch (tab) {
      PhoneTracksTab.subtitles => t.videoControls.subtitlesLabel,
      PhoneTracksTab.audio => t.videoControls.audioLabel,
      PhoneTracksTab.quality => t.videoControls.qualityColumnHeader,
    };
    final loading = !(state.hasFirstFrame?.value ?? true);
    return AutomationNode(
      id: AutomationIds.playerPanel,
      role: 'region',
      state: () => {'tab': _tab.name, 'loading': loading},
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        scopesRoute: true,
        namesRoute: true,
        label: t.videoControls.tracksPanel.button,
        // The sheet has no close button; this is VoiceOver's escape gesture.
        onDismiss: () => OverlaySheetController.of(context).close(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(kPhonePanelMargin, 4, kPhonePanelMargin, 0),
              child: PhonePanelTabBar(
                tabs: [
                  for (final tab in PhoneTracksTab.values)
                    PhonePanelTab(
                      label: label(tab),
                      automationId: AutomationIds.playerPanelTab,
                      automationInstance: tab.name,
                    ),
                ],
                selectedIndex: _tab.index,
                onSelected: (index) => setState(() => _tab = PhoneTracksTab.values[index]),
              ),
            ),
            Expanded(
              child: _TabBody(
                // A fresh scroll position per tab, and again once the new
                // tracks are in. The quality list never waits.
                key: ValueKey((_tab, loading && _tab != PhoneTracksTab.quality)),
                builder: (context, selectedKey) => switch (_tab) {
                  PhoneTracksTab.subtitles => _SubtitlesTab(
                    player: widget.player,
                    state: state,
                    loading: loading,
                    selectedKey: selectedKey,
                    onOpenSync: widget.onOpenSubtitleSync,
                  ),
                  PhoneTracksTab.audio => _AudioTab(
                    player: widget.player,
                    state: state,
                    loading: loading,
                    selectedKey: selectedKey,
                    onOpenSync: widget.onOpenAudioSync,
                  ),
                  PhoneTracksTab.quality => _QualityTab(state: state, selectedKey: selectedKey),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One height for all three tabs, so the tab bar stays under the thumb. Follows
/// the mock (62% of the screen); large text and landscape take what the host
/// allows.
class _PanelFrame extends StatelessWidget {
  static const double _handleHeight = 20;

  final Widget child;

  const _PanelFrame({required this.child});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final portrait = size.height > size.width && !phonePanelLargeText(context);
    final height = size.height * 0.622 - MediaQuery.viewPaddingOf(context).bottom - _handleHeight;
    return SizedBox(height: portrait ? math.max(0, height) : double.infinity, child: child);
  }
}

typedef _TabBuilder = Widget Function(BuildContext context, GlobalKey selectedKey);

/// Scrolls one tab and brings the chosen row into view once.
class _TabBody extends StatefulWidget {
  final _TabBuilder builder;

  const _TabBody({super.key, required this.builder});

  @override
  State<_TabBody> createState() => _TabBodyState();
}

class _TabBodyState extends State<_TabBody> {
  final _controller = ScrollController();
  final _selectedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _selectedKey.currentContext;
      if (row == null || !mounted || !_controller.hasClients) return;
      final box = row.findRenderObject()! as RenderBox;
      final viewport = context.findRenderObject()! as RenderBox;
      final bottom = box.localToGlobal(Offset(0, box.size.height), ancestor: viewport).dy;
      if (bottom <= viewport.size.height) return;
      Scrollable.ensureVisible(row, alignment: 0.5);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PhonePanelEdgeFade(
      child: SingleChildScrollView(
        controller: _controller,
        padding: const EdgeInsets.fromLTRB(kPhonePanelMargin, 14, kPhonePanelMargin, 16),
        child: widget.builder(context, _selectedKey),
      ),
    );
  }
}

class _Cards extends StatelessWidget {
  final List<Widget> children;

  const _Cards(this.children);

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: children);
}

class _SubtitlesTab extends StatelessWidget {
  final Player player;
  final TrackControlsState state;
  final bool loading;
  final GlobalKey selectedKey;
  final VoidCallback onOpenSync;

  const _SubtitlesTab({
    required this.player,
    required this.state,
    required this.loading,
    required this.selectedKey,
    required this.onOpenSync,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Tracks>(
      stream: player.streams.tracks,
      initialData: player.state.tracks,
      builder: (context, tracks) => StreamBuilder<TrackSelection>(
        stream: player.streams.track,
        initialData: player.state.track,
        builder: (context, selection) {
          final playerTracks = TrackFilterHelper.extractAndFilterTracks<SubtitleTrack>(
            tracks.data,
            (t) => t?.subtitle ?? [],
          );
          final hasTracks = state.canUseSourceSubtitles || playerTracks.isNotEmpty;
          return _Cards([
            PhonePanelCard(
              children: [
                if (loading)
                  PhonePanelNote(t.videoControls.tracksPanel.loading, busy: true)
                else if (state.canUseSourceSubtitles)
                  ..._sourceRows(context)
                else if (playerTracks.isNotEmpty)
                  ..._playerRows(context, playerTracks, selection.data ?? player.state.track)
                else
                  PhonePanelNote(t.videoControls.noSubtitlesAvailable),
              ],
            ),
            if (hasTracks || state.canSearchSubtitles)
              PhonePanelCard(
                children: [
                  if (hasTracks) ...[
                    ValueListenableBuilder<int>(
                      valueListenable: SettingsService.instance.listenable(SettingsService.subtitleFontSize),
                      builder: (context, stored, _) => PhonePanelRow(
                        title: t.videoControls.tracksPanel.size,
                        value: _textSizeLabel(TvSubtitlesTab.nearestTextSize(stored)),
                        chevron: true,
                        onTap: () => _openTextSize(context),
                        automationId: AutomationIds.playerPanelRow,
                        automationInstance: 'subtitle_text_size',
                      ),
                    ),
                    PhonePanelRow(
                      title: t.videoControls.tracksPanel.delay,
                      value: formatPhoneSyncOffset(state.subtitleSyncOffset.toDouble()),
                      chevron: true,
                      onTap: onOpenSync,
                      automationId: AutomationIds.playerPanelRow,
                      automationInstance: 'subtitle_sync',
                    ),
                  ],
                  if (state.canSearchSubtitles)
                    PhonePanelRow(
                      icon: Symbols.search_rounded,
                      title: t.videoControls.searchSubtitles,
                      chevron: true,
                      onTap: () => _openSearch(context),
                      automationId: AutomationIds.playerPanelRow,
                      automationInstance: 'subtitle.search',
                    ),
                ],
              ),
          ]);
        },
      ),
    );
  }

  List<Widget> _sourceRows(BuildContext context) {
    final selectedId = state.effectiveSubtitleStreamId;
    void choose(int id) {
      OverlaySheetController.of(context).close();
      state.onSwitchSubtitleStreamId!(id);
    }

    return [
      if (state.deferredSubtitles case final loader? when deferredSubtitleNote(loader.status) != null)
        DeferredSubtitleNote(loader: loader),
      _row(title: t.common.off, instance: 'off', selected: selectedId == 0, onTap: () => choose(0)),
      for (final (index, track) in state.sourceSubtitleTracks.indexed)
        _labelRow(track.labelForIndex(index), index, selected: track.id == selectedId, onTap: () => choose(track.id)),
    ];
  }

  List<Widget> _playerRows(BuildContext context, List<SubtitleTrack> tracks, TrackSelection selection) {
    logSubtitleLabelingDiagnostics(surface: 'sheet', playerTracks: tracks, serverTracks: state.sourceSubtitleMetadata);
    final actions = TrackChoiceActions(player: player, state: state);
    final primary = selection.subtitle;
    final isOff = primary == null || primary.id == 'no';
    final secondary = player.supportsSecondarySubtitles ? selection.secondarySubtitle : null;
    return [
      _row(
        title: t.common.off,
        instance: 'off',
        selected: isOff,
        onTap: () {
          actions.selectSubtitleOff(hasSecondary: secondary != null);
          OverlaySheetController.of(context).close();
        },
        onLongPress: secondary == null ? null : actions.clearSecondarySubtitle,
      ),
      for (final (index, track) in tracks.indexed)
        () {
          final isPrimary = !isOff && track.id == primary.id;
          final isSecondary = track.id == secondary?.id;
          return _labelRow(
            labelForPlayerSubtitle(
              track: track,
              visibleIndex: index,
              playerTracks: tracks,
              serverTracks: state.sourceSubtitleMetadata,
            ),
            index,
            selected: isPrimary,
            badge: secondary != null && (isPrimary || isSecondary)
                ? TrackSelectionHelper.buildTrackBadge(context, isPrimary ? 1 : 2)
                : null,
            onTap: () {
              actions.selectSubtitle(track, isSecondary: isSecondary);
              OverlaySheetController.of(context).close();
            },
            // Does not close the panel, so the badge update stays in view.
            onLongPress: player.supportsSecondarySubtitles
                ? () => actions.toggleSecondarySubtitle(track, isPrimary: isPrimary, isSecondary: isSecondary)
                : null,
          );
        }(),
    ];
  }

  Widget _labelRow(
    TrackLabel label,
    int index, {
    required bool selected,
    required VoidCallback onTap,
    Widget? badge,
    VoidCallback? onLongPress,
  }) => _row(
    title: label.primary,
    detail: label.secondary,
    instance: '$index',
    selected: selected,
    badge: badge,
    onTap: onTap,
    onLongPress: onLongPress,
  );

  Widget _row({
    required String title,
    String? detail,
    required String instance,
    required bool selected,
    Widget? badge,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
  }) => PhonePanelRow(
    key: selected ? selectedKey : null,
    title: title,
    detail: detail,
    selected: selected,
    badge: badge,
    onTap: onTap,
    onLongPress: onLongPress,
    automationId: AutomationIds.playerSourceChoice,
    automationInstance: 'subtitle.$instance',
  );

  void _openSearch(BuildContext context) {
    OverlaySheetController.of(context).push(
      keepPreviousAlive: true,
      builder: (_) => SubtitleSearchSheet(
        ratingKey: state.ratingKey,
        serverId: state.serverId!,
        mediaTitle: state.mediaTitle,
        onSubtitleDownloaded: state.onSubtitleDownloaded,
      ),
    );
  }

  void _openTextSize(BuildContext context) {
    final controller = OverlaySheetController.of(context);
    controller.push(
      keepPreviousAlive: true,
      builder: (_) => _PanelFrame(
        child: BaseVideoControlSheet(
          title: t.videoControls.tracksPanel.size,
          onBack: controller.pop,
          child: _TextSizePage(player: player),
        ),
      ),
    );
  }
}

String _textSizeLabel(int size) {
  final labels = t.videoControls.tracksPanel;
  return switch (kTvPanelSubtitleSizes.indexOf(size)) {
    0 => labels.sizeExtraSmall,
    1 => labels.sizeSmall,
    3 => labels.sizeLarge,
    4 => labels.sizeExtraLarge,
    _ => labels.sizeMedium,
  };
}

/// The five sizes of the TV panel's row, as a list. Applies at once and stays
/// open, so the next size is one tap away.
class _TextSizePage extends StatelessWidget {
  final Player player;

  const _TextSizePage({required this.player});

  @override
  Widget build(BuildContext context) {
    return _TabBody(
      builder: (context, selectedKey) => ValueListenableBuilder<int>(
        valueListenable: SettingsService.instance.listenable(SettingsService.subtitleFontSize),
        builder: (context, stored, _) {
          final current = TvSubtitlesTab.nearestTextSize(stored);
          return PhonePanelCard(
            children: [
              for (final size in kTvPanelSubtitleSizes)
                PhonePanelRow(
                  key: size == current ? selectedKey : null,
                  title: _textSizeLabel(size),
                  selected: size == current,
                  onTap: () => TvSubtitlesTab.applyTextSize(player, size),
                  automationId: AutomationIds.playerPanelRow,
                  automationInstance: 'subtitle_text_size.$size',
                ),
            ],
          );
        },
      ),
    );
  }
}

class _AudioTab extends StatelessWidget {
  final Player player;
  final TrackControlsState state;
  final bool loading;
  final GlobalKey selectedKey;
  final VoidCallback onOpenSync;

  const _AudioTab({
    required this.player,
    required this.state,
    required this.loading,
    required this.selectedKey,
    required this.onOpenSync,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Tracks>(
      stream: player.streams.tracks,
      initialData: player.state.tracks,
      builder: (context, tracks) => StreamBuilder<TrackSelection>(
        stream: player.streams.track,
        initialData: player.state.track,
        builder: (context, selection) => StreamBuilder<AppleAudioRoute>(
          stream: AppleAudioSessionService.instance.routeChanges,
          initialData: AppleAudioSessionService.instance.lastKnown,
          builder: (context, route) => _Cards([
            PhonePanelCard(
              children: loading
                  ? [PhonePanelNote(t.videoControls.tracksPanel.loading, busy: true)]
                  : _rows(context, tracks.data, selection.data ?? player.state.track, route.data),
            ),
            PhonePanelCard(
              children: [
                PhonePanelRow(
                  title: t.videoControls.tracksPanel.delay,
                  value: formatPhoneSyncOffset(state.audioSyncOffset.toDouble()),
                  chevron: true,
                  onTap: onOpenSync,
                  automationId: AutomationIds.playerPanelRow,
                  automationInstance: 'audio_sync',
                ),
              ],
            ),
          ]),
        ),
      ),
    );
  }

  List<Widget> _rows(BuildContext context, Tracks? tracks, TrackSelection selection, AppleAudioRoute? route) {
    if (state.shouldUseSourceAudio(tracks)) {
      final selectedId = state.effectiveAudioStreamId;
      return [
        for (final (index, track) in state.sourceAudioTracks.indexed)
          _row(
            track.label,
            index,
            selected: track.id == selectedId,
            onTap: () {
              OverlaySheetController.of(context).close();
              state.onSwitchAudioStreamId!(track.id);
            },
          ),
      ];
    }

    final playerTracks = TrackFilterHelper.extractAndFilterTracks<AudioTrack>(tracks, (t) => t?.audio ?? []);
    if (playerTracks.isEmpty) {
      return [
        if (state.sourceAudioTracks.length == 1)
          _row(state.sourceAudioTracks.single.label, 0, selected: true)
        else
          PhonePanelNote(t.videoControls.noAudioTracksAvailable),
      ];
    }
    // One track is a fact, not a choice: it shows as playing and does nothing,
    // so a tap cannot store a language preference nobody meant to set.
    final onlyOne = playerTracks.length == 1;
    final actions = TrackChoiceActions(player: player, state: state);
    return [
      for (final (index, track) in playerTracks.indexed)
        () {
          final selected = onlyOne || track.id == selection.audio?.id;
          return _row(
            audioLabelWithRendering(
              TrackLabelBuilder.audioLabel(
                title: track.title,
                language: track.language,
                codec: track.codec,
                channels: track.channelsCount,
                profile: track.profile,
                index: index,
              ),
              isSelected: selected,
              route: route ?? AppleAudioRoute.unknown,
            ),
            index,
            selected: selected,
            onTap: onlyOne
                ? null
                : () {
                    actions.selectAudio(track);
                    OverlaySheetController.of(context).close();
                  },
          );
        }(),
    ];
  }

  Widget _row(TrackLabel label, int index, {required bool selected, VoidCallback? onTap}) => PhonePanelRow(
    key: selected ? selectedKey : null,
    title: label.primary,
    detail: label.secondary,
    selected: selected,
    onTap: onTap,
    automationId: AutomationIds.playerSourceChoice,
    automationInstance: 'audio.$index',
  );
}

class _QualityTab extends StatelessWidget {
  final TrackControlsState state;
  final GlobalKey selectedKey;

  const _QualityTab({required this.state, required this.selectedKey});

  @override
  Widget build(BuildContext context) {
    // No waiting for the first frame here: a source that never gets there is
    // the very reason to pick a lower quality.
    final source = versionSourceFigures(state.availableVersions, state.selectedMediaIndex);
    String? estimate(TranscodeQualityPreset preset) => qualityPresetSizeEstimate(
      preset: preset,
      sourceBitrateKbps: source.bitrateKbps,
      sourceDurationMs: state.sourceDurationMs,
      sourceSizeBytes: source.sizeBytes,
    );
    final canChoose = state.canChooseVersionQuality;
    final showVersions = canChoose && state.availableVersions.length > 1;
    final showQuality = canChoose && state.serverSupportsTranscoding;

    return _Cards([
      if (showVersions)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PhonePanelHeading(t.videoControls.versionColumnHeader),
            PhonePanelCard(
              children: [
                for (final (index, version) in state.availableVersions.indexed)
                  PhonePanelRow(
                    title: version.displayLabel,
                    selected: index == state.selectedMediaIndex,
                    onTap: () {
                      OverlaySheetController.of(context).close();
                      state.onSwitchVersion?.call(index);
                    },
                    automationId: AutomationIds.playerSourceChoice,
                    automationInstance: 'version.${version.id}',
                  ),
              ],
            ),
          ],
        ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showVersions) PhonePanelHeading(t.videoControls.qualityColumnHeader),
          PhonePanelCard(
            children: [
              if (showQuality)
                for (final preset in TranscodeQualityPreset.displayOrder)
                  PhonePanelRow(
                    key: preset == state.selectedQualityPreset ? selectedKey : null,
                    title: qualityPresetLabel(preset),
                    value: estimate(preset),
                    selected: preset == state.selectedQualityPreset,
                    onTap: () {
                      OverlaySheetController.of(context).close();
                      state.onSwitchQualityPreset?.call(preset);
                    },
                    automationId: AutomationIds.playerSourceChoice,
                    automationInstance: 'quality.${preset.name}',
                  )
              else
                PhonePanelRow(
                  title: qualityPresetLabel(TranscodeQualityPreset.original),
                  // A live channel can run through a conversion the viewer does not
                  // steer, so this row makes no claim about it.
                  detail: state.isLive ? null : t.videoControls.tracksPanel.originalOnly,
                  value: estimate(TranscodeQualityPreset.original),
                  selected: true,
                  automationId: AutomationIds.playerSourceChoice,
                  automationInstance: 'quality.original',
                ),
            ],
          ),
        ],
      ),
    ]);
  }
}
