/// The mobile long-press menu on a unified card (mockup 09,
/// `docs/assets/ios-unified/northstar/09-contextmenu-sheet.png`). iOS Unified
/// 2026 workitem 4 (I5), `docs/unified-2026-closure.md` §5 row 4.
///
/// This is presentation only. What the menu may offer and what a write does
/// is `tv_unified_context_actions.dart` and `tv_unified_context_menu.dart`'s
/// `runUnifiedGroupAction` — both platform-neutral despite their folder, and
/// reused here unchanged rather than duplicated (hoofdstuk 23's group
/// semantics: markeer bekeken/onbekeken reaches every membership, never just
/// `representativeSource`).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../automation/automation_ids.dart';
import '../../automation/automation_node.dart';
import '../../i18n/strings.g.dart';
import '../../media/unified/source_availability.dart';
import '../../media/unified/source_coverage_state.dart';
import '../../media/unified/unified_media_group.dart';
import '../../media/unified/unified_media_source.dart';
import '../../media/unified/unified_route_context.dart';
import '../../providers/offline_mode_provider.dart';
import '../../providers/watch_state_store.dart';
import '../../providers/watchlist_provider.dart';
import '../../providers/watchlist_store.dart';
import '../../screens/tv/tv_unified_context_actions.dart';
import '../../screens/tv/tv_unified_context_menu.dart';
import '../../services/unified_catalog/mobile_media_source_picker_route.dart';
import '../../theme/mono_tokens.dart';
import '../../services/unified_catalog/unified_management_menu.dart';
import '../app_menu.dart';
import '../overlay_sheet.dart';

/// Opens the sheet, then dispatches the chosen [UnifiedGroupAction] through
/// [runUnifiedGroupAction] exactly as the TV menu does. Returns after the
/// write (or the cancel) completes.
Future<void> showMobileUnifiedContextMenu(
  BuildContext context, {
  required UnifiedMediaGroup group,
  required SourceAvailability Function(UnifiedMediaSource source) availabilityFor,
  bool isInContinueWatching = false,
  bool isOffline = false,
  VoidCallback? onChanged,
}) async {
  final representative = group.representativeSource.item;
  final watchlist = unifiedWatchlistState(
    store: context.read<WatchlistStore?>(),
    provider: context.read<WatchlistProvider?>(),
    item: representative,
  );
  final removal = isInContinueWatching ? continueWatchingRemovalPresentationFor(context, group, availabilityFor) : null;
  String labelFor(UnifiedGroupAction action) =>
      action == UnifiedGroupAction.removeFromContinueWatching && removal != null
      ? removal.label
      : labelForUnifiedGroupAction(action);

  final chosen = await OverlaySheetController.showAdaptive<UnifiedGroupAction>(
    context,
    showDragHandle: true,
    // AutomationNode wraps the sheet and, via `child:` (AppMenuItem's own
    // label-override slot, not a shared-widget change), each row's label —
    // AppMenuList/AppMenuItemTile stay untouched, so icon/trailing/styling
    // are exactly what they'd be without this. Needed because the sheet's
    // title is just the tapped item's own title: without an id naming the
    // sheet itself, a scenario can't tell "the context menu opened" apart
    // from any other overlay that happens to show the same title.
    builder: context.watchGroupInOverlay(group, (_, live) {
      final actions = availableUnifiedGroupActions(
        group: live,
        isInContinueWatching: isInContinueWatching,
        isOffline: isOffline,
        watchlist: watchlist,
      );
      return AutomationNode(
        id: AutomationIds.sheetContextMenu,
        role: 'sheet',
        child: AppMenuSheet<UnifiedGroupAction>(
          title: representative.displayTitle,
          entries: [
            for (var i = 0; i < actions.length; i++)
              AppMenuItem<UnifiedGroupAction>(
                value: actions[i],
                icon: actions[i] == UnifiedGroupAction.removeFromContinueWatching && (removal?.hidesOnly ?? false)
                    ? Symbols.visibility_off_rounded
                    : iconForUnifiedGroupAction(actions[i]),
                label: labelFor(actions[i]),
                // Mockup 38 E: the reach of the removal sits on the row itself.
                subtitle: actions[i] == UnifiedGroupAction.removeFromContinueWatching ? removal?.scope : null,
                child: AutomationNode(
                  id: AutomationIds.sheetContextMenuItem,
                  instance: '$i',
                  role: 'list.item',
                  child: Text(labelFor(actions[i])),
                ),
              ),
          ],
        ),
      );
    }),
  );
  if (chosen == null || !context.mounted) return;

  await runUnifiedGroupAction(
    context,
    action: chosen,
    group: group,
    availabilityFor: availabilityFor,
    onChanged: onChanged,
  );
}

