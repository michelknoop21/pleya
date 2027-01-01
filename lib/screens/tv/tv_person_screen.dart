/// MOC-25 (PB-14): the TV-native person surface (mockup 25). Apple TV and
/// Android TV both draw it (A-27, DEC-230).
///
/// Presentational only — see `actor_media_screen.dart` for the state this
/// renders (paginated filmography) and for why the split mirrors
/// `CollectionDetailScreen._buildTvCollection`: one owner of the data and the
/// actions, a separate TV render tree on top of it.
///
/// ## What the mockup and PB-14's text show that this deliberately does not
/// build yet
///
/// * **`CanonicalPersonIdentity` and any cross-server grouping** — the "over
///   alle servers" meta line, the "N bronnen" badge, unified credits, and the
///   Films/Series rail split. PB-14 itself requires this to rest on
///   "betrouwbare backend- of provider-ids"; neither `PlexMappers.role` nor
///   `JellyfinMappers`'s role mapping carries one today (`MediaRole` only has
///   a server-local `id`), so there is nothing reliable to match on yet. Per
///   PB-14's own fallback — "bewijzen twee bronnen niet betrouwbaar dezelfde
///   persoon, dan blijven ze gescheiden" — every person stays server-scoped
///   this round, which is what the app already does. Building the id lookup
///   is a separate, larger piece of work on both backend mappers, not the
///   composition this item owns.
/// * **Biografie, geboortedatum, beroep.** No client call fetches person
///   detail on either backend today (`MediaServerClient` has only
///   `fetchPersonMediaPage`); PB-14's text gates these fields on the backend
///   "werkelijk" delivering them.
/// * **Per-credit role overlay** ("als Paul Atreides"). `fetchPersonMediaPage`
///   returns plain `MediaItem`s with no character/role field attached.
/// * **The "Volgen" button.** PB-14: a real Follow needs its own
///   persistence/sync contract; until it exists the button doesn't render at
///   all, not even disabled — "er staat geen dood bedieningselement".
/// * **The mockup's "Willekeurig afspelen" button.** `BaseMediaListDetailScreen
///   ._playWithShuffle` (`shufflePlayItems`) only knows how to build a play
///   queue from a collection or a playlist (`MediaListPlaybackLauncher
///   .classifyItem` returns `null` for anything else, including a person's
///   synthetic placeholder `MediaItem`), which is exactly why the desktop
///   `ActorMediaScreen.getAppBarActions()` already renders no play controls
///   today. Wiring the inherited method here would be a dead/erroring button
///   with the same look as the fake "Volgen" this item explicitly rules out.
///   Not in PB-14's contract text either, only in the mockup's decoration.
library;

import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/material.dart';

import '../../focus/key_event_utils.dart';
import '../../focus/lost_focus.dart';
import '../../i18n/strings.g.dart';
import '../../media/media_item.dart';
import '../../media/media_server_client.dart';
import '../../navigation/main_screen_scope.dart';
import '../../providers/watch_state_store.dart';
import '../../theme/mono_tokens.dart';
import '../../utils/layout_constants.dart';
import '../../utils/media_image_helper.dart';
import '../../widgets/media_context_menu.dart';
import '../../widgets/optimized_media_image.dart';
import '../../widgets/tv/tv_catalog_card_grid.dart';
import '../../widgets/tv/tv_catalog_empty_state.dart';
import '../../widgets/tv/tv_catalog_skeleton_grid.dart';
import '../../widgets/tv/tv_person_credit_card.dart';
import '../../widgets/tv/tv_unified_layout.dart';

class TvPersonScreen extends StatefulWidget {
  const TvPersonScreen({
    super.key,
    required this.actorName,
    required this.actorThumb,
    required this.characterName,
    required this.items,
    required this.totalSize,
    required this.isLoading,
    required this.isLoadingMore,
    required this.errorMessage,
    required this.client,
    required this.onRetry,
    required this.onLoadMore,
    required this.onSelectItem,
    this.onRefreshItem,
    this.imageOnlyCards = false,
    this.markers = const TvPersonCreditMarkers(),
  });

  final String actorName;
  final String? actorThumb;
  final String? characterName;

  /// The contiguous loaded prefix, in server order — `PaginatedItemLoader`
  /// only ever fetches sequentially here, same as the collection surface.
  final List<MediaItem> items;

  final int totalSize;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;

  /// For signing item artwork. Null renders the placeholder rather than a
  /// broken image.
  final MediaServerClient? client;

  final VoidCallback onRetry;
  final VoidCallback onLoadMore;
  final ValueChanged<MediaItem> onSelectItem;

  /// Reads one title again after its menu changed it, by [MediaItem.id].
  final ValueChanged<String>? onRefreshItem;

  /// Volledige tv-kaarten, an Android TV setting: posters without text.
  final bool imageOnlyCards;

  final TvPersonCreditMarkers markers;

  @override
  State<TvPersonScreen> createState() => TvPersonScreenState();
}

class TvPersonScreenState extends State<TvPersonScreen> {
  final _gridKey = GlobalKey<TvCatalogCardGridState>();
  final _retryFocusNode = FocusNode(debugLabel: 'tvPerson_retry');

  /// Holds the remote while there is nothing to press: loading, or a person
  /// without titles. Without it no key reaches this screen and only Back works.
  final _restFocusNode = FocusNode(debugLabel: 'tvPerson_rest');

  bool get _hasTarget => widget.errorMessage != null || widget.items.isNotEmpty;

  @override
  void didUpdateWidget(TvPersonScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The body was swapped (loaded, failed, retried, last title deleted), and
    // with it the control that held the focus.
    if ((oldWidget.errorMessage != null) != (widget.errorMessage != null) ||
        oldWidget.items.isEmpty != widget.items.isEmpty) {
      // The rest point still holds the focus here, but can no longer keep it.
      rescueLostFocus(this, focusEntry, lost: _restFocusNode);
    }
  }

