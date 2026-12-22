import 'dart:async';
import '../../../media/ids.dart';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../../i18n/strings.g.dart';
import '../../../media/media_hub.dart';
import '../../../media/media_item.dart';
import '../../../media/media_server_client.dart';
import '../../../mixins/item_updatable.dart';
import '../../../mixins/watch_state_aware.dart';
import '../../../providers/continue_watching_hidden_provider.dart';
import '../../../services/settings_service.dart';
import '../../../utils/debouncer.dart';
import '../../../utils/global_key_utils.dart';
import '../../../theme/mono_tokens.dart';
import '../../../utils/layout_constants.dart';
import '../../../utils/platform_detector.dart';
import '../../../utils/provider_extensions.dart';
import '../../../utils/watch_state_notifier.dart';
import '../../../widgets/hub_section.dart';
import '../../../widgets/settings_builder.dart';
import '../../../widgets/tv/tv_page_chip_bar.dart';
import '../../../widgets/tv_browse_rail.dart';
import '../../../widgets/library_header_bar.dart';
import '../../../widgets/tv_spotlight_background.dart';
import '../../main_screen.dart';
import 'base_library_tab.dart';
import '../../../widgets/scroll_crown/scroll_crown.dart';

/// Recommended tab for library screen
/// Shows library-specific hubs and recommendations, including dedicated Continue Watching
class LibraryRecommendedTab extends BaseLibraryTab<MediaHub> {
  final VoidCallback? onNavigateToChrome;

  /// Whether the TV library chooser (`TvPageChipBar`) is riding above the tab
  /// line right now. That row only exists when there is more than one visible
  /// library (`tvLibraryChooserVisible`) and adds its own scaled height on top
  /// of the fixed [LibraryHeaderMetrics.totalHeight], so the hero has to clear
  /// it too or its title draws under the tab line (LIB5).
  final bool showTvChooser;

  const LibraryRecommendedTab({
    super.key,
    required super.library,
    super.onDataLoaded,
    super.isActive,
    super.suppressAutoFocus,
    super.onBack,
    this.onNavigateToChrome,
    this.showTvChooser = false,
  });

  @override
  State<LibraryRecommendedTab> createState() => _LibraryRecommendedTabState();
}

