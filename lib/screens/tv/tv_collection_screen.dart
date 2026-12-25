/// MOC-24 (PB-13): the TV-native collection surface (mockup 24).
///
/// Presentational only — see `collection_detail_screen.dart` for the state
/// this renders (pagination, play/shuffle/delete) and for why the split
/// mirrors `MediaDetailScreen._buildTvDetailScreen` on the shared movie/show
/// screen: one owner of the data and the actions, a separate TV render tree
/// on top of it.
///
/// ## What the mockup shows that this deliberately does not build
///
/// * **"Vanaf het begin" (restart) and a standalone watched toggle.** Neither
///   exists as functionality anywhere in the app today, on any platform, and
///   PB-13's contract text only requires what already exists: Afspelen,
///   Willekeurig, verwijderen, item verwijderen, laden/fout/opnieuw proberen,
///   de lege staat, paginering. Downloading joins them on Android TV, and the
///   title menu on both TVs (DEC-230).
/// * **The sort chips ("Collectievolgorde", "Jaar", "Titel").**
///   `MediaServerClient.fetchCollectionPage` has no sort parameter on either
///   backend — adding one is a separate, larger piece of work, not the
///   composition this item owns.
/// * **The aggregate runtime and year-range line** ("5u 21m · 2021 tot
///   2024"). Correct only once every item is loaded, which a paginated
///   collection does not guarantee; the loaded-count line
///   (`t.unifiedCatalog.titleCount`) is the honest substitute.
/// * **Missing titles / the "not yet on your servers" request card.** PB-13's
///   own text scopes this out until the backend delivers a real metadata
///   identity for a missing member.
library;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../i18n/strings.g.dart';
import '../../focus/focusable_action_bar.dart';
import '../../media/media_item.dart';
import '../../media/media_kind.dart';
import '../../media/media_server_client.dart';
import '../../navigation/main_screen_scope.dart';
import '../../providers/watch_state_store.dart';
import '../../theme/mono_tokens.dart';
import '../../utils/layout_constants.dart';
import '../../widgets/media_context_menu.dart';
import '../../widgets/tv/tv_catalog_card_grid.dart';
import '../../widgets/tv/tv_catalog_empty_state.dart';
import '../../widgets/tv/tv_catalog_skeleton_grid.dart';
import '../../widgets/tv/tv_collection_item_card.dart';
import '../../widgets/tv/tv_hero_artwork.dart';
import '../../widgets/tv/tv_panel_primitives.dart';
import '../../widgets/tv/tv_unified_layout.dart';

class TvCollectionScreen extends StatefulWidget {
  const TvCollectionScreen({
    super.key,
    required this.collection,
    required this.items,
    required this.totalSize,
    required this.isLoading,
    required this.isLoadingMore,
    required this.errorMessage,
    required this.client,
    required this.backendLabel,
    required this.onRetry,
    required this.onLoadMore,
    required this.onPlay,
    required this.onShuffle,
    required this.onSelectItem,
    this.onDelete,
    this.downloadActions = const [],
    this.menuCollectionId,
    this.onRemovedItem,
    this.onRefreshItem,
    this.cardExtras,
  });

  final MediaItem collection;

  /// The contiguous loaded prefix, in server order. `PaginatedItemLoader`
  /// only ever fetches sequentially here (see the owner screen), so this is
  /// never sparse.
  final List<MediaItem> items;

  final int totalSize;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;

  /// For signing item artwork. Null renders the placeholder rather than a
  /// broken image.
  final MediaServerClient? client;

  /// "Plex" / "Jellyfin", for the breadcrumb's concrete-source line (PB-13:
  /// no cross-server merge, so the source is always nameable).
  final String backendLabel;

  final VoidCallback onRetry;
  final VoidCallback onLoadMore;
  final VoidCallback onPlay;
  final VoidCallback onShuffle;
  final ValueChanged<MediaItem> onSelectItem;

  /// Delete the collection, and the id that puts "remove from collection" in a
  /// title's menu. Collections are canonical server data: null (no owner
  /// rights) draws neither action.
  final VoidCallback? onDelete;
  final String? menuCollectionId;

  /// The buttons for downloading the collection and its sync rule, drawn
  /// between Willekeurig and Verwijderen. Empty on Apple TV.
  final List<FocusableAction> downloadActions;

  /// A title was taken out of the collection from its menu.
  final ValueChanged<MediaItem>? onRemovedItem;

  /// Reads one title again after its menu changed it.
  final ValueChanged<String>? onRefreshItem;

  final TvCollectionCardExtras? cardExtras;

  /// The header while the remote is in the titles, as a share of the height:
  /// what is left shows a whole card with its title and year on both TV
  /// canvases.
  static const double foldedHeaderFraction = 0.30;