  @override
  void dispose() {
    _retryFocusNode.dispose();
    _restFocusNode.dispose();
    super.dispose();
  }

  /// The title the remote was last on, else the first one.
  void focusEntry() {
    if (widget.errorMessage != null) {
      _retryFocusNode.requestFocus();
    } else if (widget.items.isNotEmpty) {
      _gridKey.currentState?.focusGrid();
    } else {
      _restFocusNode.requestFocus();
    }
  }

  /// Back from the title [itemId]: false when it left the list meanwhile.
  bool focusItem(String itemId) => _gridKey.currentState?.focusItem(itemId) ?? false;

  void _focusTopNavigation() => MainScreenFocusScope.of(context, listen: false)?.focusSidebar();

  Widget _buildBody(double scale) {
    if (widget.errorMessage != null) {
      return TvCatalogEmptyState(
        title: t.unifiedCatalog.states.errorTitle,
        body: widget.errorMessage!,
        actionLabel: t.common.retry,
        onAction: widget.onRetry,
        onActionFocusNode: _retryFocusNode,
        onActionNavigateUp: _focusTopNavigation,
      );
    }

    if (widget.items.isEmpty && widget.isLoading) {
      return const TvCatalogSkeletonGrid();
    }

    if (widget.items.isEmpty) {
      return TvCatalogEmptyState(title: t.discover.noContentAvailable, body: '');
    }

    return TvCatalogCardGrid(
      key: _gridKey,
      // A-06b: two whole rows with room around them (Michel, build 396).
      fitTwoRows: true,
      itemIds: [for (final item in widget.items) item.id],
      cardHeight: (cardWidth) => widget.imageOnlyCards
          ? TvCatalogLayout.posterOnlyCardHeight(cardWidth, scale)
          : TvCatalogLayout.cardHeight(cardWidth, scale),
      hasMore: widget.items.length < widget.totalSize,
      isLoadingMore: widget.isLoadingMore,
      onLoadMore: widget.onLoadMore,
      onExitTop: _focusTopNavigation,
      nodeDebugLabel: 'TvPersonCredit',
      itemBuilder: (context, cell) {
        final item = widget.items[cell.index];
        return _PersonCredit(
          key: ValueKey(item.id),
          item: item,
          cell: cell,
          client: widget.client,
          imageOnly: widget.imageOnlyCards,
          markers: widget.markers,
          onSelect: widget.onSelectItem,
          onRefresh: widget.onRefreshItem,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scale = TvLayoutConstants.scaleOf(context);
    final tk = tokens(context);
    final inset = TvDiscoveryLayout.pageInset * scale;
    final avatarSize = 180.0 * scale;
    final titleCount = widget.totalSize == 1
        ? t.unifiedCatalog.oneTitle
        : t.unifiedCatalog.titleCount(count: widget.totalSize);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(inset, 24 * scale, inset, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ClipOval(
                child: SizedBox(
                  width: avatarSize,
                  height: avatarSize,
                  child: OptimizedMediaImage(
                    client: widget.client,
                    imagePath: widget.actorThumb,
                    fit: BoxFit.cover,
                    imageType: ImageType.avatar,
                    fallbackIcon: Symbols.person_rounded,
                  ),
                ),
              ),
              SizedBox(width: 32 * scale),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.actorName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 40 * scale, fontWeight: FontWeight.w800, color: tk.text),
                    ),
                    SizedBox(height: 8 * scale),
                    Text(
                      [?widget.characterName, titleCount].join('  ·  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 16 * scale, color: tk.text.withValues(alpha: 0.72)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 28 * scale),
        Expanded(
          child: Focus(
            focusNode: _restFocusNode,
            canRequestFocus: !_hasTarget,
            onKeyEvent: (node, event) =>
                node.hasPrimaryFocus ? dpadKeyHandler(onUp: _focusTopNavigation)(node, event) : KeyEventResult.ignored,
            child: _buildBody(scale),
          ),
        ),
      ],
    );
  }
}

/// One title with the app's own title menu on a held Select, as on the detail
/// page's rows. The menu decides per source and per platform what it offers.
class _PersonCredit extends StatefulWidget {
  const _PersonCredit({
    super.key,
    required this.item,
    required this.cell,
    required this.client,
    required this.imageOnly,
    required this.markers,
    required this.onSelect,
    required this.onRefresh,
  });

  final MediaItem item;
  final TvCatalogGridCell cell;
  final MediaServerClient? client;
  final bool imageOnly;
  final TvPersonCreditMarkers markers;
  final ValueChanged<MediaItem> onSelect;
  final ValueChanged<String>? onRefresh;

  @override
  State<_PersonCredit> createState() => _PersonCreditState();
}

class _PersonCreditState extends State<_PersonCredit> {
  final _menuKey = GlobalKey<MediaContextMenuState>();

  @override
  Widget build(BuildContext context) {
    // A mark that waits for its server is not in the list yet, so the card
    // reads the session's newest watch state, as its menu does.
    final item = context.withFreshWatchState(widget.item);
    final cell = widget.cell;
    return MediaContextMenu(
      key: _menuKey,
      item: item,
      onRefresh: widget.onRefresh,
      // A delete that left files behind: the title is still there, read it again.
      onListRefresh: () => widget.onRefresh?.call(item.id),
      child: TvPersonCreditCard(
        item: item,
        width: cell.width,
        client: widget.client,
        imageOnly: widget.imageOnly,
        markers: widget.markers,
        onSelect: () => widget.onSelect(item),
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