class _LibraryRecommendedTabState extends BaseLibraryTabState<MediaHub, LibraryRecommendedTab>
    with ItemUpdatable, WatchStateAware {
  /// GlobalKeys for each hub section to enable vertical navigation
  final List<GlobalKey<HubSectionState>> _hubKeys = [];
  final _tvBrowseRailKey = GlobalKey<TvBrowseRailState>();
  // ValueNotifier (not setState) so a spotlight swap rebuilds only the
  // TvSpotlightBackground subtree, never the rail/rows.
  final ValueNotifier<MediaItem?> _spotlightItem = ValueNotifier(null);
  // Settle delay so d-pad scrubbing across a row doesn't fetch/decode a
  // full-screen backdrop for every intermediate item.
  final Debouncer _spotlightDebouncer = Debouncer(const Duration(milliseconds: 150));

  MediaItem? get _defaultSpotlightItem {
    for (final hub in items) {
      if (hub.items.isNotEmpty) return hub.items.first;
    }
    return null;
  }

  MediaItem? get _effectiveSpotlightItem {
    final current = _spotlightItem.value;
    if (current == null) return _defaultSpotlightItem;
    for (final hub in items) {
      if (hub.items.any((item) => item.globalKey == current.globalKey)) return current;
    }
    return _defaultSpotlightItem;
  }

  void _setSpotlightItem(MediaItem item) {
    // Same-key check lives inside the callback: an A→B→A scrub must cancel
    // the pending B, not early-return and let it fire.
    _spotlightDebouncer.run(() {
      if (!mounted) return;
      if (_spotlightItem.value?.globalKey == item.globalKey) return;
      _spotlightItem.value = item;
    });
  }

  @override
  void dispose() {
    _spotlightDebouncer.dispose();
    _spotlightItem.dispose();
    super.dispose();
  }

  @override
  String? get itemServerId => widget.library.serverId;

  @override
  String? get watchStateServerId => widget.library.serverId;

  @override
  Set<String>? get watchedIds {
    final keys = <String>{};
    for (final hub in items) {
      for (final item in hub.items) {
        keys.add(item.id);
        if (item.parentId != null) keys.add(item.parentId!);
        if (item.grandparentId != null) keys.add(item.grandparentId!);
      }
    }
    return keys;
  }

  @override
  Set<String>? get watchedGlobalKeys {
    final keys = <String>{};
    for (final hub in items) {
      for (final item in hub.items) {
        final serverId = item.serverId ?? widget.library.serverId;
        if (serverId == null) return null;
        keys.add(buildGlobalKey(ServerId(serverId), item.id));
        if (item.parentId != null) keys.add(buildGlobalKey(ServerId(serverId), item.parentId!));
        if (item.grandparentId != null) keys.add(buildGlobalKey(ServerId(serverId), item.grandparentId!));
      }
    }
    return keys;
  }

  @override
  void updateItemInLists(String itemId, MediaItem updatedItem) {
    // Update the item in any hub that contains it. MediaHub items are
    // immutable lists; rebuild the affected hub in-place.
    for (var i = 0; i < items.length; i++) {
      final hub = items[i];
      final itemIndex = hub.items.indexWhere((item) => item.id == itemId);
      if (itemIndex != -1) {
        final newItems = List<MediaItem>.from(hub.items);
        newItems[itemIndex] = updatedItem;
        items[i] = hub.copyWith(items: newItems);
      }
    }
  }

  @override
  void onWatchStateChanged(WatchStateEvent event) {
    if (event.changeType == WatchStateChangeType.progressUpdate || event.moreToCome) return;

    if (event.changeType == WatchStateChangeType.removedFromContinueWatching) {
      _removeContinueWatchingItem(event.itemId);
      unawaited(loadItems());
      return;
    }

    final affectedIds = {event.itemId, ...event.parentChain};
    final refreshIds = <String>{};
    for (final hub in items) {
      for (final item in hub.items) {
        if (affectedIds.contains(item.id)) {
          refreshIds.add(item.id);
        }
      }
    }
    for (final itemId in refreshIds) {
      unawaited(updateItem(itemId));
    }
  }

  void _removeContinueWatchingItem(String itemId) {
    setState(() {
      for (var i = 0; i < items.length; i++) {
        final hub = items[i];
        if (!_isContinueWatchingHub(hub)) continue;
        final newItems = hub.items.where((item) => item.id != itemId).toList();
        if (newItems.length != hub.items.length) {
          items[i] = hub.copyWith(items: newItems, size: newItems.length);
        }
      }
    });
  }

  @override
  IconData get emptyIcon => Symbols.recommend_rounded;

  @override
  String get emptyMessage => t.libraries.noRecommendations;

  @override
  String get errorContext => t.libraries.tabs.recommended;

  /// Detects Continue Watching hubs by hub identifier.
  /// Section-specific CW hubs use identifiers like "movie.inprogress.1".
  static bool _isContinueWatchingHub(MediaHub hub) => hub.isContinueWatchingHub;

  static bool _usesContinueWatchingAction(MediaHub hub) => hub.usesContinueWatchingAction;

  /// A library's own Continue Watching row fetches straight from its server,
  /// so a title hidden on this device (DEC-144 fase 3) is taken out here; the
  /// Home row gets the same filter from `DiscoverProvider`.
  static MediaHub _withoutHidden(BuildContext context, MediaHub hub) {
    if (!hub.isContinueWatchingHub) return hub;
    final hidden = context.watch<ContinueWatchingHiddenProvider?>()?.keys ?? const <String>{};
    if (hidden.isEmpty) return hub;
    return hub.copyWith(
      items: [
        for (final item in hub.items)
          if (!hidden.contains(item.globalKey)) item,
      ],
    );
  }

  @override
  Future<List<MediaHub>> loadData() async {
    // Clear hub keys before loading new hubs to prevent stale references
    _hubKeys.clear();

    // Backend-aware fetch: Plex hits /hubs/sections, Jellyfin synthesises
    // Continue Watching + Next Up + Recently Added.
    final client = context.tryGetMediaClientForServer(serverIdOrNull(widget.library.serverId));
    final hubs = client == null
        ? <MediaHub>[]
        : List.of(
            await client.fetchLibraryHubs(
              widget.library.id,
              libraryName: widget.library.title,
              limit: defaultHubPreviewLimit,
              libraryKind: widget.library.kind,
            ),
          );

    // Continue Watching belongs to the home screen. Repeating it per library
    // pushed the library's own recommendations down a row and ate the space
    // the hero could use.
    hubs.removeWhere(_isContinueWatchingHub);

    return hubs;
  }

  /// Ensure we have enough GlobalKeys for all hubs
  void _ensureHubKeys(int count) {
    while (_hubKeys.length < count) {
      _hubKeys.add(GlobalKey<HubSectionState>());
    }
  }

  /// Handle vertical navigation between hubs
  bool _handleVerticalNavigation(int hubIndex, bool isUp) {
    final targetIndex = isUp ? hubIndex - 1 : hubIndex + 1;

    // Check if target is valid
    if (targetIndex < 0) {
      // At top boundary - return false to allow onNavigateUp to handle it
      return false;
    }

    if (targetIndex >= _hubKeys.length) {
      // At bottom boundary, block navigation
      return true;
    }

    // Navigate to target hub with column memory
    final targetState = _hubKeys[targetIndex].currentState;
    if (targetState != null) {
      targetState.requestFocusFromMemory();
      return true;
    }

    return false;
  }

  /// Focus the first item in the first hub (for tab activation)
  @override
  void focusFirstItem() {
    if (PlatformDetector.isTV()) {
      final rail = _tvBrowseRailKey.currentState;
      if (rail != null) {
        rail.requestFocus();
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final rail = _tvBrowseRailKey.currentState;
        if (rail != null) {
          rail.requestFocus();
        } else {
          focusEmptyState();
        }
      });
      return;
    }
    if (_hubKeys.isNotEmpty && items.isNotEmpty) {
      _hubKeys.first.currentState?.requestFocusAt(0);
    }
  }

  /// Navigate focus to the sidebar
  void _navigateToSidebar() {
    MainScreenFocusScope.of(context, listen: false)?.focusSidebar();
  }

  // Extra top padding for focus decoration (scale + border extends beyond item bounds)
  static const double _focusDecorationPadding = 8.0;

  @override
  Widget buildContent(List<MediaHub> items) {
    _ensureHubKeys(items.length);

    if (PlatformDetector.isTV()) {
      return SettingsBuilder(
        prefs: const [SettingsService.hideSpoilers, SettingsService.libraryDensity, SettingsService.episodePosterMode],
        builder: (context) => _buildTvContent(items),
      );
    }

    return ScrollCrown(
      topInset: kToolbarHeight,
      child: CustomScrollView(
        // Allow focus decoration to render outside scroll bounds
        clipBehavior: Clip.none,
        slivers: [
          SliverOverlapInjector(handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(0, _focusDecorationPadding, 0, 8),
            sliver: SliverList.builder(
              itemCount: items.length,
              itemBuilder: (context, index) {
                final hub = _withoutHidden(context, items[index]);
                final isContinueWatching = _isContinueWatchingHub(hub);
                final usesContinueWatchingAction = _usesContinueWatchingAction(hub);

                return HubSection(
                  key: index < _hubKeys.length ? _hubKeys[index] : null,
                  hub: hub,
                  icon: _getHubIcon(hub),
                  isInContinueWatching: isContinueWatching,
                  usesContinueWatchingAction: usesContinueWatchingAction,
                  onRefresh: updateItem,
                  onRemoveFromContinueWatching: isContinueWatching ? _refreshContinueWatching : null,
                  onVerticalNavigation: (isUp) => _handleVerticalNavigation(index, isUp),
                  onBack: widget.onBack,
                  onNavigateUp: index == 0 ? widget.onBack : null,
                  onNavigateToSidebar: _navigateToSidebar,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTvContent(List<MediaHub> items) {
    final tvHubs = items.map((hub) => _withoutHidden(context, hub)).where((hub) => hub.items.isNotEmpty).toList();
    final size = MediaQuery.sizeOf(context);
    final theme = Theme.of(context);
    final svc = SettingsService.instance;
    final scale = TvLayoutConstants.scaleOf(context);
    // Only layout-aspect (flip-stable) scope values may be read here: an
    // offset-aspect read at this level would rebuild the whole screen on
    // every sidebar focus flip. Offset values are read in small Builders
    // around the widgets that position against them.
    final railSize = MainScreenFocusScope.foregroundSizeOf(context);
    final fullBleedWidth = MainScreenFocusScope.fullBleedWidthOf(context);
    final railHeight = tvHubs.isEmpty
        ? 0.0
        : TvBrowseRailLayout.estimateHeight(
            size: railSize,
            hubs: tvHubs,
            density: svc.read(SettingsService.libraryDensity),
            episodePosterMode: svc.read(SettingsService.episodePosterMode),
            fullCardLayout: svc.read(SettingsService.tvFullCardLayout),
            tallPosterScale: TvBrowseRailLayout.compactTallPosterScale,
            scale: scale,
          );
    // The screen draws a page heading above a tab line on this tab too, and
    // that chrome is taller than the toolbar this offset was tuned against, so
    // the hero starts below it instead of under it.
    final proportionalTop = (size.height * 0.075).clamp(64.0 * scale, 120.0 * scale).toDouble();
    // The TV library chooser rides above the tab line whenever there is more
    // than one visible library (`tvLibraryChooserVisible`), which is the
    // common case, and its own height scales with the screen while
    // `LibraryHeaderMetrics.totalHeight` does not. Leaving it out understated
    // the header on any Bibliotheken with more than one library and let the
    // spotlight title draw under the tab line (LIB5).
    final chooserHeight = widget.showTvChooser ? TvPageChipBar.heightFor(context) : 0.0;
    final belowHeader = LibraryHeaderMetrics.totalHeight + chooserHeight + (12 * scale);
    final spotlightTop = proportionalTop > belowHeader ? proportionalTop : belowHeader;
    // The rail here is docked at bottom 0 — unlike the TV home screen, which
    // slides it down to a peek — so it occupies its full height and the hero
    // has to clear all of it. Reserving only the first hub's peek (the home
    // screen's figure) left the summary drawing across that hub's header.
    final desiredSpotlightBottom = TvBrowseRailLayout.heroBottomInsetForDockedRail(
      railHeight: railHeight,
      scale: scale,
      gap: MonoTokens.tvHeroRailGap * scale,
    );
    // Only guard against a negative band. Clamping this down to reserve a
    // minimum info height is what pushed the text back under the rail; a short
    // viewport drops summary lines instead (see [TvSpotlightBackground]).
    final spotlightBottom = desiredSpotlightBottom
        .clamp(0.0, (size.height - spotlightTop).clamp(0.0, double.infinity))
        .toDouble();
    final spotlightLeft = (24 * scale).clamp(18.0, 40.0).toDouble();

    return Material(
      color: theme.scaffoldBackgroundColor,
      child: SizedBox.expand(
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            // The animated -bleed mirrors the content-slide tween in
            // MainScreen, keeping the full-bleed background viewport-pinned
            // while the content box slides during sidebar expansion. The
            // Builder scopes the offset-aspect dependency to this subtree.
            Builder(
              builder: (context) {
                final foregroundLeft = MainScreenFocusScope.foregroundLeftOf(context);
                return SideNavigationBleedBuilder(
                  targetBleed: foregroundLeft,
                  child: ValueListenableBuilder<MediaItem?>(
                    valueListenable: _spotlightItem,
                    builder: (context, _, _) {
                      final spotlight = _effectiveSpotlightItem;
                      final client = context.tryGetMediaClientForServer(
                        serverIdOrNull(spotlight?.serverId ?? widget.library.serverId),
                      );
                      return TvSpotlightBackground(
                        item: spotlight,
                        ambientArtwork: true,
                        client: client,
                        hideSpoilers: svc.read(SettingsService.hideSpoilers),
                        contentTop: spotlightTop,
                        contentBottom: spotlightBottom,
                        contentLeft: spotlightLeft + foregroundLeft,
                        compact: true,
                        showPrimaryAction: false,
                        // The band between the header and the docked rail is
                        // fixed, so the summary sheds lines to fit rather than
                        // letting the whole block scale down with the title.
                        constrainInfoToAvailableHeight: true,
                      );
                    },
                  ),
                  builder: (context, animatedBleed, child) =>
                      Positioned(top: 0, bottom: 0, left: -animatedBleed, width: fullBleedWidth, child: child!),
                );
              },
            ),
            if (tvHubs.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: TvBrowseRail(
                  key: _tvBrowseRailKey,
                  hubs: tvHubs,
                  iconForHub: (hub, _) => _getHubIcon(hub),
                  onFocusedItemChanged: _setSpotlightItem,
                  onRefresh: updateItem,
                  onRemoveFromContinueWatching: _refreshContinueWatching,
                  isContinueWatchingHub: _isContinueWatchingHub,
                  usesContinueWatchingAction: _usesContinueWatchingAction,
                  onNavigateUp: widget.onNavigateToChrome ?? widget.onBack,
                  onNavigateToSidebar: _navigateToSidebar,
                  onBack: widget.onBack,
                  tallPosterScale: TvBrowseRailLayout.compactTallPosterScale,
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Refresh the Continue Watching section
  void _refreshContinueWatching() {
    // Reload all data to refresh the continue watching section
    loadItems();
  }

  IconData _getHubIcon(MediaHub hub) {
    final title = hub.title.toLowerCase();
    if (title.contains('continue watching') || title.contains('on deck')) {
      return Symbols.play_circle_rounded;
    } else if (title.contains('recently') || title.contains('new')) {
      return Symbols.fiber_new_rounded;
    } else if (title.contains('popular') || title.contains('trending')) {
      return Symbols.trending_up_rounded;
    } else if (title.contains('top') || title.contains('rated')) {
      return Symbols.star_rounded;
    } else if (title.contains('recommended')) {
      return Symbols.thumb_up_rounded;
    } else if (title.contains('unwatched')) {
      return Symbols.visibility_off_rounded;
    } else if (title.contains('genre')) {
      return Symbols.category_rounded;
    }
    return Symbols.movie_rounded;
  }
}
