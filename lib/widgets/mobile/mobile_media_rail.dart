/// One horizontal row of [MobileMediaCard]s under a title, for
/// `MobileHomeScreen` and the fase-2 landings. iOS Unified 2026 fase 1,
/// `docs/ios-unified-2026-fase1-plan.md` stap 4.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../automation/automation_ids.dart';
import '../../automation/automation_node.dart';
import '../../i18n/strings.g.dart';
import '../../media/unified/unified_media_group.dart';
import '../../media/unified/unified_media_hub.dart';
import '../../providers/home_extra_rows_provider.dart';
import '../../providers/multi_server_provider.dart';
import '../../providers/offline_mode_provider.dart';
import '../../providers/watch_state_store.dart';
import '../../screens/tv/tv_unified_activation.dart';
import '../../theme/mono_tokens.dart';
import '../media_card_grid_layout.dart';
import 'mobile_media_card.dart';
import 'mobile_unified_context_menu.dart';

/// Card width so 3.3 cards sit in a 393pt-wide phone viewport (mockup 01):
/// inset 16 either side, gutter 12 between cards.
const double mobileRailCardWidth = 118;

/// Verder-kijken card width. Not northstar-pinned the way
/// [mobileRailCardWidth] is (H's "Verder kijken als 16:9-kaarten" has no
/// mockup with a measured card size) — chosen so roughly two cards show at
/// once, the usual continue-watching density.
const double mobileRailWideCardWidth = 220;

const double mobileRailGutter = 12;
const double mobileRailInset = 16;

/// The rail title's style, shared with `MobileHomeScreen._firstRailHeight`
/// so the reserved space and the drawn text measure the same font.
const TextStyle mobileRailTitleStyle = TextStyle(fontSize: 20, fontWeight: FontWeight.w700);

/// The gap between the title row and the card row below it.
const double mobileRailTitleGap = 8;

/// Height of a rail's card row for [shape]: the artwork at its own aspect
/// ratio plus the caption block `MediaCardGridLayout.textExtentFor` reserves.
/// Shared between [MobileMediaRail]'s own card row and
/// `MobileHomeScreen._firstRailHeight` so the two can never compute two
/// different heights for the same shape.
double mobileRailCardRowHeight(BuildContext context, MobileCardShape shape) {
  final cardWidth = shape == MobileCardShape.wide ? mobileRailWideCardWidth : mobileRailCardWidth;
  final aspect = shape == MobileCardShape.wide ? 16 / 9 : 2 / 3;
  return cardWidth / aspect + MediaCardGridLayout.textExtentFor(context);
}

