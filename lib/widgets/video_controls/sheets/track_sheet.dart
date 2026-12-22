import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../media/media_source_info.dart';
import '../../../automation/automation_ids.dart';
import '../../../automation/automation_node.dart';
import '../../../mpv/mpv.dart';
import '../../../i18n/strings.g.dart';
import '../../../services/apple_audio_session_service.dart';
import '../../../utils/audio_output_labels.dart';
import '../../../utils/scroll_utils.dart';
import '../../../utils/player_subtitle_labeling.dart';
import '../../../utils/track_label_builder.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/focusable_list_tile.dart';
import '../../../widgets/overlay_sheet.dart';
import 'base_video_control_sheet.dart';
import 'sheet_column_header.dart';
import 'subtitle_search_sheet.dart';
import '../models/track_controls_state.dart';
import '../widgets/deferred_subtitle_status.dart';
import '../helpers/track_choice_actions.dart';
import '../helpers/track_filter_helper.dart';
import '../helpers/track_selection_helper.dart';

/// Combined bottom sheet for selecting audio and subtitle tracks side-by-side.
class TrackSheet extends StatelessWidget {
  final Player player;
  final TrackControlsState trackControlsState;

  const TrackSheet({super.key, required this.player, required this.trackControlsState});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Tracks>(
      stream: player.streams.tracks,
      initialData: player.state.tracks,
      builder: (context, tracksSnapshot) {
        final tracks = tracksSnapshot.data;
        final playerAudioTracks = TrackFilterHelper.extractAndFilterTracks<AudioTrack>(tracks, (t) => t?.audio ?? []);
        final subtitleTracks = TrackFilterHelper.extractAndFilterTracks<SubtitleTrack>(
          tracks,
          (t) => t?.subtitle ?? [],
        );

        final state = trackControlsState;
        final useSourceAudio = state.shouldUseSourceAudio(tracks);
        final useSourceSubtitles = state.canUseSourceSubtitles;
        final showAudio = useSourceAudio || playerAudioTracks.length > 1;
        final showSubtitles = state.hasSubtitleControls(tracks);

        final String title;
        final IconData icon;
        if (showAudio && showSubtitles) {
          title = t.videoControls.tracksButton;
          icon = Symbols.subtitles_rounded;
        } else if (showAudio) {
          title = t.videoControls.audioLabel;
          icon = Symbols.audiotrack_rounded;
        } else {
          title = t.videoControls.subtitlesLabel;
          icon = Symbols.subtitles_rounded;
        }

        // A short sheet: one row of "Off" should not open a full-height panel.
        return BaseVideoControlSheet(
          title: title,
          icon: icon,
          shrinkWrap: true,
          child: StreamBuilder<TrackSelection>(
            stream: player.streams.track,
            initialData: player.state.track,
            builder: (context, selSnapshot) {
              final selection = selSnapshot.data ?? player.state.track;

              final supportsSecondary = player.supportsSecondarySubtitles;

              Widget audioColumnFor(TrackSelection sel, bool showHeader) {
                if (useSourceAudio) {
                  return _SourceAudioColumn(
                    tracks: state.sourceAudioTracks,
                    selectedStreamId: state.effectiveAudioStreamId,
                    onSelected: state.onSwitchAudioStreamId!,
                    showHeader: showHeader,
                  );
                }
                return _AudioColumn(
                  tracks: playerAudioTracks,
                  selection: sel,
                  player: player,
                  trackControlsState: state,
                  showHeader: showHeader,
                );
              }

              Widget subtitleColumnFor(TrackSelection sel, bool showHeader) {
                if (useSourceSubtitles) {
                  return _SourceSubtitleColumn(
                    tracks: state.sourceSubtitleTracks,
                    trackControlsState: state,
                    showHeader: showHeader,
                  );
                }
                return _SubtitleColumn(
                  tracks: subtitleTracks,
                  selection: sel,
                  player: player,
                  supportsSecondary: supportsSecondary,
                  showHeader: showHeader,
                  trackControlsState: state,
                );
              }

              if (showAudio && showSubtitles) {
                return Row(
                  crossAxisAlignment: .start,
                  children: [
                    Expanded(child: FocusTraversalGroup(child: audioColumnFor(selection, true))),
                    // A border, not a VerticalDivider: the divider would stretch
                    // the shrink-wrapped row to the full sheet height.
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: BorderDirectional(start: BorderSide(color: Theme.of(context).dividerColor)),
                        ),
                        child: FocusTraversalGroup(child: subtitleColumnFor(selection, true)),
                      ),
                    ),
                  ],
                );
              }

              if (showAudio) {
                return audioColumnFor(selection, false);
              }

              return subtitleColumnFor(selection, false);
            },
          ),
        );
      },
    );
  }
}