  static const Duration foldDuration = Duration(milliseconds: 260);

  @override
  State<TvCollectionScreen> createState() => TvCollectionScreenState();
}

class TvCollectionScreenState extends State<TvCollectionScreen> {
  final _gridKey = GlobalKey<TvCatalogCardGridState>();
  final FocusNode _playFocusNode = FocusNode(debugLabel: 'tvCollection_play');

  /// Whether the remote was last on a title, which folds the header, or on a
  /// button, which opens it. The title menu and the top bar change nothing.
  bool _inTitles = false;

  void _setInTitles(bool value) {
    if (value != _inTitles) setState(() => _inTitles = value);
  }

  @override
  void dispose() {
    _playFocusNode.dispose();
    super.dispose();
  }

  void _focusTopNavigation() => MainScreenFocusScope.of(context, listen: false)?.focusSidebar();

  void _focusActionRow() => _playFocusNode.requestFocus();

  @override
  Widget build(BuildContext context) {
    final scale = TvLayoutConstants.scaleOf(context);
    final tk = tokens(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final heroHeight = (size.height * 0.62).clamp(280.0 * scale, 720.0 * scale).toDouble();

        final folded = _inTitles;
        final foldedHeight = size.height * TvCollectionScreen.foldedHeaderFraction;
        final shift = heroHeight - foldedHeight;
        final duration = reduceMotion(context, TvCollectionScreen.foldDuration);

        // The page is laid out for the folded header and slides over the
        // difference, so a card never changes size and the grid never scrolls
        // because of the header.
        return Stack(
          children: [
            AnimatedPositioned(
              duration: duration,
              curve: Curves.easeOutCubic,
              top: folded ? -shift : 0,
              left: 0,
              right: 0,
              height: size.height + shift,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: heroHeight,
                    child: Focus(
                      canRequestFocus: false,
                      skipTraversal: true,
                      onFocusChange: (focused) => focused ? _setInTitles(false) : null,
                      child: _CollectionHero(
                        collection: widget.collection,
                        size: Size(size.width, heroHeight),
                        client: widget.client,
                        backendLabel: widget.backendLabel,
                        totalSize: widget.totalSize,
                        scale: scale,
                        folded: folded,
                        duration: duration,
                        playFocusNode: _playFocusNode,
                        actions: [
                          (label: t.common.shuffle, icon: Symbols.shuffle_rounded, onPressed: widget.onShuffle),
                          for (final action in widget.downloadActions)
                            (label: action.tooltip!, icon: action.icon, onPressed: action.onPressed!),
                          if (widget.onDelete case final delete?)
                            (label: t.common.delete, icon: Symbols.delete_rounded, onPressed: delete),
                        ],
                        onPlay: widget.onPlay,
                        onNavigateUp: _focusTopNavigation,
                        onNavigateDown: widget.items.isEmpty ? null : _focusGridEntry,
                      ),
                    ),
                  ),
                  SizedBox(height: 12 * scale),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: TvDiscoveryLayout.pageInset * scale),
                    child: Text(
                      t.collections.inThisCollection,
                      style: TextStyle(fontSize: 20 * scale, fontWeight: FontWeight.w700, color: tk.text),
                    ),
                  ),
                  SizedBox(height: 12 * scale),
                  Expanded(
                    child: widget.items.isEmpty || widget.errorMessage != null
                        // What shows here instead of the titles comes with the
                        // open header, so it fits the room that one leaves.
                        ? Padding(
                            padding: EdgeInsets.only(bottom: shift),
                            child: _buildBody(scale),
                          )
                        : Focus(
                            canRequestFocus: false,
                            skipTraversal: true,
                            onFocusChange: (focused) => focused ? _setInTitles(true) : null,
                            child: _buildBody(scale),
                          ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// DOWN out of the action row: the card the remote was last on, else the
  /// first one. The button claims the key, so nothing else would move it.
  void _focusGridEntry() => _gridKey.currentState?.focusGrid();

  /// Back from the title [itemId]: false when it left the list meanwhile.
  bool focusItem(String itemId) => _gridKey.currentState?.focusItem(itemId) ?? false;

  /// The title that was opened left the list on its own page: the card that
  /// took its place, or the buttons when it was the last one.
  void focusNearRemoved() => widget.items.isEmpty ? _focusActionRow() : _focusGridEntry();

  Widget _buildBody(double scale) {
    if (widget.errorMessage != null) {
      // Shrinks only where large text would push the button off the screen.
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: TvCatalogEmptyState(
          title: t.unifiedCatalog.states.errorTitle,
          body: widget.errorMessage!,
          actionLabel: t.common.retry,
          onAction: widget.onRetry,
        ),
      );
    }

    if (widget.items.isEmpty && widget.isLoading) {
      return const TvCatalogSkeletonGrid();
    }

    if (widget.items.isEmpty) {
      return TvCatalogEmptyState(title: t.collections.empty, body: t.collections.emptyBody);
    }

    return TvCatalogCardGrid(
      key: _gridKey,
      // One whole row at a time under the folded header, at the width two rows
      // would settle on: name and year stand in the same place in every row.
      rowAligned: true,
      fitScale: TvCatalogCardGrid.minFitFraction,
      itemIds: [for (final item in widget.items) item.id],
      cardHeight: (cardWidth) => widget.cardExtras?.imageOnly ?? false
          ? TvCatalogLayout.posterOnlyCardHeight(cardWidth, scale)
          : TvCatalogLayout.cardHeight(cardWidth, scale),
      hasMore: widget.items.length < widget.totalSize,
      isLoadingMore: widget.isLoadingMore,
      onLoadMore: widget.onLoadMore,
      onExitTop: _focusActionRow,
      nodeDebugLabel: 'TvCollectionItem',
      // Room for the last row to stand where the others do.
      footer: SizedBox(height: MediaQuery.sizeOf(context).height / 2),
      itemBuilder: (context, cell) {
        final item = widget.items[cell.index];
        return _CollectionTitle(key: ValueKey(item.id), item: item, cell: cell, screen: widget);
      },
    );
  }
}

/// One title with the app's own title menu on a held Select. The menu decides
/// per source and per platform what it offers.
class _CollectionTitle extends StatefulWidget {
  const _CollectionTitle({super.key, required this.item, required this.cell, required this.screen});

  final MediaItem item;
  final TvCatalogGridCell cell;
  final TvCollectionScreen screen;

  @override
  State<_CollectionTitle> createState() => _CollectionTitleState();
}

class _CollectionTitleState extends State<_CollectionTitle> {
  final _menuKey = GlobalKey<MediaContextMenuState>();

  @override
  Widget build(BuildContext context) {
    // A mark that waits for its server is not in the list yet, so the card
    // reads the session's newest watch state, as its menu does.
    final item = context.withFreshWatchState(widget.item);
    final cell = widget.cell;
    final screen = widget.screen;
    return MediaContextMenu(
      key: _menuKey,
      item: item,
      collectionId: screen.menuCollectionId,
      onRemovedFromCollection: () => screen.onRemovedItem?.call(item),
      onRefresh: screen.onRefreshItem,
      // A collection inside this one was deleted, which announces itself in no
      // other way. Any other title: a delete that left files behind, so it is
      // still there and gets read again.
      onListRefresh: () =>
          item.kind == MediaKind.collection ? screen.onRemovedItem?.call(item) : screen.onRefreshItem?.call(item.id),
      child: TvCollectionItemCard(
        item: item,
        position: cell.index + 1,
        width: cell.width,
        client: screen.client,
        extras: screen.cardExtras,
        onSelect: () => screen.onSelectItem(item),
        onContextMenu: () => _menuKey.currentState?.showContextMenu(context),
        focusNode: cell.focusNode,
        onFocusChange: cell.onFocusChange,
        onNavigateUp: cell.onNavigateUp,
        onNavigateDown: cell.onNavigateDown,
        onNavigateLeft: cell.onNavigateLeft,
        onNavigateRight: cell.onNavigateRight,
      ),
    );
  }
}

typedef _HeroAction = ({String label, IconData icon, VoidCallback onPressed});

/// The backdrop, breadcrumb, title, description and action row — everything
/// above "In deze collectie".
class _CollectionHero extends StatefulWidget {
  const _CollectionHero({
    required this.collection,
    required this.size,
    required this.client,
    required this.backendLabel,
    required this.totalSize,
    required this.scale,
    required this.folded,
    required this.duration,
    required this.playFocusNode,
    required this.actions,
    required this.onPlay,
    required this.onNavigateUp,
    required this.onNavigateDown,
  });

  final MediaItem collection;
  final Size size;
  final MediaServerClient? client;
  final String backendLabel;
  final int totalSize;
  final double scale;

  /// Only the name and the count, on the strip that stays in view. The buttons
  /// stay in the tree, so UP out of the titles still reaches them.
  final bool folded;
  final Duration duration;
  final FocusNode playFocusNode;

  /// The buttons after Afspelen, in the order Right walks them.
  final List<_HeroAction> actions;
  final VoidCallback onPlay;
  final VoidCallback onNavigateUp;
  final VoidCallback? onNavigateDown;

  @override
  State<_CollectionHero> createState() => _CollectionHeroState();
}

class _CollectionHeroState extends State<_CollectionHero> {
  /// By label, so a button that stays keeps its node when another one leaves.
  final _actionNodes = <String, FocusNode>{};

  FocusNode _nodeFor(String label) =>
      _actionNodes.putIfAbsent(label, () => FocusNode(debugLabel: 'tvCollection_$label'));

  @override
  void dispose() {
    for (final node in _actionNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final _CollectionHero(
      :collection,
      :size,
      :client,
      :backendLabel,
      :totalSize,
      :scale,
      :folded,
      :duration,
      :playFocusNode,
      :actions,
      :onPlay,
      :onNavigateUp,
      :onNavigateDown,
    ) = widget;
    final tk = tokens(context);
    final inset = TvDiscoveryLayout.pageInset * scale;
    final genre = (collection.genres ?? const <String>[]).firstOrNull;
    final titleCount = totalSize == 1 ? t.unifiedCatalog.oneTitle : t.unifiedCatalog.titleCount(count: totalSize);
    final breadcrumb = [
      t.collections.collection.toUpperCase(),
      backendLabel,
      if (collection.libraryTitle != null) collection.libraryTitle!,
    ].join('  ·  ');
    final metaLine = [titleCount, ?genre].join('  ·  ');
    final stops = <_HeroAction>[
      (label: t.common.play, icon: Symbols.play_arrow_rounded, onPressed: onPlay),
      ...actions,
    ];
    final nodes = [playFocusNode, for (final action in actions) _nodeFor(action.label)];

    return Stack(
      fit: StackFit.expand,
      children: [
        TvHeroArtwork(item: collection, size: size, client: client),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, tk.bg.withValues(alpha: 0.92)],
              stops: const [0.35, 1.0],
            ),
          ),
        ),
        Positioned(
          left: inset,
          // The buttons get the whole width: with a sync rule there are five.
          right: inset,
          bottom: 28 * scale,
          child: AnimatedOpacity(
            duration: duration,
            // One text goes before the other comes: never both at once.
            curve: folded ? const Interval(0, 0.5) : const Interval(0.5, 1),
            opacity: folded ? 0 : 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: EdgeInsets.only(right: size.width * 0.38 - inset),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Breadcrumb(text: breadcrumb, scale: scale),
                      SizedBox(height: 8 * scale),
                      Text(
                        collection.displayTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 40 * scale, fontWeight: FontWeight.w800, color: tk.text),
                      ),
                      SizedBox(height: 8 * scale),
                      Text(
                        metaLine,
                        style: TextStyle(fontSize: 16 * scale, color: tk.text.withValues(alpha: 0.72)),
                      ),
                      if ((collection.summary ?? '').isNotEmpty) ...[
                        SizedBox(height: 10 * scale),
                        Text(
                          collection.summary!,
                          // Five buttons take two rows, and the name must stay below the bar.
                          maxLines: stops.length > 4 ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15 * scale, height: 1.35, color: tk.text.withValues(alpha: 0.85)),
                        ),
                      ],
                    ],
                  ),
                ),
                SizedBox(height: 20 * scale),
                Wrap(
                  spacing: 12 * scale,
                  runSpacing: 12 * scale,
                  children: [
                    for (var i = 0; i < stops.length; i++)
                      TvPanelButton(
                        scale: scale,
                        label: stops[i].label,
                        icon: stops[i].icon,
                        primary: i == 0,
                        autofocus: i == 0,
                        focusNode: nodes[i],
                        onPressed: stops[i].onPressed,
                        onNavigateUp: onNavigateUp,
                        onNavigateLeft: i == 0 ? null : nodes[i - 1].requestFocus,
                        onNavigateRight: i == stops.length - 1 ? null : nodes[i + 1].requestFocus,
                        onNavigateDown: onNavigateDown,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: inset,
          right: inset,
          bottom: 4 * scale,
          // In the tree only while it shows, so the name is there once.
          child: AnimatedSwitcher(
            duration: duration,
            switchInCurve: const Interval(0.5, 1),
            switchOutCurve: const Interval(0.5, 1),
            layoutBuilder: (current, previous) =>
                Stack(alignment: Alignment.bottomLeft, children: [...previous, ?current]),
            child: !folded
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(bottom: 8 * scale),
                        child: _Breadcrumb(text: breadcrumb, scale: scale),
                      ),
                      Text(
                        collection.displayTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 30 * scale, fontWeight: FontWeight.w800, color: tk.text),
                      ),
                      Text(
                        metaLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 16 * scale, color: tk.text.withValues(alpha: 0.72)),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

/// "COLLECTIE · server", above the name in both states of the header.
class _Breadcrumb extends StatelessWidget {
  const _Breadcrumb({required this.text, required this.scale});

  final String text;
  final double scale;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      fontSize: 14 * scale,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.1,
      color: tokens(context).text.withValues(alpha: 0.72),
    ),
  );
}