/// Height of the rail's title row: one line of [mobileRailTitleStyle].
///
/// Merged with the ambient [DefaultTextStyle] so this matches what the real
/// [Text] below actually renders: a bare [TextPainter] built from
/// [mobileRailTitleStyle] alone (which sets no `fontFamily`) falls back to
/// Flutter's default font instead of the theme's `Inter`, and that font
/// mismatch was silently producing a ~9pt gap between this estimate and the
/// rail's real rendered height.
double mobileRailTitleRowHeight(BuildContext context) {
  final style = DefaultTextStyle.of(context).style.merge(mobileRailTitleStyle);
  final painter = TextPainter(
    text: TextSpan(text: 'M', style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  return painter.height;
}

/// Total rendered height of a [MobileMediaRail] for [shape]: the title row,
/// the gap beneath it, and the card row. The one number `MobileHomeScreen`
/// budgets the hero against, so it can never drift from what this widget
/// actually draws.
double mobileRailHeight(BuildContext context, MobileCardShape shape) =>
    mobileRailTitleRowHeight(context) + mobileRailTitleGap + mobileRailCardRowHeight(context, shape);

class MobileMediaRail extends StatelessWidget {
  final UnifiedMediaHub hub;
  final int railIndex;
  final MobileCardShape shape;
  final VoidCallback? onViewAll;

  /// Long press on the title row: the quick menu of Home aanpassen (HOME-R1).
  /// Null on rows that cannot be arranged (Verder kijken, the landings).
  final VoidCallback? onHeaderLongPress;

  /// Beside the title (`Verder kijken · 23`): the real size of the list behind
  /// the rail, after merging, deduplicating and hiding. Null leaves it off.
  final int? count;
  final void Function(UnifiedMediaGroup group)? onCardTap;

  /// Continue Watching's rows offer "Remove from Continue Watching" in the
  /// long-press menu; other rails do not.
  final bool isContinueWatching;

  /// Automation ids for this rail, defaulting to Home's.
  ///
  /// The landings pass their own, for the reason `MobilePageHeader.automationId`
  /// spells out: Home, Series and Films live in one `IndexedStack` at the same
  /// time, so `home.rail[0]` would name three different rows at once.
  final String automationId;
  final String itemAutomationId;

  /// Prefix in front of the row index, so two surfaces sharing an id set stay
  /// apart: `landing.rail[series.0]` next to `landing.rail[movies.0]`.
  final String? instancePrefix;

  const MobileMediaRail({
    super.key,
    required this.hub,
    required this.railIndex,
    this.shape = MobileCardShape.portrait,
    this.onViewAll,
    this.onHeaderLongPress,
    this.count,
    this.onCardTap,
    this.isContinueWatching = false,
    this.automationId = AutomationIds.homeRail,
    this.itemAutomationId = AutomationIds.homeRailItem,
    this.instancePrefix,
  });

  /// `<railIndex>` on Home, `<prefix>.<railIndex>` on a landing.
  String get _railInstance => instancePrefix == null ? '$railIndex' : '$instancePrefix.$railIndex';

  @override
  Widget build(BuildContext context) {
    final cardWidth = shape == MobileCardShape.wide ? mobileRailWideCardWidth : mobileRailCardWidth;
    final cardHeight = mobileRailCardRowHeight(context, shape);

    return AutomationNode(
      id: automationId,
      instance: _railInstance,
      role: 'rail',
      child: Column(
        crossAxisAlignment: .start,
        children: [
          AutomationNode(
            id: AutomationIds.homeRailHeader,
            instance: _railInstance,
            role: 'region',
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onLongPress: onHeaderLongPress,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: mobileRailInset),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              hub.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: mobileRailTitleStyle,
                            ),
                          ),
                          if (count != null)
                            Text(
                              ' · $count',
                              style: mobileRailTitleStyle.copyWith(
                                color: tokens(context).textMuted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (onViewAll != null)
                      TextButton(
                        onPressed: onViewAll,
                        // Compact: the title row is budgeted at one line of
                        // [mobileRailTitleStyle] (`mobileRailHeight`), and a
                        // default 48pt button would push the rail below the fold.
                        style: TextButton.styleFrom(
                          minimumSize: Size.zero,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ),
                        child: Text(
                          t.common.viewAll,
                          style: TextStyle(color: tokens(context).textMuted, fontWeight: FontWeight.w600),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: mobileRailTitleGap),
          SizedBox(
            height: cardHeight,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: mobileRailInset),
              itemCount: hub.groups.length,
              itemBuilder: (context, index) {
                final group = hub.groups[index];
                return Padding(
                  padding: EdgeInsets.only(right: index == hub.groups.length - 1 ? 0 : mobileRailGutter),
                  child: AutomationNode(
                    id: itemAutomationId,
                    instance: '$_railInstance.$index',
                    role: 'grid.item',
                    state: () => {'item_id': group.representativeSource.item.id},
                    child: _RailCardCell(
                      group: group,
                      shape: shape,
                      width: cardWidth,
                      isContinueWatching: isContinueWatching,
                      onTap: onCardTap,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// One rail cell: tap opens detail on the group's representative source (a
/// read); long-press opens the unified, group-aware menu (I5, mockup 09) via
/// [showMobileUnifiedContextMenu] — markeer bekeken/onbekeken now reaches
/// every membership of [group], not just the representative one.
class _RailCardCell extends StatefulWidget {
  final UnifiedMediaGroup group;
  final MobileCardShape shape;
  final double width;
  final bool isContinueWatching;
  final ValueChanged<UnifiedMediaGroup>? onTap;

  const _RailCardCell({
    required this.group,
    required this.shape,
    required this.width,
    required this.isContinueWatching,
    required this.onTap,
  });

  @override
  State<_RailCardCell> createState() => _RailCardCellState();
}

class _RailCardCellState extends State<_RailCardCell> {
  @override
  Widget build(BuildContext context) {
    final group = context.withFreshWatchStateGroup(widget.group);
    return MobileMediaCard(
      group: group,
      shape: widget.shape,
      width: widget.width,
      onTap: widget.onTap == null ? null : () => widget.onTap!(group),
      onLongPress: () => unawaited(_showContextMenu(context, group)),
      isInContinueWatching: widget.isContinueWatching,
    );
  }

  Future<void> _showContextMenu(BuildContext context, UnifiedMediaGroup group) async {
    // No menu on a Nu op tv card: every action in it is about a library title.
    if (context.read<HomeExtraRowsProvider?>()?.isLiveTv(group) ?? false) return;
    final manager = context.read<MultiServerProvider>().serverManager;
    final health = unifiedServerHealth(
      isOnline: manager.isServerOnline,
      authErrorServerIds: manager.authErrorServerIds,
    );
    await showMobileUnifiedContextMenu(
      context,
      group: group,
      availabilityFor: (source) => unifiedSourceAvailability(source, health),
      isInContinueWatching: widget.isContinueWatching,
      isOffline: context.read<OfflineModeProvider?>()?.isOffline ?? false,
    );
  }
}
