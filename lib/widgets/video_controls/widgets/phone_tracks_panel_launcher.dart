import 'package:flutter/material.dart';

import '../../../mpv/mpv.dart';
import '../../../services/pip_service.dart';
import '../../../widgets/overlay_sheet.dart';
import '../models/track_controls_state.dart';
import '../sheets/phone_sync_bar.dart';
import '../sheets/phone_tracks_panel.dart';

typedef PhoneSheetOpeners = ({
  ValueChanged<PhoneTracksTab> panel,
  void Function({required bool isSubtitle}) syncBar,
  Future<void> Function(WidgetBuilder builder) settings,
});

/// Opens the iPhone's [PhoneTracksPanel] and delay bar for the buttons under
/// [builder] and feeds them: while the panel is open, every rebuild of the player's controls
/// reaches it, and the player keeps its controls on screen.
class PhoneTracksPanelLauncher extends StatefulWidget {
  final Player player;
  final TrackControlsState state;
  final Widget Function(BuildContext context, PhoneSheetOpeners open) builder;

  const PhoneTracksPanelLauncher({super.key, required this.player, required this.state, required this.builder});

  @override
  State<PhoneTracksPanelLauncher> createState() => _PhoneTracksPanelLauncherState();
}

class _PhoneTracksPanelLauncherState extends State<PhoneTracksPanelLauncher> {
  late final ValueNotifier<TrackControlsState> _state = ValueNotifier(widget.state);

  /// The panel, and the delay bar that replaces it: `show` completes the
  /// panel's future only after the bar is up, so the count never touches zero
  /// in between.
  int _openSheets = 0;

  /// The sheets above plus the settings sheet, which opens them through this
  /// launcher. Drops as soon as another sheet takes over, so picture in picture
  /// never closes one that is not ours.
  int _ownSheets = 0;

  final _isPipActive = PipService().isPipActive;

  /// The host of the sheet opened last.
  OverlaySheetController? _controller;

  @override
  void initState() {
    super.initState();
    _isPipActive.addListener(_closeForPip);
  }

  /// Picture in picture takes the controls away, and with them this launcher.
  /// The panel would come back listing the tracks of an earlier source, the
  /// settings sheet with rows that open nothing.
  void _closeForPip() {
    if (_isPipActive.value && _ownSheets > 0) _controller?.close();
  }

  @override
  void didUpdateWidget(PhoneTracksPanelLauncher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_openSheets == 0) return;
    // The panel is a sibling in the host's stack, so it cannot be marked dirty
    // during this build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _state.value = widget.state;
    });
  }

  @override
  void dispose() {
    _isPipActive.removeListener(_closeForPip);
    _state.dispose();
    super.dispose();
  }

  Future<void> _own(Future<void> sheet) {
    _ownSheets++;
    return sheet.whenComplete(() => _ownSheets--);
  }

  void _track(Future<void> sheet) {
    // Held on to: the controls can go (picture in picture) before the sheet does.
    final onOpenChanged = widget.state.onTracksPanelOpenChanged;
    if (_openSheets++ == 0) onOpenChanged?.call(true);
    _own(sheet).whenComplete(() {
      if (--_openSheets == 0) onOpenChanged?.call(false);
    });
  }

  Future<void> _openSettings(WidgetBuilder builder) {
    final controller = _controller = OverlaySheetController.of(context);
    return _own(controller.show<void>(builder: builder));
  }

  void _openPanel(PhoneTracksTab tab) {
    _state.value = widget.state;
    final controller = _controller = OverlaySheetController.of(context);
    _track(
      controller.show<void>(
        showDragHandle: true,
        builder: (_) => PhoneTracksPanel(
          player: widget.player,
          state: _state,
          initialTab: tab,
          onOpenAudioSync: () => _openSyncBar(isSubtitle: false),
          onOpenSubtitleSync: () => _openSyncBar(isSubtitle: true),
        ),
      ),
    );
  }

  void _openSyncBar({required bool isSubtitle}) {
    final state = widget.state;
    final controller = _controller = OverlaySheetController.of(context);
    _track(
      controller.show<void>(
        alignment: kPhoneSyncBarAlignment,
        constraints: kPhoneSyncBarConstraints,
        builder: (_) => PhoneSyncBar(
          player: widget.player,
          isSubtitle: isSubtitle,
          initialOffset: isSubtitle ? state.subtitleSyncOffset : state.audioSyncOffset,
          onSyncOffsetChanged: state.onSyncOffsetChanged,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, (panel: _openPanel, syncBar: _openSyncBar, settings: _openSettings));
}
