import 'package:flutter/material.dart';

import '../../../mpv/mpv.dart';
import '../../../widgets/overlay_sheet.dart';
import '../models/track_controls_state.dart';
import '../sheets/phone_sync_bar.dart';
import '../sheets/phone_tracks_panel.dart';

/// Opens the iPhone's [PhoneTracksPanel] for the buttons under [builder] and
/// feeds it: while the panel is open, every rebuild of the player's controls
/// reaches it, and the player keeps its controls on screen.
class PhoneTracksPanelLauncher extends StatefulWidget {
  final Player player;
  final TrackControlsState state;
  final Widget Function(BuildContext context, ValueChanged<PhoneTracksTab> openPanel) builder;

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
    _state.dispose();
    super.dispose();
  }

  void _track(Future<void> sheet) {
    // Held on to: the controls can go (picture in picture) before the sheet does.
    final onOpenChanged = widget.state.onTracksPanelOpenChanged;
    if (_openSheets++ == 0) onOpenChanged?.call(true);
    sheet.whenComplete(() {
      if (--_openSheets == 0) onOpenChanged?.call(false);
    });
  }

  void _openPanel(PhoneTracksTab tab) {
    _state.value = widget.state;
    final controller = OverlaySheetController.of(context);
    _track(
      controller.show<void>(
        showDragHandle: true,
        builder: (_) => PhoneTracksPanel(
          player: widget.player,
          state: _state,
          initialTab: tab,
          onOpenAudioSync: () => _openSyncBar(controller, isSubtitle: false),
          onOpenSubtitleSync: () => _openSyncBar(controller, isSubtitle: true),
        ),
      ),
    );
  }

  void _openSyncBar(OverlaySheetController controller, {required bool isSubtitle}) {
    final state = widget.state;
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
  Widget build(BuildContext context) => widget.builder(context, _openPanel);
}