class _SourceAudioColumn extends StatefulWidget {
  final List<MediaAudioTrack> tracks;
  final int? selectedStreamId;
  final ValueChanged<int> onSelected;
  final bool showHeader;

  const _SourceAudioColumn({
    required this.tracks,
    required this.selectedStreamId,
    required this.onSelected,
    required this.showHeader,
  });

  @override
  State<_SourceAudioColumn> createState() => _SourceAudioColumnState();
}

class _SourceAudioColumnState extends State<_SourceAudioColumn> {
  final _initialScroll = InitialItemScrollController();

  @override
  void dispose() {
    _initialScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedId = widget.selectedStreamId;
    final selectedIndex = selectedId == null ? null : widget.tracks.indexWhere((t) => t.id == selectedId);
    _initialScroll.maybeScrollTo(selectedIndex);

    return Column(
      mainAxisSize: .min,
      children: [
        if (widget.showHeader) SheetColumnHeader(label: t.videoControls.audioLabel),
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            controller: _initialScroll.controller,
            itemCount: widget.tracks.length,
            itemBuilder: (context, index) {
              final track = widget.tracks[index];
              final isSelected = track.id == selectedId;
              return TrackSelectionHelper.buildTrackTile<AudioTrack>(
                context: context,
                key: index == 0 ? _initialScroll.firstItemKey : null,
                label: track.label,
                isSelected: isSelected,
                onTap: () {
                  OverlaySheetController.of(context).close();
                  widget.onSelected(track.id);
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SourceSubtitleColumn extends StatefulWidget {
  final List<MediaSubtitleTrack> tracks;
  final TrackControlsState trackControlsState;
  final bool showHeader;

  const _SourceSubtitleColumn({required this.tracks, required this.trackControlsState, required this.showHeader});

  @override
  State<_SourceSubtitleColumn> createState() => _SourceSubtitleColumnState();
}

class _SourceSubtitleColumnState extends State<_SourceSubtitleColumn> {
  final _initialScroll = InitialItemScrollController();

  @override
  void dispose() {
    _initialScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedId = widget.trackControlsState.effectiveSubtitleStreamId;
    final selectedIndex = selectedId == 0 ? 0 : widget.tracks.indexWhere((t) => t.id == selectedId) + 1;
    _initialScroll.maybeScrollTo(selectedIndex);

    return Column(
      mainAxisSize: .min,
      children: [
        if (widget.showHeader) SheetColumnHeader(label: t.videoControls.subtitlesLabel),
        if (widget.trackControlsState.deferredSubtitles case final loader?) DeferredSubtitleNote(loader: loader),
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            controller: _initialScroll.controller,
            itemCount: widget.tracks.length + 1,
            itemBuilder: (context, index) {
              final track = index == 0 ? null : widget.tracks[index - 1];
              final id = track?.id ?? 0;
              return AutomationNode(
                id: AutomationIds.playerSourceChoice,
                instance: index == 0 ? 'subtitle.off' : 'subtitle.${index - 1}',
                role: 'button',
                state: () => {'selected': selectedId == id},
                child: track == null
                    ? TrackSelectionHelper.buildOffTile<SubtitleTrack>(
                        context: context,
                        key: _initialScroll.firstItemKey,
                        isSelected: selectedId == 0,
                        onTap: () {
                          OverlaySheetController.of(context).close();
                          widget.trackControlsState.onSwitchSubtitleStreamId!(0);
                        },
                      )
                    : TrackSelectionHelper.buildTrackTile<SubtitleTrack>(
                        context: context,
                        label: track.labelForIndex(index - 1),
                        isSelected: track.id == selectedId,
                        onTap: () {
                          OverlaySheetController.of(context).close();
                          widget.trackControlsState.onSwitchSubtitleStreamId!(track.id);
                        },
                      ),
              );
            },
          ),
        ),
        ..._buildSubtitleSearchFooter(context, widget.trackControlsState),
      ],
    );
  }
}

class _AudioColumn extends StatefulWidget {
  final List<AudioTrack> tracks;
  final TrackSelection selection;
  final Player player;
  final TrackControlsState trackControlsState;
  final bool showHeader;

  const _AudioColumn({
    required this.tracks,
    required this.selection,
    required this.player,
    required this.trackControlsState,
    required this.showHeader,
  });

  @override
  State<_AudioColumn> createState() => _AudioColumnState();
}

class _AudioColumnState extends State<_AudioColumn> {
  final _initialScroll = InitialItemScrollController();

  @override
  void dispose() {
    _initialScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedId = widget.selection.audio?.id ?? '';
    final selectedIndex = widget.tracks.indexWhere((t) => t.id == selectedId);
    _initialScroll.maybeScrollTo(selectedIndex);

    return Column(
      mainAxisSize: .min,
      children: [
        if (widget.showHeader) SheetColumnHeader(label: t.videoControls.audioLabel),
        Flexible(
          // The rendering mode belongs on the selected track and nowhere else:
          // it says what the system is doing with *this* track right now, so
          // it has to follow route changes rather than be baked into the list.
          child: StreamBuilder<AppleAudioRoute>(
            stream: AppleAudioSessionService.instance.routeChanges,
            initialData: AppleAudioSessionService.instance.lastKnown,
            builder: (context, routeSnapshot) => ListView.builder(
              shrinkWrap: true,
              controller: _initialScroll.controller,
              itemCount: widget.tracks.length,
              itemBuilder: (context, index) {
                final track = widget.tracks[index];
                final label = audioLabelWithRendering(
                  TrackLabelBuilder.audioLabel(
                    title: track.title,
                    language: track.language,
                    codec: track.codec,
                    channels: track.channelsCount,
                    profile: track.profile,
                    index: index,
                  ),
                  isSelected: track.id == selectedId,
                  route: routeSnapshot.data ?? AppleAudioRoute.unknown,
                );
                return TrackSelectionHelper.buildTrackTile<AudioTrack>(
                  context: context,
                  key: index == 0 ? _initialScroll.firstItemKey : null,
                  label: label,
                  isSelected: track.id == selectedId,
                  onTap: () {
                    TrackChoiceActions(player: widget.player, state: widget.trackControlsState).selectAudio(track);
                    OverlaySheetController.of(context).close();
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _SubtitleColumn extends StatefulWidget {
  final List<SubtitleTrack> tracks;
  final TrackSelection selection;
  final Player player;
  final bool supportsSecondary;
  final bool showHeader;
  final TrackControlsState trackControlsState;

  const _SubtitleColumn({
    required this.tracks,
    required this.selection,
    required this.player,
    this.supportsSecondary = false,
    required this.showHeader,
    required this.trackControlsState,
  });

  @override
  State<_SubtitleColumn> createState() => _SubtitleColumnState();
}

class _SubtitleColumnState extends State<_SubtitleColumn> {
  final _initialScroll = InitialItemScrollController();

  @override
  void dispose() {
    _initialScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedSub = widget.selection.subtitle;
    final secondarySub = widget.selection.secondarySubtitle;
    final isOffSelected = selectedSub == null || selectedSub.id == 'no';
    final hasSecondary = widget.supportsSecondary && secondarySub != null;
    final actions = TrackChoiceActions(player: widget.player, state: widget.trackControlsState);

    logSubtitleLabelingDiagnostics(
      surface: 'sheet',
      playerTracks: widget.tracks,
      serverTracks: widget.trackControlsState.sourceSubtitleMetadata,
    );

    // +1 for "Off" row
    final itemCount = widget.tracks.length + 1;

    final selectedIndex = isOffSelected ? null : widget.tracks.indexWhere((t) => t.id == selectedSub.id) + 1;
    _initialScroll.maybeScrollTo(selectedIndex);

    return Column(
      mainAxisSize: .min,
      children: [
        if (widget.showHeader) SheetColumnHeader(label: t.videoControls.subtitlesLabel),
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            controller: _initialScroll.controller,
            itemCount: itemCount,
            itemBuilder: (context, index) {
              if (index == 0) {
                return TrackSelectionHelper.buildOffTile<SubtitleTrack>(
                  context: context,
                  key: _initialScroll.firstItemKey,
                  isSelected: isOffSelected,
                  onTap: () {
                    actions.selectSubtitleOff(hasSecondary: hasSecondary);
                    OverlaySheetController.of(context).close();
                  },
                  onLongPress: hasSecondary ? actions.clearSecondarySubtitle : null,
                  onSecondaryTap: hasSecondary ? actions.clearSecondarySubtitle : null,
                );
              }

              final track = widget.tracks[index - 1];
              final isPrimary = !isOffSelected && track.id == selectedSub.id;
              final isSecondary = hasSecondary && track.id == secondarySub.id;
              final label = labelForPlayerSubtitle(
                track: track,
                visibleIndex: index - 1,
                playerTracks: widget.tracks,
                serverTracks: widget.trackControlsState.sourceSubtitleMetadata,
              );

              Widget? badge;
              if (widget.supportsSecondary && hasSecondary) {
                if (isPrimary) {
                  badge = TrackSelectionHelper.buildTrackBadge(context, 1);
                } else if (isSecondary) {
                  badge = TrackSelectionHelper.buildTrackBadge(context, 2);
                }
              }

              // Does not close the sheet, so the badge update stays in view.
              final toggleSecondary = widget.supportsSecondary
                  ? () => actions.toggleSecondarySubtitle(track, isPrimary: isPrimary, isSecondary: isSecondary)
                  : null;

              return TrackSelectionHelper.buildTrackTile<SubtitleTrack>(
                context: context,
                label: label,
                isSelected: isPrimary,
                badge: badge,
                onTap: () {
                  actions.selectSubtitle(track, isSecondary: isSecondary);
                  OverlaySheetController.of(context).close();
                },
                onLongPress: toggleSecondary,
                onSecondaryTap: toggleSecondary,
              );
            },
          ),
        ),
        ..._buildSubtitleSearchFooter(context, widget.trackControlsState),
      ],
    );
  }
}

List<Widget> _buildSubtitleSearchFooter(BuildContext context, TrackControlsState state) {
  if (!state.canSearchSubtitles) return const [];

  return [
    Divider(height: 1, color: Theme.of(context).dividerColor),
    FocusableListTile(
      leading: const AppIcon(Symbols.search_rounded),
      title: Text(t.videoControls.searchSubtitles),
      onTap: () {
        OverlaySheetController.of(context).push(
          builder: (_) => SubtitleSearchSheet(
            ratingKey: state.ratingKey,
            serverId: state.serverId!,
            mediaTitle: state.mediaTitle,
            onSubtitleDownloaded: state.onSubtitleDownloaded,
          ),
        );
      },
    ),
  ];
}