/// The compact long-press menu of the catalogue grid (Dense Library, variant
/// 3): a small popup anchored at the pressed card instead of a sheet. Play
/// first, then the same [availableUnifiedGroupActions] the sheet offers,
/// dispatched through the same [runUnifiedGroupAction].
Future<void> showMobileUnifiedQuickMenu(
  BuildContext context, {
  required Rect anchor,
  required UnifiedMediaGroup group,
  required SourceAvailability Function(UnifiedMediaSource source) availabilityFor,
  required VoidCallback onPlay,
  bool isOffline = false,
  VoidCallback? onChanged,
  ValueChanged<UnifiedMediaSource>? onDeleted,
}) async {
  final actions = availableUnifiedGroupActions(
    group: group,
    isInContinueWatching: false,
    isOffline: isOffline,
    watchlist: unifiedWatchlistState(
      store: context.read<WatchlistStore?>(),
      provider: context.read<WatchlistProvider?>(),
      item: group.representativeSource.item,
    ),
  );
  final management = unifiedManagementChoices(context, group, isOffline: isOffline);
  UnifiedManagementChoice? managementChoice;
  final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
  UnifiedGroupAction? selectedMark;
  PopupMenuItem<UnifiedGroupAction?> item(int index, UnifiedGroupAction action) {
    Widget row(UnifiedGroupAction value) => AutomationNode(
      id: AutomationIds.sheetContextMenuItem,
      instance: '$index',
      role: 'list.item',
      child: Row(
        children: [
          Icon(iconForUnifiedGroupAction(value), size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(labelForUnifiedGroupAction(value))),
        ],
      ),
    );

    // showMenu fixes the entry values at open. Dispatch the mark visible at tap time.
    final isMark = action == UnifiedGroupAction.markWatched || action == UnifiedGroupAction.markUnwatched;
    var visible = action;
    return PopupMenuItem<UnifiedGroupAction?>(
      value: action,
      height: 44,
      onTap: isMark ? () => selectedMark = visible : null,
      child: isMark
          ? Builder(
              builder: context.watchGroupInOverlay(group, (_, live) {
                visible = live.watchState.isWatched ? UnifiedGroupAction.markUnwatched : UnifiedGroupAction.markWatched;
                return row(visible);
              }),
            )
          : row(action),
    );
  }

  // `null` is Play; a dismissed menu also returns null, so Play is told
  // apart by a flag set in its own onTap.
  var play = false;
  final chosen = await showMenu<UnifiedGroupAction?>(
    context: context,
    useRootNavigator: false,
    position: RelativeRect.fromRect(anchor, Offset.zero & overlay.size),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(tokens(context).radiusMd)),
    items: [
      PopupMenuItem<UnifiedGroupAction?>(
        height: 44,
        onTap: () => play = true,
        // A popup has no single box around its items to hang the menu id on,
        // so the first row carries it alongside its own item id.
        child: AutomationNode(
          id: AutomationIds.sheetContextMenu,
          role: 'sheet',
          child: AutomationNode(
            id: AutomationIds.sheetContextMenuItem,
            instance: '0',
            role: 'list.item',
            child: Row(
              children: [
                const Icon(Symbols.play_arrow_rounded, size: 20),
                const SizedBox(width: 12),
                Expanded(child: Text(t.common.play)),
              ],
            ),
          ),
        ),
      ),
      for (var i = 0; i < actions.length; i++) item(i + 1, actions[i]),
      for (final choice in management)
        PopupMenuItem<UnifiedGroupAction?>(
          height: 44,
          onTap: () => managementChoice = choice,
          child: AutomationNode(
            id: AutomationIds.sheetContextMenuItem,
            instance: choice.automationInstance,
            role: 'list.item',
            state: () => {'label': managementLabel(group, choice)},
            child: Row(
              children: [
                Icon(choice.icon, size: 20, color: choice.destructive ? Theme.of(context).colorScheme.error : null),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    managementLabel(group, choice),
                    style: choice.destructive ? TextStyle(color: Theme.of(context).colorScheme.error) : null,
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
  if (!context.mounted) return;
  if (managementChoice != null) {
    await runUnifiedManagementChoice(context, managementChoice!, onChanged: onChanged, onDeleted: onDeleted);
    return;
  }
  if (play) return onPlay();
  if (chosen == null) return;

  await runUnifiedGroupAction(
    context,
    action: selectedMark ?? chosen,
    group: group,
    availabilityFor: availabilityFor,
    onChanged: onChanged,
  );
}

/// Long-press on a unified card or row: a haptic tick, then
/// [showMobileUnifiedQuickMenu] anchored at [anchorContext]'s box, with Play
/// going through [openMobileMediaGroup] like a tap on the card does.
Future<void> openMobileUnifiedQuickMenuAt(
  BuildContext context, {
  required BuildContext anchorContext,
  required UnifiedMediaGroup group,
  required SourceAvailability Function(UnifiedMediaSource source) availabilityFor,
  VoidCallback? onChanged,
  ValueChanged<UnifiedMediaSource>? onDeleted,
}) async {
  final box = anchorContext.findRenderObject();
  final overlay = Overlay.of(context).context.findRenderObject();
  if (box is! RenderBox || overlay is! RenderBox) return;
  unawaited(HapticFeedback.mediumImpact());
  final origin = box.localToGlobal(Offset.zero, ancestor: overlay);
  await showMobileUnifiedQuickMenu(
    context,
    anchor: origin & box.size,
    group: group,
    availabilityFor: availabilityFor,
    onChanged: onChanged,
    onDeleted: onDeleted,
    isOffline: context.read<OfflineModeProvider?>()?.isOffline ?? false,
    onPlay: () => unawaited(
      openMobileMediaGroup(
        context,
        group: group,
        intent: UnifiedActivationIntent.play,
        availabilityFor: availabilityFor,
        coverage: SourceCoverageState.complete({for (final s in group.sources) s.serverId.value}),
      ),
    ),
  );
}
