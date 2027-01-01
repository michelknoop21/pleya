/// The full Verder kijken overview on TV (mockup 38 D, DEC-144 fase 2): the
/// page title with the real count, then the four fixed sections as stacked
/// bands, each a `TvSectionHeader` with its count over a `TvCatalogCardRail`
/// of unified cards. D-pad UP and DOWN move between bands keeping the column,
/// exactly as `TvSearchView` does; LEFT off the first column goes to the
/// top navigation; Menu pops the route.
///
/// Everything here is read from `TvHomeProjectionProvider.continueWatchingAll`,
/// the same projection the Home row is a prefix of, so a title that is one
/// card on Home is one card here.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../automation/automation_ids.dart';
import '../../automation/automation_node.dart';
import '../../focus/lost_focus.dart';
import '../../i18n/strings.g.dart';
import '../../media/ids.dart';
import '../../media/media_server_client.dart';
import '../../media/unified/unified_media_group.dart';
import '../../navigation/main_screen_scope.dart';
import '../../navigation/tv/tv_navigation_coordinator.dart';
import '../../providers/continue_watching_hidden_provider.dart';
import '../../providers/multi_server_provider.dart';
import '../../providers/tv_home_projection_provider.dart';
import '../../providers/watch_state_store.dart';
import '../../theme/mono_tokens.dart';
import '../../utils/continue_watching_order.dart';
import '../../utils/continue_watching_sections.dart';
import '../../utils/layout_constants.dart';
import '../../widgets/continue_watching_hidden_items.dart';
import '../../widgets/tv/tv_catalog_card_rail.dart';
import '../../widgets/tv/tv_catalog_header_bar.dart';
import '../../widgets/tv/tv_catalog_selection_tags.dart';
import '../../widgets/tv/tv_section_header.dart';
import '../../widgets/tv/tv_unified_layout.dart';
import '../../widgets/tv/tv_continue_watching_card.dart';
import '../../widgets/tv/tv_view_all_action.dart';
import 'tv_discovery_activation_mixin.dart';

const String tvContinueWatchingSurface = 'continueWatchingAll';

class TvContinueWatchingScreen extends StatefulWidget {
  const TvContinueWatchingScreen({super.key});

  @override
  State<TvContinueWatchingScreen> createState() => TvContinueWatchingScreenState();
}

