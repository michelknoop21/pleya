import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../automation/automation_ids.dart';
import '../../../automation/automation_node.dart';
import '../../../i18n/strings.g.dart';
import '../../../mpv/mpv.dart';
import '../../../services/settings_service.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/overlay_sheet.dart';
import '../widgets/sync_offset_control.dart';
import 'base_video_control_sheet.dart';

/// Where the iPhone's delay bar sits: at the top, clear of the subtitles it
/// moves. Narrower than the window in landscape, full width in portrait.
const Alignment kPhoneSyncBarAlignment = Alignment.topCenter;
const BoxConstraints kPhoneSyncBarConstraints = BoxConstraints(maxWidth: 560);

/// Stores a new delay and tells the player's sheets about it.
Future<void> storeSyncOffset(
  int offset, {
  required bool isSubtitle,
  void Function(String propertyName, int offset)? onChanged,
}) async {
  await SettingsService.instance.write(_offsetPref(isSubtitle: isSubtitle), offset);
  onChanged?.call(syncPropertyName(isSubtitle: isSubtitle), offset);
}

Pref<int> _offsetPref({required bool isSubtitle}) =>
    isSubtitle ? SettingsService.subtitleSyncOffset : SettingsService.audioSyncOffset;

String syncPropertyName({required bool isSubtitle}) => isSubtitle ? 'sub-delay' : 'audio-delay';

/// The delay bar for an iPhone. The one-row bar of the other platforms needs
/// about 500 points, more than an iPhone in portrait has.
class PhoneSyncBar extends StatelessWidget {
  final Player player;
  final bool isSubtitle;
  final int initialOffset;
  final void Function(String propertyName, int offset)? onSyncOffsetChanged;

  const PhoneSyncBar({
    super.key,
    required this.player,
    required this.isSubtitle,
    required this.initialOffset,
    this.onSyncOffsetChanged,
  });

  @override
  Widget build(BuildContext context) {
    final title = isSubtitle ? t.videoSettings.subtitleSync : t.videoSettings.audioSync;
    return AutomationNode(
      id: AutomationIds.playerSyncBar,
      role: 'region',
      state: () => {
        'track': isSubtitle ? 'subtitles' : 'audio',
        'offset_ms': SettingsService.instance.read(_offsetPref(isSubtitle: isSubtitle)),
      },
      child: PlayerSheetTheme(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 4, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                  ),
                  IconButton(
                    tooltip: t.common.close,
                    icon: const AppIcon(Symbols.close_rounded, fill: 1),
                    onPressed: () => OverlaySheetController.of(context).close(),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: SyncOffsetControl(
                  player: player,
                  propertyName: syncPropertyName(isSubtitle: isSubtitle),
                  initialOffset: initialOffset,
                  labelText: title,
                  stacked: true,
                  onOffsetChanged: (offset) =>
                      storeSyncOffset(offset, isSubtitle: isSubtitle, onChanged: onSyncOffsetChanged),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