class TvContinueWatchingScreenState extends State<TvContinueWatchingScreen>
    with TvDiscoveryActivationMixin<TvContinueWatchingScreen>
    implements TvFocusRestoreHost {
  final _railKeys = <ContinueWatchingSection, GlobalKey<TvCatalogCardRailState>>{};
  List<(ContinueWatchingSection, List<UnifiedMediaGroup>)> _sections = const [];
  final _hiddenFocus = FocusNode(debugLabel: 'TvContinueWatchingHidden');
  bool _hasHiddenEntry = false;

  /// Per card that left the page: the band it stood in and the cards of that
  /// band then, which is what "the next card" is measured from.
  final _goneFrom = <String, (ContinueWatchingSection, List<String>)>{};

  @override
  void dispose() {
    _hiddenFocus.dispose();
    super.dispose();
  }

  GlobalKey<TvCatalogCardRailState> _railKeyFor(ContinueWatchingSection s) =>
      _railKeys.putIfAbsent(s, () => GlobalKey<TvCatalogCardRailState>(debugLabel: 'TvContinueWatchingBand($s)'));

  void _focusBand(int index, int column) {
    if (index < 0 || index >= _sections.length) return;
    _railKeyFor(_sections[index].$1).currentState?.focusColumn(column);
  }

  /// Takes over the bands of this build. A band that leaves with the remote on
  /// it takes the focus with it, so the remote moves to what is nearest.
  void _layOut(List<(ContinueWatchingSection, List<UnifiedMediaGroup>)> next) {
    final live = {
      for (final (_, groups) in next)
        for (final group in groups) group.groupId,
    };
    _goneFrom.removeWhere((id, _) => live.contains(id));
    String? lost;
    for (final (section, groups) in _sections) {
      final ids = [for (final group in groups) group.groupId];
      for (final id in ids) {
        if (!live.contains(id)) _goneFrom[id] = (section, ids);
      }
      if (next.every((band) => band.$1 != section)) lost ??= _railKeyFor(section).currentState?.cardUnderRemote;
    }
    _sections = next;
    if (lost case final id?) rescueLostFocus(this, () => _focusNear(id));
  }

  /// [groupId] itself, the card it went into, the next card of its band, the
  /// nearest band, and with no card left the hidden titles or the navigation.
  void _focusNear(String groupId) {
    if (restoreTvFocus(TvFocusRestoreTarget(itemId: groupId))) return;
    if (_hasHiddenEntry) {
      _hiddenFocus.requestFocus();
    } else {
      MainScreenFocusScope.of(context, listen: false)?.focusSidebar();
    }
  }

  bool _focusCard(String groupId) {
    for (final (section, groups) in _sections) {
      if (groups.any((g) => g.groupId == groupId)) {
        return _railKeyFor(section).currentState?.focusItem(groupId) ?? false;
      }
    }
    return false;
  }

  /// Outward from the place the card had, forward first: the same tie-break as
  /// the rail's own.
  bool _focusNeighbourOf(String groupId) {
    final from = _goneFrom[groupId];
    if (from == null) return false;
    final (section, band) = from;
    final at = band.indexOf(groupId);
    for (final id in [...band.skip(at + 1), ...band.take(at).toList().reversed]) {
      if (_focusCard(id)) return true;
    }
    final after = _sections.where((s) => s.$1.index > section.index);
    final before = _sections.where((s) => s.$1.index < section.index).toList().reversed;
    for (final (near, _) in [...after, ...before]) {
      if (_railKeyFor(near).currentState?.focusRail() ?? false) return true;
    }
    return false;
  }

  ContinueWatchingSection? _sectionOf(String groupId) =>
      _sections.where((band) => band.$2.any((g) => g.groupId == groupId)).firstOrNull?.$1;

  /// Opens the player or the menu from [group]. Its card can leave its band
  /// meanwhile: off the page (watched to the end, hidden), or into another band,
  /// because watching a title is what files it under Films or Series hervatten.
  /// The remote follows the title there.
  Future<void> _openFromCard(UnifiedMediaGroup group, Future<void> Function() open) {
    final from = _sectionOf(group.groupId);
    return rescueAfterReturn(
      this,
      open: open,
      gone: () => _sectionOf(group.groupId) != from,
      move: () => _focusNear(group.groupId),
    );
  }

  /// Back from a detail page, the player or the menu lands on the card, or on
  /// what is nearest when it is gone.
  @override
  bool restoreTvFocus(TvFocusRestoreTarget target) {
    if (_focusCard(target.itemId)) return true;
    // The card went into another one while the page was open.
    final successor = context.read<TvHomeProjectionProvider>().continueWatchingSuccessorOf(target.itemId);
    if (successor != null && _focusCard(successor)) return true;
    // Or it is gone: the page still has cards, and one of them takes the ring.
    if (_focusNeighbourOf(target.itemId)) return true;
    return _sections.isNotEmpty && (_railKeyFor(_sections.first.$1).currentState?.focusRail() ?? false);
  }

  @override
  Widget build(BuildContext context) {
    final projection = context.watch<TvHomeProjectionProvider>();
    final groups = projection.continueWatchingAll?.groups ?? const <UnifiedMediaGroup>[];
    _layOut(continueWatchingSections(groups, itemOf: continueWatchingItemOf));

    final hiddenCount = context.watch<ContinueWatchingHiddenProvider?>()?.count ?? 0;
    _hasHiddenEntry = hiddenCount > 0;
    final tk = tokens(context);
    final scale = TvLayoutConstants.scaleOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final geometry = TvCatalogGrid.forWidth(width, scale: scale);
    final headingInset = geometry.inset + TvCatalogLayout.cardContentInset(scale);

    return AutomationNode(
      id: AutomationIds.tvContinueWatchingAll,
      role: 'screen',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The same page chrome as the watchlist and the catalog: title left,
          // the real count as a muted tag beside it.
          TvCatalogHeaderBar(
            title: t.discover.continueWatching,
            tags: [TvCatalogSelectionTag('${groups.length}', muted: true)],
          ),
          Expanded(
            child: groups.isEmpty && hiddenCount == 0
                ? Center(
                    child: Text(t.discover.noContentAvailable, style: TextStyle(color: tk.textMuted)),
                  )
                : SingleChildScrollView(
                    padding: EdgeInsets.only(
                      top: TvCatalogLayout.cardFocusRingGap * scale,
                      bottom: geometry.bottomSafeMargin,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < _sections.length; i++) ...[
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              headingInset,
                              TvCatalogLayout.headerContentGap * scale,
                              headingInset,
                              0,
                            ),
                            child: TvSectionHeader(
                              title: continueWatchingSectionTitle(_sections[i].$1),
                              count: _sections[i].$2.length,
                            ),
                          ),
                          _band(scale, i),
                        ],
                        // Mockup 38 D: the way back for a title hidden on this
                        // device, DOWN off the last band.
                        if (hiddenCount > 0)
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              headingInset,
                              TvCatalogLayout.headerContentGap * scale,
                              headingInset,
                              0,
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: TvViewAllAction(
                                label: continueWatchingHiddenLabel(hiddenCount),
                                semanticLabel: continueWatchingHiddenLabel(hiddenCount),
                                focusNode: _hiddenFocus,
                                onSelect: _openHiddenItems,
                                onNavigateUp: _sections.isEmpty
                                    ? null
                                    : () => _railKeyFor(_sections.last.$1).currentState?.focusRail(),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  /// Restoring the last hidden title removes the very action the panel would
  /// hand the focus back to, so the remote goes to the last band instead.
  Future<void> _openHiddenItems() async {
    await showContinueWatchingHiddenItems(context);
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _hasHiddenEntry || _sections.isEmpty) return;
      _railKeyFor(_sections.last.$1).currentState?.focusRail();
    });
  }

  MediaServerClient? _clientFor(String serverId) =>
      context.read<MultiServerProvider>().serverManager.getClient(ServerId(serverId));

  Widget _band(double scale, int index) {
    final (section, groups) = _sections[index];
    final dim = section == ContinueWatchingSection.stale;
    return AutomationNode(
      id: AutomationIds.tvCatalogGrid,
      instance: '$tvContinueWatchingSurface.${section.name}',
      role: 'rail',
      child: TvCatalogCardRail(
        key: _railKeyFor(section),
        itemIds: [for (final g in groups) g.groupId],
        cardHeight: (cardWidth) => TvCatalogLayout.wideCardHeight(cardWidth, scale),
        cardWidthFactor: 1.3,
        hasMore: false,
        isLoadingMore: false,
        onLoadMore: () {},
        nodeDebugLabel: 'TvContinueWatchingCard(${section.name})',
        onFocusedCardLeft: _focusCard,
        onExitUp: index == 0 ? null : (column) => _focusBand(index - 1, column),
        onExitDown: index == _sections.length - 1
            ? (_hasHiddenEntry ? (_) => _hiddenFocus.requestFocus() : null)
            : (column) => _focusBand(index + 1, column),
        itemBuilder: (_, cell) => Builder(
          builder: (context) {
            final group = context.withFreshWatchStateGroup(groups[cell.index]);
            return AutomationNode(
              id: AutomationIds.tvCatalogGridItem,
              instance: '$tvContinueWatchingSurface.${section.name}.${cell.index}',
              role: 'grid.item',
              focusNode: cell.focusNode,
              child: Opacity(
                // Eerder begonnen is less prominent, not unreadable: the still
                // dims, the text does not (Michel, 4 oktober 2026).
                opacity: dim ? 0.85 : 1,
                child: TvContinueWatchingCard(
                  group: group,
                  width: cell.width,
                  clientFor: _clientFor,
                  focusNode: cell.focusNode,
                  onSelect: () => _openFromCard(
                    group,
                    () => activateContinueWatchingGroup(group, containerId: tvContinueWatchingSurface),
                  ),
                  onContextMenu: () => _openFromCard(
                    group,
                    () => openDiscoveryContextMenu(
                      group,
                      isInContinueWatching: true,
                      containerId: tvContinueWatchingSurface,
                    ),
                  ),
                  onFocusChange: cell.onFocusChange,
                  onNavigateUp: cell.onNavigateUp,
                  onNavigateDown: cell.onNavigateDown,
                  onNavigateLeft: cell.onNavigateLeft,
                  onNavigateRight: cell.onNavigateRight,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
